"""回响：把赛场当舞台的歌手。猫耳大耳机、一条甩到一边的长马尾、宽大的短外套、百褶裙，手里一支立麦。"""
import numpy as np
from sdf import *
from kit import Hero, ss, noise3, hexc
from aegis import limb, star
from common import *
SKIN, HAIR, HAIR2, HAIR3 = hexc("fbd6c4"), hexc("8a4bf0"), hexc("ff9df0"), hexc("4a1fa8")
PINK, PINK2, WHITE, INK, INK2, NEON, NEON2 = hexc("ff5fb4"), hexc("ffb0dc"), hexc("fdf7ff"), hexc("241a48"), hexc("4a3a86"), hexc("ff7df0"), hexc("8ff4ff")
PT = [np.array(q) for q in ((.40, .10, 2.12), (.74, .16, 2.06), (.90, .20, 1.66), (.80, .22, 1.20), (.92, .20, .76))]

def build():
    H = Hero("echo"); H.bones = [(f"pony{i + 1}", tuple(PT[i]), tuple(PT[i + 1]), "head" if i == 0 else f"pony{i}") for i in range(4)]
    tr = U(ell((0, 0, 1.00), (.228, .172, .205)), cone((0, 0, .92), (0, 0, .70), .162, .150), ell((0, 0, .60), (.190, .165, .120)), k=.09)
    H.add("top", tr, (-.30, -.26, .44), (.30, .26, 1.23), body_w, .0125, 900)
    # ---- a short, wide jacket that slides off one shoulder
    jk = lathe([(.11, 1.245), (.235, 1.205), (.310, 1.09), (.330, .960), (.318, .870), (.285, .845), (.24, .92)], sq=(1.0, .84), rd=.022)
    gap = lambda p: np.abs(p[:, 0]) - (.080 + .090 * ss(.90, 1.20, p[:, 2]))
    H.add("jacket", S(jk, lambda p: np.maximum(gap(p), p[:, 1]), off(tr, .008), k=.02), (-.40, -.34, .80), (.40, .34, 1.29), body_w, .0115, 2000)
    H.add("jacket_rim", I(shell(off(jk, .005), .019), rbox((0, 0, .872), (.8, .8, .034), .012), lambda p: -np.maximum(gap(p), p[:, 1]), k=.012), (-.42, -.36, .81), (.42, .36, .94), body_w, .0095, 1000)
    H.add("collar", S(U(torus((0, .02, 1.255), .195, .058, sq=(1.14, 1.0))), lambda p: np.maximum(np.abs(p[:, 0]) - .095, p[:, 1]), k=.02), (-.34, -.30, 1.16), (.34, .34, 1.36), "chest", .010, 640)
    H.add("choker", torus((0, -.005, 1.262), .128, .020), (-.18, -.18, 1.22), (.18, .18, 1.31), "chest", .008, 300)
    # ---- pleated skirt, two layers
    sk = lathe([(.17, .735), (.205, .720), (.262, .600), (.345, .470), (.350, .450), (.322, .440), (.20, .58)], sq=(1.0, .90), rd=.010)
    pl = lambda p: ((np.arctan2(p[:, 0], p[:, 1]) * 18 / (2 * np.pi)) % 1)
    H.add("skirt", lambda p: sk(p) + .026 * np.abs(pl(p) - .5) * (1 - ss(.56, .73, p[:, 2])) * 1.2, (-.42, -.38, .40), (.42, .38, .78), lambda v: {"hips": ss(.48, .66, v[:, 2]) * .7 + .3, "upperleg.l": (1 - (ss(.48, .66, v[:, 2]) * .7 + .3)) * ss(-.14, .14, v[:, 0]), "upperleg.r": (1 - (ss(.48, .66, v[:, 2]) * .7 + .3)) * (1 - ss(-.14, .14, v[:, 0]))}, .0100, 2300)
    H.add("belt", torus((0, 0, .728), .190, .032, sq=(1.0, .88)), (-.28, -.26, .67), (.28, .26, .79), "hips", .0095, 460)
    H.add("eq", U(*[rbox((-.060 + .030 * i, -.176, .728), (.010, .012, h), .006) for i, h in enumerate((.022, .042, .030, .050, .024))]), (-.10, -.21, .66), (.10, -.14, .80), "hips", .0060, 420)
    # ---- legs: shorts, bare knee, tall boots with thick soles
    H.add("thigh", cone((.150, 0, .56), (.171, 0, .32), .098, .078), (.02, -.14, .24), (.30, .14, .66), limb("lowerleg.l", "upperleg.l", .26, .36, 2), .012, 300, True)
    bt = U(lathe([(.108, .375), (.114, .355), (.092, .20), (.094, .10)], (.171, .010, 0), rd=.010), ell((.171, -.115, .095), (.100, .168, .088)), ell((.171, .01, .105), (.100, .118, .105)), k=.04)
    bw = lambda v: {"lowerleg.l": ss(.16, .24, v[:, 2]), "foot.l": (1 - ss(.16, .24, v[:, 2])) * ss(-.20, -.09, v[:, 1]), "toes.l": (1 - ss(.16, .24, v[:, 2])) * (1 - ss(-.20, -.09, v[:, 1]))}
    H.add("boot", I(bt, half((0, 0, -1), -.035), k=.015), (.03, -.32, .02), (.32, .18, .42), bw, .0105, 900, True)
    H.add("sole", I(U(ell((.171, -.115, .040), (.114, .182, .090)), ell((.171, .01, .040), (.114, .134, .090)), k=.04), half((0, 0, 1), .058), half((0, 0, -1), .0), k=.012), (.03, -.34, -.02), (.32, .18, .08), foot_w, .0100, 460, True)
    H.add("lamp", U(torus((.171, .010, .345), .112, .012), torus((.171, .008, .285), .106, .012)), (.03, -.14, .25), (.31, .16, .38), "lowerleg.l", .0075, 560, True)
    # ---- arms: huge soft sleeves
    sl = U(ell((.265, 0, 1.118), (.140, .142, .135)), cone((.27, 0, 1.112), (.48, 0, 1.100), .128, .130), ell((.585, 0, 1.090), (.150, .148, .145)), k=.05)
    H.add("sleeve", lambda p: sl(p) + .008 * np.sin(p[:, 0] * 40 + p[:, 2] * 12), (.10, -.2, .90), (.78, .2, 1.30), limb("upperarm.l", "lowerarm.l", .38, .52), .0120, 900, True)
    H.add("cuff", U(cyl((.715, 0, 1.098), .082, .026, .014, axis=0)), (.66, -.12, .98), (.77, .12, 1.22), "lowerarm.l", .009, 300, True)
    hands(H)
    face(H)
    # ---- hair: straight bangs, long sides, a ponytail swept to her left
    scalp = I(off(SKULL, .055), U(half((0, .55, -1), -1.80), half((0, -1, 0), -.12), k=.06), half((0, 0, -1), -1.40), k=.03)
    L = [lock([(x, -.25, 2.14), (x * 1.55 + .01, -.470 + .55 * x * x * 4 * .35, 1.99), (x * 1.75 + .02, -.500 + .9 * x * x, zz)], [.110, .084, .012], .6) for x, zz in ((-.17, 1.735), (-.09, 1.775), (0, 1.760), (.09, 1.785), (.17, 1.730))]
    for s in (1, -1):
        L += [lock([(.28 * s, -.05, 2.04), (.455 * s, -.13, 1.84), (.465 * s, -.21, 1.58), (.420 * s, -.27, 1.30)], [.135, .100, .075, .030], .62, (1, 0, 0)), lock([(.24 * s, .26, 1.98), (.37 * s, .34, 1.72), (.35 * s, .36, 1.42), (.30 * s, .34, 1.26)], [.16, .13, .10, .03], .7, (.6 * s, 1, 0))]
    L += [lock([(0, .34, 1.98), (0, .46, 1.70), (0, .44, 1.42), (0, .41, 1.24)], [.18, .15, .12, .03], .7)]
    grain = lambda p: .0035 * np.sin(np.arctan2(p[:, 0], -(p[:, 1] - .05)) * 30 + p[:, 2] * 3)
    H.add("hair", lambda p, f=U(scalp, *L, k=.045): f(p) + grain(p), (-.62, -.62, 1.18), (.62, .62, 2.32), "head", .0135, 3800, uvk=1.1)
    q = [PT[0], PT[1] + (-.10, 0, .10), PT[1] + (.10, .02, -.12), PT[2] + (.03, 0, 0), PT[3], PT[4] + (-.02, 0, .06), PT[4] + (.12, -.02, -.12)]
    pony = U(path([tuple(v) for v in q], [.085, .135, .165, .160, .140, .100, .008], .05, ((0, 1, 0), .74)),
        path([tuple(PT[1] + (.12, .04, -.10)), tuple(PT[2] + (.20, .03, .08)), tuple(PT[2] + (.17, .03, -.20)), tuple(PT[2] + (.32, .0, -.38))], [.08, .092, .070, .006], .03, ((0, 1, 0), .7)),
        path([tuple(PT[2] + (-.08, -.03, .02)), tuple(PT[3] + (-.16, -.03, .10)), tuple(PT[3] + (-.14, -.03, -.12)), tuple(PT[3] + (-.28, -.05, -.30))], [.07, .088, .064, .006], .03, ((0, 1, 0), .7)), k=.03)
    def pw(v): t = np.interp(-v[:, 2] + .55 * np.clip(.62 - v[:, 0], 0, 1), [-2.10, -2.00, -1.66, -1.20, -.76], np.arange(5.0)); return {f"pony{i + 1}": np.clip(1 - np.abs(np.clip(t - .5, 0, 3) - i), 0, 1) for i in range(4)}
    H.add("pony", lambda p: pony(p) + .006 * np.sin(p[:, 0] * 44 + p[:, 2] * 7), (.24, -.12, .50), (1.36, .48, 2.36), pw, .0135, 2700)
    H.add("tie", U(torus((.445, .105, 2.105), .098, .038, axis=0)), (.36, -.08, 1.94), (.53, .28, 2.28), "head", .0095, 420)
    H.add("star5", rot(mv(plate(star(.125, .055, 5), 0, .032, .018), (.46, -.075, 2.17)), 2, 40, (.46, -.075, 2.17)), (.28, -.24, 2.0), (.64, .10, 2.34), "head", .0085, 360)
    # ---- the headphones: a band, two cups with rings of light, cat ears that are loudspeakers
    bd = I(torus((0, .02, 1.74), .555, .042, axis=1), half((0, 0, -1), -1.80))
    H.add("band", U(bd, I(torus((0, .02, 1.74), .555, .066, axis=1), half((0, 0, -1), -2.17)), k=.02), (-.66, -.10, 1.76), (.66, .14, 2.40), "head", .0110, 1000)
    for s in (1, -1):
        H.add("cup", U(cyl((.520 * s, .02, 1.69), .185, .060, .035, axis=0), cyl((.470 * s, .02, 1.69), .150, .050, .030, axis=0), k=.02), (min(.38 * s, .62 * s), -.20, 1.46), (max(.38 * s, .62 * s), .24, 1.92), "head", .0110, 760)
        H.add("lamp", U(torus((.582 * s, .02, 1.69), .128, .017, axis=0), ell((.585 * s, .02, 1.69), (.018, .052, .052))), (min(.54 * s, .63 * s), -.16, 1.52), (max(.54 * s, .63 * s), .20, 1.86), "head", .0085, 620)
        e0, e1 = np.array([.300 * s, .02, 2.200]), np.array([.430 * s, .0, 2.480])
        H.add("cup", S(cone(e0, e1, .140, .012), ell(tuple((e0 + e1) / 2 + (0, -.120, -.02)), (.072, .070, .100)), k=.012), (min(.12 * s, .56 * s), -.16, 2.04), (max(.12 * s, .56 * s), .18, 2.54), "head", .0100, 560)
        H.add("lamp", ell(tuple((e0 + e1) / 2 + (0, -.060, -.03)), (.050, .022, .072)), (min(.24 * s, .48 * s), -.12, 2.20), (max(.24 * s, .48 * s), .02, 2.44), "head", .0085, 200)
    H.add("mic", U(path([(-.50, -.10, 1.60), (-.46, -.36, 1.50), (-.30, -.47, 1.475)], [.012, .012, .012], .01), sph((-.285, -.475, 1.475), .030), k=.006), (-.56, -.54, 1.40), (-.22, -.04, 1.66), "head", .0070, 260)
    # ---- the microphone: a stand, a big retro head, bars of sound floating round it
    W = lambda f: (lambda p: f(loc(p))); b0, b1 = G + (-.40, -1.62, -.40), G + (.40, .90, .40)
    pole = cone((0, 0, -.72), (0, 0, .92), .027, .027); H.add("st_pole", W(lambda q: pole(q) + .003 * np.sin(q[:, 2] * 30)), G + (-.07, -.98, -.07), G + (.07, .78, .07), "handslot.r", .0085, 460)
    H.add("st_base", W(U(cyl((0, 0, -.74), .120, .022, .014), cone((0, 0, -.73), (0, 0, -.64), .060, .026), cyl((0, 0, .16), .036, .026, .010), cyl((0, 0, -.16), .036, .026, .010), cyl((0, 0, .90), .046, .040, .014), k=.01)), G + (-.16, -.98, -.16), G + (.16, .80, .16), "handslot.r", .0090, 900)
    hd = rbox((0, 0, 1.10), (.120, .100, .165), .085); H.add("st_head", W(lambda q: hd(q) + .010 * (np.abs(((q[:, 2] - 1.10) * 13) % 1 - .5) < .14) * (np.abs(q[:, 0]) > .022)), G + (-.18, -1.32, -.16), G + (.18, -.88, .16), "handslot.r", .0085, 1300)
    H.add("st_neon", W(U(torus((0, 0, 1.10), .150, .016, axis=1, sq=(1.0, 1.0)), rbox((0, 0, 1.10), (.016, .108, .172), .012))), G + (-.22, -1.36, -.16), G + (.22, -.88, .16), "handslot.r", .0080, 760)
    H.add("bar", W(U(*[rbox((.265 * np.cos(a), .265 * np.sin(a) * .55, 1.10), (.020, .020, h), .010) for a, h in ((.35, .085), (1.05, .130), (2.09, .115), (2.79, .070), (3.75, .10), (5.67, .12))])), b0, b1, "handslot.r", .0090, 760)
    return H

GLOSS = {"band": .6, "cup": .65, "hair": .35, "pony": .35, "boot": .45, "st_pole": .7, "st_base": .8, "st_head": .9, "jacket": .2, "star5": .9}
LEG = ("boot", "sole", "thigh")
def paint(name, p, n, ao):
    c = np.empty_like(p); gloss = np.full(len(p), GLOSS.get(name, .0)); glow = np.zeros(len(p)); x, y, z = p.T
    if name in ("face", "ear", "nose"): skin(c, p, name, SKIN, (HAIR3, 1.815, .034, .0115), "ff86a8", "smile")
    elif name in ("hand", "thigh"): c[:] = SKIN * (1 if name == "hand" else .97)
    elif name == "hair":
        c[:] = HAIR; hi = 1.985 + .026 * np.sin(np.arctan2(x, -y) * 13); k = np.exp(-((z - hi) / .055) ** 2) * ss(.1, .6, np.hypot(x, y) / .6); c += (HAIR2 - c) * (k * .90)[:, None]; c += (HAIR3 - c) * ((1 - ss(1.36, 1.74, z)) * .45)[:, None]
        k = (x < -.30) * (y < .0) * ss(1.86, 1.60, z) if False else ((x < -.36) & (y < -.05)) * (1 - ss(1.60, 1.84, z)); c += (NEON - c) * (k * .75)[:, None]
        c += (HAIR3 - c) * (ss(.60, .98, np.sin(np.arctan2(x, -(y - .05)) * 30 + z * 3)) * .25)[:, None]
    elif name == "pony":
        c[:] = HAIR; k = 1 - ss(.72, 1.62, z + .05 * np.sin(x * 26)); c += (NEON - c) * (k * .85)[:, None]; k = 1 - ss(.62, .86, z + .04 * np.sin(x * 34)); c += (hexc("ffe0fa") - c) * (k * .7)[:, None]; k = ss(.50, .98, np.sin(x * 44 + z * 7)); c += (HAIR2 - c) * (k * .40)[:, None]; k = np.exp(-((z - 1.98) / .07) ** 2); c += (HAIR2 - c) * (k * .6)[:, None]
    elif name == "tie": c[:] = NEON2; glow[:] = .5
    elif name == "star5": gold(c, gloss, n)
    elif name in ("band", "cup"): c[:] = WHITE; c += (hexc("c9b8f0") - c) * (1 - ss(-.6, .5, n[:, 2]))[:, None] * .8; k = (np.abs(y - .02) < .012) * (name == "band") * (z > 2.1); c += (PINK - c) * k[:, None]
    elif name in ("lamp", "eq", "bar", "st_neon"): c[:] = NEON; k = ss(.0, 1.0, noise3(p, np.array([6., 6., 6.]), 3)); c += (NEON2 - c) * (k * (.85 if name in ("bar", "eq") else .15))[:, None]; glow[:] = .85
    elif name == "mic": c[:] = INK
    elif name == "top": c[:] = INK; k = band(z, .985, .010) + band(z, .945, .006); c += (NEON - c) * np.clip(k, 0, 1)[:, None]; c = np.where((z < .845)[:, None] & (z > .74)[:, None], SKIN * .97, c)
    elif name in ("jacket", "sleeve", "collar"):
        c[:] = PINK; c += (PINK2 - c) * (ss(.1, .98, n[:, 2]) * .45)[:, None]
        if name == "jacket":
            r = np.hypot(x, (z - 1.06)) ; k = (y > 0) * (band(r, .115, .010) + band(r, .070, .008) + (r < .030)); c += (WHITE - c) * np.clip(k, 0, 1)[:, None]                                            # rings of sound on her back
            inside = (x * n[:, 0] + y * n[:, 1]) < 0; c = np.where(inside[:, None], INK2, c)
        if name == "sleeve": q = np.abs(x); k = band(q, .470, .020) + band(q, .420, .008); c += (WHITE - c) * np.clip(k, 0, 1)[:, None]
        if name == "collar": c[:] = INK2
    elif name in ("jacket_rim", "cuff"): c[:] = INK; k = np.abs((np.arctan2(x, y) * 24 / np.pi if name == "jacket_rim" else np.arctan2(y, z - 1.098) * 10 / np.pi) % 1 - .5) < .12; c = np.where(k[:, None], INK2, c)
    elif name == "choker": c[:] = INK
    elif name == "skirt": q = (np.arctan2(x, y) * 18 / (2 * np.pi)) % 1; c[:] = INK2; c += (HAIR3 - c) * ((q > .5) * .8)[:, None]; k = band(z, .490, .010); c += (NEON - c) * k[:, None]; glow[:] = .4 * k
    elif name == "belt": c[:] = WHITE
    elif name == "boot": c[:] = WHITE; c += (hexc("cbbdf2") - c) * (1 - ss(-.4, .6, n[:, 2]))[:, None] * .7; k = (np.abs(x) - .171 < .012) & (np.abs(x) - .171 > -.012) & (y < 0) & (z > .12); c += (PINK - c) * k[:, None]
    elif name == "sole": c[:] = PINK
    elif name in ("st_pole", "st_base"): c[:] = INK2; c += (hexc("c8baf4") - c) * (ss(.0, .95, n[:, 2]) * .6)[:, None]
    elif name == "st_head": c[:] = hexc("d9d2ee"); q = loc(p); k = np.abs(((q[:, 2] - 1.10) * 13) % 1 - .5) < .16; c = np.where(k[:, None], INK2, c); c += (WHITE - c) * (ss(.2, .95, n[:, 2]) * .4)[:, None]
    return np.clip(c, 0, 1), gloss, glow
EYES = dict(FACE_EYES)
