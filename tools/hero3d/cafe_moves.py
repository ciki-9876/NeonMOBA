"""网吧里的动作：走、坐、打字、睡着、聊天、擦柜台…… 单独一个动作库 art/hero3d/anims_cafe.glb。名字以 1 结尾的只播一遍，其余循环。
   /tmp/bv/bin/python tools/hero3d/cafe_moves.py"""
import sys, os, math
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bpy, kit
from moves import *
S = math.sin; TAU = 2 * math.pi
def add(arm):
    R = Rig(arm); A = lambda n, a, b, k: [R.pose(n, a + (b - a) * i / k) for i in range(k + 1)]
    idle = A("Unarmed_Idle", 0, 25.6, 24); walk = A("Walking_A", 0, 25.6, 24); sit = A("Sit_Chair_Idle", 0, 86.4, 24); up = R.pose("T-Pose", 0)
    at = lambda q: (lambda u: q[int(round(u * (len(q) - 1))) % len(q)])
    def loop(name, base, fn, period, n=24): layer(R, name, at(base), at(base), n, fn, period)
    L = lambda P, a, b, t=None: R.arm_to(P, "l", a, b, t); Rr = lambda P, a, b, t=None: R.arm_to(P, "r", (-a[0], a[1], a[2]), (-b[0], b[1], b[2]), None if t is None else (-t[0], t[1], t[2]))
    def rest(P):                                               # the base idle is a fighter's: feet apart, fists up. Here nobody fights
        for b in LEGS: P[b] = (up[b][0].copy(), up[b][1].copy())
        for b in ("spine", "chest", "head"): P[b] = (up[b][0].copy(), up[b][1].copy())
    # ------------------------------------------------- on the feet
    def wk(P, u):
        a = u * TAU; R.turn(P, "spine", x=3, z=5 * S(a)); R.turn(P, "head", x=-11, z=-4 * S(a)); s = 0.42 * math.cos(a)
        L(P, (.26, -s, -.93), (.02, -s - .28, -.95)); Rr(P, (.26, s, -.93), (.02, s - .28, -.95))
    UP = -9                                                    # chins up a little: we look down on them
    loop("cf_walk", walk, wk, 0.92)
    def st(lean=0, sway=1.0):
        def f(P, u):
            b = S(u * TAU); rest(P); R.shift(P, x=.018 * sway * b, z=.006 * S(2 * u * TAU)); R.turn(P, "hips", y=-1.6 * sway * b); R.turn(P, "spine", x=lean + 1.2 * S(2 * u * TAU), y=2.0 * sway * b); R.turn(P, "head", x=-10, y=-1.5 * b, z=5 * S(u * TAU + 1.1))
        return f
    def stand(P, u): st()(P, u); L(P, (.24, .02, -.96), (.06, -.22, -.97)); Rr(P, (.24, .02, -.96), (.06, -.22, -.97))
    loop("cf_stand", idle, stand, 3.4)
    def talk(P, u):
        st(1)(P, u); q = u * TAU; k = .5 + .5 * S(q); Rr(P, (.44, -.34, -.80), (.10 + .20 * S(2 * q), -.86, .34 + .30 * S(q + .6))); L(P, (.40, -.10 - .16 * k, -.86), (-.02, -.70, -.10 + .42 * k)); R.turn(P, "head", x=3 * S(2 * q), z=6 * S(q))
    loop("cf_talk", idle, talk, 2.6, 30)
    def listen(P, u): st(2, .7)(P, u); L(P, (.30, -.38, -.86), (-.80, -.52, .10)); Rr(P, (.22, -.46, -.84), (-.02, -.62, .80)); R.turn(P, "head", x=5 + 4 * max(0, S(2 * u * TAU)), y=4)
    loop("cf_listen", idle, listen, 3.0)
    def cross(P, u): st(-3, .8)(P, u); Rr(P, (.62, -.52, -.58), (-.80, -.60, .06)); L(P, (.62, -.55, -.62), (-.80, -.58, .24))
    loop("cf_cross", idle, cross, 3.2)
    def phone(P, u): st(5, .5)(P, u); Rr(P, (.30, -.42, -.84), (-.34, -.80, .46)); L(P, (.30, -.42, -.84), (-.34, -.82, .40 + .03 * S(3 * u * TAU))); R.turn(P, "head", x=17 + 2 * S(u * TAU))
    loop("cf_phone", idle, phone, 3.0)
    def lean(P, u): st(9, .5)(P, u); R.shift(P, y=-.03); L(P, (.42, -.62, -.62), (-.10, -.98, .02)); Rr(P, (.42, -.62, -.62), (-.10, -.98, .02)); R.turn(P, "head", x=-7, z=9 * S(u * TAU))
    loop("cf_lean", idle, lean, 4.0)
    def wipe(P, u): q = u * TAU; st(12, .4)(P, u); R.turn(P, "spine", z=7 * math.cos(q)); L(P, (.44, -.52, -.70), (-.10, -.96, -.02)); Rr(P, (.36 + .16 * math.cos(q), -.66, -.62), (.10 * math.cos(q) - .10, -.95, -.05 + .05 * S(q))); R.turn(P, "head", x=6)
    loop("cf_wipe", idle, wipe, 1.5)
    def board(P, u): q = u * TAU; st(-2, .7)(P, u); Rr(P, (.62, -.40, .20 + .10 * S(q)), (.34 + .12 * S(2 * q), -.66, .62 + .14 * S(q))); L(P, (.42, .06, -.88), (-.28, -.46, -.72)); R.turn(P, "head", z=-14 + 6 * S(q))
    loop("cf_board", idle, board, 3.0)
    def drink(P, u): k = max(0.0, S(u * TAU)) ** 1.5; st(0, .7)(P, u); Rr(P, (.34, -.40 - .10 * k, -.82 + .20 * k), (-.24 * k, -.80 + .30 * k, .30 + .62 * k)); L(P, (.24, .02, -.96), (.06, -.26, -.96)); R.turn(P, "head", x=-13 * k)
    loop("cf_drink", idle, drink, 3.6)
    def arcade(P, u): q = u * TAU; st(9, 1.4)(P, u); L(P, (.34, -.58, -.70), (-.10 + .10 * S(4 * q), -.97, .06)); Rr(P, (.34, -.58, -.70), (-.10, -.97, .06 + .10 * S(8 * q))); R.turn(P, "head", x=8, y=5 * S(2 * q))
    loop("cf_arcade", idle, arcade, 1.9, 38)
    def broom(P, u): q = u * TAU; st(11, 1.2)(P, u); R.turn(P, "spine", z=12 * S(q)); Rr(P, (.30, -.62, -.72), (-.34, -.70, .30)); L(P, (.42, -.52, -.76), (-.42, -.66, -.52))
    loop("cf_sweep", idle, broom, 1.7)
    def greet(P, u, k): st(0, .3)(P, u); Rr(P, (.72, -.20, .30 + .2 * k), (.22 + .40 * S(6 * u * TAU) * k, -.22, .94)) if k > .5 else Rr(P, (.24 + .4 * k, .02 - .2 * k, -.96 + 1.1 * k), (.06 + .1 * k, -.22, -.97 + 1.7 * k)); L(P, (.24, .02, -.96), (.06, -.22, -.97)); R.turn(P, "head", y=6 * k, x=-3 * k)
    def poses(fn, ks):
        o = []
        for t, k, u in ks: P = cp(idle[0]); fn(P, u, k); o.append((t, P))
        return o
    write(R, "cf_wave1", poses(greet, [(0, 0, 0), (.22, 1, 0), (.36, 1, .04), (.50, 1, .125), (.64, 1, .04), (.78, 1, .125), (.92, 1, 0), (1.20, 0, 0)]), {1: "out"})
    def joy(P, u, k): st(-6 * k, 0)(P, u); R.shift(P, z=.16 * k); Rr(P, (.40, -.10, .85), (.10, -.10, .98)) if k > .3 else Rr(P, (.40, .1, -.9), (0, -.7, .3)); L(P, (.40, -.10, .85), (.10, -.10, .98)) if k > .3 else L(P, (.40, .1, -.9), (0, -.7, .3)); R.turn(P, "head", x=-8 * k)
    write(R, "cf_cheer1", poses(joy, [(0, 0, 0), (.18, 1, 0), (.36, .4, 0), (.54, 1, 0), (.74, .4, 0), (1.1, 0, 0)]), {1: "out", 3: "out"})
    # ------------------------------------------------- on a chair (the root is the middle of the seat, its height 0.44 of the skeleton)
    def seat(P, lean=0, back=0.0, low=0.0):
        R.shift(P, y=-.40 + .04 + back, z=low); P["spine"] = (up["spine"][0].copy(), up["spine"][1].copy()); P["chest"] = (up["chest"][0].copy(), up["chest"][1].copy()); P["head"] = (up["head"][0].copy(), up["head"][1].copy()); h = R.mats(P)["hips"].to_quaternion().to_euler(); R.turn(P, "spine", x=lean)
    def legs(P, wide=.16, up_=.06, knee=.62, one=None):
        """on something low and soft: the thighs lie, the shins go forward instead of straight down - from above it reads as sitting"""
        for sd, q in (("l", 1), ("r", -1)):
            k = knee if one is None or sd == "l" else one; R.aim(P, "upperleg." + sd, (q * wide, -1.0, up_)); R.aim(P, "lowerleg." + sd, (q * wide * .3, -k, -math.sqrt(max(.04, 1 - k * k))))
    def hand(P, sd, to, out=1.15, down=-.55):
        """the hand goes to a place (x to his left, y back, z up, the skeleton's units), the elbow hangs down and a little out"""
        M = R.mats(P); A_, B_, C_ = (M[b + sd].translation.copy() for b in ("upperarm.", "lowerarm.", "hand.")); l1, l2 = (B_ - A_).length, (C_ - B_).length; T_ = Vector(to); d = T_ - A_; L_ = min(d.length, (l1 + l2) * .995); d.normalize()
        c = max(-1.0, min(1.0, (l1 * l1 + L_ * L_ - l2 * l2) / (2 * l1 * L_))); q = Vector((out if sd == "l" else -out, .25, down)); q = (q - d * q.dot(d)).normalized(); E = A_ + d * (l1 * c) + q * (l1 * math.sqrt(max(0.0, 1 - c * c))); H_ = A_ + d * L_
        R.arm_to(P, sd, tuple(E - A_), tuple(H_ - E), None)
    KEY = (.15, -.70, .86); MOUSE = (-.33, -.70, .85)               # where keyboard and mouse lie for one who sits at a table of the cafe (ui: seat to keyboard 0.41 m, table 0.54 m)
    def typ(P, u):
        q = u * TAU; seat(P, 15, -.08); R.turn(P, "spine", x=1.0 * S(q)); hand(P, "l", (KEY[0] + .012 * S(7 * q), KEY[1], KEY[2] + .016 * S(9 * q))); hand(P, "r", (MOUSE[0] + .05 * S(2 * q) * S(q + .4), MOUSE[1] + .02 * S(3 * q), MOUSE[2])); R.turn(P, "head", x=-13 + 2.0 * S(q + .5), z=4 * S(q), y=2 * S(2 * q))
    loop("cf_type", sit, typ, 2.8, 56)
    def game(P, u):                                             # a fight on the screen: closer, tense, small jerks
        q = u * TAU; seat(P, 18, -.08); R.turn(P, "spine", x=1.5 * S(2 * q), y=2.5 * S(q)); hand(P, "l", (KEY[0], KEY[1], KEY[2] + .022 * S(11 * q))); hand(P, "r", (MOUSE[0] + .07 * S(3 * q), MOUSE[1] + .03 * S(2 * q + .5), MOUSE[2])); R.turn(P, "head", x=-15 + 2 * S(3 * q), y=4 * S(q), z=3 * S(2 * q))
    loop("cf_game", sit, game, 2.4, 48)
    def watch(P, u): q = u * TAU; seat(P, -11, -.02); R.turn(P, "head", x=-2, z=5 * S(q)); Rr(P, (.62, -.52, -.62), (-.80, -.60, .10)); L(P, (.62, -.55, -.66), (-.80, -.58, .28)); R.turn(P, "spine", x=1.2 * S(q))
    loop("cf_watch", sit, watch, 3.4)
    def sofa(P, u): q = u * TAU; seat(P, -24, .05, -.02); legs(P); R.turn(P, "spine", x=1.4 * S(q)); hand(P, "l", (.12, -.26, .74)); hand(P, "r", (-.12, -.26, .72)); R.turn(P, "head", x=8, z=9 * S(q))
    loop("cf_sofa", sit, sofa, 3.6)
    def sphone(P, u): q = u * TAU; seat(P, -23, .05, -.02); legs(P, .14, .16, .55, .80); Rr(P, (.34, -.44, -.82), (-.36, -.84, .34)); L(P, (.34, -.44, -.82), (-.36, -.85, .30 + .03 * S(3 * q))); R.turn(P, "head", x=17 + 2 * S(q)); R.turn(P, "spine", x=1 * S(q))
    loop("cf_sphone", sit, sphone, 3.2)
    def spread(P, u): q = u * TAU; seat(P, -27, .06, -.02); legs(P, .34, .05, .60, .78); R.turn(P, "spine", x=1.4 * S(q)); hand(P, "l", (.40, -.30, .60)); hand(P, "r", (-.56, .30, .98), .8, .5); R.turn(P, "head", x=5, y=-7 + 3 * S(q), z=-10)      # deep in the sofa, one arm on its back
    loop("cf_spread", sit, spread, 3.8)
    def stalk(P, u): q = u * TAU; k = .5 + .5 * S(q); seat(P, 1); Rr(P, (.46, -.44, -.74), (.12 + .20 * S(2 * q), -.86, .30 + .30 * S(q + .6))); L(P, (.40, -.40, -.80), (-.10, -.92, -.10 + .30 * k)); R.turn(P, "head", x=3 * S(2 * q), z=7 * S(q))
    loop("cf_stalk", sit, stalk, 2.6, 30)
    def sleep(P, u): b = S(u * TAU); seat(P, 38 + 1.6 * b, .03); L(P, (.42, -.76, .10), (-.86, -.46, .02)); Rr(P, (.42, -.76, .14), (-.84, -.50, .10)); R.turn(P, "head", x=26, y=16, z=24)
    loop("cf_sleep", sit, sleep, 3.8)
    def nap(P, u): b = S(u * TAU); seat(P, -28 + 1.4 * b, .05, -.02); legs(P, .12, .04, .72); hand(P, "l", (.05, -.36, .84 + .006 * b)); hand(P, "r", (-.05, -.38, .75 + .006 * b)); R.turn(P, "head", x=12 + 1.5 * b, y=20)
    loop("cf_nap", sit, nap, 4.2)
    def eat(P, u): q = u * TAU; k = max(0.0, S(2 * q)); seat(P, 11); L(P, (.36, -.56, -.76), (-.46, -.84, .22)); Rr(P, (.44, -.52, -.62 + .10 * k), (-.40, -.74, .18 + .60 * k)); R.turn(P, "head", x=13 - 5 * k)
    loop("cf_eat", sit, eat, 2.6, 40)
    def stream(P, u): q = u * TAU; k = max(0.0, S(q)); seat(P, 5); hand(P, "l", (KEY[0], KEY[1], KEY[2] + .014 * S(8 * q))); Rr(P, (.56, -.40, -.50 + .55 * k), (.10 + .18 * S(4 * q) * k, -.70 + .45 * k, .10 + .85 * k)); R.turn(P, "head", x=-2, y=6 * S(q), z=5 * S(2 * q))
    loop("cf_stream", sit, stream, 3.0, 40)
    def stretch(P, u, k): seat(P, 4 - 22 * k); L(P, (.40 - .1 * k, -.55 + .45 * k, -.75 + 1.6 * k), (-.2, -.85 + .8 * k, .0 + .95 * k)); Rr(P, (.40 - .1 * k, -.55 + .45 * k, -.75 + 1.6 * k), (-.2, -.85 + .8 * k, .0 + .95 * k)); R.turn(P, "head", x=-14 * k)
    def poses2(fn, ks):
        o = []
        for t, k, u in ks: P = cp(sit[0]); fn(P, u, k); o.append((t, P))
        return o
    write(R, "cf_stretch1", poses2(stretch, [(0, 0, 0), (.7, 1, 0), (1.5, .94, 0), (2.2, 0, 0)]))
    def yes(P, u, k): seat(P, 8 - 14 * k); Rr(P, (.45, -.55 + .3 * k, -.70 + 1.3 * k), (-.10, -.85 + .5 * k, .1 + .85 * k)); L(P, (.30, -.52, -.80), (-.26, -.95, .04)); hand(P, "l", KEY); R.turn(P, "head", x=-9 * k)
    write(R, "cf_yes1", poses2(yes, [(0, 0, 0), (.14, .3, 0), (.30, 1, 0), (.46, .7, 0), (.62, 1, 0), (1.1, 0, 0)]), {2: "snap"})

    # ------------------------------------------------- the story (game/story/plays)
    def hair(P, u): q = u * TAU; seat(P, 27 + 1.5 * S(q), -.04); hand(P, "l", (.30, -.62 + .01 * S(3 * q), 1.46), 1.3, -.2); hand(P, "r", (-.30, -.62 + .01 * S(3 * q + 1), 1.46), 1.3, -.2); R.turn(P, "head", x=14 + 2 * S(q), z=3 * S(2 * q))
    loop("cf_hair", sit, hair, 2.6, 40)
    def rave(P, u):                                             # one hand in his hair, the other one asks
        q = u * TAU; seat(P, 6 + 2 * S(q), -.03); hand(P, "l", (.40, -.18, 1.62), 1.3, .1); Rr(P, (.52, -.44, -.70), (.18 + .24 * S(3 * q), -.90, .22 + .30 * S(2 * q))); R.turn(P, "head", x=-6 + 4 * S(3 * q), z=5 * S(2 * q))
    loop("cf_rave", sit, rave, 1.5, 30)
    def shrink(P, u): q = u * TAU; seat(P, 21 + .6 * S(9 * q), -.05, -.02); hand(P, "l", (KEY[0], KEY[1], KEY[2] + .006 * S(5 * q))); hand(P, "r", (-.13, KEY[1], KEY[2] + .006 * S(6 * q))); R.turn(P, "head", x=17 + 1.2 * S(q), y=-5 + 2 * S(2 * q), z=-22 + 7 * S(q))
    loop("cf_shrink", sit, shrink, 3.6, 72)
    def freeze(P, u): q = u * TAU; seat(P, 12 + .5 * S(q), -.07); hand(P, "l", KEY); hand(P, "r", MOUSE); R.turn(P, "head", x=-12)
    loop("cf_freeze", sit, freeze, 4.0)
    def rest_(P, u): q = u * TAU; seat(P, -4 + 1.0 * S(q)); hand(P, "l", (.16, -.40, .66)); hand(P, "r", (-.16, -.40, .66)); R.turn(P, "head", x=-6, z=7 * S(q))
    loop("cf_rest", sit, rest_, 3.8)
    def clap(P, u): k = .5 + .5 * S(4 * u * TAU); seat(P, 3); hand(P, "l", (.05 + .16 * k, -.50, 1.06)); hand(P, "r", (-.05 - .16 * k, -.50, 1.06)); R.turn(P, "head", x=-8, z=4 * S(u * TAU))
    loop("cf_clap", sit, clap, 1.4, 42)
    def seatfilm(P, u): q = u * TAU; seat(P, 4); hand(P, "r", (-.12, -.66, 1.42 + .01 * S(q)), 1.0, -.5); hand(P, "l", (.10, -.60, 1.30), 1.0, -.6); R.turn(P, "head", x=-6, z=3 * S(q))
    loop("cf_seatfilm", sit, seatfilm, 3.4)
    def steps(P, u): q = u * TAU; seat(P, 24 + .8 * S(q), -.02); legs(P, .15, -.10, .50); hand(P, "l", (.10, -.62, .92 + .012 * max(0, S(3 * q)))); hand(P, "r", (-.10, -.62, .92)); R.turn(P, "head", x=10 + 1.5 * S(q))
    loop("cf_steps", sit, steps, 3.6)
    def film(P, u): st(0, .5)(P, u); Rr(P, (.26, -.66, -.30), (-.20, -.80, .56)); L(P, (.26, -.62, -.44), (-.20, -.80, .50)); R.turn(P, "head", x=-2)
    loop("cf_film", idle, film, 3.4)
    def mic(P, u): st(0)(P, u); q = u * TAU; Rr(P, (.34, -.42, -.70), (-.32, -.52, .80)); L(P, (.52, -.24, -.60 + .4 * max(0, S(q))), (.40, -.60, .30 + .5 * max(0, S(q)))); R.turn(P, "head", z=8 * S(q))
    loop("cf_mic", idle, mic, 2.8)
    def phones(P, u, k): seat(P, 10 + 4 * k, -.05); hand(P, "l", (KEY[0] + (.50 - KEY[0]) * k, KEY[1] + (-.06 - KEY[1]) * k, KEY[2] + (1.58 - KEY[2]) * k), 1.3, -.3); hand(P, "r", (MOUSE[0] + (-.50 - MOUSE[0]) * k, MOUSE[1] + (-.06 - MOUSE[1]) * k, MOUSE[2] + (1.58 - MOUSE[2]) * k), 1.3, -.3); R.turn(P, "head", x=-10 + 14 * k)
    write(R, "cf_phones1", poses2(phones, [(0, 0, 0), (.35, .8, 0), (.55, 1, 0), (.95, .96, 0), (1.35, 0, 0)]))
    def bump(P, u, k): seat(P, 4); R.turn(P, "spine", y=-16 * k); hand(P, "l", KEY); Rr(P, (.50, -.42, -.70), (-.10 - .5 * k, -.80, .1 + .2 * k)); R.turn(P, "head", x=-8, z=-24 * k, y=-6 * k)
    write(R, "cf_bump1", poses2(bump, [(0, 0, 0), (.20, .2, 0), (.36, 1, 0), (.52, .72, 0), (1.5, .8, 0), (1.9, 0, 0)]), {2: "snap"})
    def give(P, u, k): st(3 * k, 0)(P, u); Rr(P, (.30, -.10 - .55 * k, -.92 + .35 * k), (.04, -.30 - .65 * k, -.94 + 1.05 * k)); L(P, (.24, .02, -.96), (.06, -.22, -.97)); R.turn(P, "head", x=4 * k)
    write(R, "cf_give1", poses(give, [(0, 0, 0), (.4, 1, 0), (1.6, 1, 0), (2.1, 0, 0)]))
if __name__ == "__main__":
    from build import drop_ik, OUT
    arm = kit.rig([]); add(arm)
    for a in list(bpy.data.actions):
        if not a.name.startswith("cf_"): bpy.data.actions.remove(a)
    drop_ik(arm)
    for t in list(arm.animation_data.nla_tracks): arm.animation_data.nla_tracks.remove(t)
    arm.animation_data.action = None
    for a in bpy.data.actions:
        t = arm.animation_data.nla_tracks.new(); t.name = a.name; s = t.strips.new(a.name, 0, a)
        if a.slots: s.action_slot = a.slots[0]
    bpy.ops.export_scene.gltf(filepath=f"{OUT}/anims_cafe.glb", export_animations=True, export_animation_mode="NLA_TRACKS", export_yup=True, export_force_sampling=True, export_optimize_animation_size=True, export_def_bones=False)
    print("cafe anims", len(bpy.data.actions))
