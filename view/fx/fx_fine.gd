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

## pieces that fly off and lie about: fewer than one would like, and gone sooner, the heroes stand among them
const LITTER := 0.6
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
	if s.has("bird"):
		s["bird"] = minf(float(s["bird"]) + d * BIRD, P(s["sh"]["pos"]).distance_to(s["p0"]))
		if s["head"] != null:
			s["head"].n.position = _bird_at(s, str((s["sh"]["ctx"] as Dictionary).get("s", "w")) == "r")
	if s.has("row"):
		var w: Dictionary = s["row"]
		var run: float = P(s["sh"]["pos"]).distance_to(s["p0"])
		var fw := dir(float(s["yaw"]))
		while run > float(w["next"]):
			var k: float = float(w["next"])
			var i := int(k / float(w["step"]))
			w["next"] = k + float(w["step"])
			var at: Vector3 = (s["p0"] as Vector3) + fw * k + dir(float(s["yaw"]) + PI / 2) * (0.20 if i % 2 == 0 else -0.20)
			f.thing(w["name"], at, float(w["sec"]), {"how": "rise", "in": 0.09, "out": 0.22, "size": float(w["size"]) * (0.85 + 0.09 * minf(k, 6.0)) * (1.0 if i % 2 == 0 else 0.82), "rot3": Vector3(0.22 * fw.z, i * 2.1, -0.22 * fw.x)})
			f.sparks(at + Vector3(0, 0.1, 0), "shard" if w["name"] == "ice" else "stone", 4, 0.5, s["c"] if w["name"] == "ice" else pal("_rock"), {"speed": 1.8, "up": 3.6, "grav": -13.0, "lit": 1.0, "face": 0.0, "size": 0.8})
			if i % 2 == 0:
				f.smoke(at, 3, 0.5, pal("_film"), {"spread": 0.5, "size": 0.45, "up": 0.2, "dens": 0.4})
	f.lv = {}

const BIRD := 21.0                     # metres in a second
func _bird_at(s: Dictionary, big: bool) -> Vector3:
	return (s["p0"] as Vector3) + dir(float(s["yaw"])) * float(s.get("bird", 0.0)) + Vector3(0, 1.0 if big else 0.78, 0)

func _bird_on(s: Dictionary) -> void:                           # the bullet is there, the bird still has a bit to go
	var big: bool = str((s["sh"]["ctx"] as Dictionary).get("s", "w")) == "r"
	var a := _bird_at(s, big)
	var fw := dir(float(s["yaw"]))
	var L: float = maxf(0.5, P(s["sh"]["pos"]).distance_to(s["p0"]) - float(s["bird"]))
	var y0: float = float(s["yaw"])
	f.thing("hawk" if big else "dive", a, L / BIRD + 0.10, {"how": "", "melt": true, "out": 0.14, "size": 1.75 if big else 1.0 + 0.60 * float(s["chg"]), "move": func(x: Fx.El, t: float) -> void:
		x.n.position = a + fw * minf(L, t * BIRD)
		x.n.rotation = (Basis(Vector3.UP, PI / 2 - y0) * Basis(Vector3(0, 0, 1), 0.22 * sin(t * 16.0) if big else t * 14.0)).get_euler()})

func shot_end(s: Dictionary) -> void:
	if s.has("bird"):
		_bird_on(s)
	if str(s["h"].hid) == "harborlight" and s.get("string", null) != null:      # the lantern swings home along the rope
		var far := P(s["sh"]["pos"], 0.62)
		var h = s["h"]
		f.lv = LV["guard"]
		f.thing("lantern", far, 0.62, {"how": "", "size": 1.35, "melt": true, "out": 0.16, "move": func(x: Fx.El, t: float) -> void:
			var k: float = clampf((t - 0.08) / 0.50, 0.0, 1.0)
			x.n.position = far.lerp(_at(h, far) + Vector3(0, 1.0, 0), k * k) - Vector3(0, 0.25 * sin(k * PI), 0)
			x.n.rotation = Vector3(0, 0, 0.6 * sin(t * 12.0))})
	if s.get("string", null) != null:
		f.drop(s["string"])
	for e in s.get("more", []):
		f.drop(e)
	if str(s["h"].hid) == "anchor":
		_caught(s)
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
	var id: String = str(h.hid)
	if not id in ["aegis", "blade", "frost", "anchor", "rail", "breakwater", "bedrock"]:
		super(h, d, strong)
		return
	var c := pal(id)
	var left: bool = int(h.stats.get("atk_fired", 0)) % 2 == 0
	var sg: float = 1.0 if left else -1.0
	var y0: float = d.angle()
	var R: float = h.melee_reach() * 0.01
	var arc: float = h.melee_arc()
	var sec: float = 0.24 if not strong else 0.34
	var k0: float = 1.0 if not strong else 1.35
	f.lv = LV["basic"]
	# the air he cuts: thin, it says how far and how wide; what does the cutting is his own
	f.cut(P(h.position, 0.50), y0, R, arc, sec, c, {"flip": 1.0 if left else 0.0, "inner": 0.80, "e": 1.0 if not strong else 1.6, "body": 0.35, "halo": 0.15, "main": true})
	var on := func(t: float, q: float) -> Vector3:          # along the arc, q = share of the reach
		var u: float = 1.0 - pow(1.0 - clampf(t / (sec * 0.62), 0.0, 1.0), 2.0)
		return P(h.position, 0.62) + dir(y0 + sg * arc * (0.5 - u)) * R * q
	var out := {"how": "", "melt": true, "out": sec * 0.45}
	match id:
		"blade":                             # a small moon and two petals
			f.thing("moon", P(h.position), sec, out.merged({"size": R * 0.95 * k0, "move": func(x: Fx.El, t: float) -> void:
				x.n.position = on.call(t, 0.62)
				x.n.rotation = Vector3(-PI / 2 + 0.25, -y0 + sg * arc * (minf(t / (sec * 0.62), 1.0) - 0.5) + PI, 0)}))
			_toss("petal", P(h.position, 0.6) + d3(d) * R * 0.7, 0.7, 3, 1.0, y0, 1.2, 0.6, 0.4, 0.1)
		"aegis":                             # the crest at the end of the stroke
			f.thing("shield", P(h.position), sec + 0.06, out.merged({"size": 0.50 * k0, "move": func(x: Fx.El, t: float) -> void:
				x.n.position = on.call(t, 0.80) - Vector3(0, 0.05, 0)
				x.n.rotation = (_basis(y0) * Basis(Vector3.RIGHT, -1.0)).get_euler()}))
		"frost":                             # ice stands up where the hammer has been
			_along("ice", 4 if not strong else 6, h, y0, sg, R * 0.84, arc, 0.42 * k0, sec + 0.22)
		"bedrock":
			_along("slab", 3 if not strong else 5, h, y0, sg, R * 0.84, arc, 0.46 * k0, sec + 0.22)
			_stones(P(h.position) + d3(d) * R * 0.8, 4, 1.6, 2.6, 0.8)
		"anchor":                            # the chain he swings it on
			_links(func(t: float) -> PackedVector3Array:
				var pts := PackedVector3Array()
				for i in 6:
					pts.append(P(h.position, 0.62).lerp(on.call(maxf(0.0, t - 0.012 * (5 - i)), 0.95), i / 5.0))
				return pts, sec, {"most": 14, "shadow": false})
			f.sparks(P(h.position, 0.5) + d3(d) * R * 0.85, "stone", 4, 0.35, [c[1], c[2], pal("_film")[2], pal("_film")[3]], {"speed": 2.4, "up": 2.0, "grav": -10.0, "lit": 1.0, "face": 0.0, "size": 0.7})
		"rail":                              # a straight blow with the magnet, one bolt comes loose
			f.thing("magnet", P(h.position), sec, out.merged({"size": 0.62 * k0, "move": func(x: Fx.El, t: float) -> void:
				x.n.position = P(h.position, 0.66) + d3(d) * R * (0.35 + 0.42 * (1.0 - pow(1.0 - clampf(t / 0.09, 0.0, 1.0), 2.0))) + dir(y0 + PI / 2) * 0.16 * sg
				x.n.rotation = Vector3(0, PI / 2 - y0, 0)}))
			_toss("screw", P(h.position, 0.6) + d3(d) * R * 0.8, 0.8, 2, 0.8, y0, 0.9, 0.6, 0.7)
		"breakwater":                        # the gate swings through, flat side first
			f.thing("gate", P(h.position), sec, out.merged({"size": 0.70 * k0, "move": func(x: Fx.El, t: float) -> void:
				var q: Vector3 = on.call(t, 0.70)
				x.n.position = q - Vector3(0, 0.55, 0)
				x.n.rotation = Vector3(0, PI / 2 - atan2(q.z - P(h.position).z, q.x - P(h.position).x), 0)}))
	f.lv = {}

static func d3(d: Vector2) -> Vector3:
	return Vector3(d.x, 0, d.y).normalized()

## things that come up one after the other along the arc of a blow
func _along(name: String, n: int, h, y0: float, sg: float, r: float, arc: float, size: float, sec: float) -> void:
	var p := P(h.position)
	f.flock(name, n, sec, func(i: int, t: float) -> Transform3D:
		var u: float = (i + 0.5) / n
		var k: float = clampf((t - 0.10 * u) / 0.07, 0.0, 1.0)
		var b: float = smoothstep(sec - 0.14, sec, t)
		var a: float = y0 + sg * arc * (0.5 - u)
		return Transform3D(_basis(a, maxf(size * (0.8 + 0.3 * sin(u * PI)) * (0.001 if k <= 0.0 else 1.0), 0.001)) * Basis(Vector3.RIGHT, 0.45), p + dir(a) * r + Vector3(0, (0.20 if name == "slab" else 0.0) - size * (1.0 - k) - size * 1.1 * b, 0)), {"shadow": false})

## everything a hero throws, loaded before the match starts: otherwise the first cast of the match would wait for the disk
const USES := {"aegis": ["shield"], "blade": ["petal", "moon"], "lumen": ["feather", "wingl", "wingr"], "frost": ["ice", "icewall", "berg"], "ember": ["rock", "chunk"], "tide": ["fish", "whale"], "anchor": ["anchor", "link"],
	"falcon": ["plume", "dive", "hawk"], "echo": ["cat", "phones", "note", "catring", "catline", "tape"], "rail": ["magnet", "gear", "screw"], "drift": ["pixel", "pixel2"], "seer": ["star", "thread", "hoop"], "breakwater": ["gate"],
	"cinderline": ["rope", "hydrant", "pike"], "harborlight": ["lantern", "tower", "cord", "chunk"], "bedrock": ["boulder", "slab", "fist"], "downpour": ["duck"], "banner": ["flag", "horn", "petal"]}
static func ready_for(hids: Array) -> void:
	for id in hids:
		for n in USES.get(str(id), []):
			Fx.thing_mesh(n)
			Fx.thing_mat(n)

## what a basic attack throws: the small version of the thing
const BOLT := {"tide": ["fish", 1.15, "swim"], "downpour": ["duck", 0.62, "roll"], "ember": ["chunk", 1.35, "roll"], "cinderline": ["rope", 1.15, "roll"], "lumen": ["feather", 0.60, "dart"], "falcon": ["plume", 0.62, "dart"],
	"echo": ["note", 0.85, "up"], "drift": ["pixel", 2.2, "roll"], "seer": ["star", 0.95, "wheel"], "harborlight": ["lantern", 0.62, "up"], "banner": ["flag", 0.42, "lance"]}
func bolt_head(ow, b: Dictionary, p: Vector3, c: Array, sc: Color) -> Fx.El:
	var id: String = str(ow.hid) if ow != null and is_instance_valid(ow) else ""
	if not BOLT.has(id):
		return super(ow, b, p, c, sc)
	var yaw: float = (b["dir"] as Vector2).angle()
	var how: String = BOLT[id][2]
	return f.thing(BOLT[id][0], p, 9.0, {"held": true, "how": "", "size": BOLT[id][1], "move": func(x: Fx.El, t: float) -> void:
		x.n.position = P(b["pos"], 0.72)
		x.n.rotation = _spin(how, yaw, t)})

static func _spin(how: String, yaw: float, t: float) -> Vector3:
	match how:
		"swim": return Vector3(0.25 * sin(t * 20.0), PI / 2 - yaw, 0)
		"roll": return Vector3(t * 13.0, PI / 2 - yaw, 0)
		"dart": return (Basis(Vector3.UP, PI / 2 - yaw) * Basis(Vector3(0, 0, 1), t * 9.0)).get_euler()
		"up": return Vector3(0, 0, 0.35 * sin(t * 16.0))
		"wheel": return Vector3(-0.9, 0, t * 12.0)
	return _lance(yaw)

func bolt_end(p: Vector2, yaw: float, c: Array) -> void:
	f.lv = LV["basic"]
	f.card("hit", P(p, 0.72), 1.15, 0.13, c, {"from": 0.5, "grow": 0.04, "a0": yaw, "halo": 0.9})
	f.sparks(P(p, 0.72), "needle", 4, 0.22, c, {"speed": 3.6, "up": 1.2, "yaw": yaw + PI, "cone": 1.0, "size": 0.7})
	f.lv = {}

func knocked_out(p: Vector2, col: Color) -> void:
	var c := [Color.WHITE, col.lightened(0.35), col, Color("2a1c4a")]
	f.card("hit", P(p, 0.8), 5.0, 0.24, c, {"from": 0.4, "grow": 0.05, "e": 2.4, "halo": 1.0})
	f.smoke(P(p), 9, 0.8, pal("_film"), {"spread": 1.1, "size": 0.9, "up": 0.7, "dens": 0.6})
	f.sparks(P(p, 0.6), "star5", 9, 0.95, c, {"speed": 3.0, "up": 6.5, "face": 0.0, "size": 1.5})
	f.sparks(P(p, 0.4), "needle", 18, 1.2, c, {"speed": 0.35, "up": 3.6, "grav": 0.0, "r0": 0.5, "stagger": 0.5, "size": 1.2})
	f.lamp(P(p, 1.4), col, 4.0, 4.5, 0.35)

func _line(p: Vector3, r: float, side: Color, life := 0.55) -> void:         # the true edge
	f.decal(Fx.GLOW, p, r, life, [side, side, side, side], {"side": side, "pw": 0.0})

## the things of an area leave with it
func zone_end(s: Dictionary) -> void:
	super(s)
	for e in s.get("things", []):
		if str((s["z"] as Dictionary).get("kind", "zone")) == "delay":
			f.drop(e)
		else:
			f.let_go(e, 0.40)

func _zone(h, z: Dictionary) -> Dictionary:
	match "%s_%s_%s" % [str(h.hid), str((z["ctx"] as Dictionary).get("s", "r")), str(z["kind"])]:
		"ember_q_delay": return _ember_wait(h, z)
		"ember_r_delay": return _ember_fall(h, z)
		"ember_r_zone": return _ember_burn(h, z)
		"tide_q_zone":
			return _tide_pool(h, z)
		"anchor_r_delay": return _anchor_wait(h, z)
		"lumen_q_delay": return _lumen_wait(h, z)
		"falcon_q_delay": return _falcon_wait(h, z)
		"echo_r_zone": return _echo_stage(h, z)
		"rail_r_zone": return _rail_field(h, z)
		"breakwater_q_delay": return _breakwater_wait(h, z)
		"cinderline_q_delay": return _cinderline_wait(h, z)
		"bedrock_r_delay": return _bedrock_wait(h, z)
		"downpour_r_zone": return _downpour_rain(h, z)
		"banner_w_zone": return _banner_field(h, z)
	return super.zone_new(h, z)

func _edge(p: Vector3, r: float, side: Color) -> Fx.El:                       # the true edge of an area that stays
	return f.decal(Fx.GLOW, p, r, 1.0, [side, side, side, side], {"held": true, "side": side, "pw": 0.0})

func shot_new(h, sh: Dictionary) -> Dictionary:
	f.lv = _level(str(h.hid), str((sh["ctx"] as Dictionary).get("s", "w")))
	var s := super(h, sh)
	var id: String = str(h.hid) + "_" + str((sh["ctx"] as Dictionary).get("s", "w"))
	if id in ["frost_w", "bedrock_w"]:      # what he sends comes out of the ground, one after the other (shot_move)
		_bare(s)
		s["row"] = {"name": "ice", "step": 0.58, "next": 0.5, "size": 0.86, "sec": 1.05} if id == "frost_w" else {"name": "boulder", "step": 0.80, "next": 0.5, "size": 0.72, "sec": 1.25}
	elif id in ["ember_w", "anchor_w", "cinderline_r"]:        # the thing itself flies
		f.drop(s["head"])
		var ce: Dictionary = (s["cfg"] as Dictionary).duplicate()
		ce.erase("bits")
		ce["head"] = "thing"
		s["cfg"] = ce
		var turn := Vector3(0, PI / 2 - float(s["yaw"]), 0)
		if id == "ember_w":
			s["head"] = f.thing("rock", P(sh["pos"], 0.75), 9.0, {"held": true, "how": "", "size": (0.62 + 0.55 * float(s["chg"])) * maxf(0.8, float(s["wide"])), "move": func(x: Fx.El, t: float) -> void:
				x.n.position = P(sh["pos"], 0.75)
				x.n.rotation = turn + Vector3(0, 0, t * 9.0)})
		elif id == "anchor_w":
			s["head"] = f.thing("anchor", P(sh["pos"], 0.75), 9.0, {"held": true, "how": "", "size": 0.80, "move": func(x: Fx.El, _t: float) -> void:
				x.n.position = P(sh["pos"], 0.75) - dir(float(s["yaw"])) * 0.9
				x.n.rotation = (Basis(Vector3.UP, turn.y) * Basis(Vector3.RIGHT, -PI / 2)).get_euler()})
			f.drop(s["chain"])
			s["chain"] = null
			s["string"] = _links(func(_t: float) -> PackedVector3Array: return PackedVector3Array([P(h.position, 0.75), P(sh["pos"], 0.75) - dir(float(s["yaw"])) * 0.8]), 9.0, {"held": true, "most": 60})
		else:
			s["head"] = f.thing("pike", P(sh["pos"], 0.80), 9.0, {"held": true, "how": "", "size": 2.2, "move": func(x: Fx.El, _t: float) -> void:
				x.n.position = P(sh["pos"], 0.80)
				x.n.rotation = turn})
			s["string"] = _rope(func(t: float) -> PackedVector3Array:
				var a := P(h.position, 0.72)
				var b := P(sh["pos"], 0.80) - dir(float(s["yaw"])) * 1.2
				var out := PackedVector3Array()
				for i in 17:
					out.append(a.lerp(b, i / 16.0) + Vector3(0, 0.12 * sin(i * 1.3 - t * 30.0), 0) + dir(float(s["yaw"]) + PI / 2) * 0.16 * sin(i * 0.9 - t * 24.0))
				return out, 9.0, {"held": true, "fat": 1.4, "most": 48})
	elif id in ["cinderline_w", "downpour_q"]:       # the rope and the ducks are thrown by the cast; nothing else flies
		f.drop(s["head"])
		f.drop(s["tail"])
		for b in s.get("bullets", []):
			f.drop(b[0])
		s["head"] = null
		s["tail"] = null
		s.erase("bullets")
		s["cfg"] = {"head": ""}
	elif id in ["falcon_w", "falcon_r"]:      # the bullet is a falcon: small and folded, or huge with open wings
		_bare(s)
		var big: bool = id == "falcon_r"
		var y0: float = float(s["yaw"])
		s["bird"] = 0.0                      # how far it has come: it follows the bullet, the eye would not see it otherwise
		s["head"] = f.thing("hawk" if big else "dive", P(sh["pos"], 0.9), 9.0, {"held": true, "how": "", "size": 1.75 if big else 1.0 + 0.60 * float(s["chg"]), "move": func(x: Fx.El, t: float) -> void:
			x.n.position = _bird_at(s, big)
			x.n.rotation = (Basis(Vector3.UP, PI / 2 - y0) * Basis(Vector3(0, 0, 1), 0.22 * sin(t * 16.0) if big else t * 14.0)).get_euler()})
	elif id == "seer_w":                 # a star flies ahead, two more on the line behind it
		_bare(s)
		var fw := dir(float(s["yaw"]))
		var sd := dir(float(s["yaw"]) + PI / 2)
		var p0: Vector3 = s["p0"]
		var pts := func(t: float) -> PackedVector3Array:
			var q := P(sh["pos"], 0.80)
			var run: float = P(sh["pos"]).distance_to(p0)
			return PackedVector3Array([q, q - fw * minf(run, 0.85) + sd * 0.34 * sin(t * 9.0 + 1.0), q - fw * minf(run, 1.75) - sd * 0.34 * sin(t * 9.0), q - fw * minf(run, 2.5) + sd * 0.25 * sin(t * 9.0)])
		s["head"] = f.thing("star", P(sh["pos"], 0.8), 9.0, {"held": true, "how": "", "size": 1.75, "move": func(x: Fx.El, t: float) -> void:
			x.n.position = P(sh["pos"], 0.80)
			x.n.rotation = Vector3(-0.9, 0, t * 9.0)})
		s["more"] = [f.string("thread", 0.30, 9.0, pts, {"held": true, "most": 12, "shadow": false}), f.flock("star", 3, 9.0, func(i: int, t: float) -> Transform3D:
			return Transform3D(Basis(Vector3.RIGHT, -0.9) * Basis(Vector3(0, 0, 1), t * 5.0 + i) * Basis.from_scale(Vector3.ONE * (1.05 - 0.2 * i)), (pts.call(t) as PackedVector3Array)[i + 1]), {"held": true})]
	elif id == "banner_q":               # the flag itself charges, point first
		_bare(s)
		var y1: float = float(s["yaw"])
		s["head"] = f.thing("flag", P(sh["pos"], 0.8), 9.0, {"held": true, "how": "", "size": 1.05, "move": func(x: Fx.El, _t: float) -> void:
			x.n.position = P(sh["pos"], 0.85) - dir(y1) * 1.9
			x.n.rotation = _lance(y1)})
		s["tail"] = f.ribbon(Fx.TAIL, s["p0"], s["p0"], 0.55, 1.0, pal("_gold"), {"held": true})
		s["cfg"] = {"head": "", "len": 2.4}
	elif id == "echo_q":                 # the call is shaped like her: three outlines of a cat, ears first
		_bare(s)
		var y2: float = float(s["yaw"])
		var w: float = maxf(1.0, float(s["wide"]) * 1.15)
		var q0: Vector3 = s["p0"]
		s["more"] = [f.flock("catring", 3, 9.0, func(i: int, t: float) -> Transform3D:
			var back: float = minf(P(sh["pos"]).distance_to(q0), 0.62 * i)
			var z1: float = w * (1.25 - 0.27 * i) * (1.0 + 0.08 * sin(t * 30.0 + i))
			return Transform3D(_flat(y2, z1), P(sh["pos"], 0.55 - 0.05 * i) - dir(y2) * back), {"held": true})]
	elif id == "harborlight_q":          # the lantern runs out on its rope
		_bare(s)
		s["head"] = f.thing("lantern", P(sh["pos"], 0.7), 9.0, {"held": true, "how": "", "size": 1.35, "move": func(x: Fx.El, t: float) -> void:
			x.n.position = P(sh["pos"], 0.62)
			x.n.rotation = Vector3(0.35 * sin(t * 13.0), 0, 0.5 * sin(t * 11.0))})
		s["string"] = f.string("cord", 0.30, 9.0, func(t: float) -> PackedVector3Array:
			var a := P(h.position, 1.15)
			var b := P(sh["pos"], 1.05)
			var out := PackedVector3Array()
			for i in 13:
				out.append(a.lerp(b, i / 12.0) + Vector3(0, 0.10 * sin(i * 1.1 - t * 26.0) * sin(i / 12.0 * PI), 0))
			return out, {"held": true, "most": 40, "shadow": false})
	f.lv = {}
	return s

# ============================================================ 标志物 (docs/design/技能标志设计.md)
## Every hero has one thing, and his skills are what this thing does. No shared rings, no shared domes: only the edge of the range
## in the colour of the side, the flash of the blow and the marks of the states are the same for all.
const FIRE_HOT := ["fff8d8", "ffb52e", "f4481a", "64131f"]

static func _basis(yaw: float, size := 1.0) -> Basis:                        # a thing that looks along `yaw`
	return Basis(Vector3.UP, PI / 2 - yaw).scaled(Vector3.ONE * size)

func _foes_in(h, p: Vector3, r: float) -> Array:
	return vw.gm.heroes.filter(func(u) -> bool: return u.team != h.team and not u.dead and P(u.position).distance_to(p) <= r + 0.4)

## the place next to it where no hero stands: things make room, they never sit on anybody
func _beside(p: Vector3, room: float) -> Vector3:
	for u in vw.gm.heroes:
		if u.dead:
			continue
		var d: Vector3 = p - P(u.position)
		d.y = 0.0
		var l := d.length()
		if l < room:
			p += (d / l if l > 0.01 else Vector3.BACK) * (room - l)
	return p

## water that has been hit: a crown of drops and a card of spray, small
func _spray(p: Vector3, size: float, c: Array, n := 13) -> void:
	f.card("splash", p + Vector3(0, 0.45 * size, 0), 1.7 * size, 0.42, c, {"from": 0.35, "grow": 0.10, "hold": 0.15, "e": 1.3, "body": 0.5})
	f.sparks(p + Vector3(0, 0.15, 0), "drop", n, 0.65, c, {"speed": 2.6 * size, "up": 4.6, "grav": -12.0, "size": 1.2})

# ------------------------------------------------------------ 潮歌: a whale and her fish
func _tide(e: Ev) -> bool:
	match e.s + e.ev:
		"wcast":                             # the shoal leaps over to the one who needs it
			if e.tgt == null or e.tgt == e.h:
				return true
			var a := e.a + Vector3(0, 0.9, 0)
			var u = e.tgt
			f.flock("fish", 5, 0.42, func(i: int, t: float) -> Transform3D:
				var k: float = clampf((t - 0.03 * i) / 0.28, 0.0, 1.0)
				var b: Vector3 = P(u.position, 0.7) if is_instance_valid(u) else e.b
				var sd := dir(e.yaw + PI / 2) * (0.22 * (i - 2))
				var q := a.lerp(b, k) + sd + Vector3(0, 1.1 * sin(k * PI) + 0.12 * (i % 2), 0)
				var bs := _basis(e.yaw, 1.7 * (0.001 if k <= 0.0 or k >= 1.0 else 1.0)) * Basis(Vector3.RIGHT, -0.9 * cos(k * PI))
				return Transform3D(bs, q))
			_spray(a - Vector3(0, 0.3, 0), 0.7, e.c, 9)
		"whit":                              # and swims round him, up and up
			if e.tgt == null or not is_instance_valid(e.tgt):
				return true
			var t0 = e.tgt
			f.flock("fish", 6, 1.05, func(i: int, t: float) -> Transform3D:
				var k: float = t / 1.05
				var a2: float = TAU * i / 6.0 + t * 7.5
				var c0: Vector3 = P(t0.position) if is_instance_valid(t0) else e.p
				var s: float = 1.60 * smoothstep(0.0, 0.10, k) * (1.0 - smoothstep(0.80, 1.0, k))
				return Transform3D(_basis(a2 + PI / 2, maxf(s, 0.001)) * Basis(Vector3.RIGHT, -0.35), c0 + dir(a2) * 0.85 + Vector3(0, 0.25 + 1.25 * k + 0.10 * sin(t * 9.0 + i), 0)))
			_spray(e.p, 1.0, e.c, 13)
			_follow(f.sparks(e.p, "plus", 6, 0.95, pal("_heal"), {"speed": 0.25, "up": 2.2, "grav": 0.0, "r0": 0.55, "face": 2.0, "stagger": 0.35, "size": 1.35}), t0)
		"rhit":                              # the whale comes up behind her, turns over and falls back; the sea runs out from under it
			var back := e.p + Vector3(0, 0, -1.15)
			f.thing("whale", back, 1.05, {"how": "", "size": 1.45, "move": func(x: Fx.El, t: float) -> void:
				var k: float = clampf(t / 0.95, 0.0, 1.0)
				x.n.position = back + Vector3(lerpf(-1.5, 1.5, k), -2.0 + 3.9 * sin(minf(k * 1.12, 1.0) * PI), 0)
				x.n.rotation = Vector3(0, PI / 2, 0)
				x.n.rotation = (Basis(Vector3(0, 0, 1), lerpf(1.15, -1.15, k)) * Basis(Vector3.UP, PI / 2) * Basis(Vector3(0, 0, 1), 0.35 * sin(k * PI))).get_euler()})
			f.ground("wave", e.p, e.r, 0.95, e.c, {"from": 0.10, "grow": 0.62, "hold": 0.35, "e": 1.15, "body": 0.45, "halo": 0.35, "main": true})
			var wv := f.wall(1, e.p, e.r, 1.0, 0.85, e.c, {"grow": 0.05, "al0": 0.55})
			var R := e.r
			wv.tick = func(x: Fx.El, _d: float) -> void:
				var q := R * lerpf(0.10, 1.0, Fx_ease(x.t / 0.62))
				x.n.scale = Vector3(q, 1.0, q)
				x.m.set_shader_parameter("rad", q)
			for i in 2:
				f.card("splash", back + Vector3(-1.3 if i == 0 else 1.5, 1.45, -0.4), 2.8, 0.55, e.c, {"from": 0.3, "grow": 0.12, "hold": 0.2, "e": 1.3, "body": 0.5, "delay": 0.02 if i == 0 else 0.80})
			f.sparks(e.p + Vector3(0, 0.3, 0), "drop", 26, 0.95, e.c, {"speed": 9.0, "up": 5.5, "grav": -11.0, "size": 1.6})
			_each_ally(e, e.r, func(u) -> void:                # one fish for every friend
				f.flock("fish", 3, 0.95, func(i: int, t: float) -> Transform3D:
					var a2: float = TAU * i / 3.0 + t * 7.0
					var s: float = 1.45 * smoothstep(0.0, 0.10, t) * (1.0 - smoothstep(0.75, 0.95, t))
					return Transform3D(_basis(a2 + PI / 2, maxf(s, 0.001)), (P(u.position) if is_instance_valid(u) else e.p) + dir(a2) * 0.8 + Vector3(0, 0.3 + 0.9 * t, 0)))
				_follow(f.sparks(P(u.position), "plus", 4, 0.95, pal("_heal"), {"speed": 0.25, "up": 2.2, "grav": 0.0, "r0": 0.55, "face": 2.0, "stagger": 0.35, "size": 1.35}), u))
			_line(e.p, e.r, e.side, 0.9)
		_:
			return false
	return true

func _tide_pool(h, z: Dictionary) -> Dictionary:               # the shoal hunts in a circle, backs and fins out of the water
	var c := pal("tide")
	var p := P(z["pos"])
	var r: float = float(z["r"]) * 0.01
	_spray(p, 1.5, c)
	var fl := f.flock("fish", 9, 1.0, func(i: int, t: float) -> Transform3D:
		var ring: int = 0 if i < 5 else 1
		var rr: float = r * (0.84 if ring == 0 else 0.50)
		var a: float = -TAU * (i / 5.0 if ring == 0 else i / 4.0) - t * (2.3 + 0.7 * ring)
		var s: float = (2.5 - 0.35 * ring) * smoothstep(0.0, 0.30, t)
		var y: float = 0.06 + 0.16 * maxf(0.0, sin(t * 5.0 + i * 1.7))
		return Transform3D(_basis(a - PI / 2, maxf(s, 0.001)) * Basis(Vector3.RIGHT, -0.5 * cos(t * 5.0 + i * 1.7)), _beside(p + dir(a) * rr, 0.70) + Vector3(0, y, 0)), {"held": true})
	return {"z": z, "h": h, "tick": Callable(), "acc": 0.0, "things": [fl], "els": [f.ground("swirl", p, r, 1.0, c, {"held": true, "spin": -2.0, "from": 0.25, "grow": 0.22, "e": 0.95, "body": 0.55, "halo": 0.3, "main": true}), _edge(p, r, vw.side_col(h.team)),
		f.sparks(p + Vector3(0, 0.15, 0), "drop", 13, 0.8, c, {"held": true, "loop": 1.0, "speed": -1.2, "up": 1.6, "grav": -4.0, "drag": 0.0, "r0": r * 0.9, "swirl": -2.2, "size": 1.0})]}

# ------------------------------------------------------------ 岸垒: floodgates. Nothing of his is round
## gates side by side from a to b, standing up out of the ground (or falling on it)
func _gates(a: Vector3, b: Vector3, sec: float, o := {}) -> void:
	var L := a.distance_to(b)
	var n: int = maxi(1, int(round(L / float(o.get("wide", 1.25)))))
	var d := (b - a) / n
	var rot := atan2(-d.z, d.x)
	var fold: float = float(o.get("fold", 0.0))          # a row that stands like a screen, so that its face is seen from every side
	for i in n:
		f.thing("gate", a + d * (i + 0.5) + Vector3(0, float(o.get("low", 0.0)), 0), sec, {"how": o.get("how", "rise"), "size": d.length() / 1.06, "rot": rot + (fold if i % 2 == 0 else -fold), "in": 0.12, "out": 0.20, "deep": 1.25, "from": 4.0, "delay": float(o.get("delay", 0.0)) + 0.025 * absf(i - (n - 1) * 0.5)})

func _breakwater(e: Ev) -> bool:
	match e.s + e.ev:
		"whit":                              # two leaves swing shut before him
			var h = e.h
			var y0 := float(h.face)
			for s in [-1.0, 1.0]:
				f.thing("gate", e.p, 0.75, {"how": "rise", "size": 1.15, "in": 0.07, "move": func(x: Fx.El, t: float) -> void:
					var k: float = 1.0 - pow(1.0 - clampf(t / 0.13, 0.0, 1.0), 2.0)
					var fw := dir(y0)
					var sd: Vector3 = dir(y0 + PI / 2) * float(s)
					var hinge: Vector3 = P(h.position) + fw * 0.55 + sd * 1.05
					var open: float = lerpf(1.45, 0.55, k)            # 0 = shut
					var along: Vector3 = -sd * cos(open) + fw * sin(open)
					x.n.position = hinge + along * 0.60
					x.n.rotation = Vector3(0, atan2(-along.z, along.x), 0)})
			f.card("hit", e.p + dir(y0) * 0.95 + Vector3(0, 0.7, 0), 2.6, 0.14, e.c, {"from": 0.4, "grow": 0.04, "halo": 1.0, "delay": 0.11})
			f.sparks(e.p + dir(y0) * 0.9 + Vector3(0, 0.3, 0), "drop", 18, 0.6, e.c, {"speed": 4.0, "up": 3.6, "grav": -12.0, "yaw": y0, "cone": 1.1, "size": 1.3})
			_dust(e.p + dir(y0) * 0.8, 1.2, 9, 0.28)
			_line(e.p, e.r, e.side, 0.5)
		"qhit":                              # a piece of the dam shoots up through the floor
			var d := dir(e.yaw + PI / 2)
			_gates(e.p - d * e.r * 0.86, e.p + d * e.r * 0.86, 0.62, {"wide": 1.0, "fold": 0.5})
			for i in 3:
				f.sparks(e.p + d * e.r * 0.6 * (i - 1) + Vector3(0, 0.3, 0), "drop", 13, 0.75, e.c, {"speed": 3.4, "up": 6.0, "grav": -13.0, "size": 1.4})
			f.lane(Fx.L_WATER, e.p - d * e.r * 0.95, e.p + d * e.r * 0.95, 1.5, 0.55, e.c, {"grow": 0.08, "prio": -3})
			f.card("hit", e.p + Vector3(0, 0.6, 0), 3.0, 0.16, e.c, {"from": 0.4, "grow": 0.05, "halo": 1.0})
			_dust(e.p, e.r, 13, 0.32)
			_line(e.p, e.r, e.side, 0.6)
		"rhit":                              # four walls fall, and the lock between them fills
			var q: float = e.r * 0.72
			var ux := dir(0.0)
			var uz := dir(PI / 2)
			var P4 := [e.p - ux * q - uz * q, e.p + ux * q - uz * q, e.p + ux * q + uz * q, e.p - ux * q + uz * q]
			for i in 4:
				_gates(P4[i], P4[(i + 1) % 4], 1.25, {"how": "drop", "delay": 0.03 * i, "wide": 1.4, "low": -0.85 if i == 2 else 0.0 if i == 0 else -0.35})
			f.lane(Fx.L_WATER, e.p - ux * q, e.p + ux * q, q * 2.0, 1.30, e.c, {"grow": 0.10, "prio": -3})
			for i in 4:
				f.sparks(P4[i].lerp(P4[(i + 1) % 4], 0.5) + Vector3(0, 0.2, 0), "drop", 13, 0.8, e.c, {"speed": 3.0, "up": 6.5, "grav": -13.0, "size": 1.5, "delay": 0.10})
				_dust(P4[i], 0.8, 6, 0.30)
			f.card("hit", e.p + Vector3(0, 0.8, 0), 4.2, 0.18, e.c, {"from": 0.4, "grow": 0.05, "halo": 1.0, "e": 2.0})
			_line(e.p, e.r, e.side, 1.1)
			f.lamp(e.p + Vector3(0, 1.6, 0), e.c[1], 3.5, 6.0, 0.4)
		_:
			return false
	return true

func _breakwater_wait(h, z: Dictionary) -> Dictionary:         # a seam opens in the floor where the gates will come up
	var c := pal("breakwater")
	var p := P(z["pos"])
	var r: float = float(z["r"]) * 0.01
	var d := dir(atan2(p.z - P(h.position).z, p.x - P(h.position).x) + PI / 2)
	return {"z": z, "h": h, "tick": Callable(), "acc": 0.0, "els": [f.lane(Fx.L_WATER, p - d * r * 0.95, p + d * r * 0.95, 0.9, 1.0, c, {"held": true, "grow": float(z["dur"]), "prio": -3}), _edge(p, r, vw.side_col(h.team)),
		f.sparks(p, "drop", 13, 0.3, c, {"held": true, "loop": 1.0, "speed": 0.3, "up": 3.0, "grav": -9.0, "r0": r * 0.8, "size": 1.0})]}

# ------------------------------------------------------------ 疾雨: rubber ducks
func _downpour(e: Ev) -> bool:
	var y := Vector3(0, 0.72, 0)
	match e.s + e.ev:
		"wdash":                             # one duck for every turn she rolls over
			var L := e.a.distance_to(e.b)
			for i in 5:
				f.thing("duck", e.a.lerp(e.b, i / 5.0) + dir(e.yaw + PI / 2) * (0.22 if i % 2 == 0 else -0.22), 1.3 + 0.05 * i, {"size": 0.95, "delay": 0.035 * i * L / 3.2, "rot": PI / 2 - e.yaw + f.rng.randf_range(-0.7, 0.7), "in": 0.14, "out": 0.18})
			f.sparks(e.a + Vector3(0, 0.3, 0), "drop", 13, 0.55, e.c, {"speed": 3.2, "up": 3.4, "grav": -11.0, "yaw": e.yaw + PI, "cone": 0.9, "size": 1.2})
		"whit":                              # and one to every side
			_ducks_out(e.p, e.r, 8, 0.85, 0.9)
			f.sparks(e.p + y, "needle", 26, 0.26, e.c, {"speed": 9.0, "up": 0.3, "grav": 0.0, "drag": 1.0, "size": 1.4, "r0": 0.4, "ring": 1.0, "stagger": 0.12})
			_spray(e.p, 1.0, e.c)
			_line(e.p, e.r, e.side, 0.35)
		"qcast":                             # two jets of water, ducks swept along
			var m := e.a + dir(e.yaw) * 0.85 + y
			f.stroke(m, m + dir(e.yaw) * 7.4, 1.15, 0.44, e.c, {"pic": "volley", "wipe": 0.42, "hold": 0.20, "e": 1.5, "body": 0.55, "main": true})
			var off := range(7).map(func(_i): return Vector2(f.rng.randf_range(-0.55, 0.55), f.rng.randf()))
			f.flock("duck", 7, 0.62, func(i: int, t: float) -> Transform3D:
				var o: Vector2 = off[i]
				var k: float = clampf((t - 0.022 * i) / 0.34, 0.0, 1.0)
				var s: float = 0.001 if k <= 0.0 else 0.90 * (1.0 - smoothstep(0.50, 0.62, t))
				var hop: float = 0.35 * absf(sin(k * 9.0 + o.y * 3.0)) * (1.0 - 0.5 * k)
				return Transform3D(_basis(e.yaw, s) * Basis(Vector3.RIGHT, t * 14.0 + o.y * 6.0), m + dir(e.yaw) * 7.6 * k + dir(e.yaw + PI / 2) * o.x + Vector3(0, hop - 0.3 * k, 0)))
			for i in 2:
				f.card("hit", m + dir(e.yaw + PI / 2) * (0.24 if i == 0 else -0.24), 1.3, 0.10, e.c, {"from": 0.5, "grow": 0.03, "halo": 0.9, "delay": 0.05 * i})
		"qhit":                              # it bounces off with a squeak
			f.card("hit", e.p + y, 1.9, 0.14, e.c, {"from": 0.4, "grow": 0.04, "halo": 1.0, "a0": e.yaw})
			var side := f.rng.randf_range(-0.8, 0.8)
			f.thing("duck", e.p + y, 0.75, {"how": "", "size": 1.15, "move": func(x: Fx.El, t: float) -> void:
				x.n.position = e.p + dir(e.yaw + PI + side) * 1.7 * t + Vector3(0, maxf(0.02, 0.8 + 3.6 * t - 8.5 * t * t), 0)
				x.n.rotation = Vector3(t * 11.0, -e.yaw, t * 7.0) if t < 0.52 else Vector3(0, -e.yaw, 0)
				x.n.set_instance_shader_parameter("melt", smoothstep(0.60, 0.75, t))})
			_spray(e.p, 0.9, e.c)
		"rcast":
			for i in 6:
				f.ribbon(Fx.TRACER, e.a + Vector3(0.16 * (i % 2 * 2 - 1), 1.3, 0), e.a + Vector3((f.rng.randf() - 0.5) * 2.0, 7.0, (f.rng.randf() - 0.5) * 2.0), 0.16, 0.18, e.c, {"delay": 0.05 * i})
		_:
			return false
	return true

func _ducks_out(p: Vector3, r: float, n: int, size: float, sec: float) -> void:
	var a0 := f.rng.randf() * TAU
	f.flock("duck", n, sec, func(i: int, t: float) -> Transform3D:
		var a: float = a0 + TAU * i / n
		var k: float = 1.0 - pow(1.0 - clampf(t / (sec * 0.55), 0.0, 1.0), 2.0)
		var s: float = size * smoothstep(0.0, 0.05, t) * (1.0 - smoothstep(sec * 0.82, sec, t))
		return Transform3D(_basis(a, maxf(s, 0.001)) * Basis(Vector3.RIGHT, -0.3 * sin(k * PI * 2.0)), p + dir(a) * r * (0.25 + 0.68 * k) + Vector3(0, 0.55 * absf(sin(k * PI * 2.0)) * (1.0 - k), 0)))

func _downpour_rain(h, z: Dictionary) -> Dictionary:           # it rains ducks. They fall, hop twice, and swim in what has gathered
	var c := pal("downpour")
	var p := P(z["pos"])
	var r: float = float(z["r"]) * 0.01
	var N := 14
	var CY := 2.0                          # every duck: fall, hop twice, swim a little, dive. Seven or eight are down at a time, or nobody would see the fight
	var at := []
	for i in N:
		var a := i * 2.39996 + f.rng.randf() * 0.4
		at.append([dir(a) * r * 0.92 * sqrt((i + 0.6) / N), 0.05 + CY * i / N, f.rng.randf() * TAU])
	for i in N:                             # which place comes first is chance, the pace is even
		var j := f.rng.randi_range(0, N - 1)
		var q = at[i][0]
		at[i][0] = at[j][0]
		at[j][0] = q
	var spot := func(i: int, n: int) -> Vector3:      # the next time it comes down somewhere else
		var v: Vector3 = at[i][0]
		return p + v.rotated(Vector3.UP, n * 2.1)
	var fl := f.flock("duck", N, 1.0, func(i: int, t: float) -> Transform3D:
		var u: float = t - float(at[i][1])
		if u < 0.0:
			return Transform3D(Basis.from_scale(Vector3.ONE * 0.001), Vector3(0, -5, 0))
		var n := int(u / CY)
		u = fmod(u, CY)
		var hh: float = 6.5 * (1.0 - pow(u / 0.32, 2.0)) if u < 0.32 else 0.75 * sin((u - 0.32) / 0.34 * PI) if u < 0.66 else 0.25 * sin((u - 0.66) / 0.22 * PI) if u < 0.88 else 0.03 * sin(t * 4.0 + i)
		var yw: float = float(at[i][2]) + (t * 0.5 if u > 0.88 else u * 5.0)
		var big: float = lerpf(1.35, 1.0, smoothstep(0.32, 0.9, u)) * (1.0 - smoothstep(1.30, 1.50, u))
		var where: Vector3 = spot.call(i, n)
		return Transform3D(_basis(yw, maxf(big, 0.001)) * Basis(Vector3.RIGHT, 0.0 if u > 0.32 else 0.5), _beside(where, 0.95) + Vector3(0, maxf(hh, 0.0) + 0.02, 0)), {"held": true})
	var done := {}
	var els := [f.ground("rain", p, r, 1.0, c, {"held": true, "spin": 0.25, "from": 0.5, "grow": 0.20, "e": 0.85, "body": 0.35, "halo": 0.2, "main": true}), _edge(p, r, vw.side_col(h.team)),
		f.sparks(p + Vector3(0, 6.0, 0), "needle", 36, 0.42, c, {"held": true, "loop": 1.0, "speed": 0.05, "up": -14.0, "grav": 0.0, "drag": 0.0, "r0": r * 0.92, "size": 1.3})]
	var s := {"z": z, "h": h, "acc": 0.0, "els": els, "things": [fl]}
	s["tick"] = func(_d: float) -> void:
		for i in N:
			var n := int(floorf((fl.t - float(at[i][1]) - 0.32) / CY))
			if n >= 0 and int(done.get(i, -1)) < n:
				done[i] = n
				f.lv = LV["field"]
				f.sparks(_beside(spot.call(i, n), 0.95) + Vector3(0, 0.05, 0), "drop", 6, 0.45, c, {"speed": 2.0, "up": 3.4, "grav": -12.0, "size": 1.2})
				f.lv = {}
	return s

# ------------------------------------------------------------ 重锚: the anchor and the chain
func _links(line: Callable, sec: float, o := {}) -> Fx.El:
	return f.string("link", 0.185, sec, line, {"twist": PI / 2, "fat": 1.15, "most": 48}.merged(o, true))

func _anchor(e: Ev) -> bool:
	match e.s + e.ev:
		"wcast":
			f.smoke(e.a, 6, 0.55, pal("_film"), {"spread": 0.8, "size": 0.6, "up": 0.25, "yaw": e.yaw + PI, "cone": 0.9})
			f.cut(e.a + Vector3(0, 0.75, 0), e.yaw, 1.5, 2.6, 0.24, e.c, {"inner": 0.62, "e": 1.1, "body": 0.25, "rz": 0.2})
		"qhit":                              # the anchor bites into the floor, the chains fly out tight to every side
			var a0 := float(e.h.face)
			var at := e.p + dir(a0) * 0.75
			f.thing("anchor", at, 0.80, {"how": "drop", "in": 0.05, "from": 1.4, "out": 0.20, "deep": 1.6, "size": 1.05, "rot3": Vector3(0.16, -a0 + 0.5, 0.20), "move": func(x: Fx.El, _t: float) -> void: x.n.position = at + Vector3(0, -0.22, 0)})
			for i in 7:
				var a := a0 + TAU * (i + 0.5) / 7.0
				_links(func(t: float) -> PackedVector3Array:
					var k: float = 1.0 - pow(1.0 - clampf(t / 0.12, 0.0, 1.0), 2.0)
					var b: float = smoothstep(0.50, 0.78, t)
					var far: float = e.r * 0.97 * k * (1.0 - b)
					var mid := e.p + dir(a) * far * 0.5 + Vector3(0, 0.10 + 0.35 * sin(clampf(t / 0.35, 0.0, 1.0) * PI), 0)
					return PackedVector3Array([e.p + Vector3(0, 0.35, 0), mid, e.p + dir(a) * far + Vector3(0, 0.08, 0)]), 0.78, {"most": 18})
			f.decal(Fx.CRACK, at, 1.1, 0.9, e.c, {"grow": 0.09, "y": 0.035, "prio": -4, "pw": 1.0})
			f.card("hit", at + Vector3(0, 0.3, 0), 3.0, 0.16, e.c, {"from": 0.4, "grow": 0.05, "halo": 1.0})
			_dust(e.p, e.r, 18, 0.40)
			f.sparks(e.p + Vector3(0, 0.2, 0), "stone", 18, 0.75, [pal("_film")[1], pal("_film")[2], pal("_film")[3], pal("_film")[3]], {"speed": 2.0 + e.r, "up": 6.0, "grav": -15.0, "lit": 1.0, "face": 0.0, "size": 1.1})
			_line(e.p, e.r, e.side, 0.6)
		"rhit":                              # the great anchor is down (it is drawn by _anchor_wait); a chain for everyone it caught
			f.decal(Fx.CRACK, e.p, e.r * 0.50, 1.3, e.c, {"grow": 0.10, "y": 0.035, "prio": -4, "pw": 1.0})
			f.card("hit", e.p + Vector3(0, 0.6, 0), 4.6, 0.20, e.c, {"from": 0.4, "grow": 0.05, "halo": 1.0, "e": 2.2})
			f.sparks(e.p + Vector3(0, 0.3, 0), "stone", 26, 0.9, [pal("_film")[1], pal("_film")[2], pal("_film")[3], pal("_film")[3]], {"speed": 5.0, "up": 8.0, "grav": -15.0, "lit": 1.0, "face": 0.0, "size": 1.5})
			_dust(e.p, e.r * 0.9, 18, 0.42)
			for u in _foes_in(e.h, e.p, e.r):
				_bind(u, P(u.position), 1.35)
				_links(func(_t: float) -> PackedVector3Array:
					var q: Vector3 = P(u.position, 0.65) if is_instance_valid(u) else e.p
					return PackedVector3Array([e.p + Vector3(0, 1.5, -1.15), (q + e.p) * 0.5 + Vector3(0, 0.75, 0), q]), 1.30, {"most": 30})
			_line(e.p, e.r, e.side, 1.0)
			f.lamp(e.p + Vector3(0, 1.6, 0), e.c[1], 3.5, 6.0, 0.4)
		_:
			return false
	return true

## the hook has caught somebody: two turns of chain round him, and back he comes
func _caught(s: Dictionary) -> void:
	var h = s["h"]
	for u in vw.gm.heroes:
		if u.team != h.team and not u.dead and (s["sh"]["hit"] as Dictionary).has(u):
			f.lv = LV["change"]
			f.card("hit", P(u.position, 0.8), 3.0, 0.17, pal("anchor"), {"from": 0.4, "grow": 0.05, "halo": 1.0})
			_bind(u, P(u.position), 0.90)
			_links(func(_t: float) -> PackedVector3Array:
				var ok: bool = is_instance_valid(u) and is_instance_valid(h)
				return PackedVector3Array([P(h.position, 0.75) if ok else Vector3.ZERO, P(u.position, 0.75) if ok else Vector3.ZERO]), 0.60, {"most": 60})
			return

## a chain wound round somebody
func _bind(u, p: Vector3, sec: float, thing := "link") -> void:
	if u == null:
		return
	var at := func() -> Vector3: return P(u.position) if is_instance_valid(u) else p
	var line := func(t: float) -> PackedVector3Array:
		var out := PackedVector3Array()
		var k: float = 1.0 - pow(1.0 - clampf(t / 0.14, 0.0, 1.0), 2.0)
		var c0: Vector3 = at.call()
		for i in int(30 * k) + 2:
			var a: float = i / 31.0 * TAU * 2.0
			out.append(c0 + dir(a + 0.6) * (0.56 + 0.9 * (1.0 - k)) + Vector3(0, 0.35 + 0.42 * i / 31.0, 0))
		return out
	if thing == "link":
		_links(line, sec, {"most": 42})
	else:
		f.string(thing, 0.30, sec, line, {"most": 26, "shadow": false})

func _anchor_wait(h, z: Dictionary) -> Dictionary:             # its shadow grows; a ring of chain draws tight round the place
	var p := P(z["pos"])
	var r: float = float(z["r"]) * 0.01
	var dur: float = float(z["dur"])
	var c := pal("anchor")
	var s := {"z": z, "h": h, "els": [], "acc": 0.0, "tick": Callable()}
	var ring := _links(func(t: float) -> PackedVector3Array:
		var out := PackedVector3Array()
		var k: float = clampf(t / dur, 0.0, 1.0)
		for i in 41:
			out.append(p + dir(TAU * i / 40.0 - t * 1.6) * r * lerpf(0.96, 0.62, k * k) + Vector3(0, 0.08, 0))
		return out, 1.0, {"held": true, "most": 100, "fat": 1.7})
	var big := f.thing("anchor", p, 1.0, {"held": true, "how": "", "size": 2.0, "rot": 0.5, "move": func(x: Fx.El, _t: float) -> void:
		var k: float = clampf(float(z["t"]) / dur, 0.0, 1.0)
		x.n.position = p + Vector3(0, 10.0 * (1.0 - pow(k, 3.0)) - 0.4, -1.15)})   # a step behind the middle: the one it is meant for stays in sight
	s["els"] = [f.decal(Fx.GLOW, p, r * 0.55, 1.0, [c[3], Color("0c0e18"), c[3], c[3]], {"held": true, "pw": 0.8, "prio": -4, "grow": dur}), _edge(p, r, vw.side_col(h.team))]
	s["things"] = [ring]
	s["end"] = func(ok: bool) -> void:
		f.drop(big)
		if ok:
			f.thing("anchor", p, 1.45, {"how": "drop", "in": 0.001, "out": 0.40, "deep": 1.7, "size": 2.0, "rot3": Vector3(0.14, 0.5, 0.12), "move": func(x: Fx.El, _t: float) -> void: x.n.position = p + Vector3(0, -0.4, -1.15)})
	return s

# ------------------------------------------------------------ 烬星: stones that burn
func _ember(e: Ev) -> bool:
	match e.s + e.ev:
		"wcast":
			var at := e.a + dir(e.yaw) * 0.7 + Vector3(0, 0.8, 0)
			f.card("hit", at, 2.0 + 1.5 * e.chg, 0.16, e.c, {"from": 0.4, "grow": 0.05, "halo": 1.0, "e": 1.8})
			f.smoke(e.a - dir(e.yaw) * 0.2, 6, 0.55, pal("_film"), {"spread": 0.8, "size": 0.6, "up": 0.3, "yaw": e.yaw + PI, "cone": 0.9})
		"whit":
			f.card("hit", e.p + Vector3(0, 0.8, 0), 2.6, 0.15, e.c, {"from": 0.4, "grow": 0.04, "halo": 1.0, "main": true})
			_shatter(e.p + Vector3(0, 0.7, 0), 1.5, 6, 0.9, e.yaw, 1.3)
			f.sparks(e.p + Vector3(0, 0.6, 0), "needle", 13, 0.55, e.c, {"speed": 4.6, "up": 3.2, "size": 1.1})
		"qhit":                              # the small sun bursts: glowing pieces to the very edge
			f.ground("fire", e.p, e.r, 0.55, e.c, {"from": 0.30, "grow": 0.09, "hold": 0.2, "spin": 1.6, "rot": f.rng.randf() * TAU, "e": 1.5, "body": 0.55, "main": true})
			f.card("hit", e.p + Vector3(0, 0.7, 0), 4.0, 0.18, e.c, {"from": 0.35, "grow": 0.05, "halo": 1.0, "e": 2.2})
			_shatter(e.p + Vector3(0, 0.6, 0), e.r * 0.95, 13, 1.7, 0.0, PI)
			f.decal(Fx.SCORCH, e.p, e.r * 0.9, 1.0, e.c, {"grow": 0.10, "y": 0.035, "prio": -4})
			f.smoke(e.p, 9, 0.75, pal("_film"), {"spread": e.r * 0.9, "hollow": 0.85, "size": 0.75, "up": 0.5, "dens": 0.45})
			f.sparks(e.p + Vector3(0, 0.3, 0), "needle", 18, 0.6, e.c, {"speed": 6.0, "up": 5.0, "size": 1.3})
			_line(e.p, e.r, e.side, 0.5)
			f.lamp(e.p + Vector3(0, 1.3, 0), e.c[1], 3.5, 4.5, 0.3)
		"rhit":                              # it stays where it struck and goes on burning (_ember_burn)
			f.card("hit", e.p + Vector3(0, 0.8, 0), 5.4, 0.20, e.c, {"from": 0.35, "grow": 0.05, "halo": 1.0, "e": 2.4, "main": true})
			_shatter(e.p + Vector3(0, 0.5, 0), e.r * 0.98, 18, 2.1, 0.0, PI)
			f.decal(Fx.CRACK, e.p, e.r * 0.60, 1.4, e.c, {"grow": 0.09, "y": 0.035, "prio": -4, "pw": 1.2})
			f.smoke(e.p, 18, 0.95, pal("_film"), {"spread": e.r, "hollow": 0.8, "size": 0.95, "up": 0.6, "dens": 0.5})
			f.sparks(e.p + Vector3(0, 0.3, 0), "needle", 36, 0.8, e.c, {"speed": 8.0, "up": 7.0, "size": 1.5})
			_line(e.p, e.r, e.side, 0.8)
			f.lamp(e.p + Vector3(0, 1.6, 0), e.c[1], 5.0, 7.0, 0.45)
		_:
			return false
	return true

## pieces of a burning stone: thrown out, they land inside r and glow for a moment
func _shatter(p: Vector3, r: float, n: int, size: float, yaw: float, cone: float) -> void:
	_toss("chunk", p, r, n, size, yaw, cone)

## pieces of anything. high = how high they fly, soft > 0 = they float down like leaves
func _toss(name: String, p: Vector3, r: float, n: int, size: float, yaw := 0.0, cone := PI, sec := 0.95, high := 1.5, soft := 0.0) -> void:
	n = maxi(3, int(ceil(n * LITTER)))
	sec *= 0.72
	var w := range(n).map(func(i): return [yaw + (2.0 * (i + f.rng.randf()) / n - 1.0) * cone, f.rng.randf_range(0.45, 1.0), f.rng.randf_range(0.7, 1.25), f.rng.randf() * TAU])
	f.flock(name, n, sec, func(i: int, t: float) -> Transform3D:
		var q: Array = w[i]
		var k: float = clampf(t / (0.42 + soft), 0.0, 1.0)
		var s: float = size * float(q[2]) * (1.0 - smoothstep(sec * 0.70, sec, t))
		var hh: float = maxf(0.05, p.y * (1.0 - k) + high * float(q[2]) * sin(k * PI))
		return Transform3D(Basis(Vector3(cos(q[3]), 0.4, sin(q[3])).normalized(), k * (9.0 if soft <= 0.0 else 4.0) + float(q[3])).scaled(Vector3.ONE * maxf(s, 0.001)), Vector3(p.x, hh, p.z) + dir(q[0]) * r * float(q[1]) * (1.0 - pow(1.0 - k, 1.6))))

func _ember_wait(h, z: Dictionary) -> Dictionary:              # a stone is lifted, drawn together, white in the end
	var c := pal("ember")
	var p := P(z["pos"])
	var r: float = float(z["r"]) * 0.01
	var dur: float = float(z["dur"])
	var up := Vector3(0, 0.95, 0)
	var core := f.thing("rock", p + up, 1.0, {"held": true, "how": "", "size": 1.0, "move": func(x: Fx.El, t: float) -> void:
		var k: float = clampf(t / dur, 0.0, 1.0)
		x.n.position = p + up * (0.7 + 0.5 * k)
		x.n.rotation = Vector3(t * 7.0, t * 9.0, 0)
		x.n.set_instance_shader_parameter("flash", smoothstep(0.35, 1.0, k))})
	var bits := range(9).map(func(i): return [TAU * i / 9.0 + f.rng.randf() * 0.5, f.rng.randf_range(0.7, 1.0)])
	var inw := f.flock("chunk", 9, 1.0, func(i: int, t: float) -> Transform3D:
		var k: float = clampf(t / dur, 0.0, 1.0)
		var a: float = float(bits[i][0]) + 3.0 * k
		return Transform3D(Basis(Vector3.UP, a * 3.0).scaled(Vector3.ONE * maxf(0.001, 1.5 * (1.0 - 0.7 * k * k))), p + dir(a) * r * float(bits[i][1]) * (1.0 - k * k) + Vector3(0, 0.1 + 0.95 * k, 0)), {"held": true})
	return {"z": z, "h": h, "tick": Callable(), "acc": 0.0, "things": [core, inw], "els": [_edge(p, r, vw.side_col(h.team)),
		f.sparks(p + Vector3(0, 0.5, 0), "needle", 18, 0.40, c, {"held": true, "loop": 1.0, "speed": -3.4, "up": 0.7, "grav": 0.0, "drag": 0.0, "r0": r, "ring": 1.0, "size": 1.1})]}

func _ember_fall(h, z: Dictionary) -> Dictionary:              # the great one: seen from far above, its shadow and its light on the floor
	var c := pal("ember")
	var p := P(z["pos"])
	var r: float = float(z["r"]) * 0.01
	var dur: float = float(z["dur"])
	var from := Vector3(-4.6, 11.0, -3.0)
	var tail := f.ribbon(Fx.TAIL, p, p, 2.2, 1.0, c, {"held": true})
	var big := f.thing("rock", p + from, 1.0, {"held": true, "how": "", "size": 2.3, "move": func(x: Fx.El, t: float) -> void:
		var k: float = clampf(float(z["t"]) / dur, 0.0, 1.0)
		var q := p + from * (1.0 - k * k) + Vector3(0, 0.3, 0)
		x.n.position = q
		x.n.rotation = Vector3(t * 3.0, t * 2.2, 0)
		f.span(tail, q + from.normalized() * 4.2, q)})
	return {"z": z, "h": h, "tick": Callable(), "acc": 0.0, "things": [big], "els": [tail, _edge(p, r, vw.side_col(h.team)), f.ground("fire", p, r, 1.0, c, {"held": true, "spin": 0.9, "from": 0.10, "grow": dur, "e": 0.8, "body": 0.35, "halo": 0.3, "main": true}),
		f.decal(Fx.GLOW, p, r * 0.6, 1.0, [c[3], Color("1a0a10"), c[3], c[3]], {"held": true, "pw": 0.9, "prio": -4, "grow": dur})]}

func _ember_burn(h, z: Dictionary) -> Dictionary:              # what is left of it, half buried in its crater, small flames where the pieces fell
	var c := pal("ember")
	var p := P(z["pos"])
	var r: float = float(z["r"]) * 0.01
	var back := p + Vector3(0, -0.02, -0.9)      # what is left of it stands behind, nobody disappears in it
	var rock := f.thing("rock", p, 1.0, {"held": true, "how": "rise", "in": 0.02, "deep": 0.6, "size": 1.15, "rot3": Vector3(0.5, 0.8, 0.3), "move": func(x: Fx.El, _t: float) -> void: x.n.position = _beside(back, 1.25)})
	var els := [f.ground("fire", p, r * 0.55, 1.0, c, {"held": true, "spin": 0.5, "from": 0.6, "grow": 0.25, "e": 1.05, "body": 0.5, "halo": 0.3, "main": true}), _edge(p, r, vw.side_col(h.team)),
		f.decal(Fx.SCORCH, p, r * 0.95, 1.0, c, {"held": true, "prio": -4}), f.sparks(p, "needle", 18, 1.1, c, {"held": true, "loop": 1.0, "speed": 0.1, "up": 2.2, "grav": 0.0, "r0": r * 0.9, "size": 0.9})]
	for i in 5:
		var a := TAU * i / 5.0 + 0.4
		els.append(f.card("flame", p + dir(a) * r * 0.72 + Vector3(0, 0.38, 0), 1.0, 1.0, c, {"held": true, "from": 0.3, "grow": 0.2, "e": 1.1, "body": 0.45}))
	return {"z": z, "h": h, "tick": Callable(), "acc": 0.0, "things": [rock], "els": els}

# ------------------------------------------------------------ 焰缆: rope on fire
func _rope(line: Callable, sec: float, o := {}) -> Fx.El:
	return f.string("rope", 0.30, sec, line, {"most": 40, "shadow": false}.merged(o, true))

func _cinderline(e: Ev) -> bool:
	var y := Vector3(0, 0.72, 0)
	var fw := dir(e.yaw)
	var sd := dir(e.yaw + PI / 2)
	match e.s + e.ev:
		"wcast":                             # the lash: a wave runs down the rope
			var m := e.a + fw * 0.9 + y
			f.card("hit", m, 1.7 + 1.3 * e.chg, 0.14, e.c, {"from": 0.4, "grow": 0.04, "halo": 1.0, "a0": -e.yaw, "e": 1.8, "main": true})
			_rope(func(t: float) -> PackedVector3Array:
				var out := PackedVector3Array()
				var k: float = 1.0 - pow(1.0 - clampf(t / 0.30, 0.0, 1.0), 1.5)
				var back: float = smoothstep(0.38, 0.58, t)
				var L: float = 8.4 * k
				for i in 25:
					var u: float = lerpf(back, 1.0, i / 24.0)
					var w: float = 0.55 * (1.0 - 0.6 * k) * sin(u * 11.0 - t * 26.0) * smoothstep(0.0, 0.25, u)
					out.append(m + fw * L * u + sd * w + Vector3(0, 0.25 * sin(u * 8.0 - t * 20.0) * (1.0 - k) - 0.25 * u, 0))
				return out, 0.58, {"fat": 1.15 + 0.5 * e.chg, "most": 34})
			f.smoke(e.a + fw * 0.8, 6, 0.5, pal("_film"), {"spread": 0.8, "size": 0.55, "up": 0.25, "yaw": e.yaw + PI, "cone": 0.6, "dens": 0.45})
		"whit":                              # and what it catches stays tied
			f.card("hit", e.p + y, 2.2, 0.15, e.c, {"from": 0.4, "grow": 0.04, "halo": 1.0, "a0": e.yaw})
			_bind(e.tgt, e.p, 1.15, "rope")
			f.sparks(e.p + y, "needle", 13, 0.5, e.c, {"speed": 5.0, "up": 2.8, "size": 1.1, "yaw": e.yaw, "cone": 1.2})
		"qhit":                              # tight from post to post
			_posts(e.p, e.r, e.yaw, 1.10, true)
			f.card("hit", e.p + Vector3(0, 0.6, 0), 3.4, 0.17, e.c, {"from": 0.35, "grow": 0.05, "halo": 1.0, "e": 2.0, "main": true})
			for i in 4:
				var a := e.yaw + PI / 4 + PI / 2 * i
				f.card("flame", e.p + dir(a) * e.r * 0.45 + Vector3(0, 0.55, 0), 1.3, 0.75, e.c, {"from": 0.35, "grow": 0.10, "hold": 0.4, "e": 1.2, "body": 0.45, "delay": 0.02 * i})
			f.decal(Fx.SCORCH, e.p, e.r * 0.9, 1.1, e.c, {"grow": 0.10, "y": 0.035, "prio": -4})
			f.sparks(e.p + Vector3(0, 0.3, 0), "needle", 18, 0.6, e.c, {"speed": 5.5, "up": 4.6, "size": 1.2})
			_line(e.p, e.r, e.side, 1.0)
			f.lamp(e.p + Vector3(0, 1.3, 0), e.c[1], 3.5, 4.5, 0.3)
		"rcast":
			f.card("hit", e.a + fw * 1.1 + y, 3.6, 0.18, e.c, {"from": 0.4, "grow": 0.05, "halo": 1.0, "e": 2.2, "main": true})
			f.smoke(e.a - fw * 0.5, 13, 0.75, pal("_film"), {"spread": 1.6, "size": 0.85, "up": 0.35, "yaw": e.yaw + PI, "cone": 0.8, "dens": 0.5})
			_dust(e.a, 1.4, 13, 0.32)
		"rhit":                              # the hook stands in the floor behind him, the rope comes down in coils
			var at := e.p + fw * 0.55
			f.thing("pike", at, 1.15, {"how": "", "size": 2.3, "melt": true, "move": func(x: Fx.El, t: float) -> void:
				x.n.position = at + Vector3(0, 1.15, 0) - fw * 0.45
				x.n.rotation = (Basis(Vector3.UP, PI / 2 - e.yaw) * Basis(Vector3.RIGHT, 0.85 + 0.10 * exp(-6.0 * t) * sin(t * 40.0))).get_euler()})
			_bind(e.tgt, e.p, 1.10, "rope")
			var h = e.h
			var a0 := e.a + y
			_rope(func(t: float) -> PackedVector3Array:
				var from: Vector3 = P(h.position, 0.72) if is_instance_valid(h) else a0
				var out := PackedVector3Array()
				var b: float = smoothstep(0.45, 0.80, t)
				for i in 17:
					var u: float = lerpf(b, 1.0, i / 16.0)
					out.append(from.lerp(at + Vector3(0, 1.2, 0), u) + Vector3(0, -minf(0.9, 3.0 * t) * sin(u * PI), 0))
				return out, 0.80, {"most": 40})
			for i in 6:
				var a := TAU * i / 6.0 + 0.3
				f.card("flame", e.p + dir(a) * e.r * 0.70 + Vector3(0, 0.50, 0), 1.5, 0.70, e.c, {"from": 0.3, "grow": 0.10, "hold": 0.3, "e": 1.3, "body": 0.45, "delay": 0.015 * i})
			f.card("hit", e.p + Vector3(0, 0.8, 0), 4.8, 0.20, e.c, {"from": 0.35, "grow": 0.05, "halo": 1.0, "e": 2.4, "main": true})
			f.decal(Fx.SCORCH, e.p, e.r * 0.9, 1.2, e.c, {"grow": 0.10, "y": 0.035, "prio": -4})
			f.smoke(e.p, 13, 0.85, pal("_film"), {"spread": e.r, "hollow": 0.85, "size": 0.85, "up": 0.5, "dens": 0.5})
			f.sparks(e.p + Vector3(0, 0.4, 0), "needle", 26, 0.7, e.c, {"speed": 8.0, "up": 5.0, "size": 1.4})
			_line(e.p, e.r, e.side, 0.6)
			f.lamp(e.p + Vector3(0, 1.4, 0), e.c[1], 4.5, 6.0, 0.35)
		_:
			return false
	return true

## four hydrants and two ropes across
func _posts(p: Vector3, r: float, yaw: float, sec: float, tight: bool) -> void:
	for i in 4:
		var a := yaw + PI / 4 + PI / 2 * i
		f.thing("hydrant", p + dir(a) * r * 0.90, sec, {"how": "drop", "in": 0.001 if tight else 0.12, "from": 3.0, "out": 0.2, "deep": 1.0, "size": 0.95, "rot": -a + PI / 2})
	for i in 2:
		var d := dir(yaw + PI / 4 + PI / 2 * i) * r * 0.88
		_rope(func(t: float) -> PackedVector3Array:
			var out := PackedVector3Array()
			var gone: float = smoothstep(sec - 0.25, sec, t)
			for j in 17:
				var u: float = j / 16.0
				if absf(u - 0.5) * 2.0 < gone:
					continue
				out.append(p - d + d * 2.0 * u + Vector3(0, 0.50 + 0.10 * exp(-5.0 * t) * sin(u * PI) * sin(t * 45.0), 0))
			return out, sec, {"fat": 1.25})

func _cinderline_wait(h, z: Dictionary) -> Dictionary:         # he throws the posts, then the rope runs from one to the next
	var p := P(z["pos"])
	var r: float = float(z["r"]) * 0.01
	var dur: float = float(z["dur"])
	var a0 := P(h.position, 1.1)
	var yaw := atan2(p.z - a0.z, p.x - a0.x)
	var th := []
	for i in 4:
		var to := p + dir(yaw + PI / 4 + PI / 2 * i) * r * 0.90
		th.append(f.thing("hydrant", a0, 1.0, {"held": true, "how": "", "size": 0.95, "move": func(x: Fx.El, t: float) -> void:
			var k: float = clampf(t / (dur * 0.70), 0.0, 1.0)
			x.n.position = a0.lerp(to, k) + Vector3(0, 9.0 * k * (1.0 - k), 0)
			x.n.rotation = Vector3((1.0 - k) * 9.0, -(yaw + PI / 4 + PI / 2 * i) + PI / 2, 0)}))
	for i in 2:
		var d := dir(yaw + PI / 4 + PI / 2 * i) * r * 0.88
		th.append(_rope(func(t: float) -> PackedVector3Array:
			var k: float = clampf((t - dur * 0.70) / (dur * 0.30), 0.0, 1.0)
			return PackedVector3Array([p - d + Vector3(0, 0.45, 0), p - d + d * 2.0 * maxf(k, 0.01) + Vector3(0, 0.45, 0)]) if k > 0.0 else PackedVector3Array([p, p]), 1.0, {"held": true}))
	return {"z": z, "h": h, "tick": Callable(), "acc": 0.0, "things": th, "els": [_edge(p, r, vw.side_col(h.team))]}

# ------------------------------------------------------------ what the other twelve share: ways of moving things, not looks
static func _lance(yaw: float) -> Vector3:                                   # a pole that is carried level, its point ahead
	return (Basis(Vector3.UP, PI / 2 - yaw) * Basis(Vector3.RIGHT, PI / 2)).get_euler()

static func _flat(yaw: float, size: float) -> Basis:                         # a plate that lies on its back (nearly), its top towards `yaw`
	return Basis(Vector3.UP, -PI / 2 - yaw) * Basis(Vector3.RIGHT, -1.15) * Basis.from_scale(Vector3.ONE * maxf(size, 0.001))

func _bare(s: Dictionary) -> void:                                           # nothing of the old projectile is left
	f.drop(s["head"])
	f.drop(s["tail"])
	for b in s.get("bullets", []):
		f.drop(b[0])
	s["head"] = null
	s["tail"] = null
	s.erase("bullets")
	s["cfg"] = {"head": ""}

func _at(u, p: Vector3) -> Vector3:
	return P(u.position) if u != null and is_instance_valid(u) else p

## n things that go round somebody, their faces outward. o: r, y, sec, size, spin, bob, spread (heights), lean, tumble, until (a barrier that has to hold)
func _round(name: String, n: int, u, p: Vector3, o := {}) -> Fx.El:
	var R: float = float(o.get("r", 0.85))
	var sec: float = float(o.get("sec", 1.2))
	var size: float = float(o.get("size", 0.5))
	var y: float = float(o.get("y", 0.5))
	var spin: float = float(o.get("spin", 2.4))
	var spread: float = float(o.get("spread", 0.0))
	var lean: float = float(o.get("lean", 0.0))
	var tumble: float = float(o.get("tumble", 0.0))
	var rise: float = float(o.get("rise", 0.0))
	return f.flock(name, n, sec, func(i: int, t: float) -> Transform3D:
		var a: float = TAU * i / n + t * spin
		var k: float = 1.0 - pow(1.0 - clampf((t - 0.02 * i) / 0.20, 0.0, 1.0), 3.0)
		var s: float = size * k * (1.0 - smoothstep(sec - 0.22, sec, t))
		return Transform3D(_basis(a, maxf(s, 0.001)) * Basis(Vector3.RIGHT, lean + tumble * (t + i)), _at(u, p) + dir(a) * R * (1.6 - 0.6 * k) + Vector3(0, y + rise * t + spread * ((i % 3) - 1) + 0.05 * sin(t * 6.0 + i * 1.9), 0)), {"shadow": false})

## things thrown over to a friend. arch = how high
func _send(name: String, n: int, e: Ev, size: float, arch := 0.0, spin := 9.0, sec := 0.34) -> void:
	if e.tgt == null or e.tgt == e.h:
		return
	var a := e.a + Vector3(0, 1.0, 0) + dir(e.yaw) * 0.4
	var u = e.tgt
	f.flock(name, n, sec + 0.03 * n, func(i: int, t: float) -> Transform3D:
		var k: float = clampf((t - 0.03 * i) / sec, 0.0, 1.0)
		var b := _at(u, e.b) + Vector3(0, 0.8, 0)
		var s: float = 0.001 if k <= 0.0 or k >= 1.0 else size * (0.6 + 0.4 * sin(k * PI))
		var q := a.lerp(b, k) + dir(e.yaw + PI / 2) * 0.28 * (i - (n - 1) * 0.5) * sin(k * PI) + Vector3(0, arch * sin(k * PI), 0)
		return Transform3D(_basis(e.yaw, s) * Basis(Vector3(0, 0, 1), t * spin + i), q), {"shadow": false})

## a circle of standing things. inward = their faces to the middle; low = how deep those nearest to the camera sink, so that nobody hides behind them
func _stand(name: String, n: int, p: Vector3, r: float, sec: float, size: float, o := {}) -> void:
	var how: String = str(o.get("how", "rise"))
	var turn: float = float(o.get("turn", 0.0))
	var low: float = float(o.get("low", 0.0))
	var lean: float = float(o.get("lean", 0.0))
	var step: float = float(o.get("step", 0.012))
	var inward: bool = bool(o.get("inward", false))
	var vary: float = float(o.get("vary", 0.0))
	var u = o.get("follow", null)
	f.flock(name, n, sec, func(i: int, t: float) -> Transform3D:
		var a: float = turn + TAU * i / n
		var k: float = clampf((t - step * i - float(o.get("delay", 0.0))) / 0.13, 0.0, 1.0)
		var b: float = smoothstep(sec - 0.24, sec, t)
		var sz: float = size * (1.0 + vary * sin(i * 2.7))
		var y: float = (6.0 * (1.0 - k * k) if how == "drop" else -1.3 * sz * pow(1.0 - k, 3.0) + 0.10 * sin(k * PI)) - 1.3 * sz * b * b - low * maxf(0.0, sin(a))
		if k <= 0.0:
			sz = 0.001
		return Transform3D(_basis(a + (PI if inward else 0.0), sz) * Basis(Vector3.RIGHT, -lean if inward else lean), _at(u, p) + dir(a) * r + Vector3(0, y, 0)))

## where something tall can stand: nobody in it, and nobody close behind it (the camera looks from the front)
func _clear(p: Vector3, room: float) -> Vector3:
	var best := p
	var worst := 1.0e9
	for i in 9:
		var q := p + (Vector3.ZERO if i == 0 else dir(TAU * i / 8.0) * (0.9 if i % 2 == 0 else 1.5))
		var bad: float = 0.25 * q.distance_to(p)
		for u in vw.gm.heroes:
			if not u.dead:
				var d: Vector3 = P(u.position) - q
				bad += maxf(0.0, room - Vector2(d.x, d.z).length()) * 3.0
				if d.z < 0.0 and d.z > -2.4:
					bad += maxf(0.0, room * 0.9 - absf(d.x)) * 1.6
		if bad < worst:
			worst = bad
			best = q
	return best

func _heal_on(u, c: Array, strong := false) -> void:
	if u == null or not is_instance_valid(u):
		return
	var p := P(u.position)
	var was: Dictionary = f.lv
	f.lv = LV["guard"]
	_follow(f.sparks(p, "plus", 6 if strong else 4, 0.95, pal("_heal"), {"speed": 0.25, "up": 2.2, "grav": 0.0, "r0": 0.55, "face": 2.0, "stagger": 0.35, "size": 1.35}), u)
	_follow(f.sparks(p, "needle", 9, 0.8, c, {"speed": 0.2, "up": 3.6, "grav": 0.0, "r0": 0.6, "ring": 1.0, "stagger": 0.25, "size": 0.8}), u)
	f.lv = was

func _stones(p: Vector3, n: int, sp: float, up: float, size := 1.1) -> void:
	f.sparks(p + Vector3(0, 0.2, 0), "stone", n, 0.8, [pal("_film")[1], pal("_film")[2], pal("_film")[3], pal("_film")[3]], {"speed": sp, "up": up, "grav": -15.0, "lit": 1.0, "face": 0.0, "size": size})

# ------------------------------------------------------------ 铁壁: the knight's shield
func _aegis(e: Ev) -> bool:
	match e.s + e.ev:
		"wdash":                             # a shield as tall as himself goes before him
			var u = e.h
			f.thing("shield", e.a, 0.46, {"how": "", "size": 1.30, "melt": true, "out": 0.14, "move": func(x: Fx.El, t: float) -> void:
				x.n.position = _at(u, e.b) + dir(e.yaw) * 0.72 + Vector3(0, 0.02, 0)
				x.n.rotation = (Basis(Vector3.UP, PI / 2 - e.yaw) * Basis(Vector3.RIGHT, -0.55 + 0.05 * sin(t * 60.0))).get_euler()})
			for i in 2:
				var sd := dir(e.yaw + PI / 2) * (0.42 if i == 0 else -0.42)
				f.stroke(e.a + Vector3(0, 0.5, 0) + sd * 1.3 - dir(e.yaw) * 0.4, e.b + Vector3(0, 0.55, 0) + sd, 0.36, 0.42, e.c, {"wipe": 0.36, "hold": 0.30, "e": 1.1, "body": 0.35})
			f.smoke(e.a, 9, 0.60, pal("_film"), {"spread": 1.1, "size": 0.75, "up": 0.3, "yaw": e.yaw + PI, "cone": 0.9})
		"whit":                              # it rings: the shield jumps forward once more and breaks into light
			var y0 := float(e.h.face)
			var at := e.p + dir(y0) * 0.55
			f.thing("shield", at, 0.42, {"how": "", "size": 1.5, "melt": true, "out": 0.20, "move": func(x: Fx.El, t: float) -> void:
				x.n.position = at + dir(y0) * 0.35 * smoothstep(0.0, 0.10, t)
				x.n.rotation = (Basis(Vector3.UP, PI / 2 - y0) * Basis(Vector3.RIGHT, -0.45 + 0.30 * exp(-9.0 * t) * sin(t * 55.0))).get_euler()})
			f.card("hit", at + dir(y0) * 0.4 + Vector3(0, 0.85, 0), 3.4, 0.17, pal("_gold"), {"from": 0.4, "grow": 0.05, "halo": 1.0, "main": true})
			f.sparks(at + Vector3(0, 0.8, 0), "shard", 18, 0.7, e.c, {"speed": 5.0, "up": 3.6, "lit": 1.0, "face": 0.0, "size": 1.3, "yaw": y0, "cone": 1.3})
			f.decal(Fx.CRACK, e.p, e.r * 0.8, 0.8, e.c, {"grow": 0.08, "y": 0.035, "prio": -4, "pw": 1.0})
			_dust(e.p, e.r, 13, 0.32)
			_line(e.p, e.r, e.side, 0.4)
			f.lamp(at + Vector3(0, 1.2, 0), e.c[1], 3.5, 4.0, 0.25)
		"qhit":                              # a shield falls from the sky and stands before the friend; small ones go round him (fx_status_fine.gd)
			if e.tgt == null or not is_instance_valid(e.tgt):
				return true
			var t0 = e.tgt
			f.thing("shield", e.p, 1.10, {"how": "drop", "in": 0.11, "from": 4.0, "out": 0.20, "deep": 1.2, "size": 0.95, "move": func(x: Fx.El, _t: float) -> void:
				var y1: float = float(t0.face) if is_instance_valid(t0) else 0.0
				x.n.position = _at(t0, e.p) + dir(y1) * 0.85
				x.n.rotation = Vector3(0, PI / 2 - y1, 0)})
			f.card("hit", e.p + Vector3(0, 0.6, 0), 2.2, 0.15, e.c, {"from": 0.4, "grow": 0.05, "halo": 1.0, "delay": 0.10, "main": true})
			_dust(e.p, 0.9, 6, 0.24)
		"rhit":                              # a wall of shields comes down, and nobody inside looks at anybody but him
			_stand("shield", 12, e.p, e.r * 0.93, 1.45, 1.0, {"how": "drop", "inward": true, "low": 0.62, "step": 0.014, "lean": -0.12})
			f.card("hit", e.p + Vector3(0, 0.9, 0), 4.4, 0.20, pal("_ember"), {"from": 0.4, "grow": 0.05, "halo": 1.0, "e": 2.0, "main": true})
			f.decal(Fx.CRACK, e.p, e.r * 0.45, 0.9, pal("_ember"), {"grow": 0.10, "prio": -4, "y": 0.035})
			f.smoke(e.p, 18, 0.8, pal("_film"), {"spread": e.r * 0.95, "hollow": 0.95, "size": 0.70, "up": 0.3, "dens": 0.42, "delay": 0.12})
			_line(e.p, e.r, e.side, 1.2)
			f.lamp(e.p + Vector3(0, 1.5, 0), pal("_ember")[1], 3.0, 5.0, 0.4)
		_:
			return false
	return true

# ------------------------------------------------------------ 绯刃: red petals, and the moon
func _moon(p: Vector3, size: float, sec: float, rot: Vector3, grow := 0.05) -> void:
	f.thing("moon", p, sec, {"how": "", "size": size, "melt": true, "out": sec * 0.55, "move": func(x: Fx.El, t: float) -> void:
		x.n.position = p
		x.n.rotation = (Basis.from_euler(rot) * Basis(Vector3(0, 1, 0), 0.0) * Basis(Vector3(0, 0, 1), -1.5 * (1.0 - smoothstep(0.0, grow * 2.0, t)))).get_euler()})

func _blade(e: Ev) -> bool:
	var y := Vector3(0, 0.70, 0)
	match e.ev:
		"blink":
			_toss("petal", e.a + y, 1.0, 9, 1.0, 0.0, PI, 0.9, 0.7, 0.3)
		"dashcut":                           # one straight cut stays in the air; the petals it has cut loose come down along it
			f.stroke(e.a + y - dir(e.yaw) * 0.3, e.b + y + dir(e.yaw) * 0.9, 0.80, 0.50, e.c, {"wipe": 0.22, "hold": 0.30, "e": 1.8, "main": true})
			var off := range(20).map(func(_i): return Vector3(f.rng.randf_range(-0.55, 0.55), f.rng.randf_range(0.5, 1.3), f.rng.randf() * TAU))
			f.flock("petal", 20, 1.25, func(i: int, t: float) -> Transform3D:
				var o: Vector3 = off[i]
				var u: float = (i + 0.5) / 20.0
				var tt: float = maxf(0.0, t - u * 0.16)
				var s: float = 0.001 if tt <= 0.0 else 1.15 * minf(1.0, tt * 12.0) * (1.0 - smoothstep(1.0, 1.25, t))
				return Transform3D(Basis.from_euler(Vector3(tt * 3.0 + o.z, o.z + tt * 4.0, sin(tt * 5.0 + o.z))).scaled(Vector3.ONE * s), e.a.lerp(e.b, u) + dir(e.yaw + PI / 2) * (o.x + 0.25 * sin(tt * 5.0 + o.z)) + Vector3(0, maxf(0.05, o.y + 0.9 * tt - 1.6 * tt * tt), 0)), {"shadow": false})
			_moon(e.b + dir(e.yaw) * 0.55 + y, 1.9, 0.34, Vector3(-PI / 2 + 0.35, -e.yaw - 0.25, 0))
			f.smoke(e.a, 6, 0.55, pal("_film"), {"spread": 0.9, "size": 0.65, "up": 0.25, "yaw": e.yaw + PI, "cone": 0.7})
		"oath":                              # petals run round her blade
			_round("petal", 14, e.h, e.p, {"r": 0.80, "y": 0.35, "size": 1.15, "sec": 1.25, "spin": 7.5, "spread": 0.12, "rise": 0.75, "tumble": 1.0})
			_moon(e.p + Vector3(0, 0.95, -0.55), 1.9, 0.60, Vector3(-0.35, 0, 0.5), 0.10)
		"execute":                           # the moon comes down on the mark
			var a := f.rng.randf_range(-0.4, 0.4)
			_moon(e.p + Vector3(0, 1.0, 0.1), 2.3, 0.34, Vector3(-1.05, 0, 2.3 + a))
			f.card("hit", e.p + Vector3(0, 0.85, 0), 3.0, 0.18, e.c, {"from": 0.4, "grow": 0.05, "a0": 0.4, "halo": 1.0, "delay": 0.05, "main": true})
			_toss("petal", e.p + y, 1.7, 13, 1.25, 0.0, PI, 1.0, 1.1, 0.2)
		"dance":                             # one crescent for every cut
			var a2 := f.rng.randf() * TAU
			f.stroke(e.a + y, e.b + y + dir(e.yaw) * 0.4, 0.50, 0.26, e.c, {"wipe": 0.25, "hold": 0.25, "e": 1.5, "body": 0.6})
			_moon(e.p + Vector3(0, 0.70, 0), 2.0, 0.26, Vector3(-PI / 2 + f.rng.randf_range(0.0, 0.7), a2, 0))
			f.card("hit", e.p + y, 1.9, 0.14, e.c, {"from": 0.5, "grow": 0.04, "a0": a2, "halo": 0.9, "main": true})
			_toss("petal", e.p + y, 1.5, 5, 1.15, 0.0, PI, 0.8, 0.9, 0.1)
		"danceon":                           # a red moon hangs over the place, and it snows petals
			var up := e.p + Vector3(0, 3.6, -2.7)
			f.thing("moon", up, 1.45, {"how": "pop", "in": 0.20, "out": 0.40, "melt": true, "size": 1.9, "move": func(x: Fx.El, t: float) -> void:
				x.n.position = up
				x.n.rotation = Vector3(-0.55, 0, 0.45 + 0.10 * t)})
			var w := range(26).map(func(i): return [i * 2.39996, sqrt((i + 0.5) / 26.0) * e.r * 0.95, f.rng.randf() * 1.6, f.rng.randf() * TAU])
			f.flock("petal", 26, 1.60, func(i: int, t: float) -> Transform3D:
				var q: Array = w[i]
				var h: float = fposmod(float(q[2]) - t * 0.85, 1.7)
				var a3: float = float(q[0]) + t * 1.5
				var s: float = 1.15 * smoothstep(0.0, 0.15, t) * (1.0 - smoothstep(1.35, 1.60, t)) * smoothstep(1.7, 1.5, h)
				return Transform3D(Basis.from_euler(Vector3(t * 3.0 + float(q[3]), t * 4.0, sin(t * 5.0 + i))).scaled(Vector3.ONE * maxf(s, 0.001)), e.p + dir(a3) * float(q[1]) + Vector3(0, 0.05 + h, 0)), {"shadow": false})
			_line(e.p, e.r, e.side, 1.5)
		_:
			return false
	return true

# ------------------------------------------------------------ 圣光: wings and feathers
## a pair of wings behind somebody, turned to the camera so that both are always seen
func _wings(u, p: Vector3, size: float, sec: float, y: float) -> void:
	for s in [-1.0, 1.0]:
		f.thing("wingl" if s < 0.0 else "wingr", p, sec, {"how": "pop", "in": 0.16, "out": 0.24, "melt": true, "size": size, "move": func(x: Fx.El, t: float) -> void:
			var open: float = lerpf(1.25, 0.18, 1.0 - pow(1.0 - clampf(t / 0.24, 0.0, 1.0), 3.0)) + 0.16 * sin(t * 6.5)
			x.n.position = _at(u, p) + Vector3(0, y + 0.04 * sin(t * 6.5), -0.24)
			x.n.rotation = Vector3(-0.30, s * open * -1.0, 0)})

func _stuck(p: Vector3, size: float, sec: float, tilt: Vector3, o := {}) -> void:      # a feather that has gone into the ground like a sword
	f.thing("feather", p, sec, {"how": "drop", "from": float(o.get("from", 5.0)), "in": float(o.get("in", 0.08)), "melt": true, "out": 0.30, "size": size, "delay": float(o.get("delay", 0.0)), "move": func(x: Fx.El, t: float) -> void:
		x.n.position = p + Vector3(0, 0.46 * size, 0)
		x.n.rotation = (Basis.from_euler(tilt + Vector3(0, 0, 0.10 * exp(-7.0 * t) * sin(t * 45.0))) * Basis(Vector3.RIGHT, PI / 2)).get_euler()})

func _lumen(e: Ev) -> bool:
	match e.s + e.ev:
		"wcast":
			_send("feather", 4, e, 0.95, 0.0, 5.0, 0.26)
		"whit":                              # for a moment he has wings
			if e.tgt == null or not is_instance_valid(e.tgt):
				return true
			_wings(e.tgt, e.p, 0.85, 1.10, 0.62)
			_heal_on(e.tgt, e.c, true)
			_toss("feather", e.p + Vector3(0, 1.3, 0), 1.0, 5, 0.42, 0.0, PI, 1.3, 0.5, 0.6)
			f.lamp(e.p + Vector3(0, 1.5, 0), e.c[1], 2.0, 3.0, 0.5)
		"qhit":                              # the judgement: one great feather, driven into the ground, and a circle of small ones
			_stuck(_clear(e.p + Vector3(0, 0, -0.35), 0.70), 2.7, 0.95, Vector3(0.10, 0, -0.10), {"in": 0.05, "from": 1.6})
			for i in 7:
				var a := TAU * i / 7.0 + 0.4
				_stuck(e.p + dir(a) * e.r * 0.86, 0.95, 0.80, Vector3(0.22 * sin(a), 0.5 * cos(a), -0.22 * cos(a)), {"delay": 0.03 + 0.012 * i})
			f.wall(0, e.p, e.r * 0.30, 6.0, 0.38, e.c, {"al0": 0.50, "grow": 0.04})
			f.card("hit", e.p + Vector3(0, 0.5, 0), 3.4, 0.18, e.c, {"from": 0.4, "grow": 0.05, "halo": 1.0, "main": true})
			_toss("feather", e.p + Vector3(0, 0.4, 0), e.r * 0.85, 7, 0.45, 0.0, PI, 1.1, 1.6, 0.4)
			_dust(e.p, e.r * 0.8, 13, 0.30)
			_line(e.p, e.r, e.side, 0.8)
			f.lamp(e.p + Vector3(0, 1.8, 0), e.c[1], 3.0, 5.0, 0.35)
		"rhit":                              # her own wings open over the whole team
			_wings(e.h, e.p, 1.65, 1.25, 0.72)
			f.card("hit", e.p + Vector3(0, 1.2, 0), 3.6, 0.22, e.c, {"from": 0.4, "grow": 0.06, "halo": 1.0, "e": 1.8, "main": true})
			var R: float = maxf(e.r, 5.0)
			f.flock("feather", 12, 1.35, func(i: int, t: float) -> Transform3D:      # and feathers run out over the field
				var a: float = TAU * i / 12.0
				var k: float = 1.0 - pow(1.0 - clampf(t / 0.95, 0.0, 1.0), 2.0)
				var s: float = (0.95 if i % 2 == 0 else 0.65) * smoothstep(0.0, 0.08, t) * (1.0 - smoothstep(1.0, 1.35, t))
				return Transform3D(_basis(a, maxf(s, 0.001)) * Basis(Vector3(0, 0, 1), 0.7 * sin(t * 5.0 + i)), e.p + dir(a) * (0.5 + R * k * (1.0 if i % 2 == 0 else 0.72)) + Vector3(0, 0.35 + 1.1 * sin(k * PI) * 0.6, 0)), {"shadow": false})
			_each_ally(e, 12.0, func(u) -> void:
				_heal_on(u, e.c, true)
				if u != e.h:
					_wings(u, P(u.position), 0.70, 1.0, 0.62))
			f.lamp(e.p + Vector3(0, 2.0, 0), e.c[1], 3.5, 8.0, 0.6)
		_:
			return false
	return true

func _lumen_wait(h, z: Dictionary) -> Dictionary:              # it hangs over the place, point down, and sinks
	var c := pal("lumen")
	var p := P(z["pos"])
	var r: float = float(z["r"]) * 0.01
	var dur: float = float(z["dur"])
	var big := f.thing("feather", p, 1.0, {"held": true, "how": "", "size": 2.7, "move": func(x: Fx.El, _t: float) -> void:
		var k: float = clampf(float(z["t"]) / dur, 0.0, 1.0)
		x.n.position = p + Vector3(0, 1.25 + 3.4 * (1.0 - k * k), -0.35)
		x.n.rotation = (Basis(Vector3.UP, 5.0 * (1.0 - k)) * Basis(Vector3.RIGHT, PI / 2)).get_euler()
		x.n.scale = Vector3.ONE * 2.7})
	return {"z": z, "h": h, "tick": Callable(), "acc": 0.0, "things": [big], "els": [_edge(p, r, vw.side_col(h.team)), f.decal(Fx.GLOW, p, r * 0.6, 1.0, [c[1], c[1], c[2], c[3]], {"held": true, "pw": 1.2, "prio": -4, "grow": dur}),
		f.sparks(p + Vector3(0, 4.5, 0), "needle", 18, 0.55, c, {"held": true, "loop": 1.0, "speed": 0.05, "up": -8.0, "grav": 0.0, "drag": 0.0, "r0": r * 0.8, "size": 1.4})]}

# ------------------------------------------------------------ 霜铠: ice
func _frost(e: Ev) -> bool:
	match e.s + e.ev:
		"wcast":
			var at := e.a + dir(e.yaw) * 0.9
			f.smoke(at, 6, 0.55, pal("_film"), {"spread": 0.9, "size": 0.6, "up": 0.2, "yaw": e.yaw, "cone": 0.9})
			f.sparks(at + Vector3(0, 0.2, 0), "shard", 9, 0.55, e.c, {"speed": 3.4, "up": 3.6, "lit": 1.0, "face": 0.0, "size": 1.0, "yaw": e.yaw, "cone": 1.0})
			f.decal(Fx.CRACK, at, 0.8, 0.7, e.c, {"grow": 0.06, "y": 0.035, "prio": -4, "pw": 1.0})
		"whit":
			f.card("hit", e.p + Vector3(0, 0.8, 0), 2.6, 0.17, e.c, {"from": 0.4, "grow": 0.05, "halo": 1.0, "main": true})
			f.sparks(e.p + Vector3(0, 0.6, 0), "shard", 13, 0.6, e.c, {"speed": 4.0, "up": 3.4, "lit": 1.0, "face": 0.0, "size": 1.2})
		"qhit":                              # four slabs of ice stand round him and walk with him
			f.sparks(e.p + Vector3(0, 0.3, 0), "shard", 13, 0.6, e.c, {"speed": 3.6, "up": 3.0, "lit": 1.0, "face": 0.0, "size": 1.0})
			_dust(e.p, e.r * 0.8, 13, 0.34)
			_line(e.p, e.r, e.side, 0.6)
		"rhit":                              # an iceberg comes up behind him, a palisade of ice at the very edge, and everybody is frozen in
			f.thing("berg", _clear(e.p + Vector3(0, 0, -1.35), 1.15), 1.65, {"how": "rise", "in": 0.10, "out": 0.30, "deep": 2.8, "size": 1.08, "rot": 0.4})
			_stand("ice", 20, e.p, e.r * 0.92, 1.55, 0.80, {"lean": 0.30, "low": 0.28, "step": 0.0, "delay": 0.10, "vary": 0.25})
			f.decal(Fx.FROST, e.p, e.r * 0.34, 1.5, e.c, {"grow": 0.12, "prio": -4})
			f.card("hit", e.p + Vector3(0, 0.7, 0), 4.8, 0.20, e.c, {"from": 0.4, "grow": 0.05, "halo": 1.0, "e": 2.2, "main": true})
			f.sparks(e.p + Vector3(0, 0.4, 0), "shard", 26, 0.85, e.c, {"speed": 6.5, "up": 4.6, "lit": 1.0, "face": 0.0, "size": 1.5})
			_dust(e.p, e.r * 0.9, 13, 0.34)
			_line(e.p, e.r, e.side, 0.9)
			f.lamp(e.p + Vector3(0, 1.5, 0), e.c[1], 3.5, 7.0, 0.4)
		_:
			return false
	return true

# ------------------------------------------------------------ 裂岩: fists of stone, something green on every one
func _bedrock(e: Ev) -> bool:
	match e.s + e.ev:
		"wcast":                             # boulders push up one after the other (shot_move), each with a sprout
			var o := e.a + dir(e.yaw) * 0.6
			f.lane(Fx.L_CRACK, o, o + dir(e.yaw) * 6.4, 1.1, 1.0, e.c, {"grow": 0.42, "prio": -4})
			f.card("hit", o + Vector3(0, 0.3, 0), 2.2, 0.15, e.c, {"from": 0.4, "grow": 0.04, "halo": 1.0, "main": true})
			_stones(o, 9, 2.6, 4.5)
			_dust(o, 1.2, 9, 0.30)
		"whit":                              # three slabs close on his legs
			f.card("hit", e.p + Vector3(0, 0.7, 0), 2.6, 0.16, e.c, {"from": 0.4, "grow": 0.05, "halo": 1.0, "main": true})
			_stones(e.p, 13, 3.0, 5.5)
		"qhit":                              # plates of rock turn round him as long as the shield holds
			f.card("hit", e.p + Vector3(0, 0.6, 0), 3.0, 0.16, e.c, {"from": 0.4, "grow": 0.05, "halo": 1.0, "main": true})
			_dust(e.p, e.r, 13, 0.32)
			_stones(e.p, 13, 2.0 + e.r, 4.5)
			_line(e.p, e.r, e.side, 0.45)
		"rhit":                              # the floor drops, and a fist as big as a house comes up through it
			f.thing("fist", _clear(e.p + Vector3(0, 0, -0.95), 1.10) - Vector3(0, 0.15, 0), 1.50, {"how": "rise", "in": 0.10, "out": 0.30, "deep": 2.8, "size": 1.22, "rot": 0.25})
			_stand("boulder", 11, e.p, e.r * 0.92, 1.45, 0.95, {"lean": 0.25, "low": 0.15, "step": 0.0, "delay": 0.04, "vary": 0.25})
			f.decal(Fx.CRACK, e.p, e.r * 0.85, 1.5, e.c, {"grow": 0.08, "y": 0.035, "prio": -4, "pw": 1.4})
			f.card("hit", e.p + Vector3(0, 0.6, 0), 4.8, 0.20, e.c, {"from": 0.35, "grow": 0.05, "halo": 1.0, "e": 2.2, "main": true})
			f.sparks(e.p + Vector3(0, 0.2, 0), "stone", 26, 0.95, pal("_rock"), {"speed": 4.5, "up": 8.5, "grav": -16.0, "lit": 1.0, "face": 0.0, "size": 1.6})
			_dust(e.p, e.r, 18, 0.42)
			_line(e.p, e.r, e.side, 0.9)
			f.lamp(e.p + Vector3(0, 1.2, 0), e.c[1], 4.0, 6.5, 0.45)
		_:
			return false
	return true

func _bedrock_wait(h, z: Dictionary) -> Dictionary:            # slabs of the floor tip up along the edge and shake
	var c := pal("bedrock")
	var p := P(z["pos"])
	var r: float = float(z["r"]) * 0.01
	var dur: float = float(z["dur"])
	var ring := f.flock("slab", 11, 1.0, func(i: int, t: float) -> Transform3D:
		var a: float = TAU * i / 11.0 + 0.2
		var k: float = clampf(t / dur, 0.0, 1.0)
		return Transform3D(_basis(a, 0.95) * Basis(Vector3.RIGHT, PI / 2 - 0.75 * k + 0.05 * sin(t * 50.0 + i * 2.0)), p + dir(a) * r * 0.88 + Vector3(0, -0.10 + 0.30 * k, 0)), {"held": true})
	return {"z": z, "h": h, "tick": Callable(), "acc": 0.0, "things": [ring], "els": [f.decal(Fx.CRACK, p, r * 0.8, 1.0, c, {"held": true, "grow": dur, "y": 0.035, "prio": -4, "pw": 1.2}), _edge(p, r, vw.side_col(h.team)),
		f.sparks(p, "stone", 18, 0.45, pal("_rock"), {"held": true, "loop": 1.0, "speed": 0.2, "up": 3.0, "grav": -13.0, "r0": r * 0.92, "lit": 1.0, "face": 0.0, "size": 0.9})]}

# ------------------------------------------------------------ 旗语: the flag and the bugle
func _bugle(h, p: Vector3, yaw: float, size: float, sec: float, up: float) -> void:
	f.thing("horn", p, sec, {"how": "pop", "in": 0.08, "out": 0.18, "size": size, "move": func(x: Fx.El, t: float) -> void:
		x.n.position = _at(h, p) + dir(yaw) * (0.95 * size - 0.25 * exp(-8.0 * t)) + Vector3(0, up, 0)
		x.n.rotation = (Basis(Vector3.UP, PI / 2 - yaw) * Basis(Vector3.RIGHT, -0.15 + 0.06 * sin(t * 40.0))).get_euler()})

func _banner(e: Ev) -> bool:
	var g := pal("_gold")
	match e.s + e.ev:
		"whit":
			f.card("hit", e.p + Vector3(0, 0.5, 0), 2.4, 0.16, g, {"from": 0.4, "grow": 0.05, "halo": 1.0, "main": true})
			_stones(e.p, 9, 2.4, 4.0, 0.9)
			_dust(e.p, 1.1, 9, 0.28)
		"qcast":                             # a bugle longer than he is
			_bugle(e.h, e.a, e.yaw, 0.95, 0.55, 1.0)
			var m := e.a + dir(e.yaw) * 1.9 + Vector3(0, 1.0, 0)
			f.card("hit", m, 2.4, 0.15, g, {"from": 0.4, "grow": 0.04, "halo": 1.0, "main": true})
			f.smoke(m - Vector3(0, 0.4, 0), 6, 0.5, pal("_film"), {"spread": 1.2, "size": 0.55, "up": 0.2, "yaw": e.yaw, "cone": 0.6, "dens": 0.4})
		"qhit":                              # planted right beside the one it hit
			f.card("hit", e.p + Vector3(0, 0.8, 0), 3.0, 0.17, g, {"from": 0.4, "grow": 0.05, "halo": 1.0, "main": true})
			var at := e.p + dir(e.yaw) * 0.35 + Vector3(0, 0, -0.45)
			f.thing("flag", at, 1.15, {"how": "drop", "in": 0.05, "from": 1.0, "out": 0.22, "deep": 2.0, "size": 0.95, "move": func(x: Fx.El, t: float) -> void:
				x.n.position = at
				x.n.rotation = Vector3(0, 0.15 * sin(t * 5.0), -0.18 + 0.22 * exp(-6.0 * t) * sin(t * 38.0))})
			f.sparks(e.p + Vector3(0, 0.8, 0), "star5", 9, 0.9, g, {"speed": 3.0, "up": 3.6, "grav": -5.0, "face": 0.0, "size": 1.2})
		"rhit":                              # the call: flags charge out to every side, and every friend carries one
			_bugle(e.h, e.p, -PI / 2 + 0.55, 1.15, 0.95, 1.55)
			var R := minf(e.r * 0.66, 6.0)
			f.flock("flag", 12, 1.45, func(i: int, t: float) -> Transform3D:
				var a: float = TAU * i / 12.0 + 0.13
				var k: float = 1.0 - pow(1.0 - clampf(t / 0.70, 0.0, 1.0), 2.0)
				var s: float = 0.95 * smoothstep(0.0, 0.08, t)
				var hop: float = 0.22 * absf(sin(t * 15.0 + i)) * (1.0 - k)
				return Transform3D(Basis(dir(a + PI / 2), 0.0) * Basis(Vector3(dir(a).z, 0, -dir(a).x), 0.45 * (1.0 - k)) * Basis(Vector3.UP, 0.18 * sin(t * 8.0 + i)) * Basis.from_scale(Vector3.ONE * maxf(s, 0.001)), e.p + dir(a) * (0.6 + (R - 0.6) * k) + Vector3(0, hop - 2.2 * pow(smoothstep(1.15, 1.45, t), 2.0), 0)))
			f.smoke(e.p, 13, 0.8, pal("_film"), {"spread": R * 0.7, "hollow": 0.6, "size": 0.7, "up": 0.25, "dens": 0.40})
			f.card("hit", e.p + Vector3(0, 1.7, 0), 4.2, 0.22, g, {"from": 0.4, "grow": 0.05, "halo": 1.0, "e": 2.2, "main": true})
			f.lamp(e.p + Vector3(0, 1.8, 0), g[1], 4.0, 7.0, 0.5)
			var was: Dictionary = f.lv
			f.lv = LV["guard"]
			_each_ally(e, 9.0, func(u) -> void:
				_follow(f.sparks(P(u.position), "arrow", 6, 0.9, [g[0], g[1], e.c[1], e.c[2]], {"speed": 0.2, "up": 3.0, "grav": 0.0, "r0": 0.7, "face": 2.0, "stagger": 0.4, "size": 1.3}), u))
			f.lv = was
		_:
			return false
	return true

func _banner_field(h, z: Dictionary) -> Dictionary:            # the great flag in the middle, small ones where the ground ends that it holds
	var p := P(z["pos"])
	var r: float = float(z["r"]) * 0.01
	var big := f.thing("flag", p, 1.0, {"held": true, "how": "drop", "in": 0.10, "from": 5.0, "deep": 2.6, "size": 1.35, "move": func(x: Fx.El, t: float) -> void:
		x.n.position = _beside(p + Vector3(0, 0, -0.25), 0.55)
		x.n.rotation = Vector3(0, 0.16 * sin(t * 3.0), 0.03 * sin(t * 4.3))})
	var small := f.flock("flag", 9, 1.0, func(i: int, t: float) -> Transform3D:
		var a: float = TAU * (i + 0.5) / 9.0
		var k: float = 1.0 - pow(1.0 - clampf((t - 0.08 - 0.02 * i) / 0.16, 0.0, 1.0), 3.0)
		return Transform3D(Basis(Vector3.UP, 0.25 * sin(t * 4.0 + i)) * Basis.from_scale(Vector3.ONE * maxf(0.52 * k, 0.001)), p + dir(a) * r * 0.95), {"held": true})
	return {"z": z, "h": h, "tick": Callable(), "acc": 0.0, "things": [big, small], "els": [_edge(p, r, vw.side_col(h.team)), f.decal(Fx.GLOW, p, r * 0.9, 1.0, [pal("banner")[1], pal("banner")[2], pal("banner")[3], pal("banner")[3]], {"held": true, "pw": 0.6, "prio": -4, "grow": 0.2}),
		f.sparks(p + Vector3(0, 0.1, 0), "needle", 13, 1.0, pal("_gold"), {"held": true, "loop": 1.0, "speed": 0.1, "up": 2.0, "grav": 0.0, "r0": r * 0.95, "ring": 1.0, "swirl": 0.8, "size": 0.9})]}

# ------------------------------------------------------------ 鹰隼: the falcon and its feathers
func _falcon(e: Ev) -> bool:
	var y := Vector3(0, 0.78, 0)
	match e.s + e.ev:
		"wcast":                             # the bird is the bullet (shot_new); feathers stay behind on its way
			var m := e.a + dir(e.yaw) * 1.15 + y
			f.card("hit", m, 1.6 + 1.7 * e.chg, 0.13, e.c, {"from": 0.4, "grow": 0.03, "halo": 1.0, "a0": -e.yaw, "e": 2.0, "main": true})
			f.stroke(m, m + dir(e.yaw) * (6.0 + 5.0 * e.chg), 0.26 + 0.22 * e.chg, 0.30, e.c, {"wipe": 0.20, "hold": 0.15, "e": 1.6, "body": 0.45})
			_plumes(m, e.yaw, 6.0 + 5.0 * e.chg, 7)
			f.smoke(e.a + dir(e.yaw) * 0.9, 6, 0.45, pal("_film"), {"spread": 0.8 + e.chg, "size": 0.5, "up": 0.2, "yaw": e.yaw, "cone": 0.4, "dens": 0.4})
		"whit":
			f.card("hit", e.p + y, 2.4, 0.15, e.c, {"from": 0.4, "grow": 0.04, "halo": 1.0, "a0": e.yaw, "main": true})
			_toss("plume", e.p + y, 1.5, 6, 0.55, e.yaw, 1.3, 1.1, 0.8, 0.35)
			f.sparks(e.p + y, "needle", 9, 0.35, e.c, {"speed": 6.0, "up": 1.4, "size": 1.0, "yaw": e.yaw, "cone": 0.7})
		"qhit":                              # a net of feathers snaps open on the ground
			f.flock("plume", 15, 0.95, func(i: int, t: float) -> Transform3D:
				var inner: bool = i >= 10
				var a: float = TAU * (i / 10.0 if not inner else (i - 9.5) / 5.0)
				var k: float = 1.0 - pow(1.0 - clampf(t / 0.09, 0.0, 1.0), 2.0)
				var s: float = (1.28 if not inner else 0.95) * (e.r / 2.0) * k * (1.0 - smoothstep(0.75, 0.95, t))
				return Transform3D(_basis(a, maxf(s, 0.001)) * Basis(Vector3.RIGHT, -0.10), e.p + dir(a) * e.r * (0.60 if not inner else 0.32) * k + Vector3(0, 0.07 + (0.05 if inner else 0.0) + 0.10 * exp(-6.0 * t) * sin(t * 40.0 + i), 0)))
			f.card("hit", e.p + Vector3(0, 0.6, 0), 3.8, 0.18, e.c, {"from": 0.35, "grow": 0.05, "halo": 1.0, "e": 2.2, "main": true})
			f.sparks(e.p + Vector3(0, 0.3, 0), "needle", 18, 0.45, e.c, {"speed": 8.0, "up": 2.0, "size": 1.3})
			f.smoke(e.p, 9, 0.7, pal("_film"), {"spread": e.r * 0.9, "hollow": 0.85, "size": 0.75, "up": 0.4, "dens": 0.45})
			_line(e.p, e.r, e.side, 0.8)
			f.lamp(e.p + Vector3(0, 1.3, 0), e.c[1], 3.5, 4.5, 0.22)
		"rcast":                             # the great bird: it sweeps along the whole line, close to the ground
			var m2 := e.a + dir(e.yaw) * 1.25 + y
			f.card("hit", m2, 4.4, 0.18, e.c, {"from": 0.4, "grow": 0.04, "halo": 1.0, "e": 2.4, "a0": -e.yaw, "main": true})
			for i in 2:                      # what its wing tips cut out of the air
				var sd := dir(e.yaw + PI / 2) * (1.7 if i == 0 else -1.7)
				f.stroke(m2 + sd * 0.4, m2 + sd + dir(e.yaw) * 14.0, 0.34, 0.60, e.c, {"wipe": 0.42, "hold": 0.25, "e": 1.4, "body": 0.35})
			_plumes(m2, e.yaw, 13.0, 13)
			_dust(e.a, 1.5, 13, 0.34)
			f.lamp(m2 + Vector3(0, 0.6, 0), e.c[1], 4.0, 5.0, 0.3)
		"rhit":
			f.card("hit", e.p + y, 4.2, 0.20, e.c, {"from": 0.4, "grow": 0.05, "halo": 1.0, "e": 2.2, "a0": e.yaw, "main": true})
			_toss("plume", e.p + y, 2.4, 7, 0.72, e.yaw, 2.2, 1.1, 1.5, 0.4)
			f.sparks(e.p + y, "needle", 18, 0.5, e.c, {"speed": 7.5, "up": 2.6, "size": 1.3, "yaw": e.yaw, "cone": 1.0})
		_:
			return false
	return true

func _plumes(p: Vector3, yaw: float, far: float, n: int) -> void:      # feathers lost on the way, they rock down
	var w := range(n).map(func(_i): return [f.rng.randf_range(-0.5, 0.5), f.rng.randf() * TAU, f.rng.randf_range(0.42, 0.62)])
	f.flock("plume", n, 1.25, func(i: int, t: float) -> Transform3D:
		var q: Array = w[i]
		var u: float = (i + 0.6) / n
		var tt: float = maxf(0.0, t - u * 0.16)
		var s: float = 0.001 if tt <= 0.0 else float(q[2]) * minf(1.0, tt * 10.0) * (1.0 - smoothstep(1.0, 1.25, t))
		return Transform3D(Basis.from_euler(Vector3(0.5 * sin(tt * 5.0 + float(q[1])), float(q[1]) + tt * 1.5, 0.5 * cos(tt * 5.0))).scaled(Vector3.ONE * s), p + dir(yaw) * far * u + dir(yaw + PI / 2) * (float(q[0]) * (1.0 + tt) + 0.2 * sin(tt * 5.0 + float(q[1]))) + Vector3(0, maxf(0.06 - p.y, 0.35 * sin(minf(tt * 3.0, 1.5)) - 0.9 * tt * tt), 0)), {"shadow": false})

func _falcon_wait(h, z: Dictionary) -> Dictionary:             # a falcon stoops on the place
	var p := P(z["pos"])
	var r: float = float(z["r"]) * 0.01
	var dur: float = float(z["dur"])
	var a0 := P(h.position, 1.4)
	var top := a0.lerp(p, 0.55) + Vector3(0, 4.6, -0.4)
	var bird := f.thing("dive", a0, 1.0, {"held": true, "how": "", "size": 1.45, "move": func(x: Fx.El, _t: float) -> void:
		var k: float = clampf(float(z["t"]) / dur, 0.0, 1.0)
		var at := func(q: float) -> Vector3: return a0.lerp(top, q).lerp(top.lerp(p + Vector3(0, 0.2, 0), q), q)
		var d: Vector3 = (at.call(k + 0.02) as Vector3) - (at.call(k) as Vector3)
		x.n.position = at.call(k)
		x.n.rotation = Basis.looking_at(-d.normalized(), Vector3.UP).get_euler()})
	return {"z": z, "h": h, "tick": Callable(), "acc": 0.0, "things": [bird], "els": [_edge(p, r, vw.side_col(h.team)), f.decal(Fx.GLOW, p, r * 0.45, 1.0, [pal("falcon")[3], Color("0c0e18"), pal("falcon")[3], pal("falcon")[3]], {"held": true, "pw": 0.8, "prio": -4, "grow": dur})]}

# ------------------------------------------------------------ 回响: the cat that is a loudspeaker
func _echo(e: Ev) -> bool:
	match e.s + e.ev:
		"wcast":
			_send("note", 5, e, 1.10, 0.9, 0.0, 0.30)
		"whit":                              # he wears her headphones, ears and all
			if e.tgt == null or not is_instance_valid(e.tgt):
				return true
			_toss("note", e.p + Vector3(0, 0.9, 0), 1.2, 5, 0.8, 0.0, PI, 0.9, 0.9, 0.2)
			f.card("hit", e.p + Vector3(0, 0.9, 0), 2.2, 0.15, e.c, {"from": 0.4, "grow": 0.05, "halo": 1.0, "main": true})
		"qcast":
			f.card("hit", e.a + dir(e.yaw) * 0.7 + Vector3(0, 0.9, 0), 2.2, 0.15, e.c, {"from": 0.4, "grow": 0.04, "halo": 1.0, "main": true})
			f.smoke(e.a + dir(e.yaw) * 0.5, 6, 0.5, pal("_film"), {"spread": 1.0, "size": 0.55, "up": 0.2, "yaw": e.yaw, "cone": 0.6, "dens": 0.4})
		"qhit":                              # and that was the last word: a cross of tape over the mouth
			f.card("hit", e.p + Vector3(0, 0.8, 0), 2.3, 0.15, e.c, {"from": 0.4, "grow": 0.04, "halo": 1.0, "main": true})
			var u = e.tgt
			f.thing("tape", e.p, 1.55, {"how": "pop", "in": 0.08, "out": 0.2, "size": 1.35, "move": func(x: Fx.El, t: float) -> void:
				x.n.position = _at(u, e.p) + Vector3(0, 0.98, 0.52)
				x.n.rotation = Vector3(-0.75, 0, 0.16 * exp(-4.0 * t) * sin(t * 40.0))})
			_toss("note", e.p + Vector3(0, 0.9, 0), 1.6, 5, 0.75, 0.0, PI, 0.9, 1.1, 0.1)
		"rhit":
			f.card("hit", e.p + Vector3(0, 0.7, 0), 4.6, 0.20, e.c, {"from": 0.4, "grow": 0.05, "halo": 1.0, "e": 2.2, "main": true})
			_toss("note", e.p + Vector3(0, 0.6, 0), e.r * 0.9, 13, 1.10, 0.0, PI, 1.2, 2.0, 0.2)
			_dust(e.p, e.r * 0.9, 13, 0.34)
			f.lamp(e.p + Vector3(0, 1.6, 0), e.c[1], 3.0, 6.0, 0.4)
		_:
			return false
	return true

const STAGE := [-2.93, -2.05, -1.09, -0.21]                    # the four stand at the back and at the sides: a stage, open to the front
func _echo_stage(h, z: Dictionary) -> Dictionary:              # four of them set up a stage and jump on every beat; the song runs out in the shape of her ears
	var c := pal("echo")
	var p := P(z["pos"])
	var r: float = float(z["r"]) * 0.01
	var beat := func(t: float) -> float: return exp(-7.0 * fposmod(t, 0.5))
	var cats := f.flock("cat", 4, 1.0, func(i: int, t: float) -> Transform3D:
		var a: float = STAGE[i]
		var k: float = clampf((t - 0.03 * i) / 0.14, 0.0, 1.0)
		var b: float = beat.call(t)
		return Transform3D(_basis(a + PI, 1.0).rotated(Vector3.UP, 0.0) * Basis.from_scale(Vector3(1.0 + 0.14 * b, 1.0 - 0.14 * b + 0.10 * sin(b * PI), 1.0 + 0.14 * b) * 0.86), _beside(p + dir(a) * r * 0.94, 0.95) + Vector3(0, 6.0 * (1.0 - k * k) + 0.22 * sin(clampf(fposmod(t, 0.5) / 0.22, 0.0, 1.0) * PI), 0)), {"held": true})
	var rings := f.flock("catline", 2, 1.0, func(i: int, t: float) -> Transform3D:
		var u: float = fposmod(t * 0.5 / 0.5 + i * 0.5, 1.0)
		var s: float = r * 1.55 * (0.12 + 0.88 * u) if t > 0.25 * i else 0.001
		return Transform3D(Basis(Vector3.RIGHT, -PI / 2) * Basis.from_scale(Vector3(s, s, maxf(0.001, 2.6 * (1.0 - u * u)))), p + Vector3(0, 0.06, s * 0.10)), {"held": true, "shadow": false})
	return {"z": z, "h": h, "tick": Callable(), "acc": 0.0, "things": [cats, rings], "els": [_edge(p, r, vw.side_col(h.team)), f.decal(Fx.GLOW, p, r * 0.9, 1.0, [c[2], c[2], c[3], c[3]], {"held": true, "pw": 0.6, "prio": -4, "grow": 0.2}),
		f.sparks(p + Vector3(0, 0.1, 0), "note", 13, 1.5, c, {"held": true, "loop": 1.0, "speed": 0.2, "up": 1.5, "grav": 0.0, "r0": r * 0.9, "face": 2.0, "size": 1.5})]}

# ------------------------------------------------------------ 磁轨: horseshoe magnets, and the scrap that follows them
func _scrap(p: Vector3, r: float, n: int, size: float, yaw := 0.0, cone := PI) -> void:
	_toss("gear", p, r, n, size, yaw, cone, 1.0, 1.6)
	_toss("screw", p, r, n, size * 1.1, yaw, cone, 1.0, 2.1)

func _rail(e: Ev) -> bool:
	match e.s + e.ev:
		"wdash":                             # a magnet as wide as himself pulls him along, scrap hangs on behind
			var u = e.h
			f.thing("magnet", e.a, 0.50, {"how": "", "size": 1.35, "melt": true, "out": 0.12, "move": func(x: Fx.El, t: float) -> void:
				x.n.position = _at(u, e.b) + dir(e.yaw) * 1.05 + Vector3(0, 0.55, 0)
				x.n.rotation = (Basis(Vector3.UP, PI / 2 - e.yaw) * Basis(Vector3.RIGHT, 0.10 * sin(t * 70.0)) * Basis(Vector3(0, 0, 1), 0.0)).get_euler()})
			f.flock("gear", 7, 0.55, func(i: int, t: float) -> Transform3D:
				var back: float = 0.55 + 0.33 * i
				var q := _at(u, e.b) - dir(e.yaw) * minf(back, _at(u, e.b).distance_to(e.a)) + dir(e.yaw + PI / 2) * 0.35 * sin(t * 22.0 + i * 2.0)
				return Transform3D(Basis.from_euler(Vector3(t * 12.0 + i, t * 9.0, i)).scaled(Vector3.ONE * maxf(0.001, (0.95 - 0.06 * i) * (1.0 - smoothstep(0.42, 0.55, t)))), q + Vector3(0, 0.45 + 0.18 * sin(t * 17.0 + i), 0)))
			f.smoke(e.a, 9, 0.60, pal("_film"), {"spread": 1.1, "size": 0.75, "up": 0.3, "yaw": e.yaw + PI, "cone": 0.9})
		"whit":                              # everything it carried flies off
			var y0 := float(e.h.face)
			f.card("hit", e.p + dir(y0) * 0.5 + Vector3(0, 0.8, 0), 3.6, 0.17, e.c, {"from": 0.4, "grow": 0.05, "halo": 1.0, "main": true})
			_scrap(e.p + dir(y0) * 0.4 + Vector3(0, 0.6, 0), e.r * 1.35, 6, 1.0, y0, 2.0)
			f.decal(Fx.SCORCH, e.p, e.r * 0.8, 0.8, e.c, {"grow": 0.08, "y": 0.035, "prio": -4})
			f.sparks(e.p + Vector3(0, 0.6, 0), "needle", 13, 0.45, e.c, {"speed": 6.0, "up": 3.5, "size": 1.1})
			_dust(e.p, e.r, 13, 0.34)
			_line(e.p, e.r, e.side, 0.4)
			f.lamp(e.p + Vector3(0, 1.2, 0), e.c[1], 3.5, 4.0, 0.25)
		"qhit":                              # one magnet to the left, one to the right; what is iron comes, and who wears it
			var h = e.h
			for s in [-1.0, 1.0]:
				f.thing("magnet", e.p, 0.85, {"how": "pop", "in": 0.08, "out": 0.18, "size": 1.25, "move": func(x: Fx.El, t: float) -> void:
					x.n.position = _at(h, e.p) + Vector3(s * (0.95 + 0.12 * sin(t * 50.0) * exp(-3.0 * t)), 0.75, -0.10)
					x.n.rotation = Vector3(0.35, 0, 0) + Vector3(0, s * PI / 2, 0)})
			for nm in ["gear", "screw"]:
				var a1: float = 0.0 if nm == "gear" else 0.26
				f.flock(nm, 12, 0.62, func(i: int, t: float) -> Transform3D:
					var a: float = a1 + TAU * i / 12.0
					var k: float = clampf((t - 0.012 * (i % 5)) / 0.36, 0.0, 1.0)
					var s1: float = 0.001 if k >= 1.0 else 1.05 * smoothstep(0.0, 0.05, t)
					return Transform3D(Basis.from_euler(Vector3(t * 15.0 + i, t * 11.0, 0)).scaled(Vector3.ONE * maxf(s1, 0.001)), _at(h, e.p) + dir(a + 0.7 * k) * lerpf(e.r * 0.96, 0.8, k * k) + Vector3(0, 0.12 + 0.6 * k, 0)))
			f.card("hit", e.p + Vector3(0, 0.9, 0), 2.6, 0.18, e.c, {"from": 0.4, "grow": 0.05, "halo": 1.0, "delay": 0.30, "main": true})
			_line(e.p, e.r, e.side, 0.6)
		"rhit":
			f.card("hit", e.p + Vector3(0, 0.9, 0), 4.6, 0.20, e.c, {"from": 0.4, "grow": 0.05, "halo": 1.0, "e": 2.2, "main": true})
			_dust(e.p, e.r * 0.8, 13, 0.36)
			f.lamp(e.p + Vector3(0, 1.5, 0), e.c[1], 3.5, 6.0, 0.35)
		_:
			return false
	return true

func _rail_field(h, z: Dictionary) -> Dictionary:              # a belt of scrap turns round him at the edge of the field
	var r: float = float(z["r"]) * 0.01
	var p := P(z["pos"])
	var c := pal("rail")
	var belt := []
	for nm in ["gear", "screw"]:
		var a1: float = 0.0 if nm == "gear" else TAU / 22.0
		belt.append(f.flock(nm, 11, 1.0, func(i: int, t: float) -> Transform3D:
			var a: float = a1 + TAU * i / 11.0 + t * 1.9
			var k: float = 1.0 - pow(1.0 - clampf(t / 0.30, 0.0, 1.0), 3.0)
			var R: float = r * (0.90 - 0.07 * (i % 3)) * k
			return Transform3D(Basis.from_euler(Vector3(t * 5.0 + i, t * 3.0 + i, 0)).scaled(Vector3.ONE * (1.35 if i % 2 == 0 else 1.0) * maxf(k, 0.001)), P(z["pos"]) + dir(a) * R + Vector3(0, 0.35 + 0.22 * sin(a * 3.0 + t * 2.0), 0)), {"held": true}))
	belt.append(f.flock("magnet", 2, 1.0, func(i: int, t: float) -> Transform3D:      # two of them drive it
		var a: float = PI * i + t * 1.9
		var k: float = 1.0 - pow(1.0 - clampf(t / 0.30, 0.0, 1.0), 3.0)
		return Transform3D(_basis(a + PI / 2, maxf(1.05 * k, 0.001)), _beside(P(z["pos"]) + dir(a) * r * 0.86 * k, 1.0 * k) + Vector3(0, 0.55, 0)), {"held": true}))
	return {"z": z, "h": h, "tick": Callable(), "acc": 0.0, "things": belt, "els": [_edge(p, r, vw.side_col(h.team)),
		f.sparks(p + Vector3(0, 0.1, 0), "needle", 13, 0.9, c, {"held": true, "loop": 1.0, "speed": 0.2, "up": 2.2, "grav": 0.0, "r0": r * 0.95, "ring": 1.0, "swirl": 1.6, "size": 0.9})]}

# ------------------------------------------------------------ 漂移者: pixels. Everything of his moves on a grid
## his own figure in cubes (made from art/hero3d/drift.glb)
const GHOST := [-3,2,3,-3,3,3,-3,2,2,-3,3,2,-3,2,1,-3,3,1,-3,2,0,-3,3,0,-3,4,0,-3,2,-1,-3,3,-1,-2,2,3,-2,3,3,-2,2,2,-2,3,2,-2,7,2,-2,2,1,-2,3,1,-2,4,1,-2,6,1,-2,7,1,-2,8,1,-2,9,1,-2,10,1,-2,2,0,-2,3,0,-2,4,0,-2,5,0,-2,6,0,-2,7,0,-2,8,0,-2,9,0,-2,10,0,-2,2,-1,-2,3,-1,-2,4,-1,-2,6,-1,-2,7,-1,-2,8,-1,-2,9,-1,-2,10,-1,-2,6,-2,-2,7,-2,-2,8,-2,-1,6,2,-1,7,2,-1,8,2,-1,9,2,-1,10,2,-1,0,1,-1,1,1,-1,2,1,-1,3,1,-1,4,1,-1,5,1,-1,6,1,-1,7,1,-1,8,1,-1,9,1,-1,10,1,-1,0,0,-1,1,0,-1,2,0,-1,3,0,-1,4,0,-1,5,0,-1,6,0,-1,7,0,-1,8,0,-1,9,0,-1,10,0,-1,11,0,-1,0,-1,-1,1,-1,-1,2,-1,-1,3,-1,-1,4,-1,-1,5,-1,-1,6,-1,-1,7,-1,-1,8,-1,-1,9,-1,-1,10,-1,-1,3,-2,-1,4,-2,-1,5,-2,-1,6,-2,-1,7,-2,-1,8,-2,-1,9,-2,-1,10,-2,-1,2,-3,-1,3,-3,0,6,2,0,7,2,0,8,2,0,9,2,0,10,2,0,0,1,0,1,1,0,2,1,0,3,1,0,4,1,0,5,1,0,6,1,0,7,1,0,8,1,0,9,1,0,10,1,0,0,0,0,1,0,0,2,0,0,3,0,0,4,0,0,5,0,0,6,0,0,8,0,0,9,0,0,10,0,0,11,0,0,0,-1,0,1,-1,0,2,-1,0,3,-1,0,4,-1,0,5,-1,0,6,-1,0,9,-1,0,10,-1,0,4,-2,0,5,-2,0,6,-2,0,7,-2,0,8,-2,0,9,-2,0,10,-2,1,6,2,1,7,2,1,8,2,1,9,2,1,10,2,1,0,1,1,1,1,1,2,1,1,3,1,1,4,1,1,5,1,1,6,1,1,7,1,1,8,1,1,9,1,1,10,1,1,0,0,1,1,0,1,2,0,1,3,0,1,4,0,1,5,0,1,6,0,1,7,0,1,8,0,1,9,0,1,10,0,1,11,0,1,0,-1,1,1,-1,1,2,-1,1,3,-1,1,4,-1,1,5,-1,1,6,-1,1,7,-1,1,8,-1,1,9,-1,1,10,-1,1,3,-2,1,4,-2,1,5,-2,1,6,-2,1,7,-2,1,8,-2,1,9,-2,1,10,-2,1,2,-3,1,3,-3,2,7,2,2,3,1,2,4,1,2,6,1,2,7,1,2,8,1,2,9,1,2,10,1,2,3,0,2,4,0,2,5,0,2,6,0,2,7,0,2,8,0,2,9,0,2,10,0,2,4,-1,2,6,-1,2,7,-1,2,8,-1,2,9,-1,2,10,-1,2,6,-2,2,7,-2,2,8,-2,2,9,-2,2,10,-2,3,3,0,3,4,0]
const CUBE := 0.146
static func _grid(v: Vector3, q := 0.15) -> Vector3:
	return (v / q).round() * q

func _ghost(p: Vector3, yaw: float) -> void:                   # he stands there a moment longer, red and blue a little apart, then the picture falls to pieces
	var n: int = GHOST.size() / 3
	var turn := Basis(Vector3.UP, PI / 2 - yaw)
	for half in 2:
		var idx := range(n).filter(func(i): return (0 if GHOST[i * 3 + 1] * CUBE > 0.95 or (GHOST[i * 3] + GHOST[i * 3 + 1] + GHOST[i * 3 + 2]) % 3 == 0 else 1) == half)      # blue hair, a body of the other colour
		f.flock("pixel" if half == 0 else "pixel2", idx.size(), 0.85, func(j: int, t: float) -> Transform3D:
			var i: int = idx[j]
			var g := Vector3(GHOST[i * 3], GHOST[i * 3 + 1], GHOST[i * 3 + 2]) * CUBE
			var k: float = clampf((t - 0.20 - 0.10 * (g.y / 1.6)) / 0.50, 0.0, 1.0)
			var off := Vector3((0.10 if int(g.y / 0.30) % 2 == 0 else -0.10) * (1.0 if int(t * 14.0) % 2 == 1 else 0.0), 0, 0)      # bad reception
			var fly := Vector3(sin(i * 12.9), 0.35 + 0.65 * absf(sin(i * 4.1)), cos(i * 7.7)) * 1.5 * k * k
			return Transform3D(Basis.from_scale(Vector3.ONE * maxf(0.001, 1.40 * (1.0 - k))), p + turn * g + off + (_grid(fly) if k > 0.0 else Vector3.ZERO)), {"shadow": false})

func _burst(p: Vector3, r: float, n: int, size: float, sec := 0.75) -> void:      # it does not go round: it goes out in a square
	n = maxi(6, int(ceil(n * LITTER)))
	sec *= 0.8
	for half in 2:
		f.flock("pixel" if half == 0 else "pixel2", n, sec, func(i: int, t: float) -> Transform3D:
			var u: float = (i + 0.5 * half) / n * 4.0
			var s: int = int(u)
			var w: float = fposmod(u, 1.0) * 2.0 - 1.0
			var v := [Vector3(1, 0, w), Vector3(-w, 0, 1), Vector3(-1, 0, -w), Vector3(w, 0, -1)][s % 4] as Vector3
			var k: float = 1.0 - pow(1.0 - clampf(t / (sec * 0.45), 0.0, 1.0), 2.0)
			var hh: float = 0.10 + 1.1 * absf(sin(i * 5.3 + half)) * sin(clampf(t / (sec * 0.8), 0.0, 1.0) * PI)
			return Transform3D(Basis.from_scale(Vector3.ONE * maxf(0.001, size * (0.7 + 0.6 * absf(sin(i * 3.7))) * (1.0 - smoothstep(sec * 0.55, sec, t)))), p + _grid(v * r * 0.80 * k * (0.75 + 0.25 * absf(sin(i * 9.1)))) + Vector3(0, snappedf(hh, 0.15), 0)))

func _drift(e: Ev) -> bool:
	match e.ev:
		"beam":                              # a beam made of blocks, its two colours not quite in the same place
			var y := Vector3(0, 0.75, 0)
			var o := e.a + dir(e.yaw) * 0.85 + y
			var L := o.distance_to(e.b + y)
			var wide := 0.55 + 0.55 * e.chg
			var fw := dir(e.yaw)
			var sd := dir(e.yaw + PI / 2)
			f.ribbon(Fx.BEAM, o, e.b + y, wide * 0.55, 0.22, e.c, {"main": true})
			var N := 26
			for half in 2:
				f.flock("pixel" if half == 0 else "pixel2", N, 0.50, func(i: int, t: float) -> Transform3D:
					var u: float = (i + 0.5 * half) / N
					var on: float = 1.0 if t > u * 0.10 else 0.0
					var hop: float = floorf(t * 20.0)
					var side: float = snappedf(sin(i * 7.1 + hop * 1.7 + half * 2.0) * wide * 0.55, 0.12)
					var s: float = on * (2.3 + 1.5 * e.chg) * (0.55 + 0.6 * absf(sin(i * 3.3 + half))) * (1.0 - smoothstep(0.16 + 0.24 * u, 0.26 + 0.24 * u, t))
					return Transform3D(Basis(Vector3.UP, -e.yaw) * Basis.from_scale(Vector3(maxf(s, 0.001) * 1.35, maxf(s, 0.001) * 0.8, maxf(s, 0.001) * 0.8)), o + fw * L * u + sd * (side + (0.07 if half == 0 else -0.07)) + Vector3(0, snappedf(0.18 * sin(i * 5.0 + hop), 0.10), 0)), {"shadow": false})
			f.card("hit", o, 1.9 + 1.7 * e.chg, 0.15, e.c, {"from": 0.4, "grow": 0.04, "halo": 1.0, "a0": -e.yaw})
			_toss("pixel2", e.b + y, 0.9, 7, 1.5, e.yaw + PI, 1.6, 0.6, 0.6)
		"blink":
			_ghost(e.a, e.yaw)
		"nova":
			_burst(e.p, e.r, 20, 1.9)
			f.card("hit", e.p + Vector3(0, 0.7, 0), 3.4, 0.16, e.c, {"from": 0.4, "grow": 0.05, "halo": 1.0, "main": true})
			_dust(e.p, e.r, 9, 0.30)
			_line(e.p, e.r, e.side, 0.45)
			f.lamp(e.p + Vector3(0, 1.2, 0), e.c[1], 3.5, 4.5, 0.25)
		"open":
			f.sparks(e.p + Vector3(0, 0.3, 0), "needle", 18, 0.5, pal("_void"), {"speed": -6.5, "up": 0.8, "grav": 0.0, "drag": 0.0, "r0": e.r, "ring": 1.0, "size": 1.5, "swirl": 2.0})
		"collapse":                          # and all it has swallowed comes out again
			_burst(e.p, e.r * 1.05, 32, 2.9, 1.0)
			f.card("hit", e.p + Vector3(0, 0.8, 0), 5.4, 0.22, e.c, {"from": 0.35, "grow": 0.05, "halo": 1.0, "e": 2.4, "main": true})
			_dust(e.p, e.r * 0.9, 18, 0.40)
			_line(e.p, e.r, e.side, 0.6)
			f.lamp(e.p + Vector3(0, 1.6, 0), pal("_void")[1], 4.5, 7.0, 0.4)
		"feed":
			pass
		_:
			return false
	return true

func hole_new(h, sg: Dictionary) -> Dictionary:                # the floor comes off in tiles and falls into it
	var v := pal("_void")
	var p := P(sg["pos"])
	var r: float = float(sg["r"]) * 0.01
	f.lv = LV["ult"]
	var th := []
	for half in 2:
		th.append(f.flock("pixel" if half == 0 else "pixel2", 26, 1.0, func(i: int, t: float) -> Transform3D:
			var u: float = fposmod(t * 0.62 + 43758.5 * absf(sin(i * 12.9898 + half * 7.0)), 1.0)
			var a: float = i * 0.2417 + half * 0.12 + 2.6 * u * u + floorf(t * 0.62 + 43758.5 * absf(sin(i * 12.9898 + half * 7.0))) * 2.4
			var R: float = r * 0.98 * (1.0 - u * u)
			var s: float = 2.5 * smoothstep(0.0, 0.10, u) * (1.0 - 0.75 * u) * smoothstep(0.0, 0.2, t)
			return Transform3D(Basis.from_scale(Vector3(maxf(s, 0.001), maxf(s * lerpf(0.35, 1.0, u), 0.001), maxf(s, 0.001))), p + _grid(dir(a) * R, 0.12) + Vector3(0, snappedf(0.05 + 0.75 * u * u, 0.05), 0)), {"held": true}))
	var s0 := {"z": sg, "h": h, "acc": 0.0, "things": th, "els": [
		f.ground("hole", p, r * 0.62, 1.0, v, {"held": true, "spin": 4.2, "from": 0.15, "grow": 0.35, "e": 1.35, "body": 0.80, "halo": 0.4, "main": true}),
		f.decal(Fx.GLOW, p, r * 1.0, 1.0, [v[3], Color("180630"), v[3], v[3]], {"held": true, "pw": 0.8, "prio": -4}),
		f.dome(5, p + Vector3(0, 0.55, 0), 0.42, 1.0, [v[0], Color("ff9cff"), Color("0a0016"), v[3]], {"held": true}), _edge(p, r, vw.side_col(h.team))], "tick": Callable()}
	f.lv = {}
	return s0

# ------------------------------------------------------------ 星语: stars, joined up
func _seer(e: Ev) -> bool:
	match e.s + e.ev:
		"wcast":
			f.card("hit", e.a + dir(e.yaw) * 0.7 + Vector3(0, 0.9, 0), 1.9, 0.15, e.c, {"from": 0.4, "grow": 0.04, "halo": 1.0, "main": true})
		"whit":                              # five stars, one line: he is a constellation now
			f.card("hit", e.p + Vector3(0, 0.8, 0), 2.7, 0.17, e.c, {"from": 0.4, "grow": 0.05, "halo": 1.0, "main": true})
			f.sparks(e.p + Vector3(0, 0.6, 0), "star", 9, 0.7, e.c, {"speed": 3.2, "up": 3.0, "grav": -3.0, "face": 2.0, "size": 1.2})
		"qhit":                              # a tent of stars over a friend
			if e.tgt == null or not is_instance_valid(e.tgt):
				return true
			f.card("hit", e.p + Vector3(0, 0.9, 0), 2.2, 0.15, e.c, {"from": 0.4, "grow": 0.05, "halo": 1.0, "main": true})
		"rhit":                              # he sits in the middle of her instrument, and the rings turn round him
			if e.tgt == null or not is_instance_valid(e.tgt):
				return true
			var t2 = e.tgt
			for i in 3:
				var ax: Vector3 = [Vector3(1, 0.25, 0).normalized(), Vector3(0.35, 0.2, 1).normalized(), Vector3(0.1, 1, 0.1).normalized()][i]
				var tilt: float = [1.15, 0.95, 0.12][i]
				f.thing("hoop", e.p, 3.0, {"how": "pop", "in": 0.20 + 0.06 * i, "out": 0.30, "size": [1.12, 1.26, 1.42][i], "move": func(x: Fx.El, t: float) -> void:
					x.n.position = _at(t2, e.p) + Vector3(0, 0.95, 0)
					x.n.rotation = (Basis(Vector3.UP, t * [0.9, -0.7, 0.5][i]) * Basis(ax, tilt + (0.35 * sin(t * 1.3 + i) if i < 2 else 0.0)) * Basis(Vector3.UP, t * 1.6)).get_euler()})
			_round("star", 6, t2, e.p, {"r": 1.75, "y": 0.9, "size": 0.85, "sec": 3.0, "spin": -1.1, "spread": 0.45})
			f.card("hit", e.p + Vector3(0, 0.9, 0), 4.6, 0.20, e.c, {"from": 0.4, "grow": 0.05, "halo": 1.0, "e": 2.2, "main": true})
			_follow(f.wall(0, e.p, 0.75, 5.5, 0.55, e.c, {"al0": 0.35, "grow": 0.08}), t2)
			f.lamp(e.p + Vector3(0, 1.8, 0), e.c[1], 3.0, 5.0, 0.5)
		_:
			return false
	return true

# ------------------------------------------------------------ 归灯: the lantern and the lighthouse
func _glow_on(u, p: Vector3, sec: float) -> void:              # warm light on somebody; the lantern itself hangs there as long as his shield holds
	var g := pal("_lamp")
	_follow(f.wall(0, p, 0.62, 2.1, sec, g, {"al0": 0.30, "grow": 0.12}), u)
	_follow(f.decal(Fx.GLOW, p, 0.95, sec, [g[1], g[1], g[2], g[3]], {"pw": 1.0, "prio": -4, "grow": 0.12}), u)

func _harborlight(e: Ev) -> bool:
	var g := pal("_lamp")
	match e.s + e.ev:
		"wcast":
			_send("lantern", 1, e, 1.0, 1.4, 0.0, 0.30)
		"whit":
			if e.tgt == null or not is_instance_valid(e.tgt):
				return true
			_glow_on(e.tgt, e.p, 1.2)
			_heal_on(e.tgt, e.c, true)
			f.lamp(e.p + Vector3(0, 1.6, 0), g[1], 2.0, 3.0, 0.5)
		"qcast":
			f.card("hit", e.a + dir(e.yaw) * 1.0 + Vector3(0, 0.8, 0), 2.0, 0.15, g, {"from": 0.4, "grow": 0.04, "halo": 1.0, "main": true})
			var o := e.a + dir(e.yaw) * 0.6 + Vector3(0, 1.1, 0)
			f.string("cord", 0.30, 0.80, func(t: float) -> PackedVector3Array:                # when the lantern has gone the rope falls and is drawn in
				var k: float = clampf(t / 0.50, 0.0, 1.0)
				var b: float = smoothstep(0.52, 0.80, t)
				var out := PackedVector3Array()
				for i in 13:
					out.append(o + dir(e.yaw) * 8.2 * k * (1.0 - 0.98 * b) * i / 12.0 - Vector3(0, minf(0.95, 2.4 * maxf(0.0, t - 0.5)) * sin(i / 12.0 * PI), 0))
				return out, {"most": 32, "shadow": false})
		"qhit":
			f.card("hit", e.p + Vector3(0, 0.8, 0), 2.4, 0.15, g, {"from": 0.4, "grow": 0.04, "halo": 1.0, "main": true})
			var u = e.tgt
			if u != null and is_instance_valid(u):
				_follow(f.decal(Fx.GLOW, e.p, 1.1, 0.9, [g[1], g[1], g[2], g[3]], {"pw": 1.0, "prio": -4, "grow": 0.08}), u)
			f.sparks(e.p + Vector3(0, 0.7, 0), "star", 9, 0.6, g, {"speed": 3.4, "up": 2.8, "grav": -4.0, "face": 2.0, "size": 1.1})
		"rhit":                              # a lighthouse comes up behind her and its light goes once over the whole harbour
			var base := _clear(e.p + Vector3(0, 0, -1.30), 1.05)
			f.thing("tower", base, 1.75, {"how": "rise", "in": 0.16, "out": 0.34, "deep": 3.0, "size": 1.05})
			f.ground("beacon", e.p, e.r, 1.55, g, {"spin": 4.2, "from": 0.10, "grow": 0.30, "hold": 0.45, "e": 0.85, "body": 0.18, "halo": 0.30, "rot": f.rng.randf() * TAU, "main": true})
			f.card("hit", base + Vector3(0, 2.4, 0.3), 3.8, 0.24, g, {"from": 0.4, "grow": 0.06, "halo": 1.0, "e": 2.0, "delay": 0.12})
			_dust(base, 1.2, 13, 0.36)
			f.sparks(e.p + Vector3(0, 0.3, 0), "drop", 18, 0.95, e.c, {"speed": 7.0, "up": 4.5, "grav": -10.0, "size": 1.4})
			_each_ally(e, e.r, func(u) -> void:
				_heal_on(u, e.c, true)
				var was: Dictionary = f.lv
				f.lv = LV["guard"]
				_glow_on(u, P(u.position), 1.2)
				f.lv = was)
			_line(e.p, e.r, e.side, 1.2)
			f.lamp(e.p + Vector3(0, 2.2, 0), g[1], 4.0, 9.0, 0.7)
		_:
			return false
	return true
