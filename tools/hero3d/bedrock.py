"""裂岩：山里走出来的石头巨人。暖砂岩一块块拼成的身子，关节和裂缝里透出琥珀色的光，背上长着晶簇，头顶一片青苔、一棵嫩芽、几朵小花。"""
import numpy as np
from sdf import *
from kit import Hero, ss, noise3, hexc
from aegis import limb
from common import *
ROCK, ROCK2, ROCK3, SLATE, SLATE2, MOSS, MOSS2, MOSS3 = hexc("c98f5c"), hexc("ffdca6"), hexc("6e4030"), hexc("57506a"), hexc("a79dbb"), hexc("7cc23e"), hexc("d2f27a"), hexc("36702e")
FIRE, FIRE2, PETAL = hexc("ff9d26"), hexc("fff0b0"), hexc("fff8f0")
def rock(c, h, seed, n=15, lo=.84, wob=.010):
    """a boulder: planes laid round an ellipsoid"""
    r = np.random.default_rng(seed); d = r.normal(size=(n, 3)); d /= np.linalg.norm(d, axis=1)[:, None]
    d = np.vstack([d, np.eye(3), -np.eye(3)]); h = np.asarray(h, float); c = np.asarray(c, float); w = np.linalg.norm(d * h, axis=1) * np.concatenate([r.uniform(lo, .97, n), np.full(6, .97)])
    def f(p):
        q = p - c; m = np.full(len(q), -9.)
        for i in range(len(d)): m = np.maximum(m, q @ d[i] - w[i])
        return m + wob * (noise3(p, np.array([13., 13., 13.]), seed % 9) - .5)
    return f
HEAD = rock((0, .0, 1.735), (.410, .365, .330), 11, 9, .93)
FACE = rbox((0, -.03, 1.690), (.315, .340, .165), .070)

def build():
    H = Hero("bedrock")
    H.bones = [("sprout1", (.03, .02, 2.03), (.05, .02, 2.17), "head"), ("sprout2", (.05, .02, 2.17), (.08, .02, 2.32), "sprout1")]
    # ---- the body: one great block, a belt of smaller ones
    H.add("body", U(rock((0, .02, 1.030), (.430, .325, .300), 3, 18), rock((0, -.13, 1.090), (.300, .225, .180), 5, 10), k=.010), (-.50, -.42, .68), (.50, .42, 1.40), lambda v: {"chest": ss(.84, .98, v[:, 2]), "spine": 1 - ss(.84, .98, v[:, 2])}, .0125, 2200)
    H.add("belly", U(rock((0, .0, .690), (.300, .255, .130), 8, 12), rock((.215, -.08, .665), (.120, .150, .105), 9, 9), rock((-.215, -.08, .665), (.120, .150, .105), 14, 9), k=.006), (-.38, -.32, .52), (.38, .32, .86), "hips", .0120, 1300)
    H.add("joint", U(ell((0, 0, .830), (.250, .215, .075)), ell((0, 0, 1.375), (.170, .160, .080))), (-.30, -.26, .72), (.30, .26, 1.48), body_w, .0115, 700)
    # ---- crystals on the back, a slab with moss under them
    for i, (a, b, r) in enumerate([((.10, .26, 1.10), (.20, .62, 1.62), .105), ((-.14, .26, 1.08), (-.34, .60, 1.46), .092), ((.00, .28, .96), (-.03, .68, 1.28), .080), ((.24, .24, .98), (.48, .52, 1.28), .072), ((-.24, .22, .92), (-.46, .50, 1.10), .062)]):
        H.add("crystal", icicle(a, b, r, 6, .3 * i), tuple(np.minimum(a, b) - .13), tuple(np.maximum(a, b) + .13), "chest", .0110, 220)
    H.add("moss", U(*[ell(c, r) for c, r in (((.02, .29, 1.16), (.215, .085, .095)), ((-.18, .27, 1.10), (.12, .08, .08)), ((.22, .25, 1.09), (.12, .08, .08)))], k=.05), (-.36, .14, .98), (.38, .42, 1.30), "chest", .0110, 620)
    # ---- arms: shoulder boulders, glowing joints, fists as big as his head
    H.add("shoulder", rock((.440, .01, 1.180), (.205, .215, .195), 21, 14), (.20, -.26, .94), (.68, .28, 1.42), limb("upperarm.l", "lowerarm.l", .70, .80), .0120, 760, True)
    H.add("shmoss", I(off(rock((.440, .01, 1.180), (.205, .215, .195), 21, 14), .026), lambda p: -(p[:, 2] - 1.265 - .030 * np.sin(p[:, 0] * 31) - .030 * np.sin(p[:, 1] * 27)), lambda p: -(p[:, 1] + .06 + .04 * np.sin(p[:, 0] * 23)), k=.02), (.18, -.28, 1.18), (.70, .30, 1.44), "upperarm.l", .0110, 520)
    H.add("joint", U(ell((.300, 0, 1.115), (.100, .110, .110)), cone((.36, 0, 1.107), (.60, 0, 1.107), .082, .082), cone((.70, 0, 1.107), (.84, 0, 1.107), .078, .078)), (.20, -.13, .98), (.86, .13, 1.24), limb("upperarm.l", "lowerarm.l", .42, .52), .0110, 520, True)
    H.add("forearm", rock((.680, .0, 1.107), (.140, .158, .150), 31, 14), (.50, -.20, .92), (.86, .20, 1.29), "lowerarm.l", .0115, 700, True)
    H.add("fist", U(rock((.925, .0, 1.100), (.165, .205, .185), 41, 12, .90), rock((.905, -.175, 1.060), (.085, .070, .085), 43, 8), k=.006), (.72, -.30, .88), (1.12, .24, 1.32), "hand.l", .0120, 860, True)
    H.add("knuckle", U(*[rock((1.055, y, 1.115), (.058, .056, .105), 50 + i, 7, .92, .004) for i, y in enumerate((-.128, 0, .128))]), (.96, -.22, .98), (1.15, .22, 1.26), "hand.l", .0095, 620, True)
    # ---- legs
    H.add("joint", cone((.170, 0, .60), (.185, 0, .24), .098, .090), (.04, -.13, .20), (.31, .13, .66), limb("lowerleg.l", "upperleg.l", .30, .40, 2), .0115, 260, True)
    H.add("thigh", rock((.182, -.005, .455), (.135, .150, .100), 61, 11), (.02, -.18, .33), (.34, .18, .58), "upperleg.l", .0115, 420, True)
    H.add("foot", U(rock((.190, .0, .215), (.140, .150, .120), 71, 10), rock((.192, -.075, .090), (.178, .235, .100), 72, 11, .90), k=.010), (-.01, -.34, -.03), (.39, .19, .36), foot_w, .0120, 860, True)
    H.add("toe", U(*[rock((.095 + .095 * i, -.285, .066), (.050, .058, .062), 80 + i, 7, .92, .004) for i in range(3)]), (.02, -.37, -.01), (.36, -.20, .15), "toes.l", .0095, 460, True)
    # ---- the head: a block with a dark hollow, a brow, a jaw that juts out
    H.add("head", S(HEAD, rbox((0, -.36, 1.690), (.300, .14, .125), .05), k=.012), (-.50, -.46, 1.36), (.50, .46, 2.12), "head", .0130, 1700, uvk=1.1)
    H.add("hollow", I(FACE, lambda p: p[:, 1] + .05), (-.36, -.42, 1.48), (.36, -.02, 1.90), "head", .0115, 700, uvk=1.0)
    H.add("brow", U(rock((0, -.315, 1.862), (.345, .115, .062), 91, 8, .92), rock((.0, -.375, 1.800), (.060, .050, .050), 92, 6, .92), k=.012), (-.40, -.46, 1.72), (.40, -.18, 1.96), "head", .0100, 620)
    H.add("jaw", rock((0, -.165, 1.485), (.330, .270, .105), 95, 11, .90), (-.40, -.48, 1.34), (.40, .14, 1.63), "head", .0115, 720)
    H.add("ear", rock((.430, .02, 1.720), (.070, .115, .150), 97, 9, .88), (.33, -.12, 1.54), (.53, .16, 1.90), "head", .0105, 300, True)
    # ---- moss like a head of hair, three daisies, one sprout
    wavy = lambda p: 1.905 + .040 * np.sin(np.arctan2(p[:, 0], -p[:, 1]) * 7) + .028 * np.sin(np.arctan2(p[:, 0], -p[:, 1]) * 13 + 1)
    H.add("moss", lambda p: smin(np.maximum(off(HEAD, .034)(p), wavy(p) - p[:, 2]), ell((0, .02, 2.055), (.300, .270, .060))(p), .04) + .012 * (noise3(p, np.array([26., 26., 26.]), 3) - .5), (-.52, -.46, 1.78), (.52, .48, 2.20), "head", .0115, 1700)
    for i, (x, y, z) in enumerate(((-.215, -.185, 2.085), (-.120, .175, 2.105), (.245, .06, 2.080))):
        H.add("petal", U(*[ell((x + .042 * np.cos(a), y + .042 * np.sin(a), z + .012), (.030, .030, .012)) for a in np.arange(5) * 2 * np.pi / 5]), (x - .09, y - .09, z - .03), (x + .09, y + .09, z + .05), "head", .0065, 260)
        H.add("heart", ell((x, y, z + .022), (.024, .024, .016)), (x - .04, y - .04, z - .01), (x + .04, y + .04, z + .06), "head", .0060, 70)
    sw = lambda v: {"sprout1": 1 - ss(2.12, 2.22, v[:, 2]), "sprout2": ss(2.12, 2.22, v[:, 2])}
    H.add("stem", lambda p, f=path([(.03, .02, 2.02), (.045, .02, 2.13), (.05, .02, 2.24), (.075, .02, 2.32)], [.026, .021, .018, .013], .01): f(p) + .003 * np.sin(p[:, 2] * 40), (-.02, -.05, 1.99), (.13, .09, 2.36), sw, .0075, 300)
    leaf = lambda a, b, w: (lambda p: path([a, tuple((np.array(a) + np.array(b)) / 2 + np.array([0, 0, .035])), b], [.018, w, .008], .01, ((0, .25, 1), .26))(p))
    H.add("leaf", U(leaf((.07, .02, 2.30), (.300, -.02, 2.365), .070), leaf((.07, .02, 2.30), (-.115, .05, 2.425), .060)), (-.18, -.12, 2.24), (.36, .14, 2.48), "sprout2", .0080, 520)
    return H

GLOSS = {"crystal": .95, "knuckle": .35, "brow": .3, "jaw": .3, "leaf": .4}
LEG = ("foot", "thigh", "toe")
SLATES = ("knuckle", "brow", "jaw", "toe", "ear")
def paint(name, p, n, ao):
    c = np.empty_like(p); gloss = np.full(len(p), GLOSS.get(name, .12)); glow = np.zeros(len(p)); x, y, z = p.T
    pat = noise3(p, np.array([8., 8., 8.]), 7) * .55 + noise3(p, np.array([24., 24., 24.]), 8) * .45
    if name in ("moss", "shmoss"): c[:] = MOSS; c += (MOSS2 - c) * (ss(.45, .80, pat) * .55 + ss(.4, 1., n[:, 2]) * .20)[:, None]; c += (MOSS3 - c) * ((1 - ss(-.5, .3, n[:, 2])) * .55)[:, None]
    elif name in ("leaf", "stem"): c[:] = MOSS2 if name == "leaf" else MOSS; c += (MOSS - c) * ((1 - ss(-.3, .5, n[:, 2])) * .7)[:, None]
    elif name == "petal": c[:] = PETAL
    elif name == "heart": c[:] = hexc("ffc21e")
    elif name in ("joint",): c[:] = FIRE; c += (FIRE2 - c) * (ss(.45, .75, pat) * .8)[:, None]; glow[:] = .75
    elif name == "crystal": c[:] = FIRE; t = ss(1.15, 1.75, z + y * .4); c += (hexc("ffcf62") - c) * (t * .80)[:, None]; c += (FIRE2 - c) * (ss(.45, .95, n[:, 2]) * .45)[:, None]; c += (hexc("d9561a") - c) * ((1 - ss(1.0, 1.35, z + y * .4)) * .55)[:, None]; glow[:] = .22 + .18 * t
    elif name == "hollow": c[:] = hexc("2c1c26"); glow[:] = 0
    elif name in SLATES:
        c[:] = SLATE; c += (SLATE2 - c) * (ss(.1, .95, n[:, 2]) * .60 + ss(.62, .8, pat) * .18)[:, None]
    else:
        c[:] = ROCK; c += (ROCK2 - c) * (ss(.05, .95, n[:, 2]) * .62)[:, None]; c += (ROCK3 - c) * ((1 - ss(-.85, .05, n[:, 2])) * .55)[:, None]
        k = ss(.60, .78, pat); c += (ROCK2 - c) * (k * .22)[:, None]; k = 1 - ss(.30, .42, pat); c += (ROCK3 - c) * (k * .25)[:, None]
        k = band(z + .02 * np.sin(x * 9), {"body": 1.150, "forearm": 1.150, "head": 1.905}.get(name, 9), .010) * .5; c += (ROCK3 - c) * k[:, None]          # a layer in the stone
        if name in ("body", "forearm", "fist", "shoulder"):                                                                 # light in the cracks
            q = noise3(p, np.array([5.2, 5.2, 5.2]), 21) + .25 * noise3(p, np.array([15., 15., 15.]), 22) - .125; on = ss(.35, .50, noise3(p, np.array([3.1, 3.1, 3.1]), 23))
            d = np.abs(q - .5) / 5.2; w = (1 - ss(.0035, .0065, d)) * on; e = (1 - ss(.0065, .0150, d)) * on
            c += (ROCK3 * .7 - c) * (e * .8)[:, None]; c += (hexc("ffc04a") - c) * w[:, None]; glow[:] = .95 * w
    return np.clip(c, 0, 1), gloss, glow
EYES = {"kind": "face", "x": 0.150, "z": 1.700, "w": 0.135, "h": 0.135, "lift": 0.008, "f": FACE}
