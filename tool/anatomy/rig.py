"""Forward kinematics, two-bone IK and the exercise choreography."""
import numpy as np
from sculpt import V
from bones import JOINTS as LEFT, ARM_FRAME, GRIP, UPPER, FORE, SHOULDER

MIR = np.diag([-1., 1, 1])
JOINTS = {}
for n, (p, r) in LEFT.items():
    JOINTS[n] = (p, r)
for n, (p, r) in LEFT.items():
    if n.endswith('_L'):
        JOINTS[n[:-2] + '_R'] = (p[:-2] + '_R' if p.endswith('_L') else p, MIR @ r)
NAMES = list(JOINTS)
REST = {n: r for n, (_, r) in JOINTS.items()}
unit = lambda v: v / max(np.linalg.norm(v), 1e-9)


def rot(axis, a):
    x, y, z = unit(np.asarray(axis, float))
    K = np.array([[0, -z, y], [z, 0, -x], [-y, x, 0]])
    return np.eye(3) + np.sin(a) * K + (1 - np.cos(a)) * K @ K


rx = lambda d: rot((1, 0, 0), np.radians(d))
ry = lambda d: rot((0, 1, 0), np.radians(d))
rz = lambda d: rot((0, 0, 1), np.radians(d))


def quat(R):
    w = np.array([1 + R[0, 0] + R[1, 1] + R[2, 2], 1 + R[0, 0] - R[1, 1] - R[2, 2],
                  1 - R[0, 0] + R[1, 1] - R[2, 2], 1 - R[0, 0] - R[1, 1] + R[2, 2]])
    k = w.argmax()
    s = 2 * np.sqrt(w[k])
    a, b, c = R[2, 1] - R[1, 2], R[0, 2] - R[2, 0], R[1, 0] - R[0, 1]
    q = [(a, b, c, w[0]), (w[1], R[0, 1] + R[1, 0], R[0, 2] + R[2, 0], a),
         (R[0, 1] + R[1, 0], w[2], R[1, 2] + R[2, 1], b), (R[0, 2] + R[2, 0], R[1, 2] + R[2, 1], w[3], c)][k]
    q = np.array(q, float) / s
    return q / np.linalg.norm(q)


def half(R):
    """Half of a rotation."""
    q = quat(R)
    if q[3] < 0:
        q = -q
    a = 2 * np.arccos(np.clip(q[3], -1, 1))
    return np.eye(3) if a < 1e-6 else rot(q[:3], a / 2)


def frame(down, fwd):
    y = -unit(down)
    x = unit(np.cross(y, fwd))
    return np.stack([x, y, np.cross(x, y)], 1)


def two_bone(a, c, l1, l2, pole):
    """Middle joint of a chain a-c bending towards pole; c is clamped to reach."""
    d = c - a
    L = np.linalg.norm(d)
    m = np.clip(L, abs(l1 - l2) * 1.02 + 1e-4, (l1 + l2) * .9995)
    d = d / max(L, 1e-9)
    c = a + d * m
    x = (l1 * l1 - l2 * l2 + m * m) / (2 * m)
    h = np.sqrt(max(l1 * l1 - x * x, 0))
    p = unit(pole - (pole @ d) * d)
    return a + d * x + p * h, c


class Body:
    def __init__(self, pelvis, pitch=0., spine=0., head=None):
        """pitch: pelvis lean in degrees; spine: extra flexion spread over the lumbar joints."""
        self.R, self.p = {}, {}
        self.R['pelvis'], self.p['pelvis'] = rx(pitch), np.asarray(pelvis, float)
        for i, n in enumerate(('spine1', 'spine2', 'chest')):
            self.set(n, rx(pitch + spine * (i + 1) / 3))
        t = pitch + spine
        h = t * .45 if head is None else head
        self.set('neck', rx((t + h) / 2))
        self.set('head', rx(h))
        for s in 'LR':
            for n in ('clav_', 'scap_'):
                self.set(n + s, self.R['chest'])

    def place(self, n):
        par = JOINTS[n][0]
        return self.p[par] + self.R[par] @ (REST[n] - REST[par])

    def set(self, n, R):
        self.p[n], self.R[n] = self.place(n), R

    def at(self, joint, rest_point):
        return self.p[joint] + self.R[joint] @ (rest_point - REST[joint])

    def _m(self, s):
        """Work on either side as if it were the left one."""
        M = np.eye(3) if s == 'L' else MIR
        put = lambda n, R: self.set(n + '_' + s, M @ R @ M)
        get = lambda n: M @ self.p[n + '_' + s]
        return M, put, get

    def leg(self, s, ankle, foot=np.eye(3), pole=V(.2, 0, 1), toes=None):
        M, put, get = self._m(s)
        hip = M @ self.place('hiphalf_' + s)
        r1 = REST['shank_L'] - REST['thigh_L']
        r2 = REST['foot_L'] - REST['shank_L']
        knee, ank = two_bone(hip, np.asarray(ankle, float), np.linalg.norm(r1), np.linalg.norm(r2), pole)
        bend = knee - (hip + ank) / 2
        fwd = pole + 20 * bend
        T = frame(knee - hip, fwd) @ frame(r1, V(0, 0, 1)).T
        S = frame(ank - knee, fwd) @ frame(r2, V(0, 0, 1)).T
        P = self.R['pelvis']
        put('hiphalf', P @ half(P.T @ T))
        put('thigh', T)
        put('kneehalf', T @ half(T.T @ S))
        put('shank', S)
        put('foot', foot)
        put('toes', foot if toes is None else toes)

    def arm(self, s, grip, thumb, pole, retract=0., bias=0., wrist=.35):
        """Reach a grip point; thumb is the direction of the thumb side along the bar."""
        M, put, get = self._m(s)
        C = M @ self.R['chest'] @ M
        grip, thumb = np.asarray(grip, float), unit(np.asarray(thumb, float))
        up, corr = 0., np.zeros(3)
        axis = unit(ARM_FRAME @ V(-.016 - .015, -FORE + .010 + .017, -.005 - .003))
        fdir = None
        for _ in range(14):
            cl = .25 * up
            Rc = C @ ry(retract) @ rz(np.clip(cl, -7, 18) + bias)
            Rs = Rc @ rz(up - np.clip(cl, -7, 18))
            put('clav', Rc)
            put('scap', Rs)
            sh = M @ self.place('hum_' + s)
            if fdir is None:
                fdir = unit(grip - sh)
            side = lambda d: unit(d - (d @ thumb) * thumb)
            y = -side(fdir)
            H = np.stack([thumb, y, np.cross(thumb, y)], 1)
            W = grip - H @ GRIP
            el, wr = two_bone(sh, W + corr, UPPER, FORE, pole)
            out = el - (sh + wr) / 2
            back = -(pole * .02 + out)
            U = frame(el - sh, back)
            L = frame(wr - el, back)
            fdir = unit((1 - wrist) * unit(wr - el) + wrist * fdir)
            a = thumb @ L
            phi = np.arctan2(a[2], a[0])          # 0 supinated .. 180 pronated
            if phi < -np.pi * .6:
                phi += 2 * np.pi
            RL = L @ ARM_FRAME.T
            RR = RL @ rot(axis, phi)
            RU = U @ ARM_FRAME.T
            put('humhalf', Rs @ half(Rs.T @ RU))
            put('hum', RU)
            put('elbhalf', RU @ half(RU.T @ RL))
            put('ulna', RL)
            put('radius', RR)
            put('hand', H @ ARM_FRAME.T)
            corr = corr + .7 * (W - get('hand'))
            corr *= min(1, .06 / max(np.linalg.norm(corr), 1e-9))
            elev = np.degrees(np.arccos(np.clip(-(C.T @ unit(el - sh))[1], -1, 1)))
            up += .6 * (np.clip(.32 * (elev - 40), -10, 38) - up)
        self.err = max(getattr(self, 'err', 0), np.linalg.norm(M @ self.at('hand_' + s, M @ (
            LEFT['hand_L'][1] + ARM_FRAME @ GRIP)) - grip))


# --- choreography ----------------------------------------------------------
# Each exercise maps effort s (0 = start position, 1 = far end) to a posed body
# and the transforms of the equipment it uses: name -> (R, position).
lerp = lambda a, b, s: np.asarray(a, float) * (1 - s) + np.asarray(b, float) * s
IN, OUT, FWD = V(-1, 0, 0), V(1, 0, 0), V(0, 0, 1)
BAR_ON_BACK = V(0, 1.452, -.132)


def stance(b, x, z, toe):
    for s in 'LR':
        b.leg(s, V(x, .085, z), ry(toe), V(np.sin(np.radians(toe + 4)), 0, np.cos(np.radians(toe + 4))))


def both(b, grip, thumb, pole, **k):
    for s in 'LR':
        b.arm(s, grip, thumb, pole, **k)


def squat(s):
    y, lean = lerp(.940, .490, s), lerp(4, 36, s ** .8)
    z = 0.
    for _ in range(3):
        b = Body(V(0, y, z), lean, 2, head=lean * .35)
        bar = b.at('chest', BAR_ON_BACK)
        z += .035 - bar[2]
    b = Body(V(0, y, z), lean, 2, head=lean * .35)
    bar = b.at('chest', BAR_ON_BACK)
    stance(b, .165, -.015, 22)
    both(b, bar + V(.34, 0, 0), IN, V(.35, -1, -.75), retract=14)
    return b, {'barbell': (np.eye(3), bar)}


def hinge(shoulder_yz, lean, spine=0.):
    """Pelvis position that puts the shoulders at a given height and depth."""
    b = Body(V(0, 0, 0), lean, spine)
    off = b.at('chest', SHOULDER)
    return V(0, shoulder_yz[0] - off[1], shoulder_yz[1] - off[2])


ARM_LEN = UPPER + FORE + .088


def deadlift(s):                      # s = 0 standing tall, 1 on the floor
    lean, spine = lerp(-1, 57, s), lerp(0, 5, s)
    bar = V(0, lerp(.795, .235, s), lerp(.105, .085, s))
    sh = (bar[1] + ARM_LEN * lerp(.972, .985, s), lerp(-.015, .070, s))
    b = Body(hinge(sh, lean, spine), lean, spine)
    stance(b, .105, -.035, 9)
    both(b, bar + V(.225, 0, 0), IN, V(.25, 0, -1))
    return b, {'barbell': (np.eye(3), bar)}


def row_(s):                          # s = 0 arms long, 1 bar to the belly
    lean, spine = lerp(52, 50, s), 6
    base = hinge((1.120, .170), 52, 6)
    b = Body(base, lean, spine)
    top = b.at('chest', V(0, 1.150, .128))
    bar = lerp(V(0, 1.120 - ARM_LEN * .965, .150), top, s) + V(0, 0, .035 * np.sin(np.pi * s))
    stance(b, .115, -.030, 9)
    both(b, bar + V(.265, 0, 0), IN, V(.42, .5, -1), retract=lerp(-6, 16, s))
    return b, {'barbell': (np.eye(3), bar)}


def press(s):                         # s = 0 on the collarbones, 1 locked out
    lean = lerp(-4, 0, s)
    b = Body(V(0, .948, 0), 0, lean, head=lerp(-9, 0, s))
    bar = lerp(V(0, 1.425, .112), V(0, 2.092, -.020), s) + V(0, 0, .035 * np.sin(np.pi * s))
    stance(b, .115, -.015, 10)
    both(b, bar + V(.250, 0, 0), IN, V(.45, -1, .30))
    return b, {'barbell': (np.eye(3), bar)}


BENCH_H = .45


def bench(s):                         # s = 0 locked out, 1 touching the chest
    b = Body(V(0, BENCH_H + .142, .22), -90, -4, head=-90)
    for q in 'LR':
        b.leg(q, V(.215, .085, .565), ry(16), V(.3, 1, .25))
    chest = b.at('chest', V(0, 1.300, .128))
    sh = b.at('chest', SHOULDER)
    bar = lerp(V(0, sh[1] + .580, sh[2] + .010), chest, s)
    both(b, bar + V(.360, 0, 0), IN, V(1, -.35, .75), retract=12)
    return b, {'barbell': (np.eye(3), bar), 'bench': (np.eye(3), V(0, 0, 0))}


def pullup(s):                        # s = 0 dead hang, 1 chin over the bar
    bar = V(0, 2.300, .060)
    y = lerp(1.188, 1.700, s)
    b = Body(V(0, y, lerp(.040, -.055, s)), lerp(2, -4, s), lerp(0, -12, s), head=lerp(-4, -14, s))
    for q in 'LR':
        b.leg(q, b.p['pelvis'] + V(.075, -.745, -.260), rx(38), V(.05, 0, 1))
    both(b, bar + V(.330, 0, 0), IN, V(1, -.55, .22), retract=lerp(0, 10, s))
    return b, {'pullup_bar': (np.eye(3), bar)}


def curl(s):                          # s = 0 arms long, 1 fully flexed
    b = Body(V(0, .948, 0), 0, lerp(0, -2, s), head=0)
    stance(b, .105, -.015, 9)
    a = np.radians(lerp(12, 132, s))
    eq = {}
    el = V(.212, 1.118, lerp(-.030, .000, s))
    fore = V(.10 * (1 - s) + .03, -np.cos(a), np.sin(a))
    g = el + unit(fore) * (FORE + .085)
    both(b, g, V(1, 0, lerp(.35, .0, s)), V(.14, -.3, -1))
    for q in 'LR':
        M = np.eye(3) if q == 'L' else MIR
        d = unit(V(1, 0, lerp(.35, 0, s)))
        eq['dumbbell_' + q] = (ry(np.degrees(np.arctan2(-(M @ d)[2], (M @ d)[0]))), M @ g)
    return b, eq


def split_squat(s):                   # s = 0 tall, 1 rear knee near the floor
    lean = lerp(2, 9, s)
    b = Body(V(0, lerp(.885, .555, s), lerp(.000, -.010, s)), lean, 0, head=2)
    b.leg('L', V(.095, .085, .290), ry(4), V(.08, 0, 1))
    a = lerp(30, 58, s)
    pivot = V(.095, .018, -.400)
    F = rx(a)
    ank = pivot - F @ (REST['toes_L'] - REST['foot_L'])
    b.leg('R', ank, F, V(.04, 0, 1), toes=np.eye(3))
    eq = {}
    for q in 'LR':
        M = np.eye(3) if q == 'L' else MIR
        sh = M @ b.place('hum_' + q)
        g = sh + V(.075, -ARM_LEN * .965, .012)
        b.arm(q, g, FWD, V(.25, 0, -1))
        eq['dumbbell_' + q] = (ry(-90), M @ g)
    return b, eq


def stand(s):                         # relaxed pose for the progress figure
    b = Body(V(0, .948, 0), 0, 0, head=0)
    stance(b, .110, -.015, 10)
    for q in 'LR':
        M = np.eye(3) if q == 'L' else MIR
        g = M @ b.place('hum_' + q) + V(.200, -ARM_LEN * .94, .040)
        b.arm(q, g, V(.25, 0, 1), V(.3, 0, -1))
    return b, {}


# id -> (pose function, seconds towards s=1, hold, seconds back, hold)
EXERCISES = {
    'back_squat': (squat, 1.6, .25, 1.2, .5),
    'deadlift': (deadlift, 1.6, .3, 1.3, .5),
    'bench_press': (bench, 1.5, .2, 1.1, .4),
    'overhead_press': (press, 1.1, .4, 1.5, .3),
    'pull_up': (pullup, 1.2, .35, 1.7, .35),
    'barbell_row': (row_, 1.0, .35, 1.4, .3),
    'dumbbell_curl': (curl, 1.1, .3, 1.6, .35),
    'split_squat': (split_squat, 1.4, .25, 1.1, .4),
    'stand': (stand, 1., 0, 1., 0),
}


def timeline(ex, fps=15):
    fn, a, h1, c, h2 = EXERCISES[ex]
    total = a + h1 + c + h2
    ts = np.linspace(0, total, int(round(total * fps)) + 1)
    k = np.interp(ts, [0, a, a + h1, a + h1 + c, total], [0, 1, 1, 0, 0])
    return ts, k * k * (3 - 2 * k)
