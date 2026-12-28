"""Builds assets/workout/anatomy_male.glb and anatomy_female.glb.

    python tool/anatomy/figures.py male
    python tool/anatomy/figures.py female

Warps the anatomy atlas (atlas.npz, credits in LICENCES.md) onto the app's
skeleton (bones.py, rig.py), curls the hands into a grip, binds every part to
the joints and writes the same muscles, clips and morph targets the app reads.
The female figure is the male atlas with other proportions.
"""

import numpy as np
import re
import sys
import os
import io
import json
import struct
import types
import trimesh
from scipy.spatial import cKDTree
from scipy.interpolate import PchipInterpolator
from scipy.sparse import coo_matrix, diags

SEX = sys.argv[1]
FEM = SEX == 'female'
TOOL = os.path.dirname(os.path.abspath(__file__)) + os.sep
src = open(TOOL + 'bones.py').read()
if FEM:
    for a, b in (
        ("SHOULDER = V(.178,", "SHOULDER = V(.153,"),
        ("'hiphalf_L': ('pelvis', V(.088,", "'hiphalf_L': ('pelvis', V(.095,"),
        ("'thigh_L': ('pelvis', V(.088,", "'thigh_L': ('pelvis', V(.095,"),
        ("V(.170, 1.452, -.030)", "V(.147, 1.452, -.030)"),
    ):
        assert a in src
        src = src.replace(a, b)
m = types.ModuleType('bones')
m.__file__ = TOOL + 'bones.py'
exec(compile(src, 'bones', 'exec'), m.__dict__)
sys.modules['bones'] = m
rs = open(TOOL + 'rig.py').read()
for x_, y_ in (
    (
        "V(.212, 1.118, lerp(-.030, .000, s))",
        "V(lerp(.250, .212, min(1, 2 * s)), lerp(1.126, 1.118, min(1, 2 * s)), lerp(-.030, .000, s))",
    ),
    ("V(.10 * (1 - s) + .03,", "V(.03 + .20 * (1 - s) ** 2,"),
    ("lerp(12, 132, s)", "lerp(15, 132, s)"),
):
    assert x_ in rs
    rs = rs.replace(x_, y_)
if FEM:
    b_ = "b.at('chest', V(0, 1.300, .128))"
    assert b_ in rs
    rs = rs.replace(b_, "b.at('chest', V(0, 1.285, .182))")
rig = types.ModuleType('rig')
exec(compile(rs, 'rig', 'exec'), rig.__dict__)
sys.modules['rig'] = rig
import build
import muscles as M0
from rig import REST, NAMES, JOINTS, MIR
from bones import ARM_FRAME, GRIP

V = lambda *a: np.array(a, float)
U = lambda v: v / np.linalg.norm(v)
rad = np.radians


def ss(x, a, b):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def rot(p, J, ax, ang):
    q = p - J
    c = np.cos(ang)[:, None]
    s = np.sin(ang)[:, None]
    return J + q * c + np.cross(ax, q) * s + ax * (q @ ax)[:, None] * (1 - c)


def segd(p, a, b):
    ab = b - a
    t = np.clip(((p - a) @ ab) / (ab @ ab), 0, 1)
    return np.linalg.norm(p - a - t[:, None] * ab, axis=1)


z = np.load(TOOL + 'atlas.npz')
names = [str(x) for x in z['names']]
ids = [str(x) for x in z['ids']]
parts = []
for i, (n, k) in enumerate(zip(names, ids)):
    if n.endswith('.r'):
        continue
    parts.append(
        dict(
            n=n,
            id=k,
            v=z['V'][z['vo'][i] : z['vo'][i + 1]].astype(float),
            f=z['F'][z['fo'][i] : z['fo'][i + 1]],
            t=z['T'][z['fo'][i] : z['fo'][i + 1]],
            mir=n.endswith('.l'),
        )
    )
s = trimesh.creation.icosphere(3)
p = s.vertices * V(0.047, 0.062, 0.062)
p[:, 0] *= 1 + 0.35 * np.clip(s.vertices[:, 1], 0, 1)
parts.append(
    dict(
        n='Pelvis form',
        id='skin',
        v=p + V(0, 0.835, 0.005),
        f=s.faces.copy(),
        t=np.zeros(len(s.faces), bool),
        mir=False,
    )
)
# ---------------------------------------------------------------- landmarks
hip, hum, knee, ank, elb, wri = (z['lm_' + k] for k in ('hip', 'hum', 'knee', 'ank', 'elb', 'wri'))
CH = [list(z[f'lm_finger{i}']) for i in range(5)]
pn = U(np.cross(CH[1][1] - wri, CH[4][1] - wri))
pn = pn if pn[2] > 0 else -pn
across = U(CH[4][1] - CH[1][1])
ANG = [rad(72), rad(92), rad(50)]


def curl(p):
    ds = np.stack([np.min([segd(p, c[k], c[k + 1]) for k in range(len(c) - 1)], axis=0) for c in CH], 1)
    own = ds.argmin(1)
    out = p.copy()
    for i in range(1, 5):
        m_ = own == i
        c = CH[i]
        if not m_.any():
            continue
        q0 = p[m_]
        q = q0.copy()
        a = U(np.cross(U(c[4] - c[1]), pn))
        for k, w in ((3, 0.005), (2, 0.006), (1, 0.009)):
            q = rot(q, c[k], a, ANG[k - 1] * ss((q0 - c[k]) @ U(c[k + 1] - c[k - 1]), -w, w))
        out[m_] = q
    # thumb: aim each segment so it closes over the curled fingers
    c = CH[0]
    wt = ss(ds[:, 1:].min(1) - ds[:, 0], -0.010, 0.008)
    q = out.copy()
    fd = U(np.cross(across, pn))
    fd = fd if fd @ (CH[2][1] - wri) > 0 else -fd
    loc = lambda x, f, n: U(across * x + fd * f + pn * n)
    tg = [loc(-0.12, 0.80, 0.58), loc(0.72, 0.50, 0.48), loc(0.95, 0.25, -0.12)]
    d = [U(c[k + 1] - c[k]) for k in range(3)]

    def al(a, b):
        x = np.cross(a, b)
        return U(x), np.arctan2(np.linalg.norm(x), a @ b)

    def mat(x, t):
        return rot(np.eye(3), np.zeros(3), x, np.full(3, t)).T

    x0, a0 = al(d[0], tg[0])
    R0 = mat(x0, a0)
    x1, a1 = al(R0 @ d[1], tg[1])
    R1 = mat(x1, a1) @ R0
    x2, a2 = al(R1 @ d[2], tg[2])
    for k, x, a, w0, w1 in (
        (2, R1.T @ x2, a2, -0.007, 0.007),
        (1, R0.T @ x1, a1, -0.010, 0.010),
        (0, x0, a0, -0.006, 0.024),
    ):
        q = rot(q, c[k], x, a * wt * ss((p - c[k]) @ U(d[k] + (d[k - 1] if k else d[k])), w0, w1))
    return q


e1 = U(np.cross(across, pn))
n2 = U(np.cross(e1, across))
n2 = n2 if n2 @ pn > 0 else -n2
pts = np.array([curl(x[None])[0] for c in CH[1:4] for x in c[1:]])
ab = np.c_[pts @ e1, pts @ n2]
sol = np.linalg.lstsq(np.c_[2 * ab, np.ones(len(ab))], (ab**2).sum(1), rcond=None)[0]
Rg = np.sqrt(sol[2] + sol[0] ** 2 + sol[1] ** 2)
BC = sol[0] * e1 + sol[1] * n2 + across * ((CH[2][1] + CH[3][1]) / 2 @ across)
# ---------------------------------------------------------------- body maps, source -> app rest pose
frame = rig.frame
F0 = V(0, 0, 1)
yk = PchipInterpolator(
    [0, 0.70, 0.861, 1.045, 1.142, 1.203, 1.39, 1.451, 1.543, 1.70, 1.9],
    [0.06, 0.765, 0.925, 1.052, 1.145, 1.212, 1.428, 1.480, 1.590, 1.745, 1.945],
)
dz = PchipInterpolator(
    [0.7, 0.861, 1.045, 1.203, 1.451, 1.543, 1.9], [0.005, 0.005, -0.002, 0.004, -0.010, 0.004, 0.004]
)
if FEM:  # width / depth by height (app rest metres): hips, waist, ribs, shoulders, neck, head
    sx = PchipInterpolator(
        [0.0, 0.80, 0.93, 1.02, 1.12, 1.22, 1.33, 1.43, 1.50, 1.60, 1.78, 2],
        [1.12, 1.16, 1.22, 1.08, 0.80, 0.84, 0.88, 0.90, 0.78, 0.90, 0.93, 0.93],
    )
    sz = PchipInterpolator(
        [0, 0.86, 0.95, 1.10, 1.25, 1.40, 1.50, 1.60, 2],
        [1.08, 1.12, 1.06, 0.84, 0.86, 0.88, 0.80, 0.94, 0.94],
    )
else:
    sx = PchipInterpolator(
        [0, 0.93, 1.1, 1.25, 1.43, 1.5, 1.62, 2], [1.0, 1.0, 1.0, 1.05, 1.07, 1.08, 1.0, 1.0]
    )
    sz = PchipInterpolator(
        [0, 0.93, 1.1, 1.25, 1.4, 1.5, 1.62, 2], [1.0, 1.0, 1.0, 1.05, 1.05, 1.05, 1.0, 1.0]
    )


def trunkmap(p):
    y = yk(p[:, 1])
    zc = np.interp(y, [0.93, 1.2, 1.4, 1.5, 1.6], [-0.01, -0.01, -0.02, -0.03, 0.0])
    return np.stack([p[:, 0] * sx(y), y, zc + (p[:, 2] + dz(p[:, 1]) - zc) * sz(y)], 1)


def seg(a0, a1, b0, b1, cross, fa=F0, fb=F0):
    A = frame(a1 - a0, fa)
    B = frame(b1 - b0, fb)
    k = np.linalg.norm(b1 - b0) / np.linalg.norm(a1 - a0)
    return lambda p: ((p - a0) @ A * V(cross, k, cross)) @ B.T + b0


g = lambda m_, f_: f_ if FEM else m_
R_ = lambda n: REST[n + '_L']


def lin(offs, name):
    return lambda p: trunkmap(p) + offs


sh0 = trunkmap(hum[None])[0]
shoff = R_('hum') - sh0
HF = frame(CH[2][1] - wri, pn)
hs = g(1.0, 0.90)
hrot = ARM_FRAME @ HF.T
grip_t = ARM_FRAME @ GRIP
have = (hrot @ (BC - wri)) * hs


def handmap(p):
    q = (p - wri) @ hrot.T * hs
    k = ss(np.linalg.norm(p - wri, axis=1), 0.03, 0.085)[:, None]
    return q + k * (grip_t - have) + R_('hand')


yaw = rot(np.eye(3), np.zeros(3), V(0, 1, 0), np.full(3, rad(-7)))
MAPS = {
    'T': trunkmap,
    'clav': lambda p: trunkmap(p) + shoff * np.clip(p[:, :1] / hum[0], 0, 1),
    'scap': lambda p: trunkmap(p) + shoff,
    'hum': seg(hum, elb, R_('hum'), R_('ulna'), g(1.12, 0.80)),
    'ulna': seg(elb, wri, R_('ulna'), R_('hand'), g(1.08, 0.82)),
    'hand': handmap,
    'thigh': seg(hip, knee, R_('thigh'), R_('shank'), g(1.06, 1.07)),
    'shank': seg(knee, ank, R_('shank'), R_('foot'), g(1.10, 0.94)),
    'foot': lambda p: ((p - ank) * V(g(1.05, 0.95), 1, g(1.08, 0.98))) @ yaw + R_('foot'),
}
MAPS['radius'] = MAPS['ulna']
MAPS['toes'] = MAPS['foot']
MAPS['kneehalf'] = lambda p: (MAPS['thigh'](p) + MAPS['shank'](p)) / 2
print(
    'grip radius', round(Rg * hs, 4), 'shoulder shift', shoff.round(3), 'grip shift', (grip_t - have).round(3)
)


# ---------------------------------------------------------------- weights
def bj(n):
    if re.search('Clavicle', n):
        return 'clav'
    if 'Scapula' in n:
        return 'scap'
    for a, b in (
        ('Humerus', 'hum'),
        ('Ulna', 'ulna'),
        ('Radius', 'radius'),
        ('Femur', 'thigh'),
        ('Patella', 'kneehalf'),
        ('Tibia', 'shank'),
        ('Fibula', 'shank'),
    ):
        if n.startswith(a):
            return b
    if re.search('of foot|metatarsal|cuneiform|Cuboid|Navicular|Talus|Calcaneus', n):
        return 'toes' if 'phalanx' in n else 'foot'
    if re.search('of hand|metacarpal|Capitate|Hamate|Lunate|Pisiform|Scaphoid|Trapez|Triquetrum', n):
        return 'hand'
    return 'T'


B = {}
for q in parts:
    if q['id'] == 'bone' and q['mir']:
        B.setdefault(bj(q['n']), []).append(q['v'])
    elif q['id'] == 'bone':
        B.setdefault('T', []).append(q['v'])
B = {k: cKDTree(np.concatenate(v)) for k, v in B.items()}
ARM = ['scap', 'hum', 'ulna', 'radius']
LEG = ['T', 'thigh', 'kneehalf', 'shank']
OK = {
    'pectorals': ['T', 'clav', 'scap', 'hum'],
    'serratus': ['T', 'scap'],
    'front_delts': ['clav', 'scap', 'hum'],
    'side_delts': ['clav', 'scap', 'hum'],
    'rear_delts': ['scap', 'hum'],
    'upper_traps': ['T', 'clav', 'scap'],
    'mid_traps': ['T', 'clav', 'scap'],
    'lats': ['T', 'scap', 'hum'],
    'rotator_cuff': ['scap', 'hum'],
    'neck': ['T', 'clav'],
    'biceps': ARM,
    'triceps': ARM,
    'brachialis': ARM,
    'forearms': ['hum', 'ulna', 'radius', 'hand'],
    'glutes': LEG,
    'glute_med': LEG,
    'adductors': LEG,
    'quads': LEG,
    'hamstrings': LEG,
    'calves': ['thigh', 'shank', 'foot'],
    'shins': ['shank', 'foot', 'toes'],
}


def allowed(q):
    n, k = q['n'], q['id']
    if k in OK:
        return OK[k]
    if re.search('of hand|^Hand|Nail plate\\.|Perionyx\\.|of wrist', n):
        return ['radius', 'ulna', 'hand']
    if re.search('patellar', n):
        return ['thigh', 'kneehalf', 'shank']
    if re.search('foot|Foot|ankle|hallucis|Tibialis|digitorum|fibular', n):
        return ['shank', 'foot', 'toes']
    if re.search('Iliacus|Psoas|Obturator|gemel|Quadratus fem|Piriformis', n):
        return ['T', 'thigh']
    return ['T']


HALF = [
    ('T', 'hum', None),
    ('scap', 'hum', 'humhalf'),
    ('hum', 'ulna', 'elbhalf'),
    ('T', 'thigh', 'hiphalf'),
    ('thigh', 'shank', 'kneehalf'),
]
LI = NAMES.index


def smooth(v, f, X, it):
    if not it:
        return X
    _, inv = np.unique(np.round(v, 4), axis=0, return_inverse=True)
    inv = inv.ravel()
    n = inv.max() + 1
    ff = inv[f]
    e = np.concatenate([ff[:, [0, 1]], ff[:, [1, 2]], ff[:, [2, 0]]])
    A = coo_matrix((np.ones(2 * len(e)), (np.r_[e[:, 0], e[:, 1]], np.r_[e[:, 1], e[:, 0]])), (n, n)).tocsr()
    A.data[:] = 1
    d = np.maximum(np.asarray(A.sum(1)).ravel(), 1)
    A = diags(1 / d) @ A
    c = np.bincount(inv)
    Y = np.stack([np.bincount(inv, X[:, j]) / c for j in range(X.shape[1])], 1)
    for _ in range(it):
        Y = 0.4 * Y + 0.6 * (A @ Y)
    return Y[inv]


def process(q):
    v0 = q['v']
    al = allowed(q)
    joints = [bj(q['n'])] if q['id'] == 'bone' else al
    if len(joints) == 1:
        w = {joints[0]: np.ones(len(v0))}
    else:
        d = np.stack([B[j].query(v0)[0] for j in joints], 1)
        x = (1 / (d + 0.006)) ** (6 if q['id'] != 'skin' else 8)
        x /= x.sum(1, keepdims=True)
        x = smooth(v0, q['f'], x, 10)
        w = {j: x[:, i] for i, j in enumerate(joints)}
    vc = curl(v0) if (np.linalg.norm(v0 - wri, axis=1) < 0.24).any() and joints[-1] == 'hand' else v0
    v = sum(w[j][:, None] * MAPS[j](vc if j == 'hand' else v0) for j in w)
    W = np.zeros((len(v), len(NAMES)))
    w = dict(w)
    for a, b, h in HALF:
        if h and a in w and b in w:
            mn = np.minimum(w[a], w[b])
            w[a] = w[a] - mn
            w[b] = w[b] - mn
            W[:, LI(h + '_L')] += 2 * mn
    for j, x in w.items():
        if j == 'T':
            if q['id'] == 'bone' and re.search(r'rib|sternum|Manub|Xiph|Vertebra T', q['n']):
                W[:, LI('chest')] += x
                continue
            if q['id'] in ('skin', 'eye') or (
                q['id'] == 'bone'
                and not re.search('Vertebra|Atlas|Axis|Hyoid|cartilage|Thyroid|Cricoid', q['n'])
            ):
                W[:, LI('head' if v[:, 1].mean() > 1.4 else 'pelvis')] += x
                continue
            tr = [M0.trunk(y) for y in v[:, 1]]
            for k in ('pelvis', 'spine1', 'spine2', 'chest', 'neck', 'head'):
                W[:, LI(k)] += x * np.array([t.get(k, 0) for t in tr])
        else:
            W[:, LI(j + '_L')] += x
    q['v'], q['w'] = v, W / W.sum(1, keepdims=True)
    return q


for q in parts:
    process(q)
# ---------------------------------------------------------------- female forms
if FEM:
    for q in parts:
        v = q['v']
        k = q['id']
        if k in ('pectorals', 'serratus', 'abs', 'obliques'):
            c = V(0.079, 1.268, 0)
            r = np.hypot(
                (v[:, 0] - c[0]) / 0.070,
                np.where(v[:, 1] > c[1], (v[:, 1] - c[1]) / 0.100, (v[:, 1] - c[1]) / 0.060),
            )
            b = np.clip(1 - r**2, 0, 1) ** 1.0 * ss(v[:, 2], 0.02, 0.06)
            v += b[:, None] * V(0.10, -0.10, 1) * (0.070 if k == 'pectorals' else 0.056)
        if k == 'glutes':
            v += ss(-v[:, 2], 0.02, 0.09)[:, None] * V(0.10, 0.10, -1) * 0.024
        if q['n'] == 'Face' or k == 'eye' or v[:, 1].mean() > 1.57:
            jaw = ss(1.68 - v[:, 1], 0, 0.10)
            v[:, 0] *= 1 - 0.05 * jaw
            fr = ss(v[:, 2], 0.05, 0.09)
            v[:, 2] -= fr * 0.004 * ss(v[:, 1], 1.69, 1.71)


# ---------------------------------------------------------------- assemble
def fnorm(v, f):
    _, inv = np.unique(np.round(v, 5), axis=0, return_inverse=True)
    inv = inv.ravel()
    c = np.cross(v[f[:, 1]] - v[f[:, 0]], v[f[:, 2]] - v[f[:, 0]])
    N = np.zeros((inv.max() + 1, 3))
    for i in range(3):
        np.add.at(N, inv[f[:, i]], c)
    N = N / np.maximum(np.linalg.norm(N, axis=1, keepdims=True), 1e-12)
    return N[inv]


BV = {
    'Hand': np.concatenate(
        [q['v'] for q in parts if q['id'] == 'bone' and q['mir'] and bj(q['n']) == 'hand']
    ),
    'Foot': np.concatenate(
        [q['v'] for q in parts if q['id'] == 'bone' and q['mir'] and bj(q['n']) in ('foot', 'toes')]
    ),
}
for q in parts:
    if q['id'] in ('skin', 'eye'):  # make sure shells face outwards
        fc = q['v'][q['f']]
        n = np.cross(fc[:, 1] - fc[:, 0], fc[:, 2] - fc[:, 0])
        ctr = np.array([0, 1.65, -0.01]) if q['n'] == 'Face' else q['v'].mean(0)
        if q['n'][:4] in ('Hand', 'Foot'):
            inner = cKDTree(BV[q['n'][:4]])
            d, i = inner.query(fc.mean(1))
            ref = fc.mean(1) - BV[q['n'][:4]][i]
        else:
            ref = fc.mean(1) - ctr
        sg = (n * ref).sum()
        (
            print('shell', q['n'], round(float(sg) * 1e4, 2))
            if q['n'][:4] in ('Hand', 'Foot', 'Face', 'Ear.')
            else None
        )
        if sg < 0:
            q['f'] = q['f'][:, ::-1]
    q['nn'] = fnorm(q['v'], q['f'])
perm = [NAMES.index(build.swap(x)) for x in NAMES]


def mirror(q):
    w = np.zeros_like(q['w'])
    w[:, perm] = q['w']
    return dict(q, v=q['v'] @ MIR, f=q['f'][:, ::-1], nn=q['nn'] @ MIR, w=w, n=q['n'][:-1] + 'r')


full = parts + [mirror(q) for q in parts if q['mir']]


def tm(l):
    k = 0
    a = []
    b = []
    for q in l:
        a.append(q['v'])
        b.append(q['f'] + k)
        k += len(q['v'])
    return trimesh.Trimesh(np.concatenate(a), np.concatenate(b), process=False)


Ray = trimesh.ray.ray_pyembree.RayMeshIntersector
rng = np.random.default_rng(3)
D = rng.normal(size=(40, 3))
D /= np.linalg.norm(D, axis=1, keepdims=True)
scenes = {
    'skin': Ray(tm([q for q in full if q['id'] == 'skin'])),
    'bone': Ray(tm([q for q in full if q['id'] == 'bone'])),
    'all': Ray(tm(full)),
}


def ao(q):
    R = scenes[q['id'] if q['id'] in ('bone', 'skin') else 'all']
    v, n = q['v'], q['nn']
    tot = np.zeros(len(v))
    hit = np.zeros(len(v))
    o = v + n * 0.0012
    for d in D:
        c = n @ d
        dd = np.where((c < 0)[:, None], -d, d)
        c = np.abs(c)
        far = 0.09
        # any hit counts; short-range falloff comes from the hit distance
        loc, ri, _ = R.intersects_location(o, dd, multiple_hits=False)
        t = np.full(len(v), 9.0)
        t[ri] = np.linalg.norm(loc - o[ri], axis=1)
        tot += c
        hit += c * np.clip(1 - t / far, 0, 1)
    a = np.nan_to_num(1 - hit / np.maximum(tot, 1e-9), nan=1.0)
    return np.clip(a, 0, 1) ** 1.3


for q in parts:
    a = smooth(q['v'], q['f'], ao(q)[:, None], 2)[:, 0]
    q['c'] = np.clip(0.52 + 0.52 * a, 0, 1)
    q['vis'] = a
    if q['id'] in ('skin', 'eye', 'other'):
        q['c'] = np.clip(0.60 + 0.42 * a, 0, 1)


# thickness morph + fibre coordinates
def fibre(q):
    v = q['v']
    c = v.mean(0)
    _, sv, A = np.linalg.svd(v - c, full_matrices=False)
    x = (v - c) @ A.T
    fan = {
        'pectorals': R_('hum') + ARM_FRAME @ V(0, -0.08, 0.02),
        'lats': R_('hum') + ARM_FRAME @ V(0, -0.06, 0.02),
        'mid_traps': R_('scap'),
        'upper_traps': R_('scap'),
        'glutes': R_('thigh') + V(0.03, -0.08, -0.01),
        'glute_med': R_('thigh') + V(0.05, 0.0, 0),
    }.get(q['id'])
    if fan is not None and sv[1] / sv[0] > 0.3:
        r = (fan - c) @ A.T
        d = x[:, :2] - r[:2]
        return np.stack([np.arctan2(d[:, 1], d[:, 0]) * 0.16 / 0.10, np.hypot(d[:, 0], d[:, 1]) / 0.16], 1)
    return np.stack([x[:, 1] / 0.10, x[:, 0] / 0.16], 1)


for q in parts:
    if q['id'] in OK or q['id'] in ('abs', 'obliques', 'erectors'):
        q['uv'] = fibre(q)
        r = Ray(tm([q]))
        o = q['v'] - q['nn'] * 0.0008
        loc, ri, _ = r.intersects_location(o, -q['nn'], multiple_hits=False)
        t = np.full(len(o), 0.004)
        t[ri] = np.linalg.norm(loc - o[ri], axis=1)
        d = q['nn'] * (np.clip(t, 0, 0.05) * 0.5)[:, None]
        q['d'] = smooth(q['v'], q['f'], d, 6)
# ---------------------------------------------------------------- glb (reuses the app's writer)
g_ = build.Glb()


def tex(n=512):
    from PIL import Image, ImageDraw

    r = np.random.default_rng(7)
    im = Image.new('L', (2 * n, 2 * n), 255)
    d = ImageDraw.Draw(im)
    for _ in range(420):
        x, y = r.uniform(0, 2 * n, 2)
        L, w = r.uniform(0.2, 0.8) * 2 * n, r.uniform(3, 9)
        ink = int(r.uniform(230, 248))
        t = np.linspace(0, 1, 16)
        b = r.uniform(-8, 8)
        cx, cy, h = x + b * np.sin(np.pi * t), y + L * t, w / 2 * np.sin(np.pi * t) ** 0.7
        po = np.concatenate([np.stack([cx - h, cy], 1), np.stack([cx + h, cy], 1)[::-1]])
        for a in (-2 * n, 0, 2 * n):
            for e in (-2 * n, 0):
                d.polygon([tuple(p) for p in po + [a, e]], fill=ink)
    im = im.resize((n, n), Image.LANCZOS)
    b = io.BytesIO()
    im.convert('RGB').quantize(16).save(b, 'PNG', optimize=True)
    return b.getvalue()


img = g_.view(tex())
mats = []


def material(name, c, rough, metal=0.0, t=False, ds=False):
    m = {
        'name': name,
        'pbrMetallicRoughness': {
            'baseColorFactor': build.srgb(c) + [1],
            'metallicFactor': metal,
            'roughnessFactor': rough,
        },
    }
    if t:
        m['pbrMetallicRoughness']['baseColorTexture'] = {'index': 0}
    if ds:
        m['doubleSided'] = True
    mats.append(m)
    return len(mats) - 1


GREY, LIGHT = (0.56, 0.56, 0.57), (0.80, 0.80, 0.80)
Q = 2.0 / 32767
ntri = 0


def prim(b, mat, t, grow):
    global ntri
    v, f, n, w, uv, c, d = b.done()
    ntri += len(f)
    a = {
        'POSITION': g_.add(np.round(v / Q).astype('<i2'), 'VEC3', 5122, 34962, False, True),
        'NORMAL': g_.normal(n),
    }
    a['JOINTS_0'], a['WEIGHTS_0'] = build.skin_attrs(g_, w)
    if t:
        a['TEXCOORD_0'] = g_.add(uv.astype('<f4'), 'VEC2', 5126, 34962)
    a['COLOR_0'] = g_.add(
        np.repeat(np.round((c**2.2) * 255)[:, None], 3, 1).astype('u1'), 'VEC3', 5121, 34962, True
    )
    p = {'attributes': a, 'indices': g_.index(f), 'material': mat}
    if grow:
        p['targets'] = [{'POSITION': g_.add(np.round(d / Q).astype('<i2'), 'VEC3', 5122, 34962, False, True)}]
    return p


BK = {}


def put(mat, q, sel):
    if not sel.any():
        return
    k = lambda x, s: q[x] if x in q else np.zeros((len(q['v']), s))
    v, f, n, w, uv, c, d = build.compact(q['v'], q['f'][sel], q['nn'], q['w'], k('uv', 2), q['c'], k('d', 3))
    b = BK.setdefault(mat, build.Bucket())
    (b.both if q['mir'] else b.add)(v, f, n, w, uv, c, d)


for q in parts:
    k, t = q['id'], q['t']
    a = np.ones(len(t), bool)
    if k == 'bone':
        put('bone', q, a)
    elif k in ('skin', 'eye'):
        (
            put('eye' if k == 'eye' and 'Iris' not in q['n'] else 'iris' if k == 'eye' else 'skin', q, a)
            if 'Cornea' not in q['n']
            else None
        )
    else:
        put(k, q, ~t)
        put('tendon_' + k, q, t)
meshes = [{'name': 'bones', 'primitives': [prim(BK['bone'], material('bone', LIGHT, 0.6), False, False)]}]
sp = [
    prim(BK['skin'], material('skin', (0.68, 0.68, 0.69), 0.65, ds=True), False, False),
    prim(BK['eye'], material('eye', (0.80, 0.80, 0.80), 0.3), False, False),
    prim(BK['iris'], material('iris', (0.55, 0.55, 0.56), 0.35), False, False),
]
meshes.append({'name': 'skin', 'primitives': sp})
mid = sorted(k for k in BK if k not in ('bone', 'skin', 'eye', 'iris') and not k.startswith('tendon_'))
for k in mid:
    gr = k != 'other'
    ps = [prim(BK[k], material(k, GREY, 0.5, t=gr), gr, gr)]
    if 'tendon_' + k in BK:
        ps.append(prim(BK['tendon_' + k], material('tendon_' + k, LIGHT, 0.5, t=gr), gr, gr))
    e = {'name': k, 'primitives': ps}
    if gr:
        e['weights'] = [0]
    meshes.append(e)
gear = {
    'steel': material('steel', (0.74, 0.75, 0.77), 0.35, 0.6),
    'iron': material('iron', (0.20, 0.21, 0.22), 0.5, 0.2),
    'pad': material('pad', (0.30, 0.31, 0.34), 0.8),
}
nodes = []
for j in NAMES:
    par = JOINTS[j][0]
    nodes.append(
        {'name': j, 'translation': [round(float(x), 6) for x in REST[j] - (REST[par] if par else 0)]}
    )
    if par:
        nodes[NAMES.index(par)].setdefault('children', []).append(len(nodes) - 1)
scene = [0]
for i, m_ in enumerate(meshes):
    nodes.append({'name': 'figure_' + m_['name'], 'mesh': i, 'skin': 0})
    scene.append(len(nodes) - 1)


def hexhead():
    s_ = [(0.066, 0.010), (0.066, 0.044), (0.073, 0.053), (0.138, 0.053), (0.146, 0.045), (0.146, 0)]
    Vv = []
    Ff = []
    Nn = []
    k = 0
    for (x0, r0), (x1, r1) in zip(s_[:-1], s_[1:]):
        for i in range(6):
            a, b = [i * np.pi / 3 + np.pi / 6 + d for d in (0, np.pi / 3)]
            p = lambda x, r, t: V(x, r * np.cos(t), r * np.sin(t))
            q4 = [p(x0, r0, a), p(x0, r0, b), p(x1, r1, b), p(x1, r1, a)]
            n = np.cross(q4[2] - q4[0], q4[3] - q4[1])
            n = U(n)
            o = (q4[0] + q4[2]) / 2
            ref = o - V(0.105, 0, 0)
            fl = n @ ref < 0
            n = -n if fl else n
            Vv += q4
            Nn += [n] * 4
            t = [[0, 1, 2], [0, 2, 3]]
            Ff += [[k + y for y in (x[::-1] if fl else x)] for x in t]
            c = np.cross(q4[1] - q4[0], q4[2] - q4[0])
            if np.linalg.norm(c) > 1e-12 and (c @ n < 0) != fl:
                Ff[-2:] = [x[::-1] for x in Ff[-2:]]
            k += 4
    return np.array(Vv), np.array(Ff), np.array(Nn)


EQ = build.equipment()
hh = hexhead()
mm = (hh[0] * V(-1, 1, 1), hh[1][:, ::-1], hh[2] * V(-1, 1, 1))
db = [EQ['dumbbell_L'][0], ('iron', hh), ('iron', mm)]
EQ['dumbbell_L'] = EQ['dumbbell_R'] = db
built = {}
eqn = {}
for name, items in EQ.items():
    key = name.split('_')[0]
    if key not in built:
        ps = []
        for mt in gear:
            b = build.Bucket()
            for m_, (v, f, n) in items:
                if m_ == mt:
                    b.add(v, f, n, np.zeros((len(v), 1)))
            if b.k:
                v, f, n, *_ = b.done()
                ps.append(
                    {
                        'attributes': {'POSITION': g_.pos(v), 'NORMAL': g_.normal(n)},
                        'indices': g_.index(f),
                        'material': gear[mt],
                    }
                )
                ntri += len(f)
        meshes.append({'name': key, 'primitives': ps})
        built[key] = len(meshes) - 1
    nodes.append({'name': name, 'mesh': built[key], 'scale': [0, 0, 0]})
    eqn[name] = len(nodes) - 1
    scene.append(len(nodes) - 1)
ibm = np.tile(np.eye(4), (len(NAMES), 1, 1))
for i, j in enumerate(NAMES):
    ibm[i, :3, 3] = -REST[j]
    ibm[i, :3, :3] *= Q
skin = {
    'joints': list(range(len(NAMES))),
    'skeleton': 0,
    'inverseBindMatrices': g_.add(ibm.transpose(0, 2, 1).reshape(-1, 16).astype('<f4'), 'MAT4', 5126),
}
anims = []
for ex, spec in rig.EXERCISES.items():
    ts, ks = rig.timeline(ex)
    fr = [spec[0](k) for k in ks]
    err = max(b.err for b, _ in fr)
    print(f'{ex} grip err {err*1000:.1f} mm')
    tm_ = g_.add(ts.astype('<f4'), 'SCALAR', 5126, bounds=True)
    an = {'name': ex, 'samplers': [], 'channels': []}

    def track(node, path, data):
        an['samplers'].append(
            {
                'input': tm_,
                'interpolation': 'LINEAR',
                'output': g_.add(
                    np.asarray(data).astype('<f4'), 'VEC4' if path == 'rotation' else 'VEC3', 5126
                ),
            }
        )
        an['channels'].append({'sampler': len(an['samplers']) - 1, 'target': {'node': node, 'path': path}})

    def quats(Rs):
        q = [rig.quat(R) for R in Rs]
        for i in range(1, len(q)):
            if q[i] @ q[i - 1] < 0:
                q[i] = -q[i]
        return q

    for i, j in enumerate(NAMES):
        par = JOINTS[j][0]
        track(i, 'rotation', quats([(b.R[par].T if par else np.eye(3)) @ b.R[j] for b, _ in fr]))
    track(0, 'translation', [b.p['pelvis'] for b, _ in fr])
    for name, node in eqn.items():
        on = name in fr[0][1]
        track(node, 'scale', np.full((len(ts), 3), float(on)))
        if on:
            track(node, 'translation', [e[name][1] for _, e in fr])
            track(node, 'rotation', quats([e[name][0] for _, e in fr]))
    anims.append(an)
while len(g_.bin) % 4:
    g_.bin.append(0)
doc = {
    'asset': {
        'version': '2.0',
        'generator': 'jijenge_gym anatomy',
        'copyright': 'Adapted from Z-Anatomy (CC BY-SA 4.0) and BodyParts3D, The Database Center for Life Science (CC BY-SA 2.1 Japan). This file: CC BY-SA 4.0.',
    },
    'extensionsUsed': ['KHR_mesh_quantization'],
    'extensionsRequired': ['KHR_mesh_quantization'],
    'scene': 0,
    'scenes': [{'nodes': scene}],
    'nodes': nodes,
    'meshes': meshes,
    'skins': [skin],
    'materials': mats,
    'images': [{'bufferView': img, 'mimeType': 'image/png'}],
    'samplers': [{'magFilter': 9729, 'minFilter': 9987}],
    'textures': [{'source': 0, 'sampler': 0}],
    'animations': anims,
    'accessors': g_.acc,
    'bufferViews': g_.views,
    'buffers': [{'byteLength': len(g_.bin)}],
}
js = json.dumps(doc, separators=(',', ':')).encode()
js += b' ' * (-len(js) % 4)
out = os.path.normpath(os.path.join(TOOL, '..', '..', 'assets', 'workout', f'anatomy_{SEX}.glb'))
open(out, 'wb').write(
    struct.pack('<4sII', b'glTF', 2, 28 + len(js) + len(g_.bin))
    + struct.pack('<I4s', len(js), b'JSON')
    + js
    + struct.pack('<I4s', len(g_.bin), b'BIN\0')
    + bytes(g_.bin)
)
print(out, round(os.path.getsize(out) / 1e6, 2), 'MB', ntri, 'tris', mid)
