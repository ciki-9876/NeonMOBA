extends RefCounted
## 特效里用到的小模型（锚、陨石、战旗、灯笼、剑……），和英雄同一套玩具材质。每个只建一次，用完放回 fx3d 的池子。
const K := preload("res://toy/kit.gd")

static func _m(c: String, o := {}) -> ShaderMaterial:
	return K.mat(Color(c), o)

static func _g(c: String, e := 1.8) -> StandardMaterial3D:
	return K.glow(Color(c), e)

## points along -y (falls head first); about 1.6 tall
static func anchor() -> Node3D:
	var n := Node3D.new()
	var iron := _m("7d8699", {"gloss": 0.6, "rim": 0.5})
	var rust := _m("d9772e", {"gloss": 0.3})
	K.part(n, K.rbox(Vector3(0.17, 1.15, 0.17), 0.05), iron, Vector3(0, 0.75, 0))
	K.part(n, K.rbox(Vector3(0.74, 0.13, 0.13), 0.04), rust, Vector3(0, 1.10, 0))
	K.part(n, K.torus(0.17, 0.05, 20, 8), iron, Vector3(0, 1.46, 0), Vector3(90, 0, 0))
	K.part(n, K.loft([Vector3(-0.62, 0.52, 0), Vector3(-0.42, 0.18, 0), Vector3(0, 0.05, 0), Vector3(0.42, 0.18, 0), Vector3(0.62, 0.52, 0)], [0.05, 0.10, 0.13, 0.10, 0.05], 8, Vector3(0, 0, 1), 3), iron)
	for s in [-1.0, 1.0]:
		K.part(n, K.plate([Vector2(0, 0.24), Vector2(0.16, -0.06), Vector2(-0.16, -0.06)], 0.09, 0.02), rust, Vector3(0.63 * s, 0.56, 0), Vector3(0, 0, -20 * s))
	return n

## the same anchor lying in the direction of flight (+z)
static func hook() -> Node3D:
	var n := Node3D.new()
	var a := anchor()
	a.rotation_degrees = Vector3(-90, 0, 0)
	a.position = Vector3(0, 0, 0.55)
	a.scale = Vector3.ONE * 0.62
	n.add_child(a)
	return n

static func link() -> ArrayMesh:
	return K.torus(0.085, 0.026, 12, 6)

static func chain() -> Node3D:
	var n := Node3D.new()
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = link()
	mm.instance_count = 40
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = _m("9aa3b8", {"gloss": 0.5})
	mi.custom_aabb = AABB(Vector3(-40, -10, -40), Vector3(80, 30, 80))
	mi.name = "mm"
	n.add_child(mi)
	return n

static func lay_chain(n: Node3D, a: Vector3, b: Vector3, slack := 0.0) -> void:
	var mm: MultiMesh = (n.get_node("mm") as MultiMeshInstance3D).multimesh
	var L: float = a.distance_to(b)
	var cnt: int = clampi(int(L / 0.17), 1, 40)
	var d := (b - a).normalized() if L > 0.01 else Vector3.RIGHT
	var bs := Basis.looking_at(d, Vector3.UP)
	mm.visible_instance_count = cnt
	for i in cnt:
		var u: float = (i + 0.5) / cnt
		var p := a.lerp(b, u) + Vector3(0, -sin(u * PI) * slack, 0)
		mm.set_instance_transform(i, Transform3D(bs * Basis(Vector3(0, 0, 1), PI / 2.0 * (i % 2)) * Basis.from_scale(Vector3(0.8, 1, 1.25)), p))

static func meteor() -> Node3D:
	var n := Node3D.new()
	K.part(n, K.crystal(0.62, 0.62, 0.62, 7), _m("5b2c3f", {"flat": true, "rim": 0.9, "rim_col": Color("ff9a3c")}))
	K.part(n, K.crystal(0.50, 0.66, 0.60, 5), _g("ff7a22", 1.7), Vector3(0.10, -0.08, 0.12), Vector3(30, 40, 60))
	K.part(n, K.crystal(0.52, 0.60, 0.66, 6), _m("7a3a3c", {"flat": true}), Vector3(-0.08, 0.05, -0.06), Vector3(80, 10, 20))
	return n

## a pole with a cloth of six strips that waves
static func flag(cloth := "ff4f7d", trim := "ffd87a", tall := 1.9) -> Node3D:
	var n := Node3D.new()
	K.part(n, K.loft([Vector3(0, 0, 0), Vector3(0, tall, 0)], [0.045, 0.035], 8, Vector3(0, 0, 1), 1), _m("5a4a6e", {"gloss": 0.4}))
	K.part(n, K.crystal(0.09, 0.20, 0.08, 4), _g(trim, 1.6), Vector3(0, tall + 0.04, 0))
	var prev: Node3D = K.pivot(n, Vector3(0.03, tall - 0.40, 0), Vector3.ZERO, "s0")
	var m := _m(cloth, {"emit": 0.25})
	var g := _g(trim, 1.4)
	for i in 5:
		var w := 0.20
		var hh: float = 0.62 - 0.05 * i
		K.part(prev, K.rbox(Vector3(w + 0.03, hh, 0.035), 0.012, 1), m, Vector3(w * 0.5, 0, 0))
		K.part(prev, K.rbox(Vector3(w + 0.03, 0.045, 0.05), 0.01, 1), g, Vector3(w * 0.5, -hh * 0.5, 0))
		if i == 1:
			K.part(prev, K.plate(K.star_poly(4, 0.17, 0.06), 0.06, 0.01), g, Vector3(w * 0.7, 0.02, 0))
		var nx := K.pivot(prev, Vector3(w, 0, 0), Vector3.ZERO, "s")
		prev = nx
	return n

static func wave_flag(n: Node3D, t: float) -> void:
	var s := n.get_node("s0") as Node3D
	var i := 0
	while s != null:
		s.rotation.y = sin(t * 7.0 - i * 0.9) * (0.10 + 0.05 * i)
		s = s.get_node_or_null("s") as Node3D
		i += 1

static func lantern() -> Node3D:
	var n := Node3D.new()
	var fr := _m("4fae8c", {"gloss": 0.4, "emit": 0.25, "line": 0.6})
	K.part(n, K.ell(Vector3(0.42, 0.42, 0.42), 14, 10), K.add_glow(Color(1.0, 0.78, 0.35, 0.22), 1.0))
	K.part(n, K.lathe([Vector2(0, 0.30), Vector2(0.10, 0.28), Vector2(0.22, 0.16), Vector2(0.20, 0.13)], 6), fr)
	K.part(n, K.lathe([Vector2(0.17, 0.15), Vector2(0.22, 0.0), Vector2(0.17, -0.16)], 6), _g("ffe28a", 2.0))
	K.part(n, K.lathe([Vector2(0.18, -0.14), Vector2(0.21, -0.18), Vector2(0.12, -0.24), Vector2(0, -0.25)], 6), fr)
	for i in 6:
		var a := TAU * i / 6.0
		K.part(n, K.rbox(Vector3(0.018, 0.30, 0.018), 0.005, 1), fr, Vector3(cos(a) * 0.185, 0, sin(a) * 0.185))
	K.part(n, K.torus(0.07, 0.016, 14, 6), fr, Vector3(0, 0.36, 0), Vector3(90, 0, 0))
	return n

## points along -y
static func sword(blade := "ffe9f0", edge := "ff3d5e") -> Node3D:
	var n := Node3D.new()
	K.part(n, K.plate([Vector2(0, 0.0), Vector2(0.10, 0.22), Vector2(0.085, 1.0), Vector2(-0.085, 1.0), Vector2(-0.10, 0.22)], 0.05, 0.015), _g(blade, 1.7))
	K.part(n, K.plate([Vector2(0, -0.05), Vector2(0.14, 0.22), Vector2(0.12, 1.02), Vector2(-0.12, 1.02), Vector2(-0.14, 0.22)], 0.03, 0.01), _g(edge, 1.5))
	K.part(n, K.rbox(Vector3(0.42, 0.08, 0.10), 0.03), _m(edge, {"emit": 0.4}), Vector3(0, 1.06, 0))
	K.part(n, K.rbox(Vector3(0.07, 0.30, 0.07), 0.02), _m("4a2a4a"), Vector3(0, 1.24, 0))
	return n

## a six-sided shield plate that looks along +z
static func shield(face := "3f8cff", rim := "ffd86b") -> Node3D:
	var n := Node3D.new()
	var hx := func(r: float) -> Array: return [Vector2(0, r * 1.15), Vector2(r * 0.86, r * 0.62), Vector2(r * 0.80, -r * 0.42), Vector2(0, -r * 1.20), Vector2(-r * 0.80, -r * 0.42), Vector2(-r * 0.86, r * 0.62)]
	K.part(n, K.plate(hx.call(0.62), 0.10, 0.03), _m(rim, {"gloss": 0.6, "emit": 0.35}))
	K.part(n, K.plate(hx.call(0.50), 0.14, 0.03), _m(face, {"gloss": 0.6, "emit": 0.45}))
	K.part(n, K.plate(K.star_poly(4, 0.30, 0.10), 0.20, 0.02), _g("fff6d0", 1.6))
	return n

## a sluice gate: stone frame, blue plate
static func gate() -> Node3D:
	var n := Node3D.new()
	var st := _m("7f93ad", {"rim": 0.4})
	for s in [-1.0, 1.0]:
		K.part(n, K.rbox(Vector3(0.20, 1.12, 0.30), 0.05), st, Vector3(0.52 * s, 0.56, 0))
	K.part(n, K.rbox(Vector3(1.30, 0.18, 0.34), 0.05), st, Vector3(0, 1.14, 0))
	K.part(n, K.rbox(Vector3(0.86, 0.95, 0.10), 0.03), _m("2f7fb4", {"emit": 0.35, "gloss": 0.5}), Vector3(0, 0.52, 0))
	for y in [0.30, 0.62, 0.90]:
		K.part(n, K.rbox(Vector3(0.88, 0.06, 0.14), 0.02), _g("8fe0ff", 1.4), Vector3(0, y, 0))
	return n

## a bird of light, flies along +z
static func hawk() -> Node3D:
	var n := Node3D.new()
	var g := _g("ffe08a", 1.8)
	var o := _g("ff9d2e", 1.6)
	K.part(n, K.loft([Vector3(0, 0, -0.75), Vector3(0, 0.04, -0.15), Vector3(0, 0.05, 0.40), Vector3(0, 0.0, 0.78)], [0.03, 0.17, 0.15, 0.01], 8, Vector3.UP, 3), g)
	for s in [-1.0, 1.0]:
		var w := K.pivot(n, Vector3(0.08 * s, 0.05, 0.12), Vector3.ZERO, "wL" if s < 0 else "wR")
		K.part(w, K.plate([Vector2(0, 0.22), Vector2(0.75, 0.10), Vector2(1.35, -0.42), Vector2(0.95, -0.32), Vector2(0.78, -0.52), Vector2(0.55, -0.36), Vector2(0.36, -0.52), Vector2(0, -0.30)].map(func(q): return Vector2(q.x * s, q.y)), 0.04, 0.01), o, Vector3.ZERO, Vector3(90, 0, 0))
		K.part(w, K.plate([Vector2(0, 0.20), Vector2(0.66, 0.08), Vector2(1.05, -0.24), Vector2(0.5, -0.14), Vector2(0, -0.16)].map(func(q): return Vector2(q.x * s, q.y)), 0.07, 0.01), g, Vector3(0, 0.02, 0), Vector3(90, 0, 0))
	K.part(n, K.plate([Vector2(0, 0.2), Vector2(0.26, -0.28), Vector2(0, -0.16), Vector2(-0.26, -0.28)], 0.04, 0.01), o, Vector3(0, 0, -0.72), Vector3(90, 0, 0))
	return n

static func star(c := "e8ccff", rim := "8b4dff", r := 0.34) -> Node3D:
	var n := Node3D.new()
	K.part(n, K.plate(K.star_poly(5, r, r * 0.47), 0.12, 0.03), _g(c, 1.8), Vector3.ZERO, Vector3(-52, 0, 0))
	K.part(n, K.plate(K.star_poly(5, r * 1.30, r * 0.66), 0.06, 0.02), _g(rim, 1.5), Vector3(0, -0.05, -0.03), Vector3(-52, 0, 0))
	return n

## an ice lance, flies along +z
static func lance() -> Node3D:
	var n := Node3D.new()
	var ic := _m("bff0ff", {"flat": true, "emit": 0.55, "gloss": 0.6})
	K.part(n, K.crystal(0.20, 0.95, 0.45, 6), ic, Vector3(0, 0, 0), Vector3(90, 0, 0))
	for i in 3:
		K.part(n, K.crystal(0.10, 0.45, 0.22, 5), _m("7fd2ff", {"flat": true, "emit": 0.4}), Vector3(0.20 * cos(TAU * i / 3.0), 0.20 * sin(TAU * i / 3.0), -0.28), Vector3(90, 0, 0))
	return n

## a crescent of sound, flies along +z
static func crescent(c := "ff9cf4", rim := "c044ff", w := 1.0) -> Node3D:
	var n := Node3D.new()
	for i in 3:
		var a := K.torus(0.62 * w * (1.0 - 0.24 * i), 0.050 - 0.008 * i, 24, 6, PI * 0.5 - 0.95, PI * 0.5 + 0.95)
		K.part(n, a, _g(c if i == 0 else rim, 1.8 - 0.2 * i), Vector3(0, 0, -0.38 * w - 0.20 * i))
	return n

static func comet() -> Node3D:
	var n := Node3D.new()
	K.part(n, K.crystal(0.26, 1.05, 0.55, 6), _g("fff0b0", 2.0), Vector3.ZERO, Vector3(90, 0, 0))
	K.part(n, K.crystal(0.38, 0.80, 0.75, 6), K.add_glow(Color(1.0, 0.42, 0.10, 0.75), 1.5), Vector3(0, 0, -0.08), Vector3(90, 30, 0))
	return n

static func boulder() -> Node3D:
	var n := Node3D.new()
	K.part(n, K.crystal(0.24, 0.24, 0.20, 5), _m("b08a5e", {"flat": true}))
	return n

static func ice_block() -> Node3D:
	var n := Node3D.new()
	var ic := _m("a8e6ff", {"flat": true, "emit": 0.35, "gloss": 0.5})
	for i in 6:
		var a := TAU * i / 6.0 + 0.3 * (i % 2)
		K.part(n, K.crystal(0.16, 0.52 + 0.14 * (i % 3), 0.05, 5), ic, Vector3(cos(a) * 0.46, 0.06, sin(a) * 0.46), Vector3(18 * sin(a), 0, -18 * cos(a)))
	return n

static func note(c := "ffb0f6") -> Node3D:
	var n := Node3D.new()
	var g := _g(c, 1.7)
	K.part(n, K.ell(Vector3(0.13, 0.10, 0.06), 12, 8), g, Vector3(-0.07, -0.18, 0), Vector3(0, 0, 20))
	K.part(n, K.rbox(Vector3(0.04, 0.50, 0.04), 0.01, 1), g, Vector3(0.05, 0.07, 0))
	K.part(n, K.plate([Vector2(0, 0), Vector2(0.20, -0.11), Vector2(0.20, -0.02), Vector2(0, 0.12)], 0.04, 0.008), g, Vector3(0.05, 0.20, 0))
	return n
