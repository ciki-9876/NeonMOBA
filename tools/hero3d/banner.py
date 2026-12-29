"""旗语：军乐队的旗手。高筒帽配白羽和金星、银白头发束成一束、洋红礼服金排扣、肩章流苏，右手一面大旗，左手一支铜号。"""
import numpy as np
from sdf import *
from kit import Hero, ss, noise3, hexc
from aegis import limb, chain_w
from common import *
SKIN, HAIR, HAIR2, HAIR3 = hexc("d99b74"), hexc("eae6f6"), hexc("ffffff"), hexc("9a8fc0")
MAG, MAG2, MAG3, WHITE, WHITE2, NAVY, NAVY2, WOOD = hexc("e2266c"), hexc("ff86ae"), hexc("7e0f45"), hexc("fbf8ff"), hexc("bdb6dc"), hexc("281a4a"), hexc("5b4a94"), hexc("8a4a30")
HO = (0, .02, 1.985)
def tl(p): r = np.radians(5.); q = p - np.array(HO); c, s = np.cos(r), np.sin(r); return np.stack([q[:, 0], c * q[:, 1] - s * q[:, 2], s * q[:, 1] + c * q[:, 2]], -1)
GL = np.array([.883, 0, 1.049])
def ll(p): return np.stack([p[:, 0] - GL[0], p[:, 2] - GL[2], -(p[:, 1] - GL[1])], -1)
Z0, Z1, FX = .52, 1.30, 1.00                             # the cloth: from .. to along the pole, how far it flies
def lw(q): return (G[0] + q[0], G[1] - q[2], G[2] + q[1])
def star4(u, v, r): a = np.abs(u) ** .58 + np.abs(v) ** .58; return a - r ** .58
def star5(u, v, r):
    a = np.arctan2(u, v); k = np.pi / 5; a = np.abs((a + k) % (2 * k) - k); q = np.hypot(u, v); return q * (np.cos(a) + np.sin(a) * 1.05) - r

def build():
    H = Hero("banner")
    zc = (Z0 + Z1) / 2; H.bones = [("flag%d" % (i + 1), lw((.02 + .245 * i, 0, zc)), lw((.02 + .245 * (i + 1), 0, zc)), "handslot.r" if i == 0 else "flag%d" % i) for i in range(4)]
    H.bones += [("tailc1", (0, .20, .74), (0, .28, .56), "hips"), ("tailc2", (0, .28, .56), (0, .36, .36), "tailc1"), ("pony1", (0, .40, 1.62), (0, .50, 1.42), "head"), ("pony2", (0, .50, 1.42), (0, .54, 1.18), "pony1"), ("pony3", (0, .54, 1.18), (0, .56, .96), "pony2")]
    # ---- the tunic
    st = U(ell((0, 0, 1.045), (.262, .200, .215)), cone((0, 0, 1.00), (0, 0, .72), .205, .180), ell((0, 0, .64), (.222, .188, .110)), k=.08)
    H.add("tunic", st, (-.34, -.28, .48), (.34, .28, 1.32), body_w, .0115, 1700)
    H.add("skirt", I(shell(off(lathe([(.18, .74), (.225, .70), (.285, .52), (.27, .50)], sq=(1, .9), rd=.01), .0), .014), half((0, 0, 1), .72)) if False else I(cone((0, 0, .74), (0, 0, .49), .205, .285), half((0, 0, -1), -.505), half((0, 0, 1), .72), k=.02), (-.34, -.32, .47), (.34, .32, .76), "hips", .0115, 620)
    H.add("belt", torus((0, 0, .735), .196, .036, sq=(1.06, .95)), (-.29, -.27, .66), (.29, .27, .81), "spine", .0100, 560)
    H.add("buckle", rbox((0, -.212, .735), (.058, .024, .044), .014), (-.1, -.28, .67), (.1, -.16, .80), "spine", .0075, 200)
    H.add("sash", I(shell(off(st, .012), .015), lambda p: np.abs(p[:, 0] * .78 + (p[:, 2] - .985) * .62) - .046, half((0, 0, -1), -.76), k=.010), (-.34, -.28, .72), (.34, .28, 1.32), "chest", .0092, 1200)
    H.add("frog", U(*[path([(.030, yy, z), (.120, yy + .030, z + .008), (.175, yy + .075, z - .010)], [.017, .014, .017], .008) for z, yy in ((1.130, -.190), (1.045, -.212), (.960, -.216), (.875, -.206))], *[ell((.030, yy - .006, z), (.024, .018, .024)) for z, yy in ((1.130, -.190), (1.045, -.212), (.960, -.216), (.875, -.206))]), (.0, -.27, .82), (.22, -.08, 1.18), body_w, .0072, 1000, True)
    H.add("collar", torus((0, .0, 1.265), .168, .058, sq=(1.10, 1.0)), (-.28, -.26, 1.18), (.28, .26, 1.36), "chest", .0100, 620)
    H.add("colgold", torus((0, .0, 1.318), .168, .016, sq=(1.10, 1.0)), (-.26, -.24, 1.29), (.26, .24, 1.35), "chest", .0080, 460)
    tl_ = lambda s: (lambda p: np.maximum(np.maximum(np.abs(p[:, 1] - (.205 + .42 * np.clip(.76 - p[:, 2], 0, 1))) - .014, np.abs(p[:, 0] - s * (.095 + .06 * np.clip(.76 - p[:, 2], 0, 1))) - (.090 - .14 * np.clip(.50 - p[:, 2], 0, 1))), np.abs(p[:, 2] - .53) - .225) - .006)
    H.add("tails", U(tl_(1), tl_(-1)), (-.28, .14, .28), (.28, .48, .80), chain_w(["tailc2", "tailc1"], [.40, .66]), .0095, 700)
    H.add("epaul", U(ell((.300, 0, 1.232), (.125, .125, .034)), torus((.300, 0, 1.225), .112, .018), k=.01), (.15, -.15, 1.17), (.45, .15, 1.29), "upperarm.l", .0088, 620, True)
    H.add("fringe", U(*[cone((.300 + .122 * np.cos(a), .122 * np.sin(a), 1.215), (.300 + .134 * np.cos(a), .134 * np.sin(a), 1.150), .015, .012) for a in np.linspace(-1.9, 1.9, 13)]), (.14, -.17, 1.12), (.46, .17, 1.24), "upperarm.l", .0078, 860, True)
    # ---- arms, white gloves
    sv = U(ell((.255, 0, 1.115), (.108, .112, .108)), cone((.27, 0, 1.110), (.47, 0, 1.107), .096, .088), cone((.47, 0, 1.107), (.64, 0, 1.107), .088, .090), k=.03)
    H.add("sleeve", lambda p: sv(p) + .004 * np.sin(p[:, 0] * 44), (.10, -.2, .94), (.70, .2, 1.27), limb("upperarm.l", "lowerarm.l", .38, .52), .0112, 620, True)
    H.add("cuff", cone((.610, 0, 1.107), (.735, 0, 1.107), .098, .122), (.56, -.15, .95), (.79, .15, 1.26), "lowerarm.l", .0095, 420, True)
    H.add("cufg", torus((.742, 0, 1.107), .112, .014, axis=0), (.70, -.14, .97), (.78, .14, 1.25), "lowerarm.l", .0075, 420, True)
    hands(H)
    # ---- white trousers with a stripe, black boots
    H.add("pants", U(cone((.135, 0, .56), (.171, 0, .30), .112, .100), k=0), (.0, -.16, .20), (.32, .16, .70), limb("lowerleg.l", "upperleg.l", .26, .36, 2), .0115, 360, True)
    boots(H, .345, 1.06)
    H.add("bootg", torus((.171, .010, .340), .100, .015), (.04, -.13, .31), (.30, .15, .37), "lowerleg.l", .0078, 360, True)
    face(H)
    # ---- hair: neat in front, a long tail behind
    L = [lock([(x, -.28, 2.05), (x * 1.5, -.462 + .8 * x * x, 1.930), (x * 1.9 + .02, -.480 + 1.0 * x * x, zz)], [.10, .074, .010], .6) for x, zz in ((-.19, 1.735), (-.10, 1.815), (.02, 1.835), (.14, 1.755))]
    for s in (1, -1): L += [lock([(.30 * s, -.05, 1.98), (.448 * s, -.12, 1.78), (.440 * s, -.18, 1.54), (.405 * s, -.22, 1.38)], [.12, .082, .056, .010], .62, (1, 0, 0)), lock([(.26 * s, .25, 1.96), (.33 * s, .36, 1.74), (.16 * s, .43, 1.60)], [.16, .12, .07], .72, (.5 * s, 1, 0))]
    sc = I(off(SKULL, .048), U(half((0, .55, -1), -1.80), half((0, -1, 0), -.12), k=.05), half((0, 0, -1), -1.46), k=.03)
    H.add("hair", lambda p, f=U(sc, *L, k=.040): np.maximum(f(p) + .0035 * np.sin(np.arctan2(p[:, 0], -(p[:, 1] - .05)) * 32 + p[:, 2] * 4), tl(p)[:, 2] - .02), (-.60, -.60, 1.32), (.60, .60, 2.20), "head", .0125, 2500, uvk=1.1)
    pt = U(path([(0, .46, 1.60), (0, .575, 1.45), (.01, .600, 1.20), (.03, .620, .90)], [.075, .112, .095, .010], .02, ((0, 1, .2), .78)), path([(.03, .50, 1.56), (.075, .585, 1.40), (.085, .610, 1.22), (.12, .63, 1.06)], [.06, .062, .050, .008], .02), path([(-.03, .50, 1.56), (-.07, .585, 1.38), (-.075, .605, 1.18), (-.10, .62, 1.00)], [.06, .062, .050, .008], .02), k=.02)
    H.add("pony", lambda p: pt(p) + .005 * np.sin(p[:, 0] * 70 + p[:, 2] * 7), (-.20, .30, .86), (.22, .76, 1.74), chain_w(["pony3", "pony2", "pony1"], [1.10, 1.36, 1.58]), .0105, 860)
    H.add("ribbon", U(torus((0, .520, 1.600), .078, .030, axis=1), ell((.135, .530, 1.620), (.105, .034, .064)), ell((-.135, .530, 1.620), (.105, .034, .064)), k=.015), (-.27, .42, 1.50), (.27, .62, 1.72), "head", .0085, 460)
    # ---- the shako: wide at the top, a peak, a plume
    H.add("shako", lambda p: lathe([(.02, -.02), (.425, -.01), (.415, .06), (.425, .30), (.455, .47), (.440, .490), (.02, .475)], rd=.014)(tl(p)), (-.52, -.52, 1.90), (.52, .56, 2.56), "head", .0128, 2000, uvk=1.1)
    H.add("gband", lambda p: U(torus((0, 0, .030), .428, .024), torus((0, 0, .470), .450, .020))(tl(p)), (-.52, -.54, 1.94), (.52, .56, 2.56), "head", .0095, 1700)
    H.add("peak", lambda p: I(ell((0, -.330, -.005), (.385, .330, .070)), lambda q: q[:, 1] + .250, lambda q: -(q[:, 2] + .020 + .16 * np.clip(-q[:, 1] - .40, 0, 1)), k=.018)(tl(p)), (-.44, -.76, 1.84), (.44, -.18, 2.10), "head", .0105, 760)
    cd = [(.36, -.265, .200), (.22, -.415, .130), (0, -.475, .100), (-.22, -.415, .130), (-.36, -.265, .200)]
    H.add("cord", lambda p: path(cd, [.017] * 5, .01)(tl(p)) + .004 * np.sin(p[:, 0] * 120), (-.44, -.58, 2.00), (.44, -.18, 2.28), "head", .0085, 520)
    H.add("star", lambda p: np.maximum(star5(tl(p)[:, 0], tl(p)[:, 2] - .290, .078), np.abs(tl(p)[:, 1] + .435) - .034) - .008, (-.18, -.54, 2.14), (.18, -.34, 2.46), "head", .0072, 420)
    pl = path([(0, -.330, .45), (0, -.340, .66), (0, -.260, .86), (0, -.110, .945)], [.050, .105, .118, .050], .03, ((1, 0, 0), .85))
    H.add("plume", lambda p: pl(tl(p)) + .013 * np.sin(np.arctan2(p[:, 0], p[:, 1] + .30) * 9 + 3 * np.sin(p[:, 2] * 24)) * ss(2.44, 2.56, p[:, 2]), (-.18, -.56, 2.38), (.18, .12, 3.02), "head", .0105, 1300)
    # ---- the banner
    W = lambda f: (lambda p: f(loc(p))); b0, b1 = G + (-.16, -1.70, -.16), G + (.16, .86, .16)
    H.add("pole", W(lambda q: path([(0, 0, -.80), (0, 0, 0), (0, 0, .7), (0, 0, 1.36)], [.026, .028, .028, .026], .01)(q) + .003 * np.sin(q[:, 2] * 34)), b0, b1, "handslot.r", .0090, 900)
    H.add("pgold", W(U(lathe([(.0, 1.36), (.050, 1.37), (.034, 1.42), (.066, 1.48), (.010, 1.66), (.0, 1.665)], rd=.006), cyl((0, 0, -.79), .040, .034, .012), *[torus((0, 0, z), .036, .012) for z in (Z0 - .02, Z1 + .02, .12, -.12)], k=.004)), b0, b1, "handslot.r", .0082, 1100)
    wv = lambda x: .050 * np.sin(x * 7.2) * ss(0, .35, x)
    cl = lambda q: np.maximum(np.maximum(np.abs(q[:, 1] - wv(q[:, 0]) - .018 * np.sin(q[:, 2] * 9 + q[:, 0] * 5) * ss(0, .3, q[:, 0])) * .92 - .009, np.abs(q[:, 2] - zc) - (Z1 - Z0) / 2 - .025 * np.sin(q[:, 0] * 6)), np.maximum(-q[:, 0], q[:, 0] - FX + .24 * (1 - np.abs(q[:, 2] - zc) / ((Z1 - Z0) / 2))) ) - .004
    def fw(v):
        u = np.clip(loc(v)[:, 0] / .245 - .5, 0, 3); return {"flag%d" % (i + 1): np.clip(1 - np.abs(u - i), 0, 1) for i in range(4)}
    H.add("cloth", W(cl), G + (-.03, -1.40, -.12), G + (1.04, -.42, .12), fw, .0098, 2600, uvk=1.2)
    # ---- the bugle in his left hand
    V = lambda f: (lambda p: f(ll(p))); c0, c1 = GL + (-.18, -.52, -.24), GL + (.18, .32, .22)
    H.add("bugle", V(U(path([(0, .055, -.24), (0, .055, .16), (0, .055, .30)], [.017, .021, .034], .01), lathe([(.020, .28), (.045, .34), (.118, .43), (.126, .45), (.110, .45), (.034, .34)], (0, .055, 0), rd=.006),
        path([(0, .055, .12), (0, -.015, .20), (0, -.095, .14), (0, -.095, -.10), (0, -.015, -.16), (0, .055, -.08)], [.018] * 6, .01), cyl((0, .055, -.262), .032, .016, .008), k=.006)), c0, c1, "handslot.l", .0080, 1700)
    return H

GLOSS = {"shako": .4, "peak": .8, "boot": .8, "bugle": .95, "hair": .4, "pony": .4, "buckle": .9, "belt": .4, "tunic": .15}
GOLDS = ("frog", "colgold", "epaul", "fringe", "cufg", "bootg", "gband", "cord", "star", "pgold", "bugle", "buckle")
LEG = ("boot", "pants")
def paint(name, p, n, ao):
    c = np.empty_like(p); gloss = np.full(len(p), GLOSS.get(name, .0)); glow = np.zeros(len(p)); x, y, z = p.T
    if name in GOLDS: gold(c, gloss, n)
    elif name in ("face", "ear", "nose"): skin(c, p, name, SKIN, (HAIR3 * .8, 1.808, .036, .0140), "f2705e", "smirk")
    elif name in ("hair", "pony"): c[:] = HAIR; a = np.arctan2(x, -(y - .05)) * 32 + z * 4 if name == "hair" else x * 70 + z * 7; c += (HAIR3 - c) * (ss(.45, .98, np.sin(a)) * .35 + (1 - ss(-.5, .4, n[:, 2])) * .30)[:, None]; c += (HAIR2 - c) * (np.exp(-((z - 1.885) / .04) ** 2) * .8 * (name == "hair"))[:, None]
    elif name in ("tunic", "sleeve", "skirt", "tails", "shako", "collar"):
        c[:] = MAG; c += (MAG2 - c) * (ss(.1, .98, n[:, 2]) * .40)[:, None]; c += (MAG3 - c) * ((1 - ss(-.8, .05, n[:, 2])) * .45)[:, None]
        if name == "tails": k = n[:, 1] < -.2; c = np.where(k[:, None], GOLD, c); k = z < .335; c = np.where((k & (n[:, 1] > -.2))[:, None], GOLD, c)
        if name == "skirt": k = z < .535; c = np.where(k[:, None], GOLD, c)
        if name == "shako": q = tl(p); k = q[:, 2] > .470; c = np.where((k & (np.hypot(q[:, 0], q[:, 1]) < .41))[:, None], MAG * .92, c); rr = np.hypot(q[:, 0], q[:, 1]); c = np.where((k & (np.abs(rr - .30) < .014))[:, None], GOLD, c); k = np.abs(np.sin(np.arctan2(q[:, 0], q[:, 1]) * 4)) > .985; c = np.where((k & (q[:, 1] > -.2))[:, None], MAG3, c)
    elif name in ("cuff", "sash", "pants", "plume"):
        c[:] = WHITE; c += (WHITE2 - c) * ((1 - ss(-.5, .5, n[:, 2])) * .7)[:, None]
        if name == "pants": k = np.abs(y - .0) < .026; c = np.where((k & (np.abs(x) > .19))[:, None], MAG, c)
        if name == "plume": k = np.sin(np.arctan2(x, y + .30) * 9 + 3 * np.sin(z * 24)) > .3; c += (WHITE2 - c) * (k * .55)[:, None]; k = 1 - ss(2.44, 2.54, z); c += (MAG - c) * k[:, None]
        if name == "sash": u = x * .78 + (z - .985) * .62; k = np.abs(np.abs(u) - .034) < .005; c = np.where(k[:, None], GOLD, c)
    elif name == "hand": c[:] = WHITE; c += (WHITE2 - c) * ((1 - ss(-.5, .5, n[:, 2])) * .7)[:, None]
    elif name in ("belt", "boot", "peak", "ribbon"): c[:] = NAVY; c += (NAVY2 - c) * (ss(.2, .95, n[:, 2]) * .55)[:, None]
    elif name == "pole": c[:] = WOOD; c *= (.88 + .2 * noise3(p, np.array([40., 5., 40.]), 4))[:, None]
    elif name == "cloth":
        q = loc(p); u, w = q[:, 0], q[:, 2] - (Z0 + Z1) / 2; hh = (Z1 - Z0) / 2; edge = FX - .24 * (1 - np.abs(w) / hh)
        c[:] = MAG; c += (MAG2 - c) * (ss(-.05, .05, .050 * np.cos(u * 7.2)) * .28)[:, None]; c += (MAG3 - c) * (ss(.0, .05, -.050 * np.cos(u * 7.2)) * .20)[:, None]
        k = (np.abs(np.abs(w) - (hh - .050)) < .015) | (np.abs(u - edge + .070) < .020); c = np.where(k[:, None], GOLD, c)
        k = star4(u - .40, w, .245) < 0; c = np.where(k[:, None], WHITE, c); k = (star4(u - .40, w, .285) < 0) & ~k; c = np.where(k[:, None], MAG3, c)
        d = (u - .40) ** 2 + w ** 2; k = d < .0016; c = np.where(k[:, None], GOLD, c); glow[:] = .10
    return np.clip(c, 0, 1), gloss, glow
EYES = dict(FACE_EYES)
