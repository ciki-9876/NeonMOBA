"""四个设施，各 0–3 级。每级是一整块：自己的地面、家具和灯。"""
from room import *
import random as _r
from room import PATCH, planks, inside, shelf
ORDER = ["gym", "lounge", "data", "studio"]
SY = "c08c3c"                                   # the club yellow on furniture: calmer than the yellow of the interface
LAMPS = {}                                       # (zone, level) -> [(kind, place, turn, energy, colour, {size})]
def lamp(z, lv, kind, p, rot, e, c, **k): LAMPS.setdefault((z, lv), []).append((kind, p, rot, e, c, k))

# ============================================================ more furniture
def carpet(z, c1, c2, inset=0.10, border=None, tile=0.5):
    x0, x1, y0, y1 = PATCH[z]; planks(inside(z)); x0 += inset; x1 -= inset; y0 += inset; y1 -= inset
    if border: box((x1 - x0, y1 - y0, 0.012), ((x0 + x1) / 2, (y0 + y1) / 2, 0), border, "cloth", base=True, b=0.005, seg=1); x0 += 0.07; x1 -= 0.07; y0 += 0.07; y1 -= 0.07
    nx, ny = max(1, round((x1 - x0) / tile)), max(1, round((y1 - y0) / tile)); r = _r.Random(5)
    for i in range(nx):
        for j in range(ny): box(((x1 - x0) / nx - 0.004, (y1 - y0) / ny - 0.004, 0.018), (x0 + (i + 0.5) * (x1 - x0) / nx, y0 + (j + 0.5) * (y1 - y0) / ny, 0), np.clip(mixc(c1, c2, ((i + j) % 2) * 0.7 + r.random() * 0.3), 0, 1), "cloth", base=True, b=0.004, seg=1, hi=0.15)
def sofa(p, rot, col, w=1.9, seats=3, col2=None, legs=WOOD2):
    with at(p, rot):
        for x in (-1, 1):
            for y in (-0.26, 0.28): cyl(0.024, 0.06, (x * (w / 2 - 0.12), y, 0), legs, "wood", 8, r2=0.03)
        cushion((w, 0.74, 0.15), (0, 0.02, 0.05), shade(col, 0.82), base=True, puff=0.05, b=0.06); s = (w - 0.40) / seats
        for i in range(seats):
            x = -w / 2 + 0.20 + (i + 0.5) * s; cushion((s - 0.012, 0.58, 0.16), (x, -0.06, 0.17), col, base=True, puff=0.42, b=0.055); cushion((s - 0.02, 0.17, 0.42), (x, 0.25, 0.28), col2 or col, base=True, puff=0.55, b=0.07, rot=(-10, 0, 0))
        cushion((w - 0.1, 0.18, 0.62), (0, 0.36, 0.07), shade(col, 0.86), base=True, puff=0.1, b=0.07, rot=(-7, 0, 0))
        for q in (-1, 1): cushion((0.21, 0.76, 0.36), (q * (w / 2 - 0.09), 0.01, 0.07), shade(col, 0.94), base=True, puff=0.25, b=0.085)
def armchair(p, rot, col): sofa(p, rot, col, 0.96, 1)
def pillow(p, rot, col, s=0.30): cushion((s, 0.12, s), p, col, rot=rot, puff=0.9, b=0.05)
def beanbag(p, col, rot=0):
    """a sack one sits into: hollow in front, a back behind; looks to -y"""
    n, m = 30, 16; v = []
    for i in range(m + 1):
        t = math.pi * i / m
        for j in range(n):
            q = 2 * math.pi * j / n; x, y, z = math.sin(t) * math.cos(q), math.sin(t) * math.sin(q), -math.cos(t)
            X, Y, Z = 0.40 * x, 0.43 * y, 0.235 + 0.235 * z
            up = max(0.0, min(1.0, (y + 0.05) / 0.75)); up = up * up * (3 - 2 * up); Z += 0.23 * up * max(0.0, z + 0.25) / 1.25; Y += 0.05 * up * max(0.0, z)
            Z -= 0.125 * math.exp(-((X / 0.20) ** 2 + ((Y + 0.09) / 0.19) ** 2)) * max(0.0, z); Z = max(Z, 0.012 * (1 - 0.0)) if z < 0 else Z
            k = 1 + 0.012 * math.sin(q * 7 + 2 * z); v.append((X * k, Y * k, Z))
    f = [(i * n + j, i * n + (j + 1) % n, (i + 1) * n + (j + 1) % n, (i + 1) * n + j) for i in range(m) for j in range(n)]
    with at(p, rot): kit._emit(v, f, col, "cloth")
def pouf(p, col): lathe([(0, 0), (0.22, 0), (0.26, 0.05), (0.27, 0.15), (0.25, 0.25), (0.18, 0.29), (0, 0.30)], p, col, "cloth", 20); lathe([(0.272, 0.13), (0.276, 0.15), (0.272, 0.17)], p, shade(col, 0.7), "cloth", 20)
def floor_lamp(p, col=CREAM, h=1.45, a=0.9):
    with at(p): cyl(0.14, 0.025, (0, 0, 0), INK, "metal", 20); tube([(0, 0, 0.02), (0, 0, h - 0.2)], 0.012, INK, seg=7, sub=1); lathe([(0.20, h - 0.30), (0.13, h)], (0, 0, 0), col, "shade", 24, a=a); lathe([(0.194, h - 0.30), (0.126, h)][::-1], (0, 0, 0), "fff2cc", "shade", 24, a=a); lamp_glow(0.05, (0, 0, h - 0.18), "fff0c0", 1.0)
def desk_lamp(p, rot=0, col=YEL):
    with at(p, rot): cyl(0.06, 0.018, (0, 0, 0), col, seg=16); tube([(0, 0, 0.015), (0.0, 0.05, 0.20), (0, -0.05, 0.34)], 0.008, col, seg=6, sub=3); lathe([(0.022, 0.05), (0.030, 0.045), (0.075, -0.03)][::-1], (0, -0.08, 0.33), col, "m", 16, (28, 0, 0)); lamp_glow(0.026, (0, -0.086, 0.315), "fff0c0", 0.9)
def fan(p, rot=0, col="6aa8a0"):
    with at(p, rot):
        cyl(0.17, 0.035, (0, 0, 0), col, seg=20); tube([(0, 0, 0.03), (0, 0, 0.82)], 0.016, "d8dade", "metal", 8, 1); ball((0.07, 0.09, 0.07), (0, 0.05, 0.92), col)
        for r_ in (0.24, 0.16, 0.08): tube([(r_ * math.cos(k * math.pi / 6), -0.055 + (0.24 - r_) * -0.12, 0.92 + r_ * math.sin(k * math.pi / 6)) for k in range(12)], 0.005, "d8dade", "metal", 5, 2, close=True)
        for k in range(12): q = k * math.pi / 6; tube([(0.03 * math.cos(q), -0.085, 0.92 + 0.03 * math.sin(q)), (0.24 * math.cos(q), -0.055, 0.92 + 0.24 * math.sin(q)), (0.24 * math.cos(q), 0.0, 0.92 + 0.24 * math.sin(q))], 0.0035, "d8dade", "metal", 4, 1)
        for k in range(3): q = k * 120; box((0.19, 0.008, 0.10), (0.10 * math.cos(math.radians(q)), -0.03, 0.92 + 0.10 * math.sin(math.radians(q))), "a8d8d0", b=0.003, seg=1, rot=(18, -q, 0))
def whiteboard(key, p, rot=0, w=1.30, h=0.86, z=0.62, wheels=True):
    with at(p, rot):
        for x in (-w / 2 + 0.05, w / 2 - 0.05):
            box((0.04, 0.04, z + h - 0.05), (x, 0.03, 0.05), "9a9eac", "metal", base=True, b=0.008, seg=1); box((0.045, 0.46, 0.04), (x, 0.03, 0.045), "9a9eac", "metal", base=True, b=0.008, seg=1)
            if wheels: [ball(0.026, (x, y, 0.026), INK, seg=9, rings=6) for y in (-0.17, 0.23)]
        box((w, 0.035, h), (0, 0.0, z + h / 2), "aeb4c0", "metal", b=0.010); pic(key, w - 0.07, h - 0.07, (0, -0.0185, z + h / 2)); box((w * 0.6, 0.07, 0.018), (0, -0.045, z - 0.005), "9a9eac", "metal", b=0.004, seg=1)
        for i, c in enumerate(("d43a48", "2a3550", "2f74c8")): box((0.10, 0.018, 0.018), (-0.18 + i * 0.13, -0.05, z + 0.010), c, b=0.005, seg=1)
        box((0.10, 0.04, 0.03), (0.26, -0.05, z + 0.012), "3a3a4c", b=0.005, seg=1)
def flagpole(p, rot=0, h=1.75):
    fold = lambda u, v: 0.024 * math.sin(u * 7 + v * 2) * (1.2 - v)
    with at(p, rot):
        cyl(0.17, 0.04, (0, 0, 0), INK, "metal", 20); tube([(0, 0, 0.03), (0, 0, h)], 0.014, "c8ccd4", "metal", 8, 1); ball(0.028, (0, 0, h), YEL, "metal", 10, 7); tube([(0, -0.02, h - 0.08), (0.60, -0.02, h - 0.08)], 0.009, "c8ccd4", "metal", 6, 1)
        flat(0.56, 0.86, (0.31, -0.026, h - 0.52), "ffffff", "pic", uv=PIC["flag"], nx=12, ny=4, bend=fold); flat(0.56, 0.86, (0.31, -0.014, h - 0.52), "ffffff", "pic", (0, 0, 180), uv=PIC["flag"], nx=12, ny=4, bend=lambda u, v: -fold(1 - u, v))
def rack(p, rot=0, h=1.72, seed=1, lit=("38e0c8", "5aa8ff", "ffd23f")):
    r = _r.Random(seed)
    with at(p, rot):
        box((0.56, 0.62, h), (0, 0, 0), "4a5280", base=True, b=0.02, hi=0.8); box((0.48, 0.01, h - 0.12), (0, -0.312, 0.06), "1c1e30", base=True, b=0); [box((0.44, 0.05, 0.006), (0, y_, h), "2c3154", base=True, b=0) for y_ in (-0.20, -0.10, 0.0, 0.10, 0.20)]; [strip((0.012, 0.012, h - 0.10), (s * 0.262, -0.316, h / 2), "38e0c8", 0.5) for s in (-1, 1)]
        n = int((h - 0.2) / 0.105)
        for i in range(n):
            z = 0.12 + i * 0.105; box((0.45, 0.02, 0.085), (0, -0.318, z), "464b72", base=True, b=0.005, seg=1, hi=0.5)
            for k in range(6): box((0.018, 0.004, 0.012), (-0.19 + k * 0.028, -0.330, z + 0.043), lit[r.randrange(3)] if r.random() < 0.75 else "2a2c40", "blink", b=0, a=0.22 + 0.2 * r.random())
            [box((0.004, 0.004, 0.05), (0.02 + k * 0.022, -0.329, z + 0.043), "191a28", b=0) for k in range(8)]
        for s in (-1, 1): strip((0.012, 0.012, h - 0.16), (s * 0.262, -0.312, h / 2), lit[0], 0.55)
def tripod(p, rot=0, h=1.05, kind="cam"):
    with at(p, rot):
        for i in range(3): q = math.radians(90 + 120 * i); tube([(0, 0, h - 0.18), (0.28 * math.cos(q), 0.28 * math.sin(q), 0.0)], [0.018, 0.011], "2c2c3a", "metal", 7, 1)
        cyl(0.030, 0.20, (0, 0, h - 0.20), "2c2c3a", "metal", 10)
        if kind == "cam": box((0.17, 0.26, 0.16), (0, 0, h), INK, base=True, b=0.022, hi=0.5); cyl(0.060, 0.14, (0, -0.12, h + 0.08), "34344a", "metal", 18, (90, 0, 0)); lathe([(0, 0), (0.046, 0.0)], (0, -0.2605, h + 0.08), "3a5ac8", "metal", 16, SIDE); box((0.018, 0.10, 0.03), (0, 0.0, h + 0.19), INK, b=0.005, seg=1); box((0.012, 0.006, 0.012), (0.06, -0.131, h + 0.135), "ff4a5a", "glow", b=0, a=0.6)
def ring_light(p, rot=0, h=1.25, r=0.22, a=0.95):
    with at(p, rot):
        for i in range(3): q = math.radians(30 + 120 * i); tube([(0, 0, 0.30), (0.24 * math.cos(q), 0.24 * math.sin(q), 0.0)], 0.010, INK, seg=6, sub=1)
        tube([(0, 0, 0.12), (0, 0, h - r)], 0.012, INK, seg=7, sub=1); tube([(r * math.cos(k * math.pi / 8), 0, h + r * math.sin(k * math.pi / 8)) for k in range(16)], 0.030, "fff4ea", "glow", 10, 2, a=a, close=True); tube([(r * math.cos(k * math.pi / 8), 0.022, h + r * math.sin(k * math.pi / 8)) for k in range(16)], 0.030, "e8e8f0", "m", 8, 2, close=True); box((0.09, 0.014, 0.17), (0, 0, h), INK, b=0.008)
def softbox(p, rot=0, h=1.55, a=0.55):
    with at(p, rot):
        for i in range(3): q = math.radians(90 + 120 * i); tube([(0, 0, 0.34), (0.26 * math.cos(q), 0.26 * math.sin(q), 0.0)], 0.011, INK, seg=6, sub=1)
        tube([(0, 0, 0.12), (0, 0, h)], 0.013, INK, seg=7, sub=1)
        with at((0, 0, h), (14, 0, 0)): kit._emit([(-0.30, -0.14, -0.22), (0.30, -0.14, -0.22), (0.30, -0.14, 0.22), (-0.30, -0.14, 0.22), (-0.06, 0.12, -0.05), (0.06, 0.12, -0.05), (0.06, 0.12, 0.05), (-0.06, 0.12, 0.05)], [(1, 0, 4, 5), (2, 1, 5, 6), (3, 2, 6, 7), (0, 3, 7, 4), (4, 7, 6, 5)], "5c628a", "cloth", smooth=False); [tube([a_, b_], 0.006, "646a90", seg=5, sub=1) for a_, b_ in (((0.30, -0.14, 0.22), (0.06, 0.12, 0.05)), ((-0.30, -0.14, 0.22), (-0.06, 0.12, 0.05)), ((0.30, -0.14, -0.22), (0.06, 0.12, -0.05)), ((-0.30, -0.14, -0.22), (-0.06, 0.12, -0.05)))]; [box(s_, q_, "fff6ea", "glow", b=0, a=a * 0.22) for s_, q_ in (((0.64, 0.006, 0.012), (0, -0.150, 0.234)), ((0.64, 0.006, 0.012), (0, -0.150, -0.234)), ((0.012, 0.006, 0.48), (0.314, -0.150, 0)), ((0.012, 0.006, 0.48), (-0.314, -0.150, 0)))]; flat(0.60, 0.44, (0, -0.143, 0), "fff6ea", "glow", a=a); [box(s_, q_, "2c2c3a", b=0.004, seg=1) for s_, q_ in (((0.62, 0.02, 0.02), (0, -0.142, 0.22)), ((0.62, 0.02, 0.02), (0, -0.142, -0.22)), ((0.02, 0.02, 0.46), (0.30, -0.142, 0)), ((0.02, 0.02, 0.46), (-0.30, -0.142, 0)))]
def mic_arm(p, rot=0, col=PINK):
    with at(p, rot): cyl(0.03, 0.04, (0, 0, 0), INK, seg=12); tube([(0, 0, 0.03), (0.02, 0.0, 0.24)], 0.011, INK, seg=7, sub=1); tube([(0.02, 0, 0.24), (0.26, 0.0, 0.36)], 0.010, INK, seg=7, sub=1); tube([(0.26, 0, 0.36), (0.31, 0, 0.28)], 0.009, INK, seg=6, sub=1); cyl(0.034, 0.12, (0.315, 0, 0.17), "3a3a4c", "metal", 14, b=0.012); lathe([(0.0355, 0.20), (0.0355, 0.215)], (0.315, 0, 0), col, "m", 14)
def foam(x0, x1, z0, z1, y, c=("3a3558", "4a4470"), rot=0, s=0.30):
    nx, nz = int((x1 - x0) / s), int((z1 - z0) / s)
    for i in range(nx):
        for j in range(nz):
            col = c[(i + j) % 2]; X, Z = x0 + (i + 0.5) * s, z0 + (j + 0.5) * s; box((s - 0.01, 0.03, s - 0.01), (X, y - 0.015, Z), shade(col, 0.8), b=0.004, seg=1)
            for k in range(4):
                o = -s / 2 + (k + 0.5) * s / 4
                with at((X, y - 0.03, Z), (0, 90 if (i + j) % 2 else 0, 0)): kit._emit([(o - s / 8 + .004, 0, -s / 2 + .008), (o + s / 8 - .004, 0, -s / 2 + .008), (o, -0.045, -s / 2 + .008), (o - s / 8 + .004, 0, s / 2 - .008), (o + s / 8 - .004, 0, s / 2 - .008), (o, -0.045, s / 2 - .008)], [(0, 2, 5, 3), (2, 1, 4, 5), (0, 1, 2), (3, 5, 4)], col, "m", smooth=False)
def glass_wall(a, b, h=1.10, low=0.26, col="8fb0c8", low_col="3f6484", posts=2, a_=0.0):
    """from a to b (x, y): a low solid part, one big pane with two slanting gleams, a slim rail"""
    A, B = Vector((*a, 0)), Vector((*b, 0)); L = (B - A).length; q = math.degrees(math.atan2(B.y - A.y, B.x - A.x))
    with at(tuple((A + B) / 2), q):
        box((L, 0.08, low), (0, 0, 0), low_col, base=True, b=0.012); box((L + 0.01, 0.045, 0.022), (0, 0, h), col, base=True, b=0.008, seg=1, hi=0.6)
        for x in (-L / 2 + 0.015, L / 2 - 0.015): box((0.03, 0.04, h - low), (x, 0, low), col, base=True, b=0.006, seg=1, hi=0.5, long=2)
        for y in (0.010, -0.010): flat(L - 0.03, h - low, (0, y, (h + low) / 2 + 0.01), "9fd4f4", "glass", 0 if y < 0 else 180)
        H_ = (h - low) * 0.80
        for x, w in ((-L * 0.22, 0.10), (-L * 0.22 + 0.17, 0.035)):
            for s_ in (1, -1): kit._emit([(x - w / 2 - 0.10, 0.0, low + 0.08), (x + w / 2 - 0.10, 0.0, low + 0.08), (x + w / 2 + 0.16, 0.0, low + 0.08 + H_), (x - w / 2 + 0.16, 0.0, low + 0.08 + H_)], [(0, 1, 2, 3) if s_ > 0 else (3, 2, 1, 0)], "eaf6ff", "glass", p=(0, -0.016 * s_, 0), smooth=False)
def swivel(p, rot=0, col="4a6a8a", sy=0.29):
    with at(p, rot):
        for i in range(5): q = math.radians(72 * i + 18); tube([(0, 0, 0.07), (0.22 * math.cos(q), 0.22 * math.sin(q), 0.045)], [0.022, 0.015], "b8bcc8", "metal", 7, 1); ball(0.024, (0.225 * math.cos(q), 0.225 * math.sin(q), 0.024), INK, seg=8, rings=6)
        cyl(0.026, sy - 0.08, (0, 0, 0.05), "b8bcc8", "metal", 10); cushion((0.44, 0.44, 0.09), (0, 0, sy - 0.05), col, base=True, puff=0.3, b=0.04); cushion((0.40, 0.07, 0.36), (0, 0.23, sy + 0.12), col, base=True, puff=0.3, b=0.035, rot=(-9, 0, 0)); box((0.05, 0.03, 0.2), (0, 0.26, sy), INK, base=True, b=0.008, seg=1)
def mug_tray(p): box((0.34, 0.24, 0.015), p, WOOD2, "wood", base=True, b=0.006); [cup((p[0] + x, p[1] + y, p[2] + 0.015), c, b_) for x, y, c, b_ in ((-0.08, 0.03, "ffffff", RED), (0.07, -0.02, "f4e8d0", TEAL))]
def power_strip(p, rot=0): 
    with at(p, rot): box((0.34, 0.07, 0.04), (0, 0, 0), "e8e6de", base=True, b=0.008); [box((0.03, 0.03, 0.03), (-0.12 + i * 0.06, 0, 0.04), INK, base=True, b=0.004, seg=1) for i in range(4)]; box((0.018, 0.018, 0.008), (0.14, 0, 0.04), "ff4a5a", "glow", base=True, b=0, a=0.35)
def bin_(p, col="5a6a7a"): lathe([(0, 0.01), (0.10, 0), (0.13, 0.30), (0.122, 0.30), (0.10, 0.04), (0, 0.04)], p, col, "m", 16)

# ============================================================ 训练室
SX, NY, FY, CY = 0.85, -1.44, 0.68, -0.40               # seats: x = +-SX; y of the near and of the far pair; middle of the table
def gym(lv):
    if lv == 0:
        planks(inside("gym"))
        with at((-0.86, CY + 0.02, 0), 1.5): table(1.66, 1.42, T, "b58a58", "steel", 0.035)
        with at((0.86, CY - 0.03, 0), -2.0): table(1.66, 1.36, T - 0.02, "d6d2c6", "steel", 0.035, "8a8c98")
        for (x, y, r), k in (((-SX, -0.62, 3), 0), ((SX, -0.60, -4), 1), ((-SX, -0.18, 184), 2), ((SX, -0.20, 176), 3)):
            z = T if x < 0 else T - 0.02
            with at((x, y, z), r):
                if k in (1, 2): crt(["", "s_game1", "s_doc"][k])
                else: monitor(["s_desk", "", "", "s_game3"][k], 0.60, 0.38, 0.34, "2f2f3a")
        keyboard((-SX, -1.01, T), 2, 0.40, "d8d2c0", "f0ece0"); keyboard((SX, -1.03, T - 0.02), -3, 0.40, INK); keyboard((-SX, 0.24, T), 178, 0.40, INK); keyboard((SX, 0.175, T - 0.02), 183, 0.40, "d8d2c0", "f0ece0")
        for x, y, q in ((-0.53, -1.00, 0), (1.17, -1.02, 0), (-1.17, 0.24, 180), (0.53, 0.17, 180)): mouse((x, y, T if x < 0 else T - 0.02), q, "d8d2c0" if x > 0 else "2b2a3a", "8a4a4a" if x < 0 else None)
        plastic_chair((-SX, NY, 0), 180, "c8433f"); wood_chair((SX, NY - 0.02, 0), 176); plastic_chair((-SX, FY, 0), 4, "3f78b8"); stool((SX, FY, 0), "8a5a3a", 0.29, 0.18, WOOD2)
        for i, (x, y) in enumerate(((-1.42, -0.9), (1.45, -0.7), (-1.40, 0.2), (1.42, 0.16))): tower((x, y, 0), 0 if y < 0 else 180, None, body=["cfc7b2", INK, INK, "cfc7b2"][i], h=0.40)
        for a in range(5): cable([(-0.7 + a * 0.35, -0.36, T - 0.03), (-0.75 + a * 0.36, -0.30 + 0.05 * (a % 2), 0.25), (-0.4 + a * 0.2, -0.34, 0.012), (0.2 + a * 0.05, -0.55 - 0.1 * a, 0.012), (0.35, -0.48, 0.03)])
        cable([(0.30, -0.50, 0.02), (1.2, -0.2, 0.011), (1.9, 0.5, 0.011), (1.75, 1.2, 0.011), (2.5, 1.70, 0.011)], r=0.012); power_strip((0.36, -0.50, 0), 20); [box((0.16, 0.05, 0.004), (x, y, 0.016), "d8b45a", b=0, rot=(0, 0, r)) for x, y, r in ((1.55, 0.1, 40), (1.86, 0.85, -70))]
        noodle((-0.08, -0.95, T)); can((0.10, -0.84, T - 0.02), RED); chips(0, (0.05, 0.05, T - 0.02), 160); papers((-0.12, 0.02, T), 60, 2); book((-1.50, -1.06, 0), 0, "3f7ab0", (0.18, 0.18, 0.03)); book((-1.50, -1.06, 0.03), 8, "c8483f", (0.17, 0.18, 0.03))
        carton((0.50, 0.40, 0.34), (-2.25, 1.20, 0), 12, open_=True); [cable([(-2.25 + 0.09 * math.cos(q * 0.9 + i) * (1.4 if q % 2 else 1.0) + 0.05 * (i - 1), 1.20 + 0.07 * math.sin(q * 0.9 + i), 0.20 + 0.025 * i + 0.012 * (q % 3)) for q in range(9)], ["24232f", "c8c4b8", "3f6ab8"][i]) for i in range(3)]
        fan((-2.30, 0.30, 0), 60); whiteboard("wb_team", (1.70, 1.38, 0), -4, 1.10, 0.76, 0.60, False)
        lamp("gym", 0, "POINT", (0, CY, 1.9), (0, 0, 0), 24, "ffd9a0", shadow_soft_size=0.4); lamp("gym", 0, "SPOT", (0, CY - 0.10, 2.62), (0, 0, 0), 150, "ffdca4", spot_size=1.75, spot_blend=0.75, shadow_soft_size=0.30)
        return
    base = 0.0
    if lv == 1: carpet("gym", "3b3d58", "44476a", 0.18, SY)
    elif lv == 2:
        planks(inside("gym")); box((5.10, 3.95, 0.014), (0, -0.38, 0), "20254f", "cloth", base=True, b=0.006, seg=1); ground(5.0, 3.85, (0, -0.38, 0.0155), "ffffff", "pic", uv=PIC["rug"])
    else:
        base = 0.12; planks(inside("gym")); poly = [(-2.55, -2.10), (-2.25, -2.40), (2.25, -2.40), (2.55, -2.10), (2.55, 1.35), (2.25, 1.65), (-2.25, 1.65), (-2.55, 1.35)]
        plate(poly, 0.085, (0, 0, 0), "1c2654", b=0.0); plate([(x * 0.985, (y + 0.375) * 0.985 - 0.375) for x, y in poly], 0.022, (0, 0, 0.098), "26336e", "m", b=0.008, hi=0.6); n = len(poly)
        for i in range(n): a, b = poly[i], poly[(i + 1) % n]; L = math.hypot(b[0] - a[0], b[1] - a[1]); strip((L, 0.018, 0.016), ((a[0] + b[0]) / 2, (a[1] + b[1]) / 2, 0.092), SY, 0.8, (0, 0, math.degrees(math.atan2(b[1] - a[1], b[0] - a[0]))))
        for i in range(8):
            for j in range(6): box((0.585, 0.585, 0.004), (-2.10 + i * 0.60, -1.875 + j * 0.60, 0.120), vary("3a4c94" if (i + j) % 2 else "324286", .04), "cloth", base=True, b=0.0)
        flame_mark(1.0, (0, -2.02, 0.127), (-90, 0, 0), SY, "glow", a=0.30, d=0.002) if False else None
        ground(0.52 * 3.2, 0.62, (0, -2.02, 0.1265), "20254f", "m"); [neon_text("星火", 0.40, (0, -2.03, 0.130), SY, 0.45, 0.004) if False else words("星火", 0.42, (0.0, -2.04, 0.130), SY, "glow", 0.004, (0, 0, 0), a=0.42)]
    with at((0, 0, base)):
        dk = {1: "a87148", 2: "2a3068", 3: "a4aed4"}[lv]; leg = {1: WOOD2, 2: "1f234c", 3: "2a3264"}[lv]
        for y, s in ((CY - 0.395, -1), (CY + 0.395, 1)): box((3.56, 0.77, 0.05), (0, y, T - 0.05), dk, "wood" if lv == 1 else "m", base=True, b=0.016, hi=0.45)
        for x in (-1.70, 0, 1.70): box((0.06, 1.44, T - 0.05), (x, CY, 0), leg, "wood" if lv == 1 else "m", base=True, b=0.010, long=1)
        box((3.40, 0.04, 0.36), (0, CY, 0.18), leg, base=True, b=0.006); box((3.50, 0.05, 0.20), (0, CY, T), {1: "8a5c40", 2: "3a4488", 3: "9aa4cc"}[lv], "cloth" if lv > 1 else "wood", base=True, b=0.012)
        for s in (-1, 1): box((0.045, 1.30, 0.18), (0, CY, T), {1: "8a5c40", 2: "3a4488", 3: "9aa4cc"}[lv], "cloth" if lv > 1 else "wood", base=True, b=0.012, long=1) if s > 0 else None
        if lv >= 2:
            for y in (CY - 0.785, CY + 0.785): strip((3.40, 0.016, 0.016), (0, y, T - 0.055), SY if lv == 2 else "ffc45a", 0.7)
        if lv == 3: [strip((0.010, 1.40, 0.008), (x, CY, T + 0.001), "ffc45a", 0.45) for x in (-1.74, 1.74)]
        keyc = [("ff5a7a", 0), (SY, 1), ("3ad8c0", 2), ("8a7cff", 3)]; scr = ["s_desk", "s_game1", "s_game3", "s_game4"]
        for k, (x, y, r) in enumerate(((-SX, CY - 0.18, 0), (SX, CY - 0.18, 0), (SX, CY + 0.18, 180), (-SX, CY + 0.18, 180))):
            f = -1 if r == 0 else 1
            with at((x, y, T), r + [2, -2, 2, -2][k]):
                if lv == 1: monitor(scr[k], 0.76, 0.45, 0.40)
                elif lv == 2: monitor(scr[k], 0.90, 0.48, 0.42, INK, 0.035, SY)
                else:
                    monitor(scr[k], 1.02, 0.48, 0.42, "17161f", 0.055, SY)
            keyboard((x - f * -0.02, y + f * 0.505, T), r, 0.42 if lv < 3 else 0.38, INK if lv < 3 else "17161f", glow=keyc[k][0]); 
            if lv >= 2: box((0.92, 0.30, 0.005), (x, y + f * 0.44, T), NAVY if lv == 3 else "20254f", "cloth", base=True, b=0.002, seg=1); box((0.92, 0.012, 0.0055), (x, y + f * 0.582, T), SY, base=True, b=0)
            mouse((x - f * 0.33 * (1 if r == 0 else 1) * -1 * -1 * (-1), y + f * 0.50, T + (0.005 if lv > 1 else 0)), r, "f0f0f6" if k % 2 else SY, None if lv > 1 else "4a3a5a")
            tower((x + (0.62 if x > 0 else -0.62), CY + f * 0.42, 0), r, *( ("5aa8ff", "3ad8c0") if lv == 1 else (SY, "ff8a5a")), body=INK if lv < 3 else "ececf4", h=0.44) if lv < 3 else tower((x + (0.62 if x > 0 else -0.62), CY + f * 0.42, 0), r, SY, "5ad8ff", "e4e4ee", 0.44)
            c = [("30365f", "1f1e2c"), ("30365f", SY), (SY, "20254f")][lv - 1]
            gaming_chair((x, NY if r == 0 else FY, 0), 180 + [7, -5, 0, 0][k] if r == 0 else [0, 0, -6, 9][k], c[0], c[1] if lv != 2 else "1f2040", emblem=lv >= 2) if lv != 2 else gaming_chair((x, NY if r == 0 else FY, 0), 180 + [7, -5, 0, 0][k] if r == 0 else [0, 0, -6, 9][k], SY, "262a50", emblem=False)
            headstand((x + (0.50 if x * f > 0 else -0.50) * (1), y + f * 0.02, T), 30 * f, ["e8ecf4", SY, "9ad2f2", "b9a2ff"][k])
        phone_stand((-SX + 0.60 - 0.06, CY - 0.34, T), -8) if lv < 3 else phone_stand((-SX + 0.62, CY - 0.52, T), -8); notebook((-SX - 0.52, CY - 0.50, T), 12); can((-0.13, CY + 0.42, T), "3f9ad8"); bottle((1.54, CY - 0.30, T), "7fc8ea", "ffffff"); paper_cup((1.45, CY + 0.50, T)); chips(1, (-1.52, CY + 0.40, T), 150, 0.9)
        if lv == 1: noodle((0.12, CY - 0.62, T), False)
    whiteboard("wb_team", (1.72, 1.46, base), -4, 1.10 if lv < 3 else 1.0, 0.76, 0.62)
    if lv == 1: carton((0.42, 0.34, 0.28), (-2.28, 1.28, 0.02), 8); bin_((-2.30, -1.95, 0.018))
    if lv == 2: flagpole((-2.38, 1.36, 0.014), 8); bin_((2.30, -1.95, 0.014), "3a4488")
    if lv == 3:
        flagpole((-2.28, 1.32, base), 8); 
        for x in (-2.36, 2.36): box((0.16, 0.16, 0.05), (x, -2.02, base), "17161f", base=True, b=0.01); strip((0.045, 0.045, 1.05), (x, -2.02, base + 0.60), "ffc45a", 0.62); box((0.10, 0.10, 0.03), (x, -2.02, base + 1.13), "17161f", base=True, b=0.01)
    lamp("gym", lv, "SPOT", (0, CY - 0.10, 2.62), (0, 0, 0), [150, 165, 180, 150][lv], "ffdca4", spot_size=1.75, spot_blend=0.75, shadow_soft_size=0.30)                        # the light the club plays in
    if lv: lamp("gym", lv, "AREA", (0, CY, 2.5), (0, 0, 0), [0, 66, 78, 100][lv], "ffe0a8", shape="RECTANGLE", size=3.6, size_y=1.6)

# ============================================================ 休息区
def lounge(lv):
    if lv == 0:
        planks(inside("lounge")); sofa((5.35, -0.42, 0), 0, "7a5a4a", 1.56, 2); box((0.20, 0.012, 0.16), (5.05, -0.74, 0.345), "b8a888", "cloth", b=0.002, seg=1, rot=(86, 0, 12))
        carton((0.62, 0.44, 0.34), (5.25, -1.55, 0), 6); noodle((5.10, -1.52, 0.34)); can((5.40, -1.60, 0.34), "3f9ad8"); papers((5.36, -1.46, 0.34), 30, 1); plastic_chair((4.35, -1.75, 0), 250, "3f78b8"); 
        for i in range(4): plastic_chair((6.55, -1.70, i * 0.075), 268, "c8433f")
        with at((6.45, -3.6, 0)): lathe([(0, 0), (0.15, 0), (0.19, 0.28), (0.18, 0.28), (0.15, 0.03), (0, 0.03)], (0, 0, 0), "4a7ab8", "m", 18); tube([(0.02, 0.05, 0.10), (0.30, 0.30, 1.25)], 0.014, WOOD3, "wood", 7, 1); [tube([(0.03 * math.cos(q), 0.05 + 0.03 * math.sin(q), 0.24), (0.10 * math.cos(q), 0.05 + 0.10 * math.sin(q), 0.10)], 0.018, "d8d4c4", "cloth", 6, 1) for q in [k * 0.9 for k in range(7)]]
        carton((0.55, 0.42, 0.40), (6.60, -2.65, 0), -6); carton((0.40, 0.34, 0.28), (6.62, -2.66, 0.40), 14); carton((0.46, 0.40, 0.34), (6.55, -4.12, 0), 4, open_=True); fan((4.15, -0.30, 0), 30, "c8b06a"); plant((6.68, -0.10, 0), 0.55, "b8604a", "bush", 12)
        lamp("lounge", 0, "POINT", (5.3, -1.6, 2.1), (0, 0, 0), 26, "ffd9a0", shadow_soft_size=0.3); return
    planks(inside("lounge")); G = ["", "3f8a7c", "b85a44", "2c5f86"][lv]
    box((2.86, 2.36, 0.012), (5.35, -1.35, 0), "33665a" if lv == 1 else "1e2c48", "cloth", base=True, b=0.004, seg=1); ground(2.80, 2.30, (5.35, -1.35, 0.0135), "ffffff", "pic", uv=PIC["rug2" if lv == 1 else "rug3"])
    sofa((5.35, -0.40, 0), 0, G, 2.10, 3); pillow((4.72, -0.42, 0.47), (-14, 12, 14), "c88a48" if lv != 2 else "f0e4cc"); pillow((6.00, -0.40, 0.47), (-14, -10, -12), ["", "e0705a", "2f6f78", "f0e8d8"][lv])
    with at((5.35, -1.76, 0.012)): table(1.16, 0.58, 0.30, WOOD3, "steel" if lv < 3 else "box", 0.04); noodle((-0.36, 0.08, 0.30), False); chips(0, (0.30, 0.10, 0.30), 20); mug_tray((0.02, -0.06, 0.30)); book((-0.36, -0.16, 0.30), 20, "3f7ab0"); can((0.44, -0.12, 0.30), RED)
    plant((4.00, -0.05, 0), 1.10, "e2dccb", "palm", 5); floor_lamp((6.68, -0.10, 0)); pouf((4.35, -1.85, 0.012), "c0783c") if lv < 3 else None
    lamp("lounge", lv, "POINT", (6.68, -0.10, 1.22), (0, 0, 0), 60, "ffb056", shadow_soft_size=0.12); lamp("lounge", lv, "SPOT", (5.35, -1.10, 2.60), (0, 0, 0), 90, "ffc27a", spot_size=1.35, spot_blend=0.85, shadow_soft_size=0.25); lamp("lounge", lv, "POINT", (5.2, -2.0, 2.2), (0, 0, 0), 30, "ffcf90", shadow_soft_size=0.4)
    if lv == 1: carton((0.46, 0.36, 0.30), (6.62, -4.1, 0), 8); bin_((6.70, -3.45, 0)); return
    # 2: something to drink, somewhere to sink in, a chain of lights over the windows
    pts = [(6.93, 0.05 - 4.2 * k / 6, 2.46 - (0.13 if k % 2 else 0.0)) for k in range(7)]; tube(pts, 0.008, "2a2438", seg=5, sub=5)
    for k in range(13): u = (k + 0.5) / 13 * 6; q = int(u); z = 2.46 - 0.13 * (u - q if q % 2 == 0 else 1 - (u - q)); ball((0.034, 0.034, 0.042), (6.91, 0.05 - 4.2 * u / 6, z - 0.05), ["ffcf80", "ffb060", "ffe0a0"][k % 3], "glow", 9, 7, a=0.62)
    lamp("lounge", lv, "AREA", (6.86, -2.05, 2.36), (0, 52, 0), 26, "ffbf70", shape="RECTANGLE", size=0.3, size_y=4.0)
    with at((6.72, -3.30, 0), -90):
        box((1.70, 0.46, 0.72), (0, 0, 0), "8a5c40", "wood", base=True, b=0.014); [box((0.52, 0.02, 0.56), (-0.56 + i * 0.56, -0.235, 0.09), vary("a87048", .05), "wood", base=True, b=0.008, long=2) or box((0.10, 0.02, 0.02), (-0.56 + i * 0.56, -0.250, 0.54), YEL, "metal", b=0.004, seg=1) for i in range(3)]; box((1.78, 0.52, 0.045), (0, 0, 0.72), "e8dcc4", base=True, b=0.014)
        with at((-0.48, 0.03, 0.765)): box((0.40, 0.34, 0.12), (0, 0, 0), INK, base=True, b=0.02); box((0.40, 0.16, 0.44), (0, 0.09, 0), "c8323f", base=True, b=0.025, hi=0.5); box((0.40, 0.34, 0.14), (0, 0, 0.32), "c8323f", base=True, b=0.03, hi=0.5); cyl(0.035, 0.06, (0, -0.07, 0.26), "d8dade", "metal", 12); paper_cup((0, -0.07, 0.12)); box((0.12, 0.006, 0.05), (0, -0.172, 0.39), "ffe2a0", "glow", b=0.004, a=0.25); [cup((-0.12 + i * 0.12, 0.02, 0.46), ["ffffff", YEL, "f4e8d0"][i]) for i in range(3)]
        lathe([(0, 0), (0.10, 0), (0.115, 0.02), (0.115, 0.22), (0.08, 0.27), (0, 0.28)], (0.02, 0.05, 0.765), "f4f0e6", "m", 20); tube([(0.10, 0.05, 0.86), (0.18, 0.05, 0.98), (0.09, 0.05, 1.03)], 0.012, INK, seg=6); tube([(-0.07, 0.03, 0.90), (-0.13, 0.01, 0.96), (-0.17, 0.0, 1.03)], [0.026, 0.018, 0.013], "f4f0e6", seg=8, sub=3); ball(0.018, (0.02, 0.05, 1.055), INK, seg=8, rings=6); [bottle((0.36 + i * 0.09, 0.08, 0.765), c) for i, c in enumerate(("4aa8e8", "4fc47e", "ff9a4a"))]; plant((0.72, 0.02, 0.765), 0.38, "d8b46a", "bush", 21)
    beanbag((6.00, -3.00, 0), "3f7f8a" if lv == 2 else "c8604a", -40); beanbag((4.50, -3.05, 0), "c87a6a", 38) if lv == 2 else None
    # 3: an aquarium behind the sofa, a massage chair, an arcade machine
    if lv == 3:
        with at((6.765, -1.46, 0), -90, (0.92, 1.0, 1.0)):                  # under the windows, its long side to the sofa
            box((2.0, 0.36, 0.52), (0, 0, 0), "33364e", base=True, b=0.014, hi=0.45); box((1.96, 0.34, 0.03), (0, 0, 0.52), "20202c", base=True, b=0.008); box((1.86, 0.28, 0.40), (0, 0, 0.555), "2f9ad8", "water", base=True, b=0, a=0.22); [box(q_, p_, "2b2f48", base=True, b=0.008) for q_, p_ in (((1.94, 0.045, 0.05), (0, -0.155, 0.935)), ((1.94, 0.045, 0.05), (0, 0.155, 0.935)), ((0.045, 0.33, 0.05), (-0.95, 0, 0.935)), ((0.045, 0.33, 0.05), (0.95, 0, 0.935)), ((0.30, 0.33, 0.05), (0.62, 0, 0.945)))]
            r = _r.Random(3)                                    # everything that lives in it touches the glass, for the water itself is a solid block
            box((1.862, 0.282, 0.075), (0, 0, 0.555), "d8c08a", base=True, b=0.0); [ball((r.uniform(.03, .06), 0.02, r.uniform(.02, .035)), (r.uniform(-.85, .85), -0.140, 0.635), r.choice(["8a7a6a", "b8a890", "6a6478"]), seg=8, rings=6) for _ in range(12)]
            for i, x in enumerate([-0.84 + 0.14 * k for k in range(13)]): h = r.uniform(.10, .30); tube([(x, -0.142, 0.63), (x + 0.03, -0.146, 0.63 + h * .5), (x - 0.01, -0.142, 0.63 + h)], [0.016, 0.013, 0.004], ["3fc46a", "8fd84a", "2f9a6a"][i % 3], seg=5, sub=3); ball((0.05, 0.035, 0.008), (x + r.uniform(-.03, .03), r.uniform(-.09, .09), 0.962), ["3fae5a", "6fce5a"][i % 2], seg=8, rings=5) if i % 2 == 0 else None
            def fish(x, y, z, c, q, up):
                with at((x, y, z), (0, 0, q) if up else (90, 0, 0) if q == 0 else (90, 180, 0)):
                    ball((0.060, 0.030, 0.010), (0, 0, 0), c, seg=12, rings=6); plate([(-0.045, 0), (-0.105, 0.036), (-0.090, 0), (-0.105, -0.036)], 0.006, (0, 0, -0.002), shade(c, 0.85), b=0.0); ball((0.007, 0.006, 0.004), (0.036, 0.008, 0.009), INK, seg=6, rings=4)
            for x, z, c, q in ((-0.62, 0.80, "ff8a3c", 0), (-0.20, 0.72, "ffd45a", 1), (0.22, 0.84, "ff6f7e", 0), (0.66, 0.74, "ff8a3c", 1)): fish(x, -0.142, z, c, q, False)
            for x, y, c, q in ((-0.45, 0.03, "ff8a3c", 20), (0.08, -0.05, "f8f4ec", 200), (0.50, 0.04, "ff6f7e", -15)): fish(x, y, 0.958, c, q, True)
        with at((4.18, -2.05, 0.012), 62, 0.86):                       # massage chair
            c = "3a3648"; cushion((0.86, 0.90, 0.26), (0, 0, 0.06), c, "cloth", base=True, puff=0.1, b=0.09); cushion((0.44, 0.60, 0.16), (0, -0.06, 0.28), "e8dcc4", base=True, puff=0.4, b=0.06); cushion((0.50, 0.22, 0.80), (0, 0.34, 0.26), "e8dcc4", base=True, puff=0.4, b=0.09, rot=(-22, 0, 0)); cushion((0.70, 0.18, 0.86), (0, 0.42, 0.22), c, base=True, puff=0.1, b=0.08, rot=(-22, 0, 0)); cushion((0.34, 0.16, 0.16), (0, 0.40, 0.90), "d8604f", puff=0.6, b=0.06, rot=(-22, 0, 0)); cushion((0.44, 0.40, 0.16), (0, -0.56, 0.10), "e8dcc4", base=True, puff=0.3, b=0.06, rot=(-28, 0, 0))
            for q in (-1, 1): cushion((0.20, 0.80, 0.40), (q * 0.37, -0.02, 0.10), c, base=True, puff=0.2, b=0.085); strip((0.012, 0.5, 0.012), (q * 0.475, -0.02, 0.30), "5ad8ff", 0.5)
            box((0.10, 0.16, 0.02), (0.37, -0.24, 0.505), INK, b=0.006); box((0.07, 0.10, 0.004), (0.37, -0.24, 0.517), "5ad8ff", "glow", b=0, a=0.3)
        with at((6.62, -4.05, 0), -64): arcade()
        lamp("lounge", 3, "AREA", (6.52, -1.46, 0.76), (0, 82, 0), 9, "7fd8ff", shape="RECTANGLE", size=0.4, size_y=1.7); lamp("lounge", 3, "POINT", (6.15, -4.0, 1.15), (0, 0, 0), 5, "ff7ac0", shadow_soft_size=0.2)
    else: carton((0.34, 0.30, 0.26), (6.70, -4.32, 0), 4)
def arcade():
    c, c2 = "6a3aa8", "ffcf33"; P_ = [(-0.38, 0), (0.30, 0), (0.30, 0.62), (0.44, 0.74), (0.40, 0.84), (0.14, 0.92), (0.10, 1.34), (0.30, 1.42), (0.30, 1.62), (-0.38, 1.62)]
    for s in (-1, 1): plate(P_, 0.035, (s * 0.31 - 0.0175, 0, 0), c, rot=(90, 0, -90), b=0.006); [strip((0.012, 0.012, L_), p_, "ff7ac0", 0.5, r_) for L_, p_, r_ in ((0.62, (s * 0.332, -0.30, 0.31), 0), (0.42, (s * 0.332, -0.12, 1.13), (-5, 0, 0)))]
    box((0.60, 0.60, 0.62), (0, 0.04, 0), "2b1f4a", base=True, b=0.01); box((0.60, 0.36, 0.05), (0, -0.24, 0.76), INK, b=0.01, rot=(16, 0, 0)); box((0.60, 0.44, 1.0), (0, 0.14, 0.60), "2b1f4a", base=True, b=0.01); screen("s_game4", 0.54, 0.40, (0, -0.120, 1.12), (-6, 0, 0), a=0.40); box((0.60, 0.20, 0.18), (0, -0.19, 1.52), "2b1f4a", b=0.01); flat(0.56, 0.15, (0, -0.297, 1.52), c2, "glow", a=0.45); words("街机", 0.12, (0, -0.303, 1.52), "3a1a5a", "m", 0.006)
    cyl(0.014, 0.10, (-0.15, -0.25, 0.79), "d8dade", "metal", 8); ball(0.036, (-0.15, -0.25, 0.90), RED); [cyl(0.026, 0.018, (0.04 + (i % 3) * 0.075, -0.27 + (i // 3) * 0.07, 0.775 + (i // 3) * 0.02), k_, "glow", 12, a=0.22) for i, k_ in enumerate(("ff6f7e", "ffd23f", "5ad8ff", "6fe39a", "c77bff", "ffffff"))]; box((0.18, 0.01, 0.20), (0, -0.265, 0.34), "15121f", b=0.004, seg=1)

# ============================================================ 数据室
def data(lv):
    cx, cy = -5.42 if lv < 2 else -5.62, -2.05                      # from level 2 on a glass wall: the way past the table stays open
    if lv == 0:
        planks(inside("data"))
        with at((cx, cy, 0), 3): table(1.5, 0.86, T, "c0a070", "steel", 0.035)
        with at((cx + 0.02, cy - 0.02, T), 8): box((0.44, 0.30, 0.02), (0, 0, 0), "3a3a4c", base=True, b=0.006); keyboard((0, 0.0, 0.02), 0, 0.34, "2b2a3a"); box((0.44, 0.016, 0.29), (0, 0.155, 0.15), "3a3a4c", b=0.006, rot=(-14, 0, 0)); screen("s_data", 0.41, 0.255, (0, 0.144, 0.15), (-14, 0, 0))
        papers((cx - 0.5, cy + 0.05, T), 20, 5); papers((cx + 0.5, cy - 0.1, T), -14, 3); [book((cx - 0.52, cy - 0.24 + 0.0 * i, T + i * 0.028), i * 9, c) for i, c in enumerate(("3f7ab0", "e0a83a", "c8483f"))]; desk_lamp((cx + 0.56, cy + 0.24, T), 40); cup((cx + 0.30, cy + 0.22, T), "f4e8d0", TEAL)
        wood_chair((cx - 0.05, cy - 0.78, 0), 184); plastic_chair((cx + 0.35, cy + 0.80, 0), -6, "3f78b8"); whiteboard("wb_plan", (cx - 0.35, -0.05, 0), 3, 1.36, 0.90, 0.58, False)
        for i, (x, y, s, h) in enumerate(((-6.55, -0.15, (0.6, 0.45, 0.4), 0), (-6.60, -0.14, (0.5, 0.4, 0.32), 0.40), (-6.62, -3.9, (0.62, 0.5, 0.42), 0), (-6.0, -4.05, (0.44, 0.4, 0.32), 0))): carton(s, (x, y, h), i * 9 - 8, open_=i == 3)
        for i in range(7): box((0.30, 0.22, 0.014), (-6.62, -3.9, 0.42 + i * 0.015), vary(["d8604f", "e8e0cc", "4a8ac8"][i % 3], .1), base=True, b=0.002, seg=1, rot=(0, 0, i * 11))
        lamp("data", 0, "POINT", (cx + 0.5, cy + 0.15, T + 0.28), (0, 0, 0), 5, "ffc878", shadow_soft_size=0.05); lamp("data", 0, "POINT", (cx, cy - 0.3, 2.2), (0, 0, 0), 22, "ffdcae", shadow_soft_size=0.4); return
    carpet("data", "33506a", "3c5c78", 0.06, None if lv < 2 else "2fd0c0")
    if lv < 3:
        W = 1.9 if lv == 1 else 1.8
        with at((cx, cy, 0.018)):
            table(W, 0.96, T, "b98352" if lv == 1 else "e4e2dc", "panel", 0.05, "4a4c60" if lv > 1 else None)
            for i, (x, y, q) in enumerate(((-0.5, -0.72, 184), (0.5, -0.72, 176), (-0.5, 0.72, 4), (0.5, 0.72, -8))): swivel((x, y, 0), q, ["4a7a9a", "4a7a9a", "3a5a7a", "3a5a7a"][i])
            for x, q in ((-0.45, 6), (0.48, 176)):
                with at((x, -0.26 if q < 90 else 0.26, T), q): box((0.42, 0.28, 0.018), (0, 0, 0), "c8ccd4", "metal", base=True, b=0.006); keyboard((0, 0.02, 0.016), 0, 0.30, "9aa0ae"); box((0.42, 0.014, 0.27), (0, 0.150, 0.14), "c8ccd4", "metal", b=0.006, rot=(-14, 0, 0)); screen("s_data" if q < 90 else "s_map", 0.39, 0.24, (0, 0.140, 0.14), (-14, 0, 0))
            papers((0.02, 0.06, T), 14, 3); cup((-0.10, 0.36, T), "ffffff", RED); cup((0.76, -0.30, T), "f4e8d0", TEAL); box((0.24, 0.16, 0.012), (0.05, -0.28, T), "ffe27a", base=True, b=0.002, seg=1, rot=(0, 0, 12))
    if lv == 1:
        whiteboard("wb_plan", (-5.95, -0.10, 0.018), 0, 1.36, 0.90, 0.60); stand_screen((-4.55, -0.05, 0.018), "s_map", 0.98, 0.58); 
        with at((-6.80, -2.6, 0.018), 90): shelf_unit(1.5, 0.86)
        plant((-6.62, -4.05, 0.018), 0.8, "e2dccb", "palm", 9)
    else:
        # the wall of screens at the back of the room
        y = 0.13; n = 2 if lv == 2 else 3; x1 = -4.02; w = 0.98 if lv == 2 else 0.80; W = n * w + 0.10
        box((W + 0.10, 0.10, 1.66), (x1 - W / 2, y, 0.018), "262a44", base=True, b=0.014, hi=0.5); rows = 1 if lv == 2 else 2; h = 0.58 if lv == 2 else 0.46
        for i in range(n):
            for j in range(rows): x, z = x1 - 0.05 - w * (i + 0.5), (1.16 if rows == 1 else 0.86 + j * (h + 0.05)); box((w - 0.04, 0.04, h), (x, y - 0.06, z), "12121c", b=0.008, hi=0.6); screen([["s_map", "s_data"], ["s_data", "s_game1", "s_map", "s_game3", "s_data", "s_tv"]][lv - 2][i + j * n], w - 0.07, h - 0.03, (x, y - 0.0815, z), a=0.32)
        strip((W, 0.02, 0.02), (x1 - W / 2, y - 0.055, 0.50), "38e0c8", 0.6); box((W * 0.9, 0.24, 0.42), (x1 - W / 2, y - 0.16, 0.018), "33385a", base=True, b=0.012, hi=0.45); [box((W * 0.9 / 3 - 0.03, 0.01, 0.34), (x1 - W / 2 + (i - 1) * W * 0.3, y - 0.284, 0.06), "3e4468", base=True, b=0.004, seg=1) for i in range(3)]
        for i in range(1 if lv == 2 else 1): rack((-6.64, -0.62, 0.018), 90, 1.28, 3 + i)
        if lv == 2: whiteboard("wb_plan", (-6.66, -3.66, 0.018), 74, 1.20, 0.82, 0.60)
        else: rack((-6.64, -1.24, 0.018), 90, 1.28, 9); whiteboard("wb_plan", (-6.66, -3.74, 0.018), 74, 1.20, 0.82, 0.60)
        with at((-4.02, 0.30, 0)):                             # behind the wall of screens a way leads to the wash room
            box((0.05, 0.05, 2.02), (0, 0, 0), "3a3650", "metal", base=True, b=0.006); box((0.94, 0.05, 0.22), (-0.42, -0.01, 1.92), "20404a", b=0.014, hi=0.6); words("洗手间", 0.15, (-0.32, -0.040, 1.92), "9ff0e4", "glow", 0.008, a=0.40); [tube([(-0.80, -0.040, 1.92), (-0.74, -0.040, 1.92 + s * 0.05)], 0.009, "9ff0e4", "glow", 6, 1, a=0.40) for s in (-1, 1)]; tube([(-0.80, -0.040, 1.92), (-0.65, -0.040, 1.92)], 0.009, "9ff0e4", "glow", 6, 1, a=0.40)
        glass_wall((-3.88, -4.2), (-3.88, -2.75), 1.10, posts=2); glass_wall((-3.88, -1.55), (-3.88, 0.12), 1.10, posts=2)
        lamp("data", lv, "AREA", (x1 - W / 2, y - 0.25, 1.15), (-90, 0, 0), 20, "5fd0ff", shape="RECTANGLE", size=W, size_y=0.6)
    if lv == 3:                                            # the table that shows the map
        with at((cx, cy, 0.018)):
            plate([(-0.88, -0.62), (0.88, -0.62), (1.00, -0.46), (1.00, 0.46), (0.88, 0.62), (-0.88, 0.62), (-1.00, 0.46), (-1.00, -0.46)], 0.12, (0, 0, T - 0.12), "262a44", b=0.02, hi=0.6); box((1.3, 0.7, T - 0.12), (0, 0, 0), "1c1e34", base=True, b=0.02); ground(1.42, 1.06, (0, 0, T + 0.002), "ffffff", "shine", a=0.20, uv=PIC["maptable"]); [strip((1.3, 0.014, 0.014), (0, s * 0.356, 0.10), "38e0c8", 0.6) for s in (-1, 1)]
            for i, (x, y, q) in enumerate(((-0.52, -0.90, 186), (0.52, -0.90, 172), (0.52, 0.90, -8), (-0.52, 0.90, 6))): swivel((x, y, 0), q, "3a5a8a")
            for i, (x, y, c) in enumerate(((-0.32, 0.05, "5ad8ff"), (-0.24, -0.16, "5ad8ff"), (-0.18, 0.2, "5ad8ff"), (0.30, 0.08, "ff6f7e"), (0.22, -0.18, "ff6f7e"), (0.16, 0.22, "ff6f7e"))): cyl(0.030, 0.05, (x, y, T + 0.003), c, "glow", 12, a=0.22)
            cup((0.84, -0.46, T), "ffffff", TEAL); papers((-0.84, 0.34, T), 80, 2)
        lamp("data", 3, "AREA", (cx, cy, 0.72), (180, 0, 0), 9, "7fe8e0", shape="RECTANGLE", size=1.6, size_y=0.9)
    lamp("data", lv, "POINT", (cx, cy - 0.4, 2.3), (0, 0, 0), [0, 26, 24, 20][lv], ["", "ffe2b8", "b8dcff", "9fd4ff"][lv], shadow_soft_size=0.4)
def stand_screen(p, key, w, h, rot=0):
    with at(p, rot): [box((0.05, 0.05, 0.9), (x, 0.05, 0.04), "3a3a4c", base=True, b=0.01) for x in (-0.12, 0.12)]; box((0.62, 0.42, 0.045), (0, 0.03, 0), "3a3a4c", base=True, b=0.012); box((w, 0.05, h), (0, 0, 1.12), INK, b=0.014, hi=0.6); screen(key, w - 0.05, h - 0.05, (0, -0.0265, 1.12)); box((0.5, 0.2, 0.03), (0, 0, 0.66), "3a3a4c", base=True, b=0.008); box((0.26, 0.16, 0.05), (0, -0.01, 0.69), "2b2a3a", base=True, b=0.01)
def shelf_unit(w, h, d=0.32, seed=2):
    r = _r.Random(seed)
    for x in (-w / 2, 0, w / 2): box((0.03, d, h), (x, 0, 0), "8a5c40", "wood", base=True, b=0.006, long=2)
    for i in range(3): box((w, d, 0.03), (0, 0, i * (h - 0.03) / 2), "a87048", "wood", base=True, b=0.006)
    for i in range(2):
        for s in (-1, 1):
            x = s * w / 4 - w / 4 + 0.05
            while x < s * w / 4 + w / 4 - 0.09: t = r.uniform(0.035, 0.06); box((t, 0.22, r.uniform(0.26, 0.33) * h / 0.86), (x + t / 2, -0.03, 0.03 + i * (h - 0.03) / 2), r.choice(["c8483f", "3f7ab0", "e0a83a", "4a9a7a", "e8dcc4", "5a5f8a"]), base=True, b=0.004, seg=1, hi=0.4); x += t + 0.004 + (0.12 if r.random() < 0.12 else 0)
    plant((-w / 2 + 0.2, 0, h), 0.36, "e2dccb", "bush", 31); trophy((w / 2 - 0.2, 0, h), 0.24); box((0.22, 0.02, 0.28), (0.12, 0.05, h), WOOD2, "wood", base=True, b=0.006, rot=(-10, 0, 0)); pic("photo0", 0.17, 0.21, (0.12, 0.035, h + 0.135), (-10, 0, 0))

# ============================================================ 直播间
def studio(lv):
    dx, dy = -5.45, 2.32
    if lv == 0:                                            # the store room nobody has cleared out
        planks(inside("studio")); r = _r.Random(6)
        for i, (x, y, s, z, q) in enumerate(((-6.55, 4.05, (0.72, 0.56, 0.50), 0, 4), (-6.58, 4.05, (0.60, 0.48, 0.42), 0.50, -6), (-5.80, 4.10, (0.62, 0.52, 0.44), 0, -3), (-6.60, 3.30, (0.58, 0.50, 0.40), 0, 10), (-5.78, 4.12, (0.46, 0.40, 0.30), 0.44, 12), (-6.62, 4.02, (0.40, 0.36, 0.28), 0.92, 14))): carton(s, (x, y, z), q, vary("b98a56", .08), open_=i == 3)
        with at((-6.52, 2.62, 0), 28): crt("s_off")
        with at((-6.50, 2.60, 0.47), 16): crt("s_off")
        with at((-4.95, 4.10, 0), (-9.5, 0, 0)):               # ladder against the wall
            for s in (-1, 1): box((0.05, 0.035, 1.95), (s * 0.20, 0, 0), "c8a05a", "wood", base=True, b=0.008, long=2)
            for i in range(7): box((0.38, 0.03, 0.035), (0, 0, 0.22 + i * 0.26), "c8a05a", "wood", b=0.006)
        for i in range(3): plastic_chair((-4.25, 3.95, i * 0.075), 20, "3f78b8")
        tripod((-5.55, 2.55, 0), 20, 0.86, "none"); box((0.10, 0.07, 0.06), (-5.55, 2.55, 0.86), INK, base=True, b=0.014, rot=(0, 0, 20)); lathe([(0, 0), (0.02, 0)], (-5.562, 2.514, 0.89), "3a5ac8", "metal", 12, (90, 0, 20)); carton((0.46, 0.38, 0.40), (-5.05, 2.95, 0), -14); box((0.40, 0.30, 0.10), (-5.05, 2.95, 0.40), "7a5a4a", "cloth", base=True, b=0.03, rot=(0, 0, 20))
        poster("po_falcon", 0.56, 0.78, (-4.40, 4.485, 1.58), (0, -4, 0)); lamp("studio", 0, "POINT", (-5.4, 3.0, 2.2), (0, 0, 0), 16, "ffd9a0", shadow_soft_size=0.3); return
    planks(inside("studio")); c1, c2 = ("4a3a5e", "54426a") if lv < 3 else ("4e3a78", "5a4488")
    carpet("studio", c1, c2, 0.10, None if lv == 1 else PINK)
    # the wall behind the one who streams
    x0, x1 = -6.92, -3.98
    if lv == 1:
        tube([(x0, 4.36, 2.12), (x1, 4.36, 2.12)], 0.014, "c8ccd4", "metal", 8, 1); n = 44; flat(x1 - x0, 2.02, ((x0 + x1) / 2, 4.36, 1.10), "8e4a6a", "cloth", nx=n * 2, ny=1, bend=lambda u, v: -0.045 * math.sin(u * n * 0.9)); poster("po_ember", 0.50, 0.70, (-4.75, 4.29, 1.42), 0, False)
    else:
        foam(x0, x1, 0.92, 2.42, 4.47, ("4a4274", "5c528e") if lv == 2 else ("3a3266", "4c4284")); zs = 1.50 if lv == 2 else 1.92; shelf(1.0, (-6.30, 4.40, zs), 0, "3a3a52", 0.24); shelf(1.0, (-4.60, 4.40, zs), 0, "3a3a52", 0.24)
        with at((-6.30, 4.27, zs + 0.02)): trophy((-0.32, 0, 0), 0.26); lucky_cat((0.02, 0, 0), 0, 0.9); plant((0.34, 0, 0), 0.32, "f0a0b8", "bush", 41)
        with at((-4.60, 4.27, zs + 0.02)): [figurine((-0.34 + i * 0.22, 0, 0), k) for i, k in enumerate((("8c1f3a", "4a2f6a"), ("e8a040", "ffd45a"), ("46b8d8", "d8f8ff"), ("6a94d8", "ffe08a")))]
        with at((-5.45, 4.36, 2.06 if lv == 2 else 2.24)): box((0.98, 0.07, 0.38), (0, 0, 0), INK, b=0.014, hi=0.5); flat(0.92, 0.33, (0, -0.037, 0), "ffffff", "shine", uv=PIC["onair"], a=0.42)
        if lv == 3: tube([(-5.45 + 0.56 * math.cos(k * math.pi / 12), 4.30, 1.22 + 0.56 * math.sin(k * math.pi / 12)) for k in range(24)], 0.022, "ff5f9a", "glow", 8, 2, a=0.95, close=True); tube([(-5.45 + 0.45 * math.cos(k * math.pi / 12), 4.31, 1.22 + 0.45 * math.sin(k * math.pi / 12)) for k in range(24)], 0.014, "5ad8ff", "glow", 8, 2, a=0.8, close=True); flame_mark(0.56, (-5.45, 4.33, 1.22), 0, "ffd84a", "glow", 0.85, 0.02)
    # desk: the streamer looks at us over his screens
    with at((dx, dy, 0.018)):
        table(1.86, 0.76, T, "c8925c" if lv == 1 else ("e8e4ee" if lv == 2 else "8f6ad8"), "panel" if lv > 1 else "box", 0.045, None if lv == 1 else ("8a84a8" if lv == 2 else "4a3488"))
        if lv > 1: box((1.74, 0.03, 0.40), (0, -0.33, 0.12), "6a5a9a" if lv == 2 else "5a3f9a", base=True, b=0.008); strip((1.70, 0.014, 0.016), (0, -0.352, 0.54), "ff5f9a", 0.7)
        with at((-0.16, -0.10, T), 180): monitor("s_live", 0.80, 0.45, 0.38, back="ff5f9a" if lv > 1 else None)
        if lv > 1:
            with at((0.62, -0.06, T), 158): monitor("s_game2", 0.56, 0.36, 0.34)
        keyboard((-0.16, 0.27, T), 180, 0.40, INK if lv < 2 else "ffffff", glow=PINK); mouse((-0.50, 0.27, T), 180, "ffffff", "ff9ab8" if lv > 1 else "4a3a5a"); mic_arm((0.80 if lv < 2 else -0.84, 0.22, T), 150 if lv < 2 else 12, "ff5f9a"); headstand((0.36 if lv < 2 else 0.30, 0.20, T), 10, "ff9ab8"); can((-0.70, -0.16, T), "3f9ad8"); chips(2, (0.50 if lv < 2 else -0.62, -0.20, T), 190, 0.9)
        gaming_chair((-0.16, 0.70, 0), 0, "e0608a" if lv < 3 else "ff5f9a", "f0ecf4" if lv > 1 else "2b2a3a")
    ring_light((-4.55, 1.75, 0.018), 142, 1.28)
    if lv >= 2: softbox((-6.62, 1.95, 0.018), 212, 1.62); glass_wall((-3.88, 1.35), (-3.88, 2.55), 1.10, col="c890b4", low_col="6a4a80", posts=1); glass_wall((-3.88, 3.55), (-3.88, 4.40), 1.10, col="c890b4", low_col="6a4a80", posts=1)
    if lv == 3: tripod((-5.75, 1.52, 0.018), 176, 1.02); pouf((-4.32, 4.08, 0.018), "ff8ab0"); [strip((0.02, 0.02, 1.40), (x, 4.42, 1.62), c, 0.6) for x, c in ((x0 + 0.02, "5ad8ff"), (x1 - 0.0, "ff5f9a"))]
    if lv == 1: carton((0.42, 0.34, 0.30), (-6.62, 1.72, 0.018), 8)
    lamp("studio", lv, "POINT", (-4.70, 1.92, 1.30), (0, 0, 0), 16, "fff0e4", shadow_soft_size=0.2); lamp("studio", lv, "AREA", (-5.45, 3.9, 1.7), (-60, 0, 0), [0, 9, 18, 28][lv], "ff70b0", shape="RECTANGLE", size=2.4, size_y=0.6)
    if lv >= 2: lamp("studio", lv, "AREA", (-6.50, 2.1, 1.60), (68, 0, 212), 10, "ffe8f0", shape="RECTANGLE", size=0.6, size_y=0.45)
    if lv == 3: lamp("studio", 3, "POINT", (-6.6, 3.9, 1.3), (0, 0, 0), 8, "5ab8ff", shadow_soft_size=0.2)
def figurine(p, c):
    with at(p): cyl(0.055, 0.02, (0, 0, 0), INK, seg=14); lathe([(0, 0.02), (0.045, 0.02), (0.050, 0.05), (0.026, 0.12), (0, 0.125)], (0, 0, 0), c[0], "m", 12); ball((0.050, 0.048, 0.050), (0, 0, 0.155), "f8d6bd", seg=12, rings=8); ball((0.055, 0.052, 0.036), (0, 0.008, 0.180), c[1], seg=12, rings=7); [ball((0.007, 0.004, 0.011), (s * 0.018, -0.046, 0.152), INK, seg=6, rings=5) for s in (-1, 1)]; [ball(0.016, (s * 0.050, -0.01, 0.075), "f8d6bd", seg=7, rings=5) for s in (-1, 1)]

def make(z, lv): chunk(f"{z}{lv}"); {"gym": gym, "lounge": lounge, "data": data, "studio": studio}[z](lv)
