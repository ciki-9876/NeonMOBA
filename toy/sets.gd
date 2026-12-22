extends RefCounted
## 外景和赛场：过场图用的场景（夜市烧烤、早点摊、校园、社团、舞台、天台、休息室）。
const K := preload("res://toy/kit.gd")
const S := preload("res://toy/stage.gd")
const Cafe := preload("res://toy/cafe.gd")
const Cast3 := preload("res://toy/cast.gd")

static func m(c: String, o := {}) -> ShaderMaterial:
	return K.mat(Color(c), {"rim": 0.2}.merged(o, true))

static func box(w: Node3D, s: Vector3, c, p: Vector3, rot := Vector3.ZERO, r := 0.04, o := {}) -> MeshInstance3D:
	return K.part(w, K.rbox(s, r, 3), c if c is Material else m(str(c), o), p, rot)

static func post(w: Node3D, a: Vector3, b: Vector3, r: float, c) -> void:
	K.part(w, K.loft([a, b], [r, r], 8, Vector3(0, 0, 1) if absf((b - a).normalized().y) > 0.7 else Vector3.UP, 1), c if c is Material else m(str(c)))

## a row of city blocks with lit windows; z is the depth of the row
static func skyline(w: Node3D, z: float, x0: float, x1: float, hmin: float, hmax: float, c: String, lit: Array, seed_: int, y0 := 0.0, dens := 1.0) -> void:
	var rg := RandomNumberGenerator.new()
	rg.seed = seed_
	var x: float = x0
	while x < x1:
		var bw: float = rg.randf_range(1.3, 2.3)
		var h: float = rg.randf_range(hmin, hmax)
		var col := Color(c).lerp(Color(c).lightened(0.12), rg.randf())
		K.part(w, K.rbox(Vector3(bw, h, 1.0), 0.06, 2), K.mat(col, {"line": 0.0, "rim": 0.0, "emit": 0.55}), Vector3(x + bw / 2, y0 + h / 2, z))
		if rg.randf() < 0.4:
			K.part(w, K.rbox(Vector3(bw * 0.4, 0.35, 0.6), 0.05, 2), K.mat(col, {"line": 0.0, "rim": 0.0, "emit": 0.55}), Vector3(x + bw / 2, y0 + h + 0.15, z))
		var nx: int = int(bw / 0.34)
		for iy in int(h / 0.42):
			for ix in nx:
				if rg.randf() < 0.42 * dens:
					var g := K.part(w, K.rbox(Vector3(0.16, 0.20, 0.02), 0.01, 1), K.glow(Color(str(lit[rg.randi() % lit.size()])), 1.05), Vector3(x + bw * (ix + 0.7) / (nx + 0.4), y0 + 0.3 + iy * 0.42, z + 0.51))
					g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		x += bw + rg.randf_range(0.04, 0.3)

static func stars(w: Node3D, z: float, n: int, sz: Vector2, y0: float, seed_ := 3) -> void:
	var rg := RandomNumberGenerator.new()
	rg.seed = seed_
	for i in n:
		var p := Vector3(rg.randf_range(-sz.x, sz.x), y0 + rg.randf_range(0, sz.y), z)
		var s: float = rg.randf_range(0.03, 0.09)
		if i % 7 == 0:
			K.part(w, K.plate(K.star_poly(4, s * 3.0, s * 0.8), 0.01, 0.002), K.glow(Color("fff4d0"), 1.2), p)
		else:
			K.part(w, K.ell(Vector3(s, s, 0.01), 8, 6), K.glow(Color("dfe4ff"), 1.1), p)

static func stool(w: Node3D, p: Vector3, c: String) -> void:
	K.part(w, K.rbox(Vector3(0.36, 0.07, 0.36), 0.03), m(c), p + Vector3(0, 0.40, 0))
	for x in [-1.0, 1.0]:
		for z in [-1.0, 1.0]:
			K.part(w, K.loft([p + Vector3(0.13 * x, 0.38, 0.13 * z), p + Vector3(0.18 * x, 0.0, 0.18 * z)], [0.032, 0.032], 6, Vector3(0, 0, 1), 1), m(c))

static func skewer(w: Node3D, p: Vector3, rot: Vector3, L := 0.42) -> void:
	var q := K.pivot(w, p, rot)
	K.part(q, K.loft([Vector3(-L * 0.62, 0, 0), Vector3(L * 0.5, 0, 0)], [0.008, 0.006], 5, Vector3.UP, 1), m("e8c890", {"line": 0.4}))
	for i in 4:
		K.part(q, K.rbox(Vector3(0.07, 0.055, 0.07), 0.02, 3), m(["b8502e", "d8703a", "7fbf5a", "b8502e"][i], {"line": 0.6}), Vector3(-0.08 + i * 0.075, 0, 0))

## toy people seen from behind (an audience); each holds a glow stick
static func crowd(w: Node3D, rows: int, per: int, p0: Vector3, sp: Vector2, sticks: Array, seed_: int, up := 0.0) -> void:
	var rg := RandomNumberGenerator.new()
	rg.seed = seed_
	var hc := ["2a2438", "3a2c30", "4a3428", "23202c", "5a4030"]
	var tc := ["4a4090", "5a4a9a", "3a4a86", "6a4a80", "44508c", "7a5a6a"]
	for r in rows:
		for i in per:
			var p := p0 + Vector3((i - (per - 1) / 2.0) * sp.x + rg.randf_range(-0.10, 0.10) + (sp.x * 0.5 if r % 2 == 1 else 0.0), rg.randf_range(-0.05, 0.05) - r * up, r * sp.y)
			K.part(w, K.rbox(Vector3(0.44, 0.6, 0.28), 0.12, 3), m(tc[rg.randi() % tc.size()], {"line": 0.8}), p + Vector3(0, 0.30, 0))
			K.part(w, K.ell(Vector3(0.19, 0.20, 0.19), 14, 10), m(hc[rg.randi() % hc.size()], {"line": 0.8}), p + Vector3(0, 0.76, 0))
			if rg.randf() < 0.62:
				var s: float = -1.0 if rg.randf() < 0.5 else 1.0
				var hnd := p + Vector3(0.30 * s, 0.98 + rg.randf_range(-0.12, 0.14), -0.05)
				K.part(w, K.loft([p + Vector3(0.20 * s, 0.50, 0), hnd], [0.055, 0.045], 7, Vector3(0, 0, 1), 1), m("e6b48c", {"line": 0.6}))
				K.part(w, K.loft([hnd + Vector3(0, 0.02, 0), hnd + Vector3(rg.randf_range(-0.10, 0.10), 0.34, 0)], [0.026, 0.026], 6, Vector3(0, 0, 1), 1), K.glow(Color(str(sticks[rg.randi() % sticks.size()])), 1.7))

static func beam(w: Node3D, a: Vector3, b: Vector3, r: float, c: String, al := 0.10) -> void:
	var d := b - a
	var q := K.pivot(w, a)
	q.look_at_from_position(a, b, Vector3(0, 0, 1) if absf(d.normalized().y) > 0.95 else Vector3.UP)
	var mi := K.part(q, K.lathe([Vector2(r * 0.12, 0), Vector2(r, d.length())], 24), K.add_glow(Color(Color(c), al), 1.0), Vector3.ZERO, Vector3(-90, 0, 0))
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

static func pc_desk(w: Node3D, p: Vector3, col: String, kind: int, on := true, back := false) -> void:
	box(w, Vector3(1.05, 0.70, 0.55), "37305a", p + Vector3(0, 0.35, 0))
	box(w, Vector3(1.05, 0.08, 0.60), col, p + Vector3(0, 0.72, 0))
	box(w, Vector3(0.80, 0.10, 0.03), K.glow(Color(col), 1.4), p + Vector3(0, 0.30, 0.285), Vector3.ZERO, 0.01)
	var q := K.pivot(w, p + Vector3(0, 0.76, -0.05), Vector3(0, 180 if back else 0, 0))
	box(q, Vector3(0.05, 0.16, 0.05), "2a2547", Vector3(0, 0.08, 0), Vector3.ZERO, 0.01)
	box(q, Vector3(0.74, 0.46, 0.06), "2a2547", Vector3(0, 0.38, 0), Vector3.ZERO, 0.025)
	Cafe.ui_screen(q, Vector2(0.67, 0.39), Vector3(0, 0.38, 0.034), kind, on)
	if back:
		K.part(q, K.plate(K.star_poly(4, 0.10, 0.035), 0.01, 0.003), K.glow(Color(col), 1.6), Vector3(0, 0.38, -0.036))

static func bbq(w: Node3D) -> void:
	box(w, Vector3(30, 0.1, 14), "5a4a6a", Vector3(0, -0.05, 2), Vector3.ZERO, 0.01, {"line": 0.0, "rim": 0.0})
	box(w, Vector3(60, 24, 0.1), K.glow(Color("26235c"), 1.0), Vector3(0, 8, -16), Vector3.ZERO, 0.01)
	skyline(w, -12, -17, 17, 3.0, 7.5, "2f2a6a", ["ffc86b", "ffe0a0", "7fd6ff", "ff8fc0"], 5)
	stars(w, -15.5, 40, Vector2(16, 5), 7.5)
	# the stall: canopy, counter, grill
	var st := K.pivot(w, Vector3(0.1, 0, -1.6))
	for x in [-1.9, 1.9]:
		post(st, Vector3(x, 0, -0.6), Vector3(x, 2.5, -0.6), 0.05, "d8d4ea")
		post(st, Vector3(x, 0, 0.7), Vector3(x, 2.2, 0.7), 0.05, "d8d4ea")
	for i in 9:
		box(st, Vector3(0.46, 0.06, 1.75), "e2483a" if i % 2 == 0 else "fff4e6", Vector3(-1.84 + i * 0.46, 2.38, 0.08), Vector3(12, 0, 0), 0.02)
		box(st, Vector3(0.46, 0.24, 0.05), "e2483a" if i % 2 == 0 else "fff4e6", Vector3(-1.84 + i * 0.46, 2.08, 0.95), Vector3.ZERO, 0.02)
	Cafe.text(st, "夜市小吃", 0.40, K.glow(Color("ffd36a"), 1.4), Vector3(0, 2.86, 0.70))
	box(st, Vector3(2.5, 0.72, 0.62), "8a94a8", Vector3(-0.3, 0.42, 0.35))
	box(st, Vector3(2.4, 0.06, 0.46), K.glow(Color("ff6a2a"), 1.7), Vector3(-0.3, 0.80, 0.35), Vector3.ZERO, 0.02)
	for i in 15:
		post(st, Vector3(-1.45 + i * 0.165, 0.85, 0.10), Vector3(-1.45 + i * 0.165, 0.85, 0.62), 0.010, "4a4560")
	for i in 9:
		skewer(st, Vector3(-1.32 + i * 0.255, 0.90, 0.40), Vector3(0, 84 + (i % 3) * 5, 0))
	for i in 4:
		K.part(st, K.ell(Vector3(0.14 + i * 0.05, 0.12 + i * 0.04, 0.12)), K.add_glow(Color(0.8, 0.75, 0.9, 0.05), 1.0), Vector3(-0.6 + i * 0.12, 1.15 + i * 0.32, 0.3))
	box(st, Vector3(0.9, 0.80, 0.62), "a8704f", Vector3(1.45, 0.40, 0.35))
	for i in 4:
		K.part(st, K.lathe([Vector2(0, 0.30), Vector2(0.03, 0.30), Vector2(0.035, 0.22), Vector2(0.06, 0.16), Vector2(0.06, 0), Vector2(0, 0)], 12), m(["c23a4a", "e8a24a", "5a9a5a", "c23a4a"][i]), Vector3(1.15 + i * 0.17, 0.80, 0.25))
	# the string of lanterns
	for i in 6:
		var x: float = [-4.6, -3.4, -2.3, 2.3, 3.4, 4.6][i]
		var y: float = 2.95 - 0.22 * absf(sin(i * 1.3))
		K.part(w, K.ell(Vector3(0.21, 0.23, 0.21)), m("f04a3a", {"emit": 0.7}), Vector3(x, y, 0.2))
		for q in [0.21, -0.21]:
			K.part(w, K.lathe([Vector2(0, 0.03), Vector2(0.10, 0.03), Vector2(0.10, -0.03), Vector2(0, -0.03)], 14), m("ffd36a"), Vector3(x, y + q, 0.2))
		post(w, Vector3(x, y + 0.24, 0.2), Vector3(x, 3.6, 0.2), 0.012, "3a2c5c")
	post(w, Vector3(-6, 3.55, 0.2), Vector3(6, 3.55, 0.2), 0.012, "3a2c5c")
	# two folding tables with food
	for q in [[-2.25, 0.9, "4aa8e8"], [2.35, 1.0, "4aa8e8"]]:
		var tp := Vector3(q[0], 0, q[1])
		box(w, Vector3(1.25, 0.06, 0.85), "f4f0ff", tp + Vector3(0, 0.66, 0))
		for x in [-1.0, 1.0]:
			post(w, tp + Vector3(0.5 * x, 0.64, 0.3), tp + Vector3(-0.4 * x, 0, 0.3), 0.025, "8a94a8")
		stool(w, tp + Vector3(-0.95, 0, 0.25), str(q[2]))
		stool(w, tp + Vector3(0.95, 0, 0.25), str(q[2]))
		K.part(w, K.lathe([Vector2(0, 0.03), Vector2(0.26, 0.05), Vector2(0.28, 0.04), Vector2(0.18, 0), Vector2(0, 0)], 22), m("dfe6f4"), tp + Vector3(-0.1, 0.70, 0.05))
		for i in 4:
			skewer(w, tp + Vector3(-0.1, 0.77 + i * 0.012, -0.03 + i * 0.05), Vector3(0, 18 - i * 9, 0), 0.40)
		Cafe.cola(w, tp + Vector3(0.40, 0.69, 0.12), Color("e2483a"))
		Cafe.cola(w, tp + Vector3(0.30, 0.69, -0.18), Color("37b6d8"))

static func breakfast(w: Node3D) -> void:
	box(w, Vector3(30, 0.1, 14), "c8a898", Vector3(0, -0.05, 2), Vector3.ZERO, 0.01, {"line": 0.0, "rim": 0.0})
	box(w, Vector3(60, 24, 0.1), K.glow(Color("ffc890"), 1.0), Vector3(0, 8, -16), Vector3.ZERO, 0.01)
	K.part(w, K.ell(Vector3(1.5, 1.5, 0.05)), K.glow(Color("fff0c0"), 1.3), Vector3(5.2, 4.6, -15.6))
	skyline(w, -12, -17, 17, 2.4, 5.6, "e8a08a", ["fff0c8", "ffe0b0"], 8, 0.0, 0.5)
	box(w, Vector3(8.4, 3.9, 0.3), "e8c8a0", Vector3(0, 1.95, -2.5), Vector3.ZERO, 0.03)
	for i in 14:
		box(w, Vector3(0.56, 0.07, 1.5), "e2483a" if i % 2 == 0 else "fff8ec", Vector3(-3.64 + i * 0.56, 2.62, -1.7), Vector3(18, 0, 0), 0.02)
		box(w, Vector3(0.56, 0.26, 0.06), "e2483a" if i % 2 == 0 else "fff8ec", Vector3(-3.64 + i * 0.56, 2.26, -0.98), Vector3.ZERO, 0.02)
	box(w, Vector3(2.7, 0.62, 0.10), "8a5842", Vector3(-1.5, 3.32, -2.28))
	Cafe.text(w, "包子豆浆", 0.44, m("ffe9b0", {"emit": 0.4, "line": 0.6}), Vector3(-1.5, 3.32, -2.20))
	box(w, Vector3(5.6, 0.86, 0.80), "f0e0c8", Vector3(-0.4, 0.43, -1.15))
	box(w, Vector3(5.8, 0.08, 0.95), "a8704f", Vector3(-0.4, 0.90, -1.15))
	for i in 5:
		box(w, Vector3(0.86, 0.50, 0.04), "e8c090", Vector3(-2.65 + i * 1.12, 0.42, -0.74), Vector3.ZERO, 0.02)
	for q in [[-2.2, 3], [-1.25, 2], [-0.3, 3]]:
		for k in int(q[1]):
			K.part(w, K.lathe([Vector2(0, 0.20), Vector2(0.38, 0.20), Vector2(0.41, 0.17), Vector2(0.41, 0.03), Vector2(0.38, 0), Vector2(0, 0)], 26), m("d8a868"), Vector3(float(q[0]), 0.95 + k * 0.20, -1.15))
			K.part(w, K.torus(0.40, 0.018, 28, 6), m("a87840"), Vector3(float(q[0]), 1.05 + k * 0.20, -1.15))
		var ty: float = 0.95 + int(q[1]) * 0.20
		for i in 6:
			var a: float = TAU * i / 6
			K.part(w, K.ell(Vector3(0.125, 0.10, 0.125)), m("fffaf0"), Vector3(float(q[0]) + cos(a) * 0.22, ty + 0.06, -1.15 + sin(a) * 0.22))
		K.part(w, K.ell(Vector3(0.13, 0.12, 0.13)), m("fffaf0"), Vector3(float(q[0]), ty + 0.09, -1.15))
		for i in 3:
			K.part(w, K.ell(Vector3(0.20 + i * 0.06, 0.14, 0.14)), K.add_glow(Color(1, 0.95, 0.85, 0.07), 1.0), Vector3(float(q[0]) + 0.08 * i, ty + 0.38 + i * 0.30, -1.1))
	K.part(w, K.lathe([Vector2(0, 0.62), Vector2(0.30, 0.60), Vector2(0.34, 0.54), Vector2(0.34, 0.04), Vector2(0.30, 0), Vector2(0, 0)], 26), m("c8d0e0", {"gloss": 0.6}), Vector3(0.75, 0.94, -1.2))
	for i in 5:
		K.part(w, K.lathe([Vector2(0, 0.20), Vector2(0.075, 0.20), Vector2(0.055, 0), Vector2(0, 0)], 14), m("fffaf0"), Vector3(1.30 + i * 0.19, 0.94, -1.0 + 0.10 * (i % 2)))
		K.part(w, K.lathe([Vector2(0.0755, 0.15), Vector2(0.066, 0.08)], 14), m("7fbf5a", {"line": 0.0}), Vector3(1.30 + i * 0.19, 0.94, -1.0 + 0.10 * (i % 2)))
	for i in 5:
		K.part(w, K.loft([Vector3(1.30 + i * 0.10, 1.02, -1.42), Vector3(1.42 + i * 0.10, 1.40, -1.46)], [0.04, 0.045], 8), m("e8a848"))
	for q in [[2.95, 0.4], [-3.3, 0.5]]:
		var tp := Vector3(q[0], 0, q[1])
		box(w, Vector3(1.05, 0.06, 0.8), "a8704f", tp + Vector3(0, 0.64, 0))
		post(w, tp + Vector3(0, 0.62, 0), tp, 0.06, "8a5842")
		stool(w, tp + Vector3(-0.8, 0, 0.3), "e8703f")
		stool(w, tp + Vector3(0.8, 0, 0.3), "e8703f")
		K.part(w, K.lathe([Vector2(0, 0.03), Vector2(0.20, 0.04), Vector2(0.21, 0.03), Vector2(0, 0)], 20), m("dfe6f4"), tp + Vector3(0.05, 0.67, 0))
		for i in 3:
			K.part(w, K.ell(Vector3(0.085, 0.07, 0.085)), m("fffaf0"), tp + Vector3(0.05 + cos(i * 2.1) * 0.09, 0.75, sin(i * 2.1) * 0.09))

static func club(w: Node3D) -> void:
	var fl := K.mat(Color("8f86b8"), {"line": 0.0, "rim": 0.0})
	for i in 10:
		for j in 6:
			K.part(w, K.rbox(Vector3(0.98, 0.06, 0.98), 0.02, 2), fl if (i + j) % 2 == 0 else K.mat(Color("7f76a8"), {"line": 0.0, "rim": 0.0}), Vector3(-4.5 + i, -0.03, -1.8 + j))
	box(w, Vector3(10.4, 3.4, 0.12), "a8b8dc", Vector3(0, 1.7, -2.4), Vector3.ZERO, 0.01, {"rim": 0.0})
	box(w, Vector3(10.4, 0.9, 0.08), "7f90c0", Vector3(0, 0.45, -2.32), Vector3.ZERO, 0.01, {"rim": 0.0})
	# whiteboard with a tactic drawn on it
	box(w, Vector3(3.0, 1.5, 0.08), "d8d4ea", Vector3(-1.9, 2.05, -2.28))
	box(w, Vector3(2.86, 1.36, 0.04), "fbfaff", Vector3(-1.9, 2.05, -2.22), Vector3.ZERO, 0.01)
	Cafe.text(w, "校际赛名单", 0.24, m("3a4a9a", {"line": 0.0}), Vector3(-2.45, 2.48, -2.19), Vector3.ZERO, 0.01)
	for i in 4:
		box(w, Vector3([1.1, 0.85, 1.0, 0.7][i], 0.05, 0.01), "5a6ac0", Vector3(-3.1 + float([1.1, 0.85, 1.0, 0.7][i]) / 2, 2.20 - i * 0.17, -2.19), Vector3.ZERO, 0.004, {"line": 0.0})
	K.part(w, K.torus(0.26, 0.022, 32, 6), m("e2483a", {"line": 0.0}), Vector3(-1.05, 1.95, -2.19), Vector3(90, 0, 0))
	for q in [Vector2(-1.35, 2.3), Vector2(-0.75, 2.25), Vector2(-1.3, 1.62)]:
		K.part(w, K.ell(Vector3(0.055, 0.055, 0.01)), m("2f7ac8", {"line": 0.0}), Vector3(q.x, q.y, -2.19))
		K.part(w, K.loft([Vector3(q.x, q.y, -2.19), Vector3(lerpf(q.x, -1.05, 0.6), lerpf(q.y, 1.95, 0.6), -2.19)], [0.014, 0.010], 5, Vector3(0, 0, 1), 1), m("2f7ac8", {"line": 0.0}))
	# pennant, posters, window
	box(w, Vector3(2.4, 0.5, 0.05), "e8703f", Vector3(1.35, 2.72, -2.27))
	Cafe.text(w, "电竞社", 0.36, m("fff4e6", {"line": 0.0}), Vector3(1.35, 2.72, -2.22), Vector3.ZERO, 0.02)
	Cafe.poster(w, Vector3(0.75, 1.86, -2.30), Color("7a4ad0"), Color("ffe3b0"), 4)
	Cafe.poster(w, Vector3(1.75, 1.90, -2.30), Color("2f8a9a"), Color("e8ffe0"), 6)
	box(w, Vector3(1.7, 1.7, 0.06), "f4f0ff", Vector3(3.6, 1.95, -2.30))
	for x in [-0.4, 0.4]:
		box(w, Vector3(0.72, 1.52, 0.04), K.glow(Color("bfe6ff"), 1.15), Vector3(3.6 + x, 1.95, -2.26), Vector3.ZERO, 0.01)
	# four machines on two long tables, chairs
	for i in 4:
		var x: float = -2.85 + i * 1.75
		box(w, Vector3(1.6, 0.08, 0.72), "e8e0f4", Vector3(x, 0.70, -1.35))
		for s in [-1.0, 1.0]:
			box(w, Vector3(0.07, 0.68, 0.6), "8a94a8", Vector3(x + 0.72 * s, 0.34, -1.35), Vector3.ZERO, 0.02)
		var q := K.pivot(w, Vector3(x, 0.74, -1.5))
		box(q, Vector3(0.05, 0.16, 0.05), "2a2547", Vector3(0, 0.08, 0), Vector3.ZERO, 0.01)
		box(q, Vector3(0.84, 0.52, 0.06), "2a2547", Vector3(0, 0.42, 0), Vector3.ZERO, 0.025)
		Cafe.ui_screen(q, Vector2(0.76, 0.44), Vector3(0, 0.42, 0.034), [0, 2, 0, 1][i])
		box(w, Vector3(0.50, 0.03, 0.17), "4a4078", Vector3(x, 0.76, -1.16), Vector3.ZERO, 0.01)
		Cafe.chair(w, Vector3(x + 0.1, 0, -0.45), 180 + [12, -8, 20, -14][i], Color(["2f8a9a", "e8703f", "7a4ad0", "2f8a9a"][i]))
	box(w, Vector3(0.62, 0.46, 0.46), "c89a68", Vector3(-4.0, 0.23, -1.4), Vector3(0, 16, 0))
	Cafe.cola(w, Vector3(-2.35, 0.74, -1.15), Color("37b6d8"))
	Cafe.noodles(w, Vector3(1.15, 0.74, -1.15))

static func campus_night(w: Node3D) -> void:
	box(w, Vector3(40, 0.1, 3.4), "4a4680", Vector3(0, -0.05, 1.8), Vector3.ZERO, 0.01, {"line": 0.0, "rim": 0.0})
	box(w, Vector3(40, 0.18, 2.6), "6a62a0", Vector3(0, 0.0, -1.2), Vector3.ZERO, 0.03, {"rim": 0.0})
	for i in 9:
		box(w, Vector3(0.9, 0.02, 0.10), "e8e4ff", Vector3(-8 + i * 2.0, 0.01, 2.2), Vector3.ZERO, 0.005, {"line": 0.0})
	box(w, Vector3(60, 24, 0.1), K.glow(Color("23255e"), 1.0), Vector3(0, 8, -16), Vector3.ZERO, 0.01)
	stars(w, -15.5, 90, Vector2(16, 8), 4.5)
	K.part(w, K.ell(Vector3(0.9, 0.9, 0.05)), K.glow(Color("fff0c8"), 1.2), Vector3(6.2, 7.0, -15.4))
	skyline(w, -9, -14, 14, 1.6, 3.4, "2c2a68", ["ffc86b", "ffe0a0"], 11, 0.0, 0.55)
	# the school building with its clock
	box(w, Vector3(5.4, 3.0, 1.2), "4a4a96", Vector3(-3.4, 1.5, -5.2))
	box(w, Vector3(1.3, 4.2, 1.3), "55549f", Vector3(-3.4, 2.1, -5.0))
	K.part(w, K.lathe([Vector2(0, 0.06), Vector2(0.42, 0.06), Vector2(0.42, 0), Vector2(0, 0)], 28), K.glow(Color("ffe9b0"), 1.2), Vector3(-3.4, 3.55, -4.34), Vector3(90, 0, 0))
	for h in [[0.26, 60.0], [0.34, -30.0]]:
		var q := K.pivot(w, Vector3(-3.4, 3.55, -4.25), Vector3(0, 0, h[1]))
		box(q, Vector3(0.05, float(h[0]), 0.02), "2a2547", Vector3(0, float(h[0]) / 2, 0), Vector3.ZERO, 0.01, {"line": 0.0})
	for x in [-5.6, -4.9, -1.9, -1.2]:
		for y in [0.8, 1.6, 2.4]:
			box(w, Vector3(0.42, 0.46, 0.03), K.glow(Color("ffd890") if (int(x * 10) + int(y * 10)) % 3 == 0 else Color("33337c"), 1.05), Vector3(x, y, -4.59), Vector3.ZERO, 0.01)
	for q in [[-7.4, 1.0], [0.4, 0.85], [6.3, 1.1]]:
		post(w, Vector3(q[0], 0, -3.4), Vector3(q[0], 1.0, -3.4), 0.10, "6a4a3a")
		for k in 3:
			K.part(w, K.ell(Vector3(0.78 - k * 0.16, 0.62, 0.7) * float(q[1])), m("2f6a6a"), Vector3(float(q[0]) + 0.1 * (k - 1), 1.5 + k * 0.55, -3.4))
	# street lamps
	for x in [-4.6, -0.6, 4.9]:
		post(w, Vector3(x, 0.05, -1.7), Vector3(x, 2.7, -1.7), 0.05, "37305a")
		K.part(w, K.loft([Vector3(x, 2.65, -1.7), Vector3(x + 0.15, 2.9, -1.6), Vector3(x + 0.5, 2.9, -1.4)], [0.05, 0.045, 0.04], 8, Vector3(0, 0, 1), 4), m("37305a"))
		K.part(w, K.ell(Vector3(0.18, 0.09, 0.14)), K.glow(Color("ffe2a0"), 2.0), Vector3(x + 0.55, 2.83, -1.38))
		beam(w, Vector3(x + 0.55, 2.80, -1.38), Vector3(x + 0.6, 0.1, -1.2), 1.0, "ffd890", 0.07)
		S.omni(w, Vector3(x + 0.55, 2.4, -1.0), Color("ffca80"), 2.0, 4.0)
	# the last bus
	var b := K.pivot(w, Vector3(1.75, 0, 0.35))
	b.scale = Vector3.ONE * 0.92
	box(b, Vector3(3.9, 1.45, 1.3), "ffb83a", Vector3(0, 1.0, 0), Vector3.ZERO, 0.22)
	box(b, Vector3(3.92, 0.18, 1.32), "e2703a", Vector3(0, 0.62, 0), Vector3.ZERO, 0.06)
	box(b, Vector3(3.6, 0.14, 1.1), "fff4e0", Vector3(0, 1.74, 0), Vector3.ZERO, 0.06)
	for i in 5:
		box(b, Vector3(0.52, 0.50, 0.04), K.glow(Color("ffeec0"), 1.15), Vector3(-1.50 + i * 0.64, 1.22, 0.655), Vector3.ZERO, 0.02)
	box(b, Vector3(0.50, 1.0, 0.04), K.glow(Color("bfe6ff"), 1.0), Vector3(1.62, 0.95, 0.655), Vector3.ZERO, 0.02)
	Cafe.text(b, "末班车", 0.22, K.glow(Color("ff5a4a"), 1.3), Vector3(-0.4, 1.60, 0.67), Vector3.ZERO, 0.01)
	for x in [-1.2, 1.15]:
		K.part(b, K.lathe([Vector2(0, 0.10), Vector2(0.26, 0.10), Vector2(0.32, 0.05), Vector2(0.32, -0.05), Vector2(0.26, -0.10), Vector2(0, -0.10)], 24), m("2a2547"), Vector3(x, 0.32, 0.62), Vector3(90, 0, 0))
		K.part(b, K.lathe([Vector2(0, 0.12), Vector2(0.13, 0.11), Vector2(0, 0.10)], 16), m("d8d4ea"), Vector3(x, 0.32, 0.62), Vector3(90, 0, 0))
	K.part(b, K.ell(Vector3(0.05, 0.10, 0.12)), K.glow(Color("fff4c8"), 2.2), Vector3(-1.96, 0.72, 0.4))
	beam(w, Vector3(-0.08, 0.66, 0.72), Vector3(-3.2, 0.25, 0.95), 0.7, "fff0c0", 0.10)
	# bus stop
	post(w, Vector3(-1.9, 0.05, -0.5), Vector3(-1.9, 1.9, -0.5), 0.045, "d8d4ea")
	K.part(w, K.lathe([Vector2(0, 0.04), Vector2(0.30, 0.04), Vector2(0.30, 0), Vector2(0, 0)], 24), m("4aa8e8", {"emit": 0.3}), Vector3(-1.9, 2.0, -0.48), Vector3(90, 0, 0))
	box(w, Vector3(1.4, 0.08, 0.4), "a8704f", Vector3(-3.1, 0.46, -0.5))
	for x in [-0.55, 0.55]:
		box(w, Vector3(0.08, 0.40, 0.34), "37305a", Vector3(-3.1 + x, 0.24, -0.5))

static func stage_set(w: Node3D, big: bool) -> void:
	var wall := "332a68" if big else "44508c"
	box(w, Vector3(26, 10, 0.2), wall, Vector3(0, 4, -5.2), Vector3.ZERO, 0.02, {"rim": 0.0, "line": 0.0})
	box(w, Vector3(26, 0.1, 14), "2a2456", Vector3(0, -0.6, 3), Vector3.ZERO, 0.01, {"rim": 0.0, "line": 0.0})
	box(w, Vector3(9.6, 0.62, 3.4), "4a3f9a" if big else "a8704f", Vector3(0, -0.31, -2.2))
	box(w, Vector3(9.6, 0.08, 0.06), K.glow(Color("ff9f43"), 1.7), Vector3(0, -0.12, -0.48), Vector3.ZERO, 0.02)
	if big:
		# a LED wall with the cup, side screens, truss with lamps
		box(w, Vector3(5.2, 2.7, 0.16), "1d1938", Vector3(0, 2.35, -4.0))
		box(w, Vector3(5.0, 2.5, 0.04), K.glow(Color("3a4ad8"), 1.0), Vector3(0, 2.35, -3.9), Vector3.ZERO, 0.01)
		for i in 9:
			box(w, Vector3(0.12, 3.4, 0.01), K.glow(Color("5a6af0"), 1.0), Vector3(-2.2 + i * 0.55, 2.35, -3.875), Vector3(0, 0, 24), 0.004)
		box(w, Vector3(5.2, 0.6, 0.2), "1d1938", Vector3(0, 3.98, -3.98), Vector3.ZERO, 0.02)
		box(w, Vector3(5.2, 0.6, 0.2), "1d1938", Vector3(0, 0.72, -3.98), Vector3.ZERO, 0.02)
		var P3 = load("res://toy/props.gd")
		var cup: Node3D = P3.make("cup", "ffc83a", "ff9f43")
		cup.position = Vector3(0, 2.62, -3.6)
		cup.scale = Vector3.ONE * 1.0
		w.add_child(cup)
		Cafe.text(w, "城市赛", 0.50, K.glow(Color("fff4d0"), 1.4), Vector3(0, 1.45, -3.78), Vector3.ZERO, 0.04)
		for s in [-1.0, 1.0]:
			box(w, Vector3(1.7, 2.3, 0.14), "1d1938", Vector3(3.85 * s, 2.25, -3.6), Vector3(0, -20 * s, 0))
			box(w, Vector3(1.56, 2.14, 0.05), K.glow(Color("2f9ad8") if s < 0 else Color("e8506a"), 1.0), Vector3(3.85 * s - 0.03 * s, 2.25, -3.52), Vector3(0, -20 * s, 0), 0.01)
			K.part(w, K.plate(K.star_poly(4 if s < 0 else 6, 0.55, 0.20 if s < 0 else 0.30), 0.04, 0.01), K.glow(Color("f6f2ff"), 1.2), Vector3(3.85 * s - 0.06 * s, 2.35, -3.44), Vector3(0, -20 * s, 0))
		for y in [4.35, 4.65]:
			post(w, Vector3(-5.6, y, -1.4), Vector3(5.6, y, -1.4), 0.04, "8a94c8")
		for i in 17:
			post(w, Vector3(-5.6 + i * 0.7, 4.35 if i % 2 == 0 else 4.65, -1.4), Vector3(-4.9 + i * 0.7, 4.65 if i % 2 == 0 else 4.35, -1.4), 0.025, "8a94c8")
		for i in 6:
			var x: float = -4.4 + i * 1.76
			var c: String = ["62d2ff", "ff6fb0", "ffd76a", "ffd76a", "ff6fb0", "62d2ff"][i]
			K.part(w, K.lathe([Vector2(0, 0.16), Vector2(0.10, 0.14), Vector2(0.15, -0.12), Vector2(0, -0.12)], 14), m("37305a"), Vector3(x, 4.18, -1.4))
			K.part(w, K.ell(Vector3(0.12, 0.04, 0.12)), K.glow(Color(c), 2.2), Vector3(x, 4.05, -1.4))
			beam(w, Vector3(x, 4.05, -1.4), Vector3(x * 0.55, 0.0, -2.2), 0.95, c, 0.10)
	else:
		# a school hall: curtains and a paper banner
		for i in 24:
			var x: float = -5.6 + i * 0.487
			if absf(x) > 3.6:
				K.part(w, K.loft([Vector3(x, 5.2, -3.8), Vector3(x, -0.1, -3.8)], [0.27, 0.29], 10, Vector3(0, 0, 1), 1), m("c23a5a" if i % 2 == 0 else "a82f4e", {"rim": 0.1}))
		box(w, Vector3(7.6, 3.9, 0.1), "5a6ab0", Vector3(0, 1.9, -3.98), Vector3.ZERO, 0.02, {"rim": 0.0})
		box(w, Vector3(6.4, 0.86, 0.06), "e2483a", Vector3(0, 3.20, -3.7), Vector3(0, 0, 0.6))
		Cafe.text(w, "校际赛 · 总决赛", 0.52, m("ffe9b0", {"line": 0.0, "emit": 0.5}), Vector3(0, 3.20, -3.64), Vector3(0, 0, 0.6), 0.03)
		box(w, Vector3(2.4, 1.36, 0.10), "f4f0ff", Vector3(0, 1.72, -3.7))
		var q := K.pivot(w, Vector3(0, 1.72, -3.62))
		Cafe.ui_screen(q, Vector2(2.2, 1.18), Vector3.ZERO, 0)
		for i in 26:
			var c2: String = ["ffd76a", "62d2ff", "ff6fb0", "6fe39a"][i % 4]
			var t: float = float(i) / 25.0
			K.part(w, K.plate([Vector2(-0.13, 0.12), Vector2(0, -0.16), Vector2(0.13, 0.12)], 0.02, 0.005), m(c2, {"line": 0.6}), Vector3(-5.0 + 10.0 * t, 4.35 - 0.55 * sin(t * PI * 3.0) * sin(t * PI * 3.0), -2.6))
		for x in [-2.6, 2.6]:
			beam(w, Vector3(x, 5.2, -0.6), Vector3(x * 0.8, 0, -2.0), 1.4, "fff0c8", 0.09)
	for i in 3:
		pc_desk(w, Vector3(-3.55 + i * 1.12, 0, -2.0 - 0.10 * i), "3fb8f0", 0, true, true)
		pc_desk(w, Vector3(3.55 - i * 1.12, 0, -2.0 - 0.10 * i), "ff6f7e", 0, true, true)

static func rooftop(w: Node3D) -> void:
	box(w, Vector3(60, 24, 0.1), K.glow(Color("33246e"), 1.0), Vector3(0, 10, -24), Vector3.ZERO, 0.01)
	for i in 14:
		var t: float = float(i) / 13.0
		box(w, Vector3(60, 5.6 - 5.4 * t, 0.02), K.glow(Color("33246e").lerp(Color("c85a86"), t * t), 1.0), Vector3(0, (5.6 - 5.4 * t) / 2 - 0.6, -23.9 + i * 0.025), Vector3.ZERO, 0.004)
	stars(w, -23.4, 110, Vector2(20, 9), 3.8)
	var P3 = load("res://toy/props.gd")
	var mo := K.pivot(w, Vector3(6.6, 7.4, -22.5), Vector3(0, 0, -25))
	K.part(mo, K.ell(Vector3(1.15, 1.15, 0.05), 28, 16), K.glow(Color("fff2c8"), 1.3))
	K.part(mo, K.ell(Vector3(0.98, 0.98, 0.05), 28, 16), K.glow(Color("33246e"), 1.0), Vector3(-0.46, 0.14, 0.08))
	skyline(w, -19, -20, 20, 2.0, 6.0, "3a2a7a", ["ffc86b", "7fd6ff", "ff8fc0"], 21, -3.0, 0.8)
	skyline(w, -14, -17, 17, 1.0, 4.2, "2a2166", ["ffc86b", "ffe0a0", "7fd6ff"], 23, -3.0)
	box(w, Vector3(14, 0.2, 7), "7a6ea8", Vector3(0, -0.1, 0.4), Vector3.ZERO, 0.02, {"rim": 0.0})
	for i in 7:
		box(w, Vector3(0.03, 0.01, 7), "675c96", Vector3(-6 + i * 2, 0.005, 0.4), Vector3.ZERO, 0.004, {"line": 0.0})
	box(w, Vector3(14, 0.34, 0.26), "8f84ba", Vector3(0, 0.17, -2.9))
	for i in 15:
		post(w, Vector3(-7 + i, 0.3, -2.9), Vector3(-7 + i, 1.15, -2.9), 0.030, "c3bbe8")
	for y in [0.72, 1.15]:
		post(w, Vector3(-7, y, -2.9), Vector3(7, y, -2.9), 0.034, "c3bbe8")
	# string lights, a bench with two colas, the air conditioner, a plant
	for i in 13:
		var t: float = float(i) / 12.0
		K.part(w, K.ell(Vector3(0.07, 0.085, 0.07)), K.glow(Color(["ffd76a", "ff9f43", "ffe9b0"][i % 3]), 1.8), Vector3(-5.5 + 11.0 * t, 3.0 - 0.75 * sin(t * PI), -1.9))
	for x in [-5.5, 5.5]:
		post(w, Vector3(x, 0, -1.9), Vector3(x, 3.05, -1.9), 0.05, "4a4078")
	box(w, Vector3(2.0, 0.10, 0.52), "c88a58", Vector3(-0.6, 0.50, -1.2))
	box(w, Vector3(2.0, 0.40, 0.08), "c88a58", Vector3(-0.6, 0.85, -1.46), Vector3(-8, 0, 0))
	for x in [-1.4, 0.2]:
		box(w, Vector3(0.10, 0.50, 0.46), "4a4078", Vector3(x, 0.25, -1.2))
	Cafe.cola(w, Vector3(-0.25, 0.55, -1.12), Color("e2483a"))
	Cafe.cola(w, Vector3(-0.08, 0.55, -1.16), Color("37b6d8"))
	box(w, Vector3(1.5, 1.05, 0.9), "c8c4e0", Vector3(-4.0, 0.53, -1.5))
	K.part(w, K.torus(0.36, 0.05, 28, 8), m("8f84ba"), Vector3(-4.0, 0.55, -1.03), Vector3(90, 0, 0))
	for k in 4:
		box(w, Vector3(0.62, 0.05, 0.03), "8f84ba", Vector3(-4.0, 0.55, -1.02), Vector3(0, 0, 45 * k), 0.01)
	K.part(w, K.lathe([Vector2(0, 0.42), Vector2(0.30, 0.42), Vector2(0.22, 0), Vector2(0, 0)], 18), m("d8703a"), Vector3(3.3, 0, -1.4))
	for i in 7:
		var a: float = TAU * i / 7
		K.part(w, K.loft([Vector3(3.3, 0.40, -1.4), Vector3(3.3 + cos(a) * 0.22, 0.85, -1.4 + sin(a) * 0.22), Vector3(3.3 + cos(a) * 0.48, 1.05, -1.4 + sin(a) * 0.48)], [Vector2(0.03, 0.02), Vector2(0.11, 0.025), Vector2(0.01, 0.01)], 7, Vector3.UP, 4), m("4a9a6a"))

static func lounge_tv(w: Node3D) -> void:
	box(w, Vector3(12, 5, 0.12), "4a3f7a", Vector3(0, 2.2, -2.4), Vector3.ZERO, 0.01, {"rim": 0.0})
	box(w, Vector3(12, 0.1, 6), "5a4668", Vector3(0, -0.05, 0.5), Vector3.ZERO, 0.01, {"rim": 0.0, "line": 0.0})
	box(w, Vector3(3.2, 0.52, 0.62), "8a5842", Vector3(0, 0.26, -1.95))
	for x in [-1.05, 0.0, 1.05]:
		box(w, Vector3(0.96, 0.36, 0.03), "a8704f", Vector3(x, 0.27, -1.63), Vector3.ZERO, 0.015)
	# the TV: a frame with a small stage behind it
	var fr := "1d1938"
	box(w, Vector3(2.92, 0.12, 0.16), fr, Vector3(0, 2.20, -1.9))
	box(w, Vector3(2.92, 0.14, 0.16), fr, Vector3(0, 0.66, -1.9))
	for s in [-1.0, 1.0]:
		box(w, Vector3(0.12, 1.64, 0.16), fr, Vector3(1.40 * s, 1.43, -1.9))
		box(w, Vector3(4.6, 5.0, 0.10), "4a3f7a", Vector3(3.72 * s, 2.4, -2.02), Vector3.ZERO, 0.01, {"rim": 0.0, "line": 0.0})
	box(w, Vector3(2.9, 3.0, 0.10), "4a3f7a", Vector3(0, 3.72, -2.02), Vector3.ZERO, 0.01, {"rim": 0.0, "line": 0.0})
	box(w, Vector3(2.9, 1.7, 0.02), K.glow(Color("2f56c8"), 1.05), Vector3(0, 1.43, -2.24), Vector3.ZERO, 0.004)
	for i in 5:
		K.part(w, K.plate([Vector2(-0.05, -0.9), Vector2(0.05, -0.9), Vector2(0.28, 0.9), Vector2(-0.28, 0.9)], 0.006, 0.001), K.glow(Color("4f7af0"), 1.05), Vector3(-1.0 + i * 0.5, 1.45, -2.22), Vector3(0, 0, 20 - i * 10))
	var z: Node3D = Cast3.make("zero", {"legs": false, "expr": "grin", "head_rot": Vector3(-6, 6, 4), "arms": [[Vector3(0.10, 0.10, 0.02), Vector3(-0.02, 0.36, 0.06)], [Vector3(-0.10, 0.10, 0.02), Vector3(0.02, 0.36, 0.06)]]})
	z.position = Vector3(0.0, 0.42, -2.0)
	z.scale = Vector3(1.0, 1.0, 0.45)
	w.add_child(z)
	var P3 = load("res://toy/props.gd")
	var cup: Node3D = P3.make("cup", "ffc83a", "ff9f43")
	cup.position = Vector3(0.52, 1.62, -1.96)
	cup.scale = Vector3(0.40, 0.40, 0.14)
	w.add_child(cup)
	var rg := RandomNumberGenerator.new()
	rg.seed = 4
	for i in 46:
		box(w, Vector3(0.045, 0.045, 0.006), K.glow(Color(["ffd76a", "ff6fb0", "62d2ff", "f6f2ff"][i % 4]), 1.15), Vector3(rg.randf_range(-1.3, 1.3), rg.randf_range(0.76, 2.10), -2.06), Vector3(0, 0, rg.randf_range(0, 90)), 0.004)
	box(w, Vector3(2.68, 0.20, 0.01), K.glow(Color("e8405a"), 1.1), Vector3(0, 0.84, -1.93), Vector3.ZERO, 0.004)
	Cafe.text(w, "总决赛 · 冠军", 0.15, K.glow(Color("ffffff"), 1.3), Vector3(0, 0.84, -1.92), Vector3.ZERO, 0.004)
	# the low table: noodles, phone, wrist brace
	box(w, Vector3(2.6, 0.09, 0.9), "a8704f", Vector3(0.1, 0.40, 0.35))
	for x in [-1.05, 1.25]:
		box(w, Vector3(0.10, 0.38, 0.7), "8a5842", Vector3(x, 0.19, 0.35))
	var nd := K.pivot(w, Vector3(-0.55, 0.44, 0.35))
	nd.scale = Vector3.ONE * 1.9
	Cafe.noodles(nd, Vector3.ZERO)
	var ph := K.pivot(w, Vector3(0.45, 0.47, 0.42), Vector3(-72, 14, 0))
	box(ph, Vector3(0.22, 0.42, 0.03), "2a2547", Vector3.ZERO, Vector3.ZERO, 0.014)
	box(ph, Vector3(0.19, 0.37, 0.01), K.glow(Color("bfe6ff"), 1.2), Vector3(0, 0, 0.016), Vector3.ZERO, 0.004)
	for q in [[-3.1, 0.0], [3.2, 0.15]]:
		var c := K.pivot(w, Vector3(q[0], 0, q[1]), Vector3(0, -28 if float(q[0]) > 0 else 28, 0))
		box(c, Vector3(1.4, 0.44, 1.0), "7a5aa8", Vector3(0, 0.24, 0), Vector3.ZERO, 0.12)
		box(c, Vector3(1.4, 0.8, 0.30), "7a5aa8", Vector3(0, 0.62, -0.42), Vector3.ZERO, 0.12)
