extends "res://view/modes/mode_view.gd"
## 充能战 (game/objectives/charge.gd): the two cannons with four lamps each, batteries on the ground and on the backs, the shell that flies
## across the arena
const Model := preload("res://toy/charge_model.gd")
const GOLD := Color("ffc21f")

var guns: Array = []         # per side {"n", "barrel", "slots", "ring", "kick", "light", "fired"}
var hatch: Node3D
var ground := {}             # id of a battery -> its node
var backs := {}              # uid of a hero -> the three batteries on his back
var shells: Array = []       # a node per side
var boom := [1.0, 1.0]       # the hit at that side's cannon: 0 .. 1
var bars_q := {}             # uid -> ring that fills while he pulls one out

func build() -> void:
	guns = []
	ground = {}
	backs = {}
	bars_q = {}
	shells = []
	hatch = Model.hatch(vw.fine != null)
	vw.arena.add_child(hatch)
	lamp(Vector2.ZERO, 1.6, GOLD, 0.6, 4.0)
	for tm in 2:
		var c: Color = vw.side_col(tm)
		var p: Vector2 = o.cannon(tm)
		var n := Model.cannon(c, vw.fine != null)
		vw.arena.add_child(n)
		n.position = vw.p3(p)
		n.rotation.y = 0.0 if p.x < 0.0 else PI
		var slots := []
		for i in 4:
			var m := K.glow(GOLD, 1.5).duplicate()
			(n.get_node("slot%d" % i) as MeshInstance3D).material_override = m
			slots.append(m)
		var q := ring(p, o.spot_r, 4, c, 0.028)
		guns.append({"n": n, "barrel": n.get_node("barrel"), "slots": slots, "ring": q.material_override, "kick": 0.0, "light": lamp(p, 1.8, c.lerp(Color.WHITE, 0.4), 0.8, 5.0), "fired": o.fired[tm]})
		var s := Model.shell(c)
		s.visible = false
		vw.arena.add_child(s)
		shells.append(s)

func _cell(parent: Node3D) -> Node3D:
	var n := Model.cell(vw.fine != null)
	parent.add_child(n)
	return n

func sync(d: float) -> void:
	var t: float = vw.tt
	# the next battery is on its way: the lid gets brighter
	var wait: float = clampf(1.0 - (o._next - gm.rounds.phase_t) / o.EVERY, 0.0, 1.0) if gm.rounds.phase == "live" else 0.0
	(hatch.get_node("lid") as Node3D).scale = Vector3.ONE * (0.55 + 0.45 * wait)
	# on the ground
	var there := {}
	for c in o.cells:
		var id: int = c["id"]
		there[id] = true
		if not ground.has(id):
			var n := Node3D.new()
			vw.arena.add_child(n)
			var body := _cell(n)
			body.scale = Vector3.ONE * 1.25
			var q := ring(Vector2.ZERO, 42.0, 5, GOLD, 0.04, n)
			ground[id] = [n, body, q.material_override]
		var e: Array = ground[id]
		var k: float = clampf(float(c["t"]) / o.POP, 0.0, 1.0)
		(e[0] as Node3D).position = vw.p3((c["from"] as Vector2).lerp(c["pos"], k))
		(e[1] as Node3D).position.y = 0.10 + sin(k * PI) * 1.5 + 0.06 * sin(t * 2.6 + id)
		(e[1] as Node3D).rotation = Vector3(0.0, t * 1.6 + id, 0.0) + Vector3((1.0 - k) * 7.0, 0, 0)
		(e[2] as ShaderMaterial).set_shader_parameter("t", t)
	for id in ground.keys():
		if not there.has(id):
			(ground[id][0] as Node).queue_free()
			ground.erase(id)
	# on the backs; words() counts them once more under the feet
	for h in gm.heroes:
		var n: int = o.carried(h)
		if not backs.has(h.uid):
			var p := Node3D.new()
			vw.arena.add_child(p)
			var list := []
			for i in 3:
				var b := _cell(p)
				b.scale = Vector3.ONE * 1.05
				list.append(b)
			backs[h.uid] = [p, list, 0]
		var e: Array = backs[h.uid]
		var p: Node3D = e[0]
		p.visible = n > 0 and not h.dead and vw._seen(h)
		if p.visible:
			# behind his shoulders as the camera sees it: a little up the screen and higher than his hands
			var dir := Vector2.from_angle(h.face)
			p.position = vw.p3(h.position - dir * 34.0, 0.45 + 0.03 * sin(t * 7.0) * (1.0 if h.vel.length() > 30.0 else 0.0))
			p.rotation.y = -h.face + PI / 2.0
			for i in 3:
				(e[1][i] as Node3D).visible = i < n
				# lying across, one on top of the other: from above the whole length shows
				(e[1][i] as Node3D).position = Vector3(0.27, 0.36 * i, 0.10 * i)
				(e[1][i] as Node3D).rotation = Vector3(0, 0, PI / 2.0)
		# somebody is pulling one out
		var st: float = float(o.theft.get(h.uid, 0.0))
		if st > 0.05 and not bars_q.has(h.uid):
			bars_q[h.uid] = ring(h.position, 70.0, 0, GOLD, 0.05)
		if bars_q.has(h.uid):
			var q: MeshInstance3D = bars_q[h.uid]
			q.visible = st > 0.05 and vw._seen(h)
			q.position = vw.p3(h.position, 0.05)
			(q.material_override as ShaderMaterial).set_shader_parameter("k", st / o.STEAL)
	# the cannons
	for tm in guns.size():
		var g: Dictionary = guns[tm]
		var c: Color = vw.side_col(tm)
		if int(g["fired"]) != int(o.fired[tm]):
			g["fired"] = o.fired[tm]
			g["kick"] = 1.0
		g["kick"] = maxf(0.0, float(g["kick"]) - d * 1.8)
		var kk: float = float(g["kick"])
		(g["barrel"] as Node3D).position.x = -0.06 - 0.34 * kk * kk
		(g["light"] as OmniLight3D).light_energy = 0.8 + 5.0 * kk * kk
		for i in 4:
			var on: bool = i < int(o.power[tm])
			var m: StandardMaterial3D = g["slots"][i]
			m.albedo_color = GOLD if on else Color("33343b")
			m.emission = GOLD if on else Color("33343b")
			m.emission_energy_multiplier = (1.4 + 0.3 * sin(t * 5.0 + i)) if on else 0.1
		var thief := false
		for h in gm.heroes:
			thief = thief or (h.team != tm and o.theft.has(h.uid))
		var rm: ShaderMaterial = g["ring"]
		rm.set_shader_parameter("t", t)
		rm.set_shader_parameter("col", Color(TokW.WARN if thief and fmod(t, 0.4) < 0.2 else c, 1.0))
		rm.set_shader_parameter("boost", 1.0 if vw.fine != null else 1.4)
		# the shell: from the muzzle over the arena to the other cannon
		var s: Node3D = shells[tm]
		s.visible = false
		for x in o.shots:
			if int(x["team"]) != tm:
				continue
			var k: float = clampf(float(x["t"]) / o.SHOT, 0.0, 1.0)
			var a: Vector3 = vw.p3(o.cannon(tm), 1.3)
			var b: Vector3 = vw.p3(o.cannon(1 - tm), 0.7)
			var at := func(u: float) -> Vector3: return a.lerp(b, u) + Vector3(0, sin(u * PI) * 4.2, 0)
			s.visible = true
			s.position = at.call(k)
			var dv: Vector3 = at.call(minf(1.0, k + 0.02)) - at.call(maxf(0.0, k - 0.02))
			s.rotation = Vector3(0, 0.0 if dv.x > 0.0 else PI, atan2(dv.y, absf(dv.x)))
			if k > 0.93 and boom[1 - tm] >= 1.0:
				boom[1 - tm] = 0.0
				vw._burst(o.cannon(1 - tm), Tok.hdr(c), 34, 420.0)
				vw._ring(o.cannon(1 - tm), 30, 260, 0.5, Tok.hdr(c), 10)
				vw.add_shake(7.0, null)
	for tm in guns.size():                  # the one that was hit rocks
		boom[tm] = minf(1.0, float(boom[tm]) + d * 1.6)
		var w: float = 1.0 - float(boom[tm])
		(guns[tm]["n"] as Node3D).rotation.x = sin(boom[tm] * 22.0) * 0.16 * w

func words() -> void:
	var list := []
	for tm in [me(), 1 - me()]:
		list.append([o.cannon(tm), "我方" if tm == me() else "对手", vw.side_col(tm).lightened(0.2), "电量 %d/%d" % [int(o.power[tm]), o.FULL], o.spot_r])
	vw._mark_points(list)
	for h in gm.heroes:
		var n: int = o.carried(h)
		if n == 0 or h.dead or not vw._seen(h):
			continue
		var at: Vector2 = vw.to_screen(h.position, 0.0) + Vector2(-n * 8.0 + 1.0, 26)
		for i in n:
			vw.bars.draw_rect(Rect2(at + Vector2(i * 16.0 - 2.0, -2.0), Vector2(18, 20)), Tok.a(Tok.BG0, 0.9))
		for i in n:
			vw.bars.draw_rect(Rect2(at + Vector2(i * 16.0, 2.0), Vector2(14, 14)), GOLD)
			vw.bars.draw_rect(Rect2(at + Vector2(i * 16.0 + 4.0, 0.0), Vector2(6, 2)), Tok.T1)

func mini(m: Control, c: Vector2, k: float) -> void:
	for tm in 2:
		var p: Vector2 = c + o.cannon(tm) * k
		m.draw_circle(p, o.spot_r * k, Tok.a(col(tm), 0.35))
		m.draw_arc(p, 6.0, -PI / 2, -PI / 2 + TAU * float(o.power[tm]) / o.FULL, 20, GOLD, 3.0)
		m.draw_circle(p, 3.5, col(tm))
	for q in o.cells:
		m.draw_rect(Rect2(c + q["pos"] * k - Vector2(2, 3), Vector2(4, 6)), GOLD)
	for h in gm.heroes:
		if o.carried(h) > 0 and not h.dead and vw._seen(h):
			m.draw_arc(c + h.position * k, 7.0, 0, TAU, 14, GOLD, 2.0)

func flat(o2: Node2D, _tick: float) -> void:
	for tm in 2:
		var p: Vector2 = o.cannon(tm)
		o2.draw_circle(p, o.spot_r, Tok.a(col(tm), 0.12))
		o2.draw_arc(p, o.spot_r, 0, TAU, 64, col(tm), 4.0)
		o2.draw_rect(Rect2(p - Vector2(46, 30), Vector2(92, 60)), TokW.BG1)
		o2.draw_rect(Rect2(p - Vector2(40, 24), Vector2(80, 48)), col(tm))
		for i in o.FULL:
			o2.draw_rect(Rect2(p + Vector2(-44 + i * 23, 40), Vector2(18, 26)), GOLD if i < int(o.power[tm]) else TokW.BG2)
	o2.draw_arc(Vector2.ZERO, 60.0, 0, TAU, 40, GOLD, 4.0)
	for q in o.cells:
		o2.draw_rect(Rect2(q["pos"] - Vector2(12, 20), Vector2(24, 40)), GOLD)
	for h in gm.heroes:
		for i in o.carried(h):
			if not h.dead and vw._seen(h):
				o2.draw_rect(Rect2(h.position + Vector2(-30 + i * 22, 44), Vector2(16, 24)), GOLD)
	for x in o.shots:
		o2.draw_circle((o.cannon(x["team"]) as Vector2).lerp(o.cannon(1 - int(x["team"])), float(x["t"]) / o.SHOT), 26.0, col(x["team"]))

## what is in the two cannons
func bar(ctl: Control, cx: float, y: float) -> void:
	for tm in 2:
		for i in o.FULL:
			var x: float = cx - 34.0 - i * 30.0 if tm == 0 else cx + 10.0 + i * 30.0
			var on: bool = i < int(o.power[tm])
			ctl.draw_rect(Rect2(x - 2, y - 2, 28, 18), Tok.a(Tok.BG0, 0.9))
			ctl.draw_rect(Rect2(x, y, 24, 14), GOLD if on else Tok.a(Tok.T1, 0.14))
			ctl.draw_rect(Rect2(x, y + 11, 24, 3), col(tm))
