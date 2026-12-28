"""What several heroes share: the skull, bare hands, the face with its painting, gold, the frame of a staff in the right hand."""
import numpy as np
from sdf import *
from kit import ss, noise3, hexc
GOLD, GOLD_D = hexc("ffc64a"), hexc("d98a2b")
SKULL = U(ell((0, 0.02, 1.72), (0.445, 0.425, 0.425)), ell((0, -0.06, 1.52), (0.335, 0.325, 0.245)), k=0.16)
G = np.array([-0.883, 0, 1.049])                       # where the right hand holds a weapon; the weapon runs along -y
def loc(p): return np.stack([p[:, 0] - G[0], p[:, 2] - G[2], -(p[:, 1] - G[1])], -1)      # x across, y up, z along the weapon

def body_w(v):
    k1 = ss(0.58, 0.72, v[:, 2]); k2 = ss(0.90, 1.04, v[:, 2])
    return {"hips": 1 - k1, "spine": k1 * (1 - k2), "chest": k1 * k2}
def robe_w(v):
    """a skirt goes with the legs, the more the lower"""
    out = body_w(v); k = 0.80 * (1 - ss(0.22, 0.60, v[:, 2])); s = ss(-0.16, 0.16, v[:, 0]); low = 1 - ss(0.10, 0.34, v[:, 2])
    out = {b: w * (1 - k) for b, w in out.items()}
    out["upperleg.l"] = k * s * (1 - 0.4 * low); out["upperleg.r"] = k * (1 - s) * (1 - 0.4 * low)
    out["lowerleg.l"] = k * s * 0.4 * low; out["lowerleg.r"] = k * (1 - s) * 0.4 * low
    return out
def foot_w(v): k = 1 - ss(-0.20, -0.09, v[:, 1]); return {"foot.l": 1 - k, "toes.l": k}
def band(v, c, w, s=0.006): return 1 - ss(w, w + s, np.abs(v - c))
def lock(pts, r, sq=0.66, ax=(0, 1, 0)): return path(pts, r, 0.02, (ax, sq))

def hands(H, tris=520):
    hand = U(rbox((0.815, 0.0, 1.098), (0.076, 0.079, 0.069), 0.051), cone((0.785, -0.07, 1.075), (0.86, -0.103, 1.055), 0.033, 0.030), k=0.025)
    H.add("hand", lambda p: hand(p) + 0.0085 * np.exp(-((np.abs(np.abs(p[:, 1] - 0.005) - 0.026)) / 0.008) ** 2) * ss(0.82, 0.86, p[:, 0]), (.70, -.16, 1.0), (.92, .12, 1.20), "hand.l", 0.008, tris, True)
def face(H, ear=True):
    H.add("face", SKULL, (-.5, -.5, 1.22), (.5, .5, 2.2), "head", 0.014, 1500, uvk=1.3)
    if ear: H.add("ear", ell((0.440, 0.03, 1.66), (0.050, 0.070, 0.092)), (.36, -.08, 1.5), (.54, .14, 1.8), "head", 0.010, 200, True)
    H.add("nose", ell((0, -0.402, 1.585), (0.024, 0.022, 0.018)), (-.05, -.45, 1.54), (.05, -.36, 1.63), "head", 0.007, 90)
def boots(H, top=0.215, sx=1.0):
    b = U(ell((0.171, -0.110, 0.062), (0.094 * sx, 0.165, 0.082)), ell((0.171, 0.01, 0.080), (0.094 * sx, 0.110, 0.100)), cone((0.171, 0.01, 0.10), (0.171, 0.01, top - .02), 0.090, 0.098), k=0.05)
    H.add("boot", I(b, half((0, 0, -1), -0.003), half((0, 0, 1), top), k=0.02), (.02, -.32, -.01), (.32, .16, top + .03), foot_w, 0.010, 560, True)

def gold(c, gloss, n): c[:] = GOLD; gloss[:] = 0.95; c += (GOLD_D - GOLD) * (1 - ss(-0.6, 0.35, n[:, 2]))[:, None] * 0.75
def skin(c, p, name, tone, brow=None, blush="ff8f7e", mouth="smile", shade=1.82):
    x, y, z = p.T; c[:] = tone; fr = y < 0
    k = np.exp(-(((np.abs(x) - 0.265) / 0.090) ** 2 + ((z - 1.565) / 0.045) ** 2)) * fr; c += (hexc(blush) - c) * (k * 0.55)[:, None]
    k = ss(shade, shade + .15, z) * fr; c += (tone * np.array([.78, .62, .66]) - c) * (k * 0.5)[:, None]
    if brow is not None and name == "face":
        col, zz0, rise, w0 = brow                                     # colour, height, how much the outer end rises, half thickness
        for s in (-1, 1):
            t = np.clip((s * x - 0.085) / 0.19, 0, 1); zz = zz0 + rise * t - 0.045 * t ** 2; w = w0 * (1 - 0.55 * t)
            k = (1 - ss(w, w + 0.006, np.abs(z - zz))) * (s * x > 0.085) * (s * x < 0.278) * fr; c += (col - c) * k[:, None]
    if name == "face" and mouth:
        if mouth == "smirk": zz = 1.500 + 0.020 * np.clip((x + .05) / 0.11, 0, 1) ** 2; on = (x > -.05) * (x < .062)
        else: zz = 1.505 + 0.022 * (x / 0.065) ** 2; on = np.abs(x) < 0.066
        k = (1 - ss(.0075, .0125, np.abs(z - zz))) * on * fr; c += (hexc("a4483e") - c) * k[:, None]
FACE_EYES = {"kind": "face", "x": 0.168, "z": 1.672, "w": 0.150, "h": 0.150, "lift": 0.006, "f": SKULL}
def icicle(a, b, r, n=5, tw=0.0):
    """a faceted spike of ice from a to b"""
    a, b = np.asarray(a, float), np.asarray(b, float); d = b - a; L = np.linalg.norm(d); d = d / L
    u = np.cross(d, (0, 0, 1) if abs(d[2]) < .9 else (1, 0, 0)); u /= np.linalg.norm(u); v = np.cross(d, u); N_ = [(np.cos(tw + 2 * np.pi * i / n), np.sin(tw + 2 * np.pi * i / n)) for i in range(n)]
    def f(p):
        q = p - a; t = q @ d; x, y = q @ u, q @ v; w = r * np.where(t < .28 * L, .72 + .28 * t / (.28 * L), np.maximum(1 - (t - .28 * L) / (.72 * L), 0) if False else 1 - (t - .28 * L) / (.72 * L))
        e = np.max([x * cx + y * cy for cx, cy in N_], 0) - w; return np.maximum(e * .92, np.maximum(-t, t - L))
    return f
