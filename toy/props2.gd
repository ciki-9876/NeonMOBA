extends RefCounted
## 第二批小物件：给装备和技能图标用的（toy/icons.json 按名字取）。写法和 props.gd 一样：约 1.6 单位大、朝 +z。
## 这里没有的名字会去 props.gd 找。
const K := preload("res://toy/kit.gd")
const Pr := preload("res://toy/props.gd")

static func P(pts: Array, th := 0.2, bev := 0.05) -> ArrayMesh:
	var v := []
	for i in range(0, pts.size(), 2):
		v.append(Vector2(pts[i], pts[i + 1]))
	return K.plate(v, th, bev)

static func L(pts: Array, rad: Array, seg := 10, sub := 5) -> ArrayMesh:
	var v := []
	for i in range(0, pts.size(), 3):
		v.append(Vector3(pts[i], pts[i + 1], pts[i + 2]))
	return K.loft(v, rad, seg, Vector3(0, 0, 1), sub)

static func make(kind: String, a = "ff9a3c", b = "f4f0ff") -> Node3D:
	var r := Pr.n()
	var m := func(col, o := {}): return Pr.m(col, o)
	var g := func(col, e := 1.5): return Pr.g(col, e)
	var steel: ShaderMaterial = Pr.m("eef3ff", {"gloss": 0.9})
	var wood: ShaderMaterial = Pr.m("6a4a3a")
	match kind:
		"dagger":
			K.part(r, P([-0.17, -0.12, 0.17, -0.12, 0.20, 0.36, 0.0, 0.86, -0.20, 0.36], 0.13, 0.05), steel)
			K.part(r, P([-0.045, -0.10, 0.045, -0.10, 0.045, 0.52, -0.045, 0.52], 0.17, 0.02), g.call(a, 1.4))
			K.part(r, K.rbox(Vector3(0.66, 0.16, 0.22), 0.06), m.call(a), Vector3(0, -0.20, 0))
			K.part(r, K.loft([Vector3(0, -0.26, 0), Vector3(0, -0.64, 0)], [0.10, 0.09], 10), wood)
			K.part(r, K.ell(Vector3(0.14, 0.14, 0.14)), m.call(b), Vector3(0, -0.72, 0))
			r.rotation_degrees.z = -40
		"greatsword":
			K.part(r, P([-0.21, -0.22, 0.21, -0.22, 0.24, 0.60, 0.0, 1.0, -0.24, 0.60], 0.14, 0.05), m.call(b, {"gloss": 0.9}))
			K.part(r, P([-0.07, -0.20, 0.07, -0.20, 0.05, 0.62, 0.0, 0.76, -0.05, 0.62], 0.19, 0.02), g.call(a, 1.6))
			K.part(r, P([-0.52, -0.16, 0.0, -0.36, 0.52, -0.16, 0.44, -0.34, 0.0, -0.46, -0.44, -0.34], 0.24, 0.05), m.call(a))
			K.part(r, K.loft([Vector3(0, -0.40, 0), Vector3(0, -0.78, 0)], [0.09, 0.08], 10), wood)
			K.part(r, K.ell(Vector3(0.13, 0.13, 0.13)), m.call(a), Vector3(0, -0.86, 0))
			r.rotation_degrees.z = -40
		"katana":
			K.part(r, L([-0.62, -0.62, 0, -0.20, -0.26, 0, 0.26, 0.18, 0, 0.62, 0.78, 0], [Vector2(0.13, 0.05), Vector2(0.15, 0.05), Vector2(0.15, 0.05), Vector2(0.01, 0.01)], 10, 7), m.call(b, {"gloss": 0.9}))
			K.part(r, L([-0.50, -0.56, 0.06, -0.08, -0.20, 0.06, 0.36, 0.22, 0.06, 0.62, 0.70, 0.04], [0.02, 0.035, 0.035, 0.005], 8, 7), g.call(a, 1.7))
			K.part(r, K.ell(Vector3(0.22, 0.22, 0.07)), m.call("ffd36a"), Vector3(-0.50, -0.50, 0), Vector3(0, 55, 0))
			K.part(r, L([-0.56, -0.56, 0, -0.86, -0.86, 0], [0.09, 0.08]), m.call(a))
		"axe":
			K.part(r, K.loft([Vector3(0, 0.80, 0), Vector3(0, -0.86, 0)], [0.075, 0.075], 10), wood)
			K.part(r, P([0.06, 0.62, 0.34, 0.80, 0.66, 0.84, 0.76, 0.44, 0.66, 0.02, 0.36, 0.10, 0.06, 0.26], 0.20, 0.06), m.call(b, {"gloss": 0.9}))
			K.part(r, P([-0.06, 0.60, -0.30, 0.66, -0.40, 0.44, -0.30, 0.24, -0.06, 0.28], 0.18, 0.05), m.call(a))
			K.part(r, K.rbox(Vector3(0.26, 0.46, 0.26), 0.06), m.call(a), Vector3(0, 0.44, 0))
			K.part(r, L([0.67, 0.82, 0.03, 0.79, 0.44, 0.03, 0.67, 0.04, 0.03], [0.02, 0.05, 0.02]), g.call("ffd0c0", 1.4))
			r.rotation_degrees.z = -24
			r.position = Vector3(-0.10, -0.06, 0)
		"hammer":
			K.part(r, K.loft([Vector3(0, 0.40, 0), Vector3(0, -0.90, 0)], [0.09, 0.09], 10), wood)
			K.part(r, K.rbox(Vector3(1.10, 0.56, 0.56), 0.10), m.call(b, {"gloss": 0.6}), Vector3(0, 0.44, 0))
			for s in [-1.0, 1.0]:
				K.part(r, K.rbox(Vector3(0.16, 0.66, 0.66), 0.06), m.call(a), Vector3(0.52 * s, 0.44, 0))
			K.part(r, K.plate(K.star_poly(4, 0.20, 0.08), 0.08, 0.02), g.call(a, 1.6), Vector3(0, 0.44, 0.30))
			r.rotation_degrees.z = 32
		"spear":
			K.part(r, K.loft([Vector3(0, 0.30, 0), Vector3(0, -1.0, 0)], [0.06, 0.06], 10), wood)
			K.part(r, P([0.0, 1.02, 0.25, 0.46, 0.10, 0.22, -0.10, 0.22, -0.25, 0.46], 0.16, 0.05), m.call(b, {"gloss": 0.9}))
			K.part(r, K.lathe([Vector2(0, 0.10), Vector2(0.13, 0.08), Vector2(0.13, -0.10), Vector2(0, -0.12)], 14), m.call(a), Vector3(0, 0.18, 0))
			K.part(r, P([-0.10, 0.10, -0.42, -0.10, -0.34, -0.34, -0.08, -0.08], 0.05, 0.02), m.call(a))
			r.rotation_degrees.z = -45
		"scythe":
			K.part(r, L([0.44, -0.92, 0, 0.18, -0.10, 0, 0.26, 0.66, 0], [0.065, 0.065, 0.065]), wood)
			K.part(r, L([0.36, 0.70, 0, -0.18, 0.74, 0, -0.62, 0.44, 0, -0.84, -0.10, 0], [Vector2(0.17, 0.05), Vector2(0.20, 0.05), Vector2(0.15, 0.04), Vector2(0.005, 0.005)], 10, 7), m.call(b, {"gloss": 0.9}))
			K.part(r, L([0.24, 0.58, 0.05, -0.16, 0.58, 0.05, -0.54, 0.32, 0.05, -0.82, -0.08, 0.02], [0.02, 0.04, 0.035, 0.005], 8, 7), g.call(a, 1.7))
			K.part(r, K.ell(Vector3(0.15, 0.15, 0.13)), m.call(a), Vector3(0.28, 0.70, 0.02))
		"trident":
			K.part(r, K.loft([Vector3(0, 0.20, 0), Vector3(0, -1.0, 0)], [0.06, 0.06], 10), m.call(b))
			for x in [-0.36, 0.0, 0.36]:
				K.part(r, K.loft([Vector3(x * 0.6, 0.16, 0), Vector3(x, 0.40, 0), Vector3(x, 0.92 if x == 0.0 else 0.76, 0)], [0.07, 0.09, 0.005], 10), m.call(a, {"emit": 0.3}))
			r.rotation_degrees.z = -30
		"claw":
			for k in 3:
				var x: float = (k - 1) * 0.40
				K.part(r, L([x, -0.50, 0, x + 0.04, 0.02, 0.12, x - 0.10, 0.52, 0.06, x - 0.34, 0.84, 0], [0.15, 0.17, 0.11, 0.005], 10, 6), m.call(b, {"gloss": 0.8}))
			K.part(r, K.rbox(Vector3(1.30, 0.40, 0.48), 0.14), m.call(a), Vector3(0, -0.56, 0))
			for k in 3:
				K.part(r, K.ell(Vector3(0.09, 0.09, 0.06)), g.call("ffd76a", 1.4), Vector3((k - 1) * 0.40, -0.56, 0.25))
			r.rotation_degrees.z = -14
		"fangs":
			K.part(r, L([-0.76, 0.42, 0, -0.36, 0.62, 0.1, 0, 0.52, 0.14, 0.36, 0.62, 0.1, 0.76, 0.42, 0], [0.10, 0.19, 0.17, 0.19, 0.10], 12, 6), m.call(a))
			K.part(r, L([-0.70, -0.44, 0, -0.34, -0.66, 0.1, 0, -0.70, 0.12, 0.34, -0.66, 0.1, 0.70, -0.44, 0], [0.08, 0.15, 0.17, 0.15, 0.08], 12, 6), m.call(a))
			for x in [-0.36, 0.36]:
				K.part(r, K.loft([Vector3(x, 0.50, 0.10), Vector3(x * 1.02, 0.08, 0.16), Vector3(x * 0.92, -0.34, 0.12)], [0.17, 0.13, 0.005], 12), m.call(b, {"gloss": 0.8}))
				K.part(r, K.loft([Vector3(x * 0.55, -0.58, 0.10), Vector3(x * 0.55, -0.16, 0.12)], [0.11, 0.005], 10), m.call(b, {"gloss": 0.8}))
			for x in [-0.12, 0.12]:
				K.part(r, K.rbox(Vector3(0.21, 0.26, 0.14), 0.05), m.call(b), Vector3(x, 0.34, 0.14))
		"ringgem":
			K.part(r, K.torus(0.50, 0.12, 44, 10), m.call("ffd36a", {"gloss": 0.8}), Vector3(0, -0.24, 0), Vector3(90, 0, 0))
			K.part(r, K.crystal(0.34, 0.40, 0.36, 6), m.call(a, {"flat": true, "emit": 0.55, "gloss": 0.6}), Vector3(0, 0.44, 0.06))
			for s in [-1.0, 1.0]:
				K.part(r, L([0.18 * s, 0.14, 0.05, 0.36 * s, 0.32, 0.08, 0.26 * s, 0.62, 0.06], [0.07, 0.07, 0.02]), m.call("ffd36a", {"gloss": 0.8}))
		"wisp":
			K.part(r, L([0.0, -0.66, 0, -0.10, -0.24, 0, 0.12, 0.30, 0, -0.12, 0.88, 0], [0.30, 0.46, 0.27, 0.01], 18, 7), m.call(a, {"emit": 0.6}))
			K.part(r, L([0.30, -0.30, 0, 0.50, 0.04, 0, 0.42, 0.40, 0], [0.18, 0.12, 0.01], 12, 6), m.call(a, {"emit": 0.6}))
			K.part(r, L([-0.30, -0.30, 0, -0.52, -0.02, 0, -0.50, 0.28, 0], [0.16, 0.10, 0.01], 12, 6), m.call(a, {"emit": 0.6}))
			for s in [-1.0, 1.0]:
				K.part(r, K.ell(Vector3(0.10, 0.15, 0.06)), g.call(b, 1.6), Vector3(0.17 * s, -0.20, 0.42), Vector3(0, 0, 14 * s))
		"skull":
			K.part(r, K.ell(Vector3(0.60, 0.54, 0.50), 24, 16), m.call(b), Vector3(0, 0.20, 0))
			K.part(r, K.rbox(Vector3(0.62, 0.44, 0.50), 0.13), m.call(b), Vector3(0, -0.36, 0.06))
			for s in [-1.0, 1.0]:
				K.part(r, K.ell(Vector3(0.17, 0.18, 0.12)), m.call("1a1230"), Vector3(0.23 * s, 0.10, 0.43), Vector3(0, 0, -12 * s))
				K.part(r, K.ell(Vector3(0.07, 0.07, 0.05)), g.call(a, 2.0), Vector3(0.23 * s, 0.10, 0.54))
			K.part(r, P([0.0, 0.10, 0.08, -0.08, -0.08, -0.08], 0.10, 0.02), m.call("1a1230"), Vector3(0, -0.14, 0.48))
			for k in 3:
				K.part(r, K.rbox(Vector3(0.045, 0.24, 0.08), 0.02), m.call("1a1230"), Vector3((k - 1) * 0.17, -0.48, 0.32))
		"hornskull":
			r = make("skull", a, b)
			for s in [-1.0, 1.0]:
				K.part(r, L([0.42 * s, 0.40, 0, 0.84 * s, 0.52, 0, 0.92 * s, 0.98, 0], [0.18, 0.15, 0.005], 12, 7), m.call("ffd36a"))
			r.scale = Vector3.ONE * 0.92
			r.position.y = -0.12
		"gear":
			for k in 8:
				var q := K.pivot(r, Vector3.ZERO, Vector3(0, 0, 45 * k))
				K.part(q, P([-0.14, 0.50, 0.14, 0.50, 0.10, 0.84, -0.10, 0.84], 0.28, 0.05), m.call(a))
			K.part(r, K.torus(0.50, 0.15, 44, 10), m.call(a), Vector3.ZERO, Vector3(90, 0, 0))
			K.part(r, K.ell(Vector3(0.28, 0.28, 0.20)), g.call(b, 1.4))
		"turbine":
			K.part(r, K.torus(0.70, 0.13, 44, 10), m.call(a), Vector3.ZERO, Vector3(90, 0, 0))
			for k in 6:
				var q := K.pivot(r, Vector3.ZERO, Vector3(0, 0, 60 * k))
				K.part(q, L([0.0, 0.10, 0, 0.10, 0.36, 0, -0.04, 0.64, 0], [0.07, Vector2(0.17, 0.05), Vector2(0.05, 0.03)], 9, 5), m.call(b, {"gloss": 0.7}))
			K.part(r, K.ell(Vector3(0.18, 0.18, 0.18)), g.call("ffb04a", 1.8), Vector3(0, 0, 0.06))
		"trinode":
			for q in [[0.0, 0.52, 0.30], [-0.52, -0.38, 0.27], [0.52, -0.38, 0.27]]:
				K.part(r, K.ell(Vector3(q[2], q[2], q[2]), 20, 14), m.call(a, {"emit": 0.4, "gloss": 0.9}), Vector3(q[0], q[1], 0))
				K.part(r, K.torus(float(q[2]) + 0.07, 0.045, 30, 8), m.call(b), Vector3(q[0], q[1], 0), Vector3(70, 0, 20))
		"spyglass":
			K.part(r, K.rbox(Vector3(0.52, 0.34, 0.34), 0.07), m.call(b), Vector3(-0.66, 0, 0))
			K.part(r, K.rbox(Vector3(0.14, 0.44, 0.42), 0.05), m.call(a), Vector3(-0.90, 0, 0))
			K.part(r, K.rbox(Vector3(0.60, 0.48, 0.46), 0.07), m.call(a), Vector3(-0.18, 0, 0))
			K.part(r, P([0.06, -0.30, 0.74, -0.44, 0.74, 0.44, 0.06, 0.30], 0.60, 0.10), m.call(b))
			K.part(r, K.rbox(Vector3(0.16, 1.04, 0.74), 0.07), m.call(a), Vector3(0.76, 0, 0))
			K.part(r, K.ell(Vector3(0.13, 0.42, 0.34)), g.call("aef0ff", 1.25), Vector3(0.84, 0, 0.10))
			K.part(r, K.rbox(Vector3(0.10, 0.50, 0.50), 0.03), m.call(b), Vector3(-0.40, 0, 0))
			r.rotation_degrees.z = 38
			r.scale = Vector3.ONE * 0.92
		"boot":         # with a small thruster on the heel
			K.part(r, K.rbox(Vector3(0.62, 0.98, 0.56), 0.16, 7), m.call(a), Vector3(-0.24, 0.22, 0))
			K.part(r, L([-0.26, -0.34, 0, 0.16, -0.36, 0, 0.62, -0.44, 0], [Vector2(0.27, 0.27), Vector2(0.27, 0.28), Vector2(0.15, 0.22)], 16, 6), m.call(a))
			K.part(r, P([-0.62, -0.60, 0.84, -0.60, 0.90, -0.74, 0.80, -0.84, -0.58, -0.84, -0.66, -0.74], 0.62, 0.07), m.call(b))
			K.part(r, K.rbox(Vector3(0.78, 0.24, 0.70), 0.09), m.call(b), Vector3(-0.24, 0.68, 0))
			for y in [0.22, -0.04]:
				K.part(r, K.rbox(Vector3(0.66, 0.11, 0.62), 0.04), m.call(b), Vector3(-0.22, y, 0), Vector3(0, 0, -6))
			K.part(r, K.lathe([Vector2(0, 0.12), Vector2(0.12, 0.12), Vector2(0.20, -0.14), Vector2(0, -0.14)], 16), m.call("5a5278"), Vector3(-0.66, -0.10, 0.12), Vector3(0, 0, -58))
			K.part(r, K.loft([Vector3(-0.76, -0.17, 0.12), Vector3(-0.92, -0.26, 0.12), Vector3(-1.10, -0.38, 0.12)], [0.13, 0.12, 0.005], 10), g.call("ffb04a", 1.7))
			r.position.x = 0.08
		"mountain":
			K.part(r, P([-0.96, -0.70, 0.96, -0.70, 0.40, 0.30, 0.06, 0.86, -0.36, 0.30], 0.40, 0.10), m.call(a, {"flat": true}))
			K.part(r, P([0.06, 0.88, 0.36, 0.36, 0.20, 0.44, 0.08, 0.24, -0.08, 0.42, -0.30, 0.36], 0.46, 0.05), m.call("ffffff"))
			K.part(r, P([-0.30, -0.70, 1.0, -0.70, 0.70, -0.20, 0.46, 0.06, 0.20, -0.24], 0.40, 0.10), m.call(b, {"flat": true}), Vector3(0, 0, 0.22))
		"rifle":
			K.part(r, L([0.0, 0.12, 0, 0.98, 0.12, 0], [0.065, 0.055], 10, 1), m.call(b))
			K.part(r, K.rbox(Vector3(0.22, 0.16, 0.16), 0.04), m.call(a), Vector3(0.96, 0.12, 0))
			K.part(r, K.rbox(Vector3(0.86, 0.24, 0.20), 0.07), m.call(a), Vector3(-0.22, 0.08, 0))
			K.part(r, P([-0.60, 0.16, -1.00, 0.06, -1.02, -0.32, -0.80, -0.30, -0.56, -0.02], 0.18, 0.06), m.call(b))
			K.part(r, L([-0.44, 0.42, 0, 0.20, 0.42, 0], [0.13, 0.13], 14, 1), m.call("2c2648"))
			K.part(r, K.ell(Vector3(0.05, 0.11, 0.11)), g.call("7fe8ff", 1.8), Vector3(0.21, 0.42, 0))
			K.part(r, K.rbox(Vector3(0.10, 0.20, 0.10), 0.03), m.call("2c2648"), Vector3(-0.12, 0.27, 0))
			K.part(r, K.rbox(Vector3(0.16, 0.38, 0.14), 0.05), m.call("2c2648"), Vector3(-0.26, -0.20, 0), Vector3(0, 0, -16))
			r.rotation_degrees.z = 32
			r.scale = Vector3.ONE * 0.94
		"gem":
			K.part(r, P([0.0, -0.84, 0.70, 0.16, 0.42, 0.58, -0.42, 0.58, -0.70, 0.16], 0.40, 0.16), m.call(a, {"emit": 0.35, "gloss": 0.9, "flat": true}))
			K.part(r, P([0.0, -0.60, 0.36, 0.14, -0.36, 0.14], 0.12, 0.04), g.call(b, 1.0), Vector3(0, 0, 0.18))
			K.part(r, P([-0.30, 0.22, 0.30, 0.22, 0.20, 0.46, -0.20, 0.46], 0.12, 0.04), m.call(b, {"emit": 0.5}), Vector3(0, 0, 0.18))
		"bomb":
			K.part(r, K.ell(Vector3(0.58, 0.58, 0.58), 26, 18), m.call(a, {"gloss": 0.9}), Vector3(-0.06, -0.14, 0))
			K.part(r, K.lathe([Vector2(0, 0.14), Vector2(0.19, 0.14), Vector2(0.21, -0.10), Vector2(0, -0.10)], 18), m.call("d8d4ea"), Vector3(0.24, 0.42, 0), Vector3(0, 0, -32))
			K.part(r, L([0.30, 0.52, 0, 0.44, 0.74, 0, 0.66, 0.74, 0], [0.05, 0.05, 0.04]), wood)
			K.part(r, K.plate(K.star_poly(6, 0.26, 0.11), 0.08, 0.02), g.call(b, 1.8), Vector3(0.72, 0.74, 0.08))
			K.part(r, K.ell(Vector3(0.12, 0.17, 0.05)), g.call("ffffff", 1.1), Vector3(-0.30, 0.10, 0.46), Vector3(0, 0, 32))
		"heartbreak":
			for s in [-1.0, 1.0]:
				var h := K.pivot(r, Vector3(0.13 * s, 0, 0), Vector3(0, 0, -9 * s))
				var pts := [0.0, -0.76, 0.0, 0.40, 0.18, 0.62, 0.44, 0.66, 0.68, 0.40, 0.62, 0.02, 0.34, -0.42] if s > 0 else [0.0, -0.76, -0.34, -0.42, -0.62, 0.02, -0.68, 0.40, -0.44, 0.66, -0.18, 0.62, 0.0, 0.40]
				K.part(h, P(pts, 0.34, 0.12), m.call(a, {"emit": 0.15}))
			K.part(r, P([0.02, 0.52, 0.16, 0.22, -0.02, 0.06, 0.12, -0.20, -0.06, -0.42, -0.16, -0.14, -0.10, 0.10, -0.14, 0.24], 0.10, 0.02), g.call(b, 1.5), Vector3(0, 0, 0.02))
		"clock":
			K.part(r, K.lathe([Vector2(0, 0.14), Vector2(0.66, 0.14), Vector2(0.74, 0.06), Vector2(0.74, -0.10), Vector2(0, -0.10)], 40), m.call(a), Vector3.ZERO, Vector3(90, 0, 0))
			K.part(r, K.lathe([Vector2(0, 0.05), Vector2(0.56, 0.05), Vector2(0.56, 0), Vector2(0, 0)], 40), m.call("fffaf0"), Vector3(0, 0, 0.13), Vector3(90, 0, 0))
			for k in 12:
				K.part(r, K.rbox(Vector3(0.05, 0.12 if k % 3 == 0 else 0.06, 0.04), 0.02), m.call("2c2648"), Vector3(sin(TAU * k / 12) * 0.46, cos(TAU * k / 12) * 0.46, 0.19), Vector3(0, 0, -30 * k))
			K.part(r, K.rbox(Vector3(0.09, 0.42, 0.05), 0.03), m.call(b), Vector3(0.0, 0.18, 0.22))
			K.part(r, K.rbox(Vector3(0.09, 0.30, 0.05), 0.03), m.call(b), Vector3(0.12, 0.05, 0.22), Vector3(0, 0, -62))
			K.part(r, K.rbox(Vector3(0.24, 0.18, 0.18), 0.06), m.call(b), Vector3(0, 0.84, 0))
		"loop":
			for s in [0.0, 180.0]:
				var q := K.pivot(r, Vector3.ZERO, Vector3(0, 0, s))
				K.part(q, K.torus(0.58, 0.13, 40, 10, 0.35, 2.55), m.call(a if s == 0.0 else b, {"emit": 0.25}), Vector3.ZERO, Vector3(90, 0, 0))
				K.part(q, P([0.0, 0.34, 0.34, -0.14, -0.34, -0.14], 0.26, 0.06), m.call(a if s == 0.0 else b, {"emit": 0.25}), Vector3(-0.55, -0.28, 0), Vector3(0, 0, 200))
		"drum":
			K.part(r, K.lathe([Vector2(0, 0.42), Vector2(0.62, 0.42), Vector2(0.70, 0.30), Vector2(0.58, -0.06), Vector2(0.62, -0.42), Vector2(0, -0.44)], 32), m.call(a), Vector3(0, -0.20, 0), Vector3(22, 0, 0))
			K.part(r, K.lathe([Vector2(0, 0.03), Vector2(0.60, 0.03), Vector2(0.62, 0), Vector2(0, 0)], 32), m.call("fff0d0"), Vector3(0, 0.21, 0.16), Vector3(22, 0, 0))
			K.part(r, K.torus(0.66, 0.07, 40, 8), m.call(b), Vector3(0, 0.18, 0.15), Vector3(22, 0, 0))
			K.part(r, K.torus(0.62, 0.06, 40, 8), m.call(b), Vector3(0, -0.58, -0.14), Vector3(22, 0, 0))
			for s in [-1.0, 1.0]:
				K.part(r, L([0.78 * s, 0.92, 0.2, 0.18 * s, 0.34, 0.36], [0.05, 0.06], 8, 1), wood)
				K.part(r, K.ell(Vector3(0.14, 0.14, 0.14)), m.call(b), Vector3(0.18 * s, 0.34, 0.36))
		"mouse":        # the right button glows: 右键强化
			K.part(r, K.rbox(Vector3(1.02, 1.42, 0.46), 0.22, 8), m.call(a), Vector3.ZERO)
			K.part(r, P([0.06, 0.16, 0.46, 0.16, 0.46, 0.46, 0.34, 0.66, 0.06, 0.68], 0.16, 0.05), g.call(b, 1.5), Vector3(0, 0, 0.20))
			K.part(r, P([-0.06, 0.16, -0.46, 0.16, -0.46, 0.46, -0.34, 0.66, -0.06, 0.68], 0.12, 0.05), m.call("efeaff"), Vector3(0, 0, 0.20))
			K.part(r, K.rbox(Vector3(0.12, 0.30, 0.14), 0.05), m.call("2c2648"), Vector3(0, 0.42, 0.28))
			r.rotation_degrees.z = -10
		"keycap":
			K.part(r, K.rbox(Vector3(1.40, 1.40, 0.50), 0.20, 8), m.call(b), Vector3(0, -0.06, -0.14))
			K.part(r, K.rbox(Vector3(1.10, 1.10, 0.50), 0.18, 8), m.call(a, {"emit": 0.1}), Vector3(0, 0.04, 0.10))
			# the letter R
			var ink: Material = m.call("fffaf0", {"emit": 0.35})
			K.part(r, K.rbox(Vector3(0.15, 0.66, 0.12), 0.04), ink, Vector3(-0.19, 0.04, 0.38))
			K.part(r, K.loft([Vector3(-0.20, 0.30, 0.38), Vector3(0.08, 0.30, 0.38), Vector3(0.19, 0.18, 0.38), Vector3(0.08, 0.05, 0.38), Vector3(-0.20, 0.05, 0.38)], [0.07, 0.07, 0.07, 0.07, 0.07], 10, Vector3(0, 0, 1), 6), ink)
			K.part(r, K.loft([Vector3(0.0, 0.05, 0.38), Vector3(0.22, -0.26, 0.38)], [0.07, 0.07], 10, Vector3(0, 0, 1), 1), ink)
		"crown":
			K.part(r, P([-0.72, -0.42, 0.72, -0.42, 0.80, 0.40, 0.40, 0.06, 0.0, 0.66, -0.40, 0.06, -0.80, 0.40], 0.34, 0.08), m.call(a, {"gloss": 0.8, "emit": 0.12}))
			K.part(r, K.rbox(Vector3(1.50, 0.26, 0.44), 0.08), m.call(a, {"gloss": 0.8}), Vector3(0, -0.46, 0))
			for q in [[0.0, 0.74, 0.12], [-0.80, 0.48, 0.10], [0.80, 0.48, 0.10]]:
				K.part(r, K.ell(Vector3(q[2], q[2], q[2])), m.call("fff2c8", {"emit": 0.4}), Vector3(q[0], q[1], 0))
			K.part(r, K.crystal(0.15, 0.20, 0.20, 4), m.call(b, {"emit": 0.6, "flat": true}), Vector3(0, -0.10, 0.22))
			for x in [-0.44, 0.44]:
				K.part(r, K.ell(Vector3(0.09, 0.09, 0.06)), m.call(b, {"emit": 0.6}), Vector3(x, -0.46, 0.23))
		"chest":
			K.part(r, P([-0.42, 0.66, -0.20, 0.52, 0.20, 0.52, 0.42, 0.66, 0.80, 0.42, 0.62, 0.06, 0.50, -0.34, 0.0, -0.80, -0.50, -0.34, -0.62, 0.06, -0.80, 0.42], 0.36, 0.13), m.call(a, {"gloss": 0.7}))
			K.part(r, P([-0.34, 0.34, 0.34, 0.34, 0.40, 0.0, 0.0, -0.18, -0.40, 0.0], 0.14, 0.06), m.call(b, {"gloss": 0.7}), Vector3(0, 0, 0.20))
			K.part(r, P([-0.28, -0.12, 0.0, -0.26, 0.28, -0.12, 0.22, -0.34, 0.0, -0.58, -0.22, -0.34], 0.12, 0.05), m.call(b, {"gloss": 0.7}), Vector3(0, 0, 0.18))
			for s in [-1.0, 1.0]:
				K.part(r, K.ell(Vector3(0.27, 0.23, 0.28)), m.call(b, {"gloss": 0.7}), Vector3(0.68 * s, 0.46, 0.02))
		"spiky":
			for k in 10:
				var q := K.pivot(r, Vector3.ZERO, Vector3(0, 0, 36 * k))
				K.part(q, K.crystal(0.14, 0.40, 0.06, 5), m.call(b, {"flat": true}), Vector3(0, 0.56, 0))
			K.part(r, K.lathe([Vector2(0, 0.20), Vector2(0.40, 0.14), Vector2(0.62, 0.02), Vector2(0.60, -0.10), Vector2(0, -0.10)], 34, 2), m.call(a), Vector3.ZERO, Vector3(90, 0, 0))
			K.part(r, K.crystal(0.17, 0.36, 0.05, 5), m.call(b, {"flat": true}), Vector3(0, 0, 0.18), Vector3(90, 0, 0))
			K.part(r, K.torus(0.40, 0.05, 36, 8), m.call(b), Vector3(0, 0, 0.14), Vector3(90, 0, 0))
		"fort":
			K.part(r, K.rbox(Vector3(1.24, 0.86, 0.60), 0.07), m.call(a), Vector3(0, -0.30, 0))
			for x in [-0.46, 0.0, 0.46]:
				K.part(r, K.rbox(Vector3(0.28, 0.28, 0.60), 0.05), m.call(a), Vector3(x, 0.24, 0))
			for s in [-1.0, 1.0]:
				K.part(r, K.rbox(Vector3(0.40, 1.30, 0.70), 0.07), m.call(b), Vector3(0.66 * s, -0.10, 0.04))
				for x in [-0.12, 0.12]:
					K.part(r, K.rbox(Vector3(0.14, 0.22, 0.70), 0.03), m.call(b), Vector3(0.66 * s + x, 0.62, 0.04))
			K.part(r, P([-0.20, -0.36, 0.20, -0.36, 0.20, 0.04, 0.0, 0.24, -0.20, 0.04], 0.14, 0.03), g.call("ffd36a", 1.2), Vector3(0, -0.36, 0.28))
		"chainbreak":
			K.part(r, K.torus(0.30, 0.11, 32, 10), m.call(a), Vector3(-0.50, -0.42, 0), Vector3(90, 0, 0), Vector3(1.2, 1, 0.9))
			K.part(r, K.torus(0.30, 0.11, 32, 10), m.call(a), Vector3(0.50, 0.42, 0), Vector3(90, 0, 0), Vector3(1.2, 1, 0.9))
			K.part(r, K.torus(0.30, 0.11, 30, 10, 0.5, 3.4), m.call(b), Vector3(-0.06, -0.02, 0.10), Vector3(100, 0, 60))
			K.part(r, K.torus(0.30, 0.11, 30, 10, 3.9, 6.2), m.call(b), Vector3(0.16, 0.12, 0.10), Vector3(100, 0, 60))
			K.part(r, K.plate(K.star_poly(6, 0.34, 0.12), 0.08, 0.02), g.call("ffe08a", 1.8), Vector3(0.05, 0.05, 0.30))
		"hexes":
			for q in [[0.0, 0.0, a], [0.0, 0.62, b], [0.54, 0.31, a], [0.54, -0.31, b], [0.0, -0.62, a], [-0.54, -0.31, b], [-0.54, 0.31, a]]:
				var hx := []
				for k in 6:
					hx.append(Vector2(cos(PI / 3 * k), sin(PI / 3 * k)) * 0.33)
				K.part(r, K.plate(hx, 0.24, 0.07), m.call(q[2], {"emit": 0.25, "gloss": 0.7}), Vector3(q[0], q[1], 0.12 if q[0] == 0.0 and q[1] == 0.0 else 0.0))
		"dome":
			K.part(r, K.ell(Vector3(0.70, 0.76, 0.60), 28, 18), m.call(a, {"emit": 0.5, "gloss": 0.9, "rim": 0.9}), Vector3(0, -0.02, 0))
			K.part(r, K.lathe([Vector2(0, 0.10), Vector2(0.78, 0.10), Vector2(0.86, -0.06), Vector2(0.80, -0.24), Vector2(0, -0.24)], 34), m.call(b), Vector3(0, -0.48, 0.05))
			for k in 5:
				var an: float = -PI / 2 + (k - 2) * 0.55
				K.part(r, K.ell(Vector3(0.07, 0.07, 0.07)), g.call("bff4ff", 1.8), Vector3(cos(an) * 0.82, -0.56, -sin(an) * 0.80 + 0.05))
			K.part(r, K.crystal(0.20, 0.36, 0.30, 5), m.call("fff2c8", {"emit": 0.8, "flat": true}), Vector3(0, 0.02, 0.60))
			K.part(r, K.ell(Vector3(0.10, 0.20, 0.04)), g.call("ffffff", 1.1), Vector3(-0.36, 0.32, 0.46), Vector3(0, 0, 32))
		"umbrella":
			K.part(r, K.lathe([Vector2(0, 0.66), Vector2(0.40, 0.56), Vector2(0.76, 0.24), Vector2(0.86, -0.04), Vector2(0.76, -0.02), Vector2(0.34, 0.30), Vector2(0, 0.36)], 32, 3), m.call(a), Vector3(0, 0.16, 0), Vector3(14, 0, 0))
			for k in 3:
				K.part(r, L([0, 0.86, 0.12, (k - 1) * 0.40, 0.64, 0.48, (k - 1) * 0.66, 0.20, 0.68], [0.03, 0.045, 0.02]), m.call(b))
			K.part(r, L([0, 0.40, 0, 0, -0.60, 0, 0.10, -0.80, 0, 0.30, -0.74, 0], [0.055, 0.055, 0.055, 0.05]), m.call(b))
			K.part(r, K.ell(Vector3(0.08, 0.12, 0.08)), m.call(b), Vector3(0, 0.90, 0.10))
			r.rotation_degrees.z = 14
		"leaf":
			K.part(r, P([0.62, 0.78, 0.70, 0.20, 0.36, -0.34, -0.20, -0.52, -0.44, -0.40, -0.40, 0.10, -0.06, 0.56], 0.20, 0.09), m.call(a, {"emit": 0.15}))
			K.part(r, L([-0.78, -0.82, 0.05, -0.36, -0.36, 0.12, 0.10, 0.14, 0.13, 0.50, 0.64, 0.10], [0.065, 0.055, 0.045, 0.01]), m.call(b, {"emit": 0.3}))
			for q in [[-0.10, -0.08, 0.30, -0.16], [0.14, 0.18, 0.46, 0.14], [-0.10, -0.08, -0.16, 0.26], [0.12, 0.16, 0.10, 0.48]]:
				K.part(r, L([q[0], q[1], 0.12, q[2], q[3], 0.10], [0.035, 0.01], 8, 1), m.call(b, {"emit": 0.3}))
		"medkit":
			K.part(r, K.rbox(Vector3(1.44, 1.06, 0.50), 0.15, 7), m.call(a), Vector3(0, -0.14, 0))
			K.part(r, L([-0.30, 0.36, 0, -0.26, 0.66, 0, 0.26, 0.66, 0, 0.30, 0.36, 0], [0.07, 0.07, 0.07, 0.07]), m.call("5a5278"))
			K.part(r, K.rbox(Vector3(0.24, 0.70, 0.10), 0.04), m.call(b, {"emit": 0.4}), Vector3(0, -0.14, 0.27))
			K.part(r, K.rbox(Vector3(0.70, 0.24, 0.10), 0.04), m.call(b, {"emit": 0.4}), Vector3(0, -0.14, 0.27))
		"infinity":
			var path := []
			var rad := []
			for k in 25:
				var t: float = TAU * k / 24.0
				var d: float = 1.0 + sin(t) * sin(t)
				path.append(Vector3(0.86 * cos(t) / d * 1.0, 0.98 * sin(t) * cos(t) / d * 1.0, 0.10 * sin(t)))
				rad.append(0.13)
			K.part(r, K.loft(path, rad, 12, Vector3(0, 0, 1), 2, false), m.call(a, {"emit": 0.35, "gloss": 0.8}))
			K.part(r, K.ell(Vector3(0.17, 0.17, 0.17)), g.call(b, 1.6), Vector3(0, 0, 0.14))
		"shieldbreak":
			var hl := K.pivot(r, Vector3(-0.14, 0.02, 0), Vector3(0, 0, 9))
			K.part(hl, P([0.0, -0.80, -0.46, -0.40, -0.60, 0.12, -0.56, 0.56, 0.02, 0.70, -0.10, 0.36, 0.08, 0.10, -0.12, -0.20, 0.04, -0.46], 0.26, 0.07), m.call(a))
			var hr := K.pivot(r, Vector3(0.16, -0.02, 0), Vector3(0, 0, -11))
			K.part(hr, P([0.0, -0.80, 0.04, -0.46, -0.10, -0.20, 0.10, 0.10, -0.08, 0.36, 0.04, 0.70, 0.56, 0.56, 0.60, 0.12, 0.46, -0.40], 0.26, 0.07), m.call(b))
			for q in [[0.10, 0.92, 0.12], [-0.12, 0.84, 0.08], [0.22, -0.90, 0.09]]:
				K.part(r, K.crystal(q[2], q[2], q[2], 4), m.call(a), Vector3(q[0], q[1], 0.1))
		"furnace":
			K.part(r, K.rbox(Vector3(1.30, 1.24, 0.70), 0.16, 7), m.call(a), Vector3(0, -0.14, 0))
			K.part(r, K.rbox(Vector3(0.40, 0.36, 0.40), 0.06), m.call(a), Vector3(0.28, 0.60, 0))
			K.part(r, P([-0.42, -0.42, 0.42, -0.42, 0.42, 0.06, 0.24, 0.28, -0.24, 0.28, -0.42, 0.06], 0.12, 0.03), m.call("2a1420"), Vector3(0, -0.12, 0.34))
			for q in [[0.0, 0.40, 0.19, "ffd84a"], [-0.22, 0.26, 0.15, b], [0.22, 0.28, 0.15, b]]:
				K.part(r, K.loft([Vector3(q[0], -0.50, 0.44), Vector3(q[0], -0.30, 0.46), Vector3(float(q[0]) * 0.8, float(q[1]) - 0.22, 0.44)], [float(q[2]) * 0.8, q[2], 0.01], 12), g.call(q[3], 1.5))
			K.part(r, K.rbox(Vector3(1.42, 0.16, 0.78), 0.06), m.call("5a5278"), Vector3(0, -0.76, 0))
		"brazier":
			K.part(r, K.lathe([Vector2(0, 0.10), Vector2(0.62, 0.16), Vector2(0.66, 0.06), Vector2(0.44, -0.24), Vector2(0.12, -0.34), Vector2(0.12, -0.56), Vector2(0.38, -0.66), Vector2(0.38, -0.76), Vector2(0, -0.76)], 28), m.call(b), Vector3(0, -0.06, 0))
			for q in [[0.0, 0.92, 0.30, a], [-0.30, 0.60, 0.20, a], [0.30, 0.66, 0.20, a], [0.0, 0.56, 0.18, "ffe08a"]]:
				var z: float = 0.18 if str(q[3]) == "ffe08a" else 0.0
				K.part(r, K.loft([Vector3(q[0], 0.02, z), Vector3(float(q[0]) * 1.1, 0.24, z), Vector3(float(q[0]) * 0.7 + 0.04, q[1], z)], [float(q[2]) * 0.8, q[2], 0.01], 14), m.call(q[3], {"emit": 0.75}))
		"paw":
			K.part(r, K.ell(Vector3(0.46, 0.38, 0.20), 22, 12), m.call(a), Vector3(0, -0.34, 0))
			for q in [[-0.58, 0.10, 0.17, 20], [-0.22, 0.46, 0.19, 8], [0.22, 0.46, 0.19, -8], [0.58, 0.10, 0.17, -20]]:
				K.part(r, K.ell(Vector3(q[2], float(q[2]) * 1.3, 0.16)), m.call(a), Vector3(q[0], q[1], 0), Vector3(0, 0, q[3]))
				K.part(r, K.crystal(0.075, 0.26, 0.05, 4), m.call(b), Vector3(float(q[0]) * 1.06, float(q[1]) + 0.30, 0.06), Vector3(0, 0, q[3]))
		"goo":
			K.part(r, K.lathe([Vector2(0, 0.18), Vector2(0.46, 0.16), Vector2(0.86, -0.02), Vector2(0.92, -0.18), Vector2(0, -0.22)], 30, 3), m.call(a, {"gloss": 0.9}), Vector3(0, -0.56, 0.05))
			for q in [[-0.56, -0.28, 0.13], [0.62, -0.34, 0.10], [0.34, -0.22, 0.08]]:
				K.part(r, K.ell(Vector3(q[2], q[2], q[2])), m.call(b, {"gloss": 0.9}), Vector3(q[0], q[1], 0.34))
		"bootsunk":
			var bt: Node3D = make("boot", a, "f4e6c8")
			bt.position = Vector3(0.05, 0.18, 0)
			bt.rotation_degrees.z = 12
			r.add_child(bt)
			r.add_child(make("goo", b, "e0a060"))
		"icewall":
			for q in [[-0.56, 0.62, 0.24, 8], [-0.18, 0.92, 0.27, 2], [0.22, 0.76, 0.26, -4], [0.60, 0.52, 0.22, -10]]:
				K.part(r, K.crystal(q[2], float(q[1]), 0.62, 5), m.call(a if q[0] < 0.0 else b, {"flat": true, "emit": 0.3, "gloss": 0.7}), Vector3(q[0], -0.10, 0), Vector3(0, 20, q[3]))
			K.part(r, K.rbox(Vector3(1.60, 0.24, 0.62), 0.10), m.call("ffffff", {"emit": 0.2}), Vector3(0, -0.70, 0))
		"whip":
			K.part(r, L([-0.80, -0.78, 0, -0.44, -0.42, 0], [0.12, 0.10], 12, 1), m.call(b))
			K.part(r, L([-0.44, -0.42, 0, 0.10, -0.10, 0, -0.30, 0.34, 0.05, 0.14, 0.72, 0.05, 0.60, 0.34, 0, 0.88, 0.70, 0], [0.095, 0.095, 0.085, 0.075, 0.055, 0.01], 12, 8), m.call(a, {"emit": 0.6}))
			K.part(r, K.plate(K.star_poly(6, 0.26, 0.10), 0.08, 0.02), g.call("fff0a0", 1.6), Vector3(0.86, 0.72, 0.08))
		"eagle":
			K.part(r, P([-0.30, 0.66, 0.24, 0.58, 0.50, 0.26, 0.94, 0.02, 0.86, -0.30, 0.56, -0.22, 0.30, -0.18, 0.18, -0.52, -0.02, -0.40, -0.14, -0.78, -0.36, -0.52, -0.58, -0.74, -0.66, 0.10], 0.34, 0.10), m.call(b))
			K.part(r, P([0.44, 0.22, 0.98, 0.0, 0.88, -0.36, 0.70, -0.20, 0.44, -0.18], 0.42, 0.08), m.call(a))
			K.part(r, K.ell(Vector3(0.15, 0.13, 0.08)), g.call("ffcf3a", 1.4), Vector3(0.18, 0.20, 0.17))
			K.part(r, K.ell(Vector3(0.07, 0.08, 0.05)), m.call("1a1230"), Vector3(0.21, 0.20, 0.23))
			K.part(r, L([-0.06, 0.42, 0.18, 0.36, 0.30, 0.20], [0.055, 0.03], 8, 1), m.call("4a3a30"))
		"pillar":
			K.part(r, K.lathe([Vector2(0, 0.95), Vector2(0.34, 0.95), Vector2(0.34, -0.60), Vector2(0, -0.60)], 24), g.call(b, 1.3))
			for s in [-1.0, 1.0]:
				K.part(r, K.rbox(Vector3(0.10, 1.40, 0.10), 0.04), g.call(a, 1.4), Vector3(0.50 * s, 0.16, 0))
			for k in 2:
				K.part(r, K.torus(0.52 + k * 0.26, 0.06, 40, 8), g.call(a, 1.5), Vector3(0, -0.60 - k * 0.04, 0), Vector3(14, 0, 0))
		"hand":
			K.part(r, K.rbox(Vector3(0.70, 0.66, 0.26), 0.12), m.call(a), Vector3(0, -0.24, 0))
			for q in [[-0.27, 0.30, 0.52, 6], [-0.09, 0.40, 0.62, 2], [0.09, 0.38, 0.60, -2], [0.27, 0.26, 0.48, -7]]:
				K.part(r, K.rbox(Vector3(0.17, q[2], 0.20), 0.08), m.call(a), Vector3(q[0], q[1], 0), Vector3(0, 0, q[3]))
			K.part(r, K.rbox(Vector3(0.18, 0.50, 0.20), 0.08), m.call(a), Vector3(-0.48, -0.10, 0.04), Vector3(0, 0, 38))
			K.part(r, K.rbox(Vector3(0.80, 0.26, 0.36), 0.08), m.call(b), Vector3(0, -0.66, 0))
		"tornado":
			for k in 5:
				var w: float = 0.72 - k * 0.14
				K.part(r, K.torus(w, 0.13 - k * 0.012, 36, 8), m.call(a if k % 2 == 0 else b, {"emit": 0.3}), Vector3(sin(k * 1.4) * 0.07, 0.62 - k * 0.32, 0), Vector3(16, 0, 6), Vector3(1, 1, 0.8))
		"tidalwave":
			K.part(r, P([-0.90, -0.70, 0.90, -0.70, 0.86, -0.30, 0.42, -0.10, 0.10, 0.24, -0.10, 0.10, -0.50, -0.08, -0.88, -0.30], 0.44, 0.12), m.call(a, {"emit": 0.2}))
			K.part(r, L([-0.92, -0.50, 0.05, -0.46, 0.10, 0.08, 0.10, 0.62, 0.08, 0.62, 0.54, 0.06, 0.70, 0.18, 0.04, 0.46, 0.04, 0.02], [0.22, 0.27, 0.26, 0.20, 0.13, 0.02], 14, 7), m.call(a, {"emit": 0.25}))
			K.part(r, L([-0.80, -0.30, 0.22, -0.34, 0.28, 0.26, 0.14, 0.72, 0.24, 0.64, 0.62, 0.20, 0.78, 0.24, 0.14], [0.05, 0.09, 0.11, 0.10, 0.03], 10, 7), m.call(b, {"emit": 0.5}))
			for q in [[0.88, 0.46, 0.09], [0.96, 0.10, 0.07], [0.44, 0.92, 0.08]]:
				K.part(r, K.ell(Vector3(q[2], q[2], q[2])), m.call(b, {"emit": 0.5}), Vector3(q[0], q[1], 0.1))
		"hole":
			K.part(r, K.lathe([Vector2(0, 0.10), Vector2(0.88, 0.14), Vector2(0.96, 0.0), Vector2(0.88, -0.16), Vector2(0, -0.16)], 11), m.call(a, {"flat": true}), Vector3(0, -0.20, 0), Vector3(30, 0, 0))
			K.part(r, K.lathe([Vector2(0, 0.03), Vector2(0.62, 0.03), Vector2(0.64, 0), Vector2(0, 0)], 10), m.call("170d20", {"line": 0.0}), Vector3(0, -0.12, 0.08), Vector3(30, 0, 0))
			for q in [[-0.40, 0.44, 0.22], [0.30, 0.56, 0.17], [0.66, 0.24, 0.12], [-0.06, 0.78, 0.12]]:
				K.part(r, K.lathe([Vector2(0, float(q[2])), Vector2(q[2], float(q[2]) * 0.4), Vector2(float(q[2]) * 0.8, -float(q[2]) * 0.6), Vector2(0, -float(q[2]))], 6), m.call(b, {"flat": true}), Vector3(q[0], q[1], 0.2), Vector3(20, 40, 15))
		"halo":
			K.part(r, K.torus(0.56, 0.10, 40, 10), g.call(a, 1.5), Vector3(0, 0.70, 0), Vector3(20, 0, 0), Vector3(1, 1, 0.55))
		"sprout":
			K.part(r, L([0, -0.70, 0, 0.02, -0.20, 0.05, -0.04, 0.16, 0.05], [0.08, 0.07, 0.05]), m.call(b))
			K.part(r, P([-0.04, 0.10, -0.30, 0.50, -0.82, 0.52, -0.62, 0.10], 0.14, 0.06), m.call(a, {"emit": 0.15}))
			K.part(r, P([-0.02, 0.14, 0.20, 0.62, 0.78, 0.76, 0.66, 0.24], 0.14, 0.06), m.call(a, {"emit": 0.15}))
			K.part(r, K.ell(Vector3(0.60, 0.22, 0.34)), m.call("7a4a30"), Vector3(0, -0.70, 0))
		_:
			return Pr.make(kind, a, b)
	return r
