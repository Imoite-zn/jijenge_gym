"""Muscles as fibre sheets running origin -> insertion (left side only)."""
import numpy as np
from sculpt import V, muscle, row, belly
from bones import arm, cage, UPPER, FORE, ARM_FRAME, SHOULDER, _front

J = lambda **k: {({'chest': 'chest', 'pelvis': 'pelvis', 'neck': 'neck', 'head': 'head',
                   'spine1': 'spine1', 'spine2': 'spine2'}.get(n, n + '_L')): w for n, w in k.items()}
CH, PE, HD, NK = J(chest=1), J(pelvis=1), J(head=1), J(neck=1)
SC, CL, HH, HU = J(scap=1), J(clav=1), J(humhalf=1), J(hum=1)
EH, UL, RA, HN = J(elbhalf=1), J(ulna=1), J(radius=1), J(hand=1)
PH, TH, KH, SH, FT = J(hiphalf=1), J(thigh=1), J(kneehalf=1), J(shank=1), J(foot=1)
rad = np.radians


def mix(a, b, t):
    return {k: a.get(k, 0) * (1 - t) + b.get(k, 0) * t for k in {*a, *b}}


def trunk(y):
    """Smooth torso weights by height."""
    ks = [(.985, PE), (1.065, J(spine1=1)), (1.150, J(spine2=1)), (1.235, CH), (1.45, CH), (1.52, NK), (1.60, HD)]
    if y <= ks[0][0]:
        return PE
    for (y0, a), (y1, b) in zip(ks, ks[1:]):
        if y <= y1:
            return mix(a, b, (y - y0) / (y1 - y0))
    return HD


from_axis = lambda p: V(p[0], 0, p[2] + .02)
front = lambda p: V(p[0] * .5, 0, 1)
back = lambda p: V(p[0] * .4, 0, -1)


def from_arm(p):
    q = ARM_FRAME.T @ (p - SHOULDER)
    return ARM_FRAME @ V(q[0], 0, q[2])


def from_leg(x, z):
    return lambda p: V(p[0] - x, 0, p[2] - z)


def ring(y, r, deg):
    a = rad(deg)
    return arm(r * np.sin(a), y, r * np.cos(a))


A = lambda x, d, z: arm(x, -UPPER - d, z)      # d metres below the elbow
AX = ARM_FRAME @ V(1, 0, 0)                     # lateral across the arm
E = UPPER


def trunk_row(pts, t):
    return row(pts, [trunk(p[1]) for p in pts], t)


def build(joints):
    out = []

    def add(name, rows, outward, **k):
        out.append((name, muscle(rows, outward, joints, **k)))

    # ---- chest
    up = [cage(rad(d), y, .006) for d, y in ((172, 1.405), (174, 1.36), (174, 1.31), (168, 1.27), (152, 1.245))]
    add('pectorals', [
        row([V(.085, 1.446, .038), V(.03, 1.425, .050)] + up, [CL, CL, CH, CH, CH, CH, CH], .003),
        row([V(.112, 1.436, .038)] + [cage(rad(d), y, .012) for d, y in
             ((146, 1.41), (143, 1.375), (142, 1.335), (138, 1.295), (128, 1.262))], mix(CH, HH, .12), .017),
        row([V(.148, 1.418, .030), V(.150, 1.40, .034), V(.150, 1.375, .036), V(.148, 1.35, .030),
             V(.146, 1.332, .020)], mix(mix(CH, SC, .3), HH, .55), .016),
        row([ring(-.105, .017, 25), ring(-.085, .018, 22), ring(-.062, .020, 20)], HU, .002)],
        front, nu=20, nv=26, tendon=(.05, .07))
    add('serratus', [
        row([cage(rad(d), y, .007) for d, y in ((104, 1.345), (112, 1.30), (112, 1.255), (100, 1.205))], CH, .003),
        row([cage(rad(d), y, .009) for d, y in ((80, 1.36), (84, 1.31), (84, 1.265), (78, 1.225))], CH, .006),
        row([cage(rad(d), y, .010) for d, y in ((52, 1.37), (54, 1.33), (56, 1.29), (58, 1.25))],
            mix(CH, SC, .5), .003)], from_axis, nu=16, nv=12)

    # ---- shoulder cap
    tub = lambda d: ring(-.142, .0135, d)
    for name, o, angs, wo in (
            ('front_delts', [V(.100, 1.455, .022), V(.135, 1.466, -.002), V(.172, 1.466, -.018)], (-20, 18, 52), CL),
            ('side_delts', [V(.176, 1.466, -.018), V(.192, 1.460, -.036), V(.186, 1.462, -.062)], (54, 90, 128), SC),
            ('rear_delts', [V(.180, 1.460, -.068), V(.140, 1.444, -.096), V(.095, 1.418, -.118)], (130, 165, 200), SC)):
        add(name, [row(o, wo, .004),
                   row([ring(-.012 - .010 * (name != 'side_delts'), .038, a) for a in angs], mix(SC, HH, .75), .014),
                   row([ring(-.075, .029, a * .8 + 18) for a in angs], HU, .013),
                   row([tub(a * .45 + 48) for a in angs], HU, .002)], from_arm, tendon=(.04, .07))

    # ---- back
    add('upper_traps', [
        row([V(.006, 1.628, -.088), V(.005, 1.565, -.068), V(.005, 1.495, -.096)], [HD, NK, CH], .003),
        row([V(.040, 1.565, -.060), V(.056, 1.518, -.062), V(.066, 1.478, -.090)],
            [mix(NK, HD, .4), mix(NK, CL, .4), mix(CH, SC, .4)], .012),
        row([V(.125, 1.466, .000), V(.165, 1.470, -.036), V(.150, 1.456, -.092)], [CL, SC, SC], .004)],
        lambda p: V(p[0] * .6, .5, p[2] + .03), nu=16)
    add('mid_traps', [
        row([V(.004, 1.492, -.099), V(.004, 1.42, -.129), V(.004, 1.33, -.140), V(.004, 1.235, -.118)], CH, .003),
        row([V(.066, 1.470, -.104), V(.058, 1.41, -.130), V(.048, 1.355, -.138), V(.034, 1.30, -.134)],
            mix(CH, SC, .35), .009),
        row([V(.150, 1.450, -.096), V(.115, 1.430, -.118), V(.090, 1.414, -.122), V(.074, 1.402, -.122)], SC, .003)],
        back, nu=18)
    add('lats', [
        row([V(.006, 1.335, -.136), V(.006, 1.21, -.112), V(.010, 1.10, -.096), V(.066, 1.060, -.086)],
            [CH, trunk(1.21), trunk(1.10), PE], .003),
        row([V(.080, 1.318, -.138), V(.088, 1.245, -.122), V(.100, 1.18, -.106), V(.114, 1.135, -.078)],
            [CH, CH, trunk(1.19), trunk(1.16)], .010),
        row([V(.128, 1.325, -.116), V(.144, 1.285, -.090), V(.150, 1.255, -.062), V(.149, 1.235, -.036)],
            mix(CH, SC, .12), .014),
        row([V(.166, 1.362, -.062), V(.170, 1.352, -.050), V(.172, 1.346, -.038), V(.172, 1.342, -.026)],
            mix(mix(CH, SC, .35), HH, .5), .012),
        row([ring(-.050, .015, -20), ring(-.065, .014, -20), ring(-.080, .013, -20)], HU, .002)],
        from_axis, nu=20, nv=30)
    add('rotator_cuff', [
        row([V(.072, 1.392, -.119), V(.078, 1.345, -.128), V(.089, 1.30, -.130)], SC, .003),
        row([V(.112, 1.405, -.112), V(.114, 1.378, -.114), V(.114, 1.345, -.112)], SC, .012),
        row([ring(.004, .027, 130), ring(-.008, .027, 135), ring(-.020, .025, 140)], mix(HU, HH, .3), .003)], back)
    add('rotator_cuff', [
        row([V(.086, 1.300, -.132), V(.096, 1.276, -.130)], SC, .004),
        row([V(.128, 1.348, -.104), V(.134, 1.322, -.096)], mix(SC, HH, .2), .011),
        row([ring(-.055, .013, -60), ring(-.080, .012, -60)], HU, .002)], back, nu=8, nv=16)
    er = [(.945, -.094, .016, .003), (1.00, -.096, .022, .010), (1.07, -.086, .024, .017), (1.15, -.088, .025, .017),
          (1.23, -.112, .025, .012), (1.32, -.129, .022, .010), (1.41, -.120, .018, .008), (1.49, -.088, .013, .007),
          (1.56, -.056, .010, .005)]
    add('erectors', [belly(V(.012 + w, y, z + .006), V(w, 0, 0), trunk(y), t) for y, z, w, t in er], back, nu=9, nv=34)

    # ---- trunk front
    zf = lambda y: np.interp(y, [.90, .95, 1.0, 1.08, 1.16, 1.24], [.052, .066, .078, .088, .094, .096])
    for y0, y1 in ((1.268, 1.205), (1.200, 1.142), (1.137, 1.080), (1.075, .905)):
        n = 3 if y0 > 1.1 else 5
        ys = np.linspace(y0, y1, n)
        x1 = lambda y: np.interp(y, [.905, 1.0, 1.1, 1.25], [.024, .046, .058, .062])
        add('abs', [trunk_row([V(.005, y, zf(y)), V(.5 * x1(y), y, zf(y) + .002), V(x1(y), y, zf(y) - .010)],
                              .004 if k in (0, n - 1) else .013) for k, y in enumerate(ys)],
            front, nu=8, nv=5 * n - 5, tendon=(0, 0) if y0 > 1.1 else (0, .06))
    add('obliques', [
        trunk_row([cage(rad(d), y, .008) for d, y in ((136, 1.262), (112, 1.235), (88, 1.195), (64, 1.150))], .003),
        trunk_row([V(.092, 1.185, .074), V(.126, 1.155, .038), V(.138, 1.125, -.005), V(.128, 1.10, -.048)], .009),
        trunk_row([V(.070, 1.090, .080), V(.114, 1.070, .052), V(.140, 1.075, .010), V(.140, 1.075, -.030)], .010),
        trunk_row([V(.050, .985, .072), V(.112, 1.005, .060), V(.142, 1.040, .028), V(.150, 1.060, -.012)], .003)],
        from_axis, nu=18, nv=18, tendon=(.03, .05))
    add('neck', [belly(V(.053, 1.606, -.020), V(-.003, 0, .010), HD, .004),
                 belly(V(.040, 1.520, .012), V(-.007, 0, .008), mix(NK, CH, .2), .008),
                 belly(V(.018, 1.436, .046), V(-.010, 0, .002), CH, .003)], lambda p: V(1, 0, .8), nu=8, nv=14)

    # ---- arm
    for dx, o in ((.0115, arm(.010, .012, .018)), (-.0105, arm(-.016, .012, .020))):
        add('biceps', [belly(o, AX * .004, mix(SC, HH, .5), .003),
                       belly(arm(dx * .9, -.075, .021), AX * .009, HU, .010),
                       belly(arm(dx, -.165, .026), AX * .0135, HU, .020),
                       belly(arm(dx * .7, -.235, .023), AX * .009, HU, .012),
                       belly(arm(.002, -.285, .020), AX * .004, mix(HU, EH, .6), .004),
                       belly(A(.010, .042, .012), AX * .003, RA, .003)],
            lambda p: V(0, 0, 1), nu=8, nv=26, tendon=(.10, .20))
    add('brachialis', [belly(arm(.006, -.135, .012), AX * .012, HU, .003),
                       belly(arm(.004, -.215, .014), AX * .026, HU, .011),
                       belly(arm(.000, -.275, .013), AX * .021, mix(HU, EH, .4), .009),
                       belly(A(-.007, .030, .008), AX * .006, UL, .003)], lambda p: V(0, 0, 1), nu=9, nv=16)
    add('triceps', [belly(arm(-.014, -.028, -.012), AX * .005, SC, .004),
                    belly(arm(-.014, -.090, -.018), AX * .012, mix(HU, HH, .3), .014),
                    belly(arm(-.012, -.160, -.018), AX * .015, HU, .020),
                    belly(arm(-.006, -.235, -.018), AX * .010, HU, .009),
                    belly(A(-.006, -.010, -.024), AX * .006, UL, .003)], lambda p: V(0, 0, -1), nu=9, nv=22,
        tendon=(.05, .22))
    add('triceps', [belly(arm(.012, -.055, -.010), AX * .005, HU, .003),
                    belly(arm(.014, -.120, -.017), AX * .013, HU, .017),
                    belly(arm(.013, -.180, -.017), AX * .014, HU, .016),
                    belly(arm(.005, -.245, -.019), AX * .009, HU, .008),
                    belly(A(-.004, -.010, -.024), AX * .006, UL, .003)],
        lambda p: ARM_FRAME @ V(.4, 0, -1), nu=9, nv=20, tendon=(.05, .22))
    F, half = FORE, mix(UL, RA, .5)
    add('forearms', [belly(arm(.024, -E + .062, .003), AX * .004, HU, .004),
                     belly(A(.026, .010, .012), AX * .009, mix(EH, UL, .5), .012),
                     belly(A(.024, .075, .014), AX * .011, half, .012),
                     belly(A(.022, .150, .008), AX * .006, RA, .005),
                     belly(A(.020, F - .014, .004), AX * .003, RA, .003)],
        lambda p: ARM_FRAME @ V(.5, 0, 1), nu=8, nv=22, tendon=(.03, .30))
    add('forearms', [belly(arm(-.027, -E + .020, .002), AX * .005, HU, .004),
                     belly(A(-.016, .045, .012), AX * .017, UL, .016),
                     belly(A(-.009, .110, .011), AX * .017, half, .013),
                     belly(A(-.003, .190, .010), AX * .012, RA, .006),
                     belly(A(-.001, F + .004, .012), AX * .011, mix(RA, HN, .5), .003)],
        lambda p: V(0, 0, 1), nu=9, nv=22, tendon=(.04, .26))
    add('forearms', [belly(arm(.026, -E + .014, -.004), AX * .005, HU, .004),
                     belly(A(.012, .045, -.012), AX * .016, UL, .014),
                     belly(A(.005, .110, -.010), AX * .017, half, .012),
                     belly(A(.001, .190, -.008), AX * .012, RA, .005),
                     belly(A(.000, F + .004, -.010), AX * .012, mix(RA, HN, .5), .003)],
        lambda p: V(0, 0, -1), nu=9, nv=22, tendon=(.04, .26))

    # ---- hip
    gl = lambda p: V(p[0] - .06, 0, p[2] + .02)
    add('glutes', [
        row([V(.074, 1.052, -.088), V(.030, .990, -.094), V(.012, .920, -.088)], PE, .004),
        row([V(.118, .985, -.086), V(.088, .930, -.104), V(.052, .872, -.092)], mix(PE, PH, .45), .032),
        row([V(.150, .925, -.044), V(.134, .880, -.066), V(.108, .835, -.062)], mix(PH, TH, .5), .024),
        row([V(.150, .872, -.004), V(.144, .835, -.008), V(.132, .785, -.010)], TH, .003)], gl, nu=20, nv=24,
        tendon=(.05, .10))
    add('glute_med', [
        row([V(.124, 1.012, .046), V(.153, 1.052, -.008), V(.116, 1.064, -.058)], PE, .003),
        row([V(.140, .968, .028), V(.157, .980, -.014), V(.138, .980, -.050)], mix(PE, PH, .35), .012),
        row([V(.149, .916, .003), V(.151, .912, -.008), V(.147, .914, -.020)], mix(PH, TH, .7), .003)],
        lambda p: V(1, 0, p[2] * 4), nu=14, nv=14)
    add('adductors', [
        row([V(.018, .920, .046), V(.018, .888, .032), V(.046, .862, -.008)], PE, .004),
        row([V(.064, .845, .030), V(.050, .800, .014), V(.052, .765, -.012)], mix(PH, TH, .5), .017),
        row([V(.094, .765, .016), V(.076, .690, .008), V(.064, .625, -.006)], TH, .012),
        row([V(.108, .740, .008), V(.096, .640, .003), V(.068, .530, -.004)], TH, .002)],
        lambda p: V(-1, 0, .35), nu=16, nv=20)

    # ---- thigh
    X = V(1, 0, 0)
    leg = from_leg(.112, .005)
    add('quads', [belly(V(.100, .962, .042), X * .006, PE, .004),
                  belly(V(.113, .865, .038), X * .017, mix(PH, TH, .6), .015),
                  belly(V(.110, .740, .040), X * .025, TH, .024),
                  belly(V(.101, .615, .036), X * .016, TH, .014),
                  belly(V(.093, .526, .045), X * .012, KH, .004)], lambda p: V(0, 0, 1), nu=11, nv=28,
        tendon=(.06, .20))
    add('quads', [row([V(.128, .895, .012), V(.148, .885, -.004), V(.140, .870, -.022)], TH, .003),
                  row([V(.128, .745, .038), V(.150, .740, .010), V(.136, .730, -.022)], TH, .018),
                  row([V(.114, .615, .034), V(.131, .610, .014), V(.123, .600, -.014)], TH, .014),
                  row([V(.103, .526, .043), V(.111, .520, .038), V(.114, .512, .032)], KH, .003)], leg, nu=14, nv=24,
        tendon=(.05, .13))
    add('quads', [row([V(.108, .830, .020), V(.100, .820, .012)], TH, .003),
                  row([V(.098, .700, .036), V(.082, .690, .014)], TH, .014),
                  row([V(.086, .590, .040), V(.064, .580, .012)], TH, .019),
                  row([V(.085, .522, .044), V(.071, .508, .034)], KH, .004)], leg, nu=11, nv=24, tendon=(.05, .08))
    ham = lambda p: V(0, 0, -1)
    add('hamstrings', [belly(V(.062, .862, -.040), X * .007, PE, .005),
                       belly(V(.090, .770, -.034), X * .017, mix(TH, PH, .3), .020),
                       belly(V(.114, .665, -.030), X * .020, TH, .023),
                       belly(V(.126, .560, -.034), X * .012, TH, .014),
                       belly(V(.131, .490, -.034), X * .006, KH, .006),
                       belly(V(.129, .438, -.026), X * .004, SH, .003)], ham, nu=9, nv=30, tendon=(.05, .16))
    add('hamstrings', [belly(V(.054, .860, -.040), X * .007, PE, .005),
                       belly(V(.066, .770, -.036), X * .018, mix(TH, PH, .3), .020),
                       belly(V(.072, .665, -.032), X * .021, TH, .023),
                       belly(V(.064, .560, -.032), X * .014, TH, .014),
                       belly(V(.060, .490, -.026), X * .007, KH, .007),
                       belly(V(.074, .422, .006), X * .005, SH, .003)], ham, nu=9, nv=30, tendon=(.05, .16))

    # ---- lower leg
    for x, x2 in ((.073, .080), (.110, .101)):
        add('calves', [belly(V(x, .528, -.034), X * .007, TH, .004),
                       belly(V(x, .475, -.036), X * .014, KH, .012),
                       belly(V(x, .385, -.038), X * .019, SH, .026 if x < .09 else .023),
                       belly(V(x2, .285, -.040), X * .013, SH, .011),
                       belly(V(.092, .170, -.050), X * .006, SH, .005),
                       belly(V(.092, .046, -.084), X * .009, FT, .003)], ham, nu=9, nv=30, tendon=(.04, .34))
    add('calves', [belly(V(.106, .425, -.026), X * .012, SH, .004),
                   belly(V(.098, .315, -.026), X * .031, SH, .014),
                   belly(V(.094, .210, -.034), X * .020, SH, .012),
                   belly(V(.092, .125, -.050), X * .007, SH, .005),
                   belly(V(.092, .050, -.082), X * .008, FT, .003)], ham, nu=9, nv=20, tendon=(.04, .30))
    add('shins', [belly(V(.108, .440, .006), V(.007, 0, -.006), SH, .003),
                  belly(V(.107, .345, .007), V(.012, 0, -.007), SH, .015),
                  belly(V(.101, .235, .002), V(.009, 0, -.004), SH, .009),
                  belly(V(.088, .115, .010), X * .005, mix(SH, FT, .35), .003),
                  belly(V(.076, .050, .040), X * .005, FT, .003)], lambda p: V(.5, 0, 1), nu=8, nv=22, tendon=(.03, .36))
    # patellar ligament, always shown with the skeleton
    add('ligament', [belly(V(.093, .497, .047), X * .010, KH, .003), belly(V(.093, .465, .036), X * .008, mix(KH, SH, .5), .003),
                     belly(V(.093, .430, .025), X * .008, SH, .003)], lambda p: V(0, 0, 1), nu=6, nv=8, tendon=(0, 0))
    return out
