"""Things that stand in the arena: pillar, wall, core pedestal, rim lamp. Warm stone, brass, inlaid neon. One unit = one metre, z up."""
import numpy as np
from sdf import *
from kit import Hero, ss, noise3, hexc

STONE, STONE2, DARK, BRASS, BRASS_D = hexc("d9cfe6"), hexc("f4eef8"), hexc("5b5690"), hexc("f2b84f"), hexc("b8722c")
NEON, CLOTH, CLOTH2 = hexc("b48cff"), hexc("6a4fd0"), hexc("8d74ee")

def ngon(n, r, a0=0.0): return [(r * np.sin(a0 + 2 * np.pi * i / n), r * np.cos(a0 + 2 * np.pi * i / n)) for i in range(n)]
def prism(poly, z0, z1, rd=0.02, taper=0.0):
    """an upright block over a polygon in the xy plane"""
    poly = np.asarray(poly, float); zc, h = (z0 + z1) / 2, (z1 - z0) / 2
    def f(p):
        k = 1.0 - taper * (p[:, 2] - z0) / (z1 - z0)
        a = poly2(p[:, :2] / k[:, None], poly) * np.minimum(k, 1) + rd; b = np.abs(p[:, 2] - zc) - h + rd
        return np.minimum(np.maximum(a, b), 0) + np.sqrt(np.maximum(a, 0) ** 2 + np.maximum(b, 0) ** 2) - rd
    return f

def pillar():
    H = Hero("pillar", 1024); lo, hi = (-.8, -.8, 0), (.8, .8, 1.9); O = lambda r: ngon(8, r, np.pi / 8)
    H.add("plinth", U(prism(O(0.66), -0.02, 0.14, 0.03), prism(O(0.60), 0.10, 0.30, 0.03, 0.05), k=0.02), lo, hi, "x", 0.016, 900)
    drum = prism(O(0.47), 0.26, 0.86, 0.035, 0.10)
    grooves = lambda p: drum(p) + 0.018 * (np.cos(np.arctan2(p[:, 0], p[:, 1]) * 8) > 0.90)
    H.add("drum", drum, lo, hi, "x", 0.015, 900)
    for i in range(8):                                    # inlaid brass ribs on the corners
        a = np.pi / 8 + i * np.pi / 4; c = np.array([np.sin(a), np.cos(a)])
        H.add("rib", cone((c[0] * .475, c[1] * .475, .30), (c[0] * .435, c[1] * .435, .84), 0.034, 0.030), (c[0] * .46 - .1, c[1] * .46 - .1, .22), (c[0] * .46 + .1, c[1] * .46 + .1, .92), "x", 0.012, 120)
    H.add("cap", U(prism(O(0.52), 0.84, 0.92, 0.025), prism(O(0.60), 0.90, 1.04, 0.035), k=0.03), lo, hi, "x", 0.015, 900)
    H.add("neon", I(shell(prism(O(0.50), 0.3, 1.2, 0.02), 0.030), rbox((0, 0, .800), (1, 1, 0.022), 0.01), k=0.01), (-.6, -.6, .74), (.6, .6, .86), "x", 0.011, 700)
    H.add("bowl", S(lathe([(0.30, 1.16), (0.33, 1.13), (0.24, 1.04), (0.20, 1.02)], rd=0.012), sph((0, 0, 1.36), 0.30), k=0.02), (-.45, -.45, .98), (.45, .45, 1.24), "x", 0.012, 800)
    cr = []
    for x, y, h, r, t in ((0, 0, .46, .105, 0), (.11, .05, .28, .070, .24), (-.10, .07, .30, .070, -.22), (.02, -.12, .25, .065, .05)):
        P = ngon(6, r, x * 9); f = prism(P, 1.06, 1.06 + h, 0.004, 0.25)
        tip = lambda p, h=h, r=r: np.hypot(p[:, 0], p[:, 1]) * 0.86 + (p[:, 2] - 1.06 - h) * 0.52
        cr.append(mv(rot(I(f, tip), 1, np.degrees(t), (0, 0, 1.06)), (x, y, 0)))
    H.add("gem", U(*cr), (-.4, -.4, 1.02), (.4, .4, 1.62), "x", 0.010, 700)
    return H

def wall():
    H = Hero("wall", 1024); L = 3.0; W = 0.30                            # 6 x 0.6 metres, low enough to look over
    H.add("base", rbox((0, 0, .09), (L + .04, W + .06, .12), 0.035), (-3.1, -.4, -.03), (3.1, .4, .24), "x", 0.026, 1100)
    body = rbox((0, 0, .36), (L - .04, W - .035, .24), 0.05)
    joints = lambda p: np.minimum(np.abs(((p[:, 0] / 0.75 + 0.5 * (p[:, 2] > .36)) % 1) - 0.5) * 0.75, np.abs(p[:, 2] - .36))
    H.add("body", lambda p: body(p) + 0.016 * (1 - ss(0.010, 0.026, joints(p))), (-3.05, -.36, .12), (3.05, .36, .64), "x", 0.022, 3400, uvk=1.1)
    top = rbox((0, 0, .645), (L + .02, W + .035, .062), 0.030)
    cut = lambda p: 0.018 * (1 - ss(0.008, 0.022, np.abs(((p[:, 0] / 1.0) % 1) - 0.5) * 1.0))
    H.add("top", lambda p: top(p) + cut(p), (-3.1, -.42, .55), (3.1, .42, .74), "x", 0.020, 2000)
    H.add("neon", rbox((0, 0, .712), (L - .42, .035, .020), 0.012), (-3, -.08, .67), (3, .08, .76), "x", 0.014, 220)
    for s in (-1, 1):
        x = s * (L - .12)
        P = lambda r: [(x + a, b) for a, b in ngon(8, r, np.pi / 8)]
        H.add("post", U(prism([(x + a, b) for a, b in ngon(8, .40, np.pi / 8)], -.02, .16, .03), prism([(x + a, b) for a, b in ngon(8, .33, np.pi / 8)], .14, .84, .03), k=0.02), (x - .5, -.5, -.03), (x + .5, .5, .9), "x", 0.017, 800)
        H.add("cap", prism([(x + a, b) for a, b in ngon(8, .39, np.pi / 8)], .82, .94, .03), (x - .5, -.5, .78), (x + .5, .5, 1.0), "x", 0.015, 520)
        H.add("knob", U(ell((x, 0, 1.00), (.17, .17, .07)), sph((x, 0, 1.12), .125), k=0.03), (x - .25, -.25, .9), (x + .25, .25, 1.3), "x", 0.013, 460)
    for y in (-1, 1):                                                    # two cloths over each side
        for x in (-1.25, 1.25):
            def cloth(p, x=x, y=y):
                u = p[:, 0] - x; w = 0.36; yy = y * (W + .045 + 0.012 * np.cos(u * 26) * ss(.66, .3, p[:, 2]) if False else W + .045 + 0.010 * np.cos(u * 26))
                hem = 0.17 + 0.16 * np.abs(u) / w * -1 + 0.12
                return np.maximum(np.maximum(np.abs(p[:, 1] - yy) - 0.016, np.abs(u) - w), np.maximum(p[:, 2] - .69, (0.30 - 0.17 * (1 - np.abs(u) / w)) - p[:, 2])) * 0.8
            H.add("cloth", cloth, (x - .45, y * .35 - .1, .08), (x + .45, y * .35 + .1, .74), "x", 0.012, 420, uvk=1.5)
    return H

def pedestal():
    H = Hero("pedestal", 1024); lo, hi = (-1.0, -1.0, -.03), (1.0, 1.0, .6); O = lambda r, n=12: ngon(n, r)
    H.add("ring", S(prism(O(.92), -.02, .085, .025), prism(O(.70), -.1, .3, .01), k=0.015), lo, hi, "x", 0.015, 1300)
    H.add("neon", S(prism(O(.70), .0, .050, .008), prism(O(.655), -.1, .3, .01), k=0.005), lo, hi, "x", 0.012, 700)
    H.add("disc", prism(O(.655), -.02, .062, .02), lo, hi, "x", 0.015, 500)
    return H

def paint(name, p, n, ao):
    c = np.empty_like(p); gloss = np.zeros(len(p)); glow = np.zeros(len(p)); x, y, z = p.T
    if name in ("plinth", "drum", "base", "body", "post", "ring", "disc"):
        c[:] = STONE; c += (STONE2 - STONE) * ss(0.2, 0.95, n[:, 2])[:, None] * 0.8
        if name in ("plinth", "base", "ring"): c *= 0.82
        if name == "body":
            row = np.floor((z - .36) / 0.36 + 1); col = np.floor(x / 0.75 + 0.5 * (z > .36) + .0)
            r = np.sin(row * 41.3 + col * 17.7 + np.sign(y) * 3.1) * 43758.5; r = r - np.floor(r); c *= (0.88 + 0.20 * r)[:, None]
        if name == "disc": c[:] = DARK; c += (hexc("8f86cf") - DARK) * (np.abs(((np.arctan2(x, y) / (2 * np.pi) * 12) % 1) - .5) < 0.03)[:, None]
        k = (noise3(p, np.array([9., 9., 9.]), 4) > 0.80) & (np.abs(n[:, 2]) < .8); c *= (1 - 0.10 * k)[:, None]
    elif name in ("cap", "top"):
        c[:] = DARK * 1.25; c += (hexc("a49be0") - c) * ss(0.4, 0.98, n[:, 2])[:, None] * 0.75
    elif name in ("rib", "bowl", "knob", "claw", "foot"):
        c[:] = BRASS; c += (BRASS_D - BRASS) * (1 - ss(-0.6, 0.35, n[:, 2]))[:, None] * 0.8; gloss[:] = 0.9
    elif name == "neon": c[:] = NEON; glow[:] = 1.0
    elif name == "gem":
        c[:] = hexc("9d7bff"); c += (hexc("f1e6ff") - c) * ss(1.15, 1.55, z)[:, None]; glow[:] = 0.55; gloss[:] = 0.8
    elif name == "cloth":
        u = np.abs(np.abs(x) - 1.25); c[:] = CLOTH; c += (CLOTH2 - CLOTH) * ss(-.4, .9, np.cos((np.abs(x) - 1.25) * 26))[:, None] * 0.6
        hem = 0.30 - 0.17 * (1 - u / .36); k = (1 - ss(.018, .026, np.abs(z - hem - .045))) + (1 - ss(.010, .016, np.abs(u - .325))) * (z > hem + .03); c += (BRASS - c) * np.clip(k, 0, 1)[:, None]
        # the four-pointed star
        a, b = u, np.abs(z - .44); k = (np.sqrt(a) + np.sqrt(b) < np.sqrt(.135)); c = np.where(k[:, None], STONE2, c)
    return c, gloss, glow
LEG = ()
