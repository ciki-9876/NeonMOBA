"""烬星：头发就是火的年轻法师。深红长外套、高立领、金色滚边，右手上方浮着一团火。"""
import numpy as np
from sdf import *
from kit import Hero, ss, noise3, hexc
from aegis import limb, star
from common import *
SKIN, COAT, COAT2, DARK, DARK2, LINE_ = hexc("f6c8a0"), hexc("c21f3c"), hexc("ff5a48"), hexc("3a1a30"), hexc("5e2c46"), hexc("7a1230")
F0, F1, F2, F3 = hexc("c8241c"), hexc("ff5a1e"), hexc("ffa227"), hexc("fff0a0")
HC = np.array([0, 0.02, 1.95])

def build():
    H = Hero("ember")
    H.bones = [("flame1", (0, 0.05, 2.12), (0, 0.10, 2.36), "head"), ("flame2", (0, 0.10, 2.36), (0, 0.18, 2.60), "flame1"), ("flame3", (0, 0.18, 2.60), (0, 0.28, 2.84), "flame2")]
    # ---- waistcoat and trousers under an open coat
    vest = U(ell((0, 0, 1.00), (0.245, 0.185, 0.215)), cone((0, 0, 0.92), (0, 0, 0.66), 0.180, 0.178), ell((0, 0, 0.56), (0.215, 0.185, 0.145)), k=0.09)
    H.add("vest", vest, (-.32, -.28, .4), (.32, .28, 1.25), body_w, 0.013, 1000)
    H.add("trouser", U(cone((0.140, 0, 0.55), (0.171, 0.0, 0.34), 0.122, 0.112), cone((0.171, 0, 0.34), (0.171, 0.01, 0.16), 0.112, 0.086), k=0.05), (-.02, -.2, .06), (.36, .2, .72), limb("lowerleg.l", "upperleg.l", 0.24, 0.36, 2), 0.012, 520, True)
    boots(H, .30, 1.06)
    H.add("boot_rim", torus((0.171, 0.01, .295), .100, .020), (.02, -.16, .25), (.32, .18, .34), "lowerleg.l", .009, 360, True)
    ck = lathe([(0.10, 1.250), (0.235, 1.205), (0.285, 1.08), (0.268, 0.92), (0.236, 0.78), (0.262, 0.64), (0.350, 0.44), (0.440, 0.24), (0.470, 0.165), (0.445, 0.150), (0.28, 0.34), (0.20, 0.60)], sq=(1.0, 0.84), rd=0.014)
    fold = lambda p: ck(p) + 0.012 * np.cos(np.arctan2(p[:, 0], p[:, 1]) * 9) * (1 - ss(0.24, 0.72, p[:, 2]))
    slit = lambda p: np.abs(p[:, 0]) - (0.030 + 0.110 * ss(0.96, 1.20, p[:, 2]) + 0.215 * (1 - ss(0.20, 0.72, p[:, 2])) ** 1.1)
    back = lambda p: np.abs(p[:, 0]) - 0.14 * (1 - ss(0.14, 0.52, p[:, 2])) + .002                          # a vent behind
    coat = S(fold, lambda p: np.maximum(slit(p), p[:, 1]), lambda p: np.maximum(back(p), -p[:, 1]), k=0.018)
    H.add("coat", coat, (-.54, -.46, .10), (.54, .46, 1.30), robe_w, 0.0115, 3400)
    H.add("belt", torus((0, 0, 0.735), 0.238, 0.044, sq=(1.0, 0.86)), (-.34, -.32, .64), (.34, .32, .83), "spine", 0.010, 640)
    H.add("belt_gold", U(torus((0, 0, 0.772), 0.250, 0.014, sq=(1.0, 0.87)), torus((0, 0, 0.698), 0.252, 0.014, sq=(1.0, 0.87))), (-.34, -.32, .66), (.34, .32, .81), "spine", 0.0075, 760)
    H.add("buckle", mv(plate(star(0.125, 0.045), -0.262, 0.026, 0.012), (0, 0, 0.735)), (-.18, -.34, .58), (.18, -.18, .89), "spine", 0.008, 300)
    for z in (.88, .98, 1.08): H.add("button", ell((0.0, -.193 - .006 * (z > .9), z), (.024, .016, .024)), (-.05, -.25, z - .05), (.05, -.14, z + .05), body_w, .006, 90)
    # ---- the collar: a cup that opens like a flower round his chin
    cu = lathe([(0.470, 1.565), (0.492, 1.550), (0.370, 1.350), (0.235, 1.200), (0.200, 1.190), (0.330, 1.350), (0.450, 1.550)], (0, 0.045, 0), sq=(1.16, 1.0), rd=0.010)
    def cup(p):
        a = np.arctan2(p[:, 0], -(p[:, 1])); top = 1.505 + .045 * np.cos(a * 5 + np.pi) - .20 * (1 - ss(.5, 1.5, np.abs(a)))
        return np.maximum(np.maximum(cu(p), p[:, 2] - top), .45 * (.36 - np.abs(a)) * np.hypot(p[:, 0], p[:, 1]) * 2)
    H.add("collar", cup, (-.62, -.54, 1.14), (.62, .60, 1.62), "chest", .0110, 2200)
    H.add("brooch", U(cyl((0, -.232, 1.165), .050, .020, .010, axis=1)), (-.09, -.29, 1.08), (.09, -.18, 1.25), "chest", .007, 220)
    H.add("gem", ell((0, -.252, 1.165), (.032, .018, .032)), (-.05, -.29, 1.11), (.05, -.22, 1.22), "chest", .006, 130)
    # ---- arms: puffed at the shoulder, tight below, big turned-up cuffs
    sl = U(ell((0.265, 0, 1.125), (0.135, 0.135, 0.128)), cone((0.28, 0, 1.112), (0.48, 0.0, 1.105), 0.092, 0.084), cone((0.48, 0.0, 1.105), (0.68, 0, 1.105), 0.084, 0.078), k=0.035)
    H.add("sleeve", lambda p: sl(p) + .006 * np.cos(np.arctan2(p[:, 1], p[:, 2] - 1.12) * 8) * (1 - ss(.34, .46, p[:, 0])), (.10, -.2, .95), (.78, .2, 1.30), limb("upperarm.l", "lowerarm.l", 0.38, 0.52), 0.011, 900, True)
    fr = lambda f: (lambda p: f(np.stack([p[:, 1], p[:, 2] - 1.107, -(p[:, 0] - 0.640)], -1)))
    cf = lathe([(0.150, 0.120), (0.162, 0.105), (0.112, -0.060), (0.088, -0.072), (0.084, -0.05), (0.128, 0.105)], rd=0.009)
    H.add("cuff", fr(cf), (.48, -.22, .90), (.76, .22, 1.32), "lowerarm.l", 0.0095, 760, True)
    H.add("cuff_rim", U(fr(torus((0, 0, 0.113), 0.158, 0.016)), fr(torus((0, 0, -0.066), 0.104, 0.013))), (.48, -.22, .90), (.76, .22, 1.32), "lowerarm.l", 0.0075, 720, True)
    hands(H)
    face(H)
    # ---- hair of fire: tongues that rise from the brow and lean back
    scalp = I(off(SKULL, 0.045), U(half((0, 0.55, -1), -1.86), half((0, -1, 0), -0.13), k=0.06), half((0, 0, -1), -1.50), k=0.03)
    L = []; g = np.random.default_rng(6)
    def tongue(a, r0, z0, h, w, lean, bend):
        d = np.array([np.sin(a), -np.cos(a), 0]); b = np.array([0, .02, z0]) + d * r0; s_ = np.array([np.cos(a), np.sin(a), 0]) * bend
        q = [b, b + d * .060 + (0, 0, h * .30) + s_ * .4, b + d * .085 + (0, lean * .35, h * .64) - s_ * .5, b + d * .175 + (0, lean, h) + s_ * .4]
        return path([tuple(v) for v in q], [w * .92, w * .84, w * .48, .004], .02)
    for i in range(9):                                                                       # the crown: long ones
        a = 2 * np.pi * i / 9; f_ = .5 + .5 * np.cos(a); L.append(tongue(a, .25, 2.00, (.50 if i % 2 else .37) + .06 * g.random(), .130, .13 + .06 * (1 - f_), .06 * (-1) ** i))
    for i in range(12):                                                                      # the ring below: shorter, leaning out
        a = 2 * np.pi * (i + .5) / 12
        if np.cos(a) > .72: continue
        L.append(tongue(a, .385, 1.78, (.40 if i % 2 else .29) + .05 * g.random(), .112, .08, .03 * (-1) ** i))
    for i in range(7):
        a = np.pi + (i - 3) * .52; L.append(tongue(a, .375, 1.52, .27 + .05 * g.random(), .112, .10, .0))
    L += [path([(0, -.10, 2.10), (0.02, .00, 2.36), (-.03, .08, 2.58), (.05, .24, 2.80)], [.18, .150, .085, .005], .03)]        # the one in the middle
    for s, x in ((1, .17), (-1, -.15), (1, .02)):                                            # and three that fall over the brow
        L.append(lock([(x * .7, -.28, 2.10), (x + .02 * s, -.455, 1.975), (x + .07 * s, -.475, 1.815)], [.115, .078, .008]))
    for s in (1, -1): L.append(lock([(.32 * s, -.16, 2.00), (.445 * s, -.20, 1.82), (.430 * s, -.27, 1.60)], [.12, .082, .008], .7, (1, 0, 0)))
    hair = U(scalp, *L, k=0.016)
    def hw(v):
        k = ss(2.16, 2.36, v[:, 2]); k2 = ss(2.36, 2.60, v[:, 2]); k3 = ss(2.62, 2.84, v[:, 2]); return {"head": 1 - k, "flame1": k * (1 - k2), "flame2": k2 * (1 - k3), "flame3": k3}
    H.add("hair", hair, (-.66, -.60, 1.40), (.66, .74, 2.98), hw, 0.0135, 5600, uvk=1.1)
    # ---- the fire over his right hand: a core, licking tongues, a ring that holds it
    C = np.array([0, 0.0, .235]); at = lambda f: (lambda p: f(loc(p) - C)); b0, b1 = G + (-.34, -.62, -.34), G + (.34, .16, .42)
    H.add("orb", at(U(sph((0, 0, 0), .148), *[path([(.09 * np.cos(a), .10, .09 * np.sin(a)), (.12 * np.cos(a + .5), .19, .12 * np.sin(a + .5)), (.05 * np.cos(a + 1.1), .30, .05 * np.sin(a + 1.1))], [.060, .045, .005], .02) for a in np.arange(4) * np.pi / 2], k=.03)), b0, b1, "handslot.r", .0095, 1300)
    H.add("orb_ring", at(rot(torus((0, 0, 0), .225, .017, axis=1), 0, 14)), b0, b1, "handslot.r", .0085, 700)
    H.add("orb_star", at(U(*[ell((.225 * np.cos(a), -.056 * np.sin(a), .225 * np.sin(a)), (.030, .030, .030)) for a in np.arange(3) * 2 * np.pi / 3 + .5])), b0, b1, "handslot.r", .008, 240)
    return H

GLOSS = {"boot": .35, "gem": 1.0, "hair": .0}
GOLDS = ("belt_gold", "buckle", "button", "brooch", "cuff_rim", "boot_rim", "orb_ring", "orb_star")
LEG = ("boot", "trouser")
def fire(c, k):
    """dark red, orange, yellow, nearly white"""
    for a, b, q in ((0, .33, F1), (.33, .68, F2), (.70, 1.0, F3)): c += (q - c) * ss(a, b, k)[:, None]
def paint(name, p, n, ao):
    c = np.empty_like(p); gloss = np.full(len(p), GLOSS.get(name, 0.0)); glow = np.zeros(len(p)); x, y, z = p.T
    if name in GOLDS: gold(c, gloss, n)
    elif name in ("face", "ear", "nose"): skin(c, p, name, SKIN, (hexc("b8401c"), 1.795, .060, .0165), "ff7a5c", "smirk")
    elif name == "hand": c[:] = SKIN
    elif name == "coat":
        c[:] = COAT; c += (COAT2 - c) * (ss(.55, 1.15, z) * .28)[:, None]; c += (LINE_ - c) * ((1 - ss(.14, .60, z)) * .45)[:, None]
        k = np.cos(np.arctan2(x, y) * 9) * (1 - ss(.24, .72, z)); c += (LINE_ - c) * (ss(.1, .9, k) * .35)[:, None]
        r = np.hypot(x, y / .84); inside = (x * n[:, 0] + y * n[:, 1]) < -.02 * r; c = np.where(inside[:, None], hexc("f08a28"), c)
        s_ = np.abs(x) - (0.030 + 0.110 * ss(0.96, 1.20, z) + 0.215 * (1 - ss(0.20, 0.72, z)) ** 1.1); k = band(s_, .022, .012) * (y < 0) * (z > .10) * ~inside; c += (GOLD - c) * k[:, None]; gloss = np.maximum(gloss, .8 * k)
        k = band(z, .200, .014) * ~inside; c += (GOLD - c) * k[:, None]; gloss = np.maximum(gloss, .8 * k)
        a = np.arctan2(x, y); u = ((a * 11 / (2 * np.pi)) % 1 - .5) * 2; v = (z - .245) / .13                               # tongues of flame rise from the hem
        k = (v > 0) & (np.abs(u + .22 * np.sin(v * 5)) < .62 * (1 - v)) & ~inside; q = np.clip(v, 0, 1)
        c = np.where(k[:, None], F2 + (F1 - F2) * q[:, None], c); glow = np.where(k, .35, glow)
    elif name == "sleeve": c[:] = COAT; c += (COAT2 - c) * (ss(.0, .9, n[:, 2]) * .22)[:, None]
    elif name == "collar":
        a = np.arctan2(x, -y); r = np.hypot(x / 1.16, y - .045); out = (x * n[:, 0] + (y - .045) * n[:, 1]) > 0
        c[:] = LINE_; c = np.where(out[:, None], COAT * .92, hexc("e8761f")); top = 1.505 + .045 * np.cos(a * 5 + np.pi) - .20 * (1 - ss(.5, 1.5, np.abs(a))); k = ss(top - .040, top - .032, z); c += (GOLD - c) * k[:, None]; gloss = np.maximum(gloss, .8 * k)
    elif name == "vest": c[:] = DARK; k = (np.abs(((x + z * .6) * 13 % 1) - .5) < .07) | (np.abs(((x - z * .6) * 13 % 1) - .5) < .07); c = np.where(k[:, None], DARK2, c)
    elif name == "trouser": c[:] = DARK * 1.1
    elif name == "cuff": c[:] = DARK2; c += (LINE_ - c) * (ss(.60, .70, np.abs(x)) * .5)[:, None]
    elif name == "belt": c[:] = DARK * .9
    elif name == "boot": c[:] = hexc("4a2430"); k = band(z, .012, .012); c += (hexc("e8c08a") - c) * k[:, None]
    elif name == "gem": c[:] = F2; c += (F3 - c) * ss(0, .9, n[:, 2])[:, None]; glow[:] = .8
    elif name == "hair":
        d = np.hypot(x, y - .06); k = ss(1.45, 2.55, z) * .75 + .26 * ss(.62, .05, d) * ss(1.9, 2.2, z) + .22 * (noise3(p, np.array([7., 7., 3.]), 6) - .5) + .10 * np.sin(np.arctan2(x, -y) * 16 + z * 8)
        k = k + .30 * ss(-.30, -.50, y) if False else k + .22 * (1 - ss(-.50, -.36, y)); c[:] = F0; fire(c, np.clip(k * .92, 0, 1)); glow[:] = .10 + .34 * ss(.35, 1.0, k)
    elif name == "orb":
        q = loc(p) - np.array([0, 0, .235]); r = np.sqrt((q ** 2).sum(-1)); k = 1 - ss(.10, .30, r); c[:] = F1; fire(c, np.clip(.30 + .75 * k + .25 * (noise3(p, np.array([14., 14., 14.]), 2) - .5), 0, 1)); glow[:] = .85
    return np.clip(c, 0, 1), gloss, glow
EYES = dict(FACE_EYES)
