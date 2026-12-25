"""铁壁：胖墩墩的圆盾骑士。大头盔、羽冠、厚肩甲、半人高的盾。"""
import numpy as np
from sdf import *
from kit import Hero, ss, noise3, hexc

STEEL, STEEL2, NAVY, GOLD, GOLD_D = hexc("8397dc"), hexc("bccbfb"), hexc("2c3777"), hexc("ffc64a"), hexc("d98a2b")
BLUE, CREAM, CYAN, LEATHER, PLUME, PLUME2 = hexc("3a62d8"), hexc("f3efe2"), hexc("8ff0ff"), hexc("6b4a3a"), hexc("1f57e0"), hexc("58a6ff")

def limb(b1, b2, x0, x1, ax=0):
    """weights that slide from bone b1 to b2 between x0 and x1 along an axis"""
    def w(v):
        k = ss(min(x0, x1), max(x0, x1), v[:, ax])
        if x1 < x0: k = 1 - k
        return {b1: 1 - k, b2: k}
    return w

def body_w(v):
    k1 = ss(0.58, 0.72, v[:, 2]); k2 = ss(0.90, 1.06, v[:, 2])
    return {"hips": 1 - k1, "spine": k1 * (1 - k2), "chest": k1 * k2}

def chain_w(names, z):
    """weights along a hanging chain: names[i] rules at height z[i]"""
    def w(v):
        out = {}
        for i, n in enumerate(names):
            a = np.ones(len(v))
            if i > 0: a = a * ss(z[i - 1], z[i], v[:, 2]) if z[i] > z[i - 1] else a * (1 - ss(z[i], z[i - 1], v[:, 2]))
            if i < len(names) - 1: a = a * ((1 - ss(z[i], z[i + 1], v[:, 2])) if z[i + 1] > z[i] else ss(z[i + 1], z[i], v[:, 2]))
            out[n] = a
        return out
    return w

SH = np.array([0.883, 0.0, 1.235])                 # middle of the shield in the rest pose: face up, top forward
def shield_frame(f): return lambda p: f(np.stack([p[:, 0] - SH[0], SH[2] - p[:, 2], -p[:, 1] - SH[1]], -1))
def sl(P): return np.stack([P[..., 0] - SH[0], SH[2] - P[..., 2], -P[..., 1] - SH[1]], -1)
OUT = smooth_poly([(0, 0.66), (0.30, 0.60), (0.50, 0.62), (0.53, 0.22), (0.44, -0.24), (0.22, -0.56), (0, -0.74), (-0.22, -0.56), (-0.44, -0.24), (-0.53, 0.22), (-0.50, 0.62), (-0.30, 0.60)], 2)
def star(r, q, n=4):
    return [((r if i % 2 == 0 else q) * np.sin(np.pi * i / n), (r if i % 2 == 0 else q) * np.cos(np.pi * i / n)) for i in range(2 * n)]

def build():
    H = Hero("aegis")
    H.bones = [("cape1", (0, 0.27, 1.12), (0, 0.34, 0.86), "chest"), ("cape2", (0, 0.34, 0.86), (0, 0.40, 0.58), "cape1"), ("cape3", (0, 0.40, 0.58), (0, 0.45, 0.30), "cape2"),
        ("plume1", (0, 0.02, 2.22), (0, 0.24, 2.42), "head"), ("plume2", (0, 0.24, 2.42), (0, 0.50, 2.34), "plume1"), ("plume3", (0, 0.50, 2.34), (0, 0.64, 2.06), "plume2"), ("plume4", (0, 0.64, 2.06), (0, 0.66, 1.78), "plume3")]
    lo, hi = (-0.8, -0.8, 0), (0.8, 0.8, 1.5)
    # ---- trunk
    under = U(ell((0, 0, 0.72), (0.29, 0.24, 0.24)), ell((0, 0, 0.55), (0.29, 0.245, 0.16)), k=0.10)
    H.add("under", under, (-.35, -.3, .35), (.35, .3, 1.0), body_w, 0.016, 700)
    chest = U(rbox((0, 0.0, 0.98), (0.40, 0.31, 0.25), 0.21), ell((0, -0.10, 0.96), (0.33, 0.26, 0.22)), k=0.10)
    chest = S(chest, rbox((0, 0, 0.62), (0.6, 0.6, 0.10), 0.02), k=0.05)
    keel = lambda p: chest(p) - 0.030 * np.exp(-(p[:, 0] / 0.055) ** 2) * (p[:, 1] < 0) * ss(-0.05, -0.2, p[:, 1]) if False else chest(p) - 0.030 * np.exp(-(p[:, 0] / 0.055) ** 2) * ss(0.02, 0.22, -p[:, 1])
    H.add("chest", keel, (-.45, -.42, .66), (.45, .36, 1.26), body_w, 0.013, 1900)
    rim = I(shell(off(chest, 0.008), 0.024), rbox((0, 0, 0.745), (0.6, 0.6, 0.034), 0.01), k=0.02)
    H.add("chest_rim", rim, (-.46, -.44, .68), (.46, .4, .82), body_w, 0.010, 900)
    H.add("gorget", U(torus((0, 0, 1.225), 0.235, 0.052, sq=(1.12, 1.0)), torus((0, 0, 1.285), 0.215, 0.036, sq=(1.12, 1.0)), k=0.03), (-.4, -.4, 1.1), (.4, .4, 1.36), "chest", 0.012, 900)
    H.add("belt", torus((0, 0, 0.60), 0.272, 0.048, sq=(1.08, 0.94)), (-.4, -.4, .5), (.4, .4, .7), "hips", 0.012, 700)
    buckle = plate(smooth_poly([(0, .10), (.10, .05), (.10, -.05), (0, -.10), (-.10, -.05), (-.10, .05)], 1), -0.300, 0.030, 0.014)
    H.add("buckle", mv(buckle, (0, 0, 0.60)), (-.15, -.36, .46), (.15, -.22, .74), "hips", 0.008, 400)
    # ---- skirt plates: front, sides, back
    tas = plate(smooth_poly([(-.105, .13), (.105, .13), (.125, -.06), (0, -.165), (-.125, -.06)], 1), 0, 0.022, 0.014, 0.020)
    for i, a in enumerate([32, -32, 92, -92, 152, -152]):
        f = rot(mv(rot(tas, 0, -16), (0, -0.330, 0.45)), 2, a)
        c = np.array([np.sin(np.deg2rad(a)) * 0.33, -np.cos(np.deg2rad(a)) * 0.33, 0.45])
        lb = "upperleg.l" if c[0] > 0 else "upperleg.r"
        H.add("tasset", f, c - 0.22, c + 0.22, (lambda b: lambda v: {"hips": np.full(len(v), 0.55), b: np.full(len(v), 0.45)})(lb), 0.010, 360)
    # ---- legs and boots
    H.add("thigh", cone((0.171, 0, 0.52), (0.171, 0, 0.22), 0.125, 0.10), (0, -.2, .1), (.36, .2, .68), limb("lowerleg.l", "upperleg.l", 0.24, 0.34, 2), 0.014, 360, True)
    greave = U(lathe([(0.150, 0.34), (0.170, 0.30), (0.140, 0.20), (0.135, 0.10)], (0.171, 0.0, 0), rd=0.012), k=0.02)
    H.add("greave", greave, (-.02, -.22, .05), (.38, .22, .40), "lowerleg.l", 0.011, 700, True)
    H.add("knee", mv(plate(star(0.115, 0.068), -0.168, 0.028, 0.016), (0.171, 0, 0.315)), (0, -.25, .16), (.34, -.08, .46), "lowerleg.l", 0.008, 300, True)
    boot = U(ell((0.171, -0.135, 0.085), (0.150, 0.195, 0.115)), ell((0.171, 0.02, 0.10), (0.140, 0.150, 0.125)), k=0.06)
    boot = I(boot, half((0, 0, -1), -0.004), k=0.03)
    def foot_w(v):
        k = ss(-0.10, -0.20, v[:, 1]) if False else 1 - ss(-0.20, -0.09, v[:, 1])
        return {"foot.l": 1 - k, "toes.l": k}
    H.add("boot", boot, (0, -.36, -.02), (.36, .2, .25), foot_w, 0.012, 760, True)
    cap = I(shell(off(boot, 0.004), 0.018), half((0, 1, 0), -0.185), k=0.015)
    H.add("toecap", cap, (0, -.38, -.02), (.36, -.15, .25), "toes.l", 0.010, 420, True)
    # ---- arms
    H.add("sleeve", U(cone((0.24, 0, 1.107), (0.46, 0.01, 1.107), 0.125, 0.105), cone((0.46, 0.01, 1.107), (0.62, 0, 1.107), 0.105, 0.10), k=0.03), (.1, -.2, .9), (.75, .2, 1.3), limb("upperarm.l", "lowerarm.l", 0.38, 0.52), 0.013, 520, True)
    pa = S(ell((0.40, 0, 1.165), (0.300, 0.305, 0.255)), rbox((0.40, 0, 0.92), (0.6, 0.6, 0.165), 0.03), rbox((0.02, 0, 1.0), (0.13, 0.6, 0.6), 0.05), k=0.05)
    H.add("pauldron", pa, (.08, -.34, 1.02), (.74, .34, 1.45), "upperarm.l", 0.013, 1000, True)
    H.add("pauldron_rim", I(shell(off(pa, 0.010), 0.026), rbox((0.45, 0, 1.115), (0.6, 0.6, 0.036), 0.012), k=0.02), (.08, -.37, 1.03), (.78, .37, 1.20), "upperarm.l", 0.010, 760, True)
    pa2 = S(ell((0.52, 0, 1.10), (0.20, 0.215, 0.20)), rbox((0.50, 0, 0.86), (0.6, 0.6, 0.165), 0.03), sph((0.40, 0, 1.13), 0.16), k=0.04)
    H.add("rerebrace", pa2, (.3, -.26, .98), (.76, .26, 1.34), "upperarm.l", 0.013, 460, True)
    for q in (-0.13, 0.13):
        H.add("rivet", ell((0.44, q, 1.405 - 0.06), (0.040, 0.040, 0.030)), (.38, q - .06, 1.28), (.5, q + .06, 1.42), "upperarm.l", 0.009, 90, True)
    ga = lathe([(0.175, 0.105), (0.185, 0.075), (0.150, -0.02), (0.128, -0.11), (0.120, -0.12)], rd=0.010)
    gaunt = lambda p: ga(np.stack([p[:, 1], p[:, 2] - 1.107, -(p[:, 0] - 0.645)], -1))
    H.add("gauntlet", gaunt, (.48, -.24, .88), (.80, .24, 1.34), "lowerarm.l", 0.011, 800, True)
    grim = lambda p: torus((0, 0, 0.092), 0.178, 0.022)(np.stack([p[:, 1], p[:, 2] - 1.107, -(p[:, 0] - 0.645)], -1))
    H.add("gaunt_rim", grim, (.5, -.24, .88), (.60, .24, 1.34), "lowerarm.l", 0.009, 520, True)
    hand = U(rbox((0.845, 0.0, 1.095), (0.105, 0.120, 0.105), 0.075), cone((0.80, -0.10, 1.06), (0.90, -0.145, 1.035), 0.048, 0.044), k=0.03)
    fing = lambda p: hand(p) + 0.012 * np.exp(-((np.abs(np.abs(p[:, 1] - 0.01) - 0.035)) / 0.010) ** 2) * ss(0.86, 0.92, p[:, 0])
    H.add("hand", fing, (.70, -.22, .94), (.99, .16, 1.24), "hand.l", 0.010, 700, True)
    # ---- helmet
    dome = U(ell((0, 0.0, 1.80), (0.520, 0.515, 0.515)), rbox((0, 0, 1.52), (0.505, 0.500, 0.27), 0.24), k=0.12)
    dome = S(dome, rbox((0, 0, 1.13), (1, 1, 0.13), 0.02), k=0.06)
    cave = U(rbox((0, -0.52, 1.66), (0.335, 0.20, 0.098), 0.075), rbox((0, -0.52, 1.44), (0.052, 0.20, 0.20), 0.045), k=0.035)
    helm = S(dome, cave, k=0.035)
    H.add("helm", helm, (-.56, -.56, 1.22), (.56, .56, 2.36), "head", 0.014, 3400, uvk=1.15)
    H.add("void", off(dome, -0.075), (-.5, -.5, 1.3), (.5, .1, 2.0), "head", 0.022, 420, uvk=0.5)
    brow = I(shell(off(dome, 0.012), 0.036), U(rbox((0, -0.45, 1.795), (0.40, 0.4, 0.034), 0.02), rbox((0, -0.45, 1.52), (0.036, 0.4, 0.30), 0.02), k=0.02), half((0, 1, 0), 0.0), k=0.02)
    brow = S(brow, rbox((0, -0.50, 1.44), (0.030, 0.30, 0.17), 0.028), k=0.012)
    H.add("brow", brow, (-.6, -.62, 1.22), (.6, .05, 1.90), "head", 0.010, 1300)
    comb = I(shell(off(dome, 0.018), 0.046), rbox((0, 0.05, 2.0), (0.052, 0.62, 0.62), 0.03), half((0, 0, -1), -1.86), k=0.025)
    H.add("comb", comb, (-.1, -.62, 1.80), (.1, .62, 2.42), "head", 0.011, 700)
    H.add("collar", I(shell(off(dome, 0.010), 0.034), rbox((0, 0, 1.315), (1, 1, 0.040), 0.015), k=0.02), (-.6, -.6, 1.24), (.6, .6, 1.40), "head", 0.012, 1000)
    H.add("hinge", U(cyl((0.525, -0.02, 1.70), 0.110, 0.040, 0.018, 0), cyl((0.550, -0.02, 1.70), 0.060, 0.045, 0.018, 0), k=0.01), (.44, -.16, 1.56), (.64, .12, 1.84), "head", 0.009, 420, True)
    # ---- plume: four fat feathers in a row
    pl = [((0, -0.04, 2.27), 0.055), ((0, 0.10, 2.46), 0.105), ((0, 0.34, 2.52), 0.135), ((0, 0.56, 2.38), 0.130), ((0, 0.70, 2.10), 0.100), ((0, 0.70, 1.84), 0.030)]
    core = path([q[0] for q in pl], [q[1] for q in pl], 0.05, ((1, 0, 0), 0.72))
    ridg = lambda p: core(p) + 0.016 * np.sin(np.arctan2(p[:, 2] - 2.02, p[:, 1] - 0.18) * 15.0) * ss(0.0, 0.10, np.abs(p[:, 0]) + 0.05)
    def pw(v):
        a = np.arctan2(v[:, 2] - 2.0, v[:, 1] - 0.16)          # from the front over the top and down
        t = np.clip((2.2 - a) / (2.2 + 0.4), 0, 1) * 3.0
        return {f"plume{i + 1}": np.clip(1 - np.abs(t - i), 0, 1) for i in range(4)}
    H.add("plume", ridg, (-.2, -.15, 1.76), (.2, .86, 2.70), pw, 0.012, 1500)
    # ---- cape
    def cape(p):
        z = p[:, 2]; t = np.clip((1.16 - z) / 0.92, 0, 1)
        wid = 0.30 + 0.24 * t
        y0 = 0.285 + 0.20 * t + 0.030 * np.cos(p[:, 0] * 17) * (0.25 + t) + 0.16 * (p[:, 0] ** 2) * (1 - 1.6 * t)
        d = np.maximum(np.abs(p[:, 1] - y0) - 0.017, np.abs(p[:, 0]) - wid)
        hem = 0.235 + 0.035 * np.cos(p[:, 0] * 17 + 0.6)
        return np.maximum(np.maximum(d, hem - z), z - 1.17) * 0.7
    H.add("cape", cape, (-.62, .16, .16), (.62, .66, 1.2), chain_w(["cape3", "cape2", "cape1"], [0.42, 0.72, 0.98]), 0.013, 1700)
    H.add("emblem", mv(plate(star(0.135, 0.050), -0.392, 0.030, 0.014, 0.02), (0, 0, 1.005)), (-.2, -.46, .84), (.2, -.30, 1.18), "chest", 0.008, 360)
    H.add("clasp", U(ell((0.27, 0.27, 1.17), (0.075, 0.06, 0.06))), (.16, .18, 1.08), (.38, .36, 1.26), "chest", 0.010, 160, True)
    # ---- shield
    bul = 0.075
    INN = np.array(OUT) * np.array([0.90, 0.93])
    s0 = plate(INN, 0.0, 0.034, 0.012, bul)
    inn = off(lambda x: poly2(x, OUT), 0)
    def s_rim(p):
        e = poly2(p[:, [0, 2]], OUT)
        band = np.abs(e + 0.050) - 0.050
        y = p[:, 1] + bul * (1 - (p[:, 0] ** 2 + 0.5 * p[:, 2] ** 2) / 0.74 ** 2)
        return np.sqrt(np.maximum(band + .025, 0) ** 2 + np.maximum(np.abs(y) - 0.066 + .025, 0) ** 2) + np.minimum(np.maximum(band + .025, np.abs(y) - 0.041), 0) - .025
    def bend(f): return lambda p: f(np.stack([p[:, 0], p[:, 1] + bul * (1 - (p[:, 0] ** 2 + 0.5 * p[:, 2] ** 2) / 0.74 ** 2), p[:, 2]], -1))
    lo2, hi2 = SH + (-.6, -.75, -.14), SH + (.6, .8, .22)
    H.add("sh_panel", shield_frame(s0), lo2, hi2, "handslot.l", 0.013, 1100, uvk=1.35)
    H.add("sh_rim", shield_frame(s_rim), lo2, hi2, "handslot.l", 0.011, 1900)
    H.add("sh_star", shield_frame(bend(mv(plate(star(0.30, 0.105), -0.050, 0.030, 0.016), (0, 0, 0.06)))), lo2, hi2, "handslot.l", 0.010, 500)
    H.add("sh_ring", shield_frame(bend(torus((0, -0.040, 0.06), 0.250, 0.022, 1))), lo2, hi2, "handslot.l", 0.010, 700)
    for x, z in [(0.40, 0.50), (-0.40, 0.50), (0.0, -0.60), (0.455, 0.10), (-0.455, 0.10)]:
        c = SH + (x, -z, 0.0)
        H.add("sh_rivet", shield_frame(bend(ell((x, -0.070, z), (0.030, 0.020, 0.030)))), c + (-.06, -.06, -.02), c + (.06, .06, .20), "handslot.l", 0.008, 80)
    # ---- sword: short and broad
    g = np.array([-0.883, 0, 1.049])
    sw = lambda f: (lambda p: f(np.stack([p[:, 0] - g[0], p[:, 2] - g[2], -(p[:, 1] - g[1])], -1)))      # local: x width, y thickness, z along the blade
    bl = smooth_poly([(-.095, .16), (-.110, .55), (-.105, .86), (0, 1.08), (.105, .86), (.110, .55), (.095, .16)], 1)
    def blade(p):
        e = poly2(p[:, [0, 2]], bl)
        return np.maximum(e, np.abs(p[:, 1]) - 0.034 * np.clip(-e / 0.055, 0.12, 1) + 0.010 * np.exp(-(p[:, 0] / 0.022) ** 2) * (p[:, 2] < 0.80)) * 0.7
    b0, b1 = g + (-.25, -1.2, -.12), g + (.25, .32, .12)
    H.add("sw_blade", sw(blade), b0, b1, "handslot.r", 0.009, 700, uvk=1.2)
    H.add("sw_guard", sw(U(rbox((0, 0, 0.135), (0.185, 0.055, 0.038), 0.03), sph((0.18, 0, 0.145), 0.050), sph((-0.18, 0, 0.145), 0.050), k=0.03)), b0, b1, "handslot.r", 0.009, 520)
    H.add("sw_grip", sw(cyl((0, 0, -0.01), 0.036, 0.13, 0.01)), b0, b1, "handslot.r", 0.010, 160)
    H.add("sw_pommel", sw(ell((0, 0, -0.17), (0.058, 0.058, 0.050))), b0, b1, "handslot.r", 0.010, 200)
    H.shapes = {}
    return H

GLOSS = {"chest": .75, "helm": .8, "pauldron": .8, "rerebrace": .7, "gauntlet": .75, "greave": .7, "toecap": .8, "tasset": .7, "hand": .35, "sw_blade": 1.0, "sh_panel": .45}
GOLDS = ("chest_rim", "gorget", "buckle", "pauldron_rim", "rivet", "gaunt_rim", "brow", "comb", "collar", "hinge", "clasp", "emblem", "sh_rim", "sh_ring", "sh_rivet", "sw_guard", "sw_pommel", "knee")

def paint(name, p, n, ao):
    """colour, gloss, glow of the points of one part"""
    c = np.empty_like(p); gloss = np.full(len(p), GLOSS.get(name, 0.0)); glow = np.zeros(len(p))
    x, y, z = p.T
    if name in GOLDS:
        c[:] = GOLD; gloss[:] = 0.95
        c += (GOLD_D - GOLD) * ss(0.2, -0.6, n[:, 2])[:, None] * 0.8 if False else (GOLD_D - GOLD) * (1 - ss(-0.6, 0.35, n[:, 2]))[:, None] * 0.75
    elif name in ("under", "sleeve", "thigh"):
        c[:] = NAVY
        q = z if name != "sleeve" else x
        c *= (1 - 0.30 * (np.abs(((q * 22) % 1) - 0.5) < 0.09))[:, None]        # quilting
    elif name in ("helm", "chest", "pauldron", "rerebrace", "gauntlet", "greave", "tasset", "toecap"):
        c[:] = STEEL
        c += (STEEL2 - STEEL) * ss(0.1, 0.95, n[:, 2])[:, None] * 0.8
        if name == "chest":
            k = 1 - ss(0.006, 0.012, np.abs(np.abs(x) - 0.20 - 0.10 * (z - 0.98)))       # two panel lines
            c *= (1 - 0.45 * k * (y < 0))[:, None]
        if name == "helm":
            k = 1 - ss(0.005, 0.011, np.abs(np.abs(x) - 0.30 + 0.12 * (1.9 - z) ** 2 * 0))
            c *= (1 - 0.42 * k * (z > 1.86))[:, None]
            d = np.full(len(p), 9.0)                                           # breathing holes in the cheeks
            for i in range(3):
                for j in range(2):
                    d = np.minimum(d, np.hypot(np.abs(x) - 0.17 - 0.095 * j, z - 1.505 + 0.068 * i + 0.02 * j))
            k = (1 - ss(0.018, 0.024, d)) * (y < 0)
            c = c * (1 - k[:, None]) + NAVY * 0.6 * k[:, None]; gloss *= 1 - k
        if name == "tasset":
            c[:] = BLUE
        if name == "pauldron":                                                   # blue enamel with a steel cross band
            k = ss(0.050, 0.060, np.abs(y))
            c = c * (1 - k[:, None]) + (BLUE + (hexc("6f97ff") - BLUE) * ss(0.2, 1.0, n[:, 2])[:, None] * 0.7) * k[:, None]
            c *= (1 - 0.45 * (1 - ss(0.005, 0.011, np.abs(np.abs(y) - 0.055))))[:, None]
    elif name == "void":
        c[:] = hexc("0d1130")
    elif name == "belt": c[:] = LEATHER
    elif name == "boot": c[:] = hexc("3a4688")
    elif name == "hand": c[:] = LEATHER * 1.05
    elif name == "plume":
        a = np.arctan2(z - 2.0, y - 0.16)
        k = ss(-0.9, 0.9, np.sin(a * 15.0))
        c[:] = PLUME + (PLUME2 - PLUME) * k[:, None] * 0.55
        c += (PLUME2 - c) * (ss(2.38, 2.62, z) * 0.5)[:, None]
    elif name == "cape":
        c[:] = hexc("2b46b8")
        c += (hexc("4f7bf0") - c) * ss(-0.2, 0.9, np.cos(x * 17))[:, None] * 0.35 * (y > 0.2)[:, None]
        k = 1 - ss(0.0, 0.012, np.abs(z - 0.315 - 0.035 * np.cos(x * 17 + 0.6)) - 0.016)
        c += (GOLD - c) * k[:, None]
        c *= (0.72 + 0.28 * ss(0.2, 1.1, z))[:, None]
    elif name == "sh_panel":
        q = sl(p); e = poly2(q[:, [0, 2]], OUT)
        front = n[:, 2] > -0.15
        c[:] = BLUE
        c += (hexc("5f8cff") - BLUE) * ss(-0.6, 0.6, q[:, 2])[:, None] * 0.7
        k = (np.abs(q[:, 0]) < 0.0) | (np.abs(np.abs(q[:, 0]) - 0.0) < 0.085)
        c = np.where((k & front)[:, None], CREAM * 0.98, c)
        k = 1 - ss(0.004, 0.010, np.abs(np.abs(q[:, 0]) - 0.092)); c *= (1 - 0.4 * k * front)[:, None]
        c = np.where(front[:, None], c, LEATHER * (0.8 + 0.3 * (np.abs(((q[:, 0] * 7) % 1) - 0.5) > 0.06))[:, None])
        gloss = np.where(front, 0.45, 0.0)
    elif name == "sh_star": c[:] = CYAN; glow[:] = 0.75
    elif name == "sw_blade":
        c[:] = hexc("dfe8ff"); q = p - np.array([-0.883, 0, 1.049])
        k = 1 - ss(0.020, 0.030, np.abs(q[:, 0])); c *= (1 - 0.35 * k * (q[:, 1] > -0.82))[:, None]
        k = ss(0.062, 0.075, np.abs(q[:, 0])); c += (1 - c) * k[:, None] * 0.7
    elif name == "sw_grip":
        c[:] = LEATHER; c *= (1 - 0.35 * (np.abs(((p[:, 1] * 24 + p[:, 0] * 14) % 1) - 0.5) < 0.12))[:, None]
    return c, gloss, glow

# eyes: two glowing shapes in the dark of the visor, on a patch that follows the face. (centre x, z, width, height, y)
EYES = {"kind": "visor", "x": 0.158, "z": 1.652, "w": 0.165, "h": 0.125, "lift": 0.012, "f": off(U(ell((0, 0.0, 1.80), (0.520, 0.515, 0.515)), rbox((0, 0, 1.52), (0.505, 0.500, 0.27), 0.24), k=0.12), -0.075), "col": CYAN}
