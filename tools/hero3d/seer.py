"""星语：占星的小女巫。歪着尖的大帽子（帽尖挂一颗星）、银紫长发、缀满星座的夜空长袍，手里浮着一只浑天仪。"""
import numpy as np
from sdf import *
from kit import Hero, ss, noise3, hexc
from aegis import limb, chain_w, star
from common import *
SKIN, HAIR, HAIR2, HAIR3 = hexc("fadccb"), hexc("c3b4f4"), hexc("f7f2ff"), hexc("7a68cc")
NIGHT, NIGHT2, VIO, VIO2, STAR, CREAM = hexc("2b1d74"), hexc("7a3fc8"), hexc("6a3fd6"), hexc("b08cff"), hexc("ffe49a"), hexc("f4ecff")
def tilt(p, o=(0, .02, 2.02), a=-13.):
    r = np.radians(-a); q = p - np.array(o); c, s = np.cos(r), np.sin(r); return np.stack([q[:, 0], c * q[:, 1] - s * q[:, 2], s * q[:, 1] + c * q[:, 2]], -1)
def untilt(v, o=(0, .02, 2.02), a=-13.):
    r = np.radians(a); c, s = np.cos(r), np.sin(r); v = np.asarray(v, float); return tuple(np.array([v[0], c * v[1] - s * v[2], s * v[1] + c * v[2]]) + np.array(o))
HT = [untilt(q) for q in ((0, .0, .42), (.05, .10, .72), (.19, .16, .86), (.34, .10, .78))]
def pick(p, n_, seed):
    """scattered little stars: distance to the nearest of n_ points on the surface"""
    r = np.random.default_rng(seed); q = p[r.integers(0, len(p), n_)]; return np.sqrt(((p[:, None, :] - q[None]) ** 2).sum(-1)).min(1)

def build():
    H = Hero("seer")
    H.bones = [("hat1", HT[0], HT[1], "head"), ("hat2", HT[1], HT[2], "hat1"), ("hat3", HT[2], HT[3], "hat2"), ("cloak1", (0, .24, 1.08), (0, .32, .82), "chest"), ("cloak2", (0, .32, .82), (0, .42, .54), "cloak1"), ("cloak3", (0, .42, .54), (0, .50, .26), "cloak2")]
    # ---- the robe: a bell with deep folds, the night on it
    rb = lathe([(.10, 1.25), (.215, 1.20), (.258, 1.08), (.232, .92), (.196, .78), (.228, .64), (.312, .42), (.392, .20), (.410, .125), (.380, .110), (.24, .30)], sq=(1.0, .88), rd=.014)
    fold = lambda p: rb(p) + .015 * np.cos(np.arctan2(p[:, 0], p[:, 1]) * 9) * (1 - ss(.20, .72, p[:, 2]))
    H.add("robe", fold, (-.47, -.43, .08), (.47, .43, 1.30), robe_w, .0112, 3200)
    H.add("hem", I(shell(off(fold, .004), .016), rbox((0, 0, .158), (.6, .6, .026), .01), k=.014), (-.49, -.45, .10), (.49, .45, .22), robe_w, .009, 1300)
    H.add("sash", torus((0, 0, .775), .192, .042, sq=(1.0, .88)), (-.3, -.3, .68), (.3, .3, .86), "spine", .010, 560)
    H.add("moon", S(cyl((0, -.222, .775), .070, .018, .010, axis=1), cyl((.030, -.24, .793), .056, .06, .006, axis=1), k=.004), (-.1, -.27, .69), (.1, -.18, .86), "spine", .0070, 320)
    for s in (1, -1): H.add("tassel", U(path([(.05 * s, -.205, .74), (.075 * s, -.245, .60), (.085 * s, -.285, .46)], [.022, .026, .030], .02, ((0, 1, 0), .4)), ell((.088 * s, -.300, .415), (.026, .022, .040)), k=.01), (min(0, .15 * s), -.36, .34), (max(0, .15 * s), -.16, .78), robe_w, .0080, 320)
    # ---- a short cape with a high collar, a brooch
    cp = lathe([(.10, 1.285), (.225, 1.240), (.340, 1.12), (.398, .970), (.386, .950), (.24, 1.08)], sq=(1.0, .88), rd=.012)
    zig = lambda p: .985 + .040 * np.abs(((np.arctan2(p[:, 0], -p[:, 1]) * 5 / np.pi) % 1) * 2 - 1)
    H.add("cape", lambda p: np.maximum(cp(p), (zig(p) - p[:, 2]) * .8), (-.46, -.42, .92), (.46, .42, 1.34), "chest", .0105, 1500)
    H.add("cape_rim", I(shell(off(cp, .004), .015), lambda p: (np.abs(p[:, 2] - zig(p) - .014) - .017) * .8, k=.010), (-.48, -.44, .92), (.48, .44, 1.12), "chest", .0085, 1300)
    H.add("collar", S(U(torus((0, .02, 1.275), .195, .052, sq=(1.12, 1.0))), lambda p: np.maximum(np.abs(p[:, 0]) - .05, p[:, 1]), k=.02), (-.34, -.30, 1.18), (.34, .34, 1.36), "chest", .010, 620)
    H.add("brooch", mv(plate(star(.088, .042, 5), 0, .022, .012), (0, -.300, 1.140)), (-.12, -.35, 1.03), (.12, -.25, 1.25), "chest", .0070, 380)
    H.add("gem", ell((0, -.322, 1.140), (.032, .018, .032)), (-.05, -.36, 1.09), (.05, -.29, 1.19), "chest", .006, 140)
    # ---- a long cloak behind, cut like a comet's tail
    def ck(p):
        t = np.clip((1.10 - p[:, 2]) / .84, 0, 1); yy = .240 + .25 * t ** 1.3 + .016 * np.cos(p[:, 0] * 36) * t - .5 * np.abs(p[:, 0]) ** 2.2 * (1 - .35 * t)
        d = np.maximum(np.abs(p[:, 1] - yy) - .015, np.abs(p[:, 0]) - (.210 + .175 * t)); return np.maximum(np.maximum(d, p[:, 2] - 1.10), .300 + .10 * np.abs(((p[:, 0] * 5.2) % 1) * 2 - 1) - p[:, 2]) * .75 - .006
    H.add("cloak", ck, (-.46, .02, .20), (.46, .60, 1.14), chain_w(["cloak1", "cloak2", "cloak3"], [.95, .66, .38]), .0115, 1800)
    H.add("shin", cone((.171, 0, .42), (.171, .012, .12), .076, .070), (.05, -.12, .06), (.30, .14, .52), limb("lowerleg.l", "upperleg.l", .26, .34, 2), .012, 200, True)
    boots(H)
    # ---- sleeves that open like bells
    H.add("arm", cone((.24, 0, 1.107), (.76, 0, 1.107), .066, .050), (.12, -.12, 1.0), (.82, .12, 1.22), limb("upperarm.l", "lowerarm.l", .40, .52), .011, 300, True)
    sl = U(ell((.24, 0, 1.115), (.098, .106, .103)), cone((.26, 0, 1.110), (.46, 0, 1.100), .096, .098), cone((.46, 0, 1.100), (.720, 0, 1.060), .098, .172), k=.03)
    sleeve = S(I(sl, half((1, 0, -.10), .593), k=.015), cone((.60, 0, 1.080), (.86, 0, 1.045), .070, .182), k=.012)
    H.add("sleeve", sleeve, (.10, -.22, .84), (.76, .22, 1.28), limb("upperarm.l", "lowerarm.l", .38, .52), .0105, 1100, True)
    H.add("cuff", I(shell(off(sl, .003), .015), lambda p: np.abs((p[:, 0] - .1 * p[:, 2]) / 1.005 - .570) - .020, k=.012), (.50, -.24, .82), (.78, .24, 1.30), "lowerarm.l", .0085, 700, True)
    hands(H); face(H)
    # ---- hair: a straight fringe, two long front locks bound with gold, a curtain behind
    scalp = I(off(SKULL, .055), U(half((0, .55, -1), -1.80), half((0, -1, 0), -.12), k=.06), half((0, 0, -1), -1.40), k=.03)
    L = [lock([(x, -.25, 2.12), (x * 1.55, -.470 + .77 * x * x, 1.985), (x * 1.80, -.500 + .9 * x * x, zz)], [.110, .084, .012], .6) for x, zz in ((-.18, 1.760), (-.10, 1.785), (-.02, 1.800), (.07, 1.775), (.17, 1.740))]
    for s in (1, -1):
        L += [lock([(.27 * s, -.06, 2.02), (.455 * s, -.15, 1.80), (.455 * s, -.25, 1.48), (.390 * s, -.330, 1.20), (.350 * s, -.345, .98)], [.130, .098, .080, .070, .010], .66, (1, 0, 0)), lock([(.24 * s, .26, 1.98), (.39 * s, .34, 1.66), (.38 * s, .40, 1.28), (.30 * s, .42, .98)], [.17, .14, .13, .012], .66, (.6 * s, 1, 0))]
    L += [lock([(.02, .34, 1.98), (.02, .47, 1.62), (.0, .48, 1.22), (.0, .46, .92)], [.19, .17, .15, .012], .64)]
    H.add("hair", lambda p, f=U(scalp, *L, k=.045): f(p) + .0035 * np.sin(np.arctan2(p[:, 0], -(p[:, 1] - .05)) * 30 + p[:, 2] * 3), (-.64, -.62, .86), (.64, .66, 2.30), "head", .0135, 4000, uvk=1.1)
    H.add("band", U(*[torus((.420 * s, -.292, 1.345), .078, .020, sq=(.95, 1.0)) for s in (1, -1)]), (-.54, -.42, 1.30), (.54, -.18, 1.39), "head", .0085, 760)
    # ---- the hat: the brim turned up in front so that her face stays in the light
    br = lambda q: np.maximum(np.abs(q[:, 2] - (.055 * np.clip((np.hypot(q[:, 0], q[:, 1]) - .40) / .26, 0, 1.3) ** 2 * (1 + 1.1 * ss(.1, .6, -q[:, 1])) + .018 * np.cos(np.arctan2(q[:, 0], q[:, 1]) * 3))) - .016, np.hypot(q[:, 0], q[:, 1] * 1.03) - .655) * .85 - .008
    H.add("brim", lambda p: br(tilt(p)), (-.72, -.74, 1.86), (.72, .74, 2.42), "head", .0125, 2200, uvk=1.1)
    H.add("brim_rim", lambda p: I(shell(off(br, .003), .014), lambda q: np.abs(np.hypot(q[:, 0], q[:, 1] * 1.03) - .650) - .022, k=.012)(tilt(p)), (-.72, -.74, 1.86), (.72, .74, 2.42), "head", .0100, 1700)
    top = path([(0, .02, -.02), (0, .0, .20), (0, .0, .42), (.05, .10, .72), (.19, .16, .86), (.34, .10, .78)], [.470, .345, .235, .125, .070, .016], .06)
    def hw(v): t = np.interp(tilt(v)[:, 2] + .55 * np.clip(tilt(v)[:, 0] - .06, 0, 1), [.25, .48, .72, .90, 1.0], [0., 1., 2., 3., 3.4]); return {b: np.clip(1 - np.abs(np.clip(t, 0, 3) - i), 0, 1) for i, b in enumerate(("head", "hat1", "hat2", "hat3"))}
    H.add("hat", lambda p: np.maximum(top(tilt(p)) + .012 * np.sin(tilt(p)[:, 2] * 26 + 2 * tilt(p)[:, 0]) * ss(.2, .5, tilt(p)[:, 2]), -tilt(p)[:, 2] + .0), (-.56, -.56, 1.92), (.60, .72, 3.02), hw, .0125, 2300, uvk=1.1)
    H.add("ribbon", lambda p: torus((0, .015, .075), .432, .046, sq=(1.0, 1.0))(tilt(p)), (-.56, -.56, 1.92), (.56, .56, 2.34), "head", .0105, 900)
    sp = untilt((.12, -.462, .110)); H.add("hatstar", rot(mv(plate(star(.112, .052, 5), 0, .026, .014), sp), 0, -13, sp), (sp[0] - .16, sp[1] - .10, sp[2] - .15), (sp[0] + .16, sp[1] + .10, sp[2] + .15), "head", .0080, 380)
    q = np.array(HT[3]) + (.03, .0, -.12); H.add("charm", U(mv(plate(star(.085, .040, 5), 0, .022, .012), tuple(q)), cone(tuple(np.array(HT[3])), tuple(q + (0, 0, .07)), .008, .008)), tuple(q - (.13, .06, .12)), tuple(q + (.13, .06, .20)), "hat3", .0072, 340)
    # ---- the armillary sphere: a handle, three rings, a star in the middle
    W = lambda f: (lambda p: f(loc(p))); b0, b1 = G + (-.40, -.92, -.40), G + (.40, .26, .40); C = (0, 0, .50)
    H.add("ar_gold", W(U(cone((0, 0, -.10), (0, 0, .20), .026, .030), sph((0, 0, -.12), .040), cyl((0, 0, .205), .056, .018, .010), rot(torus(C, .270, .017, axis=1), 2, 20, C), rot(torus(C, .238, .014, axis=0), 1, 28, C), k=.006)), b0, b1, "handslot.r", .0085, 2100)
    H.add("ar_band", W(rot(I(shell(lambda p: ln(p - np.array(C)) - .206, .008), lambda p: np.abs(p[:, 2] - C[2]) - .030, k=.006), 0, 24, C)), b0, b1, "handslot.r", .0080, 900)
    H.add("ar_star", W(U(rot(mv(plate(star(.112, .046, 4), 0, .030, .02), C), 1, 45, C), sph(C, .056), k=.02)), b0, b1, "handslot.r", .0085, 480)
    H.add("ar_dots", W(U(*[sph((C[0] + .270 * np.cos(a) * .94, .270 * np.cos(a) * -.34, C[2] + .270 * np.sin(a)), r) for a, r in ((.6, .034), (2.7, .026), (4.6, .030))])), b0, b1, "handslot.r", .0080, 360)
    return H

GLOSS = {"hair": .4, "sash": .3, "gem": 1.0, "boot": .3, "ar_star": .8}
GOLDS = ("hem", "moon", "cape_rim", "brooch", "cuff", "band", "brim_rim", "hatstar", "charm", "ar_gold", "tassel")
def night(c, glow, p, k, seed, count):
    """the evening sky: violet above, deep blue below, stars on it, some of them joined by lines"""
    c[:] = NIGHT; c += (NIGHT2 - c) * k[:, None]; c += (hexc("e06ac8") - c) * (np.exp(-((k - .55) / .16) ** 2) * .22)[:, None]
    d = pick(p, count, seed); s = 1 - ss(.0055, .0095, d); c += (STAR - c) * s[:, None]; glow[:] = np.maximum(glow, .75 * s)
    d = pick(p, count // 5, seed + 9); s = 1 - ss(.012, .017, d); c += (hexc("fffbe8") - c) * s[:, None]; glow[:] = np.maximum(glow, .85 * s)
def paint(name, p, n, ao):
    c = np.empty_like(p); gloss = np.full(len(p), GLOSS.get(name, .0)); glow = np.zeros(len(p)); x, y, z = p.T
    if name in GOLDS: gold(c, gloss, n); glow[:] = .25 if name in ("charm", "hatstar") else 0
    elif name in ("face", "ear", "nose"): skin(c, p, name, SKIN, (HAIR3, 1.815, .034, .0115), "ff8ab0", "smile")
    elif name in ("hand", "arm", "shin"): c[:] = SKIN if name == "hand" else CREAM
    elif name == "hair":
        c[:] = HAIR; k = np.exp(-((z - 1.96 - .024 * np.sin(np.arctan2(x, -y) * 13)) / .05) ** 2); c += (HAIR2 - c) * (k * .9)[:, None]; c += (HAIR3 - c) * ((1 - ss(.95, 1.55, z)) * .75)[:, None]
        k = ss(.60, .98, np.sin(np.arctan2(x, -(y - .05)) * 30 + z * 3)); c += (HAIR3 - c) * (k * .30)[:, None]
    elif name == "robe": night(c, glow, p, ss(.35, 1.10, z), 3, 90)
    elif name == "cloak": night(c, glow, p, 1 - ss(.30, 1.00, z), 5, 80); inside = n[:, 1] < -.2; c = np.where(inside[:, None], VIO2 * .8, c); glow = np.where(inside, 0, glow)
    elif name in ("hat", "brim"):
        q = tilt(p); night(c, glow, p, ss(.05, .85, q[:, 2]) if name == "hat" else 0 * x + .35, 7 if name == "hat" else 8, 60 if name == "hat" else 46)
        if name == "brim": k = n[:, 2] < -.1; c = np.where(k[:, None], VIO * .9, c); glow = np.where(k, 0, glow)
    elif name in ("cape", "sleeve", "collar"): c[:] = VIO; c += (VIO2 - c) * (ss(.1, .98, n[:, 2]) * .55)[:, None]; c += (NIGHT - c) * ((1 - ss(-.6, .2, n[:, 2])) * .4)[:, None]
    elif name == "sash": c[:] = CREAM; c += (HAIR3 - c) * ((np.sin(np.arctan2(x, y) * 22 + z * 60) > .5) * .35)[:, None]
    elif name == "ribbon": c[:] = CREAM
    elif name == "boot": c[:] = NIGHT2 * .9
    elif name == "gem": c[:] = hexc("ff9ce8"); glow[:] = .6
    elif name in ("ar_star", "ar_dots"): c[:] = hexc("fff6cf") if name == "ar_star" else hexc("e4b8ff"); glow[:] = .95 if name == "ar_star" else .8
    elif name == "ar_band": q = loc(p); c[:] = VIO2; k = (np.arctan2(q[:, 0], q[:, 1]) * 12 / np.pi % 1) < .16; c = np.where(k[:, None], STAR, c); glow[:] = .45
    return np.clip(c, 0, 1), gloss, glow
EYES = dict(FACE_EYES)
