extends RefCounted
## 双路推塔的模型：发条小兵（按材质合并成几块网格，view/modes/towers_view.gd 用 MultiMesh 画，一次画完全部）、塔、基地、废墟。
const K := preload("res://toy/kit.gd")

static func _m(c: String, fine: bool, o := {}) -> ShaderMaterial:
	var q := {"rim": 0.15 if fine else 0.4, "gloss": 0.35}
	if fine:
		q["shade"] = Color(0.50, 0.51, 0.58)
	q.merge(o, true)
	return K.mat(Color(c), q)

static func paint(c: Color, fine: bool) -> ShaderMaterial:
	return K.mat(c.darkened(0.14), {"rim": 0.25, "gloss": 0.5, "shade": Color(0.50, 0.51, 0.58)} if fine else {"rim": 0.45, "gloss": 0.5})

## [[mesh, position, rotation in degrees], ...] as one mesh
static func join(parts: Array) -> ArrayMesh:
	return K.join(parts.map(func(p): return [p[0], Transform3D(Basis.from_euler((p[2] if p.size() > 2 else Vector3.ZERO) * PI / 180.0), p[1])]))

## the soldier, 0.62 high, faces +x: {"body", "dark", "skin", "brass"} are drawn at his place, "key" turns on his back around x
static func soldier() -> Dictionary:
	return {
		"body": join([[K.lathe([Vector2(0, 0.36), Vector2(0.10, 0.36), Vector2(0.155, 0.32), Vector2(0.175, 0.20), Vector2(0.165, 0.10), Vector2(0, 0.09)], 14), Vector3.ZERO],
			[K.ell(Vector3(0.055, 0.085, 0.055), 8, 6), Vector3(0.03, 0.24, 0.185)], [K.ell(Vector3(0.055, 0.085, 0.055), 8, 6), Vector3(0.03, 0.24, -0.185)]]),
		"skin": join([[K.ell(Vector3(0.115, 0.105, 0.115), 12, 8), Vector3(0.01, 0.43, 0)]]),
		"dark": join([[K.lathe([Vector2(0, 0.24), Vector2(0.10, 0.24), Vector2(0.115, 0.20), Vector2(0.105, 0.02), Vector2(0.125, 0.0), Vector2(0, 0.0)], 12), Vector3(-0.01, 0.485, 0)],
			[K.rbox(Vector3(0.13, 0.09, 0.09), 0.03), Vector3(0.02, 0.045, 0.07)], [K.rbox(Vector3(0.13, 0.09, 0.09), 0.03), Vector3(0.02, 0.045, -0.07)],
			[K.torus(0.172, 0.018, 14, 5), Vector3(0, 0.17, 0)]]),
		"brass": join([[K.lathe([Vector2(0, 0.03), Vector2(0.05, 0.03), Vector2(0.05, 0.0)], 8), Vector3(0.095, 0.575, 0), Vector3(0, 0, -90)],
			[K.rbox(Vector3(0.24, 0.035, 0.035), 0.012), Vector3(0.18, 0.24, 0.19)]]),
		"key": join([[K.rbox(Vector3(0.12, 0.03, 0.03), 0.01), Vector3(-0.06, 0, 0)], [K.torus(0.05, 0.017, 12, 5), Vector3(-0.14, 0.055, 0), Vector3(0, 0, 90)], [K.torus(0.05, 0.017, 12, 5), Vector3(-0.14, -0.055, 0), Vector3(0, 0, 90)]]),
		"shield": join([[K.plate([Vector2(0, 0.17), Vector2(0.15, 0.13), Vector2(0.14, -0.05), Vector2(0.0, -0.19), Vector2(-0.14, -0.05), Vector2(-0.15, 0.13)], 0.05, 0.015), Vector3(0.21, 0.24, -0.05), Vector3(0, 90, 0)]]),
	}

## Children the view moves: head (turns to whom it shoots at), gem
static func tower(c: Color, fine: bool) -> Node3D:
	var n := Node3D.new()
	var stone := _m("77787e" if fine else "8d86c9", fine)
	var dark := _m("3a3b42" if fine else "565092", fine)
	var col := paint(c, fine)
	K.part(n, K.lathe([Vector2(0, 0.26), Vector2(0.60, 0.26), Vector2(0.68, 0.20), Vector2(0.72, 0.0)], 8), dark)
	K.part(n, K.torus(0.63, 0.030, 8, 6), K.glow(c, 1.3), Vector3(0, 0.25, 0))
	K.part(n, K.lathe([Vector2(0.0, 1.50), Vector2(0.36, 1.50), Vector2(0.38, 1.10), Vector2(0.42, 0.60), Vector2(0.52, 0.22)], 12), stone)
	for y in [0.62, 1.10]:
		K.part(n, K.torus(0.42 if y < 1.0 else 0.385, 0.035, 20, 6), col, Vector3(0, y, 0))
	K.part(n, K.lathe([Vector2(0, 1.64), Vector2(0.50, 1.64), Vector2(0.54, 1.58), Vector2(0.52, 1.48), Vector2(0.36, 1.40)], 12), dark)
	for i in 8:
		var a: float = TAU * (i + 0.5) / 8.0
		K.part(n, K.rbox(Vector3(0.14, 0.18, 0.17), 0.03), stone, Vector3(cos(a) * 0.45, 1.72, sin(a) * 0.45), Vector3(0, -rad_to_deg(a), 0))
	var h := K.pivot(n, Vector3(0, 1.86, 0), Vector3.ZERO, "head")
	K.part(h, K.ell(Vector3(0.25, 0.21, 0.25), 14, 10), col)
	K.part(h, K.lathe([Vector2(0, 0.42), Vector2(0.10, 0.42), Vector2(0.115, 0.36), Vector2(0.08, 0.30), Vector2(0.09, 0.0)], 12), dark, Vector3(0.14, 0.02, 0), Vector3(0, 0, -98))
	var g := K.pivot(n, Vector3(0, 2.30, 0), Vector3.ZERO, "gem")
	K.part(g, K.crystal(0.12, 0.22, 0.16, 6), K.glow(c.lightened(0.15), 1.4))
	return K.fuse(n)

static func base(c: Color, fine: bool) -> Node3D:
	var n := Node3D.new()
	var stone := _m("77787e" if fine else "8d86c9", fine)
	var dark := _m("3a3b42" if fine else "565092", fine)
	var col := paint(c, fine)
	var brass := _m("b08c3a" if fine else "c9a24a", fine, {"gloss": 0.7})
	K.part(n, K.lathe([Vector2(0, 0.24), Vector2(0.98, 0.24), Vector2(1.06, 0.17), Vector2(1.12, 0.0)], 8), dark)
	K.part(n, K.torus(1.00, 0.035, 8, 6), K.glow(c, 1.3), Vector3(0, 0.23, 0))
	K.part(n, K.rbox(Vector3(1.10, 0.86, 1.10), 0.10), stone, Vector3(0, 0.62, 0), Vector3(0, 45, 0))
	K.part(n, K.rbox(Vector3(1.24, 0.14, 1.24), 0.05), dark, Vector3(0, 1.08, 0), Vector3(0, 45, 0))
	for i in 4:                               # four round towers with pointed roofs
		var a: float = TAU * i / 4.0
		var p := Vector3(cos(a) * 0.74, 0, sin(a) * 0.74)
		K.part(n, K.lathe([Vector2(0, 1.24), Vector2(0.23, 1.24), Vector2(0.21, 1.16), Vector2(0.20, 0.20)], 12), stone, p)
		K.part(n, K.lathe([Vector2(0, 1.72), Vector2(0.05, 1.64), Vector2(0.28, 1.24), Vector2(0.24, 1.21), Vector2(0, 1.21)], 12), col, p)
		K.part(n, K.ell(Vector3(0.045, 0.045, 0.045), 8, 6), brass, p + Vector3(0, 1.74, 0))
	var g := K.pivot(n, Vector3(0, 1.66, 0), Vector3.ZERO, "gem")
	K.part(g, K.crystal(0.26, 0.48, 0.34, 7), K.glow(c.lightened(0.15), 1.4))
	K.part(n, K.torus(0.34, 0.045, 20, 8), brass, Vector3(0, 1.18, 0))
	return K.fuse(n)

static func ruin(r: float, fine: bool) -> Node3D:
	var n := Node3D.new()
	var stone := _m("5d5e64" if fine else "6b659f", fine)
	var rg := RandomNumberGenerator.new()
	rg.seed = int(r * 100.0)
	K.part(n, K.lathe([Vector2(0, 0.10), Vector2(r * 0.9, 0.10), Vector2(r, 0.0)], 8), _m("3a3b42" if fine else "565092", fine))
	for i in 14:
		var a: float = rg.randf() * TAU
		var d: float = sqrt(rg.randf()) * r * 0.95
		var s: float = rg.randf_range(0.14, 0.34) * (0.8 + 0.3 * r)
		K.part(n, K.rbox(Vector3(s, s * 0.7, s * 0.8), 0.04), stone, Vector3(cos(a) * d, 0.08 + s * 0.2, sin(a) * d), Vector3(rg.randf_range(-30, 30), rg.randf() * 360.0, rg.randf_range(-30, 30)))
	return K.fuse(n)
