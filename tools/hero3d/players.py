"""星火的选手：同一套队服、同一副身板，脸、发型、体型和小物件各不相同。 build.py p_hero_pc p_bear ..."""
import numpy as np
from sdf import *
from kit import Hero, ss, noise3, hexc
from aegis import limb

NAVY, NAVY2, FLAME, SUNNY, WHITE, INK = hexc("333c7e"), hexc("4d59ab"), hexc("ff7430"), hexc("ffc64a"), hexc("f6f2f4"), hexc("20254f")
SPEC = {
    "hero_pc": dict(skin="f8cda6", hair="463a6b", hair2="ff9a55", style="messy", b=1.0, tee="ff7430", band="f2562c", brow=.013, mouth="smirk", eyes=("b0561c", "ffb050", "2a1c38")),
    "bear": dict(skin="e6ab80", hair="46362a", hair2="7d6046", style="buzz", b=1.34, tee="f3c55a", brow=.019, mouth="smile", eyes=("4a2c1c", "a8683a", "2a1c18")),
    "fish": dict(skin="fbdcc4", hair="7a5240", hair2="c18a5c", style="bangs", b=0.90, tee="8cc7ea", headset="f2f7ff", hoodie="9ad2f2", brow=.011, mouth="worry", eyes=("2f78b4", "8fdcff", "3a2620")),
    "rin": dict(skin="fad8c0", hair="2b2a48", hair2="8f9cd8", style="ponytail", b=0.90, tee="f0f2fa", earring="e8f0ff", brow=.010, mouth="flat", eyes=("56709c", "b4d4f4", "1d1c34")),
    "rock": dict(skin="c08860", hair="332c2c", hair2="6a5a54", style="crop", b=1.28, tee="d8d2c4", brow=.018, mouth="flat", eyes=("3a2a20", "9a6a3c", "221a18")),
    "mute": dict(skin="f6dccf", hair="4a4076", hair2="8f7cd0", style="bangs", b=0.92, tee="6a55a8", hood="7259b8", mask="2f2950", brow=.010, mouth="none", eyes=("7a66d0", "d0c0ff", "2a2244")),
}
EAR = S(ell((0.440, 0.03, 1.66), (0.052, 0.074, 0.098)), ell((0.500, 0.020, 1.668), (0.026, 0.040, 0.056)), k=0.012)
SKULL = U(ell((0, 0.02, 1.72), (0.445, 0.425, 0.425)), ell((0, -0.06, 1.52), (0.335, 0.325, 0.245)), k=0.16)
def band(v, c, w, s=0.006): return 1 - ss(w, w + s, np.abs(v - c))
FL = smooth_poly([(0.02, 1.0), (0.30, 0.52), (0.36, 0.60), (0.62, 0.06), (0.50, -0.55), (0.0, -0.86), (-0.50, -0.55), (-0.60, 0.02), (-0.34, 0.42), (-0.24, 0.20)], 2)
FL2 = smooth_poly([(0.02, 0.24), (0.24, -0.20), (0.18, -0.54), (0.0, -0.66), (-0.20, -0.54), (-0.24, -0.24), (-0.08, -0.08)], 2)
def flame(u, v, r):
    q = np.stack([u, v], -1) / r; return 1 - ss(0, 0.05, poly2(q, FL)), 1 - ss(0, 0.05, poly2(q, FL2))
def strands(p):
    """the furrows of the hair: a few broad locks of uneven width that begin away from the crown"""
    t = np.arctan2(p[:, 0], -(p[:, 1] - 0.05)); return np.sin(t * 11 + 1.5 * np.sin(t * 3 + 1.0) + 0.8 * np.sin(t * 5 - 0.6) + p[:, 2] * 3), ss(0.14, 0.36, np.hypot(p[:, 0], p[:, 1] - 0.05))
def body_w(v):
    k1 = ss(0.58, 0.72, v[:, 2]); k2 = ss(0.90, 1.04, v[:, 2])
    return {"hips": 1 - k1, "spine": k1 * (1 - k2), "chest": k1 * k2}

class Player:
    LEG = ("shoe", "pants")
    SOFT = {"sleeve": lambda p: 0.92 * (1 - ss(0.33, 0.43, np.abs(p[:, 0]))), "jacket": lambda p: 0.75 * ss(0.20, 0.27, np.abs(p[:, 0])) * ss(0.90, 1.00, p[:, 2]), "ear": lambda p: np.full(len(p), 0.5)}
    def __init__(self, name):
        self.id = name[2:]; self.name = name; self.s = SPEC[self.id]
        self.EYES = {"kind": "face", "x": 0.170, "z": 1.668, "w": 0.150, "h": 0.150, "lift": 0.006, "f": SKULL}
    def build(self):
        s = self.s; b = s["b"]; H = Hero(self.name); w = 1 + (b - 1) * 0.95; arm = 1 + (b - 1) * 0.55; leg = 1 + (b - 1) * 0.5
        if s["style"] == "ponytail":
            py = [(0, 0.44, 2.02), (0, 0.66, 1.98), (0, 0.76, 1.72), (0, 0.72, 1.40)]
            for i in range(3): H.bones.append((f"pony{i + 1}", py[i], py[i + 1], "head" if i == 0 else f"pony{i}"))
        # ---- trunk: tee, jacket open in front
        tee = U(ell((0, 0, 1.00), (0.250 * w, 0.185 * w, 0.215)), cone((0, 0, 0.92), (0, 0, 0.66), 0.195 * w, 0.200 * w), k=0.09)
        H.add("tee", tee, (-.42, -.36, .5), (.42, .36, 1.25), body_w, 0.013, 1000)
        belly = 0.035 * (b > 1.1)
        jk = lathe([(0.11, 1.255), (0.235 * w, 1.205), (0.292 * w, 1.08), (0.290 * w, 0.92), (0.288 * w + belly, 0.76), (0.302 * w + belly, 0.62), (0.292 * w + belly, 0.545), (0.255 * w + belly, 0.530)], sq=(1.0, 0.82), rd=0.022)
        gap = lambda p: np.abs(p[:, 0]) - (0.050 + 0.105 * ss(0.82, 1.20, p[:, 2]) + 0.012 * np.cos(p[:, 2] * 9))
        jacket = S(jk, lambda p: np.maximum(gap(p), p[:, 1]), off(tee, 0.006), k=0.02)
        H.add("jacket", jacket, (-.56, -.46, .48), (.56, .46, 1.31), body_w, 0.012, 2600)
        hem = I(shell(off(jk, 0.006), 0.020), rbox((0, 0, 0.560), (0.8, 0.8, 0.040), 0.012), lambda p: -np.maximum(gap(p), p[:, 1]), k=0.014)
        H.add("rib", hem, (-.58, -.48, .48), (.58, .48, .66), "hips", 0.010, 1000)
        if "hood" not in s:
            col = U(torus((0, 0.02, 1.262), 0.205, 0.052, sq=(1.12, 1.0)), k=0); col = S(col, lambda p: np.maximum(np.abs(p[:, 0]) - 0.115, p[:, 1]), k=0.02)
            H.add("collar", col, (-.34, -.32, 1.16), (.34, .34, 1.36), "chest", 0.010, 700)
        if "hoodie" in s or "hood" in s:                                   # a soft hood lies on the back
            hd = S(U(ell((0, 0.225, 1.215), (0.230, 0.130, 0.110)), torus((0, 0.06, 1.250), 0.225, 0.060, sq=(1.08, 1.0)), k=0.06), ell((0, 0.16, 1.34), (0.15, 0.13, 0.11)), k=0.03)
            H.add("hoodie", S(hd, lambda p: np.maximum(np.abs(p[:, 0]) - 0.075, p[:, 1] + 0.05), k=0.02), (-.42, -.34, 1.02), (.42, .46, 1.42), "chest", 0.012, 1000)
            for q in (1, -1): H.add("string", path([(0.075 * q, -0.215 * w, 1.19), (0.085 * q, -0.262 * w, 1.08), (0.080 * q, -0.262 * w, 0.99)], [0.013, 0.013, 0.017], 0.01), (min(0, .2 * q), -.42, .94), (max(0, .2 * q), -.1, 1.24), "chest", 0.008, 160)
        if "hood" not in s and "hoodie" not in s: H.add("lanyard", U(*[path([(0.150 * q, -0.150 * w, 1.225), (0.095 * q, -0.222 * w - .012, 1.10), (0.012 * q, -0.236 * w - .012, 0.965)], [0.011] * 3, 0.0) for q in (1, -1)], k=0), (-.25, -.45, .90), (.25, -.08, 1.26), "chest", 0.0085, 420)
        if "hood" not in s and "hoodie" not in s: H.add("badge", rbox((0, -0.248 * w - .010, 0.905), (0.048, 0.010, 0.062), 0.008), (-.1, -.45, .82), (.1, -.14, .99), "chest", 0.007, 160)
        # ---- legs: joggers with a stripe, chunky sneakers
        hp = ell((0, 0, 0.555), (0.232 * w, 0.200 * w, 0.150)); L = (0.171)
        H.add("pants", U(hp, cone((0.12, 0, 0.55), (L, 0.0, 0.33), 0.135 * leg, 0.128 * leg), cone((L, 0, 0.33), (L, 0.01, 0.165), 0.128 * leg, 0.100 * leg), flipx(U(cone((0.12, 0, 0.55), (L, 0.0, 0.33), 0.135 * leg, 0.128 * leg), cone((L, 0, 0.33), (L, 0.01, 0.165), 0.128 * leg, 0.100 * leg), k=0.05)), k=0.035), (-.44, -.34, .04), (.44, .34, .74), self.leg_w, 0.0125, 2000)
        cu = lathe([(0.092 * leg, 0.175), (0.098 * leg, 0.160), (0.086 * leg, 0.110), (0.080, 0.095)], (L, 0.012, 0), rd=0.012)
        H.add("cuffs", cu, (.02, -.16, .06), (.34, .18, .22), "lowerleg.l", 0.009, 320, True)
        shoe = U(ell((L, -0.115, 0.078), (0.100, 0.170, 0.076)), ell((L, 0.02, 0.092), (0.096, 0.115, 0.096)), k=0.05)
        shoe = I(shoe, half((0, 0, -1), -0.030), k=0.02)
        def foot_w(v): k = 1 - ss(-0.20, -0.09, v[:, 1]); return {"foot.l": 1 - k, "toes.l": k}
        H.add("shoe", shoe, (.03, -.33, .0), (.31, .18, .22), foot_w, 0.010, 520, True)
        sole = I(off(U(ell((L, -0.115, 0.040), (0.103, 0.178, 0.090)), ell((L, 0.02, 0.040), (0.100, 0.126, 0.090)), k=0.05), 0.006), rbox((L, -0.05, 0.026), (0.2, 0.4, 0.026), 0.012), k=0.012)
        H.add("sole", sole, (.03, -.33, -.01), (.31, .18, .08), foot_w, 0.009, 420, True)
        # ---- arms
        sl = U(ell((0.250, 0, 1.112), (0.108 * arm, 0.115 * arm, 0.110 * arm)), cone((0.26, 0, 1.107), (0.48, 0.01, 1.107), 0.106 * arm, 0.098 * arm), cone((0.48, 0.01, 1.107), (0.685, 0, 1.107), 0.098 * arm, 0.088 * arm), k=0.03)
        wr = lambda p: sl(p) + 0.006 * np.cos(p[:, 0] * 46 + p[:, 2] * 12) * ss(0.30, 0.46, p[:, 0])
        H.add("sleeve", I(wr, half((1, 0, 0), 0.700), k=0.02), (.08, -.24, .88), (.74, .24, 1.34), limb("upperarm.l", "lowerarm.l", 0.38, 0.52), 0.0115, 1000, True)
        fr = lambda f: (lambda p: f(np.stack([p[:, 1], p[:, 2] - 1.107, p[:, 0] - 0.715], -1)))
        H.add("wrist", fr(lathe([(0.070 * arm, 0.040), (0.086 * arm, 0.030), (0.086 * arm, -0.030), (0.070 * arm, -0.040)], rd=0.010)), (.64, -.16, .96), (.80, .16, 1.26), "lowerarm.l", 0.009, 420, True)
        hand = U(rbox((0.815, 0.0, 1.098), (0.076, 0.080, 0.070), 0.052), cone((0.785, -0.07, 1.075), (0.86, -0.105, 1.055), 0.033, 0.030), k=0.025)
        fing = lambda p: hand(p) + 0.008 * np.exp(-((np.abs(np.abs(p[:, 1] - 0.005) - 0.026)) / 0.008) ** 2) * ss(0.82, 0.86, p[:, 0])
        H.add("hand", fing, (.70, -.16, 1.0), (.92, .12, 1.20), "hand.l", 0.008, 520, True)
        if "band" in s: H.add("armband", I(shell(off(sl, 0.004), 0.013), rbox((0.40, 0, 1.107), (0.034, 0.3, 0.3), 0.012), k=0.01), (.33, -.2, .94), (.47, .2, 1.28), "upperarm.l", 0.0085, 420)
        self.head(H); return H
    def leg_w(self, v):
        x = v[:, 0]; z = v[:, 2]; k = 1 - ss(0.40, 0.56, z); s = ss(-0.05, 0.05, x); lo = 1 - ss(0.24, 0.36, z)
        return {"hips": 1 - k, "upperleg.l": k * s * (1 - lo), "upperleg.r": k * (1 - s) * (1 - lo), "lowerleg.l": k * s * lo, "lowerleg.r": k * (1 - s) * lo}
    def head(self, H):
        s = self.s; st = s["style"]
        lock = lambda pts, r, sq=0.64, ax=(0, 1, 0): path(pts, r, 0.02, (ax, sq))
        H.add("face", SKULL, (-.5, -.5, 1.22), (.5, .5, 2.2), "head", 0.014, 1500, uvk=1.3)
        if "hood" not in s: H.add("ear", EAR, (.36, -.08, 1.5), (.54, .14, 1.8), "head", 0.008, 320, True)
        if "mask" not in s: H.add("nose", ell((0, -0.402, 1.585), (0.027, 0.024, 0.020)), (-.05, -.45, 1.54), (.05, -.36, 1.63), "head", 0.007, 90)
        box = ((-.70, -.64, 1.20), (.70, .74, 2.52 if st != "messy" else 2.72)); fine = 0.0035
        if st in ("buzz", "crop"):
            t = 0.016 if st == "buzz" else 0.050
            line_ = lambda p: 1.945 - 0.14 * ss(0.20, 0.40, np.abs(p[:, 0])) * (p[:, 1] < -0.02) - 0.34 * ss(-0.10, 0.16, p[:, 1]) - p[:, 2]
            hair = I(off(SKULL, t), line_, k=0.02)
            if st == "crop": hair = U(hair, *[lock([(x, -0.20, 2.13), (x * 1.15, -0.36, 2.12), (x * 1.2 + 0.03, -0.44, 2.02)], [0.10, 0.085, 0.030]) for x in (-0.22, -0.08, 0.07, 0.21)], k=0.075)
            fine = 0.0018 if st == "crop" else 0.0
        else:
            low = {"messy": 1.46, "bangs": 1.44, "ponytail": 1.50}[st]
            scalp = I(off(SKULL, 0.050), U(half((0, 0.55, -1), -1.80), half((0, -1, 0), -0.13), k=0.06), half((0, 0, -1), -low), k=0.03)
            L = []
            if st == "messy":
                for az, el, l in ((-60, 26, .34), (62, 26, .34), (-24, 60, .43), (36, 58, .43), (-96, 44, .38), (96, 42, .38), (-152, 54, .38), (150, 52, .38), (180, 28, .36), (-126, 8, .30), (126, 8, .30), (180, -6, .30)):      # few and broad, swept back to one side
                    A, E = np.deg2rad(az), np.deg2rad(el); d = np.array([np.sin(A) * np.cos(E), -np.cos(A) * np.cos(E), np.sin(E)]); c = np.array([0, 0.03, 1.78]) + d * 0.36
                    g = d * 0.78 + np.array([0.16 + 0.05 * np.sin(az * 1.7), 0.14, 0.34 if el > 10 else -0.55]); g /= np.linalg.norm(g); m = c + d * l * 0.30 + g * l * 0.26; e = m + (g * 0.75 + d * 0.15 + np.array([0, 0, 0.20 if el > 10 else -0.25])) * l * 0.66
                    L.append(path([tuple(c), tuple(m), tuple(e)], [0.172, 0.104, 0.008], 0.03))
                for x0, x1, x2, z2 in ((-0.15, -0.25, -0.330, 1.872), (0.02, 0.02, -0.060, 1.905), (0.17, 0.245, 0.235, 1.876), (0.28, 0.390, 0.425, 1.690), (-0.28, -0.395, -0.435, 1.670)):
                    L.append(lock([(x0, -0.22, 2.12), (x1, -0.42 + 0.5 * abs(x1) ** 2, 1.97), (x2, -0.485 + 0.95 * abs(x2) ** 2, z2)], [0.138, 0.102, 0.012]))
            elif st == "bangs":
                for x0, x1, x2, z2 in ((-0.20, -0.300, -0.350, 1.740), (-0.10, -0.170, -0.215, 1.770), (-0.01, -0.050, -0.090, 1.755), (0.08, 0.080, 0.050, 1.780), (0.17, 0.200, 0.190, 1.760), (0.25, 0.320, 0.345, 1.730)):
                    L.append(lock([(x0, -0.20, 2.13), (x1, -0.42 + 0.5 * abs(x1) ** 2, 1.98), (x2, -0.492 + 0.95 * abs(x2) ** 2, z2)], [0.125, 0.088, 0.010]))
                for q in (1, -1):
                    L += [lock([(0.28 * q, 0.02, 2.04), (0.470 * q, -0.05, 1.82), (0.475 * q, -0.13, 1.50)], [0.15, 0.115, 0.010], 0.62, (1, 0, 0)), lock([(0.26 * q, 0.26, 1.95), (0.385 * q, 0.34, 1.64), (0.33 * q, 0.40, 1.36)], [0.16, 0.120, 0.012], 0.7, (0.6 * q, 1, 0))]
                L += [lock([(0.0, 0.34, 1.95), (0.0, 0.47, 1.62), (0.02, 0.47, 1.34)], [0.18, 0.130, 0.012], 0.7), lock([(0.02, 0.02, 2.12), (0.06, -0.02, 2.27), (0.16, -0.04, 2.33)], [0.11, 0.05, 0.008], 0.7)]
            else:
                L += [lock([(-0.03, -0.24, 2.14), (-0.20, -0.425, 1.97), (-0.330, -0.385, 1.70), (-0.385, -0.330, 1.42)], [0.125, 0.092, 0.070, 0.008]), lock([(0.04, -0.24, 2.14), (0.18, -0.430, 1.98), (0.310, -0.395, 1.74), (0.385, -0.330, 1.44)], [0.125, 0.092, 0.070, 0.008]),
                    lock([(-0.02, -0.25, 2.14), (-0.06, -0.465, 1.98), (-0.02, -0.505, 1.78)], [0.11, 0.065, 0.008])]
                for q in (1, -1): L.append(lock([(0.28 * q, 0.02, 2.04), (0.455 * q, -0.02, 1.82), (0.455 * q, -0.10, 1.42)], [0.15, 0.105, 0.010], 0.6, (1, 0, 0))); L.append(lock([(0.27 * q, -0.13, 2.08), (0.440 * q, -0.20, 1.86), (0.455 * q, -0.215, 1.60)], [0.15, 0.115, 0.012], 0.6, (1, 0, 0)))      # the temples
                pony = U(lock([(0, 0.42, 2.04), (0, 0.62, 2.06), (0.02, 0.80, 1.84), (0.0, 0.80, 1.50), (0.04, 0.70, 1.20)], [0.060, 0.115, 0.135, 0.110, 0.010], 0.78, (1, 0, 0)), lock([(0, 0.55, 2.04), (-0.08, 0.76, 1.84), (-0.08, 0.76, 1.50), (-0.10, 0.70, 1.30)], [0.08, 0.10, 0.08, 0.010], 0.75, (1, 0, 0)), k=0.03)
                def pw(v):
                    t = np.clip((v[:, 1] - 0.45) / 0.30, 0, 1) * 0.8 + np.clip((1.92 - v[:, 2]) / 0.40, 0, 1.2) * (v[:, 1] > 0.55); t = np.clip(t, 0, 2); return {f"pony{i + 1}": np.clip(1 - np.abs(t - i), 0, 1) for i in range(3)}
                H.add("hair", pony, (-.3, .34, 1.12), (.3, 1.0, 2.26), pw, 0.012, 1200); H.add("tie", torus((0, 0.475, 2.045), 0.075, 0.034, 1), (-.2, .38, 1.90), (.2, .58, 2.20), "head", 0.009, 360)
            hair = U(scalp, *L, k=0.045 if st != 'messy' else 0.020)
        if "hood" in s:
            hood = S(U(off(SKULL, 0.105), ell((0, 0.10, 1.66), (0.52, 0.50, 0.50)), ell((0, 0.02, 1.30), (0.34, 0.30, 0.16)), k=0.08), ell((0, -0.46, 1.64), (0.400, 0.36, 0.395)), off(SKULL, 0.030), k=0.03)
            H.add("hood", hood, (-.68, -.56, 1.10), (.68, .74, 2.40), "head", 0.0135, 2600, uvk=1.0)
            for q in (1, -1): H.add("hood", ell((0.300 * q, 0.02, 2.215), (0.105, 0.080, 0.115)), (.3 * q - .16, -.12, 2.05), (.3 * q + .16, .16, 2.38), "head", 0.010, 260)      # two small ears on the hood
            hair = I(hair, ell((0, -0.44, 1.70), (0.43, 0.40, 0.42)), k=0.02)
        H.add("hair", lambda p: hair(p) + fine * 2.0 * np.prod(strands(p), 0), *box, "head", 0.0135, 3800 if st not in ("buzz", "crop") else 1700, uvk=1.1)
        if "band" in s:
            hb = I(shell(off(SKULL, 0.052), 0.020), lambda p: np.abs(p[:, 2] - (1.935 + 0.12 * p[:, 1])) - 0.034, k=0.012)
            H.add("band", hb, (-.56, -.54, 1.80), (.56, .56, 2.06), "head", 0.0095, 1000)
        if "headset" in s:
            H.add("headset", I(torus((0, 0.02, 1.72), 0.535, 0.036, 1, sq=(1.0, 1.02)), half((0, 0, -1), -1.70)), (-.62, -.06, 1.66), (.62, .10, 2.34), "head", 0.011, 700)
            H.add("cup", U(cyl((0.525, 0.02, 1.665), 0.125, 0.060, 0.035, axis=0)), (.42, -.14, 1.50), (.62, .18, 1.83), "head", 0.010, 420, True)
            H.add("cup_in", cyl((0.588, 0.02, 1.665), 0.072, 0.014, 0.010, axis=0), (.54, -.10, 1.56), (.63, .14, 1.77), "head", 0.008, 220, True)
            H.add("mic", U(path([(0.53, -0.08, 1.60), (0.50, -0.26, 1.47), (0.36, -0.40, 1.42)], [0.014] * 3, 0.01), ell((0.335, -0.415, 1.418), (0.036, 0.030, 0.026)), k=0.01), (.28, -.48, 1.36), (.60, -.02, 1.66), "head", 0.008, 300)
        if "mask" in s:
            m0 = off(SKULL, 0.026); top = lambda p: p[:, 2] - (1.545 + 0.045 * np.exp(-(p[:, 0] / 0.09) ** 2) + 0.05 * ss(0.1, 0.42, np.abs(p[:, 0])))
            H.add("mask", I(shell(m0, 0.018), top, k=0.012), (-.52, -.54, 1.2), (.52, .2, 1.70), "head", 0.011, 1200)
        if "earring" in s: H.add("ering", ell((0.468, -0.01, 1.545), (0.020, 0.020, 0.026)), (.42, -.06, 1.49), (.52, .05, 1.60), "head", 0.006, 90, True)
    def paint(self, name, p, n, ao):
        s = self.s; c = np.empty_like(p); gloss = np.zeros(len(p)); glow = np.zeros(len(p)); x, y, z = p.T; w = 1 + (s["b"] - 1) * 0.95
        SK, HA, H2 = hexc(s["skin"]), hexc(s["hair"]), hexc(s["hair2"]); TEE = hexc(s["tee"])
        if name in ("face", "ear", "nose", "hand"):
            c[:] = SK
            if name == "ear": k = 1 - ss(0.75, 1.0, np.sqrt(((y - 0.020) / 0.046) ** 2 + ((z - 1.668) / 0.062) ** 2)); c += (SK * np.array([.86, .62, .60]) - c) * (k * 0.75)[:, None]
            if name == "face":
                k = np.exp(-(((np.abs(x) - 0.268) / 0.088) ** 2 + ((z - 1.565) / 0.045) ** 2)) * (y < 0); c += (SK * np.array([1.0, .66, .62]) - c) * (k * 0.75)[:, None]
                k = ss(1.84, 1.98, z) * (y < 0) * (s["style"] not in ("buzz",)); c += (SK * np.array([.84, .70, .76]) - c) * (k * 0.6)[:, None]
                for q in (-1, 1):
                    t = np.clip((q * x - 0.080) / 0.20, 0, 1); zz = {"smirk": 1.806 + 0.045 * t - 0.045 * t ** 3, "worry": 1.846 - 0.030 * t - 0.02 * t ** 2}.get(s["mouth"], 1.815 + 0.030 * t - 0.050 * t ** 2); bw = s["brow"] * (1 - 0.55 * t)
                    k = (1 - ss(bw, bw + 0.006, np.abs(z - zz))) * (q * x > 0.080) * (q * x < 0.280) * (y < 0); c += (HA * 0.80 - c) * k[:, None]
                m = {"smirk": (0.010, 1.500 + 0.030 * (x / 0.08) + 0.028 * (x / 0.08) ** 2, 0.070), "smile": (0.0, 1.492 + 0.036 * (x / 0.085) ** 2, 0.086), "worry": (0.0, 1.512 - 0.022 * (x / 0.05) ** 2, 0.050), "flat": (0.0, 1.508 + 0.004 * (x / 0.05) ** 2, 0.050)}.get(s["mouth"])
                if m is not None:
                    ww = 0.0095 * (1 - 0.45 * np.clip(np.abs(x - m[0]) / m[2], 0, 1)); k = (1 - ss(ww, ww + 0.005, np.abs(z - m[1]))) * (np.abs(x - m[0]) < m[2]) * (y < 0); c += (hexc("8c3a38") - c) * k[:, None]
                if s["style"] in ("buzz", "crop"):
                    k = ss(1.52, 1.70, z) * ss(0.0, 0.14, y) + ss(1.70, 1.92, z) * ss(0.30, 0.40, np.abs(x)) * (y < 0.1) * 0.6; c += (HA - c) * (np.clip(k, 0, 1) * 0.55)[:, None]
        elif name == "hair":
            c[:] = HA; gloss[:] = 0.28 if s["style"] not in ("buzz",) else 0.05
            hi = 1.965 + 0.030 * np.sin(np.arctan2(x, -y) * 12); k = np.exp(-((z - hi) / 0.055) ** 2) * ss(0.1, 0.6, np.hypot(x, y) / 0.6)
            c += (HA * 0.35 + H2 * 0.65 - c) * (k * (0.75 if s["style"] not in ("buzz", "crop") else 0.35))[:, None]
            if s["style"] == "messy": c += (H2 - c) * (ss(0.52, 0.72, np.sqrt(x ** 2 + (y - 0.03) ** 2 + (z - 1.78) ** 2)) * ss(1.9, 2.1, z) * 0.75)[:, None]
            st_, fa_ = strands(p); c += (HA * 0.62 - c) * (ss(0.72, 0.99, st_) * fa_ * (0.30 if s["style"] != "buzz" else 0.0))[:, None]
        elif name in ("band", "armband", "tie"): c[:] = hexc(s.get("band", "ff7430")); k = band(z if name == "band" else x, (1.935 + 0.12 * y) if name == "band" else 0.40, 0.007); c += (WHITE - c) * k[:, None]
        elif name in ("jacket", "sleeve"):
            c[:] = NAVY; gloss[:] = 0.10
            c += (NAVY2 - c) * (ss(0.62, 1.16, z) * 0.35)[:, None] if name == "jacket" else 0
            if name == "jacket":
                yk = 1.075 + 0.05 * np.abs(x) / 0.3 - 0.150 * ss(0.17, 0.27, np.abs(x));       # the yoke runs down to the arm pit: the ball of the shoulder does not show
                k = ss(yk, yk + 0.006, z); c += (FLAME - c) * k[:, None]; k = band(z, yk - 0.012, 0.008); c += (WHITE - c) * k[:, None]
                g = np.abs(x) - (0.050 + 0.105 * ss(0.82, 1.20, z) + 0.012 * np.cos(z * 9)); k = (1 - ss(0.016, 0.021, g)) * (y < -0.05) * (g > -0.03); c += (WHITE - c) * k[:, None]
                a, a2 = flame(x, z - 0.865, 0.165); k = a * (y > 0.05); c += (FLAME - c) * k[:, None]; k = a2 * (y > 0.05); c += (NAVY * 0.55 - c) * k[:, None]
                a, a2 = flame(x - 0.175 * w, z - 0.985, 0.050); k = a * (y < -0.05); c += (FLAME - c) * k[:, None]; k = a2 * (y < -0.05); c += (NAVY * 0.55 - c) * k[:, None]
            else:
                ax = np.abs(x); c += (FLAME - c) * (1 - ss(0.335, 0.341, ax))[:, None]; c += (WHITE - c) * band(ax, 0.350, 0.009)[:, None]
                k = (np.abs(y) < 0.030) * (n[:, 2] > 0) * (ax > 0.36); c = np.where(k[:, None], FLAME, c); k = band(np.abs(y), 0.036, 0.005) * (n[:, 2] > 0) * (ax > 0.36); c += (WHITE - c) * k[:, None]
        elif name in ("rib", "wrist", "cuffs"):
            c[:] = INK if name != "cuffs" else INK * 0.9; q = np.arctan2(x, y) * 40 if name != "wrist" else np.arctan2(y, z - 1.107) * 14; c *= (0.80 + 0.28 * (np.sin(q) > 0))[:, None]
            if name == "wrist": c += (FLAME - c) * band(np.abs(x), 0.733, 0.008)[:, None]
        elif name == "collar": c[:] = NAVY; c += (FLAME - c) * ss(1.275, 1.281, z)[:, None]
        elif name == "tee":
            c[:] = TEE
            if self.id in ("hero_pc", "bear", "rock", "rin"): k = band(z, 1.02, 0.018) * 0 ; c += (WHITE - c) * k[:, None]
        elif name == "hoodie": c[:] = hexc(s.get("hoodie", s.get("hood", "9ad2f2")))
        elif name == "string": c[:] = WHITE
        elif name == "hood":
            c[:] = hexc(s["hood"]); c += (hexc("a48cf0") - c) * (ss(1.7, 2.3, z) * 0.35)[:, None]
            k = (np.abs(x) < 0.012) * (y > -0.4); c = np.where(k[:, None], c * 0.8, c)
            inn = ((x * n[:, 0] + (y - 0.05) * n[:, 1] + (z - 1.7) * n[:, 2]) < 0); c = np.where(inn[:, None], hexc("4a3a86"), c)
        elif name == "mask": c[:] = hexc(s["mask"]); k = band(np.abs(x), 0.045, 0.010) * band(z, 1.44, 0.030) * (y < 0); c += (hexc("b9a2ff") - c) * k[:, None]
        elif name == "pants":
            c[:] = INK * 1.15; k = (np.abs(y) < 0.026) * (np.abs(n[:, 0]) > 0.5) * (np.sign(n[:, 0]) == np.sign(x)); c = np.where(k[:, None], FLAME, c)
            k = band(np.abs(y), 0.033, 0.006) * (np.abs(n[:, 0]) > 0.5) * (np.sign(n[:, 0]) == np.sign(x)); c += (WHITE - c) * k[:, None]
        elif name == "shoe":
            c[:] = WHITE; k = band((y + 0.05) * 0.8 + z * 0.6, 0.040, 0.013) + band((y + 0.05) * 0.8 + z * 0.6, -0.005, 0.013); c += (FLAME - c) * np.clip(k * (np.abs(n[:, 0]) > 0.35), 0, 1)[:, None]
            k = ss(0.142, 0.150, z); c += (INK - c) * k[:, None]; k = (np.abs(np.abs(x) - 0.171) < 0.030) * (z > 0.09) * (y < -0.05) * (np.abs((y * 28) % 1 - 0.5) < 0.25); c = np.where(k[:, None], NAVY2, c)
        elif name == "sole": c[:] = FLAME; k = ss(0.030, 0.034, z); c += (WHITE - c) * k[:, None]
        elif name == "lanyard": c[:] = SUNNY
        elif name == "badge": c[:] = WHITE; a, a2 = flame(x, z - 0.905, 0.036); c += (FLAME - c) * a[:, None]
        elif name in ("headset", "cup"): c[:] = hexc(s["headset"]); gloss[:] = 0.5
        elif name == "cup_in": c[:] = FLAME; glow[:] = 0.35
        elif name == "mic": c[:] = INK
        elif name == "ering": c[:] = hexc(s["earring"]); gloss[:] = 1.0
        return c, gloss, glow
