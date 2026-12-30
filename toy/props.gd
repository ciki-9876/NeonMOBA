extends RefCounted
## 小物件模型库：图标（应用、技能、装备、符文、日程、基地）都由这些件拼成。每个函数返回一个约 1.6 单位大、朝 +z 的节点。
const K := preload("res://toy/kit.gd")

static func c(s) -> Color:
	return s if s is Color else Color(str(s))

static func m(col, o := {}) -> ShaderMaterial:
	return K.mat(c(col), {"gloss": 0.35, "rim": 0.45}.merged(o, true))

static func g(col, e := 1.7) -> Material:
	return K.glow(c(col), e)

static func n() -> Node3D:
	return Node3D.new()

## a node made by a name: "sword", "shield" ... with a main and a second colour
static func make(kind: String, a = "ff9a3c", b = "f4f0ff") -> Node3D:
	var r := n()
	match kind:
		"sword":
			K.part(r, K.plate([Vector2(-0.13, -0.25), Vector2(0.13, -0.25), Vector2(0.12, 0.62), Vector2(0, 0.85), Vector2(-0.12, 0.62)], 0.12, 0.045), m(b, {"gloss": 0.9}))
			K.part(r, K.rbox(Vector3(0.56, 0.13, 0.18), 0.05), m(a), Vector3(0, -0.30, 0))
			K.part(r, K.loft([Vector3(0, -0.34, 0), Vector3(0, -0.70, 0)], [0.075, 0.075], 10), m("5a4436"))
			K.part(r, K.ell(Vector3(0.11, 0.11, 0.11)), m(a), Vector3(0, -0.76, 0))
			r.rotation_degrees.z = -38
		"slash":
			for q in 3:
				K.part(r, K.loft([Vector3(-0.62, 0.42 - q * 0.36, 0), Vector3(-0.1, 0.28 - q * 0.36, 0.05), Vector3(0.62, -0.02 - q * 0.36 + 0.28, 0)], [0.008, 0.13, 0.008], 8, Vector3(0, 0, 1), 6), g(a, 1.5) if q != 1 else g(b, 1.6))
		"shield", "shield_star":
			K.part(r, K.plate([Vector2(0, -0.78), Vector2(0.46, -0.40), Vector2(0.60, 0.12), Vector2(0.56, 0.58), Vector2(0, 0.72), Vector2(-0.56, 0.58), Vector2(-0.60, 0.12), Vector2(-0.46, -0.40)], 0.22, 0.07), m(b))
			K.part(r, K.plate([Vector2(0, -0.62), Vector2(0.35, -0.32), Vector2(0.46, 0.11), Vector2(0.43, 0.46), Vector2(0, 0.57), Vector2(-0.43, 0.46), Vector2(-0.46, 0.11), Vector2(-0.35, -0.32)], 0.20, 0.05), m(a), Vector3(0, 0, 0.08))
			if kind == "shield_star":
				K.part(r, K.plate(K.star_poly(4, 0.34, 0.12), 0.10, 0.03), g(b, 1.5), Vector3(0, 0.02, 0.20))
		"bolt":
			K.part(r, K.plate([Vector2(0.10, 0.85), Vector2(-0.42, -0.06), Vector2(-0.08, -0.06), Vector2(-0.18, -0.80), Vector2(0.42, 0.16), Vector2(0.06, 0.16), Vector2(0.30, 0.85)], 0.22, 0.05), m(a, {"emit": 0.55}))
		"flame":
			for q in [[0.0, 0.62, 0.40, a], [-0.24, 0.36, 0.26, a], [0.26, 0.42, 0.26, a], [0.0, 0.34, 0.24, b]]:
				var z: float = 0.16 if str(q[3]) == str(b) else 0.0
				K.part(r, K.loft([Vector3(q[0], -0.62, z), Vector3(float(q[0]) * 1.1, -0.30, z), Vector3(float(q[0]) * 0.8 + 0.05, 0.15 * float(q[1]) / 0.6, z), Vector3(float(q[0]) * 1.2, float(q[1]) + 0.18, z)], [float(q[2]) * 0.6, q[2], float(q[2]) * 0.62, 0.01], 12, Vector3(0, 0, 1), 5), m(q[3], {"emit": 0.6}))
		"drop":
			K.part(r, K.lathe([Vector2(0.0, 0.82), Vector2(0.14, 0.45), Vector2(0.40, 0.0), Vector2(0.46, -0.28), Vector2(0.30, -0.58), Vector2(0.0, -0.68)], 24, 4), m(a, {"gloss": 0.9, "emit": 0.2}))
			K.part(r, K.ell(Vector3(0.07, 0.15, 0.04)), g("ffffff", 1.2), Vector3(-0.20, -0.12, 0.38), Vector3(0, 0, 18))
		"snow":
			for k in 3:
				var q := K.pivot(r, Vector3.ZERO, Vector3(0, 0, 60 * k))
				K.part(q, K.rbox(Vector3(0.12, 1.5, 0.13), 0.05), m(a, {"emit": 0.35}))
				for s in [-1.0, 1.0]:
					for t in [-1.0, 1.0]:
						K.part(q, K.rbox(Vector3(0.09, 0.34, 0.11), 0.04), m(a, {"emit": 0.35}), Vector3(0.11 * s, 0.46 * t, 0), Vector3(0, 0, -45 * s * t))
			K.part(r, K.crystal(0.17, 0.17, 0.17, 6), g(b, 1.5), Vector3(0, 0, 0.08))
		"star":
			K.part(r, K.plate(K.star_poly(5, 0.82, 0.38), 0.26, 0.10), m(a, {"emit": 0.25}))
		"spark":
			K.part(r, K.plate(K.star_poly(4, 0.85, 0.24), 0.24, 0.07), m(a, {"emit": 0.45}))
			K.part(r, K.plate(K.star_poly(4, 0.34, 0.10), 0.16, 0.04), g(b, 1.4), Vector3(0.44, 0.46, 0.1))
		"crystal":
			K.part(r, K.crystal(0.40, 0.80, 0.70, 6), m(a, {"emit": 0.45, "flat": true}))
			K.part(r, K.crystal(0.20, 0.42, 0.30, 6), m(b, {"emit": 0.45, "flat": true}), Vector3(0.44, -0.30, 0.15), Vector3(0, 0, -24))
			K.part(r, K.crystal(0.17, 0.36, 0.28, 6), m(b, {"emit": 0.45, "flat": true}), Vector3(-0.42, -0.34, 0.15), Vector3(0, 0, 24))
		"orb":
			K.part(r, K.ell(Vector3(0.44, 0.44, 0.44), 26, 18), m(a, {"emit": 0.35, "gloss": 0.9}))
			K.part(r, K.torus(0.66, 0.05, 48, 8), g(b, 1.5), Vector3.ZERO, Vector3(68, 0, 22))
		"vortex":
			for k in 3:
				K.part(r, K.torus(0.72 - k * 0.22, 0.085 - k * 0.012, 44, 8, 0.4 * k, 0.4 * k + 4.7), m(a, {"emit": 0.4}) if k != 1 else g(b, 1.4), Vector3(0, 0, k * 0.10), Vector3(90, 0, 120 * k))
			K.part(r, K.ell(Vector3(0.13, 0.13, 0.13)), g("ffffff", 1.4), Vector3(0, 0, 0.22))
		"ring":
			K.part(r, K.torus(0.62, 0.11, 48, 10), m(a, {"emit": 0.4}), Vector3.ZERO, Vector3(90, 0, 0))
			K.part(r, K.torus(0.36, 0.075, 40, 10), g(b, 1.5), Vector3.ZERO, Vector3(90, 0, 0))
		"heart":
			for s in [-1.0, 1.0]:
				K.part(r, K.loft([Vector3(0.0, -0.66, 0), Vector3(0.38 * s, -0.12, 0), Vector3(0.36 * s, 0.34, 0)], [0.05, 0.33, 0.29], 16, Vector3(0, 0, 1), 6), m(a, {"emit": 0.15}))
			K.part(r, K.ell(Vector3(0.30, 0.42, 0.30)), m(a, {"emit": 0.15, "line": 0.0, "rim": 0.0}), Vector3(0, -0.10, 0.02))
			K.part(r, K.ell(Vector3(0.09, 0.14, 0.05)), g("ffffff", 1.1), Vector3(-0.44, 0.34, 0.26), Vector3(0, 0, 25))
		"plus":
			K.part(r, K.rbox(Vector3(0.42, 1.36, 0.34), 0.12), m(a, {"emit": 0.2}))
			K.part(r, K.rbox(Vector3(1.36, 0.42, 0.335), 0.12), m(a, {"emit": 0.2}))
		"hook":
			K.part(r, K.loft([Vector3(0, 0.62, 0), Vector3(0, -0.10, 0), Vector3(-0.06, -0.52, 0), Vector3(-0.40, -0.60, 0), Vector3(-0.60, -0.28, 0)], [0.10, 0.10, 0.11, 0.10, 0.02], 10, Vector3(0, 0, 1), 6), m(a))
			K.part(r, K.torus(0.17, 0.065, 24, 8), m(b), Vector3(0, 0.74, 0), Vector3(90, 0, 0))
			K.part(r, K.loft([Vector3(0.10, -0.40, 0), Vector3(0.42, -0.42, 0), Vector3(0.58, -0.16, 0)], [0.09, 0.09, 0.02], 10, Vector3(0, 0, 1), 5), m(a))
		"anchor":
			K.part(r, K.loft([Vector3(0, 0.62, 0), Vector3(0, -0.62, 0)], [0.09, 0.09], 10), m(a))
			K.part(r, K.rbox(Vector3(0.72, 0.15, 0.15), 0.06), m(a), Vector3(0, 0.34, 0))
			K.part(r, K.torus(0.16, 0.06, 24, 8), m(b), Vector3(0, 0.74, 0), Vector3(90, 0, 0))
			K.part(r, K.loft([Vector3(-0.66, -0.10, 0), Vector3(-0.48, -0.50, 0), Vector3(0, -0.68, 0), Vector3(0.48, -0.50, 0), Vector3(0.66, -0.10, 0)], [0.03, 0.10, 0.12, 0.10, 0.03], 10, Vector3(0, 0, 1), 6), m(a))
		"arrow", "dash":
			K.part(r, K.plate([Vector2(0.80, 0), Vector2(0.10, 0.55), Vector2(0.10, 0.22), Vector2(-0.35, 0.22), Vector2(-0.35, -0.22), Vector2(0.10, -0.22), Vector2(0.10, -0.55)], 0.24, 0.08), m(a, {"emit": 0.3}))
			if kind == "dash":
				for k in 3:
					K.part(r, K.rbox(Vector3(0.34, 0.09, 0.12), 0.04), g(b, 1.3), Vector3(-0.66 - 0.06 * (k % 2), 0.26 - k * 0.26, 0))
			r.rotation_degrees.z = 24
		"boot":
			K.part(r, K.loft([Vector3(-0.22, 0.66, 0), Vector3(-0.22, 0.05, 0), Vector3(-0.18, -0.30, 0)], [0.25, 0.22, 0.26], 14, Vector3(0, 0, 1), 4), m(a))
			K.part(r, K.rbox(Vector3(0.92, 0.36, 0.48), 0.16), m(a), Vector3(0.08, -0.38, 0))
			K.part(r, K.rbox(Vector3(1.0, 0.13, 0.54), 0.05), m(b), Vector3(0.08, -0.60, 0))
			K.part(r, K.torus(0.26, 0.06, 24, 8), m(b), Vector3(-0.22, 0.62, 0))
			K.part(r, K.plate([Vector2(0, -0.10), Vector2(-0.62, 0.18), Vector2(-0.44, -0.02), Vector2(-0.56, -0.06), Vector2(-0.38, -0.14)], 0.10, 0.03), g(b, 1.2), Vector3(-0.40, 0.28, 0.16))
		"eye":
			K.part(r, K.plate([Vector2(-0.80, 0), Vector2(-0.42, 0.34), Vector2(0, 0.46), Vector2(0.42, 0.34), Vector2(0.80, 0), Vector2(0.42, -0.34), Vector2(0, -0.46), Vector2(-0.42, -0.34)], 0.22, 0.08), m("f4f0ff"))
			K.part(r, K.ell(Vector3(0.30, 0.30, 0.14)), m(a, {"emit": 0.3}), Vector3(0, 0, 0.10))
			K.part(r, K.ell(Vector3(0.14, 0.14, 0.08)), m("1a1230"), Vector3(0, 0, 0.20))
			K.part(r, K.ell(Vector3(0.06, 0.06, 0.04)), g("ffffff", 1.4), Vector3(0.09, 0.10, 0.27))
		"scope":
			K.part(r, K.torus(0.52, 0.10, 44, 10), m(b), Vector3.ZERO, Vector3(90, 0, 0))
			for k in 4:
				K.part(r, K.rbox(Vector3(0.10, 0.36, 0.12), 0.04), m(a, {"emit": 0.3}), Vector3(cos(k * PI / 2) * 0.62, sin(k * PI / 2) * 0.62, 0), Vector3(0, 0, 90 * k + 90))
			K.part(r, K.ell(Vector3(0.11, 0.11, 0.11)), g(a, 1.8))
		"bullet":
			for k in 3:
				var x: float = (k - 1) * 0.44
				K.part(r, K.lathe([Vector2(0, 0.62), Vector2(0.10, 0.48), Vector2(0.17, 0.22), Vector2(0.17, -0.30), Vector2(0, -0.30)], 16, 1), m(a), Vector3(x, 0.05, 0))
				K.part(r, K.lathe([Vector2(0.18, -0.10), Vector2(0.18, -0.46), Vector2(0.21, -0.48), Vector2(0.21, -0.56), Vector2(0, -0.56)], 16, 1), m(b), Vector3(x, 0.05, 0))
			r.rotation_degrees.z = -16
		"gun":
			K.part(r, K.rbox(Vector3(1.05, 0.34, 0.26), 0.10), m(a), Vector3(-0.05, 0.16, 0))
			K.part(r, K.loft([Vector3(0.40, 0.18, 0), Vector3(0.86, 0.18, 0)], [0.10, 0.085], 10), m(b))
			K.part(r, K.rbox(Vector3(0.28, 0.58, 0.22), 0.08), m(b), Vector3(-0.34, -0.26, 0), Vector3(0, 0, -14))
			K.part(r, K.rbox(Vector3(0.52, 0.07, 0.28), 0.03), g("bff4ff", 1.4), Vector3(0.0, 0.20, 0))
		"chip":
			K.part(r, K.rbox(Vector3(0.96, 0.96, 0.22), 0.08), m(a))
			K.part(r, K.rbox(Vector3(0.50, 0.50, 0.10), 0.05), g(b, 1.3), Vector3(0, 0, 0.12))
			for k in 4:
				for j in 3:
					var q2 := K.pivot(r, Vector3.ZERO, Vector3(0, 0, 90 * k))
					K.part(q2, K.rbox(Vector3(0.10, 0.26, 0.10), 0.03), m("ffd36a"), Vector3((j - 1) * 0.28, 0.56, 0))
		"battery":
			K.part(r, K.lathe([Vector2(0, 0.62), Vector2(0.16, 0.62), Vector2(0.16, 0.52), Vector2(0.38, 0.50), Vector2(0.40, 0.42), Vector2(0.40, -0.60), Vector2(0.36, -0.66), Vector2(0, -0.66)], 24), m(b))
			for k in 3:
				K.part(r, K.lathe([Vector2(0.415, 0.10), Vector2(0.415, -0.10)], 24), g(a, 1.4), Vector3(0, 0.26 - k * 0.30, 0))
		"plate":
			for k in 3:
				K.part(r, K.plate([Vector2(-0.60 + k * 0.08, -0.16), Vector2(0.60 - k * 0.08, -0.16), Vector2(0.68 - k * 0.08, 0.16), Vector2(-0.68 + k * 0.08, 0.16)], 0.26, 0.07), m(a if k % 2 == 0 else b), Vector3(0, 0.42 - k * 0.40, k * 0.05))
		"coat":
			K.part(r, K.plate([Vector2(-0.34, 0.66), Vector2(0.34, 0.66), Vector2(0.80, 0.24), Vector2(0.52, 0.02), Vector2(0.44, 0.16), Vector2(0.50, -0.70), Vector2(-0.50, -0.70), Vector2(-0.44, 0.16), Vector2(-0.52, 0.02), Vector2(-0.80, 0.24)], 0.26, 0.09), m(a))
			K.part(r, K.rbox(Vector3(0.10, 1.2, 0.10), 0.03), g(b, 1.3), Vector3(0, -0.06, 0.12))
		"potion":
			K.part(r, K.lathe([Vector2(0, 0.70), Vector2(0.15, 0.70), Vector2(0.15, 0.36), Vector2(0.42, 0.02), Vector2(0.50, -0.28), Vector2(0.38, -0.60), Vector2(0, -0.66)], 24, 2), m(a, {"gloss": 0.9, "emit": 0.25}))
			K.part(r, K.lathe([Vector2(0, 0.86), Vector2(0.18, 0.84), Vector2(0.17, 0.66), Vector2(0, 0.66)], 18), m("a8704f"))
			K.part(r, K.ell(Vector3(0.06, 0.14, 0.04)), g("ffffff", 1.2), Vector3(-0.24, -0.16, 0.40), Vector3(0, 0, 16))
		"gauntlet":
			K.part(r, K.rbox(Vector3(0.72, 0.62, 0.52), 0.18), m(a), Vector3(0, 0.12, 0))
			K.part(r, K.lathe([Vector2(0.30, 0.0), Vector2(0.42, -0.58), Vector2(0, -0.58)], 20), m(b), Vector3(0, -0.12, 0))
			for k in 4:
				K.part(r, K.rbox(Vector3(0.17, 0.26, 0.24), 0.07), m(a), Vector3((k - 1.5) * 0.18, 0.44, 0.18))
			K.part(r, K.ell(Vector3(0.13, 0.13, 0.08)), g("ff6f7e", 1.6), Vector3(0, 0.06, 0.27))
		"lens":
			K.part(r, K.lathe([Vector2(0.52, 0.16), Vector2(0.60, 0.0), Vector2(0.52, -0.16), Vector2(0.44, -0.16), Vector2(0.44, 0.16), Vector2(0.52, 0.16)], 32), m(b), Vector3(0.05, 0.12, 0), Vector3(90, 0, 0))
			K.part(r, K.ell(Vector3(0.44, 0.44, 0.13)), m(a, {"emit": 0.45, "gloss": 0.9}), Vector3(0.05, 0.12, 0))
			K.part(r, K.loft([Vector3(-0.34, -0.32, 0), Vector3(-0.70, -0.74, 0)], [0.09, 0.11], 10), m("5a4436"))
		"coil":
			for k in 4:
				K.part(r, K.torus(0.44, 0.075, 36, 8), m(a), Vector3(0, 0.36 - k * 0.24, 0), Vector3(12, 0, 0))
			K.part(r, K.loft([Vector3(0, 0.70, 0), Vector3(0, -0.70, 0)], [0.13, 0.13], 10), m(b))
			K.part(r, K.ell(Vector3(0.19, 0.19, 0.19)), g("bff4ff", 1.6), Vector3(0, 0.74, 0))
		"drill":
			K.part(r, K.lathe([Vector2(0, 0.16), Vector2(0.40, 0.16), Vector2(0.40, 0.10), Vector2(0, -0.86)], 7), m(b, {"flat": true, "gloss": 0.8}))
			for k in 3:
				K.part(r, K.torus(0.36 - k * 0.11, 0.035, 28, 6), m(a), Vector3(0, 0.02 - k * 0.26, 0), Vector3(12, 0, 6))
			K.part(r, K.rbox(Vector3(0.66, 0.40, 0.56), 0.12), m(a), Vector3(0, 0.38, 0))
			r.rotation_degrees.z = 32
		"rocket":
			K.part(r, K.lathe([Vector2(0, 0.86), Vector2(0.20, 0.58), Vector2(0.29, 0.10), Vector2(0.26, -0.40), Vector2(0, -0.42)], 22, 2), m(b))
			for s in [-1.0, 1.0]:
				K.part(r, K.plate([Vector2(0, 0.18), Vector2(0.34 * s, -0.24), Vector2(0.30 * s, -0.50), Vector2(0, -0.22)] if s > 0 else [Vector2(0, 0.18), Vector2(0, -0.22), Vector2(-0.30, -0.50), Vector2(-0.34, -0.24)], 0.12, 0.04), m(a), Vector3(0.20 * s, -0.08, 0))
			K.part(r, K.ell(Vector3(0.12, 0.12, 0.06)), g("7fe0ff", 1.4), Vector3(0, 0.26, 0.27))
			K.part(r, K.loft([Vector3(0, -0.40, 0), Vector3(0, -0.62, 0), Vector3(0, -0.90, 0)], [0.17, 0.15, 0.01], 10), g("ffb04a", 1.8))
			r.rotation_degrees.z = -34
		"beacon", "lamp":
			K.part(r, K.lathe([Vector2(0.0, 0.70), Vector2(0.34, 0.46), Vector2(0, 0.46)], 16), m(a))
			K.part(r, K.lathe([Vector2(0.24, 0.46), Vector2(0.30, 0.10), Vector2(0.24, -0.24), Vector2(0, -0.24)], 16, 2), g(b, 1.5))
			K.part(r, K.lathe([Vector2(0.34, -0.24), Vector2(0.40, -0.44), Vector2(0, -0.44)], 16), m(a))
			K.part(r, K.torus(0.16, 0.045, 24, 8), m(a), Vector3(0, 0.80, 0), Vector3(90, 0, 0))
		"horn":
			K.part(r, K.loft([Vector3(-0.72, -0.30, 0), Vector3(-0.20, -0.12, 0), Vector3(0.22, 0.10, 0), Vector3(0.56, 0.36, 0)], [0.07, 0.11, 0.20, 0.42], 18, Vector3(0, 0, 1), 5, false), m(a))
			K.part(r, K.torus(0.40, 0.07, 32, 8), m(b), Vector3(0.56, 0.36, 0), Vector3(0, 0, -52))
			K.part(r, K.ell(Vector3(0.10, 0.10, 0.10)), m(b), Vector3(-0.76, -0.31, 0))
		"flag":
			K.part(r, K.loft([Vector3(-0.48, -0.80, 0), Vector3(-0.48, 0.80, 0)], [0.055, 0.055], 10), m(b))
			K.part(r, K.ell(Vector3(0.09, 0.09, 0.09)), m("ffd36a"), Vector3(-0.48, 0.84, 0))
			K.part(r, K.plate([Vector2(0, 0.40), Vector2(1.04, 0.28), Vector2(0.80, 0.0), Vector2(1.04, -0.30), Vector2(0, -0.34)], 0.13, 0.04), m(a, {"emit": 0.15}), Vector3(-0.44, 0.34, 0))
			K.part(r, K.plate(K.star_poly(4, 0.22, 0.08), 0.06, 0.02), g("fff2c8", 1.3), Vector3(-0.06, 0.34, 0.09))
		"note":
			for s in [0.0, 1.0]:
				K.part(r, K.ell(Vector3(0.22, 0.17, 0.15)), m(a, {"emit": 0.25}), Vector3(-0.42 + s * 0.72, -0.50 + s * 0.10, 0), Vector3(0, 0, 18))
				K.part(r, K.loft([Vector3(-0.23 + s * 0.72, -0.46 + s * 0.10, 0), Vector3(-0.23 + s * 0.72, 0.50 + s * 0.10, 0)], [0.05, 0.05], 8), m(a, {"emit": 0.25}))
			K.part(r, K.plate([Vector2(-0.28, 0.36), Vector2(0.54, 0.47), Vector2(0.54, 0.72), Vector2(-0.28, 0.60)], 0.12, 0.04), m(b))
		"wave":
			for k in 3:
				K.part(r, K.torus(0.30 + k * 0.24, 0.075, 40, 8, -0.95, 0.95), m(a, {"emit": 0.4}) if k != 1 else g(b, 1.4), Vector3(-0.34, 0, 0), Vector3(90, 0, 0))
			K.part(r, K.ell(Vector3(0.15, 0.15, 0.15)), g(b, 1.5), Vector3(-0.42, 0, 0))
		"mute":
			K.part(r, K.rbox(Vector3(0.36, 0.42, 0.30), 0.08), m(a), Vector3(-0.42, 0, 0))
			K.part(r, K.plate([Vector2(-0.30, 0.22), Vector2(0.14, 0.60), Vector2(0.14, -0.60), Vector2(-0.30, -0.22)], 0.28, 0.08), m(a))
			for s in [-1.0, 1.0]:
				K.part(r, K.rbox(Vector3(0.56, 0.12, 0.14), 0.05), g("ff6f7e", 1.4), Vector3(0.52, 0, 0), Vector3(0, 0, 45 * s))
		"fist":
			K.part(r, K.rbox(Vector3(0.92, 0.76, 0.56), 0.20), m(a), Vector3(0, 0.06, 0))
			for k in 4:
				K.part(r, K.rbox(Vector3(0.22, 0.36, 0.24), 0.09), m(a), Vector3((k - 1.5) * 0.225, 0.26, 0.26))
			K.part(r, K.rbox(Vector3(0.26, 0.42, 0.26), 0.11), m(a), Vector3(-0.42, -0.10, 0.28), Vector3(0, 0, 24))
			K.part(r, K.rbox(Vector3(0.72, 0.26, 0.60), 0.08), m(b), Vector3(0, -0.50, 0))
		"rock", "quake":
			K.part(r, K.lathe([Vector2(0, 0.60), Vector2(0.40, 0.44), Vector2(0.62, 0.02), Vector2(0.46, -0.44), Vector2(0, -0.54)], 7), m(a, {"flat": true}), Vector3.ZERO, Vector3(8, 20, 6))
			if kind == "quake":
				K.part(r, K.loft([Vector3(-0.22, 0.46, 0.38), Vector3(0.05, 0.16, 0.56), Vector3(-0.10, -0.06, 0.58), Vector3(0.12, -0.36, 0.46)], [0.02, 0.055, 0.055, 0.02], 7), g(b, 1.8))
		"spikes":
			for q in [[0.0, 1.0, 0.24], [-0.40, 0.66, 0.19], [0.40, 0.72, 0.20]]:
				K.part(r, K.crystal(q[2], q[1], 0.05, 5), m(a, {"flat": true, "emit": 0.2}), Vector3(q[0], -0.36, 0.1), Vector3(0, 0, -float(q[0]) * 38))
			K.part(r, K.rbox(Vector3(1.36, 0.24, 0.56), 0.10), m(b), Vector3(0, -0.48, 0))
		"gate":
			for s in [-1.0, 1.0]:
				K.part(r, K.rbox(Vector3(0.24, 1.36, 0.36), 0.07), m(b), Vector3(0.62 * s, 0, 0))
			for k in 3:
				K.part(r, K.rbox(Vector3(1.06, 0.30, 0.22), 0.07), m(a), Vector3(0, 0.40 - k * 0.40, 0))
				K.part(r, K.ell(Vector3(0.07, 0.07, 0.05)), g("bff4ff", 1.4), Vector3(0, 0.40 - k * 0.40, 0.13))
		"magnet":
			K.part(r, K.loft([Vector3(-0.40, -0.40, 0), Vector3(-0.44, 0.16, 0), Vector3(0, 0.60, 0), Vector3(0.44, 0.16, 0), Vector3(0.40, -0.40, 0)], [0.19, 0.19, 0.19, 0.19, 0.19], 14, Vector3(0, 0, 1), 7), m(a))
			for s in [-1.0, 1.0]:
				K.part(r, K.rbox(Vector3(0.42, 0.28, 0.42), 0.10), m("f4f0ff"), Vector3(0.40 * s, -0.54, 0))
				K.part(r, K.loft([Vector3(0.40 * s, -0.74, 0), Vector3(0.52 * s, -0.84, 0.0), Vector3(0.36 * s, -0.94, 0)], [0.03, 0.03, 0.01], 6), g(b, 1.8))
		"wings":
			for s in [-1.0, 1.0]:
				for k in 3:
					K.part(r, K.loft([Vector3(0.10 * s, -0.20 + k * 0.10, 0), Vector3(0.48 * s, 0.05 + k * 0.17, 0), Vector3((0.80 - k * 0.08) * s, 0.40 + k * 0.18, 0)], [Vector2(0.07, 0.05), Vector2(0.16, 0.07), Vector2(0.01, 0.01)], 9, Vector3(0, 0, 1), 5), m(a if k % 2 == 0 else b, {"emit": 0.15}))
			K.part(r, K.ell(Vector3(0.17, 0.22, 0.17)), g(b, 1.4), Vector3(0, -0.14, 0.06))
		"meteor":
			K.part(r, K.lathe([Vector2(0, 0.40), Vector2(0.30, 0.28), Vector2(0.40, 0), Vector2(0.28, -0.30), Vector2(0, -0.38)], 7), m("6a4a4a", {"flat": true}), Vector3(-0.28, -0.32, 0.1))
			for q in [[0.0, 0.30, a], [0.16, 0.20, b], [-0.16, 0.20, a]]:
				K.part(r, K.loft([Vector3(-0.20 + q[0], -0.20 - q[0], 0), Vector3(0.28 + q[0], 0.30 - q[0], -0.05), Vector3(0.78, 0.84, -0.1)], [q[1], float(q[1]) * 0.7, 0.01], 10), m(q[2], {"emit": 0.7}))
		"rain":
			for q in [Vector2(-0.46, 0.30), Vector2(0.02, 0.48), Vector2(0.46, 0.22), Vector2(-0.24, -0.26), Vector2(0.24, -0.34)]:
				K.part(r, K.loft([Vector3(q.x + 0.14, q.y + 0.34, 0), Vector3(q.x, q.y, 0), Vector3(q.x - 0.04, q.y - 0.10, 0)], [0.01, 0.10, 0.07], 9), m(a, {"emit": 0.45}))
		"link":
			for s in [-1.0, 1.0]:
				K.part(r, K.torus(0.30, 0.10, 32, 10), m(a if s < 0 else b), Vector3(0.24 * s, 0.24 * s, 0.06 * s), Vector3(90 + 18 * s, 0, 0), Vector3(1.25, 1, 0.9))
		"cloud":
			for q in [[-0.40, -0.10, 0.32], [0.0, 0.10, 0.42], [0.42, -0.08, 0.32], [0.0, -0.22, 0.34]]:
				K.part(r, K.ell(Vector3(q[2], float(q[2]) * 0.86, q[2])), m(a), Vector3(q[0], q[1], 0))
		"sun":
			K.part(r, K.ell(Vector3(0.38, 0.38, 0.26)), m(a, {"emit": 0.6}))
			for k in 8:
				var an: float = TAU * k / 8
				K.part(r, K.crystal(0.11, 0.34, 0.06, 4), m(a if k % 2 == 0 else b, {"emit": 0.5}), Vector3(cos(an) * 0.50, sin(an) * 0.50, 0), Vector3(0, 0, rad_to_deg(an) - 90))
		"skull_mark", "mark":
			K.part(r, K.torus(0.58, 0.09, 40, 8), m(a, {"emit": 0.3}), Vector3.ZERO, Vector3(90, 0, 0))
			for s in [-1.0, 1.0]:
				K.part(r, K.rbox(Vector3(1.0, 0.18, 0.18), 0.07), g(b, 1.5), Vector3.ZERO, Vector3(0, 0, 45 * s))
		"moon":
			K.part(r, K.torus(0.48, 0.20, 40, 10, 0.6, 5.0), m(a, {"emit": 0.3}), Vector3.ZERO, Vector3(90, 0, 0))
			K.part(r, K.plate(K.star_poly(4, 0.30, 0.10), 0.12, 0.03), g(b, 1.5), Vector3(0.36, 0.12, 0.05))
		"hourglass":
			for s in [-1.0, 1.0]:
				K.part(r, K.rbox(Vector3(0.90, 0.16, 0.50), 0.06), m(b), Vector3(0, 0.70 * s, 0))
			K.part(r, K.lathe([Vector2(0, 0.62), Vector2(0.36, 0.60), Vector2(0.32, 0.30), Vector2(0.06, 0.0), Vector2(0.32, -0.30), Vector2(0.36, -0.60), Vector2(0, -0.62)], 20, 3), m(a, {"emit": 0.3, "gloss": 0.9}))
		"book", "notebook":
			K.part(r, K.rbox(Vector3(0.98, 1.22, 0.24), 0.07), m(a))
			K.part(r, K.rbox(Vector3(0.90, 1.10, 0.20), 0.03), m("fff6df"), Vector3(0.06, 0, 0.03))
			K.part(r, K.rbox(Vector3(0.98, 1.22, 0.07), 0.03), m(a), Vector3(0, 0, 0.14))
			K.part(r, K.plate(K.star_poly(4, 0.28, 0.09), 0.06, 0.02), g(b, 1.4), Vector3(0.04, 0.10, 0.20))
			for k in 4:
				K.part(r, K.torus(0.085, 0.028, 16, 6), m("d8d4ea"), Vector3(-0.50, 0.42 - k * 0.28, 0.08), Vector3(90, 90, 0))
		"calendar":
			K.part(r, K.rbox(Vector3(1.20, 1.16, 0.20), 0.10), m("fff8ec"))
			K.part(r, K.rbox(Vector3(1.22, 0.36, 0.23), 0.10), m(a), Vector3(0, 0.42, 0))
			for x in [-0.32, 0.32]:
				K.part(r, K.loft([Vector3(x, 0.48, 0.10), Vector3(x, 0.76, 0.06)], [0.05, 0.05], 8), m("d8d4ea"))
			for i in 9:
				K.part(r, K.rbox(Vector3(0.22, 0.20, 0.06), 0.04), m(b if i != 4 else a), Vector3((i % 3 - 1) * 0.34, 0.04 - (i / 3) * 0.27, 0.12))
		"cup":
			K.part(r, K.lathe([Vector2(0.44, 0.66), Vector2(0.46, 0.60), Vector2(0.38, 0.10), Vector2(0.12, -0.18), Vector2(0.08, -0.42), Vector2(0.0, -0.42)], 26, 2), m(a, {"gloss": 0.8, "emit": 0.1}))
			for s in [-1.0, 1.0]:
				K.part(r, K.loft([Vector3(0.42 * s, 0.50, 0), Vector3(0.74 * s, 0.40, 0), Vector3(0.62 * s, 0.06, 0), Vector3(0.32 * s, -0.02, 0)], [0.05, 0.06, 0.055, 0.04], 9, Vector3(0, 0, 1), 5), m(a, {"gloss": 0.8}))
			K.part(r, K.rbox(Vector3(0.70, 0.24, 0.50), 0.07), m(b), Vector3(0, -0.56, 0))
			K.part(r, K.plate(K.star_poly(5, 0.19, 0.085), 0.06, 0.02), g("fff6d0", 1.3), Vector3(0, 0.30, 0.43))
		"people":
			for q in [[-0.42, 0.06, 0.82, b], [0.42, 0.06, 0.82, b], [0.0, 0.0, 1.0, a]]:
				var sc: float = q[2]
				var z: float = 0.30 if sc > 0.9 else 0.0
				K.part(r, K.ell(Vector3(0.23, 0.25, 0.22) * sc), m("f2c49b"), Vector3(q[0], 0.32 * sc + float(q[1]), z))
				K.part(r, K.cap(Vector3(0.46, 0.50, 0.44) * sc, 0.21 * sc, 0.03, 52, 84, 110, 24, 8), m("3b2f4d"), Vector3(q[0], 0.33 * sc + float(q[1]), z))
				K.part(r, K.lathe([Vector2(0, 0.10), Vector2(0.18, 0.06), Vector2(0.36, -0.22), Vector2(0.38, -0.58), Vector2(0, -0.58)], 20, 2), m(q[3]), Vector3(q[0], float(q[1]) - 0.06, z), Vector3.ZERO, Vector3(sc, sc, sc * 0.7))
		"swap":
			for s in [-1.0, 1.0]:
				K.part(r, K.plate([Vector2(0.74 * s, 0), Vector2(0.22 * s, 0.36), Vector2(0.22 * s, 0.14), Vector2(-0.66 * s, 0.14), Vector2(-0.66 * s, -0.14), Vector2(0.22 * s, -0.14), Vector2(0.22 * s, -0.36)] if s > 0 else [Vector2(-0.74, 0), Vector2(-0.22, -0.36), Vector2(-0.22, -0.14), Vector2(0.66, -0.14), Vector2(0.66, 0.14), Vector2(-0.22, 0.14), Vector2(-0.22, 0.36)], 0.24, 0.07), m(a if s > 0 else b), Vector3(0, 0.34 * s, 0))
		"coins":
			for q in [[-0.24, -0.46, 4], [0.36, -0.46, 2]]:
				for k in int(q[2]):
					K.part(r, K.lathe([Vector2(0, 0.09), Vector2(0.33, 0.09), Vector2(0.36, 0.05), Vector2(0.36, -0.05), Vector2(0.33, -0.09), Vector2(0, -0.09)], 28), m(a, {"gloss": 0.7}), Vector3(float(q[0]) + 0.03 * sin(k * 2.0), float(q[1]) + k * 0.20, 0.0 if q[2] == 4 else 0.24))
			K.part(r, K.lathe([Vector2(0, 0.09), Vector2(0.33, 0.09), Vector2(0.36, 0.05), Vector2(0.36, -0.05), Vector2(0.33, -0.09), Vector2(0, -0.09)], 28), m(a, {"gloss": 0.7}), Vector3(0.34, 0.42, 0.1), Vector3(74, 0, -18))
			K.part(r, K.plate(K.star_poly(4, 0.18, 0.06), 0.05, 0.015), g(b, 1.4), Vector3(0.37, 0.40, 0.24), Vector3(-14, 0, 0))
		"globe":
			K.part(r, K.ell(Vector3(0.64, 0.64, 0.64), 30, 20), m(a, {"gloss": 0.7}))
			for q in [[0.20, 0.24, 0.24, 0.16], [-0.30, 0.10, 0.18, 0.22], [0.12, -0.32, 0.20, 0.14]]:
				var d := Vector3(q[0], q[1], sqrt(maxf(0.0, 0.62 * 0.62 - float(q[0]) * float(q[0]) - float(q[1]) * float(q[1]))))
				K.part(r, K.ell(Vector3(q[2], q[3], 0.08)), m(b), d, Vector3(-rad_to_deg(asin(d.y / 0.62)), rad_to_deg(atan2(d.x, d.z)), 0))
			K.part(r, K.torus(0.78, 0.045, 48, 8), g("fff2c8", 1.4), Vector3.ZERO, Vector3(18, 0, 24))
		"chat":
			K.part(r, K.rbox(Vector3(1.10, 0.78, 0.30), 0.14), m(a), Vector3(-0.12, 0.18, 0))
			K.part(r, K.plate([Vector2(-0.20, 0.10), Vector2(-0.30, -0.34), Vector2(0.16, 0.10)], 0.24, 0.06), m(a), Vector3(-0.20, -0.18, 0))
			for k in 3:
				K.part(r, K.ell(Vector3(0.085, 0.085, 0.06)), m("ffffff", {"emit": 0.4}), Vector3(-0.40 + k * 0.28, 0.18, 0.17))
			K.part(r, K.rbox(Vector3(0.66, 0.48, 0.26), 0.12), m(b), Vector3(0.40, -0.40, 0.22))
		"bell":
			K.part(r, K.lathe([Vector2(0, 0.66), Vector2(0.20, 0.60), Vector2(0.38, 0.30), Vector2(0.42, -0.10), Vector2(0.60, -0.36), Vector2(0.58, -0.44), Vector2(0, -0.44)], 26, 2), m(a, {"gloss": 0.7}))
			K.part(r, K.ell(Vector3(0.16, 0.16, 0.16)), m(b), Vector3(0, -0.52, 0))
			K.part(r, K.torus(0.11, 0.045, 20, 8), m(a), Vector3(0, 0.74, 0), Vector3(90, 0, 0))
		"home":
			K.part(r, K.rbox(Vector3(1.0, 0.80, 0.70), 0.08), m(b), Vector3(0, -0.28, 0))
			K.part(r, K.plate([Vector2(-0.80, 0), Vector2(0.80, 0), Vector2(0, 0.72)], 0.86, 0.08), m(a), Vector3(0, 0.08, 0))
			K.part(r, K.rbox(Vector3(0.30, 0.48, 0.10), 0.05), m("7a5a3e"), Vector3(0, -0.42, 0.34))
		"dumbbell":
			K.part(r, K.loft([Vector3(-0.55, 0, 0), Vector3(0.55, 0, 0)], [0.09, 0.09], 10), m("d8d4ea"))
			for s in [-1.0, 1.0]:
				K.part(r, K.lathe([Vector2(0, 0.14), Vector2(0.40, 0.14), Vector2(0.44, 0.08), Vector2(0.44, -0.08), Vector2(0.40, -0.14), Vector2(0, -0.14)], 24), m(a), Vector3(0.48 * s, 0, 0), Vector3(0, 0, 90))
				K.part(r, K.lathe([Vector2(0, 0.10), Vector2(0.28, 0.10), Vector2(0.30, 0.05), Vector2(0.30, -0.05), Vector2(0.28, -0.10), Vector2(0, -0.10)], 24), m(b), Vector3(0.72 * s, 0, 0), Vector3(0, 0, 90))
			r.rotation_degrees = Vector3(0, -22, 24)
		"bed":
			K.part(r, K.rbox(Vector3(1.36, 0.28, 0.80), 0.10), m("8a5842"), Vector3(0, -0.42, 0))
			K.part(r, K.rbox(Vector3(1.28, 0.26, 0.74), 0.11), m("f4f0ff"), Vector3(0, -0.20, 0))
			K.part(r, K.rbox(Vector3(0.80, 0.24, 0.80), 0.11), m(a), Vector3(0.28, -0.10, 0))
			K.part(r, K.rbox(Vector3(0.36, 0.22, 0.60), 0.10), m(b), Vector3(-0.42, 0.02, 0))
			K.part(r, K.rbox(Vector3(0.14, 0.86, 0.80), 0.06), m("8a5842"), Vector3(-0.70, -0.10, 0))
			for q in [[0.10, 0.42, 0.20], [0.42, 0.66, 0.26]]:
				for w2 in [[Vector3(-1, 1, 0), Vector3(1, 1, 0)], [Vector3(1, 1, 0), Vector3(-1, -1, 0)], [Vector3(-1, -1, 0), Vector3(1, -1, 0)]]:
					K.part(r, K.loft([Vector3(q[0], q[1], 0.2) + (w2[0] as Vector3) * float(q[2]) * 0.42, Vector3(q[0], q[1], 0.2) + (w2[1] as Vector3) * float(q[2]) * 0.42], [0.032, 0.032], 6, Vector3(0, 0, 1), 1), g("bfe6ff", 1.3))
		"photo":
			K.part(r, K.rbox(Vector3(1.36, 1.12, 0.14), 0.12), m("ffffff"), Vector3(0, 0, 0), Vector3(0, 0, 0.10))
			var ph := K.pivot(r, Vector3(0, 0, 0.09), Vector3(0, 0, 0.10))
			K.part(ph, K.rbox(Vector3(1.12, 0.84, 0.06), 0.06), m(a), Vector3(0, 0.04, 0))
			K.part(ph, K.plate([Vector2(-0.50, -0.34), Vector2(0.18, -0.34), Vector2(-0.14, 0.16)], 0.06, 0.02), m("3fae7a"), Vector3(0, 0, 0.05))
			K.part(ph, K.plate([Vector2(-0.12, -0.34), Vector2(0.52, -0.34), Vector2(0.24, 0.04)], 0.06, 0.02), m("6fe39a"), Vector3(0, 0, 0.07))
			K.part(ph, K.ell(Vector3(0.12, 0.12, 0.06)), m(b), Vector3(0.30, 0.24, 0.06))
		"film":
			K.part(r, K.rbox(Vector3(1.30, 0.86, 0.14), 0.07), m("2a2547"), Vector3(0, 0.10, 0))
			K.part(r, K.rbox(Vector3(1.16, 0.70, 0.05), 0.03), g(c(a).darkened(0.1), 1.0), Vector3(0, 0.10, 0.07))
			K.part(r, K.plate([Vector2(-0.18, 0.24), Vector2(-0.18, -0.24), Vector2(0.26, 0)], 0.08, 0.02), g("ffffff", 1.3), Vector3(0, 0.10, 0.13))
			K.part(r, K.torus(0.25, 0.06, 28, 8), m(b), Vector3(0.52, -0.36, 0.22), Vector3(90, 0, 0))
			K.part(r, K.loft([Vector3(0.70, -0.55, 0.22), Vector3(0.90, -0.78, 0.22)], [0.065, 0.075], 8), m("5a4436"))
		"mic", "stream":
			K.part(r, K.ell(Vector3(0.32, 0.40, 0.32)), m(b), Vector3(0, 0.36, 0))
			K.part(r, K.torus(0.32, 0.045, 28, 8), m(a), Vector3(0, 0.28, 0))
			K.part(r, K.loft([Vector3(0, 0.0, 0), Vector3(0, -0.52, 0)], [0.13, 0.10], 12), m(a))
			K.part(r, K.lathe([Vector2(0, 0.08), Vector2(0.40, 0.04), Vector2(0.42, -0.04), Vector2(0, -0.04)], 24), m(a), Vector3(0, -0.62, 0))
			if kind == "stream":
				K.part(r, K.rbox(Vector3(0.62, 0.28, 0.12), 0.09), g("ff5a6e", 1.2), Vector3(0.48, 0.66, 0.2), Vector3(0, 0, 8))
				K.part(r, K.ell(Vector3(0.06, 0.06, 0.04)), g("ffffff", 1.4), Vector3(0.32, 0.64, 0.28))
		"bbq":
			for s in [-1.0, 0.0, 1.0]:
				var q3 := K.pivot(r, Vector3(0.36 * s, 0, 0.1 * absf(s)), Vector3(0, 0, -14 * s))
				K.part(q3, K.loft([Vector3(0, -0.84, 0), Vector3(0, 0.78, 0)], [0.028, 0.02], 6), m("e8c890"))
				for k in 3:
					K.part(q3, K.rbox(Vector3(0.30, 0.24, 0.26), 0.09), m(a if k != 1 else b), Vector3(0, 0.46 - k * 0.30, 0))
		"swords":
			for s in [-1.0, 1.0]:
				var q4: Node3D = make("sword", a if s > 0 else b, "f4f8ff")
				q4.rotation_degrees.z = 42 * s
				q4.position.z = 0.08 * s
				r.add_child(q4)
		"palm":
			K.part(r, K.ell(Vector3(0.56, 0.30, 0.56)), m("8a5842"), Vector3(0, -0.56, 0))
			for q in [[-0.30, 0.44, a], [0.30, 0.50, a], [0.0, 0.72, b]]:
				K.part(r, K.loft([Vector3(0, -0.40, 0), Vector3(float(q[0]) * 0.8, float(q[1]) * 0.4, 0.05), Vector3(q[0], q[1], 0.05)], [0.06, 0.09, 0.02], 8), m("6a4a30"))
				K.part(r, K.ell(Vector3(0.30, 0.26, 0.26)), m(q[2]), Vector3(q[0], q[1], 0.08))
		"sofa":
			K.part(r, K.rbox(Vector3(1.40, 0.36, 0.72), 0.12), m(a), Vector3(0, -0.34, 0.06))
			K.part(r, K.rbox(Vector3(1.40, 0.66, 0.26), 0.12), m(a), Vector3(0, 0.02, -0.28))
			for s in [-1.0, 1.0]:
				K.part(r, K.rbox(Vector3(0.24, 0.56, 0.78), 0.11), m(a), Vector3(0.66 * s, -0.20, 0.06))
				K.part(r, K.rbox(Vector3(0.52, 0.18, 0.56), 0.08), m(b), Vector3(0.28 * s, -0.12, 0.12))
				K.part(r, K.rbox(Vector3(0.10, 0.20, 0.10), 0.03), m("5a4436"), Vector3(0.58 * s, -0.60, 0.28))
		"servers":
			for x in [-0.38, 0.38]:
				K.part(r, K.rbox(Vector3(0.66, 1.36, 0.60), 0.07), m("37305a"), Vector3(x, 0, 0))
				for k in 5:
					K.part(r, K.rbox(Vector3(0.54, 0.15, 0.06), 0.03), m("5d4a8c"), Vector3(x, 0.46 - k * 0.23, 0.29))
					K.part(r, K.ell(Vector3(0.035, 0.035, 0.03)), g(a if (k + int(x > 0)) % 2 == 0 else b, 1.8), Vector3(x + 0.18, 0.46 - k * 0.23, 0.33))
		"pc_desk":
			K.part(r, K.rbox(Vector3(1.50, 0.12, 0.66), 0.05), m("a8704f"), Vector3(0, -0.30, 0))
			for s in [-1.0, 1.0]:
				K.part(r, K.rbox(Vector3(0.12, 0.50, 0.56), 0.04), m("8a5842"), Vector3(0.62 * s, -0.56, 0))
			K.part(r, K.rbox(Vector3(0.96, 0.62, 0.10), 0.05), m("2a2547"), Vector3(0, 0.26, -0.12))
			K.part(r, K.rbox(Vector3(0.84, 0.50, 0.04), 0.03), g(c(a).darkened(0.05), 1.1), Vector3(0, 0.26, -0.06))
			K.part(r, K.rbox(Vector3(0.10, 0.24, 0.10), 0.03), m("2a2547"), Vector3(0, -0.12, -0.14))
			K.part(r, K.rbox(Vector3(0.62, 0.06, 0.22), 0.03), m(b), Vector3(0, -0.21, 0.16))
			K.part(r, K.plate(K.star_poly(4, 0.18, 0.06), 0.03, 0.01), g("ffffff", 1.4), Vector3(0, 0.26, -0.02))
	return r
