"""Original stylised skeleton. Metres, Y up, facing +Z, the figure's left is +X.

Only the left side is described; build.py mirrors it.
"""
import numpy as np
from sculpt import V, tube, ellipsoid, plate, union, moved, spline

# Joint name -> (parent, rest position). Left side names end in _L.
JOINTS = {
    'pelvis': (None, V(0, .95, 0)),
    'spine1': ('pelvis', V(0, 1.035, -.038)),
    'spine2': ('spine1', V(0, 1.115, -.030)),
    'chest': ('spine2', V(0, 1.205, -.042)),
    'neck': ('chest', V(0, 1.478, -.048)),
    'head': ('neck', V(0, 1.595, -.012)),
    'clav_L': ('chest', V(.02, 1.428, .038)),
    'scap_L': ('clav_L', V(.170, 1.452, -.030)),
}
ARM_REST = np.radians(40)
UPPER, FORE = .305, .252
GRIP = V(0, -.090, .028)          # bar centre in the hand frame
SHOULDER = V(.178, 1.415, -.022)
_c, _s = np.cos(ARM_REST), np.sin(ARM_REST)
ARM_FRAME = np.array([[_c, -_s, 0], [_s, _c, 0], [0, 0, 1.]])  # local -Y runs down the arm


def arm(x, y, z):
    """Arm-local (lateral, along, anterior) to rest world; y=0 shoulder, elbow at -UPPER."""
    return SHOULDER + ARM_FRAME @ V(x, y, z)


JOINTS.update({
    'humhalf_L': ('scap_L', SHOULDER), 'hum_L': ('scap_L', SHOULDER),
    'elbhalf_L': ('hum_L', arm(0, -UPPER, 0)), 'ulna_L': ('hum_L', arm(0, -UPPER, 0)),
    'radius_L': ('ulna_L', arm(.015, -UPPER - .017, .003)),
    'hand_L': ('radius_L', arm(0, -UPPER - FORE, 0)),
    'hiphalf_L': ('pelvis', V(.088, .925, 0)), 'thigh_L': ('pelvis', V(.088, .925, 0)),
    'kneehalf_L': ('thigh_L', V(.092, .498, 0)), 'shank_L': ('thigh_L', V(.092, .498, 0)),
    'foot_L': ('shank_L', V(.092, .085, -.015)), 'toes_L': ('foot_L', V(.098, .018, .118)),
})

# spine column centres, C1..C7 T1..T12 L1..L5
_col = spline([V(0, 1.592, -.014), V(0, 1.535, -.026), V(0, 1.484, -.046), V(0, 1.40, -.070),
               V(0, 1.31, -.078), V(0, 1.215, -.056), V(0, 1.13, -.034), V(0, 1.055, -.040)], 400)
_len = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(_col, axis=0), axis=1))])
_h = np.array([.0155] * 7 + list(np.linspace(.019, .025, 12)) + [.029, .030, .031, .031, .030])
_mid = np.cumsum(_h) - _h / 2
VERT = np.stack([np.interp(_mid / _h.sum() * _len[-1], _len, _col[:, k]) for k in range(3)], 1)
T = VERT[7:19]

_ry = V(1.10, 1.15, 1.22, 1.30, 1.37, 1.42, 1.45, 1.475)
_half = lambda y: np.interp(y, _ry, V(.118, .128, .136, .137, .124, .102, .080, .052))
_front = lambda y: np.interp(y, _ry, V(.080, .088, .092, .080, .062, .044, .034, .026))
_back = lambda y: np.interp(y, _ry, V(-.075, -.085, -.095, -.105, -.100, -.085, -.074, -.062))


def cage(theta, y, out=0.0):
    """Ribcage surface: theta 0 = spine, pi = sternum, on the left side."""
    b, f, a = _back(y) - out, _front(y) + out, _half(y) + out
    s, c = np.sin(theta), np.cos(theta)
    return V(a * np.sign(s) * abs(s) ** .85, y, (b + f) / 2 - (f - b) / 2 * np.sign(c) * abs(c) ** .9)


def rib_y(i, th):
    drop = [.035, .055, .072, .088, .100, .110, .116, .118, .116, .110, .070, .045][i]
    return T[i][1] + .004 - drop * (th / np.radians(150)) ** 1.15


def skull():
    p = [ellipsoid(V(0, 1.690, -.014), V(.071, .073, .088)),
         ellipsoid(V(0, 1.695, .022), V(.058, .058, .058)),
         ellipsoid(V(0, 1.640, -.045), V(.052, .036, .046)),
         ellipsoid(V(0, 1.628, .035), V(.036, .034, .040)),
         ellipsoid(V(0, 1.600, .058), V(.027, .020, .025))]
    cut = [tube([V(0, 1.622, .10), V(0, 1.606, .10)], [.006, .011])]
    for s in (1, -1):
        m = lambda x, y, z: V(s * x, y, z)
        p += [tube([m(.004, 1.661, .079), m(.030, 1.667, .074), m(.051, 1.655, .052)], .0075),
              tube([m(.051, 1.655, .052), m(.052, 1.636, .050), m(.046, 1.620, .056)], .0065),
              tube([m(.026, 1.612, .068), m(.046, 1.618, .058), m(.062, 1.626, .030),
                    m(.066, 1.632, .002)], [.009, .0085, .0055, .005]),
              tube([m(.010, 1.655, .078), m(.012, 1.632, .080), m(.022, 1.612, .072)], .005),
              tube([m(.052, 1.618, -.022), m(.050, 1.598, -.018)], [.012, .006])]
        cut += [ellipsoid(m(.030, 1.640, .080), V(.0185, .0165, .026)),
                ellipsoid(m(.062, 1.645, .030), V(.010, .022, .020))]
    p.append(tube([V(0, 1.655, .080), V(0, 1.634, .091)], [.006, .0045]))
    return union(p, .008, cut, .004)


def _arch(y, n, w, z0, depth):
    a = np.linspace(-1.25, 1.25, n)
    return [V(w * np.sin(t), y, z0 + depth * np.cos(t)) for t in a]


def teeth():
    p = [tube([q + V(0, .006, 0), q + V(0, -.004, 0)], .0034)
         for q in _arch(1.578, 12, .0245, .046, .035)]
    p += [tube([q + V(0, -.006, 0), q + V(0, .003, 0)], .0031)
          for q in _arch(1.5665, 12, .0235, .044, .034)]
    return union(p, .0008)


def mandible():
    p = []
    for s in (1, -1):
        m = lambda x, y, z: V(s * x, y, z)
        for dy, r in ((0, .0075), (.011, .006)):
            p.append(tube([m(.049, 1.572 + dy, .002), m(.042, 1.554 + dy, .034),
                           m(.024, 1.546 + dy, .064), m(0, 1.544 + dy, .074)], r))
        p += [tube([m(.054, 1.622, .000), m(.052, 1.600, -.004), m(.049, 1.572, .002)],
                   [.006, .007, .009], squash=(V(1, 0, 0), 1.5)),
              tube([m(.050, 1.615, .020), m(.049, 1.590, .012), m(.048, 1.568, .010)],
                   [.004, .009, .010], squash=(V(1, 0, 0), 1.6))]
    return union(p, .006)


def vertebra(i):
    c = VERT[i]
    up = VERT[max(i - 1, 0)] - VERT[min(i + 1, 23)]
    up = up / np.linalg.norm(up)
    x = V(1, 0, 0)
    fw = np.cross(x, up)
    R = np.stack([x, up, fw], 1)
    h = _h[i]
    if i < 7:
        r, sp, drop, tr = .0095, .024 if i < 6 else .034, -.006, .021
    elif i < 19:
        r, sp, drop, tr = np.interp(i, [7, 18], [.0125, .018]), .040, -.022, .030
    else:
        r, sp, drop, tr = .0215, .044, -.005, .038
    if i in (16, 17, 18):
        drop, tr = -.012, .024
    e = h / 2 - .0052
    q = [tube([V(0, -e, 0), V(0, 0, 0), V(0, e, 0)], [r, r * .86, r], squash=(V(0, 1, 0), 2.6)),
         tube([V(0, 0, -r - .010), V(0, drop * .5, -r - sp * .55), V(0, drop, -r - sp)],
              [.0062, .0045, .0052], squash=(x, 1.35))]
    for s in (1, -1):
        q += [tube([V(s * r * .7, .002, -r * .7), V(s * (r * .6 + .005), .002, -r - .006),
                    V(0, 0, -r - .012)], .0042),
              tube([V(s * (r * .6 + .004), .002, -r - .004), V(s * tr, .004, -r - .010)],
                   [.0048, .0046]),
              tube([V(s * .011, h * .45, -r - .006), V(s * .012, -h * .5, -r - .009)], .0045)]
    return moved(union(q, .004), R, c)


def rib(i):
    end = np.radians([150, 148, 146, 144, 143, 141, 138, 132, 126, 119, 95, 68][i])
    ths = np.linspace(np.radians(9), end, 12)
    P = [cage(t, rib_y(i, t)) for t in ths]
    P[0] = T[i] + V(.014, .003, -.012)
    n = len(P)
    r = np.full(n, .0068)
    r[0], r[-1] = .0050, .0072
    q = [tube(P, r, squash=(V(1, 0, .4), 1.25))]
    e = P[-1]
    if i < 7:
        s = V(.014, [1.412, 1.390, 1.362, 1.334, 1.306, 1.282, 1.264][i], 0)
        s[2] = _front(s[1]) + .001
        mid = (e + s) / 2 + V(.004, -.012 if i > 3 else 0, .006)
        q.append(tube([e, mid, s], [.0068, .0062, .0056]))
    elif i < 10:
        # costal margin: join the cartilage above
        t = np.radians([146, 139, 131][i - 7])
        y = [1.232, 1.196, 1.162][i - 7]
        q.append(tube([e, cage(t, y - .006), cage(t + .22, y + .022)], [.0066, .0058, .0045]))
    return union(q, .004)


def sternum():
    z = lambda y: _front(y) + .002
    P = [V(0, y, z(y)) for y in (1.424, 1.405, 1.385, 1.34, 1.29, 1.262, 1.236)]
    return union([tube(P, [.021, .0225, .0135, .0155, .018, .011, .004], squash=(V(0, 0, 1), 2.4))], .003)


def sacrum():
    rows = [[V(-w, y, z - .012 * 1), V(0, y, z), V(w, y, z - .012)] for w, y, z in
            ((.046, 1.034, -.046), (.043, 1.005, -.062), (.030, .970, -.078), (.016, .938, -.080),
             (.007, .915, -.068))]
    cut = [tube([V(s * x, y, z + .03), V(s * x, y, z - .04)], .0036) for s in (1, -1)
           for x, y, z in ((.021, 1.010, -.062), (.018, .988, -.070), (.014, .967, -.078))]
    crest = tube([V(0, 1.03, -.068), V(0, .99, -.086), V(0, .95, -.092)], [.006, .006, .004])
    return union([plate(rows, .0105), ellipsoid(V(0, 1.036, -.042), V(.026, .010, .018)), crest], .006, cut)


def hip():
    crest = [V(.118, .998, .052), V(.140, 1.030, .030), V(.146, 1.052, -.010),
             V(.112, 1.058, -.056), V(.052, 1.030, -.088)]
    mid = [V(.110, .980, .044), V(.119, 1.002, .024), V(.118, 1.012, -.010),
           V(.092, 1.012, -.045), V(.054, 1.000, -.076)]
    low = [V(.098, .955, .034), V(.096, .957, .020), V(.092, .957, .000),
           V(.080, .962, -.022), V(.062, .975, -.050)]
    p = [plate([crest, mid, low], .0045),
         tube(crest, [.0085, .0075, .008, .0075, .010]),
         ellipsoid(V(.082, .930, .000), V(.031, .033, .031)),
         tube([V(.080, .925, -.022), V(.068, .890, -.036), V(.058, .858, -.026)], [.014, .013, .0165]),
         tube([V(.058, .856, -.018), V(.038, .868, .012), V(.014, .895, .040)], [.011, .0075, .009]),
         tube([V(.080, .940, .020), V(.050, .938, .042), V(.013, .918, .050)], [.013, .0095, .011]),
         tube([V(.013, .922, .049), V(.010, .894, .040)], .0095)]
    return union(p, .010, [ellipsoid(V(.092, .925, 0), V(.0255, .0255, .0255))], .003)


def clavicle():
    return union([tube([V(.020, 1.428, .040), V(.060, 1.436, .042), V(.105, 1.450, .018),
                        V(.140, 1.458, -.008), V(.170, 1.456, -.024)],
                       [.0105, .0070, .0062, .0070, .0082]),
                  ellipsoid(V(.022, 1.428, .039), V(.010, .012, .011))], .004)


def scapula():
    sup, inf = V(.072, 1.435, -.098), V(.092, 1.272, -.124)
    gl = V(.158, 1.412, -.030)
    med = [sup, V(.066, 1.395, -.112), V(.074, 1.33, -.122), inf]
    mid = [V(.105, 1.432, -.078), V(.100, 1.395, -.095), V(.100, 1.34, -.112), V(.097, 1.274, -.122)]
    lat = [V(.146, 1.424, -.044), V(.148, 1.400, -.045), V(.128, 1.345, -.088), V(.104, 1.276, -.119)]
    p = [plate([med, mid, lat], .0032), tube(med, .0048),
         tube([gl + V(-.010, -.012, -.008), V(.130, 1.345, -.087), inf], [.009, .0062, .0072]),
         tube([sup, V(.112, 1.434, -.074), V(.140, 1.425, -.048)], .004),
         tube([V(.068, 1.402, -.114), V(.105, 1.418, -.112), V(.145, 1.440, -.092),
               V(.178, 1.453, -.058), V(.184, 1.452, -.030)], [.004, .0062, .0070, .0095, .0085],
              squash=(V(0, 1, .3), 1.3)),
         tube([V(.110, 1.408, -.092), V(.140, 1.424, -.072), V(.160, 1.440, -.070)], [.003, .005, .004]),
         ellipsoid(gl, V(.009, .021, .015)),
         tube([V(.146, 1.424, -.032), V(.142, 1.440, -.012), V(.152, 1.432, .012)], [.009, .008, .0068])]
    return union(p, .007)


def humerus():
    L = UPPER
    q = [ellipsoid(V(-.003, .001, -.002), V(.0225, .0225, .0225)),
         ellipsoid(V(.017, -.006, .004), V(.013, .018, .016)),
         tube([V(.004, -.016, 0), V(.004, -.06, 0), V(.001, -L * .5, .003), V(0, -L + .055, .002),
               V(0, -L + .022, 0)], [.0195, .0130, .0108, .0115, .0135]),
         tube([V(-.029, -L + .016, -.004), V(-.012, -L + .002, 0), V(.020, -L + .004, .003)],
              [.008, .0115, .0115]),
         tube([V(-.028, -L + .018, -.003), V(-.010, -L + .060, 0)], [.007, .004]),
         tube([V(.026, -L + .018, 0), V(.010, -L + .065, 0)], [.007, .004])]
    cut = [ellipsoid(V(-.004, -L + .020, -.016), V(.010, .012, .009))]
    return union(q, .010, cut)


# Forearm and hand live in a frame whose origin is the elbow.
def ulna():
    F = FORE
    return union([tube([V(-.007, .014, -.015), V(-.008, -.010, -.013), V(-.010, -.05, -.006),
                        V(-.013, -F * .55, -.004), V(-.016, -F + .022, -.004), V(-.017, -F + .010, -.005)],
                       [.0105, .0115, .0088, .0068, .0062, .0088]),
                  tube([V(-.008, -.014, -.002), V(-.008, -.022, .010)], [.009, .006])], .006,
                 [ellipsoid(V(-.006, .001, .003), V(.020, .0125, .0125))])


def radius():
    F = FORE
    return union([tube([V(.015, -.014, .003), V(.0145, -.019, .003)], .0112),
                  tube([V(.014, -.020, .003), V(.011, -.045, .003), V(.018, -F * .45, .002),
                        V(.013, -F * .8, .001), V(.007, -F + .013, 0)],
                       [.0075, .0082, .0076, .0092, .0150]),
                  tube([V(.018, -F + .016, 0), V(.021, -F + .002, 0)], [.008, .0055])], .006)


def hand():
    """Closed fist around a bar along local X; origin at the wrist."""
    p = [ellipsoid(V(*c), V(.0085, .008, .008)) for c in
         ((.013, -.008, .001), (-.001, -.007, 0), (-.013, -.009, .001), (.019, -.022, .003),
          (.007, -.022, 0), (-.005, -.022, 0), (-.017, -.022, .001))]
    cy, cz, R = GRIP[1], GRIP[2], .0265
    at = lambda x, a: V(x, cy - R * np.sin(a), cz - R * np.cos(a))
    seg = lambda a, b, r: tube([a, a * .75 + b * .25, a * .25 + b * .75, b], [r, r * .72, r * .68, r * .92])
    for x0, x, k in ((.015, .030, .97), (.004, .010, 1.03), (-.007, -.010, 1.0), (-.017, -.029, .92)):
        kn = at(x, np.radians(-4)) + V(0, .004 * (1 - k) * 10, -.001)
        p.append(seg(V(x0, -.031, 0), kn, .0078))
        a = [np.radians(q * k) for q in (6, 92, 158, 208)]
        for q0, q1, r in zip(a[:-1], a[1:], (.0070, .0060, .0052)):
            p.append(seg(at(x, q0), at(x, q1), r))
    th = [V(.022, -.026, .008), V(.044, -.056, .022), V(.047, -.082, .044), V(.030, -.092, .063)]
    for a, b, r in zip(th[:-1], th[1:], (.0082, .0072, .0062)):
        p.append(seg(a, b, r))
    return union(p, .0016)


def femur():
    P = V(.088, .925, 0)
    q = [ellipsoid(P, V(.0235, .0235, .0235)),
         tube([P, V(.108, .910, -.002), V(.128, .893, -.006)], [.0165, .0140, .017]),
         tube([V(.136, .912, -.010), V(.137, .885, -.008)], [.0125, .0155]),
         ellipsoid(V(.110, .862, -.018), V(.011, .013, .010)),
         tube([V(.128, .885, -.006), V(.125, .82, .004), V(.112, .70, .012), V(.100, .58, .006),
               V(.094, .535, .001)], [.0195, .0150, .0138, .0155, .0215]),
         tube([V(.0695, .508, .012), V(.069, .500, -.008), V(.071, .507, -.024)], [.0185, .0200, .0170]),
         tube([V(.1165, .508, .014), V(.117, .501, -.008), V(.115, .507, -.024)], [.0185, .0195, .0170])]
    return union(q, .012)


def patella():
    return union([ellipsoid(V(.093, .512, .043), V(.0205, .0225, .0105)),
                  ellipsoid(V(.093, .496, .041), V(.009, .012, .007))], .006)


def shank():
    tib = union([tube([V(.070, .466, -.006), V(.093, .465, -.004), V(.116, .466, -.008)], [.0165, .0185, .0165]),
                 tube([V(.092, .458, -.002), V(.092, .425, .006), V(.090, .33, .004), V(.090, .20, -.002),
                       V(.090, .125, -.010), V(.088, .108, -.013)],
                      [.0260, .0175, .0142, .0118, .0145, .0190]),
                 ellipsoid(V(.093, .432, .019), V(.010, .016, .009)),
                 tube([V(.072, .112, -.012), V(.069, .090, -.012)], [.0105, .0075])], .010)
    fib = union([tube([V(.127, .447, -.022), V(.128, .425, -.021), V(.126, .30, -.022), V(.118, .15, -.020),
                       V(.1155, .098, -.018), V(.115, .080, -.018)], [.0105, .0062, .0060, .0062, .0100, .0065])], .004)
    return union([tib, fib], .0015)


def foot():
    seg = lambda a, b, r: tube([a, a * .7 + b * .3, a * .3 + b * .7, b], [r, r * .68, r * .62, r * .9])
    p = [ellipsoid(V(.092, .070, -.008), V(.020, .017, .026)),
         tube([V(.090, .030, -.066), V(.094, .034, -.040), V(.104, .036, -.006), V(.108, .034, .012)],
              [.0215, .0185, .0155, .0125]),
         ellipsoid(V(.082, .055, .022), V(.018, .014, .0105)), ellipsoid(V(.114, .036, .028), V(.012, .011, .015)),
         ellipsoid(V(.076, .047, .042), V(.0105, .012, .012)), ellipsoid(V(.090, .048, .042), V(.0085, .011, .011)),
         ellipsoid(V(.103, .044, .042), V(.0085, .010, .011))]
    base = [V(.074, .043, .054), V(.089, .046, .054), V(.101, .042, .054), V(.113, .035, .046), V(.124, .029, .038)]
    for i, b in enumerate(base):
        p.append(seg(b, TOE[i], .0105 if i == 0 else .0076))
    return union(p, .0022)


TOE = [V(.071, .017, .124), V(.088, .016, .128), V(.104, .015, .122), V(.119, .014, .112), V(.133, .013, .100)]


def toes():
    p = []
    for i, a in enumerate(TOE):
        d = V([.0, .001, .003, .005, .007][i], 0, 1)
        L = [.030, .026, .023, .020, .017][i]
        r = .0092 if i == 0 else .0062
        b = a + d * L + V(0, .001, 0)
        c = b + d * (.024 if i == 0 else L * .75) - V(0, .005 if i else .004, 0)
        p += [tube([a + d * .006, (a + b) / 2, b], [r, r * .7, r * .85]),
              tube([b + d * .003, c], [r * .85, r * .75])]
    return union(p, .0015)


def parts():
    """name, sdf, joint, triangle budget, mirrored?"""
    out = [('skull', skull(), 'head', 5200, False), ('mandible', mandible(), 'head', 1500, False),
           ('teeth', teeth(), 'head', 1500, False), ('sternum', sternum(), 'chest', 600, False),
           ('sacrum', sacrum(), 'pelvis', 1400, False)]
    for i in range(24):
        y = VERT[i][1]
        j = ('neck' if i < 7 else 'chest' if i < 19 else 'spine2' if i < 22 else 'spine1')
        out.append((f'v{i}', vertebra(i), 'head' if i == 0 else j, 520, False))
    out += [(f'rib{i}', rib(i), 'chest', 560, True) for i in range(12)]
    elbow = arm(0, -UPPER, 0)
    wrist = arm(0, -UPPER - FORE, 0)
    out += [('hip', hip(), 'pelvis', 2600, True), ('clavicle', clavicle(), 'clav_L', 500, True),
            ('scapula', scapula(), 'scap_L', 1900, True),
            ('humerus', moved(humerus(), ARM_FRAME, SHOULDER), 'hum_L', 1300, True),
            ('ulna', moved(ulna(), ARM_FRAME, elbow), 'ulna_L', 700, True),
            ('radius', moved(radius(), ARM_FRAME, elbow), 'radius_L', 700, True),
            ('hand', moved(hand(), ARM_FRAME, wrist), 'hand_L', 4200, True),
            ('femur', femur(), 'thigh_L', 1700, True), ('patella', patella(), 'kneehalf_L', 260, True),
            ('shank', shank(), 'shank_L', 1700, True), ('foot', foot(), 'foot_L', 2400, True),
            ('toes', toes(), 'toes_L', 1100, True)]
    return out
