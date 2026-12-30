"""网吧里贴着、亮着的画：海报、价目表、白板、屏幕、地毯、窗外。拼成一张图集 art/cafe/pics.png，并给出每张的位置。
   python tools/cafe3d/pics.py      （画面素材取自游戏自己的立绘、地图和战斗截图）"""
import os, json, math, random, glob
from PIL import Image, ImageDraw, ImageFont, ImageFilter, ImageEnhance, ImageChops
HERE = os.path.dirname(os.path.abspath(__file__)); ROOT = os.path.join(HERE, "../.."); OUT = os.path.join(ROOT, "art/cafe")
BLK = "/usr/share/fonts/opentype/noto/NotoSansCJK-Black.ttc"; BLD = "/usr/share/fonts/opentype/noto/NotoSansCJK-Bold.ttc"; REG = "/usr/share/fonts/opentype/noto/NotoSansCJK-Medium.ttc"
if not os.path.exists(REG): REG = "/usr/share/fonts/opentype/noto/NotoSansCJK-Regular.ttc"
SHOTS = os.environ.get("CAFE_SHOTS", os.path.join(HERE, "shots"))        # a few frames of the game for the monitors
rnd = random.Random(5)
def F(p, s): return ImageFont.truetype(p, s, index=2)
def new(w, h, c): return Image.new("RGBA", (w, h), c)
def grad(w, h, a, b, ang=0):
    a, b = [tuple(int(c[i:i + 2], 16) for i in (0, 2, 4)) for c in (a, b)]; im = Image.new("RGB", (2, 64))
    for y in range(64):
        for x in (0, 1): im.putpixel((x, y), tuple(int(a[i] + (b[i] - a[i]) * y / 63) for i in range(3)))
    return im.resize((w, h), Image.BICUBIC).convert("RGBA")
def text(d, xy, t, f, fill, anchor="mm", sw=0, sf=None, sp=0):
    d.text(xy, t, font=f, fill=fill, anchor=anchor, stroke_width=sw, stroke_fill=sf)
def hero(id, h): im = Image.open(os.path.join(ROOT, f"art/ui/full_{id}.png")).convert("RGBA"); im = im.crop(im.getbbox()); return im.resize((int(im.width * h / im.height), h), Image.LANCZOS)
def flame(h, c):
    a = Image.open(os.path.join(ROOT, "art/ui/fine_flame.png")).convert("RGBA").split()[3]; a = a.crop(a.getbbox()); a = a.resize((int(a.width * h / a.height), h), Image.LANCZOS); im = Image.new("RGBA", a.size, c); im.putalpha(a); return im
def worn(im, k=0.10):                      # paper: a little uneven, darker at the rim
    n = Image.effect_noise((im.width // 6 + 1, im.height // 6 + 1), 60).resize(im.size, Image.BICUBIC).filter(ImageFilter.GaussianBlur(5)).convert("RGB"); r = im.convert("RGB"); r = Image.blend(r, ImageChops.soft_light(r, n), k * 3)
    v = Image.new("L", im.size, 0); ImageDraw.Draw(v).rectangle((5, 5, im.width - 6, im.height - 6), fill=255); v = v.filter(ImageFilter.GaussianBlur(7)); return Image.composite(r, ImageEnhance.Brightness(r).enhance(0.80), v).convert("RGBA")
P = {}
def poster(id, name, en, c1, c2, band, ink="ffffff", flip=False):
    W, H = 264, 366; im = grad(W, H, c1, c2); d = ImageDraw.Draw(im)
    lay = new(W, H, (0, 0, 0, 0)); l = ImageDraw.Draw(lay); b = tuple(int(band[i:i + 2], 16) for i in (0, 2, 4))
    for i in range(3): l.polygon([(-20 + i * 96, H), (70 + i * 96, H), (190 + i * 96, 0), (100 + i * 96, 0)], fill=(*b, 60 + 50 * i))
    im.alpha_composite(lay); f = F(BLK, 78); t = Image.new("RGBA", (W, H), (0, 0, 0, 0)); td = ImageDraw.Draw(t)
    td.text((W / 2, 50), name, font=f, fill=(*b, 255), anchor="mm"); im.alpha_composite(t)
    h = hero(id, 262); 
    if flip: h = h.transpose(Image.FLIP_LEFT_RIGHT)
    x = (W - h.width) // 2; sh = Image.new("RGBA", h.size, (10, 8, 24, 150)); sh.putalpha(h.split()[3].point(lambda v: v * 0.55)); im.alpha_composite(sh.filter(ImageFilter.GaussianBlur(4)), (max(0, x + 7), 74)) if h.width < W else None
    if h.width > W: h = h.crop(((h.width - W) // 2, 0, (h.width + W) // 2, h.height)); x = 0
    im.alpha_composite(h, (x, 68)); d.rectangle((0, H - 40, W, H), fill=(14, 12, 26, 255)); text(d, (14, H - 20), "NEON", F(BLK, 20), "#ffd23f", "lm"); text(d, (W - 14, H - 20), en, F(BLD, 15), "#ffffff", "rm")
    P["po_" + id] = worn(im)
poster("blade", "绯刃", "CRIMSON EDGE", "2a1420", "8c1f3a", "ff5a6e"); poster("ember", "烬星", "EMBER", "ffd45a", "e8862a", "fff0b0"); poster("falcon", "鹰隼", "FALCON", "1d5a5a", "2f9a8a", "bff0d8")
poster("tide", "潮汐", "TIDE", "1a4a8a", "46b8d8", "d8f8ff"); poster("frost", "霜铠", "FROST", "3a4a7a", "a8c8e8", "ffffff"); poster("drift", "漂移者", "DRIFTER", "1c1636", "5a34a8", "7ff0ff"); poster("aegis", "铁壁", "AEGIS", "24407a", "6a94d8", "ffe08a", flip=True); poster("seer", "星占", "SEER", "2a1a52", "8a5ac8", "ffd98a")
def notice(key, W, H, c1, c2, rows):
    im = grad(W, H, c1, c2); d = ImageDraw.Draw(im)
    for r in rows: text(d, (r[0], r[1]), r[2], F(r[3], r[4]), r[5], r[6] if len(r) > 6 else "mm")
    P[key] = worn(im, 0.07); return d
notice("po_city", 264, 366, "ffd23f", "f0a820", [(132, 60, "城市赛", BLK, 72, "#1a1826"), (132, 122, "报名开始", BLK, 44, "#1a1826"), (132, 300, "三人成队  带上身份证", BLD, 20, "#3a2a10"), (132, 334, "报名处：星火网咖 周叔", BLD, 19, "#3a2a10")])
_c = flame(120, (190, 40, 40, 255)); P["po_city"].alpha_composite(_c, (132 - _c.width // 2, 156))
notice("po_night", 200, 270, "232048", "4a2f7a", [(100, 46, "通宵", BLK, 60, "#ffd23f"), (100, 104, "22:00 - 8:00", BLK, 25, "#ffffff"), (100, 172, "20", BLK, 86, "#ff6f7e"), (160, 198, "元", BLK, 26, "#ffffff"), (100, 240, "送泡面一桶", BLD, 21, "#ffe9a0")])
notice("po_smoke", 150, 150, "f4f1ea", "e6e0d4", [(75, 128, "请勿吸烟", BLK, 22, "#c22a3a")]); _d = ImageDraw.Draw(P["po_smoke"]); _d.ellipse((38, 14, 112, 88) if False else (40, 16, 110, 86), outline="#d0283a", width=9); _d.rectangle((54, 46, 92, 55), fill="#2a2a34"); _d.rectangle((92, 46, 99, 55), fill="#ff9a3a"); _d.line((51, 27, 99, 75), fill="#d0283a", width=9)
def menu():
    W, H = 420, 300; im = new(W, H, "#23302c"); d = ImageDraw.Draw(im); n = Image.effect_noise((W, H), 28).convert("L"); im = Image.composite(new(W, H, "#2c3b36"), im, n); d = ImageDraw.Draw(im)
    text(d, (W / 2, 34), "价 目 表", F(BLK, 36), "#ffe08a"); d.line((30, 62, W - 30, 62), fill="#d8d4c4", width=3)
    for i, (a, b) in enumerate([("上网", "5 / 小时"), ("包夜", "20"), ("泡面", "6"), ("加个蛋", "2"), ("汽水", "4"), ("烤肠", "3")]):
        y = 92 + i * 34; text(d, (40, y), a, F(BLD, 25), "#f4f0e4", "lm"); text(d, (W - 40, y), b, F(BLK, 25), "#ffd23f", "rm")
        for x in range(150, 268, 10): d.ellipse((x, y + 4, x + 3, y + 7), fill="#7a8a80")
    P["menu"] = im
menu()
def board(key, W, H, team=False):
    im = grad(W, H, "f6f7f8", "e4e8ec"); d = ImageDraw.Draw(im); ink, red, blu = "#2a3550", "#d43a48", "#2f74c8"
    if team:
        text(d, (W * 0.33, H * 0.36), "星火", F(BLK, 92), ink); d.line((W * 0.10, H * 0.62, W * 0.58, H * 0.585), fill=red, width=8); f = flame(110, (212, 58, 72, 255)); im.alpha_composite(f, (int(W * 0.68), int(H * 0.10)))
        for i, t in enumerate(["目标：打到世界赛", "谁迟到谁请泡面", "电费别超！！ —周叔"]): text(d, (W * 0.08, H * 0.71 + i * 30), t, F(BLD, 21), [ink, blu, red][i], "lm")
    else:
        cx, cy, R = W * 0.30, H * 0.52, H * 0.36; d.ellipse((cx - R, cy - R, cx + R, cy + R), outline=ink, width=5); d.ellipse((cx - R * .3, cy - R * .3, cx + R * .3, cy + R * .3), outline="#d8a020", width=5)
        for a, c in ((200, blu), (165, blu), (235, blu), (20, red), (345, red), (60, red)): x, y = cx + R * .66 * math.cos(math.radians(a)), cy + R * .66 * math.sin(math.radians(a)); d.ellipse((x - 11, y - 11, x + 11, y + 11), fill=c)
        d.line((cx - R * .5, cy + 6, cx - 24, cy - 40, cx + R * .32, cy - 52), fill=blu, width=5, joint="curve"); d.polygon([(cx + R * .32 - 4, cy - 66), (cx + R * .32 + 18, cy - 50), (cx + R * .32 - 8, cy - 38)], fill=blu)
        text(d, (W * 0.60, H * 0.16), "第一手抢占点", F(BLK, 26), ink, "lm")
        for i, t in enumerate(["1 坦克先进圈", "2 辅助留技能救人", "3 输出绕左边草丛", "4 赢了别追出去"]): text(d, (W * 0.60, H * 0.32 + i * 34), t, F(BLD, 21), [ink, ink, red, blu][i], "lm")
        for i, c in enumerate(["#ffe27a", "#a8e8c8", "#ffc0cc"]): x = W * 0.61 + i * 60; d.rectangle((x, H * .80, x + 46, H * .80 + 40), fill=c); d.line((x + 7, H * .80 + 14, x + 38, H * .80 + 14), fill="#6a6a78", width=3); d.line((x + 7, H * .80 + 25, x + 30, H * .80 + 25), fill="#6a6a78", width=3)
    P[key] = im
board("wb_team", 420, 280, True); board("wb_plan", 460, 300)
# ---- screens
SW, SH = 384, 216
fr = sorted(glob.glob(SHOTS + "/g*.jpg"))
for i in range(5):
    im = Image.open(fr[i % len(fr)]).convert("RGB").resize((SW, SH), Image.LANCZOS) if fr else grad(SW, SH, "2f6f8f", "58a88c").convert("RGB"); P[f"s_game{i}"] = ImageEnhance.Contrast(ImageEnhance.Color(im).enhance(1.15)).enhance(1.08).convert("RGBA")
P["s_desk"] = Image.open(SHOTS + "/desk.jpg").convert("RGB").resize((1152, 648), Image.LANCZOS)              # the desktop itself (sim/shots_ui.gd desktop): the camera starts on it
def ui(key, bg, fn, w=SW, h=SH): im = new(w, h, bg); fn(ImageDraw.Draw(im), im); P[key] = im
def _data(d, im):
    text(d, (16, 22), "对手录像 · 数据", F(BLK, 20), "#dffcff", "lm"); c = ["#38e0c8", "#5aa8ff", "#ffd23f", "#ff6f7e"]
    for i in range(7): h = [60, 92, 48, 110, 78, 120, 66][i]; d.rounded_rectangle((18 + i * 26, 190 - h, 36 + i * 26, 190), 3, fill=c[i % 2])
    pts = [(214 + i * 22, 100 - [10, 34, 22, 48, 40, 62, 54, 70][i]) for i in range(8)]; d.line(pts, fill="#ffd23f", width=5, joint="curve")
    for i in range(3): d.rounded_rectangle((212, 122 + i * 26, 212 + [150, 120, 84][i], 138 + i * 26), 5, fill=c[i])
ui("s_data", "#0f2230", _data)
def _map(d, im): m = Image.open(os.path.join(ROOT, "art/toy/map_fine_core_ring.png")).convert("RGBA").resize((200, 200), Image.LANCZOS); im.alpha_composite(m, (8, 8)); d.line((44, 108, 90, 60, 130, 74), fill="#5ad8ff", width=5); d.line((172, 108, 140, 150, 112, 130), fill="#ff6f7e", width=5); [d.rounded_rectangle((224, 18 + i * 32, 224 + [140, 110, 128, 90, 120, 70][i], 38 + i * 32), 6, fill=["#28506a", "#28506a", "#28506a", "#5a3040", "#5a3040", "#5a3040"][i]) for i in range(6)]
ui("s_map", "#12182a", _map)
def _live(d, im):
    g = P["s_game1"].resize((268, 151)); im.alpha_composite(g, (8, 34)); d.rounded_rectangle((8, 8, 70, 28), 6, fill="#ff3f6a"); text(d, (39, 18), "直播中", F(BLK, 14), "#ffffff"); text(d, (268, 18), "人气 8,240", F(BLD, 13), "#ffd6e4", "rm")
    for i in range(8): d.rounded_rectangle((286, 12 + i * 25, 286 + [86, 60, 78, 90, 52, 82, 66, 88][i], 30 + i * 25), 7, fill=["#5a3a7a", "#7a3a62", "#3a4a8a"][i % 3])
    d.rounded_rectangle((8, 192, 276, 208), 6, fill="#3a2a52")
ui("s_live", "#1f1530", _live)
def _code(d, im):
    d.rectangle((0, 0, SW, 26), fill="#e8ecf4"); text(d, (12, 13), "论文_第七版_真的最终.doc", F(BLD, 14), "#3a4458", "lm")
    for i in range(9): d.rounded_rectangle((40, 44 + i * 18, 40 + [290, 300, 280, 150, 300, 290, 296, 220, 90][i], 52 + i * 18), 4, fill="#aab4c6")
ui("s_doc", "#fafbfd", _code)
def _film(d, im): im.alpha_composite(grad(SW, SH, "ffb45a", "6a3a8a")); d.ellipse((150, 60, 234, 144), fill="#fff0c0"); d.polygon([(0, 216), (0, 150), (90, 96), (170, 170), (260, 110), (384, 176), (384, 216)], fill="#2a1a44"); text(d, (192, 200), "——那年夏天，风很大。", F(BLD, 15), "#ffffff")
ui("s_film", "#000000", _film)
def _tv(d, im):
    im.alpha_composite(P["s_game3"].resize((SW, SH))); d.rectangle((0, 0, SW, 34), fill="#11101c"); d.polygon([(92, 0), (292, 0), (276, 40), (108, 40)], fill="#ffd23f"); text(d, (192, 18), "2 : 1", F(BLK, 25), "#15131f"); text(d, (46, 17), "天穹", F(BLK, 18), "#8fd8ff"); text(d, (338, 17), "赤潮", F(BLK, 18), "#ff9aa4"); d.rectangle((0, 188, SW, 216), fill="#1a1830"); text(d, (12, 202), "职业联赛 · 决胜局", F(BLD, 15), "#ffffff", "lm")
ui("s_tv", "#000000", _tv)
def _off(d, im): im.alpha_composite(grad(SW, SH, "1c1a2c", "12111e")); d.polygon([(0, 0), (150, 0), (40, 216), (0, 216)], fill="#262338")
ui("s_off", "#12111e", _off)
# ---- cloth, floor, outside
def rug():
    W, H = 720, 480; im = new(W, H, "#262b55"); d = ImageDraw.Draw(im); d.rectangle((14, 14, W - 15, H - 15), outline="#c79a4a", width=7); d.rectangle((30, 30, W - 31, H - 31), outline="#4d59ab", width=3)
    for i in range(-10, 30): d.line((i * 40, 34, i * 40 + 412, H - 34), fill="#2b3160", width=9)
    f = flame(78, (206, 156, 74, 255)); im.alpha_composite(f, ((W - f.width) // 2, 366)); n = Image.effect_noise((W, H), 40).convert("L").point(lambda v: 110 + (v - 128) * 0.5); r = ImageChops.soft_light(im.convert("RGB"), Image.merge("RGB", (n, n, n))); P["rug"] = r.convert("RGBA")
rug()
def rug2():
    W, H = 480, 360; im = new(W, H, "#3f7a6c"); d = ImageDraw.Draw(im)
    for i in range(6): d.rectangle((0, i * 60, W, i * 60 + 30), fill="#e9dfc6" if i % 2 else "#4d8d7c")
    for i in range(12):
        for j in range(3): x, y = 20 + i * 40, 75 + j * 120; d.polygon([(x, y - 11), (x + 13, y), (x, y + 11), (x - 13, y)], fill="#e2b04a")
    P["rug2"] = worn(im, 0.10)
rug2()
def rug3():                                                 # the lounge from level 2 on
    W, H = 480, 360; im = new(W, H, "#27395c"); d = ImageDraw.Draw(im); d.rectangle((12, 12, W - 13, H - 13), outline="#e9dfc6", width=8); d.rectangle((28, 28, W - 29, H - 29), outline="#c8664a", width=5)
    for j in range(4):
        y = 62 + j * 78; pts = [(40 + i * 20, y + (16 if i % 2 else -16)) for i in range(21)]; d.line(pts, fill="#e9dfc6" if j % 2 == 0 else "#d9854e", width=9, joint="curve"); d.line([(x, y_ + 16) for x, y_ in pts], fill="#3c5684", width=5, joint="curve")
    P["rug3"] = worn(im, 0.10)
rug3()
def flag():
    W, H = 260, 400; im = grad(W, H, "2c3470", "20254f"); d = ImageDraw.Draw(im); f = flame(170, (255, 210, 63, 255)); im.alpha_composite(f, ((W - f.width) // 2, 50)); text(d, (W / 2, 280), "星火", F(BLK, 78), "#ffffff"); text(d, (W / 2, 344), "SPARK", F(BLK, 34), "#ffd23f"); d.rectangle((0, 0, 9, H), fill="#ffd23f"); d.rectangle((W - 10, 0, W, H), fill="#ffd23f"); P["flag"] = im
flag()
def mat(): W, H = 420, 220; im = new(W, H, "#3a3f46"); d = ImageDraw.Draw(im); d.rectangle((12, 12, W - 13, H - 13), outline="#b98f4a", width=6); text(d, (W / 2, H / 2 - 4), "欢迎光临", F(BLK, 74), "#c9a05a"); P["mat"] = worn(im, 0.12)
mat()
def lightbox():
    W, H = 260, 420; im = grad(W, H, "ffe27a", "ffc93f"); d = ImageDraw.Draw(im); f = flame(96, (200, 40, 48, 255)); im.alpha_composite(f, ((W - f.width) // 2, 18)); 
    for i, t in enumerate("星火"): text(d, (W / 2 - 52 + i * 104, 168), t, F(BLK, 92), "#1a1826")
    text(d, (W / 2, 250), "网 咖", F(BLK, 58), "#1a1826"); d.rounded_rectangle((26, 300, W - 26, 352), 10, fill="#c8283a"); text(d, (W / 2, 326), "通宵 20 元", F(BLK, 32), "#ffffff"); text(d, (W / 2, 384), "24 小时营业", F(BLD, 25), "#5a3a10"); P["lightbox"] = im
lightbox()
def onair(): W, H = 300, 110; im = new(W, H, "#2a0f1e"); d = ImageDraw.Draw(im); d.rounded_rectangle((6, 6, W - 7, H - 7), 14, outline="#ff5a86", width=6); text(d, (W / 2, H / 2 - 4), "直播中", F(BLK, 62), "#ff7a9c"); P["onair"] = im
onair()
def city(night):
    W, H = 640, 300; im = grad(W, H, "1d2158", "8a5a9a") if night else grad(W, H, "7fc4f4", "e8f4ff"); d = ImageDraw.Draw(im); r = random.Random(3)
    if night:
        for i in range(40): x, y = r.random() * W, r.random() * 130; d.ellipse((x, y, x + 2, y + 2), fill="#c8d0ff")
    else:
        for x, y, s in ((90, 60, 1.0), (330, 40, 1.3), (540, 84, 0.9)): [d.ellipse((x + dx * s, y + dy * s, x + (dx + 60) * s, y + (dy + 34) * s), fill="#ffffff") for dx, dy in ((0, 10), (30, 0), (62, 12))]
    for lay in range(3):
        x = -10
        while x < W:
            w = r.randint(38, 84); h = r.randint(60, 150) + (2 - lay) * 46; c = (["#4a4488", "#332f70", "#1e1c4c"] if night else ["#a8c4dc", "#86a8c8", "#6488ac"])[lay]; d.rectangle((x, H - h, x + w, H), fill=c)
            lit = r.random() < 0.75
            for yy in range(H - h + 12, H, 20):
                for xx in range(x + 8, x + w - 12, 17):
                    if r.random() < ((0.50 if lit else 0.12) if night else 0.8): d.rectangle((xx, yy, xx + 8, yy + 11), fill=r.choice(["#ffc870", "#ffd890", "#ffc870", "#f0b060", "#9ad0ff"]) if night else ["#c4dcee", "#a4c4de", "#88abcc"][lay])
            x += w + r.randint(0, 6)
    return im.filter(ImageFilter.GaussianBlur(1.1))
P["win_n"] = city(True); P["win_d"] = city(False)
def books():
    W, H = 300, 90; im = new(W, H, "#241c26"); d = ImageDraw.Draw(im); x = 2; r = random.Random(9)
    while x < W - 14: w = r.randint(11, 22); h = r.randint(62, 86); c = r.choice(["#c8483f", "#e0a83a", "#3f7ab0", "#4a9a7a", "#e8dcc4", "#7a5aa8", "#d87a94"]); d.rectangle((x, H - h, x + w - 2, H), fill=c); d.rectangle((x + 2, H - h + 10, x + w - 5, H - h + 14), fill="#ffffff80"); x += w
    P["books"] = im
books()
def photos():
    for k, (bg, ids) in enumerate((("ffd98a", ["ember", "falcon"]), ("8fc8e8", ["tide", "aegis"]), ("c8a0e0", ["blade", "lumen"]))):
        im = new(150, 180, "#fbf8f0"); g = grad(130, 128, bg, "ffffff"); 
        for i, id in enumerate(ids): h = hero(id, 118); h = h.crop((0, 0, min(h.width, 90), 118)); g.alpha_composite(h, (4 + i * 50, 10))
        im.alpha_composite(g, (10, 10)); text(ImageDraw.Draw(im), (75, 158), ["城市赛", "第一次集训", "生日快乐"][k], F(BLD, 18), "#3a3444"); P[f"photo{k}"] = im
photos()
def calendar():
    im = new(150, 190, "#fdfbf5"); d = ImageDraw.Draw(im); d.rectangle((0, 0, 150, 44), fill="#d0384a"); text(d, (75, 22), "星火", F(BLK, 26), "#ffffff")
    for i in range(35):
        x, y = 16 + (i % 7) * 19, 62 + (i // 7) * 25; text(d, (x, y), str(i + 1) if i < 31 else "", F(BLD, 12), "#d0384a" if i % 7 > 4 else "#4a4a5a")
    d.ellipse((102, 76, 124, 98), outline="#d0384a", width=3); P["calendar"] = im
calendar()
def packs():
    for k, (a, b, t) in enumerate((("f0463a", "ffd23f", "薯片"), ("3aa86a", "eaffd8", "海苔"), ("3f74d8", "ffffff", "虾条"), ("ffb03a", "7a2a1a", "锅巴"))):
        im = grad(96, 120, a, a); d = ImageDraw.Draw(im); d.ellipse((14, 26, 82, 94), fill="#" + b); text(d, (48, 60), t, F(BLK, 28), "#" + a); d.rectangle((0, 0, 96, 9), fill="#e8e8ee"); d.rectangle((0, 111, 96, 120), fill="#e8e8ee"); P[f"pack{k}"] = im
packs()
def cup():
    im = grad(200, 90, "e83a30", "c82a2a"); d = ImageDraw.Draw(im); d.rectangle((0, 0, 200, 14), fill="#fff4e0"); d.rectangle((0, 78, 200, 90), fill="#ffd23f")
    for x in (50, 150): text(d, (x, 46), "泡面", F(BLK, 34), "#fff4e0")
    P["cup"] = im
cup()
def table():
    m = Image.open(os.path.join(ROOT, "art/toy/map_fine_core_ring.png")).convert("RGBA").resize((400, 400), Image.LANCZOS); im = grad(560, 420, "0c2a3a", "103a4a"); d = ImageDraw.Draw(im)
    for i in range(0, 560, 28): d.line((i, 0, i, 420), fill="#17495a", width=1); d.line((0, i, 560, i), fill="#17495a", width=1)
    im.alpha_composite(m, (80, 10)); d.rectangle((6, 6, 553, 413), outline="#38e0c8", width=5); P["maptable"] = im
table()

def pack(S=2560):
    """lowest place first (skyline)"""
    small = {"s_": 0.75, "po_": 0.84, "rug": 0.84, "win": 0.8, "flag": 0.9, "light": 0.8, "maptable": 0.7}
    for k in P:
        for q, z in small.items():
            if k.startswith(q) and k != "s_desk": P[k] = P[k].resize((int(P[k].width * z), int(P[k].height * z)), Image.LANCZOS)
    os.makedirs(OUT, exist_ok=True); A = Image.new("RGB", (S, S), "#1a1826"); R = {}; pad = 4; sky = [(0, 0, S)]                     # x, y, width
    for k in sorted(P, key=lambda k: (-P[k].height, -P[k].width)):
        im = P[k]; w, h = im.width + 2 * pad, im.height + 2 * pad; best = None
        for i, (x, _, _) in enumerate(sky):
            if x + w > S: continue
            y = max(q[1] for q in sky if q[0] < x + w and q[0] + q[2] > x)
            if y + h <= S and (best is None or (y, x) < best): best = (y, x)
        assert best, (k, "does not fit"); y, x = best; big = im.resize((w, h)); big.paste(im, (pad, pad)); A.paste(big.convert("RGB"), (x, y))
        R[k] = [(x + pad + 0.5) / S, (y + pad + 0.5) / S, (x + pad + im.width - 0.5) / S, (y + pad + im.height - 0.5) / S]
        new_ = [(x, y + h, w)]
        for q in sky:
            if q[0] < x: new_.append((q[0], q[1], min(q[2], x - q[0])))
            if q[0] + q[2] > x + w: n0 = max(q[0], x + w); new_.append((n0, q[1], q[0] + q[2] - n0))
        sky = sorted(new_)
    A.save(OUT + "/pics.png"); [json.dump(R, open(p, "w")) for p in (HERE + "/pics.json", OUT + "/pics.json")]; print("pics", len(P), "used to", max(q[1] for q in sky))
if __name__ == "__main__": pack()
def grain(n=512):
    """r = wood (lines along u), g = cloth, b = brush: all tile"""
    import numpy as np; rg = np.random.default_rng(4); fx, fy = np.meshgrid(np.fft.fftfreq(n) * n, np.fft.fftfreq(n) * n)
    def nz(sx, sy, p=1.0): a = np.fft.ifft2(np.fft.fft2(rg.standard_normal((n, n))) * np.exp(-((fx / sx) ** 2 + (fy / sy) ** 2)) ** p).real; a -= a.mean(); return a / a.std()
    yy = np.arange(n)[:, None] / n; w = nz(2.2, 9); rings = np.sin(2 * np.pi * (14 * yy + 0.55 * w)); wood = 0.42 * nz(5, 90) + 0.38 * np.sign(rings) * np.abs(rings) ** 1.6 + 0.30 * nz(3, 26); x = np.arange(n)
    X, Y = np.meshgrid(x, x); weave = np.sin(X * 2 * np.pi / 8) * np.sin(Y * 2 * np.pi / 8) * 0.7 + 0.5 * nz(60, 60) + 0.35 * nz(12, 12); brush = 0.7 * nz(6, 9) + 0.5 * nz(16, 26) + 0.35 * nz(50, 70)
    a = np.stack([np.clip(0.5 + 0.17 * q, 0, 1) for q in (wood, weave, brush)], -1); Image.fromarray((a * 255).astype("uint8")).save(OUT + "/grain.png")
if __name__ == "__main__": grain()
