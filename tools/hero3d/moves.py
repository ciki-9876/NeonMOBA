"""Moves of our own on the KayKit skeleton: poses taken from the base set, bent into character, and timed by hand.
Pose = {bone: (location, quaternion)} in bone space. Axes of turn(): x+ = lean forward, y+ = lean to his left, z+ = turn to his left."""
import bpy, math
from mathutils import Quaternion, Vector, Matrix
FPS = 24.0
UP = ("spine", "chest", "head", "upperarm.l", "lowerarm.l", "wrist.l", "hand.l", "handslot.l", "upperarm.r", "lowerarm.r", "wrist.r", "hand.r", "handslot.r")
LA = ("upperarm.l", "lowerarm.l", "wrist.l", "hand.l", "handslot.l"); RA = tuple(b[:-1] + "r" for b in LA)
LEGS = ("root", "hips") + tuple(f"{b}.{s}" for s in "lr" for b in ("upperleg", "lowerleg", "foot", "toes"))

class Rig:
    def __init__(self, arm):
        self.arm = arm; self.bones = [b.name for b in arm.data.bones if not b.name.startswith(("knee", "control", "heel", "IK", "elbow", "handIK"))]
        self.par = {b.name: (b.parent.name if b.parent else None) for b in arm.data.bones}
        self.rest = {}
        for b in arm.data.bones:
            m = b.matrix_local
            self.rest[b.name] = (b.parent.matrix_local.inverted() @ m) if b.parent else m.copy()
    def use(self, act):
        ad = self.arm.animation_data; ad.action = bpy.data.actions[act]
        if ad.action.slots: ad.action_slot = ad.action.slots[0]
    def pose(self, act, frame):
        self.use(act); bpy.context.scene.frame_set(int(frame), subframe=frame % 1)
        dg = bpy.context.evaluated_depsgraph_get(); ev = self.arm.evaluated_get(dg)
        out = {}
        for n in self.bones:                               # from the posed matrices: IK and constraints are already in there
            pb = ev.pose.bones[n]; p = pb.parent
            loc = (p.matrix.inverted() @ pb.matrix) if p else pb.matrix.copy()
            b = self.rest[n].inverted() @ loc
            l, q, s = b.decompose(); out[n] = (l, q)
        return out
    def mats(self, P):
        M = {}
        def get(n):
            if n not in M:
                l, q = P.get(n, (Vector(), Quaternion())); b = Matrix.Translation(l) @ q.to_matrix().to_4x4()
                M[n] = (get(self.par[n]) if self.par[n] else Matrix.Identity(4)) @ self.rest[n] @ b
            return M[n]
        for n in P: get(n)
        return M
    def turn(self, P, bone, x=0, y=0, z=0):
        M = self.mats(P); r = M[bone].to_quaternion()
        d = Quaternion((0, 0, 1), math.radians(z)) @ Quaternion((0, 1, 0), math.radians(y)) @ Quaternion((1, 0, 0), math.radians(x))
        base = ((M[self.par[bone]] if self.par[bone] else Matrix.Identity(4)) @ self.rest[bone]).to_quaternion()
        P[bone] = (P[bone][0], base.inverted() @ d @ r); return P
    def aim(self, P, bone, to, track=None, k=1.0):
        """swings the bone so that it (or `track`, a direction in the rest pose) points along `to`; no more twist than needed"""
        r = self.arm.data.bones[bone].matrix_local.to_quaternion(); t = Vector(track) if track else r @ Vector((0, 1, 0))
        M = self.mats(P); q = M[bone].to_quaternion(); cur = q @ r.inverted() @ t
        d = cur.rotation_difference(Vector(to).normalized()); d = Quaternion().slerp(d, k)
        base = ((M[self.par[bone]] if self.par[bone] else Matrix.Identity(4)) @ self.rest[bone]).to_quaternion()
        P[bone] = (P[bone][0], base.inverted() @ d @ q); return P
    def arm_to(self, P, s, up, fore, tip=None):
        """whole arm: direction of the upper arm, the forearm, and of the weapon in the hand"""
        self.aim(P, "upperarm." + s, up); self.aim(P, "lowerarm." + s, fore)
        for b in ("wrist.", "hand."): P[b + s] = (P[b + s][0], Quaternion())
        if tip: self.aim(P, "wrist." + s, tip, (0, -1, 0))
        return P
    def shift(self, P, x=0, y=0, z=0, bone="hips"):
        M = self.mats(P); base = ((M[self.par[bone]] if self.par[bone] else Matrix.Identity(4)) @ self.rest[bone]).to_quaternion()
        P[bone] = (P[bone][0] + base.inverted() @ Vector((x, y, z)), P[bone][1]); return P

def mix(a, b, k, bones=None):
    out = {}
    for n in a:
        w = k if bones is None or n in bones else 0.0
        out[n] = (a[n][0].lerp(b[n][0], w), a[n][1].slerp(b[n][1], w))
    return out
def cp(P): return {n: (v[0].copy(), v[1].copy()) for n, v in P.items()}

def write(R, name, keys, ease=None):
    """keys = [(seconds, pose)]; ease[i] shapes the way into key i: 'in' slow start, 'out' fast start, 'io' both, 'snap' almost at once"""
    act = bpy.data.actions.new(name); ad = R.arm.animation_data; ad.action = act
    for pb in R.arm.pose.bones: pb.rotation_mode = "QUATERNION"
    end = keys[-1][0]; n = int(round(end * FPS * 2)); last = {}
    for i in range(n + 1):
        t = min(end, i / (FPS * 2)); j = 0
        while j < len(keys) - 2 and t >= keys[j + 1][0]: j += 1
        a, b = keys[j], keys[j + 1]; u = min(1, max(0, (t - a[0]) / max(1e-6, b[0] - a[0])))
        e = (ease or {}).get(j + 1, "io")
        u = {"io": u * u * (3 - 2 * u), "in": u * u, "out": 1 - (1 - u) ** 2, "out3": 1 - (1 - u) ** 3, "snap": 1 - (1 - u) ** 5, "lin": u}[e]
        P = mix(a[1], b[1], u)
        for m in P:
            pb = R.arm.pose.bones[m]; q = P[m][1]
            if m in last and last[m].dot(q) < 0: q = -q
            last[m] = q
            pb.rotation_quaternion = q; pb.location = P[m][0]
            pb.keyframe_insert("rotation_quaternion", frame=t * FPS)
            if m in ("hips", "root"): pb.keyframe_insert("location", frame=t * FPS)
    return act

def layer(R, name, lower, upper, n, fn=None, period=None):
    """a loop: legs of one loop, upper body of another pose or loop. lower/upper = functions (0..1) -> pose"""
    keys = []
    L = period
    for i in range(n + 1):
        u = i / n; a, b = lower(u % 1.0), upper(u % 1.0)
        P = {m: (b[m] if m in UP else a[m]) for m in a}; P = {m: (v[0].copy(), v[1].copy()) for m, v in P.items()}
        if fn: fn(P, u)
        keys.append((u * L, P))
    write(R, name, keys, {i: "lin" for i in range(1, n + 1)})

def add(arm):
    R = Rig(arm); S = math.sin; TAU = 2 * math.pi
    idle = [R.pose("idle", 24 * i / 12) for i in range(13)]
    run = [R.pose("run", 19 * i / 19) for i in range(20)]
    at = lambda seq: (lambda u: seq[int(round(u * (len(seq) - 1))) % len(seq)])
    R_len = lambda a: bpy.data.actions[a].frame_range[1]
    guard = R.pose("block", 10); low = R.pose("big_idle", 6)

    # ================================================= 铁壁
    def ai(P, u):                                              # breathes behind his shield, weight on the back foot
        b = S(u * TAU); R.shift(P, z=-0.030 + 0.012 * b, y=0.02); R.turn(P, "spine", x=5 + 1.5 * b, z=-9); R.turn(P, "head", x=-3 - 1.5 * b, z=8)
        R.turn(P, "upperarm.r", x=2.5 * b)
    ab = [mix(idle[i % 13], guard, 0.62, LA + ("chest", "spine")) for i in range(13)]
    layer(R, "aegis_idle", at(idle), at(ab), 24, ai, 1.9)
    def ar(P, u):                                              # a heavy trot, shield leading
        R.turn(P, "spine", x=9, z=-8 + 5 * S(u * TAU)); R.turn(P, "head", x=-6, z=8 - 4 * S(u * TAU)); R.shift(P, z=-0.02 + 0.045 * abs(S(u * TAU)))
        R.turn(P, "spine", y=5 * S(u * TAU))
    arb = [mix(run[i], guard, 0.60, LA) for i in range(20)]
    layer(R, "aegis_run", at(run), at(arb), 19, ar, 0.86)

    start = cp(mix(idle[0], guard, 0.62, LA + ("chest", "spine")))
    def charge(lean, leg):
        P = cp(mix(run[leg], guard, 1.0, UP)); R.shift(P, z=-0.12, y=-0.10); R.turn(P, "hips", x=8); R.turn(P, "spine", x=lean, z=-30); R.turn(P, "head", x=-lean, z=26)
        R.turn(P, "upperarm.l", x=-lean - 6); R.arm_to(P, "r", (-.45, .75, -.35), (-.2, .9, .1), (-.2, .8, .5)); return P
    wind = cp(start); R.shift(wind, z=-0.12, y=0.10); R.turn(wind, "spine", x=-10, z=22); R.turn(wind, "head", x=6, z=-20)
    hitp = cp(charge(6, 5)); R.turn(hitp, "spine", z=40, x=-10); R.turn(hitp, "upperarm.l", x=-22, z=14); R.shift(hitp, y=-0.10, z=0.06)
    write(R, "aegis_w", [(0, start), (0.12, wind), (0.20, charge(16, 4)), (0.29, charge(19, 13)), (0.38, charge(16, 4)), (0.45, hitp), (0.60, hitp), (0.86, start)], {1: "out", 2: "snap", 5: "snap", 6: "lin"})

    up = cp(start); R.turn(up, "spine", x=-10, z=14); R.turn(up, "head", x=-12); R.arm_to(up, "r", (-.55, -.25, .80), (-.12, -.15, 1.0), (.10, .10, 1.0)); R.shift(up, z=0.04)
    kneel = cp(start); R.shift(kneel, z=-0.10); R.turn(kneel, "spine", x=16); R.turn(kneel, "upperarm.r", x=-30)
    write(R, "aegis_q", [(0, start), (0.10, kneel), (0.24, up), (0.52, up), (0.80, start)], {1: "out", 2: "snap", 3: "lin"})

    coil = cp(start); R.shift(coil, z=-0.17); R.turn(coil, "spine", x=30); R.turn(coil, "chest", x=12); R.turn(coil, "head", x=10); R.turn(coil, "upperarm.l", y=18); R.turn(coil, "upperarm.r", y=-24, x=-20)
    def roar(k, j):
        P = cp(R0); R.turn(P, "spine", x=-20 + j); R.turn(P, "chest", x=-12); R.turn(P, "head", x=-22 - 3 * j, z=4 * j); R.shift(P, z=-0.05)
        R.arm_to(P, "r", (-.90, .15, -.25 + .03 * j), (-.55, -.35, .70), (-.55, .10, .85)); R.arm_to(P, "l", (.90, .15, -.25 - .03 * j), (.55, -.45, .60))
        return P
    R0 = idle[0]
    ks = [(0, start), (0.20, coil), (0.30, roar(1, 0))] + [(0.30 + 0.05 * i, roar(1, (1 if i % 2 else -1) * (1.6 - 0.1 * i))) for i in range(1, 11)] + [(1.15, start)]
    write(R, "aegis_r", ks, {1: "out", 2: "snap"})

    # win: sword to the sky, then the shield is planted and he nods
    w1 = cp(up); R.turn(w1, "spine", z=-14); R.arm_to(w1, "l", (.75, -.1, -.55), (.55, -.75, .0)); R.shift(w1, z=0.06)
    w0 = cp(kneel); w2 = cp(w1); R.shift(w2, z=0.05); R.turn(w2, "head", z=12)
    w3 = cp(start); R.turn(w3, "spine", x=-6); R.turn(w3, "head", x=8); w4 = cp(w3); R.turn(w4, "head", x=-14)
    write(R, "aegis_win", [(0, start), (0.24, w0), (0.42, w1), (0.62, w2), (0.82, w1), (1.02, w2), (1.22, w1), (1.70, w3), (2.0, w4), (2.4, start)], {1: "out", 2: "snap"})

    # ================================================= 绯刃
    def bi(P, u):                                              # low, sideways, the blade trailing, small nervous shifts
        b = S(u * TAU); R.shift(P, z=-0.055 + 0.014 * b, x=0.010 * S(u * TAU * 2)); R.turn(P, "spine", x=8 + 1.6 * b, z=-20); R.turn(P, "chest", z=-6); R.turn(P, "head", x=-8 - 1.6 * b, z=26)
    rest_arm = cp(idle[0]); R.turn(rest_arm, "upperarm.r", x=22, z=-16, y=-14); R.turn(rest_arm, "lowerarm.r", x=16); R.turn(rest_arm, "wrist.r", x=34, z=-34)
    R.turn(rest_arm, "upperarm.l", x=-26, z=-6); R.turn(rest_arm, "lowerarm.l", x=-34, z=-30)
    bb = [mix(idle[i % 13], rest_arm, 1.0, LA + RA) for i in range(13)]
    layer(R, "blade_idle", at(idle), at(bb), 24, bi, 1.7)
    def br(P, u):                                              # the ninja run: chest low, arms thrown back
        R.shift(P, z=-0.07 + 0.040 * abs(S(u * TAU)), y=-0.04); R.turn(P, "hips", x=12); R.turn(P, "spine", x=26, z=4 * S(u * TAU)); R.turn(P, "head", x=-34, z=-4 * S(u * TAU))
        w = 0.10 * S(u * TAU * 2)
        R.arm_to(P, "r", (-.45, .80, -.35 + w), (-.20, .95, .05 + w), (-.25, .92, .20 + w)); R.arm_to(P, "l", (.45, .80, -.35 - w), (.22, .95, .05 - w))
    rest_arm_q = {n: v[1].copy() for n, v in idle[0].items()}
    layer(R, "blade_run", at(run), at(run), 19, br, 0.62)

    bs = cp(bb[0]); bi(bs, 0.0)
    crouch = cp(bs); R.shift(crouch, z=-0.16, y=0.06); R.turn(crouch, "spine", x=20, z=-24); R.turn(crouch, "head", x=-14, z=24); R.turn(crouch, "upperarm.r", x=18, z=-26)
    fly = cp(run[5]); R.shift(fly, z=-0.18, y=-0.12); R.turn(fly, "hips", x=20); R.turn(fly, "spine", x=16, z=-34); R.turn(fly, "head", x=-34, z=30)
    for b in RA: fly[b] = (fly[b][0], crouch[b][1].copy())
    R.arm_to(fly, "r", (-.55, .75, -.2), (-.3, .9, .05), (-.45, .85, .12)); R.arm_to(fly, "l", (.3, -.85, -.1), (-.2, -.9, .25))
    cut = R.pose("big_slash", 13); done = R.pose("big_slash", 17)
    end = cp(done); R.shift(end, z=-0.13); R.turn(end, "spine", x=14, z=16); R.turn(end, "head", x=-10, z=-14)
    for b in LA: end[b] = (end[b][0], bs[b][1].copy())
    R.turn(end, "upperarm.l", x=40, z=26)
    write(R, "blade_w", [(0, bs), (0.09, crouch), (0.15, fly), (0.30, fly), (0.36, mix(fly, end, 0.6)), (0.42, end), (0.74, end), (1.0, bs)], {1: "out", 2: "snap", 3: "lin", 4: "in", 5: "out", 6: "lin"})

    show = cp(bs); R.turn(show, "spine", x=-6, z=20); R.turn(show, "upperarm.r", x=-68, z=34); R.turn(show, "lowerarm.r", x=-26, z=40); R.turn(show, "wrist.r", z=36)
    R.turn(show, "upperarm.l", x=-40, z=-22); sweep = cp(show); R.turn(sweep, "upperarm.l", z=52, x=-12); R.turn(sweep, "head", z=16); R.turn(sweep, "spine", z=8)
    flick = cp(bs); R.turn(flick, "upperarm.r", x=30, z=-46); R.turn(flick, "spine", z=-22); R.turn(flick, "head", z=16)
    write(R, "blade_q", [(0, bs), (0.12, show), (0.32, sweep), (0.42, flick), (0.60, flick), (0.80, bs)], {1: "snap", 2: "io", 3: "snap", 4: "lin"})

    # win: the blade twirls once and rests on the shoulder, the free hand on the hip
    s1 = cp(bs); R.turn(s1, "spine", z=20, x=-8); R.turn(s1, "head", z=-14); R.arm_to(s1, "r", (-.6, -.55, -.35), (-.25, -.75, .60), (-.1, -.7, .7))
    s2 = cp(s1); R.aim(s2, "wrist.r", (-.5, .5, .7), (0, -1, 0)); s3 = cp(s1); R.aim(s3, "wrist.r", (-.6, .1, -.8), (0, -1, 0))
    s4 = cp(idle[0]); R.shift(s4, x=0.05); R.turn(s4, "hips", y=5); R.turn(s4, "spine", y=-9, z=10); R.turn(s4, "head", y=8, z=-6)
    R.arm_to(s4, "r", (-.62, -.35, -.70), (-.05, -.45, .90), (-.30, .80, .52)); R.arm_to(s4, "l", (.85, .25, -.50), (-.55, -.45, -.65))
    s5 = cp(s4); R.turn(s5, "head", y=-5, x=-4); R.shift(s5, z=-0.012); R.turn(s5, "spine", x=2)
    write(R, "blade_win", [(0, bs), (0.18, s1), (0.32, s2), (0.46, s3), (0.70, s4), (1.4, s5), (2.1, s4), (2.8, s5), (3.5, s4)], {1: "snap", 2: "lin", 3: "lin", 4: "out3"})
    write(R, "blade_pose", [(0, s4), (1.0, s5), (2.0, s4)])
    a1 = cp(start); R.turn(a1, "head", x=2); a2 = cp(a1); R.shift(a2, z=-0.014); R.turn(a2, "spine", x=2); R.turn(a2, "head", z=5)
    write(R, "aegis_pose", [(0, a1), (1.1, a2), (2.2, a1)])

    # ================================================= 圣光
    def st(P, up, fore, tip):                                  # the right arm; the sun on the staff always looks forward
        R.arm_to(P, "r", up, fore, tip); M = R.mats(P); q = M["handslot.r"].to_quaternion() @ arm.data.bones["handslot.r"].matrix_local.to_quaternion().inverted()
        t = (q @ Vector((0, -1, 0))).normalized(); x = q @ Vector((1, 0, 0)); w = Vector((1, -0.25, 0)); w = (w - t * w.dot(t)).normalized(); x = (x - t * x.dot(t)).normalized()
        d = Quaternion(t, math.atan2(x.cross(w).dot(t), x.dot(w))); cur = M["wrist.r"].to_quaternion(); base = (M[R.par["wrist.r"]] @ R.rest["wrist.r"]).to_quaternion()
        P["wrist.r"] = (P["wrist.r"][0], base.inverted() @ d @ cur); return P
    stand = cp(idle[0]); st(stand, (-.72, -.12, -.68), (-.42, -.78, .10), (-.10, -.06, 1.0)); R.arm_to(stand, "l", (.42, .02, -.90), (-.10, -.72, .28))
    def li(P, u):                                              # upright and calm, the staff beside him, the free hand open before the chest
        b = S(u * TAU); R.shift(P, z=0.004 + 0.010 * b, x=0.012 * S(u * TAU)); R.turn(P, "spine", x=-1 + 1.2 * b, y=1.4 * b, z=6); R.turn(P, "head", x=2 - 1.6 * b, y=-3 - 2 * b, z=-4)
        R.turn(P, "upperarm.l", x=-3 * S(u * TAU + 0.7))
    def lib(u): P = cp(idle[int(round(u * 12)) % 13]); return mix(P, stand, 1.0, LA + RA)
    layer(R, "lumen_idle", at(idle), lib, 24, li, 2.3)
    def lr(P, u):                                              # light steps, the staff held out of the way
        s_ = S(u * TAU); R.turn(P, "spine", x=11, z=3 * s_); R.turn(P, "head", x=-9, z=-3 * s_); R.shift(P, z=0.030 * abs(s_))
        st(P, (-.52, -.05, -.85), (-.25, -.80, -.05 + .10 * s_), (-.30, -.42 - .05 * s_, .85)); R.arm_to(P, "l", (.55, .30 + .25 * s_, -.75), (.35, -.45, -.55 + .3 * s_))
    layer(R, "lumen_run", at(run), at(run), 19, lr, 0.80)
    ls = cp(stand); li(ls, 0.0)
    # basic attack: the staff dips back and flicks a spark forward (release at 0.30)
    a0 = cp(ls); R.shift(a0, y=0.05, z=-0.02); R.turn(a0, "spine", x=-7, z=-24); R.turn(a0, "head", x=4, z=22); st(a0, (-.70, .35, -.45), (-.45, -.10, .88), (-.30, .45, .85))
    a1_ = cp(ls); R.shift(a1_, y=-0.07, z=-0.05); R.turn(a1_, "spine", x=12, z=26); R.turn(a1_, "head", x=-8, z=-24); st(a1_, (-.20, -.92, -.10), (.02, -1.0, .06), (.05, -.72, .70)); R.arm_to(a1_, "l", (.60, .55, -.55), (.55, .35, -.45))
    a2_ = cp(a1_); R.turn(a2_, "wrist.r", x=14); R.turn(a2_, "spine", x=2)
    write(R, "lumen_atk", [(0, ls), (0.18, a0), (0.30, a1_), (0.44, a2_), (0.78, ls)], {1: "out", 2: "snap", 3: "lin"})
    # heal: the free hand gathers the light and gives it away
    h0 = cp(ls); R.turn(h0, "spine", x=8, z=18); R.turn(h0, "head", x=10, z=-6); R.arm_to(h0, "l", (.25, -.55, -.70), (-.65, -.50, .45)); R.shift(h0, z=-0.04)
    h1 = cp(ls); R.turn(h1, "spine", x=-6, z=-16); R.turn(h1, "head", x=-8, z=12); R.arm_to(h1, "l", (.45, -.80, .28), (.22, -.92, .32)); R.shift(h1, z=0.03, y=-0.05); st(h1, (-.60, .25, -.70), (-.35, -.45, .30), (-.20, .05, 1.0))
    h2 = cp(h1); R.turn(h2, "lowerarm.l", x=-7); R.shift(h2, z=0.01)
    write(R, "lumen_w", [(0, ls), (0.10, h0), (0.20, h1), (0.50, h2), (0.82, ls)], {1: "out", 2: "snap", 3: "lin"})
    # judgement: the staff goes up with both hands and comes down on the ground
    q0 = cp(ls); R.turn(q0, "spine", x=-14); R.turn(q0, "head", x=-14); st(q0, (-.35, -.50, .80), (.10, -.25, .96), (.0, -.05, 1.0)); R.arm_to(q0, "l", (.45, -.45, .77), (-.20, -.30, .93)); R.shift(q0, z=0.06)
    q1 = cp(ls); R.turn(q1, "spine", x=20); R.turn(q1, "head", x=-8); st(q1, (-.50, -.70, -.50), (-.22, -.92, -.25), (-.06, -.24, .97)); R.arm_to(q1, "l", (.60, .35, -.70), (.70, .05, -.30)); R.shift(q1, z=-0.14, y=-0.04)
    write(R, "lumen_q", [(0, ls), (0.14, q0), (0.26, q0), (0.33, q1), (0.62, q1), (0.95, ls)], {1: "out", 2: "lin", 3: "snap", 4: "lin"})
    # rebirth: he rises on his toes, arms wide, face to the light
    r0 = cp(ls); R.shift(r0, z=-0.12); R.turn(r0, "spine", x=22); R.turn(r0, "head", x=18); R.arm_to(r0, "l", (.20, -.70, -.68), (-.60, -.60, .40)); st(r0, (-.30, -.60, -.70), (.25, -.75, .25), (.0, -.1, 1.0))
    def rise(k):
        P = cp(ls); R.shift(P, z=0.16 + 0.03 * k); R.turn(P, "spine", x=-14 - 2 * k); R.turn(P, "head", x=-20 - 2 * k); R.arm_to(P, "l", (.88, -.05, .38 + .05 * k), (.72, -.15, .68)); st(P, (-.80, -.10, .50 + .05 * k), (-.35, -.10, .93), (-.10, .0, 1.0))
        for s_ in "lr": R.turn(P, "foot." + s_, x=34)
        return P
    write(R, "lumen_r", [(0, ls), (0.20, r0), (0.36, rise(0)), (0.62, rise(1)), (0.88, rise(0)), (1.10, rise(1)), (1.45, ls)], {1: "out", 2: "snap"})
    # win: staff to the sky, a small hop, then a wave
    v0 = cp(q0); R.arm_to(v0, "l", (.80, -.25, .50), (.45, -.35, .82)); R.shift(v0, z=0.10); v1 = cp(v0); R.shift(v1, z=-0.10); R.turn(v1, "spine", x=8)
    v2 = cp(ls); R.arm_to(v2, "l", (.75, -.25, .30), (.35, -.30, .88)); R.turn(v2, "head", y=-10, z=-6); v3 = cp(v2); R.arm_to(v3, "l", (.75, -.25, .30), (.75, -.25, .62)); R.turn(v3, "spine", y=2)
    write(R, "lumen_win", [(0, ls), (0.16, r0), (0.32, v0), (0.52, v1), (0.70, v0), (0.90, v1), (1.20, v2), (1.42, v3), (1.64, v2), (1.86, v3), (2.08, v2), (2.5, ls)], {1: "out", 2: "snap"})
    p1 = cp(ls); R.turn(p1, "head", y=-7, x=-3); p2 = cp(p1); R.shift(p2, z=0.012); R.turn(p2, "head", y=3, x=2); R.turn(p2, "upperarm.l", x=-5)
    write(R, "lumen_pose", [(0, p1), (1.2, p2), (2.4, p1)])


    # ================================================= 霜铠
    big = [R.pose("big_idle", i * R_len("big_idle") / 12) for i in range(13)]
    def fi(P, u):                                              # wide stance, both hands on the hammer, slow heavy breath
        b = S(u * TAU); R.shift(P, z=-0.050 + 0.012 * b); R.turn(P, "spine", x=5 + 1.8 * b, z=-6); R.turn(P, "head", x=-4 - 1.4 * b, z=8 + 2 * S(u * TAU * .5 + .4) * 0)
    layer(R, "frost_idle", at(idle), at(big), 24, fi, 2.2)
    def frn(P, u):                                             # a lumbering run: the hammer swings low beside him
        s_ = S(u * TAU); R.turn(P, "spine", x=13, z=-10 + 7 * s_, y=6 * s_); R.turn(P, "head", x=-10, z=10 - 5 * s_); R.shift(P, z=-0.03 + 0.055 * abs(s_))
    layer(R, "frost_run", at(run), at(big), 19, frn, 0.90)
    fs = cp(big[0]); fi(fs, 0.0)
    BA = LA + RA
    def two(P, up, fore, tip):                                 # right arm leads, the left hand stays on the pole
        R.arm_to(P, "r", up, fore, tip); M = R.mats(P); t = Vector(tip).normalized(); h = M["handslot.r"].to_translation() - t * 0.30; s_ = M["upperarm.l"].to_translation(); d = (h - s_); L_ = min(d.length, .50)
        e = s_ + d * .5 + Vector((.25, .05, -.12)).normalized() * math.sqrt(max(0.004, .0676 - (L_ * .5) ** 2)); R.aim(P, "upperarm.l", e - s_)
        M = R.mats(P); w = M["lowerarm.l"].to_translation(); R.aim(P, "lowerarm.l", h - w); return P
    # right click: the hammer comes down in front and the ice runs away from it (0.20)
    w0 = cp(fs); R.shift(w0, z=0.05, y=0.04); R.turn(w0, "spine", x=-16, z=-4); R.turn(w0, "head", x=-6, z=4); two(w0, (-.50, -.30, .82), (.20, .10, .97), (.10, .85, .52))
    w1 = cp(fs); R.shift(w1, z=-0.17, y=-0.10); R.turn(w1, "hips", x=8); R.turn(w1, "spine", x=30, z=4); R.turn(w1, "head", x=-24, z=-2); two(w1, (-.35, -.72, -.60), (.25, -.72, -.64), (.10, -.93, -.24))
    w2 = cp(w1); R.shift(w2, z=0.02); R.turn(w2, "spine", x=-4)
    write(R, "frost_w", [(0, fs), (0.12, w0), (0.20, w1), (0.42, w2), (0.80, fs)], {1: "out", 2: "in", 3: "out", 4: "io"})
    # Q: he sets the hammer upright before him and braces behind it
    q0 = cp(fs); R.shift(q0, z=0.03); R.turn(q0, "spine", x=-8); two(q0, (-.55, -.60, .20), (.45, -.60, .55), (.02, -.05, 1.0))
    q1 = cp(fs); R.shift(q1, z=-0.17, y=0.05); R.turn(q1, "spine", x=14); R.turn(q1, "head", x=-12, z=-4); two(q1, (-.55, -.62, -.42), (.55, -.70, .20), (.0, -.04, 1.0))
    q2 = cp(q1); R.turn(q2, "head", x=-6); R.shift(q2, z=0.015)
    write(R, "frost_q", [(0, fs), (0.08, q0), (0.16, q1), (0.52, q2), (0.85, fs)], {1: "out", 2: "snap", 3: "lin"})
    # R: up on his toes, the hammer over his head, then everything into the ground (0.30)
    r0 = cp(fs); R.shift(r0, z=-0.12); R.turn(r0, "spine", x=16, z=-30); R.turn(r0, "head", x=-8, z=26); two(r0, (-.75, .30, -.55), (-.20, .55, -.55), (-.30, .70, -.60))
    r1 = cp(fs); R.shift(r1, z=0.16); R.turn(r1, "spine", x=-24); R.turn(r1, "head", x=-14); two(r1, (-.30, -.20, .93), (.20, .10, .97), (.05, .45, .89))
    for s_ in "lr": R.turn(r1, "foot." + s_, x=34)
    r2 = cp(fs); R.shift(r2, z=-0.24, y=-0.08); R.turn(r2, "hips", x=10); R.turn(r2, "spine", x=36); R.turn(r2, "head", x=-20); two(r2, (-.30, -.76, -.58), (.22, -.70, -.68), (.05, -.97, -.16))
    r3 = cp(r2); R.shift(r3, z=0.03); R.turn(r3, "spine", x=-6); R.turn(r3, "head", x=-8)
    write(R, "frost_r", [(0, fs), (0.09, r0), (0.21, r1), (0.30, r2), (0.72, r3), (1.20, fs)], {1: "out", 2: "out", 3: "in", 4: "out", 5: "io"})
    # win: the hammer goes to the sky, comes down, he leans on it
    v0 = cp(r1); v1 = cp(v0); R.shift(v1, z=-0.10); v2 = cp(q1); R.shift(v2, z=0.15); R.turn(v2, "spine", x=-12); R.turn(v2, "head", x=6); v3 = cp(v2); R.turn(v3, "head", x=-12)
    write(R, "frost_win", [(0, fs), (0.18, r0), (0.36, v0), (0.56, v1), (0.76, v0), (1.10, v2), (1.45, v3), (1.75, v2), (2.3, fs)], {1: "out", 2: "snap"})
    p1 = cp(v2); p2 = cp(p1); R.shift(p2, z=0.012); R.turn(p2, "head", z=8, x=-3); write(R, "frost_pose", [(0, p1), (1.3, p2), (2.6, p1)])

    # ================================================= 烬星
    est = cp(idle[0]); R.arm_to(est, "r", (-.62, -.30, -.72), (-.22, -.88, .42), (-.05, -.70, .72)); R.arm_to(est, "l", (.80, .28, -.52), (-.55, -.40, -.72))
    def ei(P, u):                                              # hip out, the fire dancing over his open hand
        b = S(u * TAU); R.shift(P, x=0.035, z=0.004 + 0.009 * b); R.turn(P, "hips", y=4); R.turn(P, "spine", x=-3 + 1.2 * b, y=-7, z=8); R.turn(P, "head", x=1 - 1.2 * b, y=6, z=-6); R.turn(P, "upperarm.r", x=-3 * S(u * TAU + .8))
    def eib(u): return mix(cp(idle[int(round(u * 12)) % 13]), est, 1.0, BA)
    layer(R, "ember_idle", at(idle), eib, 24, ei, 1.8)
    def er(P, u):                                              # quick and leaning, the fire trails behind the hand
        s_ = S(u * TAU); R.turn(P, "spine", x=18, z=5 * s_); R.turn(P, "head", x=-16, z=-5 * s_); R.shift(P, z=-0.01 + 0.035 * abs(s_))
        R.arm_to(P, "r", (-.72, .42, -.50), (-.50, .52, -.45 + .15 * s_), (-.42, .72, .30)); R.arm_to(P, "l", (.45, .30 + .40 * s_, -.80), (.25, -.45, -.40 + .35 * s_))
    layer(R, "ember_run", at(run), at(run), 19, er, 0.70)
    es = cp(eib(0.0)); ei(es, 0.0)
    a0 = cp(es); R.shift(a0, y=0.06, z=-0.03); R.turn(a0, "spine", x=-9, z=-34); R.turn(a0, "head", x=4, z=32); R.arm_to(a0, "r", (-.72, .62, .22), (-.35, .30, .88), (-.20, .35, .90)); R.arm_to(a0, "l", (.35, -.85, -.10), (.10, -.95, .12))
    a1 = cp(es); R.shift(a1, y=-0.09, z=-0.07); R.turn(a1, "spine", x=16, z=34); R.turn(a1, "head", x=-12, z=-32); R.arm_to(a1, "r", (-.16, -.97, -.08), (.08, -.99, -.02), (.05, -.80, .55)); R.arm_to(a1, "l", (.72, .58, -.35), (.60, .55, -.40))
    a2 = cp(a1); R.turn(a2, "spine", z=8, x=3); R.turn(a2, "lowerarm.r", x=10)
    write(R, "ember_atk", [(0, es), (0.15, a0), (0.25, a1), (0.40, a2), (0.72, es)], {1: "out", 2: "in", 3: "out"})
    def ch(u):                                                 # holds the fire back with both hands while it grows
        j = 0.7 * S(u * TAU * 3); P = cp(es); R.shift(P, y=0.07, z=-0.11); R.turn(P, "spine", x=6 + j, z=-32); R.turn(P, "head", x=-6, z=30 - j)
        R.arm_to(P, "r", (-.55, .52, -.55), (-.05, -.55, .42 + .02 * j), (.10, -.55, .80)); R.arm_to(P, "l", (.20, -.72, -.45), (-.72, -.20, .30), None); return P
    write(R, "ember_charge", [(i / 8 * .6, ch(i / 8)) for i in range(9)])
    f1 = cp(es); R.shift(f1, y=-0.16, z=-0.12); R.turn(f1, "hips", x=6); R.turn(f1, "spine", x=22, z=30); R.turn(f1, "head", x=-18, z=-28); R.arm_to(f1, "r", (-.12, -.98, -.02), (.04, -.99, .04), (.0, -.82, .55)); R.arm_to(f1, "l", (.10, -.96, -.10), (-.10, -.98, .05))
    f2 = cp(f1); R.shift(f2, y=0.07, z=0.03); R.turn(f2, "spine", x=-12); R.turn(f2, "upperarm.r", x=-14); R.turn(f2, "upperarm.l", x=-14)
    write(R, "ember_w", [(0, ch(0)), (0.06, f1), (0.16, f2), (0.36, f2), (0.66, es)], {1: "snap", 2: "out", 3: "lin"})
    g0 = cp(es); R.shift(g0, z=-0.06); R.turn(g0, "spine", x=10, z=-14); R.turn(g0, "head", x=6, z=10); R.arm_to(g0, "r", (-.55, .10, -.80), (-.10, -.60, .10), (-.1, -.7, .6)); R.arm_to(g0, "l", (.55, .10, -.80), (.10, -.60, .10))
    g1 = cp(es); R.shift(g1, z=0.09); R.turn(g1, "spine", x=-14); R.turn(g1, "head", x=-6); R.arm_to(g1, "r", (-.62, -.32, .72), (-.10, -.35, .92), (.0, -.45, .88)); R.arm_to(g1, "l", (.62, -.32, .72), (.10, -.35, .92))
    g2 = cp(g1); R.turn(g2, "spine", x=6)
    write(R, "ember_q", [(0, es), (0.13, g0), (0.25, g1), (0.48, g2), (0.82, es)], {1: "out", 2: "in", 3: "lin"})
    # R: he points at the sky, takes hold of the star, and tears it down
    m0 = cp(es); R.shift(m0, z=0.10); R.turn(m0, "spine", x=-20, z=-10); R.turn(m0, "head", x=-26); R.arm_to(m0, "r", (-.30, -.12, .95), (.05, -.08, .99), (.0, -.10, 1.0)); R.arm_to(m0, "l", (.80, .30, -.50), (.60, .10, -.70))
    m1 = cp(m0); R.turn(m1, "head", x=-3); R.shift(m1, z=0.02)
    m2 = cp(es); R.shift(m2, z=-0.17, y=-0.08); R.turn(m2, "hips", x=8); R.turn(m2, "spine", x=30, z=22); R.turn(m2, "head", x=-26, z=-20); R.arm_to(m2, "r", (-.22, -.82, -.52), (.15, -.72, -.65), (.1, -.72, -.60)); R.arm_to(m2, "l", (.72, .62, -.10), (.55, .70, .15))
    write(R, "ember_r", [(0, es), (0.12, g0), (0.26, m0), (0.62, m1), (0.78, m2), (1.10, m2), (1.45, es)], {1: "out", 2: "snap", 3: "lin", 4: "in", 5: "lin"})
    b0 = cp(m0); b1 = cp(b0); R.shift(b1, z=-0.09); b2 = cp(es); R.turn(b2, "spine", x=-6, z=6); R.arm_to(b2, "r", (-.60, -.55, .25), (-.05, -.55, .80), (.0, -.4, .9)); R.turn(b2, "head", x=-6, y=-6); b3 = cp(b2); R.turn(b3, "wrist.r", x=-16); R.turn(b3, "head", y=10)
    write(R, "ember_win", [(0, es), (0.14, g0), (0.30, b0), (0.50, b1), (0.70, b0), (1.05, b2), (1.35, b3), (1.65, b2), (1.95, b3), (2.5, es)], {1: "out", 2: "snap"})
    p1 = cp(b2); R.shift(p1, x=.03); p2 = cp(p1); R.shift(p2, z=0.012); R.turn(p2, "head", y=-5, x=3); R.turn(p2, "wrist.r", x=-8); write(R, "ember_pose", [(0, p1), (1.0, p2), (2.0, p1)])

    # ================================================= 潮歌
    tst = cp(idle[0]); st(tst, (-.80, -.12, -.58), (-.44, -.76, .14), (-.20, -.10, 1.0)); R.arm_to(tst, "l", (.62, -.10, -.78), (.30, -.62, .55))
    def ti(P, u):                                              # sways like weed in slow water
        b = S(u * TAU); c_ = math.cos(u * TAU); R.shift(P, x=0.022 * b, z=0.008 + 0.010 * c_); R.turn(P, "hips", y=3 * b); R.turn(P, "spine", x=-2, y=-4.5 * b, z=5); R.turn(P, "head", x=1.5 * c_, y=5 * b, z=-4); R.turn(P, "upperarm.l", y=-6 * b, x=-4 * c_)
    def tib(u): return mix(cp(idle[int(round(u * 12)) % 13]), tst, 1.0, BA)
    layer(R, "tide_idle", at(idle), tib, 24, ti, 2.8)
    def trn(P, u):                                             # skips, arms open like a swimmer
        s_ = S(u * TAU); R.turn(P, "spine", x=9, z=5 * s_, y=3 * s_); R.turn(P, "head", x=-8, z=-5 * s_); R.shift(P, z=0.045 * abs(s_) + .01)
        st(P, (-.72, .10, -.66), (-.52, -.55, .0 + .10 * s_), (-.42, -.20, .88)); R.arm_to(P, "l", (.80, .22 * s_, -.42), (.62, -.30, -.10 + .25 * s_))
    layer(R, "tide_run", at(run), at(run), 19, trn, 0.76)
    ts = cp(tib(0.0)); ti(ts, 0.0)
    a0 = cp(ts); R.shift(a0, y=0.05); R.turn(a0, "spine", x=-6, z=-28, y=-6); R.turn(a0, "head", z=26); st(a0, (-.80, .45, .05), (-.55, .10, .80), (-.55, .35, .74)); R.arm_to(a0, "l", (.35, -.80, -.30), (.05, -.90, .30))
    a1 = cp(ts); R.shift(a1, y=-0.07, z=-0.05); R.turn(a1, "spine", x=12, z=28, y=4); R.turn(a1, "head", x=-8, z=-26); st(a1, (-.25, -.92, -.05), (.10, -.99, .04), (.22, -.78, .58)); R.arm_to(a1, "l", (.80, .45, -.20), (.70, .35, .20))
    a2 = cp(a1); R.turn(a2, "spine", z=7)
    write(R, "tide_atk", [(0, ts), (0.17, a0), (0.28, a1), (0.42, a2), (0.76, ts)], {1: "out", 2: "in", 3: "out"})
    w0 = cp(ts); R.shift(w0, z=-0.08); R.turn(w0, "spine", x=14, z=14); R.turn(w0, "head", x=10, z=-8); R.arm_to(w0, "l", (.35, -.60, -.70), (-.10, -.80, -.45)); st(w0, (-.72, .10, -.68), (-.40, -.62, .10), (-.25, -.05, 1.0))
    w1 = cp(ts); R.shift(w1, z=0.07, y=-0.03); R.turn(w1, "spine", x=-9, z=-14); R.turn(w1, "head", x=-12, z=10); R.arm_to(w1, "l", (.42, -.62, .66), (.10, -.35, .93)); st(w1, (-.80, .20, -.45), (-.50, -.40, .30), (-.40, .10, .92))
    w2 = cp(w1); R.turn(w2, "lowerarm.l", x=-10, y=6); R.shift(w2, z=-.02)
    write(R, "tide_w", [(0, ts), (0.08, w0), (0.17, w1), (0.46, w2), (0.80, ts)], {1: "out", 2: "snap", 3: "lin"})
    # Q: the staff stirs the sea in front of her
    def stir(a, dn):
        P = cp(ts); R.shift(P, z=-0.05 * dn, y=-0.03 * dn); R.turn(P, "spine", x=12 * dn, z=12 * S(a)); R.turn(P, "head", x=-6 * dn, z=-10 * S(a)); st(P, (-.30 + .18 * S(a), -.78, -.35), (.05 + .25 * S(a), -.90, -.10 + .20 * math.cos(a)), (.32 * S(a), -.80, .20 + .42 * math.cos(a)))
        R.arm_to(P, "l", (.70, -.35 * dn, .10), (.45, -.55, .55)); return P
    write(R, "tide_q", [(0, ts), (0.09, stir(-1.2, .6))] + [(0.09 + .085 * (i + 1), stir(-1.2 + (i + 1) * 1.10, 1)) for i in range(6)] + [(0.95, ts)], {i: "lin" for i in range(2, 8)})
    # R: she gathers the water low, turns once, and throws the wave out of both arms (0.30)
    r0 = cp(ts); R.shift(r0, z=-0.17); R.turn(r0, "spine", x=24, z=30); R.turn(r0, "head", x=6, z=-20); R.arm_to(r0, "l", (.35, -.60, -.72), (-.45, -.70, -.40)); st(r0, (-.10, -.75, -.60), (.55, -.60, -.20), (.70, -.30, .62))
    def wave(k):
        P = cp(ts); R.shift(P, z=0.14 + .03 * k); R.turn(P, "spine", x=-16 - 2 * k, z=-6); R.turn(P, "head", x=-18, y=4 * k); R.arm_to(P, "l", (.86, -.10, .42 + .08 * k), (.70, -.10, .70)); st(P, (-.86, -.10, .42 + .08 * k), (-.62, -.05, .78), (-.55, .05, .83))
        for s_ in "lr": R.turn(P, "foot." + s_, x=32)
        return P
    write(R, "tide_r", [(0, ts), (0.17, r0), (0.32, wave(0)), (0.58, wave(1)), (0.84, wave(0)), (1.06, wave(1)), (1.40, ts)], {1: "out", 2: "snap"})
    v0 = wave(0); v1 = cp(v0); R.shift(v1, z=-0.16); v2 = cp(ts); R.arm_to(v2, "l", (.72, -.30, .35), (.25, -.30, .92)); R.turn(v2, "head", y=-10); v3 = cp(v2); R.arm_to(v3, "l", (.72, -.30, .35), (.75, -.20, .62)); R.turn(v3, "head", y=14); R.turn(v3, "hips", y=5)
    write(R, "tide_win", [(0, ts), (0.16, r0), (0.32, v0), (0.52, v1), (0.70, v0), (0.90, v1), (1.20, v2), (1.44, v3), (1.68, v2), (1.92, v3), (2.4, ts)], {1: "out", 2: "snap"})
    p1 = cp(ts); R.turn(p1, "head", y=-8, x=-3); R.turn(p1, "hips", y=3); p2 = cp(p1); R.shift(p2, z=0.012, x=-.012); R.turn(p2, "head", y=9); R.turn(p2, "spine", y=3); write(R, "tide_pose", [(0, p1), (1.4, p2), (2.8, p1)])

    # ================================================= shared by the next three
    def roll(P, axis, want):                                   # turns the weapon round its own length until `axis` (a direction in the rest pose) looks at `want`
        M = R.mats(P); q = M["handslot.r"].to_quaternion() @ arm.data.bones["handslot.r"].matrix_local.to_quaternion().inverted()
        t = (q @ Vector((0, -1, 0))).normalized(); x = q @ Vector(axis); w = Vector(want); w = (w - t * w.dot(t)).normalized(); x = (x - t * x.dot(t)).normalized()
        d = Quaternion(t, math.atan2(x.cross(w).dot(t), x.dot(w))); cur = M["wrist.r"].to_quaternion(); base = (M[R.par["wrist.r"]] @ R.rest["wrist.r"]).to_quaternion()
        P["wrist.r"] = (P["wrist.r"][0], base.inverted() @ d @ cur); return P
    def left_on(P, at, elbow=(.25, .05, -.12)):                # the left hand takes hold of the weapon, `at` in front of the right one
        M = R.mats(P); q = M["handslot.r"].to_quaternion() @ arm.data.bones["handslot.r"].matrix_local.to_quaternion().inverted(); t = (q @ Vector((0, -1, 0))).normalized()
        h = M["handslot.r"].to_translation() + t * at; s_ = M["upperarm.l"].to_translation(); d = h - s_; L_ = min(d.length, .50)
        e = s_ + d * .5 + Vector(elbow).normalized() * math.sqrt(max(0.004, .0676 - (L_ * .5) ** 2)); R.aim(P, "upperarm.l", e - s_)
        M = R.mats(P); w = M["lowerarm.l"].to_translation(); R.aim(P, "lowerarm.l", h - w); return P

    # ================================================= 重锚
    def an(P, up, fore, tip, want=(1, -.3, 0)): R.arm_to(P, "r", up, fore, tip); return roll(P, (1, 0, 0), want)
    ast = cp(idle[0]); an(ast, (-.78, -.18, -.60), (-.20, -.72, .66), (-.42, .62, .66), (1, .45, .2)); R.arm_to(ast, "l", (.72, .05, -.70), (.22, -.55, -.62))
    def ani(P, u):                                             # stands like a buoy: heavy, rocking a little, the anchor over his shoulder
        b = S(u * TAU); R.shift(P, z=-0.045 + 0.012 * b, x=0.018 * S(u * TAU)); R.turn(P, "spine", x=4 + 1.6 * b, y=2.5 * b, z=-7); R.turn(P, "head", x=-2 - 1.4 * b, y=-3 * b, z=8)
    def anb(u): return mix(cp(idle[int(round(u * 12)) % 13]), ast, 1.0, BA)
    layer(R, "anchor_idle", at(idle), anb, 24, ani, 2.5)
    def anr(P, u):                                             # stamps along, leaning into every step like someone who walks on the sea floor
        s_ = S(u * TAU); R.turn(P, "spine", x=14, y=8 * s_, z=5 * s_); R.turn(P, "head", x=-10, y=-6 * s_, z=-5 * s_); R.shift(P, z=-0.03 + 0.060 * abs(s_))
        an(P, (-.74, .02, -.66), (-.22, -.66, .70), (-.40, .72, .56 + .06 * s_), (1, .5, .2)); R.arm_to(P, "l", (.62, .45 * s_, -.70), (.25, -.55 + .3 * s_, -.40))
    layer(R, "anchor_run", at(run), at(run), 19, anr, 0.94)
    ns = cp(anb(0.0)); ani(ns, 0.0)
    # right click: swung round once and let go at 0.25; the view takes the anchor out of his hand while it flies. Then he hauls
    w0 = cp(ns); R.shift(w0, y=0.09, z=-0.10); R.turn(w0, "spine", x=-10, z=-46); R.turn(w0, "head", x=2, z=42); an(w0, (-.55, .80, .10), (-.35, .80, .45), (-.35, .75, .55)); R.arm_to(w0, "l", (.30, -.88, .05), (.02, -.98, .15))
    w1 = cp(ns); R.shift(w1, y=-0.14, z=-0.13); R.turn(w1, "hips", x=8); R.turn(w1, "spine", x=22, z=40); R.turn(w1, "head", x=-16, z=-38); an(w1, (-.12, -.98, .08), (.05, -.99, .06), (.0, -.98, .18)); R.arm_to(w1, "l", (.70, .62, -.20), (.60, .60, -.20))
    w2 = cp(w1); R.turn(w2, "spine", x=2, z=3); R.shift(w2, z=-.015)
    w3 = cp(ns); R.shift(w3, y=0.15, z=-0.16); R.turn(w3, "spine", x=-18, z=-20); R.turn(w3, "head", x=6, z=18); an(w3, (-.55, .45, -.66), (-.05, -.85, .25), (.05, -.96, .20)); R.arm_to(w3, "l", (.45, -.50, -.70), (-.55, -.78, .15))
    write(R, "anchor_w", [(0, ns), (0.14, w0), (0.25, w1), (0.46, w2), (0.60, w3), (0.76, w3), (1.05, ns)], {1: "out", 2: "in", 3: "lin", 4: "snap", 5: "lin"})
    # Q: lifted upright with both hands and driven into the ground, crown first (0.20)
    q0 = cp(ns); R.shift(q0, z=0.13); R.turn(q0, "spine", x=-12); R.turn(q0, "head", x=4); an(q0, (-.42, -.50, .76), (.22, -.30, .93), (.03, -.10, -1.0)); left_on(q0, .16, (.4, -.1, .1))
    for s_ in "lr": R.turn(q0, "foot." + s_, x=30)
    q1 = cp(ns); R.shift(q1, z=-0.20, y=0.02); R.turn(q1, "spine", x=20); R.turn(q1, "head", x=-14); an(q1, (-.45, -.78, -.10), (.48, -.80, -.05), (.0, -.05, -1.0)); left_on(q1, .10, (.5, -.1, -.1))
    q2 = cp(q1); R.shift(q2, z=0.015); R.turn(q2, "spine", x=-3)
    write(R, "anchor_q", [(0, ns), (0.12, q0), (0.20, q1), (0.46, q2), (0.86, ns)], {1: "out", 2: "in", 3: "lin"})
    # R: both arms go up, the sea answers; when the great anchor arrives he drags everything down with it (0.30 + 0.60)
    r0 = cp(ns); R.shift(r0, z=-0.13); R.turn(r0, "spine", x=22); R.turn(r0, "head", x=8); an(r0, (-.55, -.20, -.80), (-.30, -.70, -.20), (-.35, -.55, .40)); R.arm_to(r0, "l", (.45, -.40, -.80), (.10, -.80, -.30))
    def call(k):
        P = cp(ns); R.shift(P, z=0.07 + .02 * k); R.turn(P, "spine", x=-16 - 2 * k, z=5 * k); R.turn(P, "head", x=-20, z=-4 * k); an(P, (-.62, -.15, .76), (-.12, -.15, .98), (-.20 + .1 * k, -.05, 1.0)); R.arm_to(P, "l", (.70, -.15, .70), (.30, -.20 - .1 * k, .93)); return P
    r2 = cp(ns); R.shift(r2, z=-0.24, y=-0.06); R.turn(r2, "hips", x=10); R.turn(r2, "spine", x=32); R.turn(r2, "head", x=-24); an(r2, (-.50, -.68, -.52), (-.10, -.75, -.65), (-.10, -.90, -.42)); R.arm_to(r2, "l", (.50, -.68, -.52), (.10, -.75, -.65))
    r3 = cp(r2); R.shift(r3, z=0.03); R.turn(r3, "spine", x=-5)
    write(R, "anchor_r", [(0, ns), (0.14, r0), (0.30, call(0)), (0.52, call(1)), (0.74, call(-.6)), (0.88, r2), (1.20, r3), (1.60, ns)], {1: "out", 2: "snap", 5: "in", 6: "out"})
    # win: plants the anchor, leans on it, salutes
    v0 = call(0); v1 = cp(v0); R.shift(v1, z=-0.13); v2 = cp(ns); R.shift(v2, z=0.02, x=-0.03); R.turn(v2, "spine", x=-2, y=-4, z=4); R.turn(v2, "head", y=5, z=-2); an(v2, (-.74, -.30, .40), (-.18, -.45, .87), (-.03, -.02, -1.0)); R.arm_to(v2, "l", (.86, .30, -.42), (-.52, -.42, -.74))
    v3 = cp(v2); R.arm_to(v3, "l", (.80, -.45, .25), (-.45, -.40, .80)); R.turn(v3, "head", x=6)
    write(R, "anchor_win", [(0, ns), (0.16, r0), (0.34, v0), (0.56, v1), (0.78, v0), (1.15, v2), (1.42, v3), (1.95, v3), (2.4, v2)], {1: "out", 2: "snap", 6: "snap", 7: "lin"})
    p2 = cp(v2); R.shift(p2, z=0.012); R.turn(p2, "head", y=-7, x=-2); write(R, "anchor_pose", [(0, v2), (1.4, p2), (2.8, v2)])

    # ================================================= 鹰隼
    def gun(P, up, fore, tip, at_=.34, el=(.30, -.05, -.5)): R.arm_to(P, "r", up, fore, tip); roll(P, (0, 0, 1), (0, .15, 1)); return left_on(P, at_, el) if at_ else P
    fst = cp(idle[0]); gun(fst, (-.70, .28, -.66), (.42, -.88, -.02), (.62, -.70, .36), .30)
    def fai(P, u):                                             # stands easy, the rifle across the body; the head turns now and then like a bird's
        b = S(u * TAU); R.shift(P, z=-0.012 + 0.009 * b); R.turn(P, "spine", x=3 + 1.3 * b, z=-10); tw = 16 * max(0.0, min(1.0, 6 * (S(u * TAU + 1.0) - .55))); R.turn(P, "head", x=-2 - b, z=8 + tw, y=.35 * tw)
    def fab(u): return mix(cp(idle[int(round(u * 12)) % 13]), fst, 1.0, BA)
    layer(R, "falcon_idle", at(idle), fab, 24, fai, 2.4)
    def far(P, u):                                             # low and fast, the rifle held close
        s_ = S(u * TAU); R.turn(P, "spine", x=19, z=-6 + 5 * s_); R.turn(P, "head", x=-17, z=6 - 5 * s_); R.shift(P, z=-0.02 + 0.035 * abs(s_)); gun(P, (-.66, .40, -.64), (.40, -.90, .05), (.66, -.66, .30 + .06 * s_), .30)
    layer(R, "falcon_run", at(run), at(run), 19, far, 0.70)
    ks = cp(fab(0.0)); fai(ks, 0.0)
    def aimed(x=0, y=0, z=0, lean=0, kick=0.0, tw=-34):         # side on, the stock at the shoulder, the cheek at the scope
        P = cp(ks); R.shift(P, y=y, z=z); R.turn(P, "spine", x=6 + lean, z=10 + tw); R.turn(P, "head", x=4 - lean * .6, y=-9, z=-tw - 4)
        gun(P, (-.70, -.18 + .5 * kick, -.10 - .1 * kick), (.62, -.76, .16), (.02, -1.0, .02 + .34 * kick), .36, (.35, -.25, -.7)); return P
    write(R, "falcon_atk", [(0, ks), (0.13, aimed(z=-.02)), (0.22, aimed(z=-.02)), (0.27, aimed(y=.05, z=-.02, lean=-6, kick=.45)), (0.42, aimed(z=-.015, kick=.08)), (0.72, ks)], {1: "out", 2: "lin", 3: "snap", 4: "io"})
    def fch(u): j = .5 * S(u * TAU * 2); return aimed(y=.05, z=-.13 + .004 * j, lean=5 + .6 * j)
    write(R, "falcon_charge", [(i / 8 * .9, fch(i / 8)) for i in range(9)])
    write(R, "falcon_w", [(0, fch(0)), (0.05, aimed(y=.15, z=-.10, lean=-13, kick=1.0)), (0.20, aimed(y=.12, z=-.11, lean=-7, kick=.55)), (0.40, aimed(y=.05, z=-.08, lean=1, kick=.05)), (0.72, ks)], {1: "snap", 2: "out"})
    # Q: the grenade goes underarm, high (0.15)
    g0 = cp(ks); R.shift(g0, y=0.05, z=-0.08); R.turn(g0, "spine", x=8, z=34); R.turn(g0, "head", z=-30); gun(g0, (-.72, .10, -.68), (.10, -.95, -.20), (.10, -.85, -.52), 0); R.arm_to(g0, "l", (.42, .70, -.55), (.30, .80, -.40))
    g1 = cp(ks); R.shift(g1, y=-0.09, z=-0.03); R.turn(g1, "spine", x=2, z=-30); R.turn(g1, "head", x=-12, z=26); gun(g1, (-.70, .45, -.55), (-.10, -.60, -.75), (-.10, -.62, -.78), 0); R.arm_to(g1, "l", (.22, -.82, .52), (.08, -.60, .80))
    g2 = cp(g1); R.turn(g2, "upperarm.l", x=-8); write(R, "falcon_q", [(0, ks), (0.08, g0), (0.17, g1), (0.40, g2), (0.74, ks)], {1: "out", 2: "in", 3: "out"})
    # R: down on one knee, one breath, and the shot (0.35)
    def knee(lean=0, kick=0.0, y=0.0):
        P = aimed(y=.04 + y, z=-.30, lean=8 + lean, kick=kick); R.aim(P, "upperleg.r", (-.22, .30, -.93)); R.aim(P, "lowerleg.r", (-.05, .96, -.28)); R.aim(P, "upperleg.l", (.30, -.86, -.40)); R.aim(P, "lowerleg.l", (.05, .10, -.99)); R.aim(P, "foot.l", (.05, -.95, -.30), (0, -1, 0)); return P
    write(R, "falcon_r", [(0, ks), (0.15, knee(-4)), (0.35, knee()), (0.40, knee(-20, 1.2, .12)), (0.66, knee(-9, .6, .08)), (0.95, knee(-2, .1)), (1.35, ks)], {1: "out", 2: "lin", 3: "snap", 4: "out"})
    # win: the rifle on his shoulder, an arm for the bird to land on
    v0 = cp(ks); R.shift(v0, z=.06); R.turn(v0, "spine", x=-10, z=10); R.turn(v0, "head", x=-10); gun(v0, (-.55, -.20, .80), (-.12, -.15, .98), (-.15, -.10, .98), 0); R.arm_to(v0, "l", (.75, -.15, .60), (.35, -.20, .92)); v1 = cp(v0); R.shift(v1, z=-0.13)
    v2 = cp(idle[0]); R.shift(v2, x=.03); R.turn(v2, "hips", y=4); R.turn(v2, "spine", y=-6, z=8); R.turn(v2, "head", y=5, z=-10, x=-3); gun(v2, (-.70, -.15, -.70), (-.10, -.60, .78), (-.22, .55, .80), 0); R.arm_to(v2, "l", (.86, .25, -.44), (-.50, -.45, -.74))
    v3 = cp(v2); R.turn(v3, "head", z=24, y=-9); R.shift(v3, z=.01)
    write(R, "falcon_win", [(0, ks), (0.16, g0), (0.32, v0), (0.52, v1), (0.72, v0), (1.10, v2), (1.40, v3), (2.0, v3), (2.4, v2)], {1: "out", 2: "snap", 6: "snap", 7: "lin"})
    write(R, "falcon_pose", [(0, v2), (1.0, v3), (1.5, v3), (2.2, v2), (2.8, v2)], {1: "snap", 2: "lin", 3: "snap", 4: "lin"})

    # ================================================= 回响
    cst = cp(idle[0]); st(cst, (-.74, -.18, -.65), (-.36, -.84, .06), (-.10, -.12, .99)); R.arm_to(cst, "l", (.70, .02, -.71), (.10, -.70, .30))
    def eci(P, u):                                             # never quite still: two beats to a loop, the knee, the head, the hand
        b = abs(S(u * TAU)); s_ = S(u * TAU); R.shift(P, z=-0.030 + 0.034 * b, x=0.024 * s_); R.turn(P, "hips", y=5 * s_); R.turn(P, "spine", x=-1, y=-7 * s_, z=6); R.turn(P, "head", x=7 * (1 - b) - 3, y=6 * s_, z=-5); R.turn(P, "upperarm.l", y=-8 * b, x=-6 * b)
    def ecb(u): return mix(cp(idle[int(round(u * 12)) % 13]), cst, 1.0, BA)
    layer(R, "echo_idle", at(idle), ecb, 24, eci, 1.15)
    def ecr(P, u):                                             # skips on the beat
        s_ = S(u * TAU); R.turn(P, "spine", x=10, z=7 * s_, y=4 * s_); R.turn(P, "head", x=-9, y=-5 * s_, z=-7 * s_); R.shift(P, z=.01 + .055 * abs(s_)); st(P, (-.62, .20, -.72), (-.42, -.62, -.25 + .1 * s_), (-.34, -.34, .88)); R.arm_to(P, "l", (.72, .25 * s_, -.55), (.50, -.50, .30 + .3 * s_))
    layer(R, "echo_run", at(run), at(run), 19, ecr, 0.72)
    cs = cp(ecb(0.0)); eci(cs, 0.0)
    def mic(P): st(P, (-.36, -.62, -.70), (.22, -.62, -.62), (.30, -.10, .95)); return P                    # the microphone at her mouth
    a0 = cp(cs); R.shift(a0, y=.05, z=-.03); R.turn(a0, "spine", x=-6, z=-32); R.turn(a0, "head", z=30); st(a0, (-.78, .48, .05), (-.50, .15, .82), (-.45, .42, .78)); R.arm_to(a0, "l", (.45, -.75, -.30), (.10, -.80, .45))
    a1 = cp(cs); R.shift(a1, y=-.08, z=-.06); R.turn(a1, "spine", x=14, z=32); R.turn(a1, "head", x=-10, z=-30); st(a1, (-.22, -.95, -.02), (.12, -.99, .02), (.18, -.90, .38)); R.arm_to(a1, "l", (.78, .50, .10), (.62, .40, .60)); a2 = cp(a1); R.turn(a2, "spine", z=7)
    write(R, "echo_atk", [(0, cs), (0.16, a0), (0.26, a1), (0.40, a2), (0.74, cs)], {1: "out", 2: "in", 3: "out"})
    # right click: a line sung to a friend, the open hand gives it away (0.15)
    w0 = cp(cs); R.shift(w0, z=-.05); R.turn(w0, "spine", x=6, z=-12); R.turn(w0, "head", x=8, z=6); mic(w0); R.arm_to(w0, "l", (.40, -.45, -.80), (-.60, -.70, .40))
    w1 = cp(cs); R.shift(w1, z=.03, y=-.04); R.turn(w1, "spine", x=-5, z=14); R.turn(w1, "head", x=-7, y=8, z=-8); mic(w1); R.arm_to(w1, "l", (.42, -.88, .20), (.20, -.92, .34)); w2 = cp(w1); R.turn(w2, "spine", y=4, z=4); R.turn(w2, "upperarm.l", z=8)
    write(R, "echo_w", [(0, cs), (0.07, w0), (0.16, w1), (0.46, w2), (0.80, cs)], {1: "out", 2: "snap", 3: "lin"})
    # Q: she tips the stand and screams into it, the other arm flung back (0.20)
    q0 = cp(cs); R.shift(q0, y=.07, z=-.02); R.turn(q0, "spine", x=-18, z=8); R.turn(q0, "head", x=-14); mic(q0); R.arm_to(q0, "l", (.70, -.20, .60), (.10, -.40, .90))
    q1 = cp(cs); R.shift(q1, y=-.09, z=-.15); R.turn(q1, "hips", x=8); R.turn(q1, "spine", x=24, z=12); R.turn(q1, "head", x=-8, z=-10); st(q1, (-.25, -.88, -.40), (.32, -.90, -.10), (.36, -.55, .75)); R.arm_to(q1, "l", (.70, .70, .05), (.55, .75, .35))
    q2 = cp(q1); R.turn(q2, "head", x=5); R.turn(q2, "spine", x=3); write(R, "echo_q", [(0, cs), (0.12, q0), (0.20, q1), (0.28, q2), (0.36, q1), (0.44, q2), (0.58, q1), (0.90, cs)], {1: "out", 2: "in"})
    # R: the last song. Up goes the stand, down comes the beat, and she keeps time with her whole body (0.30)
    r0 = cp(cs); R.shift(r0, z=-.17); R.turn(r0, "spine", x=22, z=16); R.turn(r0, "head", x=12); st(r0, (-.40, -.45, -.80), (.10, -.70, -.40), (.20, -.45, .87)); R.arm_to(r0, "l", (.45, -.45, -.76), (-.35, -.75, -.20))
    def star_(k):
        P = cp(cs); R.shift(P, z=.12 - .07 * abs(k), x=.03 * k); R.turn(P, "hips", y=7 * k); R.turn(P, "spine", x=-12, y=-12 * k, z=-8); R.turn(P, "head", x=-12, y=10 * k); st(P, (-.62, -.15, .78), (-.18, -.12, .97), (-.22 - .10 * k, .02, .97)); R.arm_to(P, "l", (.80, -.15, .50 + .20 * k), (.50 - .4 * k, -.20, .85)); return P
    write(R, "echo_r", [(0, cs), (0.16, r0), (0.30, star_(0)), (0.50, star_(1)), (0.70, star_(-1)), (0.90, star_(1)), (1.10, star_(0)), (1.45, cs)], {1: "out", 2: "snap"})
    v2 = cp(cs); R.shift(v2, x=.03); R.turn(v2, "hips", y=5); R.turn(v2, "spine", y=-8, z=8); R.turn(v2, "head", y=9, x=-4); st(v2, (-.80, -.15, -.55), (-.44, -.74, .30), (-.24, -.05, .97)); R.arm_to(v2, "l", (.70, -.50, .05), (-.52, -.35, .80)); v3 = cp(v2); R.turn(v3, "head", y=-14); R.turn(v3, "hips", y=-8); R.arm_to(v3, "l", (.72, -.50, .10), (-.30, -.35, .90))
    write(R, "echo_win", [(0, cs), (0.16, r0), (0.32, star_(0)), (0.54, star_(1)), (0.76, star_(-1)), (0.98, star_(1)), (1.28, v2), (1.52, v3), (1.76, v2), (2.4, v2)], {1: "out", 2: "snap", 6: "snap"})
    p2 = cp(v2); R.shift(p2, z=.012); R.turn(p2, "head", y=-8, x=3); write(R, "echo_pose", [(0, v2), (0.7, p2), (1.4, v2)])

    # ================================================= 磁轨
    def fists(P, ru, rf, lu, lf): R.arm_to(P, "r", ru, rf); R.arm_to(P, "l", lu, lf); return P                  # both hands are magnets: they point along the forearm
    rst = fists(cp(idle[0]), (-.86, -.10, -.50), (.10, -.94, .20), (.86, -.10, -.50), (-.10, -.94, .20))
    def rai(P, u):                                             # stands like a machine that is switched on: small, even, a servo twitch of the head
        b = S(u * TAU); R.shift(P, z=-0.055 + 0.010 * b); R.turn(P, "spine", x=5 + b, z=-6 + 2 * S(u * TAU)); tw = 14 * max(0.0, min(1.0, 9 * (S(u * TAU + 2.0) - .6))); R.turn(P, "head", x=-4, z=6 - tw)
        R.turn(P, "upperarm.r", x=3 * b); R.turn(P, "upperarm.l", x=-3 * b)
    def rab(u): return mix(cp(idle[int(round(u * 12)) % 13]), rst, 1.0, BA)
    layer(R, "rail_idle", at(idle), rab, 24, rai, 2.0)
    def rar(P, u):                                             # stamps forward with both magnets before him
        s_ = S(u * TAU); R.turn(P, "spine", x=16, z=8 * s_, y=5 * s_); R.turn(P, "head", x=-13, z=-8 * s_); R.shift(P, z=-0.04 + 0.055 * abs(s_)); fists(P, (-.80, .10 - .3 * s_, -.55), (.12, -.92, .10 + .2 * s_), (.80, .10 + .3 * s_, -.55), (-.12, -.92, .10 - .2 * s_))
    layer(R, "rail_run", at(run), at(run), 19, rar, 0.88)
    rs_ = cp(rab(0.0)); rai(rs_, 0.0)
    def punch(s, reach):                                       # s = +1 left, -1 right; the whole barrel turns behind the fist
        P = cp(rs_); q = s * 38 * reach; R.shift(P, y=-0.12 * max(0, reach), z=-0.05); R.turn(P, "spine", x=10 * reach + 4, z=-q); R.turn(P, "head", x=-8 * reach, z=q * .85)
        me, ot = ("l", "r") if s > 0 else ("r", "l")
        if reach > 0: R.arm_to(P, me, (s * .10, -.98, .10), (-s * .12, -.99, .02)); R.arm_to(P, ot, (-s * .80, .52, -.30), (-s * .10, -.70, .55))
        else: R.arm_to(P, me, (s * .70, .68, -.15), (s * .10, -.60, .62)); R.arm_to(P, ot, (-s * .62, -.62, -.40), (s * .30, -.90, .20))
        return P
    for nm, s in (("rail_atk", -1), ("rail_atk2", 1)): write(R, nm, [(0, rs_), (0.20, punch(s, -.8)), (0.32, punch(s, 1.0)), (0.46, punch(s, .92)), (0.86, rs_)], {1: "out", 2: "in", 3: "out"})
    def rch(u):                                                # the charge builds up: he leans in, the magnets spread and tremble
        j = S(u * TAU * 4); P = cp(rs_); R.shift(P, y=0.10, z=-0.15 + .004 * j); R.turn(P, "spine", x=22 + .8 * j); R.turn(P, "head", x=-20); fists(P, (-.90, .36, -.10), (-.42, -.80, .38 + .03 * j), (.90, .36, -.10), (.42, -.80, .38 - .03 * j)); return P
    write(R, "rail_charge", [(i / 8 * .5, rch(i / 8)) for i in range(9)])
    def ram(leg, d=0):
        P = cp(run[leg]); R.shift(P, z=-0.13, y=-0.10); R.turn(P, "hips", x=12); R.turn(P, "spine", x=26 + d); R.turn(P, "head", x=-30); fists(P, (-.42, -.88, .05), (.30, -.95, .05), (.42, -.88, .05), (-.30, -.95, .05)); return P
    crash = ram(5, -22); R.shift(crash, y=.10, z=.05); fists(crash, (-.70, -.60, .35), (-.10, -.75, .62), (.70, -.60, .35), (.10, -.75, .62))
    write(R, "rail_w", [(0, rch(0)), (0.05, ram(4)), (0.15, ram(13)), (0.25, ram(4)), (0.32, crash), (0.50, crash), (0.80, rs_)], {1: "snap", 4: "snap", 5: "lin"})
    q0 = cp(rs_); R.shift(q0, z=0.05); R.turn(q0, "spine", x=-10); R.turn(q0, "head", x=-4); fists(q0, (-.96, .05, .28), (-.80, -.35, .48), (.96, .05, .28), (.80, -.35, .48))
    q1 = cp(rs_); R.shift(q1, z=-0.14, y=0.05); R.turn(q1, "spine", x=16); R.turn(q1, "head", x=-14); fists(q1, (-.66, -.62, -.42), (.55, -.80, .22), (.66, -.62, -.42), (-.55, -.80, .22)); q2 = cp(q1); R.turn(q2, "spine", x=3); R.shift(q2, z=-.012)
    write(R, "rail_q", [(0, rs_), (0.11, q0), (0.20, q0), (0.30, q1), (0.52, q2), (0.86, rs_)], {1: "out", 2: "lin", 3: "in", 4: "out"})
    r0 = cp(rs_); R.shift(r0, z=-0.17); R.turn(r0, "spine", x=26); R.turn(r0, "head", x=12); fists(r0, (-.55, -.40, -.74), (.62, -.70, -.10), (.55, -.40, -.74), (-.62, -.70, -.10))
    def field(k): P = cp(rs_); R.shift(P, z=0.08 + .015 * k); R.turn(P, "spine", x=-14 - k); R.turn(P, "head", x=-12, z=3 * k); fists(P, (-.84, -.05, .54), (-.30, -.10, .95), (.84, -.05, .54), (.30, -.10, .95)); return P
    write(R, "rail_r", [(0, rs_), (0.13, r0), (0.26, field(0)), (0.44, field(1)), (0.62, field(-1)), (0.80, field(1)), (1.02, field(0)), (1.38, rs_)], {1: "out", 2: "snap"})
    v0 = field(0); v1 = cp(v0); R.shift(v1, z=-0.14); clap = cp(rs_); R.turn(clap, "spine", x=-4); fists(clap, (-.62, -.70, -.20), (.86, -.42, .28), (.62, -.70, -.20), (-.86, -.42, .28)); v2 = cp(rs_); fists(v2, (-.86, .20, -.46), (.58, -.42, -.70), (.86, .20, -.46), (-.58, -.42, -.70)); R.turn(v2, "spine", x=-7); R.turn(v2, "head", x=-2, z=-12)
    write(R, "rail_win", [(0, rs_), (0.16, r0), (0.32, v0), (0.54, v1), (0.76, v0), (1.02, clap), (1.14, clap), (1.45, v2), (1.80, v2), (2.4, v2)], {1: "out", 2: "snap", 5: "in", 7: "snap"})
    p2 = cp(v2); R.shift(p2, z=.010); R.turn(p2, "head", z=22); write(R, "rail_pose", [(0, v2), (1.1, v2), (1.25, p2), (2.3, p2), (2.45, v2)], {2: "snap", 4: "snap"})

    # ================================================= 漂移者
    dst = cp(idle[0]); gun(dst, (-.72, .10, -.68), (.10, -.96, .02), (.18, -.88, -.44), 0); R.arm_to(dst, "l", (.74, .16, -.66), (.08, -.78, -.40))
    def dri(P, u):                                             # loose knees, one shoulder forward, the head nods to a beat only he hears
        b = abs(S(u * TAU)); s_ = S(u * TAU); R.shift(P, z=-0.045 + 0.020 * b, x=.014 * s_); R.turn(P, "spine", x=7 + 2 * b, z=-18, y=3 * s_); R.turn(P, "head", x=-7 + 5 * (1 - b), z=16, y=-3 * s_); R.turn(P, "upperarm.l", x=-6 * b)
    def drb(u): return mix(cp(idle[int(round(u * 12)) % 13]), dst, 1.0, BA)
    layer(R, "drift_idle", at(idle), drb, 24, dri, 1.3)
    def drr(P, u):                                             # skates more than he runs: long strides, thrown from side to side
        s_ = S(u * TAU); R.turn(P, "hips", y=7 * s_); R.turn(P, "spine", x=22, y=-9 * s_, z=-6 + 6 * s_); R.turn(P, "head", x=-20, y=4 * s_, z=6 - 6 * s_); R.shift(P, x=.030 * s_, z=-0.05 + 0.030 * abs(s_)); gun(P, (-.66, .50, -.55), (-.14, -.90, .10), (-.02, -.90, .30 + .1 * s_), 0); R.arm_to(P, "l", (.66, .55, -.45 - .2 * s_), (.40, .45, -.60))
    layer(R, "drift_run", at(run), at(run), 19, drr, 0.68)
    ds = cp(drb(0.0)); dri(ds, 0.0)
    def shot(k=0.0, z=0.0, y=0.0, lean=0, two_=False):         # side on, one arm straight; k = how far the gun is thrown up
        P = cp(ds); R.shift(P, z=z, y=y); R.turn(P, "spine", x=4 + lean, z=32 if not two_ else 12); R.turn(P, "head", x=-2 - lean * .6, z=-30 if not two_ else -10); gun(P, (-.12, -.97, .02 + .4 * k), (.05, -.98, .10 + .5 * k), (.0, -1.0, .02 + .9 * k), 0)
        if two_: left_on(P, .20, (.4, -.1, -.3))
        else: R.arm_to(P, "l", (.70, .60, -.20), (.45, .60, .30))
        return P
    write(R, "drift_atk", [(0, ds), (0.12, shot()), (0.22, shot()), (0.27, shot(.35, y=.04, lean=-4)), (0.40, shot(.06)), (0.70, ds)], {1: "out", 2: "lin", 3: "snap", 4: "out"})
    def dch(u): j = S(u * TAU * 4); return shot(0.0, z=-.11 + .003 * j, y=.06, lean=6 + .6 * j, two_=True)
    write(R, "drift_charge", [(i / 8 * .5, dch(i / 8)) for i in range(9)])
    write(R, "drift_w", [(0, dch(0)), (0.05, shot(.75, z=-.06, y=.17, lean=-14, two_=True)), (0.20, shot(.45, z=-.08, y=.13, lean=-7, two_=True)), (0.40, shot(.05, z=-.05, y=.03, two_=False)), (0.70, ds)], {1: "snap", 2: "out"})
    g0 = cp(ds); R.shift(g0, z=-.18); R.turn(g0, "hips", x=8); R.turn(g0, "spine", x=30, z=-26); R.turn(g0, "head", x=-20, z=22); gun(g0, (-.60, .70, -.38), (-.30, .70, -.30), (-.3, .8, -.3), 0); R.arm_to(g0, "l", (.50, .70, -.50), (.20, .85, .10))
    g1 = cp(run[5]); R.shift(g1, z=.06, y=-.05); R.turn(g1, "spine", x=-8, z=30); R.turn(g1, "head", x=-2, z=-24); gun(g1, (-.80, -.30, .45), (-.40, -.55, .72), (-.35, -.60, .70), 0); R.arm_to(g1, "l", (.88, -.20, .35), (.60, -.60, .50))
    g2 = cp(ds); R.shift(g2, z=-.20); R.turn(g2, "spine", x=24, z=10); R.turn(g2, "head", x=-18, z=-8); gun(g2, (-.80, .45, -.05), (-.55, .25, .60), (-.5, .2, .8), 0); R.arm_to(g2, "l", (.42, -.62, -.66), (.05, -.45, -.88))
    write(R, "drift_q", [(0, ds), (0.05, g0), (0.12, g1), (0.20, g2), (0.42, g2), (0.72, ds)], {1: "snap", 2: "snap", 3: "in", 4: "lin"})
    r0 = cp(ds); R.shift(r0, z=-.08); R.turn(r0, "spine", x=6, z=-30); R.turn(r0, "head", z=26); gun(r0, (-.74, .50, -.44), (-.20, -.80, -.30), (-.1, -.7, -.6), 0); R.arm_to(r0, "l", (.40, -.70, -.58), (-.45, -.60, .55))
    def hole(k): P = cp(ds); R.shift(P, z=.05 + .012 * k, y=-.05); R.turn(P, "spine", x=-6, z=18); R.turn(P, "head", x=-6, z=-16, y=4 * k); gun(P, (-.80, .52, -.30), (-.35, -.60, .50), (-.3, -.6, .7), 0); R.arm_to(P, "l", (.30, -.92, .22), (.05, -.92, .38 + .04 * k)); return P
    r2 = hole(0); R.shift(r2, z=-.12); R.turn(r2, "spine", x=12); R.arm_to(r2, "l", (.35, -.85, -.35), (-.10, -.78, -.60))
    write(R, "drift_r", [(0, ds), (0.12, r0), (0.25, hole(0)), (0.45, hole(1)), (0.65, hole(-1)), (0.76, r2), (0.95, r2), (1.28, ds)], {1: "out", 2: "snap", 5: "snap", 6: "lin"})
    s1 = shot(.9, z=.04); s2 = cp(s1); R.aim(s2, "wrist.r", (-.2, .6, .8), (0, -1, 0)); s3 = cp(s1); R.aim(s3, "wrist.r", (0, .3, -.95), (0, -1, 0))
    v2 = cp(ds); R.shift(v2, x=-.03); R.turn(v2, "hips", y=-4); R.turn(v2, "spine", x=-9, y=6, z=18); R.turn(v2, "head", y=-6, z=-12, x=3); gun(v2, (-.70, -.30, -.60), (-.12, -.60, .80), (-.24, .42, .88), 0); R.arm_to(v2, "l", (.62, -.50, .20), (-.38, -.35, .85)); v3 = cp(v2); R.turn(v3, "head", x=-7, y=8); R.shift(v3, z=.012)
    write(R, "drift_win", [(0, ds), (0.16, s1), (0.28, s2), (0.40, s3), (0.52, s1), (0.64, s2), (0.76, s3), (1.02, v2), (1.40, v3), (1.8, v2), (2.4, v2)], {1: "snap", 2: "lin", 3: "lin", 4: "lin", 5: "lin", 6: "lin", 7: "snap"})
    write(R, "drift_pose", [(0, v2), (0.65, v3), (1.3, v2)])

    # ================================================= 星语
    sst = cp(idle[0]); R.arm_to(sst, "r", (-.84, -.22, -.50), (-.52, -.78, .36), (-.52, -.34, .78)); R.arm_to(sst, "l", (.56, -.30, -.77), (-.30, -.80, .52))
    def sei(P, u):                                             # hardly touches the ground; both hands guide the sphere
        b = S(u * TAU); c_ = math.cos(u * TAU); R.shift(P, z=0.022 + 0.022 * b); R.turn(P, "spine", x=-2 + b, y=2 * c_, z=5); R.turn(P, "head", x=5 - 2 * b, y=-4 * c_, z=-3); R.turn(P, "upperarm.r", x=-4 * b); R.turn(P, "upperarm.l", x=-4 * c_, y=-4 * b)
    def seb(u): return mix(cp(idle[int(round(u * 12)) % 13]), sst, 1.0, BA)
    layer(R, "seer_idle", at(idle), seb, 24, sei, 3.0)
    def ser(P, u):                                             # a hurried glide, the sphere held up and away, a hand on the hat
        s_ = S(u * TAU); R.turn(P, "spine", x=10, z=4 * s_); R.turn(P, "head", x=-8, z=-4 * s_); R.shift(P, z=.02 + .030 * abs(s_)); R.arm_to(P, "r", (-.74, -.30, -.58), (-.30, -.76, .52 + .06 * s_), (-.24, -.40, .88)); R.arm_to(P, "l", (.72, .30 + .1 * s_, -.62), (.40, -.10, -.80))
    layer(R, "seer_run", at(run), at(run), 19, ser, 0.80)
    ss_ = cp(seb(0.0)); sei(ss_, 0.0)
    a0 = cp(ss_); R.shift(a0, y=.04); R.turn(a0, "spine", x=-6, z=-26); R.turn(a0, "head", z=24); R.arm_to(a0, "r", (-.76, .38, .30), (-.40, .05, .91), (-.3, .3, .9)); R.arm_to(a0, "l", (.40, -.80, -.35), (.05, -.90, .30))
    a1 = cp(ss_); R.shift(a1, y=-.07, z=-.04); R.turn(a1, "spine", x=12, z=26); R.turn(a1, "head", x=-8, z=-24); R.arm_to(a1, "r", (-.16, -.96, .05), (.10, -.98, .05), (.05, -.90, .42)); R.arm_to(a1, "l", (.76, .42, -.20), (.60, .30, .40)); a2 = cp(a1); R.turn(a2, "wrist.r", x=12)
    write(R, "seer_atk", [(0, ss_), (0.15, a0), (0.25, a1), (0.40, a2), (0.74, ss_)], {1: "out", 2: "in", 3: "out"})
    # right click: she draws a star from the sphere and throws it like a thread
    w0 = cp(ss_); R.shift(w0, z=-.05, y=.05); R.turn(w0, "spine", x=2, z=32); R.turn(w0, "head", x=4, z=-28); R.arm_to(w0, "r", (-.40, -.78, -.40), (.20, -.90, .30), (.15, -.45, .88)); R.arm_to(w0, "l", (.72, .55, -.20), (-.10, -.60, .72))
    w1 = cp(ss_); R.shift(w1, z=-.05, y=-.07); R.turn(w1, "spine", x=10, z=-30); R.turn(w1, "head", x=-8, z=28); R.arm_to(w1, "l", (.14, -.98, .05), (-.05, -.99, .06)); R.arm_to(w1, "r", (-.72, .40, -.36), (-.35, -.40, .80), (-.3, -.1, .95)); w2 = cp(w1); R.turn(w2, "lowerarm.l", z=8)
    write(R, "seer_w", [(0, ss_), (0.12, w0), (0.20, w1), (0.42, w2), (0.76, ss_)], {1: "out", 2: "in", 3: "lin"})
    q0 = cp(ss_); R.shift(q0, z=-.06); R.turn(q0, "spine", x=10); R.turn(q0, "head", x=12); R.arm_to(q0, "r", (-.40, -.62, -.66), (.30, -.85, .20), (.25, -.55, .78)); R.arm_to(q0, "l", (.40, -.62, -.66), (-.30, -.85, .20))
    q1 = cp(ss_); R.shift(q1, z=.07); R.turn(q1, "spine", x=-8); R.turn(q1, "head", x=-8); R.arm_to(q1, "r", (-.78, -.52, .20), (-.45, -.70, .55), (-.35, -.35, .87)); R.arm_to(q1, "l", (.78, -.52, .20), (.45, -.70, .55)); q2 = cp(q1); R.shift(q2, z=.012); R.turn(q2, "head", x=-3)
    write(R, "seer_q", [(0, ss_), (0.08, q0), (0.17, q1), (0.46, q2), (0.80, ss_)], {1: "out", 2: "snap", 3: "lin"})
    # R: the sphere goes up to the stars, she hangs in the air under it
    def sky(k):
        P = cp(ss_); R.shift(P, z=.20 + .03 * k); R.turn(P, "spine", x=-14 - 2 * k, y=3 * k); R.turn(P, "head", x=-18); R.arm_to(P, "r", (-.72, -.18, .67), (-.42, -.16, .89), (-.34, -.08, .94)); R.arm_to(P, "l", (.84, -.10, .42 + .08 * k), (.55, -.25, .78))
        for s_ in "lr": R.turn(P, "foot." + s_, x=40)
        return P
    write(R, "seer_r", [(0, ss_), (0.07, q0), (0.16, sky(0)), (0.44, sky(1)), (0.72, sky(-1)), (0.98, sky(1)), (1.40, ss_)], {1: "out", 2: "snap"})
    v0 = sky(0); v1 = cp(v0); R.shift(v1, z=-.17); v2 = cp(ss_); R.turn(v2, "head", y=9, x=-2); R.turn(v2, "hips", y=3); R.arm_to(v2, "l", (.72, -.35, .45), (-.52, -.05, .85)); v3 = cp(v2); R.turn(v3, "head", y=-16, x=6); R.turn(v3, "spine", y=3)
    write(R, "seer_win", [(0, ss_), (0.14, q0), (0.30, v0), (0.52, v1), (0.72, v0), (0.94, v1), (1.24, v2), (1.60, v3), (2.0, v2), (2.5, v2)], {1: "out", 2: "snap", 6: "snap"})
    p2 = cp(v2); R.shift(p2, z=.022); R.turn(p2, "head", y=-7); write(R, "seer_pose", [(0, v2), (1.5, p2), (3.0, v2)])

    # ================================================= 岸垒
    def gate(P, s, up, fore, face):                            # a floodgate on the forearm: the arm says where, `face` which way its front looks
        R.arm_to(P, s, up, fore); b = "lowerarm." + s; M = R.mats(P); q = M[b].to_quaternion() @ arm.data.bones[b].matrix_local.to_quaternion().inverted()
        t = (q @ Vector((1 if s == "l" else -1, 0, 0))).normalized(); x = q @ Vector((0, 1, 0)); w = Vector(face); w = (w - t * w.dot(t)).normalized(); x = (x - t * x.dot(t)).normalized()
        d = Quaternion(t, math.atan2(x.cross(w).dot(t), x.dot(w))); base = (M[R.par[b]] @ R.rest[b]).to_quaternion(); P[b] = (P[b][0], base.inverted() @ d @ M[b].to_quaternion()); return P
    def gates(P, up, fore, face):                              # both the same way, written for his left one
        gate(P, "l", up, fore, face); m = lambda v: (-v[0], v[1], v[2]); return gate(P, "r", m(up), m(fore), m(face))
    bst = gates(cp(idle[0]), (.93, -.02, -.36), (-.46, -.88, -.06), (.88, -.46, .05))
    def bwi(P, u):                                             # an old foreman: planted, breathing through the beard, now and then a look to the side
        b = S(u * TAU); R.shift(P, z=-0.050 + 0.012 * b, x=.010 * S(u * TAU + 1)); R.turn(P, "spine", x=2 + 1.6 * b); tw = 14 * max(0.0, min(1.0, 7 * (S(u * TAU + 2.4) - .55))); R.turn(P, "head", x=-2 - b, z=-5 + tw)
        R.turn(P, "upperarm.r", y=-2.5 * b); R.turn(P, "upperarm.l", y=2.5 * b)
    def bwb(u): return mix(cp(idle[int(round(u * 12)) % 13]), bst, 1.0, BA)
    layer(R, "breakwater_idle", at(idle), bwb, 24, bwi, 2.6)
    def bwr(P, u):                                             # wades: the gates half closed before him, the body rolls from boot to boot
        s_ = S(u * TAU); R.turn(P, "hips", y=5 * s_); R.turn(P, "spine", x=14, y=-7 * s_, z=5 * s_); R.turn(P, "head", x=-12, z=-5 * s_); R.shift(P, z=-0.03 + 0.050 * abs(s_))
        gates(P, (.78, -.35, -.52), (-.42, -.90, .05), (.42, -.90, .05)); R.turn(P, "upperarm.l", x=9 * s_); R.turn(P, "upperarm.r", x=-9 * s_)
    layer(R, "breakwater_run", at(run), at(run), 19, bwr, 0.92)
    bs = cp(bwb(0.0)); bwi(bs, 0.0)
    def bash(s, k):                                            # one gate comes round like a door that is thrown shut
        P = cp(bs); g = 1 if s == "l" else -1; o = "r" if s == "l" else "l"
        if k < 0: R.shift(P, y=.08, z=-.06); R.turn(P, "spine", x=-2, z=36 * g); R.turn(P, "head", z=-30 * g); gate(P, s, (g * .82, .55, -.10), (g * .50, -.60, .30), (g * .9, -.3, 0)); gate(P, o, (-g * .55, -.75, -.30), (g * .70, -.70, 0), (0, -1, 0))
        else: R.shift(P, y=-.13 * k, z=-.08); R.turn(P, "hips", x=6); R.turn(P, "spine", x=12, z=-38 * g * k); R.turn(P, "head", x=-10, z=32 * g * k); gate(P, s, (g * .20, -.97, .05), (-g * .55, -.83, .0), (g * .25, -.97, 0)); gate(P, o, (-g * .86, .45, -.20), (-g * .10, -.90, .20), (-g * .9, -.3, 0))
        return P
    for nm, s in (("breakwater_atk", "r"), ("breakwater_atk2", "l")): write(R, nm, [(0, bs), (0.21, bash(s, -1)), (0.33, bash(s, 1.0)), (0.48, bash(s, .9)), (0.90, bs)], {1: "out", 2: "in", 3: "out"})
    # right click: the gates are thrown shut in front of him, once, with a bang (0.15)
    w0 = cp(bs); R.shift(w0, y=.05, z=.03); R.turn(w0, "spine", x=-12); R.turn(w0, "head", x=-6); gates(w0, (.92, .35, .10), (.50, -.70, .35), (.8, .5, 0))
    w1 = cp(bs); R.shift(w1, y=-.09, z=-.16); R.turn(w1, "spine", x=5); R.turn(w1, "head", x=3); gates(w1, (.40, -.90, -.18), (-.66, -.75, .0), (.60, -.80, .06)); w2 = cp(w1); R.shift(w2, y=.05, z=.015); R.turn(w2, "spine", x=-5)
    write(R, "breakwater_w", [(0, bs), (0.07, w0), (0.15, w1), (0.22, w2), (0.30, w1), (0.55, w1), (0.92, bs)], {1: "out", 2: "in", 3: "snap", 5: "lin"})
    # Q: both gates up over the hat and down on the ground, edge first (cast 0.20, the wave 0.25 later)
    q0 = cp(bs); R.shift(q0, z=.10, y=.05); R.turn(q0, "spine", x=-20); R.turn(q0, "head", x=-4); gates(q0, (.62, -.10, .78), (.10, -.45, .90), (.75, -.5, .3))
    q1 = cp(bs); R.shift(q1, z=-.24, y=-.08); R.turn(q1, "hips", x=8); R.turn(q1, "spine", x=30); R.turn(q1, "head", x=-30); gates(q1, (.52, -.72, -.46), (.12, -.92, -.34), (.98, -.10, 0)); q2 = cp(q1); R.turn(q2, "spine", x=4); R.shift(q2, z=-.012)
    write(R, "breakwater_q", [(0, bs), (0.18, q0), (0.27, q1), (0.40, q2), (0.60, q1), (0.98, bs)], {1: "out", 2: "in", 3: "snap", 4: "lin"})
    # R: he opens the sea and shuts it again: arms flung back, a long push forward, held (0.30)
    r0 = cp(bs); R.shift(r0, z=-.15, y=.10); R.turn(r0, "spine", x=-14); R.turn(r0, "head", x=10); gates(r0, (.80, .58, -.12), (.62, -.05, -.60), (.9, .3, 0))
    def tideup(k): P = cp(bs); R.shift(P, z=.02 + .015 * k, y=-.14); R.turn(P, "hips", x=6); R.turn(P, "spine", x=2 + 1.5 * k); R.turn(P, "head", x=-14); gates(P, (.66, -.62, .42 + .02 * k), (-.18, -.62, .76), (.42, -.86, .28)); return P
    write(R, "breakwater_r", [(0, bs), (0.18, r0), (0.31, tideup(0)), (0.46, tideup(1)), (0.62, tideup(-1)), (0.78, tideup(1)), (1.02, tideup(0)), (1.42, bs)], {1: "out", 2: "snap"})
    v0 = q0; v1 = cp(q0); R.shift(v1, z=-.17); v2 = cp(bs); R.turn(v2, "spine", x=-8, z=-8); R.turn(v2, "head", x=-3, z=6); gates(v2, (.80, .20, -.56), (.05, -.86, -.50), (.86, -.50, .1)); v3 = cp(v2); R.turn(v3, "head", x=-7, y=6); R.shift(v3, z=.016)
    write(R, "breakwater_win", [(0, bs), (0.16, q1), (0.32, v0), (0.52, v1), (0.72, v0), (0.92, w1), (1.10, w1), (1.45, v2), (1.90, v3), (2.4, v2)], {1: "out", 2: "snap", 5: "in", 7: "snap"})
    write(R, "breakwater_pose", [(0, v2), (1.2, v3), (2.4, v2)])

    # ================================================= 焰缆
    fst_ = cp(idle[0]); gun(fst_, (-.74, .32, -.59), (.22, -.96, -.10), (.34, -.92, -.10), .34, (.35, .05, -.5))
    def cii(P, u):                                             # weight forward, the lance at the hip: the thing pulls and he holds it back
        b = S(u * TAU); R.shift(P, z=-0.040 + 0.012 * b); R.turn(P, "spine", x=7 + 1.5 * b, z=-16); R.turn(P, "head", x=-6 - b, z=14 + 2 * S(u * TAU + 1)); R.turn(P, "chest", y=1.5 * S(u * TAU * 2))
    def cib(u): return mix(cp(idle[int(round(u * 12)) % 13]), fst_, 1.0, BA)
    layer(R, "cinderline_idle", at(idle), cib, 24, cii, 1.8)
    def cir(P, u):                                             # runs like someone late to a fire, the lance carried across
        s_ = S(u * TAU); R.turn(P, "spine", x=17, z=-10 + 7 * s_, y=3 * s_); R.turn(P, "head", x=-15, z=9 - 6 * s_); R.shift(P, z=-0.02 + 0.045 * abs(s_)); gun(P, (-.66, .46, -.58), (.36, -.92, .08), (.62, -.76, .16 + .06 * s_), .34, (.4, .1, -.4))
    layer(R, "cinderline_run", at(run), at(run), 19, cir, 0.70)
    cs_ = cp(cib(0.0)); cii(cs_, 0.0)
    def spray(y=0, z=0, lean=0, kick=0.0, up=0.0, tw=-20):     # wide stance, the lance straight ahead at the ribs
        P = cp(cs_); R.shift(P, y=y, z=-.05 + z); R.turn(P, "spine", x=3 + lean, z=-6 + tw * .5); R.turn(P, "head", x=-3 - lean * .7, z=4 - tw * .5)
        gun(P, (-.66, .30 + .5 * kick, -.60), (.40, -.90, .06 + up * .4), (.03, -1.0, .04 + up + .35 * kick), .36, (.45, .0, -.5)); return P
    write(R, "cinderline_atk", [(0, cs_), (0.14, spray(z=-.02)), (0.22, spray(z=-.02)), (0.27, spray(y=.06, z=-.03, lean=-8, kick=.40)), (0.42, spray(z=-.02, kick=.05)), (0.74, cs_)], {1: "out", 2: "lin", 3: "snap"})
    def cch(u): j = S(u * TAU * 5); return spray(y=.10 + .004 * j, z=-.10, lean=12 + .8 * j, kick=.10 + .02 * j, tw=-34)
    write(R, "cinderline_charge", [(i / 10 * .5, cch(i / 10)) for i in range(11)])
    lash = spray(y=-.14, z=-.12, lean=20, tw=10); back = spray(y=.12, z=-.08, lean=-14, kick=.75, up=.10)
    write(R, "cinderline_w", [(0, cch(0)), (0.05, lash), (0.12, back), (0.26, spray(y=.09, z=-.09, lean=-8, kick=.42)), (0.44, spray(z=-.04, kick=.05)), (0.76, cs_)], {1: "snap", 2: "out", 3: "out"})
    # Q: one shell of fire, high over the wall (0.20)
    q0 = spray(y=.06, z=-.14, lean=2, up=.25); q1 = spray(y=.02, z=-.03, lean=-16, up=.95); q2 = spray(y=.12, z=-.10, lean=-24, up=1.15, kick=.4)
    write(R, "cinderline_q", [(0, cs_), (0.09, q0), (0.18, q1), (0.24, q2), (0.44, spray(y=.05, z=-.06, lean=-10, up=.7)), (0.80, cs_)], {1: "out", 2: "out", 3: "snap", 4: "out"})
    # R: kneels into it, everything the bottle has in one star (0.32)
    def brace(lean=0, kick=0.0, y=0.0, j=0.0):
        P = spray(y=.04 + y, z=-.24, lean=10 + lean + j, kick=kick, up=.06, tw=-30); R.aim(P, "upperleg.r", (-.24, .34, -.91)); R.aim(P, "lowerleg.r", (-.05, .95, -.30)); R.aim(P, "upperleg.l", (.32, -.84, -.42)); R.aim(P, "lowerleg.l", (.05, .10, -.99)); R.aim(P, "foot.l", (.05, -.95, -.30), (0, -1, 0)); return P
    write(R, "cinderline_r", [(0, cs_), (0.13, brace(-6)), (0.20, brace(2, j=1.5)), (0.26, brace(3, j=-1.5)), (0.33, brace(4)), (0.38, brace(-28, 1.1, .16)), (0.66, brace(-16, .6, .11)), (0.96, brace(-3, .1)), (1.36, cs_)], {1: "out", 5: "snap", 6: "out"})
    v0 = spray(z=.10, lean=-16, up=1.6); v1 = cp(v0); R.shift(v1, z=-.15)
    v2 = cp(cs_); R.shift(v2, x=.03); R.turn(v2, "hips", y=5); R.turn(v2, "spine", x=-9, y=-7, z=18); R.turn(v2, "head", y=6, z=-12, x=2); gun(v2, (-.72, -.28, -.62), (-.10, -.55, .82), (-.26, .60, .74), 0); R.arm_to(v2, "l", (.86, .20, -.46), (-.55, -.42, -.70))
    v3 = cp(v2); R.turn(v3, "head", x=-6, y=-9); R.shift(v3, z=.014); R.arm_to(v3, "l", (.62, -.45, .20), (-.40, -.30, .86))                # tips the helmet
    write(R, "cinderline_win", [(0, cs_), (0.14, q0), (0.30, v0), (0.50, v1), (0.70, v0), (1.02, v2), (1.36, v3), (1.70, v3), (2.4, v2)], {1: "out", 2: "snap", 5: "snap", 6: "snap"})
    write(R, "cinderline_pose", [(0, v2), (0.9, v2), (1.15, v3), (1.8, v3), (2.1, v2)], {2: "snap", 4: "snap"})

    # ================================================= 归灯
    def cr(P, up, fore, tip, want=(-.35, -.94, 0)): R.arm_to(P, "r", up, fore, tip); return roll(P, (1, 0, 0), want)      # the crook and its lantern look where he goes
    hst = cp(idle[0]); cr(hst, (-.78, -.14, -.60), (-.34, -.84, .20), (-.14, -.10, .98)); R.arm_to(hst, "l", (.66, .02, -.75), (-.05, -.86, .10))
    def hli(P, u):                                             # upright on both feet like a watchman; the lantern swings by itself
        b = S(u * TAU); R.shift(P, z=0.004 + 0.012 * b, x=.012 * S(u * TAU)); R.turn(P, "spine", x=-1 + b, y=2 * S(u * TAU), z=7); R.turn(P, "head", x=1 - b, y=-4 * S(u * TAU + .6), z=-6); R.turn(P, "upperarm.r", x=2.5 * S(u * TAU + 1.2)); R.turn(P, "upperarm.l", x=-3 * b)
    def hlb(u): return mix(cp(idle[int(round(u * 12)) % 13]), hst, 1.0, BA)
    layer(R, "harborlight_idle", at(idle), hlb, 24, hli, 2.4)
    def hlr(P, u):                                             # quick small steps in heavy boots, the lantern held out ahead
        s_ = S(u * TAU); R.turn(P, "spine", x=11, z=6 * s_, y=2 * s_); R.turn(P, "head", x=-9, z=-6 * s_); R.shift(P, z=.005 + .045 * abs(s_)); cr(P, (-.60, -.40, -.68), (-.22, -.88, .36), (-.08, -.40, .90)); R.arm_to(P, "l", (.70, .35 * s_, -.62), (.30, -.72, .20 + .2 * s_))
    layer(R, "harborlight_run", at(run), at(run), 19, hlr, 0.74)
    hs = cp(hlb(0.0)); hli(hs, 0.0)
    a0 = cp(hs); R.shift(a0, y=.05); R.turn(a0, "spine", x=-7, z=-24); R.turn(a0, "head", z=22); cr(a0, (-.74, .42, .28), (-.35, .10, .93), (-.25, .42, .87)); R.arm_to(a0, "l", (.40, -.82, -.30), (.05, -.92, .25))
    a1 = cp(hs); R.shift(a1, y=-.08, z=-.05); R.turn(a1, "spine", x=13, z=24); R.turn(a1, "head", x=-9, z=-22); cr(a1, (-.22, -.95, .02), (.06, -.99, .06), (.04, -.84, .54), (0, -.5, -.86)); R.arm_to(a1, "l", (.76, .44, -.20), (.60, .20, .42)); a2 = cp(a1); R.turn(a2, "wrist.r", x=10)
    write(R, "harborlight_atk", [(0, hs), (0.16, a0), (0.26, a1), (0.41, a2), (0.76, hs)], {1: "out", 2: "in", 3: "out"})
    # right click: she lifts the light as high as she can, so that he finds the way (0.15)
    w0 = cp(hs); R.shift(w0, z=-.07); R.turn(w0, "spine", x=8, z=-8); R.turn(w0, "head", x=6); cr(w0, (-.55, -.40, -.74), (-.10, -.90, -.10), (-.05, -.45, .89))
    w1 = cp(hs); R.shift(w1, z=.10, y=-.03); R.turn(w1, "spine", x=-7, z=12); R.turn(w1, "head", x=-10, z=-8); cr(w1, (-.76, -.26, .60), (-.34, -.22, .91), (-.26, -.16, .95), (-.8, -.6, 0)); R.arm_to(w1, "l", (.62, -.70, .10), (.30, -.80, .45)); w2 = cp(w1); R.turn(w2, "spine", y=4); R.shift(w2, z=.012)
    for s_ in "lr": R.turn(w1, "foot." + s_, x=24); R.turn(w2, "foot." + s_, x=24)
    write(R, "harborlight_w", [(0, hs), (0.07, w0), (0.15, w1), (0.46, w2), (0.80, hs)], {1: "out", 2: "snap", 3: "lin"})
    # Q: casts the light like a line from a quay (0.20)
    q0 = cp(hs); R.shift(q0, y=.10, z=-.06); R.turn(q0, "spine", x=-12, z=-38); R.turn(q0, "head", z=34); cr(q0, (-.66, .62, .30), (-.30, .55, .75), (-.18, .86, .46), (0, .4, .9)); R.arm_to(q0, "l", (.42, -.86, -.10), (.0, -.96, .22))
    q1 = cp(hs); R.shift(q1, y=-.12, z=-.13); R.turn(q1, "hips", x=6); R.turn(q1, "spine", x=20, z=22); R.turn(q1, "head", x=-16, z=-20); cr(q1, (-.16, -.96, .15), (.05, -.99, .02), (.02, -.97, .22), (0, -.2, -.98)); R.arm_to(q1, "l", (.80, .52, .10), (.70, .40, .45)); q2 = cp(q1); R.turn(q2, "spine", x=-4); R.turn(q2, "wrist.r", x=-8)
    write(R, "harborlight_q", [(0, hs), (0.11, q0), (0.20, q1), (0.42, q2), (0.82, hs)], {1: "out", 2: "in", 3: "lin"})
    # R: the crook planted, both hands up: the whole harbour lights up (0.30)
    r0 = cp(hs); R.shift(r0, z=-.18); R.turn(r0, "spine", x=20, z=-6); R.turn(r0, "head", x=12); cr(r0, (-.42, -.55, -.72), (.12, -.92, -.05), (.05, -.20, .98)); left_on(r0, .14, (.4, .1, -.3))
    def shine(k): P = cp(hs); R.shift(P, z=.13 + .02 * k); R.turn(P, "spine", x=-13 - k, y=3 * k); R.turn(P, "head", x=-15, y=-3 * k); cr(P, (-.74, -.20, .64), (-.26, -.16, .95), (-.20 + .06 * k, -.06, .98), (-.8, -.6, 0)); R.arm_to(P, "l", (.82, -.14, .46 + .08 * k), (.36, -.24, .90)); [R.turn(P, "foot." + s_, x=28) for s_ in "lr"]; return P
    write(R, "harborlight_r", [(0, hs), (0.17, r0), (0.31, shine(0)), (0.50, shine(1)), (0.70, shine(-1)), (0.90, shine(1)), (1.08, shine(0)), (1.46, hs)], {1: "out", 2: "snap"})
    v0 = shine(0); v1 = cp(v0); R.shift(v1, z=-.17); v2 = cp(hs); R.shift(v2, x=.02); R.turn(v2, "hips", y=4); R.turn(v2, "spine", y=-5, x=-3); R.turn(v2, "head", y=8, x=-2); R.arm_to(v2, "l", (.72, -.30, .55), (.20, -.25, .95)); v3 = cp(v2); R.arm_to(v3, "l", (.72, -.30, .55), (-.32, -.25, .92)); R.turn(v3, "head", y=-5)
    write(R, "harborlight_win", [(0, hs), (0.16, r0), (0.32, v0), (0.54, v1), (0.74, v0), (0.96, v1), (1.22, v2), (1.40, v3), (1.58, v2), (1.76, v3), (2.0, v2), (2.5, v2)], {1: "out", 2: "snap", 6: "snap"})
    write(R, "harborlight_pose", [(0, v2), (0.22, v3), (0.44, v2), (0.66, v3), (0.95, v2), (2.4, v2)])

    # ================================================= 裂岩
    bdst = fists(cp(idle[0]), (-.88, .05, -.47), (-.10, -.52, -.85), (.88, .05, -.47), (.10, -.52, -.85))
    def bdi(P, u):                                             # a hill that breathes: slow, bent forward, the fists hang almost to the ground
        b = S(u * TAU); R.shift(P, z=-0.075 + 0.014 * b); R.turn(P, "spine", x=13 + 1.8 * b, y=1.5 * S(u * TAU + 1)); R.turn(P, "head", x=-11 - b, z=5 * S(u * TAU + .7)); R.turn(P, "upperarm.r", y=-3 * b); R.turn(P, "upperarm.l", y=3 * b)
    def bdb(u): return mix(cp(idle[int(round(u * 12)) % 13]), bdst, 1.0, BA)
    layer(R, "bedrock_idle", at(idle), bdb, 24, bdi, 3.0)
    def bdr(P, u):                                             # thunders along: every step throws the whole block from one side to the other
        s_ = S(u * TAU); R.turn(P, "hips", y=8 * s_); R.turn(P, "spine", x=23, y=-6 * s_, z=11 * s_); R.turn(P, "head", x=-20, z=-9 * s_); R.shift(P, x=.020 * s_, z=-0.055 + 0.070 * abs(s_)); fists(P, (-.86, .25 - .5 * s_, -.42), (-.05, -.70, -.62 + .3 * s_), (.86, .25 + .5 * s_, -.42), (.05, -.70, -.62 - .3 * s_))
    layer(R, "bedrock_run", at(run), at(run), 19, bdr, 0.98)
    bds = cp(bdb(0.0)); bdi(bds, 0.0)
    def haul(s, k):                                            # one fist comes over like a hammer
        P = cp(bds); g = 1 if s == "l" else -1; me = lambda v: (g * v[0], v[1], v[2]); a = {}
        if k < 0: R.shift(P, y=.09, z=.02); R.turn(P, "spine", x=-22, z=30 * g); R.turn(P, "head", x=6, z=-26 * g); a = {s: (me((.70, .10, .72)), me((.05, .35, .93)))}; o = (me((-.70, -.55, -.45)), me((.25, -.90, .10)))
        else: R.shift(P, y=-.12 * k, z=-.13 * k); R.turn(P, "hips", x=8); R.turn(P, "spine", x=20 * k, z=-30 * g * k); R.turn(P, "head", x=-20, z=26 * g * k); a = {s: (me((.16, -.90, -.40)), me((-.12, -.88, -.46)))}; o = (me((-.84, .50, -.18)), me((-.20, -.60, -.70)))
        R.arm_to(P, s, *a[s]); R.arm_to(P, "r" if s == "l" else "l", *o); return P
    for nm, s in (("bedrock_atk", "r"), ("bedrock_atk2", "l")): write(R, nm, [(0, bds), (0.22, haul(s, -1)), (0.34, haul(s, 1.0)), (0.52, haul(s, .94)), (0.96, bds)], {1: "out", 2: "in", 3: "out"})
    # right click: drives one fist into the ground and the crack runs away from it (0.20)
    w0 = haul("r", -1); R.shift(w0, z=.05); w1 = cp(bds); R.shift(w1, y=-.14, z=-.33); R.turn(w1, "hips", x=12); R.turn(w1, "spine", x=34, z=26); R.turn(w1, "head", x=-40, z=-22); fists(w1, (-.10, -.72, -.68), (-.02, -.40, -.92), (.72, .66, .10), (.40, .30, .80))
    R.aim(w1, "upperleg.l", (.30, -.80, -.45)); R.aim(w1, "lowerleg.l", (.05, .15, -.98)); R.aim(w1, "upperleg.r", (-.30, .40, -.85)); R.aim(w1, "lowerleg.r", (-.05, .85, -.45)); w2 = cp(w1); R.turn(w2, "spine", x=3); R.shift(w2, z=-.010)
    write(R, "bedrock_w", [(0, bds), (0.12, w0), (0.21, w1), (0.27, w2), (0.34, w1), (0.56, w1), (0.96, bds)], {1: "out", 2: "in", 3: "snap", 5: "lin"})
    # Q: folds up into a boulder, then bursts open (0.10)
    q0 = cp(bds); R.shift(q0, z=-.17); R.turn(q0, "spine", x=22); R.turn(q0, "head", x=16); fists(q0, (-.50, -.82, -.28), (.72, -.45, .52), (.50, -.82, -.28), (-.72, -.45, .52))
    q1 = cp(bds); R.shift(q1, z=.03); R.turn(q1, "spine", x=-24); R.turn(q1, "head", x=-12); fists(q1, (-.94, .10, .10), (-.42, -.30, .85), (.94, .10, .10), (.42, -.30, .85)); q2 = cp(q1); R.turn(q2, "spine", x=5)
    write(R, "bedrock_q", [(0, bds), (0.07, q0), (0.13, q1), (0.26, q2), (0.46, q1), (0.90, bds)], {1: "snap", 2: "snap", 4: "lin"})
    # R: both fists over his head, down, and he stays down and leans on the ground until it gives way (cast 0.25, the fall 0.6 later)
    r0 = cp(bds); R.shift(r0, z=.10, y=.06); R.turn(r0, "spine", x=-30); R.turn(r0, "head", x=-4); fists(r0, (-.56, .12, .82), (.10, .25, .96), (.56, .12, .82), (-.10, .25, .96))
    def press(k):
        P = cp(bds); R.shift(P, y=-.12, z=-.33 - .012 * abs(k)); R.turn(P, "hips", x=14); R.turn(P, "spine", x=38 + 2 * abs(k), y=2 * k); R.turn(P, "head", x=-44, y=-3 * k); fists(P, (-.36, -.70, -.62), (.02, -.38, -.92), (.36, -.70, -.62), (-.02, -.38, -.92)); return P
    write(R, "bedrock_r", [(0, bds), (0.18, r0), (0.27, press(0))] + [(0.27 + .06 * i, press(1 if i % 2 else -1)) for i in range(1, 10)] + [(0.87, press(2.5)), (1.10, press(0)), (1.55, bds)], {1: "out", 2: "in", 12: "snap"})
    v0 = cp(q1); th = lambda s: fists(cp(q1), *(((-.62, -.66, -.30), (.62, -.40, .60), (.94, .20, .05), (.40, -.35, .82)) if s < 0 else ((-.94, .20, .05), (-.40, -.35, .82), (.62, -.66, -.30), (-.62, -.40, .60))))
    v2 = cp(bds); R.shift(v2, z=.02); R.turn(v2, "spine", x=-9, y=-3); R.turn(v2, "head", x=5, y=5, z=-8); fists(v2, (-.86, .10, -.48), (.52, -.55, -.42), (.86, .05, -.48), (-.20, -.62, .74)); v3 = cp(v2); R.turn(v3, "head", x=-4, y=-9); R.shift(v3, z=.016)
    write(R, "bedrock_win", [(0, bds), (0.18, q0), (0.32, v0), (0.46, th(-1)), (0.58, th(1)), (0.70, th(-1)), (0.82, th(1)), (1.00, v0), (1.35, v2), (1.90, v3), (2.6, v2)], {1: "out", 2: "snap"})
    write(R, "bedrock_pose", [(0, v2), (1.4, v3), (2.8, v2)])

    # ================================================= 疾雨
    def duo(P, ru, rf, rt, lu, lf, lt):                        # a water gun in either hand: upper arm, forearm, where the muzzle points
        R.arm_to(P, "r", ru, rf, rt); R.arm_to(P, "l", lu, lf, lt); return P
    dpst = duo(cp(idle[0]), (-.76, .12, -.64), (.02, -.92, .34), (.12, -.82, .55), (.76, .12, -.64), (-.02, -.92, .34), (-.12, -.82, .55))
    def dpi(P, u):                                             # cannot stand still: up and down on the toes, the hood nods along
        b = abs(S(u * TAU)); s_ = S(u * TAU); R.shift(P, z=-0.025 + 0.040 * b); R.turn(P, "spine", x=4 + 2 * b, y=4 * s_, z=-7); R.turn(P, "head", x=-4 + 4 * (1 - b), y=-6 * s_, z=7); R.turn(P, "upperarm.r", x=5 * b); R.turn(P, "upperarm.l", x=-5 * b)
        for f_ in "lr": R.turn(P, "foot." + f_, x=16 * b)
    def dpb(u): return mix(cp(idle[int(round(u * 12)) % 13]), dpst, 1.0, BA)
    layer(R, "downpour_idle", at(idle), dpb, 24, dpi, 1.2)
    def dpr(P, u):                                             # runs through every puddle, both guns stretched out behind
        s_ = S(u * TAU); R.turn(P, "spine", x=22, z=7 * s_, y=3 * s_); R.turn(P, "head", x=-20, z=-7 * s_); R.shift(P, z=-0.02 + 0.055 * abs(s_)); duo(P, (-.66, .66, -.36), (-.36, .70, -.60 + .2 * s_), (-.25, .55, -.80), (.66, .66, -.36), (.36, .70, -.60 - .2 * s_), (.25, .55, -.80))
    layer(R, "downpour_run", at(run), at(run), 19, dpr, 0.62)
    dp = cp(dpb(0.0)); dpi(dp, 0.0)
    def pop(s, k=0.0, y=0.0, z=0.0, lean=0):                   # one arm out, the other cocked beside the face; k = kick
        P = cp(dp); g = 1 if s == "l" else -1; me = lambda v: (g * v[0], v[1], v[2]); R.shift(P, y=y, z=-.04 + z); R.turn(P, "spine", x=5 + lean, z=-24 * g); R.turn(P, "head", x=-3 - lean * .6, z=22 * g)
        R.arm_to(P, s, me((.14, -.96, .02 + .35 * k)), me((-.05, -.98, .08 + .45 * k)), me((0, -1, .02 + .7 * k))); R.arm_to(P, "r" if s == "l" else "l", me((-.74, -.25, -.40)), me((.10, -.45, .88)), me((.05, -.45, .88))); return P
    for nm, s in (("downpour_atk", "r"), ("downpour_atk2", "l")): write(R, nm, [(0, dp), (0.10, pop(s)), (0.18, pop(s)), (0.22, pop(s, .5, .04, lean=-5)), (0.34, pop(s, .06)), (0.62, dp)], {1: "out", 2: "lin", 3: "snap", 4: "out"})
    def both(k=0.0, l=0.0, y=0.0, z=0.0, lean=0):              # both forward; k, l = kick of the right and the left one
        P = cp(dp); R.shift(P, y=y, z=-.10 + z); R.turn(P, "spine", x=8 + lean, z=5 * (k - l)); R.turn(P, "head", x=-6 - lean * .6, z=-5 * (k - l))
        return duo(P, (-.30, -.92, -.06 + .3 * k), (.12, -.98, .06 + .4 * k), (.03, -1, .02 + .6 * k), (.30, -.92, -.06 + .3 * l), (-.12, -.98, .06 + .4 * l), (-.03, -1, .02 + .6 * l))
    # right click: head over heels, and up again shooting to all sides (dash from 0.05 to 0.21)
    def ball(deg, z):
        P = cp(dp); R.turn(P, "hips", x=deg); R.shift(P, z=z); R.turn(P, "spine", x=26); R.turn(P, "head", x=26)
        for f_, g in (("l", 1), ("r", -1)): R.turn(P, "upperleg." + f_, x=-88); R.turn(P, "lowerleg." + f_, x=96); R.turn(P, "upperarm." + f_, x=-20)
        return P
    burst = cp(dp); R.shift(burst, z=-.17); R.turn(burst, "spine", x=6); R.turn(burst, "head", x=-6); duo(burst, (-.95, -.25, .10), (-.93, -.36, .06), (-.90, -.42, .06), (.95, -.25, .10), (.93, -.36, .06), (.90, -.42, .06)); bu2 = cp(burst); R.turn(bu2, "spine", z=46); R.turn(bu2, "head", z=-40); bu3 = cp(burst); R.turn(bu3, "spine", z=-40); R.turn(bu3, "head", z=36)
    lp = cp(dp); R.shift(lp, z=.06, y=-.08); R.turn(lp, "hips", x=30); R.turn(lp, "spine", x=20)
    write(R, "downpour_w", [(0, lp), (0.05, ball(95, -.16)), (0.10, ball(185, -.10)), (0.15, ball(275, -.16)), (0.20, ball(352, -.22)), (0.25, bu2), (0.33, bu3), (0.42, bu2), (0.72, dp)], {1: "lin", 2: "lin", 3: "lin", 4: "lin", 5: "snap", 8: "io"})
    write(R, "downpour_q", [(0, dp), (0.10, both(z=-.04, lean=3)), (0.15, both(z=-.04))] + [(0.15 + .045 * (i + 1), both(.5 * (i % 2), .5 * ((i + 1) % 2), y=.012 * i, z=-.04, lean=-1.2 * i)) for i in range(7)] + [(0.56, both(y=.05)), (0.84, dp)], {1: "out"})
    # R: both muzzles at the clouds: it will come down again somewhere else (0.25)
    r0 = cp(dp); R.shift(r0, z=-.17); R.turn(r0, "spine", x=20); R.turn(r0, "head", x=10); duo(r0, (-.55, -.45, -.70), (.25, -.90, -.10), (.2, -.9, -.3), (.55, -.45, -.70), (-.25, -.90, -.10), (-.2, -.9, -.3))
    def sky_(k, l): P = cp(dp); R.shift(P, z=-.02 - .02 * (k + l)); R.turn(P, "spine", x=-17 - 3 * (k + l), y=4 * (k - l)); R.turn(P, "head", x=-20); return duo(P, (-.42, -.22, .88 - .15 * k), (-.02, -.18 + .2 * k, .98), (.02, -.14 + .35 * k, .98), (.42, -.22, .88 - .15 * l), (.02, -.18 + .2 * l, .98), (-.02, -.14 + .35 * l, .98))
    write(R, "downpour_r", [(0, dp), (0.13, r0), (0.25, sky_(0, 0))] + [(0.25 + .07 * (i + 1), sky_(i % 2, (i + 1) % 2)) for i in range(8)] + [(0.92, sky_(0, 0)), (1.26, dp)], {1: "out", 2: "snap"})
    v0 = sky_(0, 0); R.shift(v0, z=.14); v1 = sky_(0, 0); R.shift(v1, z=-.12); v2 = cp(dp); R.shift(v2, x=.02); R.turn(v2, "hips", y=5); R.turn(v2, "spine", y=-6, x=-4, z=8); R.turn(v2, "head", y=10, x=-2, z=-8); duo(v2, (-.64, -.52, -.44), (.34, -.25, .90), (.10, -.10, .99), (.88, .10, -.42), (-.30, -.80, -.45), (-.2, -.9, -.4)); v3 = cp(v2); R.turn(v3, "head", y=-20, x=4); R.shift(v3, z=.02)
    write(R, "downpour_win", [(0, dp), (0.14, r0), (0.28, v0), (0.44, v1), (0.60, v0), (0.76, v1), (0.92, v0), (1.16, v2), (1.50, v3), (1.90, v2), (2.4, v2)], {1: "out", 2: "snap", 7: "snap"})
    write(R, "downpour_pose", [(0, v2), (0.5, v3), (1.0, v2), (1.5, v3), (2.0, v2)])

    # ================================================= 旗语
    def fl(P, up, fore, tip, want=(-.45, .88, 0)): R.arm_to(P, "r", up, fore, tip); return roll(P, (1, 0, 0), want)          # the cloth flies behind him
    bast = cp(idle[0]); fl(bast, (-.80, -.10, -.58), (-.50, -.72, .46), (-.26, .02, .96)); R.arm_to(bast, "l", (.86, .18, -.46), (-.62, -.32, -.70), (-.2, -.8, -.55))
    def bai(P, u):                                             # at attention, chin up; the banner does the moving
        b = S(u * TAU); R.shift(P, z=0.006 + 0.010 * b); R.turn(P, "spine", x=-4 + b, z=4); R.turn(P, "head", x=-1 - b, z=-3 + 6 * max(0., S(u * TAU + 2) - .4)); R.turn(P, "upperarm.r", y=-2.5 * S(u * TAU + .8))
    def bab(u): return mix(cp(idle[int(round(u * 12)) % 13]), bast, 1.0, BA)
    layer(R, "banner_idle", at(idle), bab, 24, bai, 2.4)
    def bar_(P, u):                                            # a parade at the double: knees up, the banner streams back over the shoulder
        s_ = S(u * TAU); R.turn(P, "spine", x=10, z=-5 + 5 * s_); R.turn(P, "head", x=-9, z=5 - 5 * s_); R.shift(P, z=.005 + .050 * abs(s_)); fl(P, (-.72, -.15, -.62), (-.30, -.80, .50), (-.16, -.36 + .04 * s_, .92), (-.15, .98, 0)); R.arm_to(P, "l", (.72, .45 * s_, -.55), (.12, -.88, .20 + .3 * s_), (0, -.8, .5))
    layer(R, "banner_run", at(run), at(run), 19, bar_, 0.74)
    bas = cp(bab(0.0)); bai(bas, 0.0)
    a0 = cp(bas); R.shift(a0, y=.06); R.turn(a0, "spine", x=-6, z=-30); R.turn(a0, "head", z=28); fl(a0, (-.74, .58, .05), (-.25, -.20, .94), (-.20, -.10, .97), (-.5, .8, 0)); R.arm_to(a0, "l", (.45, -.80, -.30), (.05, -.92, .25), (0, -.8, .5))
    a1 = cp(bas); R.shift(a1, y=-.10, z=-.06); R.turn(a1, "spine", x=12, z=28); R.turn(a1, "head", x=-8, z=-26); fl(a1, (-.16, -.97, .0), (.05, -.99, .08), (.04, -.86, .50), (-.95, .2, .2)); R.arm_to(a1, "l", (.76, .48, -.20), (.60, .10, .30), (.4, -.2, .8)); a2 = cp(a1); R.turn(a2, "wrist.r", x=10)
    write(R, "banner_atk", [(0, bas), (0.16, a0), (0.26, a1), (0.42, a2), (0.78, bas)], {1: "out", 2: "in", 3: "out"})
    # right click: lifts the banner and rams the foot of it into the ground (0.15)
    w0 = cp(bas); R.shift(w0, z=.09); R.turn(w0, "spine", x=-9); R.turn(w0, "head", x=-6); fl(w0, (-.52, -.45, .70), (-.12, -.40, .90), (-.06, -.05, .99)); R.arm_to(w0, "l", (.80, .10, .35), (.45, -.20, .86), (.2, -.1, .97))
    w1 = cp(bas); R.shift(w1, z=-.17, y=-.08); R.turn(w1, "spine", x=16, z=8); R.turn(w1, "head", x=-16, z=-6); fl(w1, (-.46, -.74, -.48), (-.04, -.98, -.06), (-.05, .03, .99)); R.arm_to(w1, "l", (.80, .52, -.20), (.55, .15, .60), (.4, .1, .9)); w2 = cp(w1); R.shift(w2, z=.02); R.turn(w2, "spine", x=-5)
    write(R, "banner_w", [(0, bas), (0.08, w0), (0.15, w1), (0.24, w2), (0.50, w2), (0.86, bas)], {1: "out", 2: "in", 3: "snap", 4: "lin"})
    # Q: the bugle at his mouth, one blast that he leans into (0.20)
    def horn(P, k=0.0): R.arm_to(P, "l", (.42, -.84, .24 + .1 * k), (-.66, -.20, .74), (-.04, -.98, .12 + .4 * k)); return P
    q0 = cp(bas); R.shift(q0, y=.06, z=-.01); R.turn(q0, "spine", x=-14, z=-10); R.turn(q0, "head", x=-10, z=10); horn(q0, .5)
    q1 = cp(bas); R.shift(q1, y=-.08, z=-.11); R.turn(q1, "hips", x=5); R.turn(q1, "spine", x=15, z=-14); R.turn(q1, "head", x=-10, z=12); fl(q1, (-.84, .40, -.36), (-.55, -.10, .82), (-.42, .22, .88)); horn(q1); q2 = cp(q1); R.turn(q2, "spine", x=-3); R.shift(q2, z=.008)
    write(R, "banner_q", [(0, bas), (0.11, q0), (0.20, q1), (0.28, q2), (0.36, q1), (0.46, q2), (0.86, bas)], {1: "out", 2: "in", 6: "io"})
    # R: the charge. The banner sweeps over his head and points at them, the bugle never stops (0.20)
    r0 = cp(bas); R.shift(r0, z=-.12, y=.05); R.turn(r0, "spine", x=8, z=-24); R.turn(r0, "head", z=20); fl(r0, (-.70, .62, -.30), (-.45, .40, .60), (-.55, .70, .45), (-.3, -.1, -.9)); horn(r0)
    def onward(k): P = cp(bas); R.shift(P, z=.06 + .02 * k, y=-.05); R.turn(P, "spine", x=-9, z=12 + 5 * k, y=3 * k); R.turn(P, "head", x=-9, z=-10 - 5 * k); fl(P, (-.52, -.34, .78), (-.16 + .16 * k, -.22, .96), (-.12 + .30 * k, -.14, .96), (-.35 - .4 * k, .90, 0)); horn(P, .7); return P
    write(R, "banner_r", [(0, bas), (0.12, r0), (0.22, onward(0))] + [(0.22 + .17 * (i + 1), onward(1 if i % 2 == 0 else -1)) for i in range(4)] + [(1.05, onward(0)), (1.45, bas)], {1: "out", 2: "snap"})
    v0 = onward(0); v1 = cp(v0); R.shift(v1, z=-.15); v2 = cp(bas); R.turn(v2, "spine", x=-6); R.turn(v2, "head", x=-3, y=3); R.arm_to(v2, "l", (.84, .22, -.48), (-.66, -.42, -.40), (-.45, -.80, .42)); v3 = cp(v2); R.shift(v3, z=.014); R.turn(v3, "head", x=-4, y=-7)          # the bugle on his hip
    write(R, "banner_win", [(0, bas), (0.14, r0), (0.30, v0), (0.48, onward(1)), (0.66, onward(-1)), (0.84, onward(1)), (1.06, v1), (1.30, v2), (1.80, v3), (2.4, v2)], {1: "out", 2: "snap", 7: "snap"})
    write(R, "banner_pose", [(0, v2), (1.3, v3), (2.6, v2)])

    # ================================================= the players (战队页): one way of standing for each kind of person, and one gesture
    HIP_R = ((-.86, .30, -.42), (.52, -.42, -.74)); HIP_L = ((.86, .30, -.42), (-.52, -.42, -.74))
    def stand_as(name, shape, period=2.6, amp=1.0):
        def fn(P, u):
            b = S(u * TAU); shape(P, u); R.shift(P, z=0.008 * b * amp); R.turn(P, "chest", x=1.3 * b * amp); R.turn(P, "head", x=-1.2 * S(u * TAU - 0.5) * amp)
        layer(R, name, at(idle), at(idle), 24, fn, period)
    def s_ash(P, u): R.shift(P, x=0.05); R.turn(P, "hips", y=5); R.turn(P, "spine", y=-9, z=10, x=-3); R.turn(P, "head", y=9, z=-6, x=-3); R.arm_to(P, "l", *HIP_L); R.arm_to(P, "r", (-.50, -.02, -.87), (-.20, -.30 + .02 * S(u * TAU), -.93))
    def s_cross(P, u): R.shift(P, z=0.0); R.turn(P, "spine", x=-5); R.turn(P, "head", x=4, y=2 * S(u * TAU)); R.arm_to(P, "r", (-.62, -.52, -.58), (.80, -.60, .06)); R.arm_to(P, "l", (.62, -.55, -.62), (-.80, -.58, .24))
    def s_ear(P, u): R.shift(P, x=-0.03); R.turn(P, "spine", y=5, z=-8); R.turn(P, "head", y=-8, z=6, x=3); R.arm_to(P, "l", (.93, -.28, .10), (-.30, -.10, .95)); R.arm_to(P, "r", (-.42, -.06, -.90), (.28, -.62, -.52))
    def s_shy(P, u): R.shift(P, z=-0.02); R.turn(P, "spine", x=8, z=-6); R.turn(P, "head", x=6, y=5, z=10); R.arm_to(P, "r", (-.46, .10, -.88), (.42, -.80, -.30)); R.arm_to(P, "l", (.46, .10, -.88), (-.42, -.80, -.30))
    def s_cool(P, u): R.shift(P, x=-0.05); R.turn(P, "hips", y=-5); R.turn(P, "spine", y=8, z=-14, x=-3); R.turn(P, "head", y=-5, z=22, x=-2); R.arm_to(P, "r", *HIP_R); R.arm_to(P, "l", (.42, .04, -.90), (.12, -.30, -.95))
    stand_as("pl_ash", s_ash, 2.6); stand_as("pl_cross", s_cross, 3.0); stand_as("pl_ear", s_ear, 2.2); stand_as("pl_shy", s_shy, 2.8, 0.8); stand_as("pl_cool", s_cool, 2.9, 0.8)
    def pose_of(shape): P = cp(idle[0]); shape(P, 0.0); return P
    f0 = pose_of(s_ash); f1 = cp(idle[0]); R.shift(f1, z=-0.10); R.turn(f1, "spine", x=14, z=-14); R.turn(f1, "head", x=-6, z=10); R.arm_to(f1, "r", (-.55, .10, -.80), (-.10, -.75, .55)); R.arm_to(f1, "l", (.60, .25, -.70), (.10, -.80, .20))
    f2 = cp(idle[0]); R.shift(f2, z=0.05); R.turn(f2, "spine", x=-8, z=12); R.turn(f2, "head", x=-6, z=-8); R.arm_to(f2, "r", (-.45, -.60, .62), (.05, -.30, .95)); R.arm_to(f2, "l", *HIP_L); f3 = cp(f2); R.shift(f3, z=-0.03); R.turn(f3, "head", x=8)
    write(R, "pl_fist", [(0, f0), (0.16, f1), (0.30, f2), (0.42, f3), (0.80, f2), (1.15, f0)], {1: "out", 2: "snap", 4: "lin"})
    g0 = pose_of(s_ash); g1 = cp(g0); R.arm_to(g1, "r", (-.72, -.30, .40), (-.20, -.30, .93)); R.turn(g1, "head", y=6); g2 = cp(g1); R.arm_to(g2, "r", (-.72, -.30, .40), (-.62, -.30, .72))
    write(R, "pl_wave", [(0, g0), (0.20, g1), (0.36, g2), (0.52, g1), (0.68, g2), (0.84, g1), (1.15, g0)], {1: "out"})
    n0 = pose_of(s_cross); n1 = cp(n0); R.turn(n1, "head", x=16); R.shift(n1, z=-0.015); n2 = cp(n0); R.turn(n2, "head", x=-6)
    write(R, "pl_nod", [(0, n0), (0.16, n1), (0.32, n2), (0.48, n1), (0.80, n0)])

    # ================================================= everybody
    def dz(P, u):                                              # stunned: the head rolls round, the arms hang
        a = u * TAU; R.shift(P, z=-0.06, x=0.02 * S(a)); R.turn(P, "spine", x=10 + 5 * math.cos(a), y=7 * S(a)); R.turn(P, "head", x=8 + 14 * math.cos(a + 0.6), y=16 * S(a + 0.6))
        R.arm_to(P, "r", (-.35, -.10 + .1 * S(a), -.93), (-.15, -.35, -.9), (-.2, -.7, -.7)); R.arm_to(P, "l", (.35, -.10 - .1 * S(a), -.93), (.15, -.35, -.9))
    layer(R, "stunned", at(idle), at(idle), 24, dz, 1.0)
    def sd(P, u):                                              # a lost round: head down
        b = S(u * TAU); R.turn(P, "spine", x=14 + 1.5 * b); R.turn(P, "head", x=20 + 2 * b); R.shift(P, z=-0.04)
        R.arm_to(P, "r", (-.30, -.05, -.95), (-.15, -.25, -.95), (-.1, -.55, -.8)); R.arm_to(P, "l", (.30, -.05, -.95), (.15, -.25, -.95))
    layer(R, "sad", at(idle), at(idle), 24, sd, 2.2)

def impacts(arm):
    """when the weapon moves fastest, for the table HIT in view/rig_hero.gd"""
    R = Rig(arm)
    for a in ("chop", "slash", "slash2", "stab", "big_chop", "big_slash", "spin", "bash", "aegis_w", "blade_w"):
        n = int(bpy.data.actions[a].frame_range[1]); last = None; best = (0, 0)
        for i in range(2 * n + 1):
            M = R.mats(R.pose(a, i / 2)); q = M["handslot.r"] @ R.arm.data.bones["handslot.r"].matrix_local.inverted(); t = q @ Vector((-0.883, -1.3, 1.049))
            if last is not None and (t - last).length > best[0]: best = ((t - last).length, i / 2)
            last = t
        print("IMPACT", a, "len %.2f" % (n / FPS), "at %.2f" % (best[1] / FPS))
