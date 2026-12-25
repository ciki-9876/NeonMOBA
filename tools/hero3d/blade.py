"""绯刃：蒙面的刀客。高马尾、长围巾、一把发红的长刀。"""
import numpy as np
from sdf import *
from kit import Hero, ss, noise3, hexc
from aegis import limb, chain_w

SKIN, HAIR, HAIR2, SUIT, SUIT2 = hexc("f6cba8"), hexc("35265e"), hexc("7f57b8"), hexc("41346e"), hexc("5d4c96")
RED, RED2, GOLD, WRAP, STEEL, EDGE = hexc("dc2a4b"), hexc("ff6f6a"), hexc("ffc857"), hexc("efe6dc"), hexc("c3cdf0"), hexc("ff3b5c")

def body_w(v):
    k1 = ss(0.58, 0.72, v[:, 2]); k2 = ss(0.90, 1.04, v[:, 2])
    return {"hips": 1 - k1, "spine": k1 * (1 - k2), "chest": k1 * k2}

def build():
    H = Hero("blade")
    H.bones = []
    for s, x, k in (("a", -0.10, 1.0), ("b", 0.10, 0.86)):
        z = [1.20, 1.10, 0.95, 0.78, 0.60]; y = [0.26, 0.50, 0.70, 0.86, 1.00]
        for i in range(4):
            H.bones.append((f"scarf{s}{i + 1}", (x * (1 + i * 0.35), 0.26 + (y[i] - 0.26) * k, 1.2 - (1.2 - z[i]) * k), (x * (1.35 + i * 0.35), 0.26 + (y[i + 1] - 0.26) * k, 1.2 - (1.2 - z[i + 1]) * k), "chest" if i == 0 else f"scarf{s}{i}"))
    py = [(0, 0.44, 2.10), (0, 0.72, 2.12), (0, 0.92, 1.88), (0, 1.00, 1.56)]
    for i in range(3): H.bones.append((f"pony{i + 1}", py[i], py[i + 1], "head" if i == 0 else f"pony{i}"))
    # ---- trunk
    trunk = U(ell((0, 0, 1.00), (0.255, 0.185, 0.215)), cone((0, 0, 0.92), (0, 0, 0.66), 0.180, 0.165), ell((0, 0, 0.58), (0.215, 0.185, 0.150)), k=0.09)
    H.add("suit", trunk, (-.32, -.26, .4), (.32, .26, 1.25), body_w, 0.013, 1200)
    # a short jacket, open in front, flaring over the hips
    jk = lathe([(0.10, 1.245), (0.235, 1.20), (0.285, 1.08), (0.268, 0.90), (0.235, 0.74), (0.262, 0.60), (0.345, 0.44), (0.375, 0.40), (0.34, 0.385), (0.24, 0.50)], sq=(1.0, 0.80), rd=0.014)
    slit = lambda p: 0.045 + 0.10 * ss(0.95, 1.2, p[:, 2]) + 0.17 * ss(0.62, 0.40, p[:, 2]) - np.abs(p[:, 0]) if False else np.abs(p[:, 0]) - (0.040 + 0.085 * ss(0.92, 1.18, p[:, 2]) + 0.15 * (1 - ss(0.40, 0.62, p[:, 2])))
    jacket = S(jk, lambda p: np.maximum(slit(p), p[:, 1]), k=0.02)
    side = lambda p: np.maximum(np.abs(p[:, 1] - 0.02) - 0.035 * (1 - ss(0.40, 0.56, p[:, 2])) - 0.0005, p[:, 2] - 0.56)
    jacket = S(jacket, side, k=0.015)
    H.add("jacket", jacket, (-.42, -.34, .34), (.42, .34, 1.30), body_w, 0.011, 2600)
    H.add("sash", torus((0, 0, 0.700), 0.226, 0.060, sq=(1.0, 0.82)), (-.32, -.3, .6), (.32, .3, .8), {}.get("x", "spine"), 0.011, 640)
    H.add("sash_gold", torus((0, 0, 0.700), 0.268, 0.020, sq=(1.0, 0.84)), (-.32, -.3, .66), (.32, .3, .74), "spine", 0.008, 560)
    H.add("knot", U(ell((-0.12, -0.245, 0.70), (0.060, 0.045, 0.055)), path([(-0.12, -0.25, 0.68), (-0.17, -0.285, 0.56), (-0.15, -0.30, 0.44)], [0.030, 0.042, 0.030], 0.02, ((0, 1, 0), 0.45)), path([(-0.12, -0.25, 0.68), (-0.08, -0.285, 0.58), (-0.09, -0.30, 0.49)], [0.028, 0.038, 0.026], 0.02, ((0, 1, 0), 0.45)), k=0.02), (-.26, -.36, .38), (0, -.18, .80), "hips", 0.008, 420)
    # ---- legs: loose trousers, wrapped shins, split-toe boots
    H.add("trouser", U(cone((0.150, 0, 0.55), (0.171, 0.0, 0.34), 0.125, 0.135), cone((0.171, 0, 0.34), (0.171, 0.01, 0.22), 0.135, 0.085), k=0.05), (-.02, -.2, .1), (.36, .2, .72), limb("lowerleg.l", "upperleg.l", 0.24, 0.36, 2), 0.012, 620, True)
    sh = lathe([(0.088, 0.29), (0.094, 0.27), (0.076, 0.12), (0.080, 0.08)], (0.171, 0.012, 0), rd=0.012)
    wrap = lambda p: sh(p) - 0.006 * (np.sin((p[:, 2] + 0.05 * p[:, 0]) * 120) > -0.3)
    H.add("wrap", wrap, (.04, -.12, .05), (.30, .14, .33), "lowerleg.l", 0.008, 620, True)
    boot = U(ell((0.171, -0.120, 0.062), (0.092, 0.165, 0.080)), ell((0.171, 0.01, 0.075), (0.092, 0.110, 0.095)), k=0.05)
    boot = I(boot, half((0, 0, -1), -0.003), k=0.02)
    boot = S(boot, rbox((0.150, -0.270, 0.07), (0.007, 0.09, 0.10), 0.005), k=0.018)
    def foot_w(v):
        k = 1 - ss(-0.20, -0.09, v[:, 1]); return {"foot.l": 1 - k, "toes.l": k}
    H.add("boot", boot, (.04, -.32, -.01), (.30, .16, .20), foot_w, 0.009, 620, True)
    # ---- arms: dark sleeves, gold-edged forearm guards, bare fingers
    H.add("sleeve", U(ell((0.255, 0, 1.115), (0.105, 0.108, 0.108)), cone((0.26, 0, 1.107), (0.46, 0.01, 1.107), 0.092, 0.078), cone((0.46, 0.01, 1.107), (0.66, 0, 1.107), 0.078, 0.066), k=0.03), (.12, -.2, .95), (.74, .2, 1.26), limb("upperarm.l", "lowerarm.l", 0.38, 0.52), 0.011, 760, True)
    cap = S(ell((0.285, 0, 1.135), (0.165, 0.165, 0.150)), rbox((0.3, 0, 0.98), (0.4, 0.4, 0.105), 0.02), k=0.03)
    H.add("cap", cap, (.10, -.2, 1.04), (.48, .2, 1.32), "upperarm.l", 0.010, 560, True)
    H.add("cap_rim", I(shell(off(cap, 0.004), 0.016), rbox((0.3, 0, 1.100), (0.4, 0.4, 0.022), 0.008), k=0.012), (.10, -.2, 1.04), (.48, .2, 1.16), "upperarm.l", 0.008, 480, True)
    gl = lathe([(0.100, 0.085), (0.105, 0.065), (0.086, -0.06), (0.082, -0.075)], rd=0.010)
    fr = lambda f: (lambda p: f(np.stack([p[:, 1], p[:, 2] - 1.107, -(p[:, 0] - 0.625)], -1)))
    H.add("guard", fr(gl), (.48, -.14, .97), (.74, .14, 1.25), "lowerarm.l", 0.009, 520, True)
    H.add("guard_rim", U(fr(torus((0, 0, 0.078), 0.102, 0.015)), fr(torus((0, 0, -0.070), 0.086, 0.013))), (.48, -.14, .97), (.74, .14, 1.25), "lowerarm.l", 0.007, 620, True)
    hand = U(rbox((0.815, 0.0, 1.098), (0.078, 0.082, 0.072), 0.052), cone((0.785, -0.07, 1.075), (0.86, -0.105, 1.055), 0.034, 0.031), k=0.025)
    fing = lambda p: hand(p) + 0.009 * np.exp(-((np.abs(np.abs(p[:, 1] - 0.005) - 0.026)) / 0.008) ** 2) * ss(0.82, 0.86, p[:, 0])
    H.add("hand", fing, (.70, -.16, 1.0), (.92, .12, 1.20), "hand.l", 0.008, 520, True)
    # ---- head
    skull = U(ell((0, 0.02, 1.72), (0.445, 0.425, 0.425)), ell((0, -0.06, 1.52), (0.335, 0.325, 0.245)), k=0.16)
    H.add("face", skull, (-.5, -.5, 1.22), (.5, .5, 2.2), "head", 0.014, 1500, uvk=1.3)
    for_ear = ell((0.440, 0.03, 1.66), (0.050, 0.075, 0.100))
    H.add("ear", for_ear, (.36, -.08, 1.5), (.54, .14, 1.8), "head", 0.010, 200, True)
    m0 = off(skull, 0.022)
    mask_top = lambda p: p[:, 2] - (1.555 + 0.055 * np.exp(-(p[:, 0] / 0.09) ** 2) + 0.05 * ss(0.1, 0.42, np.abs(p[:, 0])))
    mask = I(shell(m0, 0.020), mask_top, k=0.012)
    mask = lambda p, f=mask: f(p) - 0.010 * np.exp(-(p[:, 0] / 0.05) ** 2) * (p[:, 1] < 0) * ss(1.40, 1.55, p[:, 2])
    H.add("mask", mask, (-.52, -.54, 1.2), (.52, .5, 1.72), "head", 0.011, 1500)
    # ---- hair: a cap, fat locks, a high pony tail
    scalp = I(off(skull, 0.050), U(half((0, 0.55, -1), -1.80), half((0, -1, 0), -0.13), k=0.06), half((0, 0, -1), -1.40), k=0.03)
    lock = lambda pts, r, sq=0.62, ax=(0, 1, 0): path(pts, r, 0.02, (ax, sq))
    fringe = [lock([(0.02, -0.26, 2.12), (-0.13, -0.435, 1.96), (-0.205, -0.470, 1.775)], [0.13, 0.105, 0.012]),
        lock([(0.06, -0.26, 2.13), (0.045, -0.455, 1.985), (0.020, -0.500, 1.800)], [0.12, 0.085, 0.010]),
        lock([(0.10, -0.26, 2.12), (0.200, -0.420, 1.965), (0.215, -0.465, 1.765)], [0.13, 0.095, 0.010]),
        lock([(0.18, -0.20, 2.10), (0.350, -0.310, 1.900), (0.385, -0.315, 1.640)], [0.13, 0.100, 0.012], 0.7, (0.6, 1, 0)),
        lock([(-0.10, -0.24, 2.12), (-0.325, -0.330, 1.905), (-0.390, -0.300, 1.600)], [0.14, 0.105, 0.012], 0.7, (-0.6, 1, 0)),
        lock([(0.30, 0.0, 2.02), (0.465, -0.08, 1.80), (0.480, -0.14, 1.50)], [0.15, 0.125, 0.012], 0.6, (1, 0, 0)),
        lock([(-0.30, 0.0, 2.02), (-0.465, -0.07, 1.78), (-0.485, -0.14, 1.46)], [0.15, 0.125, 0.012], 0.6, (1, 0, 0))]
    spikes = [lock([(0.16, 0.10, 2.10), (0.31, 0.12, 2.25), (0.40, 0.20, 2.36)], [0.14, 0.080, 0.010], 0.7), lock([(-0.12, 0.06, 2.10), (-0.27, 0.06, 2.28), (-0.38, 0.12, 2.38)], [0.14, 0.085, 0.010], 0.7),
        lock([(0.0, -0.04, 2.13), (0.03, -0.10, 2.29), (0.10, -0.16, 2.40)], [0.13, 0.075, 0.010], 0.7),
        lock([(0.26, 0.30, 1.80), (0.36, 0.44, 1.62), (0.35, 0.52, 1.44)], [0.15, 0.090, 0.012], 0.7), lock([(-0.26, 0.30, 1.80), (-0.36, 0.44, 1.60), (-0.36, 0.52, 1.40)], [0.15, 0.090, 0.012], 0.7),
        lock([(0.0, 0.36, 1.78), (0.03, 0.50, 1.58), (0.0, 0.57, 1.36)], [0.17, 0.100, 0.012], 0.7)]
    hair = U(scalp, *fringe, *spikes, k=0.045)
    grain = lambda p: hair(p) + 0.0035 * np.sin(np.arctan2(p[:, 0], -(p[:, 1] - 0.05)) * 34 + p[:, 2] * 5)
    H.add("hair", grain, (-.62, -.60, 1.30), (.62, .66, 2.48), "head", 0.0135, 4600, uvk=1.1)
    H.add("tie", U(torus((0, 0.485, 2.075), 0.085, 0.040, 1), k=0), (-.2, .38, 1.92), (.2, .6, 2.24), "head", 0.009, 420)
    pony = U(lock([(0, 0.44, 2.09), (0, 0.66, 2.17), (0.0, 0.88, 2.02), (0.02, 1.00, 1.72), (0.0, 1.02, 1.38)], [0.075, 0.130, 0.150, 0.115, 0.010], 0.75, (1, 0, 0)),
        lock([(0, 0.60, 2.14), (0.09, 0.84, 1.98), (0.12, 0.92, 1.70), (0.13, 0.90, 1.48)], [0.10, 0.110, 0.080, 0.010], 0.7, (1, 0, 0)),
        lock([(0, 0.60, 2.14), (-0.08, 0.86, 2.00), (-0.12, 0.95, 1.76), (-0.12, 0.98, 1.54)], [0.10, 0.110, 0.078, 0.010], 0.7, (1, 0, 0)), k=0.03)
    def pw(v):
        t = np.clip((v[:, 1] - 0.48) / 0.40, 0, 1) * 1.0 + np.clip((2.02 - v[:, 2]) / 0.42, 0, 1) * (v[:, 1] > 0.7)
        t = np.clip(t, 0, 2); return {f"pony{i + 1}": np.clip(1 - np.abs(t - i), 0, 1) for i in range(3)}
    H.add("pony", pony, (-.3, .34, 1.32), (.3, 1.2, 2.36), pw, 0.012, 1300)
    # ---- scarf: a fat ring and two long tails
    ring = U(torus((0, 0.0, 1.235), 0.225, 0.092, sq=(1.12, 1.06)), torus((0, -0.03, 1.165), 0.235, 0.070, sq=(1.10, 1.04)), k=0.02)
    wr = lambda p: ring(p) + 0.007 * np.sin(np.arctan2(p[:, 0], p[:, 1]) * 9 + p[:, 2] * 30)
    H.add("scarf", wr, (-.42, -.42, 1.04), (.42, .42, 1.36), "chest", 0.011, 1500)
    for s, x, k in (("a", -0.10, 1.0), ("b", 0.10, 0.86)):
        b = [q for q in H.bones if q[0].startswith("scarf" + s)]
        pts = [np.array(b[0][1])] + [np.array(q[2]) for q in b]
        rr = [0.075, 0.115, 0.130, 0.140, 0.125]
        n = np.array([0, 0.55, 0.85])
        tail = path([tuple(q) for q in pts], rr, 0.05, (tuple(n), 0.20))
        end = pts[-1]; d = (pts[-1] - pts[-2]) / np.linalg.norm(pts[-1] - pts[-2])
        cut = lambda p, e=end, d=d: 0.02 - (p - e) @ d - 0.10 * np.abs(p[:, 0] - e[0]) / 0.12 if False else (p - e) @ d - 0.06 + 0.55 * (0.10 - np.abs(p[:, 0] - e[0]))
        f = I(tail, cut, k=0.01)
        f2 = lambda p, f=f: f(p) + 0.006 * np.cos(p[:, 0] * 60)
        def tw(v, pts=pts, s=s):
            t = np.clip((v[:, 1] - pts[0][1]) / (pts[-1][1] - pts[0][1]), 0, 1)
            cum = np.array([(q[1] - pts[0][1]) / (pts[-1][1] - pts[0][1]) for q in pts])
            u = np.interp(t, (cum[:-1] + cum[1:]) / 2, np.arange(4))
            return {f"scarf{s}{i + 1}": np.clip(1 - np.abs(u - i), 0, 1) for i in range(4)}
        H.add("tail", f2, (x - .42, .12, .36), (x + .42, 1.22, 1.36), tw, 0.011, 1100)
    # ---- the long blade, slightly curved, and its scabbard at the left hip
    g = np.array([-0.883, 0, 1.049])
    def loc(p):
        z = -(p[:, 1] - g[1]); return np.stack([p[:, 0] - g[0] - 0.10 * np.clip((z - 0.2) / 1.5, 0, 1.2) ** 2 * -1, p[:, 2] - g[2], z], -1)
    bl = [(-.050, .17), (-.052, 1.36), (.052, 1.66), (.050, 1.30), (.050, .17)]
    def blade(p):
        q = loc(p); e = poly2(q[:, [0, 2]], bl)
        return np.maximum(e, np.abs(q[:, 1]) - 0.026 * np.clip(-e / 0.035, 0.15, 1)) * 0.7
    b0, b1 = g + (-.25, -1.80, -.12), g + (.30, .40, .12)
    H.add("kt_blade", blade, b0, b1, "handslot.r", 0.0085, 620, uvk=1.3)
    H.add("kt_guard", lambda p: U(cyl((0, 0, 0.150), 0.105, 0.022, 0.012), cyl((0, 0, 0.185), 0.060, 0.030, 0.010), k=0.01)(loc(p)), b0, b1, "handslot.r", 0.008, 420)
    H.add("kt_grip", lambda p: rbox((0, 0, -0.06), (0.036, 0.030, 0.21), 0.024)(loc(p)), b0, b1, "handslot.r", 0.009, 240)
    H.add("kt_cap", lambda p: rbox((0, 0, -0.275), (0.042, 0.036, 0.026), 0.018)(loc(p)), b0, b1, "handslot.r", 0.008, 140)
    A0, A1 = np.array([0.275, -0.12, 0.735]), np.array([0.335, 0.92, 0.395])
    H.add("sheath", path([tuple(A0), tuple((A0 + A1) / 2 + (0, 0, -0.045)), tuple(A1)], [0.050, 0.047, 0.042], 0.01, ((1, 0, 0), 0.7)), (.18, -.22, .30), (.44, 1.02, .84), "hips", 0.010, 420)
    for t in (0.02, 0.26, 0.985):
        q = A0 + (A1 - A0) * t + np.array([0, 0, -0.045 * 4 * t * (1 - t)]); d = (A1 - A0) / np.linalg.norm(A1 - A0)
        H.add("sheath_gold", U(cone(q - d * 0.022, q + d * 0.022, 0.056, 0.056)), q - 0.1, q + 0.1, "hips", 0.009, 180)
    return H

GLOSS = {"guard": .75, "cap": .5, "kt_blade": 1.0, "sheath": .6, "hair": .30, "pony": .30, "boot": .25}
GOLDS = ("sash_gold", "cap_rim", "guard_rim", "kt_guard", "kt_cap", "sheath_gold", "tie")
LEG = ("boot", "wrap", "trouser")

def band(v, c, w, s=0.006): return 1 - ss(w, w + s, np.abs(v - c))

def paint(name, p, n, ao):
    c = np.empty_like(p); gloss = np.full(len(p), GLOSS.get(name, 0.0)); glow = np.zeros(len(p))
    x, y, z = p.T
    if name in GOLDS: c[:] = GOLD; gloss[:] = 0.95; c += (hexc("d98a2b") - GOLD) * (1 - ss(-0.6, 0.35, n[:, 2]))[:, None] * 0.75
    elif name in ("face", "ear"):
        c[:] = SKIN
        k = np.exp(-(((np.abs(x) - 0.27) / 0.085) ** 2 + ((z - 1.585) / 0.045) ** 2)) * (y < 0)      # blush
        c += (hexc("ff8f86") - c) * (k * 0.55)[:, None]
        k = ss(1.80, 1.95, z) * (y < 0); c += (hexc("c98a8a") - c) * (k * 0.55)[:, None]              # shade of the fringe
        for s in (-1, 1):                                                                            # brows
            t = np.clip((s * x - 0.075) / 0.21, 0, 1)
            zz = 1.782 + 0.050 * t - 0.040 * t ** 3; w = 0.014 * (1 - 0.6 * t)
            k = (1 - ss(w, w + 0.006, np.abs(z - zz))) * (s * x > 0.075) * (s * x < 0.285) * (y < 0)
            c += (HAIR * 0.7 - c) * k[:, None]
    elif name == "mask":
        c[:] = SUIT; c += (SUIT2 - SUIT) * ss(1.30, 1.56, z)[:, None]
        c += (RED - c) * (band(z, 1.555 + 0.055 * np.exp(-(x / 0.09) ** 2) + 0.05 * ss(0.1, 0.42, np.abs(x)) - 0.030, 0.012) * (y < 0.4))[:, None] * 0.0
        k = band(np.abs(x), 0.055 + 0.10 * (1.56 - z), 0.004) * (y < 0) * (z > 1.36); c *= (1 - 0.35 * k)[:, None]
    elif name in ("hair", "pony"):
        c[:] = HAIR
        if name == "hair":
            hi = 1.955 + 0.030 * np.sin(np.arctan2(x, -y) * 13)                     # the light band painters put on hair
            k = np.exp(-((z - hi) / 0.050) ** 2) * ss(0.1, 0.6, np.hypot(x, y) / 0.6)
            c += (HAIR2 - c) * (k * 0.95)[:, None]
            c += (HAIR2 - c) * (ss(2.15, 2.42, z) * 0.45)[:, None]
            c += (RED - c) * ((1 - ss(1.38, 1.66, z)) * 0.55)[:, None]              # crimson tips
        else:
            t = np.clip((2.1 - z) / 0.7, 0, 1); c += (HAIR2 - c) * (np.exp(-((z - 2.06) / 0.06) ** 2) * 0.8)[:, None]
            c += (RED - c) * (ss(0.35, 1.0, t) * 0.9)[:, None]
    elif name in ("suit", "sleeve"):
        c[:] = SUIT; q = z if name == "suit" else x
        c *= (1 - 0.22 * (np.abs(((q * 15) % 1) - 0.5) < 0.07))[:, None]
    elif name == "jacket":
        c[:] = RED; c += (RED2 - RED) * (ss(0.75, 1.2, z) * 0.35)[:, None]
        e = np.abs(x) - (0.040 + 0.085 * ss(0.92, 1.18, z) + 0.15 * (1 - ss(0.40, 0.62, z)))
        k = (1 - ss(0.030, 0.036, e)) * (y < 0.0) * (e > -0.02); c += (WRAP - c) * k[:, None]
        k = band(e, 0.040, 0.005) * (y < 0); c += (GOLD - c) * k[:, None]
        k = band(z, 0.432, 0.014); c += (GOLD - c) * k[:, None]
        # a white crescent on the back
        r1 = np.hypot(x, z - 0.97); r2 = np.hypot(x - 0.040, z - 0.995); k = (1 - ss(0.105, 0.112, r1)) * ss(0.085, 0.092, r2) * (y > 0.05); c += (WRAP - c) * k[:, None]
    elif name in ("sash", "knot"): c[:] = SUIT * 0.72
    elif name == "trouser":
        c[:] = SUIT; c += (SUIT2 - SUIT) * ss(-0.2, 0.9, n[:, 2])[:, None] * 0.4
    elif name == "wrap":
        c[:] = WRAP; c *= (1 - 0.35 * (np.abs((((z + 0.05 * np.abs(x)) * 19.1) % 1) - 0.5) > 0.43))[:, None]
    elif name == "boot": c[:] = hexc("2a2048"); c += (hexc("d8cfe8") - c) * band(z, 0.012, 0.010)[:, None]
    elif name in ("cap", "guard"):
        c[:] = SUIT2 * 0.9
        if name == "guard": c += (RED - c) * band(np.abs(((x - 0.545) * 17) % 1 - 0.5), 0.0, 0.10, 0.03)[:, None] * 0.9
    elif name == "hand":
        c[:] = SUIT * 0.9; c += (SKIN - c) * ss(0.835, 0.842, x if True else x)[:, None] if False else 0
        c += (SKIN - c) * ss(0.838, 0.846, np.abs(x))[:, None]
    elif name == "scarf":
        c[:] = RED; c += (RED2 - RED) * ss(0.0, 0.9, n[:, 2])[:, None] * 0.5
    elif name == "tail":
        t = ss(0.3, 1.1, y); c[:] = RED; c += (hexc("a3143f") - RED) * (t * 0.45)[:, None]
        k = band((y * 0.62 - z * 0.38), 0.345, 0.018) + band((y * 0.62 - z * 0.38), 0.285, 0.008); c += (GOLD - c) * np.clip(k, 0, 1)[:, None]
    elif name == "kt_blade":
        q = p - np.array([-0.883, 0, 1.049]); L = -q[:, 1]; w = q[:, 0] + 0.10 * np.clip((L - 0.2) / 1.5, 0, 1.2) ** 2
        c[:] = STEEL; k = ss(-0.004, 0.010, w * 1.0 + 0.004 * np.sin(L * 26)); c += (np.array([1, 1, 1.]) - c) * (k * 0.75)[:, None]
        k = ss(0.020, 0.040, w); c += (EDGE - c) * (k * 0.95)[:, None]; glow = k * 0.9
        k = band(w, -0.026, 0.004) * (L < 1.25); c *= (1 - 0.35 * k)[:, None]
    elif name == "kt_grip":
        c[:] = RED * 0.75; k = np.abs(((p[:, 1] * 11) % 1) - 0.5) + np.abs(((p[:, 0] + 0.883) * 9) % 1 - 0.5) < 0.30; c = np.where(k[:, None], WRAP * 0.9, c)
    elif name == "sheath":
        c[:] = hexc("2b2150"); c += (RED - c) * band(y, 0.44, 0.030)[:, None]
    return c, gloss, glow

EYES = {"kind": "face", "x": 0.170, "z": 1.672, "w": 0.150, "h": 0.150, "lift": 0.006,
    "f": U(ell((0, 0.02, 1.72), (0.445, 0.425, 0.425)), ell((0, -0.06, 1.52), (0.335, 0.325, 0.245)), k=0.16)}
