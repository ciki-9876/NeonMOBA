extends "res://view/modes/mode_view.gd"
## 双路推塔 (game/objectives/towers.gd): the soldiers as a handful of MultiMeshes (one draw call per material, however many there are), towers that
## turn to whom they aim at and draw a line to him, bases under a bubble until they can be hit, ruins
const Model := preload("res://toy/tower_model.gd")
const MAX := 48
const GOLD := Color("ffc21f")

var mm := {}                 # part -> MultiMesh
var builds: Array = []       # {"b": mob, "n", "ruin", "head", "gem", "line", "lm", "ring", "rm", "bubble", "bm", "seen"}
var balls: Array = []        # shells in the air
var ways_done := {}          # soldier uid -> how far he has walked (his waddle)
var gone := {}               # soldier -> when he fell

func _multi(mesh: Mesh, m: Material) -> MultiMesh:
	var x := MultiMesh.new()
	x.transform_format = MultiMesh.TRANSFORM_3D
	x.mesh = mesh
	x.instance_count = MAX
	x.visible_instance_count = 0
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = x
	mi.material_override = m
	mi.custom_aabb = AABB(Vector3(-22, -1, -16), Vector3(44, 6, 32))
	vw.arena.add_child(mi)
	return x

func build() -> void:
	var fine: bool = vw.fine != null
	var sm := Model.soldier()
	mm = {"body0": _multi(sm["body"], Model.paint(vw.side_col(0), fine)), "body1": _multi(sm["body"], Model.paint(vw.side_col(1), fine)),
		"skin": _multi(sm["skin"], Model._m("c79a76" if fine else "ffcfa3", fine)), "dark": _multi(sm["dark"], Model._m("26272d", fine)),
		"brass": _multi(sm["brass"], Model._m("b08c3a" if fine else "e8b84a", fine)), "key": _multi(sm["key"], Model._m("b08c3a" if fine else "e8b84a", fine)),
		"shield": _multi(sm["shield"], Model._m("9a9ca6" if fine else "d9dbe2", fine, {"gloss": 0.8}))}
	builds = []
	balls = []
	ways_done = {}
	gone = {}
	if not fine:                                # the painted ground of the new look has the lanes already
		var bed := K.mat(Color("4a4390"), {"rim": 0.0, "line": 0.0})
		for l in 2:
			var w: Array = o.ways[0][l]
			for i in range(1, w.size()):
				var seg := K.part(vw.arena, K.rbox(Vector3(w[i].distance_to(w[i - 1]) * U + 0.3, 0.012, 1.9), 0.004), bed, vw.p3((w[i] + w[i - 1]) * 0.5, 0.007))
				seg.rotation.y = -(w[i] - w[i - 1]).angle()
				seg.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for b in o.towers[0] + o.towers[1] + o.bases:
		var c: Color = vw.side_col(b.team)
		var tw: bool = b.kind == "tower"
		var n: Node3D = Model.tower(c, fine) if tw else Model.base(c, fine)
		vw.arena.add_child(n)
		n.position = vw.p3(b.position)
		var ru: Node3D = Model.ruin(0.72 if tw else 1.12, fine)
		vw.arena.add_child(ru)
		ru.position = n.position
		var e := {"b": b, "n": n, "ruin": ru, "head": n.get_node_or_null("head"), "gem": n.get_node("gem"), "shake": 0.0, "hp": b.hp}
		if tw:
			var q := ring(b.position, o.RANGE, 5, c, 0.026)
			e["ring"] = q
			e["rm"] = q.material_override
			var lm: StandardMaterial3D = K.add_glow(Color(c, 0.35), 1.2).duplicate()
			var ln := K.part(vw.arena, K.rbox(Vector3(1.0, 0.03, 0.05), 0.01, 1), lm)
			ln.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			e["line"] = ln
			e["lm"] = lm
		else:
			var bm: StandardMaterial3D = K.add_glow(Color(c, 0.10), 1.0).duplicate()
			var bu := K.part(vw.arena, K.ell(Vector3(1.35, 1.9, 1.35), 28, 16), bm, n.position + Vector3(0, 0.3, 0))
			bu.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			e["bubble"] = bu
			e["bm"] = bm
		lamp(b.position, 2.2, c.lerp(Color.WHITE, 0.35), 0.7, 4.5)
		builds.append(e)
	for i in 10:
		var s := K.part(vw.arena, K.ell(Vector3(0.13, 0.13, 0.13), 10, 8), K.glow(Color("fff0c0"), 1.6))
		s.visible = false
		s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		balls.append(s)

func _place(part: String, x: Transform3D) -> void:
	var q: MultiMesh = mm[part]
	if q.visible_instance_count < MAX:
		q.set_instance_transform(q.visible_instance_count, x)
		q.visible_instance_count += 1

func _soldier(m, k: float, d: float) -> void:
	var big: bool = m.kind == "big"
	var s: float = (1.75 if big else 1.20) * k * (1.0 + maxf(0.0, m.flash) * 1.6)
	ways_done[m.uid] = float(ways_done.get(m.uid, float(m.uid))) + m.vel.length() * d * 0.045
	var w: float = ways_done[m.uid]
	var on: float = clampf(m.vel.length() / 60.0, 0.0, 1.0)
	# a blow: he jumps at the other one and back
	var since: float = o.BLOW - m.hit_t if m.goal != null else 9.0
	var jab: float = sin(clampf(since / 0.28, 0.0, 1.0) * PI) if since < 0.28 else 0.0
	var b := Basis(Vector3.UP, -m.face) * Basis(Vector3.RIGHT, sin(w) * 0.16 * on) * Basis(Vector3.BACK, -0.30 * jab - (1.0 - k) * 1.3)
	var at: Vector3 = vw.p3(m.position + Vector2.from_angle(m.face) * 16.0 * jab, absf(sin(w)) * 0.05 * on + 0.02)
	var x := Transform3D(b.scaled(Vector3.ONE * s), at)
	for part in ["body%d" % m.team, "skin", "dark", "brass"]:
		_place(part, x)
	if big:
		_place("shield", x)
	_place("key", x * Transform3D(Basis(Vector3.RIGHT, vw.tt * (3.0 + 6.0 * on) + m.uid), Vector3(-0.16, 0.24, 0)))

func sync(d: float) -> void:
	var t: float = vw.tt
	for k in mm:
		(mm[k] as MultiMesh).visible_instance_count = 0
	for m in gm.mobs:
		if not m.is_structure():
			_soldier(m, 1.0, d)
	for i in range(maxi(0, gm.fallen.size() - 16), gm.fallen.size()):       # the last ones tip over and are gone
		var m = gm.fallen[i]
		var k: float = 1.0 - (gm.t - m.fell_t) / 0.35
		if m.fell_t > 0.0 and k > 0.0:
			_soldier(m, k, 0.0)
			if not gone.has(m.uid):
				gone[m.uid] = true
				vw._burst(m.position, Tok.hdr(vw.side_col(m.team)), 8, 170.0, 0.35, 2.0)
	for e in builds:
		var b = e["b"]
		var c: Color = vw.side_col(b.team)
		var n: Node3D = e["n"]
		n.visible = not b.dead
		(e["ruin"] as Node3D).visible = b.dead
		if b.hp < float(e["hp"]) - 0.5:
			e["shake"] = 1.0
		e["hp"] = b.hp
		e["shake"] = maxf(0.0, float(e["shake"]) - d * 4.0)
		n.position = vw.p3(b.position) + Vector3(sin(t * 60.0), 0, cos(t * 47.0)) * 0.025 * float(e["shake"])
		(e["gem"] as Node3D).rotation.y = t * 0.9
		(e["gem"] as Node3D).scale = Vector3.ONE * (1.0 + 0.05 * sin(t * 3.0))
		if e.has("line"):
			var x = b.goal
			var aim: bool = not b.dead and x != null and is_instance_valid(x) and not x.dead and gm.rounds.phase == "live"
			if aim:
				(e["head"] as Node3D).rotation.y = lerp_angle((e["head"] as Node3D).rotation.y, -b.face, 1.0 - exp(-14.0 * d))
			var ln: MeshInstance3D = e["line"]
			ln.visible = aim
			if aim:
				var hot: bool = x == gm.player and not gm.autopilot
				var p0: Vector3 = vw.p3(b.position, 1.86)
				var p1: Vector3 = vw.p3(x.position, 0.45)
				ln.position = (p0 + p1) * 0.5
				ln.transform.basis = Basis(Quaternion(Vector3.RIGHT, (p1 - p0).normalized())).scaled_local(Vector3(p0.distance_to(p1), 1, 1.8 if x.is_hero else 0.9))
				var near: float = clampf(1.0 - b.hit_t / o.BLOW, 0.0, 1.0)        # brighter until the shot goes off
				(e["lm"] as StandardMaterial3D).albedo_color = Color(TokW.LOSE if hot else c, (0.65 if x.is_hero else 0.22) * (0.35 + 0.65 * near))
			# the ring shows when the player comes close to it
			var q: MeshInstance3D = e["ring"]
			q.visible = not b.dead and gm.player != null and gm.player.position.distance_to(b.position) < o.RANGE + 260.0
			(e["rm"] as ShaderMaterial).set_shader_parameter("t", t * 0.4)
			(e["rm"] as ShaderMaterial).set_shader_parameter("col", Color(c, 0.75 if b.team != me() else 0.35))
		else:
			var shut: bool = not o.open_base(b.team) and not b.dead
			(e["bubble"] as Node3D).visible = shut
			(e["bm"] as StandardMaterial3D).albedo_color = Color(c, 0.09 + 0.02 * sin(t * 2.0))
	for i in balls.size():
		var s: MeshInstance3D = balls[i]
		s.visible = i < o.shells.size()
		if s.visible:
			var q: Dictionary = o.shells[i]
			var total: float = maxf(1.0, (q["from"].position as Vector2).distance_to(q["tgt"].position))
			var left: float = (q["pos"] as Vector2).distance_to(q["tgt"].position)
			s.position = vw.p3(q["pos"], lerpf(0.5, 1.9, clampf(left / total, 0.0, 1.0)))

func _hp(at: Vector2, w: float, h: float, k: float, c: Color) -> void:
	var q := Rect2(at - Vector2(w * 0.5, h), Vector2(w, h))
	vw.bars.draw_rect(q.grow(2.0), Tok.a(Tok.BG0, 0.9))
	vw.bars.draw_rect(Rect2(q.position, Vector2(w * clampf(k, 0.0, 1.0), h)), c)

func words() -> void:
	for m in gm.mobs:
		if not m.is_structure() and m.hp < m.max_hp:
			_hp(vw.to_screen(m.position, 1.25 if m.kind == "big" else 0.92), 34.0 if m.kind == "big" else 22.0, 3.0, m.hp / m.max_hp, vw.side_col(m.team))
	var list := []
	for e in builds:
		var b = e["b"]
		if b.dead:
			continue
		var tw: bool = b.kind == "tower"
		var c: Color = vw.side_col(b.team)
		var at: Vector2 = vw.to_screen(b.position, 2.75 if tw else 2.45)
		if Rect2(-60, -20, 1400, 780).has_point(at):
			_hp(at, 84.0 if tw else 120.0, 8.0, b.hp / b.max_hp, c)
			if not tw and not o.open_base(b.team):
				vw._label(at + Vector2(-90, -14), "先拆一座塔", 180, 13, Color.WHITE)
		var open: bool = not o.shielded(b) and b.targetable()
		if b.team == me() and gm.t - b.last_hurt < 2.5:
			list.append([b.position, "塔" if tw else "基地", vw.side_col(b.team).lightened(0.2), "被攻击", b.radius + 30.0])
		elif b.team != me() and open:
			list.append([b.position, "塔" if tw else "基地", vw.side_col(b.team).lightened(0.2), "可以推", b.radius + 30.0])
	vw._mark_points(list)

func mini(m: Control, c: Vector2, k: float) -> void:
	for tm in 2:
		for q in o.towers[tm] + [o.bases[tm]]:
			var s: float = 4.0 if q.kind == "tower" else 6.0
			var p: Vector2 = c + q.position * k
			if q.dead:
				m.draw_rect(Rect2(p - Vector2(s, s), Vector2(s, s) * 2.0), Tok.a(Tok.T1, 0.3), false, 1.0)
				continue
			var beat: bool = gm.t - q.last_hurt < 1.5 and fmod(gm.t, 0.4) < 0.2
			m.draw_rect(Rect2(p - Vector2(s + 1, s + 1), Vector2(s + 1, s + 1) * 2.0), Tok.BG0)
			m.draw_rect(Rect2(p - Vector2(s, s), Vector2(s, s) * 2.0), Tok.T1 if beat else col(tm).darkened(0.55))
			var h: float = s * 2.0 * q.hp / q.max_hp
			m.draw_rect(Rect2(p + Vector2(-s, s - h), Vector2(s * 2.0, h)), Tok.T1 if beat else col(tm))
	for q in gm.mobs:
		if not q.is_structure():
			m.draw_circle(c + q.position * k, 2.2 if q.kind == "big" else 1.5, col(q.team))

func flat(o2: Node2D, _tick: float) -> void:
	for l in 2:
		o2.draw_polyline(PackedVector2Array(o.ways[0][l]), Tok.a(TokW.T3, 0.35), 8.0)
	for q in gm.mobs:
		var c: Color = col(q.team)
		if q.is_structure():
			var s: float = q.radius
			o2.draw_rect(Rect2(q.position - Vector2(s, s), Vector2(s, s) * 2.0), TokW.BG1)
			o2.draw_rect(Rect2(q.position - Vector2(s, s) * 0.8, Vector2(s, s) * 1.6), c)
			o2.draw_rect(Rect2(q.position + Vector2(-50, -s - 22), Vector2(100, 10)), TokW.BG0)
			o2.draw_rect(Rect2(q.position + Vector2(-50, -s - 22), Vector2(100.0 * q.hp / q.max_hp, 10)), c)
			if q.kind == "tower":
				o2.draw_arc(q.position, o.RANGE, 0, TAU, 80, Tok.a(c, 0.25), 2.0)
				if q.goal != null and is_instance_valid(q.goal) and not q.goal.dead:
					o2.draw_line(q.position, q.goal.position, Tok.a(c, 0.5), 3.0)
		else:
			o2.draw_circle(q.position, q.radius, TokW.BG0)
			o2.draw_circle(q.position, q.radius - 4.0, c)
			o2.draw_rect(Rect2(q.position + Vector2(-16, -q.radius - 10), Vector2(32.0 * q.hp / q.max_hp, 5)), c)
	for s in o.shells:
		o2.draw_circle(s["pos"], 9.0, GOLD)

## from the middle outwards: the base, then the two towers
func bar(ctl: Control, cx: float, y: float) -> void:
	for tm in 2:
		var sg: float = -1.0 if tm == 0 else 1.0
		var x: float = cx + sg * 12.0
		for q in [[o.bases[tm], 112.0, "基地"], [o.towers[tm][0 if tm == 0 else 1], 50.0, "上塔"], [o.towers[tm][1 if tm == 0 else 0], 50.0, "下塔"]]:
			var b = q[0]
			var w: float = q[1]
			var box := Rect2(x if tm == 1 else x - w, y, w, 9)
			strip(ctl, box, b.hp / b.max_hp, col(tm) if q[2] != "基地" or o.open_base(tm) else col(tm).darkened(0.35), tm == 0)
			ctl.draw_string_outline(Tok.sans, Vector2(box.position.x, y + 24), q[2], HORIZONTAL_ALIGNMENT_CENTER, w, 12, 4, Tok.BG0)
			ctl.draw_string(Tok.sans, Vector2(box.position.x, y + 24), q[2], HORIZONTAL_ALIGNMENT_CENTER, w, 12, Tok.T1 if not b.dead else Tok.T3)
			x += sg * (w + 8.0)
