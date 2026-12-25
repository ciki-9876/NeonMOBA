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
    P, W, B = load(mid)
    u = (np.arange(N) + .5) / PX - EXT; X, Y = np.meshgrid(u, u); X, Y = X.astype(np.float32), Y.astype(np.float32); R = np.hypot(X, Y); A = np.arctan2(Y, X)
    # ---- paving: rings of wedge stones in the middle, big offset slabs outside
    col = np.zeros((N, N, 3), np.float32)
    def slabs(ix, iy, du, dv, w, seed):
        """per stone a tone, a bevel lit from the upper left, a joint"""
        h = np.sin(ix * 127.1 + iy * 311.7 + seed) * 43758.5453; h = h - np.floor(h)
        e = np.minimum(du, dv); joint = 1 - ss(w * .5, w * .5 + .012, e)
        return h, joint, e
    S = 1.30; row = np.floor(Y / S); xo = X / (S * 1.5) + 0.5 * (row % 2); cx = np.floor(xo)
    dx = np.minimum(xo - cx, 1 - (xo - cx)) * S * 1.5; dy = np.minimum(Y / S - row, 1 - (Y / S - row)) * S
    h1, j1, e1 = slabs(cx, row, dx, dy, .030, 1.0); l1 = (xo - cx) * S * 1.5; t1 = (Y / S - row) * S
    rr = np.array([0, 1.02, 1.95, 2.95, 4.05]); k = np.clip(np.searchsorted(rr, R, side="right") - 1, 0, 4); r0 = rr[k]; r1 = np.append(rr, 5.0)[k + 1]
    nseg = np.array([1, 12, 18, 26, 36])[k]; ao = (A / (2 * np.pi) + .5 + .5 / np.maximum(nseg, 1) * (k % 2)) * nseg; ia = np.floor(ao)
    da = np.minimum(ao - ia, 1 - (ao - ia)) / nseg * 2 * np.pi * np.maximum(R, .01); dr = np.minimum(R - r0, r1 - R)
    h2, j2, e2 = slabs(ia % np.maximum(nseg, 1), k * 7.0, da, dr, .030, 2.0)
    inner = (R < 4.05).astype(np.float32)
    h = h1 * (1 - inner) + h2 * inner; joint = j1 * (1 - inner) + j2 * inner; e = e1 * (1 - inner) + e2 * inner
    base, base2, ring_c, ring2 = hx("817cae"), hx("918bbd"), hx("a29bc9"), hx("b5add6")
    for i in range(3): col[..., i] = (base[i] + (base2[i] - base[i]) * h) * (1 - inner) + (ring_c[i] + (ring2[i] - ring_c[i]) * h) * inner
    # side colours: quiet in the middle, clear near the bases
    s = ss(1.0, 11.5, np.abs(X))[..., None] * .62; tint = np.where((X < 0)[..., None], hx("5f9ed8"), hx("d9718c")); col = col * (1 - s * .55) + tint * s * .55 * (0.86 + .24 * h[..., None])
    # bevel: the upper left edge of every stone catches the light, the lower right one falls into shade
    lit = (1 - ss(.018, .060, np.where(inner > 0, dr * 0 + np.where((R - r0) < (r1 - R), R - r0, 9), np.minimum(l1, t1)) - .012)) * (1 - joint)
    low = (1 - ss(.018, .060, np.where(inner > 0, np.where((R - r0) >= (r1 - R), r1 - R, 9), np.minimum(S * 1.5 - l1, S - t1)) - .012)) * (1 - joint)
    col *= (1 + .13 * lit - .10 * low)[..., None]
    col = col * (1 - joint[..., None] * .52) + hx("3f3a72") * joint[..., None] * .52
    # stone: clouds, grain, a few cracks and chips
    n1, n2, n3 = noise(5, 4, 1), noise(40, 3, 2), noise(260, 2, 3)
    col *= (1 + (n1 - .5) * .22 + (n2 - .5) * .12 + (n3 - .5) * .10)[..., None]
    def cracks(c):
        c.set_line_cap(cairo.LINE_CAP_ROUND)
        for _ in range(46):
            a, r = rng.random() * 6.28, 3 + rng.random() * 9; x, y = r * math.cos(a), r * math.sin(a); d = rng.random() * 6.28; c.move_to(x, y); c.set_line_width(.012 + .014 * rng.random())
            for _ in range(rng.integers(3, 8)): d += rng.normal() * .8; x += math.cos(d) * .16; y += math.sin(d) * .16; c.line_to(x, y)
            c.stroke()
    ck = draw(cracks); col *= (1 - ck * .34)[..., None]; col *= (1 + .16 * np.clip(np.roll(ck, (2, 2), (0, 1)) - ck, 0, 1))[..., None]
    # ---- court paint: worn, so the stones show through
    wear = ss(.30, .52, noise(90, 3, 7) * .6 + n1 * .4) * (1 - joint * .75)
    def lines(c):
        c.set_line_width(.13)
        c.arc(0, 0, 4.62, 0, 7); c.stroke(); c.set_line_width(.055); c.arc(0, 0, 4.86, 0, 7); c.stroke()
        for sg in (-1, 1): c.set_line_width(.11); c.move_to(0, sg * 4.9); c.line_to(0, sg * 11.6); c.stroke()
        c.set_line_width(.16); c.arc(0, 0, 11.75, 0, 7); c.stroke()
        for i in range(48):
            a = math.pi * 2 * i / 48; c.set_line_width(.05); c.move_to(5.0 * math.cos(a), 5.0 * math.sin(a)); c.line_to((5.35 if i % 4 else 5.6) * math.cos(a), (5.35 if i % 4 else 5.6) * math.sin(a)); c.stroke()
        for sg in (-1, 1):
            for q in range(3): c.set_line_width(.15); x = sg * (6.4 + q * .5); c.move_to(x + sg * .35, -.55); c.line_to(x, 0); c.line_to(x + sg * .35, .55); c.stroke()
    ln = draw(lines) * wear; col = col * (1 - .74 * ln[..., None]) + hx("f3ecff") * .74 * ln[..., None]
    def emblem(c):
        star(c, 0, 0, 3.75, .95); c.fill(); star(c, 0, 0, 2.3, .8, 4, math.pi / 4); c.fill()
    em = draw(emblem) * (.45 + .55 * wear); col = col * (1 - .30 * em[..., None]) + hx("5d53a8") * .30 * em[..., None]
    for sg, tc in ((-1, "3f8fe0"), (1, "e0506f")):                # the bases: a painted star in the colour of the side
        def base_p(c, sg=sg):
            c.arc(sg * 10, 0, 1.95, 0, 7); c.fill()
            c.set_operator(cairo.OPERATOR_CLEAR); c.arc(sg * 10, 0, 1.62, 0, 7); c.set_line_width(.09); c.stroke(); star(c, sg * 10, 0, 1.25, .40); c.fill(); c.set_operator(cairo.OPERATOR_OVER)
        b = draw(base_p) * (.5 + .5 * wear); col = col * (1 - .80 * b[..., None]) + hx(tc) * .80 * b[..., None]
        def base_s(c, sg=sg): star(c, sg * 10, 0, 1.25, .40); c.fill(); c.set_line_width(.09); c.arc(sg * 10, 0, 1.62, 0, 7); c.stroke()
        b = draw(base_s) * (.6 + .4 * wear); col = col * (1 - .85 * b[..., None]) + hx("fff6ff") * .85 * b[..., None]
    # ---- petals and leaves blown together near the bushes
    def leaves(c, m):
        for x, y, r in B:
            for _ in range(int(30 * r)):
                a, d = rng.random() * 6.28, r * (.95 + abs(rng.normal()) * .42); px, py = x + d * math.cos(a), y + d * math.sin(a)
                c.save(); c.translate(px, py); c.rotate(rng.random() * 6.28); c.scale(.075 * (.7 + .6 * rng.random()), .032); c.arc(0, 0, 1, 0, 7); c.restore(); c.fill()
    for tone in ("4fae8a", "8fd39a", "ff9fc0"):
        lf = draw(lambda c: leaves(c, 0)); sh = np.roll(lf, (3, 3), (0, 1)); col *= (1 - .30 * np.clip(sh - lf, 0, 1))[..., None]; col = col * (1 - lf[..., None]) + hx(tone) * .92 * lf[..., None]
    # ---- contact shadow under everything that stands here
    d = np.full((N, N), 9.0, np.float32)
    for x, y, r in P: d = np.minimum(d, np.hypot(X - x, Y - y) - r * 1.02)
    for x, y, w, hh in W:
        qx, qy = np.abs(X - x - w / 2) - w / 2, np.abs(Y - y - hh / 2) - hh / 2; d = np.minimum(d, np.hypot(np.maximum(qx, 0), np.maximum(qy, 0)) + np.minimum(np.maximum(qx, qy), 0))
    occ = 1 - .56 * np.exp(-np.maximum(d, 0) / .20) - .16 * np.exp(-np.maximum(d, 0) / .75)
    db = np.full((N, N), 9.0, np.float32)
    for x, y, r in B: db = np.minimum(db, np.hypot(X - x, Y - y) - r)
    soil = (1 - ss(-.10, .16, db + (n2 - .5) * .5)); g = hx("2f6f5e") * (.75 + .5 * n2)[..., None]; col = col * (1 - soil[..., None]) + g * soil[..., None]
    occ *= 1 - .38 * np.exp(-np.maximum(db, 0) / .28)
    occ *= 1 - .30 * ss(10.4, 12.7, R)
    occ = np.clip(occ, 0, 1)[..., None]; col = col * (hx("5a4c9a") * (1 - occ) + occ)
    # ---- neon inlay
    def neon(c):
        c.set_line_width(.075); c.arc(0, 0, 4.24, 0, 7); c.stroke()
        for q in range(4):
            a = math.pi / 4 + q * math.pi / 2; c.move_to(4.24 * math.cos(a), 4.24 * math.sin(a)); x, y = 4.24 * math.cos(a), 4.24 * math.sin(a)
            x2, y2 = x + math.copysign(1.35, x), y + math.copysign(1.35, y); c.line_to(x2, y2); c.line_to(x2 + math.copysign(2.6, x), y2); c.line_to(x2 + math.copysign(3.4, x), y2 + math.copysign(.8, y)); c.stroke()
            c.arc(x2 + math.copysign(3.4, x), y2 + math.copysign(.8, y), .12, 0, 7); c.fill()
        for sg in (-1, 1): c.arc(sg * 10, 0, 2.12, 0, 7); c.stroke()
    ne = draw(neon)
    for x, y, r in P: ne *= ss(r + .05, r + .12, np.hypot(X - x, Y - y))
    ne *= 1 - soil
    bed = np.clip(cv2.GaussianBlur(ne, (0, 0), 3) * 2.2, 0, 1)[..., None]; col = col * (1 - .6 * bed) + hx("2b2560") * .6 * bed
    out = np.concatenate([np.clip(col, 0, 1)[..., ::-1], np.clip(ne, 0, 1)[..., None]], -1)
    os.makedirs(os.path.join(ROOT, "art/hero3d"), exist_ok=True)
    rgb = (out[..., :3] * 255 + .5).astype(np.uint8)
    cv2.imwrite(os.path.join(ROOT, f"art/hero3d/floor_{mid}.webp"), rgb, [cv2.IMWRITE_WEBP_QUALITY, 92])
    cv2.imwrite(os.path.join(ROOT, f"art/hero3d/neon_{mid}.png"), cv2.resize((ne * 255).astype(np.uint8), (1536, 1536), interpolation=cv2.INTER_AREA))
    cv2.imwrite("/tmp/floor.jpg", cv2.resize(rgb, (1500, 1500), interpolation=cv2.INTER_AREA))
    print(mid, P, W, len(B))
main(sys.argv[1])
