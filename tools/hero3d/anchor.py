"""重锚：深海潜水员。黄铜大头盔、铆钉胸罩、帆布潜水服、背上两只气瓶，手里拖着一只船锚。"""
import numpy as np
from sdf import *
from kit import Hero, ss, noise3, hexc
from aegis import limb
from common import *
BRASS, BRASS2, BRASS3, CANVAS, CANVAS2, IRON, IRON2, RUST = hexc("d79a34"), hexc("ffd989"), hexc("8a5220"), hexc("3767a6"), hexc("6f9fd4"), hexc("56607a"), hexc("aab4cc"), hexc("8e4a2c")
RUBBER, ROPE_, GLASS = hexc("27304a"), hexc("d9c39a"), hexc("0b2436")
BALL = ell((0, 0.0, 1.775), (.540, .530, .520))

def ring_of(n, f): return U(*[f(2 * np.pi * i / n) for i in range(n)])

def build():
    H = Hero("anchor"); H.bones = [("hose1", (.20, .46, 1.52), (.30, .56, 1.22), "chest"), ("hose2", (.30, .56, 1.22), (.22, .52, .92), "hose1")]
    # ---- the suit: thick canvas, folds at the waist
    st = U(ell((0, 0, .98), (.375, .295, .270)), ell((0, -.02, .70), (.360, .300, .230)), ell((0, 0, .54), (.330, .275, .170)), k=.12)
    H.add("suit", lambda p: st(p) + .008 * np.sin(p[:, 2] * 52 + 1.4 * np.cos(p[:, 0] * 8)) * ss(1.0, .80, p[:, 2]) * ss(.44, .56, p[:, 2]) if False else st(p) + .008 * np.sin(p[:, 2] * 52 + 1.4 * np.cos(p[:, 0] * 8)) * (1 - ss(.80, 1.0, p[:, 2])), (-.44, -.38, .34), (.44, .36, 1.30), body_w, .0135, 2200)
    # ---- the bell on his shoulders, bolts all round
    bl = lathe([(.20, 1.330), (.300, 1.300), (.430, 1.200), (.505, 1.045), (.500, 1.010), (.36, 1.05)], sq=(1.0, .80), rd=.020)
    H.add("bell", bl, (-.58, -.48, .96), (.58, .48, 1.38), "chest", .0125, 1700)
    H.add("bell_rim", I(shell(off(bl, .006), .022), rbox((0, 0, 1.042), (1, 1, .034), .012), k=.015), (-.60, -.50, .97), (.60, .50, 1.12), "chest", .0105, 1300)
    H.add("bolt", ring_of(12, lambda a: ell((.445 * np.sin(a), .356 * np.cos(a), 1.165), (.034, .034, .034))), (-.52, -.44, 1.10), (.52, .44, 1.23), "chest", .010, 1100)
    H.add("neck", U(torus((0, 0, 1.335), .290, .050, sq=(1.05, .98)), torus((0, 0, 1.265), .310, .036, sq=(1.05, .98)), k=.02), (-.42, -.40, 1.20), (.42, .40, 1.42), "chest", .0115, 1000)
    H.add("plate", mv(plate(smooth_poly([(-.13, .095), (.13, .095), (.13, -.05), (0, -.115), (-.13, -.05)], 1), -.392, .024, .012), (0, 0, .955)), (-.2, -.46, .80), (.2, -.32, 1.09), "chest", .009, 360)
    H.add("sign", mv(plate([(-.016, .045), (.016, .045), (.016, -.020), (.050, .000), (.062, .020), (.066, -.012), (.030, -.050), (0, -.066), (-.030, -.050), (-.066, -.012), (-.062, .020), (-.050, .000), (-.016, -.020)], -.418, .014, .004), (0, 0, .955)), (-.09, -.45, .86), (.09, -.39, 1.02), "chest", .005, 420)
    # ---- the belt: blocks of lead on a rope
    H.add("belt", torus((0, 0, .615), .338, .040, sq=(1.05, .90)), (-.46, -.42, .54), (.46, .42, .69), "hips", .0115, 760)
    H.add("lead", ring_of(9, lambda a: rot(rbox((0, -.365 + .030 * np.sin(a) ** 2 * -1, .610), (.070, .042, .066), .020), 2, np.degrees(a))), (-.50, -.48, .52), (.50, .48, .70), "hips", .0115, 1500)
    # ---- legs like pillars, boots of lead
    H.add("leg", lambda p, f=U(cone((.165, 0, .56), (.176, 0, .34), .158, .150), cone((.176, 0, .34), (.176, .01, .18), .150, .130), k=.05): f(p) + .006 * np.sin(p[:, 2] * 60), (-.02, -.22, .08), (.40, .22, .74), limb("lowerleg.l", "upperleg.l", .24, .36, 2), .013, 700, True)
    H.add("strap", U(torus((.176, .005, .305), .146, .022), torus((.176, .005, .200), .136, .024)), (.0, -.20, .16), (.36, .20, .35), "lowerleg.l", .010, 760, True)
    bt = U(ell((.176, -.125, .095), (.160, .205, .120)), ell((.176, .02, .11), (.150, .160, .125)), k=.06); bt = I(bt, half((0, 0, -1), -.004), k=.02)
    H.add("boot", bt, (-.02, -.37, -.02), (.38, .2, .26), foot_w, .012, 700, True)
    H.add("sole", I(off(bt, .016), half((0, 0, 1), .058), k=.012), (-.03, -.39, -.03), (.40, .22, .09), foot_w, .0115, 560, True)
    H.add("toecap", I(off(bt, .024), half((0, 1, 0), -.190), half((0, 0, -1), -.055), k=.022), (-.02, -.41, 0), (.38, -.15, .28), "toes.l", .010, 460, True)
    # ---- arms: puffed canvas, brass rings, rubber mitts
    sl = U(ell((.285, 0, 1.110), (.150, .150, .145)), cone((.30, 0, 1.107), (.50, 0, 1.107), .135, .125), cone((.50, 0, 1.107), (.68, 0, 1.107), .125, .118), k=.04)
    H.add("sleeve", lambda p: sl(p) + .007 * np.sin(p[:, 0] * 58), (.10, -.2, .92), (.78, .2, 1.30), limb("upperarm.l", "lowerarm.l", .38, .52), .0125, 900, True)
    H.add("cuff", U(cyl((.690, 0, 1.107), .140, .040, .018, axis=0), torus((.655, 0, 1.107), .138, .018, axis=0), k=.01), (.60, -.18, .93), (.76, .18, 1.28), "lowerarm.l", .010, 700, True)
    hd = U(rbox((.850, 0, 1.095), (.118, .132, .118), .085), cone((.80, -.11, 1.06), (.905, -.158, 1.03), .056, .052), k=.035)
    H.add("mitt", lambda p: hd(p) + .012 * np.exp(-((np.abs(p[:, 1] - .010)) / .011) ** 2) * ss(.87, .93, p[:, 0]), (.70, -.25, .92), (1.01, .18, 1.25), "hand.l", .0105, 680, True)
    # ---- the helmet: a brass ball, one big window, two small, a grille on top
    cave = cyl((0, -.50, 1.690), .270, .20, .02, axis=1)
    H.add("ball", S(BALL, cave, k=.02), (-.58, -.58, 1.22), (.58, .58, 2.34), "head", .014, 2900, uvk=1.1)
    H.add("glass", off(BALL, -.060), (-.5, -.5, 1.38), (.5, .05, 2.0), "head", .020, 560, uvk=.9)
    fr = U(torus((0, -.468, 1.690), .278, .050, axis=1), torus((0, -.520, 1.690), .268, .026, axis=1), k=.02)
    H.add("frame", fr, (-.40, -.60, 1.32), (.40, -.36, 2.06), "head", .0110, 1500)
    H.add("bolt", ring_of(8, lambda a: ell((.300 * np.sin(a + .39), -.515, 1.690 + .300 * np.cos(a + .39)), (.026, .026, .026))), (-.36, -.58, 1.34), (.36, -.46, 2.04), "head", .0085, 760)
    for s in (1, -1):
        H.add("port", U(torus((.515 * s, .02, 1.72), .128, .036, axis=0), k=0), (min(.40 * s, .62 * s), -.18, 1.52), (max(.40 * s, .62 * s), .22, 1.92), "head", .0100, 620)
        H.add("pane", ell((.508 * s, .02, 1.72), (.030, .112, .112)), (min(.44 * s, .58 * s), -.12, 1.58), (max(.44 * s, .58 * s), .16, 1.86), "head", .010, 240)
    H.add("valve", U(cyl((0, .06, 2.300), .085, .050, .020), cone((0, .06, 2.30), (0, .06, 2.42), .030, .030), k=.02), (-.14, -.08, 2.22), (.14, .20, 2.46), "head", .0095, 420)
    H.add("wheel", U(torus((0, .06, 2.425), .118, .024), *[cone((0, .06, 2.425), (.115 * np.cos(a), .06 + .115 * np.sin(a), 2.425), .016, .016) for a in np.arange(3) * np.pi * 2 / 3], k=.01), (-.18, -.12, 2.37), (.18, .24, 2.48), "head", .0085, 620)
    # ---- two bottles on his back, a hose up to the helmet
    for s in (1, -1):
        H.add("tank", U(cone((.150 * s, .42, .78), (.150 * s, .42, 1.16), .128, .128), cone((.150 * s, .42, 1.20), (.150 * s, .42, 1.36), .050, .042), k=.03), (.150 * s - .16, .26, .62), (.150 * s + .16, .58, 1.42), "chest", .0125, 560)
        H.add("tank_ring", U(torus((.150 * s, .42, .84), .130, .018), torus((.150 * s, .42, 1.10), .130, .018)), (.150 * s - .18, .24, .79), (.150 * s + .18, .60, 1.15), "chest", .0095, 560)
    ho = path([(.15, .44, 1.36), (.26, .60, 1.40), (.36, .58, 1.52), (.34, .44, 1.62)], [.040] * 4, .02)
    H.add("hose", lambda p: ho(p) + .006 * np.sin((p[:, 0] + p[:, 1] + p[:, 2]) * 95), (.06, .34, 1.28), (.46, .70, 1.72), "chest", .009, 700)
    H.add("hose", lambda p, f=path([(-.15, .44, 1.36), (-.26, .60, 1.40), (-.36, .58, 1.52), (-.34, .44, 1.62)], [.040] * 4, .02): f(p) + .006 * np.sin((-p[:, 0] + p[:, 1] + p[:, 2]) * 95), (-.46, .34, 1.28), (-.06, .70, 1.72), "chest", .009, 700)
    # ---- the anchor: ring behind the hand, stock, shank, two flukes at the far end
    W = lambda f: (lambda p: f(loc(p))); b0, b1 = G + (-.70, -1.66, -.20), G + (.70, .62, .20)
    H.add("an_iron", W(U(cone((0, 0, -.40), (0, 0, 1.20), .062, .082), cyl((0, 0, -.36), .085, .050, .02), k=.02)), G + (-.14, -1.34, -.14), G + (.14, .52, .14), "handslot.r", .0115, 700)
    H.add("an_ring", W(torus((0, 0, -.52), .115, .030, axis=1)), G + (-.18, .34, -.06), G + (.18, .72, .06), "handslot.r", .0095, 520)
    H.add("an_stock", W(U(rbox((0, 0, .30), (.330, .052, .058), .030), sph((.335, 0, .30), .066), sph((-.335, 0, .30), .066), k=.02)), G + (-.44, -.42, -.10), G + (.44, -.18, .10), "handslot.r", .0110, 620)
    arc = [(.0, 0, 1.26), (.20, 0, 1.22), (.38, 0, 1.08), (.50, 0, .88)]
    arms = U(path(arc, [.105, .092, .076, .052], .03), path([(-x, y, z) for x, y, z in arc], [.105, .092, .076, .052], .03), cone((0, 0, 1.22), (0, 0, 1.44), .100, .020), k=.03)
    H.add("an_iron", W(arms), b0, b1, "handslot.r", .0125, 1300)
    fl = lambda s: rot(mv(plate(smooth_poly([(0, .235), (.155, -.075), (.03, -.045), (-.03, -.045), (-.155, -.075)], 1), 0, .046, .016), (0, 0, 0)), 1, -28 * s)
    H.add("an_fluke", W(U(mv(fl(-1), (.500, 0, .90)), mv(fl(1), (-.500, 0, .90)))), G + (-.78, -1.22, -.12), G + (.78, -.62, .12), "handslot.r", .0110, 900)
    H.add("an_rope", W(U(*[rot(torus((0, 0, z), .083, .019), 1, 7, (0, 0, z)) for z in (.44, .485, .53, .575)])), G + (-.13, -.64, -.13), G + (.13, -.40, .13), "handslot.r", .0085, 900)
    H.add("barnacle", W(U(*[S(cone((x, y, z), (x * 1.0, y + .035 * np.sign(y), z), .034, .022), sph((x, y + .050 * np.sign(y), z), .020), k=.006) for x, y, z in ((.05, .072, .92), (-.02, .078, 1.02), (.16, .085, 1.20), (-.24, -.080, 1.17), (.03, -.075, .80))])), b0, b1, "handslot.r", .0090, 700)
    return H

GLOSS = {"bell": .9, "ball": .9, "frame": .95, "glass": .75, "pane": .9, "tank": .55, "plate": .8, "an_iron": .65, "an_fluke": .75, "an_stock": .6, "an_ring": .7, "toecap": .8, "lead": .4, "mitt": .3, "boot": .2}
BR = ("bell", "ball", "neck", "plate", "cuff", "toecap", "valve", "tank_ring")
DK = ("bell_rim", "frame", "port", "wheel", "bolt")
LEG = ("boot", "leg", "sole", "toecap")

def paint(name, p, n, ao):
    c = np.empty_like(p); gloss = np.full(len(p), GLOSS.get(name, .0)); glow = np.zeros(len(p)); x, y, z = p.T
    pat = noise3(p, np.array([8., 8., 8.]), 7) * .6 + noise3(p, np.array([23., 23., 23.]), 8) * .4
    if name in BR:
        c[:] = BRASS; c += (BRASS2 - c) * (ss(.05, .98, n[:, 2]) * .75)[:, None]; c += (BRASS3 - c) * ((1 - ss(-.75, .10, n[:, 2])) * .65)[:, None]; gloss = np.maximum(gloss, .85)
        k = ss(.66, .80, pat) * .55; c += (hexc("5f9c8a") - c) * k[:, None]; gloss *= 1 - .7 * k                                     # verdigris
        if name == "ball":
            k = np.maximum(band(np.abs(x), .0, .008) * (y > .1), band(z, 1.965, .008) * (y > -.30)); c *= (1 - .45 * k)[:, None]
    elif name in DK: c[:] = BRASS3 * 1.05; c += (BRASS2 - c) * (ss(.1, .95, n[:, 2]) * .70)[:, None]; gloss[:] = .95
    elif name in ("glass", "pane"):
        c[:] = GLASS; c += (hexc("2f7f9c") - c) * (ss(1.45, 1.95, z) * .75)[:, None]
        if name == "glass":                                                                                                          # two painted reflections
            u, v = x + .02, z - 1.69; r = np.hypot(u, v); a = np.arctan2(v, u); k = band(r, .200, .016) * (np.abs(a - 2.25) < .42) + band(r, .150, .010) * (np.abs(a - 2.35) < .20); c += (hexc("c8f4ff") - c) * np.clip(k, 0, 1)[:, None] * .9
        else: glow[:] = .15; c += (hexc("8fe8ff") - c) * .35
    elif name in ("suit", "sleeve", "leg"):
        c[:] = CANVAS; c += (CANVAS2 - c) * (ss(.45, .80, pat) * .40)[:, None]; w = np.array([90., 90., 90.]); k = noise3(p, w, 3); c *= (.93 + .12 * k)[:, None]
        q = np.abs(x) if name != "sleeve" else y; k = band(q, .0 if name == "sleeve" else .0, .005) * (y < 0 if name == "suit" else 1); c *= (1 - .35 * k)[:, None]
        if name == "leg": k = (np.hypot(np.abs(x) - .185, z - .43) < .062) & (y < 0); c = np.where(k[:, None], hexc("c9a35c"), c)
    elif name == "mitt": c[:] = RUBBER * 1.25; c += (hexc("50608c") - c) * (ss(.2, .95, n[:, 2]) * .5)[:, None]
    elif name == "boot": c[:] = RUBBER
    elif name == "sole": c[:] = IRON
    elif name in ("belt", "an_rope"): c[:] = ROPE_ if name == "an_rope" else hexc("5c4632"); c *= (.80 + .3 * (np.sin((x + y) * 90 + z * 160) > 0))[:, None] if name == "an_rope" else 1
    elif name in ("lead", "strap"): c[:] = IRON * .95 if name == "lead" else hexc("5c4632"); c += (IRON2 - c) * (ss(.2, .95, n[:, 2]) * (.6 if name == "lead" else .2))[:, None]
    elif name == "tank": c[:] = hexc("d8dde8"); c += (hexc("e2b53c") - c) * ((z > 1.14))[:, None]; k = band(z, .97, .035); c += (hexc("c23b3b") - c) * k[:, None]
    elif name == "hose": c[:] = RUBBER * 1.1
    elif name == "sign": c[:] = BRASS3 * .7
    elif name in ("an_iron", "an_stock", "an_fluke", "an_ring"):
        c[:] = IRON; c += (IRON2 - c) * (ss(.0, .98, n[:, 2]) * .70)[:, None]; k = ss(.58, .76, pat) * .75; c += (RUST - c) * k[:, None]; gloss *= 1 - .8 * k
        if name == "an_fluke": q = loc(p); k = ss(.0, .02, np.abs(q[:, 0]) - .585); c += (hexc("e8eefc") - c) * (k * .8)[:, None]
        if name == "an_stock": c = c * .55 + BRASS * .55
    elif name == "barnacle": c[:] = hexc("e9e4d6"); c += (hexc("9fb3b0") - c) * ((1 - ss(-.3, .8, n[:, 1] * np.sign(1e-6 + n[:, 1]))) * .5)[:, None]
    return np.clip(c, 0, 1), gloss, glow
EYES = {"kind": "visor", "x": .115, "z": 1.700, "w": .125, "h": .140, "lift": .012, "f": off(BALL, -.060)}
