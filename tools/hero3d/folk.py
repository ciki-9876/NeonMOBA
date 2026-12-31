"""网吧里的人：周叔、教练、老人、客人，和还没有专属模型的队员。身板和选手一样（players.py），衣服、发型不同；
   mask 的蓝色通道标出衣服 / 头发 / 皮肤，游戏里可以换色，一个模型能当好几个人用。   build.py p_zhou p_qin f_tie tm_slick ..."""
import numpy as np
from sdf import *
from kit import Hero, ss, noise3, hexc
import players as PL
from players import strands, SKULL, band, flame, body_w, NAVY, FLAME, WHITE, INK
from aegis import limb
SPEC = {
    # wear: what the trunk is dressed in; c = main cloth, c2 = second colour, inn = what shows under it, pants, shoe
    "p_zhou": dict(skin="e3ac86", hair="b9b4c4", hair2="e4e0ec", style="bald", b=1.20, wear="vest", c="7a5236", c2="5c3c28", inn="ece4d4", pants="4a4a58", shoe="4a342c", glasses="4a3a30", stash="b9b4c4", brow=.016, browc="8d8798", mouth="flat", eyes=("4a2c1c", "a8683a", "2a1c18"), old=True, belly=0.05),
    "p_qin": dict(skin="f6d0b2", hair="2a1f2e", hair2="7a5a80", style="bob", b=0.92, wear="coat", c="a22a42", c2="7c1c32", inn="f6f2f4", pants="2b2838", shoe="2b2838", earring="ffd36a", brow=.010, mouth="flat", eyes=("5a2a2a", "c87a5a", "1d1420")),
    "p_oldman": dict(skin="d8a985", hair="e4e2ea", hair2="ffffff", style="bald", b=1.02, wear="vest", c="4f5f4c", c2="3a4838", inn="c8c2ac", pants="5a5448", shoe="3a3430", glasses="3a3448", beard="e8e6ee", brow=.015, browc="d8d6de", mouth="none", eyes=("4a3a2c", "9a7a5a", "2a2420"), old=True),
    "p_coach": dict(skin="efc4a0", hair="3a3440", hair2="8a8494", style="slick", b=1.04, wear="coat", c="3f4f78", c2="2c3a5c", inn="f0f2f8", tie="c8323f", pants="2b2c3c", shoe="3a2c28", brow=.014, mouth="flat", eyes=("4a3426", "a0704a", "221a18")),
    "f_hood": dict(skin="f4cfae", hair="4a3a34", hair2="a08068", style="bangs", b=0.98, wear="hoodie", c="6f9a5e", c2="4f7844", inn="f4f0e8", pants="4a5878", shoe="e8e4dc", headset="e8ecf4", brow=.012, mouth="flat", eyes=("4a3020", "a87848", "2a1c18")),
    "f_tie": dict(skin="ecc09a", hair="2c2834", hair2="7c7490", style="slick", b=1.06, wear="shirt", c="dfe6f2", c2="b8c4d8", inn="dfe6f2", tie="3f5aa0", pants="33344a", shoe="2e2622", glasses="2a2a38", brow=.013, mouth="flat", eyes=("3a2c26", "8a6a50", "1e1818")),
    "f_girl": dict(skin="fadcc6", hair="7a4634", hair2="d89a74", style="bob", b=0.88, wear="sweater", c="e8a0a8", c2="c87a86", inn="ffffff", pants="6a6a9a", shoe="f4f0ec", brow=.010, mouth="smile", eyes=("7a4a2a", "d89a5a", "3a2018")),
    "f_track": dict(skin="e2b088", hair="2c2628", hair2="6a5a58", style="crop", b=0.94, wear="track", c="3a62b8", c2="f2f4f8", inn="f2f4f8", pants="3a62b8", shoe="f0f0f0", brow=.014, mouth="smile", eyes=("3a2820", "8a6040", "1e1614")),
    # the opening of the story (game/story/plays): people with a face of their own, and the three friends before they had a club jacket
    "p_chen": dict(skin="f6d3b4", hair="5e4634", hair2="a88460", style="bangs", b=0.98, wear="hoodie", c="4fa08c", c2="377a6c", inn="f4f0e8", pants="56607c", shoe="efe9df", glasses="33303e", brow=.011, mouth="smile", eyes=("4a3020", "a87848", "2a1c18")),
    "p_guwb": dict(skin="efcba8", hair="2a2834", hair2="7a7690", style="slick", b=1.04, wear="track", c="2c4f8c", c2="eef1f6", inn="f2f4f8", pants="28406e", shoe="f0f0f0", glasses="20202c", brow=.013, mouth="flat", eyes=("3a3040", "8a7a90", "1c1a24")),
    "p_prince": dict(skin="f6d6ba", hair="caa05c", hair2="f4dca0", style="slick", b=1.02, wear="track", c="7a1f38", c2="efe3c6", inn="efe3c6", pants="5a172a", shoe="f4f0e6", earring="ffd36a", brow=.012, browc="a07c40", mouth="smirk", eyes=("7a5418", "e8b850", "2a1c10")),
    "p_tang": dict(skin="fbdcc6", hair="8a4a36", hair2="e09a70", style="bob", b=0.90, wear="sweater", c="6f8fd8", c2="5070b8", inn="ffffff", pants="4a4660", shoe="f4e8d8", brow=.011, mouth="smile", eyes=("8a4a1a", "f0a850", "3a2018")),
    "p_shen": dict(skin="e8c4a4", hair="5a5a64", hair2="a8a8b4", style="slick", b=1.10, wear="coat", c="262a40", c2="181a2c", inn="eef2f8", tie="3f9ac0", pants="20222f", shoe="1a1820", glasses="b8c4d4", brow=.013, mouth="smile", eyes=("3a3a48", "8a92a8", "1a1a22"), old=True),
    "p_me0": dict(skin="f8cda6", hair="463a6b", hair2="ff9a55", style="messy", b=1.0, wear="hoodie", c="3a4170", c2="2a3058", inn="e8e4f0", pants="4a4a58", shoe="efe9df", brow=.013, mouth="smirk", eyes=("b0561c", "ffb050", "2a1c38")),
    "p_bear0": dict(skin="e6ab80", hair="46362a", hair2="7d6046", style="buzz", b=1.34, wear="sweater", c="b5884a", c2="8a6432", inn="f6e7c1", pants="54506a", shoe="4a342c", brow=.019, mouth="smile", eyes=("4a2c1c", "a8683a", "2a1c18")),
    "p_fish0": dict(skin="fbdcc4", hair="7a5240", hair2="c18a5c", style="bangs", b=0.90, wear="hoodie", c="7fbce0", c2="5a98c4", inn="ffffff", pants="6a7090", shoe="f4f0ec", brow=.011, mouth="worry", eyes=("2f78b4", "8fdcff", "3a2620")),
    # the club's jacket on people without a face of their own
    "tm_slick": dict(skin="f2caa8", hair="3a3446", hair2="8f8aa8", style="slick", b=1.0, tee="e8ecf4", brow=.012, mouth="flat", eyes=("4a3a6a", "a898d8", "1d1a2c")),
    "tm_bangs": dict(skin="f2caa8", hair="6a4a3a", hair2="b88a68", style="bangs", b=0.98, tee="c8e0c0", brow=.011, mouth="smile", eyes=("4a6a3a", "a8d088", "22301c")),
    "tm_crop": dict(skin="d8a67e", hair="33292a", hair2="6a5a58", style="crop", b=1.16, tee="d8d2c4", brow=.017, mouth="flat", eyes=("4a3020", "a87848", "221a18")),
    "tf_bob": dict(skin="f8dcc6", hair="4a3040", hair2="a87a90", style="bob", b=0.90, tee="f0d8e4", brow=.010, mouth="smile", eyes=("8a3a5a", "f0a0b8", "2c1620")),
    "tf_pony": dict(skin="f4d0b2", hair="b07a42", hair2="f0c890", style="ponytail", b=0.90, tee="d8e8f8", brow=.010, mouth="flat", eyes=("2f6a8a", "90d8f0", "142a38")),
}
HAIR_NEW = ("slick", "bob", "bald")
class Folk(PL.Player):
    LEG = ("shoe", "pants")
    def __init__(self, name):
        self.id = name; self.name = name; self.s = dict(SPEC[name]); self.team = name[:2] in ("tm", "tf"); self.s.setdefault("browc", self.s["hair"]); self.s.setdefault("tee", "e8ecf4")
        self.EYES = {"kind": "face", "x": 0.170, "z": 1.668, "w": 0.150, "h": 0.150, "lift": 0.006, "f": SKULL}
    def zone(self, name):
        if name in ("face", "ear", "nose", "hand"): return 1.0
        if name in ("hair", "stash", "beard"): return 0.65
        if not self.team and name in ("trunk", "sleeve", "hoodie", "flap") : return 0.35
        return 0.0
    def build(self):
        if self.team: H = PL.Player.build(self)
        else: H = self.civil()
        H.tex = 512 if self.name.startswith("f_") else 1024
        return H
    # ------------------------------------------------------------ clothes
    def civil(self):
        s = self.s; b = s["b"]; H = Hero(self.name); w = 1 + (b - 1) * 0.95; arm = 1 + (b - 1) * 0.55; leg = 1 + (b - 1) * 0.5; be = s.get("belly", 0); wear = s["wear"]
        open_ = wear in ("vest", "coat"); long_ = 0.40 if wear == "coat" else 0.53
        inner = U(ell((0, -be * 0.3, 1.00), (0.250 * w, 0.185 * w + be, 0.215)), cone((0, -be * 0.5, 0.92), (0, 0, 0.62), 0.195 * w + be, 0.205 * w), k=0.09)
        if open_: H.add("tee", inner, (-.46, -.42, .5), (.46, .36, 1.25), body_w, 0.013, 1000)
        jk = lathe([(0.11, 1.255), (0.235 * w, 1.205), (0.292 * w, 1.08), (0.290 * w + be * 0.5, 0.92), (0.288 * w + be, 0.76), (0.300 * w + be, 0.62), (0.300 * w + be, long_ + 0.02), (0.262 * w + be, long_)], sq=(1.0, 0.82), rd=0.020)
        gap = lambda p: np.abs(p[:, 0]) - ((0.040 + 0.120 * ss(0.78, 1.20, p[:, 2])) if wear == "vest" else (0.030 + 0.110 * ss(0.86, 1.20, p[:, 2]) + 0.05 * ss(0.62, 0.42, p[:, 2])))
        trunk = S(jk, lambda p: np.maximum(gap(p), p[:, 1]), off(inner, 0.006), k=0.02) if open_ else jk
        H.add("trunk", trunk, (-.60, -.50, long_ - .05), (.60, .50, 1.31), body_w, 0.012, 2600)
        if wear in ("hoodie", "sweater", "track"):
            hem = I(shell(off(jk, 0.005), 0.018), rbox((0, 0, long_ + 0.030), (0.8, 0.8, 0.036), 0.012), k=0.014); H.add("rib", hem, (-.60, -.50, long_ - .05), (.60, .50, .66), "hips", 0.010, 900)
        if wear == "hoodie":
            hd = S(U(ell((0, 0.225, 1.215), (0.230, 0.130, 0.110)), torus((0, 0.06, 1.250), 0.225, 0.060, sq=(1.08, 1.0)), k=0.06), ell((0, 0.16, 1.34), (0.15, 0.13, 0.11)), k=0.03); H.add("hoodie", S(hd, lambda p: np.maximum(np.abs(p[:, 0]) - 0.075, p[:, 1] + 0.05), k=0.02), (-.42, -.34, 1.02), (.42, .46, 1.42), "chest", 0.012, 1000)
            for q in (1, -1): H.add("string", path([(0.075 * q, -0.215 * w, 1.19), (0.085 * q, -0.262 * w, 1.08), (0.080 * q, -0.262 * w, 0.99)], [0.013, 0.013, 0.017], 0.01), (min(0, .2 * q), -.42, .94), (max(0, .2 * q), -.1, 1.24), "chest", 0.008, 160)
            H.add("flap", I(shell(off(jk, 0.004), 0.012), plate([(-0.13, 0.64), (0.13, 0.64), (0.13, 0.72), (0.085, 0.80), (-0.085, 0.80), (-0.13, 0.72)], -0.3, 0.3, 0.02), half((0, 1, 0), 0), k=0.008), (-.2, -.45, .58), (.2, -.05, .86), body_w, 0.009, 500)
        else:                                                                # a collar: fold of a shirt, lapels of a coat, a stand-up one
            col = U(torus((0, 0.02, 1.262), 0.200, 0.046, sq=(1.12, 1.0)), k=0); col = S(col, lambda p: np.maximum(np.abs(p[:, 0]) - (0.030 if wear in ("shirt", "sweater") else 0.095), p[:, 1]), k=0.02); H.add("collar", col, (-.34, -.32, 1.16), (.34, .34, 1.36), "chest", 0.010, 700)
            if wear in ("coat", "vest", "shirt"):
                for q in (1, -1): H.add("flap" if wear == "coat" else "wing", path([(0.150 * q, -0.150 * w, 1.235), (0.120 * q, -0.232 * w - be * .3, 1.13), ((0.050 if wear == "coat" else 0.085) * q, -0.252 * w - be * .5, 0.98 if wear == "coat" else 1.08)], [0.040, 0.050 if wear == "coat" else 0.040, 0.010], 0.01, ((0, 1, 0), 0.38)), (min(-.02, .3 * q), -.46, .90), (max(.02, .3 * q), -.08, 1.32), "chest", 0.009, 360)
        if "tie" in s:
            y = -0.236 * w - 0.012; H.add("tie_", U(ell((0, y + 0.018, 1.170), (0.030, 0.020, 0.028)), path([(0, y + 0.012, 1.150), (0, y - 0.012, 1.02), (0, y - 0.010, 0.90), (0, y - 0.004, 0.83)], [0.016, 0.028, 0.036, 0.008], 0.0, ((0, 1, 0), 0.35)), k=0.01), (-.1, -.46, .78), (.1, -.10, 1.24), "chest", 0.0085, 320)
        # legs
        L = 0.171; hp = ell((0, 0, 0.555), (0.232 * w, 0.200 * w + be * .4, 0.150)); r1, r2 = (0.112, 0.105) if wear not in ("track", "hoodie") else (0.128, 0.110)
        one = U(cone((0.12, 0, 0.55), (L, 0.0, 0.33), 0.135 * leg, r1 * 1.1 * leg), cone((L, 0, 0.33), (L, 0.01, 0.135), r1 * 1.1 * leg, r2 * leg), k=0.05)
        H.add("pants", U(hp, one, flipx(one), k=0.035), (-.44, -.36, .04), (.44, .36, .74), self.leg_w, 0.013, 1700)
        shoe = I(U(ell((L, -0.115, 0.078), (0.096, 0.165, 0.072)), ell((L, 0.02, 0.092), (0.094, 0.112, 0.094)), k=0.05), half((0, 0, -1), -0.030), k=0.02)
        def foot_w(v): k = 1 - ss(-0.20, -0.09, v[:, 1]); return {"foot.l": 1 - k, "toes.l": k}
        H.add("shoe", shoe, (.03, -.33, .0), (.31, .18, .22), foot_w, 0.010, 480, True)
        sole = I(off(U(ell((L, -0.115, 0.040), (0.100, 0.173, 0.090)), ell((L, 0.02, 0.040), (0.098, 0.122, 0.090)), k=0.05), 0.005), rbox((L, -0.05, 0.022), (0.2, 0.4, 0.022), 0.010), k=0.012); H.add("sole", sole, (.03, -.33, -.01), (.31, .18, .08), foot_w, 0.009, 360, True)
        # arms
        r = (0.106, 0.098, 0.088) if wear in ("hoodie", "track", "sweater") else (0.100, 0.088, 0.078)
        sl = U(ell((0.250, 0, 1.112), (0.108 * arm, 0.113 * arm, 0.108 * arm)), cone((0.26, 0, 1.107), (0.48, 0.01, 1.107), r[0] * arm, r[1] * arm), cone((0.48, 0.01, 1.107), (0.690, 0, 1.107), r[1] * arm, r[2] * arm), k=0.03); wr = lambda p: sl(p) + 0.005 * np.cos(p[:, 0] * 46 + p[:, 2] * 12) * ss(0.30, 0.46, p[:, 0])
        H.add("arm" if wear == "vest" else "sleeve", I(wr, half((1, 0, 0), 0.705), k=0.02), (.08, -.24, .88), (.76, .24, 1.34), limb("upperarm.l", "lowerarm.l", 0.38, 0.52), 0.0115, 1000, True)
        fr = lambda f: (lambda p: f(np.stack([p[:, 1], p[:, 2] - 1.107, p[:, 0] - 0.715], -1))); rr = r[2] - 0.004
        H.add("cuff", fr(lathe([(rr * 0.8 * arm, 0.030), (rr * arm, 0.022), (rr * arm, -0.022), (rr * 0.8 * arm, -0.030)], rd=0.010)), (.64, -.16, .96), (.80, .16, 1.26), "lowerarm.l", 0.009, 360, True)
        hand = U(rbox((0.815, 0.0, 1.098), (0.076, 0.080, 0.070), 0.052), cone((0.785, -0.07, 1.075), (0.86, -0.105, 1.055), 0.033, 0.030), k=0.025); fing = lambda p: hand(p) + 0.008 * np.exp(-((np.abs(np.abs(p[:, 1] - 0.005) - 0.026)) / 0.008) ** 2) * ss(0.82, 0.86, p[:, 0])
        H.add("hand", fing, (.70, -.16, 1.0), (.92, .12, 1.20), "hand.l", 0.008, 520, True); self.head(H); return H
    # ------------------------------------------------------------ hair, glasses, beards
    def head(self, H):
        s = self.s; st = s["style"]
        if st not in HAIR_NEW: PL.Player.head(self, H)
        else:
            lock = lambda pts, r, sq=0.64, ax=(0, 1, 0): path(pts, r, 0.02, (ax, sq))
            H.add("face", SKULL, (-.5, -.5, 1.22), (.5, .5, 2.2), "head", 0.014, 1500, uvk=1.3); H.add("ear", PL.EAR, (.36, -.08, 1.5), (.54, .14, 1.8), "head", 0.008, 320, True); H.add("nose", ell((0, -0.402, 1.585), (0.027, 0.024, 0.020)), (-.05, -.45, 1.54), (.05, -.36, 1.63), "head", 0.007, 90)
            fine = 0.0035; box = ((-.70, -.64, 1.20), (.70, .74, 2.52))
            if st == "bald":                                                  # a wreath of hair from ear to ear, tufts over the ears
                rim = I(off(SKULL, 0.040), lambda p: 1.50 - p[:, 2], lambda p: p[:, 2] - (1.86 + 0.05 * np.cos(np.arctan2(p[:, 0], p[:, 1]) * 3)), lambda p: -(p[:, 1] + 0.02 + 0.10 * (p[:, 2] < 1.72)), k=0.03); L = [lock([(0.42 * q, 0.02, 1.86), (0.485 * q, 0.02, 1.78), (0.475 * q, -0.04, 1.66)], [0.05, 0.062, 0.012], 0.7, (1, 0, 0)) for q in (1, -1)] + [lock([(0.36 * q, 0.24, 1.72), (0.36 * q, 0.34, 1.56), (0.30 * q, 0.38, 1.44)], [0.10, 0.075, 0.010], 0.7, (0.6 * q, 1, 0)) for q in (1, -1)] + [lock([(0, 0.40, 1.72), (0, 0.46, 1.56), (0, 0.43, 1.42)], [0.12, 0.09, 0.010], 0.7)]
                hair = U(rim, *L, k=0.03)
            elif st == "slick":                                               # combed back over one side
                scalp = I(off(SKULL, 0.045), U(half((0, 0.55, -1), -1.86), half((0, -1, 0), -0.12), k=0.06), half((0, 0, -1), -1.52), k=0.03)
                L = [lock([(0.16, -0.24, 2.13), (x1, -0.42 + 0.40 * abs(x1) ** 2, z1), (x2, y2, z2)], [0.115, 0.095, 0.012]) for x1, z1, x2, y2, z2 in ((-0.02, 2.12, -0.24, -0.38, 2.00), (-0.16, 2.12, -0.40, -0.24, 1.94), (0.06, 2.10, -0.10, -0.44, 2.02), (0.26, 2.06, 0.38, -0.26, 1.90))] + [lock([(0.02 * i - 0.10, -0.20, 2.16), (0.03 * i - 0.18, 0.06, 2.24), (0.04 * i - 0.22, 0.34, 2.08)], [0.10, 0.10, 0.02]) for i in (0, 4, 9)] + [lock([(0.40 * q, -0.06, 1.90), (0.468 * q, -0.10, 1.74), (0.455 * q, -0.13, 1.60)], [0.08, 0.05, 0.010], 0.6, (1, 0, 0)) for q in (1, -1)]
                hair = U(scalp, *L, k=0.035)
            else:                                                             # bob: a round helmet to the jaw, a full fringe
                scalp = I(off(SKULL, 0.055), U(half((0, 0.55, -1), -1.78), half((0, -1, 0), -0.12), k=0.06), half((0, 0, -1), -1.40), k=0.03)
                L = [lock([(x0, -0.20, 2.13), (x1, -0.42 + 0.5 * abs(x1) ** 2, 1.98), (x2, -0.492 + 0.95 * abs(x2) ** 2, z2)], [0.125, 0.090, 0.016]) for x0, x1, x2, z2 in ((-0.20, -0.290, -0.330, 1.765), (-0.10, -0.170, -0.205, 1.780), (0.0, -0.050, -0.070, 1.785), (0.08, 0.080, 0.075, 1.785), (0.17, 0.200, 0.210, 1.775), (0.25, 0.310, 0.340, 1.755))]
                for q in (1, -1): L += [lock([(0.28 * q, -0.02, 2.04), (0.490 * q, -0.08, 1.80), (0.490 * q, -0.16, 1.52), (0.400 * q, -0.22, 1.38)], [0.15, 0.125, 0.100, 0.020], 0.62, (1, 0, 0)), lock([(0.28 * q, 0.20, 2.02), (0.460 * q, 0.22, 1.72), (0.440 * q, 0.20, 1.40)], [0.16, 0.140, 0.050], 0.7, (0.8 * q, .4, 0))]
                L += [lock([(x, 0.30, 1.98), (x * 1.3, 0.46, 1.68), (x * 1.2, 0.42, 1.38)], [0.17, 0.145, 0.050], 0.7) for x in (-0.18, 0.0, 0.18)]; hair = U(scalp, *L, k=0.045)
            H.add("hair", lambda p: hair(p) + fine * 2.0 * np.prod(strands(p), 0), *box, "head", 0.0135, 3200 if st != "bald" else 1500, uvk=1.1)
            if "headset" in s: pass
            if "earring" in s: H.add("ering", ell((0.468, -0.01, 1.545), (0.020, 0.020, 0.026)), (.42, -.06, 1.49), (.52, .05, 1.60), "head", 0.006, 90, True)
        if "glasses" in s:
            sk = lambda x, z: -0.47 + 0.55 * abs(x) ** 2
            for q in (1, -1):
                R = lambda p, q=q: np.sqrt((np.sqrt(((p[:, 0] - 0.170 * q) / 1.10) ** 2 + (p[:, 2] - 1.660) ** 2) - 0.122) ** 2 + (p[:, 1] - (-0.462 + 0.50 * (p[:, 0]) ** 2)) ** 2) - 0.0135; H.add("frame", R, (min(.02 * q, .34 * q), -.50, 1.50), (max(.02 * q, .34 * q), -.34, 1.82), "head", 0.0075, 420)
                H.add("frame", path([(0.300 * q, -0.415, 1.675), (0.420 * q, -0.24, 1.690), (0.465 * q, 0.03, 1.690)], [0.012] * 3, 0.0), (min(.26 * q, .52 * q), -.45, 1.60), (max(.26 * q, .52 * q), .08, 1.76), "head", 0.008, 160)
            H.add("frame", path([(-0.052, -0.462, 1.675), (0, -0.470, 1.690), (0.052, -0.462, 1.675)], [0.011] * 3, 0.0), (-.09, -.50, 1.63), (.09, -.42, 1.73), "head", 0.007, 90)
        if "stash" in s: H.add("stash", U(*[path([(0.010 * q, -0.440, 1.535), (0.075 * q, -0.435, 1.520), (0.140 * q, -0.395, 1.485)], [0.026, 0.028, 0.006], 0.01, ((0, 1, 0), 0.6)) for q in (1, -1)], k=0.01), (-.18, -.48, 1.44), (.18, -.34, 1.58), "head", 0.008, 320)
        if "beard" in s:
            be = S(I(off(SKULL, 0.055), lambda p: p[:, 2] - (1.50 + 0.55 * np.maximum(0, np.abs(p[:, 0]) - 0.22)), lambda p: p[:, 1] - 0.02, k=0.03), ell((0, -0.44, 1.505), (0.075, 0.10, 0.018)), k=0.01); be = U(be, ell((0, -0.34, 1.30), (0.20, 0.13, 0.13)), k=0.05); H.add("beard", lambda p: be(p) + 0.006 * np.sin(p[:, 0] * 46) * np.sin(p[:, 2] * 9 + p[:, 0] * 5), (-.52, -.54, 1.10), (.52, .06, 1.78), "head", 0.011, 1300)
            H.add("stash", U(*[path([(0.010 * q, -0.445, 1.540), (0.080 * q, -0.438, 1.525), (0.165 * q, -0.385, 1.470)], [0.028, 0.032, 0.006], 0.01, ((0, 1, 0), 0.6)) for q in (1, -1)], k=0.01), (-.20, -.50, 1.42), (.20, -.33, 1.60), "head", 0.008, 320)
    # ------------------------------------------------------------ paint
    def paint(self, name, p, n, ao):
        s = self.s; hair = s["hair"]
        if name in ("face",):                                                 # brows may have a colour of their own
            s = dict(s); s["hair"] = s["browc"]; keep = self.s; self.s = s; r = PL.Player.paint(self, name, p, n, ao); self.s = keep
            if s.get("old"):
                c = r[0]; x, y, z = p.T; SK = hexc(s["skin"])
                for q in (-1, 1): k = np.exp(-(((q * x - 0.115 - 0.12 * (1.62 - z)) / 0.007) ** 2)) * (z < 1.60) * (z > 1.50) * (y < -0.2); c += (SK * np.array([.72, .52, .48]) - c) * (k * 0.55)[:, None]
                for zz in (1.93, 1.985): k = np.exp(-((z - zz - 0.02 * np.cos(x * 9)) / 0.006) ** 2) * (np.abs(x) < 0.16) * (y < 0); c += (SK * np.array([.80, .62, .56]) - c) * (k * 0.45)[:, None]
            return r
        c = np.empty_like(p); gloss = np.zeros(len(p)); glow = np.zeros(len(p)); x, y, z = p.T
        if name in ("stash", "beard"): c[:] = hexc(s.get("beard", s.get("stash"))); c += (c * 0.72 - c) * (ss(0.3, 0.9, np.sin(x * 60 + z * 14)) * 0.5)[:, None]; return c, gloss, glow
        if name == "frame": c[:] = hexc(s["glasses"]); gloss[:] = 0.6; return c, gloss, glow
        if self.team or name in ("ear", "nose", "hand", "hair", "headset", "cup", "cup_in", "mic", "ering", "tie") and name != "cup_in": return PL.Player.paint(self, name, p, n, ao)
        A, A2, IN = hexc(s["c"]), hexc(s["c2"]), hexc(s["inn"]); wear = s["wear"]; w = 1 + (s["b"] - 1) * 0.95
        if name == "cup_in": c[:] = hexc("5ad0e8"); glow[:] = 0.3
        elif name in ("trunk", "sleeve", "hoodie", "flap"):
            c[:] = A; c += (A2 - A) * (ss(1.05, 0.55, z) * 0.45)[:, None] if name == "trunk" else 0
            if name == "flap": c[:] = A2 if wear == "coat" else A * 0.92
            if name == "trunk":
                if wear == "shirt": k = band(x, 0.0, 0.020) * (y < 0); c += (WHITE - c) * (k * 0.4)[:, None]; k = (np.abs(x) < 0.012) * (np.abs((z * 9) % 1 - 0.5) < 0.09) * (y < 0); c = np.where(k[:, None], A2 * 0.7, c); k = 1 - ss(0.62, 0.626, z); c += (hexc(s["pants"]) - c) * k[:, None]; k = band(z, 0.625, 0.014); c += (hexc("3a2a24") - c) * k[:, None]; k = band(z, 0.625, 0.013) * (np.abs(x) < 0.030) * (y < 0); c += (hexc("d8c07a") - c) * k[:, None]
                if wear in ("vest", "coat"):
                    g = np.abs(x) - ((0.040 + 0.120 * ss(0.78, 1.20, z)) if wear == "vest" else (0.030 + 0.110 * ss(0.86, 1.20, z) + 0.05 * ss(0.62, 0.42, z))); k = (1 - ss(0.012, 0.017, g)) * (y < -0.05) * (g > -0.03); c += (A2 * 0.85 - c) * (k * 0.8)[:, None]
                    k = (np.hypot(np.abs(x) - 0.075 - 0.02 * (wear == "coat"), (z * 7 - 0.12) % 1 / 7 - 0.07) < 0.014) * (y < 0) * (z < 0.98) * (z > 0.60) * (x > 0); c = np.where(k[:, None], hexc("e8c060"), c)
                    k = band(z, 0.70, 0.007) * (np.abs(np.abs(x) - 0.19 * w) < 0.060) * (y < 0); c += (A2 * 0.7 - c) * k[:, None]
                if wear == "sweater": q = np.sin(np.arctan2(x, y) * 46) * np.sin(z * 95); c *= (0.95 + 0.07 * q)[:, None]; k = band(z, 1.00, 0.030) + band(z, 0.90, 0.010); c += (WHITE - c) * np.clip(k, 0, 1)[:, None]
                if wear == "track": k = ss(1.045, 1.051, z); c += (A2 - c) * k[:, None]; k = band(z, 1.040, 0.008); c += (hexc("e8483f") - c) * k[:, None]; k = band(x, 0.0, 0.008) * (y < 0); c += (INK - c) * k[:, None]; k = band(z, 1.115, 0.014) * (np.abs(x - 0.13) < 0.055) * (y < 0); c += (A - c) * k[:, None]
                if wear == "hoodie": k = band(x, 0, 0.0) * 0; q = (np.hypot(x, z - 1.00) < 0.085) * (y < 0); c = np.where(q[:, None], IN, c); q = (np.hypot(x, z - 1.00) < 0.055) * (y < 0); c = np.where(q[:, None], A2, c)
            if name == "sleeve":
                ax = np.abs(x); c += (A2 - A) * (ss(0.45, 0.75, ax) * 0.35)[:, None]
                if wear == "track": k = (np.abs(y) < 0.032) * (n[:, 2] > 0) * (ax > 0.30); c = np.where(k[:, None], A2, c)
                if wear == "sweater": k = band(ax, 0.50, 0.030); c += (WHITE - c) * k[:, None]
        elif name in ("tee", "arm", "wing"):
            c[:] = IN; c *= (0.93 + 0.07 * ss(0.6, 1.1, z))[:, None]
            if name == "tee": k = (np.abs(x) < 0.011) * (np.abs((z * 9) % 1 - 0.5) < 0.09) * (y < 0) * (z < 1.12); c = np.where(k[:, None], IN * 0.6, c); k = 1 - ss(0.60, 0.606, z); c += (hexc(s["pants"]) - c) * k[:, None]
        elif name == "rib": c[:] = A2; c *= (0.84 + 0.22 * (np.sin(np.arctan2(x, y) * 40) > 0))[:, None]
        elif name == "cuff": c[:] = (A2 if wear in ("hoodie", "sweater", "track", "coat") else IN * 0.92)
        elif name == "collar": c[:] = {"coat": IN, "vest": IN, "shirt": A, "sweater": WHITE, "track": A2}.get(wear, A)
        elif name == "string": c[:] = WHITE
        elif name == "tie_": T = hexc(s["tie"]); c[:] = T; k = np.sin((z + x) * 90) > 0.55; c = np.where(k[:, None], np.clip(T * 1.5 + 0.08, 0, 1), c)
        elif name == "pants":
            c[:] = hexc(s["pants"])
            if wear == "track": k = (np.abs(y) < 0.028) * (np.abs(n[:, 0]) > 0.5) * (np.sign(n[:, 0]) == np.sign(x)); c = np.where(k[:, None], WHITE, c)
            else: k = band(np.abs(np.abs(x) - 0.171), 0.0, 0.004) * (y < 0) * (z < 0.46); c += (c * 1.25 - c) * (k * 0.6)[:, None]
            k = 1 - ss(0.150, 0.158, z); c += (c * 0.8 - c) * k[:, None]
        elif name == "shoe": c[:] = hexc(s["shoe"]); k = ss(0.140, 0.148, z); c += (c * 0.7 - c) * k[:, None]; k = (np.abs(np.abs(x) - 0.171) < 0.030) * (z > 0.09) * (y < -0.05) * (np.abs((y * 28) % 1 - 0.5) < 0.25) * (wear not in ("coat", "vest", "shirt")); c = np.where(k[:, None], c * 0.75, c); gloss[:] = 0.3 if wear in ("coat", "shirt", "vest") else 0
        elif name == "sole": c[:] = hexc("f4f2ee") if wear not in ("coat", "vest", "shirt") else hexc("2a2220")
        else: c[:] = A
        return c, gloss, glow
if __name__ == "__main__":
    import eyes
    for k, q in SPEC.items(): eyes.cells(eyes.anime(*q["eyes"], old=q.get("old", False)), k)
