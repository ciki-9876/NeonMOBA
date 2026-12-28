"""鹰隼：戴鹰头兜帽的猎手。羽毛披风、皮甲、一支比人还长的步枪。"""
import numpy as np
from sdf import *
from kit import Hero, ss, noise3, hexc
from aegis import limb, chain_w
from common import *
SKIN, HOOD, HOOD2, CREAM, BEAK, BEAK2 = hexc("f1c39a"), hexc("7a4a26"), hexc("b9793c"), hexc("f6ead2"), hexc("ffc22e"), hexc("e08a12")
LEATHER, LEATHER2, SHIRT, PANTS, STEEL, STEEL2, WOOD, WOOD2, TEAL = hexc("5b3822"), hexc("94603a"), hexc("2f6f73"), hexc("40362f"), hexc("3a3f4e"), hexc("9aa4ba"), hexc("8a4f28"), hexc("c98648"), hexc("49d6c8")

def feather(a, b, w, th=.014, ax=(0, 1, 0)):
    """one broad feather from a to b"""
    a, b = np.asarray(a, float), np.asarray(b, float); m = a + (b - a) * .55
    return path([tuple(a), tuple(m), tuple(b)], [w * .55, w, w * .16], .02, (ax, max(.16, th / w)))

def build():
    H = Hero("falcon")
    H.bones = [("cloak1", (0, .26, 1.10), (0, .36, .84), "chest"), ("cloak2", (0, .36, .84), (0, .46, .56), "cloak1"), ("cloak3", (0, .46, .56), (0, .54, .30), "cloak2")]
    tr = U(ell((0, 0, 1.00), (.250, .185, .215)), cone((0, 0, .92), (0, 0, .66), .184, .176), ell((0, 0, .57), (.215, .185, .150)), k=.09)
    H.add("shirt", tr, (-.32, -.28, .4), (.32, .28, 1.25), body_w, .013, 900)
    vt = S(off(tr, .024), rbox((0, 0, 1.24), (.6, .6, .09), .02), rbox((0, 0, .52), (.6, .6, .115), .02), lambda p: np.maximum(np.abs(p[:, 0]) - (.016 + .09 * ss(1.0, 1.2, p[:, 2])), p[:, 1]), k=.02)
    H.add("vest", vt, (-.36, -.32, .58), (.36, .32, 1.22), body_w, .0115, 1500)
    H.add("strap", U(I(shell(off(tr, .046), .016), lambda p: np.abs(p[:, 0] * .72 + (p[:, 2] - .92) * .70) - .036, lambda p: p[:, 1] - .30)), (-.38, -.34, .60), (.38, .34, 1.24), body_w, .0095, 1000)
    for i in range(4):
        t = -.12 + .08 * i; H.add("shell", cone((t * 1.0 + .02, -.262 + .018 * abs(i - 1.5), .92 - t * 1.03 - .045), (t * 1.0 + .02, -.262 + .018 * abs(i - 1.5), .92 - t * 1.03 + .040), .023, .023), (t - .05, -.32, .92 - t * 1.03 - .1), (t + .09, -.20, .92 - t * 1.03 + .1), body_w, .0075, 130)
    H.add("belt", torus((0, 0, .650), .224, .036, sq=(1.0, .86)), (-.32, -.3, .58), (.32, .3, .72), "hips", .010, 560)
    H.add("buckle", rbox((0, -.232, .650), (.052, .022, .046), .012), (-.09, -.28, .58), (.09, -.18, .72), "hips", .0075, 180)
    for s in (1, -1): H.add("pouch", U(rbox((.225 * s, -.075, .585), (.062, .075, .072), .025), rbox((.232 * s, -.082, .625), (.066, .080, .030), .018), k=.006), (.225 * s - .1, -.19, .48), (.225 * s + .1, .03, .69), "hips", .0095, 340)
    # ---- legs
    H.add("pants", U(cone((.140, 0, .55), (.171, 0, .34), .120, .108), cone((.171, 0, .34), (.171, .01, .16), .108, .088), k=.05), (-.02, -.2, .06), (.36, .2, .72), limb("lowerleg.l", "upperleg.l", .24, .36, 2), .012, 520, True)
    boots(H, .285, 1.04)
    H.add("cuff", torus((.171, .01, .275), .100, .026), (.02, -.16, .22), (.32, .18, .33), "lowerleg.l", .009, 360, True)
    H.add("kneepad", mv(plate(smooth_poly([(-.06, .07), (.06, .07), (.07, -.02), (0, -.09), (-.07, -.02)], 1), -.118, .022, .012), (.171, 0, .375)), (.07, -.18, .26), (.27, -.06, .48), "lowerleg.l", .0085, 200, True)
    # ---- arms: rolled sleeves, long gauntlets
    H.add("sleeve", U(ell((.255, 0, 1.112), (.108, .110, .108)), cone((.26, 0, 1.107), (.46, .005, 1.107), .092, .080), cone((.46, .005, 1.107), (.66, 0, 1.107), .080, .066), k=.03), (.12, -.2, .95), (.74, .2, 1.26), limb("upperarm.l", "lowerarm.l", .38, .52), .011, 700, True)
    fr = lambda f: (lambda p: f(np.stack([p[:, 1], p[:, 2] - 1.107, -(p[:, 0] - .625)], -1)))
    H.add("bracer", fr(lathe([(.108, .110), (.116, .095), (.090, -.065), (.082, -.080)], rd=.010)), (.46, -.16, .95), (.74, .16, 1.27), "lowerarm.l", .0095, 560, True)
    H.add("lace", U(*[fr(torus((0, 0, h), .104 - .1 * (.06 - h) * .9, .009)) for h in (.055, .010, -.035)]), (.48, -.15, .96), (.72, .15, 1.25), "lowerarm.l", .0070, 760, True)
    hands(H)
    # ---- face in the shade of the hood
    face(H, False)
    hood = U(ell((0, .040, 1.775), (.535, .520, .520)), ell((0, .16, 1.46), (.420, .360, .280)), k=.14)
    opening = U(ell((0, -.56, 1.645), (.400, .420, .300)), ell((0, -.48, 1.42), (.300, .330, .220)), k=.10)
    H.add("hood", S(I(hood, half((0, 0, -1), -1.235), k=.02), opening, off(SKULL, .012), k=.030), (-.60, -.60, 1.18), (.60, .60, 2.34), "head", .0135, 3600, uvk=1.15)
    H.add("hood_rim", I(shell(off(opening, .006), .030), shell(off(hood, .002), .034), k=.02), (-.56, -.60, 1.18), (.56, .20, 2.04), "head", .0110, 1400)
    # the hawk on it: brow, beak, two fierce eyes, a crest of feathers
    bk = path([(0, -.36, 2.165), (0, -.560, 2.085), (0, -.660, 1.960), (0, -.655, 1.860)], [.120, .102, .060, .008], .04, ((1, 0, 0), .86))
    H.add("beak", bk, (-.18, -.74, 1.82), (.18, -.24, 2.34), "head", .0105, 760)
    for s in (1, -1):
        H.add("hawk_eye", ell((.225 * s, -.405, 2.055), (.086, .052, .086)), (.225 * s - .12, -.49, 1.94), (.225 * s + .12, -.32, 2.17), "head", .0095, 260)
        H.add("brow", path([(.08 * s, -.445, 2.115), (.23 * s, -.420, 2.165), (.40 * s, -.285, 2.150)], [.040, .048, .016], .02), (min(.02 * s, .46 * s), -.52, 2.04), (max(.02 * s, .46 * s), -.20, 2.26), "head", .0095, 300)
        cr = [((.16 * s, -.10, 2.22), (.34 * s, .10, 2.66), .092), ((.26 * s, .02, 2.16), (.52 * s, .22, 2.50), .080), ((.08 * s, .04, 2.26), (.16 * s, .34, 2.60), .080)]
        H.add("crest", U(*[feather(a, b, w, .030, (.75 * s, -.4, .1)) for a, b, w in cr], k=.012), (min(0, .62 * s), -.24, 2.02), (max(0, .62 * s), .46, 2.74), "head", .0110, 820)
    # ---- a collar and a cloak of feathers, laid in rows like slates
    F = []
    for i in range(11):
        a = -np.pi + 2 * np.pi * (i + .5) / 11
        if abs(a) < .45: continue
        o = np.array([np.sin(a), -np.cos(a) * .86, 0]); F.append(feather(o * .20 + (0, 0, 1.275), o * .435 + (0, 0, 1.055), .092, .022, tuple(o * .8 + (0, 0, .6))))
    H.add("mantle", U(torus((0, .01, 1.255), .215, .062, sq=(1.12, 1.0)), *F, k=.012), (-.54, -.46, .96), (.54, .50, 1.36), "chest", .0115, 2400)
    R_ = []
    for r in range(4):
        n_ = 4 + r % 2; z1 = 1.16 - r * .215; w_ = .150 + .035 * r
        for i in range(n_):
            u = (i - (n_ - 1) / 2) / ((n_ - 1) / 2); t0, t1 = np.clip((1.16 - z1) / .92, 0, 1), np.clip((1.16 - z1 + .36) / .92, 0, 1.05)
            f0 = lambda t, u, lift: np.array([u * (w_ + .10 * t + .03), .255 + .27 * t + lift - .10 * u * u, 1.16 - .92 * t])
            R_.append((r, feather(f0(t0, u, .012 * (4 - r)), f0(t1, u * 1.08, .012 * (4 - r) + .030), .108, .017, (0, 1, .28))))
    H.add("cloak", U(*[f for r, f in R_], k=.008), (-.52, .10, .14), (.52, .74, 1.24), chain_w(["cloak3", "cloak2", "cloak1"], [.42, .70, .97]), .0120, 4200)
    # ---- the rifle: stock behind the hand, a long barrel, a scope with a glowing lens
    W = lambda f: (lambda p: f(loc(p))); b0, b1 = G + (-.14, -1.90, -.24), G + (.14, .66, .30)
    stk = lambda q: poly2(q[:, [2, 1]], smooth_poly([(-.56, .055), (-.56, -.165), (-.44, -.150), (-.22, -.060), (-.10, -.050), (.04, -.030), (.52, -.022), (.56, .030), (.10, .050), (-.12, .045), (-.30, .062)], 1))
    H.add("rf_wood", W(lambda q: np.sqrt(np.maximum(stk(q) + .02, 0) ** 2 + np.maximum(np.abs(q[:, 0]) - .024, 0) ** 2) - .020), b0, b1, "handslot.r", .0100, 900)
    H.add("rf_steel", W(U(cone((0, .052, .02), (0, .052, 1.62), .034, .025), rbox((0, .040, .10), (.036, .044, .170), .014), cone((.03, .055, .02), (.098, .035, -.02), .013, .013), sph((.104, .033, -.022), .024), rbox((0, -.070, .02), (.012, .030, .060), .008), k=.006)), b0, b1, "handslot.r", .0085, 1100)
    H.add("rf_gold", W(U(cyl((0, .052, 1.62), .050, .062, .016), cyl((0, .052, .62), .044, .022, .010), cyl((0, .052, 1.10), .038, .018, .008), rbox((0, -.052, -.565), (.034, .118, .014), .010), k=.004)), b0, b1, "handslot.r", .0085, 780)
    H.add("rf_scope", W(U(cyl((0, .160, .10), .042, .200, .010), cone((0, .160, .27), (0, .160, .34), .046, .062), cone((0, .160, -.08), (0, .160, -.13), .044, .054), cone((0, .075, .02), (0, .14, .02), .018, .018), cone((0, .075, .20), (0, .14, .20), .018, .018), k=.008)), b0, b1, "handslot.r", .0085, 820)
    H.add("rf_lens", W(ell((0, .160, .392), (.052, .052, .020))), b0, b1, "handslot.r", .0085, 160)
    H.add("rf_wrap", W(U(*[rot(torus((0, .008, z), .062, .013, sq=(.78, 1.0)), 0, 9, (0, 0, z)) for z in (.36, .39, .42, .45)])), b0, b1, "handslot.r", .0075, 760)
    H.add("charm", W(U(feather((.028, -.03, .50), (.045, -.235, .54), .036, .010, (1, 0, 0)), feather((-.012, -.03, .47), (-.020, -.200, .44), .032, .010, (1, 0, 0)))), b0, b1, "handslot.r", .0075, 380)
    return H

GLOSS = {"rf_steel": .8, "rf_scope": .7, "rf_wood": .35, "beak": .45, "boot": .3, "bracer": .25, "vest": .2, "rf_lens": 1.0, "hawk_eye": .6}
GOLDS = ("buckle", "rf_gold", "shell", "lace")
LEG = ("boot", "pants", "kneepad")
def barbs(p, axis, f=70.): return .5 + .5 * np.sin(p @ np.asarray(axis, float) * f)

def paint(name, p, n, ao):
    c = np.empty_like(p); gloss = np.full(len(p), GLOSS.get(name, .0)); glow = np.zeros(len(p)); x, y, z = p.T
    if name in GOLDS: gold(c, gloss, n)
    elif name in ("face", "nose"): skin(c, p, name, SKIN, (hexc("4a2c18"), 1.800, .040, .0150), "ff8a66", "smirk", 1.76); k = ss(.30, .42, np.abs(x)) * .35; c += (SKIN * .55 - c) * k[:, None]
    elif name == "hand": c[:] = LEATHER * 1.05
    elif name == "hood":
        c[:] = HOOD; q = noise3(p, np.array([13., 13., 9.]), 4); c += (HOOD2 - c) * (ss(.35, .75, q) * .55)[:, None]
        a = np.arctan2(x, -y); row = np.floor(z * 10); u = ((a * 7 + .5 * (row % 2)) % 1) - .5; v = (z * 10) % 1; d = np.hypot(u * 1.1, v - .95); k = band(d, .62, .05, .06); c *= (1 - .32 * k)[:, None]            # rows of small feathers
        k = ss(2.02, 2.20, z) * ss(-.05, -.35, y) if False else ss(2.00, 2.18, z) * (1 - ss(-.30, .02, y)); c += (CREAM - c) * (k * .85)[:, None]
        k = 1 - ss(1.24, 1.42, z); c += (LEATHER - c) * (k * .4)[:, None]
    elif name == "hood_rim": c[:] = CREAM; c += (hexc("d9bf94") - c) * (ss(.3, .9, noise3(p, np.array([26., 26., 26.]), 3)) * .6)[:, None]
    elif name == "beak": c[:] = BEAK; c += (BEAK2 - c) * (1 - ss(-.3, .6, n[:, 2]))[:, None]; k = 1 - ss(1.90, 1.97, z); c += (hexc("4a3524") - c) * (k * .8)[:, None]; k = (np.hypot(y + .47, z - 2.115) < .022) & (np.abs(n[:, 0]) > .5); c = np.where(k[:, None], hexc("4a2c10"), c)
    elif name == "hawk_eye":
        cx = .225 * np.sign(x); r = np.hypot(x - cx, z - 2.055); c[:] = hexc("2a1a12"); k = 1 - ss(.066, .071, r); c += (hexc("ffd23e") - c) * k[:, None]; k = 1 - ss(.034, .038, r); c += (hexc("1a1010") - c) * k[:, None]; k = 1 - ss(.012, .016, np.hypot(x - cx + .020, z - 2.080)); c += (1 - c) * k[:, None]; glow[:] = .12
    elif name == "brow": c[:] = LEATHER * .75
    elif name in ("crest", "mantle", "cloak", "charm"):
        q = noise3(p, np.array([9., 9., 5.]), 6)
        if name == "crest": c[:] = HOOD; k = ss(2.34, 2.58, z); c += (CREAM - c) * k[:, None]; k = band(z, 2.40, .018); c += (LEATHER * .6 - c) * k[:, None]
        elif name == "charm": c[:] = TEAL; k = 1 - ss(-.17, -.10, loc(p)[:, 1]); c += (CREAM - c) * k[:, None]
        elif name == "mantle": c[:] = HOOD2; k = 1 - ss(1.07, 1.16, z); c += (CREAM - c) * (k * .9)[:, None]; k = band(z, 1.150, .012); c += (LEATHER * .6 - c) * (k * .8)[:, None]
        else:
            t = (1.16 - z) / .215; f_ = t % 1; row = np.floor(t); c[:] = HOOD; c += (HOOD2 - c) * ((row % 2) * .55 + q * .25)[:, None]; k = ss(.60, .78, f_); c += (CREAM - c) * (k * .80)[:, None]; k = band(f_, .56, .055, .05); c += (LEATHER * .55 - c) * (k * .85)[:, None]
            c = np.where((n[:, 1] < -.25)[:, None], SHIRT * .75, c)
        c *= (.88 + .16 * barbs(p, (.5, .3, 1.), 150.))[:, None]
    elif name in ("shirt", "sleeve"): c[:] = SHIRT; c += (hexc("57a39c") - c) * (ss(.1, .95, n[:, 2]) * .35)[:, None]
    elif name in ("vest", "bracer", "kneepad", "strap", "pouch", "cuff"):
        c[:] = LEATHER if name in ("strap", "kneepad") else LEATHER2; q = noise3(p, np.array([20., 20., 20.]), 5); c *= (.86 + .24 * q)[:, None]
        if name == "vest": k = band(np.abs(x), .055 + .0 * z, .005) * (y < 0); c += (CREAM - c) * (k * (np.abs((z * 26) % 1 - .5) < .28))[:, None] * .8
        if name == "cuff": c[:] = CREAM * .95
    elif name == "belt": c[:] = LEATHER * .8
    elif name == "pants": c[:] = PANTS
    elif name == "boot": c[:] = LEATHER * .95; c += (hexc("2b1c12") - c) * band(z, .010, .012)[:, None]
    elif name == "rf_wood": c[:] = WOOD; q = noise3(p, np.array([40., 5., 40.]), 4); c += (WOOD2 - c) * (q * .55)[:, None]
    elif name in ("rf_steel", "rf_scope"): c[:] = STEEL; c += (STEEL2 - c) * (ss(.1, .98, n[:, 2]) * .65)[:, None]
    elif name == "rf_wrap": c[:] = TEAL * .75
    elif name == "rf_lens": c[:] = TEAL; c += (hexc("eafffb") - c) * (ss(.2, .9, n[:, 2]) * .7)[:, None]; glow[:] = .9
    return np.clip(c, 0, 1), gloss, glow
EYES = dict(FACE_EYES)
