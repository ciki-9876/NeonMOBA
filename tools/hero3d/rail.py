"""磁轨：磁力机器人。圆角方脑袋、一块屏幕当脸、胸口一圈铜线圈，两只手是红蓝马蹄形磁铁，天线之间跳着电弧。"""
import numpy as np
from sdf import *
from kit import Hero, ss, noise3, hexc
from aegis import limb
from common import *
BLUE, BLUE2, NAVY, NAVY2, STEEL, STEEL2 = hexc("2f63e0"), hexc("86b2ff"), hexc("1b2450"), hexc("3c4c8c"), hexc("9aa6c0"), hexc("eef3ff")
RED, RED2, COPPER, COPPER2, YEL, ZAP = hexc("e23248"), hexc("ff8c8c"), hexc("b8622c"), hexc("ffbe80"), hexc("ffc928"), hexc("8fe8ff")
HEAD = rbox((0, .0, 1.735), (.430, .370, .345), .150)
SCREEN = U(ell((0, .0, 1.715), (.390, .392, .240)), k=0)

def build():
    H = Hero("rail")
    # ---- the barrel of a body, a coil in the middle of it
    st = U(rbox((0, 0, 1.000), (.345, .265, .235), .130), rbox((0, 0, .72), (.255, .215, .110), .080), k=.05)
    hole = cyl((0, -.30, 1.000), .172, .10, .02, axis=1)
    seam = lambda p: .010 * (np.abs(p[:, 2] - .880) < .008) + .010 * (np.abs(np.abs(p[:, 0]) - .235) < .007) * (p[:, 2] > .885)
    H.add("body", S(lambda p: st(p) + seam(p), hole, k=.012), (-.44, -.36, .54), (.44, .36, 1.32), body_w, .0125, 2800)
    H.add("coil", U(*[torus((0, -.262 + .022 * i, 1.000), .150 - .004 * i, .017, axis=1) for i in (-1.4, -.2, 1.0)]), (-.22, -.36, .80), (.22, -.18, 1.20), "chest", .0085, 1300)
    H.add("core", ell((0, -.235, 1.000), (.112, .070, .112)), (-.15, -.34, .86), (.15, -.14, 1.14), "chest", .0095, 380)
    H.add("ring", torus((0, -.275, 1.000), .196, .024, axis=1), (-.26, -.33, .76), (.26, -.21, 1.24), "chest", .0095, 760)
    H.add("bolt", U(*[ell((x, -.262, z), (.024, .018, .024)) for x, z in ((.265, 1.145), (-.265, 1.145), (.265, .930), (-.265, .930))]), (-.32, -.30, .88), (.32, -.22, 1.20), "chest", .0075, 420)
    H.add("belt", rbox((0, 0, .640), (.275, .235, .038), .034), (-.34, -.30, .58), (.34, .30, .70), "hips", .010, 620)
    H.add("neck", U(torus((0, 0, 1.262), .185, .040), torus((0, 0, 1.325), .165, .036), torus((0, 0, 1.385), .185, .034), k=.01), (-.28, -.28, 1.20), (.28, .28, 1.44), "chest", .0105, 1000)
    # ---- two batteries on the back with glowing windows, a cable between
    for s in (1, -1):
        H.add("cell", cyl((.150 * s, .330, .990), .105, .215, .035), (.150 * s - .14, .19, .74), (.150 * s + .14, .47, 1.24), "chest", .0115, 520)
        H.add("lamp", U(*[torus((.150 * s, .330, z), .102, .014) for z in (.88, .96, 1.04)]), (.150 * s - .15, .20, .84), (.150 * s + .15, .48, 1.08), "chest", .0080, 760)
        H.add("cap", U(cyl((.150 * s, .330, 1.215), .070, .028, .012), cyl((.150 * s, .330, 1.255), .034, .030, .010), k=.008), (.150 * s - .1, .22, 1.17), (.150 * s + .1, .44, 1.31), "chest", .0085, 300)
    # ---- shoulders, thin pistons, thick forearms
    H.add("pauldron", S(ell((.395, 0, 1.150), (.170, .185, .165)), half((-1, 0, .55), .245), k=.02), (.18, -.22, .94), (.60, .22, 1.34), limb("upperarm.l", "lowerarm.l", .60, .70), .0115, 760, True)
    H.add("paul_rim", U(*[torus((.330 + .085 * i, 0, 1.120 - .012 * i), .180 - .022 * i, .014, axis=0) for i in (1, 2)]), (.24, -.22, .92), (.60, .22, 1.34), "upperarm.l", .0080, 760, True)
    H.add("piston", U(cone((.30, 0, 1.107), (.62, 0, 1.107), .066, .060), *[torus((x, 0, 1.107), .072, .016, axis=0) for x in (.455, .495, .535)], k=.008), (.24, -.12, 1.0), (.68, .12, 1.22), limb("upperarm.l", "lowerarm.l", .46, .52), .0095, 760, True)
    fa = U(rbox((.700, 0, 1.107), (.118, .128, .122), .055), k=0)
    H.add("forearm", lambda p: fa(p) + .009 * (np.abs(p[:, 0] - .640) < .007), (.54, -.17, .94), (.86, .17, 1.27), "lowerarm.l", .0105, 700, True)
    H.add("hazard", I(off(fa, .008), lambda p: np.abs(p[:, 0] - .775) - .026, k=.008), (.72, -.18, .94), (.83, .18, 1.28), "lowerarm.l", .0085, 520, True)
    mg = path([(1.215, -.142, 1.107), (1.02, -.142, 1.107), (.905, -.108, 1.107), (.868, 0, 1.107), (.905, .108, 1.107), (1.02, .142, 1.107), (1.215, .142, 1.107)], [.066] * 7, .02, ((0, 0, 1), 1.25))
    H.add("magnet", I(mg, half((1, 0, 0), 1.185), k=.012), (.78, -.25, .99), (1.23, .25, 1.23), "hand.l", .0100, 1250, True)
    H.add("wrist", cyl((.838, 0, 1.107), .074, .034, .012, axis=0), (.78, -.1, 1.0), (.90, .1, 1.21), "hand.l", .0090, 260, True)
    # ---- legs: a piston, a shin guard, feet that could hold a crane
    H.add("piston", U(cone((.150, 0, .60), (.176, 0, .30), .072, .066), *[torus((.160 + .004 * i, 0, .470 - .036 * i), .078, .015) for i in range(3)], k=.008), (.04, -.12, .24), (.30, .12, .66), limb("lowerleg.l", "upperleg.l", .30, .40, 2), .0095, 700, True)
    H.add("shin", U(rbox((.180, .0, .265), (.108, .116, .110), .050), k=0), (.04, -.15, .12), (.32, .15, .40), "lowerleg.l", .0105, 420, True)
    ft = U(rbox((.182, -.095, .080), (.142, .215, .088), .065), rbox((.182, .02, .13), (.110, .110, .080), .05), k=.05); ft = I(ft, half((0, 0, -1), -.004), k=.012)
    H.add("foot", ft, (.01, -.35, -.02), (.36, .17, .26), foot_w, .0115, 700, True)
    H.add("sole", I(off(ft, .012), half((0, 0, 1), .042), k=.010), (.0, -.37, -.03), (.37, .19, .08), foot_w, .0105, 520, True)
    H.add("toe", I(off(ft, .010), half((0, 1, 0), -.225), half((0, 0, -1), -.055), k=.014), (.0, -.37, .02), (.37, -.18, .24), "toes.l", .0095, 420, True)
    # ---- the head: a box with a screen
    fr = lambda p: np.abs(SCREEN(p))
    bez = rbox((0, -.36, 1.715), (.345, .12, .200), .095)
    H.add("head", S(lambda p: HEAD(p) + .010 * (np.abs(p[:, 0]) < .006) * (p[:, 1] > -.2), bez, k=.018), (-.50, -.44, 1.34), (.50, .44, 2.14), "head", .0135, 2400, uvk=1.1)
    H.add("glass", I(SCREEN, rbox((0, -.25, 1.715), (.36, .20, .215), .08)), (-.40, -.44, 1.46), (.40, -.02, 1.96), "head", .0125, 900, uvk=1.0)
    H.add("bezel", S(rbox((0, -.352, 1.715), (.372, .036, .228), .034), rbox((0, -.36, 1.715), (.325, .12, .180), .085), k=.010), (-.43, -.42, 1.45), (.43, -.28, 1.98), "head", .0105, 1300)
    H.add("ear", U(cyl((.440, 0, 1.715), .120, .034, .016, axis=0), k=0), (.38, -.16, 1.56), (.50, .16, 1.87), "head", .0100, 380, True)
    H.add("lamp", torus((.476, 0, 1.715), .074, .013, axis=0), (.44, -.11, 1.60), (.51, .11, 1.83), "head", .0070, 380, True)
    H.add("rod", U(cone((.270, .02, 2.04), (.335, .05, 2.330), .040, .024), *[torus((.270 + .0145 * i, .02 + .0065 * i, 2.085 + .062 * i), .044 - .003 * i, .012) for i in range(4)], k=.006), (.18, -.06, 1.98), (.42, .14, 2.38), "head", .0085, 760, True)
    H.add("ball", ell((.342, .053, 2.375), (.056, .056, .056)), (.27, -.02, 2.30), (.41, .13, 2.45), "head", .0095, 240, True)
    zz = [(-.34, .053, 2.375), (-.22, .053, 2.440), (-.13, .053, 2.335), (-.02, .053, 2.455), (.09, .053, 2.340), (.20, .053, 2.430), (.34, .053, 2.375)]
    H.add("arc", U(*[cone(zz[i], zz[i + 1], .013, .013) for i in range(6)]), (-.38, .0, 2.29), (.38, .11, 2.49), "head", .0075, 520)
    H.add("vent", U(*[rbox((0, .368, 1.62 + .062 * i), (.200, .016, .016), .010) for i in range(4)]), (-.24, .33, 1.57), (.24, .41, 1.86), "head", .0080, 460)
    return H

GLOSS = {"body": .55, "head": .60, "glass": .85, "magnet": .65, "pauldron": .60, "forearm": .5, "foot": .45, "coil": .9, "ring": .85, "bezel": .7, "cap": .8, "wrist": .8, "ear": .7, "bolt": .8}
PAINTED = ("body", "head", "pauldron", "forearm", "shin", "foot")
METAL = ("rod", "paul_rim", "ring", "bolt", "cap", "wrist", "ear", "vent", "neck", "toe", "bezel")
def paint(name, p, n, ao):
    c = np.empty_like(p); gloss = np.full(len(p), GLOSS.get(name, .2)); glow = np.zeros(len(p)); x, y, z = p.T
    pat = noise3(p, np.array([9., 9., 9.]), 7) * .6 + noise3(p, np.array([26., 26., 26.]), 8) * .4
    if name in PAINTED:
        c[:] = BLUE; c += (BLUE2 - c) * (ss(.15, .98, n[:, 2]) * .45)[:, None]; c += (NAVY2 - c) * ((1 - ss(-.8, .1, n[:, 2])) * .55)[:, None]
        k = ss(.70, .80, pat) * (ao < .92) if ao is not None else 0 * x; c += (STEEL - c) * (np.asarray(k) * .5)[:, None]                                        # paint rubbed off in places
        if name == "body": k = ((np.abs(z - .880) < .012) | ((np.abs(np.abs(x) - .235) < .010) & (z > .885))) & (np.abs(n[:, 2]) < .9); c = np.where(k[:, None], NAVY, c); k = (z < .845) & (z > .66); c = np.where(k[:, None], NAVY2 * .8, c)
        if name == "head": k = band(np.abs(x), .0, .010) * (y > -.2); c += (NAVY - c) * k[:, None]; k = band(np.abs(x), .170, .040) * (n[:, 2] > .3); c += (STEEL2 - c) * (k * .92)[:, None]
        if name == "pauldron": k = np.hypot(y, z - 1.30) < .052; c = np.where(k[:, None], YEL, c)
        if name == "foot": k = z < .075; c = np.where(k[:, None], NAVY2, c)
        if name == "shin": k = (np.abs(x) > .07) & (np.abs(np.abs(x) - .180) < .034) & (y < -.05); c = np.where(k[:, None], STEEL2, c)
    elif name in METAL: c[:] = STEEL if name not in ("neck", "bezel") else NAVY2; c += (STEEL2 - c) * (ss(.0, .95, n[:, 2]) * (.7 if name not in ("neck", "bezel") else .25))[:, None]
    elif name == "coil": c[:] = COPPER; c += (COPPER2 - c) * (ss(-.2, .9, n[:, 2]) * .6 + .35 * (np.sin(np.arctan2(x, z - 1.0) * 46) > 0))[:, None]
    elif name in ("core", "lamp", "ball", "arc"): c[:] = ZAP; c += (1 - c) * (.75 if name == "arc" else .35); glow[:] = .75 if name != "core" else .95
    elif name == "cell": c[:] = NAVY2; c += (STEEL2 - c) * (z > 1.10)[:, None] * .7
    elif name in ("piston", "belt", "sole"): c[:] = NAVY; c += (NAVY2 - c) * (ss(.2, .95, n[:, 2]) * .6)[:, None]
    elif name == "hazard": k = ((np.arctan2(y, z - 1.107) * 8 / np.pi + x * 14) % 1) > .5; c = np.where(k[:, None], YEL, NAVY * .8)
    elif name == "magnet":
        c = np.where((y < 0)[:, None], RED, BLUE * .95); c += (np.where((y < 0)[:, None], RED2, BLUE2) - c) * (ss(.2, .98, n[:, 2]) * .45)[:, None]; k = np.abs(x) > 1.075; c = np.where(k[:, None], STEEL2, c); k = band(np.abs(x), 1.075, .006); c += (NAVY - c) * k[:, None]
        gloss[np.abs(x) > 1.075] = .95
    elif name == "glass": c[:] = hexc("0a1230"); c += (hexc("24509c") - c) * (ss(1.60, 1.95, z) * .55)[:, None]; k = (np.abs((x * .8 + z) % .9 - .10) < .030) * (z > 1.72); c += (hexc("6fa0e8") - c) * (k * .25)[:, None]
    return np.clip(c, 0, 1), gloss, glow
EYES = {"kind": "visor", "x": .148, "z": 1.725, "w": .130, "h": .125, "lift": .010, "f": SCREEN}
