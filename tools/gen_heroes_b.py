#!/usr/bin/env python3
"""D29: every hero drawn in the self-drawn pixel style of the B1 pilot (tools/gen_art_demo.py).

Each hero is a function hero(team, pose) building a 32x32 side view (facing right) out of parts; Canvas shades every
part (lighter top / left edge, darker bottom edge) and outlines the silhouette. Silhouettes follow the role
(tanks wide and armoured, carries slim with a weapon reaching forward, supports in robes with something floating),
details follow the hero. The side colour (team) is always one clear part: cape, scarf, sash, orb or stripe.

  python3 tools/gen_heroes_b.py           -> art/heroes_b/<id>.png (4 poses x 2 sides) + docs/design/art_review/D29_英雄总览.png

Atlas: columns idle 0, idle 1, attack, hurt; row 0 = viewer's side (cyan), row 1 = the other side (red).
"""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from PIL import Image, ImageDraw
import gen_art_demo as A
from gen_art_demo import Canvas, S, hexc, shade

OUT = A.OUT
TEAM_A, TEAM_B = A.TEAM_A, A.TEAM_B
STEEL, STEEL_D, SKIN, GOLD, WHITE = A.STEEL, A.STEEL_D, A.SKIN, A.GOLD, A.WHITE
INK = "#2E2A55"
INK_D = "#1E1B3A"
POSES = ("idle0", "idle1", "attack", "hurt")


def _p(pose):
    """y offset of the idle bob, forward lunge of the weapon, recoil of the body"""
    y = -1 if pose == "idle1" else 0
    fw = 3 if pose == "attack" else 0
    bk = -2 if pose == "hurt" else 0
    return y, fw, bk


def legs(c, x1, x2, y, col, w=4, top=21):
    c.rect(x1, top + y, w, 27 - top - y, col)
    c.rect(x2, top + y, w, 27 - top - y, col)
    c.rect(x1 - 1, 25, w + 1, 2, shade(hexc(col), 0.7))
    c.rect(x2, 25, w + 1, 2, shade(hexc(col), 0.7))


# ================================================================== tanks
def frost(team, pose):
    """霜铠卫士: ice knight, T-visor helm, crystal hammer held forward"""
    c = Canvas(); y, fw, bk = _p(pose)
    ICE, ICE_D, ICE_L = "#7FB8FF", "#4E6FB8", "#CFF4FF"
    legs(c, 11, 17, y, ICE_D)
    c.rect(8 + bk, 11 + y, 16, 11, ICE)
    c.rect(10 + bk, 14 + y, 12, 2, team, sh=False)          # chest band in side colour
    c.rect(6 + bk, 10 + y, 5, 5, ICE_L); c.rect(21 + bk, 10 + y, 5, 5, ICE_L)
    c.rect(10 + bk, 3 + y, 12, 9, STEEL)
    c.rect(15 + bk, 5 + y, 2, 6, OUT); c.rect(12 + bk, 6 + y, 8, 2, OUT)
    c.poly([(14 + bk, 3 + y), (16 + bk, -1 + y), (18 + bk, 3 + y)], ICE_L)   # ice crest
    hx = 22 + fw + bk
    hy = 5 + y - (4 if pose == "attack" else 0)
    c.rect(hx, hy + 4, 2, 15, "#8C7A5A", sh=False)            # haft
    c.poly([(hx - 3, hy + 4), (hx + 1, hy - 1), (hx + 6, hy + 4), (hx + 1, hy + 9)], ICE_L)  # crystal head
    c.dots([(hx + 1, hy + 2), (hx, hy + 4)], WHITE)
    return c


def aegis(team, pose):
    """铁壁: plumed helm, round shield with a side-colour rim, cape behind"""
    c = Canvas(); y, fw, bk = _p(pose)
    c.poly([(9 + bk, 11 + y), (4 + bk, 25), (11 + bk, 25)], team)       # cape
    legs(c, 11, 17, y, STEEL_D)
    c.rect(9 + bk, 11 + y, 14, 11, "#9AA2C8")
    c.rect(9 + bk, 19 + y, 14, 2, "#6B6F9C")
    c.rect(10 + bk, 3 + y, 11, 9, STEEL)
    c.rect(17 + bk, 6 + y, 4, 2, OUT)                          # eye slit
    c.poly([(11 + bk, 3 + y), (8 + bk, -1 + y), (16 + bk, 1 + y), (15 + bk, 3 + y)], GOLD)  # plume
    sx = 23 + fw + bk
    c.ell(sx, 16 + y, 6, 8, team)                              # shield rim
    c.ell(sx, 16 + y, 4.6, 6.6, STEEL)
    c.ell(sx, 16 + y, 1.6, 1.6, GOLD)                          # boss
    return c


def anchor(team, pose):
    """重锚: brass diving helmet with a porthole, heavy coat, anchor in hand"""
    c = Canvas(); y, fw, bk = _p(pose)
    BR, BR_D, COAT = "#C8964A", "#8A5F2C", "#4E5A7A"
    legs(c, 10, 17, y, "#363C58", 5)
    c.rect(7 + bk, 12 + y, 18, 10, COAT)
    c.rect(7 + bk, 18 + y, 18, 2, team, sh=False)              # belt
    c.ell(15 + bk, 8 + y, 7, 6.5, BR)                          # helmet
    c.ell(17 + bk, 8 + y, 3.4, 3.4, BR_D)
    c.ell(17 + bk, 8 + y, 2.2, 2.2, "#9FE7FF")                 # porthole glass
    c.dots([(16 + bk, 7 + y)], WHITE)
    ax = 25 + fw + bk
    ay = 6 + y - (3 if pose == "attack" else 0)
    c.rect(ax, ay, 2, 17, STEEL_D)                             # shank
    c.rect(ax - 3, ay + 3, 8, 2, STEEL_D)                      # stock
    c.ell(ax + 1, ay - 1, 2, 2, STEEL)                         # ring
    c.poly([(ax - 5, ay + 13), (ax + 1, ay + 19), (ax + 7, ay + 13), (ax + 5, ay + 13), (ax + 1, ay + 16), (ax - 3, ay + 13)], STEEL)  # flukes
    c.dots([(ax - 1, ay - 1), (ax - 2, ay)], "#B5B9D8")
    return c


def rail(team, pose):
    """磁轨守卫: armoured frame, horseshoe-magnet gauntlet, glowing core"""
    c = Canvas(); y, fw, bk = _p(pose)
    BL, BL_D, CORE = "#5D7BE0", "#2F3F8A", "#9FE7FF"
    legs(c, 10, 17, y, BL_D, 5)
    c.rect(8 + bk, 11 + y, 16, 11, BL)
    c.ell(16 + bk, 16 + y, 3, 3, team)                         # core in side colour
    c.dots([(15 + bk, 15 + y)], WHITE)
    c.rect(11 + bk, 4 + y, 10, 8, STEEL_D)                     # helm
    c.rect(15 + bk, 6 + y, 6, 2, CORE, sh=False)               # visor
    c.rect(10 + bk, 2 + y, 2, 4, STEEL); c.rect(20 + bk, 2 + y, 2, 4, STEEL)   # antennae
    gx = 22 + fw + bk
    c.rect(gx - 4, 12 + y, 6, 5, STEEL_D)                      # forearm
    c.poly([(gx, 9 + y), (gx + 7, 9 + y), (gx + 7, 12 + y), (gx + 3, 12 + y), (gx + 3, 17 + y), (gx + 7, 17 + y), (gx + 7, 20 + y), (gx, 20 + y)], "#E05A6A")  # magnet
    c.rect(gx + 5, 9 + y, 2, 3, STEEL); c.rect(gx + 5, 17 + y, 2, 3, STEEL)   # pole tips
    if pose == "attack":
        c.dots([(gx + 9, 11), (gx + 10, 14), (gx + 9, 18), (gx + 11, 16)], CORE)
    return c


def breakwater(team, pose):
    """岸垒: stone-teal armour, wave crest, a portcullis gate carried as a wall"""
    c = Canvas(); y, fw, bk = _p(pose)
    TL, TL_D, STONE = "#3FB8A8", "#22706A", "#9A9AB0"
    legs(c, 10, 16, y, TL_D, 5)
    c.rect(7 + bk, 11 + y, 15, 11, TL)
    c.rect(5 + bk, 10 + y, 6, 6, STONE)
    c.rect(9 + bk, 3 + y, 11, 9, STONE)
    c.rect(15 + bk, 6 + y, 5, 2, OUT)
    c.poly([(9 + bk, 4 + y), (11 + bk, 0 + y), (14 + bk, 2 + y), (17 + bk, -1 + y), (19 + bk, 3 + y)], "#7FE8F0")  # wave crest
    gx = 19 + fw + bk
    c.rect(gx, 6 + y, 11, 20 - y, STEEL_D)                    # gate frame
    for i in range(3):
        c.rect(gx + 1 + i * 3, 7 + y, 2, 17, STONE)           # bars
    c.rect(gx, 11 + y, 11, 2, team, sh=False)                 # crossbar in side colour
    c.rect(gx, 18 + y, 11, 1, STONE, sh=False)
    return c


# ================================================================== carries
def drift(team, pose):
    """霓虹漂移者: hover board, visor goggles, short jacket, pulse pistol"""
    c = Canvas(); y, fw, bk = _p(pose)
    PU, PU_D = "#8A5BE8", "#4B2F8A"
    by = 26 + (0 if pose != "idle1" else -1)
    c.rect(6, by - 1, 21, 2, STEEL_D)                          # board
    c.rect(8, by + 1, 17, 1, team, sh=False)                   # board glow
    c.rect(12, 19 + y, 3, by - 20 - y, "#2A2650"); c.rect(17, 19 + y, 3, by - 20 - y, "#2A2650")
    c.rect(11 + bk, 11 + y, 10, 9, PU)
    c.rect(11 + bk, 11 + y, 3, 9, PU_D)
    c.ell(16 + bk, 7 + y, 4.6, 4.6, SKIN)
    c.poly([(11 + bk, 6 + y), (16 + bk, 1 + y), (22 + bk, 4 + y), (20 + bk, 6 + y), (13 + bk, 7 + y)], "#2EE6FF")  # spiked hair
    c.rect(16 + bk, 6 + y, 6, 2, "#FF4FD8", sh=False)          # goggles
    gx = 19 + fw + bk
    c.rect(gx - 2, 14 + y, 5, 2, SKIN)                         # arm
    c.rect(gx + 2, 13 + y, 6, 3, STEEL_D)
    c.rect(gx + 7, 13 + y, 2, 3, "#FF4FD8", sh=False)          # emitter
    if pose == "attack":
        c.rect(gx + 9, 14, 6, 1, "#FFB8F2", sh=False)
    return c


def blade(team, pose):
    """绯刃: crouched swordswoman, long red scarf in side colour, katana"""
    c = Canvas(); y, fw, bk = _p(pose)
    RD, RD_D = "#D8324A", "#7A1A2E"
    c.rect(10, 20 + y, 4, 7 - y, INK_D)                        # back leg
    c.poly([(16, 20 + y), (21, 20 + y), (23, 27), (19, 27)], INK_D)   # front leg, stepping
    c.rect(11 + bk, 11 + y, 10, 10, RD_D)
    c.poly([(11 + bk, 13 + y), (21 + bk, 13 + y), (19 + bk, 21 + y), (13 + bk, 21 + y)], RD)
    c.poly([(11 + bk, 11 + y), (4 + bk, 15 + y), (3 + bk, 19 + y), (11 + bk, 14 + y)], team)   # scarf
    c.ell(16 + bk, 7 + y, 4.4, 4.6, SKIN)
    c.poly([(11 + bk, 7 + y), (14 + bk, 2 + y), (21 + bk, 3 + y), (20 + bk, 6 + y), (13 + bk, 9 + y)], INK)  # hair
    c.rect(12 + bk, 2 + y, 2, 6, INK)                          # ponytail root
    c.dots([(18 + bk, 7 + y), (19 + bk, 7 + y)], "#FF6A7A")
    if pose == "attack":
        c.line(18, 15, 31, 9, "#E8ECFF", 2)                    # slash forward
        c.rect(17, 14, 3, 3, "#3A3668")
    else:
        c.line(17 + bk, 16 + y, 27 + bk, 22 + y, "#E8ECFF", 1)   # blade held low
        c.rect(16 + bk, 15 + y, 3, 2, "#3A3668")               # hilt
    return c


def ember(team, pose):
    """烬星法师: flame hair, long ember robe, fireball floating at the hand"""
    c = Canvas(); y, fw, bk = _p(pose)
    RB, RB_D = "#8A2E3A", "#561C28"
    c.poly([(10 + bk, 26), (12 + bk, 12 + y), (20 + bk, 12 + y), (22 + bk, 26)], RB)
    c.rect(11 + bk, 22, 10, 2, team, sh=False)                 # hem in side colour
    c.rect(12 + bk, 12 + y, 3, 13, RB_D)
    c.ell(16 + bk, 8 + y, 4.4, 4.6, SKIN)
    c.poly([(11 + bk, 8 + y), (12 + bk, 2 + y), (14 + bk, 4 + y), (15 + bk, -1 + y), (18 + bk, 3 + y), (20 + bk, 1 + y), (21 + bk, 7 + y)], "#FF7A2E")  # flame hair
    c.dots([(14 + bk, 1 + y), (17 + bk, 2 + y)], "#FFE08A")
    c.dots([(18 + bk, 8 + y), (19 + bk, 8 + y)], INK)
    fx = 24 + fw + bk
    r = 3.6 if pose == "attack" else 2.8
    c.rect(19 + bk, 14 + y, fx - 19 - bk - 1, 2, SKIN)        # arm
    c.ell(fx + 1, 14 + y, r + 1, r + 1, "#FF7A2E")
    c.ell(fx + 1, 14 + y, r - 0.6, r - 0.6, "#FFE08A")
    return c


def falcon(team, pose):
    """鹰隼: kneeling sniper, feathered cap, long scoped rifle"""
    c = Canvas(); y, fw, bk = _p(pose)
    KH, KH_D = "#C8A85A", "#7A6630"
    c.rect(9, 22, 9, 5, "#4A4630")                             # kneeling legs
    c.rect(16, 19 + y, 4, 8 - y, "#4A4630")
    c.rect(8 + bk, 12 + y, 11, 10, KH)
    c.rect(8 + bk, 17 + y, 11, 2, team, sh=False)              # sash
    c.ell(13 + bk, 8 + y, 4.4, 4.4, SKIN)
    c.rect(8 + bk, 3 + y, 11, 4, KH_D)                         # cap
    c.rect(14 + bk, 5 + y, 7, 2, KH_D)                         # brim
    c.poly([(9 + bk, 4 + y), (4 + bk, 0 + y), (8 + bk, 6 + y)], "#F0E6C8")   # feather
    rx = 12 - (2 if pose == "attack" else 0) + bk
    c.rect(rx, 13 + y, 20, 2, STEEL_D)                         # barrel
    c.rect(rx + 4, 11 + y, 6, 2, INK)                          # scope
    c.rect(rx - 2, 14 + y, 5, 3, "#6A4A2A")                    # stock
    if pose == "attack":
        c.dots([(31, 13), (31, 14), (30, 12)], "#FFE9A8")
    return c


def cinderline(team, pose):
    """焰缆: welder goggles, cable spool on the back, harpoon launcher trailing a burning line"""
    c = Canvas(); y, fw, bk = _p(pose)
    OR, OR_D = "#E07A3A", "#8A4220"
    legs(c, 11, 16, y, "#3A3040", 4)
    c.ell(9 + bk, 14 + y, 4, 4, STEEL_D)                       # spool
    c.ell(9 + bk, 14 + y, 2, 2, team)
    c.rect(11 + bk, 12 + y, 10, 10, OR)
    c.rect(11 + bk, 18 + y, 10, 2, OR_D)
    c.ell(16 + bk, 8 + y, 4.4, 4.6, SKIN)
    c.rect(11 + bk, 4 + y, 10, 3, "#3A3040")                   # cap
    c.rect(15 + bk, 7 + y, 6, 2, "#FFB547", sh=False)          # goggles
    lx = 17 + fw + bk
    c.rect(lx, 14 + y, 9, 4, STEEL_D)                          # launcher
    c.rect(lx + 9, 15 + y, 3, 2, "#FF7A2E", sh=False)          # bolt tip
    c.line(9 + bk, 14 + y, lx + 1, 17 + y, "#FF7A2E", 1)       # cable
    if pose == "attack":
        c.dots([(lx + 13, 15), (lx + 14, 16), (lx + 12, 17)], "#FFE08A")
    return c


# ================================================================== supports
def lumen(team, pose):
    """圣光: white-gold robe, halo, sun staff"""
    c = Canvas(); y, fw, bk = _p(pose)
    c.poly([(9 + bk, 26), (12 + bk, 12 + y), (20 + bk, 12 + y), (23 + bk, 26)], "#F2EEDC")
    c.rect(15 + bk, 12 + y, 2, 13, GOLD, sh=False)
    c.rect(10 + bk, 23, 12, 2, team, sh=False)                 # hem
    c.ell(16 + bk, 8 + y, 4.6, 4.8, SKIN)
    c.ell(15 + bk, 5 + y, 5, 2.4, "#FFE9A8")                   # hair
    c.rect(11 + bk, 5 + y, 3, 8, "#FFE9A8")                    # hair down the back
    c.dots([(18 + bk, 9 + y), (19 + bk, 9 + y)], INK)
    c.ell(16 + bk, 1.5 + y, 6.4, 1.4, GOLD, sh=False)          # halo
    c.ell(16 + bk, 1.5 + y, 4, 0.5, "#14122A", sh=False)
    ox = 25 + fw + bk
    c.rect(ox, 9 + y, 1, 17, "#B9A06A", sh=False)
    c.ell(ox + 0.5, 7 + y, 3.4, 3.4, GOLD)                     # sun
    c.dots([(ox - 3, 4 + y), (ox + 4, 4 + y), (ox - 3, 10 + y), (ox + 4, 10 + y)], "#FFE9A8")
    return c


def seer(team, pose):
    """星语: starry violet cloak with a pointed hood, orbiting star"""
    c = Canvas(); y, fw, bk = _p(pose)
    VI, VI_D = "#6A4FD0", "#3A2A80"
    c.poly([(8 + bk, 26), (12 + bk, 8 + y), (20 + bk, 8 + y), (24 + bk, 26)], VI)
    c.poly([(12 + bk, 9 + y), (16 + bk, 0 + y), (21 + bk, 9 + y)], VI_D)   # hood
    c.ell(17 + bk, 10 + y, 3, 3, SKIN)
    c.dots([(18 + bk, 10 + y)], INK)
    c.dots([(11 + bk, 16), (14 + bk, 21), (19 + bk, 18), (21 + bk, 23), (12 + bk, 24)], "#FFE9A8")   # stars on the cloak
    c.rect(10 + bk, 24, 13, 2, team, sh=False)
    sx = 25 + fw + bk
    sy = 9 + y + (1 if pose == "idle1" else 0)
    c.poly([(sx, sy - 4), (sx + 1, sy - 1), (sx + 4, sy), (sx + 1, sy + 1), (sx, sy + 4), (sx - 1, sy + 1), (sx - 4, sy), (sx - 1, sy - 1)], team)  # star
    c.dots([(sx, sy)], WHITE)
    return c


def tide(team, pose):
    """潮歌祭司: long wave hair, sea-green robe, shell staff, water drops"""
    c = Canvas(); y, fw, bk = _p(pose)
    SG, SG_D = "#3FC8B8", "#1E7A78"
    c.poly([(9 + bk, 26), (12 + bk, 12 + y), (20 + bk, 12 + y), (23 + bk, 26)], SG)
    c.poly([(11 + bk, 17 + y), (21 + bk, 15 + y), (21 + bk, 17 + y), (11 + bk, 19 + y)], team)   # sash
    c.ell(16 + bk, 8 + y, 4.5, 4.6, SKIN)
    c.poly([(11 + bk, 6 + y), (16 + bk, 2 + y), (21 + bk, 5 + y), (13 + bk, 7 + y), (12 + bk, 18 + y), (9 + bk, 15 + y)], "#2E6FD0")  # wave hair
    c.dots([(18 + bk, 8 + y), (19 + bk, 8 + y)], INK)
    ox = 24 + fw + bk
    c.rect(ox, 8 + y, 1, 18, "#D8C8A0", sh=False)
    c.poly([(ox - 3, 8 + y), (ox + 0.5, 3 + y), (ox + 4, 8 + y), (ox + 0.5, 10 + y)], "#FFC8D8")  # shell
    c.dots([(ox + 4, 13 + y), (ox + 5, 16 + y), (ox + 3, 19 + y)], "#9FE7FF")    # drops
    return c


def echo(team, pose):
    """回响: headphones, magenta coat, tuning fork that sends out rings"""
    c = Canvas(); y, fw, bk = _p(pose)
    MG, MG_D = "#D04FC0", "#7A2A80"
    legs(c, 12, 17, y, INK_D, 3)
    c.poly([(10 + bk, 22), (12 + bk, 12 + y), (20 + bk, 12 + y), (22 + bk, 22)], MG)
    c.rect(12 + bk, 12 + y, 3, 10, MG_D)
    c.ell(16 + bk, 8 + y, 4.5, 4.6, SKIN)
    c.ell(15 + bk, 5 + y, 5, 2.4, "#F2EEDC")                   # white hair
    c.rect(11 + bk, 7 + y, 3, 5, team)                         # headphone cup in side colour
    c.rect(12 + bk, 2 + y, 8, 1, STEEL_D, sh=False)            # band
    c.dots([(18 + bk, 8 + y), (19 + bk, 8 + y)], INK)
    fx = 22 + fw + bk
    c.rect(19 + bk, 15 + y, fx - 19 - bk, 2, SKIN)             # arm
    c.rect(fx, 13 + y, 2, 9, STEEL)                            # fork stem
    c.rect(fx - 2, 12 + y, 6, 2, STEEL)
    c.rect(fx - 2, 6 + y, 2, 7, STEEL); c.rect(fx + 2, 6 + y, 2, 7, STEEL)   # prongs
    n = 2 if pose == "attack" else 1
    for i in range(n):
        r = 4 + 3 * i
        c.dots([(fx + 3 + r, 9 + y), (fx + 4 + r, 11 + y), (fx + 3 + r, 13 + y)], "#FF9AE8")
    return c


def harborlight(team, pose):
    """归灯: wide-brim rain hat, oilskin coat, lantern on a pole"""
    c = Canvas(); y, fw, bk = _p(pose)
    YL, YL_D = "#E8C84A", "#8A7020"
    legs(c, 12, 17, y, "#3A4050", 3)
    c.poly([(9 + bk, 23), (12 + bk, 12 + y), (20 + bk, 12 + y), (22 + bk, 23)], YL)
    c.rect(10 + bk, 18 + y, 11, 2, team, sh=False)             # reflective band
    c.ell(16 + bk, 9 + y, 4.2, 4.2, SKIN)
    c.rect(9 + bk, 5 + y, 15, 2, YL_D)                         # brim
    c.rect(12 + bk, 2 + y, 8, 4, YL_D)
    c.dots([(18 + bk, 9 + y), (19 + bk, 9 + y)], INK)
    px = 23 + fw + bk
    c.rect(px, 6 + y, 1, 20 - y, "#6A4A2A", sh=False)          # pole
    c.rect(px + 1, 6 + y, 4, 1, "#6A4A2A", sh=False)
    c.rect(px + 2, 7 + y, 5, 7, STEEL_D)                       # lantern
    c.rect(px + 3, 8 + y, 3, 5, "#FFE08A", sh=False)
    if pose == "attack":
        c.dots([(px + 9, 8), (px + 9, 12), (px + 10, 10)], "#FFE08A")
    return c


# ================================================================== D6 新英雄
def bedrock(team, pose):
    """裂岩: stone-plated brawler, huge rock gauntlets, glowing cracks in the side colour"""
    c = Canvas(); y, fw, bk = _p(pose)
    SA, SA_D, RK = "#C8A070", "#7A5A38", "#8A8098"
    legs(c, 10, 17, y, SA_D, 5)
    c.rect(7 + bk, 11 + y, 17, 11, SA)
    c.line(10 + bk, 13 + y, 14 + bk, 17 + y, team); c.line(14 + bk, 17 + y, 12 + bk, 20 + y, team)   # cracks
    c.line(19 + bk, 12 + y, 17 + bk, 16 + y, team)
    c.rect(10 + bk, 4 + y, 11, 8, RK)                           # stone head
    c.rect(16 + bk, 7 + y, 4, 2, "#FFB547", sh=False)           # eyes
    c.rect(11 + bk, 2 + y, 4, 3, RK); c.rect(17 + bk, 1 + y, 3, 4, RK)   # jagged crown
    c.rect(4 + bk, 12 + y, 5, 7, RK)                            # back fist
    gx = 22 + fw + bk
    gy = 12 + y - (3 if pose == "attack" else 0)
    c.rect(gx - 3, gy + 1, 5, 4, SA_D)                          # forearm
    c.rect(gx, gy - 1, 8, 9, RK)                                # front gauntlet
    c.dots([(gx + 2, gy + 1), (gx + 5, gy + 4)], "#B8B0C8")
    if pose == "attack":
        c.dots([(gx + 9, 26), (gx + 6, 26), (gx + 10, 24)], "#C8A070")
    return c


def downpour(team, pose):
    """疾雨: slate raincoat, short wet hair, twin pistols, scarf in the side colour"""
    c = Canvas(); y, fw, bk = _p(pose)
    SL, SL_D = "#5A6A9A", "#343E66"
    legs(c, 12, 17, y, INK_D, 3)
    c.poly([(10 + bk, 24), (12 + bk, 12 + y), (21 + bk, 12 + y), (22 + bk, 24)], SL)   # long coat
    c.rect(12 + bk, 12 + y, 3, 12, SL_D)
    c.poly([(12 + bk, 12 + y), (6 + bk, 14 + y), (5 + bk, 17 + y), (12 + bk, 14 + y)], team)   # scarf
    c.ell(16 + bk, 8 + y, 4.4, 4.6, SKIN)
    c.poly([(11 + bk, 7 + y), (13 + bk, 3 + y), (20 + bk, 3 + y), (21 + bk, 6 + y), (14 + bk, 6 + y), (12 + bk, 10 + y)], "#9AB8E0")  # hair
    c.dots([(18 + bk, 8 + y), (19 + bk, 8 + y)], INK)
    gx = 20 + fw + bk
    c.rect(gx - 2, 14 + y, 4, 2, SKIN); c.rect(gx + 2, 13 + y, 6, 3, STEEL_D)     # front pistol
    c.rect(gx - 3, 18 + y, 3, 2, SKIN); c.rect(gx, 18 + y, 5, 2, STEEL_D)         # low pistol
    if pose == "attack":
        c.dots([(gx + 9, 14), (gx + 10, 13), (gx + 6, 18), (gx + 7, 19)], "#FFE9A8")
    for (dx, dy) in ((3, 2), (8, 5), (27, 3), (29, 9)):                          # rain
        c.dots([(dx, dy + (1 if pose == "idle1" else 0))], "#9FE7FF")
    return c


def banner(team, pose):
    """旗语: light crimson armour, war flag in the side colour on a tall pole, horn at the belt"""
    c = Canvas(); y, fw, bk = _p(pose)
    CR, CR_D = "#C8405A", "#7A2236"
    fx = 8 + bk + (2 if pose == "attack" else 0)
    c.rect(fx, 1 + y, 1, 26 - y, "#B9A06A", sh=False)            # pole behind
    c.poly([(fx + 1, 1 + y), (fx - 7, 2 + y), (fx - 5, 6 + y), (fx - 7, 10 + y), (fx + 1, 9 + y)], team)   # flag
    c.dots([(fx, 0 + y)], GOLD)
    legs(c, 12, 17, y, "#3A3040", 3)
    c.rect(11 + bk, 12 + y, 10, 10, CR)
    c.rect(11 + bk, 17 + y, 10, 2, GOLD, sh=False)               # belt
    c.ell(19 + bk, 19 + y, 2, 1.6, "#E8D8B0")                     # horn
    c.rect(10 + bk, 11 + y, 4, 3, STEEL)                          # pauldron
    c.ell(16 + bk, 8 + y, 4.4, 4.6, SKIN)
    c.poly([(11 + bk, 7 + y), (13 + bk, 3 + y), (20 + bk, 3 + y), (21 + bk, 6 + y), (13 + bk, 7 + y)], "#3A2A20")   # hair
    c.rect(12 + bk, 3 + y, 9, 2, CR_D)                            # headband
    c.dots([(18 + bk, 8 + y), (19 + bk, 8 + y)], INK)
    ax = 21 + fw + bk
    c.rect(19 + bk, 14 + y, ax - 19 - bk + 2, 2, SKIN)            # arm pointing forward
    if pose == "attack":
        c.dots([(ax + 4, 12), (ax + 5, 15), (ax + 4, 18)], "#FFB8C8")
    return c


HEROES = {
    "aegis": aegis, "anchor": anchor, "frost": frost, "rail": rail, "breakwater": breakwater,
    "drift": drift, "blade": blade, "ember": ember, "falcon": falcon, "cinderline": cinderline,
    "lumen": lumen, "seer": seer, "tide": tide, "echo": echo, "harborlight": harborlight,
    "bedrock": bedrock, "downpour": downpour, "banner": banner,
}


def export(root, heroes=None):
    heroes = heroes or HEROES
    os.makedirs(os.path.join(root, "art", "heroes_b"), exist_ok=True)
    for k, fn in heroes.items():
        sheet = Image.new("RGBA", (S * 4, S * 2), (0, 0, 0, 0))
        for r, team in enumerate((TEAM_A, TEAM_B)):
            for col, pose in enumerate(POSES):
                sheet.paste(fn(team, pose).render(), (col * S, r * S))
        sheet.save(os.path.join(root, "art", "heroes_b", "%s.png" % k))


def review(root, heroes=None, out="D29_英雄总览.png", scale=4):
    """one row per hero: 4 poses (cyan) + idle (red) + idle at game size (x2), on the battle floor colour"""
    heroes = heroes or HEROES
    BG = (20, 24, 36, 255)
    cell = S * scale + 8
    W = cell * 5 + S * 2 + 24
    rows = list(heroes.items())
    sheet = Image.new("RGBA", (W, cell * len(rows)), BG)
    for i, (k, fn) in enumerate(rows):
        frames = [fn(TEAM_A, p).render() for p in POSES] + [fn(TEAM_B, "idle0").render()]
        for j, f in enumerate(frames):
            sheet.alpha_composite(f.resize((S * scale, S * scale), Image.NEAREST), (4 + j * cell, i * cell + 4))
        sheet.alpha_composite(frames[0].resize((S * 2, S * 2), Image.NEAREST), (cell * 5 + 8, i * cell + 4))
        ImageDraw.Draw(sheet).text((cell * 5 + 8, i * cell + S * 2 + 10), k, fill=(200, 200, 230, 255))
    p = os.path.join(root, "docs", "design", "art_review", out)
    sheet.convert("RGB").save(p)
    return p


if __name__ == "__main__":
    root = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
    export(root)
    print("wrote", review(root))
