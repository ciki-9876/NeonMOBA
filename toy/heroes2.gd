extends RefCounted
## 对战英雄模型（下）：其余 12 位。写法同 toy/heroes.gd（部件名 body / armL / armR / weapon / head / legL / legR / scarf）。
const K := preload("res://toy/kit.gd")
const H := preload("res://toy/heroes.gd")
const SKIN_SH := Color(0.86, 0.64, 0.7)

static func _skin(c: String) -> Material:
	return K.mat(Color(c), {"shade": SKIN_SH})

static func _base() -> Array:
	var r := Node3D.new()
	return [r, K.pivot(r, Vector3.ZERO, Vector3.ZERO, "body")]

static func _brows(h: Node3D, col: Color, y := 0.30, z := 0.226) -> void:
	for s in [-1.0, 1.0]:
		K.part(h, K.loft([Vector3(0.05 * s, y, z), Vector3(0.15 * s, y + 0.02, z - 0.015)], [0.015, 0.010], 6), K.mat(col, {"line": 0.0}))

static func _locks(h: Node3D, m: Material, list: Array, y := 0.42, r := 0.15) -> void:
	for q in list:
		var a: float = deg_to_rad(q[0])
		var c := Vector3(sin(a) * r, y, cos(a) * r)
		var t: Vector3 = q[1]
		K.part(h, K.loft([c, c + t * 0.45 + Vector3(sin(a), 0.3, cos(a)) * 0.05, c + t], [float(q[2]), float(q[2]) * 0.7, 0.005], 8, Vector3(sin(a), 0.2, cos(a)), 4), m)

static func make(id: String) -> Node3D:
	match id:
		"drift": return drift()
		"aegis": return aegis()
		"tide": return tide()
		"rail": return rail()
		"falcon": return falcon()
		"echo": return echo()
		"breakwater": return breakwater()
		"cinderline": return cinderline()
		"harborlight": return harborlight()
		"bedrock": return bedrock()
		"downpour": return downpour()
		"banner": return banner()
	return null

## 漂移者：发光护目镜、滑板靴，手里一把脉冲枪
static func drift() -> Node3D:
	var q := _base(); var r: Node3D = q[0]; var b: Node3D = q[1]
	var suit := K.mat(Color("4b3fa0"), {"rim": 0.5})
	var cy := K.glow(Color("4ff0ff"), 1.9)
	var white := K.mat(Color("e9ecff"), {"gloss": 0.4})
	var skin := _skin("f1c19c")
	H._legs(b, K.mat(Color("2c2656")), white, 0.105, 0.36, 0.082)
	K.part(b, K.rbox(Vector3(0.42, 0.45, 0.30), 0.13, 6), suit, Vector3(0, 0.56, 0))
	K.part(b, K.rbox(Vector3(0.12, 0.46, 0.32), 0.04), white, Vector3(0, 0.56, 0.005))
	K.part(b, K.rbox(Vector3(0.05, 0.30, 0.02), 0.01), cy, Vector3(0, 0.58, 0.168))
	K.part(b, K.torus(0.20, 0.055, 24, 8), white, Vector3(0, 0.79, 0))
	# jet pack
	for s in [-1.0, 1.0]:
		K.part(b, K.rbox(Vector3(0.13, 0.30, 0.13), 0.05), white, Vector3(0.10 * s, 0.62, -0.21))
		K.part(b, K.ell(Vector3(0.045, 0.06, 0.045)), cy, Vector3(0.10 * s, 0.44, -0.22))
	var h := K.pivot(b, Vector3(0, 0.80, 0), Vector3.ZERO, "head")
	K.part(h, K.rbox(Vector3(0.48, 0.45, 0.44), 0.20, 7), skin, Vector3(0, 0.24, 0))
	K.part(h, K.rbox(Vector3(0.52, 0.15, 0.22), 0.07, 6), K.mat(Color("1b1640"), {"gloss": 0.6}), Vector3(0, 0.25, 0.145))
	K.part(h, K.rbox(Vector3(0.42, 0.075, 0.04), 0.03), cy, Vector3(0, 0.25, 0.245))
	var hair := K.mat(Color("49e0ff"), {"emit": 0.18, "rim": 0.8, "rim_col": Color("d8fbff")})
	K.part(h, K.cap(Vector3(0.48, 0.45, 0.44), 0.20, 0.026, 46, 88, 114), hair, Vector3(0, 0.24, 0))
	_locks(h, hair, [[-30, Vector3(-0.10, 0.10, 0.10), 0.09], [10, Vector3(0.04, 0.16, 0.09), 0.095], [48, Vector3(0.15, 0.07, 0.05), 0.09], [130, Vector3(0.12, 0.10, -0.18), 0.10], [180, Vector3(0.0, 0.06, -0.26), 0.11], [-130, Vector3(-0.13, 0.09, -0.18), 0.10], [-85, Vector3(-0.15, 0.03, -0.03), 0.08]])
	H._arm(b, -1.0, Vector3(0.21, 0.71, 0), Vector3(0.11, -0.13, 0.05), Vector3(0.05, -0.10, 0.28), 0.072, suit, white, "armR")
	var la := H._arm(b, 1.0, Vector3(0.21, 0.71, 0), Vector3(0.11, -0.12, 0.08), Vector3(0.06, -0.08, 0.30), 0.072, suit, white, "armL")
	var w := K.pivot(la, Vector3(0.03, -0.05, 0.36), Vector3.ZERO, "weapon")
	K.part(w, K.rbox(Vector3(0.12, 0.15, 0.44), 0.045), white, Vector3(0, 0, 0.04))
	K.part(w, K.rbox(Vector3(0.14, 0.05, 0.30), 0.02), K.mat(Color("2c2656")), Vector3(0, 0.07, 0.02))
	K.part(w, K.loft([Vector3(0, 0, 0.24), Vector3(0, 0, 0.50)], [0.052, 0.040], 10), K.mat(Color("2c2656")))
	for k in 3:
		K.part(w, K.torus(0.058, 0.014, 18, 6), cy, Vector3(0, 0, 0.30 + k * 0.08), Vector3(90, 0, 0))
	return r

## 铁壁：圆肩骑士和一面大盾
static func aegis() -> Node3D:
	var q := _base(); var r: Node3D = q[0]; var b: Node3D = q[1]
	var steel := K.mat(Color("6f8fd8"), {"gloss": 0.55, "rim": 0.5})
	var dark := K.mat(Color("34407e"))
	var gold := K.mat(Color("ffcf5e"), {"gloss": 0.6})
	var cy := K.glow(Color("7fd8ff"), 1.7)
	H._legs(b, dark, steel, 0.16, 0.34, 0.115)
	K.part(b, K.rbox(Vector3(0.70, 0.54, 0.50), 0.19, 6), steel, Vector3(0, 0.60, 0))
	K.part(b, K.rbox(Vector3(0.72, 0.10, 0.53), 0.04), gold, Vector3(0, 0.40, 0))
	K.part(b, K.plate([Vector2(0, -0.20), Vector2(0.17, -0.02), Vector2(0.17, 0.17), Vector2(-0.17, 0.17), Vector2(-0.17, -0.02)], 0.07, 0.025), gold, Vector3(0, 0.66, 0.245))
	for s in [-1.0, 1.0]:
		K.part(b, K.ell(Vector3(0.22, 0.17, 0.22)), steel, Vector3(0.40 * s, 0.84, 0))
		K.part(b, K.torus(0.19, 0.030, 24, 8), gold, Vector3(0.40 * s, 0.80, 0), Vector3(0, 0, -14 * s))
	var h := K.pivot(b, Vector3(0, 0.92, 0), Vector3.ZERO, "head")
	K.part(h, K.rbox(Vector3(0.50, 0.50, 0.48), 0.21, 7), steel, Vector3(0, 0.24, 0))
	K.part(h, K.rbox(Vector3(0.40, 0.09, 0.10), 0.03), K.mat(Color("141a3e"), {"line": 0.0}), Vector3(0, 0.25, 0.205))
	for s in [-1.0, 1.0]:
		K.part(h, K.ell(Vector3(0.050, 0.024, 0.012)), cy, Vector3(0.095 * s, 0.25, 0.258))
	K.part(h, K.rbox(Vector3(0.06, 0.30, 0.10), 0.02), gold, Vector3(0, 0.13, 0.215))
	# crest
	K.part(h, K.loft([Vector3(0, 0.44, 0.20), Vector3(0, 0.62, 0.10), Vector3(0, 0.64, -0.10), Vector3(0, 0.48, -0.30)], [Vector2(0.03, 0.05), Vector2(0.045, 0.10), Vector2(0.045, 0.10), Vector2(0.02, 0.03)], 10, Vector3(0, 1, 0), 5), K.mat(Color("4fb4ff"), {"emit": 0.2}))
	var ra := H._arm(b, -1.0, Vector3(0.40, 0.74, 0), Vector3(0.12, -0.16, 0.06), Vector3(0.12, -0.20, 0.24), 0.115, steel, dark, "armR")
	var w := K.pivot(ra, Vector3(-0.13, -0.18, 0.28), Vector3(58, -8, 0), "weapon")
	K.part(w, K.loft([Vector3(0, -0.12, 0), Vector3(0, 0.06, 0)], [0.032, 0.032], 8), dark)
	K.part(w, K.rbox(Vector3(0.24, 0.045, 0.08), 0.02), gold, Vector3(0, 0.08, 0))
	K.part(w, K.plate([Vector2(-0.055, 0.0), Vector2(0.055, 0.0), Vector2(0.050, 0.46), Vector2(0, 0.58), Vector2(-0.050, 0.46)], 0.035, 0.012), K.mat(Color("eaf4ff"), {"gloss": 0.9, "emit": 0.1}), Vector3(0, 0.10, 0))
	var la := H._arm(b, 1.0, Vector3(0.40, 0.74, 0), Vector3(0.10, -0.14, 0.12), Vector3(0.02, -0.18, 0.34), 0.115, steel, dark, "armL")
	var sh := K.pivot(la, Vector3(0.02, -0.12, 0.42), Vector3(0, 14, 0), "shield")
	K.part(sh, K.plate([Vector2(0, -0.44), Vector2(0.24, -0.24), Vector2(0.31, 0.06), Vector2(0.29, 0.34), Vector2(0, 0.40), Vector2(-0.29, 0.34), Vector2(-0.31, 0.06), Vector2(-0.24, -0.24)], 0.11, 0.035), gold)
	K.part(sh, K.plate([Vector2(0, -0.36), Vector2(0.19, -0.20), Vector2(0.25, 0.05), Vector2(0.235, 0.28), Vector2(0, 0.33), Vector2(-0.235, 0.28), Vector2(-0.25, 0.05), Vector2(-0.19, -0.20)], 0.08, 0.02), steel, Vector3(0, 0, 0.04))
	K.part(sh, K.plate(K.star_poly(4, 0.17, 0.065), 0.05, 0.015), cy, Vector3(0, 0.03, 0.085))
	return r

## 潮歌：海螺法杖，水一样的长发
static func tide() -> Node3D:
	var q := _base(); var r: Node3D = q[0]; var b: Node3D = q[1]
	var robe := K.mat(Color("1f9fae"), {"rim": 0.5})
	var deep := K.mat(Color("146a8c"))
	var foam := K.mat(Color("dffcff"), {"rim": 0.4})
	var gold := K.mat(Color("ffd98a"), {"gloss": 0.5})
	var skin := _skin("eebf9c")
	K.part(b, K.lathe([Vector2(0.0, 0.84), Vector2(0.15, 0.82), Vector2(0.18, 0.66), Vector2(0.20, 0.46), Vector2(0.30, 0.20), Vector2(0.39, 0.05), Vector2(0.35, 0.02), Vector2(0.0, 0.03)], 24, 3), robe)
	for k in 10:
		var a: float = TAU * k / 10
		K.part(b, K.ell(Vector3(0.085, 0.055, 0.075)), foam, Vector3(sin(a) * 0.35, 0.07, cos(a) * 0.35))
	K.part(b, K.torus(0.205, 0.030, 24, 8), gold, Vector3(0, 0.50, 0))
	K.part(b, K.lathe([Vector2(0.09, 0.88), Vector2(0.27, 0.74), Vector2(0.31, 0.62), Vector2(0.27, 0.62), Vector2(0.09, 0.76)], 22, 2), deep)
	var h := K.pivot(b, Vector3(0, 0.82, 0), Vector3.ZERO, "head")
	K.part(h, K.rbox(Vector3(0.48, 0.45, 0.44), 0.205, 7), skin, Vector3(0, 0.24, 0))
	H._eyes(h, 0.222, 0.20, 0.098, Color("0f5f86"))
	var hair := K.mat(Color("4fe3dc"), {"rim": 0.7, "rim_col": Color("e8ffff"), "emit": 0.10})
	_brows(h, Color("1c8c96"))
	K.part(h, K.cap(Vector3(0.48, 0.45, 0.44), 0.205, 0.028, 50, 100, 126), hair, Vector3(0, 0.24, 0))
	_locks(h, hair, [[-26, Vector3(-0.11, -0.15, 0.07), 0.08], [8, Vector3(0.05, -0.14, 0.08), 0.08], [36, Vector3(0.10, -0.17, 0.05), 0.075]])
	for s in [-1.0, 1.0]:
		K.part(h, K.loft([Vector3(0.22 * s, 0.26, 0.05), Vector3(0.32 * s, 0.08, 0.06), Vector3(0.26 * s, -0.14, 0.02), Vector3(0.36 * s, -0.36, 0.0)], [0.075, 0.085, 0.065, 0.008], 10, Vector3(0, 0, 1), 5), hair)
		K.part(h, K.plate([Vector2(0, -0.05), Vector2(0.14 * s, 0.10), Vector2(0.05 * s, 0.05), Vector2(0.03 * s, 0.12)] if s > 0 else [Vector2(0, -0.05), Vector2(-0.03, 0.12), Vector2(-0.05, 0.05), Vector2(-0.14, 0.10)], 0.03, 0.01), gold, Vector3(0.24 * s, 0.32, 0.02))
	K.part(h, K.loft([Vector3(0, 0.36, -0.20), Vector3(0.04, 0.10, -0.30), Vector3(-0.05, -0.18, -0.26), Vector3(0.03, -0.46, -0.30)], [Vector2(0.17, 0.08), Vector2(0.19, 0.08), Vector2(0.14, 0.06), Vector2(0.01, 0.01)], 12, Vector3(0, 0, 1), 5), hair)
	K.part(h, K.ell(Vector3(0.045, 0.045, 0.03)), K.glow(Color("8ffff2"), 1.6), Vector3(0, 0.40, 0.215))
	H._arm(b, 1.0, Vector3(0.18, 0.72, 0), Vector3(0.12, -0.10, 0.08), Vector3(0.13, -0.05, 0.24), 0.070, robe, skin, "armL")
	var ra := H._arm(b, -1.0, Vector3(0.18, 0.72, 0), Vector3(0.12, -0.12, 0.08), Vector3(0.13, -0.14, 0.24), 0.070, robe, skin, "armR")
	var w := K.pivot(ra, Vector3(-0.14, -0.13, 0.27), Vector3(6, 0, 4), "weapon")
	K.part(w, K.loft([Vector3(0, -0.50, 0), Vector3(0, 0.52, 0)], [0.026, 0.030], 8), deep)
	# spiral shell
	for k in 5:
		var a2: float = k * 1.15
		var rr: float = 0.135 - k * 0.022
		K.part(w, K.ell(Vector3(rr, rr * 0.9, rr)), foam if k % 2 == 0 else gold, Vector3(cos(a2) * (0.02 + k * 0.035), 0.62 + sin(a2) * 0.05 + k * 0.045, 0))
	K.part(w, K.torus(0.22, 0.016, 30, 6), K.glow(Color("6ffff0"), 1.7), Vector3(0, 0.70, 0), Vector3(74, 0, 16))
	return r

## 磁轨：轨道圈重甲，两只大磁铁拳
static func rail() -> Node3D:
	var q := _base(); var r: Node3D = q[0]; var b: Node3D = q[1]
	var hull := K.mat(Color("3f5fd0"), {"gloss": 0.4, "rim": 0.5})
	var dark := K.mat(Color("252a5c"))
	var cop := K.mat(Color("ff9a5a"), {"gloss": 0.6})
	var el := K.glow(Color("8fb4ff"), 2.0)
	H._legs(b, dark, hull, 0.17, 0.34, 0.12)
	K.part(b, K.rbox(Vector3(0.78, 0.56, 0.54), 0.17, 6), hull, Vector3(0, 0.62, 0))
	K.part(b, K.lathe([Vector2(0, 0.10), Vector2(0.15, 0.08), Vector2(0.17, 0.0), Vector2(0.0, -0.02)], 24, 2), dark, Vector3(0, 0.64, 0.25), Vector3(90, 0, 0))
	K.part(b, K.ell(Vector3(0.10, 0.10, 0.05)), el, Vector3(0, 0.64, 0.33))
	for k in 3:
		K.part(b, K.torus(0.40 - k * 0.02, 0.032, 34, 8), cop, Vector3(0, 0.44 + k * 0.0, 0) + Vector3(0, k * 0.075, 0), Vector3.ZERO, Vector3(1.03, 1, 0.76))
	var h := K.pivot(b, Vector3(0, 0.92, 0), Vector3.ZERO, "head")
	K.part(h, K.rbox(Vector3(0.52, 0.42, 0.46), 0.15, 7), hull, Vector3(0, 0.21, 0))
	K.part(h, K.rbox(Vector3(0.44, 0.16, 0.08), 0.05), dark, Vector3(0, 0.22, 0.215))
	K.part(h, K.rbox(Vector3(0.34, 0.055, 0.03), 0.025), el, Vector3(0, 0.22, 0.262))
	for s in [-1.0, 1.0]:
		K.part(h, K.loft([Vector3(0.20 * s, 0.38, -0.02), Vector3(0.25 * s, 0.58, -0.04)], [0.035, 0.022], 8), dark)
		K.part(h, K.ell(Vector3(0.045, 0.045, 0.045)), el, Vector3(0.255 * s, 0.61, -0.045))
	K.part(h, K.loft([Vector3(-0.255, 0.61, -0.045), Vector3(-0.12, 0.66, -0.04), Vector3(0.02, 0.58, -0.05), Vector3(0.13, 0.66, -0.04), Vector3(0.255, 0.61, -0.045)], [0.010, 0.012, 0.012, 0.012, 0.010], 6), el)
	for s in [1.0, -1.0]:
		var a := H._arm(b, s, Vector3(0.42, 0.78, 0), Vector3(0.14, -0.16, 0.06), Vector3(0.12, -0.24, 0.24), 0.12, dark, hull, "armL" if s > 0 else "armR")
		var f := K.pivot(a, Vector3(0.13 * s, -0.24, 0.30), Vector3.ZERO, "weapon" if s < 0 else "fist")
		# horseshoe magnet
		K.part(f, K.rbox(Vector3(0.30, 0.28, 0.20), 0.07), hull)
		for t in [-1.0, 1.0]:
			K.part(f, K.rbox(Vector3(0.10, 0.24, 0.24), 0.04), K.mat(Color("ff5a5a") if t * s > 0 else Color("5aa8ff")), Vector3(0.10 * t, 0, 0.18))
			K.part(f, K.rbox(Vector3(0.105, 0.245, 0.07), 0.03), K.mat(Color("f2f4ff"), {"gloss": 0.7}), Vector3(0.10 * t, 0, 0.30))
	return r

## 鹰隼：鸟嘴兜帽斗篷，长狙
static func falcon() -> Node3D:
	var q := _base(); var r: Node3D = q[0]; var b: Node3D = q[1]
	var cloak := K.mat(Color("8a6a3c"), {"rim": 0.4})
	var dark := K.mat(Color("4a3a34"))
	var cream := K.mat(Color("f0dfb8"))
	var amber := K.glow(Color("ffd05a"), 1.8)
	var skin := _skin("e0ac84")
	H._legs(b, dark, K.mat(Color("2f2630")), 0.10, 0.36, 0.078)
	K.part(b, K.rbox(Vector3(0.38, 0.44, 0.28), 0.12, 6), dark, Vector3(0, 0.56, 0))
	K.part(b, K.rbox(Vector3(0.40, 0.08, 0.30), 0.03), K.mat(Color("c98a3a")), Vector3(0, 0.42, 0))
	K.part(b, K.lathe([Vector2(0.08, 0.90), Vector2(0.26, 0.80), Vector2(0.33, 0.62), Vector2(0.36, 0.52), Vector2(0.32, 0.52), Vector2(0.10, 0.78)], 22, 2), cloak)
	var sc := K.pivot(b, Vector3(0, 0.78, -0.16), Vector3.ZERO, "scarf")
	K.part(sc, K.loft([Vector3(0, 0, 0), Vector3(0, -0.22, -0.14), Vector3(0, -0.44, -0.22), Vector3(0, -0.60, -0.34)], [Vector2(0.22, 0.04), Vector2(0.28, 0.03), Vector2(0.30, 0.025), Vector2(0.24, 0.015)], 12, Vector3(0, 0, 1), 4), cloak)
	var h := K.pivot(b, Vector3(0, 0.80, 0), Vector3.ZERO, "head")
	K.part(h, K.rbox(Vector3(0.46, 0.43, 0.42), 0.19, 7), skin, Vector3(0, 0.23, 0))
	H._eyes(h, 0.212, 0.20, 0.095, Color("7a4a12"))
	K.part(h, K.cap(Vector3(0.50, 0.48, 0.47), 0.21, 0.040, 52, 118, 150), cloak, Vector3(0, 0.24, -0.01))
	K.part(h, K.loft([Vector3(0, 0.44, 0.16), Vector3(0, 0.42, 0.30), Vector3(0, 0.34, 0.40)], [Vector2(0.10, 0.06), Vector2(0.075, 0.05), Vector2(0.006, 0.006)], 10, Vector3.UP, 4), K.mat(Color("ffb63c")))
	for s in [-1.0, 1.0]:
		K.part(h, K.ell(Vector3(0.045, 0.045, 0.02)), cream, Vector3(0.13 * s, 0.42, 0.235))
		K.part(h, K.ell(Vector3(0.022, 0.022, 0.015)), K.mat(Color("1a1230"), {"line": 0.0}), Vector3(0.13 * s, 0.42, 0.252))
		K.part(h, K.loft([Vector3(0.15 * s, 0.52, -0.02), Vector3(0.24 * s, 0.64, -0.10), Vector3(0.28 * s, 0.70, -0.22)], [Vector2(0.06, 0.03), Vector2(0.05, 0.025), Vector2(0.006, 0.005)], 8), cream)
	H._arm(b, -1.0, Vector3(0.20, 0.71, 0), Vector3(0.09, -0.13, 0.08), Vector3(0.0, -0.10, 0.20), 0.070, dark, skin, "armR")
	var la := H._arm(b, 1.0, Vector3(0.20, 0.71, 0), Vector3(0.08, -0.12, 0.14), Vector3(-0.05, -0.08, 0.40), 0.070, dark, skin, "armL")
	var w := K.pivot(la, Vector3(-0.09, -0.02, 0.36), Vector3.ZERO, "weapon")
	K.part(w, K.rbox(Vector3(0.075, 0.12, 0.40), 0.03), dark, Vector3(0, 0, -0.10))
	K.part(w, K.rbox(Vector3(0.065, 0.10, 0.22), 0.03), cloak, Vector3(0, -0.035, -0.32))
	K.part(w, K.loft([Vector3(0, 0.02, 0.05), Vector3(0, 0.02, 0.86)], [0.030, 0.026], 8), dark)
	K.part(w, K.rbox(Vector3(0.075, 0.075, 0.12), 0.025), K.mat(Color("c98a3a")), Vector3(0, 0.02, 0.86))
	K.part(w, K.loft([Vector3(0, 0.12, -0.12), Vector3(0, 0.12, 0.12)], [0.036, 0.042], 10), dark)
	K.part(w, K.ell(Vector3(0.036, 0.036, 0.012)), amber, Vector3(0, 0.12, 0.155))
	return r

## 回响：大耳机歌手，立式麦克风
static func echo() -> Node3D:
	var q := _base(); var r: Node3D = q[0]; var b: Node3D = q[1]
	var pink := K.mat(Color("ff6fc0"), {"rim": 0.5})
	var dark := K.mat(Color("3a2a66"))
	var white := K.mat(Color("fff2fb"))
	var gl := K.glow(Color("ff9df0"), 1.8)
	var skin := _skin("f6cdb2")
	H._legs(b, dark, white, 0.10, 0.36, 0.076)
	K.part(b, K.lathe([Vector2(0.0, 0.84), Vector2(0.15, 0.82), Vector2(0.17, 0.66), Vector2(0.18, 0.54), Vector2(0.31, 0.38), Vector2(0.33, 0.35), Vector2(0.0, 0.36)], 24, 3), pink)
	K.part(b, K.torus(0.315, 0.026, 30, 8), white, Vector3(0, 0.365, 0))
	K.part(b, K.torus(0.18, 0.028, 24, 8), dark, Vector3(0, 0.55, 0))
	for k in 5:
		var hh: float = [0.05, 0.10, 0.14, 0.09, 0.05][k]
		K.part(b, K.rbox(Vector3(0.022, hh, 0.02), 0.008), gl, Vector3((k - 2) * 0.042, 0.70, 0.165))
	var h := K.pivot(b, Vector3(0, 0.80, 0), Vector3.ZERO, "head")
	K.part(h, K.rbox(Vector3(0.48, 0.45, 0.44), 0.205, 7), skin, Vector3(0, 0.24, 0))
	H._eyes(h, 0.222, 0.20, 0.098, Color("7a2a8a"))
	var hair := K.mat(Color("8a5cff"), {"rim": 0.6, "rim_col": Color("ffc4f4")})
	_brows(h, Color("5b3bb0"))
	K.part(h, K.cap(Vector3(0.48, 0.45, 0.44), 0.205, 0.026, 48, 96, 122), hair, Vector3(0, 0.24, 0))
	_locks(h, hair, [[-30, Vector3(-0.08, -0.16, 0.07), 0.08], [-4, Vector3(-0.03, -0.15, 0.08), 0.075], [28, Vector3(0.10, -0.15, 0.06), 0.08]])
	for s in [-1.0, 1.0]:        # twin tails
		K.part(h, K.loft([Vector3(0.20 * s, 0.40, -0.08), Vector3(0.42 * s, 0.42, -0.10), Vector3(0.50 * s, 0.16, -0.10), Vector3(0.44 * s, -0.18, -0.06)], [0.06, 0.095, 0.085, 0.008], 10, Vector3(0, 0, 1), 5), hair)
		K.part(h, K.torus(0.065, 0.024, 18, 8), white, Vector3(0.25 * s, 0.41, -0.085), Vector3(0, 0, 80))
		K.part(h, K.rbox(Vector3(0.085, 0.21, 0.19), 0.05), white, Vector3(0.285 * s, 0.21, 0))
		K.part(h, K.torus(0.065, 0.016, 22, 6), gl, Vector3(0.332 * s, 0.21, 0), Vector3(0, 0, 90))
	K.part(h, K.loft([Vector3(-0.285, 0.28, 0), Vector3(-0.24, 0.50, 0), Vector3(0, 0.60, 0), Vector3(0.24, 0.50, 0), Vector3(0.285, 0.28, 0)], [Vector2(0.034, 0.02), Vector2(0.038, 0.022), Vector2(0.042, 0.024), Vector2(0.038, 0.022), Vector2(0.034, 0.02)], 10, Vector3.UP, 6), white)
	H._arm(b, 1.0, Vector3(0.18, 0.72, 0), Vector3(0.13, -0.08, 0.06), Vector3(0.18, 0.02, 0.20), 0.066, pink, skin, "armL")
	var ra := H._arm(b, -1.0, Vector3(0.18, 0.72, 0), Vector3(0.11, -0.12, 0.08), Vector3(0.10, -0.10, 0.26), 0.066, pink, skin, "armR")
	var w := K.pivot(ra, Vector3(-0.11, -0.10, 0.30), Vector3(-10, 0, 8), "weapon")
	K.part(w, K.loft([Vector3(0, -0.56, 0), Vector3(0, 0.34, 0)], [0.020, 0.020], 8), dark)
	K.part(w, K.lathe([Vector2(0, 0.05), Vector2(0.13, 0.03), Vector2(0.14, 0.0), Vector2(0, 0.0)], 20), dark, Vector3(0, -0.60, 0))
	K.part(w, K.ell(Vector3(0.085, 0.10, 0.085)), white, Vector3(0, 0.46, 0))
	K.part(w, K.torus(0.085, 0.018, 22, 6), gl, Vector3(0, 0.43, 0))
	return r

## 岸垒：混凝土水坝一样的守门人，双手各一扇闸门
static func breakwater() -> Node3D:
	var q := _base(); var r: Node3D = q[0]; var b: Node3D = q[1]
	var con := K.mat(Color("8fa4b8"), {"rim": 0.35})
	var navy := K.mat(Color("23527e"))
	var yel := K.mat(Color("ffd04a"), {"gloss": 0.3})
	var wat := K.glow(Color("58c8ff"), 1.6)
	H._legs(b, navy, con, 0.17, 0.34, 0.125)
	K.part(b, K.rbox(Vector3(0.80, 0.58, 0.54), 0.15, 6), navy, Vector3(0, 0.62, 0))
	K.part(b, K.lathe([Vector2(0.0, 1.02), Vector2(0.36, 1.00), Vector2(0.45, 0.88), Vector2(0.45, 0.80), Vector2(0.0, 0.80)], 8, 1), con, Vector3.ZERO, Vector3(0, 22.5, 0), Vector3(1.05, 1, 0.80))
	for k in 5:
		K.part(b, K.rbox(Vector3(0.075, 0.13, 0.02), 0.006), yel if k % 2 == 0 else K.mat(Color("1b2440")), Vector3((k - 2) * 0.085, 0.47, 0.272), Vector3(0, 0, -24))
	K.part(b, K.rbox(Vector3(0.44, 0.14, 0.04), 0.02), wat, Vector3(0, 0.66, 0.27))
	var h := K.pivot(b, Vector3(0, 0.98, 0), Vector3.ZERO, "head")
	K.part(h, K.rbox(Vector3(0.46, 0.40, 0.42), 0.14, 7), _skin("d79a72"), Vector3(0, 0.19, 0))
	H._eyes(h, 0.214, 0.20, 0.09, Color("1f3a5c"))
	K.part(h, K.rbox(Vector3(0.40, 0.18, 0.16), 0.08), K.mat(Color("e9eef6")), Vector3(0, 0.055, 0.15))      # white beard
	K.part(h, K.lathe([Vector2(0.0, 0.52), Vector2(0.17, 0.50), Vector2(0.27, 0.40), Vector2(0.29, 0.31), Vector2(0.38, 0.27), Vector2(0.38, 0.24), Vector2(0.0, 0.26)], 26, 2), yel)
	K.part(h, K.rbox(Vector3(0.09, 0.26, 0.36), 0.035), yel, Vector3(0, 0.42, 0))
	K.part(h, K.ell(Vector3(0.055, 0.055, 0.03)), wat, Vector3(0, 0.38, 0.275))
	for s in [1.0, -1.0]:
		var a := H._arm(b, s, Vector3(0.43, 0.80, 0), Vector3(0.14, -0.16, 0.06), Vector3(0.10, -0.24, 0.26), 0.125, navy, con, "armL" if s > 0 else "armR")
		var g := K.pivot(a, Vector3(0.10 * s, -0.16, 0.36), Vector3(0, 10 * s, 0), "weapon" if s < 0 else "gate")
		K.part(g, K.rbox(Vector3(0.36, 0.66, 0.12), 0.045), con)
		for k in 3:
			K.part(g, K.rbox(Vector3(0.38, 0.055, 0.15), 0.02), navy, Vector3(0, -0.20 + k * 0.20, 0))
		K.part(g, K.rbox(Vector3(0.05, 0.62, 0.05), 0.02), wat, Vector3(0.13 * -s, 0, 0.06))
	return r

## 焰缆：消防缆绳手，背一盘火索，手里发射器
static func cinderline() -> Node3D:
	var q := _base(); var r: Node3D = q[0]; var b: Node3D = q[1]
	var coat := K.mat(Color("d9632e"), {"rim": 0.4})
	var dark := K.mat(Color("40304a"))
	var ref := K.mat(Color("ffe6a0"), {"emit": 0.25})
	var fire := K.glow(Color("ff8a3c"), 2.0)
	var skin := _skin("c98a60")
	H._legs(b, dark, K.mat(Color("2a2234")), 0.11, 0.36, 0.088)
	K.part(b, K.rbox(Vector3(0.46, 0.50, 0.32), 0.13, 6), coat, Vector3(0, 0.56, 0))
	for y in [0.42, 0.62]:
		K.part(b, K.rbox(Vector3(0.475, 0.050, 0.335), 0.02), ref, Vector3(0, y, 0))
	# coil on the back
	for k in 3:
		K.part(b, K.torus(0.17 - k * 0.012, 0.035, 26, 8), fire if k == 1 else K.mat(Color("8a3a22")), Vector3(0, 0.62, -0.20 - k * 0.055), Vector3(90, 0, 0))
	var h := K.pivot(b, Vector3(0, 0.82, 0), Vector3.ZERO, "head")
	K.part(h, K.rbox(Vector3(0.47, 0.44, 0.43), 0.20, 7), skin, Vector3(0, 0.23, 0))
	H._eyes(h, 0.216, 0.20, 0.096, Color("5a2410"))
	var hair := K.mat(Color("5a2420"), {"rim": 0.6, "rim_col": Color("ffb27a")})
	_brows(h, Color("3a1614"), 0.285, 0.220)
	K.part(h, K.cap(Vector3(0.47, 0.44, 0.43), 0.20, 0.022, 58, 96, 118), hair, Vector3(0, 0.23, 0))
	# firefighter helmet pushed back
	K.part(h, K.lathe([Vector2(0.0, 0.62), Vector2(0.17, 0.60), Vector2(0.27, 0.48), Vector2(0.29, 0.38), Vector2(0.41, 0.33), Vector2(0.41, 0.30), Vector2(0.0, 0.32)], 26, 2), coat, Vector3(0, -0.01, -0.04), Vector3(-14, 0, 0))
	K.part(h, K.plate([Vector2(0, -0.09), Vector2(0.09, -0.02), Vector2(0.08, 0.10), Vector2(-0.08, 0.10), Vector2(-0.09, -0.02)], 0.03, 0.01), ref, Vector3(0, 0.49, 0.225), Vector3(-26, 0, 0))
	H._arm(b, -1.0, Vector3(0.23, 0.73, 0), Vector3(0.10, -0.14, 0.08), Vector3(0.02, -0.14, 0.26), 0.080, coat, dark, "armR")
	var la := H._arm(b, 1.0, Vector3(0.23, 0.73, 0), Vector3(0.10, -0.13, 0.10), Vector3(0.03, -0.12, 0.34), 0.080, coat, dark, "armL")
	var w := K.pivot(la, Vector3(-0.02, -0.06, 0.40), Vector3.ZERO, "weapon")
	K.part(w, K.loft([Vector3(0, 0, -0.26), Vector3(0, 0, 0.20)], [0.080, 0.090], 12), dark)
	K.part(w, K.loft([Vector3(0, 0, 0.18), Vector3(0, 0, 0.40)], [0.062, 0.095], 12), K.mat(Color("c9a05a"), {"gloss": 0.6}))
	K.part(w, K.ell(Vector3(0.075, 0.075, 0.05)), fire, Vector3(0, 0, 0.42))
	K.part(w, K.crystal(0.055, 0.20, 0.05, 4), fire, Vector3(0, 0, 0.46), Vector3(90, 0, 0))
	return r

## 归灯：提灯的守塔人，灯塔帽
static func harborlight() -> Node3D:
	var q := _base(); var r: Node3D = q[0]; var b: Node3D = q[1]
	var coat := K.mat(Color("2f8f78"), {"rim": 0.45})
	var deep := K.mat(Color("1d5a5c"))
	var cream := K.mat(Color("f7f0dc"))
	var red := K.mat(Color("e0503f"))
	var gl := K.glow(Color("d8ffb0"), 2.0)
	var skin := _skin("f0c4a0")
	K.part(b, K.lathe([Vector2(0.0, 0.84), Vector2(0.17, 0.82), Vector2(0.20, 0.66), Vector2(0.22, 0.46), Vector2(0.31, 0.18), Vector2(0.37, 0.05), Vector2(0.33, 0.02), Vector2(0.0, 0.03)], 24, 3), coat)
	K.part(b, K.torus(0.355, 0.028, 32, 8), cream, Vector3(0, 0.065, 0))
	for k in 3:
		K.part(b, K.ell(Vector3(0.020, 0.020, 0.012)), K.mat(Color("ffd36a")), Vector3(0, 0.62 - k * 0.13, 0.205 + k * 0.028))
	K.part(b, K.torus(0.175, 0.072, 24, 10), cream, Vector3(0, 0.80, 0), Vector3(8, 0, 0))
	var h := K.pivot(b, Vector3(0, 0.84, 0), Vector3.ZERO, "head")
	K.part(h, K.rbox(Vector3(0.48, 0.45, 0.44), 0.205, 7), skin, Vector3(0, 0.23, 0))
	H._eyes(h, 0.222, 0.19, 0.098, Color("2a5a44"))
	var hair := K.mat(Color("c9743c"), {"rim": 0.5, "rim_col": Color("ffe0a8")})
	_brows(h, Color("8a4a24"), 0.28)
	K.part(h, K.cap(Vector3(0.48, 0.45, 0.44), 0.205, 0.024, 62, 104, 126), hair, Vector3(0, 0.23, 0))
	for s in [-1.0, 1.0]:
		K.part(h, K.loft([Vector3(0.21 * s, 0.20, 0.08), Vector3(0.27 * s, 0.04, 0.10), Vector3(0.24 * s, -0.14, 0.10)], [0.055, 0.060, 0.010], 9), hair)
	# the lighthouse hat
	K.part(h, K.lathe([Vector2(0.30, 0.44), Vector2(0.40, 0.40), Vector2(0.40, 0.37), Vector2(0.0, 0.38)], 28, 1), deep)
	K.part(h, K.lathe([Vector2(0.17, 0.62), Vector2(0.23, 0.42), Vector2(0.0, 0.42)], 22), cream)
	K.part(h, K.lathe([Vector2(0.196, 0.545), Vector2(0.212, 0.490), Vector2(0.0, 0.49)], 22), red)
	K.part(h, K.lathe([Vector2(0.115, 0.73), Vector2(0.125, 0.62), Vector2(0.0, 0.62)], 16), gl)
	K.part(h, K.lathe([Vector2(0.0, 0.86), Vector2(0.10, 0.78), Vector2(0.165, 0.73), Vector2(0.0, 0.73)], 18), red)
	H._arm(b, -1.0, Vector3(0.19, 0.72, 0), Vector3(0.11, -0.13, 0.04), Vector3(0.12, -0.18, 0.16), 0.070, coat, skin, "armR")
	var la := H._arm(b, 1.0, Vector3(0.19, 0.72, 0), Vector3(0.13, -0.08, 0.10), Vector3(0.15, 0.0, 0.28), 0.070, coat, skin, "armL")
	var w := K.pivot(la, Vector3(0.15, -0.02, 0.32), Vector3.ZERO, "weapon")
	K.part(w, K.torus(0.055, 0.014, 18, 6), deep, Vector3(0, -0.02, 0), Vector3(90, 0, 0))
	K.part(w, K.lathe([Vector2(0.0, -0.06), Vector2(0.12, -0.11), Vector2(0.0, -0.11)], 14), red)
	K.part(w, K.lathe([Vector2(0.085, -0.11), Vector2(0.10, -0.20), Vector2(0.085, -0.30), Vector2(0.0, -0.30)], 14, 2), gl)
	K.part(w, K.lathe([Vector2(0.115, -0.30), Vector2(0.125, -0.35), Vector2(0.0, -0.35)], 14), deep)
	for k in 4:
		var a: float = TAU * k / 4 + 0.78
		K.part(w, K.loft([Vector3(cos(a) * 0.105, -0.10, sin(a) * 0.105), Vector3(cos(a) * 0.115, -0.32, sin(a) * 0.115)], [0.012, 0.012], 6), deep)
	return r

## 裂岩：石头巨人，拳头比头大
static func bedrock() -> Node3D:
	var q := _base(); var r: Node3D = q[0]; var b: Node3D = q[1]
	var rock := K.mat(Color("a98a68"), {"flat": true, "rim": 0.35})
	var dark := K.mat(Color("6a5348"), {"flat": true})
	var moss := K.mat(Color("7fb85a"), {"rim": 0.3})
	var lava := K.glow(Color("ffb04a"), 1.9)
	for s in [-1.0, 1.0]:
		var leg := K.pivot(b, Vector3(0.18 * s, 0.32, 0), Vector3.ZERO, "legL" if s > 0 else "legR")
		K.part(leg, K.lathe([Vector2(0.10, 0.02), Vector2(0.14, -0.14), Vector2(0.17, -0.30), Vector2(0.0, -0.32)], 7), dark)
	K.part(b, K.lathe([Vector2(0.0, 1.00), Vector2(0.28, 0.97), Vector2(0.44, 0.80), Vector2(0.42, 0.58), Vector2(0.30, 0.34), Vector2(0.0, 0.30)], 8), rock, Vector3.ZERO, Vector3(0, 20, 0), Vector3(1.05, 1, 0.82))
	for k in 3:
		K.part(b, K.loft([Vector3(-0.16 + k * 0.15, 0.80 - k * 0.05, 0.35), Vector3(-0.10 + k * 0.12, 0.66, 0.375), Vector3(-0.12 + k * 0.13, 0.50, 0.34)], [0.012, 0.022, 0.008], 6), lava)
	K.part(b, K.ell(Vector3(0.26, 0.07, 0.20)), moss, Vector3(-0.10, 0.985, -0.06))
	for p in [[Vector3(0.36, 0.95, -0.05), 0.14, 24.0], [Vector3(-0.38, 0.93, -0.08), 0.12, -28.0], [Vector3(0.12, 1.0, -0.24), 0.15, 0.0]]:
		K.part(b, K.crystal(float(p[1]), float(p[1]) * 1.9, 0.10, 5), rock, p[0], Vector3(-14, 0, -float(p[2])))
	var h := K.pivot(b, Vector3(0, 0.90, 0.10), Vector3.ZERO, "head")
	K.part(h, K.rbox(Vector3(0.44, 0.38, 0.38), 0.09, 3), rock, Vector3(0, 0.18, 0.02))
	K.part(h, K.rbox(Vector3(0.48, 0.11, 0.14), 0.04, 3), dark, Vector3(0, 0.285, 0.165))
	for s in [-1.0, 1.0]:
		K.part(h, K.ell(Vector3(0.045, 0.036, 0.015)), lava, Vector3(0.10 * s, 0.19, 0.212))
	K.part(h, K.rbox(Vector3(0.30, 0.10, 0.10), 0.035, 3), dark, Vector3(0, 0.055, 0.19))
	K.part(h, K.ell(Vector3(0.18, 0.06, 0.15)), moss, Vector3(0.04, 0.375, 0))
	K.part(h, K.loft([Vector3(0.05, 0.40, 0), Vector3(0.08, 0.52, 0.02)], [0.012, 0.010], 6), moss)
	K.part(h, K.ell(Vector3(0.05, 0.025, 0.035)), moss, Vector3(0.115, 0.535, 0.02), Vector3(0, 0, 25))
	for s in [1.0, -1.0]:
		var a := K.pivot(b, Vector3(0.44 * s, 0.80, 0), Vector3.ZERO, "armL" if s > 0 else "armR")
		K.part(a, K.lathe([Vector2(0.0, 0.10), Vector2(0.13, 0.05), Vector2(0.14, -0.10), Vector2(0.10, -0.20), Vector2(0.0, -0.22)], 7), rock, Vector3(0.05 * s, -0.02, 0.03), Vector3(-24, 0, 12 * s))
		var f := K.pivot(a, Vector3(0.12 * s, -0.30, 0.22), Vector3.ZERO, "weapon" if s < 0 else "fist")
		K.part(f, K.rbox(Vector3(0.32, 0.32, 0.34), 0.08, 3), rock)
		for k in 3:
			K.part(f, K.rbox(Vector3(0.09, 0.12, 0.08), 0.03, 3), dark, Vector3((k - 1) * 0.10, 0.03, 0.175))
		K.part(f, K.torus(0.17, 0.018, 7, 5), lava, Vector3(0, 0.10, -0.10), Vector3(60, 0, 0))
	return r

## 疾雨：雨衣双枪
static func downpour() -> Node3D:
	var q := _base(); var r: Node3D = q[0]; var b: Node3D = q[1]
	var rain := K.mat(Color("ffd84a"), {"rim": 0.45, "gloss": 0.35})
	var navy := K.mat(Color("274a7a"))
	var blue := K.glow(Color("7fd8ff"), 1.8)
	var skin := _skin("f2c6a4")
	H._legs(b, navy, K.mat(Color("ff7a5a")), 0.105, 0.36, 0.082)
	K.part(b, K.lathe([Vector2(0.0, 0.84), Vector2(0.17, 0.82), Vector2(0.21, 0.66), Vector2(0.24, 0.48), Vector2(0.31, 0.32), Vector2(0.28, 0.31), Vector2(0.0, 0.34)], 24, 3), rain)
	K.part(b, K.rbox(Vector3(0.025, 0.42, 0.02), 0.008), navy, Vector3(0, 0.58, 0.225), Vector3(-10, 0, 0))
	for k in 2:
		K.part(b, K.ell(Vector3(0.022, 0.022, 0.014)), navy, Vector3(0.05, 0.66 - k * 0.16, 0.215 + k * 0.025))
	for s in [-1.0, 1.0]:
		K.part(b, K.rbox(Vector3(0.10, 0.20, 0.12), 0.035), navy, Vector3(0.26 * s, 0.42, 0.0), Vector3(0, 0, 10 * s))
	var h := K.pivot(b, Vector3(0, 0.80, 0), Vector3.ZERO, "head")
	K.part(h, K.rbox(Vector3(0.46, 0.43, 0.42), 0.19, 7), skin, Vector3(0, 0.23, 0))
	H._eyes(h, 0.212, 0.20, 0.095, Color("1f5a8a"))
	var hair := K.mat(Color("2f6fb8"), {"rim": 0.6, "rim_col": Color("bfeaff")})
	_brows(h, Color("1d4a80"), 0.285, 0.218)
	_locks(h, hair, [[-30, Vector3(-0.09, -0.13, 0.09), 0.075], [0, Vector3(-0.02, -0.13, 0.10), 0.075], [30, Vector3(0.09, -0.13, 0.09), 0.075]], 0.41, 0.13)
	K.part(h, K.cap(Vector3(0.50, 0.48, 0.47), 0.21, 0.045, 58, 122, 152), rain, Vector3(0, 0.24, -0.01))
	K.part(h, K.loft([Vector3(-0.24, 0.40, 0.10), Vector3(0, 0.50, 0.27), Vector3(0.24, 0.40, 0.10)], [Vector2(0.06, 0.018), Vector2(0.10, 0.020), Vector2(0.06, 0.018)], 10, Vector3.UP, 6), rain)
	K.part(h, K.loft([Vector3(0, 0.50, -0.14), Vector3(0, 0.56, -0.26), Vector3(0, 0.50, -0.38)], [0.13, 0.08, 0.010], 10), rain)
	for s in [1.0, -1.0]:
		var a := H._arm(b, s, Vector3(0.21, 0.71, 0), Vector3(0.12, -0.10, 0.08), Vector3(0.10, -0.07, 0.28), 0.074, rain, skin, "armL" if s > 0 else "armR")
		var w := K.pivot(a, Vector3(0.10 * s, -0.02, 0.32), Vector3.ZERO, "weapon" if s > 0 else "gun2")
		K.part(w, K.rbox(Vector3(0.085, 0.13, 0.26), 0.035), navy, Vector3(0, 0.02, 0.04))
		K.part(w, K.rbox(Vector3(0.05, 0.15, 0.07), 0.02), navy, Vector3(0, -0.10, -0.03))
		K.part(w, K.loft([Vector3(0, 0.04, 0.14), Vector3(0, 0.04, 0.34)], [0.036, 0.030], 9), K.mat(Color("cfe0f4"), {"gloss": 0.7}))
		K.part(w, K.torus(0.040, 0.012, 16, 6), blue, Vector3(0, 0.04, 0.30), Vector3(90, 0, 0))
		K.part(w, K.rbox(Vector3(0.09, 0.035, 0.18), 0.012), blue, Vector3(0, 0.05, 0.03))
	return r

## 旗语：指挥帽和一面大旗
static func banner() -> Node3D:
	var q := _base(); var r: Node3D = q[0]; var b: Node3D = q[1]
	var coat := K.mat(Color("c93a68"), {"rim": 0.45})
	var white := K.mat(Color("fbf3f6"))
	var gold := K.mat(Color("ffd066"), {"gloss": 0.6})
	var dark := K.mat(Color("3a2348"))
	var skin := _skin("d9a07a")
	H._legs(b, white, dark, 0.10, 0.38, 0.078)
	K.part(b, K.rbox(Vector3(0.40, 0.46, 0.29), 0.12, 6), coat, Vector3(0, 0.58, 0))
	for y in [0.52, 0.62, 0.72]:
		K.part(b, K.rbox(Vector3(0.26, 0.028, 0.02), 0.01), gold, Vector3(0, y, 0.150))
	K.part(b, K.rbox(Vector3(0.42, 0.075, 0.31), 0.03), dark, Vector3(0, 0.41, 0))
	K.part(b, K.loft([Vector3(0.17, 0.78, 0.13), Vector3(0.0, 0.60, 0.165), Vector3(-0.18, 0.42, 0.13)], [Vector2(0.040, 0.014), Vector2(0.040, 0.014), Vector2(0.040, 0.014)], 8, Vector3(0, 0, 1)), white)
	for s in [-1.0, 1.0]:
		K.part(b, K.rbox(Vector3(0.17, 0.05, 0.20), 0.022), gold, Vector3(0.22 * s, 0.80, 0))
	K.part(b, K.loft([Vector3(-0.10, 0.44, -0.12), Vector3(-0.12, 0.28, -0.18), Vector3(-0.11, 0.14, -0.20)], [Vector2(0.09, 0.03), Vector2(0.08, 0.025), Vector2(0.03, 0.01)], 8), coat)
	K.part(b, K.loft([Vector3(0.10, 0.44, -0.12), Vector3(0.12, 0.28, -0.18), Vector3(0.11, 0.14, -0.20)], [Vector2(0.09, 0.03), Vector2(0.08, 0.025), Vector2(0.03, 0.01)], 8), coat)
	var h := K.pivot(b, Vector3(0, 0.82, 0), Vector3.ZERO, "head")
	K.part(h, K.rbox(Vector3(0.47, 0.44, 0.43), 0.20, 7), skin, Vector3(0, 0.23, 0))
	H._eyes(h, 0.216, 0.19, 0.096, Color("6a1f3a"))
	var hair := K.mat(Color("f4e6ea"), {"rim": 0.6})
	_brows(h, Color("c8b4bc"), 0.275, 0.220)
	K.part(h, K.cap(Vector3(0.47, 0.44, 0.43), 0.20, 0.024, 64, 106, 128), hair, Vector3(0, 0.23, 0))
	K.part(h, K.loft([Vector3(0.18, 0.18, -0.10), Vector3(0.24, -0.04, -0.10), Vector3(0.18, -0.26, -0.02)], [0.075, 0.075, 0.010], 9), hair)
	# marching cap with a plume
	K.part(h, K.lathe([Vector2(0.0, 0.70), Vector2(0.235, 0.69), Vector2(0.245, 0.66), Vector2(0.235, 0.42), Vector2(0.0, 0.42)], 26), coat)
	K.part(h, K.torus(0.238, 0.024, 28, 8), gold, Vector3(0, 0.44, 0))
	K.part(h, K.loft([Vector3(-0.17, 0.42, 0.19), Vector3(0, 0.41, 0.34), Vector3(0.17, 0.42, 0.19)], [Vector2(0.05, 0.012), Vector2(0.075, 0.014), Vector2(0.05, 0.012)], 8, Vector3.UP, 5), dark)
	K.part(h, K.plate(K.star_poly(5, 0.075, 0.034), 0.025, 0.008), gold, Vector3(0, 0.56, 0.245))
	K.part(h, K.loft([Vector3(0, 0.66, 0.16), Vector3(0, 0.86, 0.14), Vector3(0, 1.0, 0.04), Vector3(0, 0.98, -0.10)], [0.045, 0.070, 0.055, 0.006], 9), white)
	H._arm(b, 1.0, Vector3(0.21, 0.73, 0), Vector3(0.12, -0.12, 0.06), Vector3(0.12, -0.12, 0.24), 0.070, coat, white, "armL")
	var ra := H._arm(b, -1.0, Vector3(0.21, 0.73, 0), Vector3(0.12, -0.10, 0.06), Vector3(0.12, -0.08, 0.22), 0.070, coat, white, "armR")
	var w := K.pivot(ra, Vector3(-0.13, -0.08, 0.25), Vector3(4, 0, 6), "weapon")
	K.part(w, K.loft([Vector3(0, -0.60, 0), Vector3(0, 1.0, 0)], [0.024, 0.024], 8, Vector3(0, 0, 1), 1), gold)
	K.part(w, K.crystal(0.05, 0.13, 0.05, 5), gold, Vector3(0, 1.05, 0))
	var P := []
	for i in 9:
		var row := PackedVector3Array()
		var k: float = float(i) / 8.0
		for j in 5:
			var y: float = 0.96 - 0.44 * float(j) / 4.0
			row.append(Vector3(-0.02 - 0.62 * k, y - 0.05 * k + (0.0 if i < 8 else 0.0), 0.075 * sin(k * 5.2) * k))
		P.append(row)
	var cloth := K.mat(Color("ff5a92"), {"emit": 0.12, "rim": 0.2})
	K.part(w, K.surf(P, false, false), cloth)
	K.part(w, K.surf(P, false, true), cloth)
	K.part(w, K.plate(K.star_poly(4, 0.13, 0.05), 0.03, 0.01), K.mat(Color("fff2c8"), {"emit": 0.5}), Vector3(-0.30, 0.71, 0.07))
	return r
