extends Node3D
## 卡通特效库（3D 画面）：所有特效都由这几种基础件拼成，基础件的画法在 toy/fx/*.gdshader。
##   decal 地面痕迹 · lane 一条路上的痕迹 · puffs 火球/烟/水花 · sparks 飞散的碎片 · spikes 地里长出来的冰和石头 ·
##   ribbon 闪电/光束/拖尾 · flash 对着镜头的闪光 · slash 刀光 · wall 竖着的光柱/水墙 · dome 护罩 · prop 小模型
## 每个技能怎么拼：fx_skills.gd。画面专用：不读也不改对局的随机数，暂停和顿帧时跟着停。
## 每一件都从池子里拿（同一种网格 + 着色器），用完放回去；动画全在着色器里算，这里每帧只写 t 和 k 两个数。
const K := preload("res://toy/kit.gd")
const SH := {
	"decal": preload("res://toy/fx/decal.gdshader"), "puff": preload("res://toy/fx/puff.gdshader"), "spark": preload("res://toy/fx/spark.gdshader"),
	"spike": preload("res://toy/fx/spike.gdshader"), "spike_line": preload("res://toy/fx/spike_line.gdshader"), "ribbon": preload("res://toy/fx/ribbon.gdshader"),
	"flash": preload("res://toy/fx/flash.gdshader"), "slash": preload("res://toy/fx/slash.gdshader"), "wall": preload("res://toy/fx/wall.gdshader"), "dome": preload("res://toy/fx/dome.gdshader"),
	"paint": preload("res://toy/fx/paint.gdshader"), "smoke": preload("res://toy/fx/smoke.gdshader")}
const NOISE := preload("res://toy/fx/noise.png")
const CRACKS := preload("res://toy/fx/cracks.png")
const HUGE := AABB(Vector3(-40, -10, -40), Vector3(80, 30, 80))
const MAX_LIVE := 420          # far above a full team fight (about 150); a guard, not a budget
# kinds of the ground shader
const SHOCK := 0
const SCORCH := 1
const CRACK := 2
const SWIRL := 3
const CIRCLE := 4
const FROST := 5
const WATER := 6
const SUNRAY := 7
const SOUND := 8
const CHEVRON := 9
const HEX := 10
const LAVA := 11
const MAGNET := 12
const RAIN := 13
const HOLE := 14
const GLOW := 15
const SINK := 16
const L_CRACK := 20
const L_FIRE := 21
const L_ICE := 22
const L_RAIL := 23
const L_LIGHT := 24
const L_WATER := 25
# kinds of the ribbon shader
const BOLT := 0
const BEAM := 1
const STROKE := 2
const WAVE := 3
const TAIL := 4
const TRACER := 5
const ROPE := 6
# kinds of the flash shader
const STAR := 0
const SOFT := 1
const RING := 2
const CROSS := 3
const ORB := 4

## one running piece
class El extends RefCounted:
	var n: Node3D
	var m: ShaderMaterial
	var key := ""
	var t := 0.0
	var life := 1.0
	var delay := 0.0
	var held := false          # stays until let_go()
	var out0 := -1.0           # when it was let go
	var tick := Callable()     # tick(el, delta), for pieces that move
	var on := true
	var rank := 0              # level of the skill it belongs to (fx_fine.gd LV), 0 = none
	var main := false          # the one piece that carries the skill; the others stand back
	var born := 0.0
	var paint := false

var live: Array = []
var pools := {}
var rng := RandomNumberGenerator.new()
var _mesh := {}
var made := 0
## levels of loudness (the new look): while lv is set, every new piece is scaled to it. {"rank", "e": light, "a": cover}
var lv := {}
const CALM := 0.80              # all that is painted, so that the heroes are the strongest thing on the screen
const SIDE_E := 0.62
const SIDE_A := 0.55
var now := 0.0
var _ult_at := -9.0           # when the newest ultimate struck: what was there before it steps back for a moment

func _init() -> void:
	for x in SH:
		(SH[x] as Shader).set_default_texture_parameter("fx_noise", NOISE)
		(SH[x] as Shader).set_default_texture_parameter("fx_cracks", CRACKS)

# ============================================================ running
func step(d: float) -> void:
	now += d
	var keep: Array = []
	var crowd := 0
	var ults := 0
	for e: El in live:
		if e.on and e.paint:
			crowd += 1
			if e.rank == 5 and e.main and e.t < 0.6:
				ults += 1
	for e: El in live:
		if not e.on:
			continue
		if e.delay > 0.0:
			e.delay -= d
			if e.delay > 0.0:
				keep.append(e)
				continue
			e.n.visible = true
		else:
			e.t += d
		var k: float = 0.0
		if e.held:
			k = 0.0
		elif e.out0 >= 0.0:
			k = 0.42 + 0.58 * (e.t - e.out0) / e.life
		else:
			k = e.t / e.life
		if k >= 1.0:
			_give(e)
			continue
		if e.m != null:
			e.m.set_shader_parameter("t", e.t)
			e.m.set_shader_parameter("k", k)
			if e.paint:
				e.m.set_shader_parameter("soft", _soft(e, crowd, ults) * CALM)
		if e.tick.is_valid():
			e.tick.call(e, d)
		keep.append(e)
	live = keep
	_count_lamps()

## who is heard in a crowd: the piece that carries a skill, and of those the newest ultimate. The rest makes room, decoration first
func _soft(e: El, crowd: int, ults: int) -> float:
	if e.rank == 0:
		return clampf(1.0 - (live.size() - 12) / 50.0, 0.38, 1.0)
	var s: float = clampf(1.0 - (crowd - 8) / 50.0, 0.55, 1.0) if e.main else clampf(1.0 - (crowd - 5) / 18.0, 0.15, 1.0)
	if e.rank == 5 and e.main:
		s /= sqrt(maxf(1.0, ults * 0.6))
	if e.born < _ult_at - 0.05 and now - _ult_at < 0.9:
		s *= lerpf(0.45, 1.0, smoothstep(0.35, 0.9, now - _ult_at))
	return s

func _give(e: El) -> void:
	e.on = false
	e.n.visible = false
	e.tick = Callable()
	(pools[e.key] as Array).append([e.n, e.m])

## a held piece fades now
func let_go(e, sec := 0.35) -> void:
	if e == null or not e.on or not e.held:
		return
	e.held = false
	e.out0 = e.t
	e.life = maxf(sec, 0.02)

func drop(e) -> void:
	if e != null and e.on:
		_give(e)

func clear() -> void:
	for e: El in live:
		if e.on:
			_give(e)
	live = []

func _take(key: String, make: Callable) -> El:
	var e := El.new()
	e.key = key
	if not pools.has(key):
		pools[key] = []
	var p: Array = pools[key]
	if p.is_empty():
		var a: Array = make.call()
		e.n = a[0]
		e.m = a[1]
		add_child(e.n)
		made += 1
	else:
		var b: Array = p.pop_back()
		e.n = b[0]
		e.m = b[1]
	e.n.visible = true
	live.append(e)
	return e

func _geo(key: String, sh: String, mesh_of: Callable, prio: int, line := false) -> El:
	return _take(key, func() -> Array:
		var res = mesh_of.call()
		var g: GeometryInstance3D
		if res is MultiMesh:
			g = MultiMeshInstance3D.new()
			(g as MultiMeshInstance3D).multimesh = res
		else:
			g = MeshInstance3D.new()
			(g as MeshInstance3D).mesh = res
		var m := ShaderMaterial.new()
		m.shader = SH[sh]
		m.render_priority = prio
		if line:
			var l := ShaderMaterial.new()
			l.shader = SH["spike_line"]
			m.next_pass = l
		g.material_override = m
		g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		g.custom_aabb = HUGE
		return [g, m])

func _put(e: El, life: float, p: Vector3, pal: Array, o: Dictionary, defs: Dictionary) -> El:
	e.life = maxf(life, 0.02)
	e.held = bool(o.get("held", false))
	e.delay = float(o.get("delay", 0.0))
	e.n.position = p
	e.born = now
	e.paint = false
	e.rank = int(lv.get("rank", 0))
	e.main = bool(o.get("main", false))
	if e.delay > 0.0:
		e.n.visible = false
	for k in defs:
		var v = o.get(k, defs[k])
		if e.rank > 0:
			match k:
				"e", "halo": v = float(v) * float(lv["e"]) * (1.0 if e.main else SIDE_E)
				"body", "al0", "dens": v = float(v) * float(lv["a"]) * (1.0 if e.main else SIDE_A)
		e.m.set_shader_parameter(k, v)
	e.m.set_shader_parameter("seed", float(o.get("seed", rng.randf() * 10.0)))
	e.m.set_shader_parameter("t", 0.0)
	e.m.set_shader_parameter("k", 0.0)
	for i in 4:
		e.m.set_shader_parameter(["c0", "c1", "c2", "c3"][i], pal[i])
	return e

# ============================================================ the pieces
func _once(key: String, make: Callable):
	if not _mesh.has(key):
		_mesh[key] = make.call()
	return _mesh[key]

func _plane() -> Mesh:
	return _once("plane", func() -> Mesh:
		var m := PlaneMesh.new()
		m.size = Vector2.ONE
		return m)

func decal(kind: int, p: Vector3, r: float, life: float, pal: Array, o := {}) -> El:
	var e := _geo("decal", "decal", _plane, -2)
	_put(e, life, Vector3(p.x, float(o.get("y", 0.045)), p.z), pal, o, {"grow": 0.22, "n": 6.0, "spin": 0.3, "pw": 1.0, "side": Color(1, 1, 1, 0)})
	e.m.set_shader_parameter("kind", kind)
	e.m.set_shader_parameter("rad", r)
	e.m.render_priority = int(o.get("prio", -2))
	e.n.scale = Vector3(r * 2.0, 1.0, r * 2.0)
	e.n.rotation = Vector3(0, float(o.get("rot", 0.0)), 0)
	return e

## a mark along the way from a to b, w wide
func lane(kind: int, a: Vector3, b: Vector3, w: float, life: float, pal: Array, o := {}) -> El:
	var d := b - a
	d.y = 0.0
	var ln: float = maxf(d.length(), 0.05)
	var e := decal(kind, (a + b) * 0.5, ln, life, pal, o)
	e.m.set_shader_parameter("wid", w)
	e.n.scale = Vector3(ln, 1.0, w)
	e.n.rotation = Vector3(0, atan2(-d.z, d.x), 0)
	return e

static func bucket(n: int) -> int:
	for b in [4, 6, 9, 13, 18, 26, 36, 50]:
		if n <= b:
			return b
	return 50

func _cloud(mesh: Mesh, n: int) -> MultiMesh:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = mesh
	mm.instance_count = n
	var rg := RandomNumberGenerator.new()
	rg.seed = 71 + n
	for i in n:
		mm.set_instance_transform(i, Transform3D.IDENTITY)
		mm.set_instance_custom_data(i, Color((i + rg.randf() * 0.8) / n, rg.randf(), rg.randf(), rg.randf()))      # x: spread evenly around the circle
	return mm

func puffs(p: Vector3, n: int, life: float, pal: Array, o := {}) -> El:
	n = bucket(n)
	var e := _geo("puff%d" % n, "puff", func() -> MultiMesh: return _once("puff%d" % n, func() -> MultiMesh: return _cloud(K.ell(Vector3.ONE, 16, 10), n)), 0)
	return _put(e, life + float(o.get("stagger", 0.08)), p, pal, o.merged({"life": life}), {"life": 0.7, "spread": 1.2, "hollow": 0.0, "up": 0.5, "size": 0.45, "cone": 3.2, "yaw": 0.0, "lump": 1.0, "stagger": 0.08, "smoke": 1.0})

func bit(name: String) -> Mesh:
	return _once("bit_" + name, func() -> Mesh:
		match name:
			"streak": return K.loft([Vector3(0, 0, -0.34), Vector3(0, 0, 0.10)], [0.004, 0.036], 5, Vector3.UP, 1)
			"needle": return K.loft([Vector3(0, 0, -0.42), Vector3(0, 0, 0.0), Vector3(0, 0, 0.16)], [0.004, 0.030, 0.004], 5, Vector3.UP, 1)
			"shard": return K.crystal(0.055, 0.13, 0.07, 4)
			"stone": return K.crystal(0.10, 0.09, 0.08, 5)
			"petal": return K.plate([Vector2(0, -0.13), Vector2(0.055, 0.0), Vector2(0, 0.13), Vector2(-0.055, 0.0)], 0.012, 0.002)
			"feather": return K.plate([Vector2(0, -0.20), Vector2(0.05, -0.05), Vector2(0.045, 0.10), Vector2(0, 0.20), Vector2(-0.045, 0.10), Vector2(-0.05, -0.05)], 0.012, 0.002)
			"star": return K.plate(K.star_poly(4, 0.13, 0.04), 0.02, 0.004)
			"star5": return K.plate(K.star_poly(5, 0.12, 0.055), 0.03, 0.006)
			"plus": return K.plate([Vector2(-0.035, -0.11), Vector2(0.035, -0.11), Vector2(0.035, -0.035), Vector2(0.11, -0.035), Vector2(0.11, 0.035), Vector2(0.035, 0.035), Vector2(0.035, 0.11), Vector2(-0.035, 0.11), Vector2(-0.035, 0.035), Vector2(-0.11, 0.035), Vector2(-0.11, -0.035), Vector2(-0.035, -0.035)], 0.03, 0.006)
			"note": return _merge([[K.ell(Vector3(0.060, 0.045, 0.02), 10, 6), Vector3(-0.03, -0.08, 0)], [K.rbox(Vector3(0.018, 0.22, 0.02), 0.004, 1), Vector3(0.024, 0.03, 0)], [K.plate([Vector2(0, 0), Vector2(0.09, -0.05), Vector2(0.09, -0.01), Vector2(0, 0.055)], 0.02, 0.003), Vector3(0.024, 0.085, 0)]])
			"drop": return K.ell(Vector3(0.05, 0.05, 0.085), 8, 6)
			"arrow": return K.plate([Vector2(0, 0.13), Vector2(0.09, 0.02), Vector2(0.035, 0.02), Vector2(0.035, -0.11), Vector2(-0.035, -0.11), Vector2(-0.035, 0.02), Vector2(-0.09, 0.02)], 0.02, 0.004)
			"hex": return K.plate(range(6).map(func(i): return Vector2.from_angle(TAU * i / 6.0) * 0.11), 0.02, 0.004)
		return K.ell(Vector3.ONE * 0.05, 8, 6))

func _merge(parts: Array) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for q in parts:
		st.append_from(q[0], 0, Transform3D(Basis.IDENTITY, q[1]))
	return st.commit()

func sparks(p: Vector3, mesh: String, n: int, life: float, pal: Array, o := {}) -> El:
	n = bucket(n)
	var key := "sp_%s%d" % [mesh, n]
	var e := _geo(key, "spark", func() -> MultiMesh: return _once(key, func() -> MultiMesh: return _cloud(bit(mesh), n)), 1)
	return _put(e, life + float(o.get("stagger", 0.03)), p, pal, o.merged({"life": life}), {"life": 0.6, "speed": 4.0, "up": 3.0, "grav": -9.0, "drag": 1.2, "r0": 0.0, "ring": 0.0, "cone": 3.2, "yaw": 0.0, "size": 1.0, "stagger": 0.03, "face": 1.0, "swirl": 0.0, "loop": 0.0, "lit": 0.0, "e": 1.8, "fade": 1.0})

## layout: ring | disc | lane (along +x, 0..1) | one
func spikes(p: Vector3, layout: String, ice: bool, n: int, life: float, pal: Array, o := {}) -> El:
	n = bucket(n) if layout != "one" else n
	var mn: String = "ice" if ice else "rock"
	var key := "sk_%s_%s%d" % [layout, mn, n]
	var e := _geo(key, "spike", func() -> MultiMesh: return _once(key, func() -> MultiMesh: return _field(layout, ice, n)), 0, true)
	_put(e, life, p, pal, o.merged({"life": life}), {"life": 1.0, "place": Vector2.ONE, "size": 0.6, "tall": 1.0, "wave": 0.0, "lean": 0.35, "sink": 0.0})
	e.m.set_shader_parameter("icy", 1.0 if ice else 0.0)
	var l: ShaderMaterial = e.m.next_pass
	for k in ["life", "place", "size", "tall", "wave", "lean", "sink", "seed"]:
		l.set_shader_parameter(k, e.m.get_shader_parameter(k))
	e.n.rotation = Vector3(0, float(o.get("rot", 0.0)), 0)
	e.tick = func(x: El, _d: float) -> void: (x.m.next_pass as ShaderMaterial).set_shader_parameter("t", x.t)
	return e

func _field(layout: String, ice: bool, n: int) -> MultiMesh:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = _once("spike_" + ("i" if ice else "r"), func() -> Mesh: return K.crystal(0.20, 1.0, 0.0001, 5) if ice else K.lathe([Vector2(0, 0.80), Vector2(0.15, 0.74), Vector2(0.27, 0.34), Vector2(0.34, 0.0)], 5))
	mm.instance_count = n
	var rg := RandomNumberGenerator.new()
	rg.seed = 5 + n
	for i in n:
		mm.set_instance_transform(i, Transform3D.IDENTITY)
		var u: float = float(i) / n
		var c := Color(0, 0, 0, rg.randf())
		match layout:
			"ring":
				var a: float = TAU * (u + rg.randf_range(-0.2, 0.2) / n)
				var rr: float = rg.randf_range(0.90, 1.0)
				c.r = cos(a) * rr
				c.g = sin(a) * rr
				c.b = rg.randf()
			"disc":
				var a2: float = i * 2.399963
				var r2: float = sqrt((i + 0.6) / n)
				c.r = cos(a2) * r2
				c.g = sin(a2) * r2
				c.b = r2
			"lane":
				c.r = (i + 0.5) / n
				c.g = (1.0 if i % 2 == 0 else -1.0) * rg.randf_range(0.12, 0.42)
				c.b = c.r
		mm.set_instance_custom_data(i, c)
	return mm

func ribbon(kind: int, a: Vector3, b: Vector3, w: float, life: float, pal: Array, o := {}) -> El:
	var e := _geo("ribbon", "ribbon", _plane2, 2)
	_put(e, life, Vector3.ZERO, pal, o, {"amp": 1.0})
	e.m.set_shader_parameter("kind", kind)
	e.m.set_shader_parameter("w", w)
	span(e, a, b)
	return e

func _plane2() -> Mesh:
	return _once("quad", func() -> Mesh:
		var m := QuadMesh.new()
		m.size = Vector2.ONE
		return m)

func span(e: El, a: Vector3, b: Vector3) -> void:
	e.m.set_shader_parameter("a", a)
	e.m.set_shader_parameter("b", b)

func flash(kind: int, p: Vector3, size: float, life: float, pal: Array, o := {}) -> El:
	var e := _geo("flash", "flash", _plane2, 3)
	_put(e, life, p, pal, o, {"n": 7.0, "e": 2.2, "a0": 0.0})
	e.m.set_shader_parameter("kind", kind)
	e.n.scale = Vector3.ONE * size
	return e

func slash(p: Vector3, yaw: float, reach: float, arc: float, life: float, pal: Array, o := {}) -> El:
	var e := _geo("slash", "slash", func() -> Mesh: return _once("strip", _strip), 2)
	_put(e, life, p, pal, o, {"inner": 0.30, "flip": 0.0, "tilt": 0.10, "torn": 1.0})
	e.m.set_shader_parameter("reach", reach)
	e.m.set_shader_parameter("arc", arc)
	e.n.rotation = Vector3(float(o.get("rx", 0.0)), -yaw, float(o.get("rz", 0.0)))
	return e

func _strip() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for x in 40:
		for q in [[x, 0], [x + 1, 0], [x + 1, 1], [x, 0], [x + 1, 1], [x, 1]]:
			st.set_normal(Vector3.UP)
			st.set_uv(Vector2(float(q[0]) / 40.0, float(q[1])))
			st.add_vertex(Vector3(float(q[0]) / 40.0, 0, float(q[1])))
	return st.commit()

func wall(kind: int, p: Vector3, r: float, h: float, life: float, pal: Array, o := {}) -> El:
	var e := _geo("wall", "wall", func() -> Mesh: return _once("tube", _tube), 1)
	_put(e, life, p, pal, o, {"grow": 0.15, "al0": 1.0})
	e.m.set_shader_parameter("kind", kind)
	e.m.set_shader_parameter("rad", r)
	e.n.scale = Vector3(r, h, r)
	return e

func _tube() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for x in 48:
		for q in [[x, 0], [x + 1, 0], [x + 1, 1], [x, 0], [x + 1, 1], [x, 1]]:
			var a: float = TAU * float(q[0]) / 48.0
			st.set_normal(Vector3(cos(a), 0, sin(a)))
			st.set_uv(Vector2(float(q[0]) / 48.0, float(q[1])))
			st.add_vertex(Vector3(cos(a), float(q[1]), sin(a)))
	return st.commit()

func dome(kind: int, p: Vector3, r: float, life: float, pal: Array, o := {}) -> El:
	var e := _geo("dome", "dome", func() -> Mesh: return _once("ball", func() -> Mesh: return K.ell(Vector3.ONE, 32, 20)), 1)
	_put(e, life, p, pal, o, {"al0": 1.0, "hit": 0.0, "grow": 0.15})
	e.m.set_shader_parameter("kind", kind)
	e.n.scale = Vector3(r, r * float(o.get("tall", 1.0)), r)
	return e

# ------------------------------------------------------------ painted pictures (the new look, tools/gen_fx_paint.py)
func pic(name: String) -> Texture2D:
	return load("res://art/fx/paint_%s.png" % name)

const PAINT := {"grow": 0.12, "from": 0.35, "spin": 0.0, "hold": 0.35, "wipe": 0.0, "e": 1.9, "body": 1.0, "halo": 0.6, "a0": 0.0}
func _paint(name: String, mode: int, key: String, mesh: Callable, prio: int, life: float, p: Vector3, pal: Array, o: Dictionary) -> El:
	var e := _geo(key, "paint", mesh, prio)
	if name == "hit":                    # the flash of the blow is always in front: it lasts a tenth of a second
		o = o.merged({"main": true})
	_put(e, life, p, pal, o, PAINT)
	e.paint = true
	if e.rank == 5 and e.main and name != "hit":
		_ult_at = now
	e.m.set_shader_parameter("tex", pic(name))
	e.m.set_shader_parameter("mode", mode)
	e.m.set_shader_parameter("soft", _soft(e, 0, 0) * (1.0 if name == "hit" else CALM))
	e.m.render_priority = 60 if name == "hit" else int(o.get("prio", prio))       # the flash of a blow is seen on the hero it hits
	return e

## painted on the ground, r = its real radius
func ground(name: String, p: Vector3, r: float, life: float, pal: Array, o := {}) -> El:
	var e := _paint(name, 0, "pg", _plane, -1, life, Vector3(p.x, float(o.get("y", 0.05)), p.z), pal, o)
	e.n.scale = Vector3(r * 2.0, 1.0, r * 2.0)
	e.n.rotation = Vector3(0, float(o.get("rot", 0.0)), 0)
	return e

## a picture that faces the camera
func card(name: String, p: Vector3, size: float, life: float, pal: Array, o := {}) -> El:
	var e := _paint(name, 1, "pc", _plane2, 3, life, p, pal, o)
	e.n.scale = Vector3(size, size * float(o.get("tall", 1.0)), size)
	return e

## a brush stroke from a to b
func stroke(a: Vector3, b: Vector3, w: float, life: float, pal: Array, o := {}) -> El:
	var e := _paint(str(o.get("pic", "stroke")), 2, "ps", _plane2, 2, life, Vector3.ZERO, pal, {"wipe": 0.30, "hold": 0.25}.merged(o, true))
	e.m.set_shader_parameter("w", w)
	span(e, a, b)
	return e

## the cut of a blade: an arc round p
func cut(p: Vector3, yaw: float, reach: float, arc: float, life: float, pal: Array, o := {}) -> El:
	var e := _paint("cut", 3, "pk", func() -> Mesh: return _once("strip", _strip), 2, life, p, pal, {"wipe": 0.35, "hold": 0.22, "halo": 0.35}.merged(o, true))
	e.m.set_shader_parameter("reach", reach)
	e.m.set_shader_parameter("arc", arc)
	e.m.set_shader_parameter("inner", float(o.get("inner", 0.35)))
	e.m.set_shader_parameter("flip", float(o.get("flip", 0.0)))
	e.n.rotation = Vector3(float(o.get("rx", 0.0)), -yaw, float(o.get("rz", 0.0)))
	return e

func smoke(p: Vector3, n: int, life: float, pal: Array, o := {}) -> El:
	n = bucket(n)
	var e := _geo("smoke%d" % n, "smoke", func() -> MultiMesh: return _once("smoke%d" % n, func() -> MultiMesh: return _cloud(_plane2(), n)), 0)
	_put(e, life + float(o.get("stagger", 0.06)), p, pal, o.merged({"life": life}), {"life": 0.7, "spread": 1.2, "hollow": 0.0, "up": 0.35, "size": 0.7, "cone": 3.2, "yaw": 0.0, "stagger": 0.06, "dens": 0.7})
	e.m.set_shader_parameter("tex", pic("smoke"))
	return e

## a small model (fx_props.gd). tick(el, delta) moves it
# ============================================================ the things (tools/hero3d/fx_things.py): what a hero's skills are made of
const T_BODY := preload("res://toy/rig_thing.gdshader")
const T_LINE := preload("res://toy/rig_line.gdshader")
const T_DIR := "res://art/hero3d/fx_%s"
static var _tm := {}
## Things are quieter than heroes: darker, less light of their own, a thin line instead of the heavy one that says "somebody".
const T_BRIGHT := 0.62
const T_GLOW := 0.80
const T_PX := 0.75
static var _men: Image
static var _men_t: ImageTexture
## where the heroes are, for rig_thing.gdshader. list: Array of Vector3 (their feet)
static func tell(list: Array) -> void:
	if _men == null:
		_men = Image.create(8, 1, false, Image.FORMAT_RGBAF)
		_men_t = ImageTexture.create_from_image(_men)
		T_BODY.set_default_texture_parameter("men", _men_t)
	for i in 8:
		_men.set_pixel(i, 0, Color(list[i].x, list[i].y, list[i].z, 1.0) if i < list.size() else Color(0, 0, 0, 0))
	_men_t.update(_men)

static func thing_mat(name: String) -> ShaderMaterial:
	if not _tm.has(name):
		var m := ShaderMaterial.new()
		m.shader = T_BODY
		m.set_shader_parameter("tex", load(T_DIR % name + "_col.png"))
		m.set_shader_parameter("mask", load(T_DIR % name + "_mask.png"))
		m.set_shader_parameter("glow", T_GLOW)
		m.set_shader_parameter("bright", T_BRIGHT)
		var l := ShaderMaterial.new()
		l.shader = T_LINE
		l.set_shader_parameter("tex", load(T_DIR % name + "_col.png"))
		l.set_shader_parameter("px", T_PX)
		m.next_pass = l
		_tm[name] = m
	return _tm[name]

static func thing_mesh(name: String) -> Mesh:
	if not _tm.has("mesh_" + name):
		var n: Node3D = (load(T_DIR % name + ".glb") as PackedScene).instantiate()
		_tm["mesh_" + name] = (n.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D).mesh
		n.free()
	return _tm["mesh_" + name]

## one thing. It pops up and goes by itself:  in / out = seconds, how = "pop" grows, "drop" falls from `from` metres, "rise" comes out of
## the ground (deep = how far), "" = stands there; it leaves by shrinking ("pop"), sinking ("rise", "drop") or melting (melt = true)
func thing(name: String, p: Vector3, life: float, o := {}) -> El:
	var e := _take("th_" + name, func() -> Array:
		var g := MeshInstance3D.new()
		g.mesh = thing_mesh(name)
		g.material_override = thing_mat(name)
		g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		return [g, null])
	var g: MeshInstance3D = e.n
	e.life = maxf(life, 0.02)
	e.held = bool(o.get("held", false))
	e.delay = float(o.get("delay", 0.0))
	e.n.visible = e.delay <= 0.0
	g.set_instance_shader_parameter("melt", 0.0)
	g.set_instance_shader_parameter("flash", 0.0)
	g.set_instance_shader_parameter("worn", 1.0 if bool(o.get("worn", false)) else 0.0)
	var size: float = float(o.get("size", 1.0))
	var how: String = str(o.get("how", "pop"))
	var tin: float = float(o.get("in", 0.12))
	var tout: float = float(o.get("out", 0.22))
	var deep: float = float(o.get("deep", 1.2)) * size
	var from: float = float(o.get("from", 7.0))
	var melt: bool = bool(o.get("melt", false))
	var move: Callable = o.get("move", Callable())        # move(el, t): sets position and rotation; the coming and going is added on top
	var stay: float = e.life
	e.n.position = p
	e.n.rotation = o.get("rot3", Vector3(0, float(o.get("rot", 0.0)), 0))
	var show := func(x: El, _d: float) -> void:
		var pos := p
		if move.is_valid():
			move.call(x, x.t)
			pos = x.n.position
		var a: float = clampf(x.t / maxf(tin, 0.001), 0.0, 1.0)
		var b: float = 0.0
		if x.out0 >= 0.0:
			b = clampf((x.t - x.out0) / maxf(x.life, 0.001), 0.0, 1.0)
		elif not x.held:
			b = clampf((x.t - (stay - tout)) / maxf(tout, 0.001), 0.0, 1.0)
		var s: float = size
		match how:
			"pop":
				s *= (1.0 - pow(1.0 - a, 3.0)) * (1.0 + 0.22 * sin(a * PI)) if a < 1.0 else 1.0
				if not melt:
					s *= 1.0 - b * b
			"drop":
				pos.y += from * (1.0 - a * a)
				if not melt:
					pos.y -= deep * b * b
			"rise":
				pos.y -= deep * pow(1.0 - a, 3.0) - 0.10 * size * sin(a * PI)
				if not melt:
					pos.y -= deep * b * b
		if melt:
			g.set_instance_shader_parameter("melt", b)
		x.n.position = pos
		x.n.scale = Vector3.ONE * maxf(s, 0.001)
	e.tick = show
	show.call(e, 0.0)
	return e

## many of the same in one draw call. at(i, t) -> Transform3D; what should not be seen gets a scale of zero
func flock(name: String, n: int, life: float, at: Callable, o := {}) -> El:
	var key := "fl_%s%d" % [name, n]
	var e := _take(key, func() -> Array:
		var g := MultiMeshInstance3D.new()
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = thing_mesh(name)
		mm.instance_count = n
		g.multimesh = mm
		g.material_override = thing_mat(name)
		g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if bool(o.get("shadow", true)) else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		g.custom_aabb = HUGE
		return [g, null])
	var g: MultiMeshInstance3D = e.n
	g.set_instance_shader_parameter("melt", 0.0)
	g.set_instance_shader_parameter("worn", 1.0 if bool(o.get("worn", false)) else 0.0)
	g.position = Vector3.ZERO
	g.rotation = Vector3.ZERO
	g.scale = Vector3.ONE
	e.life = maxf(life, 0.02)
	e.held = bool(o.get("held", false))
	e.delay = float(o.get("delay", 0.0))
	e.n.visible = e.delay <= 0.0
	var show := func(x: El, _d: float) -> void:
		var b: float = 1.0 if x.out0 < 0.0 else maxf(0.001, 1.0 - pow((x.t - x.out0) / maxf(x.life, 0.001), 2.0))
		for i in n:
			var q: Transform3D = at.call(i, x.t)
			if b < 1.0:
				q.basis = q.basis.scaled(Vector3.ONE * b)
			g.multimesh.set_instance_transform(i, q)
	e.tick = show
	show.call(e, 0.0)
	return e

## a chain or a rope: pieces of `name` (each `step` long, along z) laid along a line of points. line(t) -> PackedVector3Array
func string(name: String, step: float, life: float, line: Callable, o := {}) -> El:
	var most: int = int(o.get("most", 48))
	var twist: float = float(o.get("twist", 0.0))       # links of a chain stand crosswise
	var fat: float = float(o.get("fat", 1.0))
	return flock(name, most, life, func(i: int, t: float) -> Transform3D:
		if i == 0:
			_pts = line.call(t)
			_len = [0.0]
			for k in range(1, _pts.size()):
				_len.append(float(_len[k - 1]) + _pts[k - 1].distance_to(_pts[k]))
		var all: float = float(_len[-1])
		var cnt: int = mini(most, int(round(all / step)))
		if i >= cnt or all < 0.02:
			return Transform3D(Basis.from_scale(Vector3.ONE * 0.0001), Vector3(0, -9, 0))
		var st: float = all / cnt
		var s: float = (i + 0.5) * st
		var k2 := 1
		while k2 < _len.size() - 1 and float(_len[k2]) < s:
			k2 += 1
		var a: Vector3 = _pts[k2 - 1]
		var b: Vector3 = _pts[k2]
		var u: float = (s - float(_len[k2 - 1])) / maxf(0.0001, float(_len[k2]) - float(_len[k2 - 1]))
		var d := (b - a).normalized() if a.distance_to(b) > 0.0001 else Vector3.RIGHT
		var bs := Basis.looking_at(d, Vector3.UP if absf(d.y) < 0.95 else Vector3.RIGHT)
		return Transform3D(bs * Basis(Vector3(0, 0, 1), twist * i) * Basis.from_scale(Vector3(fat, fat, st / step)), a.lerp(b, u)), o)
var _pts: PackedVector3Array
var _len: Array = []

func prop(key: String, make: Callable, p: Vector3, life: float, o := {}) -> El:
	var e := _take("prop_" + key, func() -> Array:
		var n: Node3D = make.call()
		for g in n.find_children("*", "GeometryInstance3D", true, false):
			(g as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if bool(o.get("shadow", false)) else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		return [n, null])
	e.life = maxf(life, 0.02)
	e.held = bool(o.get("held", false))
	e.delay = float(o.get("delay", 0.0))
	e.n.visible = e.delay <= 0.0
	e.n.position = p
	e.n.rotation = o.get("rot3", Vector3(0, float(o.get("rot", 0.0)), 0))
	e.n.scale = Vector3.ONE * float(o.get("size", 1.0))
	return e

## a lamp that flares up and dies. At most four at a time: lights are the expensive part
var _lamps := 0
func lamp(p: Vector3, col: Color, e0: float, r: float, life: float) -> void:
	if GameSettings.fine_art:
		e0 *= 0.45               # the painted shapes carry the light already
	if _lamps >= 4:
		return
	_lamps += 1
	var e := _take("lamp", func() -> Array:
		var l := OmniLight3D.new()
		l.shadow_enabled = false
		return [l, null])
	e.life = life
	e.n.position = p
	var l: OmniLight3D = e.n
	l.light_color = col
	l.omni_range = r
	l.light_energy = e0
	e.tick = func(x: El, _d: float) -> void: (x.n as OmniLight3D).light_energy = e0 * pow(1.0 - x.t / x.life, 2.0)
	_lamp_ends.append(e)

var _lamp_ends: Array = []
func _count_lamps() -> void:
	if _lamp_ends.is_empty():
		return
	_lamp_ends = _lamp_ends.filter(func(e): return e.on)
	_lamps = _lamp_ends.size()

## one of everything under the floor, so that the graphics card has compiled every shader before the first fight
func warm() -> void:
	var pal := [Color.WHITE, Color.WHITE, Color.WHITE, Color.WHITE]
	var p := Vector3(0, -4, 0)
	decal(0, p, 1.0, 0.1, pal, {"y": -4.0})
	puffs(p, 6, 0.1, pal)
	sparks(p, "streak", 6, 0.1, pal)
	spikes(p, "one", true, 1, 0.1, pal)
	ribbon(0, p, p + Vector3.RIGHT, 0.1, 0.1, pal)
	flash(0, p, 0.1, 0.1, pal)
	slash(p, 0.0, 0.1, 1.0, 0.1, pal)
	wall(0, p, 0.1, 0.1, 0.1, pal)
	dome(0, p, 0.1, 0.1, pal)
