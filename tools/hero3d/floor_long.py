"""Paints the ground of a long map (a rectangle, game/maps.gd "field"): the same quiet grey as floor.py, the circles of the points, the
tracks of 双路推车, a breath of colour on each side, soil under the brush, soft shadows under the walls.   python3 tools/hero3d/floor_long.py zone_yard
The picture covers field + PAD metres on every side (view/fine_stage.gd reads it that way)."""
import os, re, sys, math
import numpy as np, cv2
HERE = os.path.dirname(os.path.abspath(__file__)); ROOT = os.path.join(HERE, "../..")
PAD = 1.0; PX = 96
def hx(s): return np.array([int(s[i:i + 2], 16) / 255 for i in (0, 2, 4)], np.float32)
def ss(a, b, x): t = np.clip((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)
num = r"(-?[\d.]+)"
def main(mid):
    s = open(os.path.join(ROOT, "game/maps.gd")).read(); s = s[s.index(f'"{mid}": {{'):]; s = s[:s.index("\n\t},")]
    def body(k):
        if f'"{k}": ' not in s: return ""
        i = s.index(f'"{k}": ') + len(k) + 4; o = s[i]; c = {"[": "]", "{": "}"}[o]; d = 0
        for j in range(i, len(s)):
            d += (s[j] == o) - (s[j] == c)
            if d == 0: return s[i:j]
    rects = lambda k: [tuple(float(v) / 100 for v in x) for x in re.findall(rf"Rect2\({num}, {num}, {num}, {num}\)", body(k))]
    discs = lambda k: [tuple(float(v) / 100 for v in x) for x in re.findall(rf"Vector2\({num}, {num}\), {num}", body(k))]
    FX, FY = (float(v) / 100 for v in re.search(rf'"field": Vector2\({num}, {num}\)', s).groups()); HOME = float(re.search(rf'"home": {num}', s).group(1)) / 100
    dots = lambda k: [np.array([float(x) / 100, float(y) / 100]) for x, y in re.findall(rf"Vector2\({num}, {num}\)", body(k))]
    TRACK, GUN, LANE, TOWER, BASE, DROPS = dots("track"), discs("cannon"), dots("lane"), dots("tower"), dots("base"), dots("drops")
    W, WET, B, Z, P = rects("walls"), rects("water"), discs("brush"), discs("zones"), discs("pillars")
    w, h = int((FX + PAD) * 2 * PX), int((FY + PAD) * 2 * PX)
    X, Y = np.meshgrid((np.arange(w) + .5) / PX - FX - PAD, (np.arange(h) + .5) / PX - FY - PAD); X, Y = X.astype(np.float32), Y.astype(np.float32)
    def noise(cell, seed, oct=3):
        r = np.random.default_rng(seed); out = np.zeros((h, w), np.float32); amp, tot = 1.0, 0
        for _ in range(oct):
            g = r.random((int(h / PX / cell) + 3, int(w / PX / cell) + 3)).astype(np.float32); out += amp * cv2.resize(g, (w, h), interpolation=cv2.INTER_CUBIC); tot += amp; amp *= .5; cell /= 2.1
        return out / tot
    n1, n2, n3 = noise(5, 1), noise(.65, 2), noise(.10, 3, 2)
    def ring(x, y, r, lw): return 1 - ss(lw / 2, lw / 2 + 1.5 / PX, np.abs(np.hypot(X - x, Y - y) - r))
    def rect_d(q):
        x, y, a, b = q; qx, qy = np.abs(X - x - a / 2) - a / 2, np.abs(Y - y - b / 2) - b / 2
        return np.hypot(np.maximum(qx, 0), np.maximum(qy, 0)) + np.minimum(np.maximum(qx, qy), 0)
    def bend(p, cut=1.10):                                     # game/objectives/rails.gd bend()
        out = [p[0]]
        for i in range(1, len(p) - 1):
            c = p[i]; a, b = (c + (q - c) * min(1, cut / np.hypot(*(q - c))) for q in (p[i - 1], p[i + 1]))
            out += [(1 - u) ** 2 * a + 2 * u * (1 - u) * c + u * u * b for u in np.linspace(0, 1, 9)]
        return out + [p[-1]]
    def along(p):                                              # distance to a line of points, and how far along it
        best, at, run = np.full((h, w), 99., np.float32), np.zeros((h, w), np.float32), 0.
        for a, b in zip(p, p[1:]):
            v = b - a; L = np.hypot(*v); u = np.clip(((X - a[0]) * v[0] + (Y - a[1]) * v[1]) / L ** 2, 0, 1)
            d = np.hypot(X - a[0] - u * v[0], Y - a[1] - u * v[1]); m = d < best; best = np.where(m, d, best); at = np.where(m, run + u * L, at); run += L
        return best.astype(np.float32), at.astype(np.float32), run
    # slabs
    S = 2.5; cx, cy = np.floor(X / S), np.floor(Y / S); fx, fy = np.abs(X / S - cx - .5) * S, np.abs(Y / S - cy - .5) * S
    hh = np.sin(cx * 127.1 + cy * 311.7 + 1.0) * 43758.5453; hh -= np.floor(hh)
    col = hx("5b5c61")[None, None] * (1 + (hh - .5) * .055)[..., None]
    col *= (1 - .30 * (1 - ss(.010, .030, S / 2 - np.maximum(fx, fy))))[..., None]
    side = ss(4.0, 14.0, np.abs(X))[..., None] * .18; col = col * (1 - side) + np.where((X < 0)[..., None], hx("4f7fa8"), hx("a8596a")) * side
    for x, y, r in Z:                                        # the five points: a plain lighter disc
        m = (1 - ss(r - .02, r, np.hypot(X - x, Y - y)))[..., None]; col = col * (1 - m) + hx("6b6c72") * m
    col *= (1 + (n1 - .5) * .07 + (n3 - .5) * .025)[..., None]
    line = np.zeros((h, w), np.float32)
    for x, y, r in Z:
        line = np.maximum(line, ring(x, y, r, .07))
        a = np.degrees(np.arctan2(Y - y, X - x)) % 90; line = np.maximum(line, ring(x, y, r - .22, .16) * (np.abs(a - 45) < 9))
    line = np.maximum(line, (1 - ss(.03, .045, np.abs(rect_d((-FX + .45, -FY + .45, 2 * FX - .9, 2 * FY - .9))))) * .8)
    line = np.maximum(line, (1 - ss(.025, .04, np.abs(X))) * (np.abs(Y) > (Z[0][2] + .3 if Z else 0)) * .7)
    for my in ((1, -1) if LANE else ()):                        # 双路推塔: the two lanes, worn stone with a kerb
        d, a, L = along([q * np.array([1, my]) for q in bend(LANE, 1.6)])
        m = (1 - ss(.92, 1.0, d + (n2 - .5) * .08))[..., None]; tile = (np.abs(a % 1.0 - .5) > .47) | ((np.abs(d - .45) < .02) & (np.floor(a) % 2 == 0))
        col = col * (1 - m) + hx("6c675e") * (.88 + .24 * n3 - .16 * tile)[..., None] * m; line *= 1 - m[..., 0]
        line = np.maximum(line, (np.abs(d - 1.0) < .035) * .6)
        chev = (np.abs((a - L / 2) % 2.4 - 1.2 + d * .8 * np.sign(L / 2 - a)) < .06) * (d < .42) * (np.abs(a - L / 2) > .8) * (np.abs(a - L / 2) < L / 2 - 1.6); line = np.maximum(line, chev * .45)
    for q, r in [(q, .86) for q in TOWER] + [(q * np.array([1, -1]), .86) for q in TOWER] + [(q, 1.35) for q in BASE]:
        for sg in (1, -1):
            dd = np.hypot(X - sg * q[0], Y - sg * q[1]); m = (1 - ss(r - .02, r, dd))[..., None]; col = col * (1 - m) + hx("55565c") * m; line = np.maximum(line * (dd > r - .1), ring(sg * q[0], sg * q[1], r, .05))
    for x, y, r in [(sg * x, sg * y, r) for sg in (1, -1) for x, y, r in GUN]:          # 充能战: a round plate under each cannon, with a hazard rim
        dd = np.hypot(X - x, Y - y); m = (1 - ss(r - .02, r, dd))[..., None]; col = col * (1 - m) + hx("66676d") * m
        tape = (np.abs(dd - r + .12) < .10) * ((np.degrees(np.arctan2(Y - y, X - x)) % 20) < 10); line = np.maximum(line, tape * .9); line = np.maximum(line, ring(x, y, r, .05))
        for x2 in np.arange(1.3, abs(x) - r - 1.2, .9): line = np.maximum(line, (np.abs(np.abs(X - np.sign(x) * (.9 + x2)) - .13 + np.abs(Y) * .6) < .05) * (np.abs(Y) < .32) * .55)   # arrows towards it
    if GUN: line = np.maximum(line, ring(0, 0, 1.7, .05)); line = np.maximum(line, ring(0, 0, 1.5, .10) * (np.abs(np.degrees(np.arctan2(Y, X)) % 60 - 30) < 12))
    for x, y, r in ([(*DROPS[0], .92), (*-DROPS[0], .92), (*DROPS[1], 1.30)] if DROPS else ()):       # 空投大乱斗: a landing pad where a crate comes down, the big one's larger
        dd = np.hypot(X - x, Y - y); m = (1 - ss(r - .02, r, dd))[..., None]; col = col * (1 - m) + hx("66676d") * m; line *= 1 - m[..., 0]
        tape = (np.abs(dd - r + .11) < .09) * ((np.degrees(np.arctan2(Y - y, X - x)) % 24) < 12); line = np.maximum(line, tape * .9); line = np.maximum(line, ring(x, y, r, .05))
        a, b = np.abs(X - x + Y - y) / 2 ** .5, np.abs(X - x - Y + y) / 2 ** .5; line = np.maximum(line, (np.minimum(a, b) < .05) * (np.maximum(a, b) < r * .42) * .8)
    for sg in ((1, -1) if TRACK else ()):                       # gravel, sleepers, two rails; a diamond at every third of the way
        d, a, L = along([q * sg for q in bend(TRACK)])
        bed = (1 - ss(.36, .44, d + (n2 - .5) * .10))[..., None]; line *= 1 - bed[..., 0]
        col = col * (1 - bed) + hx("3f3e40") * (.80 + .40 * n3)[..., None] * bed
        slp = ((1 - ss(.055, .075, np.abs(a % .26 - .13))) * (1 - ss(.30, .32, d)) * (a > .02) * (a < L - .02))[..., None]; col = col * (1 - slp) + hx("6b5a49") * (.85 + .3 * n3)[..., None] * slp
        rail = (1 - ss(.018, .030, np.abs(d - .20)))[..., None]; col = col * (1 - rail) + hx("b9bcc4") * rail
        for k in (1, 2):
            m = np.abs(a - L * k / 3); mark = (1 - ss(.20, .22, np.abs(m) + np.abs(d - .62) * 1.0)) * (d > .44); line = np.maximum(line, mark)
    b = line * .5 * (1 - .5 * ss(.52, .75, n2)); col = col * (1 - .5 * b[..., None]) + hx("d8d4c8") * .5 * b[..., None]
    # shadows, soil, the bed of the water
    d = np.full((h, w), 9., np.float32)
    for q in W: d = np.minimum(d, rect_d(q))
    for x, y, r in P: d = np.minimum(d, np.hypot(X - x, Y - y) - r)
    db = np.full((h, w), 9., np.float32)
    for x, y, r in B: db = np.minimum(db, np.hypot(X - x, Y - y) - r)
    dw = np.full((h, w), 9., np.float32)
    for q in WET: dw = np.minimum(dw, rect_d(q))
    soil = (1 - ss(-.10, .16, db + (n2 - .5) * .5))[..., None]; col = col * (1 - soil) + hx("39463c") * (.85 + .3 * n2)[..., None] * soil
    wet = (1 - ss(-.02, .02, dw))[..., None]; col = col * (1 - wet) + hx("16384a") * wet
    occ = 1 - .50 * np.exp(-np.maximum(d, 0) / .20) - .16 * np.exp(-np.maximum(d, 0) / .75)
    occ *= 1 - .30 * np.exp(-np.maximum(db, 0) / .28); occ *= 1 - .18 * (1 - ss(0, 1.6, np.minimum(FX - np.abs(X), FY - np.abs(Y))))
    occ = np.clip(occ, 0, 1)[..., None]; col = col * (hx("1c1d22") * (1 - occ) + occ)
    ne = np.zeros((h, w), np.float32)
    for sg in (-1, 1): ne = np.maximum(ne, ring(sg * HOME, 0, 1.76, .05))
    ne *= ss(.03, .1, d)
    a = os.path.join(ROOT, "art/hero3d"); rgb = (np.clip(col, 0, 1)[..., ::-1] * 255 + .5).astype(np.uint8)
    cv2.imwrite(os.path.join(a, f"floor_{mid}.webp"), rgb, [cv2.IMWRITE_WEBP_QUALITY, 92])
    cv2.imwrite(os.path.join(a, f"neon_{mid}.png"), cv2.resize((ne * 255).astype(np.uint8), (w // 2, h // 2), interpolation=cv2.INTER_AREA))
    cv2.imwrite("/tmp/floor_long.jpg", cv2.resize(rgb, (1650, int(1650 * h / w)), interpolation=cv2.INTER_AREA)); print(mid, w, h, len(W), len(WET), len(B), len(Z))
main(sys.argv[1])
