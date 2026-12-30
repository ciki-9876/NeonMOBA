"""家具和小物件。每个函数在当前位置（kit.at）摆一件；正面朝 -y。"""
import json, os, math
from kit import *
import kit
PIC = json.load(open(os.path.join(kit.HERE, "pics.json")))
INK, NAVY, NAVY2, YEL, TEAL, RED, PINK, CREAM = "1f1d2c", "2a3068", "4a56a4", "ffcf33", "2f9c98", "c8323f", "f0608c", "efe6d2"
WOOD, WOOD2, WOOD3, METAL, DARK, PLAST = "9a6540", "6f4530", "b98352", "8d92a0", "2b2a3a", "3a3a4c"
T = 0.54                                         # table height: chibi people, see players.py (seat 0.36, shoulder 0.72)
SIDE = (90, 0, 0)

# ---------------------------------------------------------------- pictures and light
def pic(key, w, h, p=(0, 0, 0), rot=0, mat="pic", col="ffffff", a=0.0, **k): flat(w, h, p, col, mat, rot, a, uv=PIC[key], **k)
def framed(key, w, h, p=(0, 0, 0), rot=0, col=WOOD2, t=0.03):
    with at(p, rot):
        box((w + 2 * t, 0.03, h + 2 * t), (0, 0.016, 0), col, "wood", b=0.008); pic(key, w, h, (0, -0.001, 0))
def poster(key, w, h, p=(0, 0, 0), rot=0, tape=True):
    with at(p, rot):
        flat(w, h, (0, -0.012, 0), "ffffff", "pic", uv=PIC[key], nx=6, ny=1, bend=lambda u, v: -0.010 * math.sin(u * 3.14 * 2 + 0.5))
        if tape:
            for s in (-1, 1): box((0.09, 0.004, 0.035), (s * w * 0.46, -0.020, h * 0.48), "e8dfb8", rot=(0, s * 38, 0), b=0.001)
def screen(key, w, h, p=(0, 0, 0), rot=0, a=0.30): pic(key, w, h, p, rot, "screen", a=a)
def lamp_glow(r, p, col="ffdf9a", a=0.8): ball(r, p, col, "glow", 12, 7, a=a)
def strip(size, p, col, a=0.55, rot=0): box(size, p, col, "glow", rot, b=min(size) * 0.45, seg=1, a=a)

# ---------------------------------------------------------------- computers
def monitor(key="s_game0", w=0.76, h=0.44, z=0.40, body=INK, curve=0.0, back=None, stand=True, thick=0.045):
    """on a table top; the picture looks to -y"""
    if stand:
        plate([(-0.15, -0.09), (0.15, -0.09), (0.12, 0.09), (-0.12, 0.09)], 0.014, (0, 0.02, 0), body, b=0.005)
        box((0.055, 0.032, z - 0.08), (0, 0.055, 0), body, b=0.01, base=True, rot=(-4, 0, 0))
    with at((0, 0, z), (-4, 0, 0)):
        if curve == 0:
            box((w, thick, h), (0, 0.022, 0), body, b=0.012, hi=0.5); box((w * 0.62, 0.035, h * 0.60), (0, 0.055, 0), PLAST, b=0.02, hi=0.4); screen(key, w - 0.035, h - 0.035, (0, -0.0012, 0.0))
            box((0.05, 0.004, 0.006), (0, -0.001, -h / 2 + 0.009), YEL, "glow", b=0, a=0.3)
        else:
            n = 10; f = lambda u: curve * (2 * u - 1) ** 2
            for i in range(n):
                u = (i + 0.5) / n; box((w / n + 0.004, thick, h), ((u - 0.5) * w, 0.022 - f(u), 0), body, b=0.003 if 0 < i < n - 1 else 0.010, seg=1, hi=0.4, rot=(0, 0, -math.degrees(math.atan(curve * 4 * (2 * u - 1) / w))))
            flat(w - 0.03, h - 0.035, (0, -0.0025, 0), "ffffff", "screen", a=0.30, uv=PIC[key], nx=14, bend=lambda u, v: -f(u)); box((w * 0.5, 0.05, h * 0.55), (0, 0.055, 0), PLAST, b=0.02, hi=0.4)
            if back: tube([(-0.12, 0.084, 0.0), (0, 0.084, 0.10), (0.12, 0.084, 0.0), (0, 0.084, -0.10)], 0.008, back, "glow", 6, 4, a=0.6, close=True)
def crt(key="s_doc"):
    box((0.34, 0.30, 0.03), (0, 0.08, 0), "b9b2a0", base=True, b=0.01)
    with at((0, 0, 0.24)):
        box((0.52, 0.12, 0.44), (0, 0.05, 0), "cfc7b2", b=0.03, hi=0.35); box((0.44, 0.16, 0.36), (0, 0.16, 0.0), "bdb59f", b=0.05); box((0.30, 0.10, 0.24), (0, 0.27, 0.0), "aaa28d", b=0.04)
        box((0.45, 0.012, 0.35), (0, -0.012, 0.015), "3a3a44", b=0.006); flat(0.40, 0.30, (0, -0.020, 0.018), "ffffff", "screen", a=0.22, uv=PIC[key], nx=6, bend=lambda u, v: -0.012 * (1 - (2 * u - 1) ** 2))
        for i in range(3): box((0.022, 0.01, 0.016), (0.10 + i * 0.035, -0.012, -0.19), "8a8470", b=0.004, seg=1)
def keyboard(p=(0, 0, 0), rot=0, w=0.40, col=INK, keys="4a4a60", glow=None):
    with at(p, rot):
        box((w, 0.145, 0.018), (0, 0, 0), col, base=True, b=0.006, seg=1)
        n = int(w / 0.036); 
        for r in range(4):
            for c in range(n):
                if r == 0 and 3 <= c <= n - 5:
                    if c == 3: box((0.034 * (n - 7), 0.026, 0.012), ((c + (n - 8) / 2 - (n - 1) / 2) * 0.036, -0.052, 0.018), keys, base=True, b=0.004, seg=1)
                    continue
                g = glow and (r in (1, 2) and c in (2, 3, 4)) ; box((0.029, 0.026, 0.012), ((c - (n - 1) / 2) * 0.036, -0.052 + r * 0.034, 0.018), glow if g else keys, "glow" if g else "m", base=True, b=0.004, seg=1, a=0.28, hi=0.5)
def mouse(p=(0, 0, 0), rot=0, col="e8e8f0", pad=None):
    with at(p, rot):
        if pad: box((0.30, 0.22, 0.006), (0, 0, 0), pad, base=True, b=0.003, seg=1)
        ball((0.030, 0.050, 0.026), (0, 0, 0.016), col, seg=10, rings=7); box((0.006, 0.02, 0.012), (0, -0.022, 0.034), DARK, b=0.002, seg=1)
def tower(p=(0, 0, 0), rot=0, c1=None, c2=None, body=INK, h=0.46):
    with at(p, rot):
        box((0.21, 0.44, h), (0, 0, 0.02), body, base=True, b=0.014, hi=0.5)
        for x in (-0.07, 0.07):
            for y in (-0.17, 0.17): box((0.03, 0.05, 0.02), (x, y, 0), DARK, base=True, b=0.004, seg=1)
        if c1:
            for i in range(2):
                z = 0.02 + h * (0.28 + 0.42 * i); lathe([(0.078, 0), (0.088, 0.006), (0.078, 0.012)], (0, -0.221, z), [c1, c2 or c1][i], "glow", 20, SIDE, 0.5); lathe([(0, 0), (0.074, 0.0)], (0, -0.2215, z), "15141f", "m", 16, SIDE); [box((0.012, 0.004, 0.06), (0.034 * math.cos(q), -0.224, z + 0.034 * math.sin(q)), "2f2e42", b=0.001, seg=1, rot=(0, -math.degrees(q) + 60, 0)) for q in [k * 2 * math.pi / 5 for k in range(5)]]
        else:
            for i in range(3): box((0.15, 0.006, 0.018), (0, -0.221, 0.02 + h * (0.86 - i * 0.10)), "4a4a5a", b=0.002, seg=1)
            box((0.03, 0.006, 0.03), (0, -0.221, 0.16), "5ad08a", "glow", b=0.004, seg=1, a=0.25)
def headset(p=(0, 0, 0), rot=0, col="e8ecf4", pad=DARK):
    with at(p, rot):
        tube([(-0.085, 0, 0.05), (-0.08, 0, 0.14), (0, 0, 0.19), (0.08, 0, 0.14), (0.085, 0, 0.05)], 0.011, col, seg=7, sub=4)
        for s in (-1, 1): lathe([(0, -0.022), (0.042, -0.022), (0.05, -0.008), (0.05, 0.012), (0.036, 0.022), (0, 0.022)], (0.092 * s, 0, 0.045), col, "m", 12, (0, 90 * s, 0)); lathe([(0.044, 0), (0.046, 0.018), (0.02, 0.024)], (0.066 * s, 0, 0.045), pad, "m", 12, (0, -90 * s, 0))
def headstand(p=(0, 0, 0), rot=0, col="e8ecf4"):
    with at(p, rot): cyl(0.055, 0.014, (0, 0, 0), INK, seg=14); box((0.018, 0.018, 0.21), (0, 0, 0.01), INK, base=True, b=0.005, seg=1); headset((0, 0, 0.045), 90, col)
def cable(pts, col="24232f", r=0.009): tube(pts, r, col, seg=5, sub=6)

# ---------------------------------------------------------------- seats
def gaming_chair(p=(0, 0, 0), rot=0, c1=TEAL, c2="26253a", sy=0.29, emblem=False):
    """looks to -y ... the back is at +y"""
    with at(p, rot):
        for i in range(5):
            q = math.radians(72 * i + 18); x, y = 0.25 * math.cos(q), 0.25 * math.sin(q); tube([(0, 0, 0.085), (x * 0.5, y * 0.5, 0.075), (x, y, 0.052)], [0.030, 0.025, 0.020], "34334a", seg=7, sub=2); ball((0.030, 0.030, 0.028), (x * 1.02, y * 1.02, 0.028), "15141f", seg=9, rings=6)
        cyl(0.030, sy - 0.10, (0, 0, 0.06), METAL, "metal", 10); cyl(0.045, 0.07, (0, 0, 0.06), "34334a", seg=10); box((0.26, 0.26, 0.03), (0, 0, sy - 0.10), "34334a", base=True, b=0.01)
        cushion((0.40, 0.46, 0.11), (0, 0, sy - 0.07), c2, base=True, puff=0.25, b=0.045)
        for s in (-1, 1):
            cushion((0.10, 0.44, 0.13), (s * 0.215, 0, sy - 0.05), c1, base=True, puff=0.2, b=0.045, rot=(0, -s * 8, 0))
            tube([(s * 0.23, 0.10, sy - 0.05), (s * 0.31, 0.09, sy + 0.02), (s * 0.31, 0.06, sy + 0.17)], 0.018, "34334a", seg=7, sub=3); box((0.075, 0.25, 0.035), (s * 0.31, 0.01, sy + 0.185), "1c1b28", b=0.014)
        with at((0, 0.225, sy + 0.02), (-11, 0, 0)):
            cushion((0.32, 0.09, 0.70), (0, 0, 0.36), c2, puff=0.22, b=0.040)
            for s in (-1, 1): cushion((0.10, 0.13, 0.50), (s * 0.195, -0.02, 0.27), c1, puff=0.2, b=0.045, rot=(0, 0, -s * 14)); cushion((0.09, 0.10, 0.22), (s * 0.15, -0.005, 0.58), c1, puff=0.2, b=0.04, rot=(0, s * 14, 0))
            cushion((0.24, 0.10, 0.12), (0, -0.045, 0.60), c1, puff=0.4, b=0.045); cushion((0.24, 0.08, 0.13), (0, -0.05, 0.15), c1, puff=0.4, b=0.035)
            for x in (-0.012, 0.012): box((0.010, 0.012, 0.36), (x * 3, -0.052, 0.36), c1, "cloth", b=0.003, seg=1)
            if emblem: flame_mark(0.17, (0, 0.056, 0.36), (0, 0, 180), YEL)
def flame_mark(h, p, rot=0, col=YEL, mat="m", a=0.0, d=0.006):
    A = [(0.02, 1.0), (0.12, 0.78), (0.30, 0.52), (0.36, 0.62), (0.52, 0.36), (0.62, 0.06), (0.60, -0.28), (0.50, -0.55), (0.28, -0.78), (0.0, -0.86), (-0.28, -0.78), (-0.50, -0.55), (-0.60, -0.25), (-0.60, 0.02), (-0.48, 0.26), (-0.34, 0.42), (-0.26, 0.20), (-0.12, 0.60)]
    B = [(0.02, 0.24), (0.24, -0.20), (0.18, -0.54), (0.0, -0.66), (-0.20, -0.54), (-0.24, -0.24), (-0.08, -0.08)]; k = h / 1.86
    with at(p, rot):
        for q, c, t in ((A, col, d), (B, "20254f" if mat == "m" else "2a2010", d * 1.6)): plate([(x * k, y * k) for x, y in q], t, (0, 0, 0), c, mat if q is A else "m", SIDE, b=0.0, a=a)
def plastic_chair(p=(0, 0, 0), rot=0, col=RED, sy=0.29):
    with at(p, rot):
        for x in (-1, 1):
            for y in (-1, 1): tube([(x * 0.17, y * 0.15, sy - 0.02), (x * 0.21, y * 0.20, 0.0)], [0.022, 0.016], col, seg=6, sub=1)
        plate([(-0.20, -0.20), (0.20, -0.20), (0.21, 0.17), (-0.21, 0.17)], 0.03, (0, 0, sy - 0.02), col, b=0.012)
        with at((0, 0.18, sy), (-10, 0, 0)):
            for x in (-0.18, 0.18): box((0.035, 0.03, 0.40), (x, 0, 0), col, base=True, b=0.01)
            for z in (0.16, 0.26, 0.37): box((0.36, 0.022, 0.065), (0, 0, z), col, b=0.01)
def stool(p=(0, 0, 0), col=TEAL, h=0.29, r=0.17, leg=METAL):
    with at(p):
        for i in range(4): q = math.radians(45 + 90 * i); tube([(r * 0.7 * math.cos(q), r * 0.7 * math.sin(q), h - 0.03), (r * 1.05 * math.cos(q), r * 1.05 * math.sin(q), 0)], 0.013, leg, "metal", 6, 1)
        lathe([(r * 0.82 * 1.0, 0.0), (r * 0.86, 0.008), (r * 0.82, 0.016)], (0, 0, h * 0.38), leg, "metal", 18); lathe([(0, 0), (r * 0.92, 0), (r, 0.022), (r * 0.98, 0.05), (r * 0.8, 0.068), (0, 0.075)], (0, 0, h - 0.045), col, "cloth", 18)
def wood_chair(p=(0, 0, 0), rot=0, col=WOOD3, sy=0.29):
    with at(p, rot):
        for x in (-0.17, 0.17): box((0.04, 0.04, sy), (x, -0.17, 0), col, "wood", base=True, b=0.008); box((0.04, 0.04, sy + 0.42), (x, 0.17, 0), col, "wood", base=True, b=0.008, rot=(-4, 0, 0))
        box((0.42, 0.42, 0.04), (0, 0, sy - 0.03), col, "wood", base=True, b=0.014); [box((0.32, 0.02, 0.06), (0, 0.20, sy + z), col, "wood", b=0.008) for z in (0.16, 0.27, 0.38)]

# ---------------------------------------------------------------- tables
def table(w, d, h=T, col=WOOD, legs="box", top=0.045, legc=None, inset=0.06):
    box((w, d, top), (0, 0, h - top), col, "wood", base=True, b=0.014, long=0); lc = legc or shade(col, 0.72)
    if legs == "box":
        for x in (-1, 1):
            for y in (-1, 1): box((0.06, 0.06, h - top), (x * (w / 2 - inset), y * (d / 2 - inset), 0), lc, "wood", base=True, b=0.008)
        for y in (-1, 1): box((w - 2 * inset, 0.03, 0.07), (0, y * (d / 2 - inset), h - top - 0.07), lc, "wood", base=True, b=0.006)
    elif legs == "panel":
        for x in (-1, 1): box((0.05, d * 0.86, h - top), (x * (w / 2 - inset), 0, 0), lc, "wood", base=True, b=0.008, long=1)
    elif legs == "steel":
        for x in (-1, 1):
            for y in (-1, 1): tube([(x * (w / 2 - inset), y * (d / 2 - inset), h - top), (x * (w / 2 - inset * 0.6), y * (d / 2 - inset * 0.6), 0)], 0.016, "5a5c6a", "metal", 7, 1)

# ---------------------------------------------------------------- small things
def can(p=(0, 0, 0), col=RED):
    lathe([(0, 0), (0.026, 0.0), (0.033, 0.010), (0.033, 0.098), (0.026, 0.110), (0, 0.108)], p, col, "metal", 12, cols=["c8ccd4", col, col, "c8ccd4", "dfe2e8"]); lathe([(0.0335, 0.035), (0.0335, 0.060)], p, CREAM, "m", 12)
def noodle(p=(0, 0, 0), open_=True):
    lathe([(0, 0), (0.050, 0.0), (0.070, 0.112)], p, CREAM, "m", 16); lathe([(0.0535, 0.018), (0.0675, 0.092)], p, "d8362c", "m", 16); lathe([(0.071, 0.108), (0.075, 0.114), (0.070, 0.118)], p, CREAM, "m", 16)
    if open_:
        lathe([(0.068, 0.098), (0, 0.100)], p, "e8b45a", "m", 16); ball((0.022, 0.022, 0.010), (p[0] + 0.02, p[1], p[2] + 0.102), "ffd23f", seg=8, rings=5)
        with at(p, 25): [tube([(x, -0.02, 0.095), (x + 0.02, 0.11, 0.21)], [0.004, 0.006], "c89a5a", seg=5, sub=1) for x in (-0.012, 0.010)]
    else: lathe([(0.072, 0.117), (0, 0.120)], p, "e8e4da", "m", 16)
def cup(p=(0, 0, 0), col="ffffff", band_=None):
    lathe([(0, 0), (0.030, 0), (0.036, 0.010), (0.038, 0.075), (0.033, 0.075), (0.031, 0.060), (0, 0.060)], p, col, "m", 12, cols=[col] * 5 + ["5a3420"]); tube([(p[0] + 0.036, p[1], p[2] + 0.06), (p[0] + 0.066, p[1], p[2] + 0.045), (p[0] + 0.036, p[1], p[2] + 0.02)], 0.006, col, seg=5, sub=4)
    if band_: lathe([(0.0375, 0.030), (0.0383, 0.050)], p, band_, "m", 12)
def paper_cup(p=(0, 0, 0), col=CREAM, band_=TEAL): lathe([(0, 0), (0.026, 0), (0.036, 0.095)], p, col, "m", 12); lathe([(0.0295, 0.03), (0.0348, 0.072)], p, band_, "m", 12); lathe([(0.039, 0.094), (0.039, 0.104), (0.026, 0.110), (0, 0.108)], p, "ffffff", "m", 12)
def bottle(p=(0, 0, 0), col="4aa8e8", cap_="ffffff", h=0.21): k = h / 0.21; lathe([(0, 0), (0.028, 0), (0.032, 0.012), (0.032, 0.125 * k), (0.026, 0.150 * k), (0.012, 0.178 * k), (0.012, 0.192 * k)], p, col, "m", 12); lathe([(0.015, 0.186 * k), (0.015, 0.208 * k), (0, 0.210 * k)], p, cap_, "m", 10); lathe([(0.0328, 0.050 * k), (0.0328, 0.095 * k)], p, CREAM, "m", 12)
def chips(k, p=(0, 0, 0), rot=0, s=1.0):
    with at(p, rot, s):
        for q in (-1, 1): flat(0.15, 0.19, (0, 0, 0.095), "ffffff", "pic", (0, 0, 0 if q < 0 else 180), uv=PIC[f"pack{k}"], nx=6, ny=6, bend=lambda u, v: -0.040 * max(0.0, (math.sin(u * math.pi) * math.sin(v * math.pi))) ** 0.6)
def book(p=(0, 0, 0), rot=0, col="c8483f", s=(0.15, 0.20, 0.028)): 
    with at(p, rot): box(s, (0, 0, 0), col, base=True, b=0.004, seg=1); box((s[0] - 0.012, s[1] - 0.004, s[2] - 0.010), (0.010, 0, 0.005), "f4efe2", base=True, b=0.001, seg=1)
def papers(p=(0, 0, 0), rot=0, n=3):
    with at(p, rot):
        for i in range(n): box((0.17, 0.23, 0.004), (0.01 * i, 0.012 * i, 0.004 * i), ["f6f4ee", "ffffff", "eef2f6"][i % 3], base=True, b=0.001, seg=1, rot=(0, 0, -6 + i * 7))
        for k in range(4): box((0.10 if k else 0.06, 0.010, 0.001), (0.008 * n, 0.06 - k * 0.03, 0.004 * n + 0.0005), "8a92a8", b=0, rot=(0, 0, -6 + (n - 1) * 7))
def notebook(p=(0, 0, 0), rot=0, col=YEL):
    with at(p, rot): box((0.16, 0.21, 0.022), (0, 0, 0), col, base=True, b=0.006, hi=0.5); [tube([(-0.085, y, 0.004), (-0.092, y, 0.020), (-0.070, y, 0.026)], 0.004, "d8dce4", "metal", 5, 2) for y in (-0.07, -0.035, 0.0, 0.035, 0.07)]; flame_mark(0.09, (0.008, -0.004, 0.0222), (-90, 0, 0), "3a2f10", d=0.002)
def phone_stand(p=(0, 0, 0), rot=0):
    with at(p, rot):
        box((0.10, 0.10, 0.016), (0, 0.01, 0), YEL, base=True, b=0.006); box((0.05, 0.012, 0.09), (0, 0.040, 0.012), YEL, base=True, b=0.004, rot=(-14, 0, 0))
        with at((0, 0.012, 0.115), (-14, 0, 0)): box((0.108, 0.014, 0.205), (0, 0, 0), "14131e", b=0.012, hi=0.5); flat(0.096, 0.190, (0, -0.0078, 0), "3a56d8", "glow", a=0.22); [flat(0.022, 0.022, (-0.028 + (i % 3) * 0.028, -0.0086, 0.05 - (i // 3) * 0.032), c, "glow", a=0.30) for i, c in enumerate(["ff6f7e", "ffd23f", "6fe39a", "5ad8ff", "c77bff", "ffffff"])]
def carton(s, p=(0, 0, 0), rot=0, col="b98a56", open_=False):
    with at(p, rot):
        box(s, (0, 0, 0), col, base=True, b=0.006, seg=1, hi=0.35)
        if open_: [box((s[0] * 0.96, s[1] * 0.42, 0.008), (0, q * s[1] * 0.66, s[2] + 0.04), shade(col, 1.12), b=0.002, seg=1, rot=(q * 28, 0, 0)) for q in (-1, 1)]; box((s[0] * 0.9, s[1] * 0.9, 0.004), (0, 0, s[2]), "5a4028", b=0)
        else: box((s[0] + 0.002, 0.05, 0.002), (0, 0, s[2]), "d8b684", b=0, base=True); box((0.05, 0.002, s[2] * 0.4), (0, -s[1] / 2 - 0.001, s[2] * 0.8), "d8b684", b=0)
def plant(p=(0, 0, 0), h=0.9, pot="d8d2c4", kind="palm", seed=1):
    r = random.Random(seed); k = h / 0.9
    with at(p, r.random() * 360):
        ph = 0.24 * k; lathe([(0, 0), (0.105 * k, 0), (0.115 * k, 0.012), (0.140 * k, ph - 0.03), (0.150 * k, ph - 0.03), (0.152 * k, ph), (0.132 * k, ph), (0.128 * k, ph - 0.03), (0, ph - 0.03)], (0, 0, 0), pot, "m", 18, cols=[pot] * 7 + ["3a2a22"])
        if kind == "palm":
            for i in range(13):
                q = i * 2.4 + r.random() * 0.4; L = (0.42 + 0.18 * r.random()) * k; up = 0.50 * k + r.random() * 0.12 * k; dx, dy = math.cos(q), math.sin(q); n = 7; v, f = [], []; w0 = 0.075 * k
                for j in range(n):
                    t = j / (n - 1); x = L * t; z = ph + up * (t ** 0.6) - 0.42 * k * t ** 2.4; w = w0 * math.sin(math.pi * min(1, 0.12 + t * 0.88)) ** 0.8
                    v += [(dx * x - dy * w, dy * x + dx * w, z), (dx * x, dy * x, z - 0.018 * k), (dx * x + dy * w, dy * x - dx * w, z)]
                for j in range(n - 1): a_ = 3 * j; f += [(a_, a_ + 1, a_ + 4, a_ + 3), (a_ + 1, a_ + 2, a_ + 5, a_ + 4)]
                v2 = v + [(x, y, z - 0.004) for x, y, z in v]; f2 = f + [tuple(reversed([a_ + 3 * n for a_ in t])) for t in f]; kit._emit(v2, f2, vary(mixc("2f8a4a", "6fbf4a", r.random()), 0.1), "leaf")
        else:                                                   # a round bush of leaves
            for i in range(46):
                q = i * 2.399; u = 1 - 1.55 * (i + 0.5) / 46; s = math.sqrt(max(0, 1 - u * u)); R = 0.23 * k; c = Vector((math.cos(q) * s * R, math.sin(q) * s * R, ph + 0.22 * k + u * R * 0.95)); d = Vector((math.cos(q) * s, math.sin(q) * s, u + 0.35)).normalized(); e = Euler((math.atan2(math.hypot(d.x, d.y), d.z), 0, math.atan2(d.y, d.x) + math.pi / 2)); l = 0.085 * k
                kit._emit([(0, -l, 0), (0.55 * l, 0, 0.18 * l), (0, 1.1 * l, 0), (-0.55 * l, 0, 0.18 * l), (0, -l, -.01), (0.55 * l, 0, 0.18 * l - .01), (0, 1.1 * l, -.01), (-0.55 * l, 0, 0.18 * l - .01)], [(0, 1, 2), (0, 2, 3), (6, 5, 4), (7, 6, 4)], vary(mixc("2a7a48", "7cc04e", r.random() ** 1.4), 0.08), "m", p=tuple(c), rot=tuple(math.degrees(x) for x in e), smooth=False)
def lucky_cat(p=(0, 0, 0), rot=0, s=1.0):
    with at(p, rot, s):
        w = "fbf6ea"; ball((0.075, 0.062, 0.080), (0, 0, 0.075), w); ball((0.070, 0.060, 0.058), (0, -0.004, 0.185), w)
        for q in (-1, 1): lathe([(0.026, 0), (0, 0.045)], (q * 0.042, 0, 0.225), w, "m", 4, (0, q * 14, 45)); lathe([(0.013, 0.008), (0, 0.032)], (q * 0.041, -0.010, 0.226), "e8606a", "m", 4, (0, q * 14, 45)); ball((0.008, 0.004, 0.010), (q * 0.024, -0.060, 0.192), INK, seg=8, rings=5); ball((0.022, 0.030, 0.016), (q * 0.036, -0.045, 0.014), w, seg=8, rings=6)
        ball((0.007, 0.005, 0.005), (0, -0.064, 0.178), "e8606a", seg=6, rings=4); lathe([(0.060, 0.128), (0.064, 0.136), (0.058, 0.144)], (0, 0, 0), RED, "m", 14); ball(0.014, (0, -0.062, 0.128), YEL, "metal", 8, 6); tube([(0.060, 0, 0.12), (0.095, -0.01, 0.18), (0.085, -0.02, 0.255)], [0.022, 0.020, 0.022], w, seg=8, sub=4); lathe([(0, 0), (0.034, 0), (0.034, 0.008), (0, 0.008)], (-0.02, -0.066, 0.070), YEL, "metal", 14, SIDE)
def trophy(p=(0, 0, 0), h=0.26, col="ffc83a"):
    k = h / 0.26
    with at(p, 0, k):
        cyl(0.050, 0.035, (0, 0, 0), "2a2438", seg=14); lathe([(0.030, 0.035), (0.012, 0.060), (0.012, 0.095), (0.045, 0.130), (0.068, 0.190), (0.070, 0.240), (0.063, 0.240), (0.040, 0.150), (0, 0.140)], (0, 0, 0), col, "metal", 18)
        for q in (-1, 1): tube([(q * 0.066, 0, 0.225), (q * 0.108, 0, 0.215), (q * 0.100, 0, 0.165), (q * 0.050, 0, 0.145)], 0.007, col, "metal", 6, 4)
def pendant(p, ztop, col=YEL, r=0.20, a=1.0):
    """hangs with its rim at p"""
    with at(p):
        tube([(0, 0, 0.18), (0, 0, ztop - p[2])], 0.007, "15141f", seg=5, sub=1); lathe([(0.030, 0.19), (0.045, 0.16), (r * 0.62, 0.105), (r * 0.95, 0.02), (r, 0.0), (r * 0.93, 0.004), (r * 0.6, 0.090), (0.03, 0.14)][::-1], (0, 0, 0), col, "m", 26); lamp_glow(0.052, (0, 0, 0.035), a=a)
def neon_text(t, size, p, col, a=1.0, d=0.03): words(t, size, p, col, "glow", d, a=a)
