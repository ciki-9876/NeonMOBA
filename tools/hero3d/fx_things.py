"""The things the skills are made of (docs/design/技能标志设计.md): every hero has one, and all his skills use it.
   python build.py --props=fx_whale,fx_fish,...   Metres. What flies looks along -y; what stands has its foot at z = 0."""
import numpy as np
from sdf import *
from kit import Hero, ss, noise3, hexc
from common import icicle
STEEL, STEEL2, STEEL3, BLUE, BLUE2, NAVY, YEL, YEL2, YEL3 = hexc("a9b8cf"), hexc("f0f5ff"), hexc("5d6d8c"), hexc("1f62b8"), hexc("5fa4ea"), hexc("16264e"), hexc("ffd02a"), hexc("fff3a0"), hexc("e08a1e")
SEA, SEA2, SEA3, FOAM = hexc("2fb8e0"), hexc("a8fbf6"), hexc("1766b4"), hexc("f2fffc")
IRON, IRON2, IRON3, RUST, RUST2 = hexc("6f7a90"), hexc("c4cee0"), hexc("333a50"), hexc("c9672a"), hexc("f0a25c")
ORA, ORA2, INK, HOT, HOT2, ROCK, ROCK2, RED, RED2, RED3, BRASS = hexc("ff8a2e"), hexc("ffc484"), hexc("1a1626"), hexc("ff8a24"), hexc("fff0a8"), hexc("5c3440"), hexc("a8685a"), hexc("d92436"), hexc("ff7a72"), hexc("7a0f26"), hexc("ffc64a")

def fx_whale():
    H = Hero("fx_whale", 512); lo, hi = (-1.5, -1.6, -.75), (1.5, 1.75, .95)
    spine = path([(0, -1.02, .02), (0, -.45, .06), (0, .25, .02), (0, .85, .10), (0, 1.30, .30)], [.40, .58, .50, .27, .10], .05)
    body = U(spine, ell((0, -.78, -.06), (.50, .56, .42)), k=.18)
    groove = lambda p: .020 * np.maximum(np.sin(p[:, 0] * 34), 0) * (1 - ss(-.24, -.10, p[:, 2])) * (1 - ss(.10, .45, p[:, 1]))
    mouth = lambda p: np.abs(p[:, 2] + .10 + .16 * np.clip(p[:, 1] + .95, -1, 1) ** 2 * np.sign(p[:, 1] + .95) - .05) - .014
    H.add("body", S(lambda p: body(p) + groove(p), lambda p: np.maximum(mouth(p), np.maximum(p[:, 1] + .42, .30 - np.linalg.norm(p - np.array([0, -.8, 0]), axis=1))), k=.02), lo, hi, "x", .030, 3000)
    fl = lambda s: U(path([(0, 1.24, .28), (.32 * s, 1.40, .44), (.74 * s, 1.52, .62)], [.10, .17, .03], .03, ((0, .35, 1), .26)))
    H.add("fin", U(fl(1), fl(-1), k=.05), lo, hi, "x", .022, 900)
    for s in (1, -1): H.add("fin", path([(.44 * s, -.42, -.14), (.86 * s, -.14, -.30), (1.16 * s, .26, -.36)], [.13, .20, .03], .03, ((.25 * s, 0, 1), .26)), lo, hi, "x", .024, 520)
    H.add("fin", path([(0, .38, .42), (0, .58, .62), (0, .80, .64)], [.12, .09, .02], .03, ((1, 0, 0), .35)), lo, hi, "x", .022, 260)
    for s in (1, -1):
        H.add("eye", ell((.560 * s, -.70, .110), (.060, .085, .095)), lo, hi, "x", .013, 160); H.add("glint", ell((.608 * s, -.735, .145), (.022, .028, .030)), lo, hi, "x", .008, 60)
    H.add("spout", U(*[path([(0, -.42, .60), (.10 * c, -.42 + .10 * d, .84), (.26 * c, -.42 + .26 * d, .80)], [.050, .046, .018], .02) for c, d in ((1, 0), (-.5, .87), (-.5, -.87))], k=.03), lo, hi, "x", .018, 520)
    return H
def fx_fish():
    H = Hero("fx_fish", 256); lo, hi = (-.2, -.34, -.24), (.2, .36, .26)
    H.add("body", U(ell((0, -.05, 0), (.085, .200, .120)), cone((0, .06, 0), (0, .20, 0), .062, .026), k=.05), lo, hi, "x", .012, 520)
    H.add("fin", U(path([(0, .17, 0), (0, .25, .07), (0, .31, .155)], [.030, .050, .008], .01, ((1, 0, 0), .4)), path([(0, .17, 0), (0, .25, -.06), (0, .30, -.125)], [.030, .046, .008], .01, ((1, 0, 0), .4)), k=.02), lo, hi, "x", .010, 260)
    H.add("fin", path([(0, -.08, .10), (0, .01, .19), (0, .09, .185)], [.040, .040, .008], .01, ((1, 0, 0), .4)), lo, hi, "x", .010, 160)
    for s in (1, -1): H.add("fin", path([(.07 * s, -.05, -.02), (.135 * s, .02, -.05), (.17 * s, .08, -.06)], [.025, .034, .006], .01, ((0, .2, 1), .4)), lo, hi, "x", .010, 120); H.add("eye", ell((.066 * s, -.155, .030), (.016, .024, .026)), lo, hi, "x", .007, 60)
    return H
def fx_gate():
    H = Hero("fx_gate", 512); lo, hi = (-.60, -.2, -.03), (.60, .2, 1.24)
    pn = rbox((0, 0, .590), (.400, .040, .445), .01); H.add("panel", lambda p: pn(p) + .013 * np.cos(p[:, 2] * 40), lo, hi, "x", .014, 1100)
    H.add("frame", S(U(rbox((0, 0, .580), (.500, .078, .560), .045), rbox((0, 0, 1.140), (.540, .105, .055), .03), k=.01), rbox((0, 0, .590), (.395, .3, .440), .03), k=.01), lo, hi, "x", .013, 1700)
    for s in (1, -1):
        H.add("bar", U(*[rbox((0, .062 * s, z), (.490, .036, .040), .02) for z in (.270, .575, .880)]), lo, hi, "x", .012, 620); H.add("lamp", rbox((0, .108 * s, .575), (.030, .012, .400), .012), lo, hi, "x", .009, 220)
        H.add("bolt", U(*[ell((x, .086 * s, z), (.030, .022, .030)) for x in (-.45, .45) for z in (.08, .425, .73, 1.08)]), lo, hi, "x", .010, 420)
    return H
def fx_duck():
    H = Hero("fx_duck", 256); lo, hi = (-.3, -.42, -.02), (.3, .36, .56)
    H.add("dbody", U(I(ell((0, .02, .150), (.200, .255, .155)), half((0, 0, -1), -.004), k=.02), path([(0, .16, .19), (0, .26, .24), (0, .315, .335)], [.10, .062, .012], .02), ell((0, -.105, .365), (.135, .138, .130)), k=.045), lo, hi, "x", .0125, 1100)
    for s in (1, -1): H.add("wing", U(ell((.175 * s, .045, .175), (.050, .130, .080)), k=0), lo, hi, "x", .0115, 200); H.add("eye", ell((.082 * s, -.208, .405), (.020, .018, .026)), lo, hi, "x", .007, 70)
    H.add("bill", U(ell((0, -.245, .350), (.072, .075, .026)), ell((0, -.225, .328), (.056, .060, .020)), k=.008), lo, hi, "x", .009, 260)
    H.add("dbody", path([(0, -.09, .48), (0, -.06, .53), (.01, -.02, .545)], [.026, .020, .006], .01), lo, hi, "x", .008, 90)
    return H
def fx_anchor():
    H = Hero("fx_anchor", 512); lo, hi = (-.80, -.35, -.05), (.80, .35, 1.86)
    H.add("iron", U(cone((0, 0, .16), (0, 0, 1.42), .095, .078), cyl((0, 0, 1.47), .115, .055, .03), k=.03), lo, hi, "x", .015, 620)
    H.add("arm", path([(-.62, 0, .56), (-.47, 0, .26), (-.20, 0, .10), (0, 0, .06), (.20, 0, .10), (.47, 0, .26), (.62, 0, .56)], [.050, .085, .110, .125, .110, .085, .050], .03), lo, hi, "x", .015, 900)
    for s in (1, -1): H.add("fluke", rot(plate([(0, .20), (.155, -.10), (.05, -.05), (-.05, -.05), (-.155, -.10)], 0, .045, .02, .02), 1, 26 * s) if False else mv(rot(rot(plate([(0, .22), (.165, -.10), (0, -.03), (-.165, -.10)], 0, .050, .022), 2, 90), 1, 28 * s), (.60 * s, 0, .56)), lo, hi, "x", .013, 260)
    H.add("stock", U(cone((-.44, 0, 1.24), (.44, 0, 1.24), .058, .058), sph((.46, 0, 1.24), .088), sph((-.46, 0, 1.24), .088), k=.02), lo, hi, "x", .013, 520)
    H.add("ring", torus((0, 0, 1.660), .135, .036, axis=1), lo, hi, "x", .012, 520)
    return H
def fx_link():
    H = Hero("fx_link", 128); f = lambda p: np.hypot(np.hypot(np.maximum(np.abs(p[:, 1]) - .055, 0), p[:, 0]) - .060, p[:, 2]) - .024
    H.add("iron", f, (-.1, -.16, -.04), (.1, .16, .04), "x", .009, 900); return H
def lump(c, h, seed, n=20):
    r = np.random.default_rng(seed); d = r.normal(size=(n, 3)); d /= np.linalg.norm(d, axis=1)[:, None]; w = np.linalg.norm(d * np.asarray(h), axis=1) * r.uniform(.70, .98, n); c = np.asarray(c, float)
    def f(p):
        q = p - c; m = np.full(len(q), -9.)
        for i in range(n): m = np.maximum(m, q @ d[i] - w[i])
        return np.maximum(m, np.linalg.norm(q / np.asarray(h), axis=1) * min(h) - min(h) * 1.12) + .02 * (noise3(p, np.array([7., 7., 7.]), 3) - .5)
    return f
def fx_rock(): H = Hero("fx_rock", 512); H.add("rock", lump((0, 0, 0), (.50, .56, .46), 5, 15), (-.6, -.6, -.6), (.6, .6, .6), "x", .020, 1700); return H
def fx_chunk(): H = Hero("fx_chunk", 128); H.add("rock", lump((0, 0, 0), (.13, .15, .12), 9, 12), (-.2, -.2, -.2), (.2, .2, .2), "x", .012, 260); return H
def fx_rope():                                                           # one full turn of three strands on .30 m: pieces fit end to end
    H = Hero("fx_rope", 128); L = .30
    def f(p):
        a = p[:, 1] / L * 2 * np.pi; m = np.full(len(p), 9.)
        for i in range(3): t = a + i * 2.0944; m = np.minimum(m, np.hypot(p[:, 0] - .034 * np.cos(t), p[:, 2] - .034 * np.sin(t)) * .9 - .034)
        return np.maximum(m, np.abs(p[:, 1]) - L / 2 - .006)
    H.add("rope", f, (-.09, -.17, -.09), (.09, .17, .09), "x", .0085, 700); return H
def fx_hydrant():
    H = Hero("fx_hydrant", 256); lo, hi = (-.34, -.34, -.02), (.34, .34, .86)
    H.add("red", U(cyl((0, 0, .045), .205, .045, .02), cyl((0, 0, .32), .135, .24, .02), cyl((0, 0, .555), .170, .030, .015), I(ell((0, 0, .575), (.145, .145, .165)), half((0, 0, -1), -.57), k=.01), k=.015), lo, hi, "x", .013, 900)
    H.add("brass", U(cyl((0, 0, .755), .042, .035, .012), *[cyl((x, y, .385), .078, .040, .015, axis=ax) for x, y, ax in ((.165, 0, 0), (-.165, 0, 0), (0, -.165, 1))], *[cyl((x, y, .385), .036, .040, .010, axis=ax) for x, y, ax in ((.220, 0, 0), (-.220, 0, 0), (0, -.220, 1))], k=.006), lo, hi, "x", .011, 900)
    H.add("band", U(torus((0, 0, .200), .140, .018), torus((0, 0, .100), .150, .016)), lo, hi, "x", .010, 460)
    return H
def fx_pike():                                                           # a fireman's hook, flies head first
    H = Hero("fx_pike", 256); lo, hi = (-.34, -1.05, -.12), (.34, 1.0, .12)
    H.add("wood", lambda p: cone((0, .92, 0), (0, -.45, 0), .042, .042)(p) + .003 * np.sin(p[:, 1] * 30), lo, hi, "x", .012, 520)
    H.add("steel", U(cone((0, -.36, 0), (0, -.60, 0), .060, .050), cone((0, -.58, 0), (0, -1.02, 0), .055, .004), path([(0, -.54, 0), (.17, -.58, 0), (.24, -.44, 0), (.21, -.30, 0)], [.045, .044, .034, .006], .02), path([(0, -.54, 0), (-.15, -.62, 0), (-.22, -.78, 0)], [.045, .038, .006], .02), k=.02), lo, hi, "x", .012, 760)
    H.add("band", U(*[torus((0, y, 0), .048, .016, axis=1) for y in (-.33, -.10, .88)]), lo, hi, "x", .010, 460)
    return H

def paint(name, p, n, ao):
    c = np.empty_like(p); gloss = np.zeros(len(p)); glow = np.zeros(len(p)); x, y, z = p.T; up = ss(.1, .95, n[:, 2]); dn = 1 - ss(-.7, .1, n[:, 2]); big = np.abs(p).max() > .5
    if name in ("eye",): c[:] = INK; gloss[:] = .9
    elif name == "glint": c[:] = 1; glow[:] = .5
    elif name in ("body", "fin", "spout"):          # water beasts
        c[:] = SEA; c += (SEA3 - c) * (up * .62)[:, None]; k = 1 - ss(-.75, -.05, n[:, 2]); c += (FOAM - c) * (k * .85)[:, None]; f = 6. if big else 22.
        w = np.sin(y * f * 1.7 + 2.2 * np.sin(x * f + z * f * 1.3)); k = ss(.72, .92, w) * (name == "body"); c += (SEA2 - c) * (k * .80)[:, None]                         # light running over it
        if name == "fin": k = ss(.45, 1., np.abs(x) / 1.16 if big else 0 * x) + ss(1.25, 1.5, y) * big; c += (SEA2 - c) * np.clip(k, 0, 1)[:, None] * .7
        if name == "spout": c[:] = FOAM
        gloss[:] = .8; glow[:] = .30 if big else .55
    elif name in ("dbody", "wing"): c[:] = YEL; c += (YEL2 - c) * (up * .55)[:, None]; c += (YEL3 - c) * (dn * .55)[:, None]; gloss[:] = .75
    elif name == "bill": c[:] = ORA; c += (ORA2 - c) * (up * .5)[:, None]; gloss[:] = .6
    elif name in ("panel", "frame", "cap", "bolt"):
        c[:] = {"frame": STEEL3 * 1.25, "cap": STEEL3 * 1.25}.get(name, STEEL); c += (STEEL2 - c) * (up * .6)[:, None]; gloss[:] = .6
        if name == "panel": c += (STEEL3 - c) * (ss(.55, .8, noise3(p, np.array([9., 9., 9.]), 7)) * .30)[:, None]
        if name in ("panel", "frame"): k = z < .150; s_ = ((x * 5 + z * 5) % 1) > .5; c = np.where(k[:, None], np.where(s_[:, None], YEL, NAVY), c)
    elif name == "bar": c[:] = BLUE; c += (BLUE2 - c) * (up * .7)[:, None]; gloss[:] = .6
    elif name == "lamp": c[:] = hexc("7ff4ff"); glow[:] = .9
    elif name in ("iron", "arm", "ring", "stock", "fluke"):
        c[:] = IRON if name not in ("stock", "fluke") else RUST; hi = IRON2 if name not in ("stock", "fluke") else RUST2; c += (hi - c) * (up * .65)[:, None]; c += (IRON3 - c) * (dn * .5)[:, None]
        k = ss(.56, .70, noise3(p, np.array([7., 7., 7.]), 5) * .6 + noise3(p, np.array([22., 22., 22.]), 6) * .4); c += ((RUST if name not in ("stock", "fluke") else IRON3) - c) * (k * .75)[:, None]; gloss[:] = .7 * (1 - k)
    elif name == "rock":
        s = .5 if big else .13; q = p / s; c[:] = ROCK; c += (ROCK2 - c) * (up * .65)[:, None]; a = noise3(q, np.array([2.4, 2.4, 2.4]), 21) + .25 * noise3(q, np.array([7., 7., 7.]), 22) - .125; d = np.abs(a - .5)
        w = 1 - ss(.018, .040, d); e = 1 - ss(.040, .090, d); c += (hexc("e2431c") - c) * (e * .8)[:, None]; c += (HOT2 - c) * w[:, None]; f = 1 - ss(-1.05, -.55, q[:, 1] + .3 * (noise3(q, np.array([4., 4., 4.]), 9) - .5)); c += (HOT - c) * (f * .9)[:, None]; glow[:] = np.clip(w + e * .5 + f * .9, 0, 1)
    elif name == "rope": q = np.arctan2(z, x) - y / .30 * 2 * np.pi; k = ((q * 3 / (2 * np.pi)) % 1); c[:] = HOT; c += (HOT2 - c) * (np.exp(-((k - .5) / .16) ** 2))[:, None]; c += (hexc("c42a18") - c) * (np.exp(-((np.minimum(k, 1 - k)) / .13) ** 2))[:, None]; glow[:] = .85
    elif name == "red": c[:] = RED; c += (RED2 - c) * (up * .55)[:, None]; c += (RED3 - c) * (dn * .5)[:, None]; gloss[:] = .6
    elif name in ("brass", "band"): c[:] = BRASS; c += (hexc("fff0b0") - c) * (up * .5)[:, None]; gloss[:] = .9
    elif name == "wood": c[:] = hexc("8a5330"); c *= (.85 + .25 * noise3(p, np.array([30., 6., 30.]), 4))[:, None]
    elif name == "steel": c[:] = STEEL; c += (STEEL2 - c) * (up * .7)[:, None]; k = 1 - ss(-1.0, -.62, y); c += (HOT - c) * (k * .85)[:, None]; glow[:] = .8 * k; gloss[:] = .8
    return np.clip(c, 0, 1), gloss, glow
