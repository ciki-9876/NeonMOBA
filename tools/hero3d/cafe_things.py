"""网吧里的猫：坐着的、团成一团睡着的。橘猫，白肚皮。   build.py --props=cat_sit,cat_nap"""
import numpy as np
from sdf import *
from kit import Hero, ss, noise3, hexc
OR, OD, WH, PK, INK, GR = hexc("f0a04a"), hexc("c8682a"), hexc("fff6ea"), hexc("f2938c"), hexc("2b2030"), hexc("86c85a")
LEG = ()
def _head(H, c, tilt=0.0, shut=False):
    x0, y0, z0 = c; hd = U(ell((x0, y0, z0), (0.30, 0.255, 0.245)), *[ell((x0 + q * 0.15, y0 - 0.13, z0 - 0.09), (0.135, 0.13, 0.11)) for q in (1, -1)], k=0.05)
    ears = [cone((x0 + q * 0.175, y0 + 0.02, z0 + 0.17), (x0 + q * 0.235, y0 + 0.02, z0 + 0.345), 0.092, 0.018) for q in (1, -1)]; hd = U(hd, *ears, k=0.035); H.add("head", hd, (x0 - .42, y0 - .36, z0 - .32), (x0 + .42, y0 + .34, z0 + .42), "hips", 0.011, 2600)
    H.add("nose_", ell((x0, y0 - 0.262, z0 - 0.045), (0.028, 0.018, 0.018)), (x0 - .06, y0 - .32, z0 - .1), (x0 + .06, y0 - .2, z0 + .01), "hips", 0.005, 90)
def cat_sit():
    H = Hero("cat_sit", 512); body = U(ell((0, 0.05, 0.27), (0.215, 0.235, 0.27)), ell((0, -0.03, 0.46), (0.165, 0.165, 0.20)), *[ell((q * 0.15, 0.06, 0.15), (0.125, 0.20, 0.155)) for q in (1, -1)], k=0.06)
    legs = [cone((q * 0.075, -0.13, 0.40), (q * 0.080, -0.185, 0.045), 0.075, 0.056) for q in (1, -1)] + [ell((q * 0.080, -0.215, 0.040), (0.062, 0.080, 0.042)) for q in (1, -1)] + [ell((q * 0.185, -0.115, 0.040), (0.065, 0.115, 0.042)) for q in (1, -1)]
    H.add("body", I(U(body, *legs, k=0.035), half((0, 0, -1), 0.0), k=0.01), (-.36, -.36, -.01), (.36, .34, .72), "hips", 0.011, 2600); H.add("tail", path([(0.05, 0.25, 0.06), (0.27, 0.20, 0.055), (0.34, -0.02, 0.055), (0.24, -0.20, 0.060)], [0.052, 0.054, 0.050, 0.040], 0.02), (-.06, -.30, -.01), (.44, .34, .16), "hips", 0.010, 700); _head(H, (0, -0.07, 0.80)); H.center = (0, -0.07, 0.80); return H
def cat_nap():
    H = Hero("cat_nap", 512); body = U(torus((0, 0.0, 0.13), 0.205, 0.135, sq=(1.12, 1.0)), ell((0, 0.02, 0.10), (0.26, 0.24, 0.12)), ell((0.16, 0.14, 0.17), (0.17, 0.16, 0.15)), k=0.07); H.add("body", I(body, half((0, 0, -1), 0.0), k=0.012), (-.46, -.42, -.01), (.46, .42, .36), "hips", 0.011, 2600)
    H.add("tail", path([(0.30, 0.10, 0.09), (0.36, -0.12, 0.075), (0.18, -0.30, 0.070), (-0.06, -0.33, 0.070)], [0.055, 0.056, 0.050, 0.036], 0.02), (-.16, -.42, -.01), (.46, .20, .18), "hips", 0.010, 700); _head(H, (-0.16, -0.17, 0.235)); H.center = (-0.16, -0.17, 0.235); H.shut = True; return H
CUR = {"cat_sit": ((0, -0.07, 0.80), False), "cat_nap": ((-0.16, -0.17, 0.235), True)}
NAME = ["cat_sit"]
def paint(name, p, n, ao):
    c = np.empty_like(p); gloss = np.zeros(len(p)); glow = np.zeros(len(p)); x, y, z = p.T; (hx, hy, hz), shut = CUR[NAME[0]]
    c[:] = OR
    if name == "body":
        s = np.sin(np.arctan2(x, y + 0.02) * 0 + z * 34 + 1.2 * np.sin(x * 9)) if not shut else np.sin(np.arctan2(x, y) * 13 + z * 6); k = ss(0.35, 0.8, s) * (y > -0.06 if not shut else z > 0.10); c += (OD - c) * (k * 0.75)[:, None]
        if not shut: k = ss(0.02, -0.06, y + 0.10) * ss(0.135, 0.10, np.abs(x)) * ss(0.70, 0.62, z); c += (WH - c) * k[:, None]; k = 1 - ss(0.075, 0.09, z); c += (WH - c) * (k * (y < 0.05))[:, None]
    elif name == "tail": s = np.sin((x - y) * 26); c += (OD - c) * (ss(0.2, 0.6, s) * 0.75)[:, None]
    elif name == "nose_": c[:] = PK
    elif name == "head":
        X, Y, Z = x - hx, y - hy, z - hz
        k = ss(0.35, 0.75, np.cos(X * 48)) * (Z > 0.10) * (np.abs(X) < 0.17) * (Z < 0.26); c += (OD - c) * (k * 0.8)[:, None]; k = ss(0.4, 0.8, np.sin(Z * 52)) * (np.abs(X) > 0.23) * (Z < 0.08); c += (OD - c) * (k * 0.7)[:, None]
        k = 1 - ss(0.95, 1.05, np.sqrt((X / 0.185) ** 2 + ((Z + 0.125) / 0.120) ** 2)); c += (WH - c) * (k * (Y < 0))[:, None]
        k = (np.abs(np.abs(X) - 0.215 + (0.30 - Z) * 0.10) < 0.045 - (Z - 0.20) * 0.28) * (Z > 0.19) * (n[:, 1] < -0.3); c = np.where(k[:, None], PK, c)
        for q in (1, -1):
            ex, ez = 0.128 * q, 0.028
            if shut: d = np.abs(Z - (ez - 0.015 + 0.030 * np.cos((X - ex) / 0.055 * 1.4) * -1 + 0.018)) ; k = (d < 0.0105) * (np.abs(X - ex) < 0.056) * (Y < 0); c = np.where(k[:, None], INK, c)
            else:
                r = np.sqrt(((X - ex) / 0.050) ** 2 + ((Z - ez) / 0.062) ** 2); k = (r < 1.16) * (Y < 0); c = np.where(k[:, None], INK, c); k = (r < 0.92) * (Y < 0); c = np.where(k[:, None], GR, c); k = (np.sqrt(((X - ex) / 0.026) ** 2 + ((Z - ez) / 0.050) ** 2) < 1) * (Y < 0); c = np.where(k[:, None], INK, c); k = (np.hypot(X - ex + 0.016, Z - ez - 0.024) < 0.013) * (Y < 0); c = np.where(k[:, None], np.ones(3), c); glow = np.where((r < 1.0) * (Y < 0), 0.25, glow)
            for j in range(2): k = (np.abs(Z + 0.085 + j * 0.028 + 0.10 * (np.abs(X) - 0.14) * (0.3 - j * 0.6)) < 0.0042) * (X * q > 0.135) * (X * q < 0.24) * (Y < 0); c = np.where(k[:, None], OD * 0.7, c)
        for q in (1, -1): k = (np.abs(np.hypot(X - 0.030 * q, Z + 0.075) - 0.030) < 0.0058) * (Z < -0.080) * (Y < 0); c = np.where(k[:, None], INK * 1.6, c)
    return c, gloss, glow
