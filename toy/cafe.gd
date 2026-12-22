extends RefCounted
## 星火网咖：一套可以反复取景的 3D 场景。
const K := preload("res://toy/kit.gd")
const P := preload("res://toy/people.gd")
const St := preload("res://toy/stage.gd")
const FONT := "res://art/fonts/RHRounded-Heavy-subset.ttf"

static func text(parent: Node3D, t: String, size: float, m: Material, pos: Vector3, rot := Vector3.ZERO, depth := 0.03) -> MeshInstance3D:
	var tm := TextMesh.new()
	tm.font = load(FONT)
	tm.text = t
	tm.font_size = 64
	tm.pixel_size = size / 64.0
	tm.depth = depth
	return K.part(parent, tm, m, pos, rot)

static func screen(parent: Node3D, tex: Texture2D, size: Vector2, pos: Vector3, e := 1.25, col := Color.WHITE) -> MeshInstance3D:
	var q := QuadMesh.new()
	q.size = size
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(col.r * e, col.g * e, col.b * e)
	if tex != null:
		m.albedo_texture = tex
	var mi := K.part(parent, q, m, pos)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi

## a lit screen with a little picture made of blocks: game view (0), chat (1), table (2), desktop (3)
static func ui_screen(parent: Node3D, size: Vector2, pos: Vector3, kind := 0, on := true) -> void:
	var q := K.pivot(parent, pos)
	if not on:
		K.part(q, K.rbox(Vector3(size.x, size.y, 0.006), 0.002, 1), K.mat(Color("1d1938"), {"line": 0.0, "gloss": 0.5}))
		return
	var bg: Color = [Color("2f6f8f"), Color("3a3a86"), Color("2f4a9a"), Color("3f6ad8")][kind % 4]
	K.part(q, K.rbox(Vector3(size.x, size.y, 0.006), 0.002, 1), K.glow(bg, 1.0))
	var put := func(x: float, y: float, w: float, h: float, c: String) -> void:
		K.part(q, K.rbox(Vector3(w * size.x, h * size.y, 0.006), 0.002, 1), K.glow(Color(c), 1.05), Vector3((x - 0.5) * size.x, (0.5 - y) * size.y, 0.004))
	match kind % 4:
		0:
			put.call(0.5, 0.5, 0.96, 0.92, "58a88c")
			put.call(0.5, 0.45, 0.26, 0.40, "86d0a0")
			for d in [[0.20, 0.30, "4a6a86"], [0.80, 0.30, "4a6a86"], [0.20, 0.72, "4a6a86"], [0.80, 0.70, "4a6a86"], [0.36, 0.55, "62d2ff"], [0.44, 0.40, "62d2ff"], [0.62, 0.48, "ff6f7e"], [0.68, 0.62, "ff6f7e"]]:
				put.call(d[0], d[1], 0.07, 0.12, d[2])
			put.call(0.5, 0.93, 0.40, 0.09, "231c4a")
		1:
			for i in 4:
				put.call(0.30 if i % 2 == 0 else 0.68, 0.18 + i * 0.21, 0.44, 0.13, "f6f2ff" if i % 2 == 0 else "ff9f43")
		2:
			put.call(0.5, 0.12, 0.92, 0.12, "ff9f43")
			for i in 5:
				put.call(0.40, 0.30 + i * 0.14, 0.66, 0.07, "dfe6ff")
				put.call(0.86, 0.30 + i * 0.14, 0.12, 0.07, "ffd76a" if i == 0 else "8fa8ff")
		3:
			for i in 8:
				put.call(0.10 + (i / 4) * 0.13, 0.16 + (i % 4) * 0.20, 0.08, 0.13, ["ff6f7e", "4aa8ff", "6fe39a", "ffd76a", "c77bff", "ff9f43", "62d2ff", "f6f2ff"][i])
			put.call(0.5, 0.95, 1.0, 0.09, "231c4a")
			K.part(q, K.plate(K.star_poly(4, 0.24 * size.y, 0.08 * size.y), 0.004, 0.001), K.glow(Color("ffb45a"), 1.2), Vector3(size.x * 0.14, size.y * 0.03, 0.006))

## o: {"night": bool (only the monitor on), "shots": Texture2D, "tv": Texture2D}
static func room(w: Node3D, o := {}) -> Dictionary:
	var rg := RandomNumberGenerator.new()
	rg.seed = 21
	var out := {}
	var wall := K.mat(Color("7a62a8"), {"line": 0.0, "rim": 0.0})
	var wall2 := K.mat(Color("5d4a8c"), {"line": 0.5, "rim": 0.0})
	var wood := K.mat(Color("a8704f"), {"rim": 0.15})
	var wood2 := K.mat(Color("8a5842"), {"rim": 0.15})
	var dark := K.mat(Color("37305a"), {"rim": 0.3})
	var black := K.mat(Color("2a2547"), {"rim": 0.45, "gloss": 0.2})
	# floor planks
	for i in 24:
		var c := Color("8c6272").lerp(Color("74506a"), rg.randf())
		K.part(w, K.rbox(Vector3(0.335, 0.08, 6.2), 0.012, 2), K.mat(c, {"line": 0.0, "rim": 0.0}), Vector3(-4.0 + i * 0.342, -0.04, 0.6))
	# back wall with a wainscot and some bricks showing
	K.part(w, K.rbox(Vector3(8.0, 3.2, 0.12), 0.01, 1), wall, Vector3(0.3, 1.6, -2.32))
	K.part(w, K.rbox(Vector3(8.0, 0.62, 0.06), 0.01, 1), wall2, Vector3(0.3, 0.31, -2.24))
	K.part(w, K.rbox(Vector3(8.0, 0.05, 0.10), 0.015, 2), wall2, Vector3(0.3, 0.64, -2.22))
	for i in 46:
		var bx: float = snappedf(rg.randf_range(-3.2, 3.9), 0.30)
		var row: int = rg.randi_range(0, 15)
		var by: float = 0.86 + row * 0.115
		K.part(w, K.rbox(Vector3(0.27, 0.095, 0.03), 0.012, 2), K.mat(Color("8f74b8").lerp(Color("6d569e"), rg.randf()), {"line": 0.35, "rim": 0.0}), Vector3(bx + (0.15 if row % 2 == 1 else 0.0), by, -2.255))
	# left wall with a window
	var lx := -3.36
	K.part(w, K.rbox(Vector3(0.12, 0.95, 6.0), 0.01, 1), wall2, Vector3(lx, 0.475, 0.6))
	K.part(w, K.rbox(Vector3(0.12, 0.7, 6.0), 0.01, 1), wall, Vector3(lx, 2.85, 0.6))
	K.part(w, K.rbox(Vector3(0.12, 1.6, 0.55), 0.01, 1), wall, Vector3(lx, 1.73, -2.05))
	K.part(w, K.rbox(Vector3(0.12, 1.6, 3.0), 0.01, 1), wall, Vector3(lx, 1.73, 2.0))
	var fr := K.mat(Color("cbb9f2"), {"line": 0.7, "rim": 0.0})
	for y in [0.96, 2.50]:
		K.part(w, K.rbox(Vector3(0.18, 0.07, 2.35), 0.02, 2), fr, Vector3(lx, y, -0.65))
	for z in [-1.78, -0.65, 0.48]:
		K.part(w, K.rbox(Vector3(0.16, 1.55, 0.07), 0.02, 2), fr, Vector3(lx, 1.73, z))
	# the city outside
	var dimc: float = 0.55 if o.get("night", false) else 1.0
	for q in [[Color("3a3a9a"), 5.2, 9.0], [Color("2c2f86"), 9.5, 9.0]]:
		var sky := K.part(w, K.rbox(Vector3(46.0, float(q[2]), 0.1), 0.01, 1), K.glow((q[0] as Color) * dimc, 0.9), Vector3(-18.0, float(q[1]) - 2.0, -20.0 - float(q[1]) * 0.02), Vector3(0, 38, 0))
		sky.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for i in 30:
		var k: float = float(i) / 29.0
		var bp := Vector3(lerpf(-9.5, -15.0, rg.randf()), 0, lerpf(-19.0, 1.0, k))
		var bh: float = rg.randf_range(1.8, 5.6)
		K.part(w, K.rbox(Vector3(1.1, bh, 0.9), 0.02, 1), K.glow(Color("1b1d58").lerp(Color("26256c"), rg.randf()) * dimc, 0.95), Vector3(bp.x, bh / 2.0 - 1.0, bp.z))
		for m2 in int(bh * 7):
			var c3: Color = [Color("ffc86b"), Color("7fd6ff"), Color("ff8fc0")][rg.randi() % 3]
			K.part(w, K.rbox(Vector3(0.10, 0.10, 0.03), 0.005, 1), K.glow(c3, 1.25 * dimc), Vector3(bp.x + rg.randf_range(-0.45, 0.45), rg.randf_range(-0.6, bh - 1.2), bp.z + 0.46))
			K.part(w, K.rbox(Vector3(0.03, 0.10, 0.10), 0.005, 1), K.glow(c3, 1.25 * dimc), Vector3(bp.x + 0.56, rg.randf_range(-0.6, bh - 1.2), bp.z + rg.randf_range(-0.36, 0.36)))
	# the long desk with four machines
	K.part(w, K.rbox(Vector3(4.75, 0.08, 0.78), 0.03), wood, Vector3(-0.80, 0.68, -1.80))
	K.part(w, K.rbox(Vector3(4.6, 0.10, 0.05), 0.02), wood2, Vector3(-0.80, 0.60, -1.45))
	for x in [-3.05, -1.55, -0.05, 1.45]:
		K.part(w, K.rbox(Vector3(0.09, 0.66, 0.66), 0.02), wood2, Vector3(x, 0.33, -1.82))
	for i in 4:
		var x: float = -2.50 + i * 1.15
		var mo := K.pivot(w, Vector3(x, 0.72, -1.95), Vector3(-3, [8.0, 3.0, -3.0, -8.0][i], 0))
		K.part(mo, K.rbox(Vector3(0.30, 0.02, 0.18), 0.009), black, Vector3(0, 0.01, 0.0))
		K.part(mo, K.rbox(Vector3(0.05, 0.18, 0.04), 0.015), black, Vector3(0, 0.10, -0.03))
		K.part(mo, K.rbox(Vector3(0.90, 0.54, 0.05), 0.022), black, Vector3(0, 0.42, 0.0))
		ui_screen(mo, Vector2(0.84, 0.48), Vector3(0, 0.42, 0.027), i, not o.get("night", false) or (i == 2 and not o.get("dead", false)))
		K.part(w, K.rbox(Vector3(0.52, 0.025, 0.17), 0.010), black, Vector3(x, 0.735, -1.60))
		for r in 3:
			for c in 11:
				K.part(w, K.rbox(Vector3(0.034, 0.014, 0.034), 0.006, 2), K.glow(Color.from_hsv(fmod(0.50 + c * 0.035 + i * 0.08, 1.0), 0.55, 1.0), 1.0) if not o.get("night", false) else K.mat(Color("6d63a0"), {"line": 0.0}), Vector3(x - 0.215 + c * 0.043, 0.752, -1.643 + r * 0.043))
		K.part(w, K.ell(Vector3(0.035, 0.022, 0.055)), K.mat(Color("ece6ff"), {"line": 0.6}), Vector3(x + 0.37, 0.742, -1.60))
		# tower under the desk
		var tw := K.pivot(w, Vector3(x + 0.36, 0.0, -1.86))
		K.part(tw, K.rbox(Vector3(0.24, 0.50, 0.46), 0.025), black, Vector3(0, 0.27, 0))
		if not o.get("night", false) or (i == 2 and not o.get("dead", false)):
			for k in 2:
				K.part(tw, K.torus(0.075, 0.010, 24, 6), K.glow(Color.from_hsv(fmod(0.52 + 0.13 * i + 0.1 * k, 1.0), 0.6, 1.0), 1.7), Vector3(0, 0.18 + 0.19 * k, 0.236), Vector3(90, 0, 0))
	# things on the desk
	cola(w, Vector3(-1.92, 0.72, -1.55), Color("e2483a"))
	cola(w, Vector3(0.36, 0.72, -1.52), Color("37b6d8"))
	noodles(w, Vector3(-0.82, 0.72, -1.52))
	# neon sign
	var on: float = 1.0 if not o.get("night", false) else 0.0
	var nc := Color("ff8a3c") if on > 0.5 else Color("5a3a4a")
	var menu: bool = bool(o.get("menu", false))       # the main menu keeps the wall behind its title empty
	var sg := K.pivot(w, Vector3(-0.78 if not menu else 0.98, 2.18, -2.20))
	text(sg, "星火网咖", 0.46, K.glow(nc.lerp(Color.WHITE, 0.12), 1.9 if on > 0.5 else 0.8), Vector3(0.12, 0, 0.05), Vector3.ZERO, 0.03)
	K.part(sg, K.rbox(Vector3(2.75, 0.74, 0.04), 0.02), K.mat(Color("3a2c5c"), {"line": 0.7, "rim": 0.0}), Vector3(-0.02, 0, 0.0))
	var pts := []
	for q in K.star_poly(4, 0.21, 0.065):
		pts.append(Vector3(q.x, q.y, 0))
	for i in pts.size():
		K.part(sg, K.loft([pts[i], pts[(i + 1) % pts.size()]], [0.014, 0.014], 6, Vector3(0, 0, 1), 1), K.glow(Color("ffd36a") if on > 0.5 else Color("5a4a4a"), 1.8 if on > 0.5 else 0.8), Vector3(-1.13, 0.0, 0.06))
	K.part(sg, K.rbox(Vector3(2.45, 0.022, 0.022), 0.010), K.glow(Color("ff5f8f") if on > 0.5 else Color("4a2f4a"), 1.8 if on > 0.5 else 0.8), Vector3(0, -0.31, 0.05))
	# posters
	poster(w, Vector3(-2.88, 1.92, -2.24), Color("2f63d8"), Color("dfe9ff"), 4)
	if not menu:
		poster(w, Vector3(0.98, 2.02, -2.24), Color("c23a6a"), Color("ffe3b0"), 6)
	# TV
	var tv := K.pivot(w, Vector3(2.02, 2.18, -2.02), Vector3(10, -14, 0))
	tv.visible = not menu
	K.part(tv, K.rbox(Vector3(1.02, 0.62, 0.09), 0.03), black)
	ui_screen(tv, Vector2(0.94, 0.54), Vector3(0, 0, 0.047), 0, on > 0.5)
	K.part(tv, K.rbox(Vector3(0.06, 0.5, 0.06), 0.01), black, Vector3(0, 0.4, -0.05))
	# counter, till, fridge, shelf
	K.part(w, K.rbox(Vector3(1.75, 0.76, 0.62), 0.05), wood2, Vector3(2.72, 0.38, 0.05))
	for i in 5:
		K.part(w, K.rbox(Vector3(0.30, 0.56, 0.03), 0.012), wood, Vector3(2.06 + i * 0.335, 0.38, 0.36))
	K.part(w, K.rbox(Vector3(1.92, 0.07, 0.78), 0.03), K.mat(Color("d8a273"), {"rim": 0.2}), Vector3(2.70, 0.79, 0.05))
	var till := K.pivot(w, Vector3(3.22, 0.825, 0.0), Vector3(0, -18, 0))
	K.part(till, K.rbox(Vector3(0.40, 0.14, 0.34), 0.03), dark, Vector3(0, 0.07, 0))
	K.part(till, K.rbox(Vector3(0.34, 0.24, 0.05), 0.02), black, Vector3(0, 0.25, -0.06), Vector3(-12, 180, 0))
	jar(w, Vector3(2.06, 0.825, 0.20))
	cola(w, Vector3(2.82, 0.825, 0.24), Color("e2483a"))
	var book := K.pivot(w, Vector3(2.46, 0.83, 0.12), Vector3(0, 12, 0))
	K.part(book, K.rbox(Vector3(0.34, 0.020, 0.24), 0.008), K.mat(Color("fff6df"), {"line": 0.8}))
	K.part(book, K.rbox(Vector3(0.012, 0.024, 0.24), 0.004), K.mat(Color("c9a86a"), {"line": 0.0}))
	K.part(w, K.rbox(Vector3(0.92, 1.92, 0.62), 0.05), K.mat(Color("c23a4a"), {"rim": 0.3}), Vector3(3.42, 0.96, -1.82))
	K.part(w, K.rbox(Vector3(0.76, 1.42, 0.03), 0.015), K.glow(Color("bfeaff") if on > 0.5 else Color("4a6a9a"), 1.05 if on > 0.5 else 0.6), Vector3(3.42, 1.02, -1.515))
	for r in 4:
		K.part(w, K.rbox(Vector3(0.74, 0.02, 0.06), 0.006, 2), K.mat(Color("8fb8d8"), {"line": 0.0}), Vector3(3.42, 0.42 + r * 0.345, -1.485))
		for c in 5:
			K.part(w, K.lathe([Vector2(0, 0.215), Vector2(0.022, 0.215), Vector2(0.024, 0.165), Vector2(0.048, 0.125), Vector2(0.048, 0.0), Vector2(0, 0)], 10), K.mat([Color("ff7a4a"), Color("ffd24a"), Color("5ad08a"), Color("d85ab0"), Color("5a8aff")][(c + r * 2) % 5], {"line": 0.5, "emit": 0.18 * on}), Vector3(3.14 + c * 0.14, 0.43 + r * 0.345, -1.47))
	# pendant lamp over the counter
	var lp := K.pivot(w, Vector3(2.55, 2.12, 0.10))
	K.part(lp, K.loft([Vector3(0, 0.12, 0), Vector3(0, 1.2, 0)], [0.010, 0.010], 6, Vector3(0, 0, 1), 1), dark)
	K.part(lp, K.lathe([Vector2(0.04, 0.16), Vector2(0.09, 0.10), Vector2(0.26, -0.06), Vector2(0.25, -0.075), Vector2(0.05, 0.05)], 24), K.mat(Color("e8a24a"), {"rim": 0.2}))
	if on > 0.5:
		K.part(lp, K.ell(Vector3(0.065, 0.065, 0.065)), K.glow(Color("ffe2a8"), 2.2), Vector3(0, -0.03, 0))
		var cone := K.part(lp, K.lathe([Vector2(0.22, -0.08), Vector2(0.85, -1.30)], 32), K.add_glow(Color(1.0, 0.78, 0.42, 0.055), 1.0))
		cone.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return out

static func cola(w: Node3D, p: Vector3, c: Color) -> void:
	K.part(w, K.lathe([Vector2(0, 0.155), Vector2(0.034, 0.155), Vector2(0.044, 0.140), Vector2(0.044, 0.014), Vector2(0.036, 0.0), Vector2(0, 0)], 14), K.mat(c, {"gloss": 0.4}), p)
	K.part(w, K.lathe([Vector2(0.0452, 0.095), Vector2(0.0452, 0.055)], 14), K.mat(Color("fff4e6"), {"line": 0.0}), p)

static func noodles(w: Node3D, p: Vector3) -> void:
	K.part(w, K.lathe([Vector2(0, 0.10), Vector2(0.080, 0.105), Vector2(0.088, 0.125), Vector2(0.084, 0.125), Vector2(0.060, 0.0), Vector2(0, 0)], 18), K.mat(Color("f4ede0")), p)
	K.part(w, K.lathe([Vector2(0.0835, 0.098), Vector2(0.071, 0.045)], 18), K.mat(Color("e2572e"), {"line": 0.0}), p)
	for s in [-1.0, 1.0]:
		K.part(w, K.loft([p + Vector3(0.02 * s, 0.10, 0), p + Vector3(0.05 * s + 0.05, 0.26, -0.03)], [0.006, 0.006], 5, Vector3.UP, 1), K.mat(Color("e8c890"), {"line": 0.5}))

static func jar(w: Node3D, p: Vector3) -> void:
	K.part(w, K.lathe([Vector2(0, 0.20), Vector2(0.075, 0.20), Vector2(0.075, 0.17), Vector2(0.092, 0.15), Vector2(0.092, 0.0), Vector2(0, 0)], 16), K.mat(Color("bfe6f5"), {"gloss": 0.5}), p)
	for i in 6:
		var a: float = TAU * i / 6.0
		K.part(w, K.ell(Vector3(0.026, 0.026, 0.026)), K.mat([Color("ff6b8a"), Color("ffd24a"), Color("6fe0a0")][i % 3], {"line": 0.4}), p + Vector3(cos(a) * 0.035, 0.205 + 0.018 * (i % 2), sin(a) * 0.035))

static func poster(w: Node3D, p: Vector3, c: Color, c2: Color, n: int) -> void:
	var q := K.pivot(w, p, Vector3(0, 0, 1.5 if n == 4 else -1.5))
	K.part(q, K.rbox(Vector3(0.58, 0.82, 0.02), 0.006, 2), K.mat(c, {"line": 0.6, "rim": 0.0}))
	K.part(q, K.plate(K.star_poly(n, 0.20, 0.075 if n == 4 else 0.11), 0.014, 0.003), K.mat(c2, {"line": 0.0, "rim": 0.0}), Vector3(0, 0.10, 0.016))
	K.part(q, K.rbox(Vector3(0.40, 0.045, 0.012), 0.004, 2), K.mat(c2, {"line": 0.0, "rim": 0.0}), Vector3(0, -0.22, 0.014))
	K.part(q, K.rbox(Vector3(0.28, 0.028, 0.012), 0.004, 2), K.mat(c2.darkened(0.2), {"line": 0.0, "rim": 0.0}), Vector3(0, -0.29, 0.014))

## a gaming chair, seat height sy, facing +z
static func chair(w: Node3D, p: Vector3, yaw: float, c: Color, sy := 0.36) -> Node3D:
	var n := K.pivot(w, p, Vector3(0, yaw, 0))
	var dk := K.mat(Color("2f294f"), {"rim": 0.4})
	var cc := K.mat(c, {"rim": 0.3})
	for i in 5:
		var a: float = TAU * i / 5.0 + 0.3
		K.part(n, K.loft([Vector3(0, 0.09, 0), Vector3(cos(a) * 0.25, 0.055, sin(a) * 0.25)], [0.028, 0.020], 6, Vector3.UP, 1), dk)
		K.part(n, K.ell(Vector3(0.032, 0.032, 0.026)), dk, Vector3(cos(a) * 0.26, 0.032, sin(a) * 0.26))
	K.part(n, K.loft([Vector3(0, 0.07, 0), Vector3(0, sy - 0.05, 0)], [0.032, 0.032], 8, Vector3(0, 0, 1), 1), dk)
	K.part(n, K.rbox(Vector3(0.48, 0.10, 0.46), 0.045), dk, Vector3(0, sy - 0.03, 0.02))
	for s in [-1.0, 1.0]:
		K.part(n, K.rbox(Vector3(0.09, 0.12, 0.44), 0.04), cc, Vector3(0.225 * s, sy + 0.0, 0.02))
		K.part(n, K.rbox(Vector3(0.10, 0.62, 0.11), 0.045), cc, Vector3(0.205 * s, sy + 0.40, -0.235), Vector3(-9, 0, 0))
		K.part(n, K.rbox(Vector3(0.05, 0.22, 0.06), 0.02), dk, Vector3(0.285 * s, sy + 0.10, 0.02))
		K.part(n, K.rbox(Vector3(0.09, 0.045, 0.28), 0.02), dk, Vector3(0.285 * s, sy + 0.215, 0.05))
	K.part(n, K.rbox(Vector3(0.36, 0.76, 0.09), 0.045), dk, Vector3(0, sy + 0.40, -0.245), Vector3(-9, 0, 0))
	K.part(n, K.rbox(Vector3(0.26, 0.14, 0.10), 0.045), cc, Vector3(0, sy + 0.72, -0.27), Vector3(-9, 0, 0))
	return n

const SIT := [Vector3(0, 0, 0), Vector3(0.0, 0.01, 0.20), Vector3(0.0, -0.12, 0.265), Vector3(0.0, -0.285, 0.25)]
static func legs_sit(s_out := 0.02) -> Array:
	return [Vector3(0, 0, 0), Vector3(s_out, 0.015, 0.13), Vector3(s_out, -0.02, 0.235), Vector3(s_out, -0.29, 0.245)]
