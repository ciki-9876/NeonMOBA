extends RefCounted
## 对战英雄：俯视角优先（大头、大武器、清楚的剪影），脸朝 +z。返回的节点带有名为 body / armL / armR / weapon / head 的部件，动作由代码驱动。
const K := preload("res://toy/kit.gd")

static func _legs(body: Node3D, m: Material, shoe: Material, w: float, h: float, r: float) -> void:
	for s in [-1.0, 1.0]:
		var leg := K.pivot(body, Vector3(w * s, h, 0), Vector3.ZERO, "legL" if s > 0 else "legR")
		K.part(leg, K.loft([Vector3(0, 0.02, 0), Vector3(0.01 * s, -h * 0.5, 0.01), Vector3(0.01 * s, -h + 0.09, 0)], [r, r * 0.9, r * 0.8], 10), m)
		K.part(leg, K.rbox(Vector3(r * 2.1, 0.12, r * 3.0), 0.05), shoe, Vector3(0.01 * s, -h + 0.06, 0.045))

static func _eyes(h: Node3D, z: float, y: float, dx: float, col := Color("1a1230"), e := 0.0) -> void:
	var m: Material = K.mat(col, {"line": 0.0, "rim": 0.0}) if e <= 0.0 else K.glow(col, e)
	for s in [-1.0, 1.0]:
		K.part(h, K.ell(Vector3(0.036, 0.058, 0.014)), m, Vector3(dx * s, y, z))
		if e <= 0.0:
			K.part(h, K.ell(Vector3(0.011, 0.015, 0.006)), K.mat(Color(1, 1, 1), {"line": 0.0, "rim": 0.0, "emit": 0.5}), Vector3(dx * s + 0.013, y + 0.022, z + 0.012))

static func _arm(body: Node3D, s: float, sh: Vector3, e1: Vector3, h1: Vector3, r: float, m: Material, hand: Material, nm: String) -> Node3D:
	var a := K.pivot(body, Vector3(sh.x * s, sh.y, sh.z), Vector3.ZERO, nm)
	K.part(a, K.loft([Vector3.ZERO, Vector3(e1.x * s, e1.y, e1.z), Vector3(h1.x * s, h1.y, h1.z)], [r, r * 0.92, r * 0.78], 10), m)
	K.part(a, K.ell(Vector3(r * 1.05, r * 1.05, r * 1.1)), hand, Vector3(h1.x * s, h1.y, h1.z) * 1.06)
	return a

static func make(id: String, role := "carry", col := Color("ff8a3c")) -> Node3D:
	match id:
		"ember": return ember()
		"anchor": return anchor()
		"seer": return seer()
		"blade": return blade()
		"frost": return frost()
		"lumen": return lumen()
	var more: Node3D = load("res://toy/heroes2.gd").make(id)
	if more != null:
		return more
	return stand_in(role, col)

## a plain figure for heroes that have no model yet: the role gives the shape, the hero gives the colour
static func stand_in(role: String, col: Color) -> Node3D:
	var r := Node3D.new()
	var b := K.pivot(r, Vector3.ZERO, Vector3.ZERO, "body")
	var big: float = {"tank": 1.28, "carry": 0.95, "support": 0.98}.get(role, 1.0)
	var c := Color(col.r, col.g, col.b).lerp(Color("8a80c0"), 0.25)
	var suit := K.mat(c)
	var dark := K.mat(c.darkened(0.45))
	var pale := K.mat(Color("ece6ff"))
	_legs(b, dark, dark, 0.11 * big, 0.36, 0.08 * big)
	K.part(b, K.rbox(Vector3(0.44 * big, 0.46, 0.32 * big), 0.13), suit, Vector3(0, 0.56, 0))
	var la := _arm(b, 1.0, Vector3(0.22 * big, 0.70, 0), Vector3(0.11, -0.12, 0.06), Vector3(0.09, -0.10, 0.26), 0.075 * big, suit, pale, "armL")
	var ra := _arm(b, -1.0, Vector3(0.22 * big, 0.70, 0), Vector3(0.12, -0.13, 0.04), Vector3(0.14, -0.18, 0.18), 0.075 * big, suit, pale, "armR")
	var w := K.pivot(ra if role == "tank" else la, Vector3(-0.14 if role == "tank" else 0.09, -0.12, 0.30), Vector3.ZERO, "weapon")
	match role:
		"tank":
			K.part(w, K.rbox(Vector3(0.10, 0.52, 0.44), 0.05), dark)
		"support":
			K.part(w, K.loft([Vector3(0, -0.40, 0), Vector3(0, 0.62, 0)], [0.024, 0.024], 8, Vector3(0, 0, 1), 1), dark)
			K.part(w, K.crystal(0.10, 0.16, 0.13, 6), K.mat(c.lightened(0.4), {"emit": 0.7, "flat": true}), Vector3(0, 0.74, 0))
		_:
			K.part(w, K.rbox(Vector3(0.09, 0.12, 0.52), 0.03), dark, Vector3(0, 0, 0.10))
	var h := K.pivot(b, Vector3(0, 0.78, 0), Vector3.ZERO, "head")
	K.part(h, K.rbox(Vector3(0.48, 0.46, 0.45), 0.20, 7), suit, Vector3(0, 0.25, 0))
	K.part(h, K.rbox(Vector3(0.36, 0.17, 0.08), 0.06), K.mat(Color("1d1838"), {"line": 0.0}), Vector3(0, 0.24, 0.21))
	_eyes(h, 0.255, 0.24, 0.085, Color("bff4ff"), 1.6)
	return r

## 烬星：火焰头发的法师，手里一颗小太阳
static func ember() -> Node3D:
	var r := Node3D.new()
	var b := K.pivot(r, Vector3.ZERO, Vector3.ZERO, "body")
	var robe := K.mat(Color("b8394a"))
	var dark := K.mat(Color("7a2744"))
	var gold := K.mat(Color("ffb24a"), {"gloss": 0.3})
	var skin := K.mat(Color("f2c09a"), {"shade": Color(0.86, 0.64, 0.7)})
	K.part(b, K.lathe([Vector2(0.0, 0.86), Vector2(0.17, 0.84), Vector2(0.20, 0.70), Vector2(0.21, 0.50), Vector2(0.29, 0.22), Vector2(0.37, 0.05), Vector2(0.34, 0.02), Vector2(0.0, 0.03)], 22, 3), robe)
	K.part(b, K.torus(0.355, 0.030, 32, 8), gold, Vector3(0, 0.065, 0))
	K.part(b, K.torus(0.215, 0.035, 26, 8), dark, Vector3(0, 0.52, 0))
	K.part(b, K.plate(K.star_poly(4, 0.065, 0.028), 0.03, 0.01), gold, Vector3(0, 0.52, 0.235))
	# collar
	K.part(b, K.lathe([Vector2(0.30, 0.96), Vector2(0.27, 0.90), Vector2(0.17, 0.80), Vector2(0.15, 0.80), Vector2(0.24, 0.90), Vector2(0.28, 0.97)], 20, 2), dark)
	var la := _arm(b, 1.0, Vector3(0.19, 0.74, 0), Vector3(0.12, -0.10, 0.10), Vector3(0.10, -0.03, 0.30), 0.075, robe, skin, "armL")
	_arm(b, -1.0, Vector3(0.19, 0.74, 0), Vector3(0.12, -0.13, 0.02), Vector3(0.17, -0.22, 0.12), 0.075, robe, skin, "armR")
	var orb := K.pivot(la, Vector3(0.10, 0.10, 0.42), Vector3.ZERO, "weapon")
	K.part(orb, K.ell(Vector3(0.115, 0.115, 0.115)), K.glow(Color("ffcf6a"), 2.6))
	K.part(orb, K.ell(Vector3(0.165, 0.165, 0.165)), K.add_glow(Color(1.0, 0.42, 0.10, 0.35), 1.6))
	K.part(orb, K.torus(0.20, 0.012, 30, 6), K.glow(Color("ff8a2a"), 2.0), Vector3.ZERO, Vector3(68, 0, 20))
	var h := K.pivot(b, Vector3(0, 0.84, 0), Vector3.ZERO, "head")
	K.part(h, K.rbox(Vector3(0.50, 0.47, 0.46), 0.21, 7), skin, Vector3(0, 0.25, 0))
	_eyes(h, 0.232, 0.21, 0.10)
	for s in [-1.0, 1.0]:
		K.part(h, K.loft([Vector3(0.05 * s, 0.295, 0.236), Vector3(0.15 * s, 0.315, 0.220)], [0.016, 0.010], 6), K.mat(Color("d8461e"), {"line": 0.0}))
	# flame hair: glowing locks, three colours from the root to the tip
	var c1 := K.mat(Color("ff5a22"), {"emit": 0.35, "rim": 0.8, "rim_col": Color("ffd36a"), "line_col": Color("4a0f1c")})
	var c2 := K.mat(Color("ff9a2e"), {"emit": 0.55, "rim": 0.9, "rim_col": Color("fff0a0"), "line_col": Color("6a1a14")})
	K.part(h, K.cap(Vector3(0.50, 0.47, 0.46), 0.21, 0.026, 46, 84, 108), c1, Vector3(0, 0.25, 0))
	for q in [[0, 0.30, 0.10, 0.12], [55, 0.24, 0.16, 0.10], [-55, 0.24, 0.16, 0.10], [115, 0.27, 0.17, 0.11], [-115, 0.27, 0.17, 0.11], [180, 0.30, 0.17, 0.12]]:
		var a: float = deg_to_rad(q[0])
		var d := Vector3(sin(a), 0, cos(a))
		var base := Vector3(0, 0.40, 0) + d * float(q[2])
		K.part(h, K.loft([base, base + d * 0.05 + Vector3(0, float(q[1]) * 0.45, 0), base + d * 0.0 + Vector3(0.02, float(q[1]) * 0.85, 0), base + d * 0.045 + Vector3(0.0, float(q[1]) * 1.25, 0)], [float(q[3]), float(q[3]) * 0.92, float(q[3]) * 0.5, 0.006], 9, d, 4), c2 if absf(q[0]) in [0.0, 115.0] else c1)
	for q in [[-26, Vector3(-0.08, -0.13, 0.07)], [4, Vector3(-0.03, -0.12, 0.09)], [30, Vector3(0.09, -0.13, 0.07)]]:
		var a2: float = deg_to_rad(q[0])
		var c := Vector3(sin(a2) * 0.15, 0.455, cos(a2) * 0.175)
		K.part(h, K.loft([c, c + (q[1] as Vector3) * 0.4 + Vector3(0, 0.02, 0.035), c + q[1]], [0.07, 0.055, 0.005], 8, Vector3(0, 0, 1), 4), c2)
	return r

## 重锚：铜潜水盔的大块头，扛一只大铁锚
static func anchor() -> Node3D:
	var r := Node3D.new()
	var b := K.pivot(r, Vector3.ZERO, Vector3.ZERO, "body")
	var suit := K.mat(Color("5f82b0"))
	var brass := K.mat(Color("d99a45"), {"gloss": 0.55, "rim": 0.5, "rim_col": Color("fff0c8")})
	var brass2 := K.mat(Color("a86a2c"), {"gloss": 0.3})
	var iron := K.mat(Color("6d7591"), {"gloss": 0.4})
	var glass := K.mat(Color("7fe8ff"), {"emit": 0.75, "gloss": 0.8, "line": 0.5})
	_legs(b, suit, K.mat(Color("3a3550")), 0.17, 0.34, 0.12)
	K.part(b, K.rbox(Vector3(0.78, 0.56, 0.54), 0.20, 6), suit, Vector3(0, 0.60, 0))
	K.part(b, K.torus(0.33, 0.055, 30, 10), brass2, Vector3(0, 0.38, 0), Vector3.ZERO, Vector3(1.08, 1, 0.80))
	K.part(b, K.lathe([Vector2(0.0, 1.0), Vector2(0.26, 0.98), Vector2(0.42, 0.88), Vector2(0.46, 0.76), Vector2(0.40, 0.74), Vector2(0.0, 0.76)], 28, 2), brass, Vector3.ZERO, Vector3.ZERO, Vector3(1.0, 1.0, 0.82))
	for k in 6:
		var a: float = TAU * k / 6 + 0.5
		K.part(b, K.ell(Vector3(0.032, 0.025, 0.032)), brass2, Vector3(cos(a) * 0.37, 0.90, sin(a) * 0.30))
	var h := K.pivot(b, Vector3(0, 0.96, 0), Vector3.ZERO, "head")
	K.part(h, K.ell(Vector3(0.34, 0.33, 0.33), 26, 16), brass, Vector3(0, 0.25, 0))
	K.part(h, K.torus(0.185, 0.045, 28, 10), brass2, Vector3(0, 0.25, 0.285), Vector3(90, 0, 0))
	K.part(h, K.ell(Vector3(0.175, 0.175, 0.06)), glass, Vector3(0, 0.25, 0.285))
	for s in [-1.0, 1.0]:
		K.part(h, K.torus(0.095, 0.030, 20, 8), brass2, Vector3(0.315 * s, 0.26, 0.05), Vector3(0, 0, 90))
		K.part(h, K.ell(Vector3(0.03, 0.088, 0.088)), glass, Vector3(0.318 * s, 0.26, 0.05))
		K.part(h, K.loft([Vector3(-0.06 * s - 0.0, 0.33, 0.348), Vector3(-0.10 * s, 0.27, 0.352)], [0.012, 0.012], 6), K.mat(Color("1a1230"), {"line": 0.0}))
	K.part(h, K.torus(0.075, 0.020, 18, 8), brass2, Vector3(0, 0.60, 0), Vector3(90, 0, 0))
	K.part(h, K.loft([Vector3(-0.12, 0.10, -0.30), Vector3(-0.30, 0.10, -0.42), Vector3(-0.34, -0.10, -0.40), Vector3(-0.20, -0.24, -0.32)], [0.045, 0.045, 0.045, 0.045], 9), K.mat(Color("3a3550")))
	_arm(b, 1.0, Vector3(0.40, 0.74, 0), Vector3(0.12, -0.16, 0.04), Vector3(0.10, -0.26, 0.20), 0.13, suit, brass2, "armL")
	var ra := _arm(b, -1.0, Vector3(0.40, 0.74, 0), Vector3(0.14, -0.12, 0.08), Vector3(0.12, -0.12, 0.28), 0.13, suit, brass2, "armR")
	var w := K.pivot(ra, Vector3(-0.13, -0.10, 0.31), Vector3(12, 0, 14), "weapon")
	K.part(w, K.loft([Vector3(0, -0.36, 0), Vector3(0, 0.62, 0)], [0.050, 0.050], 10), iron)
	K.part(w, K.rbox(Vector3(0.46, 0.085, 0.085), 0.035), iron, Vector3(0, 0.44, 0))
	K.part(w, K.torus(0.095, 0.032, 22, 8), iron, Vector3(0, 0.74, 0), Vector3(90, 0, 0))
	K.part(w, K.loft([Vector3(-0.40, -0.02, 0), Vector3(-0.31, -0.28, 0), Vector3(0, -0.42, 0), Vector3(0.31, -0.28, 0), Vector3(0.40, -0.02, 0)], [0.030, 0.062, 0.075, 0.062, 0.030], 10, Vector3(0, 0, 1), 5), iron)
	for s in [-1.0, 1.0]:
		K.part(w, K.plate([Vector2(0, 0.17), Vector2(-0.12, -0.05), Vector2(0.0, 0.0), Vector2(0.12, -0.05)], 0.07, 0.02), iron, Vector3(0.40 * s, 0.03, 0), Vector3(0, 0, -18 * s))
	return r

## 星语：宽檐星帽的占星师
static func seer() -> Node3D:
	var r := Node3D.new()
	var b := K.pivot(r, Vector3.ZERO, Vector3.ZERO, "body")
	var robe := K.mat(Color("7a63e8"), {"rim": 0.5})
	var dark := K.mat(Color("5140c0"), {"rim": 0.5})
	var star := K.mat(Color("ffe28a"), {"emit": 0.5, "line": 0.6})
	var skin := K.mat(Color("f6d3bb"), {"shade": Color(0.86, 0.66, 0.74)})
	var hair := K.mat(Color("b9c8ff"), {"rim": 0.6})
	K.part(b, K.lathe([Vector2(0.0, 0.84), Vector2(0.15, 0.82), Vector2(0.17, 0.66), Vector2(0.20, 0.46), Vector2(0.31, 0.18), Vector2(0.40, 0.04), Vector2(0.36, 0.02), Vector2(0.0, 0.03)], 24, 3), robe)
	K.part(b, K.torus(0.385, 0.028, 34, 8), star, Vector3(0, 0.055, 0))
	for k in 7:
		var a: float = TAU * k / 7 + 0.3
		var rr: float = 0.30 if k % 2 == 0 else 0.255
		K.part(b, K.plate(K.star_poly(4, 0.045, 0.017), 0.02, 0.006), star, Vector3(sin(a) * (rr + 0.012), 0.18 if k % 2 == 0 else 0.31, cos(a) * (rr + 0.012)), Vector3(-20, rad_to_deg(a), 0))
	K.part(b, K.lathe([Vector2(0.10, 0.86), Vector2(0.28, 0.72), Vector2(0.33, 0.58), Vector2(0.29, 0.58), Vector2(0.10, 0.74)], 22, 2), dark)
	var h := K.pivot(b, Vector3(0, 0.80, 0), Vector3.ZERO, "head")
	K.part(h, K.rbox(Vector3(0.48, 0.45, 0.44), 0.205, 7), skin, Vector3(0, 0.24, 0))
	_eyes(h, 0.222, 0.19, 0.098, Color("3a2a8a"))
	K.part(h, K.cap(Vector3(0.48, 0.45, 0.44), 0.205, 0.026, 60, 104, 130), hair, Vector3(0, 0.24, 0))
	for s in [-1.0, 1.0]:
		K.part(h, K.loft([Vector3(0.20 * s, 0.26, 0.13), Vector3(0.27 * s, 0.10, 0.15), Vector3(0.24 * s, -0.10, 0.16), Vector3(0.27 * s, -0.24, 0.13)], [0.055, 0.060, 0.048, 0.006], 9), hair)
	# hat
	K.part(h, K.lathe([Vector2(0.27, 0.47), Vector2(0.52, 0.385), Vector2(0.55, 0.365), Vector2(0.52, 0.350), Vector2(0.24, 0.40)], 34, 2), dark)
	K.part(h, K.loft([Vector3(0, 0.40, 0), Vector3(0, 0.60, -0.01), Vector3(0.01, 0.82, -0.05), Vector3(0.05, 0.98, -0.17), Vector3(0.06, 1.00, -0.31)], [0.265, 0.20, 0.115, 0.055, 0.012], 22, Vector3(0, 0, 1), 5), robe)
	K.part(h, K.torus(0.255, 0.032, 30, 8), star, Vector3(0, 0.455, 0))
	K.part(h, K.plate(K.star_poly(5, 0.085, 0.038), 0.035, 0.012), star, Vector3(0, 0.50, 0.265), Vector3(-10, 0, 0))
	K.part(h, K.plate(K.star_poly(5, 0.055, 0.025), 0.03, 0.01), star, Vector3(0.065, 0.95, -0.34), Vector3(0, 30, 0))
	_arm(b, -1.0, Vector3(0.17, 0.70, 0), Vector3(0.11, -0.12, 0.04), Vector3(0.13, -0.16, 0.18), 0.068, robe, skin, "armR")
	var la := _arm(b, 1.0, Vector3(0.17, 0.70, 0), Vector3(0.12, -0.09, 0.10), Vector3(0.12, -0.02, 0.27), 0.068, robe, skin, "armL")
	var w := K.pivot(la, Vector3(0.12, 0.17, 0.32), Vector3.ZERO, "weapon")
	K.part(w, K.crystal(0.075, 0.15, 0.15, 6), K.mat(Color("a8f0ff"), {"emit": 1.1, "flat": true, "line": 0.7}))
	K.part(w, K.torus(0.15, 0.011, 30, 6), K.glow(Color("8fd8ff"), 1.8), Vector3.ZERO, Vector3(18, 0, 12))
	K.part(w, K.torus(0.19, 0.008, 30, 6), K.glow(Color("c9a8ff"), 1.8), Vector3.ZERO, Vector3(-60, 0, 25))
	return r

## 绯刃：长围巾的蒙面刺客
static func blade() -> Node3D:
	var r := Node3D.new()
	var b := K.pivot(r, Vector3.ZERO, Vector3.ZERO, "body")
	var red := K.mat(Color("d93452"))
	var dark := K.mat(Color("4c3d72"), {"rim": 0.45})
	var skin := K.mat(Color("f0c3a0"), {"shade": Color(0.86, 0.64, 0.7)})
	var steel := K.mat(Color("e8f0ff"), {"gloss": 0.9, "rim": 0.8, "emit": 0.12})
	_legs(b, dark, K.mat(Color("201a34")), 0.105, 0.36, 0.080)
	K.part(b, K.rbox(Vector3(0.40, 0.44, 0.28), 0.12, 6), red, Vector3(0, 0.56, 0))
	K.part(b, K.rbox(Vector3(0.42, 0.09, 0.30), 0.04), dark, Vector3(0, 0.40, 0))
	K.part(b, K.loft([Vector3(-0.19, 0.74, 0.13), Vector3(0.0, 0.58, 0.16), Vector3(0.18, 0.42, 0.13)], [Vector2(0.035, 0.018), Vector2(0.035, 0.018), Vector2(0.035, 0.018)], 8, Vector3(0, 0, 1)), dark)
	var h := K.pivot(b, Vector3(0, 0.80, 0), Vector3.ZERO, "head")
	K.part(h, K.rbox(Vector3(0.47, 0.44, 0.43), 0.20, 7), skin, Vector3(0, 0.23, 0))
	_eyes(h, 0.216, 0.235, 0.098, Color("c21f3e"))
	for s in [-1.0, 1.0]:
		K.part(h, K.loft([Vector3(0.045 * s, 0.295, 0.222), Vector3(0.155 * s, 0.335, 0.200)], [0.015, 0.010], 6), K.mat(Color("1d1630"), {"line": 0.0}))
	# mask and scarf
	K.part(h, K.rbox(Vector3(0.485, 0.20, 0.45), 0.098, 6), dark, Vector3(0, 0.085, 0.004))
	K.part(b, K.torus(0.185, 0.080, 26, 10), red, Vector3(0, 0.80, 0), Vector3(6, 0, 0), Vector3(1.05, 1.1, 0.95))
	var sc := K.pivot(b, Vector3(-0.08, 0.80, -0.18), Vector3.ZERO, "scarf")
	K.part(sc, K.loft([Vector3(0, 0, 0), Vector3(-0.14, 0.05, -0.24), Vector3(-0.10, 0.0, -0.52), Vector3(-0.28, 0.07, -0.80), Vector3(-0.24, 0.0, -1.02)], [Vector2(0.09, 0.030), Vector2(0.115, 0.026), Vector2(0.125, 0.024), Vector2(0.105, 0.020), Vector2(0.03, 0.010)], 10, Vector3.UP, 5), red)
	K.part(sc, K.loft([Vector3(0.06, -0.02, 0), Vector3(0.14, 0.0, -0.22), Vector3(0.07, -0.07, -0.46), Vector3(0.17, -0.02, -0.68)], [Vector2(0.07, 0.024), Vector2(0.090, 0.022), Vector2(0.085, 0.020), Vector2(0.02, 0.008)], 10, Vector3.UP, 5), K.mat(Color("b3243f")))
	# hair
	var hair := K.mat(Color("2a2144"), {"rim": 0.6, "rim_col": Color("ff8fa8")})
	K.part(h, K.cap(Vector3(0.47, 0.44, 0.43), 0.20, 0.026, 50, 92, 116), hair, Vector3(0, 0.23, 0))
	for q in [[-28, Vector3(-0.12, -0.15, 0.06), 0.075], [0, Vector3(-0.07, -0.15, 0.08), 0.070], [28, Vector3(0.12, -0.13, 0.06), 0.075], [120, Vector3(0.12, 0.03, -0.16), 0.085], [180, Vector3(0.0, 0.05, -0.22), 0.09], [-120, Vector3(-0.12, 0.03, -0.16), 0.085], [150, Vector3(0.07, -0.08, -0.18), 0.08], [-150, Vector3(-0.07, -0.08, -0.18), 0.08]]:
		var a: float = deg_to_rad(q[0])
		var c := Vector3(sin(a) * 0.15, 0.42, cos(a) * 0.15)
		var t: Vector3 = q[1]
		K.part(h, K.loft([c, c + t * 0.45 + Vector3(sin(a), 0.3, cos(a)) * 0.05, c + t], [float(q[2]), float(q[2]) * 0.7, 0.005], 8, Vector3(sin(a), 0.2, cos(a)), 4), hair)
	_arm(b, 1.0, Vector3(0.20, 0.71, 0), Vector3(0.11, -0.14, -0.04), Vector3(0.12, -0.24, 0.10), 0.072, dark, skin, "armL")
	var ra := _arm(b, -1.0, Vector3(0.20, 0.71, 0), Vector3(0.12, -0.10, 0.09), Vector3(0.12, -0.12, 0.26), 0.072, dark, skin, "armR")
	var w := K.pivot(ra, Vector3(-0.12, -0.11, 0.30), Vector3(62, -18, 0), "weapon")
	K.part(w, K.loft([Vector3(0, -0.14, 0), Vector3(0, 0.05, 0)], [0.028, 0.028], 8), dark)
	K.part(w, K.rbox(Vector3(0.15, 0.03, 0.07), 0.012), K.mat(Color("ffcf6a")), Vector3(0, 0.06, 0))
	K.part(w, K.loft([Vector3(0, 0.07, 0), Vector3(0, 0.40, 0.012), Vector3(0, 0.72, 0.055), Vector3(0, 0.90, 0.115)], [Vector2(0.012, 0.045), Vector2(0.012, 0.044), Vector2(0.010, 0.036), Vector2(0.002, 0.004)], 8, Vector3(0, 0, 1), 4), steel)
	return r

## 霜铠：冰甲骑士，水晶大锤
static func frost() -> Node3D:
	var r := Node3D.new()
	var b := K.pivot(r, Vector3.ZERO, Vector3.ZERO, "body")
	var armor := K.mat(Color("8fc4ee"), {"gloss": 0.5, "rim": 0.6})
	var plate := K.mat(Color("dff1ff"), {"gloss": 0.7, "rim": 0.5})
	var dark := K.mat(Color("41588f"))
	var ice := K.mat(Color("bff4ff"), {"emit": 0.45, "flat": true, "gloss": 0.8, "line_col": Color("1c3f7a")})
	_legs(b, dark, armor, 0.16, 0.34, 0.115)
	K.part(b, K.rbox(Vector3(0.70, 0.52, 0.50), 0.18, 6), armor, Vector3(0, 0.60, 0))
	K.part(b, K.plate([Vector2(0, -0.26), Vector2(0.22, -0.04), Vector2(0.24, 0.18), Vector2(0, 0.24), Vector2(-0.24, 0.18), Vector2(-0.22, -0.04)], 0.10, 0.035), plate, Vector3(0, 0.63, 0.235))
	K.part(b, K.crystal(0.055, 0.09, 0.09, 6), K.mat(Color("7fe8ff"), {"emit": 1.4, "flat": true}), Vector3(0, 0.66, 0.30))
	K.part(b, K.rbox(Vector3(0.72, 0.09, 0.52), 0.04), dark, Vector3(0, 0.39, 0))
	for s in [-1.0, 1.0]:
		K.part(b, K.ell(Vector3(0.20, 0.16, 0.20)), plate, Vector3(0.40 * s, 0.82, 0))
		K.part(b, K.crystal(0.075, 0.26, 0.06, 6), ice, Vector3(0.42 * s, 0.95, 0.03), Vector3(0, 0, -20 * s))
		K.part(b, K.crystal(0.055, 0.17, 0.06, 6), ice, Vector3(0.51 * s, 0.90, -0.06), Vector3(-12, 0, -42 * s))
	var h := K.pivot(b, Vector3(0, 0.90, 0), Vector3.ZERO, "head")
	K.part(h, K.rbox(Vector3(0.50, 0.48, 0.48), 0.19, 7), plate, Vector3(0, 0.23, 0))
	K.part(h, K.rbox(Vector3(0.40, 0.10, 0.10), 0.03), K.mat(Color("18224a"), {"line": 0.0}), Vector3(0, 0.235, 0.205))
	K.part(h, K.rbox(Vector3(0.07, 0.26, 0.08), 0.02), K.mat(Color("18224a"), {"line": 0.0}), Vector3(0, 0.14, 0.215))
	for s in [-1.0, 1.0]:
		K.part(h, K.ell(Vector3(0.050, 0.026, 0.012)), K.glow(Color("8ff0ff"), 2.4), Vector3(0.095 * s, 0.235, 0.258))
		K.part(h, K.loft([Vector3(0.22 * s, 0.34, 0.0), Vector3(0.36 * s, 0.42, -0.02), Vector3(0.40 * s, 0.60, -0.02)], [0.060, 0.048, 0.005], 8), ice)
	K.part(h, K.crystal(0.065, 0.30, 0.08, 6), ice, Vector3(0, 0.47, 0.02), Vector3(-14, 0, 0))
	_arm(b, 1.0, Vector3(0.40, 0.74, 0), Vector3(0.10, -0.17, 0.03), Vector3(0.08, -0.28, 0.18), 0.115, armor, dark, "armL")
	var ra := _arm(b, -1.0, Vector3(0.40, 0.74, 0), Vector3(0.12, -0.14, 0.08), Vector3(0.10, -0.15, 0.26), 0.115, armor, dark, "armR")
	var w := K.pivot(ra, Vector3(-0.11, -0.14, 0.30), Vector3(26, 0, 12), "weapon")
	K.part(w, K.loft([Vector3(0, -0.34, 0), Vector3(0, 0.55, 0)], [0.040, 0.040], 9), dark)
	K.part(w, K.crystal(0.20, 0.30, 0.22, 6), ice, Vector3(0, 0.72, 0))
	for k in 4:
		var a: float = TAU * k / 4 + 0.4
		K.part(w, K.crystal(0.075, 0.22, 0.05, 5), ice, Vector3(cos(a) * 0.15, 0.72, sin(a) * 0.15), Vector3(rad_to_deg(sin(a)) * 0.8, 0, -rad_to_deg(cos(a)) * 0.8))
	return r

## 圣光：光环祭司，法杖顶着一只小太阳
static func lumen() -> Node3D:
	var r := Node3D.new()
	var b := K.pivot(r, Vector3.ZERO, Vector3.ZERO, "body")
	var robe := K.mat(Color("f6f0e2"), {"shade": Color(0.72, 0.66, 0.86)})
	var gold := K.mat(Color("ffc04d"), {"gloss": 0.5})
	var skin := K.mat(Color("eebd98"), {"shade": Color(0.86, 0.64, 0.7)})
	var hair := K.mat(Color("ffe9b0"), {"rim": 0.5, "rim_col": Color("ffffff")})
	K.part(b, K.lathe([Vector2(0.0, 0.86), Vector2(0.16, 0.84), Vector2(0.19, 0.70), Vector2(0.20, 0.50), Vector2(0.27, 0.22), Vector2(0.35, 0.05), Vector2(0.32, 0.02), Vector2(0.0, 0.03)], 24, 3), robe)
	K.part(b, K.torus(0.335, 0.030, 32, 8), gold, Vector3(0, 0.065, 0))
	K.part(b, K.loft([Vector3(0, 0.80, 0.185), Vector3(0, 0.55, 0.215), Vector3(0, 0.30, 0.270), Vector3(0, 0.10, 0.345)], [Vector2(0.055, 0.014), Vector2(0.055, 0.014), Vector2(0.060, 0.014), Vector2(0.066, 0.014)], 8, Vector3(0, 0.2, 1)), gold)
	K.part(b, K.lathe([Vector2(0.09, 0.88), Vector2(0.26, 0.76), Vector2(0.31, 0.64), Vector2(0.27, 0.64), Vector2(0.09, 0.78)], 22, 2), gold)
	var h := K.pivot(b, Vector3(0, 0.84, 0), Vector3.ZERO, "head")
	K.part(h, K.rbox(Vector3(0.48, 0.46, 0.44), 0.205, 7), skin, Vector3(0, 0.24, 0))
	for s in [-1.0, 1.0]:
		K.part(h, K.loft([Vector3(0.055 * s, 0.215, 0.226), Vector3(0.10 * s, 0.195, 0.232), Vector3(0.145 * s, 0.215, 0.218)], [0.009, 0.012, 0.009], 7), K.mat(Color("5a3a22"), {"line": 0.0}))
	K.part(h, K.cap(Vector3(0.48, 0.46, 0.44), 0.205, 0.026, 50, 96, 124), hair, Vector3(0, 0.24, 0))
	for q in [[-26, Vector3(-0.10, -0.14, 0.06), 0.075], [6, Vector3(0.05, -0.14, 0.075), 0.075], [34, Vector3(0.09, -0.16, 0.05), 0.07], [82, Vector3(0.04, -0.27, 0.02), 0.06], [-82, Vector3(-0.04, -0.27, 0.02), 0.06]]:
		var a: float = deg_to_rad(q[0])
		var c := Vector3(sin(a) * 0.19, 0.43 if absf(q[0]) < 60 else 0.34, cos(a) * 0.17)
		var t: Vector3 = q[1]
		K.part(h, K.loft([c, c + t * 0.45 + Vector3(sin(a), 0.2, cos(a)) * 0.04, c + t], [float(q[2]), float(q[2]) * 0.75, 0.005], 8, Vector3(sin(a), 0.2, cos(a)), 4), hair)
	K.part(h, K.torus(0.25, 0.026, 40, 8), K.glow(Color("ffe08a"), 2.0), Vector3(0, 0.66, -0.03), Vector3(-10, 0, 0))
	_arm(b, 1.0, Vector3(0.18, 0.74, 0), Vector3(0.12, -0.10, 0.08), Vector3(0.12, -0.04, 0.22), 0.072, robe, skin, "armL")
	var ra := _arm(b, -1.0, Vector3(0.18, 0.74, 0), Vector3(0.12, -0.12, 0.08), Vector3(0.13, -0.14, 0.24), 0.072, robe, skin, "armR")
	var w := K.pivot(ra, Vector3(-0.14, -0.13, 0.27), Vector3(6, 0, 4), "weapon")
	K.part(w, K.loft([Vector3(0, -0.50, 0), Vector3(0, 0.62, 0)], [0.026, 0.026], 8), K.mat(Color("a8703a")))
	K.part(w, K.ell(Vector3(0.105, 0.105, 0.105)), K.glow(Color("ffe9a0"), 2.0), Vector3(0, 0.76, 0))
	K.part(w, K.torus(0.165, 0.024, 30, 8), gold, Vector3(0, 0.76, 0), Vector3(90, 0, 0))
	for k in 8:
		var a3: float = TAU * k / 8
		K.part(w, K.crystal(0.024, 0.085, 0.02, 4), gold, Vector3(cos(a3) * 0.21, 0.76 + sin(a3) * 0.21, 0), Vector3(0, 0, rad_to_deg(a3) - 90))
	return r
