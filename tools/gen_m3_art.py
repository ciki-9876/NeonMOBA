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


# ------------------------------------------------------------------ portraits 48x48
FACES = {
    # id: skin, hair, hair style, shirt, accent, extra
    "hero_pc": ("f0c8a0", "2a2030", "messy", "3a3a5a", "ff8a3d", "band"),
    "bear": ("e8b890", "1a1a1a", "buzz", "b89a6a", "e0d0a0", "big"),
    "fish": ("f8d8b8", "3a2a2a", "fringe", "6ab0e0", "1a1a2a", "phones"),
    "zhou": ("e0b088", "8a8a8a", "bald", "6a5a4a", "ffffff", "glasses"),
    "zero": ("f4d0b0", "101018", "slick", "2a6ab0", "e0e8ff", "glasses"),
    "qin": ("f0c8a8", "1a1418", "bob", "8a1a2a", "f0f0f0", ""),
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
    if extra == "band":
        d.rectangle([8, 44, 14, 47], fill=A)
    d.rectangle([22, 40, 26, 48], fill=A)                          # collar accent
    return img


def main():
    os.makedirs(OUT, exist_ok=True)
    base_spark().save(os.path.join(OUT, "base_spark.png"))
    cg_rooftop().save(os.path.join(OUT, "cg_rooftop.png"))
    cg_bbq().save(os.path.join(OUT, "cg_bbq.png"))
    cg_breakfast().save(os.path.join(OUT, "cg_breakfast.png"))
    cg_cafe_night().save(os.path.join(OUT, "cg_cafe_night.png"))
    for fid in FACES:
        face(fid).save(os.path.join(OUT, "face_%s.png" % fid))
    print("wrote", sorted(os.listdir(OUT)))


if __name__ == "__main__":
    main()
