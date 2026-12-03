#!/usr/bin/env python3
"""D6 — 裂岩 / 疾雨 / 旗语 skill icons (32x32, same vocabulary as gen_heroes3/5).

The heroes' bodies are drawn by tools/gen_heroes_b.py; this atlas holds only the 12 icons.
Writes art/heroes6.png. Keep ROWS in sync with HERO_ROWS6 in game/consts.gd.
"""
import math
import os
import sys

from PIL import Image

_src = open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "gen_heroes3.py"), encoding="utf-8").read()
exec(_src[:_src.index("# ---------- sprites")])
exec(_src[_src.index("def icon("): _src.index("ICE = ")])

STONE = ((30, 22, 14), (110, 80, 48))
RAIN = ((8, 20, 40), (40, 80, 130))
CRIMSON = ((38, 8, 16), (130, 30, 50))


# 裂岩
def br_w(img):   # 地裂: a crack running forward
    pts = [(4, 26), (9, 22), (12, 24), (16, 17), (20, 19), (24, 11), (28, 6)]
    for (a, b) in zip(pts, pts[1:]):
        line(img, a[0], a[1], b[0], b[1], hexc("ffcf7a"))
        line(img, a[0] + 1, a[1], b[0] + 1, b[1], hexc("8a5a2c"))
    for (x, y) in ((6, 20), (14, 27), (22, 22), (26, 15)):
        disc(img, x, y, 1.6, hexc("a08868"))


def br_q(img):   # 岩甲: stone plates around a core
    for k, (cx, cy) in enumerate(((10, 11), (22, 11), (10, 22), (22, 22))):
        disc(img, cx, cy, 6, hexc("8a8098") if k % 2 == 0 else hexc("a49ab4"))
    disc(img, 16, 16, 4, hexc("ffcf7a"))
    ring(img, 16, 16, 12, hexc("c8a070"))


def br_e(img):   # 磐石: a boulder
    disc(img, 16, 18, 10, hexc("8a8098"))
    disc(img, 13, 15, 4, hexc("b8b0c8"))
    line(img, 9, 24, 23, 24, hexc("5a5068"))
    line(img, 18, 10, 21, 16, hexc("5a5068"))


def br_r(img):   # 地陷: a sinking ring with debris
    for r, c in ((12, "c8a070"), (8, "8a5a2c"), (4, "3a2814")):
        disc(img, 16, 18, r, hexc(c))
    for (x, y) in ((6, 6), (26, 5), (16, 3), (4, 14), (28, 13)):
        disc(img, x, y, 1.8, hexc("ffcf7a"))


# 疾雨
def dp_w(img):   # 翻滚射击: a roll arc and a muzzle flash
    arc(img, 14, 18, 9, 7, math.pi * 0.9, math.pi * 2.1, hexc("9fe7ff"), 48)
    arc(img, 14, 18, 7, 5, math.pi * 0.9, math.pi * 2.1, hexc("5a8ad0"), 48)
    disc(img, 25, 10, 3, hexc("ffe9a8"))
    line(img, 20, 13, 25, 10, WHITE)


def dp_q(img):   # 扫射: a fan of tracers
    for k in range(5):
        a = -0.5 + k * 0.25
        line(img, 5, 22, 5 + math.cos(a) * 24, 22 + math.sin(a) * 24 - 6, hexc("ffe9a8") if k == 2 else hexc("9fe7ff"))
    disc(img, 5, 22, 2.5, WHITE)


def dp_e(img):   # 连射: three stacked rounds
    for k in range(3):
        x = 9 + k * 6
        for yy in range(10, 24):
            px(img, x, yy, hexc("d8c070")); px(img, x + 1, yy, hexc("d8c070")); px(img, x + 2, yy, hexc("a08840"))
        disc(img, x + 1.5, 10, 1.8, hexc("c0c8e0"))


def dp_r(img):   # 暴雨: rain of bullets over a circle
    arc(img, 16, 24, 12, 4, 0, math.pi * 2, hexc("5a8ad0"), 64)
    for (x, y) in ((6, 4), (11, 9), (16, 3), (21, 8), (26, 5), (9, 15), (19, 14), (24, 17), (13, 19)):
        line(img, x, y, x - 1, y + 4, hexc("9fe7ff"))
        px(img, x - 1, y + 4, WHITE)


# 旗语
def bn_w(img):   # 战旗: a planted flag
    line(img, 9, 5, 9, 28, hexc("d8c08a"))
    for y in range(6, 18):
        w = 14 - abs(y - 12) // 2
        line(img, 10, y, 10 + w, y + (1 if y % 3 == 0 else 0), hexc("ff6a8a") if y < 12 else hexc("c8405a"))
    arc(img, 9, 27, 8, 3, 0, math.pi * 2, hexc("ffb8c8"), 48)


def bn_q(img):   # 号角: a horn with sound waves
    for k in range(8):
        disc(img, 7 + k * 1.6, 20 - k * 0.6, 2 + k * 0.45, hexc("e8d8b0"))
    for r in (4, 7, 10):
        arc(img, 22, 14, r, r, -0.9, 0.9, hexc("ffb8c8"), 24)


def bn_e(img):   # 军旗: crest shield
    pts = [(8, 6), (24, 6), (24, 16), (16, 26), (8, 16)]
    for y in range(6, 27):
        for x in range(8, 25):
            if y < 16 or abs(x - 16) <= (26 - y) * 0.8:
                px(img, x, y, hexc("c8405a"))
    line(img, 16, 8, 16, 22, hexc("ffb547"))
    line(img, 11, 13, 21, 13, hexc("ffb547"))


def bn_r(img):   # 冲锋号: three arrows charging forward
    for k, y in enumerate((9, 16, 23)):
        x0 = 5 + k * 2
        line(img, x0, y, x0 + 18, y, hexc("ffb8c8"))
        line(img, x0 + 18, y, x0 + 14, y - 4, WHITE)
        line(img, x0 + 18, y, x0 + 14, y + 4, WHITE)


for name, base, painters in (
    ("bedrock", STONE, (br_w, br_q, br_e, br_r)),
    ("downpour", RAIN, (dp_w, dp_q, dp_e, dp_r)),
    ("banner", CRIMSON, (bn_w, bn_q, bn_e, bn_r)),
):
    for slot, painter in zip(("w", "q", "e", "r"), painters):
        save(name + "_" + slot, [icon(*base, painter)], 32, 32)

W = 64
H = sum(height + 1 for _, _, height in ROWS)
atlas = new(W, H)
y = 0
for _, sprite, height in ROWS:
    atlas.paste(sprite, (0, y))
    y += height + 1
out = sys.argv[1] if len(sys.argv) > 1 else "art/heroes6.png"
atlas.save(out)
print("HERO_ROWS6 =", [[name, 32, h, 1] for name, _, h in ROWS])
print(out, atlas.size)
