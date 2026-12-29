"""焰缆：反过来放火的消防员。红色老式消防头盔（帽徽、护目镜）、沙色战斗服带反光条、背着燃料瓶，双手端一支缠着烧红缆绳的喷火长枪。"""
import numpy as np
from sdf import *
from kit import Hero, ss, noise3, hexc
from aegis import limb, chain_w
from common import *
SKIN, HAIR, HAIR2 = hexc("d99a72"), hexc("3a1d18"), hexc("7c4030")
RED, RED2, RED3, SAND, SAND2, SAND3 = hexc("d92436"), hexc("ff7a72"), hexc("7a0f26"), hexc("e6b468"), hexc("ffe3a8"), hexc("9c6632")
TAPE, TAPE2, INK, INK2, STEEL, STEEL2, BRASS, HOT = hexc("f4ff9e"), hexc("dfe8f2"), hexc("2b2230"), hexc("5a4a5c"), hexc("8a93a8"), hexc("eef2fb"), hexc("e0a53a"), hexc("ff7a24")
HO = (0, .03, 1.900)
def tl(p): r = np.radians(11.); q = p - np.array(HO); c, s = np.cos(r), np.sin(r); return np.stack([q[:, 0], c * q[:, 1] - s * q[:, 2], s * q[:, 1] + c * q[:, 2]], -1)
FLAME = [(0, .080), (.030, .040), (.022, .010), (.052, .022), (.060, -.030), (.030, -.074), (0, -.084), (-.034, -.072), (-.058, -.024), (-.040, .030), (-.020, .012), (-.018, .046)]

def build():
    H = Hero("cinderline")
    H.bones = [("tail1", (0, .20, .72), (0, .26, .56), "hips"), ("tail2", (0, .26, .56), (0, .32, .40), "tail1")]
    tr = U(ell((0, 0, 1.00), (.258, .192, .222)), cone((0, 0, .92), (0, 0, .66), .192, .186), ell((0, 0, .57), (.222, .192, .150)), k=.09)
    # ---- the coat: heavy cloth, big folds, a storm flap with clasps
    ct = lathe([(.11, 1.255), (.255, 1.215), (.318, 1.09), (.312, .93), (.290, .78), (.322, .60), (.352, .470), (.330, .452), (.24, .60)], sq=(1.0, .86), rd=.022)
    fold = lambda p: ct(p) + .010 * np.cos(np.arctan2(p[:, 0], p[:, 1]) * 11) * (1 - ss(.50, .74, p[:, 2])) + .005 * np.sin(p[:, 2] * 40 + 2 * np.sin(p[:, 0] * 9))
    slit = lambda p: np.maximum(np.maximum(np.abs(p[:, 0]) - .012 - .10 * np.clip(.66 - p[:, 2], 0, 1), p[:, 1]), p[:, 2] - .66)
    H.add("coat", S(fold, slit, k=.012), (-.42, -.38, .42), (.42, .38, 1.30), lambda v: {b: w for b, w in robe_w(v).items()} if False else body_w(v), .0118, 2700)
    H.add("flap", I(shell(off(ct, .014), .018), rbox((0, -.3, .930), (.070, .3, .275), .02), k=.012), (-.12, -.40, .62), (.12, -.10, 1.24), body_w, .0090, 560)
    H.add("clasp", U(*[rbox((0, -.300 - .012 * (z < .9), z), (.050, .018, .020), .010) for z in (1.110, .975, .840)]), (-.09, -.36, .79), (.09, -.25, 1.16), body_w, .0070, 420)
    H.add("collar", S(torus((0, .01, 1.275), .205, .072, sq=(1.12, 1.0)), lambda p: np.maximum(np.abs(p[:, 0]) - .055, p[:, 1]), k=.02), (-.34, -.32, 1.17), (.34, .34, 1.38), "chest", .0105, 800)
    H.add("belt", torus((0, 0, .745), .288, .036, sq=(1.0, .86)), (-.38, -.34, .67), (.38, .34, .82), "spine", .0105, 700)
    H.add("buckle", rbox((0, -.268, .745), (.062, .024, .046), .014), (-.1, -.33, .68), (.1, -.21, .81), "spine", .0075, 200)
    H.add("coil", U(*[torus((.320 + .012 * i, -.02, .600), .100 - .013 * i, .020, axis=0) for i in range(4)], k=.004), (.26, -.16, .46), (.40, .12, .74), "hips", .0080, 1300)
    H.add("axe", U(cone((-.330, -.02, .72), (-.350, .02, .40), .020, .018), k=0), (-.40, -.08, .36), (-.28, .08, .76), "hips", .0080, 220)
    H.add("axehead", U(rbox((-.336, -.035, .705), (.018, .080, .040), .010), cone((-.336, .04, .705), (-.336, .13, .690), .030, .006), k=.01), (-.38, -.15, .64), (-.29, .16, .77), "hips", .0075, 260)
    H.add("tail", lambda p: np.maximum(np.maximum(np.abs(p[:, 1] - (.265 + .32 * np.clip(.74 - p[:, 2], 0, 1))) - .014, np.abs(p[:, 0]) - (.115 + .10 * np.clip(.74 - p[:, 2], 0, 1))), np.abs(p[:, 2] - .57) - .185) - .008, (-.22, .18, .36), (.22, .46, .80), chain_w(["tail1", "tail2"], [.68, .46]), .0095, 460)
    # ---- bottle of fuel on the back, a pressure gauge, a hose that hangs
    H.add("tank", U(cone((0, .400, .80), (0, .400, 1.16), .142, .142), cone((0, .400, 1.22), (0, .400, 1.34), .046, .040), k=.03), (-.18, .22, .62), (.18, .58, 1.40), "chest", .0125, 700)
    H.add("tankring", U(torus((0, .400, .845), .145, .017), torus((0, .400, 1.115), .145, .017)), (-.18, .22, .80), (.18, .58, 1.15), "chest", .0090, 640)
    H.add("hose", lambda p, f=path([(.03, .42, 1.34), (.16, .50, 1.36), (.30, .44, 1.20), (.34, .28, .98), (.30, .20, .84)], [.032] * 5, .02): f(p) + .005 * np.sin((p[:, 0] + p[:, 1] - p[:, 2]) * 100), (-.02, .12, .76), (.42, .58, 1.44), "chest", .0085, 860)
    H.add("harness", U(*[I(shell(off(ct, .010), .013), lambda p, s=s: np.abs(p[:, 0] - .185 * s) - .030, lambda p: -p[:, 2] + .88) for s in (1, -1)]), (-.32, -.40, .84), (.32, .38, 1.30), "chest", .0095, 900)
    # ---- trousers and boots
    H.add("pants", U(cone((.140, 0, .55), (.171, 0, .32), .132, .124), cone((.171, 0, .32), (.171, .01, .18), .124, .116), k=.05), (-.02, -.2, .10), (.36, .2, .72), limb("lowerleg.l", "upperleg.l", .24, .36, 2), .012, 480, True)
    H.add("tape", torus((.171, .004, .270), .124, .020, sq=(1, 1)), (.02, -.18, .23), (.33, .18, .31), "lowerleg.l", .0085, 400, True)
    boots(H, .235, 1.10)
    H.add("toecap", I(off(U(ell((.171, -.110, .062), (.104, .165, .082))), .016), half((0, 1, 0), -.185), half((0, 0, -1), -.018), k=.014), (.03, -.34, -.01), (.32, -.15, .18), "toes.l", .0085, 280, True)
    # ---- arms
    sv = U(ell((.265, 0, 1.115), (.128, .130, .126)), cone((.28, 0, 1.110), (.48, 0, 1.107), .114, .106), cone((.48, 0, 1.107), (.68, 0, 1.107), .106, .100), k=.04)
    H.add("sleeve", lambda p: sv(p) + .006 * np.sin(p[:, 0] * 44 + p[:, 2] * 10), (.10, -.2, .93), (.76, .2, 1.29), limb("upperarm.l", "lowerarm.l", .38, .52), .0118, 860, True)
    H.add("cuff", cyl((.705, 0, 1.107), .098, .030, .014, axis=0), (.65, -.13, .98), (.76, .13, 1.24), "lowerarm.l", .009, 300, True)
    hd = U(rbox((.825, 0, 1.098), (.092, .096, .086), .062), cone((.79, -.085, 1.07), (.87, -.122, 1.045), .042, .038), k=.028)
    H.add("glove", lambda p: hd(p) + .009 * np.exp(-((np.abs(np.abs(p[:, 1] - .005) - .030)) / .009) ** 2) * ss(.84, .88, p[:, 0]), (.70, -.20, .97), (.95, .14, 1.22), "hand.l", .0090, 560, True)
    face(H)
    # ---- hair: only what comes out under the helmet
    L = [lock([(x, -.30, 2.02), (x * 1.35, -.462 + .7 * x * x, 1.930), (x * 1.55 + .03, -.480 + .8 * x * x, zz)], [.09, .070, .010], .6) for x, zz in ((-.20, 1.790), (-.09, 1.815), (.04, 1.800), (.17, 1.780))]
    for s in (1, -1): L += [lock([(.30 * s, -.02, 1.98), (.450 * s, -.07, 1.78), (.450 * s, -.10, 1.56)], [.12, .075, .010], .6, (1, 0, 0)), lock([(.22 * s, .30, 1.90), (.32 * s, .38, 1.66), (.26 * s, .44, 1.44)], [.15, .11, .012], .7, (.5 * s, 1, 0))]
    L += [lock([(0, .34, 1.90), (0, .46, 1.62), (.02, .48, 1.40)], [.17, .13, .012], .7)]
    sc = I(off(SKULL, .045), U(half((0, .55, -1), -1.80), half((0, -1, 0), -.10), k=.05), half((0, 0, -1), -1.50), k=.03)
    H.add("hair", lambda p, f=U(sc, *L, k=.04): f(p) + .0035 * np.sin(np.arctan2(p[:, 0], -(p[:, 1] - .05)) * 32 + p[:, 2] * 5), (-.60, -.60, 1.36), (.60, .62, 2.20), "head", .0130, 2400, uvk=1.1)
    # ---- the helmet: a comb, ribs, a brim that runs out long behind
    dm = lambda q: I(ell((0, 0, .02), (.505, .525, .420)), half((0, 0, -1), .01), k=.02)(q)
    ribs = lambda q: U(*[I(ell((0, 0, .02), (.042, .545, .450)), half((0, 0, -1), -.08), k=.01), *[I(rot(ell((0, 0, .02), (.036, .537, .436)), 2, a), half((0, 0, -1), -.06), k=.01) for a in (45, 90, 135)]], k=.012)(q)
    H.add("helmet", lambda p: smin(dm(tl(p)), ribs(tl(p)), .015), (-.56, -.62, 1.76), (.56, .64, 2.46), "head", .0120, 3600, uvk=1.1)
    H.add("comb", lambda p: path([(0, -.36, .345), (0, -.18, .485), (0, .06, .500), (0, .30, .400)], [.030, .050, .050, .026], .03, ((1, 0, 0), .62))(tl(p)), (-.10, -.52, 2.10), (.10, .52, 2.54), "head", .0095, 520)
    bm = lambda q: np.maximum(np.abs(q[:, 2] + .015 + .16 * np.clip(q[:, 1] - .38, 0, 1) - .05 * np.clip(-q[:, 1] - .40, 0, 1)) - .015, np.hypot(q[:, 0] / .585, (q[:, 1] - .085) / .690) * .62 - .62) * .85 - .012
    H.add("brim", lambda p: bm(tl(p)), (-.66, -.72, 1.60), (.66, .88, 2.14), "head", .0118, 1700)
    H.add("badge", lambda p: mv(rot(plate(smooth_poly([(-.110, .125), (0, .160), (.110, .125), (.120, -.02), (0, -.120), (-.120, -.02)], 1), 0, .024, .014), 0, 24), (0, -.515, .300))(tl(p)), (-.18, -.72, 1.94), (.18, -.26, 2.46), "head", .0085, 420)
    H.add("sign", lambda p: mv(rot(plate(FLAME, -.026, .014, .006), 0, 24), (0, -.515, .300))(tl(p)), (-.12, -.74, 1.96), (.12, -.28, 2.42), "head", .0062, 460)
    for s in (1, -1):
        H.add("goggle", lambda p, s=s: U(torus((.125 * s, -.535, .118), .092, .026, axis=1), k=0)(tl(p)), (min(0, .30 * s), -.74, 1.76), (max(0, .30 * s), -.40, 2.18), "head", .0085, 460)
        H.add("lens", lambda p, s=s: ell((.125 * s, -.542, .118), (.082, .030, .082))(tl(p)), (min(0, .27 * s), -.72, 1.80), (max(0, .27 * s), -.42, 2.16), "head", .0085, 260)
    H.add("gband", lambda p: torus((0, .0, .100), .500, .026, sq=(1, 1.03))(tl(p)), (-.58, -.62, 1.78), (.58, .64, 2.16), "head", .0100, 1100)
    # ---- the lance: body, glowing rope wound round it, a wide mouth with a pilot flame
    W = lambda f: (lambda p: f(loc(p))); b0, b1 = G + (-.20, -1.36, -.24), G + (.20, .58, .26)
    H.add("ln_steel", W(U(cone((0, .045, -.30), (0, .045, .78), .058, .052), cyl((0, .045, -.36), .076, .055, .018), rbox((0, -.050, -.02), (.026, .060, .040), .016), k=.012)), b0, b1, "handslot.r", .0095, 1000)
    mouth = lathe([(.050, .74), (.066, .78), (.118, 1.02), (.126, 1.06), (.104, 1.06), (.052, .84)], (0, 0, 0), rd=.008)
    H.add("ln_brass", W(U(mv(mouth, (0, .045, 0)), cyl((0, .045, .66), .072, .030, .010), cyl((0, .045, .10), .072, .022, .010), k=.006)), b0, b1, "handslot.r", .0090, 1200)
    H.add("ln_rope", W(U(*[rot(torus((0, .045, z), .074, .020), 1, 9, (0, .045, z)) for z in (.20, .243, .286, .329, .372, .415, .458, .501)], k=.003)), b0, b1, "handslot.r", .0078, 2100)
    H.add("ln_red", W(U(cone((0, -.075, .22), (0, -.075, .52), .052, .052), cyl((0, -.075, .60), .024, .06, .008), k=.012)), b0, b1, "handslot.r", .0085, 460)
    H.add("ln_core", W(ell((0, .045, .985), (.086, .086, .060))), b0, b1, "handslot.r", .0085, 260)
    H.add("ln_flame", W(U(cone((0, .045, 1.02), (0, .050, 1.20), .058, .012), cone((.02, .030, 1.02), (.055, .010, 1.13), .034, .006), cone((-.02, .060, 1.02), (-.05, .095, 1.12), .034, .006), k=.02)), G + (-.14, -1.26, -.10), G + (.14, -.96, .20), "handslot.r", .0085, 420)
    return H

GLOSS = {"helmet": .65, "comb": .6, "brim": .5, "tank": .6, "ln_steel": .7, "ln_red": .5, "lens": .95, "boot": .4, "toecap": .5, "axehead": .9, "clasp": .9}
GOLDS = ("buckle", "badge", "clasp", "tankring", "ln_brass")
LEG = ("boot", "pants", "tape", "toecap")
def tape(c, gloss, glow, k):                                            # reflective tape: yellow, a silver line in the middle
    e, m = k; c += (TAPE - c) * e[:, None]; c += (TAPE2 - c) * m[:, None]; glow[:] = np.maximum(glow, .16 * e); gloss[:] = np.maximum(gloss, .5 * e)
def paint(name, p, n, ao):
    c = np.empty_like(p); gloss = np.full(len(p), GLOSS.get(name, .0)); glow = np.zeros(len(p)); x, y, z = p.T
    if name in GOLDS: gold(c, gloss, n)
    elif name in ("face", "ear", "nose"):
        skin(c, p, name, SKIN, (HAIR, 1.800, .036, .0165), "f0654a", "smirk", 1.90)
        k = np.exp(-(((x - .27) / .060) ** 2 + ((z - 1.52) / .016) ** 2)) * (y < 0) + np.exp(-(((x - .25) / .05) ** 2 + ((z - 1.485) / .012) ** 2)) * (y < 0); c += (INK - c) * (np.clip(k, 0, 1) * .6)[:, None]          # soot on the cheek
    elif name == "hair": c[:] = HAIR; k = ss(.55, .98, np.sin(np.arctan2(x, -(y - .05)) * 32 + z * 5)); c += (HAIR2 - c) * (k * .55)[:, None]
    elif name in ("coat", "sleeve", "pants", "tail", "flap", "collar"):
        c[:] = SAND; c += (SAND2 - c) * (ss(.1, .98, n[:, 2]) * .45)[:, None]; q = noise3(p, np.array([10., 10., 10.]), 4); c += (SAND3 - c) * (ss(.55, .9, q) * .30 + (1 - ss(-.7, .1, n[:, 2])) * .35)[:, None]
        if name in ("coat", "tail"): d = np.abs(z - .555); tape(c, gloss, glow, (1 - ss(.040, .046, d), 1 - ss(.013, .018, d)))
        if name == "coat":
            d = np.abs(z - .925); tape(c, gloss, glow, (1 - ss(.036, .042, d), 1 - ss(.012, .017, d))); k = band(z, .462, .012); c += (SAND3 - c) * k[:, None]
            inside = (x * n[:, 0] + y * n[:, 1]) < -.05; c = np.where(inside[:, None], RED3, c); glow = np.where(inside, 0, glow)
        if name == "sleeve": d = np.abs(np.abs(x) - .555); tape(c, gloss, glow, (1 - ss(.034, .040, d), 1 - ss(.011, .016, d)))
        if name == "collar": c[:] = INK2; c += (INK - c) * (1 - ss(-.3, .5, n[:, 2]))[:, None]
        if name == "flap": k = np.abs(np.abs(x) - .054) < .004; c = np.where(k[:, None], SAND3, c)
    elif name == "tape": c[:] = TAPE; k = band(z, .270, .006); c += (TAPE2 - c) * k[:, None]; glow[:] = .16; gloss[:] = .5
    elif name in ("belt", "harness", "cuff"): c[:] = INK if name != "cuff" else RED
    elif name == "coil" or name == "ln_rope":
        q = x * 80 + y * 90 + z * 70; c[:] = HOT; k = np.sin(q) > .1; c = np.where(k[:, None], hexc("ffd25a"), hexc("d8321e")); glow[:] = (.55 if name == "coil" else .80) * (k * .5 + .5)
    elif name == "axe": c[:] = hexc("a8683a")
    elif name == "axehead": c[:] = RED; k = (y < -.085) | (y > .09); c = np.where(k[:, None], STEEL2, c)
    elif name == "tank": c[:] = RED; c += (RED2 - c) * (ss(.1, .95, n[:, 0] * .5 + n[:, 2]) * .45)[:, None]; k = (z > .925) & (z < 1.035); s_ = ((np.arctan2(x, y - .4) * 5 / np.pi + z * 9) % 1) > .5; c = np.where(k[:, None], np.where(s_[:, None], TAPE, INK), c); c = np.where((z > 1.21)[:, None], STEEL, c)
    elif name == "hose": c[:] = INK2
    elif name in ("boot", "glove"): c[:] = INK * 1.25; c += (INK2 - c) * (ss(.2, .95, n[:, 2]) * .5)[:, None]; k = (z > .205) * (name == "boot"); c = np.where(np.asarray(k, bool)[:, None], TAPE * .92, c)
    elif name == "toecap": c[:] = BRASS
    elif name in ("helmet", "comb", "brim"):
        c[:] = RED; c += (RED2 - c) * (ss(.2, .98, n[:, 2]) * .45)[:, None]; c += (RED3 - c) * ((1 - ss(-.7, .1, n[:, 2])) * .6)[:, None]
        if name == "brim": k = np.hypot(tl(p)[:, 0] / .585, (tl(p)[:, 1] - .085) / .690) > .955; c = np.where(k[:, None], RED3, c)
    elif name == "sign": c[:] = RED; glow[:] = .25
    elif name in ("goggle", "gband"): c[:] = INK
    elif name == "lens": c[:] = hexc("ff8c2e"); c += (hexc("fff0b0") - c) * (ss(.2, .8, n[:, 2]) * .8)[:, None]; glow[:] = .35
    elif name == "ln_steel": c[:] = INK2; c += (STEEL2 - c) * (ss(.1, .98, n[:, 2]) * .55)[:, None]
    elif name == "ln_red": c[:] = RED; c += (RED2 - c) * (ss(.1, .95, n[:, 2]) * .4)[:, None]
    elif name in ("ln_core", "ln_flame"): c[:] = hexc("ffcf4a"); q = -(p[:, 1] - G[1]); c += (HOT - c) * (ss(1.04, 1.18, q))[:, None]; c += (1 - c) * ((1 - ss(.97, 1.05, q)) * .5)[:, None]; glow[:] = 1.0
    return np.clip(c, 0, 1), gloss, glow
EYES = dict(FACE_EYES)
