"""潮歌：海里来的歌者。海浪一样的双马尾、鳍耳、贝壳披肩、裙摆是一圈浪花，手里一根海螺杖。"""
import numpy as np
from sdf import *
from kit import Hero, ss, noise3, hexc
from aegis import limb, star
from common import *
SKIN, HAIR, HAIR2, HAIR3 = hexc("fad6c0"), hexc("26c0cc"), hexc("aef6ec"), hexc("0f6fa4")
SEA, SEA2, SEA3, FOAM, FOAM2, PEARL, PEARL2, CORAL = hexc("0e6fae"), hexc("19b3c4"), hexc("0b3f7a"), hexc("fbfeff"), hexc("a9dcee"), hexc("fdf0e4"), hexc("e6b6c0"), hexc("ff8a7a")
def tail_pts(s): return [np.array(q) for q in ((.40 * s, .16, 1.98), (.66 * s, .22, 1.72), (.70 * s, .26, 1.34), (.60 * s, .30, .96), (.72 * s, .30, .60))]

def build():
    H = Hero("tide"); H.bones = []
    for s, nm in ((1, "l"), (-1, "r")):
        P = tail_pts(s)
        for i in range(4): H.bones.append((f"tail{nm}{i + 1}", tuple(P[i]), tuple(P[i + 1]), "head" if i == 0 else f"tail{nm}{i}"))
    # ---- the dress: tight bodice, a skirt that breaks into a wave
    dr = lathe([(0.10, 1.215), (0.215, 1.180), (0.250, 1.06), (0.222, 0.90), (0.192, 0.77), (0.225, 0.64), (0.320, 0.42), (0.415, 0.22), (0.430, 0.150), (0.400, 0.135), (0.25, 0.32)], sq=(1.0, 0.86), rd=0.014)
    def swirl(p): return np.arctan2(p[:, 0], p[:, 1]) * 8 + p[:, 2] * 7
    H.add("dress", lambda p: dr(p) + 0.017 * np.cos(swirl(p)) * (1 - ss(0.22, 0.74, p[:, 2])), (-.50, -.44, .10), (.50, .44, 1.26), robe_w, 0.0115, 3200)
    fo = [];
    for i in range(20):
        a = 2 * np.pi * i / 20; r = .425 + .012 * (i % 2); q = .058 + .016 * (i % 3 == 0); c = (r * np.cos(a), r * .86 * np.sin(a), .150 + .020 * (i % 2)); fo += [sph(c, q)]
        if i % 2 == 0: fo.append(torus((c[0] * 1.10, c[1] * 1.10, .215), .040, .018, axis=1 if abs(c[0]) < abs(c[1]) else 0))
    H.add("foam", U(*fo, k=.050), (-.56, -.50, .06), (.56, .50, .30), robe_w, .0115, 2600)
    H.add("sash", torus((0, 0, 0.765), 0.200, 0.044, sq=(1.0, 0.86)), (-.3, -.3, .67), (.3, .3, .86), "spine", 0.010, 560)
    H.add("sash_gold", U(torus((0, 0, 0.803), 0.212, 0.014, sq=(1.0, 0.87)), torus((0, 0, 0.727), 0.216, 0.014, sq=(1.0, 0.87))), (-.3, -.3, .67), (.3, .3, .86), "spine", 0.0075, 700)
    H.add("pearl", U(*[sph((.236 * np.sin(a), -.236 * .87 * np.cos(a), .700 - .055 * np.cos(a * 3) * (np.abs(a) < .6)), .026) for a in np.linspace(-1.0, 1.0, 9)]), (-.32, -.30, .56), (.32, 0, .80), "hips", .0085, 900)
    # ---- a scallop shell lies over her shoulders
    cp = lathe([(0.10, 1.255), (0.215, 1.215), (0.325, 1.11), (0.392, 0.985), (0.378, 0.965), (0.24, 1.07)], sq=(1.0, 0.88), rd=0.012)
    def shellcape(p):
        a = np.arctan2(p[:, 0], -p[:, 1]); q = ss(1.24, 1.02, p[:, 2]) if False else 1 - ss(1.00, 1.24, p[:, 2])
        return np.maximum(cp(p) + .017 * np.cos(a * 13) * q, (.990 + .026 * np.cos(a * 13)) - p[:, 2])
    H.add("shell", shellcape, (-.47, -.43, .92), (.47, .43, 1.30), "chest", .0100, 2100)
    H.add("collar", torus((0, 0, 1.235), .175, .036, sq=(1.1, 1.0)), (-.28, -.28, 1.16), (.28, .28, 1.30), "chest", .009, 520)
    H.add("brooch", mv(plate(star(.095, .042, 5), -.262, .028, .014), (0, 0, 1.115)), (-.14, -.34, 1.0), (.14, -.20, 1.24), "chest", .0075, 300)
    H.add("pearl", sph((0, -.300, 1.118), .030), (-.06, -.36, 1.06), (.06, -.25, 1.18), "chest", .007, 130)
    H.add("shin", cone((0.171, 0.0, 0.42), (0.171, 0.012, 0.12), 0.078, 0.068), (.05, -.12, .06), (.30, .14, .52), limb("lowerleg.l", "upperleg.l", 0.26, 0.34, 2), 0.012, 220, True)
    boots(H, .17, .94)
    # ---- arms: bare shoulders, sleeves from the elbow that open like a wave
    H.add("arm", cone((0.22, 0, 1.107), (0.76, 0, 1.107), 0.072, 0.052), (.12, -.12, 1.0), (.82, .12, 1.22), limb("upperarm.l", "lowerarm.l", 0.40, 0.52), 0.011, 360, True)
    sl = U(cone((0.42, 0, 1.107), (0.55, 0, 1.100), 0.088, 0.100), cone((0.55, 0, 1.100), (0.74, 0.0, 1.050), 0.100, 0.185), k=0.03)
    sleeve = S(I(sl, half((1, 0, -0.14), 0.700 - 0.148), half((-1, 0, 0), -.42), k=0.012), cone((0.58, 0, 1.075), (0.88, 0, 1.030), 0.070, 0.200), k=0.012)
    H.add("sleeve", lambda p: sleeve(p) + .007 * np.cos(np.arctan2(p[:, 1], p[:, 2] - 1.08) * 9) * ss(.52, .68, p[:, 0]), (.38, -.24, .80), (.78, .24, 1.30), limb("upperarm.l", "lowerarm.l", 0.40, 0.50), 0.0105, 1000, True)
    rimf = I(shell(off(I(sl, k=0), .004), .020), lambda p: np.abs((p[:, 0] - .14 * p[:, 2]) / 1.01 - .533) - .022, k=.014)
    H.add("foam", lambda p: rimf(p) - .009 * np.cos(np.arctan2(p[:, 1], p[:, 2] - 1.06) * 14), (.50, -.28, .78), (.82, .28, 1.32), "lowerarm.l", .0095, 900, True)
    H.add("cuff", U(torus((.425, 0, 1.107), .084, .018, axis=0)), (.38, -.14, .98), (.48, .14, 1.24), "upperarm.l", .008, 300, True)
    hands(H)
    face(H, False)
    # ---- fins instead of ears
    fin = smooth_poly([(.38, 1.60), (.47, 1.76), (.72, 1.90), (.62, 1.72), (.74, 1.66), (.60, 1.58), (.66, 1.45), (.50, 1.50)], 1)
    H.add("fin", lambda p: plate(fin, .02, .020, .010)(p) - .006 * np.cos(np.arctan2(p[:, 2] - 1.62, p[:, 0] - .38) * 16) * (p[:, 0] > .46), (.34, -.08, 1.40), (.80, .12, 1.96), "head", .0085, 760, True)
    # ---- hair
    scalp = I(off(SKULL, 0.055), U(half((0, 0.55, -1), -1.80), half((0, -1, 0), -0.12), k=0.06), half((0, 0, -1), -1.44), k=0.03)
    L = [lock([(-.10, -.24, 2.14), (-.235, -.420, 1.985), (-.330, -.405, 1.745), (-.300, -.46, 1.62)], [.125, .100, .058, .008]), lock([(-.02, -.24, 2.15), (-.105, -.460, 1.995), (-.140, -.500, 1.800)], [.120, .085, .010]),
        lock([(.06, -.24, 2.15), (.055, -.465, 2.005), (.020, -.510, 1.815)], [.120, .085, .010]), lock([(.14, -.23, 2.14), (.190, -.435, 1.990), (.185, -.485, 1.780)], [.125, .088, .010]), lock([(.20, -.20, 2.11), (.335, -.345, 1.940), (.375, -.360, 1.700), (.33, -.42, 1.58)], [.125, .100, .055, .008])]
    for s in (1, -1):
        L += [lock([(.27 * s, .02, 2.05), (.455 * s, -.03, 1.86), (.470 * s, -.13, 1.62), (.415 * s, -.22, 1.40)], [.14, .110, .070, .008], .65, (1, 0, 0)), lock([(.22 * s, .28, 1.98), (.34 * s, .38, 1.70), (.32 * s, .40, 1.42), (.24 * s, .36, 1.20)], [.16, .135, .115, .012], .7, (.6 * s, 1, 0)), lock([(.10 * s, .32, 1.96), (.13 * s, .45, 1.66), (.12 * s, .44, 1.38), (.06 * s, .40, 1.14)], [.17, .135, .115, .012], .7)]
    L += [lock([(0, .34, 1.98), (0, .46, 1.70), (0, .46, 1.40), (0, .42, 1.18)], [.18, .14, .11, .012], .7), lock([(0, .0, 2.14), (-.05, -.10, 2.29), (-.17, -.17, 2.33), (-.25, -.14, 2.26)], [.11, .070, .042, .008], .8)]          # one lock curls like a breaker
    hair = U(scalp, *L, k=0.05); grain = lambda p: .0035 * np.sin(np.arctan2(p[:, 0], -(p[:, 1] - 0.05)) * 30 + p[:, 2] * 4)
    H.add("hair", lambda p: hair(p) + grain(p), (-.62, -.62, 1.10), (.62, .62, 2.42), "head", 0.0135, 4000, uvk=1.1)
    for s, nm in ((1, "l"), (-1, "r")):
        P = tail_pts(s); q = [P[0], (P[0] + P[1]) / 2 + (.09 * s, .02, .04), P[1] + (.05 * s, 0, -.06), P[2] + (-.02 * s, 0, .02), P[3], P[4] + (.02 * s, 0, .06), P[4] + (.15 * s, -.02, .02), P[4] + (.17 * s, -.02, .14)]
        main = path([tuple(v) for v in q], [.085, .135, .160, .150, .125, .090, .055, .012], .05, ((0, 1, 0), .72))
        side1 = path([tuple(P[1] + (.06 * s, .03, .0)), tuple(P[2] + (.17 * s, .02, .16)), tuple(P[2] + (.13 * s, .02, -.14)), tuple(P[2] + (.24 * s, .0, -.26))], [.08, .085, .060, .008], .03, ((0, 1, 0), .7))
        side2 = path([tuple(P[2] + (-.05 * s, -.03, .05)), tuple(P[3] + (-.13 * s, -.03, .16)), tuple(P[3] + (-.10 * s, -.03, -.08)), tuple(P[3] + (-.20 * s, -.04, -.20))], [.07, .078, .055, .008], .03, ((0, 1, 0), .7))
        tl = U(main, side1, side2, k=.03)
        def tw(v, P=P, nm=nm):
            t = np.interp(-v[:, 2], [-P[i][2] for i in range(5)], np.arange(5.0)); return {f"tail{nm}{i + 1}": np.clip(1 - np.abs(np.clip(t - .5, 0, 3) - i), 0, 1) for i in range(4)}
        lo = np.min(P, 0) - (.42, .22, .20); hi = np.max(P, 0) + (.42, .22, .22)
        H.add("tail", lambda p, f=tl, s=s: f(p) + .006 * np.sin((p[:, 0] * s) * 42 + p[:, 2] * 9), lo, hi, tw, .0135, 2300)
        H.add("tie", U(torus(tuple(P[0] + (.02 * s, 0, .02)), .090, .034, axis=0)), P[0] - .16, P[0] + .16, "head", .0095, 420)
        H.add("pearl", sph(tuple(P[0] + (.05 * s, -.10, .06)), .046), P[0] + (-.08 + .05 * s, -.18, -.02), P[0] + (.08 + .05 * s, -.02, .14), "head", .008, 160)
    H.add("star5", rot(mv(plate(star(.135, .062, 5), 0, .034, .020), (.30, -.36, 2.085)), 2, 34, (.30, -.36, 2.085)), (.10, -.56, 1.90), (.50, -.16, 2.27), "head", .0085, 420)
    # ---- the staff: driftwood, a conch, a ring of water with two drops
    b0, b1 = G + (-.44, -1.76, -.22), G + (.44, .84, .22); W = lambda f: (lambda p: f(loc(p)))
    H.add("st_pole", W(path([(0, 0, -.80), (.012, 0, -.40), (-.008, 0, .10), (.016, 0, .55), (0, 0, .92)], [.026, .032, .031, .034, .040], .0)), G + (-.08, -1.0, -.08), G + (.08, .86, .08), "handslot.r", .0095, 460)
    H.add("st_gold", W(U(cone((0, 0, -.84), (0, 0, -.76), .022, .044), cyl((0, 0, .16), .050, .020, .012), cyl((0, 0, -.17), .050, .020, .012), cyl((0, 0, .88), .066, .030, .016), k=.012)), G + (-.12, -1.0, -.12), G + (.12, .92, .12), "handslot.r", .0085, 640)
    co = []; th = np.linspace(0, 5.2 * np.pi, 60)                                             # the conch: a spiral that narrows to a point
    for t in th:
        k = t / th[-1]; r = .165 * (1 - k) ** .85 + .010; zz = 1.02 + .46 * k ** .8; co.append(sph((r * .62 * np.cos(t), r * .62 * np.sin(t), zz), r * .72))
    conch = U(*co, k=.018); mouth = ell((.115, -.105, 1.03), (.085, .100, .135))
    lip = U(conch, rot(torus((.120, -.120, 1.03), .100, .034, axis=1, sq=(.8, 1.0)), 2, -40, (.120, -.120, 1.03)), k=.03)
    H.add("conch", W(S(lip, mouth, k=.02)), b0, G + (.44, -.70, .22), "handslot.r", .0095, 2100, uvk=1.15)
    H.add("spike", W(U(*[cone((.150 * np.cos(a), .150 * np.sin(a), 1.10), (.235 * np.cos(a), .235 * np.sin(a), 1.16), .034, .006) for a in np.arange(5) * 2 * np.pi / 5 + 1.6])), b0, G + (.44, -.70, .30), "handslot.r", .009, 400)
    H.add("water", W(U(rot(torus((0, 0, 1.22), .305, .026, axis=1), 2, 0), sph((.305, 0, 1.22), .056), sph((-.215, 0, 1.436), .044), k=.03)), b0, b1, "handslot.r", .0095, 1000)
    return H

GLOSS = {"conch": .55, "pearl": 1.0, "shell": .55, "hair": .35, "tail": .35, "boot": .3, "water": .9, "dress": .12}
GOLDS = ("sash_gold", "brooch", "cuff", "st_gold", "tie", "collar", "star5")
LEG = ("boot", "shin")
def paint(name, p, n, ao):
    c = np.empty_like(p); gloss = np.full(len(p), GLOSS.get(name, 0.0)); glow = np.zeros(len(p)); x, y, z = p.T
    if name in GOLDS: gold(c, gloss, n)
    elif name in ("face", "nose"): skin(c, p, name, SKIN, (HAIR3, 1.822, .012, .0105), "ff8f8e", "smile")
    elif name in ("arm", "hand"): c[:] = SKIN
    elif name in ("hair", "tail"):
        c[:] = HAIR
        if name == "hair":
            hi = 1.985 + .030 * np.sin(np.arctan2(x, -y) * 11); k = np.exp(-((z - hi) / .060) ** 2) * ss(.1, .6, np.hypot(x, y) / .6); c += (HAIR2 - c) * (k * .95)[:, None]; c += (HAIR3 - c) * ((1 - ss(1.42, 1.80, z)) * .50)[:, None]
            c += (HAIR3 - c) * (ss(.60, .98, np.sin(np.arctan2(x, -(y - .05)) * 30 + z * 4)) * .25)[:, None]
        else:
            c += (HAIR3 - c) * (ss(1.05, 1.95, z) * .40)[:, None]; k = 1 - ss(.50, .92, z + .05 * np.sin(np.abs(x) * 30)); c += (HAIR2 - c) * (k * .85)[:, None]; c += (FOAM - c) * ((1 - ss(.46, .60, z + .03 * np.sin(np.abs(x) * 40))) * .8)[:, None]
            k = ss(.50, .98, np.sin(np.abs(x) * 42 + z * 9)); c += (HAIR2 - c) * (k * .45)[:, None]
    elif name == "fin": q = np.hypot(np.abs(x) - .38, z - 1.62); c[:] = HAIR; c += (CORAL - c) * (ss(.14, .36, q) * .85)[:, None]; k = ss(.3, .9, np.cos(np.arctan2(z - 1.62, np.abs(x) - .38) * 16)); c += (FOAM - c) * (k * .30)[:, None]
    elif name in ("dress", "sleeve"):
        if name == "dress":
            c[:] = SEA; c += (SEA3 - c) * (ss(.70, 1.10, z) * .55)[:, None]; c += (SEA2 - c) * (1 - ss(.20, .66, z))[:, None]; f = np.cos(np.arctan2(x, y) * 8 + z * 7) * (1 - ss(.22, .74, z)); c += (SEA3 - c) * (ss(.2, .95, f) * .40)[:, None]
            k = ss(.72, .97, -f) * (1 - ss(.30, .60, z)); c += (FOAM2 - c) * (k * .8)[:, None]
            a = np.arctan2(x, y); u, v = a * 10 / np.pi, z * 13; row = np.floor(v); d = np.hypot(((u + .5 * (row % 2)) % 1) - .5, (v % 1) - 1.0); k = band(d, .56, .05, .05) * (z > .82); c += (SEA2 - c) * (k * .85)[:, None]          # scales
        else:
            q = np.abs(x); c[:] = SEA2; c += (FOAM2 - c) * (ss(.52, .72, q) * .6)[:, None]; inside = ((y * n[:, 1] + (z - 1.06) * n[:, 2]) < 0) & (q > .60); c = np.where(inside[:, None], SEA, c)
    elif name == "foam": c[:] = FOAM; c += (FOAM2 - c) * ((1 - ss(-.7, .45, n[:, 2])) * .85)[:, None]
    elif name == "shell":
        a = np.arctan2(x, -y); k = ss(-.2, .9, np.cos(a * 13)); c[:] = PEARL; c += (PEARL2 - c) * (k * .75)[:, None]; k = band(z, 1.045 + .012 * np.cos(a * 13), .011); c += (CORAL - c) * (k * .75)[:, None]; k = 1 - ss(1.004, 1.012, z - .026 * np.cos(a * 13)); c += (GOLD - c) * k[:, None]
        c = np.where((n[:, 2] < -.35)[:, None], SEA, c)
    elif name == "sash": c[:] = CORAL * .96
    elif name == "pearl": c[:] = hexc("fffaf4"); c += (hexc("cfc4e6") - c) * (1 - ss(-.6, .5, n[:, 2]))[:, None]
    elif name == "shin": c[:] = SKIN * .96
    elif name == "boot": c[:] = SEA; c += (FOAM - c) * band(z, .155, .016)[:, None]; c += (GOLD - c) * band(z, .010, .010)[:, None]
    elif name == "st_pole": c[:] = hexc("e9e2da"); k = noise3(p, np.array([34., 5., 34.]), 4); c += (hexc("8aa6b8") - c) * (k * .55)[:, None]
    elif name in ("conch", "spike"):
        q = loc(p); a = np.arctan2(q[:, 1], q[:, 0]); k = .5 + .5 * np.sin(q[:, 2] * 46 + a); c[:] = PEARL; c += (hexc("ffb79a") - c) * (ss(.45, .95, k) * .75)[:, None]
        m = np.sqrt(((q[:, 0] - .115) / .085) ** 2 + ((q[:, 1] + .105) / .100) ** 2 + ((q[:, 2] - 1.03) / .135) ** 2); k = 1 - ss(1.0, 1.10, m); c += (CORAL - c) * k[:, None]; k = 1 - ss(.80, .97, m); c += (hexc("a8324a") - c) * k[:, None]
        if name == "spike": c += (FOAM - c) * .6
    elif name == "water": c[:] = hexc("3fd8f0"); c += (hexc("e8ffff") - c) * ss(.1, .95, n[:, 2] * .5 + noise3(p, np.array([12., 12., 12.]), 3) * .7)[:, None]; glow[:] = .75
    return np.clip(c, 0, 1), gloss, glow
EYES = dict(FACE_EYES)
