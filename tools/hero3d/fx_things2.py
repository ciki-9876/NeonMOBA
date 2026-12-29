"""The things of the other twelve heroes (docs/design/技能标志设计.md). Same rules as fx_things.py:
metres; what flies looks along -y; what stands has its foot at z = 0; a plate that stands faces -y."""
import numpy as np
from sdf import *
from kit import Hero, ss, noise3, hexc
from fx_things import lump
A_ = lambda *a: np.array(a, float)
def crystal(b, d, L, r, n=6, tip=1.5, turn=0.0, taper=.18):
    """a prism of n sides from b along d, with a point"""
    b, d = A_(*b), A_(*d); d /= np.linalg.norm(d); u = np.cross(d, A_(0, 1, 0) if abs(d[1]) < .9 else A_(1, 0, 0)); u /= np.linalg.norm(u); w = np.cross(d, u); N = [np.cos(turn + 2 * np.pi * i / n) * u + np.sin(turn + 2 * np.pi * i / n) * w for i in range(n)]
    off_ = [1 + .22 * np.sin(i * 2.3 + turn * 5) for i in range(n)]
    def f(p):
        q = p - b; t = q @ d; m = np.max([(q @ k) / o for k, o in zip(N, off_)], 0)
        return np.maximum(np.maximum(m - r * (1 - taper * t / L), (m * tip + t - L) / np.sqrt(1 + tip * tip)), -t) * .92
    return f
def star(r, q, n=5, c=(0, 0)): return [(c[0] + (r if i % 2 == 0 else q) * np.sin(np.pi * i / n), c[1] + (r if i % 2 == 0 else q) * np.cos(np.pi * i / n)) for i in range(2 * n)]
def box(H, name, f, lo, hi, step, tris): H.add(name, f, lo, hi, "x", step, tris)

# ---- 铁壁: a knight's shield
def fx_shield():
    H = Hero("fx_shield", 512); lo, hi = (-.60, -.2, -.05), (.60, .2, 1.32)
    o = smooth_poly([(-.44, 1.16), (0, 1.27), (.44, 1.16), (.52, .84), (.40, .36), (0, -.02), (-.40, .36), (-.52, .84)], 2); i = (o - (0, .66)) * .82 + (0, .67)
    box(H, "rim", S(plate(o, 0, .060, .022, .07), plate(i, 0, .3, .01), k=.012), lo, hi, .014, 1000); box(H, "face", plate(i, 0, .036, .010, .07), lo, hi, .015, 420)
    for s in (1, -1): box(H, "star", mv(plate(star(.30, .085, 4), 0, .050, .012), (0, -.055 - (.030 if s > 0 else -.075), .72)) if s > 0 else mv(plate(star(.30, .085, 4), 0, .050, .012), (0, .010, .72)), lo, hi, .012, 420)
    box(H, "rim", U(ell((0, -.115, .72), (.075, .045, .075)), *[ell((x, -.05 - .02 * (z < .5), z), (.032, .03, .032)) for x, z in ((-.40, 1.08), (.40, 1.08), (0, .10))]), lo, hi, .011, 300)
    return H
# ---- 绯刃: petals and the moon
def fx_petal(): H = Hero("fx_petal", 128); box(H, "petal", S(path([(0, .15, .03), (0, .02, 0), (0, -.13, .03)], [.022, .095, .055], .02, ((0, 0, 1), .22)), cone((0, -.24, .04), (0, -.17, .04), .035, .020), k=.02), (-.14, -.24, -.06), (.14, .2, .1), .009, 220); return H
def fx_moon():
    H = Hero("fx_moon", 256); lo, hi = (-.56, -.1, -.56), (.56, .1, .56)
    f = S(cyl((0, 0, 0), .50, .055, .03, axis=1), cyl((.20, 0, .06), .425, .3, .01, axis=1), k=.02); box(H, "moon", lambda p: f(p) + .16 * np.maximum(np.abs(p[:, 1]) - .004, 0) * ss(.30, .5, np.hypot(p[:, 0], p[:, 2])), lo, hi, .014, 900); return H
# ---- 圣光: wings and feathers
def quill(a, b, w, ax=(0, 1, 0), th=.03): a, b = A_(*a), A_(*b); m = a + (b - a) * .58; return path([tuple(a), tuple(m), tuple(b)], [w * .55, w, w * .22], .02, (ax, max(.18, th / w)))
def _wing(name, s):
    H = Hero(name, 512); lo, hi = (min(0, 1.45 * s) - .1, -.2, -1.05), (max(0, 1.45 * s) + .1, .2, .95)
    arm = path([(0, 0, 0), (.30 * s, 0, .30), (.66 * s, 0, .46), (.92 * s, 0, .44)], [.09, .11, .10, .07], .05, ((0, 1, 0), .6)); box(H, "wgold", arm, lo, hi, .017, 500)
    t = lambda k: A_(np.interp(k, [0, .35, .7, 1], [0, .30, .66, .92]) * s, 0, np.interp(k, [0, .35, .7, 1], [0, .30, .46, .44]))
    for row, (n, L, w, y) in enumerate(((7, 1.0, .115, .030), (6, .60, .10, -.030))):
        for i in range(n):
            k = 1 - i / (n - 1) * .88; a = np.deg2rad(np.interp(i / (n - 1), [0, 1], [38, -86])); l = L * np.interp(i / (n - 1), [0, .3, 1], [.80, 1, .62])
            b0 = t(k); e = b0 + l * A_(np.cos(a) * s, 0, np.sin(a)); box(H, "wing", quill((b0[0], y, b0[2]), (e[0], y * 1.5, e[2]), w), lo, hi, .016, 210)
    return H
def fx_wingl(): return _wing("fx_wingl", 1)
def fx_wingr(): return _wing("fx_wingr", -1)
def _plume(name, part, core):
    H = Hero(name, 256); lo, hi = (-.24, -.66, -.09), (.24, .66, .09); v = path([(0, .34, 0), (0, .0, .02), (0, -.36, .01), (0, -.58, 0)], [.085, .150, .125, .022], .05, ((0, 0, 1), .20))
    cut = [path([(s * .02, y + .02, 0), (s * .24, y - .12, 0)], [.004, .026], 0) for s, y in ((1, .20), (-1, .02), (1, -.24))]; box(H, part, S(v, *cut, k=.01), lo, hi, .012, 620)
    box(H, core, path([(0, .62, 0), (0, .3, .015), (0, -.50, .03)], [.020, .024, .008], .01), lo, hi, .010, 220); return H
def fx_feather(): return _plume("fx_feather", "feather", "quill")
def fx_plume(): return _plume("fx_plume", "plume", "quill")
# ---- 霜铠: ice
def fx_ice():
    H = Hero("fx_ice", 256); lo, hi = (-.42, -.42, -.02), (.42, .42, 1.05)
    box(H, "ice", crystal((0, 0, -.05), (.05, .02, 1), 1.02, .150), lo, hi, .016, 220)
    for i, (a, L, r) in enumerate(((.4, .62, .095), (2.4, .74, .105), (4.3, .50, .085), (5.5, .38, .07))): box(H, "ice", crystal((.09 * np.cos(a), .09 * np.sin(a), -.05), (.42 * np.cos(a), .42 * np.sin(a), 1), L, r, turn=a), lo, hi, .014, 130)
    return H
def fx_icewall():
    H = Hero("fx_icewall", 256); lo, hi = (-.50, -.2, -.02), (.50, .2, 1.32)
    for x, L, r, y in ((0, 1.28, .19, 0), (-.23, 1.0, .15, .02), (.24, 1.08, .15, .01), (-.38, .66, .10, -.01), (.39, .60, .10, 0)): box(H, "ice", lambda p, g=crystal((x, 0, -.05), (x * .16, 0, 1), L, r, turn=x * 9), yy=y: g(np.stack([p[:, 0], (p[:, 1] - yy) * 1.9, p[:, 2]], -1)) * .6, lo, hi, .015, 200)
    return H
def fx_berg():
    H = Hero("fx_berg", 512); lo, hi = (-1.5, -1.3, -.02), (1.5, 1.3, 2.75); box(H, "ice", crystal((0, 0, -.1), (.04, -.03, 1), 2.75, .46), lo, hi, .032, 320); r_ = np.random.default_rng(4)
    for i in range(9): a = i * 2.39996; box(H, "ice", crystal((.30 * np.cos(a), .30 * np.sin(a), -.1), (np.cos(a) * r_.uniform(.35, .95), np.sin(a) * r_.uniform(.35, .85), 1), r_.uniform(1.0, 1.95), r_.uniform(.17, .28), turn=a), lo, hi, .030, 170)
    return H
# ---- 裂岩: fists of stone with green on them
def _rough(f, a=.030, s=6.): return lambda p: f(p) + a * (noise3(p, A_(s, s, s), 3) - .5)
def _sprout(H, c, k, lo, hi):
    c = A_(*c); box(H, "stem", path([tuple(c - (0, 0, .05 * k)), tuple(c + A_(.01, 0, .12) * k), tuple(c + A_(0, -.01, .20) * k)], [.024 * k, .020 * k, .016 * k], .01), lo, hi, .010 * k, 120)
    for s in (1, -1): box(H, "leaf", path([tuple(c + A_(0, 0, .18) * k), tuple(c + A_(.11 * s, -.03, .27) * k), tuple(c + A_(.25 * s, -.06, .25) * k)], [.018 * k, .066 * k, .010 * k], .02, ((-.35 * s, .2, 1), .3)), lo, hi, .011 * k, 170)
def fx_fist():
    H = Hero("fx_fist", 512); lo, hi = (-.85, -.75, -.05), (.85, .75, 2.55); g = lump
    box(H, "stoneb", U(g((0, .04, .30), (.40, .38, .48), 11, 16), g((.03, .02, .86), (.36, .34, .36), 12, 16), k=.03), lo, hi, .024, 900); box(H, "stoneb", _rough(rbox((0, .06, 1.52), (.50, .30, .42), .16)), lo, hi, .024, 900)
    for i in range(4): x = -.375 + .25 * i; box(H, "stoneb", _rough(U(rbox((x * 1.06, -.22, 1.84 - .05 * abs(i - 1.3)), (.112, .22, .150), .085), rbox((x * 1.06, -.42, 1.50), (.108, .125, .24), .075), k=.02), .02, 9.), lo, hi, .019, 420)
    box(H, "stoneb", _rough(path([(.52, -.02, 1.28), (.42, -.40, 1.22), (.02, -.60, 1.26)], [.16, .165, .150], .05), .025, 9.), lo, hi, .020, 420); box(H, "gap", U(rbox((0, -.18, 1.55), (.42, .20, .30), .08), rbox((0, 0, 1.12), (.22, .22, .12), .05)), lo, hi, .026, 260); _sprout(H, (-.12, .10, 1.93), 1.9, lo, hi); return H
def fx_boulder(): H = Hero("fx_boulder", 256); lo, hi = (-.45, -.45, -.05), (.45, .45, .95); box(H, "stone", lump((0, 0, .20), (.36, .33, .31), 23, 15), lo, hi, .018, 420); box(H, "stone", lump((.24, -.16, .08), (.16, .15, .13), 24, 12), lo, hi, .015, 160); _sprout(H, (-.03, 0, .46), 1.15, lo, hi); return H
def fx_slab(): H = Hero("fx_slab", 256); lo, hi = (-.36, -.2, -.44), (.36, .2, .44); box(H, "stone", I(lump((0, 0, 0), (.33, .40, .41), 31, 14), lambda p: np.abs(p[:, 1] + .22 * p[:, 0] ** 2 * -2) - .070, k=.02), lo, hi, .016, 460); return H
# ---- 旗语: flag and bugle
def fx_flag():
    H = Hero("fx_flag", 512); lo, hi = (-.12, -.25, -.02), (1.10, .25, 2.32); wv = lambda x: .085 * np.sin(x * 6.6) * ss(0, .35, x)
    box(H, "pole", cone((0, 0, 0), (0, 0, 2.08), .030, .026), lo, hi, .012, 220); box(H, "gold", U(path([(0, 0, 2.07), (0, 0, 2.16), (0, 0, 2.30)], [.03, .058, .006], .01, ((0, 1, 0), .5)), *[torus((0, 0, z), .034, .016) for z in (2.05, 1.30, .10)]), lo, hi, .010, 420)
    o = [(.02, 1.36), (.02, 2.02), (1.02, 1.98), (.80, 1.69), (1.02, 1.40)]; c = plate(o, 0, .020, .008); box(H, "cloth", lambda p: c(np.stack([p[:, 0], p[:, 1] - wv(p[:, 0]), p[:, 2]], -1)) * .8, lo, hi, .015, 1000); return H
def fx_horn():
    H = Hero("fx_horn", 512); lo, hi = (-.50, -1.05, -.62), (.50, 1.05, .50)
    tube = path([(0, 1.00, 0), (0, .92, 0), (0, .2, 0), (0, -.35, 0), (0, -.66, 0), (0, -.84, 0), (0, -.96, 0)], [.075, .045, .060, .092, .165, .27, .42], .05); inner = path([(0, -.40, 0), (0, -.70, 0), (0, -.88, 0), (0, -1.02, 0)], [.03, .14, .25, .42], .04)
    box(H, "gold", S(I(tube, half((0, -1, 0), .93), k=.02), inner, k=.015), lo, hi, .019, 1500); box(H, "inside", I(off(inner, .012), half((0, -1, 0), .86), half((0, 1, 0), -.45)), lo, hi, .022, 420)
    box(H, "gold", path([(0, .60, -.02), (0, .72, -.20), (0, .55, -.36), (0, .0, -.36), (0, -.18, -.20), (0, -.02, -.02)], [.045] * 6, .03), lo, hi, .016, 620); box(H, "cord", U(*[torus((0, y, 0), .075 + .01 * (y < 0), .026, axis=1) for y in (.42, .34, -.08)]), lo, hi, .013, 460); return H
# ---- 鹰隼: the falcon
def _bird(name, wings, lo, hi, step):
    H = Hero(name, 512); box(H, "hbody", U(ell((0, -.02, 0), (.155, .42, .135)), ell((0, -.40, .05), (.120, .150, .115)), k=.10), lo, hi, step, 900); box(H, "beak", path([(0, -.50, .05), (0, -.60, .035), (0, -.645, -.03)], [.050, .034, .006], .015), lo, hi, .011, 160)
    for s in (1, -1): box(H, "eye", ell((.088 * s, -.460, .088), (.030, .038, .026)), lo, hi, .010, 90)
    for i in range(5): a = np.deg2rad(-24 + 12 * i); box(H, "tail", quill((0, .34, 0), (.52 * np.sin(a), .34 + .52 * np.cos(a), -.005 * abs(i - 2)), .072, (0, 0, 1), .022), lo, hi, .014, 130)
    wings(H, lo, hi); return H
def fx_dive():
    def w(H, lo, hi):
        for s in (1, -1):
            box(H, "hwing", path([(.10 * s, -.24, .06), (.25 * s, -.10, .07), (.20 * s, .22, .05), (.09 * s, .74, .02)], [.075, .115, .085, .012], .05, ((.5 * s, 0, 1), .35)), lo, hi, .014, 420)
            box(H, "hwing", path([(.22 * s, -.04, .10), (.24 * s, .26, .08), (.17 * s, .62, .04)], [.06, .06, .010], .03, ((.5 * s, 0, 1), .35)), lo, hi, .013, 220)
    return _bird("fx_dive", w, (-.42, -.70, -.2), (.42, .95, .25), .015)
def fx_hawk():
    def w(H, lo, hi):
        for s in (1, -1):
            box(H, "hwing", path([(.06 * s, -.20, .04), (.42 * s, -.36, .12), (.86 * s, -.24, .14)], [.10, .105, .070], .05, ((0, 0, 1), .45)), lo, hi, .017, 420)
            for i in range(9): k = i / 8; x0 = .16 + .66 * k; a = np.deg2rad(np.interp(k, [0, .5, 1], [2, 14, 66])); l = np.interp(k, [0, .5, 1], [.44, .56, .74]); b = (x0 * s, -.22 - .06 * k, .06 + .07 * k); box(H, "hwing", quill(b, (b[0] + s * l * np.sin(a), b[1] + l * np.cos(a), b[2] + .02), .078, (0, 0, 1), .022), lo, hi, .015, 130)
    return _bird("fx_hawk", w, (-1.65, -.75, -.2), (1.65, .95, .3), .017)
# ---- 回响: a cat that is a loudspeaker
CAT = [(-.44, .30), (-.42, .78), (-.20, .52), (.20, .52), (.42, .78), (.44, .30), (.50, -.06), (.30, -.40), (-.30, -.40), (-.50, -.06)]
def fx_cat():
    H = Hero("fx_cat", 512); lo, hi = (-.62, -.42, -.02), (.62, .42, 1.36); box(H, "cabinet", U(rbox((0, 0, .48), (.50, .32, .44), .16), rbox((0, .0, .04), (.34, .24, .05), .03), k=.02), lo, hi, .019, 900)
    for s in (1, -1):
        box(H, "cabinet", I(cone((.30 * s, .02, .80), (.40 * s, .02, 1.22), .20, .03), half((0, -1, 0), .16), half((0, 1, 0), .16), k=.04), lo, hi, .017, 260); box(H, "neon", cone((.31 * s, -.13, .92), (.375 * s, -.13, 1.10), .070, .016), lo, hi, .013, 120)
        box(H, "neon", torus((.225 * s, -.315, .60), .150, .028, axis=1), lo, hi, .012, 460); box(H, "cone", S(cyl((.225 * s, -.300, .60), .145, .045, .02, axis=1), ell((.225 * s, -.37, .60), (.13, .07, .13)), k=.01), lo, hi, .013, 260); box(H, "neon", ell((.225 * s, -.315, .60), (.050, .035, .050)), lo, hi, .011, 100)
        box(H, "white", U(*[cone((.17 * s, -.325, .30 + dz), (.42 * s, -.300, .30 + dz * 2.6), .012, .010) for dz in (.035, 0, -.035)]), lo, hi, .009, 160)
    box(H, "neon", U(ell((0, -.33, .37), (.050, .03, .034)), path([(-.10, -.325, .27), (-.05, -.33, .235), (0, -.33, .30), (.05, -.33, .235), (.10, -.325, .27)], [.013] * 5, .005)), lo, hi, .009, 260); return H
def fx_phones():
    H = Hero("fx_phones", 256); lo, hi = (-.74, -.24, -.24), (.74, .24, 1.0); box(H, "cabinet", I(torus((0, 0, 0), .60, .050, axis=1), half((0, 0, -1), .02), k=.02), lo, hi, .017, 420)
    for s in (1, -1): box(H, "cabinet", cyl((.585 * s, 0, 0), .185, .085, .05, axis=0), lo, hi, .016, 300); box(H, "neon", torus((.670 * s, 0, 0), .115, .024, axis=0), lo, hi, .012, 300); box(H, "cabinet", cone((.30 * s, 0, .52), (.40 * s, 0, .88), .130, .022), lo, hi, .015, 200); box(H, "neon", cone((.32 * s, -.075, .60), (.375 * s, -.045, .78), .062, .014), lo, hi, .012, 110)
    return H
def fx_note(): H = Hero("fx_note", 128); lo, hi = (-.26, -.08, -.32), (.30, .08, .36); box(H, "neon", U(rot(ell((-.05, 0, -.20), (.130, .055, .092)), 1, -20, (-.05, 0, -.20)), cone((.060, 0, -.18), (.060, 0, .28), .026, .026), path([(.060, 0, .28), (.13, 0, .17), (.21, 0, .08), (.17, 0, -.04)], [.030, .046, .034, .008], .02, ((0, 1, 0), .7)), k=.02), lo, hi, .012, 420); return H
def _outline(name, w, st, tris):
    H = Hero(name, 256); lo, hi = (-.62, -.08, -.52), (.62, .08, .90); o = smooth_poly(CAT, 1); d = lambda p: np.hypot(np.abs(poly2(p[:, [0, 2]], o)), p[:, 1]) - w; box(H, "neon", d, lo, hi, st, tris); return H
def fx_catring(): return _outline("fx_catring", .036, .016, 900)
def fx_catline(): return _outline("fx_catline", .013, .0085, 700)
def fx_tape():
    H = Hero("fx_tape", 128); lo, hi = (-.32, -.06, -.26), (.32, .06, .26)
    for a, y in ((32, 0), (-32, -.018)): box(H, "tape", rot(rbox((0, y, 0), (.27, .022, .068), .012), 1, a, (0, y, 0)), lo, hi, .012, 160)
    return H
# ---- 磁轨: magnet and scrap
def fx_magnet():
    H = Hero("fx_magnet", 512); lo, hi = (-.56, -.75, -.2), (.56, .60, .2); arc = [(.33 * np.cos(a), .12 + .33 * np.sin(a), 0) for a in np.linspace(0, np.pi, 9)]; f = path([(.33, -.66, 0)] + arc + [(-.33, -.66, 0)], [.155] * 11, .02)
    g = I(f, lambda p: np.abs(p[:, 2]) - .125, half((0, -1, 0), .66), k=.04); box(H, "mag", I(g, half((0, -1, 0), .40), k=.01), lo, hi, .018, 1100); box(H, "tipm", I(off(g, .012), half((0, 1, 0), -.42), k=.012), lo, hi, .016, 420); return H
def fx_gear():
    H = Hero("fx_gear", 128); lo, hi = (-.27, -.27, -.08), (.27, .27, .08)
    def f(p): r = np.hypot(p[:, 0], p[:, 1]); a = np.arctan2(p[:, 1], p[:, 0]); R = .185 + .045 * np.clip(np.sin(a * 8) * 2.5, -1, 1); return np.maximum(np.maximum(r - R, .075 - r), np.abs(p[:, 2]) - .045 + .015 * (r > .1) * (r < .15)) * .75
    box(H, "scrap", f, lo, hi, .012, 600); return H
def fx_screw(): H = Hero("fx_screw", 128); lo, hi = (-.13, -.26, -.13), (.13, .22, .13); th = cone((0, .10, 0), (0, -.20, 0), .050, .046); box(H, "scrap", lambda p: th(p) + .010 * np.sin(p[:, 1] * 130), lo, hi, .009, 420); box(H, "scrap", crystal((0, .06, 0), (0, 1, 0), .11, .10, tip=.2, taper=0), lo, hi, .010, 120); return H
# ---- 漂移者: pixels
def _cube(name, part):                                                    # twelve triangles: there are many of them
    H = Hero(name, 64); f = rbox((0, 0, 0), (.05, .05, .05), .004); v, n, tr = [], [], []
    for ax in range(3):
        for s in (1, -1):
            a, b = np.eye(3)[(ax + 1) % 3], np.eye(3)[(ax + 2) % 3]; o = np.eye(3)[ax] * s; k = len(v); v += [.05 * (o + q * a + w * b * s) for q, w in ((-1, -1), (1, -1), (1, 1), (-1, 1))]; n += [o] * 4; tr += [(k, k + 1, k + 2), (k, k + 2, k + 3)]
    H.parts.append({"name": part, "v": np.array(v), "t": np.array(tr), "n": np.array(n), "w": {"x": np.ones(24)}, "uvk": 1.0, "m": False, "f": f}); return H
def fx_pixel(): return _cube("fx_pixel", "pix")
def fx_pixel2(): return _cube("fx_pixel2", "pix2")
# ---- 星语: stars, lines, hoops
def fx_star(): H = Hero("fx_star", 128); o = smooth_poly(star(.24, .125), 1); box(H, "gstar", lambda p: plate(o, 0, .075, .03)(p) + .20 * np.hypot(p[:, 0], p[:, 2]) - .02, (-.27, -.11, -.27), (.27, .11, .27), .014, 320); return H
def fx_thread(): H = Hero("fx_thread", 64); box(H, "thread", lambda p: np.maximum(np.hypot(p[:, 0], p[:, 2]) - .026, np.abs(p[:, 1]) - .152), (-.05, -.17, -.05), (.05, .17, .05), .012, 80); return H
def fx_hoop():
    H = Hero("fx_hoop", 256); lo, hi = (-1.12, -1.12, -.14), (1.12, 1.12, .14); box(H, "hoop", lambda p: np.maximum(np.abs(np.hypot(p[:, 0], p[:, 1]) - 1.0) - .024, np.abs(p[:, 2]) - .045) * .9, lo, hi, .024, 1100)
    for a in (0, 2.094, 4.189): box(H, "gstar", sph((1.0 * np.cos(a), 1.0 * np.sin(a), 0), .095), lo, hi, .020, 110)
    return H
# ---- 归灯: lantern, lighthouse, rope
def fx_lantern():
    H = Hero("fx_lantern", 256); lo, hi = (-.26, -.26, -.34), (.26, .26, .50); box(H, "glass", cyl((0, 0, 0), .135, .165, .05), lo, hi, .014, 260); box(H, "iron", U(cyl((0, 0, -.205), .175, .040, .02), cyl((0, 0, .175), .175, .025, .015), *[cone((.160 * np.cos(a), .160 * np.sin(a), -.19), (.160 * np.cos(a), .160 * np.sin(a), .17), .016, .016) for a in np.arange(4) * np.pi / 2 + .785]), lo, hi, .012, 720)
    box(H, "roof", lathe([(.03, .33), (.10, .27), (.205, .19), (.20, .17)], rd=.012), lo, hi, .013, 320); box(H, "iron", torus((0, 0, .395), .062, .017, axis=1), lo, hi, .010, 220); return H
def fx_tower():
    H = Hero("fx_tower", 512); lo, hi = (-.75, -.75, -.02), (.75, .75, 2.95); box(H, "tower", lathe([(.02, 1.92), (.285, 1.90), (.30, 1.40), (.36, .80), (.46, .16), (.47, .10), (.02, .10)], rd=.015), lo, hi, .026, 700)
    box(H, "rockb", U(*[lump((.44 * np.cos(a), .44 * np.sin(a), .07), (.24, .22, .17), 50 + i, 10) for i, a in enumerate(np.arange(6) * 1.047)]), lo, hi, .026, 620); box(H, "iron", U(cyl((0, 0, 1.96), .40, .045, .02), *[cone((.37 * np.cos(a), .37 * np.sin(a), 1.98), (.37 * np.cos(a), .37 * np.sin(a), 2.16), .016, .016) for a in np.arange(8) * .785], torus((0, 0, 2.16), .37, .018)), lo, hi, .017, 1100)
    box(H, "glass", cyl((0, 0, 2.20), .215, .200, .04), lo, hi, .022, 260); box(H, "iron", U(*[cone((.225 * np.cos(a), .225 * np.sin(a), 2.0), (.225 * np.cos(a), .225 * np.sin(a), 2.42), .018, .018) for a in np.arange(6) * 1.047]), lo, hi, .016, 420)
    box(H, "roof", U(lathe([(.03, 2.80), (.12, 2.68), (.33, 2.44), (.33, 2.40)], rd=.015), sph((0, 0, 2.84), .055), k=.02), lo, hi, .021, 420); box(H, "door", rbox((0, -.455, .32), (.12, .05, .20), .05), lo, hi, .018, 160); return H
def fx_cord():
    H = Hero("fx_cord", 128); L = .30
    def f(p):
        a = p[:, 1] / L * 2 * np.pi; m = np.full(len(p), 9.)
        for i in range(3): t = a + i * 2.0944; m = np.minimum(m, np.hypot(p[:, 0] - .026 * np.cos(t), p[:, 2] - .026 * np.sin(t)) * .9 - .028)
        return np.maximum(m, np.abs(p[:, 1]) - L / 2 - .006)
    box(H, "cordp", f, (-.08, -.17, -.08), (.08, .17, .08), .0085, 420); return H

#            base      light     dark      gloss glow
TINT = {"face": ("2f78e8", "8cc4ff", "173a8c", .6, .12), "rim": ("ffc23a", "fff2b0", "b86a14", .95, 0), "star": ("ffffff", "ffffff", "b8d4ff", .7, .35), "petal": ("d8102e", "f8405c", "7c0420", .3, .12), "moon": ("f01838", "ffb0a8", "8a0628", .5, .75),
    "wing": ("fff6de", "ffffff", "ffc45a", .3, .35), "wgold": ("ffc23a", "fff2b0", "d07a1c", .9, .2), "feather": ("fff6de", "ffffff", "ffd98a", .3, .42), "quill": ("ffc23a", "fff2b0", "c8781c", .8, .2), "ice": ("8fe0ff", "ffffff", "2f86e0", .9, .30),
    "stoneb": ("b08258", "f0c896", "56382c", .1, 0), "stone": ("a8784e", "e8bd86", "56382c", .1, 0), "gap": ("ffb52e", "fff0a8", "ff8a24", .2, .9), "stem": ("5a9a2c", "a8dc50", "2f6420", .2, 0), "leaf": ("6cc832", "c8f470", "2f7a28", .4, .15), "pole": ("8a5330", "c08050", "4a2a1c", .3, 0), "gold": ("ffc23a", "fff2b0", "b86a14", .95, 0), "cloth": ("f0306e", "ff8ab0", "90104a", .2, .12),
    "inside": ("b86a14", "e89a2c", "6a3a10", .5, 0), "cord": ("f0306e", "ff8ab0", "90104a", .3, .1), "hbody": ("8a5a34", "d8a468", "f0dcb0", .3, 0), "hwing": ("7a4a2c", "c88a4e", "e8c890", .3, 0), "tail": ("7a4a2c", "c88a4e", "e8c890", .3, 0), "beak": ("ffb52e", "ffe48a", "c8781c", .7, 0), "eye": ("1a1626", "1a1626", "1a1626", .9, 0), "plume": ("a06a3a", "e0ac6c", "5c3820", .3, .05),
    "cabinet": ("7a42dc", "c49aff", "3c1c86", .6, .22), "neon": ("ff5ae0", "ffc4f8", "e030d0", .4, .9), "cone": ("2a1458", "5a2ea8", "180a38", .3, 0), "white": ("ffffff", "ffffff", "d8c8ff", .3, .4), "tape": ("fff6ff", "ffffff", "f0a8f0", .3, .4), "mag": ("e83040", "ff8a80", "8a1028", .7, 0), "tipm": ("dfe6f4", "ffffff", "7a88a8", .95, 0), "scrap": ("a9b4c8", "eef4ff", "56607c", .9, 0),
    "pix": ("52ecff", "c8fbff", "18b4e8", .2, .85), "pix2": ("ee4cf0", "ffb4ff", "b020d0", .2, .85), "gstar": ("ffd64a", "fff8c8", "ffa62e", .5, .75), "thread": ("d8b8ff", "ffffff", "a878ff", .2, .95), "hoop": ("f0c04a", "fff4b8", "8a5cf0", .95, .25), "glass": ("ffe08a", "fffbe0", "ffb83a", .5, .95), "iron": ("3c4a60", "8a9cb8", "1c2438", .7, 0), "roof": ("e2483a", "ff9a7a", "8c1c24", .5, 0),
    "tower": ("fbf6e8", "ffffff", "c8d0d8", .3, 0), "rockb": ("6a7688", "a8b4c4", "3a4454", .2, 0), "door": ("7a4a2c", "b07848", "4a2a1c", .3, 0), "cordp": ("e8cc92", "fff0c8", "a07a44", .2, .1)}
def paint(name, p, n, ao):
    x, y, z = p.T; up = ss(.05, .95, n[:, 2]); dn = 1 - ss(-.8, .15, n[:, 2]); b, h, l, g0, w0 = TINT[name]; b, h, l = hexc(b), hexc(h), hexc(l)
    c = np.empty_like(p); c[:] = b; c += (h - c) * (up * .55)[:, None]; c += (l - c) * (dn * .55)[:, None]; gloss = np.full(len(p), g0); glow = np.full(len(p), w0)
    mix = lambda k, col: c.__iadd__((col - c) * np.clip(k, 0, 1)[:, None])
    if name == "face": mix(ss(.30, .10, np.abs(x)) * .0 + (np.abs(np.abs(x) - .30) < .012) * .0 + ss(.45, .0, z) * .45, l)
    elif name == "petal": mix(ss(.0, -.18, y) * .55, h); mix(ss(.02, .16, y) * .6, l)
    elif name == "moon": r = np.hypot(x, z); mix(ss(.40, .49, r) * .9, hexc("fff0e0")); mix(ss(.36, .22, r) * .5, l)
    elif name in ("wing", "feather"): d = np.hypot(x, z) if name == "wing" else y; mix((ss(.95, 1.35, d) if name == "wing" else ss(-.30, -.58, y)) * .75, hexc("ffce5a")); mix((np.sin((x + z * 1.3 if name == "wing" else y * 1.4 + np.abs(x) * 2.) * 40) > .82) * .30, l)
    elif name == "plume": mix((np.sin(y * 24 + np.abs(x) * 9) > .35) * .65, l); mix(ss(-.34, -.56, y) * .9, hexc("fff0c8"))
    elif name == "ice": s = max(1., z.max()); mix(ss(.55, 1.0, z / s) * .75, h); mix(ss(.35, .0, z / s) * .75, l); glow[:] = .18 + .30 * ss(.6, 1., z / s); f = ss(-.2, .7, n[:, 0] * .6 - n[:, 1] * .5); mix(f * .30, h)
    elif name in ("stone", "stoneb"): k = noise3(p, A_(3.2, 3.2, 3.2), 8); mix(ss(.60, .72, k) * .35, l); mix(ss(.35, .85, n[:, 2]) * ss(.42, .56, noise3(p, A_(5., 5., 5.), 2)) * (1.0 if name == "stone" else ss(-.05, .15, y) * ss(1.7, 1.9, z)), hexc("7cb83c")); q = np.abs(noise3(p, A_(2.6, 2.6, 2.6), 13) - .5); w = 1 - ss(.010, .026, q); mix(w * .9, hexc("ffc860")); glow[:] = w * .8
    elif name == "leaf": mix(ss(.02, .0, np.abs(z - z.mean())) * .0, h)
    elif name == "pole": mix((np.sin(z * 26 + np.arctan2(y, x)) > .5) * .35, l)
    elif name == "cloth":
        e = np.minimum(z - 1.36, 2.02 - z); mix(ss(.075, .060, e) * ss(.020, .030, e), hexc("ffd65a")); q = poly2(np.stack([x, z], -1), star(.21, .085, 5, (.40, 1.69))); mix(ss(.008, -.008, q), hexc("fff6d8")); mix(ss(-.02, .08, y) * .25, l)
    elif name in ("hwing", "tail"): mix((np.sin((np.abs(x) * .5 + y) * 34) > .45) * .45, hexc("4a2a1c")); mix(ss(.55, 1.4, np.abs(x)) * .45 if name == "hwing" else ss(.72, .86, y) * .8, hexc("ffe9b8"))
    elif name == "hbody": mix(ss(-.26, -.36, y) * .92, hexc("fff4dc")); mix(ss(.02, -.05, z) * .5, hexc("f0dcb0"))
    elif name == "mag": mix(ss(-.01, .01, x), hexc("2f6cf0")); mix(ss(-.01, .01, x) * up * .5, hexc("8cc0ff"))
    elif name == "scrap": k = noise3(p, A_(16., 16., 16.), 3); mix(ss(.62, .74, k) * .6, hexc("c9672a"))
    elif name == "hoop": a = np.arctan2(y, x); mix((np.sin(a * 36) > .72) * .8, hexc("5a34b8"))
    elif name == "tower": k = np.floor(z / .36) % 2 == 1; c[k] = hexc("1fae86"); mix(k * up * .4, hexc("8af0c8")); mix(ss(.2, -.6, n[:, 1] * -1) * .18, hexc("6a88a0"))
    elif name == "glass": mix(ss(.12, .0, np.abs(z - z.mean())) * .6, h)
    return np.clip(c, 0, 1), gloss, glow
