extends "res://view/fx/fx_skills.gd"
## The effects of the new look (样片) for 铁壁, 绯刃 and 圣光; every other hero keeps the design in fx_skills.gd.
## The rules, in this order:
##   1 the motion of the hero says what he does; the effect only says where and how hard
##   2 one big painted shape per skill, no thin circles and no props standing around
##   3 bright for a tenth of a second, gone in half a second; what stays on the ground is dark and low
##   4 the edge of the big shape is the real range, with a line in the colour of the team
const PEARL := ["ffffff", "e6e0ff", "a99be6", "5a4fa0"]
const EMBER := ["fff3d0", "ffb054", "f25a2a", "6b1f2c"]

func _init() -> void:
	_pal = {"_film": hexes(["f1ecff", "c9bfee", "8d80c8", "5a4fa0"]), "aegis": hexes(["fffdf0", "8fd2ff", "2f78f0", "1c2b6b"]), "blade": hexes(["fff4ee", "ff5a68", "d01238", "3c0a22"]),
		"lumen": hexes(["fffbe0", "ffd049", "ff8f1c", "a35a1c"]), "_ember": hexes(EMBER), "_gold": hexes(["fffbe6", "ffd86b", "f59a2c", "7a4420"])}

# ============================================================ shared
func _cast(e: Ev) -> void:
	if not e.id in ["aegis", "blade", "lumen"]:
		super(e)
		return
	if e.s == "r":                       # the breath before an ultimate: light is drawn in
		_follow(f.sparks(e.a + Vector3(0, 0.7, 0), "needle", 18, 0.30, e.c, {"speed": -5.0, "r0": 1.7, "ring": 1.0, "up": 0.6, "grav": 0.0, "drag": 0.0, "size": 1.1}), e.h)

func _dust(p: Vector3, r: float, n := 13, size := 0.30) -> void:
	f.smoke(p, n, 0.75, pal("_film"), {"spread": r * 0.95, "hollow": 0.9, "size": size * 2.4, "up": 0.22, "dens": 0.55})

func _tap(p: Vector3, c: Array, size := 1.0, bits := "streak", n := 9) -> void:
	f.card("hit", p + Vector3(0, 0.75, 0), 1.9 * size, 0.16, c, {"from": 0.5, "grow": 0.05, "a0": f.rng.randf() * TAU, "halo": 1.0})
	f.sparks(p + Vector3(0, 0.7, 0), "needle", mini(n, 9), 0.30, c, {"speed": 6.0 * size, "up": 2.4, "size": 0.9})

func swing(h, d: Vector2, strong: bool) -> void:
	if not str(h.hid) in ["aegis", "blade"]:
		super(h, d, strong)
		return
	var c := pal(str(h.hid))
	var fl: float = 1.0 if int(h.stats.get("atk_fired", 0)) % 2 == 0 else 0.0
	f.cut(P(h.position, 0.50), d.angle(), h.melee_reach() * 0.01, h.melee_arc(), 0.24 if not strong else 0.34, c, {"flip": fl, "e": 1.3 if not strong else 2.0, "body": 0.55, "halo": 0.2})

func bolt_end(p: Vector2, yaw: float, c: Array) -> void:
	f.card("hit", P(p, 0.72), 1.15, 0.13, c, {"from": 0.5, "grow": 0.04, "a0": yaw, "halo": 0.9})
	f.sparks(P(p, 0.72), "needle", 4, 0.22, c, {"speed": 3.6, "up": 1.2, "yaw": yaw + PI, "cone": 1.0, "size": 0.7})

func knocked_out(p: Vector2, col: Color) -> void:
	var c := [Color.WHITE, col.lightened(0.35), col, Color("2a1c4a")]
	f.card("hit", P(p, 0.8), 5.0, 0.24, c, {"from": 0.4, "grow": 0.05, "e": 2.4, "halo": 1.0})
	f.ground("wave", P(p), 2.3, 0.55, c, {"from": 0.25, "grow": 0.26, "hold": 0.15})
	f.smoke(P(p), 9, 0.8, pal("_film"), {"spread": 1.1, "size": 0.9, "up": 0.7, "dens": 0.6})
	f.sparks(P(p, 0.6), "star5", 9, 0.95, c, {"speed": 3.0, "up": 6.5, "face": 0.0, "size": 1.5})
	f.sparks(P(p, 0.4), "needle", 18, 1.2, c, {"speed": 0.35, "up": 3.6, "grav": 0.0, "r0": 0.5, "stagger": 0.5, "size": 1.2})
	f.lamp(P(p, 1.4), col, 4.0, 4.5, 0.35)

func _heal_on(u, c: Array, strong := false) -> void:
	if u == null or not is_instance_valid(u):
		return
	var p := P(u.position)
	_follow(f.ground("sun", p, 1.15 if strong else 0.95, 0.95, c, {"spin": 0.9, "from": 0.2, "grow": 0.18, "hold": 0.4, "e": 1.4, "body": 0.5}), u)
	_follow(f.wall(0, p, 0.55, 3.0 if strong else 2.2, 0.60, c, {"al0": 0.24}), u)
	_follow(f.sparks(p, "plus", 6 if strong else 4, 0.95, pal("_heal"), {"speed": 0.25, "up": 2.2, "grav": 0.0, "r0": 0.55, "face": 2.0, "stagger": 0.35, "size": 1.35}), u)
	_follow(f.sparks(p, "needle", 13, 0.8, c, {"speed": 0.2, "up": 3.6, "grav": 0.0, "r0": 0.6, "ring": 1.0, "stagger": 0.25, "size": 0.8}), u)

func _line(p: Vector3, r: float, side: Color, life := 0.55) -> void:         # the true edge
	f.decal(Fx.GLOW, p, r, life, [side, side, side, side], {"side": side, "pw": 0.0})

# ============================================================ 铁壁: blue steel, weight, the crest on his shield
func _aegis(e: Ev) -> bool:
	match e.s + e.ev:
		"wdash":
			var u = e.h
			for i in 2:                    # the air he pushes aside
				var sd := dir(e.yaw + PI / 2) * (0.42 if i == 0 else -0.42)
				f.stroke(e.a + Vector3(0, 0.5, 0) + sd * 1.3 - dir(e.yaw) * 0.4, e.b + Vector3(0, 0.55, 0) + sd, 0.42, 0.50, e.c, {"wipe": 0.42, "hold": 0.40, "e": 1.3, "body": 0.35})
			var bow := f.cut(e.a, e.yaw, 1.05, 2.4, 0.36, e.c, {"wipe": 0.0, "hold": 0.75, "inner": 0.45, "e": 1.7, "body": 0.45, "rz": 0.25})
			bow.tick = func(x: Fx.El, _d: float) -> void: x.n.position = P(u.position, 0.55) + dir(e.yaw) * 0.12
			f.smoke(e.a, 9, 0.60, pal("_film"), {"spread": 1.1, "size": 0.75, "up": 0.3, "yaw": e.yaw + PI, "cone": 0.9})
		"whit":
			var at := e.p + dir(e.h.face) * 0.45
			f.ground("blow", e.p, e.r * 1.05, 0.42, e.c, {"from": 0.35, "grow": 0.09, "hold": 0.10, "rot": f.rng.randf() * TAU, "e": 1.7})
			f.decal(Fx.CRACK, e.p, e.r * 0.9, 1.3, e.c, {"grow": 0.08, "y": 0.035, "prio": -4, "pw": 1.2})
			f.card("crest", at + Vector3(0, 0.95, 0), 1.9, 0.42, e.c, {"from": 1.55, "grow": 0.10, "hold": 0.30, "e": 1.8, "body": 0.7})
			f.card("hit", at + Vector3(0, 0.85, 0), 3.4, 0.17, pal("_gold"), {"from": 0.4, "grow": 0.05, "halo": 1.0})
			_dust(e.p, e.r, 13, 0.32)
			f.sparks(e.p + Vector3(0, 0.2, 0), "stone", 13, 0.7, [pal("_film")[1], pal("_film")[2], pal("_film")[3], pal("_film")[3]], {"speed": 2.4 + e.r, "up": 5.5, "grav": -15.0, "lit": 1.0, "face": 0.0, "size": 1.0})
			_line(e.p, e.r, e.side, 0.4)
			f.lamp(at + Vector3(0, 1.2, 0), e.c[1], 3.5, 4.0, 0.25)
		"qhit":
			if e.tgt == null or not is_instance_valid(e.tgt):
				return true
			var t = e.tgt
			_follow(f.card("crest", e.p + Vector3(0, 1.05, 0), 2.1, 0.62, e.c, {"from": 1.7, "grow": 0.13, "hold": 0.45, "e": 1.8, "body": 0.6}), t)
			_follow(f.dome(0, e.p + Vector3(0, 0.1, 0), 1.0, 1.3, e.c, {"al0": 0.55, "tall": 1.55, "grow": 0.16}), t)
			_follow(f.ground("wave", e.p, 1.25, 0.45, e.c, {"from": 1.5, "grow": 0.18, "hold": 0.3, "e": 1.5, "body": 0.5}), t)
			_follow(f.sparks(e.p, "needle", 13, 0.7, e.c, {"speed": 0.2, "up": 3.4, "grav": 0.0, "r0": 0.75, "ring": 1.0, "stagger": 0.2, "size": 0.9}), t)
		"rhit":
			var hot := pal("_ember")
			f.ground("wave", e.p, e.r, 0.70, hot, {"from": 0.12, "grow": 0.30, "hold": 0.30, "e": 1.8, "rot": f.rng.randf() * TAU})
			f.ground("wave", e.p, e.r * 0.72, 0.60, hot, {"from": 0.12, "grow": 0.30, "hold": 0.20, "e": 1.3, "delay": 0.14, "body": 0.4, "rot": f.rng.randf() * TAU})
			f.decal(Fx.CRACK, e.p, e.r * 0.45, 1.4, hot, {"grow": 0.10, "prio": -4, "y": 0.035})
			for i in 3:                    # the roar itself, seen from the front
				_follow(f.flash(Fx.RING, e.p + Vector3(0, 1.15, 0) + dir(e.h.face) * 0.3, 1.8 + i * 0.7, 0.30, hot, {"delay": 0.09 * i}), e.h)
			_follow(f.card("crest", e.p + Vector3(0, 1.0, 0), 2.3, 0.55, pal("_gold"), {"from": 1.6, "grow": 0.14, "hold": 0.35, "e": 1.6, "body": 0.35}), e.h)
			_dust(e.p, e.r * 0.62, 18, 0.42)
			_line(e.p, e.r, e.side, 0.7)
			f.lamp(e.p + Vector3(0, 1.5, 0), hot[1], 3.0, 5.0, 0.4)
		_:
			return false
	return true

# ============================================================ 绯刃: one stroke of a brush full of red ink
func _blade(e: Ev) -> bool:
	var y := Vector3(0, 0.70, 0)
	match e.ev:
		"blink":
			f.smoke(e.a, 6, 0.5, pal("_film"), {"spread": 0.8, "size": 0.6, "up": 0.2, "yaw": e.yaw + PI, "cone": 0.8})
		"dashcut":
			f.stroke(e.a + y - dir(e.yaw) * 0.3, e.b + y + dir(e.yaw) * 0.9, 1.25, 0.50, e.c, {"wipe": 0.22, "hold": 0.30, "e": 1.9})
			f.ground("blow", e.b + dir(e.yaw) * 0.2, 0.9, 0.30, e.c, {"from": 0.4, "grow": 0.06, "hold": 0.1, "body": 0.4})
			f.smoke(e.a, 6, 0.55, pal("_film"), {"spread": 0.9, "size": 0.65, "up": 0.25, "yaw": e.yaw + PI, "cone": 0.7})
			f.sparks(e.a.lerp(e.b, 0.6) + Vector3(0, 0.8, 0), "petal", 13, 1.0, e.c, {"speed": 2.4, "up": 2.0, "grav": -2.4, "drag": 2.0, "r0": 1.4, "face": 0.0, "size": 1.0, "stagger": 0.1})
		"oath":
			_follow(f.card("moon", e.p + Vector3(0, 1.15, 0), 2.9, 0.75, e.c, {"from": 0.5, "grow": 0.16, "hold": 0.4, "e": 1.5, "body": 0.35}), e.h)
			_follow(f.sparks(e.p, "petal", 13, 0.9, e.c, {"speed": 0.3, "up": 3.2, "grav": -0.5, "r0": 0.9, "ring": 1.0, "swirl": 5.0, "face": 0.0, "size": 1.0}), e.h)
		"execute":
			var a := f.rng.randf_range(-0.4, 0.4)
			f.card("cut", e.p + Vector3(0, 0.85, 0), 3.6, 0.34, e.c, {"tall": 0.42, "from": 0.8, "grow": 0.08, "wipe": 0.28, "hold": 0.3, "a0": -0.75 + a, "e": 2.3})
			f.card("hit", e.p + Vector3(0, 0.85, 0), 3.2, 0.20, e.c, {"from": 0.4, "grow": 0.05, "a0": 0.4, "halo": 1.0, "delay": 0.05})
			f.sparks(e.p + y, "petal", 13, 0.8, e.c, {"speed": 4.5, "up": 3.5, "grav": -4.0, "drag": 1.6, "face": 0.0, "size": 1.1})
		"dance":
			var a2 := f.rng.randf() * TAU
			f.stroke(e.a + y, e.b + y + dir(e.yaw) * 0.4, 0.75, 0.28, e.c, {"wipe": 0.25, "hold": 0.25, "e": 1.6, "body": 0.6})
			f.cut(e.p + Vector3(0, 0.65, 0), a2, 1.75, 3.6, 0.30, e.c, {"rx": f.rng.randf_range(-0.35, 0.35), "rz": f.rng.randf_range(-0.35, 0.35), "inner": 0.62, "e": 1.7, "body": 0.42})
			f.card("hit", e.p + y, 1.9, 0.14, e.c, {"from": 0.5, "grow": 0.04, "a0": a2, "halo": 0.9})
			f.sparks(e.p + y, "petal", 6, 0.7, e.c, {"speed": 3.0, "up": 2.4, "grav": -3.0, "drag": 1.6, "face": 0.0})
		"danceon":
			f.ground("moon", e.p, e.r, 1.55, e.c, {"spin": -2.6, "from": 0.3, "grow": 0.22, "hold": 0.62, "e": 1.15, "body": 0.55, "halo": 0.35, "y": 0.045})
			f.ground("wave", e.p, e.r, 0.45, e.c, {"from": 0.3, "grow": 0.2, "hold": 0.15, "e": 1.4, "body": 0.4})
			f.sparks(e.p, "petal", 26, 1.4, e.c, {"speed": 0.6, "up": 2.6, "grav": -1.0, "r0": e.r * 0.9, "swirl": 2.6, "face": 0.0, "size": 1.0, "stagger": 0.4})
			_line(e.p, e.r, e.side, 1.4)
		_:
			return false
	return true

func zone_new(h, z: Dictionary) -> Dictionary:
	if str(h.hid) != "lumen" or str(z["kind"]) != "delay":
		return super(h, z)
	# the judgement is announced: the sun draws itself on the ground, light trickles down, the edge closes
	var c := pal("lumen")
	var p := P(z["pos"])
	var r: float = float(z["r"]) * 0.01
	var s := {"z": z, "h": h, "els": [], "tick": Callable(), "acc": 0.0}
	var sun := f.ground("sun", p, r, 1.0, c, {"held": true, "spin": 0.35, "from": 0.2, "grow": float(z["dur"]) * 0.8, "e": 0.8, "body": 0.35, "halo": 0.25})
	var side: Color = vw.side_col(h.team)
	var edge := f.decal(Fx.GLOW, p, r, 1.0, [side, side, side, side], {"held": true, "side": side, "pw": 0.0})
	var rays := f.sparks(p + Vector3(0, 4.5, 0), "needle", 18, 0.55, c, {"held": true, "loop": 1.0, "speed": 0.05, "up": -8.0, "grav": 0.0, "drag": 0.0, "r0": r * 0.8, "size": 1.4})
	s["els"] = [sun, edge, rays]
	return s

# ============================================================ 圣光: warm light from above, the sun on his staff
func _lumen(e: Ev) -> bool:
	match e.s + e.ev:
		"wcast":
			if e.tgt != null and e.tgt != e.h:
				f.stroke(e.a + Vector3(0, 1.1, 0) + dir(e.yaw) * 0.4, e.b + Vector3(0, 0.9, 0), 0.55, 0.42, e.c, {"wipe": 0.30, "hold": 0.35, "e": 1.5, "body": 0.3})
		"whit":
			_heal_on(e.tgt, e.c, true)
			f.sparks(e.p + Vector3(0, 1.6, 0), "feather", 6, 1.2, e.c, {"speed": 0.8, "up": 0.6, "grav": -1.4, "drag": 1.0, "r0": 0.5, "face": 0.0, "size": 1.0})
			f.lamp(e.p + Vector3(0, 1.5, 0), e.c[1], 2.0, 3.0, 0.5)
		"qhit":
			f.ground("sun", e.p, e.r, 0.85, e.c, {"spin": 0.35, "from": 0.55, "grow": 0.10, "hold": 0.30, "e": 1.55, "body": 0.55})
			f.wall(0, e.p, e.r * 0.66, 5.5, 0.45, e.c, {"al0": 0.24, "grow": 0.05})
			f.wall(0, e.p, e.r * 0.22, 6.5, 0.34, e.c, {"al0": 0.62, "grow": 0.04})
			f.card("hit", e.p + Vector3(0, 0.5, 0), 2.8, 0.18, e.c, {"from": 0.4, "grow": 0.05, "halo": 1.0})
			f.sparks(e.p + Vector3(0, 0.2, 0), "needle", 18, 0.55, e.c, {"speed": 3.4, "up": 4.0, "size": 1.1})
			_line(e.p, e.r, e.side, 0.6)
			f.lamp(e.p + Vector3(0, 1.8, 0), e.c[1], 3.0, 5.0, 0.35)
		"rhit":
			_follow(f.card("wings", e.p + Vector3(0, 1.45, 0), 4.4, 1.35, e.c, {"from": 0.25, "grow": 0.24, "hold": 0.50, "e": 1.5, "body": 0.35, "prio": -1}), e.h)
			_follow(f.ground("sun", e.p, 1.9, 1.5, e.c, {"spin": 0.5, "from": 0.2, "grow": 0.25, "hold": 0.5, "e": 1.3, "body": 0.6}), e.h)
			f.ground("wave", e.p, e.r, 0.85, e.c, {"from": 0.10, "grow": 0.55, "hold": 0.35, "e": 1.25, "body": 0.35, "halo": 0.4})
			f.sparks(e.p + Vector3(0, 2.6, 0), "feather", 18, 1.8, e.c, {"speed": 3.0, "up": 0.4, "grav": -1.4, "drag": 0.8, "r0": 1.0, "face": 0.0, "size": 1.3, "stagger": 0.3})
			_each_ally(e, 12.0, func(u) -> void: _heal_on(u, e.c, true))
			f.lamp(e.p + Vector3(0, 2.0, 0), e.c[1], 3.5, 8.0, 0.6)
		_:
			return false
	return true
