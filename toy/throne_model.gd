extends RefCounted
## 乱战图的模型：王座、王冠、空投箱和它的伞。view/view3d.gd 在 mechanic = "throne" 的地图上使用。
const K := preload("res://toy/kit.gd")
const GOLD := Color("ffc94f")
const RED := Color("d9475f")

## the throne on its two steps, facing the camera (+z). Children the view moves: "star" (turns), "coins"
static func throne() -> Node3D:
	var n := Node3D.new()
	var stone := K.mat(Color("8d86c9"), {"rim": 0.45, "gloss": 0.2})
	var dark := K.mat(Color("565092"), {"rim": 0.35})
	var gold := K.mat(GOLD, {"rim": 0.5, "gloss": 0.6})
	var deep := K.mat(Color("d98f2e"), {"rim": 0.4, "gloss": 0.4})
	var red := K.mat(RED, {"rim": 0.45, "gloss": 0.15})
	K.part(n, K.lathe([Vector2(0, 0.12), Vector2(0.92, 0.12), Vector2(1.00, 0.07), Vector2(1.02, 0.0)], 8), dark)
	K.part(n, K.lathe([Vector2(0, 0.25), Vector2(0.68, 0.25), Vector2(0.75, 0.20), Vector2(0.77, 0.12)], 8), stone)
	K.part(n, K.torus(0.885, 0.028, 8, 6), K.glow(GOLD, 1.5), Vector3(0, 0.125, 0))
	# seat, cushion, arms, back
	K.part(n, K.rbox(Vector3(0.74, 0.30, 0.62), 0.08), deep, Vector3(0, 0.40, 0.02))
	K.part(n, K.rbox(Vector3(0.58, 0.14, 0.52), 0.06), red, Vector3(0, 0.58, 0.05))
	for sx in [-1.0, 1.0]:
		K.part(n, K.rbox(Vector3(0.15, 0.36, 0.60), 0.06), gold, Vector3(0.36 * sx, 0.66, 0.03))
		K.part(n, K.ell(Vector3(0.115, 0.115, 0.115)), gold, Vector3(0.36 * sx, 0.88, 0.30))
		K.part(n, K.rbox(Vector3(0.14, 1.02, 0.15), 0.05), gold, Vector3(0.33 * sx, 0.98, -0.28))
		K.part(n, K.crystal(0.10, 0.22, 0.08, 6), K.mat(Color("ff8fa6"), {"emit": 0.5, "flat": true}), Vector3(0.33 * sx, 1.56, -0.28))
	K.part(n, K.rbox(Vector3(0.58, 0.86, 0.13), 0.06), red, Vector3(0, 1.00, -0.28))
	K.part(n, K.plate([Vector2(-0.40, 0.0), Vector2(-0.34, 0.30), Vector2(-0.16, 0.14), Vector2(0.0, 0.44), Vector2(0.16, 0.14), Vector2(0.34, 0.30), Vector2(0.40, 0.0)], 0.14, 0.03), gold, Vector3(0, 1.42, -0.28))
	var st := K.pivot(n, Vector3(0, 1.08, -0.18), Vector3.ZERO, "star")
	K.part(st, K.plate(K.star_poly(5, 0.20, 0.09), 0.07, 0.02), K.glow(Color("fff0b0"), 1.5))
	# a heap of coins at its feet
	var coins := K.pivot(n, Vector3.ZERO, Vector3.ZERO, "coins")
	var coin := K.lathe([Vector2(0, 0.022), Vector2(0.075, 0.022), Vector2(0.09, 0.0), Vector2(0.075, -0.022), Vector2(0, -0.022)], 12)
	var rg := RandomNumberGenerator.new()
	rg.seed = 7
	for i in 22:
		var a: float = rg.randf_range(0.05, 0.95) * PI if i < 15 else rg.randf() * TAU
		var d: float = rg.randf_range(0.66, 1.18)
		K.part(coins, coin, gold if i % 3 else deep, Vector3(cos(a) * d, (0.15 if d < 0.95 else 0.03) + rg.randf() * 0.05, sin(a) * d), Vector3(rg.randf_range(-22, 22), rg.randf() * 360, rg.randf_range(-22, 22)))
	return n

static func crown() -> Node3D:
	var n := Node3D.new()
	var gold := K.mat(GOLD, {"rim": 0.55, "gloss": 0.7, "emit": 0.25})
	K.part(n, K.torus(0.25, 0.045, 24, 8), gold)
	K.part(n, K.lathe([Vector2(0.26, 0.12), Vector2(0.25, 0.0), Vector2(0.22, 0.0), Vector2(0.23, 0.12), Vector2(0.26, 0.12)], 24), gold)
	for i in 5:
		var a: float = TAU * i / 5.0 + PI / 2
		var p := Vector3(cos(a) * 0.255, 0.18, sin(a) * 0.255)
		K.part(n, K.loft([Vector3(0, -0.08, 0), Vector3(0, 0.12, 0)], [0.075, 0.018], 6), gold, p)
		K.part(n, K.ell(Vector3(0.042, 0.042, 0.042), 10, 7), K.glow(Color("ff7f9c") if i % 2 else Color("8fe3ff"), 1.6), p + Vector3(0, 0.14, 0))
	return n

static func crate() -> Node3D:
	var n := Node3D.new()
	var wood := K.mat(Color("efa85c"), {"rim": 0.45, "gloss": 0.2})
	var iron := K.mat(Color("5d57a0"), {"rim": 0.5, "gloss": 0.5})
	K.part(n, K.rbox(Vector3(0.86, 0.66, 0.86), 0.09), wood, Vector3(0, 0.36, 0))
	for s in [-1.0, 1.0]:
		K.part(n, K.rbox(Vector3(0.13, 0.72, 0.92), 0.04), iron, Vector3(0.26 * s, 0.36, 0))
	K.part(n, K.rbox(Vector3(0.92, 0.12, 0.92), 0.04), iron, Vector3(0, 0.50, 0))
	K.part(n, K.plate(K.star_poly(5, 0.20, 0.09), 0.06, 0.02), K.glow(Color("fff0b0"), 1.6), Vector3(0, 0.42, 0.47))
	K.part(n, K.plate(K.star_poly(5, 0.24, 0.11), 0.05, 0.02), K.glow(Color("fff0b0"), 1.6), Vector3(0, 0.71, 0), Vector3(-90, 0, 0))
	return n

## the parachute over the falling crate
static func chute() -> Node3D:
	var n := Node3D.new()
	var a := K.mat(Color("ffe2b0"), {"rim": 0.5})
	var b := K.mat(RED, {"rim": 0.5})
	for i in 8:
		var seg := K.pivot(n, Vector3.ZERO, Vector3(0, 45 * i, 0))
		K.part(seg, K.loft([Vector3(0, 2.62, 0), Vector3(0.42, 2.50, 0), Vector3(0.78, 2.16, 0), Vector3(0.96, 1.74, 0)], [Vector2(0.05, 0.03), Vector2(0.20, 0.04), Vector2(0.33, 0.04), Vector2(0.40, 0.03)], 8, Vector3(0, 0, 1), 3), a if i % 2 else b)
		K.part(seg, K.loft([Vector3(0.96, 1.74, 0), Vector3(0.30, 0.72, 0)], [0.012, 0.012], 4), K.mat(Color("5d57a0"), {"line": 0.0}))
	return n
