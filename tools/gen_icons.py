#!/usr/bin/env python3
"""装备图标和技能图标：把 3D 小物件（toy/）和手绘的 2D 特效合成一张图。

  python3 tools/gen_icons.py specs            把 tools/icon_specs.py 写成 toy/icons.json（Godot 按它渲染物件）
  python3 tools/gen_icons.py compose DIR      DIR = render.gd --set icons2 的输出；合成后写进 art/toy/

一条命令全做：tools/render_art.sh icons2。要改哪张图就改 tools/icon_specs.py 里那一条。
需要 pip install cairocffi opencv-python-headless numpy。

做法（每张 320 px 合成，缩到 160 px 存）：渐变底色 + 底纹（光芒 / 速度线 / 波纹 …）→ 后层特效 → 物件的投影、描边、本体
→ 前层特效（刀光、闪电、火花 …，都是 亮芯 + 主色 + 外发光 三层）→ 边框。
边框说明等级：装备 1 级灰、2 级蓝、3 级紫、4 级金（带四个角饰）；技能：主动方框、被动圆框、大招金框。
"""
import json, math, os, sys
import cairocffi as cairo
import cv2
import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
sys.path.insert(0, HERE)
import icon_specs as S  # noqa: E402

N = 320
OUT = 160
C = N / 2.0


def rgb(h):
    h = h.lstrip("#")
    return tuple(int(h[i:i + 2], 16) / 255.0 for i in (0, 2, 4))


def mix(a, b, k):
    a, b = rgb(a), rgb(b)
    return "#" + "".join("%02x" % int(round(255 * (x + (y - x) * k))) for x, y in zip(a, b))


class Layer:
    """a transparent cairo surface in icon units: x to the right, y up, the icon spans -1 .. 1"""

    def __init__(self, unit=True):
        self.s = cairo.ImageSurface(cairo.FORMAT_ARGB32, N, N)
        self.c = cairo.Context(self.s)
        if unit:
            self.c.translate(C, C)
            self.c.scale(C, -C)
        self.c.set_line_cap(cairo.LINE_CAP_ROUND)
        self.c.set_line_join(cairo.LINE_JOIN_ROUND)

    def px(self):
        """premultiplied BGRA, uint8"""
        self.s.flush()
        return np.frombuffer(self.s.get_data(), np.uint8).reshape(N, N, 4).copy()


def over(dst, src, k=1.0):
    """premultiplied src over dst (both uint8 BGRA)"""
    if k < 1.0:
        src = cv2.convertScaleAbs(src, alpha=k)
    inv = 255 - src[:, :, 3]
    return cv2.add(src, cv2.multiply(dst, cv2.merge([inv] * 4), scale=1 / 255.0))


def add_light(dst, src, k=1.0):
    """light: adds colour where dst is opaque"""
    m = dst[:, :, 3]
    lit = cv2.multiply(cv2.convertScaleAbs(src[:, :, :3], alpha=k), cv2.merge([m] * 3), scale=1 / 255.0)
    out = dst.copy()
    out[:, :, :3] = cv2.add(dst[:, :, :3], lit)
    return out


def blur(src, r):
    q = cv2.resize(src, (N // 4, N // 4), interpolation=cv2.INTER_AREA)
    q = cv2.GaussianBlur(q, (0, 0), max(0.3, r / 4.0))
    return cv2.resize(q, (N, N), interpolation=cv2.INTER_LINEAR)


def tint(alpha, col, k=1.0):
    r, g, b = rgb(col)
    a = cv2.convertScaleAbs(alpha, alpha=k)
    return cv2.merge([cv2.convertScaleAbs(a, alpha=b), cv2.convertScaleAbs(a, alpha=g), cv2.convertScaleAbs(a, alpha=r), a])


# ------------------------------------------------------------ shapes
def shape_path(c, kind, r):
    if kind == "circle":
        c.arc(0, 0, r, 0, math.tau)
        return
    q = 0.34 * r
    c.new_sub_path()
    c.arc(r - q, r - q, q, 0, math.pi / 2)
    c.arc(-r + q, r - q, q, math.pi / 2, math.pi)
    c.arc(-r + q, -r + q, q, math.pi, 1.5 * math.pi)
    c.arc(r - q, -r + q, q, 1.5 * math.pi, math.tau)
    c.close_path()


def star(c, x, y, n, r1, r2, rot=0.0):
    c.new_sub_path()
    for i in range(n * 2):
        a = math.tau * i / (n * 2) + math.pi / 2 + rot
        r = r1 if i % 2 == 0 else r2
        c.line_to(x + math.cos(a) * r, y + math.sin(a) * r)
    c.close_path()


def zigzag(x0, y0, x1, y1, seed, amp=0.10, n=6):
    rnd = np.random.RandomState(seed)
    dx, dy = x1 - x0, y1 - y0
    l = math.hypot(dx, dy)
    pts = [(x0, y0)]
    for i in range(1, n):
        k = i / n
        o = (1 if i % 2 else -1) * amp * (0.6 + 0.8 * rnd.rand())
        pts.append((x0 + dx * k - dy / l * o, y0 + dy * k + dx / l * o))
    return pts + [(x1, y1)]


def crescent(c, x, y, r, a0, a1, w):
    """a blade of light: thick in the middle, sharp at both ends"""
    a0, a1 = math.radians(a0), math.radians(a1)
    c.new_sub_path()
    n = 28
    for i in range(n + 1):
        a = a0 + (a1 - a0) * i / n
        c.line_to(x + math.cos(a) * r, y + math.sin(a) * r)
    for i in range(n, -1, -1):
        a = a0 + (a1 - a0) * i / n
        k = r - w * math.sin(math.pi * i / n) ** 0.8
        c.line_to(x + math.cos(a) * k, y + math.sin(a) * k)
    c.close_path()


def fx_path(c, f, grow):
    """adds the path of one effect; returns "fill" or the line width"""
    k = f[0]
    if k == "slash":
        _, x, y, r, a0, a1, w = f[:7]
        crescent(c, x, y, r + grow * 0.5, a0 - grow * 20, a1 + grow * 20, w + grow)
        return "fill"
    if k == "bolt":
        _, x0, y0, x1, y1 = f[:5]
        pts = zigzag(x0, y0, x1, y1, int(abs(x0 * 971 + y0 * 577 + x1 * 311 + y1 * 113) * 10) % 9973)
        c.move_to(*pts[0])
        for p in pts[1:]:
            c.line_to(*p)
        return 0.045 + grow
    if k == "spark":
        _, x, y, s = f[:4]
        star(c, x, y, 4, s + grow, (s + grow) * 0.24)
        return "fill"
    if k == "burst":
        _, x, y, r = f[:4]
        star(c, x, y, 9, r + grow, r * 0.52 + grow * 0.5, 0.2)
        return "fill"
    if k == "ring":
        _, x, y, r, w = f[:5]
        c.new_sub_path()
        c.arc(x, y, r, 0, math.tau)
        return w + grow
    if k == "oval":
        _, x, y, r, w, sq = f[:6]
        c.save()
        c.translate(x, y)
        c.scale(1, sq)
        c.new_sub_path()
        c.arc(0, 0, r, 0, math.tau)
        c.restore()
        return w + grow
    if k == "chev":
        _, x, y, s, ang, n = f[:6]
        a = math.radians(ang)
        for i in range(n):
            ox, oy = x + math.cos(a) * s * 0.75 * i, y + math.sin(a) * s * 0.75 * i
            for j, sg in enumerate((1, -1)):
                b = a + math.radians(135) * sg
                p = (ox + math.cos(b) * s * 0.8, oy + math.sin(b) * s * 0.8)
                if j == 0:
                    c.move_to(*p)
                    c.line_to(ox, oy)
                else:
                    c.line_to(*p)
        return s * 0.30 + grow
    if k == "plus":
        _, x, y, s = f[:4]
        w = s * 0.36 + grow
        s += grow
        c.rectangle(x - w, y - s, 2 * w, 2 * s)
        c.rectangle(x - s, y - w, 2 * s, 2 * w)
        return "fill"
    if k == "lines":
        _, ang, n, l = f[:4]
        a = math.radians(ang)
        rnd = np.random.RandomState(n * 31 + int(ang))
        for i in range(n):
            off = -0.85 + 1.7 * (i + 0.5) / n + 0.10 * (rnd.rand() - 0.5)
            st = -0.95 + 0.5 * rnd.rand()
            x, y = math.cos(a) * st - math.sin(a) * off, math.sin(a) * st + math.cos(a) * off
            q = l * (0.6 + 0.8 * rnd.rand())
            c.move_to(x, y)
            c.line_to(x + math.cos(a) * q, y + math.sin(a) * q)
        return 0.038 + grow * 0.6
    if k == "drops":
        for x, y, s in f[1]:
            s += grow * 0.8
            c.new_sub_path()
            c.move_to(x, y + s * 1.5)
            c.curve_to(x + s * 0.35, y + s * 0.7, x + s * 0.8, y + s * 0.25, x + s * 0.8, y - s * 0.2)
            c.arc_negative(x, y - s * 0.2, s * 0.8, 0, math.pi)
            c.curve_to(x - s * 0.8, y + s * 0.25, x - s * 0.35, y + s * 0.7, x, y + s * 1.5)
            c.close_path()
        return "fill"
    if k == "flake":
        _, x, y, s = f[:4]
        for i in range(3):
            a = math.pi / 3 * i + math.pi / 6
            ux, uy = math.cos(a), math.sin(a)
            c.move_to(x - ux * s, y - uy * s)
            c.line_to(x + ux * s, y + uy * s)
            for sg in (-1, 1):
                for b in (-1, 1):
                    px, py = x + ux * s * 0.60 * sg, y + uy * s * 0.60 * sg
                    q = a + (0 if sg > 0 else math.pi) + b * 0.85
                    c.move_to(px, py)
                    c.line_to(px + math.cos(q) * s * 0.36, py + math.sin(q) * s * 0.36)
        return s * 0.16 + grow
    if k == "cross":
        _, x, y, r = f[:4]
        c.new_sub_path()
        c.arc(x, y, r, 0, math.tau)
        for i in range(4):
            a = math.pi / 2 * i
            c.move_to(x + math.cos(a) * r * 0.62, y + math.sin(a) * r * 0.62)
            c.line_to(x + math.cos(a) * r * 1.36, y + math.sin(a) * r * 1.36)
        return 0.06 + grow
    if k == "beam":
        _, x0, y0, x1, y1, w = f[:6]
        c.move_to(x0, y0)
        c.line_to(x1, y1)
        return w + grow
    if k == "swirl":
        _, x, y, r, arms = f[:5]
        for j in range(arms):
            for i in range(30):
                t = i / 29
                a = math.tau * j / arms + t * 3.6
                q = r * (0.12 + 0.88 * t)
                (c.move_to if i == 0 else c.line_to)(x + math.cos(a) * q, y + math.sin(a) * q)
        return 0.07 + grow
    if k == "crack":
        _, x, y, r, n = f[:5]
        for i in range(n):
            a = math.tau * i / n + 0.35
            pts = zigzag(x, y, x + math.cos(a) * r, y + math.sin(a) * r, i * 7 + n, 0.07, 4)
            c.move_to(*pts[0])
            for p in pts[1:]:
                c.line_to(*p)
        return 0.05 + grow
    if k == "wave":
        _, x, y, r, ang, n = f[:6]
        a = math.radians(ang)
        for i in range(n):
            c.new_sub_path()
            c.arc(x, y, r * (i + 1) / n, a - 0.72, a + 0.72)
        return 0.07 + grow
    if k == "arcup":
        _, x, y, r, a0, a1, w = f[:7]
        c.new_sub_path()
        c.arc(x, y, r, math.radians(a0), math.radians(a1))
        return w + grow
    if k == "dots":
        for x, y, s in f[1]:
            c.new_sub_path()
            c.arc(x, y, s + grow * 0.7, 0, math.tau)
        return "fill"
    raise ValueError(k)


def fx_layers(fs):
    """glow (to be added as light) and the crisp picture of a list of effects"""
    gl, cr = Layer(), Layer()
    for f in fs:
        col = f[-1]
        hard = f[0] in ("drops", "plus", "dots")
        for lay, grow, cc in ((gl, 0.07, col), (cr, 0.055, mix(col, "#120a26", 0.80)), (cr, 0.0, col), (cr, -0.035, "#ffffff")):
            if hard and grow < 0:
                continue
            if grow < 0 and f[0] in ("spark", "burst", "slash"):
                grow = -0.05 if f[0] != "spark" else -min(0.07, f[3] * 0.4)
            c = lay.c
            c.new_path()
            how = fx_path(c, f, grow)
            c.set_source_rgb(*rgb(cc))
            if how == "fill":
                c.fill()
            elif how > 0.008:
                c.set_line_width(how)
                c.stroke()
    return blur(gl.px(), 13), cr.px()


# ------------------------------------------------------------ the tile
def ground(sp, shape):
    lay = Layer()
    c = lay.c
    shape_path(c, shape, 0.97)
    c.clip()
    hi, lo = sp["bg"]
    fx, fy = sp.get("focus", (0.0, 0.12))
    g = cairo.RadialGradient(fx, fy, 0.05, fx, fy, 1.35)
    g.add_color_stop_rgb(0.0, *rgb(mix(hi, "#ffffff", 0.18)))
    g.add_color_stop_rgb(0.42, *rgb(hi))
    g.add_color_stop_rgb(1.0, *rgb(lo))
    c.set_source(g)
    c.paint()
    p = sp.get("pat", "")
    lt = rgb(mix(hi, "#ffffff", 0.45))
    dk = rgb(mix(lo, "#000000", 0.25))
    if p == "rays":
        n = 14
        for i in range(n):
            a = math.tau * i / n
            c.move_to(fx, fy)
            c.line_to(fx + 2.6 * math.cos(a), fy + 2.6 * math.sin(a))
            c.line_to(fx + 2.6 * math.cos(a + math.tau / n / 2), fy + 2.6 * math.sin(a + math.tau / n / 2))
            c.close_path()
        c.set_source_rgba(*lt, 0.30)
        c.fill()
    elif p == "speed":
        a = math.radians(sp.get("ang", 40))
        rnd = np.random.RandomState(5)
        for i in range(15):
            off = -1.4 + 2.8 * i / 14
            c.move_to(-2 * math.cos(a) - math.sin(a) * off, -2 * math.sin(a) + math.cos(a) * off)
            c.line_to(2 * math.cos(a) - math.sin(a) * off, 2 * math.sin(a) + math.cos(a) * off)
            c.set_line_width(0.03 + 0.09 * rnd.rand())
            c.set_source_rgba(*(lt if i % 2 else dk), 0.30)
            c.stroke()
    elif p == "rings":
        for i in range(5):
            c.new_sub_path()
            c.arc(fx, fy, 0.34 + 0.28 * i, 0, math.tau)
            c.set_line_width(0.10)
            c.set_source_rgba(*lt, 0.26 - 0.03 * i)
            c.stroke()
    elif p == "swirl":
        for j in range(5):
            for i in range(40):
                t = i / 39
                an = math.tau * j / 5 + t * 2.6
                (c.move_to if i == 0 else c.line_to)(fx + math.cos(an) * 1.5 * t, fy + math.sin(an) * 1.5 * t)
            c.set_line_width(0.16)
            c.set_source_rgba(*lt, 0.24)
            c.stroke()
    elif p == "grid":
        c.set_line_width(0.028)
        for i in range(-3, 4):
            c.move_to(i * 0.33, -1)
            c.line_to(i * 0.33, 1)
            c.move_to(-1, i * 0.33)
            c.line_to(1, i * 0.33)
        c.set_source_rgba(*lt, 0.30)
        c.stroke()
        for x, y in ((-0.66, 0.66), (0.66, -0.66), (0.66, 0.66), (-0.66, -0.66)):
            c.arc(x, y, 0.055, 0, math.tau)
            c.fill()
    elif p == "ground":
        c.move_to(-1, -0.34)
        c.curve_to(-0.4, -0.22, 0.4, -0.22, 1, -0.34)
        c.line_to(1, -1)
        c.line_to(-1, -1)
        c.close_path()
        c.set_source_rgba(*dk, 0.75)
        c.fill()
    # darker toward the lower edge, so the picture sits on something and the level dots can be read
    v = cairo.LinearGradient(0, -1, 0, -0.35)
    v.add_color_stop_rgba(0, 0, 0, 0, 0.42)
    v.add_color_stop_rgba(1, 0, 0, 0, 0)
    c.set_source(v)
    c.paint()
    return lay.px()


FRAME = {1: ("#b9b4d6", "#5f5a86"), 2: ("#7fe0ff", "#2278c8"), 3: ("#dcb0ff", "#7a35d8"), 4: ("#fff0a0", "#e08a12"),
         "skill": ("#fffaff", "#8d84c4"), "passive": ("#d8d2f0", "#6d659c"), "ult": ("#fff0a0", "#e08a12")}


def frame(shape, kind):
    lay = Layer()
    c = lay.c
    a, b = FRAME[kind]
    w = {1: 0.075, 2: 0.085, 3: 0.095, 4: 0.115, "ult": 0.105}.get(kind, 0.075)
    for r, lw, src in ((0.955, w + 0.05, "#150d2c"), (0.945, w, None)):
        shape_path(c, shape, r)
        c.set_line_width(lw)
        if src:
            c.set_source_rgb(*rgb(src))
        else:
            g = cairo.LinearGradient(0, 1, 0, -1)
            g.add_color_stop_rgb(0, *rgb(a))
            g.add_color_stop_rgb(0.5, *rgb(mix(a, b, 0.55)))
            g.add_color_stop_rgb(1, *rgb(b))
            c.set_source(g)
        c.stroke()
    if kind == 4:              # a finished item: four jewels
        for x, y in ((0, 0.925), (0, -0.925), (0.925, 0), (-0.925, 0)):
            for r, col in ((0.135, "#150d2c"), (0.10, "#ffcf3a"), (0.05, "#fffbe0")):
                c.new_sub_path()
                for i in range(4):
                    q = math.pi / 2 * i
                    c.line_to(x + math.cos(q) * r, y + math.sin(q) * r)
                c.close_path()
                c.set_source_rgb(*rgb(col))
                c.fill()
    return lay.px()


def compose(sp, fg, shape, kind):
    img = ground(sp, shape)
    mask = img[:, :, 3].copy()
    if sp.get("back"):
        gl, cr = fx_layers(sp["back"])
        img = add_light(img, gl, 0.9)
        img = over(img, cv2.bitwise_and(cr, cr, mask=mask))
    if fg is not None:
        a = fg[:, :, 3]
        gh = sp.get("ghost")
        if gh:
            dx, dy, n, col = gh
            for i in range(n, 0, -1):
                M = np.float32([[1, 0, dx * C * i], [0, 1, -dy * C * i]])
                g2 = cv2.warpAffine(a, M, (N, N))
                img = over(img, cv2.bitwise_and(tint(g2, col), tint(g2, col), mask=mask), 0.62 - 0.17 * i)
        halo = tint(cv2.dilate(a, np.ones((9, 9), np.uint8)), sp.get("glow", mix(sp["bg"][0], "#ffffff", 0.55)))
        img = add_light(img, blur(halo, 20), 0.75)
        sh = blur(cv2.warpAffine(tint(a, "#080414"), np.float32([[1, 0, 5], [0, 1, 11]]), (N, N)), 6)
        img = over(img, cv2.bitwise_and(sh, sh, mask=mask), 0.75)
        el = cv2.getStructuringElement(cv2.MORPH_ELLIPSE, (11, 11))
        ol = tint(cv2.GaussianBlur(cv2.dilate(a, el), (3, 3), 0), "#140b28")
        img = over(img, cv2.bitwise_and(ol, ol, mask=mask))
        img = over(img, cv2.bitwise_and(fg, fg, mask=mask))
    if sp.get("front"):
        gl, cr = fx_layers(sp["front"])
        img = add_light(img, gl, 1.0)
        img = over(img, cv2.bitwise_and(cr, cr, mask=mask))
    img = over(img, frame(shape, kind))
    return cv2.resize(img, (OUT, OUT), interpolation=cv2.INTER_AREA)


def save(path, img):
    a = img[:, :, 3:4].astype(np.float32)
    out = img.astype(np.float32)
    out[:, :, :3] = np.where(a > 0, out[:, :, :3] * 255.0 / np.maximum(a, 1), 0)
    cv2.imwrite(path, np.clip(out, 0, 255).astype(np.uint8), [cv2.IMWRITE_PNG_COMPRESSION, 9])


def load(path):
    im = cv2.imread(path, cv2.IMREAD_UNCHANGED)
    if im is None:
        return None
    a = im[:, :, 3:4]
    im[:, :, :3] = cv2.multiply(im[:, :, :3], cv2.merge([a] * 3), scale=1 / 255.0)
    return im


def main():
    if sys.argv[1] == "specs":
        js = {k: sp["fg"] for k, (sp, _, _) in S.ALL.items() if sp.get("fg")}
        with open(os.path.join(ROOT, "toy", "icons.json"), "w", encoding="utf-8") as f:
            json.dump(js, f, ensure_ascii=False, indent=0, sort_keys=True)
        print("toy/icons.json: %d pictures" % len(js))
        return
    src = sys.argv[2]
    out = sys.argv[3] if len(sys.argv) > 3 else os.path.join(ROOT, "art", "toy")
    only = sys.argv[4].split(",") if len(sys.argv) > 4 else None
    n = 0
    for name, (sp, shape, kind) in S.ALL.items():
        if only and not any(name.startswith(o) for o in only):
            continue
        fg = load(os.path.join(src, name + ".png")) if sp.get("fg") else None
        if sp.get("fg") and fg is None:
            print("missing", name)
            continue
        save(os.path.join(out, name + ".png"), compose(sp, fg, shape, kind))
        n += 1
    print("composed %d icons" % n)


if __name__ == "__main__":
    main()
