#!/usr/bin/env python3
"""M3 art: the base room (星火网咖), story CG backgrounds and character portraits, pixel style.

Writes art/m3/*.png (base_spark.png 320x180, cg_*.png 320x180, face_*.png 48x48).
Godot shows them scaled with nearest filtering. Hotspot fractions of the base room are in ui/shell.gd (BASE_HOT).
Run: python3 tools/gen_m3_art.py
"""
import math
import os
import random

from PIL import Image, ImageDraw

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "art", "m3")
W, H = 320, 180


def hexc(h, a=255):
    h = h.lstrip("#")
    return (int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16), a)


def mix(c1, c2, t):
    return tuple(int(c1[i] + (c2[i] - c1[i]) * t) for i in range(4))


def vgrad(d, x0, y0, x1, y1, c0, c1):
    for y in range(y0, y1):
        t = (y - y0) / max(1, (y1 - y0 - 1))
        d.line([(x0, y), (x1 - 1, y)], fill=mix(c0, c1, t))


def dither_rect(d, x0, y0, x1, y1, c0, c1):
    for y in range(y0, y1):
        for x in range(x0, x1):
            d.point((x, y), fill=c0 if (x + y) % 2 == 0 else c1)


def glow(img, cx, cy, r, col, strength=0.5):
    px = img.load()
    for y in range(max(0, cy - r), min(img.height, cy + r + 1)):
        for x in range(max(0, cx - r), min(img.width, cx + r + 1)):
            dist = math.hypot(x - cx, y - cy)
            if dist > r:
                continue
            k = (1 - dist / r) ** 2 * strength
            p = px[x, y]
            px[x, y] = tuple(min(255, int(p[i] + col[i] * k)) for i in range(3)) + (255,)


def city(d, y_base, rng, cols, lit, top=40):
    x = 0
    while x < W:
        bw = rng.randint(10, 26)
        bh = rng.randint(top // 2, top)
        c = cols[rng.randint(0, len(cols) - 1)]
        d.rectangle([x, y_base - bh, x + bw, y_base], fill=c)
        for wy in range(y_base - bh + 3, y_base - 2, 4):
            for wx in range(x + 2, x + bw - 1, 3):
                if rng.random() < 0.35:
                    d.point((wx, wy), fill=lit[rng.randint(0, len(lit) - 1)])
        x += bw + rng.randint(0, 2)


# ------------------------------------------------------------------ base room: 星火网咖
def base_spark():
    rng = random.Random(7)
    img = Image.new("RGBA", (W, H), hexc("0d0a1a"))
    d = ImageDraw.Draw(img)
    # back wall and floor
    vgrad(d, 0, 0, W, 118, hexc("1b1433"), hexc("2a1f45"))
    vgrad(d, 0, 118, W, H, hexc("1a1426"), hexc("0f0b18"))
    for x in range(0, W, 16):                       # floor tiles
        d.line([(x, 118), (x - 40, H)], fill=hexc("221a33"))
    d.line([(0, 118), (W, 118)], fill=hexc("3a2d5c"))
    # window with the night city (left)
    win = Image.new("RGBA", (W, H))
    wd = ImageDraw.Draw(win)
    vgrad(wd, 0, 0, W, 60, hexc("120d33"), hexc("2c1650"))
    city(wd, 59, rng, [hexc("15102a"), hexc("1d1738"), hexc("241b40")], [hexc("ffd27a"), hexc("7af0ff"), hexc("ff7ad9")], 40)
    img.paste(win.crop((0, 0, 82, 60)), (15, 19))
    d = ImageDraw.Draw(img)
    d.rectangle([14, 18, 96, 78], outline=hexc("4a3a70"))
    d.line([(55, 18), (55, 78)], fill=hexc("4a3a70"))
    d.line([(14, 48), (96, 48)], fill=hexc("4a3a70"))
    # neon sign (centre top): a frame with two strokes; the name is drawn by Godot on top
    d.rectangle([118, 10, 202, 30], outline=hexc("ff8a3d"))
    d.rectangle([119, 11, 201, 29], outline=hexc("ffb070"))
    glow(img, 160, 20, 46, hexc("ff7a2a"), 0.35)
    d = ImageDraw.Draw(img)
    # posters on the wall (right)
    d.rectangle([228, 22, 252, 58], fill=hexc("2b5a8a"))
    d.rectangle([230, 24, 250, 40], fill=hexc("63c6ff"))
    d.rectangle([233, 44, 247, 46], fill=hexc("ffffff"))
    d.rectangle([262, 26, 290, 54], fill=hexc("5a2550"))
    d.polygon([(276, 30), (286, 46), (266, 46)], fill=hexc("ff6ab0"))
    # empty trophy shelf
    d.rectangle([228, 70, 300, 72], fill=hexc("6a5236"))
    d.rectangle([232, 66, 236, 70], fill=hexc("3a3046"))
    # back row of PCs (other customers)
    for x in (110, 150, 190):
        d.rectangle([x, 62, x + 26, 80], fill=hexc("0b0b14"))
        d.rectangle([x + 2, 64, x + 24, 78], fill=hexc("14304a") if x != 150 else hexc("3a1440"))
        d.rectangle([x + 11, 80, x + 15, 86], fill=hexc("2a2a38"))
    d.rectangle([100, 86, 226, 92], fill=hexc("3a2d24"))
    # vending machine (right)
    d.rectangle([302, 60, 318, 118], fill=hexc("7a1d2a"))
    d.rectangle([305, 64, 315, 96], fill=hexc("ffd2d8"))
    glow(img, 310, 80, 14, hexc("ff4a6a"), 0.25)
    d = ImageDraw.Draw(img)
    # OUR desk (foreground): monitor (PC hotspot) and phone (phone hotspot)
    d.rectangle([60, 128, 250, 140], fill=hexc("5a4030"))       # desk top
    d.rectangle([60, 140, 250, 146], fill=hexc("3a291e"))
    d.rectangle([70, 146, 76, 180], fill=hexc("2a1d15"))
    d.rectangle([234, 146, 240, 180], fill=hexc("2a1d15"))
    # monitor
    d.rectangle([96, 84, 176, 126], fill=hexc("0a0a12"))
    d.rectangle([99, 87, 173, 122], fill=hexc("1a4a7a"))
    vgrad(d, 99, 87, 173, 122, hexc("2a7ab8"), hexc("163a66"))
    for y in range(92, 120, 6):                                 # windows on the screen
        d.rectangle([104, y, 104 + rng.randint(20, 50), y + 3], fill=hexc("9fe6ff", 255))
    d.rectangle([132, 126, 140, 130], fill=hexc("222230"))
    glow(img, 136, 104, 52, hexc("3aa0ff"), 0.30)
    d = ImageDraw.Draw(img)
    # keyboard, mouse, energy drink
    d.rectangle([104, 131, 168, 135], fill=hexc("20202c"))
    for x in range(106, 166, 4):
        d.point((x, 133), fill=hexc("7af0ff"))
    d.ellipse([174, 131, 180, 136], fill=hexc("20202c"))
    d.rectangle([84, 120, 90, 130], fill=hexc("3ad06a"))
    # phone lying on the desk
    d.rectangle([196, 124, 214, 131], fill=hexc("101018"))
    d.rectangle([198, 125, 212, 130], fill=hexc("6affd2"))
    glow(img, 205, 127, 14, hexc("3affc0"), 0.35)
    d = ImageDraw.Draw(img)
    # gaming chair
    d.rectangle([126, 140, 148, 170], fill=hexc("1d1d2a"))
    d.rectangle([129, 143, 145, 166], fill=hexc("ff6a2a"))
    d.rectangle([134, 170, 140, 178], fill=hexc("15151f"))
    # door + counter of 老周 (right foreground)
    d.rectangle([262, 84, 296, 118], fill=hexc("2a2238"))
    d.rectangle([258, 118, 320, 150], fill=hexc("4a3428"))
    d.rectangle([258, 116, 320, 120], fill=hexc("6a4a36"))
    # light dust / dithering on the floor for texture
    for _ in range(300):
        x, y = rng.randint(0, W - 1), rng.randint(119, H - 1)
        d.point((x, y), fill=hexc("2c2440"))
    return img


# ------------------------------------------------------------------ CG backgrounds
def cg_rooftop():
    rng = random.Random(11)
    img = Image.new("RGBA", (W, H))
    d = ImageDraw.Draw(img)
    vgrad(d, 0, 0, W, 120, hexc("07061a"), hexc("3a1d52"))
    for _ in range(90):
        d.point((rng.randint(0, W - 1), rng.randint(0, 80)), fill=hexc("ffffff", rng.randint(120, 255)))
    d.ellipse([240, 18, 262, 40], fill=hexc("fff2c8"))
    d.ellipse([246, 16, 266, 38], fill=hexc("07061a"))
    city(d, 120, rng, [hexc("120d26"), hexc("1a1433")], [hexc("ffd27a"), hexc("ff7ad9"), hexc("7af0ff")], 60)
    vgrad(d, 0, 120, W, H, hexc("1d1828"), hexc("0c0a12"))
    for x in range(0, W, 12):                          # railing
        d.line([(x, 112), (x, 128)], fill=hexc("3a3450"))
    d.line([(0, 112), (W, 112)], fill=hexc("5a5078"))
    d.rectangle([20, 128, 70, 150], fill=hexc("2a2436"))   # water tank / ac unit
    d.rectangle([26, 132, 64, 146], fill=hexc("1c1826"))
    return img


def cg_bbq():
    rng = random.Random(23)
    img = Image.new("RGBA", (W, H))
    d = ImageDraw.Draw(img)
    vgrad(d, 0, 0, W, 100, hexc("0a0816"), hexc("22142e"))
    city(d, 100, rng, [hexc("17112a"), hexc("201838")], [hexc("ffd27a"), hexc("ffa04a")], 70)
    vgrad(d, 0, 100, W, H, hexc("2a1f24"), hexc("120d10"))
    for x in (30, 90, 150, 210, 270):                   # lanterns
        d.line([(x, 0), (x, 20)], fill=hexc("3a2a2a"))
        d.ellipse([x - 6, 20, x + 6, 32], fill=hexc("ff4a3a"))
        glow(img, x, 26, 22, hexc("ff5a3a"), 0.35)
        d = ImageDraw.Draw(img)
    d.rectangle([100, 110, 220, 126], fill=hexc("3a3a40"))    # grill
    for x in range(104, 218, 6):
        d.line([(x, 106), (x + 2, 110)], fill=hexc("ffb04a"))
    glow(img, 160, 112, 50, hexc("ff7a2a"), 0.4)
    d = ImageDraw.Draw(img)
    for i in range(30):                                       # smoke
        x = 120 + rng.randint(0, 80)
        y = 100 - rng.randint(0, 60)
        d.point((x, y), fill=hexc("8a8090", 120))
    for x in (40, 250):                                       # plastic stools / table
        d.rectangle([x, 140, x + 40, 146], fill=hexc("2a7ad0"))
        d.rectangle([x + 4, 146, x + 8, 168], fill=hexc("1a5aa0"))
        d.rectangle([x + 32, 146, x + 36, 168], fill=hexc("1a5aa0"))
    return img


def cg_breakfast():
    rng = random.Random(31)
    img = Image.new("RGBA", (W, H))
    d = ImageDraw.Draw(img)
    vgrad(d, 0, 0, W, 110, hexc("ffd8a0"), hexc("ffb880"))     # morning light
    d.rectangle([0, 0, W, 34], fill=hexc("c04a3a"))             # shop awning
    for x in range(0, W, 20):
        d.rectangle([x, 0, x + 9, 34], fill=hexc("f0e0c8"))
    vgrad(d, 0, 110, W, H, hexc("8a6a50"), hexc("5a4030"))
    d.rectangle([40, 70, 280, 112], fill=hexc("d8c8b0"))        # counter
    d.rectangle([40, 70, 280, 74], fill=hexc("a08060"))
    for x in (70, 120, 170):                                    # steamers
        d.ellipse([x, 54, x + 34, 72], fill=hexc("c8a070"))
        d.ellipse([x + 2, 50, x + 32, 62], fill=hexc("e0c090"))
        for k in range(12):
            d.point((x + rng.randint(4, 30), 50 - rng.randint(0, 24)), fill=hexc("ffffff", 160))
    d.rectangle([220, 52, 260, 70], fill=hexc("f0f0e8"))        # soy milk pot
    for _ in range(200):
        d.point((rng.randint(0, W - 1), rng.randint(112, H - 1)), fill=hexc("6a5040"))
    return img


def cg_cafe_night():
    img = base_spark()
    px = img.load()
    for y in range(H):
        for x in range(W):
            r, g, b, a = px[x, y]
            px[x, y] = (int(r * 0.55), int(g * 0.5), int(b * 0.75), 255)
    glow(img, 136, 104, 60, hexc("3aa0ff"), 0.35)
    return img


def cg_empty_cafe():
    """前世 · 解散之后的星火网咖：空荡的座位、熄灭的屏幕、一张解约通知"""
    rng = random.Random(31)
    img = Image.new("RGBA", (W, H))
    d = ImageDraw.Draw(img)
    vgrad(d, 0, 0, W, H, hexc("0c0c14"), hexc("050508"))
    for x in range(20, W - 20, 52):                       # dead monitors
        d.rectangle([x, 70, x + 36, 100], fill=hexc("14141c"))
        d.rectangle([x + 2, 72, x + 34, 98], fill=hexc("0a0a10"))
        d.rectangle([x + 14, 100, x + 22, 108], fill=hexc("1c1c26"))
        d.rectangle([x - 4, 108, x + 40, 112], fill=hexc("1c1c26"))
        d.rectangle([x + 4, 128, x + 32, 150], fill=hexc("181820"))   # empty chair
    d.rectangle([130, 20, 190, 50], fill=hexc("c8c8c0"))   # the notice on the wall
    for y in range(25, 48, 5):
        d.line([(136, y), (184, y)], fill=hexc("6a6a70"))
    d.polygon([(0, 0), (60, 0), (0, 40)], fill=hexc("0a0a10"))
    glow(img, 160, 36, 60, hexc("3a4a7a"), 0.18)
    return img


def cg_trophy_tv():
    """前世 · 多年后，网管室里的小电视：Zero 捧起冠军奖杯"""
    rng = random.Random(37)
    img = Image.new("RGBA", (W, H))
    d = ImageDraw.Draw(img)
    vgrad(d, 0, 0, W, H, hexc("0a0a12"), hexc("14121e"))
    d.rectangle([70, 24, 250, 130], fill=hexc("1c1c28"))       # the TV
    d.rectangle([76, 30, 244, 124], fill=hexc("1a3a6a"))
    vgrad(d, 76, 30, 244, 124, hexc("1a4a8a"), hexc("0a1a3a"))
    for i in range(60):                                          # confetti
        x, y = rng.randint(78, 242), rng.randint(32, 122)
        d.point((x, y), fill=hexc(rng.choice(["ffd23f", "ff5a8a", "6aff8a", "6ab0ff"])))
    # the winner (left) lifts the trophy (right of him), clearly separated
    d.ellipse([112, 52, 126, 66], fill=hexc("f4d0b0"))          # head
    d.rectangle([108, 66, 130, 96], fill=hexc("2a6ab0"))        # body
    d.rectangle([128, 62, 134, 72], fill=hexc("f4d0b0"))        # raised arm
    d.polygon([(130, 40), (162, 40), (158, 60), (148, 68), (144, 68), (134, 60)], fill=hexc("ffd23f"))  # cup
    d.rectangle([144, 68, 148, 84], fill=hexc("e0b020"))        # stem
    d.rectangle([136, 84, 156, 90], fill=hexc("c89a20"))        # base
    d.rectangle([128, 44, 132, 54], fill=hexc("ffd23f"))        # handles
    d.rectangle([162, 44, 166, 54], fill=hexc("ffd23f"))
    glow(img, 148, 60, 70, hexc("ffd23f"), 0.2)
    d = ImageDraw.Draw(img)
    d.rectangle([40, 140, 280, 150], fill=hexc("1c1820"))      # the desk with instant noodles
    d.ellipse([60, 130, 84, 142], fill=hexc("e8d8a8"))
    return img


def cg_city_stage():
    """城市赛 · 商场中庭搭的小舞台"""
    rng = random.Random(41)
    img = Image.new("RGBA", (W, H))
    d = ImageDraw.Draw(img)
    vgrad(d, 0, 0, W, H, hexc("1a1230"), hexc("0a0816"))
    d.rectangle([40, 60, 280, 126], fill=hexc("221a3a"))
    d.rectangle([44, 64, 276, 122], fill=hexc("14102a"))
    for x in range(52, 270, 22):                                  # banner lights
        d.ellipse([x, 52, x + 6, 58], fill=hexc(rng.choice(["ff5a8a", "6ab0ff", "ffd23f"])))
        glow(img, x + 3, 55, 12, hexc("ff7ab0"), 0.3)
        d = ImageDraw.Draw(img)
    for x in (80, 130, 190, 240):                                 # four desks, one per club
        d.rectangle([x, 100, x + 26, 108], fill=hexc("3a3a50"))
        d.rectangle([x + 6, 90, x + 20, 100], fill=hexc("0a0a14"))
    d.rectangle([20, 130, 300, 180], fill=hexc("120e1e"))
    for i in range(70):                                            # the crowd
        x, y = rng.randint(24, 296), rng.randint(132, 176)
        d.ellipse([x, y, x + 4, y + 4], fill=hexc(rng.choice(["2a2a3a", "3a2a4a", "2a3a4a"])))
    return img


def _campus_room(night):
    """the club room: an old machine room on the 4th floor (desks with monitors, a whiteboard, the Skydome poster)"""
    rng = random.Random(77)
    img = Image.new("RGBA", (W, H))
    d = ImageDraw.Draw(img)
    wall0, wall1 = (hexc("3a4256"), hexc("2a3042")) if not night else (hexc("1a1e2e"), hexc("10131e"))
    vgrad(d, 0, 0, W, 120, wall0, wall1)
    d.rectangle([0, 120, W, H], fill=hexc("2a2630") if not night else hexc("14121a"))
    for x in range(0, W, 16):                                       # floor tiles
        d.line([(x, 120), (x - 40, H)], fill=hexc("000000", 40))
    d.rectangle([20, 24, 110, 78], fill=hexc("d8dce8") if not night else hexc("8a90a0"))   # whiteboard
    d.rectangle([20, 24, 110, 78], outline=hexc("5a5a6a"), width=2)
    for (x0, y0, x1, y1) in [(30, 36, 60, 36), (30, 46, 80, 46), (30, 56, 70, 56)]:
        d.line([(x0, y0), (x1, y1)], fill=hexc("2a4a9a"))
    d.ellipse([84, 52, 100, 68], outline=hexc("c03030"), width=2)
    d.rectangle([236, 20, 284, 84], fill=hexc("16103a"))             # the Skydome poster, corners curling
    d.rectangle([236, 20, 284, 84], outline=hexc("5fe8ff"))
    d.polygon([(260, 30), (274, 72), (246, 72)], outline=hexc("5fe8ff"))
    d.polygon([(284, 20), (284, 30), (274, 20)], fill=wall0)
    for x in (30, 100, 170, 240):                                    # four desks with monitors
        d.rectangle([x, 112, x + 56, 120], fill=hexc("4a4a5a"))
        d.rectangle([x + 14, 96, x + 42, 112], fill=hexc("0a0a14"))
        d.rectangle([x + 16, 98, x + 40, 110], fill=hexc("2a5aa0") if rng.random() < 0.6 else hexc("1a3a2a"))
        d.rectangle([x + 26, 112, x + 30, 116], fill=hexc("2a2a3a"))
        glow(img, x + 28, 104, 26, hexc("3aa0ff"), 0.18 if not night else 0.3)
        d = ImageDraw.Draw(img)
    if night:
        glow(img, 160, 60, 70, hexc("ffd8a0"), 0.1)
    return img


def cg_campus_club():
    return _campus_room(False)


def cg_campus_night():
    """校园夜路: lamp posts, a coach bus with its lights on, the school gate"""
    rng = random.Random(88)
    img = Image.new("RGBA", (W, H))
    d = ImageDraw.Draw(img)
    vgrad(d, 0, 0, W, 130, hexc("0c1030"), hexc("1c1a3a"))
    for _ in range(60):
        d.point((rng.randint(0, W - 1), rng.randint(0, 70)), fill=hexc("ffffff", rng.randint(40, 150)))
    d.rectangle([0, 118, W, H], fill=hexc("14141e"))                 # road and pavement
    d.rectangle([0, 150, W, 154], fill=hexc("2a2a3a"))
    for x in range(10, W, 30):
        d.rectangle([x, 164, x + 14, 166], fill=hexc("c0c0a0", 120))
    d.rectangle([20, 70, 36, 118], fill=hexc("2a2a3a"))              # gate pillar
    d.rectangle([14, 64, 42, 72], fill=hexc("3a3a4a"))
    for x in (70, 150, 270):                                         # lamp posts
        d.rectangle([x, 70, x + 2, 122], fill=hexc("2a2a3a"))
        d.rectangle([x - 4, 66, x + 6, 70], fill=hexc("ffe8a0"))
        glow(img, x + 1, 70, 34, hexc("ffd88a"), 0.35)
        d = ImageDraw.Draw(img)
    d.rectangle([190, 92, 300, 130], fill=hexc("c8a030"))            # the Jinqiao bus
    d.rectangle([190, 92, 300, 100], fill=hexc("2a2a3a"))
    for x in range(196, 296, 16):
        d.rectangle([x, 104, x + 11, 114], fill=hexc("ffe8a0"))
    d.ellipse([204, 124, 222, 140], fill=hexc("0a0a0a"))
    d.ellipse([268, 124, 286, 140], fill=hexc("0a0a0a"))
    glow(img, 296, 120, 20, hexc("ffe8a0"), 0.5)
    return img


def cg_campus_stage():
    """校际赛: the auditorium stage with six PCs, banners, a crowd half in Jinqiao colours"""
    rng = random.Random(99)
    img = Image.new("RGBA", (W, H))
    d = ImageDraw.Draw(img)
    vgrad(d, 0, 0, W, H, hexc("1a1a2e"), hexc("0a0a14"))
    d.rectangle([30, 30, 290, 40], fill=hexc("3a2a5a"))              # banner
    d.rectangle([30, 30, 290, 40], outline=hexc("ffd23f"))
    d.rectangle([40, 44, 280, 100], fill=hexc("1e1a34"))             # the stage
    d.rectangle([40, 96, 280, 104], fill=hexc("3a3a52"))
    for x in (56, 96, 136):                                          # Linjiang desks (cyan)
        d.rectangle([x, 80, x + 28, 88], fill=hexc("2a3a5a"))
        d.rectangle([x + 6, 68, x + 22, 80], fill=hexc("5fe8ff"))
    for x in (176, 216, 256):                                        # Jinqiao desks (gold)
        d.rectangle([x - 4, 80, x + 24, 88], fill=hexc("5a4a2a"))
        d.rectangle([x + 2, 68, x + 18, 80], fill=hexc("ffd23f"))
    glow(img, 160, 70, 90, hexc("6a50c0"), 0.25)
    d = ImageDraw.Draw(img)
    d.rectangle([0, 112, W, H], fill=hexc("100c1c"))
    for _ in range(90):                                              # the crowd
        x, y = rng.randint(6, 312), rng.randint(114, 176)
        d.ellipse([x, y, x + 5, y + 5], fill=hexc(rng.choice(["2a4a5a", "2a5a6a"] if x < 160 else ["5a4a2a", "6a5a2a", "3a2a4a"])))
    return img


# ------------------------------------------------------------------ portraits 48x48
FACES = {
    # id: skin, hair, hair style, shirt, accent, extra
    "hero_pc": ("f0c8a0", "2a2030", "messy", "3a3a5a", "ff8a3d", "band"),
    "bear": ("e8b890", "1a1a1a", "buzz", "b89a6a", "e0d0a0", "big"),
    "fish": ("f8d8b8", "3a2a2a", "fringe", "6ab0e0", "1a1a2a", "phones"),
    "zhou": ("e0b088", "8a8a8a", "bald", "6a5a4a", "ffffff", "glasses"),
    "zero": ("f4d0b0", "101018", "slick", "2a6ab0", "e0e8ff", "glasses"),
    "qin": ("f0c8a8", "1a1418", "bob", "8a1a2a", "f0f0f0", ""),
    # M3-7: the people of the weekend events and the prologue
    "rin": ("f8d8c0", "c0507a", "bob", "2a2a3a", "ff8ab0", ""),
    "rock": ("d8a880", "1a1a1a", "buzz", "4a5a4a", "c8c8c8", "big"),
    "king": ("e8c098", "5a5a60", "slick", "2a8a6a", "e0ffe8", ""),
    "rex": ("c89870", "2a1a10", "messy", "e0c030", "20a040", "big"),
    "polar": ("fae0d0", "e8e0b0", "fringe", "e8f0ff", "6ab0e0", "phones"),
    "mute": ("f0d0c0", "2a2a3a", "fringe", "3a3a4a", "9a8ab0", ""),
    "stranger": ("d8b898", "9a9a9a", "bald", "4a4030", "c0a060", "glasses"),
    # M4-6: the S2–S5 cast and the 外赛区宿敌 (docs/design/角色与剧情_S2-S5.md)
    "lux": ("f6d4bc", "3a2028", "long", "e8f8ff", "5fe8ff", ""),
    "tower": ("eac6a0", "1a1a20", "buzz", "2a6ab0", "e0e8ff", "big"),
    "yuki": ("fae2d2", "1a1420", "bob", "5a2a6a", "ff9ad0", ""),
    "nova": ("b88060", "f0c060", "pony", "2a3a8a", "ff6a6a", ""),
    "chime": ("f8dcc8", "4a2a1a", "pony", "8a6a40", "ffe08a", ""),
    "noon": ("f0ccb0", "101018", "pony", "e8e8f0", "ffd23f", ""),
    "prince": ("f4d2b4", "c8a060", "slick", "1a1a1a", "ffd23f", "glasses"),
    "ghost": ("e0b890", "2a2a2a", "messy", "6a4a30", "c0a080", ""),
    "ake": ("f4d0bc", "8a3a2a", "long", "2a2a3a", "ff6a8a", "phones"),
    "oldman": ("d8b090", "d0d0d0", "bald", "4a4a40", "a0a090", "glasses"),
    "bear_mom": ("ecc0a0", "3a2a20", "bob", "c86a4a", "ffffff", ""),
    "fish_mom": ("f4d2b8", "2a1a1a", "long", "6a9ac0", "ffffff", ""),
    "sky_owner": ("e8c4a4", "4a4a50", "slick", "1a1a24", "5fe8ff", "glasses"),
    "sulian": ("eac8a8", "1a1a1a", "slick", "3a3a6a", "ff4a4a", ""),
    "yan": ("dcb898", "2a2a2a", "buzz", "2a2a2a", "a0a0b0", "glasses"),
    "kael": ("f4d8c0", "101018", "fringe", "3060c0", "e0e8ff", ""),
    "felix": ("f8dcc8", "e0c070", "messy", "c06a2a", "ffffff", ""),
    "haru": ("f6dcc4", "1a1a24", "fringe", "c03a5a", "ffffff", "glasses"),
    "ace": ("a87050", "1a1010", "buzz", "4a8a3a", "ffd23f", "cap"),
    "duda": ("c89068", "2a1810", "long", "e0b020", "20a040", ""),
    "linh": ("ecc8a4", "101010", "long", "2aa090", "ffffff", ""),
    # 新手流程 (docs/design/新手流程设计.md): the senior (灰蓝队服、眼镜) and the roommate; "gu" is the tutorial's speaker id, "guwb" the story's
    "gu": ("f0d0b4", "1a1a22", "slick", "6a7a9a", "e0e8ff", "glasses"),
    "guwb": ("f0d0b4", "1a1a22", "slick", "6a7a9a", "e0e8ff", "glasses"),
    "chen": ("f6d6b8", "4a3020", "fringe", "e8a050", "ffffff", "phones"),
}


def face(fid):
    skin, hair, style, shirt, acc, extra = FACES[fid]
    S, H_, SH, A = hexc(skin), hexc(hair), hexc(shirt), hexc(acc)
    dark = mix(S, hexc("000000"), 0.35)
    img = Image.new("RGBA", (48, 48), hexc("1a1530"))
    d = ImageDraw.Draw(img)
    vgrad(d, 0, 0, 48, 48, hexc("2a2050"), hexc("14102a"))
    wide = 4 if extra == "big" else 0
    d.rectangle([8 - wide, 36, 40 + wide, 48], fill=SH)          # shoulders
    d.rectangle([20, 32, 28, 38], fill=dark)                       # neck
    d.ellipse([13 - wide // 2, 9, 35 + wide // 2, 35], fill=S)     # head
    # hair
    if style == "messy":
        d.ellipse([12, 6, 36, 20], fill=H_)
        for x in (12, 18, 26, 33):
            d.polygon([(x, 12), (x + 3, 4), (x + 5, 13)], fill=H_)
    elif style == "buzz":
        d.ellipse([12, 8, 36, 18], fill=H_)
    elif style == "fringe":
        d.ellipse([12, 6, 36, 20], fill=H_)
        d.rectangle([13, 12, 35, 19], fill=H_)
    elif style == "bald":
        d.arc([13, 9, 35, 30], 180, 360, fill=H_)
        d.rectangle([12, 18, 14, 24], fill=H_)
        d.rectangle([34, 18, 36, 24], fill=H_)
    elif style == "slick":
        d.ellipse([12, 6, 36, 18], fill=H_)
        d.polygon([(12, 14), (36, 10), (36, 16)], fill=H_)
    elif style == "long":
        d.ellipse([10, 6, 38, 22], fill=H_)
        d.rectangle([9, 14, 15, 40], fill=H_)
        d.rectangle([33, 14, 39, 40], fill=H_)
    elif style == "pony":
        d.ellipse([12, 6, 36, 20], fill=H_)
        d.rectangle([13, 12, 35, 16], fill=H_)
        d.ellipse([34, 10, 42, 30], fill=H_)
    elif style == "bob":
        d.ellipse([10, 6, 38, 22], fill=H_)
        d.rectangle([10, 14, 15, 30], fill=H_)
        d.rectangle([33, 14, 38, 30], fill=H_)
    # eyes / mouth
    ey = 22 if style != "fringe" else 23
    d.rectangle([18, ey, 20, ey + 1], fill=hexc("101018"))
    d.rectangle([28, ey, 30, ey + 1], fill=hexc("101018"))
    d.line([(21, 29), (27, 29)], fill=mix(S, hexc("802020"), 0.5))
    if extra == "glasses":
        d.rectangle([16, ey - 2, 22, ey + 3], outline=A)
        d.rectangle([26, ey - 2, 32, ey + 3], outline=A)
        d.line([(22, ey), (26, ey)], fill=A)
    if extra == "phones":
        d.rectangle([9, 20, 13, 30], fill=A)
        d.rectangle([35, 20, 39, 30], fill=A)
        d.arc([9, 4, 39, 30], 180, 360, fill=A)
    if extra == "cap":
        d.rectangle([11, 6, 37, 13], fill=A)
        d.rectangle([24, 11, 42, 14], fill=A)
    if extra == "band":
        d.rectangle([8, 44, 14, 47], fill=A)
    d.rectangle([22, 40, 26, 48], fill=A)                          # collar accent
    return img


# ------------------------------------------------------------------ PC desktop: wallpaper and app icons
def wallpaper():
    rng = random.Random(41)
    img = Image.new("RGBA", (W, H))
    d = ImageDraw.Draw(img)
    vgrad(d, 0, 0, W, H, hexc("1a0f3a"), hexc("08060f"))
    for _ in range(140):
        d.point((rng.randint(0, W - 1), rng.randint(0, 110)), fill=hexc("ffffff", rng.randint(40, 160)))
    for x in range(0, W, 20):                         # neon grid floor
        d.line([(160, 110), (x * 3 - 320, H)], fill=hexc("ff3ad0", 90))
    for i, y in enumerate([112, 118, 127, 140, 158]):
        d.line([(0, y), (W, y)], fill=hexc("ff3ad0", 70 + i * 20))
    d.ellipse([130, 52, 190, 112], fill=hexc("ff8a3d"))   # setting sun with stripes
    for y in range(86, 112, 5):
        d.rectangle([130, y, 190, y + 1], fill=hexc("1a0f3a"))
    glow(img, 160, 82, 70, hexc("ff5a2a"), 0.25)
    d = ImageDraw.Draw(img)
    city(d, 112, rng, [hexc("0f0a22"), hexc("150e2e")], [hexc("ff7ad9"), hexc("7af0ff")], 30)
    return img


def _icon_base(col):
    img = Image.new("RGBA", (32, 32), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    d.rounded_rectangle([1, 1, 30, 30], radius=6, fill=hexc(col))
    d.rounded_rectangle([1, 1, 30, 30], radius=6, outline=hexc("ffffff", 90))
    return img, d


def icons():
    out = {}
    img, d = _icon_base("e8e8f0")                          # calendar
    d.rectangle([1, 1, 30, 9], fill=hexc("e04040"))
    d.rectangle([8, 0, 10, 4], fill=hexc("303040"))
    d.rectangle([21, 0, 23, 4], fill=hexc("303040"))
    for y in range(13, 28, 5):
        for x in range(5, 27, 6):
            d.rectangle([x, y, x + 3, y + 2], fill=hexc("8088a0"))
    d.rectangle([17, 18, 20, 20], fill=hexc("e04040"))
    out["cal"] = img
    img, d = _icon_base("2a5ab0")                          # league: trophy
    d.polygon([(9, 7), (23, 7), (21, 17), (11, 17)], fill=hexc("ffd23f"))
    d.rectangle([14, 17, 18, 22], fill=hexc("ffd23f"))
    d.rectangle([10, 22, 22, 25], fill=hexc("c89a20"))
    d.arc([4, 7, 12, 15], 90, 270, fill=hexc("ffd23f"))
    d.arc([20, 7, 28, 15], 270, 90, fill=hexc("ffd23f"))
    out["league"] = img
    img, d = _icon_base("2a8a5a")                          # team: three heads
    for i, x in enumerate([6, 13, 20]):
        d.ellipse([x, 8 + (0 if i == 1 else 3), x + 6, 14 + (0 if i == 1 else 3)], fill=hexc("f0d0b0"))
        d.rectangle([x - 1, 16 + (0 if i == 1 else 3), x + 7, 26], fill=hexc(["6ab0ff", "ff8a6a", "6aff9a"][i]))
    out["team"] = img
    img, d = _icon_base("8a3ab0")                          # market: swap arrows
    d.polygon([(6, 11), (20, 11), (20, 7), (27, 13), (20, 19), (20, 15), (6, 15)], fill=hexc("ffffff"))
    d.polygon([(26, 21), (12, 21), (12, 17), (5, 23), (12, 29), (12, 25), (26, 25)], fill=hexc("ffd23f"))
    out["market"] = img
    img, d = _icon_base("2a7a3a")                          # finance: coin stack
    for i, y in enumerate([22, 18, 14, 10]):
        d.ellipse([8, y, 24, y + 6], fill=hexc("ffd23f"), outline=hexc("b08010"))
    d.text((13, 9), "$", fill=hexc("7a5a00"))
    out["finance"] = img
    img, d = _icon_base("1a2a4a")                          # web browser: globe
    d.ellipse([6, 6, 26, 26], outline=hexc("6ad8ff"), width=2)
    d.line([(16, 6), (16, 26)], fill=hexc("6ad8ff"))
    d.line([(6, 16), (26, 16)], fill=hexc("6ad8ff"))
    d.arc([10, 6, 22, 26], 0, 360, fill=hexc("6ad8ff"))
    out["web"] = img
    img, d = _icon_base("1aa0d0")                          # chat: bubbles
    d.rounded_rectangle([5, 6, 22, 18], radius=4, fill=hexc("ffffff"))
    d.polygon([(8, 18), (12, 18), (7, 23)], fill=hexc("ffffff"))
    d.rounded_rectangle([12, 14, 27, 25], radius=4, fill=hexc("bfefff"))
    for x in (9, 13, 17):
        d.rectangle([x, 11, x + 1, 12], fill=hexc("1aa0d0"))
    out["chat"] = img
    img, d = _icon_base("f0e0a0")                          # notes: notepad
    d.rectangle([8, 5, 24, 27], fill=hexc("fffbe8"))
    for y in range(10, 26, 4):
        d.line([(10, y), (22, y)], fill=hexc("8090c0"))
    d.rectangle([8, 5, 24, 7], fill=hexc("e06060"))
    out["notes"] = img
    return out


def main():
    os.makedirs(OUT, exist_ok=True)
    base_spark().save(os.path.join(OUT, "base_spark.png"))
    cg_rooftop().save(os.path.join(OUT, "cg_rooftop.png"))
    cg_bbq().save(os.path.join(OUT, "cg_bbq.png"))
    cg_breakfast().save(os.path.join(OUT, "cg_breakfast.png"))
    cg_cafe_night().save(os.path.join(OUT, "cg_cafe_night.png"))
    cg_empty_cafe().save(os.path.join(OUT, "cg_empty_cafe.png"))
    cg_trophy_tv().save(os.path.join(OUT, "cg_trophy_tv.png"))
    cg_city_stage().save(os.path.join(OUT, "cg_city_stage.png"))
    tutorial_art()
    wallpaper().save(os.path.join(OUT, "wallpaper.png"))
    for k, im in icons().items():
        im.save(os.path.join(OUT, "app_%s.png" % k))
    for fid in FACES:
        face(fid).save(os.path.join(OUT, "face_%s.png" % fid))


def tutorial_art():
    """新手流程: three story pictures and the two faces (the rest of the art stays untouched)"""
    cg_campus_club().save(os.path.join(OUT, "cg_campus_club.png"))
    cg_campus_stage().save(os.path.join(OUT, "cg_campus_stage.png"))
    cg_campus_night().save(os.path.join(OUT, "cg_campus_night.png"))
    for fid in ("gu", "guwb", "chen"):
        face(fid).save(os.path.join(OUT, "face_%s.png" % fid))


def faces_only(ids):
    """M4-6: write just these portraits (the rest of the art stays untouched)"""
    for fid in ids:
        face(fid).save(os.path.join(OUT, "face_%s.png" % fid))
    print("wrote", sorted(os.listdir(OUT)))


if __name__ == "__main__":
    import sys
    if "--tutorial" in sys.argv:
        tutorial_art()
    else:
        main()
