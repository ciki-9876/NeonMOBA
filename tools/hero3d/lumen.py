"""圣光：年轻的司祭。白金短发、头顶光环、白袍金披肩，手里一根太阳权杖。"""
import numpy as np
from sdf import *
from kit import Hero, ss, noise3, hexc
from aegis import limb, chain_w

SKIN, HAIR, HAIR2, HAIR3 = hexc("f8d2b2"), hexc("f6dca0"), hexc("fffbe8"), hexc("d79a56")
ROBE, ROBE2, GOLD, GOLD_D, HONEY, HONEY2 = hexc("f5f0ea"), hexc("c9c0ea"), hexc("ffc64a"), hexc("d98a2b"), hexc("ffb53a"), hexc("ff8b2e")
TEAL, WOOD, LIGHT = hexc("3f77c9"), hexc("8a5636"), hexc("fff3bf")
SKULL = U(ell((0, 0.02, 1.72), (0.445, 0.425, 0.425)), ell((0, -0.06, 1.52), (0.335, 0.325, 0.245)), k=0.16)

def body_w(v):
    k1 = ss(0.58, 0.72, v[:, 2]); k2 = ss(0.90, 1.04, v[:, 2])
    return {"hips": 1 - k1, "spine": k1 * (1 - k2), "chest": k1 * k2}
def robe_w(v):
    """the skirt goes with the legs, the more the lower"""
    out = body_w(v); k = 0.80 * (1 - ss(0.22, 0.60, v[:, 2])); s = ss(-0.16, 0.16, v[:, 0])
    low = 1 - ss(0.10, 0.34, v[:, 2])
    out = {b: w * (1 - k) for b, w in out.items()}
    out["upperleg.l"] = k * s * (1 - 0.4 * low); out["upperleg.r"] = k * (1 - s) * (1 - 0.4 * low)
    out["lowerleg.l"] = k * s * 0.4 * low; out["lowerleg.r"] = k * (1 - s) * 0.4 * low
    return out

def build():
    H = Hero("lumen")
    H.bones = [("cloak1", (0, 0.24, 1.08), (0, 0.32, 0.82), "chest"), ("cloak2", (0, 0.32, 0.82), (0, 0.42, 0.54), "cloak1"), ("cloak3", (0, 0.42, 0.54), (0, 0.50, 0.24), "cloak2")]
    # ---- the robe: narrow waist, soft bell with folds
    rb = lathe([(0.10, 1.25), (0.225, 1.20), (0.270, 1.08), (0.245, 0.92), (0.212, 0.78), (0.240, 0.64), (0.315, 0.42), (0.385, 0.20), (0.400, 0.13), (0.375, 0.115), (0.24, 0.30)], sq=(1.0, 0.86), rd=0.014)
    fold = lambda p: rb(p) + 0.014 * np.cos(np.arctan2(p[:, 0], p[:, 1]) * 11) * (1 - ss(0.20, 0.72, p[:, 2]))
    H.add("robe", fold, (-.46, -.42, .08), (.46, .42, 1.30), robe_w, 0.0115, 3000)
    hem = I(shell(off(fold, 0.004), 0.016), rbox((0, 0, 0.160), (0.6, 0.6, 0.028), 0.01), k=0.014)
    H.add("hem", hem, (-.48, -.44, .10), (.48, .44, .22), robe_w, 0.009, 1300)
    H.add("sash", torus((0, 0, 0.775), 0.207, 0.045, sq=(1.0, 0.86)), (-.3, -.3, .68), (.3, .3, .86), "spine", 0.010, 620)
    H.add("sash_gold", U(torus((0, 0, 0.812), 0.222, 0.016, sq=(1.0, 0.87)), torus((0, 0, 0.738), 0.224, 0.016, sq=(1.0, 0.87))), (-.3, -.3, .68), (.3, .3, .86), "spine", 0.0075, 760)
    H.add("clasp", cyl((0, -0.232, 0.775), 0.056, 0.022, 0.012, axis=1), (-.1, -.29, .68), (.1, -.18, .86), "spine", 0.008, 260)
    # two ends of the stole hang in front, with a sun on each
    for s in (1, -1):
        st = path([(0.105 * s, -0.215, 1.05), (0.090 * s, -0.245, 0.80), (0.110 * s, -0.300, 0.52), (0.120 * s, -0.350, 0.33)], [0.052, 0.050, 0.058, 0.064], 0.03, ((0, 1, 0.1), 0.24))
        H.add("stole", I(st, half((0, 0, -1), -0.315), k=0.012), (min(0, .22 * s), -.44, .28), (max(0, .22 * s), -.14, 1.14), robe_w, 0.0095, 520)
    # ---- capelet over the shoulders, scalloped edge
    cp = lathe([(0.10, 1.275), (0.225, 1.235), (0.335, 1.12), (0.392, 0.985), (0.380, 0.965), (0.24, 1.08)], sq=(1.0, 0.88), rd=0.012)
    edge = lambda p: p[:, 2] - 0.0
    def cap(p):
        a = np.arctan2(p[:, 0], -p[:, 1]); return np.maximum(cp(p), (0.985 + 0.022 * np.cos(a * 10)) - p[:, 2]) 
    H.add("capelet", cap, (-.46, -.42, .92), (.46, .42, 1.32), "chest", 0.0105, 1500)
    rim = I(shell(off(cp, 0.004), 0.016), lambda p: np.abs(p[:, 2] - (1.000 + 0.022 * np.cos(np.arctan2(p[:, 0], -p[:, 1]) * 10))) - 0.018, k=0.012)
    H.add("cap_rim", rim, (-.48, -.44, .92), (.48, .44, 1.10), "chest", 0.0085, 1300)
    H.add("collar", U(torus((0, 0.0, 1.262), 0.190, 0.050, sq=(1.1, 1.0)), k=0), (-.32, -.32, 1.16), (.32, .32, 1.34), "chest", 0.010, 620)
    br = U(cyl((0, -0.300, 1.135), 0.070, 0.022, 0.012, axis=1), *[cone((0.062 * np.cos(a), -0.292, 1.135 + 0.062 * np.sin(a)), (0.112 * np.cos(a), -0.282, 1.135 + 0.112 * np.sin(a)), 0.018, 0.004) for a in np.arange(8) * np.pi / 4], k=0.008)
    H.add("brooch", br, (-.15, -.35, 1.0), (.15, -.22, 1.27), "chest", 0.0065, 560)
    H.add("gem", ell((0, -0.322, 1.135), (0.038, 0.020, 0.038)), (-.06, -.36, 1.08), (.06, -.29, 1.19), "chest", 0.006, 160)
    # ---- a long white cloak behind
    def ck(p):
        t = np.clip((1.10 - p[:, 2]) / 0.86, 0, 1); yy = 0.245 + 0.25 * t ** 1.3 + 0.018 * np.cos(p[:, 0] * 34) * t - 0.55 * np.abs(p[:, 0]) ** 2.2 * (1 - 0.35 * t)
        w = 0.215 + 0.185 * t; d = np.maximum(np.abs(p[:, 1] - yy) - 0.016, np.abs(p[:, 0]) - w); return np.maximum(np.maximum(d, p[:, 2] - 1.10), 0.235 + 0.9 * (np.abs(p[:, 0]) - 0.30) ** 2 * 0 + 0.030 * np.cos(p[:, 0] * 16) - p[:, 2]) * 0.8 - 0.006
    H.add("cloak", ck, (-.46, .02, .18), (.46, .60, 1.14), chain_w(["cloak1", "cloak2", "cloak3"], [0.95, 0.66, 0.38]), 0.0115, 1900)
    # ---- legs: only the boots show
    H.add("shin", cone((0.171, 0.0, 0.42), (0.171, 0.012, 0.12), 0.080, 0.072), (.05, -.12, .06), (.30, .14, .52), limb("lowerleg.l", "upperleg.l", 0.26, 0.34, 2), 0.012, 220, True)
    boot = U(ell((0.171, -0.110, 0.062), (0.094, 0.165, 0.082)), ell((0.171, 0.01, 0.080), (0.094, 0.110, 0.100)), cone((0.171, 0.01, 0.10), (0.171, 0.01, 0.19), 0.090, 0.098), k=0.05)
    boot = I(boot, half((0, 0, -1), -0.003), half((0, 0, 1), 0.215), k=0.02)
    def foot_w(v):
        k = 1 - ss(-0.20, -0.09, v[:, 1]); return {"foot.l": 1 - k, "toes.l": k}
    H.add("boot", boot, (.04, -.32, -.01), (.30, .16, .24), foot_w, 0.010, 520, True)
    # ---- arms: wide sleeves with a golden hem
    H.add("arm", cone((0.24, 0, 1.107), (0.76, 0, 1.107), 0.070, 0.052), (.12, -.12, 1.0), (.82, .12, 1.22), limb("upperarm.l", "lowerarm.l", 0.40, 0.52), 0.011, 340, True)
    sl = U(ell((0.24, 0, 1.115), (0.100, 0.108, 0.105)), cone((0.26, 0, 1.110), (0.46, 0, 1.100), 0.098, 0.100), cone((0.46, 0, 1.100), (0.720, 0.0, 1.065), 0.100, 0.165), k=0.03)
    cutp = half((1, 0, -0.10), 0.700 - 0.107)
    hollow = cone((0.60, 0, 1.080), (0.86, 0, 1.050), 0.070, 0.175)
    sleeve = S(I(sl, cutp, k=0.015), hollow, k=0.012)
    H.add("sleeve", sleeve, (.10, -.22, .86), (.76, .22, 1.28), limb("upperarm.l", "lowerarm.l", 0.38, 0.52), 0.0105, 1100, True)
    H.add("cuff", I(shell(off(I(sl, k=0), 0.003), 0.015), lambda p: np.abs((p[:, 0] - 0.1 * p[:, 2]) / 1.005 - 0.570) - 0.020, k=0.012), (.50, -.24, .84), (.78, .24, 1.30), "lowerarm.l", 0.0085, 700, True)
    hand = U(rbox((0.815, 0.0, 1.098), (0.074, 0.076, 0.066), 0.050), cone((0.785, -0.07, 1.075), (0.86, -0.100, 1.055), 0.031, 0.028), k=0.025)
    fing = lambda p: hand(p) + 0.008 * np.exp(-((np.abs(np.abs(p[:, 1] - 0.005) - 0.025)) / 0.008) ** 2) * ss(0.82, 0.86, p[:, 0])
    H.add("hand", fing, (.70, -.16, 1.0), (.92, .12, 1.20), "hand.l", 0.008, 520, True)
    # ---- head
    H.add("face", SKULL, (-.5, -.5, 1.22), (.5, .5, 2.2), "head", 0.014, 1500, uvk=1.3)
    H.add("ear", ell((0.440, 0.03, 1.66), (0.050, 0.070, 0.092)), (.36, -.08, 1.5), (.54, .14, 1.8), "head", 0.010, 200, True)
    H.add("nose", ell((0, -0.402, 1.585), (0.024, 0.022, 0.018)), (-.05, -.45, 1.54), (.05, -.36, 1.63), "head", 0.007, 90)
    scalp = I(off(SKULL, 0.055), U(half((0, 0.55, -1), -1.80), half((0, -1, 0), -0.12), k=0.06), half((0, 0, -1), -1.42), k=0.03)
    lock = lambda pts, r, sq=0.66, ax=(0, 1, 0): path(pts, r, 0.02, (ax, sq))
    L = []
    for pts, r in (([(-0.08, -0.24, 2.14), (-0.175, -0.435, 1.985), (-0.270, -0.445, 1.745)], [.125, .092, .010]), ([(0.00, -0.24, 2.15), (-0.030, -0.465, 1.995), (-0.085, -0.505, 1.795)], [.120, .080, .010]),      # parted, the points fall free
            ([(0.10, -0.24, 2.15), (0.100, -0.455, 2.005), (0.075, -0.500, 1.825)], [.120, .080, .010]), ([(0.16, -0.22, 2.13), (0.235, -0.415, 1.980), (0.285, -0.440, 1.740)], [.125, .092, .010])):
        L.append(lock(pts, r))
    for s in (1, -1):
        L += [lock([(0.20 * s, -0.16, 2.09), (0.385 * s, -0.275, 1.89), (0.425 * s, -0.285, 1.64), (0.350 * s, -0.345, 1.40)], [0.13, 0.100, 0.072, 0.008], 0.7, (0.7 * s, 1, 0)),
            lock([(0.30 * s, 0.05, 2.02), (0.475 * s, 0.00, 1.80), (0.510 * s, 0.01, 1.54), (0.480 * s, -0.10, 1.29)], [0.15, 0.120, 0.095, 0.008], 0.62, (1, 0, 0)),
            lock([(0.26 * s, 0.28, 1.95), (0.400 * s, 0.33, 1.68), (0.430 * s, 0.36, 1.46), (0.360 * s, 0.42, 1.24)], [0.16, 0.130, 0.100, 0.010], 0.7, (0.6 * s, 1, 0)),
            lock([(0.10 * s, 0.34, 1.95), (0.170 * s, 0.46, 1.66), (0.185 * s, 0.48, 1.42), (0.110 * s, 0.50, 1.20)], [0.17, 0.125, 0.095, 0.010], 0.7)]
    L += [lock([(0.02, 0.05, 2.12), (0.05, -0.03, 2.26), (0.17, -0.12, 2.30), (0.27, -0.16, 2.23)], [0.10, 0.050, 0.030, 0.006], 0.8)]
    hair = U(scalp, *L, k=0.05)
    grain = lambda p: hair(p) + 0.0035 * np.sin(np.arctan2(p[:, 0], -(p[:, 1] - 0.05)) * 30 + p[:, 2] * 4)
    H.add("hair", grain, (-.68, -.60, 1.20), (.68, .66, 2.36), "head", 0.0135, 4200, uvk=1.1)
    circ = rot(torus((0, -0.005, 1.985), 0.487, 0.021, sq=(1.0, 0.985)), 0, 9, (0, 0, 1.985))
    H.add("circlet", I(circ, half((0, 1, 0), 0.22)), (-.60, -.60, 1.84), (.60, .24, 2.12), "head", 0.0085, 700)
    H.add("circ_gem", ell((0, -0.498, 1.912), (0.038, 0.030, 0.052)), (-.06, -.56, 1.83), (.06, -.44, 1.99), "head", 0.006, 160)
    H.add("halo", rot(torus((0, 0.10, 2.52), 0.330, 0.030), 0, -14, (0, 0.10, 2.52)), (-.42, -.30, 2.36), (.42, .50, 2.68), "head", 0.0095, 900)
    # ---- the sun staff: runs along y through the right hand
    g = np.array([-0.883, 0, 1.049])
    loc = lambda p: np.stack([p[:, 0] - g[0], p[:, 2] - g[2], -(p[:, 1] - g[1])], -1)
    b0, b1 = g + (-.42, -1.66, -.16), g + (.42, .86, .16)
    H.add("st_pole", lambda p: (cone((0, 0, -0.78), (0, 0, 0.92), 0.030, 0.034)(loc(p))) + 0.003 * np.sin(p[:, 1] * 26), b0, b1, "handslot.r", 0.0095, 420)
    H.add("st_gold", lambda p: U(cone((0, 0, -0.80), (0, 0, -0.72), 0.024, 0.048), cyl((0, 0, 0.16), 0.050, 0.022, 0.012), cyl((0, 0, -0.17), 0.050, 0.022, 0.012), cyl((0, 0, 0.80), 0.058, 0.026, 0.014), cone((0, 0, 0.84), (0, 0, 0.98), 0.052, 0.030), k=0.012)(loc(p)), b0, b1, "handslot.r", 0.0085, 760)
    C = (0, 0, 1.22)
    ring = torus(C, 0.225, 0.040, axis=1)
    rays = [cone((0.255 * np.cos(a), 0, C[2] + 0.255 * np.sin(a)), ((0.40 if i % 2 == 0 else 0.335) * np.cos(a), 0, C[2] + (0.40 if i % 2 == 0 else 0.335) * np.sin(a)), 0.042, 0.006) for i, a in enumerate(np.arange(8) * np.pi / 4 + np.pi / 2) if i != 4]
    H.add("st_sun", lambda p: U(ring, *rays, k=0.03)(loc(p)), b0, b1, "handslot.r", 0.0095, 1500)
    H.add("st_core", lambda p: U(ell(C, (0.118, 0.070, 0.118)), k=0.0)(loc(p)), b0, b1, "handslot.r", 0.0095, 420)
    H.add("st_star", lambda p: (torus(C, 0.165, 0.012, axis=1))(loc(p)), b0, b1, "handslot.r", 0.0068, 360)
    return H

GLOSS = {"st_core": .8, "gem": 1.0, "circ_gem": 1.0, "hair": .30, "boot": .25, "st_pole": .2}
GOLDS = ("hem", "sash_gold", "cap_rim", "cuff", "circlet", "st_gold", "st_sun", "brooch", "clasp", "st_star")
LEG = ("boot", "shin")

def band(v, c, w, s=0.006): return 1 - ss(w, w + s, np.abs(v - c))

def sun(u, v, r):
    """a small sun drawn in the plane"""
    d = np.hypot(u, v); a = np.arctan2(v, u); k = 1 - ss(r * 0.50, r * 0.50 + 0.004, d)
    ray = (np.abs(np.mod(a * 8 / (2 * np.pi) + 0.5, 1) - 0.5) < 0.24 * (1.25 - d / r)) * (d > r * 0.66) * (d < r * 1.15)
    return np.maximum(k, ray)

def paint(name, p, n, ao):
    c = np.empty_like(p); gloss = np.full(len(p), GLOSS.get(name, 0.0)); glow = np.zeros(len(p))
    x, y, z = p.T
    if name in GOLDS: c[:] = GOLD; gloss[:] = 0.95; c += (GOLD_D - GOLD) * (1 - ss(-0.6, 0.35, n[:, 2]))[:, None] * 0.75
    elif name in ("face", "ear", "nose"):
        c[:] = SKIN
        k = np.exp(-(((np.abs(x) - 0.265) / 0.090) ** 2 + ((z - 1.565) / 0.045) ** 2)) * (y < 0); c += (hexc("ff8f7e") - c) * (k * 0.60)[:, None]
        k = ss(1.82, 1.97, z) * (y < 0); c += (hexc("cf9486") - c) * (k * 0.5)[:, None]
        for s in (-1, 1):                                                                            # gentle brows
            t = np.clip((s * x - 0.095) / 0.18, 0, 1); zz = 1.822 + 0.020 * t - 0.055 * t ** 2; w = 0.011 * (1 - 0.5 * t)
            k = (1 - ss(w, w + 0.006, np.abs(z - zz))) * (s * x > 0.095) * (s * x < 0.275) * (y < 0); c += (HAIR3 * 0.8 - c) * k[:, None]
        zz = 1.505 + 0.022 * (x / 0.065) ** 2; w = 0.0085 * (1 - 0.5 * np.clip(np.abs(x) / 0.065, 0, 1))        # a small smile
        k = (1 - ss(w, w + 0.005, np.abs(z - zz))) * (np.abs(x) < 0.066) * (y < 0) * (name == "face"); c += (hexc("a4483e") - c) * k[:, None]
    elif name == "hair":
        c[:] = HAIR; hi = 1.985 + 0.030 * np.sin(np.arctan2(x, -y) * 11)
        k = np.exp(-((z - hi) / 0.060) ** 2) * ss(0.1, 0.6, np.hypot(x, y) / 0.6); c += (HAIR2 - c) * (k * 0.95)[:, None]
        c += (HAIR3 - c) * ((1 - ss(1.30, 1.66, z)) * 0.45)[:, None]
        c += (HAIR3 - c) * (ss(0.60, 0.98, np.sin(np.arctan2(x, -(y - 0.05)) * 30 + z * 4)) * 0.22)[:, None]
    elif name in ("robe", "sleeve", "arm"):
        c[:] = ROBE; q = z if name == "robe" else np.abs(x)
        if name == "robe":
            c += (ROBE2 - c) * ((1 - ss(0.12, 0.62, z)) * 0.55)[:, None]
            f = np.cos(np.arctan2(x, y) * 11) * (1 - ss(0.20, 0.72, z)); c += (ROBE2 * 0.92 - c) * (ss(0.1, 0.9, f) * 0.35)[:, None]
            k = band(z, 0.235, 0.007); c += (HONEY - c) * k[:, None]
        elif name == "sleeve":
            c += (ROBE2 - c) * (ss(0.50, 0.70, q) * 0.45)[:, None]; k = band(q, 0.588, 0.006); c += (HONEY - c) * k[:, None]
            inside = (np.hypot(y, z - 1.075) < 0.128) * (q > 0.60) * (n[:, 0] * np.sign(x) > -0.2) * ((y * n[:, 1] + (z - 1.075) * n[:, 2]) < 0); c = np.where(inside[:, None], HONEY2 * 0.92, c)
        else: c[:] = SKIN
    elif name == "sash": c[:] = HONEY2 * 0.95
    elif name == "stole":
        c[:] = HONEY; c += (HONEY2 - c) * (1 - ss(0.32, 0.85, z))[:, None] * 0.7
        xx = np.abs(x) - np.interp(z, [0.33, 0.52, 0.80, 1.05], [0.120, 0.110, 0.090, 0.105]); hw = np.interp(z, [0.33, 0.52, 0.80, 1.05], [0.064, 0.058, 0.050, 0.052])
        k = band(np.abs(xx) / hw, 0.80, 0.08, 0.06) * (n[:, 1] < 0.2); c += (ROBE - c) * k[:, None]
        k = sun(xx, z - 0.435, 0.036) * (y < 0); c += (ROBE - c) * k[:, None]
        k = band(z, 0.350, 0.010); c += (ROBE - c) * k[:, None]
    elif name == "capelet":
        c[:] = HONEY; c += (HONEY2 - c) * (1 - ss(0.97, 1.20, z))[:, None] * 0.75
        a = np.arctan2(x, -y); k = band(z, 1.060 + 0.018 * np.cos(a * 10), 0.006); c += (hexc("fff0c4") - c) * k[:, None]
    elif name == "collar": c[:] = ROBE; c += (ROBE2 - c) * (1 - ss(-0.4, 0.6, n[:, 2]))[:, None] * 0.6
    elif name == "cloak":
        c[:] = ROBE; c += (ROBE2 - c) * ((1 - ss(0.25, 0.95, z)) * 0.55)[:, None]
        back = n[:, 1] > 0
        t = np.clip((1.10 - z) / 0.86, 0, 1); w = 0.215 + 0.185 * t
        k = band(np.abs(x), w - 0.040, 0.012) * back; c += (HONEY - c) * k[:, None]
        k = band(z - 0.030 * np.cos(x * 16), 0.300, 0.014) * back; c += (HONEY - c) * k[:, None]
        k = sun(x, z - 0.66, 0.110) * back; c += (HONEY - c) * k[:, None]
        c = np.where(back[:, None], c, HONEY2 * 0.80)
    elif name == "boot": c[:] = hexc("a7643c"); c += (GOLD - c) * band(z, 0.196, 0.016)[:, None]; c += (hexc("f1e4cf") - c) * band(z, 0.010, 0.010)[:, None]
    elif name == "shin": c[:] = ROBE2 * 0.8
    elif name == "hand": c[:] = SKIN
    elif name in ("gem", "circ_gem"): c[:] = hexc("5fd3ff"); c += (hexc("e9fbff") - c) * ss(0.2, 0.9, n[:, 2])[:, None]; glow[:] = 0.55
    elif name == "halo": c[:] = LIGHT; glow[:] = 1.0
    elif name == "st_core": c[:] = hexc("fff6d0"); glow[:] = 0.9
    elif name == "st_pole":
        c[:] = WOOD; c *= (0.88 + 0.16 * noise3(p, np.array([30., 4., 30.]), 4))[:, None]
        k = (np.abs(y - 0.0) < 0.15) * (np.abs(((y * 14 + (x + 0.883) * 9) % 1) - 0.5) < 0.40); c = np.where(k[:, None], HONEY2 * 0.75, c)
    return c, gloss, glow

EYES = {"kind": "face", "x": 0.168, "z": 1.672, "w": 0.150, "h": 0.150, "lift": 0.006, "f": SKULL}
