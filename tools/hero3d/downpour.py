"""疾雨：下雨天最高兴的小孩。小黄鸭雨衣（橙色鸭嘴当帽檐、两只黑眼睛、一撮呆毛、一截短尾巴），蓝头发，背一只水罐，双手各一把水枪。"""
import numpy as np
from sdf import *
from kit import Hero, ss, noise3, hexc
from aegis import limb, chain_w
from common import *
SKIN, HAIR, HAIR2, HAIR3 = hexc("ffd6bb"), hexc("2f6fe8"), hexc("8fd4ff"), hexc("1b2f8c")
YEL, YEL2, YEL3, ORA, ORA2, ORA3 = hexc("ffe03a"), hexc("fff8ae"), hexc("e8982a"), hexc("ff8a2e"), hexc("ffc484"), hexc("c24a16")
NAVY, NAVY2, WATER, WATER2, WHITE = hexc("1d2c66"), hexc("4a66bf"), hexc("38c8ff"), hexc("d8fbff"), hexc("f6f9ff")
GL = np.array([.883, 0, 1.049])
def ll(p): return np.stack([p[:, 0] - GL[0], p[:, 2] - GL[2], -(p[:, 1] - GL[1])], -1)
HO = np.array((0, .02, 1.74))

def build():
    H = Hero("downpour")
    H.bones = [("tuft1", (0, .02, 2.26), (0, .06, 2.38), "head"), ("tuft2", (0, .06, 2.38), (0, .14, 2.50), "tuft1"), ("tail1", (0, .26, .56), (0, .42, .66), "hips")]
    # ---- the raincoat: a bell with a stiff edge
    rb = lathe([(.10, 1.255), (.240, 1.205), (.300, 1.080), (.305, .92), (.322, .74), (.366, .54), (.418, .395), (.408, .372), (.27, .50)], sq=(1.0, .90), rd=.020)
    fold = lambda p: rb(p) + .011 * np.cos(np.arctan2(p[:, 0], p[:, 1]) * 9) * (1 - ss(.42, .70, p[:, 2]))
    slit = lambda p: np.maximum(np.maximum(np.abs(p[:, 0]) - .010 - .16 * np.clip(.56 - p[:, 2], 0, 1), p[:, 1]), p[:, 2] - .56)
    H.add("coat", S(fold, slit, k=.012), (-.48, -.44, .34), (.48, .44, 1.30), body_w, .0118, 2600)
    H.add("hem", S(I(shell(off(fold, .004), .017), rbox((0, 0, .405), (.6, .6, .026), .010), k=.012), slit, k=.010), (-.50, -.46, .34), (.50, .46, .46), "hips", .0092, 1100)
    H.add("placket", I(shell(off(rb, .010), .015), rbox((0, -.3, .87), (.052, .3, .320), .02), k=.010), (-.10, -.42, .54), (.10, -.08, 1.22), body_w, .0090, 620)
    H.add("toggle", U(*[rbox((0, yy, z), (.055, .020, .022), .016) for z, yy in ((1.070, -.306), (.905, -.308), (.740, -.326))]), (-.10, -.38, .68), (.10, -.26, 1.12), body_w, .0072, 460)
    H.add("pocket", rbox((.240, -.262, .640), (.085, .034, .070), .026), (.12, -.34, .54), (.36, -.18, .74), "hips", .0090, 300, True)
    H.add("tail", U(path([(0, .30, .56), (0, .42, .60), (0, .52, .74)], [.115, .090, .016], .02, ((0, -.5, 1), .62)), path([(.05, .30, .56), (.09, .42, .58), (.13, .50, .68)], [.075, .060, .012], .02, ((0, -.5, 1), .62)), path([(-.05, .30, .56), (-.09, .42, .58), (-.13, .50, .68)], [.075, .060, .012], .02, ((0, -.5, 1), .62)), k=.03), (-.20, .20, .44), (.20, .58, .80), "tail1", .0105, 620)
    # ---- a tank of water on the back, straps
    H.add("tank", U(cyl((0, .370, .985), .150, .165, .070)), (-.18, .18, .78), (.18, .55, 1.20), "chest", .0115, 620)
    H.add("tankcap", U(cyl((0, .370, 1.170), .100, .030, .014), cyl((0, .370, 1.215), .046, .030, .012), cyl((0, .370, .820), .120, .024, .012), k=.006), (-.15, .22, .77), (.15, .52, 1.27), "chest", .0092, 620)
    H.add("harness", U(*[I(shell(off(rb, .010), .013), lambda p, s=s: np.abs(p[:, 0] - .180 * s) - .028, lambda p: -p[:, 2] + .84) for s in (1, -1)]), (-.32, -.40, .80), (.32, .38, 1.30), "chest", .0095, 760)
    for s in (1, -1): H.add("hose", lambda p, f=path([(.06 * s, .40, .86), (.22 * s, .44, .78), (.36 * s, .28, .84), (.38 * s, .12, .98)], [.026] * 4, .02): f(p) + .004 * np.sin((p[:, 0] + p[:, 1] + p[:, 2]) * 110), (min(0, .44 * s), .06, .70), (max(0, .44 * s), .52, 1.04), "chest", .0080, 520)
    # ---- legs and big rubber boots
    H.add("shin", cone((.165, 0, .56), (.171, .012, .16), .086, .082), (.05, -.12, .10), (.30, .14, .64), limb("lowerleg.l", "upperleg.l", .26, .34, 2), .012, 220, True)
    bt = U(ell((.171, -.120, .080), (.122, .185, .100)), ell((.171, .02, .10), (.118, .135, .115)), cone((.171, .01, .12), (.171, .005, .270), .112, .126), k=.05)
    H.add("boot", I(bt, half((0, 0, -1), -.003), half((0, 0, 1), .275), k=.018), (.01, -.34, -.01), (.33, .18, .31), foot_w, .0112, 760, True)
    H.add("cuffb", torus((.171, .004, .272), .118, .022), (.02, -.16, .23), (.33, .16, .32), "lowerleg.l", .0085, 420, True)
    # ---- arms
    sv = U(ell((.262, 0, 1.115), (.124, .126, .122)), cone((.28, 0, 1.110), (.48, 0, 1.107), .112, .108), cone((.48, 0, 1.107), (.68, 0, 1.100), .108, .122), k=.04)
    H.add("sleeve", lambda p: sv(p) + .005 * np.sin(p[:, 0] * 44), (.10, -.2, .93), (.74, .2, 1.29), limb("upperarm.l", "lowerarm.l", .38, .52), .0118, 760, True)
    H.add("cuff", torus((.685, 0, 1.100), .112, .024, axis=0), (.63, -.16, .94), (.74, .16, 1.26), "lowerarm.l", .0088, 420, True)
    hands(H); face(H, ear=False)
    # ---- hair: a wild fringe under the hood
    L = [lock([(x, -.24, 2.02), (x * 1.5 + .02, -.455 + .8 * x * x, 1.935), (x * 1.75 + .045, -.478 + 1.0 * x * x, zz)], [.11, .082, .010], .6) for x, zz in ((-.20, 1.725), (-.12, 1.800), (-.03, 1.750), (.07, 1.815), (.17, 1.735))]
    for s in (1, -1): L += [lock([(.27 * s, -.24, 1.96), (.345 * s, -.330, 1.78), (.325 * s, -.365, 1.60), (.27 * s, -.385, 1.47)], [.10, .062, .046, .010], .66, (.7, .8, 0))]
    H.add("hair", lambda p, f=U(*L, k=.035): f(p) + .0035 * np.sin(np.arctan2(p[:, 0], -(p[:, 1] - .05)) * 30 + p[:, 2] * 4), (-.56, -.58, 1.38), (.56, .0, 2.16), "head", .0115, 2000, uvk=1.1)
    # ---- the hood is a duck
    hood = lambda p: U(ell(tuple(HO + (0, .035, .075)), (.545, .505, .515)), ell(tuple(HO + (0, .10, -.22)), (.440, .400, .280)), k=.12)(p)
    opening = U(ell((0, -.52, 1.655), (.375, .44, .335)), k=0)
    H.add("hood", S(I(shell(hood, .024), half((0, 0, -1), -1.300), k=.02), opening, k=.022), (-.62, -.56, 1.24), (.62, .62, 2.38), "head", .0135, 3000, uvk=1.1)
    H.add("lining", S(I(off(hood, -.030), half((0, 0, -1), -1.330)), U(ell((0, -.40, 1.640), (.395, .50, .345)), off(SKULL, .012))), (-.58, -.52, 1.28), (.58, .58, 2.30), "head", .0150, 900)
    bill = lambda p: I(ell((0, -.470, 2.020), (.330, .330, .105)), lambda p: -(p[:, 2] - (1.985 - .30 * np.clip(-.52 - p[:, 1], 0, 1) + .22 * p[:, 0] ** 2)), k=.030)(p)
    H.add("bill", U(bill, ell((0, -.520, 2.095), (.120, .180, .050)), k=.06), (-.40, -.86, 1.86), (.40, -.12, 2.20), "head", .0110, 1100)
    H.add("nostril", ell((.058, -.665, 2.103), (.016, .022, .012)), (.02, -.71, 2.07), (.10, -.62, 2.13), "head", .0060, 60, True)
    H.add("deye", ell((.285, -.300, 2.135), (.068, .062, .074)), (.18, -.40, 2.03), (.38, -.20, 2.24), "head", .0085, 240, True)
    H.add("dlight", ell((.300, -.352, 2.172), (.022, .016, .022)), (.26, -.39, 2.13), (.34, -.32, 2.21), "head", .0060, 60, True)
    sw = lambda v: {"tuft1": 1 - ss(2.34, 2.42, v[:, 2]), "tuft2": ss(2.34, 2.42, v[:, 2])}
    H.add("tuft", U(lock([(0, .02, 2.22), (0, .03, 2.38), (.01, .16, 2.52)], [.070, .062, .010], .6), lock([(.03, .02, 2.22), (.08, .0, 2.35), (.17, .05, 2.42)], [.055, .045, .008], .6), lock([(-.03, .02, 2.22), (-.07, .03, 2.34), (-.15, .10, 2.40)], [.055, .045, .008], .6), k=.02), (-.20, -.08, 2.18), (.22, .22, 2.56), sw, .0090, 520)
    # ---- two water guns, the same in either hand
    W = lambda f: (lambda p: f(ll(p))); b0, b1 = GL + (-.16, -.74, -.20), GL + (.16, .20, .34); B = "handslot.l"
    H.add("g_body", W(U(rbox((0, .060, .085), (.052, .058, .165), .038), rbox((0, -.050, -.02), (.034, .080, .040), .022), cone((0, .060, .22), (0, .060, .42), .044, .038), rbox((0, .055, -.095), (.036, .040, .045), .02), k=.014)), b0, b1, B, .0088, 720, True)
    H.add("g_white", W(U(cyl((0, .060, .245), .060, .018, .010), rbox((0, .112, .040), (.022, .014, .100), .010), k=.004)), b0, b1, B, .0080, 420, True)
    H.add("g_ora", W(U(lathe([(.028, .40), (.062, .46), (.066, .50), (.046, .50), (.026, .43)], (0, .060, 0), rd=.006) if False else U(cyl((0, .060, .455), .062, .036, .014), k=0), rbox((0, -.030, .055), (.014, .030, .010), .007), cyl((0, .150, .085), .030, .028, .008, axis=1), k=.004)), b0, b1, B, .0080, 420, True)
    H.add("g_tank", W(ell((0, .235, .085), (.092, .088, .110))), b0, b1, B, .0090, 360, True)
    H.add("g_core", W(ell((0, .060, .492), (.040, .040, .026))), b0, b1, B, .0075, 120, True)
    return H

GLOSS = {"coat": .60, "hood": .60, "sleeve": .60, "boot": .65, "tank": .95, "g_tank": .95, "g_body": .6, "g_white": .5, "g_ora": .5, "bill": .55, "deye": .95, "hair": .35, "tail": .5, "tankcap": .6}
LEG = ("boot", "shin", "cuffb")
def paint(name, p, n, ao):
    c = np.empty_like(p); gloss = np.full(len(p), GLOSS.get(name, .0)); glow = np.zeros(len(p)); x, y, z = p.T
    if name in ("face", "ear", "nose"): skin(c, p, name, SKIN, (HAIR3, 1.806, .026, .0125), "ff8a7a", "smile")
    elif name == "hair": c[:] = HAIR; k = np.exp(-((z - 1.900 - .022 * np.sin(np.arctan2(x, -y) * 14)) / .045) ** 2); c += (HAIR2 - c) * (k * .85)[:, None]; k = ss(.6, .98, np.sin(np.arctan2(x, -(y - .05)) * 30 + z * 4)); c += (HAIR3 - c) * (k * .30 + (1 - ss(1.45, 1.70, z)) * .35)[:, None]
    elif name in ("coat", "hood", "sleeve", "tail", "tuft", "pocket", "placket"):
        c[:] = YEL; c += (YEL2 - c) * (ss(.1, .98, n[:, 2]) * .45)[:, None]; c += (YEL3 - c) * ((1 - ss(-.75, .05, n[:, 2])) * .45)[:, None]
        if name == "coat": inside = (x * n[:, 0] + y * n[:, 1]) < -.05; c = np.where(inside[:, None], NAVY2, c); f = np.cos(np.arctan2(x, y) * 9) * (1 - ss(.42, .70, z)); c += (YEL3 - c) * (ss(.2, .95, f) * .30)[:, None]
        if name == "hood": q = p - (HO + (0, .035, .075)); inside = (q * n).sum(1) < 0; c = np.where(inside[:, None], NAVY2, c); k = band(np.abs(x), .0, .006) * (y > -.35) * (~inside); c += (YEL3 - c) * (k * .8)[:, None]
        if name == "placket": c *= .97; k = np.abs(np.abs(x) - .046) < .004; c = np.where(k[:, None], YEL3, c)
        if name == "pocket": k = np.abs(z - .680) < .006; c = np.where(k[:, None], YEL3, c)
        if name == "tuft": c += (YEL2 - c) * .3
    elif name in ("hem", "cuff", "cuffb"): c[:] = WHITE; c += (WATER - c) * ((1 - ss(-.4, .4, n[:, 2])) * .4)[:, None]
    elif name == "lining": c[:] = NAVY
    elif name in ("bill", "boot"): c[:] = ORA; c += (ORA2 - c) * (ss(.1, .98, n[:, 2]) * .50)[:, None]; c += (ORA3 - c) * ((1 - ss(-.7, .1, n[:, 2])) * .55)[:, None]; k = (z < .032) * (name == "boot"); c = np.where(np.asarray(k, bool)[:, None], NAVY, c)
    elif name in ("deye", "nostril"): c[:] = hexc("1a1626")
    elif name == "dlight": c[:] = 1.0; glow[:] = .4
    elif name in ("harness", "shin"): c[:] = NAVY; k = (np.sin(z * 60) > .2) * (name == "shin"); c = np.where(np.asarray(k, bool)[:, None], WATER2, c)
    elif name == "toggle": c[:] = NAVY
    elif name == "hose": c[:] = NAVY2
    elif name in ("tankcap", "g_white"): c[:] = WHITE; c += (hexc("a9b6d6") - c) * (1 - ss(-.4, .5, n[:, 2]))[:, None] * .7
    elif name in ("tank", "g_tank"):
        lv = 1.055 if name == "tank" else 1.310; q = z + .010 * np.sin(x * 40); c[:] = WATER2; k = q < lv; c = np.where(k[:, None], WATER, c); k2 = band(q, lv, .008); c += (1 - c) * k2[:, None]
        b = noise3(p, np.array([26., 26., 26.]), 5) > .80; c = np.where((b & k)[:, None], WATER2, c); glow[:] = np.where(k, .55, .20)
    elif name == "g_body": c[:] = NAVY2 * .9; c += (hexc("8ea6f0") - c) * (ss(.1, .95, n[:, 2]) * .5)[:, None]; c += (NAVY - c) * ((1 - ss(-.6, .1, n[:, 2])) * .6)[:, None]
    elif name == "g_ora": c[:] = ORA; c += (ORA2 - c) * (ss(.1, .95, n[:, 2]) * .4)[:, None]
    elif name == "g_core": c[:] = WATER2; glow[:] = 1.0
    elif name == "hand": c[:] = SKIN
    return np.clip(c, 0, 1), gloss, glow
EYES = dict(FACE_EYES)
