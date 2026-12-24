extends RefCounted
## 推车图的模型：小车、轨道上的灯、两端的门。view/view3d.gd 在 mechanic = "cart" 的地图上使用。
const K := preload("res://toy/kit.gd")

## the cart, facing +x: a toy wagon that carries the arena's crystal. Children the view moves: wheel0..3, crystal, flag
static func cart() -> Node3D:
	var n := Node3D.new()
	var wood := K.mat(Color("e8a25a"), {"rim": 0.45, "gloss": 0.25})
	var dark := K.mat(Color("8a4f3a"), {"rim": 0.35})
	var steel := K.mat(Color("8d86c9"), {"rim": 0.5, "gloss": 0.5})
	var trim := K.mat(Color("ffd98a"), {"rim": 0.35})
	K.part(n, K.rbox(Vector3(1.50, 0.16, 0.92), 0.06), dark, Vector3(0, 0.34, 0))
	K.part(n, K.rbox(Vector3(1.40, 0.36, 0.84), 0.09), wood, Vector3(0, 0.56, 0))
	K.part(n, K.rbox(Vector3(1.24, 0.06, 0.70), 0.02), dark, Vector3(0, 0.73, 0))
	for sz in [-1.0, 1.0]:                      # the rim of the box
		K.part(n, K.rbox(Vector3(1.50, 0.12, 0.11), 0.04), trim, Vector3(0, 0.76, 0.42 * sz))
		K.part(n, K.rbox(Vector3(0.11, 0.12, 0.92), 0.04), trim, Vector3(0.70 * sz, 0.76, 0))
	for sx in [-1.0, 1.0]:                      # planks and corner irons
		K.part(n, K.rbox(Vector3(0.10, 0.44, 0.96), 0.035), steel, Vector3(0.62 * sx, 0.56, 0))
	K.part(n, K.rbox(Vector3(0.34, 0.10, 0.12), 0.04), steel, Vector3(0.86, 0.40, 0))
	K.part(n, K.ell(Vector3(0.10, 0.10, 0.10)), K.glow(Color("ffe9a8"), 1.9), Vector3(0.80, 0.58, 0.26))
	K.part(n, K.ell(Vector3(0.10, 0.10, 0.10)), K.glow(Color("ffe9a8"), 1.9), Vector3(0.80, 0.58, -0.26))
	var i := 0
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			var w := K.pivot(n, Vector3(0.44 * sx, 0.24, 0.50 * sz), Vector3.ZERO, "wheel%d" % i)
			K.part(w, K.lathe([Vector2(0.0, 0.07), Vector2(0.20, 0.07), Vector2(0.24, 0.03), Vector2(0.24, -0.03), Vector2(0.20, -0.07), Vector2(0.0, -0.07)], 18), dark, Vector3.ZERO, Vector3(90, 0, 0))
			for q in 2:
				K.part(w, K.rbox(Vector3(0.38, 0.055, 0.16), 0.02), trim, Vector3.ZERO, Vector3(0, 0, 90 * q))
			i += 1
	var c := K.pivot(n, Vector3(-0.10, 1.10, 0), Vector3.ZERO, "crystal")
	K.part(c, K.crystal(0.27, 0.46, 0.34, 6), K.mat(Color("b9a4ff"), {"emit": 0.32, "emit_col": Color("9a80ff"), "flat": true, "gloss": 0.5, "shade": Color("7d62d8")}))
	K.part(n, K.torus(0.30, 0.05, 20, 8), steel, Vector3(-0.10, 0.80, 0))
	# the flag of the side that pushes
	K.part(n, K.loft([Vector3(-0.66, 0.70, 0), Vector3(-0.66, 1.95, 0)], [0.028, 0.024], 8), trim)
	var f := K.pivot(n, Vector3(-0.66, 1.72, 0), Vector3.ZERO, "flag")
	K.part(f, K.plate([Vector2(0.0, 0.20), Vector2(-0.62, 0.14), Vector2(-0.46, 0.0), Vector2(-0.62, -0.14), Vector2(0.0, -0.20)], 0.05, 0.02), K.mat(Color.WHITE, {"emit": 0.25}), Vector3.ZERO, Vector3.ZERO)
	return n

## the gate at the end of the track, in its owner's colour, facing along +x
static func gate(col: Color) -> Node3D:
	var n := Node3D.new()
	var stone := K.mat(Color("7f78bd"), {"rim": 0.45, "gloss": 0.2})
	var dark := K.mat(Color("544e90"), {"rim": 0.35})
	for sz in [-1.0, 1.0]:
		K.part(n, K.rbox(Vector3(0.34, 0.20, 0.34), 0.05), dark, Vector3(0, 0.10, 0.92 * sz))
		K.part(n, K.rbox(Vector3(0.24, 1.05, 0.24), 0.06), stone, Vector3(0, 0.62, 0.92 * sz))
		K.part(n, K.crystal(0.15, 0.24, 0.12, 6), K.glow(col, 1.6), Vector3(0, 1.30, 0.92 * sz))
	K.part(n, K.rbox(Vector3(0.10, 0.03, 1.66), 0.012), K.glow(col, 1.9), Vector3(0, 0.03, 0))
	for q in 3:
		K.part(n, K.rbox(Vector3(0.10, 0.02, 1.2 - 0.3 * q), 0.008), K.glow(col, 1.1), Vector3(0.24 + 0.22 * q, 0.025, 0))
	return n
