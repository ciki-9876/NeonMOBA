"""Paints the ground of a map: paving, court lines, side colours, wear and the soft shadow under everything that stands on it.
Alpha = neon inlay (glows, runs).   python3 tools/hero3d/floor.py core_pillars"""
import os, re, sys, math
import numpy as np, cv2
import cairocffi as cairo
HERE = os.path.dirname(os.path.abspath(__file__)); ROOT = os.path.join(HERE, "../..")
N = 3072; EXT = 13.0; PX = N / (2 * EXT)              # the picture covers +-13 m; the platform is 12.5 m + rim
rng = np.random.default_rng(5)
def hx(s): return np.array([int(s[i:i + 2], 16) / 255 for i in (0, 2, 4)])
def ss(a, b, x): t = np.clip((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)

def load(mid):
    s = open(os.path.join(ROOT, "game/maps.gd")).read(); s = s[s.index(f'"{mid}": {{'):]; s = s[:s.index("\n\t},")]
    num = r"(-?[\d.]+)"
    def block(k): m = re.search(rf'"{k}": \[(.*?)\]\s*,?\s*(?:#|"|\n)', s, re.S); return m.group(1) if m else ""
    a = s[s.index('"pillars"'):s.index('"walls"')]; b = s[s.index('"walls"'):s.index('"brush"')]; c = s[s.index('"brush"'):s.index('"stages"')]
    P = [tuple(map(float, x)) for x in re.findall(rf"Vector2\({num}, {num}\), {num}", a)]
    W = [tuple(map(float, x)) for x in re.findall(rf"Rect2\({num}, {num}, {num}, {num}\)", b)]
    B = [tuple(map(float, x)) for x in re.findall(rf"Vector2\({num}, {num}\), {num}", c)]
    f = 0.01
    global TRACK, DROPS
    tk = re.search(r'"track": \[(.*?)\]', s, re.S); half = [tuple(float(v) * f for v in q) for q in re.findall(rf"Vector2\({num}, {num}\)", tk.group(1))] if tk else []
    TRACK = [(-x, -y) for x, y in half[:0:-1]] + half                    # left gate -> middle -> right gate
    dr = re.search(r'"drops": \[(.*?)\]', s, re.S); DROPS = [tuple(float(v) * f for v in q) for q in re.findall(rf"Vector2\({num}, {num}\)", dr.group(1))] if dr else []
    return [tuple(v * f for v in q) for q in P], [tuple(v * f for v in q) for q in W], [tuple(v * f for v in q) for q in B]

def noise(f, oct=4, seed=0):
    r = np.random.default_rng(seed); out = np.zeros((N, N), np.float32); amp = 1.0; tot = 0
    for _ in range(oct):
        g = r.random((int(f) + 2, int(f) + 2)).astype(np.float32); out += amp * cv2.resize(g, (N, N), interpolation=cv2.INTER_CUBIC); tot += amp; amp *= .5; f *= 2.1
    return out / tot

def draw(fn, bg=None):
    """a mask painted with cairo in metres, drawn at twice the size"""
    M = N * 2 if N <= 2048 else N
    su = cairo.ImageSurface(cairo.FORMAT_A8, M, M); c = cairo.Context(su); c.scale(M / (2 * EXT), M / (2 * EXT)); c.translate(EXT, EXT); c.set_source_rgba(1, 1, 1, 1); fn(c)
    a = np.frombuffer(su.get_data(), np.uint8).reshape(M, su.get_stride())[:, :M].astype(np.float32) / 255
    return cv2.resize(a, (N, N), interpolation=cv2.INTER_AREA) if M != N else a

def star(c, x, y, r, q, n=4, a0=0.0):
    for i in range(2 * n):
        a = a0 + math.pi * i / n; k = r if i % 2 == 0 else q; (c.move_to if i == 0 else c.line_to)(x + k * math.sin(a), y - k * math.cos(a))
    c.close_path()

def main(mid):
    """Order of loudness on the court: ground < court marks < what stands there < effects < heroes < bars. So the ground is one quiet
    neutral grey, darker than every hero but the darkest hair, with big plain slabs, hardly a joint, and only a few marks."""
    P, W, B = load(mid)
    u = (np.arange(N) + .5) / PX - EXT; X, Y = np.meshgrid(u, u); X, Y = X.astype(np.float32), Y.astype(np.float32); R = np.hypot(X, Y)
    # ---- big square slabs outside, one plain disc in the middle where the fights are
    S = 2.6; cx, row = np.floor(X / S + .5), np.floor(Y / S + .5); fx, fy = np.abs(X / S + .5 - cx - .5) * S, np.abs(Y / S + .5 - row - .5) * S
    h = np.sin(cx * 127.1 + row * 311.7 + 1.0) * 43758.5453; h = h - np.floor(h); joint = 1 - ss(.010, .030, S / 2 - np.maximum(fx, fy))
    inner = (1 - ss(4.60, 4.62, R)) * (0 if TRACK else 1); joint = joint * (1 - inner)
    base, disc = hx("5b5c61"), hx("66676c")
    col = (base[None, None] * (1 + (h - .5) * .055)[..., None]) * (1 - inner[..., None]) + disc[None, None] * inner[..., None]; col = col.astype(np.float32)
    s = ss(5.0, 12.0, np.abs(X))[..., None] * .16; col = col * (1 - s) + np.where((X < 0)[..., None], hx("4f7fa8"), hx("a8596a")) * s      # a breath of the side one stands on
    col = col * (1 - joint[..., None] * .30)
    n1, n2, n3 = noise(5, 3, 1), noise(40, 3, 2), noise(260, 2, 3)
    col *= (1 + (n1 - .5) * .07 + (n3 - .5) * .025)[..., None]
    wear = 1.0
    # ---- court marks: few, thin, the ring of the middle and the way to it
    def lines(c):
        if not TRACK: c.set_line_width(.07); c.arc(0, 0, 4.62, 0, 7); c.stroke()
        c.set_line_width(.07); c.arc(0, 0, 11.75, 0, 7); c.stroke()
        for sg in (-1, 1): c.set_line_width(.05); c.move_to(0, sg * 4.9); c.line_to(0, sg * 11.6); c.stroke()
        for q in range(0 if TRACK else 4):                       # corner brackets on the ring: the only ornament
            a = math.pi / 4 + q * math.pi / 2; c.set_line_width(.13); c.arc(0, 0, 4.86, a - .16, a + .16); c.stroke()
        for sg in (-1, 1):
            for q in range(2): c.set_line_width(.11); x = sg * (6.6 + q * .45); c.move_to(x + sg * .28, -.44); c.line_to(x, 0); c.line_to(x + sg * .28, .44); c.stroke()
    ln = draw(lines); col = col * (1 - .42 * ln[..., None]) + hx("c9c5b8") * .42 * ln[..., None]
    def emblem(c): star(c, 0, 0, 3.75, .95); c.fill()
    em = draw(emblem) * (0 if TRACK else 1); col = col * (1 - .10 * em[..., None]) + hx("2f3034") * .10 * em[..., None]
    if TRACK:                                                     # 推车: the bed of the track, sleepers, two rails, from gate to gate
        T = np.array(TRACK); seg = np.diff(T, axis=0); at = np.concatenate([[0], np.cumsum(np.hypot(*seg.T))])
        def side_line(k):                                         # the track moved sideways by k metres
            d = np.gradient(T, axis=0); d /= np.hypot(*d.T)[:, None]; return T + np.stack([-d[:, 1], d[:, 0]], 1) * k
        def poly(c, q): c.move_to(*q[0]); [c.line_to(*w) for w in q[1:]]
        def bed(c): c.set_line_width(1.56); c.set_line_join(cairo.LINE_JOIN_ROUND); poly(c, T); c.stroke()
        b = draw(bed); col = col * (1 - .62 * b[..., None]) + hx("3a3b40") * .62 * b[..., None]
        def ties(c):
            c.set_line_width(.17); m = int(at[-1] / .42)
            for i in range(m + 1):
                v = at[-1] * i / m; j = min(np.searchsorted(at, v, "right") - 1, len(seg) - 1); d = seg[j] / np.hypot(*seg[j]); p = T[j] + d * (v - at[j])
                c.move_to(p[0] - d[1] * .66, p[1] + d[0] * .66); c.line_to(p[0] + d[1] * .66, p[1] - d[0] * .66); c.stroke()
        b = draw(ties); col = col * (1 - .55 * b[..., None]) + hx("6d6a63") * .55 * b[..., None]
        for wd, cc, kk in ((.115, "202126", .8), (.060, "b9bac0", .85)):
            def rails(c, wd=wd):
                c.set_line_width(wd)
                for s_ in (-1, 1): poly(c, side_line(.50 * s_)); c.stroke()
            b = draw(rails); col = col * (1 - kk * b[..., None]) + hx(cc) * kk * b[..., None]
    for x, y in DROPS:                                            # 乱战: where the supply crate can land, brackets and a small star
        def pad(c, x=x, y=y):
            for q in (1, -1):
                X0, Y0 = x * q, y * q; c.set_line_width(.10)
                for i in range(4): a = math.pi / 4 + i * math.pi / 2; c.arc(X0, Y0, 1.16, a - .42, a + .42); c.stroke()
                star(c, X0, Y0, .52, .15); c.fill()
        b = draw(pad); col = col * (1 - .46 * b[..., None]) + hx("d9b945") * .46 * b[..., None]
    for sg, tc in ((-1, "3a6f9e"), (1, "a04558")):                # the bases: a ring and a star in the colour of the side
        def base_p(c, sg=sg): c.arc(sg * 10, 0, 1.95, 0, 7); c.fill()
        b = draw(base_p); col = col * (1 - .55 * b[..., None]) + hx(tc) * .55 * b[..., None]
        def base_s(c, sg=sg): star(c, sg * 10, 0, 1.15, .36); c.fill()
        b = draw(base_s); col = col * (1 - .55 * b[..., None]) + hx("d8d4c8") * .55 * b[..., None]
    # ---- contact shadow under everything that stands here
    d = np.full((N, N), 9.0, np.float32)
    for x, y, r in P: d = np.minimum(d, np.hypot(X - x, Y - y) - r * 1.02)
    for x, y, w, hh in W:
        qx, qy = np.abs(X - x - w / 2) - w / 2, np.abs(Y - y - hh / 2) - hh / 2; d = np.minimum(d, np.hypot(np.maximum(qx, 0), np.maximum(qy, 0)) + np.minimum(np.maximum(qx, qy), 0))
    occ = 1 - .50 * np.exp(-np.maximum(d, 0) / .20) - .16 * np.exp(-np.maximum(d, 0) / .75)
    db = np.full((N, N), 9.0, np.float32)
    for x, y, r in B: db = np.minimum(db, np.hypot(X - x, Y - y) - r)
    soil = (1 - ss(-.10, .16, db + (n2 - .5) * .5)); g = hx("39463c") * (.85 + .3 * n2)[..., None]; col = col * (1 - soil[..., None]) + g * soil[..., None]
    occ *= 1 - .38 * np.exp(-np.maximum(db, 0) / .28)
    occ *= 1 - .22 * ss(10.4, 12.7, R)
    occ = np.clip(occ, 0, 1)[..., None]; col = col * (hx("1c1d22") * (1 - occ) + occ)
    # ---- neon inlay
    def neon(c):
        c.set_line_width(.05)
        if TRACK:
            for s_ in (-1, 1): q = side_line(.86 * s_); c.move_to(*q[0]); [c.line_to(*w) for w in q[1:]]; c.stroke()
        else: c.arc(0, 0, 4.24, 0, 7); c.stroke()
        for sg in (-1, 1): c.arc(sg * 10, 0, 2.12, 0, 7); c.stroke()
    ne = draw(neon)
    for x, y, r in P: ne *= ss(r + .05, r + .12, np.hypot(X - x, Y - y))
    ne *= 1 - soil
    bed = np.clip(cv2.GaussianBlur(ne, (0, 0), 3) * 2.2, 0, 1)[..., None]; col = col * (1 - .6 * bed) + hx("26272b") * .6 * bed
    out = np.concatenate([np.clip(col, 0, 1)[..., ::-1], np.clip(ne, 0, 1)[..., None]], -1)
    os.makedirs(os.path.join(ROOT, "art/hero3d"), exist_ok=True)
    rgb = (out[..., :3] * 255 + .5).astype(np.uint8)
    cv2.imwrite(os.path.join(ROOT, f"art/hero3d/floor_{mid}.webp"), rgb, [cv2.IMWRITE_WEBP_QUALITY, 92])
    cv2.imwrite(os.path.join(ROOT, f"art/hero3d/neon_{mid}.png"), cv2.resize((ne * 255).astype(np.uint8), (1536, 1536), interpolation=cv2.INTER_AREA))
    cv2.imwrite("/tmp/floor.jpg", cv2.resize(rgb, (1500, 1500), interpolation=cv2.INTER_AREA))
    print(mid, P, W, len(B))
main(sys.argv[1])
