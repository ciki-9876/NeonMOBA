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
