extends "res://view/fx/fx_skills.gd"
## The effects of the new look for the heroes in MINE; every other hero keeps the design in fx_skills.gd.
## The rules, in this order:
##   1 the motion of the hero says what he does; the effect only says where and how hard
##   2 one big painted shape per skill, no thin circles and no props standing around
##   3 bright for a tenth of a second, gone in half a second; what stays on the ground is dark and low
##   4 the edge of the big shape is the real range, with a line in the colour of the team
##   5 how loud a skill is follows what it does to the match (LV, LEVEL): a heal never outshines a hit, an ultimate always does.
##     One piece per skill is "main": it carries the message. Everything else is decoration and is dimmed by fx3d.gd
##   6 when an ultimate strikes, what was there before steps back for half a second (fx3d.gd _soft)
##   sim/fx_levels.gd measures all of it. (5 and 6 after Riot's guide for the effects of League of Legends, 2017)
const MINE := ["aegis", "blade", "lumen", "frost", "ember", "tide", "anchor", "falcon", "echo", "rail", "drift", "seer", "breakwater", "cinderline", "harborlight", "bedrock", "downpour", "banner"]
const LV := {
	"basic": {"rank": 1, "e": 0.80, "a": 0.80},        # attacks
	"guard": {"rank": 2, "e": 0.66, "a": 0.60},        # heals, shields, what one does for oneself
	"field": {"rank": 2, "e": 0.66, "a": 0.62},        # what lies on the ground for seconds, and every announcement
	"strike": {"rank": 3, "e": 0.90, "a": 0.85},       # damage
	"change": {"rank": 4, "e": 1.00, "a": 0.90},       # stuns, roots: they decide a fight
	"ult": {"rank": 5, "e": 1.12, "a": 1.00}}
const LEVEL := {"aegis_w": "change", "aegis_q": "guard", "blade_w": "strike", "blade_q": "guard", "lumen_w": "guard", "lumen_q": "strike",
	"frost_w": "change", "frost_q": "guard", "ember_w": "strike", "ember_q": "strike", "tide_w": "guard", "tide_q": "field",
	"anchor_w": "change", "anchor_q": "strike", "falcon_w": "strike", "falcon_q": "change", "echo_w": "guard", "echo_q": "change",
	"rail_w": "change", "rail_q": "change", "drift_w": "strike", "drift_q": "change", "seer_w": "change", "seer_q": "guard",
	"breakwater_w": "guard", "breakwater_q": "change", "cinderline_w": "strike", "cinderline_q": "change", "harborlight_w": "guard", "harborlight_q": "strike",
	"bedrock_w": "change", "bedrock_q": "guard", "downpour_w": "strike", "downpour_q": "strike", "banner_w": "field", "banner_q": "change"}
const PEARL := ["ffffff", "e6e0ff", "a99be6", "5a4fa0"]
const EMBER := ["fff3d0", "ffb054", "f25a2a", "6b1f2c"]

func _init() -> void:
	_pal = {"_film": hexes(["f4f2ee", "cfcbc4", "9a968f", "5f5d5a"]), "aegis": hexes(["fffdf0", "8fd2ff", "2f78f0", "1c2b6b"]), "blade": hexes(["fff4ee", "ff5a68", "d01238", "3c0a22"]),
		"lumen": hexes(["fffbe0", "ffd049", "ff8f1c", "a35a1c"]), "frost": hexes(["ffffff", "b4f0ff", "3fa9f2", "1b3a86"]), "ember": hexes(["fff8d8", "ffb52e", "f4481a", "64131f"]), "tide": hexes(["f6fffc", "7df0e2", "1ba2c8", "0d3a74"]),
		"anchor": hexes(["fffbe8", "ffdc92", "c8893c", "26304e"]), "_deep": hexes(["f2fbff", "86c6f0", "2c62ae", "101c44"]), "falcon": hexes(["fffef4", "ffe88c", "eba21f", "1c4c50"]), "echo": hexes(["fff4ff", "ffa6f2", "b14cf2", "34187c"]),
		"rail": hexes(["ffffff", "a8dcff", "3f7bf5", "1a2468"]), "drift": hexes(["f4ffff", "7af4ff", "e04cf0", "2c1270"]), "_void": hexes(["ffe6ff", "e86cff", "6a2ad8", "140630"]), "seer": hexes(["fffbe6", "e2c4ff", "8a5cf0", "261a72"]),
		"breakwater": hexes(["f4feff", "8be4ff", "2a86d8", "152c62"]), "cinderline": hexes(["fff4c8", "ff9a3c", "e8283a", "4a0f2a"]), "harborlight": hexes(["fcfff0", "9af5c0", "1fae86", "0c4a4c"]), "bedrock": hexes(["fff6d8", "ffc860", "e2822a", "4a2a22"]), "_rock": hexes(["ffe9c8", "d8a46c", "96684a", "4c3430"]), "downpour": hexes(["ffffff", "8fe6ff", "2f8ef5", "17307e"]), "banner": hexes(["fff2f6", "ff8fb4", "ee2f70", "5a1038"]), "_lamp": hexes(["fffdee", "ffe48a", "f7a83c", "6e4418"]),
		"_ember": hexes(EMBER), "_gold": hexes(["fffbe6", "ffd86b", "f59a2c", "7a4420"])}

func _level(id: String, s: String) -> Dictionary:
	return LV["ult" if s == "r" else str(LEVEL.get(id + "_" + s, "strike"))] if id in MINE else {}

func play(h, s: String, ev: String, pos: Vector2, r: float, o: Dictionary) -> bool:
	f.lv = _level(str(h.hid), s)
	var done := super(h, s, ev, pos, r, o)
	f.lv = {}
	return done

func shot_move(s: Dictionary, d: float) -> void:
	f.lv = _level(str(s["h"].hid), str((s["sh"]["ctx"] as Dictionary).get("s", "w")))
	super(s, d)
	f.lv = {}

func shot_end(s: Dictionary) -> void:
	f.lv = _level(str(s["h"].hid), str((s["sh"]["ctx"] as Dictionary).get("s", "w")))
	super(s)
	f.lv = {}

func zone_new(h, z: Dictionary) -> Dictionary:
	f.lv = LV["field"] if str(h.hid) in MINE else {}
	var s := _zone(h, z)
	f.lv = {}
	return s

# ============================================================ shared
func _cast(e: Ev) -> void:
	if not e.id in MINE:
		super(e)
		return
	if e.s == "r":                       # the breath before an ultimate: light is drawn in
		_follow(f.sparks(e.a + Vector3(0, 0.7, 0), "needle", 18, 0.30, e.c, {"speed": -5.0, "r0": 1.7, "ring": 1.0, "up": 0.6, "grav": 0.0, "drag": 0.0, "size": 1.1}), e.h)

func _dust(p: Vector3, r: float, n := 13, size := 0.30) -> void:
	f.smoke(p, n, 0.75, pal("_film"), {"spread": r * 0.95, "hollow": 0.9, "size": size * 2.4, "up": 0.22, "dens": 0.42})

func _tap(p: Vector3, c: Array, size := 1.0, bits := "streak", n := 9) -> void:
	f.card("hit", p + Vector3(0, 0.75, 0), 1.9 * size, 0.16, c, {"from": 0.5, "grow": 0.05, "a0": f.rng.randf() * TAU, "halo": 1.0})
	f.sparks(p + Vector3(0, 0.7, 0), "needle", mini(n, 9), 0.30, c, {"speed": 6.0 * size, "up": 2.4, "size": 0.9})

func swing(h, d: Vector2, strong: bool) -> void:
	if not str(h.hid) in ["aegis", "blade", "frost", "anchor", "rail", "breakwater", "bedrock"]:
		super(h, d, strong)
		return
	var c := pal(str(h.hid))
	var fl: float = 1.0 if int(h.stats.get("atk_fired", 0)) % 2 == 0 else 0.0
	f.lv = LV["basic"]
	f.cut(P(h.position, 0.50), d.angle(), h.melee_reach() * 0.01, h.melee_arc(), 0.24 if not strong else 0.34, c, {"flip": fl, "e": 1.3 if not strong else 2.0, "body": 0.55, "halo": 0.2, "main": true})
	f.lv = {}

func bolt_end(p: Vector2, yaw: float, c: Array) -> void:
	f.lv = LV["basic"]
	f.card("hit", P(p, 0.72), 1.15, 0.13, c, {"from": 0.5, "grow": 0.04, "a0": yaw, "halo": 0.9})
	f.sparks(P(p, 0.72), "needle", 4, 0.22, c, {"speed": 3.6, "up": 1.2, "yaw": yaw + PI, "cone": 1.0, "size": 0.7})
	f.lv = {}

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
	var was: Dictionary = f.lv
	f.lv = LV["guard"]
	_follow(f.ground("sun", p, 1.15 if strong else 0.95, 0.95, c, {"spin": 0.9, "from": 0.2, "grow": 0.18, "hold": 0.4, "e": 1.4, "body": 0.5, "main": true}), u)
	_follow(f.wall(0, p, 0.55, 3.0 if strong else 2.2, 0.60, c, {"al0": 0.24}), u)
	_follow(f.sparks(p, "plus", 6 if strong else 4, 0.95, pal("_heal"), {"speed": 0.25, "up": 2.2, "grav": 0.0, "r0": 0.55, "face": 2.0, "stagger": 0.35, "size": 1.35}), u)
	_follow(f.sparks(p, "needle", 13, 0.8, c, {"speed": 0.2, "up": 3.6, "grav": 0.0, "r0": 0.6, "ring": 1.0, "stagger": 0.25, "size": 0.8}), u)
	f.lv = was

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
			var bow := f.cut(e.a, e.yaw, 1.05, 2.4, 0.36, e.c, {"wipe": 0.0, "hold": 0.75, "inner": 0.45, "e": 1.7, "body": 0.45, "rz": 0.25, "main": true})
			bow.tick = func(x: Fx.El, _d: float) -> void: x.n.position = P(u.position, 0.55) + dir(e.yaw) * 0.12
			f.smoke(e.a, 9, 0.60, pal("_film"), {"spread": 1.1, "size": 0.75, "up": 0.3, "yaw": e.yaw + PI, "cone": 0.9})
		"whit":
			var at := e.p + dir(e.h.face) * 0.45
			f.ground("blow", e.p, e.r * 1.05, 0.42, e.c, {"from": 0.35, "grow": 0.09, "hold": 0.10, "rot": f.rng.randf() * TAU, "e": 1.7, "main": true})
			f.decal(Fx.CRACK, e.p, e.r * 0.9, 0.9, e.c, {"grow": 0.08, "y": 0.035, "prio": -4, "pw": 1.2})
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
			_follow(f.card("crest", e.p + Vector3(0, 1.05, 0), 2.1, 0.62, e.c, {"from": 1.7, "grow": 0.13, "hold": 0.45, "e": 1.8, "body": 0.6, "main": true}), t)
			_follow(f.dome(0, e.p + Vector3(0, 0.1, 0), 1.0, 1.3, e.c, {"al0": 0.55, "tall": 1.55, "grow": 0.16}), t)
			_follow(f.ground("wave", e.p, 1.25, 0.45, e.c, {"from": 1.5, "grow": 0.18, "hold": 0.3, "e": 1.5, "body": 0.5}), t)
			_follow(f.sparks(e.p, "needle", 13, 0.7, e.c, {"speed": 0.2, "up": 3.4, "grav": 0.0, "r0": 0.75, "ring": 1.0, "stagger": 0.2, "size": 0.9}), t)
		"rhit":
			var hot := pal("_ember")
			f.ground("wave", e.p, e.r, 0.70, hot, {"from": 0.12, "grow": 0.30, "hold": 0.30, "e": 1.8, "rot": f.rng.randf() * TAU, "main": true})
			f.decal(Fx.CRACK, e.p, e.r * 0.45, 0.9, hot, {"grow": 0.10, "prio": -4, "y": 0.035})
			for i in 2:                    # the roar itself, seen from the front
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
			f.stroke(e.a + y - dir(e.yaw) * 0.3, e.b + y + dir(e.yaw) * 0.9, 1.25, 0.50, e.c, {"wipe": 0.22, "hold": 0.30, "e": 1.9, "main": true})
			f.ground("blow", e.b + dir(e.yaw) * 0.2, 0.9, 0.30, e.c, {"from": 0.4, "grow": 0.06, "hold": 0.1, "body": 0.4})
			f.smoke(e.a, 6, 0.55, pal("_film"), {"spread": 0.9, "size": 0.65, "up": 0.25, "yaw": e.yaw + PI, "cone": 0.7})
			f.sparks(e.a.lerp(e.b, 0.6) + Vector3(0, 0.8, 0), "petal", 13, 1.0, e.c, {"speed": 2.4, "up": 2.0, "grav": -2.4, "drag": 2.0, "r0": 1.4, "face": 0.0, "size": 1.0, "stagger": 0.1})
		"oath":
			_follow(f.card("moon", e.p + Vector3(0, 1.15, 0), 2.9, 0.75, e.c, {"from": 0.5, "grow": 0.16, "hold": 0.4, "e": 1.5, "body": 0.35, "main": true}), e.h)
			_follow(f.sparks(e.p, "petal", 13, 0.9, e.c, {"speed": 0.3, "up": 3.2, "grav": -0.5, "r0": 0.9, "ring": 1.0, "swirl": 5.0, "face": 0.0, "size": 1.0}), e.h)
		"execute":
			var a := f.rng.randf_range(-0.4, 0.4)
			f.card("cut", e.p + Vector3(0, 0.85, 0), 3.6, 0.34, e.c, {"tall": 0.42, "from": 0.8, "grow": 0.08, "wipe": 0.28, "hold": 0.3, "a0": -0.75 + a, "e": 2.3, "main": true})
			f.card("hit", e.p + Vector3(0, 0.85, 0), 3.2, 0.20, e.c, {"from": 0.4, "grow": 0.05, "a0": 0.4, "halo": 1.0, "delay": 0.05})
			f.sparks(e.p + y, "petal", 13, 0.8, e.c, {"speed": 4.5, "up": 3.5, "grav": -4.0, "drag": 1.6, "face": 0.0, "size": 1.1})
		"dance":
			var a2 := f.rng.randf() * TAU
			f.stroke(e.a + y, e.b + y + dir(e.yaw) * 0.4, 0.75, 0.28, e.c, {"wipe": 0.25, "hold": 0.25, "e": 1.6, "body": 0.6})
			f.cut(e.p + Vector3(0, 0.65, 0), a2, 1.75, 3.6, 0.30, e.c, {"rx": f.rng.randf_range(-0.35, 0.35), "rz": f.rng.randf_range(-0.35, 0.35), "inner": 0.62, "e": 1.7, "body": 0.42, "main": true})
			f.card("hit", e.p + y, 1.9, 0.14, e.c, {"from": 0.5, "grow": 0.04, "a0": a2, "halo": 0.9})
			f.sparks(e.p + y, "petal", 6, 0.7, e.c, {"speed": 3.0, "up": 2.4, "grav": -3.0, "drag": 1.6, "face": 0.0})
		"danceon":
			f.ground("moon", e.p, e.r, 1.55, e.c, {"spin": -2.6, "from": 0.3, "grow": 0.22, "hold": 0.62, "e": 0.95, "body": 0.45, "halo": 0.3, "y": 0.045})
			f.ground("wave", e.p, e.r, 0.45, e.c, {"from": 0.3, "grow": 0.2, "hold": 0.15, "e": 1.4, "body": 0.4})
			f.sparks(e.p, "petal", 26, 1.4, e.c, {"speed": 0.6, "up": 2.6, "grav": -1.0, "r0": e.r * 0.9, "swirl": 2.6, "face": 0.0, "size": 1.0, "stagger": 0.4})
			_line(e.p, e.r, e.side, 1.4)
		_:
			return false
	return true

func _zone(h, z: Dictionary) -> Dictionary:
	match "%s_%s_%s" % [str(h.hid), str((z["ctx"] as Dictionary).get("s", "r")), str(z["kind"])]:
		"ember_q_delay": return _ember_wait(h, z)
		"ember_r_delay":                 # the star falls as before; the ground under it already burns, the edge is the real one
			var s0 := super.zone_new(h, z)
			var q := P(z["pos"])
			var r0: float = float(z["r"]) * 0.01
			(s0["els"] as Array).append_array([f.ground("fire", q, r0, 1.0, pal("ember"), {"held": true, "spin": 0.9, "from": 0.10, "grow": float(z["dur"]), "e": 1.1, "body": 0.5, "halo": 0.35, "main": true}), _edge(q, r0, vw.side_col(h.team))])
			return s0
		"ember_r_zone":                  # what burns on: low, dark, slowly turning, so that everybody who stands in it stays in view
			var c1 := pal("ember")
			var q1 := P(z["pos"])
			var r1: float = float(z["r"]) * 0.01
			return {"z": z, "h": h, "tick": Callable(), "acc": 0.0, "els": [f.ground("fire", q1, r1, 1.0, c1, {"held": true, "spin": 0.5, "from": 0.6, "grow": 0.25, "e": 1.15, "body": 0.5, "halo": 0.3, "main": true}),
				f.wall(2, q1, r1 * 0.97, 0.50, 1.0, c1, {"held": true}), _edge(q1, r1, vw.side_col(h.team)),
				f.sparks(q1, "needle", 18, 1.1, c1, {"held": true, "loop": 1.0, "speed": 0.1, "up": 2.0, "grav": 0.0, "r0": r1 * 0.95, "size": 0.9})]}
		"tide_q_zone":
			return _tide_pool(h, z)
		"anchor_r_delay": return _anchor_wait(h, z)
		"falcon_q_delay": return _falcon_wait(h, z)
		"echo_r_zone": return _echo_stage(h, z)
		"rail_r_zone": return _rail_field(h, z)
		"breakwater_q_delay": return _breakwater_wait(h, z)
		"cinderline_q_delay": return _cinderline_wait(h, z)
		"bedrock_r_delay": return _bedrock_wait(h, z)
		"downpour_r_zone": return _downpour_rain(h, z)
		"banner_w_zone": return _banner_field(h, z)
	if str(h.hid) != "lumen" or str(z["kind"]) != "delay":
		return super.zone_new(h, z)
	# the judgement is announced: the sun draws itself on the ground, light trickles down, the edge closes
	var c := pal("lumen")
	var p := P(z["pos"])
	var r: float = float(z["r"]) * 0.01
	var s := {"z": z, "h": h, "els": [], "tick": Callable(), "acc": 0.0}
	var sun := f.ground("sun", p, r, 1.0, c, {"held": true, "spin": 0.35, "from": 0.2, "grow": float(z["dur"]) * 0.8, "e": 1.1, "body": 0.5, "halo": 0.3, "main": true})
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
				f.stroke(e.a + Vector3(0, 1.1, 0) + dir(e.yaw) * 0.4, e.b + Vector3(0, 0.9, 0), 0.55, 0.42, e.c, {"wipe": 0.30, "hold": 0.35, "e": 1.5, "body": 0.3, "main": true})
		"whit":
			_heal_on(e.tgt, e.c, true)
			f.sparks(e.p + Vector3(0, 1.6, 0), "feather", 6, 1.2, e.c, {"speed": 0.8, "up": 0.6, "grav": -1.4, "drag": 1.0, "r0": 0.5, "face": 0.0, "size": 1.0})
			f.lamp(e.p + Vector3(0, 1.5, 0), e.c[1], 2.0, 3.0, 0.5)
		"qhit":
			f.ground("sun", e.p, e.r, 0.85, e.c, {"spin": 0.35, "from": 0.55, "grow": 0.10, "hold": 0.30, "e": 1.55, "body": 0.55, "main": true})
			f.wall(0, e.p, e.r * 0.66, 5.5, 0.45, e.c, {"al0": 0.24, "grow": 0.05})
			f.wall(0, e.p, e.r * 0.22, 6.5, 0.34, e.c, {"al0": 0.62, "grow": 0.04})
			f.card("hit", e.p + Vector3(0, 0.5, 0), 2.8, 0.18, e.c, {"from": 0.4, "grow": 0.05, "halo": 1.0})
			f.sparks(e.p + Vector3(0, 0.2, 0), "needle", 18, 0.55, e.c, {"speed": 3.4, "up": 4.0, "size": 1.1})
			_line(e.p, e.r, e.side, 0.6)
			f.lamp(e.p + Vector3(0, 1.8, 0), e.c[1], 3.0, 5.0, 0.35)
		"rhit":
			_follow(f.card("wings", e.p + Vector3(0, 1.45, 0), 3.7, 1.10, e.c, {"from": 0.25, "grow": 0.20, "hold": 0.45, "e": 1.5, "body": 0.35, "prio": -1, "main": true}), e.h)
			_follow(f.ground("sun", e.p, 1.9, 1.0, e.c, {"spin": 0.5, "from": 0.2, "grow": 0.25, "hold": 0.5, "e": 1.3, "body": 0.6}), e.h)
			f.ground("wave", e.p, e.r, 0.85, e.c, {"from": 0.10, "grow": 0.55, "hold": 0.35, "e": 1.25, "body": 0.35, "halo": 0.4})
			f.sparks(e.p + Vector3(0, 2.6, 0), "feather", 13, 1.4, e.c, {"speed": 3.0, "up": 0.4, "grav": -1.4, "drag": 0.8, "r0": 1.0, "face": 0.0, "size": 1.3, "stagger": 0.3})
			_each_ally(e, 12.0, func(u) -> void: _heal_on(u, e.c, true))
			f.lamp(e.p + Vector3(0, 2.0, 0), e.c[1], 3.5, 8.0, 0.6)
		_:
			return false
	return true

func _edge(p: Vector3, r: float, side: Color) -> Fx.El:                       # the true edge of an area that stays
	return f.decal(Fx.GLOW, p, r, 1.0, [side, side, side, side], {"held": true, "side": side, "pw": 0.0})

# ============================================================ 霜铠: ice that shoots out of the ground, one crystal of frost under it
func _frost(e: Ev) -> bool:
	match e.s + e.ev:
		"wcast":
			var at := e.a + dir(e.yaw) * 0.9
			f.ground("flake", at, 0.95, 0.75, e.c, {"from": 0.3, "grow": 0.08, "hold": 0.3, "rot": f.rng.randf() * TAU, "e": 1.4, "body": 0.7})
			f.smoke(at, 6, 0.55, pal("_film"), {"spread": 0.9, "size": 0.6, "up": 0.2, "yaw": e.yaw, "cone": 0.9})
			f.sparks(at + Vector3(0, 0.2, 0), "shard", 9, 0.55, e.c, {"speed": 3.4, "up": 3.6, "lit": 1.0, "face": 0.0, "size": 1.0, "yaw": e.yaw, "cone": 1.0})
		"whit":
			f.ground("flake", e.p, 1.05, 1.1, e.c, {"from": 0.4, "grow": 0.08, "hold": 0.55, "rot": f.rng.randf() * TAU, "e": 1.5, "body": 0.8, "main": true})
			f.card("hit", e.p + Vector3(0, 0.8, 0), 2.6, 0.17, e.c, {"from": 0.4, "grow": 0.05, "halo": 1.0})
			f.sparks(e.p + Vector3(0, 0.6, 0), "shard", 13, 0.6, e.c, {"speed": 4.0, "up": 3.4, "lit": 1.0, "face": 0.0, "size": 1.2})
			if e.tgt != null:
				_follow(f.spikes(e.p, "ring", true, 9, 1.1, e.c, {"place": Vector2.ONE * 0.55, "size": 0.62, "lean": 0.05}), e.tgt)
			_line(e.p, 1.05, e.side, 0.4)
		"qhit":
			f.ground("flake", e.p, e.r, 0.7, e.c, {"from": 0.25, "grow": 0.16, "hold": 0.20, "rot": e.yaw, "e": 0.85, "body": 0.35, "halo": 0.2, "main": true})
			_follow(f.dome(0, e.p + Vector3(0, 0.1, 0), 1.05, 1.4, e.c, {"al0": 0.34, "tall": 1.55, "grow": 0.14}), e.h)
			_follow(f.spikes(e.p, "ring", true, 9, 1.0, e.c, {"place": Vector2.ONE * 0.95, "size": 0.75, "lean": 0.30}), e.h)
			_follow(f.sparks(e.p, "needle", 13, 0.7, e.c, {"speed": 0.2, "up": 3.4, "grav": 0.0, "r0": 0.8, "ring": 1.0, "stagger": 0.2, "size": 0.9}), e.h)
			_dust(e.p, e.r * 0.8, 13, 0.34)
			_line(e.p, e.r, e.side, 0.6)
		"rhit":
			f.ground("flake", e.p, e.r, 1.7, e.c, {"from": 0.12, "grow": 0.20, "hold": 0.40, "rot": e.yaw, "e": 1.25, "body": 0.55, "main": true})
			f.ground("wave", e.p, e.r, 0.45, e.c, {"from": 0.10, "grow": 0.20, "hold": 0.1, "e": 1.6, "body": 0.4, "rot": f.rng.randf() * TAU})
			f.spikes(e.p, "ring", true, 26, 1.0, e.c, {"place": Vector2.ONE * e.r * 0.93, "size": 0.66, "lean": 0.28, "wave": 0.06, "delay": 0.16})
			f.card("hit", e.p + dir(e.h.face) * 0.7 + Vector3(0, 0.4, 0), 4.6, 0.20, e.c, {"from": 0.4, "grow": 0.05, "halo": 1.0, "e": 2.2})
			f.sparks(e.p + Vector3(0, 0.4, 0), "shard", 26, 0.85, e.c, {"speed": 6.5, "up": 4.6, "lit": 1.0, "face": 0.0, "size": 1.5})
			_dust(e.p, e.r * 0.9, 13, 0.34)
			_line(e.p, e.r, e.side, 0.9)
			f.lamp(e.p + Vector3(0, 1.5, 0), e.c[1], 3.5, 7.0, 0.4)
		_:
			return false
	return true

func shot_new(h, sh: Dictionary) -> Dictionary:
	f.lv = _level(str(h.hid), str((sh["ctx"] as Dictionary).get("s", "w")))
	var s := super(h, sh)
	var id: String = str(h.hid) + "_" + str((sh["ctx"] as Dictionary).get("s", "w"))
	if id == "frost_w":                  # no flying lance: the ice itself runs along the ground, white at its head
		f.drop(s["head"])
		s["head"] = f.card("hit", P(sh["pos"], 0.35), 1.7, 1.0, s["c"], {"held": true, "from": 0.6, "grow": 0.05, "halo": 1.0, "e": 1.7})
	elif id == "ember_w":                # a whirling ball of fire, larger the longer it was held
		f.drop(s["head"])
		var big: float = (1.3 + 0.8 * float(s["chg"])) * maxf(0.8, float(s["wide"]))
		s["head"] = f.card("fire", P(sh["pos"], 0.75), big, 1.0, s["c"], {"held": true, "from": 0.5, "grow": 0.08, "spin": 14.0, "e": 1.8, "body": 0.9, "halo": 1.0, "main": true})
	elif id == "anchor_w":               # his own anchor on its chain
		(s["head"] as Fx.El).n.scale *= 1.25
	elif id == "falcon_w" or id == "falcon_r":        # one white line; the ultimate is a bird of light
		var cf: Dictionary = (s["cfg"] as Dictionary).duplicate()
		for k in ["mark", "bits", "rings"]:
			cf.erase(k)
		s["cfg"] = cf
		if id == "falcon_r":
			f.drop(s["head"])
			cf["head"] = "paint"
			s["head"] = f.ground("hawk", P(sh["pos"], 0.75), 1.45, 1.0, s["c"], {"held": true, "from": 0.35, "grow": 0.10, "rot": -float(s["yaw"]), "e": 2.0, "body": 0.8, "halo": 0.8, "y": 0.75, "prio": 3, "main": true})
	elif id == "seer_w":                 # a star on a thread
		f.drop(s["head"])
		var c3: Dictionary = (s["cfg"] as Dictionary).duplicate()
		for k in ["bits", "spin"]:
			c3.erase(k)
		s["cfg"] = c3
		s["head"] = f.card("hit", P(sh["pos"], 0.75), 1.9, 1.0, s["c"], {"held": true, "from": 0.4, "grow": 0.06, "halo": 1.0, "e": 1.8, "spin": 5.0})
	elif id == "bedrock_w":              # the rift is drawn once by the cast; only stones and dust run along with the head
		var cb: Dictionary = (s["cfg"] as Dictionary).duplicate()
		cb.erase("mark")
		s["cfg"] = cb
	elif id == "banner_q":               # the call of the bugle: bows of gold, as wide as they reach
		f.drop(s["head"])
		var ch: Dictionary = (s["cfg"] as Dictionary).duplicate()
		for k in ["bits", "rings"]:
			ch.erase(k)
		s["cfg"] = ch
		s["head"] = f.ground("chord", P(sh["pos"], 0.7), maxf(1.0, float(s["wide"]) * 1.1), 1.0, pal("_gold"), {"held": true, "from": 0.4, "grow": 0.16, "rot": -float(s["yaw"]), "e": 2.0, "body": 0.8, "halo": 0.7, "y": 0.7, "prio": 3, "main": true})
	elif id == "echo_q":                 # three bows of sound, as wide as they reach
		f.drop(s["head"])
		var c2: Dictionary = (s["cfg"] as Dictionary).duplicate()
		c2.erase("bits")
		s["cfg"] = c2
		s["head"] = f.ground("chord", P(sh["pos"], 0.6), maxf(0.95, float(s["wide"]) * 1.05), 1.0, s["c"], {"held": true, "from": 0.4, "grow": 0.18, "rot": -float(s["yaw"]), "e": 1.9, "body": 0.8, "halo": 0.6, "y": 0.6, "prio": 3, "main": true})
	f.lv = {}
	return s

# ============================================================ 重锚: brass, iron, and the deep sea that opens under his ultimate
func _anchor(e: Ev) -> bool:
	match e.s + e.ev:
		"wcast":
			f.smoke(e.a, 6, 0.55, pal("_film"), {"spread": 0.8, "size": 0.6, "up": 0.25, "yaw": e.yaw + PI, "cone": 0.9})
			f.cut(e.a + Vector3(0, 0.75, 0), e.yaw, 1.5, 2.6, 0.26, e.c, {"inner": 0.55, "e": 1.4, "body": 0.35, "rz": 0.2})
		"whit":
			f.card("hit", e.p + Vector3(0, 0.8, 0), 3.0, 0.17, e.c, {"from": 0.4, "grow": 0.05, "halo": 1.0})
			f.ground("blow", e.p, 0.95, 0.34, e.c, {"from": 0.4, "grow": 0.07, "hold": 0.12, "rot": f.rng.randf() * TAU, "e": 1.5, "body": 0.6, "main": true})
			f.sparks(e.p + Vector3(0, 0.7, 0), "needle", 13, 0.45, e.c, {"speed": 5.0, "up": 3.0, "size": 1.0})
			_chain_back(e)
		"qhit":
			f.ground("blow", e.p, e.r, 0.50, e.c, {"from": 0.30, "grow": 0.10, "hold": 0.12, "rot": f.rng.randf() * TAU, "e": 1.6, "body": 0.75, "main": true})
			f.decal(Fx.CRACK, e.p, e.r * 0.92, 1.0, e.c, {"grow": 0.09, "y": 0.035, "prio": -4, "pw": 1.2})
			f.card("hit", e.p + dir(e.h.face) * 0.5 + Vector3(0, 0.35, 0), 3.0, 0.16, e.c, {"from": 0.4, "grow": 0.05, "halo": 1.0})
			_dust(e.p, e.r, 18, 0.40)
			f.sparks(e.p + Vector3(0, 0.2, 0), "stone", 18, 0.75, [pal("_film")[1], pal("_film")[2], pal("_film")[3], pal("_film")[3]], {"speed": 2.0 + e.r, "up": 6.0, "grav": -15.0, "lit": 1.0, "face": 0.0, "size": 1.1})
			_line(e.p, e.r, e.side, 0.5)
			f.lamp(e.p + Vector3(0, 1.3, 0), e.c[1], 3.0, 4.5, 0.25)
		"rhit":
			var w := pal("_deep")
			f.ground("swirl", e.p, e.r, 0.85, w, {"spin": 4.5, "from": 0.75, "grow": 0.10, "hold": 0.30, "e": 1.15, "body": 0.70, "main": true})
			f.ground("wave", e.p, e.r, 0.50, w, {"from": 1.15, "grow": 0.30, "hold": 0.15, "e": 1.5, "body": 0.4, "rot": f.rng.randf() * TAU})
			f.card("splash", e.p + Vector3(0, 1.2, 0), 3.8, 0.55, w, {"from": 0.35, "grow": 0.10, "hold": 0.20, "e": 1.5, "body": 0.5, "prio": -1})
			f.card("hit", e.p + Vector3(0, 0.5, 0), 4.6, 0.20, w, {"from": 0.4, "grow": 0.05, "halo": 1.0, "e": 2.2})
			f.sparks(e.p + Vector3(0, 0.3, 0), "drop", 26, 0.85, w, {"speed": 5.0, "up": 8.0, "grav": -15.0, "size": 1.6})
			f.decal(Fx.CRACK, e.p, e.r * 0.5, 1.1, w, {"grow": 0.08, "y": 0.035, "prio": -4})
			_line(e.p, e.r, e.side, 0.8)
			f.lamp(e.p + Vector3(0, 1.6, 0), w[1], 3.5, 6.0, 0.4)
		_:
			return false
	return true

func _anchor_wait(h, z: Dictionary) -> Dictionary:           # the sea opens; the great anchor falls into the middle of it
	var w := pal("_deep")
	var p := P(z["pos"])
	var r: float = float(z["r"]) * 0.01
	var dur: float = float(z["dur"])
	var s := {"z": z, "h": h, "els": [], "acc": 0.0}
	var an := f.prop("anchor", Pr.anchor, p + Vector3(0, 9, 0), 1.0, {"held": true, "size": 1.7, "rot": 0.5})
	s["els"] = [f.ground("swirl", p, r, 1.0, w, {"held": true, "spin": 2.6, "from": 0.15, "grow": dur, "e": 1.0, "body": 0.7, "halo": 0.3, "main": true}), _edge(p, r, vw.side_col(h.team)),
		f.sparks(p + Vector3(0, 0.15, 0), "drop", 18, 0.45, w, {"held": true, "loop": 1.0, "speed": -4.0, "up": 0.9, "grav": -1.0, "drag": 0.0, "r0": r, "ring": 1.0, "swirl": 2.4, "size": 1.1})]
	s["tick"] = func(_d: float) -> void:
		var k: float = clampf(float(z["t"]) / dur, 0.0, 1.0)
		an.n.position = p + Vector3(0, 9.0 * (1.0 - pow(k, 3.0)) - 0.2, 0)
	s["end"] = func(ok: bool) -> void:
		if not ok:
			f.drop(an)
			return
		an.held = false
		an.life = an.t + 0.75
		an.n.position = p + Vector3(0, -0.2, 0)
		an.n.rotation = Vector3(0.16, 0.5, 0.12)
		an.tick = func(x: Fx.El, _d: float) -> void: x.n.position.y = -0.2 - 3.2 * smoothstep(x.life - 0.45, x.life, x.t)
	return s

# ============================================================ 鹰隼: one straight line of light, and feathers where it ends
func _falcon(e: Ev) -> bool:
	var y := Vector3(0, 0.78, 0)
	match e.s + e.ev:
		"wcast":
			var m := e.a + dir(e.yaw) * 1.15 + y
			f.card("hit", m, 1.6 + 1.7 * e.chg, 0.13, e.c, {"from": 0.4, "grow": 0.03, "halo": 1.0, "a0": -e.yaw, "e": 2.0})
			f.stroke(m - dir(e.yaw) * 0.2, m + dir(e.yaw) * (2.2 + 3.0 * e.chg), 0.42 + 0.35 * e.chg, 0.26, e.c, {"wipe": 0.12, "hold": 0.15, "e": 1.8, "body": 0.5, "main": true})
			f.smoke(e.a + dir(e.yaw) * 0.9, 6, 0.45, pal("_film"), {"spread": 0.8 + e.chg, "size": 0.5, "up": 0.2, "yaw": e.yaw, "cone": 0.4, "dens": 0.4})
		"whit":
			f.card("hit", e.p + y, 2.2, 0.15, e.c, {"from": 0.4, "grow": 0.04, "halo": 1.0, "a0": e.yaw})
			f.stroke(e.p + y - dir(e.yaw) * 0.5, e.p + y + dir(e.yaw) * 1.5, 0.55, 0.26, e.c, {"wipe": 0.15, "hold": 0.2, "e": 1.7, "body": 0.5, "main": true})
			f.sparks(e.p + y, "feather", 6, 0.9, e.c, {"speed": 2.4, "up": 2.0, "grav": -2.0, "drag": 2.0, "face": 0.0, "size": 1.1, "yaw": e.yaw, "cone": 1.2})
			f.sparks(e.p + y, "needle", 9, 0.35, e.c, {"speed": 6.0, "up": 1.4, "size": 1.0, "yaw": e.yaw, "cone": 0.7})
		"qhit":
			f.ground("blow", e.p, e.r, 0.48, e.c, {"from": 0.25, "grow": 0.08, "hold": 0.14, "rot": f.rng.randf() * TAU, "e": 1.8, "body": 0.7, "main": true})
			f.card("hit", e.p + Vector3(0, 0.6, 0), 4.0, 0.18, e.c, {"from": 0.35, "grow": 0.05, "halo": 1.0, "e": 2.2})
			f.ground("wave", e.p, e.r, 0.40, e.c, {"from": 0.2, "grow": 0.18, "hold": 0.1, "e": 1.4, "body": 0.35, "rot": f.rng.randf() * TAU})
			f.decal(Fx.SCORCH, e.p, e.r * 0.85, 0.9, e.c, {"grow": 0.10, "y": 0.035, "prio": -4})
			f.smoke(e.p, 9, 0.7, pal("_film"), {"spread": e.r * 0.9, "hollow": 0.85, "size": 0.75, "up": 0.4, "dens": 0.45})
			f.sparks(e.p + Vector3(0, 0.3, 0), "needle", 18, 0.45, e.c, {"speed": 8.0, "up": 2.0, "size": 1.3})
			_line(e.p, e.r, e.side, 0.5)
			f.lamp(e.p + Vector3(0, 1.3, 0), e.c[1], 3.5, 4.5, 0.22)
		"rcast":
			var m2 := e.a + dir(e.yaw) * 1.25 + y
			f.card("hit", m2, 4.4, 0.18, e.c, {"from": 0.4, "grow": 0.04, "halo": 1.0, "e": 2.4, "a0": -e.yaw})
			f.stroke(m2 - dir(e.yaw) * 0.3, m2 + dir(e.yaw) * 13.0, 1.15, 0.50, e.c, {"wipe": 0.30, "hold": 0.30, "e": 1.8, "body": 0.45, "main": true})
			_follow(f.card("wings", e.a + Vector3(0, 1.35, 0), 3.4, 0.60, e.c, {"from": 0.3, "grow": 0.10, "hold": 0.3, "e": 1.5, "body": 0.4, "prio": -1}), e.h)
			f.sparks(m2, "feather", 18, 1.1, e.c, {"speed": 4.5, "up": 2.4, "grav": -1.8, "drag": 2.2, "face": 0.0, "size": 1.4})
			_dust(e.a, 1.5, 13, 0.34)
			f.lamp(m2 + Vector3(0, 0.6, 0), e.c[1], 4.0, 5.0, 0.3)
		"rhit":
			f.card("hit", e.p + y, 4.2, 0.20, e.c, {"from": 0.4, "grow": 0.05, "halo": 1.0, "e": 2.2, "a0": e.yaw})
			f.ground("blow", e.p, 1.4, 0.45, e.c, {"from": 0.35, "grow": 0.07, "hold": 0.12, "rot": f.rng.randf() * TAU, "e": 1.7, "body": 0.6, "main": true})
			f.sparks(e.p + y, "feather", 13, 1.1, e.c, {"speed": 3.6, "up": 3.2, "grav": -2.0, "drag": 1.8, "face": 0.0, "size": 1.4})
			f.sparks(e.p + y, "needle", 18, 0.5, e.c, {"speed": 7.5, "up": 2.6, "size": 1.3, "yaw": e.yaw, "cone": 1.0})
		_:
			return false
	return true

func _falcon_wait(h, z: Dictionary) -> Dictionary:
	var c := pal("falcon")
	var p := P(z["pos"])
	var r: float = float(z["r"]) * 0.01
	var dur: float = float(z["dur"])
	var a0 := P(h.position, 1.1)
	var g := f.flash(Fx.ORB, a0, 0.55, 1.0, c, {"held": true})
	g.tick = func(x: Fx.El, _d: float) -> void:
		var k: float = clampf(float(z["t"]) / dur, 0.0, 1.0)
		x.n.position = a0.lerp(p + Vector3(0, 0.15, 0), k) + Vector3(0, 5.2 * k * (1.0 - k), 0)
	return {"z": z, "h": h, "tick": Callable(), "acc": 0.0, "els": [g, f.ground("blow", p, r, 1.0, c, {"held": true, "spin": 1.4, "from": 0.15, "grow": dur, "e": 0.9, "body": 0.35, "halo": 0.25, "main": true}), _edge(p, r, vw.side_col(h.team))]}

# ============================================================ 回响: sound you can see
func _echo(e: Ev) -> bool:
	match e.s + e.ev:
		"wcast":
			if e.tgt != null and e.tgt != e.h:
				f.stroke(e.a + Vector3(0, 1.1, 0) + dir(e.yaw) * 0.4, e.b + Vector3(0, 0.8, 0), 0.58, 0.42, e.c, {"wipe": 0.30, "hold": 0.35, "e": 1.4, "body": 0.4, "main": true})
		"whit":
			if e.tgt == null or not is_instance_valid(e.tgt):
				return true
			var t = e.tgt
			_follow(f.ground("sound", e.p, 1.20, 0.95, e.c, {"spin": 1.1, "from": 0.3, "grow": 0.14, "hold": 0.4, "e": 1.4, "body": 0.6, "main": true}), t)
			_follow(f.dome(0, e.p + Vector3(0, 0.1, 0), 1.0, 1.2, e.c, {"al0": 0.48, "tall": 1.55, "grow": 0.14}), t)
			_follow(f.sparks(e.p + Vector3(0, 0.3, 0), "note", 6, 1.0, e.c, {"speed": 0.4, "up": 2.2, "grav": 0.0, "r0": 0.7, "face": 2.0, "stagger": 0.35, "size": 1.5, "swirl": 1.0}), t)
		"qcast":
			f.card("hit", e.a + dir(e.yaw) * 0.7 + Vector3(0, 0.9, 0), 2.2, 0.15, e.c, {"from": 0.4, "grow": 0.04, "halo": 1.0})
			f.smoke(e.a + dir(e.yaw) * 0.5, 6, 0.5, pal("_film"), {"spread": 1.0, "size": 0.55, "up": 0.2, "yaw": e.yaw, "cone": 0.6, "dens": 0.4})
		"qhit":
			f.card("hit", e.p + Vector3(0, 0.8, 0), 2.3, 0.15, e.c, {"from": 0.4, "grow": 0.04, "halo": 1.0})
			f.ground("sound", e.p, 1.35, 0.60, e.c, {"spin": -2.0, "from": 0.4, "grow": 0.10, "hold": 0.25, "e": 1.6, "body": 0.7, "main": true})
			f.sparks(e.p + Vector3(0, 0.8, 0), "note", 6, 0.8, e.c, {"speed": 2.4, "up": 2.4, "grav": -2.0, "face": 2.0, "size": 1.4})
		"rhit":
			f.ground("wave", e.p, e.r, 0.60, e.c, {"from": 0.10, "grow": 0.26, "hold": 0.2, "e": 1.6, "body": 0.45, "rot": f.rng.randf() * TAU, "main": true})
			f.card("hit", e.p + Vector3(0, 0.7, 0), 4.6, 0.20, e.c, {"from": 0.4, "grow": 0.05, "halo": 1.0, "e": 2.2})
			f.sparks(e.p + Vector3(0, 0.3, 0), "note", 18, 1.1, e.c, {"speed": 5.0, "up": 4.0, "grav": -4.0, "face": 2.0, "size": 1.8})
			f.lamp(e.p + Vector3(0, 1.6, 0), e.c[1], 3.0, 6.0, 0.4)
		_:
			return false
	return true

func _echo_stage(h, z: Dictionary) -> Dictionary:           # the last song: the floor is a spectrum, one ring runs out on every beat
	var c := pal("echo")
	var p := P(z["pos"])
	var r: float = float(z["r"]) * 0.01
	var s := {"z": z, "h": h, "acc": 0.4, "els": [f.ground("sound", p, r, 1.0, c, {"held": true, "spin": 0.35, "from": 0.2, "grow": 0.25, "e": 1.15, "body": 0.6, "halo": 0.3, "main": true}), _edge(p, r, vw.side_col(h.team)),
		f.sparks(p + Vector3(0, 0.1, 0), "note", 13, 1.5, c, {"held": true, "loop": 1.0, "speed": 0.2, "up": 1.5, "grav": 0.0, "r0": r * 0.9, "face": 2.0, "size": 1.5})]}
	s["tick"] = func(d: float) -> void:
		s["acc"] = float(s["acc"]) + d
		if float(s["acc"]) > 1.0:
			s["acc"] = 0.0
			f.lv = LV["field"]
			f.ground("wave", p, r, 0.60, c, {"from": 0.15, "grow": 0.45, "hold": 0.2, "e": 1.1, "body": 0.3, "rot": f.rng.randf() * TAU})
			f.lv = {}
	return s

# ============================================================ 磁轨: lightning, and iron that lies along the lines of a field
func _rail(e: Ev) -> bool:
	match e.s + e.ev:
		"wdash":
			var u = e.h
			f.stroke(e.a + Vector3(0, 0.6, 0) - dir(e.yaw) * 0.3, e.b + Vector3(0, 0.6, 0), 1.15, 0.45, e.c, {"wipe": 0.30, "hold": 0.30, "e": 1.5, "body": 0.45, "main": true})
			var bow := f.cut(e.a, e.yaw, 1.0, 2.2, 0.32, e.c, {"wipe": 0.0, "hold": 0.75, "inner": 0.40, "e": 1.7, "body": 0.4})
			bow.tick = func(x: Fx.El, _d: float) -> void: x.n.position = P(u.position, 0.55) + dir(e.yaw) * 0.15
			f.smoke(e.a, 9, 0.60, pal("_film"), {"spread": 1.1, "size": 0.75, "up": 0.3, "yaw": e.yaw + PI, "cone": 0.9})
		"whit":
			f.ground("zap", e.p, e.r * 1.15, 0.40, e.c, {"from": 0.35, "grow": 0.07, "hold": 0.15, "rot": f.rng.randf() * TAU, "e": 1.9, "main": true})
			f.card("hit", e.p + dir(e.h.face) * 0.4 + Vector3(0, 0.8, 0), 3.4, 0.17, e.c, {"from": 0.4, "grow": 0.05, "halo": 1.0})
			f.decal(Fx.SCORCH, e.p, e.r * 0.8, 0.8, e.c, {"grow": 0.08, "y": 0.035, "prio": -4})
			_dust(e.p, e.r, 13, 0.34)
			f.sparks(e.p + Vector3(0, 0.6, 0), "needle", 13, 0.45, e.c, {"speed": 6.0, "up": 3.5, "size": 1.1})
			_line(e.p, e.r, e.side, 0.4)
			f.lamp(e.p + Vector3(0, 1.2, 0), e.c[1], 3.5, 4.0, 0.25)
		"qhit":
			f.ground("field", e.p, e.r, 0.70, e.c, {"from": 1.12, "grow": 0.22, "hold": 0.25, "rot": e.yaw + PI / 2, "e": 1.6, "body": 0.6, "main": true})
			f.ground("zap", e.p, e.r * 0.60, 0.34, e.c, {"from": 0.8, "grow": 0.10, "hold": 0.1, "rot": f.rng.randf() * TAU, "e": 1.6, "body": 0.4})
			f.sparks(e.p + Vector3(0, 0.3, 0), "needle", 26, 0.42, e.c, {"speed": -7.0, "up": 0.6, "grav": 0.0, "drag": 0.0, "r0": e.r, "ring": 1.0, "size": 1.5})
			_follow(f.card("hit", e.p + Vector3(0, 0.9, 0), 2.6, 0.18, e.c, {"from": 0.4, "grow": 0.05, "halo": 1.0, "delay": 0.16}), e.h)
			_line(e.p, e.r, e.side, 0.5)
		"rhit":
			f.ground("wave", e.p, e.r, 0.45, e.c, {"from": 0.12, "grow": 0.22, "hold": 0.12, "e": 1.7, "body": 0.4, "rot": f.rng.randf() * TAU})
			f.ground("zap", e.p, e.r * 0.95, 0.42, e.c, {"from": 0.3, "grow": 0.10, "hold": 0.12, "rot": f.rng.randf() * TAU, "e": 1.8, "body": 0.6, "main": true})
			f.card("hit", e.p + Vector3(0, 0.9, 0), 4.6, 0.20, e.c, {"from": 0.4, "grow": 0.05, "halo": 1.0, "e": 2.2})
			_dust(e.p, e.r * 0.8, 13, 0.36)
			f.lamp(e.p + Vector3(0, 1.5, 0), e.c[1], 3.5, 6.0, 0.35)
			var was: Dictionary = f.lv
			f.lv = LV["guard"]
			_each_ally(e, 6.0, func(u) -> void:
				var q := P(u.position)
				_follow(f.dome(0, q + Vector3(0, 0.1, 0), 1.0, 1.0, e.c, {"al0": 0.50, "tall": 1.55, "grow": 0.14, "main": true}), u)
				_follow(f.sparks(q, "needle", 9, 0.6, e.c, {"speed": 0.2, "up": 3.4, "grav": 0.0, "r0": 0.75, "ring": 1.0, "stagger": 0.2, "size": 0.9}), u))
			f.lv = was
		_:
			return false
	return true

func _rail_field(h, z: Dictionary) -> Dictionary:           # goes with him (zone_move): filings that turn with the field, an arc now and then
	var c := pal("rail")
	var p := P(z["pos"])
	var r: float = float(z["r"]) * 0.01
	var s := {"z": z, "h": h, "acc": 0.0, "els": [f.ground("field", p, r, 1.0, c, {"held": true, "spin": 0.9, "from": 0.2, "grow": 0.22, "e": 0.95, "body": 0.45, "halo": 0.25, "main": true}), _edge(p, r, vw.side_col(h.team)),
		f.sparks(p + Vector3(0, 0.1, 0), "needle", 13, 0.9, c, {"held": true, "loop": 1.0, "speed": 0.2, "up": 2.2, "grav": 0.0, "r0": r * 0.95, "ring": 1.0, "swirl": 1.6, "size": 0.9})]}
	s["tick"] = func(d: float) -> void:
		s["acc"] = float(s["acc"]) + d
		if float(s["acc"]) > 0.5:            # one arc on every beat of the damage
			s["acc"] = 0.0
			f.lv = LV["field"]
			f.ground("zap", P(z["pos"]), r * 0.92, 0.26, c, {"from": 0.7, "grow": 0.06, "hold": 0.1, "rot": f.rng.randf() * TAU, "e": 1.4, "body": 0.35})
			f.lv = {}
	return s

# ============================================================ 漂移者: a beam, a jump cut, a hole in the floor
func _drift(e: Ev) -> bool:
	var v := pal("_void")
	match e.ev:
		"beam":
			var y := Vector3(0, 0.75, 0)
			var o := e.a + dir(e.yaw) * 0.85 + y
			var w := 0.80 + 0.70 * e.chg
			f.stroke(o, e.b + y, w, 0.42, e.c, {"wipe": 0.16, "hold": 0.30, "e": 1.9, "body": 0.6, "main": true})
			f.ribbon(Fx.BEAM, o, e.b + y, w * 0.30, 0.20, e.c)
			f.card("hit", o, 1.9 + 1.7 * e.chg, 0.15, e.c, {"from": 0.4, "grow": 0.04, "halo": 1.0, "a0": -e.yaw})
			f.card("hit", e.b + y, 1.5, 0.14, v, {"from": 0.4, "grow": 0.04, "halo": 0.8})
			f.smoke(e.a + dir(e.yaw) * 0.7, 6, 0.45, pal("_film"), {"spread": 0.7, "size": 0.5, "up": 0.2, "yaw": e.yaw, "cone": 0.5, "dens": 0.4})
		"blink":                             # he is not there any more; a streak shows where he went
			f.stroke(e.a + Vector3(0, 0.7, 0), e.b + Vector3(0, 0.7, 0), 0.95, 0.34, v, {"wipe": 0.30, "hold": 0.2, "e": 1.6, "body": 0.45})
			f.ground("hole", e.a, 0.95, 0.42, v, {"from": 1.2, "grow": 0.20, "hold": 0.1, "spin": -9.0, "e": 1.5, "body": 0.7})
			f.sparks(e.a + Vector3(0, 0.3, 0), "hex", 9, 0.5, v, {"speed": 1.0, "up": 3.5, "grav": 0.0, "face": 0.0, "size": 1.0})
		"nova":
			f.ground("zap", e.p, e.r, 0.44, e.c, {"from": 0.30, "grow": 0.08, "hold": 0.14, "rot": f.rng.randf() * TAU, "e": 1.9, "main": true})
			f.ground("wave", e.p, e.r, 0.42, v, {"from": 0.2, "grow": 0.18, "hold": 0.1, "e": 1.4, "body": 0.35, "rot": f.rng.randf() * TAU})
			f.card("hit", e.p + Vector3(0, 0.7, 0), 3.4, 0.16, e.c, {"from": 0.4, "grow": 0.05, "halo": 1.0})
			_dust(e.p, e.r, 13, 0.32)
			_line(e.p, e.r, e.side, 0.45)
			f.lamp(e.p + Vector3(0, 1.2, 0), e.c[1], 3.5, 4.5, 0.25)
		"open":
			f.sparks(e.p + Vector3(0, 0.3, 0), "needle", 26, 0.5, v, {"speed": -6.5, "up": 0.8, "grav": 0.0, "drag": 0.0, "r0": e.r, "ring": 1.0, "size": 1.5, "swirl": 2.0})
		"collapse":
			f.ground("blow", e.p, e.r * 1.05, 0.55, v, {"from": 0.12, "grow": 0.10, "hold": 0.15, "rot": f.rng.randf() * TAU, "e": 1.8, "body": 0.7, "main": true})
			f.ground("wave", e.p, e.r, 0.55, e.c, {"from": 0.10, "grow": 0.22, "hold": 0.12, "e": 1.7, "body": 0.45, "rot": f.rng.randf() * TAU})
			f.card("hit", e.p + Vector3(0, 0.8, 0), 5.4, 0.22, e.c, {"from": 0.35, "grow": 0.05, "halo": 1.0, "e": 2.4})
			f.decal(Fx.CRACK, e.p, e.r * 0.7, 1.0, v, {"grow": 0.08, "y": 0.035, "prio": -4})
			_dust(e.p, e.r * 0.9, 18, 0.40)
			f.sparks(e.p + Vector3(0, 0.6, 0), "hex", 18, 0.8, v, {"speed": 7.0, "up": 5.0, "face": 0.0, "size": 1.2})
			_line(e.p, e.r, e.side, 0.6)
			f.lamp(e.p + Vector3(0, 1.6, 0), v[1], 4.5, 7.0, 0.4)
		"feed":
			pass
		_:
			return false
	return true

func hole_new(h, sg: Dictionary) -> Dictionary:
	var v := pal("_void")
	var p := P(sg["pos"])
	var r: float = float(sg["r"]) * 0.01
	f.lv = LV["ult"]
	var s := {"z": sg, "h": h, "acc": 0.0, "els": [
		f.ground("hole", p, r, 1.0, v, {"held": true, "spin": 4.2, "from": 0.15, "grow": 0.35, "e": 1.55, "body": 0.80, "halo": 0.5, "main": true}),
		f.decal(Fx.GLOW, p, r * 1.0, 1.0, [v[3], Color("180630"), v[3], v[3]], {"held": true, "pw": 0.8, "prio": -4}),
		f.dome(5, p + Vector3(0, 0.55, 0), 0.42, 1.0, [v[0], Color("ff9cff"), Color("0a0016"), v[3]], {"held": true}), _edge(p, r, vw.side_col(h.team)),
		f.sparks(p + Vector3(0, 0.25, 0), "needle", 26, 0.7, v, {"held": true, "loop": 1.0, "speed": -3.6, "up": 0.4, "grav": 0.0, "drag": 0.0, "r0": r, "ring": 1.0, "swirl": 3.0, "size": 1.2})], "tick": Callable()}
	f.lv = {}
	return s

# ============================================================ 星语: a chart of the stars
func _seer(e: Ev) -> bool:
	match e.s + e.ev:
		"wcast":
			f.card("hit", e.a + dir(e.yaw) * 0.7 + Vector3(0, 0.9, 0), 1.9, 0.15, e.c, {"from": 0.4, "grow": 0.04, "halo": 1.0})
		"whit":                              # the constellation closes round the feet and holds as long as the root
			f.card("hit", e.p + Vector3(0, 0.8, 0), 2.7, 0.17, e.c, {"from": 0.4, "grow": 0.05, "halo": 1.0})
			var ch := f.ground("astral", e.p, 1.15, 1.7, e.c, {"spin": 0.9, "from": 1.6, "grow": 0.14, "hold": 0.72, "e": 2.3, "body": 1.0, "halo": 0.9, "main": true})
			f.sparks(e.p + Vector3(0, 0.6, 0), "star", 9, 0.7, e.c, {"speed": 3.2, "up": 3.0, "grav": -3.0, "face": 2.0, "size": 1.2})
			if e.tgt != null:
				_follow(ch, e.tgt)
		"qhit":
			if e.tgt == null or not is_instance_valid(e.tgt):
				return true
			var t = e.tgt
			_follow(f.ground("astral", e.p, 1.20, 0.95, e.c, {"spin": 1.4, "from": 0.3, "grow": 0.14, "hold": 0.4, "e": 2.0, "body": 0.9, "halo": 0.8, "main": true}), t)
			_follow(f.dome(0, e.p + Vector3(0, 0.1, 0), 1.0, 1.3, e.c, {"al0": 0.50, "tall": 1.55, "grow": 0.14}), t)
			_follow(f.sparks(e.p, "star", 9, 1.0, e.c, {"speed": 0.2, "up": 2.0, "grav": 0.0, "r0": 0.8, "ring": 1.0, "swirl": 2.6, "face": 2.0, "stagger": 0.3, "size": 1.0}), t)
		"rhit":
			if e.tgt == null or not is_instance_valid(e.tgt):
				return true
			var t2 = e.tgt
			_follow(f.ground("astral", e.p, 1.95, 3.0, e.c, {"spin": 0.7, "from": 0.2, "grow": 0.22, "hold": 0.80, "e": 1.35, "body": 0.7, "halo": 0.4, "main": true}), t2)
			f.ground("wave", e.p, 2.4, 0.55, e.c, {"from": 0.15, "grow": 0.24, "hold": 0.15, "e": 1.5, "body": 0.4, "rot": f.rng.randf() * TAU})
			f.card("hit", e.p + Vector3(0, 0.9, 0), 4.6, 0.20, e.c, {"from": 0.4, "grow": 0.05, "halo": 1.0, "e": 2.2})
			_follow(f.wall(0, e.p, 0.85, 5.5, 0.70, e.c, {"al0": 0.45, "grow": 0.08}), t2)
			_follow(f.sparks(e.p, "star", 13, 2.8, e.c, {"speed": 0.15, "up": 1.3, "grav": 0.0, "r0": 1.5, "swirl": 1.2, "face": 2.0, "stagger": 1.5, "size": 1.1}), t2)
			f.lamp(e.p + Vector3(0, 1.8, 0), e.c[1], 3.0, 5.0, 0.5)
		_:
			return false
	return true

# ============================================================ 岸垒: gates that shut, and the sea they hold back
func _breakwater(e: Ev) -> bool:
	match e.s + e.ev:
		"whit":                              # one gate falls shut in front of him; everybody behind it gets a coat of water
			var fw := dir(float(e.h.face))
			_follow(f.card("gate", e.p + Vector3(0, 1.10, 0) + fw * 1.15, 2.2, 0.55, e.c, {"from": 1.6, "grow": 0.10, "hold": 0.35, "e": 1.4, "body": 0.5, "main": true}), e.h)
			f.ground("surf", e.p, e.r, 0.55, e.c, {"from": 0.45, "grow": 0.14, "hold": 0.15, "rot": f.rng.randf() * TAU, "e": 1.0, "body": 0.35})
			_dust(e.p, 1.4, 9, 0.30)
			_line(e.p, e.r, e.side, 0.5)
			var c: Array = e.c
			_each_ally(e, 4.6, func(u) -> void:
				var q := P(u.position)
				_follow(f.dome(0, q + Vector3(0, 0.1, 0), 1.0, 1.1, c, {"al0": 0.48, "tall": 1.55, "grow": 0.14}), u)
				_follow(f.sparks(q, "drop", 9, 0.6, c, {"speed": 0.3, "up": 3.4, "grav": -4.0, "r0": 0.75, "ring": 1.0, "stagger": 0.15, "size": 1.1}), u))
		"qhit":
			f.ground("surf", e.p, e.r, 0.62, e.c, {"from": 0.18, "grow": 0.12, "hold": 0.28, "rot": f.rng.randf() * TAU, "spin": 0.5, "e": 1.7, "body": 0.8, "main": true})
			f.wall(1, e.p, e.r * 0.92, 0.80, 0.50, e.c, {"grow": 0.12, "al0": 0.60})
			f.decal(Fx.CRACK, e.p, e.r * 0.85, 0.9, e.c, {"grow": 0.08, "y": 0.035, "prio": -4, "pw": 1.2})
			f.card("splash", e.p + Vector3(0, 0.95, 0), 2.5, 0.42, e.c, {"from": 0.35, "grow": 0.09, "hold": 0.2, "e": 1.5, "body": 0.5})
			f.card("hit", e.p + Vector3(0, 0.6, 0), 3.2, 0.17, e.c, {"from": 0.4, "grow": 0.05, "halo": 1.0})
			_dust(e.p, e.r, 13, 0.32)
			f.sparks(e.p + Vector3(0, 0.3, 0), "drop", 26, 0.8, e.c, {"speed": 3.0 + e.r, "up": 6.0, "grav": -13.0, "size": 1.5})
			_line(e.p, e.r, e.side, 0.6)
			f.lamp(e.p + Vector3(0, 1.3, 0), e.c[1], 3.0, 4.5, 0.25)
		"rhit":                              # the ring shuts from four sides and the flood stands up inside it
			f.ground("surf", e.p, e.r, 0.95, e.c, {"from": 1.25, "grow": 0.22, "hold": 0.42, "rot": f.rng.randf() * TAU, "spin": -0.6, "e": 1.1, "body": 0.32, "halo": 0.2, "main": true})
			f.ground("wave", e.p, e.r, 0.55, e.c, {"from": 0.12, "grow": 0.24, "hold": 0.12, "e": 1.6, "body": 0.4, "rot": f.rng.randf() * TAU})
			f.wall(1, e.p, e.r * 0.96, 1.15, 0.85, e.c, {"grow": 0.16, "al0": 0.38})
			for i in 4:
				var a := TAU * i / 4.0 + PI / 4
				f.card("gate", e.p + dir(a) * e.r * 0.93 + Vector3(0, 0.95, 0), 2.0, 1.05, e.c, {"from": 1.5, "grow": 0.12, "hold": 0.6, "e": 1.2, "body": 0.45, "delay": 0.03 * i})
			f.card("hit", e.p + Vector3(0, 0.8, 0), 4.6, 0.20, e.c, {"from": 0.4, "grow": 0.05, "halo": 1.0, "e": 2.2})
			f.sparks(e.p + Vector3(0, 0.3, 0), "drop", 36, 0.95, e.c, {"speed": 7.0, "up": 7.0, "grav": -13.0, "size": 1.7})
			_dust(e.p, e.r * 0.9, 18, 0.38)
			_line(e.p, e.r, e.side, 1.0)
			f.lamp(e.p + Vector3(0, 1.6, 0), e.c[1], 3.5, 6.0, 0.4)
		_:
			return false
	return true

func _breakwater_wait(h, z: Dictionary) -> Dictionary:         # the water draws back before it comes
	var c := pal("breakwater")
	var p := P(z["pos"])
	var r: float = float(z["r"]) * 0.01
	return {"z": z, "h": h, "tick": Callable(), "acc": 0.0, "els": [f.ground("surf", p, r, 1.0, c, {"held": true, "spin": -2.2, "from": 1.05, "grow": float(z["dur"]), "e": 0.9, "body": 0.4, "halo": 0.25, "main": true}), _edge(p, r, vw.side_col(h.team)),
		f.sparks(p + Vector3(0, 0.2, 0), "drop", 18, 0.30, c, {"held": true, "loop": 1.0, "speed": -5.0, "up": 0.5, "grav": 0.0, "drag": 0.0, "r0": r, "ring": 1.0, "size": 1.1})]}

# ============================================================ 焰缆: ropes that burn
func _cinderline(e: Ev) -> bool:
	var y := Vector3(0, 0.72, 0)
	match e.s + e.ev:
		"wcast":
			var m := e.a + dir(e.yaw) * 1.0 + y
			f.card("hit", m, 1.9 + 1.6 * e.chg, 0.15, e.c, {"from": 0.4, "grow": 0.04, "halo": 1.0, "a0": -e.yaw, "e": 2.0})
			f.stroke(m, e.a + y + dir(e.yaw) * 9.0, 0.85 + 0.45 * e.chg, 0.42, e.c, {"pic": "rope", "wipe": 0.36, "hold": 0.30, "e": 1.5, "body": 0.55, "main": true})
			f.smoke(e.a + dir(e.yaw) * 0.8, 6, 0.5, pal("_film"), {"spread": 0.8, "size": 0.55, "up": 0.25, "yaw": e.yaw + PI, "cone": 0.6, "dens": 0.45})
		"whit":
			f.card("hit", e.p + y, 2.2, 0.15, e.c, {"from": 0.4, "grow": 0.04, "halo": 1.0, "a0": e.yaw})
			f.card("fire", e.p + y, 1.5, 0.28, e.c, {"from": 0.4, "grow": 0.07, "spin": 6.0, "hold": 0.2, "e": 1.8, "a0": f.rng.randf() * TAU, "main": true})
			f.sparks(e.p + y, "needle", 13, 0.5, e.c, {"speed": 5.0, "up": 2.8, "size": 1.1, "yaw": e.yaw, "cone": 1.2})
		"qhit":                              # the X stays for as long as nobody gets out
			f.ground("cross", e.p, e.r, 1.0, e.c, {"from": 0.30, "grow": 0.10, "hold": 0.50, "rot": -e.yaw, "e": 2.0, "body": 1.0, "main": true})
			f.decal(Fx.SCORCH, e.p, e.r * 0.9, 1.1, e.c, {"grow": 0.10, "y": 0.035, "prio": -4})
			f.card("hit", e.p + Vector3(0, 0.6, 0), 3.4, 0.18, e.c, {"from": 0.35, "grow": 0.05, "halo": 1.0, "e": 2.1})
			f.smoke(e.p, 9, 0.75, pal("_film"), {"spread": e.r * 0.9, "hollow": 0.85, "size": 0.75, "up": 0.5, "dens": 0.45})
			f.sparks(e.p + Vector3(0, 0.3, 0), "needle", 18, 0.6, e.c, {"speed": 5.5, "up": 4.6, "size": 1.2})
			_line(e.p, e.r, e.side, 0.9)
			f.lamp(e.p + Vector3(0, 1.3, 0), e.c[1], 3.5, 4.5, 0.3)
		"rcast":
			var m2 := e.a + dir(e.yaw) * 1.1 + y
			f.card("nova", m2, 3.6, 0.24, e.c, {"from": 0.4, "grow": 0.05, "hold": 0.2, "halo": 1.0, "e": 2.2, "a0": f.rng.randf() * TAU})
			f.stroke(m2 - dir(e.yaw) * 0.3, m2 + dir(e.yaw) * 12.0, 1.10, 0.46, e.c, {"wipe": 0.30, "hold": 0.25, "e": 1.6, "body": 0.40, "main": true})
			f.smoke(e.a - dir(e.yaw) * 0.5, 13, 0.75, pal("_film"), {"spread": 1.6, "size": 0.85, "up": 0.35, "yaw": e.yaw + PI, "cone": 0.8, "dens": 0.5})
			_dust(e.a, 1.4, 13, 0.32)
			f.lamp(m2 + Vector3(0, 0.6, 0), e.c[1], 4.0, 5.0, 0.3)
		"rhit":
			f.ground("nova", e.p, e.r, 0.75, e.c, {"from": 0.25, "grow": 0.08, "hold": 0.35, "rot": f.rng.randf() * TAU, "e": 1.9, "body": 0.85, "main": true})
			f.card("nova", e.p + Vector3(0, 0.95, 0), 4.2, 0.30, e.c, {"from": 0.35, "grow": 0.06, "hold": 0.2, "spin": 1.2, "e": 1.7, "body": 0.4})
			f.card("hit", e.p + Vector3(0, 0.8, 0), 5.0, 0.20, e.c, {"from": 0.35, "grow": 0.05, "halo": 1.0, "e": 2.4})
			f.decal(Fx.SCORCH, e.p, e.r * 0.9, 1.2, e.c, {"grow": 0.10, "y": 0.035, "prio": -4})
			f.smoke(e.p, 13, 0.85, pal("_film"), {"spread": e.r, "hollow": 0.85, "size": 0.85, "up": 0.5, "dens": 0.5})
			f.sparks(e.p + Vector3(0, 0.6, 0), "star5", 13, 0.95, e.c, {"speed": 5.0, "up": 5.5, "face": 0.0, "size": 1.4})
			f.sparks(e.p + Vector3(0, 0.4, 0), "needle", 26, 0.7, e.c, {"speed": 8.0, "up": 5.0, "size": 1.4})
			_line(e.p, e.r, e.side, 0.6)
			f.lamp(e.p + Vector3(0, 1.4, 0), e.c[1], 4.5, 6.0, 0.35)
		_:
			return false
	return true

func _cinderline_wait(h, z: Dictionary) -> Dictionary:         # a ball of fire comes over the wall; the ropes already glow where it will land
	var c := pal("cinderline")
	var p := P(z["pos"])
	var r: float = float(z["r"]) * 0.01
	var dur: float = float(z["dur"])
	var a0 := P(h.position, 1.1)
	var g := f.flash(Fx.ORB, a0, 0.80, 1.0, c, {"held": true})
	g.tick = func(x: Fx.El, _d: float) -> void:
		var k: float = clampf(float(z["t"]) / dur, 0.0, 1.0)
		x.n.position = a0.lerp(p + Vector3(0, 0.15, 0), k) + Vector3(0, 6.0 * k * (1.0 - k), 0)
	return {"z": z, "h": h, "tick": Callable(), "acc": 0.0, "els": [g, f.ground("cross", p, r, 1.0, c, {"held": true, "from": 0.45, "grow": dur, "rot": -(p - P(h.position)).signed_angle_to(Vector3.RIGHT, Vector3.UP), "e": 1.5, "body": 0.7, "halo": 0.35, "main": true}), _edge(p, r, vw.side_col(h.team))]}

# ============================================================ 归灯: the light that turns, and what it finds
func _harborlight(e: Ev) -> bool:
	var g := pal("_lamp")
	match e.s + e.ev:
		"wcast":
			if e.tgt != null and e.tgt != e.h:
				f.stroke(e.a + Vector3(0, 1.9, 0) + dir(e.yaw) * 0.4, e.b + Vector3(0, 0.8, 0), 0.62, 0.42, g, {"wipe": 0.30, "hold": 0.35, "e": 1.4, "body": 0.35, "main": true})
		"whit":
			if e.tgt == null or not is_instance_valid(e.tgt):
				return true
			var t = e.tgt
			_heal_on(t, e.c, true)
			_follow(f.ground("beacon", e.p, 1.55, 0.95, g, {"spin": 5.0, "from": 0.2, "grow": 0.16, "hold": 0.45, "e": 1.5, "body": 0.5}), t)
			_follow(f.dome(0, e.p + Vector3(0, 0.1, 0), 1.0, 1.2, g, {"al0": 0.42, "tall": 1.55, "grow": 0.14}), t)
			f.lamp(e.p + Vector3(0, 1.6, 0), g[1], 2.0, 3.0, 0.5)
		"qcast":
			f.card("hit", e.a + dir(e.yaw) * 1.0 + Vector3(0, 0.8, 0), 2.0, 0.15, g, {"from": 0.4, "grow": 0.04, "halo": 1.0})
			f.stroke(e.a + dir(e.yaw) * 0.8 + Vector3(0, 0.7, 0), e.a + dir(e.yaw) * 8.8 + Vector3(0, 0.7, 0), 0.95, 0.55, g, {"wipe": 0.48, "hold": 0.25, "e": 1.4, "body": 0.35, "main": true})
		"qhit":
			f.card("hit", e.p + Vector3(0, 0.8, 0), 2.2, 0.15, g, {"from": 0.4, "grow": 0.04, "halo": 1.0})
			var b := f.ground("beacon", e.p, 1.15, 0.85, e.c, {"spin": 3.0, "from": 0.4, "grow": 0.10, "hold": 0.4, "e": 1.5, "body": 0.7, "main": true})
			f.sparks(e.p + Vector3(0, 0.7, 0), "star", 9, 0.6, g, {"speed": 3.4, "up": 2.8, "grav": -4.0, "face": 2.0, "size": 1.1})
			if e.tgt != null and is_instance_valid(e.tgt):
				_follow(b, e.tgt)
		"rhit":                              # one turn of the great light over the whole harbour, and the tide with it
			f.ground("beacon", e.p, e.r, 1.45, g, {"spin": 4.2, "from": 0.10, "grow": 0.30, "hold": 0.45, "e": 0.85, "body": 0.18, "halo": 0.30, "rot": f.rng.randf() * TAU, "main": true})
			f.ground("wave", e.p, e.r, 0.90, e.c, {"from": 0.08, "grow": 0.60, "hold": 0.30, "e": 1.2, "body": 0.35, "halo": 0.35, "rot": f.rng.randf() * TAU})
			_follow(f.wall(0, e.p, 0.75, 6.5, 0.90, g, {"al0": 0.45, "grow": 0.08}), e.h)
			_follow(f.card("hit", e.p + Vector3(0, 2.0, 0), 3.8, 0.20, g, {"from": 0.4, "grow": 0.06, "halo": 1.0, "e": 2.0}), e.h)
			f.sparks(e.p + Vector3(0, 0.3, 0), "drop", 26, 0.95, e.c, {"speed": 9.0, "up": 4.5, "grav": -10.0, "size": 1.5})
			_each_ally(e, e.r, func(u) -> void:
				_heal_on(u, e.c, true)
				var was: Dictionary = f.lv
				f.lv = LV["guard"]
				_follow(f.dome(0, P(u.position, 0.1), 1.0, 1.3, g, {"al0": 0.42, "tall": 1.55, "grow": 0.14}), u)
				f.lv = was)
			_line(e.p, e.r, e.side, 1.1)
			f.lamp(e.p + Vector3(0, 2.2, 0), g[1], 4.0, 9.0, 0.7)
		_:
			return false
	return true

# ============================================================ 裂岩: the ground itself, amber light in the gaps
func _bedrock(e: Ev) -> bool:
	var rock := pal("_rock")
	match e.s + e.ev:
		"wcast":                             # the crack runs from his fist; the shot only pushes the head of it along
			var o := e.a + dir(e.yaw) * 0.6
			f.stroke(o + Vector3(0, 0.07, 0), o + dir(e.yaw) * 6.6 + Vector3(0, 0.07, 0), 1.25, 0.95, e.c, {"pic": "rift", "wipe": 0.44, "hold": 0.35, "e": 1.6, "body": 0.75, "prio": -1, "main": true})
			f.ground("quake", o, 0.95, 0.55, e.c, {"from": 0.5, "grow": 0.06, "hold": 0.3, "rot": f.rng.randf() * TAU, "e": 1.4, "body": 0.6})
			f.card("hit", o + Vector3(0, 0.3, 0), 2.0, 0.15, e.c, {"from": 0.4, "grow": 0.04, "halo": 1.0})
			_dust(o, 1.2, 9, 0.30)
		"whit":
			f.card("hit", e.p + Vector3(0, 0.7, 0), 2.6, 0.16, e.c, {"from": 0.4, "grow": 0.05, "halo": 1.0})
			var q := f.ground("quake", e.p, 0.95, 1.05, e.c, {"from": 0.6, "grow": 0.07, "hold": 0.7, "rot": f.rng.randf() * TAU, "e": 1.6, "body": 0.9, "main": true})
			f.sparks(e.p + Vector3(0, 0.3, 0), "stone", 13, 0.7, rock, {"speed": 3.0, "up": 5.5, "grav": -15.0, "lit": 1.0, "face": 0.0, "size": 1.1})
			if e.tgt != null and is_instance_valid(e.tgt):
				_follow(q, e.tgt)
				_follow(f.spikes(e.p, "ring", false, 6, 1.0, rock, {"place": Vector2.ONE * 0.55, "size": 0.55, "lean": -0.15}), e.tgt)
		"qhit":
			f.ground("blow", e.p, e.r, 0.42, e.c, {"from": 0.35, "grow": 0.07, "hold": 0.12, "rot": f.rng.randf() * TAU, "e": 1.3, "body": 0.5, "main": true})
			_follow(f.dome(0, e.p + Vector3(0, 0.1, 0), 1.05, 1.2, e.c, {"al0": 0.45, "tall": 1.55, "grow": 0.10}), e.h)
			_dust(e.p, e.r, 9, 0.30)
			_line(e.p, e.r, e.side, 0.45)
			var h = e.h
			for i in 6:                      # the plates that turn round him last as long as the shield
				var a0 := TAU * i / 6.0
				var s := f.prop("boulder", Pr.boulder, e.p, 6.0, {"size": 0.9})
				s.tick = func(x: Fx.El, _d: float) -> void:
					var a := a0 + x.t * 1.9
					x.n.position = P(h.position, 0.30 + 0.38 * (i % 3)) + dir(a) * lerpf(1.5, 0.74, Fx_ease(x.t / 0.25))
					x.n.rotation += Vector3(0.02, 0.05, 0.01)
					var on: float = 1.0 if h.barrier > 1.0 and not h.dead else 0.0
					x.n.scale = Vector3.ONE * lerpf(x.n.scale.x, 0.9 * on, 0.22)
					if on < 0.5 and x.n.scale.x < 0.06:
						x.t = x.life
		"rhit":                              # the floor drops: plates apart, light from below, stones in the air
			f.ground("quake", e.p, e.r, 1.55, e.c, {"from": 0.92, "grow": 0.06, "hold": 0.60, "rot": float(e.h.uid), "e": 1.75, "body": 0.85, "main": true})
			f.ground("wave", e.p, e.r, 0.45, e.c, {"from": 0.15, "grow": 0.20, "hold": 0.1, "e": 1.5, "body": 0.35, "rot": f.rng.randf() * TAU})
			f.spikes(e.p, "ring", false, 18, 1.4, rock, {"place": Vector2.ONE * e.r * 0.94, "size": 0.80, "wave": 0.06, "lean": -0.12})
			f.card("hit", e.p + Vector3(0, 0.6, 0), 4.8, 0.20, e.c, {"from": 0.35, "grow": 0.05, "halo": 1.0, "e": 2.2})
			f.sparks(e.p + Vector3(0, 0.2, 0), "stone", 26, 0.95, rock, {"speed": 4.5, "up": 8.5, "grav": -16.0, "lit": 1.0, "face": 0.0, "size": 1.6})
			_dust(e.p, e.r, 18, 0.42)
			_line(e.p, e.r, e.side, 0.9)
			f.lamp(e.p + Vector3(0, 1.2, 0), e.c[1], 4.0, 6.5, 0.45)
		_:
			return false
	return true

func _bedrock_wait(h, z: Dictionary) -> Dictionary:            # cracks spread from the middle while he leans on the ground
	var c := pal("bedrock")
	var p := P(z["pos"])
	var r: float = float(z["r"]) * 0.01
	return {"z": z, "h": h, "tick": Callable(), "acc": 0.0, "els": [f.ground("quake", p, r, 1.0, c, {"held": true, "from": 0.12, "grow": float(z["dur"]) * 1.05, "rot": float(h.uid), "e": 1.0, "body": 0.45, "halo": 0.3, "main": true}), _edge(p, r, vw.side_col(h.team)),
		f.sparks(p, "stone", 18, 0.45, pal("_rock"), {"held": true, "loop": 1.0, "speed": 0.2, "up": 3.0, "grav": -13.0, "r0": r * 0.92, "lit": 1.0, "face": 0.0, "size": 0.9})]}

# ============================================================ 疾雨: water at speed
func _downpour(e: Ev) -> bool:
	var y := Vector3(0, 0.72, 0)
	match e.s + e.ev:
		"wdash":
			f.stroke(e.a + Vector3(0, 0.30, 0) - dir(e.yaw) * 0.2, e.b + Vector3(0, 0.30, 0), 0.95, 0.40, e.c, {"wipe": 0.30, "hold": 0.25, "e": 1.4, "body": 0.45})
			f.sparks(e.a + Vector3(0, 0.3, 0), "drop", 13, 0.55, e.c, {"speed": 3.2, "up": 3.4, "grav": -11.0, "yaw": e.yaw + PI, "cone": 0.9, "size": 1.2})
		"whit":                              # shots to all sides at once
			f.ground("blow", e.p, e.r, 0.38, e.c, {"from": 0.30, "grow": 0.07, "hold": 0.12, "rot": f.rng.randf() * TAU, "spin": 1.5, "e": 1.7, "body": 0.55, "main": true})
			f.sparks(e.p + y, "needle", 26, 0.26, e.c, {"speed": 9.0, "up": 0.3, "grav": 0.0, "drag": 1.0, "size": 1.4, "r0": 0.4, "ring": 1.0, "stagger": 0.12})
			_follow(f.ground("swirl", e.p, 1.05, 0.70, e.c, {"spin": 4.5, "from": 0.4, "grow": 0.12, "hold": 0.3, "e": 1.1, "body": 0.45}), e.h)
			_line(e.p, e.r, e.side, 0.35)
		"qcast":
			var m := e.a + dir(e.yaw) * 0.85 + y
			f.stroke(m, m + dir(e.yaw) * 7.4, 1.30, 0.46, e.c, {"pic": "volley", "wipe": 0.42, "hold": 0.20, "e": 1.9, "body": 0.75, "main": true})
			for i in 4:
				f.card("hit", m + dir(e.yaw + PI / 2) * (0.24 if i % 2 == 0 else -0.24), 1.35, 0.09, e.c, {"from": 0.5, "grow": 0.03, "halo": 0.9, "delay": 0.05 * i, "a0": f.rng.randf() * TAU})
			f.sparks(m, "drop", 9, 0.5, e.c, {"speed": 2.6, "up": 2.2, "grav": -9.0, "yaw": e.yaw, "cone": 0.5, "size": 1.0})
		"qhit":
			f.card("hit", e.p + y, 2.0, 0.14, e.c, {"from": 0.4, "grow": 0.04, "halo": 1.0, "a0": e.yaw})
			f.card("splash", e.p + Vector3(0, 0.95, 0), 1.7, 0.34, e.c, {"from": 0.4, "grow": 0.07, "hold": 0.2, "e": 1.5, "body": 0.55, "main": true})
			f.sparks(e.p + y, "drop", 13, 0.5, e.c, {"speed": 3.6, "up": 3.4, "grav": -11.0, "yaw": e.yaw, "cone": 1.2, "size": 1.2})
		"rcast":
			for i in 6:
				f.ribbon(Fx.TRACER, e.a + Vector3(0.16 * (i % 2 * 2 - 1), 1.3, 0), e.a + Vector3((f.rng.randf() - 0.5) * 2.0, 7.0, (f.rng.randf() - 0.5) * 2.0), 0.16, 0.18, e.c, {"delay": 0.05 * i})
			_follow(f.card("hit", e.a + Vector3(0, 1.9, 0), 2.6, 0.18, e.c, {"from": 0.4, "grow": 0.05, "halo": 1.0}), e.h)
		_:
			return false
	return true

func _downpour_rain(h, z: Dictionary) -> Dictionary:           # the floor is wet and rings with drops; bright lines fall into it
	var c := pal("downpour")
	var p := P(z["pos"])
	var r: float = float(z["r"]) * 0.01
	var els := [f.ground("rain", p, r, 1.0, c, {"held": true, "spin": 0.25, "from": 0.4, "grow": 0.18, "e": 1.15, "body": 0.45, "halo": 0.25, "main": true}), _edge(p, r, vw.side_col(h.team))]
	var rn := []
	for i in 18:
		rn.append([f.ribbon(Fx.TRACER, p, p, 0.20, 1.0, c, {"held": true}), i / 18.0, Vector3.ZERO, true])
		els.append(rn[i][0])
	var s := {"z": z, "h": h, "acc": 0.0, "els": els}
	s["tick"] = func(d: float) -> void:
		f.lv = LV["field"]
		for b in rn:
			b[1] = float(b[1]) + d / 0.20
			if float(b[1]) >= 1.0 or b[3]:
				if not b[3]:
					f.sparks((b[2] as Vector3) + Vector3(0, 0.05, 0), "drop", 4, 0.28, c, {"speed": 1.6, "up": 2.8, "grav": -12.0, "size": 1.0})
				b[3] = false
				b[1] = fmod(float(b[1]), 1.0)
				b[2] = P(z["pos"]) + dir(f.rng.randf() * TAU) * r * 0.95 * sqrt(f.rng.randf())
			var yy: float = lerpf(6.0, 0.0, float(b[1]))
			var q: Vector3 = b[2]
			f.span(b[0], q + Vector3(-0.12, 0.95, -0.12) * 1.5 + Vector3(-0.1 * yy, yy, -0.1 * yy), q + Vector3(-0.1 * yy, yy, -0.1 * yy))
		s["acc"] = float(s["acc"]) + d
		if float(s["acc"]) > 0.4:            # one ring on every beat of the damage
			s["acc"] = 0.0
			f.ground("wave", P(z["pos"]), r, 0.34, c, {"from": 0.45, "grow": 0.22, "hold": 0.05, "e": 0.9, "body": 0.2, "rot": f.rng.randf() * TAU})
		f.lv = {}
	return s

# ============================================================ 旗语: the banner, the bugle, forward
func _banner(e: Ev) -> bool:
	var g := pal("_gold")
	match e.s + e.ev:
		"whit":
			f.ground("blow", e.p, 1.5, 0.38, g, {"from": 0.35, "grow": 0.07, "hold": 0.12, "rot": f.rng.randf() * TAU, "e": 1.4, "body": 0.5, "main": true})
			f.sparks(e.p + Vector3(0, 0.3, 0), "petal", 13, 0.9, [g[0], g[1], e.c[1], e.c[2]], {"speed": 2.6, "up": 4.5, "grav": -5.0, "drag": 1.4, "face": 0.0, "size": 1.1})
			_dust(e.p, 1.1, 9, 0.28)
		"qcast":
			var m := e.a + dir(e.yaw) * 0.8 + Vector3(0, 1.0, 0)
			f.card("hit", m, 2.1, 0.15, g, {"from": 0.4, "grow": 0.04, "halo": 1.0})
			f.smoke(e.a + dir(e.yaw) * 0.5, 6, 0.5, pal("_film"), {"spread": 1.0, "size": 0.55, "up": 0.2, "yaw": e.yaw, "cone": 0.6, "dens": 0.4})
		"qhit":
			f.card("hit", e.p + Vector3(0, 0.8, 0), 3.0, 0.17, g, {"from": 0.4, "grow": 0.05, "halo": 1.0})
			f.ground("sound", e.p, 1.40, 0.62, g, {"spin": 2.0, "from": 0.4, "grow": 0.10, "hold": 0.25, "e": 1.6, "body": 0.7, "main": true})
			f.sparks(e.p + Vector3(0, 0.8, 0), "star5", 9, 0.9, g, {"speed": 3.0, "up": 3.6, "grav": -5.0, "face": 0.0, "size": 1.2})
		"rhit":                              # it goes outward with the call; everybody who hears it carries a small flag of light
			var R := e.r * 0.72
			f.ground("rally", e.p, R, 1.20, e.c, {"from": 0.12, "grow": 0.45, "hold": 0.45, "e": 1.25, "body": 0.45, "halo": 0.35, "rot": -e.yaw, "main": true})
			f.ground("wave", e.p, R, 0.80, g, {"from": 0.10, "grow": 0.45, "hold": 0.2, "e": 1.2, "body": 0.30, "rot": f.rng.randf() * TAU})
			_follow(f.card("hit", e.p + Vector3(0, 1.7, 0), 4.2, 0.22, g, {"from": 0.4, "grow": 0.05, "halo": 1.0, "e": 2.2}), e.h)
			f.sparks(e.p + Vector3(0, 1.2, 0), "petal", 26, 1.3, [g[0], g[1], e.c[1], e.c[2]], {"speed": 5.0, "up": 4.0, "grav": -4.0, "drag": 1.2, "face": 0.0, "size": 1.3})
			f.lamp(e.p + Vector3(0, 1.8, 0), g[1], 4.0, 7.0, 0.5)
			var was: Dictionary = f.lv
			f.lv = LV["guard"]
			_each_ally(e, 9.0, func(u) -> void:
				var q := P(u.position)
				_follow(f.ground("rally", q, 1.25, 1.15, e.c, {"spin": 0.8, "from": 0.3, "grow": 0.14, "hold": 0.5, "e": 1.5, "body": 0.6, "main": true}), u)
				_follow(f.dome(0, q + Vector3(0, 0.1, 0), 1.0, 1.2, g, {"al0": 0.42, "tall": 1.55, "grow": 0.14}), u)
				_follow(f.sparks(q, "arrow", 6, 0.9, [g[0], g[1], e.c[1], e.c[2]], {"speed": 0.2, "up": 3.0, "grav": 0.0, "r0": 0.7, "face": 2.0, "stagger": 0.4, "size": 1.3}), u))
			f.lv = was
		_:
			return false
	return true

func _banner_field(h, z: Dictionary) -> Dictionary:            # the flag stands, its light walks round it
	var c := pal("banner")
	var p := P(z["pos"])
	var r: float = float(z["r"]) * 0.01
	var fl := _plant_flag(p, 1.0, 0.0, 1.25)
	fl.held = true
	return {"z": z, "h": h, "tick": Callable(), "acc": 0.0, "els": [fl, f.ground("rally", p, r, 1.0, c, {"held": true, "spin": 0.35, "from": 0.2, "grow": 0.20, "e": 1.0, "body": 0.40, "halo": 0.25, "main": true}), _edge(p, r, vw.side_col(h.team)),
		f.sparks(p + Vector3(0, 0.1, 0), "needle", 13, 1.0, pal("_gold"), {"held": true, "loop": 1.0, "speed": 0.1, "up": 2.0, "grav": 0.0, "r0": r * 0.95, "ring": 1.0, "swirl": 0.8, "size": 0.9})]}

# ============================================================ 烬星: fire that whirls out from a white heart
func _ember(e: Ev) -> bool:
	match e.s + e.ev:
		"wcast":
			var at := e.a + dir(e.yaw) * 0.7 + Vector3(0, 0.8, 0)
			f.card("hit", at, 2.4 + 1.8 * e.chg, 0.18, e.c, {"from": 0.4, "grow": 0.05, "halo": 1.0, "e": 2.0})
			f.stroke(e.a + Vector3(0, 0.7, 0), e.a + Vector3(0, 0.7, 0) + dir(e.yaw) * (1.8 + 1.2 * e.chg), 0.9 + 0.6 * e.chg, 0.30, e.c, {"wipe": 0.25, "hold": 0.2, "e": 1.6, "body": 0.4})
			f.smoke(e.a - dir(e.yaw) * 0.2, 6, 0.55, pal("_film"), {"spread": 0.8, "size": 0.6, "up": 0.3, "yaw": e.yaw + PI, "cone": 0.9})
		"whit":
			f.card("fire", e.p + Vector3(0, 0.8, 0), 1.7, 0.30, e.c, {"from": 0.4, "grow": 0.07, "spin": 5.0, "hold": 0.2, "e": 1.9, "a0": f.rng.randf() * TAU, "main": true})
			f.card("hit", e.p + Vector3(0, 0.8, 0), 2.7, 0.15, e.c, {"from": 0.4, "grow": 0.04, "halo": 1.0})
			f.sparks(e.p + Vector3(0, 0.6, 0), "needle", 13, 0.55, e.c, {"speed": 4.6, "up": 3.2, "size": 1.1})
		"qhit":
			_blaze(e, 1.0)
			f.card("flame", e.p + Vector3(0, 1.25, 0), 3.1, 0.55, e.c, {"from": 0.35, "grow": 0.09, "hold": 0.25, "e": 1.6, "body": 0.45})
		"rhit":
			_blaze(e, 1.6)
			for i in 3:
				var q := e.p + dir(TAU * i / 3.0 + 0.4) * e.r * 0.72
				f.card("flame", q + Vector3(0, 0.9, 0), 2.2, 0.55, e.c, {"from": 0.3, "grow": 0.10, "hold": 0.2, "e": 1.15, "body": 0.30, "delay": 0.03 * i})
			var m := f.prop("meteor", Pr.meteor, e.p + Vector3(0, 0.15, 0), 1.0, {"rot3": Vector3(0.4, 0.8, 0.3), "size": 0.9})
			m.tick = func(x: Fx.El, _d: float) -> void: x.n.scale = Vector3.ONE * 0.9 * (1.0 - smoothstep(0.5, 1.0, x.t))
		_:
			return false
	return true

func _blaze(e: Ev, k: float) -> void:
	f.ground("fire", e.p, e.r, 0.60 + 0.15 * k, e.c, {"from": 0.30, "grow": 0.10, "hold": 0.25, "spin": 1.6, "rot": f.rng.randf() * TAU, "e": 1.8 / sqrt(k), "body": 0.85 / k, "main": true})
	f.decal(Fx.SCORCH, e.p, e.r * 0.92, 0.7 + 0.4 * k, e.c, {"grow": 0.10, "y": 0.035, "prio": -4})
	f.card("hit", e.p + Vector3(0, 0.7, 0), minf(e.r * 2.0, 5.5), 0.18, e.c, {"from": 0.35, "grow": 0.05, "halo": 1.0, "e": 2.2})
	f.smoke(e.p, 13, 0.85, pal("_film"), {"spread": e.r * 0.95, "hollow": 0.85, "size": 0.80, "up": 0.55, "dens": 0.5})
	f.sparks(e.p + Vector3(0, 0.3, 0), "needle", 18, 0.7, e.c, {"speed": 3.0 + e.r * 1.2, "up": 5.4, "size": 1.3})
	f.sparks(e.p + Vector3(0, 0.3, 0), "stone", 9, 0.8, [e.c[2], e.c[3], e.c[3], e.c[3]], {"speed": 1.5 + e.r, "up": 5.5, "lit": 1.0, "face": 0.0, "size": 0.9})
	_line(e.p, e.r, e.side, 0.5 * k)
	f.lamp(e.p + Vector3(0, 1.4, 0), e.c[1], 3.5 * k, 2.0 + e.r * 1.6, 0.35)

func _ember_wait(h, z: Dictionary) -> Dictionary:
	var c := pal("ember")
	var p := P(z["pos"])
	var r: float = float(z["r"]) * 0.01
	return {"z": z, "h": h, "tick": Callable(), "acc": 0.0, "els": [f.ground("fire", p, r, 1.0, c, {"held": true, "spin": 3.0, "from": 0.12, "grow": float(z["dur"]) * 1.1, "e": 1.1, "body": 0.5, "halo": 0.3, "main": true}),
		_edge(p, r, vw.side_col(h.team)), f.sparks(p + Vector3(0, 0.2, 0), "needle", 18, 0.40, c, {"held": true, "loop": 1.0, "speed": -3.4, "up": 0.7, "grav": 0.0, "drag": 0.0, "r0": r, "ring": 1.0, "size": 1.1})]}

# ============================================================ 潮歌: water. A whirlpool, a crown of splashes, one long wave
func _tide(e: Ev) -> bool:
	match e.s + e.ev:
		"wcast":
			if e.tgt != null and e.tgt != e.h:
				f.stroke(e.a + Vector3(0, 1.1, 0) + dir(e.yaw) * 0.4, e.b + Vector3(0, 0.7, 0), 0.62, 0.45, e.c, {"wipe": 0.30, "hold": 0.35, "e": 1.4, "body": 0.45, "main": true})
		"whit":
			_heal_on(e.tgt, e.c, true)
			var s := f.card("splash", e.p + Vector3(0, 0.95, 0), 2.5, 0.62, e.c, {"from": 0.35, "grow": 0.14, "hold": 0.30, "e": 1.5, "body": 0.6, "main": true})
			var w := f.ground("swirl", e.p, 1.25, 0.95, e.c, {"spin": -3.2, "from": 0.3, "grow": 0.14, "hold": 0.4, "e": 1.3, "body": 0.6})
			f.sparks(e.p + Vector3(0, 0.4, 0), "drop", 13, 0.75, e.c, {"speed": 2.2, "up": 5.0, "grav": -11.0, "size": 1.4})
			if e.tgt != null:
				_follow(s, e.tgt)
				_follow(w, e.tgt)
		"rhit":
			f.ground("wave", e.p, e.r, 1.05, e.c, {"from": 0.08, "grow": 0.70, "hold": 0.40, "e": 1.35, "body": 0.5, "halo": 0.4, "main": true})
			f.ground("swirl", e.p, e.r * 0.55, 1.2, e.c, {"spin": 1.6, "from": 0.2, "grow": 0.40, "hold": 0.3, "e": 1.1, "body": 0.45})
			for i in 1:                    # the wave itself runs out to the edge
				var wv := f.wall(1, e.p, e.r, 1.25 - 0.45 * i, 0.95, e.c, {"grow": 0.05, "delay": 0.12 * i, "al0": 0.75 - 0.3 * i})
				var R := e.r
				var hh := 1.25 - 0.45 * i
				wv.tick = func(x: Fx.El, _d: float) -> void:
					var q := R * lerpf(0.10, 1.0, Fx_ease(x.t / 0.62))
					x.n.scale = Vector3(q, hh, q)
					x.m.set_shader_parameter("rad", q)
			_follow(f.card("splash", e.p + Vector3(0, 1.5, 0), 3.4, 0.70, e.c, {"from": 0.3, "grow": 0.16, "hold": 0.3, "e": 1.4, "body": 0.40, "prio": -1}), e.h)
			f.sparks(e.p + Vector3(0, 0.3, 0), "drop", 36, 0.95, e.c, {"speed": 9.0, "up": 5.5, "grav": -11.0, "size": 1.7})
			_each_ally(e, e.r, func(u) -> void: _heal_on(u, e.c, true))
			_line(e.p, e.r, e.side, 0.9)
			f.lamp(e.p + Vector3(0, 1.6, 0), e.c[1], 3.0, 8.0, 0.6)
		_:
			return false
	return true

func _tide_pool(h, z: Dictionary) -> Dictionary:
	var c := pal("tide")
	var p := P(z["pos"])
	var r: float = float(z["r"]) * 0.01
	f.card("splash", p + Vector3(0, 0.9, 0), 3.0, 0.50, c, {"from": 0.3, "grow": 0.12, "hold": 0.25, "e": 1.4, "body": 0.45})
	return {"z": z, "h": h, "tick": Callable(), "acc": 0.0, "els": [f.ground("swirl", p, r, 1.0, c, {"held": true, "spin": -2.4, "from": 0.25, "grow": 0.22, "e": 1.35, "body": 0.8, "halo": 0.35, "main": true}),
		f.wall(1, p, r * 0.97, 0.34, 1.0, c, {"held": true, "al0": 0.55}), _edge(p, r, vw.side_col(h.team)),
		f.sparks(p + Vector3(0, 0.15, 0), "drop", 18, 0.8, c, {"held": true, "loop": 1.0, "speed": -1.6, "up": 1.2, "grav": -1.5, "drag": 0.0, "r0": r * 0.95, "ring": 1.0, "swirl": -2.6, "size": 1.1})]}
