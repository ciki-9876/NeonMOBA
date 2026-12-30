"""房间本体：地板、墙、窗、后排客人的四台机器、柜台、门口街面。四个设施的地块留空，由 zones.py 按等级补上。"""
from props import *
import random as _r
X0, X1, Y0, Y1, H = -7.0, 7.0, -4.5, 4.5, 2.7
PATCH = {"gym": (-2.7, 2.7, -2.5, 1.75), "lounge": (3.7, 7.0, -4.5, 0.5), "data": (-7.0, -3.85, -4.5, 0.25), "studio": (-7.0, -3.85, 1.25, 4.5)}
WALL, WALL2, TRIM, CAP, EDGE = "5d5680", "5a4a5c", "c9a26a", "332f4c", "8f88ba"

def planks(keep, tone=("926b4d", "75543d"), dy=0.25):
    """one layout for the whole floor; keep(x0, x1, y) -> pieces of the board that belong to this chunk"""
    r = _r.Random(11); n = int(round((Y1 - Y0) / dy))
    for i in range(n):
        y = Y0 + (i + 0.5) * dy; x = X0 - r.random() * 1.6
        while x < X1:
            L = r.uniform(1.5, 2.7); c = mixc(tone[0], tone[1], r.random() ** 1.3); c = np.clip(c * r.uniform(0.92, 1.08), 0, 1); a, b = max(x, X0), min(x + L, X1); x += L
            for p, q in keep(a, b, y):                         # a board cut by the border of a chunk goes on without a joint
                if q - p < (0.02 if q > X1 - 0.03 else 0.002): continue          # a sliver left out in the middle of the room would be a black gap
                cut = p != a or q != b; ground(q - p, dy, ((p + q) / 2, y, -0.009), "4a3020", "wood"); p += 0.0010 if p == a else 0; q -= 0.0010 if q == b else 0
                box((q - p, dy - 0.0022, 0.05), ((p + q) / 2, y, -0.025), c, "wood", b=0.0 if cut else 0.0035, seg=1, hi=0.12, long=0)
def outside_patches(a, b, y):
    seg = [(a, b)]
    for x0, x1, y0, y1 in PATCH.values():
        if y0 < y < y1: seg = [s for p, q in seg for s in ((p, min(q, x0)), (max(p, x1), q)) if s[1] - s[0] > 0.001]
    return seg
def inside(name):
    x0, x1, y0, y1 = PATCH[name]
    return lambda a, b, y: [(max(a, x0), min(b, x1))] if y0 < y < y1 and min(b, x1) > max(a, x0) else []

def bricks(x0, x1, z0, z1, y, col=("7a5a72", "63486a"), dens=1.0, seed=3, face=-1, rot=0, w=0.30, h=0.105):
    r = _r.Random(seed); rows = int((z1 - z0) / h)
    for j in range(rows):
        x = x0 + (0 if j % 2 else -w / 2)
        while x < x1:
            a, b = max(x, x0), min(x + w, x1); x += w
            if b - a > 0.04 and r.random() < dens: box((b - a - 0.012, 0.035, h - 0.012), ((a + b) / 2, y + r.uniform(-.004, .006), z0 + (j + 0.5) * h), np.clip(mixc(col[0], col[1], r.random()) * r.uniform(.9, 1.1), 0, 1), b=0.010, seg=1, hi=0.35)

def shell():
    chunk("room")
    planks(outside_patches)
    # back wall
    box((14.4, 0.2, H), (0, 4.6, H / 2), WALL, b=0); box((14.4, 0.20, 0.05), (0, 4.60, H), CAP, b=0.0, base=True); box((14.4, 0.012, 0.03), (0, 4.496, H + 0.02), EDGE, b=0)
    bricks(-3.8, 3.3, 0.98, H - 0.10, 4.495)
    r = _r.Random(4)
    for k in range(26):                                    # a few bricks that show through the plaster at the sides
        x = 3.4 + r.random() * 3.5; z = 1.1 + int(r.random() * 13) * 0.105; box((0.27, 0.02, 0.093), (min(6.8, round(x / 0.3) * 0.3), 4.5, z), np.clip(mixc("75587a", "6a5078", r.random()), 0, 1), b=0.01, seg=1, hi=0.3)
    # side walls
    for s in (-1, 1):
        x = 7.1 * s
        if s < 0: box((0.2, 9.4, H), (x, 0, H / 2), WALL, b=0)
        else:                                               # windows over the lounge
            box((0.2, 9.4, 0.95), (x, 0, 0.475), WALL, b=0); box((0.2, 9.4, 0.42), (x, 0, H - 0.21), WALL, b=0)
            for y0, y1 in ((-4.7, -3.95), (-2.25, -1.85), (-0.15, 4.7)): box((0.2, y1 - y0, H - 0.95 - 0.42), (x, (y0 + y1) / 2, 0.95 + (H - 1.37) / 2), WALL, b=0)
            for y0, y1 in ((-3.95, -2.25), (-1.85, -0.15)): window(y0, y1)
        box((0.20, 9.2, 0.05), (x, -0.1, H), CAP, b=0, base=True); box((0.012, 9.0, 0.03), (x - 0.104 * s, 0, H + 0.02), EDGE, b=0)
    wainscot()
    # cut front wall with the entrance
    for a, b in ((-7.2, -1.35), (1.35, 7.2)):
        box((b - a, 0.2, 0.30), ((a + b) / 2, -4.6, 0.15), WALL2, b=0); box((b - a, 0.20, 0.04), ((a + b) / 2, -4.6, 0.30), CAP, b=0, base=True); box((b - a, 0.02, 0.30), ((a + b) / 2, -4.71, 0.15), "403a5c", b=0); box((b - a, 0.012, 0.025), ((a + b) / 2, -4.496, 0.315), EDGE, b=0)
def window(y0, y1):
    w, z0, z1 = y1 - y0, 0.95, H - 0.42
    with at((7.0, (y0 + y1) / 2, 0), -90):                  # now -y looks into the room... x runs along the wall
        fr = "d9c9a4"
        for x in (-w / 2, w / 2): box((0.07, 0.16, z1 - z0), (x, 0.05, z0), fr, "wood", base=True, b=0.01, long=2)
        box((0.045, 0.10, z1 - z0), (0, 0.07, z0), fr, "wood", base=True, b=0.008, long=2)
        for z in (z0, z1): box((w + 0.16, 0.20, 0.06), (0, 0.03, z), fr, "wood", b=0.012)
        box((w, 0.05, 0.035), (0, 0.07, (z0 + z1) / 2 + 0.2), fr, "wood", b=0.006); flat(w, z1 - z0, (0, 0.16, (z0 + z1) / 2), "ffffff", "win", uv=PIC["win_n"]); flat(w, z1 - z0, (0, 0.075, (z0 + z1) / 2), "a8c8ff", "glass")
def wainscot():
    c, c2 = "6b4636", "573628"
    def run(L, p, rot, gaps=()):
        with at(p, rot):
            def ok(x): return not any(a < x < b for a, b in gaps)
            n = int(L / 0.42); s = L / n
            for i in range(n):
                x = -L / 2 + (i + 0.5) * s
                if ok(x): box((s - 0.012, 0.03, 0.74), (x, -0.015, 0.10), vary(c, .05), "wood", base=True, b=0.006, long=2, seg=1); box((s - 0.14, 0.014, 0.54), (x, -0.034, 0.20), vary(c2, .05), "wood", base=True, b=0.006, long=2, seg=1)
            a = -L / 2
            for g in list(gaps) + [(L / 2, L / 2)]:
                b = g[0]
                if b - a > 0.05: box((b - a, 0.055, 0.11), ((a + b) / 2, -0.026, 0), "3d2822", "wood", base=True, b=0.008); box((b - a, 0.075, 0.055), ((a + b) / 2, -0.036, 0.86), "8a5c40", "wood", base=True, b=0.012)
                a = g[1]
    run(14.0, (0, 4.5, 0), 0); run(9.0, (-7.0, 0, 0), 90, ((0.32, 1.18),)); run(9.0, (7.0, 0, 0), -90)

def sign(x, z):
    chunk("room")
    with at((x, 4.45, z)):
        box((3.55, 0.06, 0.86), (0, 0, 0), "231f33", b=0.02, hi=0.5); box((3.43, 0.02, 0.74), (0, -0.035, 0), "17141f", b=0.01)
        for s in (-1, 1): box((0.05, 0.05, 0.5), (s * 1.2, 0.02, 0.5), INK, b=0.005)
        words("星 火 网 咖", 0.56, (0.28, -0.075, 0.0), "ffd84a", "glow", 0.030, a=0.50, font=FONT.replace("Heavy", "Medium"))      # thin strokes: from above the heavy ones run together
        flame_mark(0.56, (-1.34, -0.055, 0.0), 0, "ffd84a", "glow", a=0.62, d=0.02); box((2.35, 0.022, 0.022), (0.28, -0.07, -0.325), "ff5f8f", "glow", b=0.009, seg=1, a=0.9)
def tv(x, z):
    with at((x, 4.22, z), (0, 0, -10)):
        box((0.08, 0.34, 0.08), (0, 0.20, 0.05), INK, b=0.01); box((1.22, 0.05, 0.72), (0, 0.02, 0), INK, b=0.016, hi=0.6); screen("s_tv", 1.16, 0.655, (0, -0.0065, 0), a=0.34); box((0.7, 0.05, 0.4), (0, 0.06, 0), PLAST, b=0.02)
def aircon(x, z):
    with at((x, 4.5, z)):
        cushion((1.02, 0.26, 0.32), (0, -0.13, 0), "eef0f2", "m", puff=0.05, b=0.05); box((0.88, 0.02, 0.055), (0, -0.262, -0.095), "2c2e3a", b=0.006); [box((0.86, 0.10, 0.008), (0, -0.27, -0.075 - i * 0.022), "dfe3e8", b=0.002, seg=1, rot=(-28, 0, 0)) for i in range(2)]; box((0.10, 0.006, 0.03), (0.38, -0.262, 0.04), "6fe39a", "glow", b=0.004, seg=1, a=0.2)
        tube([(0.46, -0.10, -0.10), (0.60, -0.06, -0.14), (0.62, -0.05, 0.27)], 0.028, "d8dade", seg=7)
def clock(x, z):
    with at((x, 4.47, z)): lathe([(0, 0), (0.20, 0), (0.20, 0.035), (0.175, 0.040), (0.172, 0.022), (0, 0.022)], (0, 0, 0), INK, "m", 28, SIDE, cols=[INK, INK, "e8c04a", INK, "faf6ea"]); [box((0.012, 0.006, 0.03), (0.145 * math.sin(q), -0.026, 0.145 * math.cos(q)), INK, b=0, rot=(0, math.degrees(q), 0)) for q in [k * math.pi / 6 for k in range(12)]]; box((0.014, 0.006, 0.12), (0.026, -0.030, 0.045), INK, b=0.002, seg=1, rot=(0, 30, 0)); box((0.018, 0.006, 0.085), (-0.034, -0.030, 0.016), INK, b=0.002, seg=1, rot=(0, -65, 0)); ball(0.013, (0, -0.032, 0), RED, seg=8, rings=5)
def shelf(w, p, rot=0, col=WOOD3, d=0.22):
    with at(p, rot): box((w, d, 0.035), (0, -d / 2, 0), col, "wood", b=0.01); [box((0.025, d * 0.8, 0.10), (s * (w / 2 - 0.12), -d * 0.42, -0.06), INK, b=0.006) for s in (-1, 1)]

CUST = [(-2.85, "s_game0", "ff5a7a", "ffc83a"), (-1.55, "s_film", "3ad8c0", "5aa8ff"), (-0.25, "s_game2", "ffcf33", "ff8a5a"), (1.05, "s_doc", "8a7cff", "5ad8ff")]
def back_row():
    """four machines for guests along the wall, under the sign"""
    chunk("room"); y = 4.02; cx = -0.90; L = 5.50
    box((L, 0.80, 0.05), (cx, y, T - 0.05), "a56e47", "wood", base=True, b=0.016); box((L - 0.1, 0.035, 0.09), (cx, y - 0.32, T - 0.14), "6f4530", "wood", base=True, b=0.008); box((L - 0.16, 0.03, 0.42), (cx, y + 0.34, 0.12), "4a2f28", "wood", base=True, b=0.004)
    for i in range(5): box((0.055, 0.74, T - 0.05), (cx - L / 2 + 0.09 + i * (L - 0.18) / 4, y, 0), "6f4530", "wood", base=True, b=0.010, long=1)
    for i in range(3): x = (CUST[i][0] + CUST[i + 1][0]) / 2; box((0.030, 0.56, 0.30), (x, y + 0.10, T), "8a5c40", "wood", base=True, b=0.012, long=1); box((0.036, 0.56, 0.025), (x, y + 0.10, T + 0.30), TRIM, "wood", base=True, b=0.008, long=1)
    ch = [(TEAL, 6), (RED, -8), (TEAL, 14), (RED, -5)]
    for i, (x, s, c1, c2) in enumerate(CUST):
        with at((x, y + 0.12, T), [4, -2, 2, -5][i]): monitor(s, 0.80, 0.46, 0.40)
        keyboard((x - 0.04, y - 0.27, T), 0, 0.42, glow=c1 if i % 2 == 0 else None); mouse((x + 0.32, y - 0.25, T), -6, "e8e8f0" if i != 2 else "2b2a3a", pad=[NAVY, "4a2f5a", "2a4a4a", "5a2a34"][i]); tower((x + 0.42, y + 0.02, 0.0), 0, c1, c2)
        cable([(x, y + 0.24, T + 0.12), (x + 0.10, y + 0.34, T + 0.02), (x + 0.3, y + 0.36, T - 0.2), (x + 0.42, y + 0.28, 0.35)])
        gaming_chair((x, 3.36 - [0.0, 0.06, 0.03, 0.0][i], 0), 180 + ch[i][1], ch[i][0])
    with at((0.40, -0.48, 0)):
        can((-2.80, 4.28, T), RED); noodle((-1.42, 4.30, T)); headstand((-3.74, 4.62, T), 20, "e8ecf4"); headset((-0.15, 4.42, T + 0.01), 70, "ff9ab0"); chips(0, (0.25, 4.66, T), 14); can((1.10, 4.66, T), "3f9ad8"); can((1.19, 4.58, T), "3f9ad8"); paper_cup((-2.42, 4.70, T)); papers((1.20, 4.26, T), 12); headstand((-1.36, 4.72, T), -20, "3a3a52")
    # the wall above
    sign(-0.90, 1.98); poster("po_blade", 0.62, 0.86, (-3.30, 4.455, 1.62), (0, 1.5, 0)); poster("po_city", 0.62, 0.86, (1.42, 4.455, 1.62), (0, -1.5, 0)); clock(1.12, 2.40); tv(2.45, 1.94); aircon(-3.35, 2.42)

def counter():
    """周叔 stands behind it and looks into the room"""
    chunk("room"); HC = 0.62
    # front: x 4.1..7.6, y 2.2..2.85; a side piece closes it on the left
    cy = 2.05; x0, x1 = 3.65, 6.95; L = x1 - x0; cx = (x0 + x1) / 2
    box((L, 0.62, HC), (cx, cy, 0), "7a4a34", "wood", base=True, b=0.02)
    n = 11
    for i in range(n): box((L / n - 0.03, 0.03, HC - 0.16), (x0 + (i + 0.5) * L / n, cy - 0.32, 0.09), vary("a86a42", .06), "wood", base=True, b=0.010, long=2)
    box((L + 0.12, 0.80, 0.055), (cx, cy, HC), "d2a066", "wood", base=True, b=0.020); strip((L - 0.1, 0.02, 0.02), (cx, cy - 0.345, HC - 0.02), "ffd98a", 0.6); box((L, 0.04, 0.08), (cx, cy - 0.33, 0), "2a1f24", base=True, b=0.006)
    zt = HC + 0.055
    # till, cat, jar, bell, board of keys
    with at((4.45, cy + 0.12, zt), 176): box((0.40, 0.32, 0.10), (0, 0, 0), "3a3a4c", base=True, b=0.02); box((0.36, 0.18, 0.02), (0, -0.05, 0.11), "e8e8ee", b=0.006, rot=(12, 0, 0)); box((0.36, 0.05, 0.25), (0, 0.10, 0.12), INK, base=True, b=0.014, rot=(-12, 0, 0)); 
    with at((4.45, cy + 0.02, zt + 0.12)): box((0.28, 0.03, 0.10), (0, 0.02, 0.05), INK, base=True, b=0.01); box((0.22, 0.004, 0.05), (0, 0.003, 0.10), "6fe39a", "glow", b=0.004, a=0.22)
    lucky_cat((3.98, cy - 0.10, zt), 8, 1.15); lathe([(0, 0), (0.075, 0), (0.085, 0.012), (0.085, 0.13), (0.070, 0.15)], (4.95, cy - 0.14, zt), "bfe0ea", "glass", 18); lathe([(0.076, 0.148), (0.078, 0.170), (0, 0.176)], (4.95, cy - 0.14, zt), RED, "m", 18)
    for i in range(16): q = i * 2.4; ball(0.024, (4.95 + 0.044 * math.cos(q) * (i % 3) / 2 * 1.1, cy - 0.14 + 0.044 * math.sin(q) * (i % 3) / 2 * 1.1, zt + 0.025 + (i // 4) * 0.032), ["ff6b8a", "ffd24a", "6fe0a0", "6ab8ff"][i % 4], seg=8, rings=6)
    cup((5.32, cy + 0.10, zt), "f4f4ee", "c8323f"); book((5.66, cy - 0.02, zt), 14, "2f6a5a", (0.22, 0.30, 0.018)); with_pen = box((0.012, 0.15, 0.012), (5.80, cy - 0.04, zt + 0.02), RED, b=0.003, seg=1, rot=(0, 0, -30))
    with at((6.12, cy + 0.06, zt), -8): chips(1, (-0.16, 0.05, 0), 0); chips(2, (0.0, 0.06, 0), 4); chips(3, (0.16, 0.05, 0), -4); box((0.56, 0.20, 0.05), (0, 0.04, 0), "e8dcc0", base=True, b=0.01)
    cyl(0.16, 0.03, (6.68, cy, zt), "e8e8ee", "metal", 22); lathe([(0.145, 0), (0.145, 0.10), (0.10, 0.155), (0, 0.165)], (6.68, cy, zt + 0.03), "cfeaf4", "glass", 20)
    for i in range(5): q = i * 1.26; ball((0.048, 0.030, 0.026), (6.68 + 0.075 * math.cos(q), cy + 0.075 * math.sin(q), zt + 0.055), "c8783a", seg=9, rings=6, rot=(0, 0, i * 50))
    # left return with a flap
    box((0.50, 1.00, HC), (3.85, 2.86, 0), "7a4a34", "wood", base=True, b=0.02, long=1); box((0.62, 1.04, 0.055), (3.85, 2.90, HC), "d2a066", "wood", base=True, b=0.02, long=1); [box((0.03, 0.30, HC - 0.16), (3.588, 2.52 + i * 0.34, 0.09), vary("a86a42", .06), "wood", base=True, b=0.01, long=2) for i in range(3)]
    noodle((3.78, 3.16, zt), False); noodle((3.94, 3.20, zt), False); noodle((3.86, 3.17, zt + 0.122), False); 
    with at((3.85, 2.64, zt), -90): box((0.30, 0.24, 0.16), (0, 0, 0), "d8dade", base=True, b=0.02); box((0.18, 0.004, 0.10), (-0.04, -0.121, 0.08), "2c2e3a", b=0.004); box((0.05, 0.004, 0.10), (0.10, -0.121, 0.08), "9aa0ae", b=0.004)
    # behind: fridge, shelves with stock, the price board
    fridge((3.72, 4.16, 0)); stock((5.55, 4.49, 0))
    framed("menu", 1.02, 0.73, (4.95, 4.47, 2.12), 0, "3a2a24"); framed("po_night", 0.42, 0.57, (6.55, 4.475, 2.10), 0, INK, 0.02)
    pendant((4.55, 2.15, 1.72), 2.58, "a8403c"); pendant((6.10, 2.15, 1.72), 2.58, "a8403c")
    tube([(6.99, 2.15, 2.60), (3.80, 2.15, 2.60)], 0.026, "3a3650", "metal", 8, 1); tube([(3.80, 2.15, HC), (3.80, 2.15, 2.60)], 0.026, "3a3650", "metal", 8, 1); [ball(0.042, q_, "4a4666", "metal", 10, 7) for q_ in ((3.80, 2.15, 2.60), (6.97, 2.15, 2.60))]; cyl(0.07, 0.02, (3.80, 2.15, HC + 0.05), "3a3650", "metal", 14)      # the rail the lamps hang from: a post on the counter and the wall hold it
    stool((4.4, 1.22, 0), RED, 0.38); stool((5.4, 1.30, 0), RED, 0.38); stool((6.4, 1.20, 0), RED, 0.38)
def fridge(p):
    with at(p):
        c = "c42f3c"; box((0.92, 0.10, 1.92), (0, 0.27, 0.06), c, base=True, b=0.02)
        for s in (-1, 1): box((0.09, 0.62, 1.92), (s * 0.43, 0, 0.06), c, base=True, b=0.022, hi=0.45)
        box((0.95, 0.64, 0.30), (0, 0, 1.70), c, base=True, b=0.03, hi=0.45); box((0.95, 0.64, 0.24), (0, 0, 0.06), c, base=True, b=0.03, hi=0.45); box((0.80, 0.58, 0.06), (0, 0.02, 0), "1c1b28", base=True, b=0.01)
        box((0.80, 0.02, 1.46), (0, 0.205, 0.28), "eaf6ff", "glow", base=True, b=0, a=0.16); strip((0.74, 0.03, 0.03), (0, -0.22, 1.68), "ffffff", 0.55); words("冰镇汽水", 0.15, (0, -0.330, 1.85), "fff2cc", "m", 0.012)
        cs = ["f05a3c", "ffcf33", "4fc47e", "d85ab0", "4a8aff", "3ad0d0"]
        for r in range(4):
            z = 0.32 + r * 0.345; box((0.78, 0.44, 0.018), (0, 0.0, z - 0.018), "c8d8e4", "metal", base=True, b=0.004, seg=1); box((0.78, 0.012, 0.035), (0, -0.225, z - 0.010), "f4f8fa", base=True, b=0.002, seg=1)
            for i in range(8):
                x = -0.336 + i * 0.096; c = cs[(i // 2 + r * 2) % 6]
                for y in (-0.15, -0.04): (bottle if r != 1 else can)((x, y, z), c)
        flat(0.80, 1.46, (0, -0.262, 1.01), "cfe8ff", "glass"); box((0.03, 0.05, 0.62), (0.36, -0.285, 0.70), "e8e8ee", "metal", base=True, b=0.012)
def stock(p):
    with at(p):
        W = 2.75
        for s in (-1, 0, 1): box((0.04, 0.34, 1.62), (0.10 + s * (W / 2 - 0.02), -0.18, 0), "6f4530", "wood", base=True, b=0.008, long=2)
        box((W, 0.02, 1.60), (0.10, -0.015, 0), "4a3230", "wood", base=True, b=0); r = _r.Random(8)
        for i, z in enumerate((0.10, 0.52, 0.90, 1.26, 1.62)): box((W, 0.36, 0.035), (0.10, -0.18, z), "b07a4c", "wood", b=0.01)
        for z, kind in ((0.54, "noodle"), (0.92, "chips"), (1.28, "mix")):
            for h in (-1, 1):
                a = 0.10 + (h - 1) * W / 4 + 0.10
                for i in range(8):
                    x = a + i * 0.160
                    if kind == "noodle":
                        if (h, i) not in ((1, 6), (1, 7)): noodle((x, -0.20, z), False); 
                        if (i + h) % 3 != 0 and i < 7: noodle((x + 0.01, -0.21, z + 0.122), False)
                    elif kind == "chips": chips((i // 2 + (h > 0) * 2) % 4, (x, -0.22, z), r.uniform(-6, 6), 1.05)
                    elif h < 0: bottle((x, -0.20, z), ["c8783a", "4aa8e8", "4fc47e"][i // 3], h=0.24)
                    elif i < 5: book((x * 1.0, -0.18, z), 0, ["c8483f", "3f7ab0", "e0a83a", "4a9a7a", "7a5aa8"][i], (0.05, 0.20, 0.24)) if i < 4 else trophy((x + 0.05, -0.18, z), 0.24)
                    elif i == 6: lucky_cat((x, -0.18, z), 0, 0.8)
        for x in (-1.05, -0.52, 0.62, 1.08): carton((0.42, 0.28, 0.30), (x + 0.1, -0.20, 0.12), 0, vary("b98a56", .08))
        for x, c in ((-1.2, "c8483f"), (0.9, "3f7ab0")): carton((0.5, 0.28, 0.24), (x + 0.2, -0.18, 1.64), 4, vary("c49a62", .06))
        plant((1.25, -0.18, 1.64), 0.42, "c8604a", "bush", 4)

def left_door():
    """洗手间"""
    chunk("room")
    with at((-6.985, 0.75, 0), 90):
        w, h = 0.72, 1.72; box((w, 0.05, h), (0, -0.01, 0), "7f9a94", "wood", base=True, b=0.012, long=2); [box((w - 0.24, 0.012, 0.55), (0, -0.038, z), "6b8680", "wood", base=True, b=0.008, long=2) for z in (0.22, 0.96)]
        for s in (-1, 1): box((0.09, 0.10, h + 0.09), (s * (w / 2 + 0.045), -0.02, 0), "3d2822", "wood", base=True, b=0.012, long=2)
        box((w + 0.26, 0.10, 0.09), (0, -0.02, h), "3d2822", "wood", base=True, b=0.012); ball(0.030, (0.27, -0.075, 0.84), TRIM, "metal", 10, 7); box((0.46, 0.05, 0.15), (0, -0.05, h + 0.20), "20404a", b=0.012); words("洗手间", 0.105, (0, -0.080, h + 0.20), "9ff0e4", "glow", 0.008, a=0.35)
def front():
    """inside the entrance, and the street before it"""
    chunk("room")
    box((2.70, 0.26, 0.06), (0, -4.60, -0.052), "8a7a86", b=0.012); box((2.70, 0.05, 0.012), (0, -4.50, 0.004), "b8a890", "metal", b=0.003, seg=1)
    ground(2.0, 1.05, (0, -3.82, 0.012), "ffffff", "pic", uv=PIC["mat"]); box((2.06, 1.11, 0.010), (0, -3.82, 0), "24252c", base=True, b=0.004, seg=1)
    for s in (-1, 1):                                     # glass doors, open to the outside
        box((0.10, 0.22, 0.42), (s * 1.32, -4.6, 0), "3a3a4c", base=True, b=0.014, hi=0.5)
        with at((s * 1.26, -4.68, 0), s * 78): box((1.02, 0.05, 0.10), (-s * 0.52, 0, 0.02), "3a3a4c", base=True, b=0.01, hi=0.5); box((1.02, 0.05, 0.035), (-s * 0.52, 0, 0.50), "3a3a4c", base=True, b=0.008, hi=0.5); [box((0.05, 0.05, 0.50), (-s * q, 0, 0.02), "3a3a4c", base=True, b=0.01, hi=0.5) for q in (0.03, 1.01)]; flat(0.92, 0.40, (-s * 0.52, 0, 0.31), "a8d8ff", "glass")
    plant((-1.85, -4.12, 0), 0.85, "e2dccb", "palm", 3); 
    with at((1.90, -4.15, 0)): lathe([(0, 0), (0.13, 0), (0.15, 0.36), (0.135, 0.36), (0.12, 0.05), (0, 0.05)], (0, 0, 0), "4a4c5a", "metal", 16); [tube([(0.05 * math.cos(q), 0.05 * math.sin(q), 0.06), (0.10 * math.cos(q), 0.10 * math.sin(q), 0.55)], [0.022, 0.030], c, "cloth", 7, 1) or tube([(0.10 * math.cos(q), 0.10 * math.sin(q), 0.55), (0.12 * math.cos(q), 0.12 * math.sin(q), 0.66), (0.17 * math.cos(q), 0.17 * math.sin(q), 0.66), (0.17 * math.cos(q), 0.17 * math.sin(q), 0.60)], 0.012, WOOD, "m", 6, 3) for q, c in ((0.6, RED), (2.6, "3f74c8"), (4.4, "2a2a38"))]
    with at((2.92, -4.02, 0), -62):                        # shared power banks: every place like this has one
        box((0.50, 0.32, 0.92), (0, 0, 0), "2fae9e", base=True, b=0.03, hi=0.4); box((0.40, 0.01, 0.44), (0, -0.16, 0.10), "1c2a34", base=True, b=0.006); [box((0.16, 0.02, 0.035), (-0.09 + 0.18 * (i % 2), -0.166, 0.14 + (i // 2) * 0.075), "f4f6f8" if i not in (3, 6) else "2c3a44", base=True, b=0.004, seg=1) for i in range(10)]; box((0.38, 0.03, 0.24), (0, 0.02, 0.92), INK, base=True, b=0.012, rot=(-20, 0, 0)); flat(0.33, 0.19, (0, -0.030, 1.04), "8ff0dc", "glow", rot=(-20, 0, 0), a=0.16); words("充电宝", 0.125, (0, -0.166, 0.68), "f4f6f8", "m", 0.006)
def street():
    chunk("street"); r = _r.Random(2)
    for i in range(-24, 25):                              # pavers
        for j in range(3): x = i * 0.62 + (0.31 if j % 2 else 0); box((0.60, 0.50, 0.08), (x, -4.97 - j * 0.52, -0.09), np.clip(mixc("5c5a6c", "6c687c", r.random()) * r.uniform(.92, 1.06), 0, 1), b=0.012, seg=1, hi=0.3)
    box((30.0, 0.20, 0.16), (0, -6.42, -0.13), "8a8698", b=0.02, seg=1); box((30.0, 3.2, 0.05), (0, -8.10, -0.20), "2a2936", b=0); [box((1.1, 0.12, 0.004), (-12.5 + i * 2.5, -7.60, -0.173), "c9c4b0", b=0) for i in range(11)]
    box((3.0, 0.42, 0.10), (0, -4.92, -0.06), "77738a", b=0.02)
    for s in (-1, 1): box((0.3, 9.4, 0.9), (s * 7.35, 0.0, -0.5), "34304e", b=0)
    box((15.0, 0.3, 0.9), (0, 4.85, -0.5), "34304e", b=0)
    with at((-2.45, -5.25, -0.05), 10):                  # light box on the pavement
        for x in (-0.24, 0.24): box((0.05, 0.36, 0.05), (x, 0, 0), INK, base=True, b=0.01)
        box((0.62, 0.16, 0.96), (0, 0, 0.06), INK, base=True, b=0.02, hi=0.5); [flat(0.54, 0.87, (0, q * 0.0815, 0.54), "ffffff", "shine", (0, 0, 0 if q < 0 else 180), uv=PIC["lightbox"], a=0.34) for q in (-1, 1)]
    scooter((3.05, -5.45, -0.05), 24); 
    for x, q, c in ((4.78, 38, "4fb89a"), (5.42, 46, "4aa8e8"), (6.10, 31, "4fb89a")): bike((x, -5.42, -0.05), q, c)
    with at((-5.3, -5.5, -0.05)): box((1.5, 0.42, 0.40), (0, 0, 0), "4c4a5c", base=True, b=0.03); box((1.36, 0.30, 0.02), (0, 0, 0.39), "33241e", b=0); [plant((-0.5 + i * 0.5, 0, 0.16), 0.62, "4c4a5c", "bush", 6 + i) for i in range(3)]
    with at((0.9, -5.85, -0.052)): lathe([(0, 0), (0.26, 0), (0.27, 0.006), (0, 0.007)], (0, 0, 0), "3a3846", "metal", 24)
def roofs():
    """the neighbours, seen from above: quiet and dark, so that the room is the only bright thing"""
    chunk("around"); r = _r.Random(12)
    def block(x0, x1, y0, y1, z, c, front=False):
        cx, cy, w, d = (x0 + x1) / 2, (y0 + y1) / 2, x1 - x0, y1 - y0; box((w, d, z + 0.5), (cx, cy, (z - 0.5) / 2), c, b=0.0)
        for sx, sy, px, py in ((w, 0.16, cx, y0 + 0.08), (w, 0.16, cx, y1 - 0.08), (0.16, d - 0.32, x0 + 0.08, cy), (0.16, d - 0.32, x1 - 0.08, cy)): box((sx, sy, 0.22), (px, py, z), shade(c, 1.35), base=True, b=0.02, seg=1)
        if front:                                          # shutters and a dead sign towards the street
            n = max(1, int(w / 1.9))
            for i in range(n):
                x = x0 + (i + 0.5) * w / n; box((w / n - 0.3, 0.04, 1.35), (x, y0 - 0.01, 0), "4a4a60", base=True, b=0.0); [box((w / n - 0.34, 0.03, 0.025), (x, y0 - 0.035, 0.1 + k * 0.12), "5c5c74", b=0.006, seg=1) for k in range(11)]; box((w / n - 0.2, 0.14, 0.34), (x, y0 - 0.06, 1.48), ["3c3a5a", "4a3448", "34465a"][i % 3], base=True, b=0.02, seg=1)
    def ac(x, y, z, q=0):
        with at((x, y, z), q): box((0.62, 0.36, 0.46), (0, 0, 0.06), "8a8ca4", base=True, b=0.03); lathe([(0.15, 0), (0.17, 0.012), (0.15, 0.02)], (-0.08, -0.182, 0.29), "5a5c74", "m", 18, SIDE); lathe([(0, 0), (0.14, 0)], (-0.08, -0.186, 0.29), "2c2c3c", "m", 14, SIDE); [box((0.05, 0.36, 0.06), (sx, 0, 0), "3c3c50", base=True, b=0.004, seg=1) for sx in (-0.2, 0.2)]
    def tank(x, y, z): cyl(0.42, 0.86, (x, y, z + 0.18), "6c7088", seg=22, b=0.05); [box((0.06, 0.06, 0.2), (x + 0.28 * a, y + 0.28 * b_, z), "3c3c50", base=True, b=0) for a in (-1, 1) for b_ in (-1, 1)]
    L = (-13.6, -7.42); R_ = (7.42, 13.6)
    block(-10.4, L[1], -4.62, 1.6, 2.05, "544a5e", True); block(-10.4, L[1], 1.75, 9.6, 2.35, "4a465e"); block(-14, -10.55, -4.62, 9.6, 1.55, "5a4a50", True)
    block(R_[0], 10.8, -4.62, 0.4, 1.85, "4c4a66", True); block(R_[0], 10.8, 0.55, 9.6, 2.45, "5a4c54"); block(10.95, 14, -4.62, 9.6, 2.10, "464860", True); block(-7.3, -0.6, 4.95, 9.6, 1.9, "504a5c"); block(-0.45, 7.3, 4.95, 9.6, 2.2, "5c4e52")
    for x, y, z, q in ((-9.6, -3.4, 2.05, 20), (-8.4, 0.6, 2.05, 90), (-9.2, 3.0, 2.35, 0), (9.4, -3.6, 1.85, -90), (8.5, 2.2, 2.45, 10), (9.7, 2.2, 2.45, 10), (-4.6, 6.1, 1.9, 0), (3.2, 6.0, 2.2, 180), (12.2, -2.0, 2.1, 40), (-12.2, -1.4, 1.55, -30)): ac(x, y, z, q)
    tank(-8.6, 4.8, 2.35); tank(9.9, 5.0, 2.45); tank(-2.2, 6.6, 1.9)
    for x, y, z, w, d_, c in ((-8.9, -1.6, 2.05, 1.3, 0.9, "ffcf7a"), (8.95, -1.5, 1.85, 1.3, 0.9, "ffc070"), (5.4, 6.2, 2.2, 1.2, 0.8, "8fc8ff"), (-9.0, 7.2, 2.35, 1.2, 0.8, "ffcf7a"), (12.3, 1.6, 2.1, 1.1, 0.8, "ffcf7a")):
        box((w, d_, 0.16), (x, y, z), "5c5a80", base=True, b=0.02, seg=1); box((w - 0.14, d_ - 0.14, 0.02), (x, y, z + 0.16), c, "glow", base=True, b=0.0, a=0.05); [box((0.035, d_ - 0.12, 0.04), (x + k * (w - 0.14) / 3, y, z + 0.17), "6e6c94", base=True, b=0.006, seg=1) for k in (-0.5, 0.5)]; box((w - 0.12, 0.035, 0.04), (x, y, z + 0.17), "6e6c94", base=True, b=0.006, seg=1)
    r = _r.Random(5)
    for x0, y0, x1, y1, z in ((-9.9, 5.9, -7.8, 6.9, 2.35), (7.9, 6.0, 10.3, 6.6, 2.45), (-10.0, -0.6, -8.0, 0.2, 2.05)):          # washing lines
        for x, y in ((x0, y0), (x1, y1)): box((0.05, 0.05, 1.0), (x, y, z), "8a88a8", "metal", base=True, b=0.01, seg=1); box((0.36, 0.04, 0.04), (x, y, z + 0.96), "8a88a8", "metal", base=True, b=0.01, seg=1)
        for o in (-0.13, 0.13):
            tube([(x0, y0 + o, z + 0.98), ((x0 + x1) / 2, (y0 + y1) / 2 + o, z + 0.92), (x1, y1 + o, z + 0.98)], 0.006, "b8b6cc", seg=4); k = 0.14
            while k < 0.84: w = r.uniform(0.24, 0.42); u = k; flat(w, r.uniform(0.32, 0.52), (x0 + (x1 - x0) * u, y0 + (y1 - y0) * u + o, z + 0.72), r.choice(["d8d4e4", "7a9ac8", "c87a8a", "d8b070", "8ab0a0"]), "cloth", (-24, 0, math.degrees(math.atan2(y1 - y0, x1 - x0))), nx=5, bend=lambda u_, v_: 0.02 * math.sin(u_ * 9)); k += r.uniform(0.20, 0.30)
    for x, y, z, n in ((-8.0, -3.2, 2.05, 3), (10.0, -0.4, 1.85, 2), (7.9, 8.2, 2.45, 3), (-3.6, 7.4, 1.9, 3)):                                # pots, a vent pipe
        [plant((x + i * 0.36, y, z), 0.55, "7a6a78", "bush", 50 + i + int(x)) for i in range(n)]
    for x, y, z in ((-9.9, 1.0, 2.05), (10.2, 3.2, 2.45), (-10.0, 8.6, 2.35)): cyl(0.10, 0.55, (x, y, z), "8a88a8", "metal", 12); lathe([(0.17, 0.55), (0.17, 0.60), (0.0, 0.72)], (x, y, z), "9a98b8", "metal", 14)
    for pts in ([(-9.8, 0.9, 2.08), (-9.0, -0.4, 2.08), (-7.6, -0.6, 2.08)], [(8.2, 1.2, 2.48), (8.4, 3.4, 2.48), (9.9, 4.2, 2.48)]): tube(pts, 0.05, "4c4c64", seg=7)
def wheel(r, p, t=0.05, rim="d8dade"): lathe([(r - t, -t * 0.5), (r - t * 0.3, -t * 0.55), (r, -t * 0.2), (r, t * 0.2), (r - t * 0.3, t * 0.55), (r - t, t * 0.5)], p, "17161f", "m", 22, SIDE); lathe([(0, -0.02), (0.05, -0.02), (0.06, 0.0), (0.05, 0.02), (0, 0.02)], p, rim, "metal", 10, SIDE)
def scooter(p, rot):
    """the one 大熊 delivers food with"""
    with at(p, rot):
        c = "d8533f"
        for x in (-0.48, 0.50): wheel(0.17, (x, 0, 0.17), 0.07); lathe([(0.06, -0.012), (0.11, 0), (0.06, 0.012)], (x, 0, 0.17), "8a8c98", "metal", 14, SIDE)
        cushion((0.62, 0.24, 0.12), (0.02, 0, 0.18), "2b2a3a", "m", puff=0.1, b=0.04); cushion((0.50, 0.28, 0.26), (-0.36, 0, 0.42), c, "m", puff=0.3, b=0.09); cushion((0.52, 0.24, 0.09), (-0.30, 0, 0.585), "24232f", "cloth", puff=0.4, b=0.04); cushion((0.12, 0.34, 0.50), (0.36, 0, 0.44), c, "m", puff=0.3, b=0.055, rot=(0, -16, 0)); tube([(0.42, 0, 0.55), (0.30, 0, 0.84)], 0.024, INK, seg=8, sub=1); tube([(0.26, -0.22, 0.88), (0.30, 0, 0.84), (0.26, 0.22, 0.88)], 0.018, INK, seg=7, sub=4); [tube([(0.26, q * 0.22, 0.88), (0.255, q * 0.30, 0.885)], 0.024, "5a5a6a", seg=7, sub=1) for q in (-1, 1)]; cushion((0.14, 0.20, 0.14), (0.38, 0, 0.78), c, "m", puff=0.3, b=0.05); lathe([(0, 0), (0.045, 0), (0.05, 0.02)], (0.455, 0, 0.78), "fff2c8", "glow", 12, (0, 90, 0), 0.4)
        box((0.40, 0.42, 0.38), (-0.56, 0, 0.64), "2f8fd8", base=True, b=0.03, hi=0.4); box((0.42, 0.44, 0.07), (-0.56, 0, 1.0), "2676b8", base=True, b=0.02, hi=0.4); [words("外卖", 0.17, (-0.56, q * 0.214, 0.84), "ffffff", "m", 0.008, (90, 0, 0 if q < 0 else 180)) for q in (-1, 1)]
def bike(p, rot, c):
    with at(p, rot):
        for x in (-0.36, 0.36): lathe([(0.225, -0.014), (0.245, -0.010), (0.245, 0.010), (0.225, 0.014)], (x, 0, 0.245), "17161f", "m", 22, SIDE); lathe([(0.215, -0.008), (0.226, 0), (0.215, 0.008)], (x, 0, 0.245), "d8dade", "metal", 22, SIDE); [tube([(x, 0, 0.245), (x + 0.215 * math.cos(q), 0, 0.245 + 0.215 * math.sin(q))], 0.004, "c8ccd4", "metal", 4, 1) for q in [k * math.pi / 4 for k in range(8)]]
        for a, b in (((-0.36, 0.245), (-0.06, 0.22)), ((-0.36, 0.245), (-0.14, 0.50)), ((-0.06, 0.22), (-0.16, 0.60)), ((-0.06, 0.22), (0.26, 0.54)), ((-0.14, 0.50), (0.26, 0.56)), ((0.36, 0.245), (0.24, 0.66))): tube([(a[0], 0, a[1]), (b[0], 0, b[1])], 0.018, c, seg=7, sub=1)
        cushion((0.20, 0.12, 0.05), (-0.17, 0, 0.63), "24232f", "cloth", puff=0.3); tube([(0.20, -0.18, 0.72), (0.24, 0, 0.68), (0.20, 0.18, 0.72)], 0.014, INK, seg=6, sub=3); box((0.18, 0.22, 0.14), (0.38, 0, 0.55), c, base=True, b=0.02)
def sconce(p, rot):
    with at(p, rot): box((0.12, 0.03, 0.22), (0, -0.015, 0), INK, b=0.01); tube([(0, -0.03, -0.02), (0, -0.13, -0.05), (0, -0.15, 0.02)], 0.010, "c8a050", "metal", 7, 4); lathe([(0.035, 0.02), (0.085, 0.17)], (0, -0.15, 0), "ffe2a4", "shade", 18, a=0.9); lathe([(0.033, 0.02), (0.082, 0.17)][::-1], (0, -0.15, 0), "fff2cc", "shade", 18, a=0.9); lathe([(0, 0.015), (0.036, 0.02), (0.03, 0.0)][::-1], (0, -0.15, 0), "c8a050", "metal", 14)
def side_walls():
    chunk("room")
    for r_, z in ((0.032, 2.44), (0.020, 2.34)): tube([(-6.94, -4.4, z), (-6.94, 0.0, z), (-6.94, 4.4, z)], r_, "8a86a4", "metal", 8, 1)
    for y in (-3.8, -2.2, -0.6, 1.9, 3.5): box((0.10, 0.05, 0.22), (-6.95, y, 2.40), "4a4862", b=0.008)
    tube([(-6.94, -0.45, 2.34), (-6.94, -0.45, 1.6), (-6.94, -0.45, 1.22)], 0.018, "8a86a4", "metal", 8, 1); box((0.06, 0.26, 0.34), (-6.96, -0.45, 1.14), "6c6a86", b=0.012); box((0.012, 0.16, 0.05), (-6.925, -0.45, 1.20), YEL, b=0.004)
    for y in (-3.55, 2.45): sconce((-6.995, y, 1.72), 90)
    for i, (k, z, t) in enumerate((("photo0", 1.66, 2), ("photo1", 1.52, -2), ("photo2", 1.68, 1))): framed(k, 0.26, 0.31, (-6.985, -2.85 + i * 0.38, z), (0, t, 90), ["3a2a24", "d8c8a0", "3a2a24"][i], 0.02)
    pic("calendar", 0.30, 0.38, (-6.985, 1.42, 1.42), 90); sconce((6.995, 0.35, 1.80), -90)
def room():
    shell(); side_walls(); back_row(); counter(); left_door(); front(); street(); roofs()
    chunk("room")                                         # the honours shelf between the guests and the studio: grows with the career in the game
    # left wall between data room and studio is the wash room; the rest of the walls
    poster("po_frost", 0.52, 0.72, (6.985, 1.95, 1.62), (0, 0, -90)); poster("po_seer", 0.52, 0.72, (6.985, 1.22, 1.58), (0, 2, -90)); framed("po_smoke", 0.30, 0.30, (6.98, 2.62, 1.70), -90, "d8d4c8", 0.015)
