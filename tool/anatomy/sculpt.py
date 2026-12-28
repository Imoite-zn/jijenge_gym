"""Sculpting primitives: signed-distance bones and fibre-swept muscles."""
import numpy as np
import fast_simplification
from scipy.spatial import cKDTree
from skimage.measure import marching_cubes

V = lambda *a: np.array(a, float)


def spline(pts, n):
    """Catmull-Rom through pts (K, D) sampled at n even parameters."""
    pts = np.asarray(pts, float)
    if len(pts) == 2:
        t = np.linspace(0, 1, n)[:, None]
        return pts[0] * (1 - t) + pts[1] * t
    p = np.vstack([2 * pts[0] - pts[1], pts, 2 * pts[-1] - pts[-2]])
    t = np.linspace(0, len(pts) - 1, n)
    i = np.minimum(t.astype(int), len(pts) - 2)
    f = (t - i)[:, None]
    a, b, c, d = p[i], p[i + 1], p[i + 2], p[i + 3]
    return 0.5 * (2 * b + (c - a) * f + (2 * a - 5 * b + 4 * c - d) * f**2
                  + (3 * b - a - 3 * c + d) * f**3)


# --- signed distance primitives: each returns (fn, lo, hi) -----------------

def tube(pts, radii, n=None, squash=None):
    """Swept round cone. squash=(axis, k) makes the section k times thinner."""
    pts = np.asarray(pts, float)
    radii = np.broadcast_to(np.asarray(radii, float), (len(pts),))
    n = n or max(2, (len(pts) - 1) * 5 + 1)
    s = spline(np.column_stack([pts, radii]), n)
    c, r = s[:, :3], np.maximum(s[:, 3], 5e-4)
    A = np.eye(3)
    if squash is not None:
        ax = squash[0] / np.linalg.norm(squash[0])
        A = np.eye(3) + (squash[1] - 1) * np.outer(ax, ax)
    cA = c @ A

    def f(p):
        q, best = p @ A, np.full(len(p), 1e9)
        for a, b, ra, rb in zip(cA[:-1], cA[1:], r[:-1], r[1:]):
            ab = b - a
            t = np.clip((q - a) @ ab / max(ab @ ab, 1e-12), 0, 1)
            best = np.minimum(best, np.linalg.norm(q - a - t[:, None] * ab, axis=1)
                              - (ra + (rb - ra) * t))
        return best
    m = r.max()
    return f, c.min(0) - m, c.max(0) + m


def ellipsoid(c, r, rot=None):
    c, r = np.asarray(c, float), np.asarray(r, float)
    R = np.eye(3) if rot is None else rot

    def f(p):
        q = (p - c) @ R
        k0 = np.linalg.norm(q / r, axis=1)
        k1 = np.linalg.norm(q / r**2, axis=1)
        return k0 * (k0 - 1) / np.maximum(k1, 1e-9)
    return f, c - r.max(), c + r.max()


def plate(rows, thick, n=60):
    """Thin curved sheet through control rows, with rounded borders."""
    grid = np.stack([spline(r, n) for r in rows])
    grid = np.stack([spline(grid[:, j], n) for j in range(n)], 1).reshape(-1, 3)
    tree = cKDTree(grid)
    return (lambda p: tree.query(p)[0] - thick), grid.min(0) - thick, grid.max(0) + thick


def smin(a, b, k):
    h = np.clip(0.5 + 0.5 * (b - a) / k, 0, 1)
    return b * (1 - h) + a * h - k * h * (1 - h)


def union(prims, k=0.006, cut=(), cut_k=0.003):
    def f(p):
        d = prims[0][0](p)
        for q in prims[1:]:
            d = smin(d, q[0](p), k)
        for q in cut:
            d = -smin(-d, q[0](p), cut_k)
        return d
    return (f, np.min([q[1] for q in prims], 0) - k, np.max([q[2] for q in prims], 0) + k)


def moved(prim, R, t):
    """Rigidly move a primitive from a local frame into the world."""
    f, lo, hi = prim
    c = np.array([[x, y, z] for x in (lo[0], hi[0]) for y in (lo[1], hi[1])
                  for z in (lo[2], hi[2])]) @ R.T + t
    return (lambda p: f((p - t) @ R)), c.min(0), c.max(0)


def mesh(prim, tris, h=0.0025):
    """Polygonise; returns verts, faces, normals and baked occlusion."""
    f, lo, hi = prim
    lo, hi = lo - 2 * h, hi + 2 * h
    h = max(h, (np.prod(hi - lo) / 1.6e6) ** (1 / 3))
    ax = [np.arange(a, b + h, h) for a, b in zip(lo, hi)]
    P = np.stack(np.meshgrid(*ax, indexing='ij'), -1)
    d = f(P.reshape(-1, 3)).reshape(P.shape[:3])
    v, t, _, _ = marching_cubes(d, 0, spacing=(h,) * 3, gradient_direction='ascent')
    v += lo
    if len(t) > tris:
        v, t = fast_simplification.simplify(v.astype(np.float32), t.astype(np.int32),
                                            target_count=tris)
    v, t = v.astype(float), t.astype(int)
    e = 1e-3
    g = np.stack([f(v + e * k) - f(v - e * k) for k in np.eye(3)], 1)
    n = g / np.maximum(np.linalg.norm(g, axis=1, keepdims=True), 1e-9)
    if np.einsum('ij,ij', np.cross(v[t[:, 1]] - v[t[:, 0]], v[t[:, 2]] - v[t[:, 0]]),
                 n[t].mean(1)) < 0:
        t = t[:, ::-1]
    ao = np.clip(np.minimum(f(v + n * .012) / .012, f(v + n * .004) / .004), 0, 1)
    return v, t, n, 0.45 + 0.55 * ao


# --- muscles ---------------------------------------------------------------

def row(pts, w, thick=0.0):
    """Station along the fibres. w: one weight dict, or one per point."""
    pts = np.asarray(pts, float)
    ws = [w] * len(pts) if isinstance(w, dict) else list(w)
    return pts, ws, thick


def belly(c, half, w, thick):
    """Row for a spindle-shaped muscle: centre and half-width vector."""
    c, half = np.asarray(c, float), np.asarray(half, float)
    return row([c - half, c, c + half], w, thick)


def muscle(rows, outward, joints, nu=14, nv=22, inner=0.35, tendon=(.06, .08)):
    """Loft a closed muscle belly through rows; fibres run along v.

    Returns verts, faces, normals, uv, weights (N, J), a per-face tendon mask and
    the per-vertex offset that doubles the thickness of the belly.
    outward is a point or direction hint: a callable p -> outward vector.
    """
    phi = np.linspace(0, 2 * np.pi, 2 * nu + 1)
    u = (1 - np.cos(phi)) / 2
    side = np.sin(phi)
    K = len(rows)
    ctrl, wt = [], []
    for pts, ws, _ in rows:
        fine = spline(pts, 65)
        ctrl.append(np.stack([np.interp(u, np.linspace(0, 1, 65), fine[:, k])
                              for k in range(3)], 1))
        W = np.zeros((len(ws), len(joints)))
        for i, d in enumerate(ws):
            for name, x in d.items():
                W[i, joints.index(name)] = x
        g = np.linspace(0, 1, len(ws))
        wt.append(np.stack([np.interp(u, g, W[:, k]) for k in range(len(joints))], 1))
    ctrl, wt = np.stack(ctrl), np.stack(wt)
    S = np.stack([spline(ctrl[:, j], nv) for j in range(len(u))], 1)
    vv = np.linspace(0, K - 1, nv)
    i0 = np.minimum(vv.astype(int), K - 2)
    f = (vv - i0)[:, None, None]
    f = f * f * (3 - 2 * f)
    W = wt[i0] * (1 - f) + wt[i0 + 1] * f
    T = np.maximum(spline(np.array([[r[2]] for r in rows]), nv)[:, 0], 0.0012)
    # sheet normal at mid-width of each side
    dv = np.gradient(S, axis=0)
    du = (S[:, nu] - S[:, 0])[:, None]
    n = np.cross(np.broadcast_to(du, dv.shape), dv)
    n /= np.maximum(np.linalg.norm(n, axis=2, keepdims=True), 1e-9)
    hint = np.stack([outward(p) for p in S.reshape(-1, 3)]).reshape(S.shape)
    n *= np.where((n * hint).sum((1, 2)) < 0, -1, 1)[:, None, None]
    # curved sheets: bend the normal towards the hint across the width
    h = hint / np.maximum(np.linalg.norm(hint, axis=2, keepdims=True), 1e-9)
    n = n + 0.6 * h
    n /= np.linalg.norm(n, axis=2, keepdims=True)
    off = np.where(side > 0, side, side * inner)[None, :] * T[:, None]
    swell = n * off[..., None]
    P = S + swell
    M = P.shape[1]
    idx = np.arange(nv * M).reshape(nv, M)
    a, b, c, d = idx[:-1, :-1], idx[:-1, 1:], idx[1:, 1:], idx[1:, :-1]
    F = np.concatenate([np.stack([a, b, c], -1), np.stack([a, c, d], -1)], 0).reshape(-1, 3)
    band = np.tile(np.repeat(np.arange(nv - 1), M - 1), 2) / (nv - 1)
    ten = (band < tendon[0]) | (band >= 1 - tendon[1])
    # end caps
    for r, flip in ((0, True), (nv - 1, False)):
        k = np.arange(1, M - 2)
        cap = np.stack([np.full(len(k), idx[r, 0]), idx[r, k], idx[r, k + 1]], 1)
        F = np.vstack([F, cap[:, ::-1] if flip else cap])
        ten = np.concatenate([ten, np.ones(len(k), bool)])
    v = P.reshape(-1, 3)
    # physical fibre spacing for the ink texture
    width = np.linalg.norm(np.diff(S[:, :nu + 1], axis=1), axis=2).sum(1).max()
    length = np.linalg.norm(np.diff(S, axis=0), axis=2).sum(0).mean()
    tile = 0.15
    uu = np.where(phi <= np.pi, u, 2 - u) * max(width, .03) / tile
    uv = np.stack([np.broadcast_to(uu, (nv, M)),
                   np.broadcast_to(np.linspace(0, 1, nv)[:, None] * length / .20, (nv, M))], -1)
    fn = np.cross(v[F[:, 1]] - v[F[:, 0]], v[F[:, 2]] - v[F[:, 0]])
    vol = np.einsum('ij,ij', v[F[:, 0]] - v.mean(0), fn)
    if vol < 0:
        F, fn = F[:, ::-1], -fn
    N = np.zeros_like(v)
    for k in range(3):
        np.add.at(N, F[:, k], fn)
    G = N.reshape(nv, M, 3)
    G[:, 0] = G[:, -1] = G[:, 0] + G[:, -1]
    N = G.reshape(-1, 3)
    N /= np.maximum(np.linalg.norm(N, axis=1, keepdims=True), 1e-12)
    return v, F, N, uv.reshape(-1, 2), W.reshape(-1, len(joints)), ten, swell.reshape(-1, 3)
