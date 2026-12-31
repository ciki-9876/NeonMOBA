"""剧情用的三个场景：旧机房 lab、礼堂舞台 hall、礼堂门口的台阶 gate（黑色的车 gate_car 是单独一块，会开走）。做法和网吧一样：建模 → 烘焙 → art/cafe/*.glb、*_n.png、*_d.png。
   /tmp/bv/bin/python tools/cafe3d/sets.py look lab [cam=a] [day] [w=800] [s=16]
   /tmp/bv/bin/python tools/cafe3d/sets.py bake lab hall gate [s=48]
   人的座位和站位在 ui/story/sets.gd，改了家具位置两边都要改。"""
import sys, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import build as B, kit
from zones import *
from kit import chunk
import random as _r
SIZE = {"lab": 1536, "hall": 2048, "gate": 1536, "gate_car": 256}

def desk_pc(x, y, back, col="d8d4c8", key="s_game0", chair=None, tw=True):
    """one place: back = True looks to -y (towards us), the picture then shows to +y"""
    q = 1 if back else -1
    with at((x, y, 0), 0 if back else 180):
        with at((0, -0.72, T), 180): monitor(key, 0.50, 0.31, 0.30, col)
        keyboard((0.02, -0.40, T), 180, 0.36, col, "f0ece0" if col == "d8d4c8" else "4a4a60"); mouse((-0.27, -0.40, T), 180, "f0ece0" if col == "d8d4c8" else "e8e8f0", "4a5a6a")
        if tw: tower((0.30, -0.66, 0), 180, body=col, h=0.40)
        if chair: chair()

def lab():
    chunk("lab"); r = _r.Random(3); W, D, H = 4.2, 3.0, 2.75
    for i in range(17):                                                   # vinyl tiles, worn
        for j in range(13): box((0.496, 0.496, 0.03), (-4.0 + i * 0.5, -3.0 + j * 0.5, -0.015), np.clip(mixc("b9b7a4", "93a596", ((i + j) % 2)) * r.uniform(.90, 1.05), 0, 1), b=0.003, seg=1, hi=0.15)
    paint, plaster = "6f9a86", "d6d2c4"
    def wall(L, p, rot, holes=()):
        with at(p, rot):
            xs = [-L / 2] + [v for h in holes for v in h[:2]] + [L / 2]
            for a, b in zip(xs[0::2], xs[1::2]): box((b - a, 0.16, H), ((a + b) / 2, 0.08, H / 2), plaster, b=0); box((b - a, 0.012, 1.02), ((a + b) / 2, -0.004, 0.51), paint, b=0); box((b - a, 0.016, 0.035), ((a + b) / 2, -0.008, 1.03), "3f6a58", b=0); box((b - a, 0.03, 0.10), ((a + b) / 2, -0.012, 0.05), "4a4640", b=0.004)
            for a, b, z0, z1 in holes:
                m = (a + b) / 2; box((b - a, 0.16, z0), (m, 0.08, z0 / 2), plaster, b=0) if z0 > 0 else None; box((b - a, 0.16, H - z1), (m, 0.08, (H + z1) / 2), plaster, b=0)
                if z0 > 0: box((b - a, 0.012, min(z0, 1.02)), (m, -0.004, min(z0, 1.02) / 2), paint, b=0); box((b - a, 0.03, 0.10), (m, -0.012, 0.05), "4a4640", b=0.004)
    wall(8.4, (0, D, 0), 0); wall(6.2, (-W, 0, 0), 90, ((-2.1, -0.4, 0.95, 2.2), (0.3, 2.0, 0.95, 2.2))); wall(6.2, (W, 0, 0), -90, ((0.9, 1.9, 0.0, 2.05),))
    for y in (-1.25, 1.15):                                               # aluminium windows, the night behind
        with at((-W, y, 0), 90):
            w, z0, z1 = 1.7, 0.95, 2.2
            for x in (-w / 2, 0, w / 2): box((0.05, 0.12, z1 - z0), (x, 0.04, z0), "c8ccd4", "metal", base=True, b=0.006)
            for z in (z0, z1): box((w + 0.05, 0.14, 0.05), (0, 0.04, z), "c8ccd4", "metal", b=0.006)
            box((w + 0.2, 0.24, 0.04), (0, -0.06, z0 - 0.03), "e8e4d8", b=0.01); flat(w, z1 - z0, (0, 0.13, (z0 + z1) / 2), "ffffff", "win", uv=PIC["win_n"]); flat(w, z1 - z0, (0, 0.055, (z0 + z1) / 2), "a8c8ff", "glass")
            for s in (-1, 1): [box((0.05, 0.05, 1.42), (s * (w / 2 + 0.06 + k * 0.045), -0.06 - 0.015 * (k % 2), 0.86), shade("7a94b8", 0.85 + 0.15 * (k % 2)), "cloth", base=True, b=0.018) for k in range(5)]
    plant((-3.98, 0.02, 1.0), 0.30, "c8604a", "bush", 4) if False else None
    with at((W, -1.4, 0), -90):                                            # the door to the corridor
        box((0.98, 0.05, 2.03), (0, 0.06, 0), "a8784a", "wood", base=True, b=0.01, long=2); box((0.36, 0.012, 0.42), (0, 0.030, 1.55), "dfe8d0", "glow", b=0.004, a=0.12); [box((0.08, 0.20, 2.10), (s * 0.52, 0.02, 0), "8a6040", "wood", base=True, b=0.01, long=2) for s in (-1, 1)]; box((1.12, 0.20, 0.08), (0, 0.02, 2.04), "8a6040", "wood", base=True, b=0.01); ball(0.028, (-0.38, 0.01, 1.0), "d8c07a", "metal", 10, 7)
    # the double row in the middle
    for y in (-0.36, 0.36): 
        with at((-0.75, y, 0)): table(4.3, 0.70, T, "c9b48a", "steel", 0.04)
    box((4.2, 0.02, 0.20), (-0.75, 0, T), "9aa4a0", base=True, b=0.006)
    CH = ["3f6fae", "3f6fae", "c8504a", "3f6fae"]
    for i, x in enumerate((-2.25, -1.25, -0.25, 0.75)):
        desk_pc(x, 1.12, True, key=["s_game1", "s_desk", "s_game3", "s_off"][i], col="d8d4c8" if i % 2 else "2f2f3a"); desk_pc(x, -1.12, False, key=["s_game2", "s_game4", "s_game0", "s_off"][i], col="2f2f3a" if i % 2 else "d8d4c8")
        plastic_chair((x, 1.12, 0), 0, CH[i]); plastic_chair((x, -1.12, 0), 180, CH[3 - i]) if i != 3 else plastic_chair((x + 0.35, -1.45, 0), 205, "3f6fae")
    for x, y, c in ((-1.72, 0.22, RED), (0.28, -0.20, "4aa8e8"), (-0.72, 0.20, "5ad08a")): can((x, y, T), c)
    papers((1.18, 0.30, T), 20); noodle((1.12, -0.32, T), False); cable([(-2.8, 0, 0.5), (-2.95, 0.1, 0.2), (-2.9, 0.5, 0.02), (-3.6, 0.9, 0.02), (-4.1, 1.1, 0.02)], "2a2a34"); cable([(1.4, 0, 0.5), (1.6, -0.1, 0.1), (2.2, -0.6, 0.02), (3.4, -0.4, 0.02), (4.1, -0.3, 0.02)], "d8d4c8")
    # back wall: board, slogans, the old air conditioner nobody may switch off
    whiteboard("wb_plan", (2.55, 2.30, 0), -14, 1.55, 0.95, 0.70)
    with at((-0.75, D, 0)): words("爱护设备  人走断电", 0.24, (0, -0.012, 2.28), "c8322c", depth=0.012)
    with at((-3.05, D, 1.62)): box((0.62, 0.02, 0.84), (0, -0.012, 0), "1c3f86", b=0.004); words("天穹", 0.25, (0, -0.028, 0.16), "e8f4ff", depth=0.006); words("SKYVAULT", 0.075, (0, -0.028, -0.04), "7fd8ff", depth=0.004); box((0.62, 0.006, 0.10), (0, -0.024, -0.30), "57b6f0", b=0.001); box((0.13, 0.03, 0.11), (0.27, -0.03, 0.38), "d6d2c4", b=0.004, rot=(0, 40, 0))
    aircon(1.05 - 0.0, 2.42) if False else None
    with at((1.15, D, 2.32)): cushion((1.02, 0.26, 0.30), (0, -0.13, 0), "e6e0cc", "m", puff=0.05, b=0.05); box((0.88, 0.02, 0.05), (0, -0.262, -0.09), "2c2e3a", b=0.006); box((0.20, 0.004, 0.15), (-0.28, -0.268, 0.03), "fff2a8", b=0.001); words("坏了 别关", 0.036, (-0.28, -0.272, 0.03), "3a3040", depth=0.002)
    with at((-1.95, 2.72, 0)):                                            # a glass cabinet with two old cups
        box((1.05, 0.42, 1.12), (0, 0, 0), "a8875c", "wood", base=True, b=0.014); box((0.95, 0.02, 0.50), (0, -0.205, 0.56), "3a3228", base=True, b=0.004); trophy((-0.22, -0.19, 0.58), 0.24, "c8b070"); trophy((0.18, -0.19, 0.58), 0.19, "b8b8c0"); box((0.90, 0.03, 0.02), (0, -0.20, 0.57), "d8c8a0", "wood", b=0.003)
        for i, c in enumerate(("c8483f", "3f7ab0", "d8b050", "5a8a5a")): book((-0.36 + i * 0.05, 0.02, 1.12), 90, c, (0.20, 0.05, 0.26))
        carton((0.40, 0.30, 0.24), (0.24, 0.0, 1.12), 8)
    for i in range(3): plastic_chair((3.45, 0.55, i * 0.11), -90, "3f6fae")
    fan((-3.55, -0.05, 0), 60, "8aa0a8"); bin_((3.75, 2.55, 0), "4a6a8a"); carton((0.55, 0.42, 0.36), (3.55, 1.35, 0), 12, open_=True); crt_at((3.50, 1.90, 0))
    with at((0, 0, H), (180, 0, 0)): ground(8.4, 6.2, (0, 0, 0), "c8c6ba")                # seen only from below
    with at((0, -3.02, 0), 180): flat(8.4, 1.03, (0, 0, 0.515), paint); flat(8.4, H - 1.03, (0, 0, 1.03 + (H - 1.03) / 2), plaster); poster("po_city", 0.52, 0.72, (1.6, -0.01, 1.62), (0, 2, 0)); poster("po_frost", 0.52, 0.72, (-1.4, -0.01, 1.60), (0, -2, 0))
    for x in (-2.0, 1.6):                                                  # two tubes of light, one of them tired
        for y in (-0.9, 1.2): box((1.25, 0.14, 0.05), (x, y, 2.70), "e8ecea", b=0.012); box((1.15, 0.07, 0.03), (x, y, 2.665), "f2fff6", "glow", b=0.012, a=0.85 if (x, y) != (1.6, 1.2) else 0.30)
def crt_at(p):
    with at(p, -70): box((0.62, 0.50, 0.52), (0, 0, 0), "8a7a60", "wood", base=True, b=0.01)
    with at((p[0], p[1], p[2] + 0.52), -70): crt("s_off")

def hall():
    chunk("hall"); r = _r.Random(8); H = 4.7
    n = 24
    for i in range(n):                                                     # the stage
        y = -2.6 + (i + 0.5) * 0.25; x = -6.6 - r.random() * 1.5
        while x < 6.6:
            L = r.uniform(1.6, 2.8); a, b = max(x, -6.6), min(x + L, 6.6); x += L
            if b - a > 0.02: box((b - a - .002, 0.248, 0.05), ((a + b) / 2, y, -0.025), np.clip(mixc("8a5c3c", "6c4630", r.random()) * r.uniform(.92, 1.08), 0, 1), "wood", b=0.0035, seg=1, hi=0.12, long=0)
    box((13.2, 0.10, 0.62), (0, -2.65, -0.33), "2c2440", b=0.01); box((13.2, 0.14, 0.05), (0, -2.64, -0.015), "c9a26a", "wood", b=0.012)
    for x in np.arange(-5.4, 5.5, 1.2): box((0.05, 0.03, 0.34), (x, -2.71, -0.50), "3f3558", base=True, b=0.006)
    for s in (-1, 1): [box((0.9, 0.30, 0.17 * (3 - k)), (s * 5.2, -2.85 - k * 0.30, -0.62), "6c4630", "wood", base=True, b=0.012) for k in range(3)]
    ground(13.2, 5.6, (0, -5.5, -0.62), "3a3550", "cloth")                                # the floor of the seats
    box((13.2, 0.2, H + 0.7), (0, 3.5, (H - 0.7) / 2), "241f3a", b=0)
    for s in (-1, 1): box((0.2, 12.0, H + 0.7), (s * 6.7, -2.4, (H - 0.7) / 2), "4a3f5e", b=0); [box((0.05, 0.9, 1.7), (s * 6.58, y, 0.3), "5c4f74", "cloth", base=True, b=0.02) for y in (-7.4, -6.2, -5.0, -3.8)]
    box((13.4, 0.2, H + 0.7), (0, -8.4, (H - 0.7) / 2), "4a3f5e", b=0)
    with at((3.6, -8.28, -0.62), 180):                                         # the way out
        for s in (-1, 1): box((0.72, 0.05, 1.95), (s * 0.37, 0, 0), "7a4a34", "wood", base=True, b=0.01, long=2); box((0.03, 0.05, 0.30), (s * 0.08, -0.05, 0.90), "d8c07a", "metal", base=True, b=0.006)
        box((1.70, 0.10, 0.10), (0, 0, 1.97), "3a2a28", "wood", base=True, b=0.01); box((0.62, 0.06, 0.20), (0, -0.03, 2.22), "1c5a3a", b=0.01); words("安全出口", 0.12, (0, -0.066, 2.22), "a8ffc8", "glow", 0.006, a=0.5)
    # curtains
    for s in (-1, 1):
        for k in range(15):
            x = s * (2.75 + k * 0.265); d = 0.06 * math.sin(k * 1.9); lathe([(0.150, 0), (0.135, 1.5), (0.130, H)], (x, 3.14 + d, 0.0), shade("8c1f34", 0.86 + 0.14 * (k % 2)), "cloth", 10)
        for k in range(5): lathe([(0.17, 0), (0.15, 2.0), (0.14, H)], (s * (5.6 + k * 0.24), 1.6 - k * 0.12, 0), shade("7c1a2e", 0.86 + 0.14 * (k % 2)), "cloth", 10)
    for k in range(26): lathe([(0.17, -0.55), (0.15, 0.0)], (-6.3 + k * 0.5, 2.96, H - 0.02), shade("8c1f34", 0.9 + 0.1 * (k % 2)), "cloth", 10)
    # the big screen: its picture is put there by the game
    box((4.70, 0.14, 2.46), (0, 3.02, 2.34), INK, b=0.03, hi=0.5); flat(4.48, 2.24, (0, 2.94, 2.34), "14121f", "m"); [box((0.10, 0.10, 1.15), (x, 3.05, 0), "3a3a4c", "metal", base=True, b=0.01) for x in (-1.7, 1.7)]
    with at((0, 2.70, 3.92)): box((5.9, 0.03, 0.50), (0, 0, 0), "a8202c", "cloth", b=0.006); words("第九届临江市高校电竞校际赛 · 总决赛", 0.27, (0, -0.022, 0.0), "fff2d0", depth=0.010)
    # two tables, three places each
    for s, nm, c in ((-1, "临江理工", "24508c"), (1, "金桥学院", "7a1f38")):
        cx = s * 2.45
        with at((cx, 0.42, 0)): box((3.35, 0.74, 0.045), (0, 0, T - 0.045), "3a3650", "wood", base=True, b=0.014, long=0); box((3.25, 0.04, T - 0.05), (0, -0.33, 0), c, base=True, b=0.012, hi=0.5); [box((0.05, 0.66, T - 0.05), (x, 0, 0), "2a2740", base=True, b=0.01) for x in (-1.6, 1.6)]; words(nm, 0.24, (0, -0.358, T * 0.50), "fff6e6", depth=0.014); box((3.25, 0.05, 0.02), (0, -0.335, T - 0.06), "ffe9b0", "glow", b=0.006, seg=1, a=0.30)
        for i in range(3):
            x = cx + (i - 1) * 1.05; desk_pc(x, 1.16, True, INK, ["s_game1", "s_game3", "s_game4"][i], tw=False); gaming_chair((x, 1.16, 0), 0, c, "232233")
            bottle((x + 0.40, 0.62, T), ["4aa8e8", "f0f4f8", "5ad08a"][i], h=0.20)
    # the audience
    for j in range(3):
        for i in range(10):
            x = -4.05 + i * 0.90 + (0.2 if j % 2 else 0); wood_chair((x, -4.35 - j * 1.05, -0.62), 180, "a8743c")
    for x in (-4.4, -1.5, 1.5, 4.4):                                          # the bar with the spots
        with at((x, -1.9, 4.25), (38, 0, 0)): cyl(0.13, 0.30, (0, 0, 0), INK, "metal", 14); lathe([(0, 0), (0.105, 0)], (0, 0, -0.004), "fff4d8", "glow", 14, (180, 0, 0), a=0.9)
    tube([(-6.6, -1.9, 4.45), (6.6, -1.9, 4.45)], 0.04, INK, "metal", 8, 1)
    for s in (-1, 1): 
        with at((s * 5.35, -1.75, 0), s * 16): box((0.62, 0.55, 1.05), (0, 0, 0), INK, base=True, b=0.03, hi=0.5); [lathe([(0, 0.0), (0.05, -0.01), (0.19, 0.012), (0.205, 0)], (0, -0.28, z), "3a3a4c", "m", 18, SIDE) for z in (0.30, 0.74)]

def car():
    """black, long, clean; along x, its nose to +x"""
    chunk("gate_car"); c, g = "17171f", "2a3040"
    with at((0, 0, 0)):
        body = [(-1.42, 0.22), (-1.46, 0.46), (-1.36, 0.60), (-0.98, 0.64), (-0.62, 0.95), (0.18, 0.98), (0.62, 0.68), (1.22, 0.60), (1.42, 0.48), (1.44, 0.24)]
        plate(body, 1.02, (0, 0.51, 0), c, "metal", SIDE, b=0.05, hi=0.9)
        for q in (1, -1):
            y = -0.515 * q
            with at((0, y, 0), 0 if q > 0 else (0, 0, 0)):
                win = [(-0.84, 0.66), (-0.57, 0.90), (-0.20, 0.915), (-0.20, 0.66)]; win2 = [(-0.15, 0.66), (-0.15, 0.915), (0.15, 0.92), (0.47, 0.68)]
                for w_ in (win, win2): kit._emit([(a, -0.004 * q, b) for a, b in w_], [(0, 1, 2, 3)] if q < 0 else [(3, 2, 1, 0)], g, "metal")
                box((2.3, 0.012, 0.02), (0, -0.004 * q, 0.44), "8a8f9c", "metal", b=0.003, seg=1); [box((0.12, 0.02, 0.022), (x, -0.01 * q, 0.58), "b8bcc8", "metal", b=0.004, seg=1) for x in (-0.36, 0.16)]
            for x in (-0.90, 0.92): lathe([(0, -0.05), (0.10, -0.052), (0.13, -0.045), (0.21, -0.05), (0.225, -0.02), (0.225, 0.09)], (x, y, 0.225), "15141c", "m", 22, (90, 0, 0) if q > 0 else (-90, 0, 0), cols=["b8bcc8", "8a8f9c", "2a2a34", "15141c", "15141c"])
        for y in (-0.36, 0.36): box((0.05, 0.20, 0.07), (1.425, y, 0.50), "fff6d8", "glow", b=0.012, a=0.75); box((0.05, 0.22, 0.05), (-1.435, y, 0.50), "ff3a3a", "glow", b=0.012, a=0.55)
        box((0.03, 0.34, 0.10), (-1.45, 0, 0.36), "2f6ae0", b=0.006); words("临A·H0717", 0.07, (-1.468, 0, 0.36), "ffffff", depth=0.004, rot=(90, 0, -90))

def gate():
    chunk("gate"); r = _r.Random(12)
    for i in range(-14, 15):
        for j in range(5): x = i * 0.62 + (0.31 if j % 2 else 0); box((0.60, 0.50, 0.08), (x, -0.42 - j * 0.52, -0.04), np.clip(mixc("6c6a78", "7c7888", r.random()) * r.uniform(.92, 1.06), 0, 1), b=0.012, seg=1, hi=0.25)
    box((20.0, 0.18, 0.14), (0, -2.90, -0.06), "9a96a6", b=0.02, seg=1); box((20.0, 3.6, 0.05), (0, -4.75, -0.155), "2c2b38", b=0); [box((1.1, 0.10, 0.004), (-9.0 + i * 2.3, -4.75, -0.128), "c9c4b0", b=0) for i in range(9)]
    box((20.0, 0.18, 0.14), (0, -6.60, -0.06), "9a96a6", b=0.02, seg=1); box((20.0, 1.6, 0.10), (0, -7.45, -0.05), "5c5a6c", b=0)
    for k in range(5): box((7.4, 0.36 + (0.0 if k < 4 else 3.0), 0.165 * (k + 1)), (-0.9, 0.0 + k * 0.34 + (0.0 if k < 4 else 1.5), 0), vary("a29c94", .03), base=True, b=0.018, hi=0.4)
    for s in (-4.75, 2.95): box((0.36, 2.0, 1.02), (s, 0.86, 0), "8a8480", base=True, b=0.02); lathe([(0, 0), (0.16, 0), (0.20, 0.10), (0.24, 0.34), (0.20, 0.34), (0, 0.30)], (s, 0.10, 1.02), "8a8480", "m", 16); ball((0.24, 0.24, 0.20), (s, 0.10, 1.46), "3a6a44", "leaf", 12, 8)
    ground(26, 14, (0, 6.0, -0.02), "4c4a5a")
    # the front of the hall
    z0 = 0.825; box((13.0, 0.3, 4.6), (-0.9, 2.95, z0 + 1.6), "7c6a72", b=0)
    for i in range(-12, 13): [box((0.50, 0.03, 0.235), (-0.9 + i * 0.52 + (0.26 if j % 2 else 0), 2.785, z0 + 0.13 + j * 0.25), np.clip(mixc("8a5c50", "744a44", r.random()) * r.uniform(.92, 1.08), 0, 1), b=0.008, seg=1, hi=0.3) for j in range(9)]
    with at((-0.9, 2.74, z0)):
        box((3.0, 0.14, 2.15), (0, 0.0, 0), "4a3a3c", base=True, b=0.02)
        for x in (-1.05, -0.35, 0.35, 1.05): box((0.62, 0.05, 1.95), (x, -0.08, 0.02), "5a3a2c", "wood", base=True, b=0.01, long=2); box((0.44, 0.02, 1.45), (x, -0.112, 0.34), "ffdc9a", "glow", base=True, b=0.004, a=0.16); [box((0.02, 0.03, 1.45), (x, -0.125, 0.34), "5a3a2c", "wood", base=True, b=0) , box((0.44, 0.03, 0.02), (x, -0.125, 1.06), "5a3a2c", "wood", b=0)]; [box((0.025, 0.04, 0.34), (x, -0.14, 0.86), "d8c07a", "metal", base=True, b=0.008) for x in (-0.09, 0.09)]
        box((3.7, 0.9, 0.16), (0, -0.30, 2.25), "6c5a60", base=True, b=0.03); words("大 学 生 活 动 中 心", 0.27, (0, -0.76, 2.60), "ffe2a0", "glow", 0.03, a=0.42)
        for x in (-1.55, 1.55): cyl(0.13, 2.25, (x, -0.50, 0), "b8aca4", seg=16)
        for x in (-2.7, 2.7): box((0.95, 0.06, 1.20), (x, -0.02, 0.75), "3a3038", base=True, b=0.01); box((0.85, 0.02, 1.10), (x, -0.055, 0.80), "ffc878", "glow", base=True, b=0, a=0.07)
        with at((-2.05, -0.62, 0), 12): box((0.70, 0.06, 1.15), (0, 0, 0), "a8202c", base=True, b=0.012); words("校际赛", 0.17, (0, -0.036, 0.86), "fff2d0", depth=0.006); words("今日总决赛", 0.095, (0, -0.036, 0.62), "fff2d0", depth=0.005); box((0.5, 0.01, 0.02), (0, -0.034, 0.48), "ffd8a0", b=0)
    # lamp, bus stop, trees
    for x in (3.9, -6.2):
        tube([(x, -2.45, 0), (x, -2.45, 2.75), (x + 0.10, -2.55, 3.05), (x + 0.45, -2.95, 3.12)], [0.055, 0.04, 0.035, 0.03], "3a3a48", "metal", 10, 4); box((0.42, 0.20, 0.07), (x + 0.55, -3.05, 3.10), "3a3a48", "metal", b=0.02, rot=(0, 0, -45)); box((0.34, 0.14, 0.03), (x + 0.55, -3.05, 3.055), "ffe2a8", "glow", b=0.01, a=0.95, rot=(0, 0, -45))
    with at((5.6, -2.35, 0)): tube([(0, 0, 0), (0, 0, 2.05)], 0.028, "c8ccd4", "metal", 8, 1); box((0.62, 0.05, 0.62), (0, -0.02, 1.80), "2f6ab0", b=0.02); words("公交", 0.20, (0, -0.052, 1.90), "ffffff", depth=0.006); words("末班 21:40", 0.095, (0, -0.052, 1.66), "ffffff", depth=0.005); box((1.3, 0.34, 0.05), (-1.15, 0.12, 0.36), "8a6040", "wood", base=True, b=0.01); [box((0.05, 0.30, 0.36), (-1.15 + s * 0.5, 0.12, 0), "3a3a48", base=True, b=0.008) for s in (-1, 1)]
    def tree(p, h, seed):
        q = _r.Random(seed)
        with at(p): 
            tube([(0, 0, 0), (0.03, 0, h * 0.35), (-0.02, 0.02, h * 0.62)], [0.10, 0.075, 0.05], "5a4438", "wood", 9, 3)
            for k in range(9): a = k * 2.4; rr = 0.42 * math.sqrt((k + .5) / 9); ball((0.46 * q.uniform(.8, 1.1), 0.46 * q.uniform(.8, 1.1), 0.36), (rr * 1.5 * math.cos(a), rr * 1.5 * math.sin(a), h * (0.70 + 0.16 * q.random())), np.clip(mixc("2c5a40", "4a7a4c", q.random()), 0, 1), "leaf", 12, 8)
    for i, (x, y) in enumerate(((-7.6, -1.6), (7.4, -1.4), (-4.2, -7.3), (0.6, -7.4), (6.0, -7.2), (-8.6, -7.4))): tree((x, y, 0), 3.0 + 0.3 * (i % 3), i)
    # over the road: a wall, houses with a few windows still lit
    box((20.0, 0.24, 1.25), (0, -8.3, 0), "6a5c68", base=True, b=0.02); box((20.0, 0.34, 0.08), (0, -8.3, 1.25), "8a7c86", base=True, b=0.02)
    x = -11.0; k = 0
    while x < 11:
        w = r.uniform(2.2, 3.6); h = r.uniform(3.2, 6.0); y = -10.5 - r.random(); box((w, 2.0, h), (x + w / 2, y, 0), np.clip(mixc("3a3650", "4a4660", r.random()), 0, 1), base=True, b=0.02)
        for i in range(int(w / 0.62)):
            for j in range(int((h - 1.4) / 0.62)):
                if r.random() < 0.42: box((0.26, 0.02, 0.32), (x + 0.40 + i * 0.62, y + 1.01, 1.5 + j * 0.62), ["ffd890", "ffe8b8", "bcd8ff"][r.randrange(3)], "glow", b=0, a=0.03 + 0.10 * r.random())
        x += w + r.uniform(0.15, 0.5); k += 1

LOOK = {"lab": {"a": ((0.4, -5.4, 2.6), (-0.4, 0.8, 0.8), 46), "b": ((3.3, -1.9, 1.5), (-1.2, 1.2, 0.95), 40), "c": ((-3.4, -2.4, 1.6), (0.6, 1.6, 0.9), 44)},
        "hall": {"a": ((0, -8.0, 1.6), (0, 2.0, 1.4), 46), "b": ((-4.6, -1.6, 1.35), (-1.6, 1.4, 1.0), 40), "c": ((-1.6, 2.4, 2.0), (1.4, -6.0, 0.1), 50)},
        "gate": {"a": ((3.4, -5.6, 1.9), (-1.2, 1.2, 1.1), 44), "b": ((-2.2, 1.6, 1.75), (1.6, -5.6, 0.5), 44), "c": ((0.6, -1.9, 1.0), (-1.4, 0.7, 0.75), 38)}}
def lights(n, mode):
    w = bpy.data.worlds.new("w"); B.S.world = w; w.use_nodes = True; g = w.node_tree.nodes["Background"]; L = B.light
    if n == "lab":
        if mode == "night":
            g.inputs[0].default_value = (*lin("6a78b8"), 1); g.inputs[1].default_value = 0.10
            for x in (-2.0, 1.6):
                for y in (-0.9, 1.2): L("AREA", (x, y, 2.62), (0, 0, 0), 34 if (x, y) != (1.6, 1.2) else 9, "e4fff0", shape="RECTANGLE", size=1.15, size_y=0.12)
            for y in (-1.25, 1.15): L("AREA", (-4.0, y, 1.6), (0, 82, 0), 10, "8fa0ff", shape="RECTANGLE", size=1.2, size_y=1.6)
        else:
            g.inputs[0].default_value = (*lin("bcd8ff"), 1); g.inputs[1].default_value = 0.35
            for y in (-1.25, 1.15): L("AREA", (-3.95, y, 1.7), (0, 70, 0), 120, "ffe8c4", shape="RECTANGLE", size=1.2, size_y=1.7)
            for x in (-2.0, 1.6): L("AREA", (x, 0.15, 2.62), (0, 0, 0), 26, "f0fff4", shape="RECTANGLE", size=1.15, size_y=2.2)
    elif n == "hall":
        g.inputs[0].default_value = (*lin("4a4a9a"), 1); g.inputs[1].default_value = 0.05
        for x in (-4.4, -1.5, 1.5, 4.4): L("SPOT", (x, -2.6, 4.3), (47, 0, 0), 520, "ffe6c0", spot_size=math.radians(62), spot_blend=0.8, shadow_soft_size=0.12)
        L("AREA", (0, 0.4, 4.5), (0, 0, 0), 120, "ffe0c0", shape="RECTANGLE", size=9.0, size_y=3.0); L("AREA", (0, 2.7, 2.34), (90, 0, 0), 70, "9fb8ff", shape="RECTANGLE", size=4.4, size_y=2.2)
        L("AREA", (0, -5.6, 4.4), (0, 0, 0), 150, "c8b0ff", shape="RECTANGLE", size=10.0, size_y=4.0); L("POINT", (3.6, -8.0, 1.9), (0, 0, 0), 9, "9affc0", shadow_soft_size=0.1)
        for s in (-1, 1): L("SPOT", (s * 5.6, 0.6, 4.2), (30, 0, s * 60), 200, "ff9ab0", spot_size=math.radians(70), spot_blend=0.9, shadow_soft_size=0.2)
    else:
        g.inputs[0].default_value = (*lin("5a68c0"), 1); g.inputs[1].default_value = 0.42
        for x in (3.9, -6.2): L("SPOT", (x + 0.45, -2.95, 3.02), (0, 0, 0), 420, "ffcf88", spot_size=math.radians(140), spot_blend=0.9, shadow_soft_size=0.12)
        L("AREA", (-0.9, 2.45, 2.0), (90, 0, 180), 60, "ffc880", shape="RECTANGLE", size=2.8, size_y=1.6); L("AREA", (-0.9, 1.6, 3.35), (30, 0, 0), 46, "ffdca0", shape="RECTANGLE", size=3.0, size_y=0.3)
        L("AREA", (0, -7.0, 5.2), (0, 0, 0), 60, "9aa8ff", shape="RECTANGLE", size=16, size_y=4)
MAKE = {"lab": [lab], "hall": [hall], "gate": [gate, car]}
def show(n, mode):
    B.MODE[0] = mode; M = B.materials(mode); out = {}
    for f in MAKE[n]: f()
    for k, ch in list(kit.CH.items()):
        if k in SIZE: out[k] = build(ch, M)
    for ob in bpy.data.objects:
        if "_fx" in ob.name: ob.visible_shadow = False
    if "gate_car" in out:
        for ob in out["gate_car"]:
            if ob: ob.location = (4.3, -3.75, -0.13)
    return out
def look(n, KV, day):
    mode = "day" if day else "night"; show(n, mode); lights(n, mode); B.cycles(int(KV.get("s", 16))); B.CAM["x"] = LOOK[n][KV.get("cam", "a")]; B.camera("x", int(KV.get("w", 800))); S = B.S; S.cycles.use_denoising = False
    f = f"{B.TMP}/set_{n}_{KV.get('cam', 'a')}_{mode}"; S.render.image_settings.file_format = "OPEN_EXR"; S.render.image_settings.color_depth = "32"; S.render.filepath = f + ".exr"; bpy.ops.render.render(write_still=True)
    im = bpy.data.images.load(f + ".exr"); a = np.array(im.pixels[:], np.float32).reshape(im.size[1], im.size[0], -1)[::-1, :, :3]; a = np.clip(B.denoise(a, "RT"), 0, None)
    B.save(np.where(a <= 0.0031308, a * 12.92, 1.055 * np.power(np.maximum(a, 1e-6), 1 / 2.4) - 0.055), f + ".png"); print("look", f + ".png")
def bake(n, KV):
    import bake as K, time, imageio.v3 as iio
    obs = show(n, "night")
    for k, (ob, fx) in obs.items(): unwrap(ob, SIZE[k])
    for mode in (["night", "day"] if n == "lab" else ["night"]):
        for l in [o for o in bpy.data.objects if o.type == "LIGHT"]: bpy.data.objects.remove(l)
        lights(n, mode); E = B.materials(mode); B.cycles(int(KV.get("s", 48))); b = B.S.render.bake; b.use_selected_to_active = False; b.margin = 0; b.use_clear = True; b.use_pass_direct = b.use_pass_indirect = True; b.use_pass_color = False
        for pair in obs.values():
            for ob in pair:
                if ob:
                    for sl in ob.material_slots: sl.material = E[sl.material.name.split(".")[0]]
        for k, (ob, fx) in obs.items():
            t = time.time(); q = SIZE[k]; im = bpy.data.images.new("lm", q, q, float_buffer=True, alpha=False)
            if n == "gate":
                for o in obs["gate_car"]: 
                    if o: o.hide_render = k != "gate_car"                       # the car drives off: no shadow of it stays on the road
            for m in E.values(): nd = m.node_tree.nodes.get("BAKE") or m.node_tree.nodes.new("ShaderNodeTexImage"); nd.name = "BAKE"; nd.image = im; m.node_tree.nodes.active = nd; nd.select = True
            for o in bpy.context.selected_objects: o.select_set(False)
            ob.hide_render = False; ob.select_set(True); bpy.context.view_layer.objects.active = ob; ob.data.uv_layers.active = ob.data.uv_layers["lm"]; ob.data.uv_layers["lm"].active_render = True; bpy.ops.object.bake(type="DIFFUSE")
            a = np.array(im.pixels[:], np.float32).reshape(q, q, -1)[::-1, :, :3].copy(); bpy.data.images.remove(im); m_ = K.cover(ob, q)[::-1]; a = K.dilate(a, m_, 4); a = B.denoise(np.ascontiguousarray(a), "RTLightmap"); a = K.dilate(a, m_, 8)
            v = np.sqrt(np.clip(a / K.RANGE, 0, 1)) * 255 + (np.random.default_rng(1).random(a.shape) - 0.5) * 0.9; iio.imwrite(f"{B.OUT}/{k}_{mode[0]}.png", np.clip(v + 0.5, 0, 255).astype(np.uint8), compress_level=9); print(k, mode, q, "%.0fs  mean %.2f  max %.2f" % (time.time() - t, a[m_].mean(), a[m_].max()), flush=True)
    if "gate_car" in obs:
        for ob in obs["gate_car"]:
            if ob: ob.location = (0, 0, 0)
    K.export(obs, list(obs))
if __name__ == "__main__":
    A = sys.argv[2:]; KV = dict(a.split("=") for a in A if "=" in a); N = [a for a in A if a in MAKE]
    if sys.argv[1] == "look": look(N[0], KV, "day" in A)
    else: [bake(n, KV) for n in N[:1]]                                        # one set per run: the scene is not cleaned in between
