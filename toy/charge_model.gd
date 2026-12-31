extends RefCounted
## 充能战的模型：电池、大炮（炮身会后坐，4 格电量灯）、中间出电池的井盖。view/modes/charge_view.gd 使用。
const K := preload("res://toy/kit.gd")

static func _m(c: String, fine: bool, o := {}) -> ShaderMaterial:
	var q := {"rim": 0.15 if fine else 0.4, "gloss": 0.35}
	if fine:
		q["shade"] = Color(0.50, 0.51, 0.58)
	q.merge(o, true)
	return K.mat(Color(c), q)

## a fat toy battery standing on its end, 0.6 high
static func cell(fine: bool) -> Node3D:
	var n := Node3D.new()
	K.part(n, K.lathe([Vector2(0, 0.42), Vector2(0.17, 0.42), Vector2(0.20, 0.39), Vector2(0.20, 0.05), Vector2(0.17, 0.0), Vector2(0, 0.0)], 18), _m("e0a312" if fine else "ffc21f", fine, {"gloss": 0.4} if fine else {"emit": 0.22, "emit_col": Color("ffb400"), "gloss": 0.7}))
	K.part(n, K.lathe([Vector2(0.203, 0.17), Vector2(0.207, 0.16), Vector2(0.207, 0.05), Vector2(0.18, 0.0), Vector2(0, -0.004)], 18), _m("26272d", fine, {"gloss": 0.7}))
	K.part(n, K.lathe([Vector2(0, 0.50), Vector2(0.075, 0.50), Vector2(0.085, 0.48), Vector2(0.085, 0.41)], 14), _m("8f919a" if fine else "d9dbe2", fine, {"gloss": 0.6}))
	K.part(n, K.plate([Vector2(0.02, 0.13), Vector2(-0.07, -0.01), Vector2(-0.005, -0.01), Vector2(-0.02, -0.13), Vector2(0.07, 0.02), Vector2(0.005, 0.02)], 0.02, 0.004), K.glow(Color("fff6d8"), 0.9 if fine else 1.2), Vector3(0, 0.28, 0.205), Vector3.ZERO, Vector3.ONE * 1.25)
	return K.fuse(n)

## faces +x. Children the view moves: barrel (kicks back), slot0..3 (the lamps of the charge; the material is set there)
static func cannon(c: Color, fine: bool) -> Node3D:
	var n := Node3D.new()
	var steel := _m("6c6e77" if fine else "8b8d96", fine)
	var dark := _m("3a3b42", fine)
	var brass := _m("c9a24a", fine, {"gloss": 0.7})
	var paint := K.mat(c.darkened(0.12), {"rim": 0.25, "gloss": 0.5, "shade": Color(0.50, 0.51, 0.58)} if fine else {"rim": 0.45, "gloss": 0.5})
	K.part(n, K.lathe([Vector2(0, 0.20), Vector2(0.86, 0.20), Vector2(0.96, 0.14), Vector2(1.0, 0.0)], 8), dark)
	K.part(n, K.torus(0.90, 0.030, 8, 6), K.glow(c, 1.3), Vector3(0, 0.19, 0))
	for sz in [-1.0, 1.0]:                        # the two cheeks that hold the barrel
		K.part(n, K.plate([Vector2(-0.42, -0.30), Vector2(0.42, -0.30), Vector2(0.30, 0.22), Vector2(0.06, 0.40), Vector2(-0.18, 0.40), Vector2(-0.40, 0.10)], 0.16, 0.03), paint, Vector3(0, 0.50, 0.42 * sz))
		K.part(n, K.lathe([Vector2(0, 0.06), Vector2(0.13, 0.06), Vector2(0.15, 0.0)], 12), brass, Vector3(-0.06, 0.74, 0.50 * sz), Vector3(90 * sz, 0, 0))
	var b := K.pivot(n, Vector3(-0.06, 0.76, 0), Vector3(0, 0, 24), "barrel")
	K.part(b, K.lathe([Vector2(0.0, 1.30), Vector2(0.21, 1.30), Vector2(0.30, 1.28), Vector2(0.32, 1.16), Vector2(0.25, 1.10), Vector2(0.27, 0.40), Vector2(0.33, 0.10), Vector2(0.34, -0.22), Vector2(0.26, -0.42), Vector2(0.10, -0.50), Vector2(0, -0.50)], 22), steel, Vector3.ZERO, Vector3(0, 0, -90))
	K.part(b, K.lathe([Vector2(0.0, 0.02), Vector2(0.20, 0.0)], 18), K.glow(Color("0b0b0e"), 1.0), Vector3(1.30, 0, 0), Vector3(0, 0, -90))
	for x in [0.36, 0.86]:
		K.part(b, K.torus(0.29, 0.045, 24, 8), paint, Vector3(x, 0, 0), Vector3(0, 0, 90))
	K.part(b, K.torus(0.34, 0.05, 24, 8), brass, Vector3(-0.05, 0, 0), Vector3(0, 0, 90))
	for i in 4:                                   # four sockets behind it, one per battery
		var p := Vector3(-0.66, 0.20, -0.48 + 0.32 * i)
		K.part(n, K.lathe([Vector2(0, 0.46), Vector2(0.10, 0.46), Vector2(0.125, 0.42), Vector2(0.125, 0.0)], 12), dark, p)
		var s := K.part(n, K.lathe([Vector2(0, 0.385), Vector2(0.135, 0.385), Vector2(0.135, 0.07), Vector2(0, 0.07)], 12), K.glow(Color("4a4b52"), 0.5), p)
		s.name = "slot%d" % i
		s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return K.fuse(n, ["slot0", "slot1", "slot2", "slot3"])

## the shell of the cannon
static func shell(c: Color) -> Node3D:
	var n := Node3D.new()
	K.part(n, K.ell(Vector3(0.30, 0.30, 0.30), 18, 12), K.glow(c.lightened(0.45), 1.5))
	K.part(n, K.loft([Vector3(-1.5, 0, 0), Vector3(-0.6, 0, 0), Vector3(0, 0, 0)], [0.02, 0.16, 0.27], 10, Vector3.UP, 2), K.add_glow(Color(c, 0.5), 1.2))
	return n

## the hatch in the middle, flat enough to walk over. Child "lid" glows
static func hatch(fine: bool) -> Node3D:
	var n := Node3D.new()
	K.part(n, K.lathe([Vector2(0, 0.05), Vector2(0.52, 0.05), Vector2(0.60, 0.035), Vector2(0.64, 0.0)], 24), _m("4a4b52", fine))
	K.part(n, K.torus(0.55, 0.030, 32, 6), _m("c9a24a", fine), Vector3(0, 0.05, 0))
	for i in 8:
		var a: float = TAU * i / 8.0
		K.part(n, K.rbox(Vector3(0.10, 0.02, 0.05), 0.008), K.glow(Color("ffc21f"), 1.1), Vector3(cos(a) * 0.44, 0.058, sin(a) * 0.44), Vector3(0, -rad_to_deg(a), 0))
	var l := K.part(n, K.lathe([Vector2(0, 0.012), Vector2(0.30, 0.012), Vector2(0.32, 0.0)], 24), K.glow(Color("ffb400"), 0.8), Vector3(0, 0.05, 0))
	l.name = "lid"
	return K.fuse(n, ["lid"])
