"""Builds assets/workout/anatomy.glb: python tool/anatomy/build.py"""
import os
os.environ.setdefault('OPENBLAS_NUM_THREADS', '1')  # one process per core below
import hashlib
import io
import json
import pickle
import struct
import sys
from concurrent.futures import ProcessPoolExecutor

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

import bones
import muscles
from rig import EXERCISES, JOINTS, MIR, NAMES, REST, quat, rz, timeline
from sculpt import V, mesh

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..')
INK = .0011
BONE, REDS, TENDON = (.76, .76, .75), (.66, .26, .25), (.90, .86, .80)
srgb = lambda c: [round(float(x) ** 2.2, 4) for x in c]


def _bone(i):
    name, sdf, joint, tris, mirrored = bones.parts()[i]
    return name, joint, mirrored, mesh(sdf, tris)


def bone_meshes():
    """Polygonised bones, cached per user until the sculpt changes."""
    here = os.path.dirname(os.path.abspath(__file__))
    src = b''.join(open(os.path.join(here, f), 'rb').read() for f in ('bones.py', 'sculpt.py'))
    path = os.path.join(here, '.cache', hashlib.sha256(src).hexdigest()[:16] + '.pkl')
    if os.path.exists(path):
        with open(path, 'rb') as fh:
            return pickle.load(fh)
    with ProcessPoolExecutor(os.cpu_count()) as pool:
        out = list(pool.map(_bone, range(len(bones.parts()))))
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, 'wb') as fh:
        pickle.dump(out, fh)
    return out


def swap(name):
    return name[:-2] + {'_L': '_R', '_R': '_L'}[name[-2:]] if name[-2:] in ('_L', '_R') else name


class Bucket:
    """Accumulates skinned geometry for one material."""

    def __init__(self):
        self.v, self.f, self.n, self.uv, self.w, self.c, self.d, self.k = [], [], [], [], [], [], [], 0

    def add(self, v, f, n, w, uv=None, c=None, d=None):
        self.v.append(v); self.n.append(n); self.w.append(w); self.f.append(f + self.k)
        self.uv.append(np.zeros((len(v), 2)) if uv is None else uv)
        self.c.append(np.ones(len(v)) if c is None else c)
        self.d.append(np.zeros((len(v), 3)) if d is None else d)
        self.k += len(v)

    def both(self, v, f, n, w, uv=None, c=None, d=None):
        self.add(v, f, n, w, uv, c, d)
        perm = [NAMES.index(swap(x)) for x in NAMES]
        wr = np.zeros_like(w)
        wr[:, perm] = w
        self.add(v @ MIR, f[:, ::-1], n @ MIR, wr, uv, c, None if d is None else d @ MIR)

    def done(self):
        return [np.concatenate(x) for x in (self.v, self.f, self.n, self.w, self.uv, self.c, self.d)]


def compact(v, f, *attrs):
    used = np.unique(f)
    m = np.zeros(len(v), int)
    m[used] = np.arange(len(used))
    return (v[used], m[f]) + tuple(a[used] for a in attrs)


# --- equipment -------------------------------------------------------------

def lathe(prof, seg=40):
    """Revolve (x, r) profile around the X axis with hard edges."""
    V_, F, N, k = [], [], [], 0
    a = np.linspace(0, 2 * np.pi, seg + 1)
    ring = np.stack([0 * a, np.cos(a), np.sin(a)], 1)
    for (x0, r0), (x1, r1) in zip(prof[:-1], prof[1:]):
        if abs(x1 - x0) + abs(r1 - r0) < 1e-9:
            continue
        nx, nr = -(r1 - r0), (x1 - x0)
        L = np.hypot(nx, nr)
        for x, r in ((x0, r0), (x1, r1)):
            V_.append(ring * r + V(x, 0, 0)); N.append(ring * nr / L + V(nx / L, 0, 0))
        i = np.arange(seg)
        p, q = k + i, k + seg + 1 + i
        F += [np.stack([p, p + 1, q], 1), np.stack([p + 1, q + 1, q], 1)]
        k += 2 * (seg + 1)
    return np.concatenate(V_), np.concatenate(F), np.concatenate(N)


def box(c, s, r=.012):
    """Rounded box."""
    c, s = np.asarray(c, float), np.asarray(s, float) / 2
    V_, F, N, k = [], [], [], 0
    g = 5
    for ax in range(3):
        for sg in (1, -1):
            t = np.linspace(-1, 1, 2 * g)
            a = np.concatenate([-1 + 0 * t[:0], t])
            u, w = np.meshgrid(a, a, indexing='ij')
            d = np.zeros(u.shape + (3,))
            d[..., ax] = sg
            d[..., (ax + 1) % 3], d[..., (ax + 2) % 3] = u, w
            # outer samples bend round the edge, inner ones stay on the face
            e = np.where(np.abs(d) > .999, d, 0)
            for q in (1, 2):
                j = (ax + q) % 3
                e[..., j] = np.sign(d[..., j]) * np.clip((np.abs(d[..., j]) - .3) / .7, 0, 1)
            n = e / np.linalg.norm(e, axis=-1, keepdims=True)
            core = np.sign(d) * np.minimum(np.abs(d) / .3, 1) * np.maximum(s - r, 0)
            p = core + n * r
            V_.append(p.reshape(-1, 3) + c); N.append(n.reshape(-1, 3))
            m = np.arange(4 * g * g).reshape(2 * g, 2 * g) + k
            q4 = [m[:-1, :-1], m[1:, :-1], m[1:, 1:], m[:-1, 1:]]
            t1 = np.stack([q4[0], q4[1], q4[2]], -1).reshape(-1, 3)
            t2 = np.stack([q4[0], q4[2], q4[3]], -1).reshape(-1, 3)
            f = np.vstack([t1, t2])
            F.append(f if sg > 0 else f[:, ::-1])
            k += 4 * g * g
    return np.concatenate(V_), np.concatenate(F), np.concatenate(N)


def turn(part, R=np.eye(3), t=(0, 0, 0)):
    return part[0] @ R.T + np.asarray(t, float), part[1], part[2] @ R.T


def equipment():
    steel, dark, pad = 'steel', 'iron', 'pad'
    sym = lambda p: [p, turn(p, np.diag([-1., 1, -1]))]
    plate = lathe([(.700, .025), (.700, .200), (.704, .225), (.738, .225), (.742, .200), (.734, .195),
                   (.734, .060), (.745, .055), (.745, .025)], 56)
    small = lathe([(.750, .025), (.750, .150), (.753, .160), (.777, .160), (.780, .150), (.773, .145),
                   (.773, .050), (.780, .045), (.780, .025)], 48)
    sleeve = lathe([(.655, .014), (.655, .036), (.690, .036), (.690, .025), (1.05, .025), (1.05, 0)], 28)
    bar = lathe([(-.656, .014), (.656, .014)], 24)
    head = lathe([(.066, .015), (.066, .046), (.074, .054), (.142, .054), (.150, .046), (.150, 0)], 32)
    grip = lathe([(-.067, .0135), (-.03, .0155), (0, .0165), (.03, .0155), (.067, .0135)], 24)
    db = [(steel, grip)] + [(dark, p) for p in sym(head)]
    H = .45
    seat = [(pad, box((0, H - .035, -.155), (.29, .07, 1.20), .022)),
            (steel, box((0, H - .095, -.155), (.07, .05, 1.10), .006))]
    for z in (-.62, .31):
        seat += [(steel, box((0, .20, z), (.06, .36, .06), .006)), (steel, box((0, .02, z), (.44, .04, .07), .008))]
    rail = lathe([(-.62, 0), (-.62, .016), (.62, .016), (.62, 0)], 24)
    posts = [(steel, box((s * .62, -1.13, 0), (.06, 2.34, .06), .006)) for s in (1, -1)]
    posts += [(steel, box((s * .62, -2.28, 0), (.08, .04, .70), .008)) for s in (1, -1)]
    return {'barbell': [(steel, bar)] + [(steel, p) for p in sym(sleeve)] + [(dark, p) for p in sym(plate) + sym(small)],
            'dumbbell_L': db, 'dumbbell_R': db, 'bench': seat, 'pullup_bar': [(steel, rail)] + posts}


# --- textures --------------------------------------------------------------

def fibre_texture(n=512):
    """Tileable ink strokes running along v: dark tapering lines on white."""
    rng = np.random.default_rng(7)
    S = 2
    im = Image.new('L', (n * S, n * S), 255)
    d = ImageDraw.Draw(im)
    for _ in range(130):
        x, y = rng.uniform(0, n * S, 2)
        L, w = rng.uniform(.12, .55) * n * S, rng.uniform(2.5, 8) * S
        ink = int(rng.uniform(45, 150))
        bend = rng.uniform(-5, 5) * S
        t = np.linspace(0, 1, 24)
        cx, cy, hw = x + bend * np.sin(np.pi * t), y + L * t, w / 2 * np.sin(np.pi * t) ** .7
        poly = np.concatenate([np.stack([cx - hw, cy], 1), np.stack([cx + hw, cy], 1)[::-1]])
        for ox in (-n * S, 0, n * S):
            for oy in (-n * S, 0):
                d.polygon([tuple(p) for p in poly + [ox, oy]], fill=ink)
    im = im.resize((n, n), Image.LANCZOS)
    b = io.BytesIO()
    im.convert('RGB').quantize(24).save(b, 'PNG', optimize=True)
    return b.getvalue()


# --- glTF ------------------------------------------------------------------

class Glb:
    def __init__(self):
        self.bin, self.views, self.acc = bytearray(), [], []

    def view(self, data, target=None, stride=None):
        while len(self.bin) % 4:
            self.bin.append(0)
        v = {'buffer': 0, 'byteOffset': len(self.bin), 'byteLength': len(data)}
        if target:
            v['target'] = target
        if stride:
            v['byteStride'] = stride
        self.bin += data
        self.views.append(v)
        return len(self.views) - 1

    def add(self, a, kind, ctype, target=None, norm=False, bounds=False):
        a = np.ascontiguousarray(a)
        width = a.shape[1] if a.ndim > 1 else 1
        size = a.itemsize * width
        raw, stride = a.tobytes(), None
        if target == 34962 and size % 4:
            pad = 4 - size % 4
            raw = np.hstack([a, np.zeros((len(a), pad // a.itemsize), a.dtype)]).tobytes()
            stride = size + pad
        elif target == 34962:
            stride = size
        x = {'bufferView': self.view(raw, target, stride), 'componentType': ctype, 'count': len(a), 'type': kind}
        if norm:
            x['normalized'] = True
        if bounds:
            x['min'], x['max'] = np.atleast_1d(a.min(0)).tolist(), np.atleast_1d(a.max(0)).tolist()
        self.acc.append(x)
        return len(self.acc) - 1

    def pos(self, v):
        return self.add(v.astype('<f4'), 'VEC3', 5126, 34962, bounds=True)

    def index(self, f):
        f = f.reshape(-1)
        big = f.max() > 65534
        return self.add(f.astype('<u4' if big else '<u2'), 'SCALAR', 5125 if big else 5123, 34963)

    def normal(self, n):
        return self.add(np.round(n * 127).astype('i1'), 'VEC3', 5120, 34962, True)


def skin_attrs(g, w):
    top = np.argsort(-w, 1)[:, :4]
    x = np.take_along_axis(w, top, 1)
    assert x.sum(1).min() > .9, 'unweighted vertices'
    x = x / x.sum(1, keepdims=True)
    q = np.round(x * 255).astype(int)
    q[:, 0] += 255 - q.sum(1)
    top = np.where(q > 0, top, 0)
    return (g.add(top.astype('u1'), 'VEC4', 5121, 34962), g.add(q.astype('u1'), 'VEC4', 5121, 34962, True))


def main(out):
    B = {}
    bucket = lambda n: B.setdefault(n, Bucket())
    for name, joint, mirrored, (v, f, n, ao) in bone_meshes():
        w = np.zeros((len(v), len(NAMES)))
        w[:, NAMES.index(joint)] = 1
        (bucket('bone').both if mirrored else bucket('bone').add)(v, f, n, w, None, ao)
    for name, (v, f, n, uv, w, ten, d) in muscles.build(NAMES):
        for mat, sel in ((name, ~ten), ('tendon_' + name, ten)):
            if name == 'ligament':
                mat = 'bone'
            if sel.any():
                v1, f1, n1, uv1, w1, d1 = compact(v, f[sel], n, uv, w, d)
                bucket(mat).both(v1, f1, n1, w1, uv1, None, d1)
    ids = sorted(k for k in B if k != 'bone' and not k.startswith('tendon_'))

    g = Glb()
    img = g.view(fibre_texture())
    mats, tris = [], 0

    def material(name, color, rough=.85, metal=0., tex=False, unlit=False):
        m = {'name': name, 'pbrMetallicRoughness': {'baseColorFactor': srgb(color) + [1], 'metallicFactor': metal,
                                                    'roughnessFactor': rough}}
        if tex:
            m['pbrMetallicRoughness']['baseColorTexture'] = {'index': 0}
        if unlit:
            m['extensions'] = {'KHR_materials_unlit': {}}
        mats.append(m)
        return len(mats) - 1

    def prims(v, f, n, w, uv, c, mat, ink, tex=False, ao=False, grow=None):
        nonlocal tris
        tris += len(f)
        a = {'POSITION': g.pos(v), 'NORMAL': g.normal(n)}
        h = {'POSITION': g.pos(v + n * INK)}
        if w is not None:
            a['JOINTS_0'], a['WEIGHTS_0'] = skin_attrs(g, w)
            h['JOINTS_0'], h['WEIGHTS_0'] = a['JOINTS_0'], a['WEIGHTS_0']
        if tex:
            a['TEXCOORD_0'] = g.add(uv.astype('<f4'), 'VEC2', 5126, 34962)
        if ao:
            a['COLOR_0'] = g.add(np.repeat(np.round(c * 255)[:, None], 3, 1).astype('u1'), 'VEC3', 5121, 34962, True)
        out = [{'attributes': a, 'indices': g.index(f), 'material': mat},
               {'attributes': h, 'indices': g.index(f[:, ::-1]), 'material': ink}]
        if grow is not None:
            # weight 1 = twice as thick, so a weight reads as relative size gain
            target = g.add(np.round(grow * 32767).astype('<i2'), 'VEC3', 5122, 34962, True, True)
            for p in out:
                p['targets'] = [{'POSITION': target}]
        return out

    meshes = []
    ink = material('ink', (.13, .12, .12), 1, unlit=True)
    v, f, n, w, uv, c, _ = B['bone'].done()
    meshes.append({'name': 'bones', 'primitives': prims(v, f, n, w, uv, c, material('bone', BONE), ink, ao=True)})
    for k in ids:
        mk = material('ink_' + k, (.17, .10, .10), 1, unlit=True)
        v, f, n, w, uv, c, d = B[k].done()
        parts = prims(v, f, n, w, uv, c, material(k, REDS, tex=True), mk, tex=True, grow=d)
        if 'tendon_' + k in B:
            v, f, n, w, uv, c, d = B['tendon_' + k].done()
            parts += prims(v, f, n, w, uv, c, material('tendon_' + k, TENDON, tex=True), mk, tex=True, grow=d)
        meshes.append({'name': k, 'primitives': parts, 'weights': [0]})

    gear = {'steel': material('steel', (.74, .75, .77), .45, .35), 'iron': material('iron', (.25, .26, .28), .6, .1),
            'pad': material('pad', (.30, .31, .34), .8)}
    nodes = []
    for j in NAMES:
        par = JOINTS[j][0]
        t = REST[j] - (REST[par] if par else 0)
        nodes.append({'name': j, 'translation': [round(float(x), 6) for x in t]})
        if par:
            nodes[NAMES.index(par)].setdefault('children', []).append(len(nodes) - 1)
    scene = [0]
    for i, m in enumerate(meshes):
        nodes.append({'name': 'figure_' + m['name'], 'mesh': i, 'skin': 0})
        scene.append(len(nodes) - 1)
    eq_node = {}
    built = {}
    for name, items in equipment().items():
        key = name.split('_')[0]
        if key not in built:
            ps = []
            for mat in ('steel', 'iron', 'pad'):
                b = Bucket()
                for m, (v, f, n) in items:
                    if m == mat:
                        b.add(v, f, n, np.zeros((len(v), 1)))
                if b.k:
                    v, f, n, *_ = b.done()
                    ps += prims(v, f, n, None, None, None, gear[mat], ink)
            meshes.append({'name': key, 'primitives': ps})
            built[key] = len(meshes) - 1
        nodes.append({'name': name, 'mesh': built[key], 'scale': [0, 0, 0]})
        eq_node[name] = len(nodes) - 1
        scene.append(len(nodes) - 1)

    ibm = np.tile(np.eye(4), (len(NAMES), 1, 1))
    for i, j in enumerate(NAMES):
        ibm[i, :3, 3] = -REST[j]
    skin = {'joints': list(range(len(NAMES))), 'skeleton': 0,
            'inverseBindMatrices': g.add(ibm.transpose(0, 2, 1).reshape(-1, 16).astype('<f4'), 'MAT4', 5126)}

    anims = []
    for ex, spec in EXERCISES.items():
        ts, ks = timeline(ex)
        frames = [spec[0](k) for k in ks]
        err = max(b.err for b, _ in frames)
        low = min((b.p[x] - 0)[1] for b, _ in frames for x in ('foot_L', 'foot_R', 'toes_L', 'toes_R'))
        print(f'{ex:16s} {len(ts)} keys, worst grip error {err * 1000:.1f} mm, lowest foot joint {low:.3f} m')
        assert err < .012, f'{ex}: hands leave the equipment'
        time = g.add(ts.astype('<f4'), 'SCALAR', 5126, bounds=True)
        an = {'name': ex, 'samplers': [], 'channels': []}

        def track(node, path, data, times=time, mode='LINEAR'):
            kind = 'VEC4' if path == 'rotation' else 'VEC3'
            an['samplers'].append({'input': times, 'interpolation': mode,
                                   'output': g.add(np.asarray(data).astype('<f4'), kind, 5126)})
            an['channels'].append({'sampler': len(an['samplers']) - 1, 'target': {'node': node, 'path': path}})

        def quats(Rs):
            q = [quat(R) for R in Rs]
            for i in range(1, len(q)):
                if q[i] @ q[i - 1] < 0:
                    q[i] = -q[i]
            return q
        for i, j in enumerate(NAMES):
            par = JOINTS[j][0]
            track(i, 'rotation', quats([(b.R[par].T if par else np.eye(3)) @ b.R[j] for b, _ in frames]))
        track(0, 'translation', [b.p['pelvis'] for b, _ in frames])
        for name, node in eq_node.items():
            on = name in frames[0][1]
            track(node, 'scale', np.full((len(ts), 3), float(on)))
            if on:
                track(node, 'translation', [e[name][1] for _, e in frames])
                track(node, 'rotation', quats([e[name][0] for _, e in frames]))
        anims.append(an)

    while len(g.bin) % 4:
        g.bin.append(0)
    doc = {'asset': {'version': '2.0', 'generator': 'jijenge_gym tool/anatomy'},
           'extensionsUsed': ['KHR_materials_unlit', 'KHR_mesh_quantization'],
           'extensionsRequired': ['KHR_mesh_quantization'],
           'scene': 0, 'scenes': [{'nodes': scene}], 'nodes': nodes, 'meshes': meshes, 'skins': [skin],
           'materials': mats, 'images': [{'bufferView': img, 'mimeType': 'image/png'}],
           'samplers': [{'magFilter': 9729, 'minFilter': 9987}], 'textures': [{'source': 0, 'sampler': 0}],
           'animations': anims, 'accessors': g.acc, 'bufferViews': g.views, 'buffers': [{'byteLength': len(g.bin)}]}
    js = json.dumps(doc, separators=(',', ':')).encode()
    js += b' ' * (-len(js) % 4)
    os.makedirs(os.path.dirname(out), exist_ok=True)
    with open(out, 'wb') as fh:
        fh.write(struct.pack('<4sII', b'glTF', 2, 28 + len(js) + len(g.bin)))
        fh.write(struct.pack('<I4s', len(js), b'JSON') + js + struct.pack('<I4s', len(g.bin), b'BIN\0') + bytes(g.bin))
    print(f'{out}: {os.path.getsize(out) / 1e6:.2f} MB, {tris} triangles (+ ink shell), muscles: {", ".join(ids)}')


if __name__ == '__main__':
    main(sys.argv[1] if len(sys.argv) > 1 else os.path.normpath(os.path.join(ROOT, 'assets', 'workout', 'anatomy.glb')))
