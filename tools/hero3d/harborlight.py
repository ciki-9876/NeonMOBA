"""归灯：灯塔看守人的女儿。头上一座小灯塔当帽子（灯会亮）、两条姜色长辫、青绿雨衣配海员大翻领、长围巾，手里的弯头杖挂着一盏灯。"""
import numpy as np
from sdf import *
from kit import Hero, ss, noise3, hexc
from aegis import limb, chain_w
from common import *
SKIN, HAIR, HAIR2, HAIR3 = hexc("fbd3b8"), hexc("ec7f3c"), hexc("ffcb80"), hexc("9c3f22")
TEAL, TEAL2, TEAL3, CREAM, CREAM2, RED, RED2, WARM, WOOD, WOOD2, IRON = hexc("17917f"), hexc("6fe0c4"), hexc("0c4a52"), hexc("fff6e4"), hexc("d9cdb8"), hexc("e0343e"), hexc("ff8f86"), hexc("ffd76a"), hexc("8a5330"), hexc("d59a5c"), hexc("24505a")
HO = (0, .04, 2.030)
def tl(p): r = np.radians(9.); q = p - np.array(HO); c, s = np.cos(r), np.sin(r); return np.stack([q[:, 0], c * q[:, 1] - s * q[:, 2], s * q[:, 1] + c * q[:, 2]], -1)
HK = (.245, 0, .90)                                    # where the lantern hangs (weapon space)
def lw(q): return (G[0] + q[0], G[1] - q[2], G[2] + q[1])

def build():
    H = Hero("harborlight")
    H.bones = [("lant1", lw((HK[0], 0, HK[2])), lw((HK[0], 0, .74)), "handslot.r"), ("lant2", lw((HK[0], 0, .74)), lw((HK[0], 0, .46)), "lant1"),
        ("scarf1", (.10, .20, 1.24), (.14, .34, 1.02), "chest"), ("scarf2", (.14, .34, 1.02), (.17, .44, .78), "scarf1"), ("scarf3", (.17, .44, .78), (.19, .52, .54), "scarf2")]
    # ---- a long raincoat, two rows of buttons, a cream hem
    rb = lathe([(.10, 1.25), (.220, 1.20), (.262, 1.08), (.240, .92), (.212, .79), (.246, .64), (.318, .42), (.386, .20), (.402, .128), (.372, .112), (.24, .30)], sq=(1.0, .88), rd=.016)
    fold = lambda p: rb(p) + .013 * np.cos(np.arctan2(p[:, 0], p[:, 1]) * 8) * (1 - ss(.22, .74, p[:, 2]))
    H.add("robe", fold, (-.46, -.42, .08), (.46, .42, 1.30), robe_w, .0112, 2900)
    H.add("hem", I(shell(off(fold, .006), .020), rbox((0, 0, .168), (.6, .6, .040), .014), k=.016), (-.48, -.44, .10), (.48, .44, .24), robe_w, .009, 1300)
    H.add("placket", I(shell(off(rb, .010), .014), lambda p: np.abs(p[:, 0]) - (.085 + .05 * np.clip(.8 - p[:, 2], 0, 1)), lambda p: p[:, 1] + .05, rbox((0, 0, .66), (.5, .6, .50), .01), k=.008), (-.20, -.42, .16), (.20, -.04, 1.18), robe_w, .0092, 900)
    H.add("button", U(*[ell((s * (.062 + .035 * max(0, .8 - z)), yy, z), (.024, .018, .024)) for s in (1, -1) for z, yy in ((1.02, -.248), (.875, -.232), (.60, -.250), (.45, -.300))]), (-.14, -.36, .40), (.14, -.18, 1.08), robe_w, .0070, 900)
    H.add("belt", torus((0, 0, .765), .210, .036, sq=(1.0, .88)), (-.3, -.3, .68), (.3, .3, .85), "spine", .010, 520)
    H.add("buckle", torus((0, -.222, .765), .046, .014, axis=1), (-.08, -.27, .70), (.08, -.18, .83), "spine", .0065, 260)
    H.add("pocket", rbox((.235, -.12, .545), (.075, .075, .070), .026), (.13, -.23, .45), (.34, .0, .64), robe_w, .0095, 320)
    # ---- the sailor collar and the scarf
    cl = lathe([(.10, 1.270), (.215, 1.230), (.315, 1.12), (.352, 1.000), (.340, .985), (.23, 1.08)], sq=(1.0, .88), rd=.012)
    H.add("cape", S(cl, lambda p: np.maximum(np.abs(p[:, 0]) - .20 * np.clip((1.24 - p[:, 2]) / .26, 0, 1) if False else np.abs(p[:, 0]) - .055, p[:, 1]), k=.012), (-.42, -.38, .95), (.42, .38, 1.32), "chest", .0100, 1500)
    sf = U(torus((0, .0, 1.300), .195, .066, sq=(1.12, 1.0)), rot(torus((0, .0, 1.245), .205, .052, sq=(1.12, 1.0)), 0, 7, (0, 0, 1.245)), k=.012)
    knit = lambda p: .006 * np.sin(np.arctan2(p[:, 0], p[:, 1]) * 34 + p[:, 2] * 46)
    H.add("scarf", lambda p: sf(p) + knit(p), (-.34, -.34, 1.14), (.34, .34, 1.40), "chest", .0100, 1300)
    tb = path([(.09, .17, 1.25), (.14, .34, 1.02), (.17, .44, .78), (.19, .52, .52)], [.070, .082, .088, .086], .02, ((.2, 1, .45), .24))
    def sw(v): t = np.interp(-v[:, 2], [-1.24, -1.02, -.78, -.54], [0., 1., 2., 3.]); return {f"scarf{i + 1}": np.clip(1 - np.abs(np.clip(t - .5, 0, 2) - i), 0, 1) for i in range(3)}
    H.add("scarftail", tb, (.0, .08, .42), (.32, .66, 1.34), sw, .0100, 860)
    H.add("fringe", U(*[cone((.12 + .035 * i, .515, .500), (.115 + .038 * i, .545, .425), .016, .010) for i in range(5)]), (.06, .46, .38), (.32, .60, .54), "scarf3", .0075, 420)
    H.add("shin", cone((.171, 0, .42), (.171, .012, .12), .080, .076), (.05, -.12, .06), (.30, .14, .52), limb("lowerleg.l", "upperleg.l", .26, .34, 2), .012, 200, True)
    boots(H, .23, 1.06)
    # ---- sleeves with wide turned cuffs
    sv = U(ell((.250, 0, 1.115), (.106, .112, .108)), cone((.27, 0, 1.110), (.47, 0, 1.105), .098, .098), cone((.47, 0, 1.105), (.68, 0, 1.095), .098, .112), k=.03)
    H.add("sleeve", lambda p: sv(p) + .005 * np.sin(p[:, 0] * 44), (.10, -.2, .94), (.74, .2, 1.27), limb("upperarm.l", "lowerarm.l", .38, .52), .0115, 700, True)
    H.add("cuff", cyl((.685, 0, 1.095), .126, .046, .020, axis=0), (.62, -.16, .94), (.76, .16, 1.25), "lowerarm.l", .0095, 420, True)
    hands(H); face(H)
    # ---- hair: a parted fringe, two braids over the shoulders
    sc = I(off(SKULL, .055), U(half((0, .55, -1), -1.80), half((0, -1, 0), -.12), k=.06), half((0, 0, -1), -1.42), k=.03)
    L = [lock([(x, -.25, 2.12), (x * 1.6 + .02, -.470 + .8 * x * x, 1.985), (x * 2.0 + .03 * np.sign(x), -.485 + 1.0 * x * x, zz)], [.115, .088, .012], .6) for x, zz in ((-.17, 1.725), (-.09, 1.800), (.06, 1.800), (.15, 1.725))]
    for s in (1, -1): L += [lock([(.27 * s, -.05, 2.02), (.452 * s, -.13, 1.80), (.455 * s, -.18, 1.56), (.43 * s, -.20, 1.42)], [.130, .098, .070, .030], .66, (1, 0, 0)), lock([(.24 * s, .26, 1.98), (.37 * s, .32, 1.72), (.40 * s, .16, 1.46), (.42 * s, -.06, 1.36)], [.17, .13, .10, .06], .72, (.6 * s, 1, 0))]
    L += [lock([(0, .34, 1.98), (0, .45, 1.72), (0, .42, 1.50)], [.18, .14, .04], .7)]
    H.add("hair", lambda p, f=U(sc, *L, k=.045): np.maximum(f(p) + .0035 * np.sin(np.arctan2(p[:, 0], -(p[:, 1] - .05)) * 30 + p[:, 2] * 3), tl(p)[:, 2] + .012), (-.64, -.62, 1.28), (.64, .62, 2.28), "head", .0135, 3300, uvk=1.1)
    for s in (1, -1):
        B = [(.435 * s, -.130, 1.400), (.425 * s, -.205, 1.290), (.405 * s, -.270, 1.180), (.385 * s, -.315, 1.070), (.370 * s, -.340, .965)]
        H.add("braid", U(*[rot(ell(tuple(np.array(q) + (.022 * (1 if i % 2 else -1), 0, 0)), (.080 - .005 * i, .070 - .004 * i, .088)), 1, 32 * (1 if i % 2 else -1), q) for i, q in enumerate(B)], cone((.365 * s, -.350, .90), (.360 * s, -.370, .765), .058, .012), k=.022), (min(.24 * s, .56 * s), -.46, .72), (max(.24 * s, .56 * s), -.02, 1.50), "head", .0105, 1100)
        H.add("bow", torus((.367 * s, -.346, .912), .050, .020), (.367 * s - .09, -.44, .86), (.367 * s + .09, -.25, .96), "head", .0080, 280)
    # ---- the hat is a lighthouse: brim, striped tower, gallery, the light, the red roof
    H.add("brim", lambda p: (np.maximum(np.abs(tl(p)[:, 2] - .10 * np.clip(np.hypot(tl(p)[:, 0], tl(p)[:, 1]) - .42, 0, 1) - .06 * np.clip(-tl(p)[:, 1] - .30, 0, 1)) - .016, np.hypot(tl(p)[:, 0], tl(p)[:, 1]) - .600) * .9 - .010), (-.68, -.70, 1.88), (.68, .70, 2.24), "head", .0120, 1700)
    H.add("tower", lambda p: lathe([(.02, -.02), (.440, .0), (.405, .10), (.300, .24), (.232, .42), (.222, .455), (.02, .46)], rd=.012)(tl(p)), (-.50, -.48, 1.92), (.50, .60, 2.54), "head", .0125, 1900, uvk=1.1)
    H.add("gallery", lambda p: U(cyl((0, 0, .472), .275, .018, .012), torus((0, 0, .555), .262, .013), *[cone((.262 * np.cos(a), .262 * np.sin(a), .48), (.262 * np.cos(a), .262 * np.sin(a), .555), .011, .011) for a in np.arange(8) * np.pi / 4], k=.004)(tl(p)), (-.32, -.30, 2.42), (.32, .42, 2.66), "head", .0085, 1500)
    H.add("light", lambda p: cyl((0, 0, .560), .150, .085, .030)(tl(p)), (-.20, -.18, 2.44), (.20, .30, 2.74), "head", .0100, 460)
    H.add("frame", lambda p: U(*[cone((.158 * np.cos(a), .158 * np.sin(a), .48), (.158 * np.cos(a), .158 * np.sin(a), .65), .012, .012) for a in np.arange(6) * np.pi / 3 + .3])(tl(p)), (-.22, -.20, 2.44), (.22, .32, 2.76), "head", .0080, 760)
    H.add("roof", lambda p: U(lathe([(.02, .640), (.235, .645), (.228, .672), (.110, .765), (.040, .840), (.02, .845)], rd=.010), sph((0, 0, .875), .036), k=.008)(tl(p)), (-.30, -.24, 2.58), (.30, .46, 2.98), "head", .0100, 900)
    # ---- the crook with the lantern
    W = lambda f: (lambda p: f(loc(p))); b0, b1 = G + (-.20, -1.30, -.20), G + (.46, .80, .20)
    pole = path([(0, 0, -.72), (0, 0, .0), (0, 0, .92), (.035, 0, 1.075), (.135, 0, 1.140), (.225, 0, 1.090), (.245, 0, .985), (.200, 0, .930)], [.026, .029, .029, .030, .030, .027, .023, .014], .015)
    H.add("cr_wood", W(lambda q: pole(q) + .003 * np.sin(q[:, 2] * 34)), b0, b1, "handslot.r", .0088, 1100)
    H.add("cr_iron", W(U(cyl((0, 0, .80), .040, .032, .010), cyl((0, 0, -.70), .038, .040, .012), k=.004)), b0, b1, "handslot.r", .0085, 420)
    H.add("cr_wrap", W(U(*[rot(torus((0, 0, z), .033, .013), 1, 9, (0, 0, z)) for z in (-.07, -.035, .0, .035, .07)])), b0, b1, "handslot.r", .0072, 860)
    x0 = HK[0]
    H.add("lt_iron", W(U(torus((x0, 0, .905), .030, .010, axis=1), torus((x0, 0, .845), .040, .010, axis=1), cone((x0, 0, .74), (x0, 0, .81), .105, .020), cyl((x0, 0, .735), .115, .014, .008), cyl((x0, 0, .450), .115, .024, .010), *[cone((x0 + .100 * np.cos(a), .100 * np.sin(a), .455), (x0 + .100 * np.cos(a), .100 * np.sin(a), .735), .011, .011) for a in np.arange(4) * np.pi / 2 + .78], k=.004)), G + (.06, -.98, -.18), G + (.44, -.38, .18), "lant2", .0082, 1700)
    H.add("lt_glass", W(cyl((x0, 0, .593), .080, .112, .030)), G + (.10, -.76, -.14), G + (.38, -.42, .14), "lant2", .0085, 420)
    return H

GLOSS = {"hair": .35, "braid": .35, "boot": .45, "robe": .35, "sleeve": .35, "tower": .4, "roof": .6, "lt_iron": .7, "cr_iron": .8, "gallery": .6, "light": .7, "lt_glass": .7}
GOLDS = ("button", "buckle", "cr_iron")
def paint(name, p, n, ao):
    c = np.empty_like(p); gloss = np.full(len(p), GLOSS.get(name, .0)); glow = np.zeros(len(p)); x, y, z = p.T
    if name in GOLDS: gold(c, gloss, n)
    elif name in ("face", "ear", "nose"):
        skin(c, p, name, SKIN, (HAIR3, 1.812, .030, .0115), "ff7f68", "smile")
        if name == "face":                                                                       # freckles
            for dx, dz in ((.20, 1.600), (.245, 1.612), (.285, 1.596), (.225, 1.580), (.265, 1.578)): k = np.hypot(np.abs(x) - dx, z - dz) < .0075; c = np.where((k & (y < 0))[:, None], SKIN * np.array([.80, .60, .50]), c)
    elif name in ("hair", "braid"):
        c[:] = HAIR; k = np.exp(-((z - 1.975 - .024 * np.sin(np.arctan2(x, -y) * 13)) / .05) ** 2) * (name == "hair"); c += (HAIR2 - c) * (k * .85)[:, None]
        if name == "hair": k = ss(.60, .98, np.sin(np.arctan2(x, -(y - .05)) * 30 + z * 3)); c += (HAIR3 - c) * (k * .30 + (1 - ss(1.42, 1.72, z)) * .30)[:, None]
        else: k = np.sin((x + np.abs(z)) * 90) > .55; c += (HAIR3 - c) * (k * .30)[:, None]; c += (HAIR2 - c) * (ss(.2, .95, n[:, 2]) * .45)[:, None]
    elif name in ("robe", "sleeve", "pocket", "placket"):
        c[:] = TEAL; c += (TEAL2 - c) * (ss(.1, .98, n[:, 2]) * .45)[:, None]; c += (TEAL3 - c) * ((1 - ss(.14, .56, z)) * .35 * (name == "robe") + (1 - ss(-.7, .0, n[:, 2])) * .35)[:, None]
        if name == "placket": k = np.abs(x) > .070 + .05 * np.clip(.8 - z, 0, 1); c = np.where(k[:, None], TEAL3, c)
        if name == "robe": f = np.cos(np.arctan2(x, y) * 8) * (1 - ss(.22, .74, z)); c += (TEAL3 - c) * (ss(.2, .95, f) * .30)[:, None]
    elif name in ("hem", "cuff", "cape"):
        c[:] = CREAM; c += (CREAM2 - c) * (1 - ss(-.4, .5, n[:, 2]))[:, None] * .7
        if name == "cape": r = np.hypot(x, y / .88); k = band(r, .300, .008) + band(r, .272, .005); c += (TEAL - c) * np.clip(k, 0, 1)[:, None]
        if name == "cuff": k = band(np.abs(x), .652, .008); c += (TEAL - c) * k[:, None]
    elif name in ("scarf", "scarftail", "fringe"):
        c[:] = CREAM
        if name == "scarf": k = ((np.arctan2(x, y) * 5 / np.pi + z * 2) % 1) < .5
        elif name == "scarftail": k = ((z * 7.4) % 1) < .5
        else: k = np.zeros(len(p), bool)
        c = np.where(k[:, None], RED, c); q = np.sin((x + y) * 130) * np.sin(z * 130); c *= (.93 + .10 * q)[:, None]
    elif name == "belt": c[:] = WOOD
    elif name == "shin": c[:] = CREAM; k = ((z * 16) % 1) < .5; c = np.where(k[:, None], TEAL3, c)
    elif name == "boot": c[:] = WARM * np.array([1, .92, .75]); c += (hexc("c98a1c") - c) * ((1 - ss(-.5, .3, n[:, 2])) * .7)[:, None]
    elif name == "hand": c[:] = SKIN
    elif name == "bow": c[:] = RED
    elif name == "brim": c[:] = TEAL; c += (TEAL2 - c) * (ss(.3, .98, n[:, 2]) * .30)[:, None]; k = np.hypot(tl(p)[:, 0], tl(p)[:, 1]) > .565; c = np.where(k[:, None], CREAM, c)
    elif name == "tower": q = tl(p)[:, 2]; c[:] = CREAM; k = ((q > .085) & (q < .185)) | ((q > .285) & (q < .365)); c = np.where(k[:, None], RED, c); k = (np.abs(tl(p)[:, 0]) < .035) & (tl(p)[:, 1] < 0) & (np.abs(q - .235) < .030); c = np.where(k[:, None], WARM, c); glow[:] = .8 * k; c += (1 - c) * (ss(.3, .95, n[:, 2]) * .15)[:, None]
    elif name in ("gallery", "frame", "lt_iron"): c[:] = IRON; c += (TEAL2 - c) * (ss(.1, .95, n[:, 2]) * .35)[:, None]
    elif name == "roof": c[:] = RED; c += (RED2 - c) * (ss(.1, .95, n[:, 2]) * .45)[:, None]
    elif name in ("light", "lt_glass"):
        c[:] = WARM; q = p if name == "light" else loc(p); d = np.hypot(q[:, 0] - (0 if name == "light" else HK[0]), 0); c += (hexc("fffbe4") - c) * (ss(.0, .9, np.abs(n[:, 1]) if name == "light" else np.abs(n[:, 2])) * .7)[:, None]; glow[:] = .95
    elif name == "cr_wood": c[:] = WOOD; q = noise3(p, np.array([40., 6., 40.]), 4); c += (WOOD2 - c) * (q * .55)[:, None]
    elif name == "cr_wrap": c[:] = RED
    return np.clip(c, 0, 1), gloss, glow
EYES = dict(FACE_EYES)
