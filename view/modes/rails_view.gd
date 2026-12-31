extends "res://view/modes/mode_view.gd"
## 双路推车 (game/objectives/rails.gd): two carts in the colours of their sides, the lamps of a track light up behind its cart
const CartModel := preload("res://toy/cart_model.gd")
const LAMPS := 34

var carts: Array = []        # per side {"n", "cart", "ring", "m", "gem", "lamps", "light", "way", "s"}

func build() -> void:
	carts = []
	for tm in 2:
		var c: Color = vw.side_col(tm)
		var n := K.pivot(vw.arena, vw.p3(o.cart(tm)))
		var q := ring(Vector2.ZERO, o.radius(), 4, c, 0.024, n)
		var cart: Node3D = vw.fine.cart() if vw.fine != null else CartModel.cart()
		n.add_child(cart)
		cart.rotation.y = -o.way(tm).angle()
		var fm: ShaderMaterial = K.mat(Color.WHITE, {"emit": 0.35}).duplicate()
		fm.set_shader_parameter("base", c)
		fm.set_shader_parameter("emit_col", c)
		for mi in cart.get_node("flag").get_children():
			(mi as MeshInstance3D).material_override = fm
		for mi in cart.find_children("*", "MeshInstance3D", true, false):
			(mi as MeshInstance3D).layers = 2
		var gem = vw.fine.gem_m if vw.fine != null else null
		if gem != null:
			gem.set_shader_parameter("own", c)
		if vw.fine == null:
			_bed(tm)
		var gate: Node3D = vw.fine.gate(c) if vw.fine != null else CartModel.gate(c)
		gate.position = vw.p3(o.point(tm, o.length))
		gate.rotation.y = -(o.point(tm, o.length - 20.0) - o.point(tm, o.length)).angle()
		vw.arena.add_child(gate)
		carts.append({"n": n, "cart": cart, "ring": q, "m": q.material_override, "gem": gem, "lamps": _lamps(tm), "light": lamp(o.cart(tm), 2.0, c.lerp(Color.WHITE, 0.5), 0.8, 4.5), "way": 0.0, "s": o.s[tm]})

func _bed(tm: int) -> void:
	var bed := K.mat(Color("4a4390"), {"rim": 0.0, "line": 0.0})
	for i in range(1, o.pts.size()):
		var a: Vector2 = o.pts[i - 1] * gm.turn(tm)
		var b: Vector2 = o.pts[i] * gm.turn(tm)
		var seg := K.part(vw.arena, K.rbox(Vector3(a.distance_to(b) * U + 0.05, 0.02, 0.62), 0.008), bed, vw.p3((a + b) * 0.5, 0.008))
		seg.rotation.y = -(b - a).angle()
		seg.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func _lamps(tm: int) -> MultiMesh:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = K.rbox(Vector3(0.07, 0.03, 0.34), 0.015)
	mm.instance_count = LAMPS
	for i in LAMPS:
		var v: float = o.length * float(i) / float(LAMPS - 1)
		var dv: Vector2 = o.point(tm, v + 5.0) - o.point(tm, v - 5.0)
		mm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, -dv.angle()), vw.p3(o.point(tm, v), 0.035)))
		mm.set_instance_color(i, vw._lamp_off())
	var li := MultiMeshInstance3D.new()
	li.multimesh = mm
	li.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var lm := StandardMaterial3D.new()
	lm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	lm.vertex_color_use_as_albedo = true
	li.material_override = lm
	vw.arena.add_child(li)
	return mm

func sync(d: float) -> void:
	for tm in carts.size():
		var e: Dictionary = carts[tm]
		var c: Color = vw.side_col(tm)
		var st: int = o.state[tm] if gm.rounds.phase == "live" else 0
		(e["n"] as Node3D).position = vw.p3(o.cart(tm))
		(e["light"] as Node3D).position = vw.p3(o.cart(tm), 2.0)
		e["way"] += (o.s[tm] - e["s"]) * U / 0.24
		e["s"] = o.s[tm]
		var cart: Node3D = e["cart"]
		cart.rotation.y = lerp_angle(cart.rotation.y, -o.way(tm).angle(), 1.0 - exp(-6.0 * d))
		for i in 4:
			(cart.get_node("wheel%d" % i) as Node3D).rotation.z = -float(e["way"])
		var cr := cart.get_node("crystal") as Node3D
		cr.rotation.y = vw.tt * 0.9
		cr.position.y = (1.12 if vw.fine == null else 1.24) + sin(vw.tt * 1.7 + tm) * 0.05
		(cart.get_node("flag") as Node3D).rotation.y = sin(vw.tt * 3.4 + tm) * 0.22
		var m: ShaderMaterial = e["m"]
		var cc: Color = Color("ffd23c") if st == 2 and fmod(vw.tt, 0.5) < 0.25 else c          # held up: the circle blinks yellow
		m.set_shader_parameter("col", Color(cc, 1.0 if st > 0 else 0.55))
		m.set_shader_parameter("t", vw.tt * (0.5 if st == 2 else 1.0))
		m.set_shader_parameter("k", o.way(tm).angle())
		m.set_shader_parameter("k2", 1.0 if st > 0 else 0.0)
		m.set_shader_parameter("boost", 1.05 if vw.fine != null else 1.5)
		if e["gem"] != null:
			(e["gem"] as ShaderMaterial).set_shader_parameter("t", vw.tt)
		for i in LAMPS:
			(e["lamps"] as MultiMesh).set_instance_color(i, c.lightened(0.1) if float(i) / float(LAMPS - 1) <= o.progress(tm) else vw._lamp_off())

func _state(tm: int) -> String:
	return "%d%%  %s" % [int(o.progress(tm) * 100.0), ["没人推", "前进", "被拦住"][o.state[tm]]]

func words() -> void:
	var list := []
	for tm in [me(), 1 - me()]:
		list.append([o.cart(tm), "我方" if tm == me() else "对手", vw.side_col(tm).lightened(0.2), _state(tm) if gm.rounds.phase == "live" else "%d%%" % int(o.progress(tm) * 100.0), o.radius()])
	vw._mark_points(list)

func mini(m: Control, c: Vector2, k: float) -> void:
	for tm in 2:
		var pl := PackedVector2Array()
		for q in o.pts:
			pl.append(c + q * gm.turn(tm) * k)
		m.draw_polyline(pl, Tok.a(col(tm), 0.45), 2.0)
		m.draw_circle(pl[pl.size() - 1], 3.0, col(tm))
		var p: Vector2 = c + o.cart(tm) * k
		m.draw_rect(Rect2(p - Vector2(6, 4.5), Vector2(12, 9)), Tok.BG0)
		m.draw_rect(Rect2(p - Vector2(5, 3.5), Vector2(10, 7)), col(tm))

func flat(o2: Node2D, _tick: float) -> void:
	for tm in 2:
		var pl := PackedVector2Array()
		for q in o.pts:
			pl.append(q * gm.turn(tm))
		o2.draw_polyline(pl, Tok.a(col(tm), 0.4), 10.0)
		var e: Vector2 = o.point(tm, o.length)
		o2.draw_line(e + Vector2(0, -80), e + Vector2(0, 80), col(tm), 8.0)
		o2.draw_arc(o.cart(tm), o.radius(), 0, TAU, 64, Tok.a(col(tm), 0.9 if o.state[tm] > 0 else 0.45), 4.0)
		o2.draw_set_transform(o.cart(tm), o.way(tm).angle())
		o2.draw_rect(Rect2(-70, -42, 140, 84), TokW.BG1)
		o2.draw_rect(Rect2(-60, -34, 120, 68), col(tm))
		o2.draw_rect(Rect2(-70, -42, 140, 84), TokW.T1, false, 3.0)
		o2.draw_set_transform(Vector2.ZERO)

## the two tracks one above the other, as they lie on the map: side 0 runs to the right, side 1 to the left
func bar(ctl: Control, cx: float, y: float) -> void:
	for tm in 2:
		var q := Rect2(cx - 170, y + tm * 14.0, 340, 8)
		strip(ctl, q, o.progress(tm), col(tm), tm == 1)
		for i in [1, 2]:
			ctl.draw_rect(Rect2(q.position.x + q.size.x * i / 3.0 - 1.0, q.position.y, 2, q.size.y), Tok.a(Tok.BG0, 0.8))
		var x: float = q.position.x + q.size.x * (o.progress(tm) if tm == 0 else 1.0 - o.progress(tm))
		ctl.draw_circle(Vector2(x, q.position.y + 4.0), 8.0, Tok.BG0)
		ctl.draw_circle(Vector2(x, q.position.y + 4.0), 6.0, TokW.WARN if o.state[tm] == 2 and gm.rounds.phase == "live" else col(tm))
