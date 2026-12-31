extends "res://view/modes/mode_view.gd"
## 空投大乱斗 (game/objectives/crates.gd): the crates with their parachutes, a ring that fills while one falls or is being opened, a column of
## light over it, the crown over the health bar of the one who wears it; under the score the quarter with the landings still to come
const Model := preload("res://toy/throne_model.gd")
const GOLD := Color("ffc94f")
const NAMES := ["上", "中", "下"]

var boxes := {}              # id of a crate -> {"n", "chute", "ring", "beam"}
var halo: MeshInstance3D       # gold under the feet of the one with the crown
var _pop := 0.0
var _of = null

func build() -> void:
	boxes = {}
	halo = ring(Vector2.ZERO, 62.0, 4, GOLD, 0.05)
	halo.visible = false
	for i in 3:
		lamp(o.spots[i], 1.8, GOLD, 0.7 if i == 1 else 0.5, 4.5)
		if vw.fine == null:             # the new look has them painted on the ground
			ring(o.spots[i], o.DROP_R, 5, Color("ffe9a8"), 0.028)

func _box(c: Dictionary) -> Dictionary:
	var big: bool = c["big"]
	var n: Node3D = vw.fine.crate() if vw.fine != null else Model.crate()
	vw.arena.add_child(n)
	var chute := Model.chute()
	n.add_child(chute)
	n.scale = Vector3.ONE * (1.55 if big else 1.05)
	var beam: MeshInstance3D = K.part(vw.arena, K.lathe([Vector2(0.42 if big else 0.26, 7.0), Vector2(0.60 if big else 0.38, 0.0)], 20), K.add_glow(Color(1.0, 0.8, 0.35, 0.12 if big else 0.09), 1.0))
	beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	beam.position = vw.p3(c["pos"])
	return {"n": n, "chute": chute, "ring": ring(c["pos"], o.DROP_R, 0, GOLD, 0.045), "beam": beam}

func sync(d: float) -> void:
	var t: float = vw.tt
	var there := {}
	for c in o.crates:
		var id: int = c["id"]
		there[id] = true
		if not boxes.has(id):
			boxes[id] = _box(c)
		var e: Dictionary = boxes[id]
		var k: float = clampf(float(c["t"]) / o.WARN, 0.0, 1.0)
		var down: bool = o.landed(c)
		var since: float = float(c["t"]) - o.WARN
		var n: Node3D = e["n"]
		var hop: float = absf(sin(minf(since, 0.5) * TAU)) * 0.22 * (1.0 - since * 2.0) if down and since < 0.5 else 0.0
		n.position = vw.p3(c["pos"], 12.0 * (1.0 - k) + hop)
		n.rotation = Vector3(0, 0.35, 0) if down else Vector3(sin(t * 1.9 + id) * 0.06, 0.35 + sin(t * 1.1 + id) * 0.3, cos(t * 1.6 + id) * 0.06)
		var ch: Node3D = e["chute"]
		ch.visible = since < 0.33
		ch.scale = Vector3.ONE * (maxf(0.001, 1.0 - since * 3.0) if down else 1.0)
		var by: int = int(c["by"])
		var m: ShaderMaterial = (e["ring"] as MeshInstance3D).material_override
		m.set_shader_parameter("t", t)
		m.set_shader_parameter("boost", 1.1 if vw.fine != null else 1.4)
		m.set_shader_parameter("k", clampf(maxf(float(c["hold"][0]), float(c["hold"][1])) / o.HOLD, 0.0, 1.0) if down else k)
		# held up: it blinks between the two sides
		m.set_shader_parameter("col", GOLD if not down or by == -1 else vw.side_col(by if by < 2 else int(fmod(t, 0.5) < 0.25)))
	for id in boxes.keys():
		if not there.has(id):
			for x in ["n", "ring", "beam"]:
				(boxes[id][x] as Node).queue_free()
			boxes.erase(id)
	var w = o.crown
	if w != _of:
		_of = w
		_pop = 0.0
	_pop = minf(1.0, _pop + d * 2.6)
	halo.visible = _crowned() != null
	if halo.visible:
		halo.position = vw.p3(w.position, 0.05)
		(halo.material_override as ShaderMaterial).set_shader_parameter("t", t)

## the one with the crown, if he is there to be seen
func _crowned():
	var w = o.crown
	return w if w != null and not w.dead and vw._seen(w) else null

const PEAKS := [Vector2(-15, 0), Vector2(-17, -15), Vector2(-7, -8), Vector2(0, -20), Vector2(7, -8), Vector2(17, -15), Vector2(15, 0)]
func _crown(ctl: CanvasItem, at: Vector2, k: float) -> void:
	for q in [[Tok.BG0, 4.0], [GOLD, 0.0]]:
		var pts := PackedVector2Array()
		for p in PEAKS:
			pts.append(at + p * k + (p - Vector2(0, -8)).normalized() * float(q[1]))
		ctl.draw_colored_polygon(pts, q[0])
	for x in [Vector2(-17, -16), Vector2(0, -21), Vector2(17, -16)]:
		ctl.draw_circle(at + x * k, 2.6 * k, Color("fff3c4"))

func _state(c: Dictionary) -> String:
	if not o.landed(c):
		return "%d 秒" % int(ceil(o.WARN - float(c["t"])))
	match int(c["by"]):
		-1: return "可以打开"
		2: return "双方在抢"
	return "我方在开" if int(c["by"]) == me() else "对手在开"

func words() -> void:
	var list := []
	for c in o.crates:
		var by: int = int(c["by"])
		list.append([c["pos"], NAMES[int(c["spot"])], GOLD if by in [-1, 2] else vw.side_col(by).lightened(0.2), ("大空投 " if c["big"] else "空投 ") + _state(c), o.DROP_R])
	vw._mark_points(list)
	# over his health bar, where nothing hides it; it drops into place
	var w = _crowned()
	if w != null:
		var u: float = 1.0 - pow(1.0 - _pop, 3.0)
		var at: Vector2 = vw._bar_at(w, 76.0) + Vector2(30, -9 - 40.0 * (1.0 - u))
		_crown(vw.bars, at, 1.0 + 0.5 * (1.0 - u))
		if w.team != me():
			vw._label(at + Vector2(17, 0), "2 分", 40, 16, GOLD)

func mini(m: Control, c: Vector2, k: float) -> void:
	for p in o.spots:
		m.draw_arc(c + p * k, 5.0, 0, TAU, 16, Tok.a(GOLD, 0.35), 1.5)
	var beat: float = 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.008)
	for q in o.crates:
		var at: Vector2 = c + q["pos"] * k
		var z: float = 5.0 if q["big"] else 3.5
		if not o.landed(q):
			m.draw_arc(at, z + 5.0 + 3.0 * beat, 0, TAU, 20, Tok.a(GOLD, 1.0 - 0.5 * beat), 2.0)
		m.draw_rect(Rect2(at - Vector2(z + 1, z + 1), Vector2(z + 1, z + 1) * 2.0), Tok.BG0)
		m.draw_rect(Rect2(at - Vector2(z, z), Vector2(z, z) * 2.0), GOLD if int(q["by"]) in [-1, 2] else col(int(q["by"])))
	var w = _crowned()
	if w != null:
		m.draw_arc(c + w.position * k, 7.5, 0, TAU, 16, GOLD, 2.5)

func flat(o2: Node2D, tick: float) -> void:
	for p in o.spots:
		o2.draw_arc(p, o.DROP_R, 0, TAU, 48, Tok.a(GOLD, 0.25), 3.0)
	for c in o.crates:
		var p: Vector2 = c["pos"]
		var by: int = int(c["by"])
		var cc: Color = GOLD if by in [-1, 2] else col(by)
		var down: bool = o.landed(c)
		var k: float = maxf(float(c["hold"][0]), float(c["hold"][1])) / o.HOLD if down else float(c["t"]) / o.WARN
		o2.draw_circle(p, o.DROP_R, Tok.a(cc, 0.12))
		o2.draw_arc(p, o.DROP_R, -PI / 2, -PI / 2 + TAU * clampf(k, 0.0, 1.0), 48, cc, 5.0)
		if down:
			var z := Vector2.ONE * (36.0 if c["big"] else 24.0)
			o2.draw_rect(Rect2(p - z, z * 2.0), GOLD)
			o2.draw_rect(Rect2(p - z, z * 2.0), TokW.BG0, false, 5.0)
	var w = _crowned()
	if w != null:
		_crown(o2, w.position + Vector2(0, -78 + sin(tick * 3.0) * 3.0), 1.4)

## the quarter from left to right: two small squares = one crate above and one below, a large one = the big crate
func bar(ctl: Control, cx: float, y: float) -> void:
	if o.overtime:
		return
	var q := Rect2(cx - 170, y + 6, 340, 4)
	var now: float = clampf(gm.rounds.phase_t / o.QUARTER, 0.0, 1.0) if gm.rounds.phase == "live" else 0.0
	strip(ctl, q, now, Tok.a(Tok.T1, 0.65))
	for w in o.WAVES:
		var u: float = float(w[0]) / o.QUARTER
		var x: float = q.position.x + q.size.x * u
		var soon: bool = now < u and u - now <= o.WARN / o.QUARTER
		var c: Color = Tok.a(Tok.T1, 0.30) if now >= u else (GOLD.lightened(0.4) if soon and fmod(Time.get_ticks_msec() * 0.001, 0.5) < 0.25 else GOLD)
		for z in ([[0.0, 8.0]] if w[1] == "big" else [[-6.0, 4.5], [6.0, 4.5]]):
			var at := Vector2(x, q.position.y + 2.0 + float(z[0]))
			ctl.draw_rect(Rect2(at - Vector2.ONE * (float(z[1]) + 2.0), Vector2.ONE * (float(z[1]) + 2.0) * 2.0), Tok.BG0)
			ctl.draw_rect(Rect2(at - Vector2.ONE * float(z[1]), Vector2.ONE * float(z[1]) * 2.0), c)
