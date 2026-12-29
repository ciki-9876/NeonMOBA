"""岸垒：守堤坝的老工头。黄色安全帽带头灯、一大把白胡子、蓝色防水连体裤、胸口一块水位表，两条前臂各绑着一扇防洪闸门。"""
import numpy as np
from sdf import *
from kit import Hero, ss, noise3, hexc
from aegis import limb
from common import *
SKIN, BEARD, BEARD2, HAT, HAT2, HAT3 = hexc("eeb08a"), hexc("fbf8f2"), hexc("b9c3d6"), hexc("ffce2a"), hexc("fff09a"), hexc("d18a12")
BLUE, BLUE2, NAVY, STEEL, STEEL2, STEEL3, AQ, RUB, ROPE = hexc("1f62b8"), hexc("5fa4ea"), hexc("16264e"), hexc("a9b8cf"), hexc("f0f5ff"), hexc("5d6d8c"), hexc("66f0ff"), hexc("f2c53a"), hexc("dcb884")
HO = (0, .03, 1.875)
def tl(p): r = np.radians(9.); q = p - np.array(HO); c, s = np.cos(r), np.sin(r); return np.stack([q[:, 0], c * q[:, 1] - s * q[:, 2], s * q[:, 1] + c * q[:, 2]], -1)
GY = .185                                             # the gates stand on the back of the forearms (T pose)

def build():
    H = Hero("breakwater")
    st = U(ell((0, .0, .985), (.385, .310, .285)), ell((0, -.035, .74), (.385, .330, .250)), ell((0, 0, .55), (.320, .275, .165)), k=.12)
    H.add("suit", lambda p: st(p) + .007 * np.sin(p[:, 2] * 50 + 1.3 * np.cos(p[:, 0] * 8)) * (1 - ss(.74, .92, p[:, 2])), (-.46, -.42, .34), (.46, .38, 1.34), body_w, .0135, 2000)
    # ---- a breastplate with the water gauge, straps over the shoulders
    br = S(I(shell(off(st, .020), .024), rbox((0, 0, 1.010), (.6, .6, .165), .06), k=.02), k=0)
    H.add("plate", br, (-.50, -.44, .80), (.50, .42, 1.24), body_w, .0120, 1900)
    H.add("gauge", rbox((0, -.352, 1.020), (.150, .032, .072), .030), (-.20, -.42, .92), (.20, -.28, 1.12), "chest", .0090, 460)
    H.add("water", rbox((0, -.374, 1.020), (.122, .022, .046), .016), (-.16, -.42, .95), (.16, -.32, 1.09), "chest", .0080, 260)
    H.add("bolt", U(*[ell((x, -.345 + .30 * abs(x) ** 1.6, z), (.024, .024, .024)) for x in (-.27, .27) for z in (.90, 1.12)]), (-.34, -.42, .85), (.34, -.22, 1.17), "chest", .0080, 420)
    H.add("belt", torus((0, -.02, .660), .345, .045, sq=(1.08, .94)), (-.48, -.44, .58), (.48, .38, .74), "hips", .0115, 760)
    H.add("buckle", rbox((0, -.358, .660), (.075, .026, .055), .016), (-.12, -.42, .58), (.12, -.30, .74), "hips", .0080, 220)
    H.add("rope", U(*[torus((.375, .06 + .006 * i, .50 + .012 * i), .098 - .012 * i, .021, axis=0) for i in range(3)], torus((.350, .06, .52), .100, .021, axis=0), k=.006), (.30, -.10, .36), (.42, .22, .66), "hips", .0085, 1000)
    H.add("collar", torus((0, .0, 1.285), .235, .072, sq=(1.10, .98)), (-.36, -.34, 1.18), (.36, .34, 1.39), "chest", .0115, 860)
    # ---- pump on his back, a pipe over the shoulder
    H.add("pump", U(cyl((0, .395, .960), .155, .175, .045), cyl((0, .395, 1.165), .075, .050, .015), k=.02), (-.20, .20, .74), (.20, .60, 1.26), "chest", .0120, 700)
    H.add("ring", U(*[torus((0, .395, z), .158, .018) for z in (.86, 1.06)]), (-.20, .20, .82), (.20, .60, 1.10), "chest", .0090, 620)
    for s in (1, -1): H.add("pipe", path([(.07 * s, .40, 1.18), (.18 * s, .44, 1.30), (.30 * s, .32, 1.32), (.34 * s, .14, 1.24)], [.040, .040, .040, .040], .02), (min(0, .42 * s), .06, 1.10), (max(0, .42 * s), .52, 1.40), "chest", .0100, 460)
    # ---- waders and rubber boots
    H.add("leg", lambda p, f=U(cone((.165, 0, .56), (.178, 0, .32), .152, .140), k=.05): f(p) + .006 * np.sin(p[:, 2] * 60), (-.02, -.2, .18), (.40, .2, .74), limb("lowerleg.l", "upperleg.l", .24, .36, 2), .013, 560, True)
    bt = U(ell((.178, -.115, .090), (.142, .200, .110)), ell((.178, .02, .11), (.138, .150, .125)), cone((.178, .01, .12), (.178, .005, .290), .132, .150), k=.05); bt = I(bt, half((0, 0, -1), -.004), half((0, 0, 1), .305), k=.018)
    H.add("boot", bt, (-.01, -.36, -.02), (.37, .2, .34), foot_w, .0115, 860, True)
    H.add("sole", I(off(bt, .014), half((0, 0, 1), .050), k=.010), (-.02, -.38, -.03), (.39, .22, .08), foot_w, .0105, 520, True)
    # ---- arms: rolled sleeves, gloves, a gate on each forearm
    sl = U(ell((.290, 0, 1.110), (.158, .155, .150)), cone((.30, 0, 1.107), (.54, 0, 1.107), .138, .118), k=.04)
    H.add("sleeve", lambda p: sl(p) + .006 * np.sin(p[:, 0] * 55), (.10, -.2, .92), (.66, .2, 1.30), limb("upperarm.l", "lowerarm.l", .38, .52), .0120, 720, True)
    H.add("cuff", torus((.560, 0, 1.107), .112, .030, axis=0), (.50, -.17, .95), (.62, .17, 1.27), "lowerarm.l", .0095, 420, True)
    H.add("arm", cone((.54, 0, 1.107), (.76, 0, 1.107), .092, .082), (.48, -.13, .98), (.80, .13, 1.23), "lowerarm.l", .0110, 260, True)
    hd = U(rbox((.840, 0, 1.098), (.105, .115, .104), .075), cone((.79, -.10, 1.065), (.89, -.142, 1.035), .048, .045), k=.03)
    H.add("glove", lambda p: hd(p) + .010 * np.exp(-((np.abs(np.abs(p[:, 1] - .005) - .034)) / .010) ** 2) * ss(.86, .91, p[:, 0]), (.70, -.23, .94), (.99, .16, 1.24), "hand.l", .0100, 620, True)
    pn = rbox((.650, GY, 1.075), (.265, .040, .430), .030)
    cor = lambda p: pn(p) + .014 * np.cos((p[:, 2] - 1.075) * 42) * (np.abs(p[:, 0] - .650) < .205) * (np.abs(p[:, 2] - 1.075) < .345)          # corrugated steel
    H.add("gate", cor, (.36, GY - .09, .60), (.94, GY + .09, 1.55), "lowerarm.l", .0120, 1500, True)
    H.add("frame", S(rbox((.650, GY, 1.075), (.292, .054, .458), .034), rbox((.650, GY, 1.075), (.225, .2, .372), .03), k=.008), (.33, GY - .09, .59), (.97, GY + .09, 1.56), "lowerarm.l", .0110, 1300, True)
    H.add("bar", U(*[rbox((.650, GY + .035, z), (.285, .032, .034), .016) for z in (.840, 1.075, 1.310)]), (.34, GY - .02, .78), (.96, GY + .09, 1.37), "lowerarm.l", .0100, 900, True)
    H.add("lamp", rbox((.650, GY + .072, 1.075), (.022, .012, .330), .010), (.61, GY + .04, .73), (.69, GY + .10, 1.42), "lowerarm.l", .0080, 360, True)
    H.add("strap", U(*[torus((x, .02, 1.107), .125, .022, axis=0, sq=(1.15, 1.0)) for x in (.610, .715)]), (.56, -.16, .94), (.76, .22, 1.28), "lowerarm.l", .0090, 560, True)
    # ---- the head: beard, moustache, brows
    face(H)
    wave = lambda p: .009 * np.sin(p[:, 0] * 46 + 5 * np.sin(p[:, 2] * 13)) + .003 * np.sin(p[:, 2] * 40)
    B = [ell((0, -.27, 1.440), (.270, .190, .140))]                                                # the beard: locks that fall from the cheeks and meet in a point
    for x, zt, k in ((.0, 1.030, 1.), (.105, 1.070, 1.), (.205, 1.150, .95), (.300, 1.250, .85)):
        for s in ((1, -1) if x else (1,)):
            y = -.41 + 1.5 * x * x; B.append(lock([(x * 1.18 * s, y + .05, 1.540), (x * 1.12 * s, y - .080, 1.360), (x * .62 * s + .02 * s, y - .040 - .3 * x, zt)], [.105 * k, .100 * k, .014], .70))
    for s in (1, -1): B += [lock([(.415 * s, -.06, 1.860), (.432 * s, -.13, 1.660), (.365 * s, -.26, 1.460), (.330 * s, -.29, 1.330)], [.050, .078, .095, .014], .72, (s, .4, 0))]
    H.add("beard", lambda p, f=U(*B, k=.028): f(p) + wave(p), (-.56, -.62, .98), (.56, .10, 1.96), "head", .0120, 2600)
    H.add("beard", lambda p, f=U(*[path([(.015 * s, -.455, 1.565), (.12 * s, -.525, 1.560), (.235 * s, -.480, 1.500), (.315 * s, -.415, 1.455), (.375 * s, -.39, 1.500)], [.050, .062, .052, .030, .008], .02) for s in (1, -1)], k=.012): f(p) + .5 * wave(p), (-.44, -.62, 1.38), (.44, -.30, 1.66), "head", .0090, 900)
    for s in (1, -1): H.add("brow", U(*[path([((.075 + .05 * i) * s, -.428 + .012 * i, 1.800 + .012 * i), ((.150 + .06 * i) * s, -.440 + .03 * i, 1.838 - .004 * i), ((.225 + .055 * i) * s, -.395 + .04 * i, 1.815 - .022 * i)], [.030, .036, .010], .02) for i in range(2)], k=.02), (min(.03 * s, .34 * s), -.52, 1.74), (max(.03 * s, .34 * s), -.28, 1.90), "head", .0080, 360)
    bk = I(off(SKULL, .040), half((0, -1, 0), -.02), half((0, 0, 1), 1.86), half((0, 0, -1), -1.50), k=.04)
    H.add("tuft", lambda p, f=U(bk, *[lock([(.40 * np.sin(a), .02 + .41 * np.cos(a), 1.70), (.44 * np.sin(a), .02 + .46 * np.cos(a), 1.53), (.45 * np.sin(a), .02 + .50 * np.cos(a), 1.415)], [.090, .070, .010], .55, (np.sin(a), np.cos(a), 0)) for a in np.linspace(-1.45, 1.45, 8)], k=.03): f(p) + .006 * np.sin(np.arctan2(p[:, 0], p[:, 1]) * 40), (-.56, -.10, 1.36), (.56, .62, 1.94), "head", .0115, 1500)
    # ---- the hard hat, tipped back a little
    dm = lambda q: I(ell((0, 0, .03), (.500, .500, .440)), half((0, 0, -1), .0), k=.02)(q)
    rib = lambda q: U(*[I(ell((x, 0, .035), (.040, .515, .462)), half((0, 0, -1), -.10), k=.02) for x in (-.13, 0, .13)], k=.02)(q)
    H.add("hat", lambda p: smin(dm(tl(p)), rib(tl(p)), .018), (-.56, -.62, 1.74), (.56, .62, 2.46), "head", .0135, 2300, uvk=1.1)
    bm = lambda q: np.maximum(np.abs(q[:, 2] - .012 + .10 * np.clip(-q[:, 1] - .42, 0, 1)) - .016, np.hypot(q[:, 0] / .575, (q[:, 1] + .045) / .620) * .59 - .59) * .9 - .012
    H.add("brim", lambda p: bm(tl(p)), (-.64, -.76, 1.70), (.64, .66, 2.08), "head", .0115, 1500)
    H.add("hatband", lambda p: torus((0, 0, .055), .497, .024)(tl(p)), (-.56, -.58, 1.78), (.56, .60, 2.06), "head", .0095, 1000)
    H.add("lampbox", lambda p: U(cyl((0, -.492, .175), .100, .050, .020, axis=1), rbox((0, -.44, .175), (.125, .040, .060), .02), k=.01)(tl(p)), (-.18, -.62, 1.86), (.18, -.32, 2.22), "head", .0090, 560)
    H.add("lens", lambda p: ell((0, -.540, .175), (.076, .030, .076))(tl(p)), (-.12, -.64, 1.90), (.12, -.46, 2.18), "head", .0085, 260)
    return H

GLOSS = {"plate": .6, "gate": .5, "frame": .7, "bar": .6, "hat": .55, "brim": .5, "gauge": .8, "bolt": .9, "ring": .8, "pump": .5, "pipe": .6, "boot": .5, "lampbox": .7, "suit": .25, "leg": .25, "buckle": .9}
LEG = ("boot", "leg", "sole")
def paint(name, p, n, ao):
    c = np.empty_like(p); gloss = np.full(len(p), GLOSS.get(name, .0)); glow = np.zeros(len(p)); x, y, z = p.T
    pat = noise3(p, np.array([9., 9., 9.]), 7) * .6 + noise3(p, np.array([25., 25., 25.]), 8) * .4
    if name in ("face", "ear", "nose"): skin(c, p, name, SKIN, None, "ff7a60", None, 1.90)
    elif name in ("beard", "brow", "tuft"): c[:] = BEARD; q = np.sin((np.arctan2(x, y) * 18 if name == "tuft" else x * 46) + 5 * np.sin(z * 13)); c += (BEARD2 - c) * (ss(.2, .95, q) * .50 + (1 - ss(1.04, 1.30, z)) * .20 * (name == "beard"))[:, None]
    elif name in ("suit", "leg", "sleeve"):
        c[:] = BLUE; c += (BLUE2 - c) * (ss(.1, .98, n[:, 2]) * .45)[:, None]; c += (NAVY - c) * ((1 - ss(-.7, .1, n[:, 2])) * .35)[:, None]
        if name == "sleeve": c[:] = STEEL2 * .97; k = band(np.abs(x), .43, .022) + band(np.abs(x), .345, .022); c += (BLUE - c) * np.clip(k, 0, 1)[:, None]
        if name == "leg": k = np.hypot(np.abs(x) - .19, z - .43) < .060; c = np.where((k & (y < 0))[:, None], RUB, c)
    elif name in ("plate", "frame", "bar", "gate", "bolt", "ring", "pump", "gauge", "lampbox"):
        c[:] = {"bar": BLUE, "frame": STEEL3 * 1.15, "gauge": NAVY, "lampbox": STEEL3}.get(name, STEEL); hi = BLUE2 if name == "bar" else STEEL2; c += (hi - c) * (ss(.0, .98, n[:, 2]) * (.6 if name != "gauge" else .15))[:, None]
        if name in ("plate", "gate"): k = ss(.66, .80, pat) * .35; c += (STEEL3 - c) * k[:, None]; gloss *= 1 - .6 * k
        if name == "gate": k = z < .775; s_ = ((x * np.sign(x) * 6 + z * 6) % 1) > .5; c = np.where(k[:, None], np.where(s_[:, None], RUB, NAVY), c)                    # the hazard stripe at the foot
        if name == "plate": k = (np.abs(z - .865) < .030) & (y < 0); s_ = ((x * 7 + z * 7) % 1) > .5; c = np.where(k[:, None], np.where(s_[:, None], RUB, NAVY), c)
        if name == "pump": c = np.where((z < 1.12)[:, None], c * .4 + BLUE * .6, c)
    elif name == "water": c[:] = hexc("0c2c50"); w = 1.018 + .012 * np.sin(x * 40); k = z < w; c = np.where(k[:, None], AQ, c); glow[:] = .85 * k; k = band(z, w, .006); c += (1 - c) * k[:, None]; k = (np.abs((x * 25) % 1 - .5) < .10) & (z > 1.035); c = np.where(k[:, None], STEEL2, c)
    elif name in ("lamp", "lens"): c[:] = AQ if name == "lamp" else hexc("fffbe0"); c += (1 - c) * .25; glow[:] = .9
    elif name == "belt": c[:] = hexc("6a4326")
    elif name == "buckle": gold(c, gloss, n)
    elif name == "rope": c[:] = ROPE; c *= (.80 + .28 * (np.sin((y + z) * 95) > 0))[:, None]
    elif name in ("collar", "cuff"): c[:] = NAVY if name == "collar" else STEEL2; c += (BLUE - c) * (ss(.2, .95, n[:, 2]) * .4 * (name == "collar"))[:, None]
    elif name == "pipe": c[:] = STEEL3; c += (STEEL2 - c) * (ss(.1, .95, n[:, 2]) * .5)[:, None]
    elif name in ("boot", "glove"): c[:] = RUB; c += (HAT2 - c) * (ss(.1, .95, n[:, 2]) * .35)[:, None]; c += (HAT3 - c) * ((1 - ss(-.6, .1, n[:, 2])) * .5)[:, None]; k = band(z, .270, .012) * (name == "boot"); c += (NAVY - c) * k[:, None]
    elif name in ("sole", "strap"): c[:] = NAVY
    elif name == "arm": c[:] = SKIN
    elif name in ("hat", "brim"): c[:] = HAT; c += (HAT2 - c) * (ss(.2, .98, n[:, 2]) * .55)[:, None]; c += (HAT3 - c) * ((1 - ss(-.7, .15, n[:, 2])) * .6)[:, None]; k = ss(.72, .84, pat) * .35; c += (HAT3 - c) * k[:, None]
    elif name == "hatband": c[:] = NAVY; k = ((np.arctan2(x, y) * 14 / np.pi) % 1) < .5; c = np.where(k[:, None], STEEL2, c)
    return np.clip(c, 0, 1), gloss, glow
EYES = {**FACE_EYES, "z": 1.690, "w": .128, "h": .128, "x": .165}
