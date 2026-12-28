"""霜铠：冰封的重甲骑士。白甲、长出冰角的头盔、毛领，手里一柄冰块做的大锤。"""
import numpy as np
from sdf import *
from kit import Hero, ss, noise3, hexc
from aegis import limb, chain_w, star
from common import *
PLATE, PLATE2, NAVY, DEEP, ICE, ICE2, FUR, FUR2, SILV = hexc("7fa3da"), hexc("e6f1ff"), hexc("26386e"), hexc("2f5fae"), hexc("58c8f6"), hexc("e8fbff"), hexc("f3f1ee"), hexc("b9bfd8"), hexc("8497c2")
DOME = U(ell((0, 0.0, 1.78), (0.500, 0.500, 0.500)), rbox((0, 0, 1.52), (0.470, 0.470, 0.26), 0.22), k=0.12)

def fluff(ring, n, r, k=.045, seed=3):
    """a thick band of fur: tufts round an ellipse. ring = (rx, ry, z)"""
    g = np.random.default_rng(seed); S_ = []
    for i in range(n):
        a = 2 * np.pi * i / n; q = r * g.uniform(.86, 1.14); c = np.array([ring[0] * np.cos(a), ring[1] * np.sin(a), ring[2] + g.uniform(-.015, .015)]); o = np.array([np.cos(a), np.sin(a), 0])
        S_ += [sph(c, q), cone(c + o * q * .3, c + o * q * 1.15 + (0, 0, -q * .95), q * .62, .008)]
    return U(*S_, k=k)

def build():
    H = Hero("frost")
    H.bones = [("cape1", (0, 0.27, 1.12), (0, 0.34, 0.86), "chest"), ("cape2", (0, 0.34, 0.86), (0, 0.40, 0.58), "cape1"), ("cape3", (0, 0.40, 0.58), (0, 0.45, 0.30), "cape2")]
    H.add("under", U(ell((0, 0, 0.72), (0.30, 0.245, 0.24)), ell((0, 0, 0.55), (0.30, 0.25, 0.16)), k=0.10), (-.36, -.3, .35), (.36, .3, 1.0), body_w, 0.016, 700)
    # ---- the breastplate: two slabs that meet in a keel, open at the belly
    ch = U(rbox((0, 0, 1.00), (0.420, 0.315, 0.235), 0.19), ell((0, -0.10, 0.98), (0.34, 0.27, 0.21)), k=0.10)
    ch = S(ch, rbox((0, 0, 0.64), (0.6, 0.6, 0.10), 0.02), k=0.05)
    keel = lambda p: ch(p) - 0.040 * np.clip(1 - np.abs(p[:, 0]) / 0.22, 0, 1) * ss(0.02, 0.22, -p[:, 1])
    H.add("chest", keel, (-.47, -.45, .66), (.47, .37, 1.26), body_w, 0.013, 1900)
    H.add("chest_rim", I(shell(off(keel, 0.008), 0.022), rbox((0, 0, 0.768), (0.6, 0.6, 0.030), 0.01), k=0.02), (-.49, -.47, .70), (.49, .4, .84), body_w, 0.010, 900)
    H.add("gem", icicle((0, -.355, .86), (0, -.375, 1.17), .070, 6), (-.12, -.47, .82), (.12, -.27, 1.2), "chest", .009, 260)
    H.add("socket", mv(plate(smooth_poly([(0, .20), (.115, .06), (.085, -.12), (0, -.20), (-.085, -.12), (-.115, .06)], 1), -0.368, 0.026, 0.012), (0, 0, 1.00)), (-.18, -.45, .76), (.18, -.30, 1.24), "chest", 0.009, 420)
    H.add("belt", torus((0, 0, 0.60), 0.285, 0.050, sq=(1.08, 0.94)), (-.42, -.42, .5), (.42, .42, .7), "hips", 0.012, 700)
    H.add("skirt_fur", fluff((.315, .270, .520), 15, .070, .04, 8), (-.50, -.46, .34), (.50, .46, .64), "hips", 0.0125, 1900)
    # the tabard: front and back, a snowflake on it
    for s in (-1, 1):
        tb = lambda p, s=s: np.maximum(np.maximum(np.abs(p[:, 1] - s * (.300 + .14 * (.56 - p[:, 2]))) - .015, np.abs(p[:, 0]) - (.125 + .02 * (.56 - p[:, 2]))), np.maximum(p[:, 2] - .58, .150 + .55 * np.abs(np.abs(p[:, 0]) - .0) * .9 - p[:, 2])) * .85
        H.add("tabard", tb, (-.2, min(s * .22, s * .42), .10), (.2, max(s * .22, s * .42), .62), lambda v: {"hips": ss(.25, .55, v[:, 2]), "upperleg.l": (1 - ss(.25, .55, v[:, 2])) * ss(-.12, .12, v[:, 0]), "upperleg.r": (1 - ss(.25, .55, v[:, 2])) * (1 - ss(-.12, .12, v[:, 0]))}, .010, 460)
    # ---- legs
    H.add("thigh", cone((0.171, 0, 0.52), (0.171, 0, 0.22), 0.125, 0.10), (0, -.2, .1), (.36, .2, .68), limb("lowerleg.l", "upperleg.l", 0.24, 0.34, 2), 0.014, 360, True)
    H.add("greave", lathe([(0.140, 0.33), (0.160, 0.29), (0.140, 0.20), (0.138, 0.10)], (0.171, 0.0, 0), rd=0.012), (-.02, -.22, .05), (.38, .22, .40), "lowerleg.l", 0.011, 600, True)
    H.add("knee", icicle((.171, -.145, .20), (.171, -.205, .44), .070, 5, .3), (.05, -.30, .16), (.30, -.08, .48), "lowerleg.l", .009, 200, True)
    bt = U(ell((0.171, -0.140, 0.085), (0.155, 0.205, 0.115)), ell((0.171, 0.02, 0.10), (0.145, 0.150, 0.125)), k=0.06)
    H.add("boot", I(bt, half((0, 0, -1), -0.004), k=0.03), (0, -.38, -.02), (.36, .2, .25), foot_w, 0.012, 760, True)
    H.add("toecap", I(shell(off(bt, 0.004), 0.018), half((0, 1, 0), -0.185), k=0.015), (0, -.40, -.02), (.36, -.15, .25), "toes.l", 0.010, 420, True)
    # ---- arms: huge shoulders with ice growing out of them
    H.add("sleeve", U(cone((0.24, 0, 1.107), (0.46, 0.01, 1.107), 0.125, 0.105), cone((0.46, 0.01, 1.107), (0.62, 0, 1.107), 0.105, 0.10), k=0.03), (.1, -.2, .9), (.75, .2, 1.3), limb("upperarm.l", "lowerarm.l", 0.38, 0.52), 0.013, 520, True)
    pa = S(ell((0.42, 0, 1.175), (0.300, 0.300, 0.250)), rbox((0.40, 0, 0.92), (0.6, 0.6, 0.170), 0.03), rbox((0.02, 0, 1.0), (0.13, 0.6, 0.6), 0.05), k=0.05)
    H.add("pauldron", pa, (.08, -.34, 1.02), (.76, .34, 1.46), "upperarm.l", 0.013, 900, True)
    H.add("pauldron_rim", I(shell(off(pa, 0.010), 0.026), rbox((0.47, 0, 1.122), (0.6, 0.6, 0.034), 0.012), k=0.02), (.08, -.37, 1.03), (.80, .37, 1.20), "upperarm.l", 0.010, 700, True)
    sp = [((.44, .02, 1.36), (.60, .06, 1.80), .088), ((.32, -.10, 1.36), (.36, -.20, 1.62), .062), ((.56, -.10, 1.30), (.76, -.20, 1.52), .062), ((.52, .16, 1.32), (.68, .30, 1.60), .066), ((.34, .14, 1.36), (.38, .26, 1.60), .052)]
    H.add("ice", U(*[icicle(a, b, r, 5, i) for i, (a, b, r) in enumerate(sp)]), (.22, -.32, 1.24), (.84, .40, 1.86), "upperarm.l", 0.0115, 900, True)
    ga = lathe([(0.170, 0.115), (0.190, 0.080), (0.155, -0.02), (0.132, -0.11), (0.124, -0.12)], rd=0.010); wr = lambda f: (lambda p: f(np.stack([p[:, 1], p[:, 2] - 1.107, -(p[:, 0] - 0.645)], -1)))
    H.add("gauntlet", wr(ga), (.48, -.24, .88), (.80, .24, 1.34), "lowerarm.l", 0.011, 760, True)
    H.add("gaunt_rim", wr(torus((0, 0, 0.098), 0.180, 0.022)), (.49, -.24, .88), (.60, .24, 1.34), "lowerarm.l", 0.009, 520, True)
    H.add("ice", U(icicle((.60, .10, 1.24), (.46, .20, 1.44), .050, 5), icicle((.68, .12, 1.22), (.60, .24, 1.36), .038, 5)), (.38, .02, 1.14), (.78, .30, 1.50), "lowerarm.l", .010, 260, True)
    hand = U(rbox((0.845, 0.0, 1.095), (0.108, 0.124, 0.108), 0.075), cone((0.80, -0.10, 1.06), (0.90, -0.148, 1.035), 0.050, 0.046), k=0.03)
    H.add("hand", lambda p: hand(p) + 0.012 * np.exp(-((np.abs(np.abs(p[:, 1] - 0.01) - 0.035)) / 0.010) ** 2) * ss(0.86, 0.92, p[:, 0]), (.70, -.23, .94), (.99, .17, 1.24), "hand.l", 0.010, 700, True)
    # ---- the fur mantle
    H.add("mantle", U(fluff((.335, .285, 1.235), 17, .100, .05, 3), torus((0, 0, 1.24), .26, .10, sq=(1.1, 1.0)), k=.04), (-.60, -.54, 1.02), (.60, .54, 1.42), "chest", .0135, 3200)
    # ---- helmet: a smooth dome, a slit in the shape of a T, horns of ice
    dome = S(DOME, rbox((0, 0, 1.13), (1, 1, 0.13), 0.02), k=0.06)
    dome2 = lambda p: dome(p) - .030 * np.clip(1 - np.abs(p[:, 0]) / .20, 0, 1) * ss(.05, .30, -p[:, 1]) * ss(1.95, 1.60, p[:, 2]) if False else dome(p) - .030 * np.clip(1 - np.abs(p[:, 0]) / .20, 0, 1) * ss(.05, .30, -p[:, 1])
    cave = U(rbox((0, -0.50, 1.665), (0.320, 0.20, 0.086), 0.050), rbox((0, -0.50, 1.43), (0.045, 0.20, 0.21), 0.035), k=0.03)
    H.add("helm", S(dome2, cave, k=0.030), (-.54, -.58, 1.22), (.54, .54, 2.32), "head", 0.014, 3200, uvk=1.15)
    H.add("void", off(dome, -0.075), (-.5, -.5, 1.3), (.5, .1, 2.0), "head", 0.022, 420, uvk=0.5)
    cap = I(shell(off(dome2, 0.012), 0.032), lambda p: 1.800 - .10 * np.clip(1 - np.abs(p[:, 0]) / .16, 0, 1) * (p[:, 1] < 0) - p[:, 2], lambda p: p[:, 2] - 1.885 - .22 * np.clip(1 - np.abs(p[:, 0]) / .13, 0, 1) * (p[:, 1] < 0), k=.012)
    H.add("crown", cap, (-.58, -.62, 1.66), (.58, .58, 2.16), "head", .0105, 1500)
    H.add("collar", I(shell(off(dome, 0.010), 0.032), rbox((0, 0, 1.315), (1, 1, 0.038), 0.015), k=0.02), (-.58, -.58, 1.24), (.58, .58, 1.40), "head", 0.012, 900)
    H.add("ice", icicle((0, -.30, 2.10), (0, -.14, 2.78), .115, 6), (-.16, -.46, 2.0), (.16, 0, 2.84), "head", .011, 420)
    H.add("ice", U(icicle((-.13, -.22, 2.16), (-.22, -.10, 2.52), .070, 5), icicle((.13, -.22, 2.16), (.22, -.10, 2.52), .070, 5)), (-.32, -.34, 2.04), (.32, 0, 2.58), "head", .011, 420)
    horn = path([(.44, .02, 1.88), (.63, .02, 1.96), (.76, .01, 2.16), (.76, -.03, 2.42), (.68, -.08, 2.60)], [.115, .105, .085, .052, .006], .03)
    H.add("horn", lambda p: horn(p) + .006 * np.sin(p[:, 2] * 44 + p[:, 0] * 20), (.30, -.22, 1.74), (.92, .18, 2.66), "head", .0125, 900, True)
    H.add("hinge", cyl((0.500, 0.02, 1.88), 0.135, 0.040, 0.018, 0), (.40, -.16, 1.70), (.60, .2, 2.06), "head", 0.010, 360, True)
    # ---- a torn cape, the hem frozen into icicles
    def cape(p):
        z = p[:, 2]; t = np.clip((1.16 - z) / 0.92, 0, 1); wid = 0.30 + 0.20 * t
        y0 = 0.290 + 0.20 * t + 0.030 * np.cos(p[:, 0] * 17) * (0.25 + t) + 0.16 * (p[:, 0] ** 2) * (1 - 1.6 * t)
        d = np.maximum(np.abs(p[:, 1] - y0) - 0.019, np.abs(p[:, 0]) - wid); hem = 0.20 + 0.26 * np.abs(((p[:, 0] / .165 + .5) % 1) - .5)
        return np.maximum(np.maximum(d, hem - z), z - 1.17) * 0.6
    H.add("cape", cape, (-.56, .16, .16), (.56, .66, 1.2), chain_w(["cape3", "cape2", "cape1"], [0.42, 0.72, 0.98]), 0.0125, 1900)
    # ---- the hammer: a block of ice in a silver cage
    b0, b1 = G + (-.62, -1.62, -.40), G + (.62, .72, .40); W = lambda f: (lambda p: f(loc(p)))
    H.add("hm_pole", W(cone((0, 0, -.62), (0, 0, .92), .042, .048)), G + (-.1, -1.0, -.1), G + (.1, .72, .1), "handslot.r", .0105, 420)
    H.add("hm_band", W(U(cyl((0, 0, .20), .064, .030, .012), cyl((0, 0, -.22), .060, .026, .012), ell((0, 0, -.66), (.072, .072, .062)), cyl((0, 0, .78), .080, .055, .016), k=.01)), G + (-.14, -.9, -.14), G + (.14, .78, .14), "handslot.r", .0095, 640)
    blk = I(rbox((0, 0, 1.13), (.30, .215, .235), .012), rot(rbox((0, 0, 1.13), (.285, .285, .285), .01), 2, 45), rot(rbox((0, 0, 1.13), (.335, .5, .335), .01), 1, 45, (0, 0, 1.13)), k=.004)
    H.add("ice", W(U(blk, icicle((.20, 0, 1.13), (.60, .02, 1.17), .165, 6), icicle((-.20, 0, 1.13), (-.52, 0, 1.10), .150, 6, .4), icicle((.03, 0, 1.28), (.05, 0, 1.60), .110, 5), icicle((.15, .09, 1.24), (.27, .19, 1.45), .070, 5), icicle((-.13, -.07, 1.26), (-.24, -.16, 1.44), .066, 5))), b0, b1, "handslot.r", .0125, 1700, uvk=1.2)
    H.add("hm_cage", W(U(rbox((.155, 0, 1.13), (.030, .236, .256), .014), rbox((-.155, 0, 1.13), (.030, .236, .256), .014), k=0)), b0, b1, "handslot.r", .0115, 900)
    return H

GLOSS = {"chest": .8, "helm": .85, "pauldron": .85, "gauntlet": .8, "greave": .7, "toecap": .8, "hand": .3, "ice": .9, "gem": 1.0, "horn": .8, "knee": .9}
SILVER = ("chest_rim", "belt", "socket", "pauldron_rim", "gaunt_rim", "crown", "collar", "hinge", "hm_band", "hm_cage")
LEG = ("boot", "greave", "thigh", "toecap", "tabard")

def paint(name, p, n, ao):
    c = np.empty_like(p); gloss = np.full(len(p), GLOSS.get(name, 0.0)); glow = np.zeros(len(p)); x, y, z = p.T
    if name in SILVER: c[:] = SILV; c += (hexc("dfeaff") - c) * ss(-.1, .95, n[:, 2])[:, None] * .8; gloss[:] = .95
    elif name in ("under", "sleeve", "thigh"): c[:] = NAVY; q = z if name != "sleeve" else x; c *= (1 - 0.30 * (np.abs(((q * 22) % 1) - 0.5) < 0.09))[:, None]
    elif name in ("helm", "chest", "pauldron", "gauntlet", "greave", "toecap"):
        c[:] = PLATE; c += (PLATE2 - PLATE) * ss(-0.1, 1.0, n[:, 2])[:, None] * 0.85
        if name == "chest": k = band(np.abs(x), .235 + .10 * (z - .98), .006); c *= (1 - .4 * k * (y < 0))[:, None]
        if name == "helm":
            d = np.full(len(p), 9.0)
            for i in range(3): d = np.minimum(d, np.maximum(np.abs(z - 1.50 + .062 * i) / .014, np.abs(np.abs(x) - .185) / .062))
            k = (1 - ss(.9, 1.1, d)) * (y < 0); c += (NAVY * .6 - c) * k[:, None]; gloss *= 1 - k
        fr = noise3(p, np.array([9., 9., 9.]), 7) * .6 + noise3(p, np.array([26., 26., 26.]), 8) * .4                          # frost creeping over the plates
        k = ss(.52, .82, fr) * .34; c += (ICE2 - c) * k[:, None]; gloss *= 1 - .6 * k
    elif name == "void": c[:] = hexc("0a1230")
    elif name in ("ice", "gem", "knee", "horn"):
        c[:] = ICE; c += (ICE2 - c) * (ss(.0, 1.1, n[:, 2] * .6 + .45 * noise3(p, np.array([12., 12., 12.]), 5)) * .85)[:, None]; glow[:] = .22 if name != "gem" else .65
        if name == "horn": k = ss(1.95, 2.55, z); c = c * k[:, None] + (hexc("9fb6dc") * .95) * (1 - k)[:, None]; glow[:] = .25 * k
        k = band((x * 3.1 + y * 5.3 + z * 4.7) % 1, .5, .018, .02); c += (ICE2 - c) * (k * .6)[:, None]
    elif name in ("mantle", "skirt_fur"):
        c[:] = FUR; k = noise3(p, np.array([30., 30., 9.]), 4); c += (FUR2 - c) * (ss(.45, .85, k) * .7)[:, None]; c += (FUR2 - c) * ((1 - ss(-.7, .3, n[:, 2])) * .55)[:, None]
    elif name == "tabard":
        c[:] = DEEP; c += (NAVY - c) * (1 - ss(.14, .50, z))[:, None] * .5; u, v = x, z - .34; r = np.hypot(u, v); a = np.arctan2(v, u)
        k = (np.abs(np.sin(3 * a)) * r < .0085) * (r < .085) + (np.abs(r - .050) < .006) * (np.abs(np.sin(3 * a)) < .55); c = np.where((k > 0)[:, None], ICE2, c)
        k = (np.abs(x) > .108 + .02 * (.56 - z)) | (z < .185 + .50 * np.abs(x)); c = np.where(k[:, None], SILV * 1.15, c)
    elif name == "cape":
        c[:] = hexc("3a6fc4"); c += (hexc("7fb8f2") - c) * ss(-.2, .9, np.cos(x * 17))[:, None] * .35; hem = 0.20 + 0.26 * np.abs(((x / .165 + .5) % 1) - .5)
        k = 1 - ss(.02, .20, z - hem); c += (ICE2 - c) * k[:, None]; glow[:] = .15 * k; c *= (.76 + .24 * ss(.3, 1.1, z))[:, None]
    elif name == "boot": c[:] = hexc("3c528f")
    elif name == "hand": c[:] = hexc("31488a")
    elif name == "hm_pole": c[:] = NAVY * 1.25; c *= (1 - .3 * (np.abs(((y * 16 + (x - G[0]) * 10) % 1) - .5) < .12) * (np.abs(y) < .2))[:, None]
    return np.clip(c, 0, 1), gloss, glow

EYES = {"kind": "visor", "x": 0.155, "z": 1.662, "w": 0.160, "h": 0.118, "lift": 0.012, "f": off(DOME, -0.075)}
