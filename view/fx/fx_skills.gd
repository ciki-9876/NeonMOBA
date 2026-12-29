extends RefCounted
## 18 个英雄的技能特效：每个技能怎么用 fx3d.gd 的基础件拼出来。加新英雄 = 加一行 PAL 和一个 _id() 函数；没写的技能走 _plain()。
## 事件（game/match.gd 的 skill_fx 转发过来）：
##   cast 放出来的那一刻（a = 施法者，b = 落点，tgt = 友方目标，chg = 蓄力）
##   hit  技能数据里的 fx 积木（p = 中心，r = 半径；弹道技能是打中一个人）
##   dash 开始冲刺（a → b）
##   其余名字是手写技能脚本（漂移者、绯刃）自己报的
## 规矩（docs/design/技能特效优化方案.md）：主体边缘 = 真实范围；四分之一时间到顶峰；火球和烟压低、往外圈走，不挡住英雄。
const Fx := preload("res://view/fx/fx3d.gd")
const Pr := preload("res://view/fx/fx_props.gd")
const HEX := {
	"aegis": ["fff6cf", "6fc4ff", "2f6fe8", "1c2b6b"], "anchor": ["fff0c8", "ff9d3c", "c4501c", "35202e"], "lumen": ["fffbe6", "ffe07a", "ffb02e", "a35a1c"],
	"seer": ["fff6ff", "dcb0ff", "9a5cff", "2a1a78"], "frost": ["ffffff", "8fe2ff", "2f8df0", "2346b8"], "ember": ["fff4b4", "ff9c26", "f2421c", "4e1a38"],
	"tide": ["f0ffff", "62f0de", "17a4bc", "14527e"], "rail": ["f4fbff", "7cc0ff", "3a5cff", "1e2478"], "falcon": ["fffbe0", "ffd24a", "f58a1e", "6b3420"],
	"echo": ["fff0ff", "ff8cf2", "b53cf0", "42197a"], "breakwater": ["effcff", "6cc8f0", "2a7cc0", "2a4468"], "cinderline": ["ffeeb0", "ff7f32", "dd2f3c", "461634"],
	"harborlight": ["fffbd8", "9ff0b8", "36b888", "1c5a58"], "bedrock": ["ffeccc", "e0a868", "9c6a3e", "46302c"], "downpour": ["ffffff", "86dcff", "2f9cf0", "20407e"],
	"banner": ["fff2d8", "ff7a9c", "e8305e", "5c1840"], "drift": ["f2ffff", "5cecff", "e045ff", "3a1470"], "blade": ["fff2f2", "ff4a62", "b8102e", "3c0a22"]}
const FILM := ["b9acea", "9486cc", "7064ac", "4a4080"]        # dust of the arena floor
const FIRE := ["fff4b4", "ff9c26", "f2421c", "4e1a38"]
const GOLD := ["fffbe0", "ffd86b", "f59a2c", "7a4420"]
const HEAL := ["f4fff4", "8cf7b4", "35cf86", "14604e"]
const SEA := ["f0ffff", "58d4e4", "1f7fb0", "14365e"]

## the sound of a shot that lands (every skill has its own sound besides: "sfx" in heroes_db.gd, tools/gen_audio3.py)
const HITS := {"ember_w": "hit_fire", "cinderline_w": "hit_fire", "cinderline_r": "ember_q", "bedrock_w": "hit_stone", "falcon_w": "hit_bullet", "falcon_r": "hit_bullet", "downpour_q": "hit_bullet",
	"seer_w": "hit_star", "harborlight_q": "hit_star", "echo_q": "hit_sound", "banner_q": "hit_horn"}

var f: Fx
var vw                       # view3d.gd (side colours, time)
var plain := 0               # how often a skill had no design of its own (sim/test_fx.gd)
var _pal := {}

static func hexes(a: Array) -> Array:
	return a.map(func(c): return Color(c))

func pal(id: String) -> Array:
	if not _pal.has(id):
		_pal[id] = hexes({"_film": FILM, "_fire": FIRE, "_gold": GOLD, "_heal": HEAL, "_sea": SEA}.get(id, HEX.get(id, FIRE)))
	return _pal[id]

static func P(v: Vector2, y := 0.0) -> Vector3:
	return Vector3(v.x * 0.01, y, v.y * 0.01)

## what a design gets to know
class Ev extends RefCounted:
	var id := ""
	var s := ""
	var ev := ""
	var a: Vector3            # the caster
	var b: Vector3            # where it goes
	var p: Vector3            # the middle of what happens
	var r := 1.0              # its radius in metres
	var yaw := 0.0            # direction a → b in the plane
	var chg := 0.0
	var tgt = null
	var h = null
	var c: Array = []         # palette
	var side := Color.WHITE

## true = drawn here; false = the caller draws the old ring or burst
func play(h, s: String, ev: String, pos: Vector2, r: float, o: Dictionary) -> bool:
	var e := Ev.new()
	e.h = h
	e.id = str(h.hid)
	e.s = s
	e.ev = ev
	e.a = P(o.get("from", h.position))
	e.b = P(pos)
	e.p = e.b
	e.r = r * 0.01
	var d: Vector3 = e.b - e.a
	e.yaw = atan2(d.z, d.x) if d.length() > 0.05 else float(h.face)
	e.chg = float(o.get("chg", 0.0))
	e.tgt = o.get("tgt", null)
	e.c = pal(e.id)
	e.side = vw.side_col(h.team)
	if ev == "cast":
		_cast(e)
	elif ev == "hit" and HITS.has(e.id + "_" + s):
		vw.sfx(HITS[e.id + "_" + s], f.rng.randf_range(0.93, 1.08), -5.0, 0.05)
	if has_method("_" + e.id) and bool(call("_" + e.id, e)):
		return true
	if ev == "cast" or ev == "dash":
		return true
	plain += 1
	if ev == "hit":
		_plain(e)
		return true
	return false

# ============================================================ shared recipes
func dir(yaw: float, y := 0.0) -> Vector3:
	return Vector3(cos(yaw), y, sin(yaw))

static func dir_of(yaw: float) -> Vector3:
	return Vector3(cos(yaw), 0, sin(yaw))

## every skill: a small flare at the caster; ultimates also a drawn circle under him
func _cast(e: Ev) -> void:
	var hand := e.a + Vector3(0, 0.85, 0) + dir(e.yaw) * 0.35
	f.flash(Fx.SOFT, hand, 1.3, 0.22, e.c)
	f.sparks(e.a + Vector3(0, 0.2, 0), "streak", 9, 0.35, e.c, {"speed": 0.8, "up": 4.5, "grav": -2.0, "r0": 0.45, "ring": 1.0})
	if e.s == "r":
		f.decal(Fx.CIRCLE, e.a, 1.25, 0.9, e.c, {"grow": 0.12, "n": 6.0, "spin": 1.6})
		f.flash(Fx.RING, e.a + Vector3(0, 0.8, 0), 2.4, 0.28, e.c)

func _plain(e: Ev) -> void:
	f.decal(Fx.SHOCK, e.p, e.r, 0.5, e.c, {"side": e.side})
	f.flash(Fx.STAR, e.p + Vector3(0, 0.6, 0), minf(e.r * 1.1, 1.8), 0.14, e.c)
	f.sparks(e.p + Vector3(0, 0.4, 0), "streak", 13, 0.4, e.c, {"speed": 2.5 + e.r})

## a hit on one body
func _tap(p: Vector3, c: Array, size := 1.0, bits := "streak", n := 9) -> void:
	f.flash(Fx.STAR, p + Vector3(0, 0.75, 0), 1.35 * size, 0.13, c, {"n": 6.0})
	f.sparks(p + Vector3(0, 0.7, 0), bits, n, 0.38, c, {"speed": 4.2 * size, "up": 2.6, "size": 0.9 + 0.3 * size})

func _boom(p: Vector3, r: float, c: Array, side: Color, big := false) -> void:
	f.flash(Fx.STAR, p + Vector3(0, 0.7, 0), minf(r * 1.5, 5.0), 0.13, c, {"n": 9.0, "e": 2.6})
	f.decal(Fx.SCORCH, p, r * 0.96, 2.2 if big else 1.5, c, {"grow": 0.10, "y": 0.035, "prio": -4})
	f.decal(Fx.SHOCK, p, r, 0.55, c, {"side": side, "grow": 0.20})
	# the fire sits low and in the outer half: whoever stands inside stays in view
	f.puffs(p, 18 if big else 13, 0.62, c, {"spread": r * 0.80, "hollow": 0.75, "size": 0.20 + r * 0.115, "up": 0.22 + r * 0.05, "stagger": 0.07})
	f.puffs(p, 6, 0.40, c, {"spread": r * 0.30, "size": 0.18 + r * 0.10, "up": 0.9, "stagger": 0.03})
	f.sparks(p + Vector3(0, 0.3, 0), "streak", 26 if big else 18, 0.6, c, {"speed": 2.6 + r * 1.5, "up": 5.0, "size": 1.3})
	f.sparks(p + Vector3(0, 0.3, 0), "stone", 9, 0.8, [c[2], c[3], c[3], c[3]], {"speed": 1.5 + r, "up": 5.5, "lit": 1.0, "face": 0.0, "size": 0.9})
	f.lamp(p + Vector3(0, 1.4, 0), c[1], 5.0, 2.0 + r * 1.6, 0.35)

func _dust(p: Vector3, r: float, n := 13, size := 0.30) -> void:
	f.puffs(p, n, 0.60, pal("_film"), {"spread": r * 0.92, "hollow": 0.9, "size": size, "up": 0.15, "smoke": 0.0, "stagger": 0.04})

func _thud(p: Vector3, r: float, c: Array, side: Color, big := false) -> void:
	f.decal(Fx.CRACK, p, r, 2.4 if big else 1.6, c, {"grow": 0.10, "y": 0.035, "prio": -4, "pw": 1.4 if big else 1.0})
	f.decal(Fx.SHOCK, p, r, 0.5, c, {"side": side, "grow": 0.18})
	_dust(p, r, 18 if big else 13, 0.22 + r * 0.07)
	f.sparks(p + Vector3(0, 0.2, 0), "stone", 18 if big else 13, 0.75, [pal("_film")[1], c[2], c[3], c[3]], {"speed": 1.6 + r, "up": 6.0, "grav": -14.0, "lit": 1.0, "face": 0.0, "size": 1.1})
	f.flash(Fx.STAR, p + Vector3(0, 0.4, 0), minf(r * 1.1, 3.6), 0.12, c, {"n": 8.0})

func _splash(p: Vector3, r: float, c: Array, side: Color, n := 13) -> void:
	f.decal(Fx.WATER, p, r, 1.1, c, {"side": side, "grow": 0.22})
	f.puffs(p, n, 0.55, c, {"spread": r * 0.9, "hollow": 0.85, "size": 0.16 + r * 0.07, "up": 0.5, "smoke": 0.0, "lump": 1.3})
	f.sparks(p + Vector3(0, 0.2, 0), "drop", 26, 0.65, c, {"speed": 1.4 + r, "up": 6.0, "grav": -13.0, "size": 1.3})

func _heal_on(u, c: Array, strong := false) -> void:
	if u == null or not is_instance_valid(u):
		return
	var p := P(u.position)
	var g := pal("_heal")
	_follow(f.wall(0, p, 0.62, 3.0 if strong else 2.2, 0.75, c), u)
	_follow(f.decal(Fx.SUNRAY, p, 1.05, 0.9, c, {"n": 10.0, "spin": 0.8, "grow": 0.14}), u)
	_follow(f.sparks(p, "plus", 13 if strong else 9, 0.95, g, {"speed": 0.25, "up": 2.4, "grav": 0.0, "r0": 0.62, "face": 2.0, "stagger": 0.35, "size": 1.25}), u)

## the piece goes with a unit
func _follow(e: Fx.El, u, y := 0.0) -> Fx.El:
	var y0: float = e.n.position.y
	e.tick = func(x: Fx.El, _d: float) -> void:
		if is_instance_valid(u) and not u.dead:
			x.n.position = P(u.position, y0 + y)
	return e

func _shield_on(u, c: Array, n := 6) -> void:
	if u == null or not is_instance_valid(u):
		return
	var p := P(u.position)
	_follow(f.decal(Fx.HEX, p, 1.15, 0.8, c, {"grow": 0.14}), u)
	_follow(f.flash(Fx.RING, p + Vector3(0, 0.8, 0), 2.6, 0.35, c), u)
	_follow(f.sparks(p + Vector3(0, 0.15, 0), "hex", n + 3, 0.55, c, {"speed": -1.5, "up": 2.2, "grav": 0.0, "drag": 2.0, "r0": 1.3, "ring": 1.0, "face": 2.0, "size": 1.4}), u)

func _zap(p: Vector3, r: float, c: Array, n: int, y := 0.5) -> void:
	for i in n:
		var a := TAU * i / n + f.rng.randf() * 0.6
		f.ribbon(Fx.BOLT, p + Vector3(0, y, 0), p + dir(a, 0.12 / maxf(r, 0.1)) * r, 0.55, 0.26 + 0.1 * f.rng.randf(), c, {"delay": 0.02 * (i % 3)})

func _afterimages(e: Ev, n := 4) -> void:
	for i in n:
		f.flash(Fx.SOFT, e.a.lerp(e.b, float(i) / n) + Vector3(0, 0.75, 0), 1.5, 0.30 + 0.05 * i, e.c)

# ============================================================ 坦克
func _aegis(e: Ev) -> bool:
	match e.s + e.ev:
		"wdash":
			f.lane(Fx.L_LIGHT, e.a, e.b, 1.5, 0.65, e.c, {"grow": 0.22})
			var sh := f.prop("shield", Pr.shield, e.a, 0.34, {"rot": PI / 2 - e.yaw, "size": 1.15})
			var u = e.h
			sh.tick = func(x: Fx.El, _d: float) -> void: x.n.position = P(u.position, 0.75) + dir(e.yaw) * 0.62
			f.puffs(e.a, 9, 0.5, pal("_film"), {"spread": 0.9, "size": 0.26, "up": 0.2, "smoke": 0.0, "yaw": e.yaw + PI, "cone": 0.8})
		"whit":
			_thud(e.p, e.r, e.c, e.side)
			f.decal(Fx.HEX, e.p, e.r, 0.7, e.c, {"grow": 0.12})
			f.flash(Fx.STAR, e.p + Vector3(0, 0.8, 0) + dir(e.h.face) * 0.5, 2.6, 0.16, pal("_gold"), {"n": 8.0})
			f.sparks(e.p + Vector3(0, 0.6, 0), "hex", 13, 0.5, e.c, {"speed": 5.0, "up": 3.0, "face": 0.0, "size": 1.3})
		"qhit":
			_shield_on(e.tgt, e.c, 6)
			if e.tgt != null:
				var t = e.tgt
				for i in 3:
					var a0 := TAU * i / 3.0
					var s2 := f.prop("shield", Pr.shield, e.p, 1.1, {"size": 0.55})
					s2.tick = func(x: Fx.El, _d: float) -> void:
						if is_instance_valid(t):
							var a := a0 + x.t * 3.6
							var rr := lerpf(2.0, 0.85, Fx_ease(x.t / 0.22))
							x.n.position = P(t.position, 0.8) + dir(a) * rr
							x.n.rotation = Vector3(0, PI / 2 - a, 0)
							x.n.scale = Vector3.ONE * 0.55 * (1.0 - smoothstep(0.8, 1.1, x.t))
		"rhit":
			var hot := hexes(["fff0c0", "ffa04a", "f0502a", "6b2030"])
			f.decal(Fx.SOUND, e.p, e.r, 1.1, hot, {"grow": 0.30, "side": e.side, "n": 10.0})
			f.decal(Fx.CRACK, e.p, e.r * 0.7, 1.8, hot, {"grow": 0.12, "prio": -4})
			f.wall(3, e.p, e.r * 0.42, 2.0, 0.55, hot)
			for i in 2:
				f.flash(Fx.RING, e.p + Vector3(0, 1.0, 0), 2.6, 0.32, hot, {"delay": 0.12 * i})
			f.dome(0, e.p + Vector3(0, 0.1, 0), 1.25, 4.0, pal("_gold"), {"al0": 0.7, "tall": 1.45, "grow": 0.2}).tick = _stick(e.h)
			_dust(e.p, e.r * 0.8, 18, 0.34)
			f.lamp(e.p + Vector3(0, 1.5, 0), hot[1], 4.0, 5.0, 0.4)
		_:
			return false
	return true

static func Fx_ease(x: float) -> float:
	x = 1.0 - clampf(x, 0.0, 1.0)
	return 1.0 - x * x * x

func _stick(u, y := 0.1) -> Callable:
	return func(x: Fx.El, _d: float) -> void:
		if is_instance_valid(u) and not u.dead:
			x.n.position = P(u.position, y)

func _anchor(e: Ev) -> bool:
	match e.s + e.ev:
		"wcast":
			f.puffs(e.a, 6, 0.4, pal("_film"), {"spread": 0.8, "size": 0.22, "up": 0.2, "smoke": 0.0, "yaw": e.yaw + PI, "cone": 0.7})
		"whit":
			_tap(e.p, e.c, 1.3, "streak", 13)
			f.decal(Fx.SHOCK, e.p, 0.9, 0.4, e.c)
			_chain_back(e)
		"qhit":
			_thud(e.p, e.r, e.c, e.side)
			f.spikes(e.p, "ring", false, 13, 0.75, pal("_film"), {"place": Vector2.ONE * e.r * 0.62, "size": 0.62, "wave": 0.05, "lean": 0.5})
			f.puffs(e.p, 9, 0.5, pal("_film"), {"spread": e.r * 0.4, "size": 0.34, "up": 0.3, "smoke": 0.0})
		"rhit":
			var w := pal("_sea")
			f.decal(Fx.SWIRL, e.p, e.r, 1.5, w, {"grow": 0.10, "n": 5.0, "spin": 1.4, "side": e.side})
			_thud(e.p, e.r, e.c, e.side, true)
			f.wall(1, e.p, e.r * 0.86, 1.25, 0.65, w, {"grow": 0.10})
			f.sparks(e.p + Vector3(0, 0.2, 0), "drop", 36, 0.8, w, {"speed": 3.6, "up": 8.0, "grav": -14.0, "size": 1.7})
			f.lamp(e.p + Vector3(0, 1.5, 0), w[1], 4.0, 6.0, 0.4)
		_:
			return false
	return true

## the hook is reeled in: chain from the caster to the unit it holds
func _chain_back(e: Ev) -> void:
	if e.tgt == null:
		return
	var u = e.tgt
	var h = e.h
	var ch := f.prop("chain", Pr.chain, Vector3.ZERO, 0.55)
	ch.tick = func(x: Fx.El, _d: float) -> void:
		if is_instance_valid(u) and is_instance_valid(h):
			Pr.lay_chain(x.n, P(h.position, 0.75), P(u.position, 0.75))

func _frost(e: Ev) -> bool:
	match e.s + e.ev:
		"wcast":
			f.puffs(e.a + dir(e.yaw) * 0.5, 6, 0.4, e.c, {"spread": 0.9, "size": 0.20, "up": 0.2, "smoke": 0.0, "yaw": e.yaw, "cone": 0.7})
		"whit":
			_tap(e.p, e.c, 1.2, "shard", 13)
			f.decal(Fx.FROST, e.p, 0.95, 1.5, e.c, {"grow": 0.10})
			if e.tgt != null:
				_follow(f.spikes(e.p, "ring", true, 9, 1.1, e.c, {"place": Vector2.ONE * 0.55, "size": 0.62, "lean": 0.05}), e.tgt)
		"qhit":
			f.decal(Fx.FROST, e.p, e.r, 1.6, e.c, {"grow": 0.18, "side": e.side})
			f.decal(Fx.SHOCK, e.p, e.r, 0.45, e.c)
			_shield_on(e.h, e.c, 9)
			for i in 6:
				var a0 := TAU * i / 6.0
				var h = e.h
				var s := f.prop("lance", Pr.lance, e.p, 5.0, {"size": 0.55})
				s.tick = func(x: Fx.El, _d: float) -> void:
					var a := a0 + x.t * 2.2
					x.n.position = P(h.position, 0.55) + dir(a) * lerpf(0.2, 0.95, Fx_ease(x.t / 0.2))
					x.n.rotation = Vector3(-PI / 2, 0, 0)
					var gone: float = 1.0 if h.barrier > 1.0 and not h.dead else 0.0
					x.n.scale = Vector3.ONE * lerpf(x.n.scale.x, 0.55 * gone, 0.25)
					if gone < 0.5 and x.n.scale.x < 0.05:
						x.t = x.life
		"rhit":
			f.decal(Fx.FROST, e.p, e.r, 2.6, e.c, {"grow": 0.24, "side": e.side, "prio": -4})
			f.decal(Fx.SHOCK, e.p, e.r, 0.55, e.c, {"grow": 0.24})
			f.spikes(e.p, "ring", true, 36, 1.5, e.c, {"place": Vector2.ONE * e.r * 0.95, "size": 0.82, "lean": 0.28, "wave": 0.06, "delay": 0.16})
			f.spikes(e.p, "ring", true, 18, 1.0, e.c, {"place": Vector2.ONE * e.r * 0.56, "size": 0.62, "lean": 0.35, "wave": 0.06, "delay": 0.07})
			f.sparks(e.p + Vector3(0, 0.4, 0), "shard", 36, 0.8, e.c, {"speed": 6.5, "up": 4.0, "lit": 1.0, "face": 0.0, "size": 1.5})
			f.puffs(e.p, 13, 0.7, e.c, {"spread": e.r * 0.85, "hollow": 0.9, "size": 0.30, "up": 0.1, "smoke": 0.0})
			f.flash(Fx.STAR, e.p + Vector3(0, 0.8, 0), 4.4, 0.16, e.c, {"n": 6.0, "e": 2.6})
			f.lamp(e.p + Vector3(0, 1.5, 0), e.c[1], 5.0, 8.0, 0.4)
		_:
			return false
	return true

func _rail(e: Ev) -> bool:
	match e.s + e.ev:
		"wdash":
			f.lane(Fx.L_RAIL, e.a, e.b, 1.1, 0.9, e.c, {"grow": 0.16})
			var h = e.h
			var a := e.a
			for i in 2:
				var rb := f.ribbon(Fx.BOLT, e.a, e.a, 0.9, 0.55, e.c, {"amp": 1.2})
				rb.tick = func(x: Fx.El, _d: float) -> void: f.span(x, a + Vector3(0, 0.5, 0), P(h.position, 0.75))
			_afterimages(e)
		"whit":
			_thud(e.p, e.r, e.c, e.side)
			_zap(e.p, e.r, e.c, 7)
			f.flash(Fx.RING, e.p + Vector3(0, 0.6, 0), 2.6, 0.28, e.c)
			f.lamp(e.p + Vector3(0, 1.2, 0), e.c[1], 4.0, 4.0, 0.3)
		"qhit":
			f.decal(Fx.MAGNET, e.p, e.r, 0.9, e.c, {"grow": 0.06, "spin": -2.0, "side": e.side})
			f.sparks(e.p + Vector3(0, 0.25, 0), "streak", 36, 0.42, e.c, {"speed": -7.0, "up": 0.6, "grav": 0.0, "drag": 0.0, "r0": e.r, "ring": 1.0, "size": 1.6})
			_zap(e.p, e.r, e.c, 9, 0.7)
			for i in 2:
				f.flash(Fx.RING, e.p + Vector3(0, 0.8, 0), 2.4 + i, 0.3, e.c, {"delay": 0.22 + 0.06 * i})
		"rhit":
			f.decal(Fx.SHOCK, e.p, e.r, 0.5, e.c, {"side": e.side})
			_zap(e.p, e.r, e.c, 9, 0.9)
			f.flash(Fx.STAR, e.p + Vector3(0, 0.8, 0), 3.4, 0.14, e.c)
			f.lamp(e.p + Vector3(0, 1.5, 0), e.c[1], 4.0, 6.0, 0.4)
			_each_ally(e, 6.0, func(u) -> void: _shield_on(u, e.c))
		_:
			return false
	return true

func _each_ally(e: Ev, rad: float, fn: Callable) -> void:
	for u in vw.gm.heroes:
		if u.team == e.h.team and not u.dead and u.position.distance_to(e.h.position) * 0.01 <= rad + 0.5:
			fn.call(u)

func _breakwater(e: Ev) -> bool:
	match e.s + e.ev:
		"whit":
			f.decal(Fx.WATER, e.p, e.r, 1.0, e.c, {"side": e.side, "grow": 0.18})
			f.wall(1, e.p, e.r * 0.93, 1.0, 0.8, e.c, {"grow": 0.12, "al0": 0.85})
			var h = e.h
			for i in 4:
				var a: float = float(e.h.face) + PI / 4 + TAU * i / 4.0
				var g := f.prop("gate", Pr.gate, e.p, 1.3, {"rot": PI / 2 - a, "size": 0.9})
				g.tick = func(x: Fx.El, _d: float) -> void:
					var up := Fx_ease(x.t / 0.16) * (1.0 - smoothstep(1.05, 1.3, x.t))
					x.n.position = P(h.position, -1.25 * (1.0 - up)) + dir(a) * 1.35
			_dust(e.p, 1.6, 9, 0.26)
			_each_ally(e, 4.6, func(u) -> void: _shield_on(u, e.c))
		"qhit":
			_splash(e.p, e.r, e.c, e.side)
			f.decal(Fx.CRACK, e.p, e.r * 0.9, 1.5, e.c, {"prio": -4, "grow": 0.1})
			f.spikes(e.p, "disc", false, 13, 0.95, hexes(["effcff", "9db4cc", "5f7fa4", "2a4468"]), {"place": Vector2.ONE * e.r * 0.86, "size": 0.62, "wave": 0.12, "lean": 0.35})
		"rhit":
			_splash(e.p, e.r, e.c, e.side, 18)
			f.wall(1, e.p, e.r * 0.97, 1.9, 1.5, e.c, {"grow": 0.16})
			f.wall(1, e.p, e.r * 0.72, 1.1, 0.7, e.c, {"grow": 0.10, "al0": 0.55})
			for i in 6:
				var a := TAU * i / 6.0
				var g := f.prop("gate", Pr.gate, e.p, 2.2, {"rot": PI / 2 - a, "size": 1.05, "delay": 0.03 * i})
				var base := e.p + dir(a) * e.r * 0.93
				g.tick = func(x: Fx.El, _d: float) -> void: x.n.position = base + Vector3(0, -1.4 * (1.0 - Fx_ease(x.t / 0.18) * (1.0 - smoothstep(1.9, 2.2, x.t))), 0)
			f.lamp(e.p + Vector3(0, 1.6, 0), e.c[1], 4.0, 6.0, 0.45)
			f.decal(Fx.CRACK, e.p, e.r, 2.0, e.c, {"prio": -4})
		_:
			return false
	return true

func _bedrock(e: Ev) -> bool:
	var rock := hexes(["ffe9c8", "c99a66", "8a6040", "46302c"])
	match e.s + e.ev:
		"wcast":
			_dust(e.a, 1.0, 9, 0.24)
		"whit":
			_tap(e.p, e.c, 1.1, "stone", 9)
			if e.tgt != null:
				_follow(f.spikes(e.p, "ring", false, 6, 1.0, rock, {"place": Vector2.ONE * 0.52, "size": 0.62, "lean": -0.15}), e.tgt)
		"qhit":
			_thud(e.p, e.r, e.c, e.side)
			f.spikes(e.p, "ring", false, 18, 0.8, rock, {"place": Vector2.ONE * e.r * 0.85, "size": 0.62, "wave": 0.05, "lean": 0.5})
			var h = e.h
			for i in 7:
				var a0 := TAU * i / 7.0
				var s := f.prop("boulder", Pr.boulder, e.p, 6.0, {"size": 1.1})
				s.tick = func(x: Fx.El, _d: float) -> void:
					var a := a0 + x.t * 1.9
					x.n.position = P(h.position, 0.35 + 0.45 * (i % 3)) + dir(a) * lerpf(1.6, 0.72, Fx_ease(x.t / 0.25))
					x.n.rotation += Vector3(0.02, 0.05, 0.01)
					var on: float = 1.0 if h.barrier > 1.0 and not h.dead else 0.0
					x.n.scale = Vector3.ONE * lerpf(x.n.scale.x, 1.1 * on, 0.22)
					if on < 0.5 and x.n.scale.x < 0.06:
						x.t = x.life
		"rhit":
			f.decal(Fx.SINK, e.p, e.r, 3.0, rock, {"grow": 0.12, "side": e.side, "prio": -4})
			f.decal(Fx.SHOCK, e.p, e.r, 0.5, e.c, {"grow": 0.18})
			f.spikes(e.p, "ring", false, 26, 1.4, rock, {"place": Vector2.ONE * e.r * 0.95, "size": 0.95, "wave": 0.07, "lean": -0.10})
			f.spikes(e.p, "disc", false, 9, 1.2, rock, {"place": Vector2.ONE * e.r * 0.62, "size": 0.55, "wave": 0.10, "lean": 0.3})
			f.sparks(e.p + Vector3(0, 0.2, 0), "stone", 36, 0.95, rock, {"speed": 4.5, "up": 8.5, "grav": -15.0, "lit": 1.0, "face": 0.0, "size": 1.8})
			_dust(e.p, e.r, 26, 0.44)
			f.flash(Fx.STAR, e.p + Vector3(0, 0.5, 0), 4.2, 0.13, e.c, {"n": 9.0})
		_:
			return false
	return true

# ============================================================ 输出
func _ember(e: Ev) -> bool:
	match e.s + e.ev:
		"wcast":
			f.puffs(e.a + dir(e.yaw) * 0.4 + Vector3(0, 0.3, 0), 9, 0.38, e.c, {"spread": 1.0 + e.chg * 0.8, "size": 0.20 + 0.10 * e.chg, "up": 0.2, "yaw": e.yaw, "cone": 0.45})
			f.flash(Fx.STAR, e.a + dir(e.yaw) * 0.6 + Vector3(0, 0.8, 0), 1.6 + e.chg, 0.12, e.c)
		"whit":
			_tap(e.p, e.c, 1.2, "streak", 13)
			f.puffs(e.p + Vector3(0, 0.3, 0), 6, 0.42, e.c, {"spread": 0.65, "hollow": 1.0, "size": 0.24, "up": 0.5})
		"qhit":
			_boom(e.p, e.r, e.c, e.side)
			f.wall(2, e.p, e.r * 0.5, 2.0, 0.5, e.c, {"grow": 0.07, "al0": 0.85})
		"rhit":
			_boom(e.p, e.r, e.c, e.side, true)
			f.wall(2, e.p, e.r * 0.94, 1.3, 0.7, e.c, {"grow": 0.10})
			f.decal(Fx.CRACK, e.p, e.r, 2.6, e.c, {"prio": -3, "pw": 1.3})
			var m := f.prop("meteor", Pr.meteor, e.p + Vector3(0, 0.15, 0), 1.0, {"rot3": Vector3(0.4, 0.8, 0.3), "size": 0.9})
			m.tick = func(x: Fx.El, _d: float) -> void: x.n.scale = Vector3.ONE * 0.9 * (1.0 - smoothstep(0.5, 1.0, x.t))
		_:
			return false
	return true

func _cinderline(e: Ev) -> bool:
	match e.s + e.ev:
		"wcast":
			var a := e.a
			f.flash(Fx.STAR, e.a + dir(e.yaw) * 0.6 + Vector3(0, 0.8, 0), 1.5 + e.chg, 0.12, e.c)
			f.lane(Fx.L_FIRE, a + dir(e.yaw) * 0.4, a + dir(e.yaw) * 9.0, 0.7 + 0.35 * e.chg, 1.0, e.c, {"grow": 0.22, "prio": -3})
			f.ribbon(Fx.ROPE, a + Vector3(0, 0.75, 0), a + dir(e.yaw) * 9.0 + Vector3(0, 0.5, 0), 0.62, 0.42, e.c)
		"whit":
			_tap(e.p, e.c, 1.1, "streak", 13)
			if e.tgt != null:
				_follow(f.decal(Fx.CIRCLE, e.p, 0.8, 0.7, e.c, {"n": 5.0, "spin": 4.0}), e.tgt)
		"qhit":
			_boom(e.p, e.r, e.c, e.side)
			for i in 2:      # the alley is closed by two ropes of fire
				var d := dir(e.yaw + PI / 4 + PI / 2 * i)
				f.lane(Fx.L_FIRE, e.p - d * e.r * 0.95, e.p + d * e.r * 0.95, 0.8, 1.3, e.c, {"grow": 0.08, "prio": -3})
				f.ribbon(Fx.ROPE, e.p - d * e.r * 0.95 + Vector3(0, 0.25, 0), e.p + d * e.r * 0.95 + Vector3(0, 0.25, 0), 0.5, 0.95, e.c)
			f.wall(2, e.p, e.r * 0.95, 0.9, 0.8, e.c, {"grow": 0.10})
		"rcast":
			f.puffs(e.a + dir(e.yaw) * 0.6 + Vector3(0, 0.3, 0), 13, 0.45, e.c, {"spread": 1.9, "size": 0.32, "up": 0.3, "yaw": e.yaw + PI, "cone": 0.7})
			f.flash(Fx.STAR, e.a + dir(e.yaw) * 0.7 + Vector3(0, 0.8, 0), 3.4, 0.16, e.c, {"n": 9.0, "e": 2.8})
			f.lane(Fx.L_FIRE, e.a + dir(e.yaw) * 0.4, e.a + dir(e.yaw) * 14.0, 1.2, 1.3, e.c, {"grow": 0.22, "prio": -3})
			f.lamp(e.a + dir(e.yaw) + Vector3(0, 1.4, 0), e.c[1], 4.0, 5.0, 0.35)
		"rhit":
			_boom(e.p, e.r, e.c, e.side, true)
			f.flash(Fx.STAR, e.p + Vector3(0, 0.9, 0), 4.2, 0.18, e.c, {"n": 5.0, "e": 2.8})
			f.sparks(e.p + Vector3(0, 0.6, 0), "star5", 18, 0.9, e.c, {"speed": 4.5, "up": 6.0, "face": 0.0, "size": 1.5})
			f.decal(Fx.SUNRAY, e.p, e.r, 0.9, e.c, {"n": 10.0, "spin": 0.4, "grow": 0.1})
		_:
			return false
	return true

func _falcon(e: Ev) -> bool:
	match e.s + e.ev:
		"wcast":
			var m := e.a + dir(e.yaw) * 0.8 + Vector3(0, 0.8, 0)
			f.flash(Fx.STAR, m, 1.5 + 1.4 * e.chg, 0.12, e.c, {"n": 4.0, "e": 2.6})
			f.puffs(e.a + dir(e.yaw) * 0.6 + Vector3(0, 0.4, 0), 6, 0.35, pal("_film"), {"spread": 1.0 + e.chg, "size": 0.16, "up": 0.1, "smoke": 0.0, "yaw": e.yaw, "cone": 0.35})
			f.sparks(m, "feather", 9, 0.9, e.c, {"speed": 2.4, "up": 1.6, "grav": -1.6, "drag": 2.5, "face": 0.0, "yaw": e.yaw + PI, "cone": 1.2, "size": 1.0})
		"whit":
			_tap(e.p, e.c, 1.2, "needle", 13)
			f.sparks(e.p + Vector3(0, 0.8, 0), "feather", 6, 0.9, e.c, {"speed": 2.0, "up": 2.0, "grav": -2.0, "drag": 2.0, "face": 0.0, "size": 1.0})
		"qhit":
			_boom(e.p, e.r, e.c, e.side)
			f.decal(Fx.SUNRAY, e.p, e.r, 0.7, e.c, {"n": 14.0, "spin": 0.0, "grow": 0.08})
			f.sparks(e.p + Vector3(0, 0.3, 0), "needle", 26, 0.45, e.c, {"speed": 9.0, "up": 1.6, "size": 1.5})
		"rcast":
			var m := e.a + dir(e.yaw) * 0.9 + Vector3(0, 0.8, 0)
			f.flash(Fx.STAR, m, 4.2, 0.18, e.c, {"n": 4.0, "e": 3.0})
			f.flash(Fx.RING, m, 2.6, 0.30, e.c)
			f.lane(Fx.L_LIGHT, e.a, e.a + dir(e.yaw) * 26.0, 1.5, 0.8, e.c, {"grow": 0.30})
			f.sparks(m, "feather", 26, 1.2, e.c, {"speed": 4.5, "up": 2.4, "grav": -1.8, "drag": 2.2, "face": 0.0, "size": 1.4})
			_dust(e.a, 1.5, 13, 0.30)
			f.lamp(m + Vector3(0, 0.6, 0), e.c[1], 5.0, 5.0, 0.35)
		"rhit":
			_tap(e.p, e.c, 2.4, "needle", 26)
			f.flash(Fx.CROSS, e.p + Vector3(0, 0.8, 0), 3.4, 0.35, e.c, {"a0": f.rng.randf() * 3.0})
			f.decal(Fx.SHOCK, e.p, 1.5, 0.45, e.c, {"side": e.side})
		_:
			return false
	return true

func _downpour(e: Ev) -> bool:
	match e.s + e.ev:
		"wdash":
			f.lane(Fx.L_WATER, e.a, e.b, 1.0, 0.8, e.c, {"grow": 0.16})
			_afterimages(e, 3)
			f.sparks(e.a + Vector3(0, 0.5, 0), "drop", 13, 0.5, e.c, {"speed": 3.0, "up": 3.0, "yaw": e.yaw + PI, "cone": 0.9, "size": 1.1})
		"whit":
			f.decal(Fx.SHOCK, e.p, e.r, 0.42, e.c, {"side": e.side, "grow": 0.14})
			f.sparks(e.p + Vector3(0, 0.7, 0), "needle", 36, 0.28, e.c, {"speed": 9.0, "up": 0.3, "grav": 0.0, "drag": 1.0, "size": 1.5, "r0": 0.4, "ring": 1.0, "stagger": 0.12})
			for i in 4:
				f.flash(Fx.STAR, e.p + Vector3(0, 0.8, 0) + dir(TAU * i / 4.0 + 0.4) * 0.65, 0.9, 0.08, pal("_gold"), {"n": 5.0, "delay": 0.04 * i})
			f.sparks(e.p + Vector3(0, 0.7, 0), "hex", 9, 0.7, pal("_gold"), {"speed": 2.0, "up": 4.5, "grav": -12.0, "lit": 1.0, "face": 0.0, "size": 0.45})
		"qcast":
			var m := e.a + dir(e.yaw) * 0.7 + Vector3(0, 0.75, 0)
			f.lane(Fx.L_LIGHT, e.a, e.a + dir(e.yaw) * 8.2, 1.4, 0.6, [e.c[1], e.c[2], e.c[2], e.c[3]], {"grow": 0.14, "prio": -3})
			for i in 6:
				var yy := e.yaw + (f.rng.randf() - 0.5) * 0.17
				var o := m + dir(e.yaw + PI / 2) * (0.22 if i % 2 == 0 else -0.22)
				f.flash(Fx.STAR, o, 0.95, 0.07, pal("_gold"), {"n": 5.0, "delay": 0.035 * i})
				f.ribbon(Fx.TRACER, o, o + dir(yy) * 8.0, 0.20, 0.18, e.c, {"delay": 0.035 * i})
			f.sparks(m, "hex", 9, 0.7, pal("_gold"), {"speed": 2.0, "up": 4.0, "grav": -12.0, "lit": 1.0, "face": 0.0, "yaw": e.yaw + PI, "cone": 1.0, "size": 0.45, "stagger": 0.2})
		"qhit":
			_tap(e.p, e.c, 1.0, "needle", 13)
			f.sparks(e.p + Vector3(0, 0.6, 0), "drop", 13, 0.5, e.c, {"speed": 3.0, "up": 3.5, "size": 1.1})
		"rcast":
			for i in 6:
				f.ribbon(Fx.TRACER, e.a + Vector3(0.12 * (i % 2 * 2 - 1), 0.9, 0), e.a + Vector3((f.rng.randf() - 0.5) * 2.0, 7.0, (f.rng.randf() - 0.5) * 2.0), 0.14, 0.18, e.c, {"delay": 0.04 * i})
				f.flash(Fx.STAR, e.a + Vector3(0.2 * (i % 2 * 2 - 1), 1.3, 0), 0.9, 0.07, pal("_gold"), {"delay": 0.04 * i})
		_:
			return false
	return true

func _drift(e: Ev) -> bool:
	var mag := [e.c[0], e.c[2], hexes(["8a2cf0"])[0], e.c[3]]
	match e.ev:
		"beam":
			var w := 0.55 + 0.45 * e.chg
			var y := Vector3(0, 0.75, 0)
			var o := e.a + dir(e.yaw) * 0.55 + y
			f.ribbon(Fx.BEAM, o, e.b + y, w, 0.42, e.c)
			f.ribbon(Fx.BOLT, o, e.b + y, w * 2.0, 0.38, mag, {"amp": 0.8})
			if e.chg >= 1.0:
				f.ribbon(Fx.BOLT, o, e.b + y, w * 2.4, 0.46, e.c, {"amp": 1.1})
			f.flash(Fx.STAR, o, 1.5 + 1.2 * e.chg, 0.13, e.c)
			f.flash(Fx.STAR, e.b + y, 1.2, 0.13, mag)
			f.lane(Fx.L_LIGHT, e.a, e.b, 0.5, 0.6, mag, {"grow": 0.03})
		"blink":
			f.puffs(e.a, 6, 0.35, mag, {"spread": 0.45, "size": 0.22, "up": 1.0, "smoke": 0.0})
			f.wall(3, e.a, 0.45, 1.9, 0.4, mag)
			f.ribbon(Fx.BOLT, e.a + Vector3(0, 0.7, 0), e.b + Vector3(0, 0.7, 0), 0.7, 0.3, mag)
			f.sparks(e.a + Vector3(0, 0.3, 0), "hex", 9, 0.5, mag, {"speed": 1.0, "up": 3.5, "grav": 0.0, "face": 0.0, "size": 1.0})
		"nova":
			f.decal(Fx.SHOCK, e.p, e.r, 0.5, mag, {"side": e.side, "grow": 0.16})
			f.decal(Fx.CIRCLE, e.p, e.r * 0.9, 0.7, e.c, {"n": 4.0, "spin": 3.0, "grow": 0.1})
			_zap(e.p, e.r, e.c, 8)
			f.flash(Fx.STAR, e.p + Vector3(0, 0.7, 0), 2.6, 0.13, e.c)
			f.lamp(e.p + Vector3(0, 1.2, 0), mag[1], 4.0, 4.5, 0.3)
		"open":
			f.sparks(e.p + Vector3(0, 0.3, 0), "streak", 26, 0.5, mag, {"speed": -6.5, "up": 0.8, "grav": 0.0, "drag": 0.0, "r0": e.r, "ring": 1.0, "size": 1.6, "swirl": 2.0})
			f.flash(Fx.RING, e.p + Vector3(0, 0.6, 0), e.r * 1.6, 0.4, mag)
		"collapse":
			f.flash(Fx.STAR, e.p + Vector3(0, 0.8, 0), 5.4, 0.18, e.c, {"n": 8.0, "e": 3.0})
			f.decal(Fx.SHOCK, e.p, e.r, 0.65, mag, {"side": e.side, "grow": 0.22})
			f.decal(Fx.CRACK, e.p, e.r * 0.95, 2.0, mag, {"prio": -4, "pw": 1.4})
			f.puffs(e.p, 18, 0.6, mag, {"spread": e.r * 0.85, "hollow": 0.85, "size": 0.40, "up": 0.3})
			_zap(e.p, e.r * 1.1, e.c, 10, 0.8)
			f.sparks(e.p + Vector3(0, 0.6, 0), "hex", 26, 0.8, mag, {"speed": 7.0, "up": 5.0, "face": 0.0, "size": 1.3})
			f.lamp(e.p + Vector3(0, 1.6, 0), mag[1], 7.0, 8.0, 0.5)
		"feed":
			pass
		_:
			return false
	return true

func _blade(e: Ev) -> bool:
	match e.ev:
		"blink":
			_afterimages(e, 3)
			f.puffs(e.a, 6, 0.4, pal("_film"), {"spread": 0.8, "size": 0.20, "up": 0.15, "smoke": 0.0, "yaw": e.yaw + PI, "cone": 0.8})
		"dashcut":
			var y := Vector3(0, 0.75, 0)
			f.ribbon(Fx.STROKE, e.a + y - dir(e.yaw) * 0.4, e.b + y + dir(e.yaw) * 0.8, 1.0, 0.42, e.c)
			f.ribbon(Fx.STROKE, e.a + y * 0.6, e.b + y * 0.6 + dir(e.yaw) * 0.5, 0.45, 0.55, e.c, {"delay": 0.05})
			f.lane(Fx.L_LIGHT, e.a, e.b, 0.9, 0.8, e.c, {"grow": 0.05})
			f.sparks(e.a.lerp(e.b, 0.55) + Vector3(0, 0.8, 0), "petal", 26, 1.1, e.c, {"speed": 2.8, "up": 2.2, "grav": -2.4, "drag": 2.0, "r0": 1.6, "face": 0.0, "size": 1.1, "stagger": 0.1})
			f.flash(Fx.STAR, e.b + y, 1.6, 0.12, e.c, {"n": 4.0})
		"oath":
			f.decal(Fx.CIRCLE, e.p, 1.25, 1.0, e.c, {"n": 3.0, "spin": 2.4, "grow": 0.14})
			f.wall(0, e.p, 0.7, 2.0, 0.55, e.c)
			f.sparks(e.p, "petal", 18, 0.9, e.c, {"speed": 0.3, "up": 3.4, "grav": -0.5, "r0": 0.9, "ring": 1.0, "swirl": 5.0, "face": 0.0, "size": 1.0})
		"execute":
			f.flash(Fx.CROSS, e.p + Vector3(0, 0.8, 0), 3.4, 0.42, e.c, {"a0": f.rng.randf_range(-0.3, 0.3), "e": 2.6})
			f.decal(Fx.SHOCK, e.p, 1.1, 0.4, e.c)
			f.sparks(e.p + Vector3(0, 0.8, 0), "petal", 18, 0.8, e.c, {"speed": 4.5, "up": 3.5, "grav": -4.0, "drag": 1.6, "face": 0.0, "size": 1.1})
		"dance":      # one of the cuts of the ultimate
			var y := Vector3(0, 0.75, 0)
			f.ribbon(Fx.STROKE, e.a + y, e.b + y, 0.55, 0.26, e.c)
			f.flash(Fx.CROSS, e.p + y, 2.5, 0.26, e.c, {"a0": f.rng.randf() * 3.0})
			f.slash(e.p + Vector3(0, 0.55, 0), f.rng.randf() * TAU, 1.35, 3.6, 0.28, e.c, {"rx": f.rng.randf_range(-0.5, 0.5), "rz": f.rng.randf_range(-0.5, 0.5)})
			f.sparks(e.p + y, "petal", 9, 0.7, e.c, {"speed": 3.0, "up": 2.4, "grav": -3.0, "drag": 1.6, "face": 0.0})
		"danceon":
			f.decal(Fx.CIRCLE, e.p, e.r, 1.6, e.c, {"n": 7.0, "spin": -1.6, "grow": 0.14})
			f.flash(Fx.RING, e.p + Vector3(0, 0.8, 0), 4.0, 0.35, e.c)
			for i in 7:
				var a := TAU * i / 7.0
				var s := f.prop("sword", Pr.sword, e.p, 1.7, {"size": 0.85, "delay": 0.03 * i})
				var base := e.p + dir(a) * 1.55
				s.tick = func(x: Fx.El, _d: float) -> void:
					x.n.position = base + Vector3(0, lerpf(3.4, -0.12, minf(1.0, pow(x.t / 0.14, 2.0))) - 1.3 * smoothstep(1.45, 1.7, x.t), 0)
					x.n.rotation = Vector3(0.12 * sin(a), -a, -0.12 * cos(a))
		_:
			return false
	return true

# ============================================================ 辅助
func _lumen(e: Ev) -> bool:
	match e.s + e.ev:
		"wcast":
			if e.tgt != null and e.tgt != e.h:
				f.ribbon(Fx.WAVE, e.a + Vector3(0, 1.0, 0), e.b + Vector3(0, 0.9, 0), 0.5, 0.45, e.c, {"amp": 0.6})
		"whit":
			_heal_on(e.tgt, e.c, true)
			f.sparks(e.p + Vector3(0, 1.6, 0), "feather", 9, 1.3, e.c, {"speed": 0.8, "up": 0.6, "grav": -1.4, "drag": 1.0, "r0": 0.5, "face": 0.0, "size": 1.1})
			f.lamp(e.p + Vector3(0, 1.5, 0), e.c[1], 2.5, 3.0, 0.5)
		"qhit":
			f.wall(0, e.p, e.r * 0.94, 3.2, 0.7, e.c, {"al0": 0.55, "grow": 0.06})
			f.decal(Fx.SUNRAY, e.p, e.r, 1.1, e.c, {"n": 12.0, "spin": 0.5, "grow": 0.12, "side": e.side})
			f.decal(Fx.SHOCK, e.p, e.r, 0.5, e.c)
			f.flash(Fx.STAR, e.p + Vector3(0, 0.6, 0), 3.0, 0.14, e.c, {"n": 8.0})
			for i in 5:
				var pos := e.p + dir(TAU * i / 5.0 + 0.3) * e.r * 0.62
				var s := f.prop("swordL", Pr.sword.bind("fffbe0", "ffb83c"), pos, 0.85, {"size": 0.9})
				s.tick = func(x: Fx.El, _d: float) -> void: x.n.position = pos + Vector3(0, -0.15 - 1.3 * smoothstep(0.6, 0.85, x.t), 0)
			f.sparks(e.p + Vector3(0, 0.3, 0), "streak", 18, 0.5, e.c, {"speed": 3.6, "up": 4.0, "size": 1.3})
			f.lamp(e.p + Vector3(0, 1.8, 0), e.c[1], 4.0, 5.0, 0.4)
		"rhit":
			f.decal(Fx.SUNRAY, e.p, e.r * 0.62, 2.0, e.c, {"n": 16.0, "spin": 0.35, "grow": 0.22})
			f.decal(Fx.CIRCLE, e.p, e.r * 0.40, 2.0, e.c, {"n": 8.0, "spin": -0.6, "grow": 0.2})
			f.decal(Fx.SHOCK, e.p, e.r, 0.8, e.c, {"grow": 0.42})
			f.wall(0, e.p, 1.0, 6.0, 1.3, e.c, {"al0": 0.8})
			f.sparks(e.p + Vector3(0, 3.0, 0), "feather", 36, 1.9, e.c, {"speed": 3.6, "up": 0.4, "grav": -1.4, "drag": 0.8, "r0": 1.0, "face": 0.0, "size": 1.5, "stagger": 0.3})
			_each_ally(e, 12.0, func(u) -> void: _heal_on(u, e.c, true))
			f.lamp(e.p + Vector3(0, 2.0, 0), e.c[1], 5.0, 9.0, 0.7)
		_:
			return false
	return true

func _seer(e: Ev) -> bool:
	match e.s + e.ev:
		"whit":
			_tap(e.p, e.c, 1.1, "star", 13)
			if e.tgt != null:
				var u = e.tgt
				_follow(f.decal(Fx.CIRCLE, e.p, 0.95, 1.7, e.c, {"n": 5.0, "spin": 1.2, "grow": 0.12}), u)
				for i in 5:         # a small constellation closes around the feet
					var a := TAU * i / 5.0
					var rb := f.ribbon(Fx.BEAM, e.p, e.p, 0.10, 1.5, e.c)
					rb.tick = func(x: Fx.El, _d: float) -> void:
						if is_instance_valid(u):
							var q := P(u.position, 0.45)
							f.span(x, q + dir(a + x.t) * 0.72, q + dir(a + x.t + TAU / 5.0) * 0.72)
		"qhit":
			_shield_on(e.tgt, e.c)
			if e.tgt != null:
				var u = e.tgt
				for i in 5:
					var a0 := TAU * i / 5.0
					var s := f.prop("starS", Pr.star.bind("f0dcff", "8b4dff", 0.20), e.p, 1.2)
					s.tick = func(x: Fx.El, _d: float) -> void:
						if is_instance_valid(u):
							x.n.position = P(u.position, 0.5 + 0.35 * sin(x.t * 5.0 + i)) + dir(a0 + x.t * 4.0) * lerpf(1.7, 0.8, Fx_ease(x.t / 0.25))
							x.n.scale = Vector3.ONE * (1.0 - smoothstep(0.9, 1.2, x.t))
		"rhit":
			if e.tgt != null:
				var u = e.tgt
				f.decal(Fx.SWIRL, e.p, 2.0, 3.0, e.c, {"n": 4.0, "spin": 0.7, "grow": 0.2})
				f.decal(Fx.CIRCLE, e.p, 1.7, 3.0, e.c, {"n": 7.0, "spin": -0.9, "grow": 0.2})
				f.wall(0, e.p, 0.95, 4.6, 0.9, e.c, {"al0": 0.8})
				f.flash(Fx.STAR, e.p + Vector3(0, 0.9, 0), 3.4, 0.18, e.c, {"n": 4.0, "e": 2.8})
				f.sparks(e.p, "star", 26, 2.8, e.c, {"speed": 0.15, "up": 1.3, "grav": 0.0, "r0": 1.5, "swirl": 1.2, "face": 2.0, "stagger": 1.5, "size": 1.1})
				for i in 3:
					var a0 := TAU * i / 3.0
					var s := f.prop("star", Pr.star, e.p, 2.9)
					s.tick = func(x: Fx.El, _d: float) -> void:
						if is_instance_valid(u):
							var a := a0 + x.t * 2.0
							x.n.position = P(u.position, 0.95 + 0.4 * sin(a * 1.5)) + dir(a) * 1.25
							x.n.scale = Vector3.ONE * 0.8 * (Fx_ease(x.t / 0.3) - smoothstep(2.6, 2.9, x.t))
		_:
			return false
	return true

func _tide(e: Ev) -> bool:
	match e.s + e.ev:
		"whit":
			_heal_on(e.tgt, e.c)
			_splash(e.p, 0.95, e.c, Color(0, 0, 0, 0), 9)
			var w := f.wall(1, e.p, 0.62, 1.9, 0.7, e.c, {"al0": 0.55, "grow": 0.12})
			if e.tgt != null:
				_follow(w, e.tgt)
		"rhit":
			f.decal(Fx.WATER, e.p, e.r, 1.45, e.c, {"side": e.side, "grow": 0.55})
			for i in 2:          # the wave itself runs out to the edge
				var wv := f.wall(1, e.p, e.r, 1.5 - 0.5 * i, 0.95, e.c, {"grow": 0.05, "delay": 0.12 * i, "al0": 0.9 - 0.3 * i})
				var R := e.r
				var hh := 1.5 - 0.5 * i
				wv.tick = func(x: Fx.El, _d: float) -> void:
					var q := R * lerpf(0.10, 1.0, Fx_ease(x.t / 0.62))
					x.n.scale = Vector3(q, hh, q)
					x.m.set_shader_parameter("rad", q)
			f.sparks(e.p + Vector3(0, 0.3, 0), "drop", 50, 0.95, e.c, {"speed": 9.0, "up": 5.5, "grav": -11.0, "size": 1.8})
			f.puffs(e.p, 26, 0.85, e.c, {"spread": e.r * 0.94, "hollow": 1.0, "size": 0.42, "up": 0.3, "smoke": 0.0, "lump": 1.3})
			_each_ally(e, e.r, func(u) -> void: _heal_on(u, e.c))
			f.lamp(e.p + Vector3(0, 1.6, 0), e.c[1], 4.0, 8.0, 0.6)
		_:
			return false
	return true

func _echo(e: Ev) -> bool:
	match e.s + e.ev:
		"wcast":
			if e.tgt != null and e.tgt != e.h:
				var u = e.tgt
				var h = e.h
				for i in 2:
					var rb := f.ribbon(Fx.WAVE, e.a, e.b, 0.9 - 0.3 * i, 0.9, e.c)
					rb.tick = func(x: Fx.El, _d: float) -> void:
						if is_instance_valid(u):
							f.span(x, P(h.position, 0.85), P(u.position, 0.8))
		"whit":
			_shield_on(e.tgt, e.c)
			var nt := f.sparks(e.p + Vector3(0, 0.3, 0), "note", 9, 1.1, e.c, {"speed": 0.4, "up": 2.2, "grav": 0.0, "r0": 0.7, "face": 2.0, "stagger": 0.4, "size": 1.5, "swirl": 1.0})
			if e.tgt != null:
				_follow(nt, e.tgt)
		"qcast":
			for i in 2:
				f.flash(Fx.RING, e.a + dir(e.yaw) * 0.6 + Vector3(0, 0.8, 0), 1.8 + i, 0.28, e.c, {"delay": 0.06 * i})
		"qhit":
			_tap(e.p, e.c, 1.0, "note", 9)
			f.decal(Fx.SOUND, e.p, 0.9, 0.6, e.c, {"grow": 0.1, "n": 8.0})
		"rhit":
			f.decal(Fx.SHOCK, e.p, e.r, 0.5, e.c, {"side": e.side})
			f.flash(Fx.RING, e.p + Vector3(0, 0.8, 0), 3.2, 0.40, e.c)
			f.wall(3, e.p, e.r * 0.97, 1.5, 0.8, e.c)
			f.lamp(e.p + Vector3(0, 1.6, 0), e.c[1], 4.0, 6.0, 0.5)
		_:
			return false
	return true

func _harborlight(e: Ev) -> bool:
	var warm := hexes(["fffbe0", "ffdf82", "ffad3a", "7a5028"])
	match e.s + e.ev:
		"wcast":
			if e.tgt != null and e.tgt != e.h:
				f.ribbon(Fx.WAVE, e.a + Vector3(0, 1.1, 0), e.b + Vector3(0, 1.2, 0), 0.45, 0.5, warm, {"amp": 0.7})
		"whit":
			_heal_on(e.tgt, warm)
			_shield_on(e.tgt, e.c, 3)
			if e.tgt != null:
				_lantern_over(e.tgt, 1.7, 1.35)
		"qcast":
			f.ribbon(Fx.ROPE, e.a + Vector3(0, 0.8, 0), e.a + dir(e.yaw) * 8.6 + Vector3(0, 0.6, 0), 0.5, 0.55, [warm[0], warm[1], e.c[1], e.c[2]])
			f.lane(Fx.L_LIGHT, e.a, e.a + dir(e.yaw) * 8.8, 1.0, 0.9, e.c, {"grow": 0.20})
		"qhit":
			_tap(e.p, warm, 1.0, "star", 9)
			f.decal(Fx.CIRCLE, e.p, 0.85, 1.1, e.c, {"n": 6.0, "spin": 1.5})
		"rhit":
			f.decal(Fx.WATER, e.p, e.r, 1.45, e.c, {"side": e.side, "grow": 0.55})
			f.decal(Fx.SUNRAY, e.p, e.r * 0.5, 1.8, warm, {"n": 14.0, "spin": 0.4, "grow": 0.3})
			var wv := f.wall(0, e.p, e.r, 1.7, 1.0, [e.c[0], e.c[1], e.c[2], e.c[3]], {"grow": 0.05})
			var R := e.r
			wv.tick = func(x: Fx.El, _d: float) -> void:
				var q := R * lerpf(0.10, 1.0, Fx_ease(x.t / 0.6))
				x.n.scale = Vector3(q, 1.7, q)
				x.m.set_shader_parameter("rad", q)
			for i in 9:           # lanterns drift up over the harbour
				var p0 := e.p + dir(TAU * i / 9.0) * e.r * (0.42 if i % 2 == 0 else 0.72)
				var l := f.prop("lantern", Pr.lantern, p0, 2.2, {"size": 1.2, "delay": 0.05 * i})
				l.tick = func(x: Fx.El, _d: float) -> void:
					x.n.position = p0 + Vector3(0.12 * sin(x.t * 2.4 + i), 0.3 + 0.95 * x.t, 0)
					x.n.scale = Vector3.ONE * 1.2 * (Fx_ease(x.t / 0.25) - smoothstep(1.8, 2.2, x.t))
			_each_ally(e, e.r, func(u) -> void:
				_heal_on(u, warm)
				_shield_on(u, e.c, 3))
			f.lamp(e.p + Vector3(0, 1.8, 0), warm[1], 5.0, 8.0, 0.8)
		_:
			return false
	return true

func _lantern_over(u, sec: float, size: float) -> void:
	var l := f.prop("lantern", Pr.lantern, P(u.position), sec, {"size": size})
	l.tick = func(x: Fx.El, _d: float) -> void:
		if is_instance_valid(u):
			x.n.position = P(u.position, lerpf(3.6, 2.05, Fx_ease(x.t / 0.3)) + 0.06 * sin(x.t * 5.0)) + Vector3(0.55, 0, 0.1)
			x.n.rotation.z = 0.25 * sin(x.t * 4.0) * exp(-x.t * 1.5)
			x.n.scale = Vector3.ONE * size * (1.0 - smoothstep(sec - 0.3, sec, x.t))

func _banner(e: Ev) -> bool:
	var gold := pal("_gold")
	match e.s + e.ev:
		"whit":
			f.decal(Fx.SHOCK, e.p, e.r, 0.5, e.c, {"side": e.side})
			_dust(e.p, 1.1, 9, 0.24)
			f.flash(Fx.STAR, e.p + Vector3(0, 0.4, 0), 2.2, 0.13, gold)
			f.sparks(e.p + Vector3(0, 0.3, 0), "petal", 18, 0.9, [gold[0], gold[1], e.c[1], e.c[2]], {"speed": 2.6, "up": 4.5, "grav": -5.0, "drag": 1.4, "face": 0.0, "size": 1.1})
		"qcast":
			f.flash(Fx.STAR, e.a + dir(e.yaw) * 0.7 + Vector3(0, 0.9, 0), 1.8, 0.13, gold)
			for i in 3:
				f.flash(Fx.RING, e.a + dir(e.yaw) * (0.6 + 0.3 * i) + Vector3(0, 0.85, 0), 1.3 + 0.5 * i, 0.26, gold, {"delay": 0.05 * i})
		"qhit":
			_tap(e.p, gold, 1.4, "star5", 13)
			f.decal(Fx.SOUND, e.p, 1.0, 0.6, e.c, {"n": 7.0, "grow": 0.1})
		"rhit":
			f.decal(Fx.CHEVRON, e.p, e.r * 0.72, 1.6, e.c, {"n": 12.0, "grow": 0.35})
			f.decal(Fx.CIRCLE, e.p, 2.2, 1.8, gold, {"n": 8.0, "spin": 0.5, "grow": 0.15})
			f.decal(Fx.SHOCK, e.p, e.r * 0.72, 0.7, e.c, {"grow": 0.36})
			for i in 3:
				f.flash(Fx.RING, e.p + Vector3(0, 1.2, 0), 2.2 + 0.5 * i, 0.34, gold, {"delay": 0.11 * i})
			for i in 6:
				var a := TAU * i / 6.0
				_plant_flag(e.p + dir(a) * 2.2, 1.9, 0.04 * i, 0.8)
			_each_ally(e, 9.0, func(u) -> void:
				_shield_on(u, gold, 3)
				_follow(f.decal(Fx.CHEVRON, P(u.position), 1.2, 1.2, e.c, {"n": 6.0, "grow": 0.1}), u)
				_follow(f.sparks(P(u.position), "arrow", 9, 0.9, [gold[0], gold[1], e.c[1], e.c[2]], {"speed": 0.2, "up": 3.0, "grav": 0.0, "r0": 0.7, "face": 2.0, "stagger": 0.5, "size": 1.4}), u))
			f.lamp(e.p + Vector3(0, 1.8, 0), gold[1], 4.0, 7.0, 0.5)
		_:
			return false
	return true

func _plant_flag(p: Vector3, sec: float, delay := 0.0, size := 1.0) -> Fx.El:
	var fl := f.prop("flag", Pr.flag, p, sec, {"size": size, "delay": delay, "rot": f.rng.randf_range(-0.3, 0.3)})
	fl.tick = func(x: Fx.El, _d: float) -> void:
		Pr.wave_flag(x.n, x.t)
		var dn: float = minf(1.0, pow(x.t / 0.13, 2.0))
		x.n.position.y = lerpf(2.6, 0.0, dn) - (0.0 if x.held else 2.4 * size * smoothstep(x.life - 0.25, x.life, x.t) if x.out0 < 0.0 else 2.4 * size * clampf((x.t - x.out0) / x.life, 0.0, 1.0))
	return fl

# ============================================================ things that fly
## head: a model or a kind of light; tail: a ribbon; mark: what stays on the ground; bits: what falls off on the way
const SHOTS := {
	"anchor_w": {"head": "hook", "chain": true, "bits": "streak", "size": 1.0},
	"frost_w": {"head": "lance", "tail": 0.55, "len": 1.8, "spikes": true, "mark": 22, "bits": "shard", "size": 1.0},
	"bedrock_w": {"head": "", "spikes": true, "mark": 20, "bits": "stone", "dust": true, "size": 1.0},
	"ember_w": {"head": "orb", "tail": 0.95, "len": 2.4, "fire": true, "mark": 21, "bits": "streak", "size": 1.0},
	"cinderline_w": {"head": "orb", "tail": 0.55, "len": 2.0, "bits": "streak", "size": 0.75},
	"cinderline_r": {"head": "comet", "tail": 1.35, "len": 5.5, "fire": true, "bits": "star5", "size": 1.25},
	"falcon_w": {"head": "bullet", "tail": 0.22, "len": 5.0, "kind": 5, "size": 1.0, "rings": true, "mark": 24},
	"falcon_r": {"head": "hawk", "tail": 0.9, "len": 6.0, "bits": "feather", "size": 1.15, "rings": true},
	"downpour_q": {"head": "bullets", "size": 1.0},
	"seer_w": {"head": "star", "tail": 0.5, "len": 2.2, "bits": "star", "size": 1.0, "spin": 9.0},
	"echo_q": {"head": "crescent", "size": 1.0, "bits": "note"},
	"banner_q": {"head": "crescentG", "size": 1.0, "rings": true, "bits": "star5"},
	"harborlight_q": {"head": "lantern", "tail": 0.55, "len": 2.6, "bits": "star", "size": 1.2}}

func _head(key: String) -> Callable:
	match key:
		"hook": return Pr.hook
		"lance": return Pr.lance
		"comet": return Pr.comet
		"hawk": return Pr.hawk
		"star": return Pr.star
		"lantern": return Pr.lantern
		"crescent": return Pr.crescent
		"crescentG": return Pr.crescent.bind("fff0b0", "ff6a8c")
	return Callable()

## s = {"sh": the shot of the kit, "els": [...]}; called when it appears
func shot_new(h, sh: Dictionary) -> Dictionary:
	var sk: String = str((sh["ctx"] as Dictionary).get("s", "w"))
	var id: String = str(h.hid)
	var cfg: Dictionary = SHOTS.get(id + "_" + sk, {"head": "orb", "tail": 0.5, "len": 1.8, "size": 0.8})
	var c := pal(id)
	var chg: float = float((sh["ctx"] as Dictionary).get("charge", 0.0))
	var p := P(sh["pos"], 0.72)
	var yaw: float = (sh["dir"] as Vector2).angle()
	var s := {"sh": sh, "h": h, "cfg": cfg, "c": c, "p0": P(sh["pos"]), "next": 0.0, "run": 0.0, "head": null, "tail": null, "tail2": null, "chain": null, "yaw": yaw, "chg": chg, "wide": float(sh["w"]) * 0.01}
	var wide: float = maxf(0.7, s["wide"])
	var hk: String = cfg["head"]
	var size: float = float(cfg["size"]) * (1.0 + 0.45 * chg)
	if hk in ["orb", "bullet"]:
		s["head"] = f.flash(Fx.ORB, p, (wide * 1.25 if hk == "orb" else 0.42) * size, 1.0, c, {"held": true})
	elif hk == "bullets":
		var bl := []
		for i in 10:
			var off: float = (f.rng.randf() - 0.5) * wide * 0.85
			bl.append([f.ribbon(Fx.TRACER, p, p, 0.24, 1.0, c, {"held": true}), off, f.rng.randf() * 2.4])
		s["bullets"] = bl
	elif hk != "":
		var mk := _head(hk)
		s["head"] = f.prop("shot_" + hk, mk, p, 1.0, {"held": true, "rot": PI / 2 - yaw, "size": size * (wide if hk.begins_with("crescent") else 1.0) * (1.15 if hk.begins_with("crescent") else 1.0)})
	if cfg.has("tail"):
		s["tail"] = f.ribbon(int(cfg.get("kind", Fx.TAIL)), p, p, float(cfg["tail"]) * (1.0 + 0.5 * chg), 1.0, c, {"held": true})
	if cfg.has("chain"):
		s["chain"] = f.prop("chain", Pr.chain, Vector3.ZERO, 1.0, {"held": true})
	return s

func shot_move(s: Dictionary, d: float) -> void:
	var sh: Dictionary = s["sh"]
	var cfg: Dictionary = s["cfg"]
	var c: Array = s["c"]
	var p := P(sh["pos"], 0.72)
	var gp := P(sh["pos"])
	var fwd := dir(s["yaw"])
	var run: float = gp.distance_to(s["p0"])
	var hd = s["head"]
	if hd != null:
		hd.n.position = p
		if cfg.has("spin"):
			hd.n.rotation.y += d * float(cfg["spin"])
		elif cfg["head"] == "hawk":
			for q in ["wL", "wR"]:
				(hd.n.get_node(q) as Node3D).rotation.z = (0.35 * sin(hd.t * 22.0) + 0.15) * (1.0 if q == "wR" else -1.0)
	if s["tail"] != null:
		var ln: float = minf(run, float(cfg["len"]) * (1.0 + 0.3 * float(s["chg"])))
		f.span(s["tail"], p - fwd * ln, p)
	if s.has("bullets"):
		var sd := dir(float(s["yaw"]) + PI / 2)
		for b in s["bullets"]:
			var q: Vector3 = p + sd * float(b[1]) - fwd * float(b[2])
			f.span(b[0], q - fwd * minf(run, 1.3), q)
	if s["chain"] != null:
		Pr.lay_chain(s["chain"].n, P(s["h"].position, 0.75), p, 0.10)
	# things left behind, by distance travelled
	if cfg.get("spikes", false):
		var step := 0.55
		while run > float(s["next"]) + step:
			s["next"] = float(s["next"]) + step
			var q2: Vector3 = (s["p0"] as Vector3) + fwd * float(s["next"])
			var ice: bool = str(cfg["head"]) == "lance"
			var hw: float = float(s["wide"]) * 0.5
			for k in 2:
				f.spikes(q2 + dir(float(s["yaw"]) + PI / 2) * hw * (0.75 if k == 0 else -0.75) * f.rng.randf_range(0.5, 1.0), "one", ice, 1, 0.75 if ice else 0.95, c if ice else hexes(["ffe9c8", "c99a66", "8a6040", "46302c"]), {"size": (0.52 if ice else 0.80) * f.rng.randf_range(0.8, 1.15), "seed": f.rng.randf() * 9.0})
			if cfg.has("dust") and int(float(s["next"]) / step) % 2 == 0:
				f.puffs(q2, 4, 0.45, pal("_film"), {"spread": hw * 1.3, "size": 0.24, "up": 0.15, "smoke": 0.0})
	s["run"] = float(s["run"]) + d
	if cfg.has("bits") and float(s["run"]) > 0.045:
		s["run"] = 0.0
		var bt: String = cfg["bits"]
		f.sparks(p, bt, 4, 0.45, c, {"speed": 1.5, "up": 1.6, "grav": -4.0, "face": 1.0 if bt == "streak" else 2.0 if bt in ["note", "star"] else 0.0, "size": 0.9, "yaw": float(s["yaw"]) + PI, "cone": 1.3, "lit": 1.0 if bt in ["stone", "shard"] else 0.0})
		if cfg.has("fire"):
			f.puffs(p - fwd * 0.3 - Vector3(0, 0.45, 0), 4, 0.36, c, {"spread": 0.22, "size": 0.26 * float(cfg["size"]) * (1.0 + 0.4 * float(s["chg"])), "up": 0.2})
		if cfg.has("rings") and not s.has("ringed"):
			s["ringed"] = true
			f.flash(Fx.RING, p, 1.8 * float(cfg["size"]), 0.28, c)

func shot_end(s: Dictionary) -> void:
	var p := P(s["sh"]["pos"], 0.72)
	var cfg: Dictionary = s["cfg"]
	var c: Array = s["c"]
	var gp := P(s["sh"]["pos"])
	for k in ["head", "chain"]:
		f.drop(s[k])
	f.let_go(s["tail"], 0.16)
	for b in s.get("bullets", []):
		f.let_go(b[0], 0.08)
	if cfg.has("mark"):
		var w: float = float(s["wide"]) * (1.15 if int(cfg["mark"]) != 21 else 0.75)
		f.lane(int(cfg["mark"]), s["p0"], gp, w, 1.6, c, {"grow": 0.01, "prio": -4})
	f.flash(Fx.STAR, p, 0.9, 0.10, c, {"n": 6.0})
	f.sparks(p, "streak", 6, 0.3, c, {"speed": 3.0, "up": 2.0})

# ============================================================ areas that stay
func zone_new(h, z: Dictionary) -> Dictionary:
	var s := {"z": z, "h": h, "els": [], "tick": Callable(), "acc": 0.0}
	var id: String = str(h.hid)
	var sk: String = str((z["ctx"] as Dictionary).get("s", "r"))
	var c := pal(id)
	var p := P(z["pos"])
	var r: float = float(z["r"]) * 0.01
	var dur: float = float(z["dur"])
	var els: Array = s["els"]
	var hold := {"held": true}
	match id + "_" + sk + ("_wait" if str(z["kind"]) == "delay" else ""):
		"ember_r_wait":
			var m := f.prop("meteor", Pr.meteor, p, 1.0, {"held": true, "size": 1.35})
			var tl := f.ribbon(Fx.TAIL, p, p, 1.5, 1.0, c, hold)
			var sd := f.decal(Fx.GLOW, p, r * 0.8, 1.0, [c[0], c[1], c[2], c[3]], {"held": true, "pw": 0.0})
			els.append_array([m, tl, sd])
			s["tick"] = func(_d: float) -> void:
				var k: float = clampf(float(z["t"]) / dur, 0.0, 1.0)
				var q := p + Vector3(-3.4, 9.5, -2.2) * (1.0 - pow(k, 1.6)) + Vector3(0, 0.4, 0)
				m.n.position = q
				m.n.rotation += Vector3(0.10, 0.06, 0.03)
				f.span(tl, q + Vector3(-1.5, 4.2, -1.0) * minf(1.0, k * 4.0 + 0.2), q)
				sd.m.set_shader_parameter("pw", 1.3 * k * k)
		"ember_r":
			els.append(f.decal(Fx.LAVA, p, r, 1.0, c, {"held": true, "grow": 0.18}))
			els.append(f.sparks(p, "streak", 18, 1.1, c, {"held": true, "loop": 1.0, "speed": 0.1, "up": 2.0, "grav": 0.0, "r0": r * 0.95, "size": 0.9}))
			els.append(f.wall(2, p, r * 0.97, 0.62, 1.0, c, {"held": true}))
		"tide_q":
			els.append(f.decal(Fx.SWIRL, p, r, 1.0, c, {"held": true, "n": 4.0, "spin": 0.75, "grow": 0.2}))
			els.append(f.wall(1, p, r * 0.97, 0.55, 1.0, c, {"held": true, "al0": 0.8}))
			els.append(f.sparks(p + Vector3(0, 0.15, 0), "drop", 26, 0.8, c, {"held": true, "loop": 1.0, "speed": -1.6, "up": 1.2, "grav": -1.5, "drag": 0.0, "r0": r * 0.95, "ring": 1.0, "swirl": -2.6, "size": 1.2}))
		"rail_r":
			els.append(f.decal(Fx.MAGNET, p, r, 1.0, c, {"held": true, "spin": 0.6}))
			els.append(f.dome(2, p, r, 1.0, c, {"held": true, "tall": 0.42, "al0": 0.65}))
			s["tick"] = func(d: float) -> void:
				s["acc"] = float(s["acc"]) + d
				if float(s["acc"]) > 0.16:
					s["acc"] = 0.0
					var q := P(z["pos"])
					var a := f.rng.randf() * TAU
					f.ribbon(Fx.BOLT, q + Vector3(0, 0.8, 0), q + dir(a) * r * 0.97 + Vector3(0, 0.05, 0), 0.6, 0.22, c)
		"echo_r":
			els.append(f.decal(Fx.SOUND, p, r, 1.0, c, {"held": true, "n": 9.0}))
			els.append(f.decal(Fx.CIRCLE, p, r * 0.55, 1.0, c, {"held": true, "n": 8.0, "spin": 0.5}))
			els.append(f.sparks(p + Vector3(0, 0.1, 0), "note", 18, 1.5, c, {"held": true, "loop": 1.0, "speed": 0.2, "up": 1.5, "grav": 0.0, "r0": r * 0.9, "face": 2.0, "size": 1.7}))
			s["tick"] = func(d: float) -> void:
				s["acc"] = float(s["acc"]) + d
				if float(s["acc"]) > 1.0:
					s["acc"] = 0.0
					f.decal(Fx.SHOCK, p, r, 0.9, c, {"grow": 0.55})
		"downpour_r":
			els.append(f.decal(Fx.RAIN, p, r, 1.0, c, {"held": true}))
			els.append(f.decal(Fx.GLOW, p + Vector3(0, 0, 0), r * 1.05, 1.0, [c[3], Color("10204a"), c[3], c[3]], {"held": true, "pw": 0.8, "prio": -4}))
			var rn := []
			for i in 22:
				rn.append([f.ribbon(Fx.TRACER, p, p, 0.19, 1.0, c, {"held": true}), i / 22.0, Vector3.ZERO, true])
				els.append(rn[i][0])
			s["tick"] = func(d: float) -> void:
				for b in rn:
					b[1] = float(b[1]) + d / 0.20
					if float(b[1]) >= 1.0 or b[3]:
						if not b[3]:
							f.sparks((b[2] as Vector3) + Vector3(0, 0.05, 0), "drop", 4, 0.28, c, {"speed": 1.6, "up": 2.6, "grav": -12.0, "size": 0.9})
							f.flash(Fx.STAR, (b[2] as Vector3) + Vector3(0, 0.12, 0), 0.55, 0.07, c, {"n": 5.0})
						b[3] = false
						b[1] = fmod(float(b[1]), 1.0)
						var a := f.rng.randf() * TAU
						b[2] = P(z["pos"]) + dir(a) * r * 0.95 * sqrt(f.rng.randf())
					var y: float = lerpf(6.5, 0.0, float(b[1]))
					var q: Vector3 = b[2]
					f.span(b[0], q + Vector3(-0.12, 0.95, -0.12) * 1.8 + Vector3(-0.1 * y, y, -0.1 * y), q + Vector3(-0.1 * y, y, -0.1 * y))
		"banner_w":
			els.append(f.decal(Fx.CIRCLE, p, r, 1.0, c, {"held": true, "n": 8.0, "spin": 0.25}))
			els.append(f.decal(Fx.CHEVRON, p, r * 0.9, 1.0, c, {"held": true, "n": 8.0}))
			var fl := _plant_flag(p, 1.0, 0.0, 1.25)
			fl.held = true
			els.append(fl)
		"anchor_r_wait":
			els.append(f.decal(Fx.SWIRL, p, r, 1.0, pal("_sea"), {"held": true, "n": 5.0, "spin": 1.1, "grow": dur}))
			var an := f.prop("anchor", Pr.anchor, p + Vector3(0, 9, 0), 1.0, {"held": true, "size": 1.7, "rot": 0.5})
			s["tick"] = func(_d: float) -> void:
				var k: float = clampf(float(z["t"]) / dur, 0.0, 1.0)
				an.n.position = p + Vector3(0, 9.0 * (1.0 - pow(k, 3.0)) - 0.2, 0)
			s["end"] = func(ok: bool) -> void:
				if ok:
					an.held = false
					an.life = an.t + 1.5
					an.n.position = p + Vector3(0, -0.2, 0)
					an.n.rotation = Vector3(0.16, 0.5, 0.12)
					an.tick = func(x: Fx.El, _d: float) -> void: x.n.position.y = -0.2 - 3.0 * smoothstep(x.life - 0.4, x.life, x.t)
				else:
					f.drop(an)
		"lumen_q_wait":
			for i in 5:
				var pos := p + dir(TAU * i / 5.0 + 0.3) * r * 0.62
				var sw := f.prop("swordL", Pr.sword.bind("fffbe0", "ffb83c"), pos, 1.0, {"held": true, "size": 0.9})
				els.append(sw)
				sw.tick = func(x: Fx.El, _d: float) -> void:
					var k: float = clampf(float(z["t"]) / dur, 0.0, 1.0)
					x.n.position = pos + Vector3(0, lerpf(3.4, -0.15, clampf((k - 0.55) / 0.45, 0.0, 1.0) ** 2), 0)
					x.n.scale = Vector3.ONE * 0.9 * Fx_ease(k * 3.0)
					x.n.rotation.y = x.t * 5.0 * (1.0 - k)
			els.append(f.decal(Fx.CIRCLE, p, r * 0.9, 1.0, c, {"held": true, "n": 5.0, "spin": 1.2}))
		"ember_q_wait":
			els.append(f.decal(Fx.CIRCLE, p, r * 0.92, 1.0, c, {"held": true, "n": 6.0, "spin": 2.0}))
			els.append(f.sparks(p + Vector3(0, 0.2, 0), "streak", 18, 0.4, c, {"held": true, "loop": 1.0, "speed": -3.4, "up": 0.7, "grav": 0.0, "drag": 0.0, "r0": r, "ring": 1.0, "size": 1.2}))
		"cinderline_q_wait":
			for i in 2:
				var dd := dir(PI / 4 + PI / 2 * i)
				els.append(f.ribbon(Fx.ROPE, p - dd * r * 0.95 + Vector3(0, 0.2, 0), p + dd * r * 0.95 + Vector3(0, 0.2, 0), 0.4, 1.0, c, hold))
		"falcon_q_wait":        # the grenade flies in an arc and lies there blinking
			var g := f.flash(Fx.ORB, p, 0.55, 1.0, c, hold)
			els.append(g)
			var a0 := P(h.position, 0.9)
			g.tick = func(x: Fx.El, _d: float) -> void:
				var k: float = clampf(float(z["t"]) / dur, 0.0, 1.0)
				x.n.position = a0.lerp(p + Vector3(0, 0.15, 0), k) + Vector3(0, 2.2 * k * (1.0 - k) * 4.0 * 0.5, 0)
		"breakwater_q_wait":
			els.append(f.decal(Fx.WATER, p, r, 1.0, c, {"held": true, "grow": dur}))
			els.append(f.sparks(p, "drop", 18, 0.35, c, {"held": true, "loop": 1.0, "speed": 0.3, "up": 3.2, "grav": -9.0, "r0": r * 0.9}))
		"bedrock_r_wait":
			els.append(f.decal(Fx.CRACK, p, r, 1.0, c, {"held": true, "grow": dur * 1.1, "pw": 1.5, "prio": -4}))
			els.append(f.sparks(p, "stone", 26, 0.5, hexes(["ffe9c8", "c99a66", "8a6040", "46302c"]), {"held": true, "loop": 1.0, "speed": 0.2, "up": 3.4, "grav": -13.0, "r0": r * 0.92, "lit": 1.0, "face": 0.0, "size": 1.0}))
	return s

func zone_move(s: Dictionary, d: float) -> void:
	var z: Dictionary = s["z"]
	if z.get("follow", null) != null:
		var p := P(z["pos"])
		for e in s["els"]:
			if e.on and e.key != "ribbon":
				e.n.position = Vector3(p.x, e.n.position.y, p.z)
	if (s["tick"] as Callable).is_valid():
		(s["tick"] as Callable).call(d)

func zone_end(s: Dictionary) -> void:
	var z: Dictionary = s["z"]
	var ok: bool = float(z["t"]) >= float(z["dur"]) - 0.02
	if s.has("end"):
		(s["end"] as Callable).call(ok)
	for e in s["els"]:
		if e.m == null or str(z.get("kind", "zone")) == "delay":
			if e.on and e.key == "prop_flag":
				f.let_go(e, 0.3)
			else:
				f.drop(e)
		else:
			f.let_go(e, 0.45)

# ============================================================ the black hole of 漂移者 (his kit keeps its own list)
func hole_new(h, sg: Dictionary) -> Dictionary:
	var c := pal("drift")
	var mag := [c[0], c[2], Color("6a22d8"), c[3]]
	var p := P(sg["pos"])
	var r: float = float(sg["r"]) * 0.01
	var s := {"z": sg, "h": h, "acc": 0.0, "els": [
		f.decal(Fx.HOLE, p, r, 1.0, mag, {"held": true, "grow": 0.3}),
		f.decal(Fx.GLOW, p, r * 1.15, 1.0, [c[3], Color("180630"), c[3], c[3]], {"held": true, "pw": 0.9, "prio": -4}),
		f.dome(5, p + Vector3(0, 0.55, 0), 0.42, 1.0, [c[0], Color("ff9cff"), Color("0a0016"), c[3]], {"held": true}),
		f.sparks(p + Vector3(0, 0.25, 0), "streak", 36, 0.7, mag, {"held": true, "loop": 1.0, "speed": -3.6, "up": 0.4, "grav": 0.0, "drag": 0.0, "r0": r, "ring": 1.0, "swirl": 3.0, "size": 1.3})]}
	s["tick"] = func(d: float) -> void:
		s["acc"] = float(s["acc"]) + d
		if float(s["acc"]) > 0.22:
			s["acc"] = 0.0
			var a := f.rng.randf() * TAU
			f.ribbon(Fx.BOLT, p + dir(a) * r * 0.98 + Vector3(0, 0.1, 0), p + Vector3(0, 0.6, 0), 0.5, 0.24, c)
	return s

# ============================================================ basic attacks
func swing(h, d: Vector2, strong: bool) -> void:
	var c := pal(str(h.hid))
	var p := P(h.position, 0.55)
	var reach: float = h.melee_reach() * 0.01
	var fl: float = 1.0 if int(h.stats.get("atk_fired", 0)) % 2 == 0 else 0.0
	f.slash(p, d.angle(), reach, h.melee_arc(), 0.26 if not strong else 0.32, c, {"flip": fl, "inner": 0.36 if not strong else 0.18})
	if strong:
		f.sparks(p + dir(d.angle()) * reach * 0.8, "petal", 6, 0.5, c, {"speed": 3.0, "up": 2.0, "face": 0.0})

## the head of a basic attack that flies
func bolt_head(_ow, _b: Dictionary, p: Vector3, c: Array, sc: Color) -> Fx.El:
	return f.flash(Fx.ORB, p, 0.34, 1.0, [Color.WHITE, c[1], sc, sc], {"held": true})

## a bolt that ends: a small spark, in the colour of the shooter
func bolt_end(p: Vector2, yaw: float, c: Array) -> void:
	f.flash(Fx.STAR, P(p, 0.72), 0.62, 0.08, c, {"n": 5.0})
	f.sparks(P(p, 0.72), "streak", 4, 0.22, c, {"speed": 3.0, "up": 1.2, "yaw": yaw + PI, "cone": 1.0, "size": 0.75})

# ============================================================ the rest of the match
func generic_ring(p: Vector2, r1: float, life: float, col: Color) -> void:
	var c := [Color.WHITE.lerp(col, 0.15), col.lightened(0.15), col, col.darkened(0.7)]
	f.decal(Fx.SHOCK, P(p), r1 * 0.01, life + 0.1, c, {"grow": life * 0.5})

func generic_burst(p: Vector2, n: int, spd: float, life: float, col: Color) -> void:
	var c := [Color.WHITE.lerp(col, 0.3), col.lightened(0.15), col, col.darkened(0.7)]
	f.sparks(P(p, 0.5), "streak", n, life, c, {"speed": clampf(spd * 0.012, 1.4, 5.5), "up": 3.5})

func knocked_out(p: Vector2, col: Color) -> void:
	var c := [Color.WHITE, col.lightened(0.2), col, Color("2a1c4a")]
	f.flash(Fx.STAR, P(p, 0.8), 3.4, 0.16, c, {"n": 9.0, "e": 2.8})
	f.decal(Fx.SHOCK, P(p), 2.6, 0.7, c, {"grow": 0.28})
	f.puffs(P(p), 13, 0.75, c, {"spread": 1.0, "size": 0.36, "up": 0.9})
	f.sparks(P(p, 0.5), "star5", 13, 1.0, c, {"speed": 3.4, "up": 6.5, "face": 0.0, "size": 1.5})
	f.sparks(P(p, 0.5), "shard", 18, 0.9, c, {"speed": 4.4, "up": 5.5, "face": 0.0, "lit": 1.0, "size": 1.5})
	f.wall(0, P(p), 0.55, 4.5, 0.8, c, {"al0": 0.8})
