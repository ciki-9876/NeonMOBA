"""霓虹漂移者：深夜的街头快手。青色刺猬头、一块会显示表情的发光眼镜、毛领短夹克、两条发光飘带，右手一把脉冲枪。"""
import numpy as np
from sdf import *
from kit import Hero, ss, noise3, hexc
from aegis import limb
from common import *
SKIN, HAIR, HAIR2, HAIR3 = hexc("f0c4a2"), hexc("25cfe6"), hexc("d6fffb"), hexc("1773b4")
JKT, JKT2, FUR, FUR2, INK, INK2 = hexc("4a2bb8"), hexc("8a62f4"), hexc("f6f2ff"), hexc("b9aee4"), hexc("1a1738"), hexc("3a3570")
CY, MG, WHITE, STEEL = hexc("6ff6ff"), hexc("ff5fe0"), hexc("f4f6ff"), hexc("a5aecb")
VIS = off(SKULL, .062)

def build():
    H = Hero("drift")
    H.bones = [(f"rib{s}{i + 1}", a, b, "chest" if i == 0 else f"rib{s}{i}") for s, q in (("l", 1), ("r", -1)) for i, (a, b) in enumerate((((.10 * q, .24, 1.20), (.16 * q, .40, 1.02)), ((.16 * q, .40, 1.02), (.21 * q, .54, .78)), ((.21 * q, .54, .78), (.25 * q, .66, .52))))]
    tr = U(ell((0, 0, 1.00), (.240, .178, .212)), cone((0, 0, .92), (0, 0, .66), .178, .170), ell((0, 0, .57), (.205, .178, .145)), k=.09)
    H.add("shirt", tr, (-.31, -.27, .4), (.31, .27, 1.24), body_w, .013, 800)
    jk = lathe([(.10, 1.250), (.245, 1.205), (.318, 1.08), (.322, .93), (.300, .800), (.288, .762), (.24, .90)], sq=(1.0, .84), rd=.022)
    gap = lambda p: np.abs(p[:, 0]) - (.060 + .050 * ss(.80, 1.15, p[:, 2]))
    puff = lambda p: jk(p) + .009 * np.cos((p[:, 2] - .80) * 58) * (np.abs(p[:, 0]) > .02)
    H.add("jacket", S(puff, lambda p: np.maximum(gap(p), p[:, 1]), off(tr, .008), k=.02), (-.40, -.34, .72), (.40, .34, 1.29), body_w, .0115, 2300)
    H.add("jacket_rim", I(shell(off(jk, .006), .020), rbox((0, 0, .795), (.8, .8, .036), .012), lambda p: -np.maximum(gap(p), p[:, 1]), k=.012), (-.42, -.36, .73), (.42, .36, .87), body_w, .0095, 1000)
    H.add("zip", I(shell(off(jk, .010), .012), lambda p: np.abs(gap(p) - .014) - .013, lambda p: p[:, 1] + .02, rbox((0, 0, .985), (.5, .5, .175), .01), k=.006), (-.20, -.36, .78), (.20, .0, 1.18), body_w, .0075, 620)
    fr = U(torus((0, .015, 1.268), .205, .092, sq=(1.14, 1.0)), k=0)
    fur = lambda p: S(fr, lambda q: np.maximum(np.abs(q[:, 0]) - .070, q[:, 1] + .02), k=.04)(p) + .026 * (noise3(p, np.array([17., 17., 17.]), 5) - .5) + .012 * np.sin(np.arctan2(p[:, 0], p[:, 1]) * 26 + p[:, 2] * 30)
    H.add("fur", fur, (-.38, -.36, 1.12), (.38, .36, 1.42), "chest", .0120, 1700)
    H.add("belt", torus((0, 0, .645), .218, .034, sq=(1.0, .88)), (-.3, -.3, .58), (.3, .3, .71), "hips", .010, 460)
    H.add("lamp", rbox((0, -.222, .645), (.046, .018, .034), .010), (-.08, -.26, .59), (.08, -.18, .70), "hips", .0070, 160)
    H.add("pouch", rbox((.222, .02, .575), (.050, .085, .075), .024), (.14, -.10, .47), (.30, .14, .68), "hips", .0095, 300)
    # ---- two ribbons of light from under the collar
    for s in (1, -1):
        rb = path([(.10 * s, .24, 1.19), (.16 * s, .40, 1.02), (.21 * s, .54, .78), (.25 * s, .66, .50), (.27 * s, .72, .38)], [.052, .062, .070, .074, .020], .02, ((.25 * s, 1, .6), .20))
        ch = [f"rib{'l' if s > 0 else 'r'}{i}" for i in (1, 2, 3)]
        def rw(v, ch=ch): t = np.interp(-v[:, 2], [-1.20, -1.02, -.78, -.50], [0., 1., 2., 3.]); return {b: np.clip(1 - np.abs(np.clip(t - .5, 0, 2) - i), 0, 1) for i, b in enumerate(ch)}
        H.add("ribbon", rb, (min(0, .40 * s), .14, .30), (max(0, .40 * s), .84, 1.30), rw, .0100, 620)
    # ---- legs: slim, a band of light at the knee, big sneakers
    H.add("pants", U(cone((.140, 0, .55), (.171, 0, .34), .118, .100), cone((.171, 0, .34), (.171, .01, .15), .100, .084), k=.05), (-.02, -.2, .06), (.36, .2, .72), limb("lowerleg.l", "upperleg.l", .24, .36, 2), .012, 480, True)
    H.add("lamp", torus((.171, .004, .300), .100, .012), (.04, -.14, .27), (.30, .14, .33), "lowerleg.l", .0075, 380, True)
    bt = U(ell((.171, -.118, .085), (.108, .185, .090)), ell((.171, .015, .110), (.108, .125, .118)), cone((.171, .01, .12), (.171, .01, .205), .098, .106), k=.05); bt = I(bt, half((0, 0, -1), -.030), half((0, 0, 1), .222), k=.016)
    H.add("shoe", bt, (.02, -.34, .01), (.33, .18, .25), foot_w, .0100, 760, True)
    sl = I(U(ell((.171, -.118, .035), (.122, .200, .090)), ell((.171, .015, .035), (.122, .145, .090)), k=.04), half((0, 0, 1), .056), half((0, 0, -1), .0), k=.012)
    H.add("sole", sl, (.02, -.35, -.02), (.33, .19, .08), foot_w, .0095, 520, True)
    # ---- arms: puffed sleeves in rings, gloves
    sv = U(ell((.265, 0, 1.115), (.130, .132, .128)), cone((.28, 0, 1.110), (.48, 0, 1.107), .116, .108), cone((.48, 0, 1.107), (.68, 0, 1.107), .108, .092), k=.04)
    H.add("sleeve", lambda p: sv(p) + .010 * np.cos(p[:, 0] * 52), (.10, -.2, .93), (.76, .2, 1.29), limb("upperarm.l", "lowerarm.l", .38, .52), .0120, 900, True)
    H.add("cuff", cyl((.700, 0, 1.107), .096, .030, .016, axis=0), (.65, -.13, .98), (.75, .13, 1.24), "lowerarm.l", .009, 300, True)
    H.add("lamp", torus((.735, 0, 1.107), .078, .012, axis=0), (.70, -.11, 1.0), (.77, .11, 1.22), "lowerarm.l", .0070, 340, True)
    hands(H)
    face(H)
    # ---- the glasses: one curved screen from ear to ear
    H.add("glass", I(VIS, rbox((0, -.20, 1.700), (.46, .44, .112), .075), half((0, 1, 0), .040), k=.014), (-.54, -.54, 1.56), (.54, .08, 1.84), "head", .0115, 1500, uvk=1.1)
    H.add("frame", I(shell(off(SKULL, .068), .018), S(rbox((0, -.20, 1.700), (.50, .46, .134), .09), rbox((0, -.20, 1.700), (.60, .60, .100), .07), k=.006), half((0, 1, 0), .050), k=.008), (-.56, -.56, 1.54), (.56, .09, 1.86), "head", .0095, 1700)
    H.add("clip", rbox((.488, .075, 1.700), (.030, .070, .080), .024), (.43, -.02, 1.60), (.54, .18, 1.80), "head", .0095, 260, True)
    H.add("lamp", rbox((.518, .075, 1.700), (.010, .044, .018), .008), (.49, .01, 1.66), (.545, .14, 1.74), "head", .0065, 140, True)
    # ---- hair: shaved sides, everything else blown up and back
    scalp = I(off(SKULL, .050), U(half((0, .75, -1), -1.86), half((0, -1, 0), -.10), k=.05), half((0, 0, -1), -1.46), k=.03)
    L = []
    for x, y0, h, b, w in ((0, -.30, .40, -.20, .115), (-.15, -.27, .36, -.14, .110), (.15, -.27, .38, -.12, .110), (-.28, -.18, .28, -.02, .105), (.28, -.18, .27, -.04, .105), (-.08, -.08, .42, .10, .125), (.10, -.06, .40, .14, .125), (-.25, .04, .30, .18, .120), (.25, .04, .31, .20, .120), (0, .16, .34, .30, .130), (-.20, .24, .22, .34, .120), (.20, .24, .22, .34, .120)):
        zb = 2.12 - .30 * (x * x + (y0 - .02) ** 2) * 2.2; tip = (x * 1.75 + .03, y0 + b, zb + h)
        L.append(lock([(x, y0, zb - .06), (x * 1.28 + .01, y0 + b * .35, zb + h * .52), tip], [w, w * .72, .010], .72, (.4 * np.sign(x + 1e-6), .4, 1)))
    for s in (1, -1): L += [lock([(.30 * s, .28, 1.92), (.40 * s, .36, 1.70), (.36 * s, .46, 1.50)], [.13, .10, .012], .7, (.6 * s, 1, 0)), lock([(.11 * s, .36, 1.84), (.16 * s, .47, 1.60), (.10 * s, .52, 1.40)], [.14, .105, .012], .7)]
    L += [lock([(-.10, -.32, 2.06), (-.19, -.50, 1.985), (-.27, -.52, 1.855)], [.085, .058, .008], .7)]
    H.add("hair", lambda p, f=U(scalp, *L, k=.045): f(p) + .0035 * np.sin(np.arctan2(p[:, 0], -(p[:, 1] - .05)) * 34 + p[:, 2] * 6), (-.70, -.66, 1.36), (.70, .72, 2.68), "head", .0130, 4300, uvk=1.1)
    H.add("ring_ear", torus((-.470, -.03, 1.575), .036, .010, axis=1), (-.53, -.06, 1.52), (-.41, .0, 1.63), "head", .0055, 200)
    # ---- the pulse gun
    W = lambda f: (lambda p: f(loc(p))); b0, b1 = G + (-.16, -.98, -.20), G + (.16, .36, .24)
    H.add("gn_body", W(U(rbox((0, .062, .120), (.062, .072, .205), .034), rbox((0, .020, -.085), (.046, .080, .055), .028), cone((0, -.02, .0), (0, -.10, -.03), .034, .038), k=.02)), b0, b1, "handslot.r", .0095, 900)
    H.add("gn_white", W(U(rbox((0, .128, .110), (.040, .022, .165), .016), rbox((.062, .062, .130), (.014, .036, .120), .010), rbox((-.062, .062, .130), (.014, .036, .120), .010), k=.004)), b0, b1, "handslot.r", .0080, 700)
    H.add("gn_barrel", W(U(cone((0, .066, .30), (0, .066, .66), .036, .036), cyl((0, .066, .70), .062, .036, .014), k=.01)), b0, b1, "handslot.r", .0085, 520)
    H.add("lamp", W(U(*[torus((0, .066, z), .062 - .004 * i, .016) for i, z in enumerate((.385, .455, .525, .595))], torus((0, .066, .738), .044, .014))), b0, b1, "handslot.r", .0075, 1300)
    H.add("core", W(U(ell((0, .066, .735), (.038, .038, .022)), ell((0, .150, -.02), (.030, .026, .055)))), b0, b1, "handslot.r", .0075, 260)
    return H

GLOSS = {"glass": .9, "frame": .7, "gn_body": .6, "gn_white": .55, "gn_barrel": .8, "shoe": .45, "jacket": .40, "sleeve": .40, "hair": .3, "belt": .3}
def paint(name, p, n, ao):
    c = np.empty_like(p); gloss = np.full(len(p), GLOSS.get(name, .0)); glow = np.zeros(len(p)); x, y, z = p.T
    if name in ("face", "ear", "nose"): skin(c, p, name, SKIN, None, "ff8a70", "smirk", 1.88)
    elif name == "hand": c[:] = INK; k = np.abs(x) < .765; c = np.where(k[:, None], WHITE, c)
    elif name == "hair":
        c[:] = HAIR; k = ss(2.16, 2.46, z + .04 * np.sin(x * 30)); c += (HAIR2 - c) * (k * .90)[:, None]; k = 1 - ss(1.62, 1.98, z); c += (HAIR3 - c) * (k * .75)[:, None]
        k = ss(.60, .98, np.sin(np.arctan2(x, -(y - .05)) * 34 + z * 6)); c += (HAIR3 - c) * (k * .30)[:, None]; k = np.exp(-((z - 2.10 - .02 * np.sin(x * 22)) / .035) ** 2) * (y < .1); c += (HAIR2 - c) * (k * .55)[:, None]
    elif name in ("jacket", "sleeve"):
        c[:] = JKT; c += (JKT2 - c) * (ss(.1, .98, n[:, 2]) * .50)[:, None]
        if name == "jacket":
            u = np.abs(x); v = z - .985; k = (y > 0) * (band(np.abs(v + .55 * (u - .09)), .0, .015) * (u < .16) + band(np.abs(v + .075 + .55 * (u - .09)), .0, .009) * (u < .13)); c += (CY - c) * np.clip(k, 0, 1)[:, None]; glow[:] = .7 * np.clip(k, 0, 1)      # two chevrons on the back
            inside = (x * n[:, 0] + y * n[:, 1]) < 0; c = np.where(inside[:, None], INK2, c); glow = np.where(inside, 0, glow)
        else: k = band(np.abs(x), .395, .013); c += (CY - c) * k[:, None]; glow[:] = .7 * k; k = band(np.abs(x), .440, .007); c += (MG - c) * k[:, None]; glow = np.maximum(glow, .6 * k)
    elif name in ("jacket_rim", "cuff"): c[:] = INK; k = np.abs((np.arctan2(x, y) * 24 / np.pi if name == "jacket_rim" else np.arctan2(y, z - 1.107) * 10 / np.pi) % 1 - .5) < .12; c = np.where(k[:, None], INK2, c)
    elif name == "zip": c[:] = WHITE
    elif name == "fur": c[:] = FUR; q = noise3(p, np.array([24., 24., 24.]), 3); c += (FUR2 - c) * (ss(.35, .80, q) * .7)[:, None]
    elif name == "shirt": c[:] = INK; k = band(z, 1.02, .010) * (y < 0) * (np.abs(x) < .09); c += (MG - c) * k[:, None]; glow[:] = .6 * k
    elif name in ("belt", "pouch"): c[:] = INK2
    elif name == "ribbon": t = ss(.45, 1.15, z); c[:] = MG; c += (CY - c) * t[:, None]; k = np.abs(np.abs(x) - np.interp(-z, [-1.2, -1.02, -.78, -.5], [.10, .16, .21, .25])) < .012; c += (1 - c) * (k * .6)[:, None]; glow[:] = .55 + .25 * k
    elif name == "pants": c[:] = INK * 1.15; k = band(np.abs(x), .262, .008) * (np.abs(y) < .03); c += (MG - c) * k[:, None]
    elif name == "shoe":
        c[:] = WHITE; k = (y < -.175) * (z < .13); c = np.where(k[:, None], FUR2, c); q = (y + z * .8); k = band(q, .02, .018) * (np.abs(np.abs(x) - .171) > .07); c += (CY * .8 - c) * k[:, None]; k = z > .195; c = np.where(k[:, None], INK2, c)
        k = (np.abs(np.abs(x) - .171) < .050) & (np.abs((z * 30 + y * 12) % 1 - .5) < .18) & (n[:, 1] < 0) & (z > .10); c = np.where(k[:, None], JKT, c)
    elif name in ("sole", "lamp", "core"): c[:] = CY; c += (1 - c) * (.55 if name == "core" else .1); glow[:] = .85 if name != "sole" else .7
    elif name == "glass": c[:] = hexc("120f30"); c += (hexc("3b2f9c") - c) * (ss(1.66, 1.82, z) * .7)[:, None]; k = (np.abs(((x + z * .7) % .62) - .10) < .020); c += (hexc("8f86ff") - c) * (k * .30)[:, None]
    elif name in ("frame", "clip"): c[:] = WHITE if name == "frame" else INK2; c += (STEEL - c) * (1 - ss(-.5, .5, n[:, 2]))[:, None] * (.6 if name == "frame" else 0)
    elif name == "ring_ear": gold(c, gloss, n)
    elif name == "gn_body": c[:] = INK2 * 1.05; c += (JKT2 - c) * (ss(.2, .95, n[:, 2]) * .3)[:, None]
    elif name == "gn_white": c[:] = WHITE
    elif name == "gn_barrel": c[:] = STEEL
    return np.clip(c, 0, 1), gloss, glow
EYES = {"kind": "visor", "x": .172, "z": 1.700, "w": .150, "h": .118, "lift": .010, "f": VIS}
