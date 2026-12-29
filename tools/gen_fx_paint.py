"""Painted pictures for the effects of the new look (view/fx/fx_fine.gd):  python3 tools/gen_fx_paint.py -> art/fx/paint_*.png
Every picture: R = how hot (the colour ramp of the hero is laid over it), G = when it dissolves (0 first), B = soft glow around the shape.
Everything is drawn with bristles: many thin strokes with dry gaps, so that edges look brushed and not computed."""
import os, math
import numpy as np, cv2, cairocffi as cairo
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "../art/fx"); os.makedirs(OUT, exist_ok=True)
S = 512
rng = np.random.default_rng(5)

def noise(n, f, seed):
    r = np.random.default_rng(seed); g = r.random((f + 3, f + 3)).astype(np.float32)
    return cv2.resize(g, (int(n * (f + 3) / f),) * 2, interpolation=cv2.INTER_CUBIC)[:n, :n]
def fbm(n, seed, f=6): return np.clip(noise(n, f, seed) * .5 + noise(n, f * 2, seed + 1) * .3 + noise(n, f * 5, seed + 2) * .2, 0, 1)
def n1(t, f, seed):
    r = np.random.default_rng(seed); g = r.random(int(f) + 4); x = np.clip(t, 0, 1) * f; i = x.astype(int); u = x - i; u = u * u * (3 - 2 * u)
    return g[i] * (1 - u) + g[i + 1] * u

class Canvas:
    def __init__(self, w=S, h=S):
        self.w, self.h = w, h; self.su = cairo.ImageSurface(cairo.FORMAT_A8, w, h); self.c = cairo.Context(self.su)
        self.c.translate(w / 2, h / 2); self.c.scale(w / 2, h / 2); self.c.set_line_cap(cairo.LINE_CAP_BUTT); self.c.set_line_join(cairo.LINE_JOIN_ROUND)
    def get(self):
        self.su.flush(); st = self.su.get_stride(); return np.frombuffer(bytes(self.su.get_data()), np.uint8).reshape(self.h, st)[:, :self.w].astype(np.float32) / 255
    def brush(self, pos, width, bristles=40, dry=0.35, seed=1, alpha=0.85, seg=90):
        """pos(t) -> x, y; width(t) -> half width; the bristles run along the path"""
        t = np.linspace(0, 1, seg); x, y = pos(t); dx, dy = np.gradient(x), np.gradient(y); l = np.hypot(dx, dy) + 1e-9; nx, ny = -dy / l, dx / l
        r = np.random.default_rng(seed)
        for j in range(bristles):
            v = -1 + 2 * (j + r.random()) / bristles; w = width(t); load = r.random() * 0.5 + 0.5
            g = n1(t, 9 + r.random() * 8, int(r.integers(1e9))); edge = abs(v) ** 2.5
            th = dry * (0.35 + edge) + 0.35 * dry * t
            on = g > th; a = alpha * load * (1 - 0.35 * edge); lw = max(0.004, w.max() * 2.6 / bristles)
            px, py = x + nx * w * v, y + ny * w * v
            for i in range(seg - 1):
                if on[i] and w[i] > 0.002:
                    self.c.set_source_rgba(1, 1, 1, a * min(1, 0.35 + 1.6 * (g[i] - th[i])))
                    self.c.set_line_width(lw * min(1, 0.25 + w[i] / max(w.max(), 1e-6))); self.c.move_to(px[i], py[i]); self.c.line_to(px[i + 1], py[i + 1]); self.c.stroke()
        return self

def save(name, heat, order=None, glow=None, blur=14):
    heat = np.clip(heat, 0, 1); h, w = heat.shape
    order = fbm(max(w, h), 40 + len(name))[:h, :w] if order is None else order
    if glow is None: glow = np.clip(cv2.GaussianBlur(heat, (0, 0), blur) * 1.25, 0, 1)
    yy, xx = np.mgrid[0:h, 0:w]; e = np.minimum(np.minimum(xx, w - 1 - xx) / (w * .04), np.minimum(yy, h - 1 - yy) / (h * .04)); e = np.clip(e, 0, 1)
    im = np.stack([glow * e, np.clip(order, 0, 1), heat * e], -1)
    cv2.imwrite(f"{OUT}/paint_{name}.png", (im * 255 + .5).astype(np.uint8)); return im

yy, xx = np.mgrid[0:S, 0:S]; X = (xx - S / 2 + .5) / (S / 2); Y = (yy - S / 2 + .5) / (S / 2); RR = np.hypot(X, Y); AA = np.arctan2(Y, X)
def sm(a, b, x): t = np.clip((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)
arc = lambda r, a0, a1, cx=0, cy=0: (lambda t: (cx + r * np.cos(a0 + (a1 - a0) * t), cy + r * np.sin(a0 + (a1 - a0) * t)))
line = lambda x0, y0, x1, y1: (lambda t: (x0 + (x1 - x0) * t, y0 + (y1 - y0) * t))
spindle = lambda w, p=.35: (lambda t: w * np.minimum(sm(0, p, t), 1 - sm(1 - p * 1.2, 1, t)))
taper = lambda w: (lambda t: w * sm(0, .10, t) * (1 - t) ** .75)

def main():
    global c, g
    # 1 the cut of a blade: u along the arc, v from the hand to the tip. Lies along the width, the sharp side is at the top
    w, h = 1024, 256; c = Canvas(w, h)
    c.brush(line(-.98, -.10, .98, -.10), lambda t: .80 * np.sin(np.pi * np.clip(t, 0, 1)) ** .7, 70, .50, 3, .75, 160)
    c.brush(line(-.96, -.62, .97, -.62), lambda t: .30 * np.sin(np.pi * t) ** .6, 36, .15, 8, .95, 160)
    g = c.get(); v = np.linspace(0, 1, h)[:, None]; u = np.linspace(0, 1, w)[None]
    edge = np.exp(-((v - (.10 + .16 * (1 - np.sin(np.pi * u) ** .7))) / .035) ** 2) * np.sin(np.pi * u) ** .5
    heat = np.clip(g * (1.05 - .95 * v) + edge, 0, 1); ord_ = np.clip(.15 + .55 * (1 - v) + .5 * (fbm(1024, 9, 9)[:h, :w] - .4), 0, 1)
    save("cut", heat, ord_, blur=10)

    # 2 a straight stroke, thick in front, torn behind
    c = Canvas(1024, 192); c.brush(line(-.97, 0, .97, 0), lambda t: .72 * sm(0, .55, t) * (1 - sm(.90, 1, t)) ** .5 + .02, 60, .55, 12, .85, 170); g = c.get(); h, w = g.shape; u = np.linspace(0, 1, w)[None]; v = np.linspace(-1, 1, h)[:, None]
    save("stroke", np.clip(g * (.55 + .55 * u) + np.exp(-(v / .10) ** 2) * sm(.05, .6, u) * (1 - sm(.96, 1, u)), 0, 1), np.clip(.1 + .7 * u + .4 * (fbm(1024, 19, 9)[:h, :w] - .5), 0, 1), blur=10)

    # 3 a blow on the ground: thick rays of different length round a hot middle
    c = Canvas()
    n = 22
    for i in range(n):
        a = 2 * math.pi * (i + rng.random() * .55) / n; L = .60 + .38 * rng.random() if i % 2 == 0 else .42 + .25 * rng.random()
        c.brush(line(.13 * math.cos(a), .13 * math.sin(a), L * math.cos(a), L * math.sin(a)), taper(.050 + .040 * rng.random()), 14, .30, 100 + i, .9, 40)
    g = c.get(); save("blow", np.clip(g * (1.15 - .75 * RR) + sm(.34, .10, RR + .10 * (fbm(S, 3) - .5)), 0, 1), np.clip(1 - RR * .8 + .4 * (fbm(S, 6) - .5), 0, 1))

    # 4 a wave running out: a torn ring, thick outside, dragged inwards
    c = Canvas()
    for i in range(7):
        a = 2 * math.pi * i / 7 + rng.random() * .5; c.brush(arc(.84 + .02 * rng.random(), a, a + 1.25 + .5 * rng.random()), spindle(.085 + .03 * rng.random()), 20, .30, 200 + i, .9, 70)
    for i in range(46):
        a = 2 * math.pi * rng.random(); L = .12 + .22 * rng.random(); c.brush(line(.84 * math.cos(a), .84 * math.sin(a), (.84 - L) * math.cos(a), (.84 - L) * math.sin(a)), taper(.018 + .014 * rng.random()), 6, .25, 300 + i, .7, 24)
    g = c.get(); save("wave", np.clip(g + np.exp(-((RR - .895) / .016) ** 2) * .9, 0, 1), np.clip(.15 + .75 * sm(.5, .95, RR) + .5 * (fbm(S, 26) - .5), 0, 1))

    # 5 the sun of 圣光: a bold disc with brushed rays, long and short
    c = Canvas()
    for i in range(16):
        a = 2 * math.pi * i / 16; L = .95 if i % 2 == 0 else .74; c.brush(line(.47 * math.cos(a), .47 * math.sin(a), L * math.cos(a), L * math.sin(a)), (lambda q: (lambda t: q * (1 - t) ** .9 + .001))(.105 if i % 2 == 0 else .065), 20, .16, 400 + i, .95, 50)
    c.brush(arc(.385, 0, 2 * math.pi), lambda t: .038 + 0 * t, 12, .10, 430, .95, 160)
    for i in range(8):
        a = 2 * math.pi * (i + .5) / 8; c.brush(arc(.20, a - .30, a + .30), spindle(.045, .4), 10, .1, 440 + i, .9, 30)
    g = c.get(); save("sun", np.clip(g + .55 * sm(.36, .30, RR) * (.5 + .5 * RR / .36) + sm(.13, .10, RR), 0, 1), np.clip(1 - RR * .85 + .35 * (fbm(S, 46) - .5), 0, 1))

    # 6 the red moon of 绯刃: two big crescents chasing each other
    c = Canvas()
    for k in (0, math.pi):
        c.brush(arc(.80, k, k + 2.75), lambda t: .150 * np.sin(np.pi * t ** .8) ** .9 + .001, 46, .34, 500 + int(k), .9, 120)
        c.brush(arc(.52, k + .9, k + 3.1), lambda t: .075 * np.sin(np.pi * t ** .8) ** .9 + .001, 24, .40, 510 + int(k), .75, 100)
        c.brush(arc(.93, k + .3, k + 2.4), lambda t: .018 * np.sin(np.pi * t) + .001, 6, .15, 520 + int(k), .9, 100)
    g = c.get(); save("moon", g, np.clip((AA / (2 * math.pi) * 2) % 1 * .7 + .4 * fbm(S, 56), 0, 1))

    # 7 the crest of 铁壁: a shield with a four-pointed star
    def shield(c, k):
        c.move_to(0, -.86 * k); c.curve_to(.30 * k, -.74 * k, .52 * k, -.72 * k, .66 * k, -.74 * k); c.curve_to(.72 * k, -.10 * k, .56 * k, .46 * k, 0, .90 * k); c.curve_to(-.56 * k, .46 * k, -.72 * k, -.10 * k, -.66 * k, -.74 * k); c.curve_to(-.52 * k, -.72 * k, -.30 * k, -.74 * k, 0, -.86 * k); c.close_path()
    c = Canvas(); c.c.set_source_rgba(1, 1, 1, 1); shield(c.c, 1.0); shield(c.c, .82); c.c.set_fill_rule(cairo.FILL_RULE_EVEN_ODD); c.c.fill(); rimg = c.get()
    c = Canvas(); c.c.set_source_rgba(1, 1, 1, 1); shield(c.c, .76); c.c.fill(); body = c.get()
    c = Canvas(); c.c.set_source_rgba(1, 1, 1, 1)
    for i in range(8):
        r = .46 if i % 2 == 0 else .12; a = math.pi * i / 4 - math.pi / 2; (c.c.move_to if i == 0 else c.c.line_to)(r * math.cos(a), r * math.sin(a) - .06)
    c.c.close_path(); c.c.fill(); star = c.get()
    save("crest", np.clip(rimg * (.80 + .2 * fbm(S, 61, 14)) + body * (.26 + .16 * (1 - (Y + 1) / 2)) + star, 0, 1), np.clip(.2 + .6 * (1 - RR) + .4 * (fbm(S, 66) - .3), 0, 1))

    # 8 wings of light: feathers fanned out, drawn once and mirrored
    c = Canvas()
    for row, (nn, L0, L1, w0) in enumerate([(9, .50, .92, .070), (7, .34, .58, .060), (5, .20, .34, .050)]):
        for i in range(nn):
            k = i / (nn - 1); a = -math.pi * (.40 - .62 * k) ; L = L0 + (L1 - L0) * math.sin(math.pi * (.15 + .60 * (1 - k))) ; x0, y0 = .07 + .10 * (1 - k), .10 - .20 * (1 - k) + .16 * k
            ex, ey = x0 + L * math.cos(a), y0 + L * math.sin(a)
            c.brush((lambda x0, y0, ex, ey: (lambda t: (x0 + (ex - x0) * t, y0 + (ey - y0) * t - .10 * np.sin(np.pi * t))))(x0, y0, ex, ey), (lambda q: (lambda t: q * np.sin(np.pi * np.clip(t * .92 + .08, 0, 1)) ** .6))(w0), 18, .10, 600 + row * 20 + i, .62, 60)
    g = c.get(); g = np.maximum(g, g[:, ::-1]); save("wings", g * (1.1 - .35 * RR), np.clip(1 - np.abs(X) + .3 * (fbm(S, 68) - .5), 0, 1))

    # 9 the flash of a hit: four long points, four short ones
    d = np.zeros((S, S), np.float32)
    for i in range(8):
        a = i * math.pi / 4; L = .97 if i % 4 == 0 else (.80 if i % 2 == 0 else .42); q = X * math.cos(a) + Y * math.sin(a); p = -X * math.sin(a) + Y * math.cos(a)
        wd = (.055 if i % 2 == 0 else .040) * np.clip(1 - q / L, 0, 1) ** 1.5; d = np.maximum(d, np.where((q > 0) & (q < L), sm(1.0, .45, np.abs(p) / np.maximum(wd, 1e-5)), 0))
    save("hit", np.clip(d + sm(.17, .08, RR), 0, 1), np.clip(1 - RR, 0, 1), np.clip(sm(.75, 0, RR) ** 2 * .9 + cv2.GaussianBlur(d, (0, 0), 9) * .6, 0, 1))

    # 11 the ice of 霜铠: a snow crystal, six arms with branches, frost between them
    c = Canvas()
    for i in range(6):
        a = i * math.pi / 3 + math.pi / 6; ca, sa = math.cos(a), math.sin(a)
        c.brush(line(.06 * ca, .06 * sa, .96 * ca, .96 * sa), taper(.062), 16, .12, 700 + i, .95, 60)
        for j, (r0, L) in enumerate(((.30, .24), (.50, .30), (.70, .18))):
            for s in (-1, 1): b_ = a + s * math.pi / 3.2; c.brush(line(r0 * ca, r0 * sa, r0 * ca + L * math.cos(b_), r0 * sa + L * math.sin(b_)), taper(.042), 10, .16, 720 + i * 9 + j * 2 + s, .9, 30)
        c.brush(arc(.955, a - .40, a + .40), spindle(.030, .4), 9, .30, 790 + i, .85, 40)
    g = c.get(); ice = np.abs(np.sin(AA * 9 + 3 * fbm(S, 71, 5))) ** 8 * sm(.15, .5, RR) * (1 - sm(.80, .95, RR)); save("flake", np.clip(g * (1.15 - .30 * RR) + .26 * (1 - sm(.55, .96, RR)) * fbm(S, 72, 12) + .30 * ice + sm(.12, .05, RR), 0, 1), np.clip(1 - RR * .8 + .5 * (fbm(S, 76) - .5), 0, 1))

    # 12 the fire of 烬星 on the ground: tongues that whirl outwards from a white heart
    c = Canvas()
    for ring, (n, r0, r1, w0) in enumerate(((13, .22, .97, .115), (11, .12, .66, .100), (8, .04, .40, .080))):
        for i in range(n):
            a = 2 * math.pi * (i + rng.random() * .5) / n; L = r1 * (.82 + .18 * rng.random()); tw = .75 + .35 * rng.random()
            c.brush((lambda a, L, tw, r0: (lambda t: ((r0 + (L - r0) * t) * np.cos(a + tw * t ** 1.4), (r0 + (L - r0) * t) * np.sin(a + tw * t ** 1.4))))(a, L, tw, r0), (lambda q: (lambda t: q * np.sin(np.pi * np.clip(t * .90 + .10, 0, 1)) ** .8 * (1 - .4 * t)))(w0), 20, .20, 800 + ring * 40 + i, .72, 60)
    g = c.get(); save("fire", np.clip(g * (1.25 - .75 * RR) + .75 * sm(.42, .06, RR + .16 * (fbm(S, 81) - .5)), 0, 1), np.clip(1 - RR * .75 + .6 * (fbm(S, 86) - .5), 0, 1))

    # 13 a standing flame: tongues from one root
    c = Canvas()
    for i, (x0, h, w0, lean) in enumerate(((-.34, 1.05, .13, -.20), (.34, 1.10, .13, .22), (-.17, 1.50, .16, .10), (.20, 1.42, .16, -.12), (.0, 1.86, .20, .05), (-.48, .70, .09, -.16), (.50, .66, .09, .16))):
        c.brush((lambda x0, h, lean: (lambda t: (x0 * (.30 + .95 * np.sin(np.pi * np.clip(t * .85, 0, 1))) + lean * np.sin(t * 5.0) * .7, .92 - h * t)))(x0, h, lean), (lambda q: (lambda t: q * np.sin(np.pi * np.clip(t * .80 + .20, 0, 1)) ** .9))(w0), 30, .12, 900 + i, .80, 70)
    g = c.get(); save("flame", np.clip(g * (.62 + .50 * sm(-.7, .9, Y)) + .35 * sm(.5, 0, np.hypot(X * 1.5, (Y - .45))), 0, 1), np.clip(.1 + .8 * (1 - (Y + 1) / 2) * -1 + .8 + .4 * (fbm(S, 96) - .5), 0, 1))

    # 14 the whirlpool of 潮歌: four arms that run in, foam on their backs
    c = Canvas()
    for i in range(5):
        a = 2 * math.pi * i / 5
        sp = lambda a, r1, tw: (lambda t: ((r1 * (1 - t) ** .85 + .05) * np.cos(a + tw * t), (r1 * (1 - t) ** .85 + .05) * np.sin(a + tw * t)))
        c.brush(sp(a, .90, 3.3), lambda t: .120 * np.sin(np.pi * np.clip(t * .92 + .08, 0, 1)) ** .7 * (1 - .55 * t), 26, .28, 1000 + i, .62, 120)
        c.brush(sp(a + .20, .93, 3.2), lambda t: .026 * np.sin(np.pi * np.clip(t + .02, 0, 1)) ** .5, 7, .20, 1020 + i, 1.0, 120)
    g = c.get(); save("swirl", np.clip(g * (1.0 - .25 * RR) + np.exp(-((RR - .93) / .018) ** 2) * .55 * fbm(S, 101, 20) * 1.6, 0, 1), np.clip(.2 + .6 * RR + .5 * (fbm(S, 106) - .5), 0, 1))

    # 15 water thrown up: a crown of splashes
    c = Canvas()
    for i in range(13):
        x0 = -.62 + 1.24 * i / 12; h = (1.55 - 1.05 * abs(x0) * 1.2) * (1.0 if i % 2 == 0 else .72); out = x0 * .62
        c.brush((lambda x0, h, out: (lambda t: (x0 * .72 + out * t ** 1.3, .80 - h * (1.9 * t - .9 * t * t) / 1.0)))(x0, h, out), (lambda q: (lambda t: q * (1 - t) ** .55 * (1 - .25 * np.sin(t * 9)) + .004))(.085), 14, .20, 1100 + i, .85, 50)
        ex, ey = x0 * .72 + out, .80 - h; c.c.set_source_rgba(1, 1, 1, 1); c.c.arc(ex * 1.03, ey - .05, .028 + .014 * (i % 3), 0, 7); c.c.fill()
    c.brush(arc(.60, math.pi, 0, 0, .80), lambda t: .0 * t + .001, 2, .9, 1130, .1, 10)
    g = c.get(); save("splash", np.clip(g * (.75 + .35 * sm(.8, -.6, Y)), 0, 1), np.clip(.9 - .7 * (1 - (Y + 1) / 2) + .4 * (fbm(S, 116) - .5), 0, 1))

    # 16 the sound of 回响 on the ground: rings of brush, and bars of different length standing on them like a spectrum
    c = Canvas()
    for k, r0 in enumerate((.30, .58, .90)):
        for j in range(3): a0 = 2 * math.pi * j / 3 + k * .7; c.brush(arc(r0, a0, a0 + 1.86), spindle(.030 + .006 * k, .3), 9, .25, 1200 + k * 5 + j, .95, 80)
        n = (14, 26, 40)[k]
        for i in range(n):
            a = 2 * math.pi * i / n; L = (.05 + .13 * abs(math.sin(i * 1.7 + k)) * (.6 + .4 * rng.random())) * (1 if k < 2 else .85); c.brush(line((r0 - .035) * math.cos(a), (r0 - .035) * math.sin(a), (r0 - .035 - L) * math.cos(a), (r0 - .035 - L) * math.sin(a)), (lambda q: (lambda t: q * (1 - .3 * t)))(.016 + .003 * k), 5, .10, 1230 + k * 50 + i, .85, 14)
    g = c.get(); save("sound", np.clip(g * (1.05 - .15 * RR) + .30 * sm(.30, .0, RR), 0, 1), np.clip(RR * .8 + .4 * (fbm(S, 121) - .5) + .1, 0, 1))

    # 17 one shout, seen from above, running to the right: three bows
    c = Canvas()
    for k, (r0, cx, w0, sp_) in enumerate(((1.10, -.22, .095, .74), (.92, -.40, .062, .66), (.74, -.58, .042, .58))):
        c.brush(arc(r0, -sp_, sp_, cx, 0), (lambda q: (lambda t: q * np.sin(np.pi * np.clip(t, 0, 1)) ** .7 + .002))(w0), 26 - 6 * k, .22, 1400 + k, .95, 90)
    g = c.get(); save("chord", np.clip(g * (.75 + .35 * (X + 1) / 2), 0, 1), np.clip(.2 + .6 * (X + 1) / 2 + .4 * (fbm(S, 131) - .5), 0, 1))

    # 18 the bird of 鹰隼 from above, flying to the right: long fingers of feathers, a short tail
    c = Canvas()
    for s in (-1, 1):
        for i in range(11):
            k = i / 10; x0, y0 = .26 - .20 * k * k + .05, s * (.06 + .56 * k); a = math.pi * (1.0 - s * (.08 + .33 * k)) ; L = .40 + .12 * math.sin(k * 3.0) + (.10 if i > 7 else 0)
            c.brush(line(x0, y0, x0 + L * math.cos(a), y0 + L * math.sin(a)), (lambda q: (lambda t: q * np.sin(np.pi * np.clip(t * .86 + .14, 0, 1)) ** .6))(.052), 13, .10, 1500 + i + 20 * (s + 1), .80, 40)
        c.brush((lambda s: (lambda t: (.40 - .30 * t ** 2.2 - .02, s * (.03 + .66 * t))))(s), lambda t: .062 * (1 - .55 * t), 20, .06, 1560 + s, 1.0, 60)
    for i in range(5): a = math.pi + (i - 2) * .17; c.brush(line(-.12, 0, -.12 + .56 * math.cos(a), .56 * math.sin(a)), (lambda t: .046 * np.sin(np.pi * np.clip(t * .7 + .30, 0, 1)) ** .7), 11, .12, 1580 + i, .8, 36)
    c.brush(line(-.30, 0, .74, 0), lambda t: .105 * np.sin(np.pi * np.clip(t, 0, 1)) ** .65, 24, .04, 1590, 1.0, 60)
    g = c.get(); g = cv2.warpAffine(g, np.float32([[.86, 0, S * .07], [0, .86, S * .07]]), (S, S), flags=cv2.INTER_AREA); save("hawk", np.clip(g * (.70 + .40 * (X + 1) / 2), 0, 1), np.clip(.15 + .7 * (X + 1) / 2 + .3 * (fbm(S, 141) - .5), 0, 1))

    # 19 iron filings over a magnet: every stroke lies along the field between two poles
    c = Canvas(); r_ = np.random.default_rng(19); P_ = ((-.36, 0, 1), (.36, 0, -1))
    def B(x, y): 
        bx = by = 0.0
        for px, py, s in P_: d3 = max(1e-3, ((x - px) ** 2 + (y - py) ** 2)); bx += s * (x - px) / d3; by += s * (y - py) / d3
        l = math.hypot(bx, by) + 1e-9; return bx / l, by / l
    for i in range(330):
        a, q = r_.random() * 6.283, math.sqrt(r_.random()) * .88; x, y = q * math.cos(a), q * math.sin(a); L = r_.uniform(.09, .20); xs, ys = [x], [y]
        for k in range(10): bx, by = B(x, y); x += bx * L / 10; y += by * L / 10; xs.append(x); ys.append(y)
        T = np.linspace(0, 1, 11); near = min(math.hypot(xs[5] - .36, ys[5]), math.hypot(xs[5] + .36, ys[5]))
        c.brush((lambda xs, ys, T: (lambda t: (np.interp(t, T, xs), np.interp(t, T, ys))))(xs, ys, T), spindle(.013 + .013 * math.exp(-near * 3), .4), 5, .10, 1600 + i, .95, 16)
    for i in range(14): a = 2 * math.pi * i / 14; c.brush(arc(.955, a, a + .36), spindle(.024, .4), 8, .2, 1990 + i, .9, 24)
    g = c.get(); pole = sm(.13, .05, np.minimum(np.hypot(X - .36, Y), np.hypot(X + .36, Y))); save("field", np.clip(g * 1.1 + pole, 0, 1), np.clip(1 - RR * .8 + .5 * (fbm(S, 151) - .5), 0, 1))

    # 20 lightning over the ground: jagged arms that fork, thick at the root
    c = Canvas(); r_ = np.random.default_rng(77)
    def fork(x, y, a, L, w, d):
        n = 5 if d == 0 else 3; px, py = [x], [y]
        for i in range(n): a2 = a + r_.uniform(-.62, .62); x += L / n * math.cos(a2); y += L / n * math.sin(a2); px.append(x); py.append(y)
        T = np.linspace(0, 1, n + 1); c.brush((lambda px, py, T: (lambda t: (np.interp(t, T, px), np.interp(t, T, py))))(px, py, T), (lambda w: (lambda t: w * (1 - .82 * t)))(w), 8, .06, int(r_.integers(1e6)), .95, 46)
        if d < 2:
            for i in range(1, n): 
                if r_.random() < (.75 if d == 0 else .5): fork(px[i], py[i], a + r_.choice((-1, 1)) * r_.uniform(.5, 1.0), L * .42, w * .55 * (1 - i / n * .5), d + 1)
    for i in range(9): fork(.05 * math.cos(i * .698), .05 * math.sin(i * .698), 2 * math.pi * i / 9 + r_.uniform(-.15, .15), .82, .036, 0)
    g = c.get(); save("zap", np.clip(g * 1.1 + sm(.16, .03, RR), 0, 1), np.clip(1 - RR + .3 * (fbm(S, 161) - .5), 0, 1), np.clip(cv2.GaussianBlur(g, (0, 0), 9) * 1.5, 0, 1))

    # 21 the star chart of 星语: rings of an astrolabe, a constellation across them, one big star in the middle
    c = Canvas()
    for r0, w0, n in ((.94, .024, 3), (.80, .010, 2), (.52, .014, 2)):
        for j in range(n): a0 = 2 * math.pi * j / n + r0 * 5; c.brush(arc(r0, a0, a0 + 2 * math.pi / n * .93), spindle(w0, .2), 8, .16, 1700 + int(r0 * 100) + j, .95, 110)
    for i in range(36): a = 2 * math.pi * i / 36; L = .085 if i % 3 == 0 else .045; c.brush(line(.90 * math.cos(a), .90 * math.sin(a), (.90 - L) * math.cos(a), (.90 - L) * math.sin(a)), lambda t: .008 + 0 * t, 3, .05, 1740 + i, .9, 10)
    pts = [(-.62, -.22), (-.38, -.50), (-.05, -.62), (.30, -.44), (.62, -.30), (.52, .12), (.66, .38), (.20, .58), (-.22, .50), (-.50, .36), (-.62, -.22)]
    for i in range(len(pts) - 1): c.brush(line(*pts[i], *pts[i + 1]), lambda t: .006 + 0 * t, 3, .12, 1780 + i, .75, 30)
    g = c.get(); st_ = np.zeros((S, S), np.float32)
    for (x0, y0), q in list(zip(pts[:-1], (.10, .07, .12, .07, .10, .06, .09, .12, .07, .08))) + [((0, 0), .34)]:
        dx, dy = np.abs(X - x0), np.abs(Y - y0); st_ = np.maximum(st_, sm(1.0, .55, (dx ** .55 + dy ** .55) / q ** .55))
    save("astral", np.clip(g + st_ + .10 * sm(.95, .3, RR) * fbm(S, 171, 9), 0, 1), np.clip(.15 + .7 * RR + .3 * (fbm(S, 176) - .5), 0, 1))

    # 22 what turns round a black hole: thin arcs, brighter the nearer, and nothing at all in the middle
    c = Canvas(); r_ = np.random.default_rng(31)
    for i in range(62):
        q = r_.random() ** .8; r0 = .24 + .72 * q; a0 = r_.random() * 6.283; L = r_.uniform(.7, 2.3) * (1.25 - .5 * q)
        c.brush((lambda r0, a0, L: (lambda t: ((r0 - .10 * t) * np.cos(a0 + L * t), (r0 - .10 * t) * np.sin(a0 + L * t))))(r0, a0, L), taper(.022 + .030 * (1 - q)), 9, .22, 1800 + i, .75, 60)
    g = c.get(); save("hole", np.clip((g * (1.25 - .55 * RR) + .9 * np.exp(-((RR - .225) / .020) ** 2)) * sm(.17, .215, RR), 0, 1), np.clip(1 - RR + .4 * (fbm(S, 181) - .5), 0, 1))

    # 23 surf seen from above: crests that roll outward and curl over, foam in between
    c = Canvas(); r_ = np.random.default_rng(41); n = 13
    for i in range(n):
        a0 = 2 * math.pi * (i + .25 * r_.random()) / n; r1 = r_.uniform(.84, .95); w_ = r_.uniform(.62, .86)
        def crest(t, a0=a0, r1=r1, w_=w_): r = .34 + (r1 - .34) * np.sin(np.clip(t * 1.45, 0, 1.72) * np.pi / 2) ** .9 - .10 * sm(.74, 1, t); a = a0 + w_ * t ** 1.5; return r * np.cos(a), r * np.sin(a)
        c.brush(crest, lambda t: .115 * sm(0, .45, t) * (1 - t ** 3) ** .7 + .004, 26, .20, 2000 + i, .95, 60)
    for i in range(70):
        a = r_.random() * 6.283; r0 = r_.uniform(.74, .97); c.c.set_source_rgba(1, 1, 1, r_.uniform(.5, 1)); c.c.arc(r0 * np.cos(a), r0 * np.sin(a), r_.uniform(.006, .022), 0, 6.3); c.c.fill()
    g = c.get(); save("surf", np.clip(g * (.45 + .70 * sm(.45, .9, RR)), 0, 1), np.clip(.1 + .75 * (1 - RR) + .4 * (fbm(S, 191) - .5), 0, 1))

    # 24 a floodgate, shut: two leaves with bars, light in the slit
    c = Canvas()
    for s in (-1, 1):
        for x0, x1, y0, y1, w_ in ((.07, .07, -.86, .80, .035), (.80, .74, -.60, .80, .060), (.05, .80, -.86, -.62, .050), (.05, .76, .78, .78, .055), (.09, .75, -.36, -.28, .040), (.09, .75, .06, .10, .040), (.09, .75, .45, .47, .040)):
            c.brush(line(s * x0, y0, s * x1, y1), (lambda w_: (lambda t: w_ * (.85 + .15 * np.sin(np.pi * t))))(w_), 12, .14, 2100 + int(1000 * abs(x0 + y0 + s)), .95, 40)
        for k in range(9): c.brush(line(s * (.13 + .072 * k), -.72 + .022 * k, s * (.13 + .068 * k), .74), lambda t: .028 + 0 * t, 7, .50, 2200 + k + 20 * (s > 0), .42, 40)
    g = c.get(); slit = np.exp(-(X / .030) ** 2) * sm(-.95, -.75, Y) * (1 - sm(.70, .86, Y)); save("gate", np.clip(g * .92 + slit, 0, 1), np.clip(.15 + .8 * np.abs(X) + .35 * (fbm(S, 201) - .5), 0, 1))

    # 25 a burning rope: three strands laid round each other, tongues of fire on both sides
    def strands(cv, a, b, w_, turns, seed, sg=150):
        (x0, y0), (x1, y1) = a, b; d = np.array([x1 - x0, y1 - y0]); L = np.hypot(*d); d = d / L; m = np.array([-d[1], d[0]])
        for q in range(3):
            ph = q * 2.094
            def pos(t, ph=ph): o = w_ * np.sin(t * turns * 6.283 + ph) * (.55 + .45 * np.minimum(1, np.minimum(t, 1 - t) * 8)); return x0 + d[0] * L * t + m[0] * o, y0 + d[1] * L * t + m[1] * o
            cv.brush(pos, lambda t: w_ * .50 * np.minimum(1, np.minimum(t, 1 - t) * 14 + .1), 10, .12, seed + q, .95, sg)
    c = Canvas(1024, 1024); strands(c, (-.96, 0), (.96, 0), .052, 8, 2300, 300); r_ = np.random.default_rng(43); k_ = 192 / 1024        # drawn on a square, a strip of it is kept
    for i in range(60):
        x0 = r_.uniform(-.86, .90); s = 1 if i % 2 else -1; L = r_.uniform(.30, .60) * k_; bx = r_.uniform(.04, .11)
        c.brush((lambda x0, s, L, bx: (lambda t: (x0 - bx * t ** 1.5, s * (.045 + L * t))))(x0, s, L, bx), taper(.020), 7, .2, 2320 + i, .70, 24)
    g = c.get()[416:608]; h, w = g.shape; u = np.linspace(0, 1, w)[None]; v = np.linspace(-1, 1, h)[:, None]
    save("rope", np.clip(g * (1.1 - .55 * np.abs(v)) + .35 * np.exp(-(v / .34) ** 2) * sm(0, .1, u) * (1 - sm(.92, 1, u)), 0, 1), np.clip(.1 + .6 * u + .4 * (fbm(1024, 211, 9)[:h, :w] - .5), 0, 1), blur=10)

    # 26 the alley is shut: two such ropes crossed
    c = Canvas(); q_ = .675
    for k, (a, b) in enumerate((((-q_, -q_), (q_, q_)), ((-q_, q_), (q_, -q_)))): strands(c, a, b, .085, 3.5, 2400 + 10 * k); c.brush(line(*a, *b), lambda t: .052 * np.minimum(1, np.minimum(t, 1 - t) * 12 + .1), 16, .10, 2408 + 10 * k, .9, 90)
    for i in range(64):
        k = i % 4; a = math.pi / 4 + k * math.pi / 2; r0 = r_.uniform(.12, .86); s = 1 if (i // 4) % 2 else -1; L = r_.uniform(.10, .26); ux, uy = math.cos(a), math.sin(a)
        c.brush((lambda r0, s, L, ux, uy: (lambda t: (ux * (r0 + .10 * t) - uy * s * (.07 + L * t), uy * (r0 + .10 * t) + ux * s * (.07 + L * t))))(r0, s, L, ux, uy), taper(.030), 7, .2, 2430 + i, .75, 24)
    for k in range(4): c.brush(arc(.93, k * math.pi / 2 + math.pi / 4 + .16, (k + 1) * math.pi / 2 + math.pi / 4 - .16), spindle(.030), 10, .28, 2500 + k, .85, 60)
    g = c.get(); save("cross", np.clip(g * (1.15 - .30 * RR) + sm(.22, .05, RR), 0, 1), np.clip(.95 - .75 * RR + .4 * (fbm(S, 221) - .5), 0, 1))

    # 27 the light of a lighthouse seen from above: two beams, and the ring they sweep over
    c = Canvas()
    for s in (0, math.pi):
        for i in range(9):
            a = s + (i - 4) * .052; L = .97 - .012 * abs(i - 4) ** 2; c.brush(line(.13 * math.cos(a), .13 * math.sin(a), L * math.cos(a), L * math.sin(a)), lambda t: .010 + .036 * t, 9, .26, 2600 + i + int(20 * s), .85, 60)
    for i in range(24): a = math.pi * i / 12; L = .055 if i % 6 else .10; c.brush(line(.93 * math.cos(a), .93 * math.sin(a), (.93 - L) * math.cos(a), (.93 - L) * math.sin(a)), lambda t: .010 + 0 * t, 4, .05, 2700 + i, .75, 8)
    g = c.get(); g = np.clip(.40 * g + .75 * cv2.GaussianBlur(g, (0, 0), 7), 0, 1); save("beacon", np.clip(g * (1.05 - .45 * RR) + sm(.17, .10, RR) + .55 * np.exp(-((RR - .945) / .013) ** 2) * (.5 + fbm(S, 231, 20)) + .35 * np.exp(-((RR - .20) / .016) ** 2), 0, 1), np.clip(.15 + .7 * RR + .3 * (fbm(S, 236) - .5), 0, 1))

    # 28 a star that has struck: five long points, the gaps full of torn fire
    c = Canvas()
    for i in range(5):
        a = -math.pi / 2 + i * 2 * math.pi / 5; c.brush(line(0, 0, .97 * math.cos(a), .97 * math.sin(a)), lambda t: .150 * (1 - t) ** 1.15 + .003, 30, .16, 2800 + i, .95, 60)
        for j in range(4):
            b = a + (j + 1) * 2 * math.pi / 25; L = .52 + .13 * ((j * 7 + i * 3) % 4) / 3; c.brush((lambda b, L: (lambda t: ((.16 + (L - .16) * t) * np.cos(b + .22 * t), (.16 + (L - .16) * t) * np.sin(b + .22 * t))))(b, L), taper(.060), 12, .30, 2850 + i * 5 + j, .70, 40)
    g = c.get(); save("nova", np.clip(g * (1.2 - .5 * RR) + sm(.24, .08, RR), 0, 1), np.clip(1 - RR * .85 + .4 * (fbm(S, 241) - .5), 0, 1))

    # 29 the ground splits: a jagged rift that runs forward, broken plates on both sides
    def zig(n, amp, seed, y0=0.0): r = np.random.default_rng(seed); xs = np.linspace(-.97, .97, n); ys = y0 + r.uniform(-amp, amp, n); ys[0] = ys[-1] = y0; return lambda t: (np.interp(t * (n - 1), np.arange(n), xs), np.interp(t * (n - 1), np.arange(n), ys))
    c = Canvas(1024, 1024); r_ = np.random.default_rng(51); k_ = 192 / 1024
    c.brush(zig(16, .035, 1), lambda t: .046 * (.35 + .65 * t) * (1 - sm(.93, 1, t)) + .004, 22, .08, 3000, 1.0, 260)
    for i in range(46):
        x0 = r_.uniform(-.90, .90); s = 1 if i % 2 else -1; L = r_.uniform(.45, .98) * k_ * (.55 + .45 * (x0 + 1) / 2); bx = r_.uniform(.01, .09); m1 = r_.uniform(-.02, .02)
        c.brush((lambda x0, s, L, bx, m1: (lambda t: (x0 + bx * t + m1 * (np.abs((t * 1.5) % 1 - .5) - .5), s * (.015 + L * t))))(x0, s, L, bx, m1), taper(.017), 6, .10, 3010 + i, .95, 20)
    g = c.get()[416:608]; h, w = g.shape; u = np.linspace(0, 1, w)[None]; v = np.linspace(-1, 1, h)[:, None]
    save("rift", np.clip(g * (1.0 - .35 * np.abs(v)) + .16 * sm(.95, .2, np.abs(v)) * sm(0, .1, u) * (1 - sm(.9, 1, u)) * fbm(1024, 251, 14)[:h, :w], 0, 1), np.clip(.1 + .7 * u + .35 * (fbm(1024, 252, 9)[:h, :w] - .5), 0, 1), blur=9)

    # 30 the place that gives way: slabs of ground seen from above, light in the gaps, broken edge
    c = Canvas(); r_ = np.random.default_rng(53); pts = [(0., 0.)] + [(q * math.cos(a), q * math.sin(a)) for q, n in ((.30, 6), (.60, 11), (.88, 17)) for a in [2 * math.pi * (i + r_.uniform(-.28, .28)) / n + q for i in range(n)]]
    D = np.stack([np.hypot(X + .035 * (fbm(S, 260) - .5) - px, Y + .035 * (fbm(S, 261) - .5) - py) for px, py in pts]); so = np.sort(D, 0); gap = so[1] - so[0]; who = D.argmin(0); lum = np.random.default_rng(3).uniform(.10, .34, len(pts))[who]
    R1 = .955 + .05 * (np.random.default_rng(4).random(len(pts))[who] - .5); crack = (1 - sm(.012, .052 - .018 * RR, gap)); inside = 1 - sm(R1 - .015, R1, RR); tilt = np.clip(.5 + 2.2 * (gap - .10), 0, 1)
    save("quake", np.clip((crack * (1.15 - .45 * RR) + (1 - crack) * lum * (.55 + .6 * tilt)) * inside + .7 * np.exp(-((RR - .945) / .016) ** 2) * (fbm(S, 262, 24) > .42), 0, 1), np.clip(1 - RR * .8 + .3 * (np.random.default_rng(5).random(len(pts))[who] - .5), 0, 1), np.clip(cv2.GaussianBlur((crack * inside).astype(np.float32), (0, 0), 10) * 1.1, 0, 1))

    # 31 a volley: a sheaf of short bright tracers, all the same way
    c = Canvas(1024, 192); r_ = np.random.default_rng(55)
    for i in range(34):
        y0 = -.82 + 1.64 * ((i * 7) % 34) / 33; x0 = r_.uniform(-.95, .45); L = r_.uniform(.28, .62); c.brush(line(x0, y0, min(.97, x0 + L), y0), lambda t: .040 * sm(0, .75, t) * (1 - sm(.95, 1, t)) + .003, 5, .06, 3100 + i, 1.0, 40)
    g = c.get(); h, w = g.shape; u = np.linspace(0, 1, w)[None]; v = np.linspace(-1, 1, h)[:, None]; save("volley", np.clip(g, 0, 1), np.clip(.1 + .75 * u + .3 * (fbm(1024, 271, 9)[:h, :w] - .5), 0, 1), blur=7)

    # 32 rain on water: rings of many sizes, crowns where a drop has just struck
    c = Canvas(); r_ = np.random.default_rng(57); P_ = []
    for i in range(400):
        q, a = .90 * math.sqrt(r_.random()), r_.random() * 6.283; r0 = r_.uniform(.045, .150); x0, y0 = q * math.cos(a), q * math.sin(a)
        if q + r0 < .96 and all(math.hypot(x0 - x1, y0 - y1) > (r0 + r1) * .86 for x1, y1, r1 in P_): P_.append((x0, y0, r0))
    for i, (x0, y0, r0) in enumerate(P_):
        for j, (f_, w_) in enumerate(((1, .008), (.66, .007), (.34, .006))): c.brush(arc(r0 * f_, i + j, i + j + 6.4, x0, y0), lambda t: w_ + r0 * .02 + 0 * t, 5, .22, 3200 + 3 * i + j, 1.0 - .22 * j, 44)
        c.c.set_source_rgba(1, 1, 1, 1); c.c.arc(x0, y0, .008 + r0 * .06, 0, 6.3); c.c.fill()
    g = c.get(); save("rain", np.clip(g * 1.05 + .10 * sm(.96, .90, RR) * fbm(S, 281, 9) + .45 * np.exp(-((RR - .945) / .013) ** 2) * (.4 + fbm(S, 282, 20)), 0, 1), np.clip(fbm(S, 283, 7), 0, 1))

    # 33 onward: chevrons that run outward from the middle, a laurel round the rim
    c = Canvas()
    for i in range(12):
        a = 2 * math.pi * i / 12; ca, sa = math.cos(a), math.sin(a)
        for j, (q, w_) in enumerate(((.42, .085), (.60, .105), (.78, .125)) if i % 2 == 0 else ((.51, .080), (.69, .100))):
            for s in (-1, 1): c.brush((lambda q, w_, s, ca, sa: (lambda t: ((q - w_ * .85 * t) * ca - s * w_ * t * sa, (q - w_ * .85 * t) * sa + s * w_ * t * ca)))(q, w_, s, ca, sa), lambda t: .036 * (1 - .60 * t), 12, .14, 3400 + i * 10 + j * 2 + (s > 0), .95, 24)
    for i in range(40): a = 2 * math.pi * i / 40; c.brush((lambda a: (lambda t: ((.90 + .055 * np.sin(np.pi * t)) * np.cos(a + .17 * t), (.90 + .055 * np.sin(np.pi * t)) * np.sin(a + .17 * t))))(a), spindle(.020), 7, .12, 3600 + i, .9, 20)
    pt_ = 1 - sm(.80, 1.05, (np.abs(X) ** .6 + np.abs(Y) ** .6) / .235 ** .6)
    g = c.get(); save("rally", np.clip(g * (1.1 - .25 * RR) + pt_, 0, 1), np.clip(RR * .85 + .3 * (fbm(S, 291) - .5), 0, 1))

    # 10 a puff of smoke, lit from above, four different ones in a 2 x 2 sheet: R soft body, G dissolve, B light
    sheet = np.zeros((S, S, 3), np.float32); q = S // 2
    for i in range(4):
        r = np.random.default_rng(70 + i); y2, x2 = np.mgrid[0:q, 0:q]; x2 = (x2 - q / 2) / (q / 2); y2 = (y2 - q / 2) / (q / 2); hgt = np.zeros((q, q), np.float32)
        for k in range(16):
            a = r.random() * 6.283; rr = .42 * math.sqrt(r.random()); s0 = .20 + .18 * r.random(); hgt = np.maximum(hgt, np.sqrt(np.clip(s0 * s0 - (x2 - rr * math.cos(a)) ** 2 - (y2 - rr * math.sin(a)) ** 2, 0, 1)))
        hs = cv2.GaussianBlur(hgt, (0, 0), 3); gy, gx = np.gradient(hs * q / 2); nz = 1 / np.sqrt(gx ** 2 + gy ** 2 + 1); lit = np.clip((-gy * .75 - gx * .35 + .55) * nz, 0, 1)
        al = cv2.GaussianBlur((hgt > .05).astype(np.float32), (0, 0), 3.0); yy0, xx0 = (i // 2) * q, (i % 2) * q
        sheet[yy0:yy0 + q, xx0:xx0 + q] = np.stack([lit, np.clip(.25 + .75 * hs / hs.max() + .3 * (fbm(q, 80 + i) - .5), 0, 1), al], -1)
    cv2.imwrite(f"{OUT}/paint_smoke.png", (np.clip(sheet, 0, 1) * 255).astype(np.uint8))
    names = ["cut", "stroke", "blow", "wave", "sun", "moon", "crest", "wings", "hit", "smoke", "flake", "fire", "flame", "swirl", "splash", "sound", "chord", "hawk", "field", "zap", "astral", "hole", "surf", "gate", "rope", "cross", "beacon", "nova", "sun", "wings"]
    T = [cv2.copyMakeBorder(cv2.resize(im, (380, int(380 * im.shape[0] / im.shape[1]))), 0, 380 - int(380 * im.shape[0] / im.shape[1]), 0, 0, cv2.BORDER_CONSTANT) for im in [cv2.imread(f"{OUT}/paint_{n}.png")[..., 2 if n != "smoke" else 2] for n in names]]
    cv2.imwrite("/tmp/paint.png", np.vstack([np.hstack(T[:5]), np.hstack(T[5:10]), np.hstack(T[10:15]), np.hstack(T[15:20]), np.hstack(T[20:25]), np.hstack((T[25:30] + T[:5])[:5])]))

if __name__ == "__main__": main()
