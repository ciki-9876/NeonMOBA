#!/usr/bin/env python3
"""Hand-built pixel art demo for NEON DRIFT phase B (docs/design/对战美术评估与优化方案.md, section 八).

Everything is drawn from shapes in code on a 32x32 grid with a fixed palette, then shaded and outlined by rules
(top edge of every part lighter, bottom edge darker, 1px outline around the whole silhouette). No AI model, no
third-party asset: the output is ours and the script is the source.

  python3 tools/gen_art_demo.py            -> docs/design/art_review/B_自绘示范.png (+ art/demo/*.png sheets)
"""
import os, sys
import numpy as np
from PIL import Image

S = 32
OUT = "#0B0A18"


def hexc(h):
    h = h.lstrip("#")
    return tuple(int(h[i:i + 2], 16) for i in (0, 2, 4))


def shade(c, k):
    return tuple(max(0, min(255, int(v * k))) for v in c)


class Canvas:
    """Parts are drawn into labelled layers; shading works per part, outline per silhouette."""

    def __init__(self):
        self.px = np.zeros((S, S, 4), np.uint8)
        self.parts = []  # (mask, colour, shade?)

    def _mask(self, fn):
        m = np.zeros((S, S), bool)
        fn(m)
        return m

    def rect(self, x, y, w, h, col, sh=True):
        m = np.zeros((S, S), bool)
        m[max(0, y):max(0, y + h), max(0, x):max(0, x + w)] = True
        self.parts.append((m, hexc(col) if isinstance(col, str) else col, sh))

    def ell(self, cx, cy, rx, ry, col, sh=True):
        yy, xx = np.mgrid[0:S, 0:S]
        m = ((xx + 0.5 - cx) / rx) ** 2 + ((yy + 0.5 - cy) / ry) ** 2 <= 1.0
        self.parts.append((m, hexc(col) if isinstance(col, str) else col, sh))

    def poly(self, pts, col, sh=True):
        from PIL import ImageDraw
        im = Image.new("L", (S, S), 0)
        ImageDraw.Draw(im).polygon(pts, fill=255)
        self.parts.append((np.array(im) > 0, hexc(col) if isinstance(col, str) else col, sh))

    def dots(self, pts, col):
        m = np.zeros((S, S), bool)
        for x, y in pts:
            if 0 <= x < S and 0 <= y < S:
                m[y, x] = True
        self.parts.append((m, hexc(col) if isinstance(col, str) else col, False))

    def line(self, x0, y0, x1, y1, col, w=1):
        from PIL import ImageDraw
        im = Image.new("L", (S, S), 0)
        ImageDraw.Draw(im).line([(x0, y0), (x1, y1)], fill=255, width=w)
        self.parts.append((np.array(im) > 0, hexc(col) if isinstance(col, str) else col, False))

    def render(self, outline=True, flash=0.0):
        img = np.zeros((S, S, 4), np.uint8)
        for m, col, sh in self.parts:
            layer = np.zeros((S, S, 3), np.int32)
            layer[:] = col
            if sh:
                up = np.zeros_like(m); up[1:] = m[:-1]
                dn = np.zeros_like(m); dn[:-1] = m[1:]
                lf = np.zeros_like(m); lf[:, 1:] = m[:, :-1]
                top = m & ~up
                bot = m & ~dn
                left = m & ~lf
                layer[bot] = shade(col, 0.62)
                layer[top] = shade(col, 1.25)
                layer[left & ~top & ~bot] = shade(col, 1.12)
            img[m, :3] = layer[m]
            img[m, 3] = 255
        if flash > 0:
            a = img[..., 3] > 0
            img[a, :3] = (img[a, :3] * (1 - flash) + 255 * flash).astype(np.uint8)
        if outline:
            a = img[..., 3] > 0
            n = np.zeros_like(a)
            n[1:] |= a[:-1]; n[:-1] |= a[1:]; n[:, 1:] |= a[:, :-1]; n[:, :-1] |= a[:, 1:]
            edge = n & ~a
            img[edge, :3] = hexc(OUT)
            img[edge, 3] = 255
        return Image.fromarray(img, "RGBA")


# ------------------------------------------------------------------ palette
TEAM_A = "#4FD8FF"   # viewer's side
TEAM_B = "#FF5A6A"
STEEL = "#8C93B8"
STEEL_D = "#565B86"
SKIN = "#F2C9A0"
HAIR = "#2E2A55"
GOLD = "#FFB547"
WHITE = "#EDEBFF"
TANK = "#6FA8FF"
CARRY = "#FF8A5B"
SUPPORT = "#6FE3B0"


BASE = True   # the review sheet bakes a side disc under the feet; in-game atlases leave it to the engine


def base(c, team, dx=0, dy=0, lean=0):
    """ground shadow + team disc under the feet (read as the side marker at any size)"""
    if not BASE:
        return
    c.ell(16, 28, 10, 3, "#14122A", sh=False)
    c.ell(16, 27.5, 9.2, 2.6, team, sh=False)
    c.ell(16, 27.5, 6.6, 1.6, "#14122A", sh=False)


def hero_tank(team, pose):
    """wide, heavy: tower shield held in front, helmet with a T-visor, shoulder plates"""
    c = Canvas()
    base(c, team)
    bob = 1 if pose == "idle1" else 0
    lunge = 3 if pose == "attack" else (-2 if pose == "hurt" else 0)
    y = -bob
    c.rect(11, 21 + y, 4, 6 - y, STEEL_D)            # legs
    c.rect(17, 21 + y, 4, 6 - y, STEEL_D)
    c.rect(8, 11 + y, 16, 11, TANK)                    # torso
    c.rect(8, 10 + y, 16, 3, shade(hexc(TANK), 1.2))   # pauldron line
    c.rect(6, 10 + y, 5, 5, STEEL)                     # shoulders
    c.rect(21, 10 + y, 5, 5, STEEL)
    c.rect(10, 3 + y, 12, 9, STEEL)                    # helmet
    c.rect(15, 5 + y, 2, 6, OUT_C)                     # visor T
    c.rect(12, 6 + y, 8, 2, OUT_C)
    c.dots([(15, 2 + y), (16, 2 + y)], GOLD)           # crest
    c.rect(20 + lunge, 8 + y, 9, 17, STEEL_D)          # tower shield (front)
    c.rect(21 + lunge, 9 + y, 7, 15, STEEL)
    c.rect(24 + lunge, 11 + y, 1, 11, team, sh=False)  # stripe in side colour
    c.rect(22 + lunge, 15 + y, 5, 1, team, sh=False)
    return c


def hero_carry(team, pose):
    """slim and angular: hooded jacket, long rifle pointing forward, scarf trailing back"""
    c = Canvas()
    base(c, team)
    bob = 1 if pose == "idle1" else 0
    recoil = -2 if pose == "attack" else (-3 if pose == "hurt" else 0)
    y = -bob
    c.rect(12, 21 + y, 3, 6 - y, "#3A3668")
    c.rect(17, 21 + y, 3, 6 - y, "#3A3668")
    c.rect(11, 12 + y, 10, 10, CARRY)                  # jacket
    c.rect(11, 18 + y, 10, 2, shade(hexc(CARRY), 0.8))
    c.ell(16, 8 + y, 5.5, 5.5, "#2E2A55")              # hood
    c.rect(14, 8 + y, 7, 3, SKIN)                      # face opening
    c.dots([(18, 9 + y), (19, 9 + y)], WHITE)          # eye
    c.poly([(11, 13 + y), (6, 17 + y + bob), (6, 20 + y), (11, 17 + y)], team)  # scarf
    c.rect(18 + recoil, 15 + y, 13 - recoil // 2, 3, STEEL_D)  # rifle body
    c.rect(26 + recoil, 14 + y, 5, 1, STEEL)
    c.rect(16 + recoil, 16 + y, 4, 5, "#3A3668")       # stock / arm
    if pose == "attack":
        c.dots([(31, 15), (31, 16)], "#FFE9A8")        # muzzle
    return c


def hero_support(team, pose):
    """soft round silhouette: long coat, halo ring, floating staff orb"""
    c = Canvas()
    base(c, team)
    bob = 1 if pose == "idle1" else 0
    y = -bob
    c.poly([(9, 26), (12, 12 + y), (20, 12 + y), (23, 26)], SUPPORT)   # coat, flares at the hem
    c.rect(12, 18 + y, 8, 2, shade(hexc(SUPPORT), 0.8))
    c.rect(15, 12 + y, 2, 12, WHITE, sh=False)         # front seam
    c.ell(16, 8 + y, 5, 5, SKIN)                       # head
    c.ell(16, 6 + y, 5.4, 3.6, "#E8F7FF")              # hair, pale
    c.dots([(18, 9 + y), (19, 9 + y)], "#2E2A55")
    c.ell(16, 3 + y, 7, 1.6, GOLD, sh=False)           # halo
    c.ell(16, 3 + y, 4.4, 0.6, "#14122A", sh=False)
    ox = 25 + (2 if pose == "attack" else 0) - (3 if pose == "hurt" else 0)
    c.rect(ox, 8 + y, 1, 17, "#B9A06A", sh=False)      # staff
    c.ell(ox + 0.5, 7 + y, 3, 3, team)                 # orb in side colour
    c.dots([(ox - 1, 5 + y), (ox, 5 + y)], WHITE)
    return c


OUT_C = OUT


def frames_for(fn, team):
    return [fn(team, p).render(flash=(0.85 if p == "hurt" else 0.0)) for p in ("idle0", "idle1", "attack", "hurt")]


# ------------------------------------------------------------------ effects
def fx_slash(t):
    """crescent slash that sweeps and fades: 5 frames"""
    out = []
    for i in range(5):
        c = Canvas()
        yy, xx = np.mgrid[0:S, 0:S]
        d = np.hypot(xx + 0.5 - 6, yy + 0.5 - 16)
        ang = np.arctan2(yy + 0.5 - 16, xx + 0.5 - 6)
        sweep = -0.9 + 0.45 * i
        band = (d > 10.5 - i * 0.5) & (d < 17 + i * 0.4) & (ang > sweep - 0.5) & (ang < sweep + 0.5 + 0.1 * i)
        core = (d > 13.0) & (d < 15.0) & (ang > sweep - 0.3) & (ang < sweep + 0.4)
        c.parts.append((band, hexc(TANK if i < 3 else "#8C93B8"), False))
        c.parts.append((core, hexc(WHITE), False))
        im = c.render(outline=False)
        a = np.array(im)
        a[..., 3] = (a[..., 3] * (1.0 if i < 3 else 0.5)).astype(np.uint8)
        out.append(Image.fromarray(a))
    return out


def fx_hit():
    """impact star: 5 frames of expanding spikes + sparks"""
    out = []
    for i in range(5):
        c = Canvas()
        r = 5 + i * 2.2
        for k in range(8):
            a = k * np.pi / 4 + 0.2
            c.line(16 + np.cos(a) * r * 0.45, 16 + np.sin(a) * r * 0.45, 16 + np.cos(a) * r, 16 + np.sin(a) * r, "#FFE9A8" if i < 3 else "#FFB547", 2)
        if i < 3:
            c.ell(16, 16, 5 - i * 1.4, 5 - i * 1.4, WHITE, sh=False)
        im = c.render(outline=False)
        a = np.array(im)
        a[..., 3] = (a[..., 3] * (1.0 - 0.15 * i)).astype(np.uint8)
        out.append(Image.fromarray(a))
    return out


def fx_heal():
    """mint crosses rising, 5 frames"""
    out = []
    spots = [(9, 22), (16, 24), (22, 21), (12, 26), (19, 27)]
    for i in range(5):
        c = Canvas()
        for j, (x, y) in enumerate(spots):
            yy = y - i * 4 - j
            if yy < 2 or i - 0 < 0:
                continue
            c.rect(x - 2, yy, 5, 1, SUPPORT, sh=False)
            c.rect(x, yy - 2, 1, 5, SUPPORT, sh=False)
            c.rect(x - 1, yy - 1, 3, 3, SUPPORT, sh=False)
            c.dots([(x, yy)], WHITE)
        out.append(c.render(outline=False))
    return out


def fx_shield():
    """hex barrier pulsing: 4 frames"""
    out = []
    for i in range(4):
        c = Canvas()
        r = 13 + (1 if i % 2 else 0)
        pts = [(16 + np.cos(k * np.pi / 3) * r, 16 + np.sin(k * np.pi / 3) * r * 0.85) for k in range(6)]
        c.poly(pts, "#2A4B7A", sh=False)
        im = c.render(outline=False)
        a = np.array(im)
        inner = a[..., 3] > 0
        a[inner, 3] = 70
        ring = Canvas()
        from PIL import ImageDraw
        m = Image.new("L", (S, S), 0)
        ImageDraw.Draw(m).polygon(pts, outline=255, width=1)
        mm = np.array(m) > 0
        a[mm, :3] = hexc(TANK if i % 2 == 0 else WHITE)
        a[mm, 3] = 230
        out.append(Image.fromarray(a))
    return out


def fx_stun():
    """three stars orbiting above the head: 4 frames"""
    out = []
    for i in range(4):
        c = Canvas()
        for k in range(3):
            a = i * np.pi / 6 + k * 2 * np.pi / 3
            x = int(16 + np.cos(a) * 9)
            y = int(8 + np.sin(a) * 3)
            c.rect(x - 2, y, 5, 1, "#FFD34F", sh=False)
            c.rect(x, y - 2, 1, 5, "#FFD34F", sh=False)
            c.rect(x - 1, y - 1, 3, 3, "#FFD34F", sh=False)
        out.append(c.render(outline=False))
    return out


def fx_telegraph_dash():
    """not a sprite: documents the ground language (see kit_data._draw_area) as 32px swatches: enemy / ally / heal"""
    out = []
    for col in (TEAM_B, TEAM_A, SUPPORT):
        c = Canvas()
        im = Image.new("RGBA", (S, S), (0, 0, 0, 0))
        a = np.array(im)
        yy, xx = np.mgrid[0:S, 0:S]
        d = np.hypot(xx + 0.5 - 16, yy + 0.5 - 16)
        rgb = hexc(col)
        a[d <= 14.5, :3] = rgb
        a[d <= 14.5, 3] = 26
        ring = (d > 13.2) & (d <= 14.5)
        a[ring, 3] = 230
        out.append(Image.fromarray(a))
    return out


# ------------------------------------------------------------------ sheets
def row(frames, scale, bg):
    W = Image.new("RGBA", (S * scale * len(frames), S * scale), bg)
    for i, f in enumerate(frames):
        up = f.resize((S * scale, S * scale), Image.NEAREST)
        W.alpha_composite(up, (i * S * scale, 0))
    return W


def silhouette(frames, scale):
    out = []
    for f in frames:
        a = np.array(f)
        m = a[..., 3] > 0
        s = np.zeros_like(a)
        s[m] = (237, 235, 255, 255)
        out.append(Image.fromarray(s))
    return out


def main():
    root = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
    os.makedirs(os.path.join(root, "art", "demo"), exist_ok=True)
    heroes = {"tank": hero_tank, "carry": hero_carry, "support": hero_support}
    sets = {k: frames_for(fn, TEAM_A) for k, fn in heroes.items()}
    foes = {k: frames_for(fn, TEAM_B) for k, fn in heroes.items()}
    fx = {"slash": fx_slash(0), "hit": fx_hit(), "heal": fx_heal(), "shield": fx_shield(), "stun": fx_stun(), "ground": fx_telegraph_dash()}

    # atlases that can go straight into the engine: 4 frames x 32 px per hero, side colour baked in
    for k, fr in sets.items():
        sheet = Image.new("RGBA", (S * 4, S), (0, 0, 0, 0))
        for i, f in enumerate(fr):
            sheet.paste(f, (i * S, 0))
        sheet.save(os.path.join(root, "art", "demo", "hero_%s_ally.png" % k))
    for k, fr in fx.items():
        sheet = Image.new("RGBA", (S * len(fr), S), (0, 0, 0, 0))
        for i, f in enumerate(fr):
            sheet.paste(f, (i * S, 0))
        sheet.save(os.path.join(root, "art", "demo", "fx_%s.png" % k))

    # review sheet
    BG = (20, 24, 36, 255)
    SC = 4
    rows = []
    for k in heroes:
        rows.append(row(sets[k] + foes[k][:2] + silhouette(sets[k][:1], SC), SC, BG))
    rows.append(row(fx["slash"] + fx["hit"], SC, BG))
    rows.append(row(fx["heal"] + fx["shield"] + fx["stun"] + fx["ground"], SC, BG))
    W = max(r.width for r in rows)
    H = sum(r.height for r in rows)
    sheet = Image.new("RGBA", (W, H), BG)
    y = 0
    for r in rows:
        sheet.alpha_composite(r, (0, y))
        y += r.height
    out = os.path.join(root, "docs", "design", "art_review", "B_自绘示范.png")
    sheet.convert("RGB").save(out)
    print("wrote", out, sheet.size)
    # the in-game atlases are now drawn per hero by tools/gen_heroes_b.py (D29); export_game() kept for the record


def export_game(root, heroes):
    """B1 pilot atlases for the engine: 4 columns (idle 0, idle 1, attack, hurt pose) x 2 rows (viewer's side cyan,
    other side red), 32 px cells, no baked base (presenter draws the base) and no baked flash (hero.gd modulates)"""
    global BASE
    BASE = False
    os.makedirs(os.path.join(root, "art", "b1"), exist_ok=True)
    for k, fn in heroes.items():
        sheet = Image.new("RGBA", (S * 4, S * 2), (0, 0, 0, 0))
        for row, team in enumerate((TEAM_A, TEAM_B)):
            for col, pose in enumerate(("idle0", "idle1", "attack", "hurt")):
                sheet.paste(fn(team, pose).render(), (col * S, row * S))
        p = os.path.join(root, "art", "b1", "hero_%s.png" % k)
        sheet.save(p)
        print("wrote", p)
    BASE = True


if __name__ == "__main__":
    main()
