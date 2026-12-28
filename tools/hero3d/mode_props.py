"""What stands on the two maps with other rules: 推车 = cart, wheel, gate post; 乱战 = throne, supply crate. Black, yellow and grey
stone like the rest of the arena; anything in the colour of a side (flag, gem of the gate) is added in the game."""
import numpy as np
from sdf import *
from kit import Hero, ss, noise3, hexc
from stage_props import ngon, prism, STONE, STONE2, BRASS, BRASS_D
YEL, YEL2, INK, INK2, STEEL, STEEL2 = hexc("ffd020"), hexc("d48e12"), hexc("33343c"), hexc("555762"), hexc("8d909c"), hexc("d9dce6")
VELVET, VELVET2, LAMP = hexc("3b2f52"), hexc("6d5890"), hexc("fff2c0")

def cart():                                                              # facing +x
    H = Hero("cart", 1024); lo, hi = (-1, -.7, .1), (1.1, .7, 1.0)
    H.add("frame", U(rbox((0, 0, .33), (.80, .40, .085), .035), rbox((.0, .0, .33), (.92, .13, .06), .03), k=.02), lo, hi, "x", .015, 800)
    # the tub: wide at the top, hollow
    def tub(p, g=0.0):
        k = (p[:, 2] - .40) / .50; hx, hy = .56 + .16 * k - g, .34 + .10 * k - g
        a = np.stack([np.abs(p[:, 0]) - hx + .07, np.abs(p[:, 1]) - hy + .07], -1); d = np.hypot(*np.maximum(a, 0).T) + np.minimum(a.max(-1), 0) - .07
        b = np.abs(p[:, 2] - .65) - .25; return np.maximum(d * .95, b)
    hollow = lambda p: np.maximum(tub(p, .06), .62 - p[:, 2] if False else .60 - p[:, 2])
    cut = lambda p: np.maximum(np.maximum(tub(np.stack([p[:, 0], p[:, 1], np.minimum(p[:, 2], .88)], -1), .065), .60 - p[:, 2]), p[:, 2] - 1.2)
    H.add("tub", S(off(tub, -.0), cut, k=.02), lo, hi, "x", .014, 2400)
    H.add("lip", S(I(off(tub, .030), rbox((0, 0, .885), (2, 2, .042), .02), k=.02), cut, k=.015), lo, (1.1, .7, 1.05), "x", .0125, 1500)
    for sx in (-1, 1):
        for sy in (-1, 1): H.add("iron", cone((.55 * sx, .335 * sy, .41), (.705 * sx, .425 * sy, .90), .046, .050), (.6 * sx - .22, .38 * sy - .16, .32), (.6 * sx + .22, .38 * sy + .16, .98), "x", .013, 200)
        H.add("iron", I(off(tub, .020), rbox((0, 0, .62), (.055, 2, .30), .02), half((0, -sx, 0), 0.0), k=.012), (-.1, -.55, .3), (.1, .55, .95), "x", .012, 420)
        H.add("bumper", U(rbox((.93 * sx, 0, .33), (.055, .30, .075), .04), cone((.80 * sx, 0, .33), (.93 * sx, 0, .33), .05, .05), k=.02), (.92 * sx - .22, -.4, .2), (.92 * sx + .22, .4, .46), "x", .013, 420)
        H.add("lamp_c", cyl((.79, .24 * sx, .62), .098, .065, .025, axis=0), (.66, .24 * sx - .14, .48), (.90, .24 * sx + .14, .76), "x", .010, 360)
        H.add("lamp", ell((.855, .24 * sx, .62), (.030, .072, .072)), (.80, .24 * sx - .1, .52), (.90, .24 * sx + .1, .72), "x", .009, 200)
    H.add("ore", U(*[mv(rot(rbox((0, 0, 0), (.13, .12, .11), .035), 2, a * 37), (x, y, z)) for a, (x, y, z) in enumerate([(-.42, -.14, .70), (-.38, .17, .72), (-.10, .22, .69), (.17, .20, .72), (.44, .12, .71), (.42, -.17, .72), (.12, -.23, .70), (-.16, -.24, .72), (0, 0, .66)])], k=.02), (-.7, -.45, .5), (.7, .45, .92), "x", .016, 1100)
    H.add("cradle", U(torus((0, 0, .90), .245, .042), *[cone((.245 * np.cos(a), .245 * np.sin(a), .90), (.36 * np.cos(a), .30 * np.sin(a), .74), .035, .040) for a in np.arange(4) * np.pi / 2 + np.pi / 4], k=.02), (-.45, -.4, .64), (.45, .4, .98), "x", .0115, 900)
    H.add("pole", U(cone((-.66, 0, .40), (-.66, 0, 2.02), .032, .026), sph((-.66, 0, 2.05), .052), k=.01), (-.76, -.1, .34), (-.56, .1, 2.14), "x", .012, 260)
    return H

def cart_wheel():                                                        # turns round y
    H = Hero("cart_wheel", 256); lo, hi = (-.3, -.12, -.3), (.3, .12, .3)
    H.add("tyre", S(U(cyl((0, 0, 0), .205, .062, .02, axis=1), cyl((0, .045, 0), .245, .020, .012, axis=1), k=.01), *[cone((.125 * np.cos(a), -.2, .125 * np.sin(a)), (.125 * np.cos(a), .2, .125 * np.sin(a)), .036, .036) for a in np.arange(5) * np.pi * .4], k=.008), lo, hi, "x", .011, 900)
    H.add("hub", U(cyl((0, 0, 0), .060, .092, .02, axis=1)), lo, hi, "x", .011, 240)
    return H

def gatepost():
    H = Hero("gatepost", 512); lo, hi = (-.35, -.35, -.03), (.35, .35, 1.6); O = lambda r: ngon(8, r, np.pi / 8)
    H.add("plinth", U(prism(O(.27), -.02, .12, .025), prism(O(.22), .10, .22, .025), k=.015), lo, hi, "x", .013, 500)
    H.add("shaft", prism(O(.165), .20, 1.06, .025, .16), lo, hi, "x", .013, 420)
    for z in (.36, .92): H.add("band", prism(O(.176 - .025 * (z > .5)), z - .045, z + .045, .015), lo, hi, "x", .010, 360)
    H.add("cap", U(prism(O(.17), 1.04, 1.10, .015), prism(O(.21), 1.09, 1.18, .02), k=.015), lo, hi, "x", .012, 420)
    H.add("claw", U(*[path([(.13 * np.cos(a), .13 * np.sin(a), 1.16), (.17 * np.cos(a), .17 * np.sin(a), 1.27), (.12 * np.cos(a), .12 * np.sin(a), 1.38)], [.036, .030, .010]) for a in np.arange(4) * np.pi / 2 + np.pi / 4]), lo, hi, "x", .010, 520)
    return H

def throne():                                                            # looks towards -y (the camera of the game)
    H = Hero("throne", 1024); lo, hi = (-1.1, -1.1, -.03), (1.1, 1.1, 2.0); O = lambda r: ngon(8, r, np.pi / 8)
    H.add("step", prism(O(1.02), -.02, .135, .03), lo, (1.1, 1.1, .2), "x", .018, 900)
    H.add("step2", prism(O(.80), .12, .27, .03), lo, (1.1, 1.1, .34), "x", .017, 800)
    H.add("inlay", S(prism(O(.93), .10, .150, .008), prism(O(.885), 0, .3, .01), k=.005), lo, (1.1, 1.1, .2), "x", .011, 700)
    H.add("seat", U(rbox((0, .02, .42), (.40, .33, .17), .06), rbox((0, .02, .30), (.44, .37, .05), .03), k=.02), (-.55, -.5, .2), (.55, .5, .66), "x", .015, 700)
    H.add("cushion", ell((0, -.02, .61), (.31, .29, .085)), (-.4, -.4, .5), (.4, .4, .74), "x", .013, 420)
    for s in (-1, 1):
        arm = U(path([(.385 * s, .22, .82), (.385 * s, -.20, .82), (.385 * s, -.33, .74), (.385 * s, -.345, .56)], [.070, .072, .066, .050], .03), cone((.385 * s, -.27, .30), (.385 * s, -.30, .70), .062, .055), k=.03)
        H.add("gold", arm, (.385 * s - .13, -.5, .22), (.385 * s + .13, .32, .95), "x", .0125, 620)
        H.add("gold", sph((.385 * s, -.335, .82), .088), (.385 * s - .12, -.46, .7), (.385 * s + .12, -.22, .94), "x", .011, 220)
        H.add("gold", U(cone((.36 * s, .30, .28), (.40 * s, .34, 1.52), .070, .060), sph((.40 * s, .34, 1.60), .088), k=.02), (.38 * s - .16, .16, .2), (.38 * s + .16, .5, 1.74), "x", .0125, 520)
        H.add("knob", ell((.40 * s, .34, 1.735), (.052, .052, .080)), (.40 * s - .1, .24, 1.62), (.40 * s + .1, .44, 1.85), "x", .009, 160)
    back = smooth_poly([(-.33, .60), (.33, .60), (.355, 1.36), (.20, 1.62), (0, 1.74), (-.20, 1.62), (-.355, 1.36)], 2)
    H.add("back", plate(back, .325, .050, .02), (-.5, .2, .5), (.5, .45, 1.85), "x", .014, 700)
    inn = [(x * .80, .60 + (z - .60) * .86 + .02) for x, z in back]
    H.add("velvet", lambda p, f=plate(inn, .285, .038, .03): f(p) + .016 * np.exp(-((np.mod(p[:, 0] * 1.0 + .115, .23) - .115) ** 2 + (np.mod(p[:, 2] - .68, .23) - .115) ** 2) / .0011) * (p[:, 1] < .29), (-.4, .18, .55), (.4, .36, 1.7), "x", .011, 1500)
    pts = [(-.36, 1.50), (-.40, 1.76), (-.235, 1.68), (-.13, 1.90), (0, 1.72), (.13, 1.90), (.235, 1.68), (.40, 1.76), (.36, 1.50), (.18, 1.60), (0, 1.66), (-.18, 1.60)]
    top = [(-.37, 1.36), (-.42, 1.66), (-.24, 1.72), (0, 2.02), (.24, 1.72), (.42, 1.66), (.37, 1.36), (.21, 1.60), (0, 1.72), (-.21, 1.60)]
    H.add("gold", plate(top, .335, .062, .022), (-.55, .2, 1.3), (.55, .45, 2.1), "x", .012, 900)
    for x, z, r in ((0, 2.03, .062), (-.255, 1.76, .045), (.255, 1.76, .045)): H.add("knob", sph((x, .335, z), r), (x - .1, .24, z - .1), (x + .1, .44, z + .1), "x", .009, 150)
    rg = np.random.default_rng(4); cs = []
    for i in range(26):
        a = rg.uniform(-.92, -.08) * np.pi; d = rg.uniform(.62, .98); z = .285 if d < .72 else .150
        cs.append(rot(rot(cyl((0, 0, 0), .078, .016, .008), 0, rg.uniform(-20, 20)), 1, rg.uniform(-20, 20))); cs[-1] = mv(cs[-1], (d * np.cos(a), d * np.sin(a), z + rg.uniform(.0, .035)))
    H.add("coins", U(*cs), (-1.1, -1.1, .12), (1.1, .1, .40), "x", .0115, 2600)
    return H

def crate():
    H = Hero("crate", 512); lo, hi = (-.55, -.55, -.03), (.55, .55, .85)
    H.add("box", rbox((0, 0, .36), (.40, .40, .33), .07), lo, hi, "x", .015, 700)
    fr = I(rbox((0, 0, .36), (.455, .455, .375), .06), U(*[rbox((sx * .37, sy * .37, .36), (.095, .095, 1), .02) for sx in (-1, 1) for sy in (-1, 1)], *[rbox((0, sy * .37, sz), (1, .095, .080), .02) for sy in (-1, 1) for sz in (.055, .665)], *[rbox((sx * .37, 0, sz), (.095, 1, .080), .02) for sx in (-1, 1) for sz in (.055, .665)]), k=.012)
    H.add("irons", fr, lo, hi, "x", .013, 2600)
    st = [((.165 if i % 2 == 0 else .072) * np.sin(np.pi * i / 5), (.165 if i % 2 == 0 else .072) * np.cos(np.pi * i / 5)) for i in range(10)]
    for a in (0, 90, 180, 270): H.add("star", rot(mv(plate(st, 0, .030, .012), (0, -.41, .36)), 2, a), lo, hi, "x", .010, 260)
    H.add("star", mv(rot(plate(st, 0, .030, .012), 0, 90), (0, 0, .70)), (-.3, -.3, .6), (.3, .3, .8), "x", .010, 260)
    return H

def paint(name, p, n, ao):
    c = np.empty_like(p); gloss = np.zeros(len(p)); glow = np.zeros(len(p)); x, y, z = p.T
    if name in ("plinth", "shaft", "step", "step2"):
        c[:] = STONE * (.80 if name in ("plinth", "step") else 1); c += (STONE2 - c) * ss(.2, .95, n[:, 2])[:, None] * .6
        if name == "step2": c *= .92
    elif name in ("tub", "box"):
        c[:] = YEL; c += (YEL2 - c) * (ss(.75, .40, z) * .5 if name == "tub" else ss(.5, .05, z) * .45)[:, None]
        if name == "tub":                                                # hazard stripes along the lower edge, a dark inside
            u = np.where(np.abs(n[:, 0]) > np.abs(n[:, 1]), y, x); k = (z < .565) & (np.abs(((u + z * .9) / .20) % 1 - .5) < .25); c = np.where(k[:, None], INK, c)
            inside = (np.abs(x) < .62) & (np.abs(y) < .37) & (z > .56) & ((x * n[:, 0] + y * n[:, 1]) < 0); c = np.where(inside[:, None], INK * .8, c)
        else: k = np.abs(((z - .36) / .165) % 1 - .5) > .46; c = np.where(k[:, None], c * .72, c)
        gloss[:] = .35
    elif name in ("frame", "irons", "tyre", "lamp_c", "cap"): c[:] = INK; c += (INK2 - INK) * ss(.0, .95, n[:, 2])[:, None]; gloss[:] = .5
    elif name in ("lip", "iron", "bumper", "pole", "cradle"): c[:] = STEEL; c += (STEEL2 - STEEL) * ss(.0, .95, n[:, 2])[:, None]; gloss[:] = .8
    elif name == "hub": c[:] = YEL; gloss[:] = .6
    elif name == "ore":
        c[:] = hexc("54565f"); k = noise3(p, np.array([13., 13., 13.]), 3); c = np.where((k > .70)[:, None], YEL * .95, c); gloss[:] = .3
    elif name == "lamp": c[:] = LAMP; glow[:] = 1.0
    elif name in ("gold", "band", "claw", "coins", "back"):
        c[:] = hexc("ffce3e"); c += (hexc("c07f1c") - c) * (1 - ss(-.6, .4, n[:, 2]))[:, None] * .75; gloss[:] = .95
        if name == "back": c = c * .78
    elif name == "inlay": c[:] = hexc("ffdc6a"); glow[:] = .8
    elif name == "seat": c[:] = INK * 1.1; c += (hexc("ffce3e") - c) * ((np.abs(z - .30) < .035))[:, None]; gloss[:] = .4
    elif name in ("cushion", "velvet"): c[:] = VELVET; c += (VELVET2 - VELVET) * ss(-.2, .9, n[:, 2] if name == "cushion" else -n[:, 1])[:, None] * .7; gloss[:] = .15
    elif name == "knob": c[:] = hexc("fff0b8"); glow[:] = .45; gloss[:] = .9
    elif name == "star": c[:] = hexc("fff6d6"); glow[:] = .65
    return c, gloss, glow
LEG = ()
