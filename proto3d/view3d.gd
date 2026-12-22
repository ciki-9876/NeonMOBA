extends "res://view/presenter.gd"
## 样张用的 3D 视图：替换 2D 的 presenter，读同一份对局状态（gm），规则和 AI 不变。
const K := preload("res://proto3d/kit.gd")
const Hs := preload("res://proto3d/heroes.gd")
const St := preload("res://proto3d/stage.gd")
const AREA := preload("res://proto3d/area.gdshader")
const FLOOR := preload("res://proto3d/floor.gdshader")
const U := 0.01
const ALLY := Color("4fd8ff")
const FOE := Color("ff4f63")
const HEALC := Color("6ff0b8")

var w3: Node3D
var arena: Node3D
var fx3: Node3D
var cam3: Camera3D
var bars: Control
var floor_mat: ShaderMaterial
var core_mat: ShaderMaterial
var core_node: Node3D
var core_beam: MeshInstance3D
var core_light: OmniLight3D
var hs := {}             # hero -> {"n": Node3D, "base": mat, ...}
var bolt_pool: Array = []
var shot_pool: Array = []
var area_pool: Array = []
var pop: Array = []      # damage numbers {"p": Vector3, "t", "text", "col", "size"}
var tt := 0.0
var sticks: MultiMeshInstance3D
var _built := false
var cam_pitch := 52.0
var cam_fov := 27.0
var cam_scale := 1.0

func side_col(tm: int) -> Color:
	return ALLY if tm == _viewer() else FOE

# ============================================================ set-up
var sv: SubViewport
var pix := 1
var screen3: TextureRect
func _build_env() -> void:
	super()
	# the 3D world lives in its own viewport, so its colour grading never touches the HUD
	pix = maxi(1, int(OS.get_environment("PV_PIX")))      # > 1: the 3D picture is drawn small and shown as big pixels
	if pix > 1:
		K.outline_px = 0.9
	sv = SubViewport.new()
	sv.size = Vector2i(1280 / pix, 720 / pix)
	sv.own_world_3d = true
	sv.msaa_3d = Viewport.MSAA_4X if pix == 1 else Viewport.MSAA_DISABLED
	sv.use_hdr_2d = false
	sv.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(sv)
	var cl0 := CanvasLayer.new()
	cl0.layer = -20
	add_child(cl0)
	var tr := TextureRect.new()
	tr.texture = sv.get_texture()
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	if pix > 1:
		tr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	tr.set_anchors_preset(Control.PRESET_FULL_RECT)
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cl0.add_child(tr)
	screen3 = tr
	w3 = Node3D.new()
	sv.add_child(w3)
	St.env(w3, Color("191337"), Color("b3a9f2"), 0.70, {"fog": Color("33256b"), "fog_d": 0.0105, "glow": 0.62, "sat": 1.04, "con": 1.03, "curve": 1.95})
	var s := St.sun(w3, Vector3(-58, 34, 0), Color("fff0d8"), 1.42)
	s.directional_shadow_max_distance = 48.0
	St.sun(w3, Vector3(-22, -150, 0), Color("8a8cff"), 0.30, false)
	cam3 = St.cam(w3, Vector3(0, 18, 14), Vector3.ZERO, cam_fov)
	arena = Node3D.new()
	w3.add_child(arena)
	fx3 = Node3D.new()
	w3.add_child(fx3)

func build_above(world: Node2D) -> void:
	super(world)
	world.visible = false
	var cl := CanvasLayer.new()
	cl.layer = 0
	add_child(cl)
	bars = Control.new()
	bars.set_anchors_preset(Control.PRESET_FULL_RECT)
	bars.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cl.add_child(bars)
	bars.draw.connect(_draw_bars)

static func p3(p: Vector2, y := 0.0) -> Vector3:
	return Vector3(p.x * U, y, p.y * U)

func _quad(size: float) -> PlaneMesh:
	var m := PlaneMesh.new()
	m.size = Vector2(size, size)
	return m

func _area_mat(kind: int, col: Color, rad: float) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = AREA
	m.set_shader_parameter("kind", kind)
	m.set_shader_parameter("col", col)
	m.set_shader_parameter("rad", rad)
	return m

func _build_arena() -> void:
	for c in arena.get_children():
		c.queue_free()
	var R: float = C.ARENA_R * U
	floor_mat = ShaderMaterial.new()
	floor_mat.shader = FLOOR
	floor_mat.set_shader_parameter("R", R)
	var fl := K.part(arena, K.disc(R + 0.55, 96), floor_mat)
	fl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# platform edge
	var trim := K.mat(Color("4a4390"), {"rim": 0.5, "gloss": 0.3})
	K.part(arena, K.lathe([Vector2(R + 0.50, 0.0), Vector2(R + 0.58, 0.16), Vector2(R + 0.95, 0.16), Vector2(R + 1.05, 0.02), Vector2(R + 0.98, -0.5), Vector2(R + 0.55, -1.6)], 96), trim)
	K.part(arena, K.torus(R + 0.77, 0.055, 120, 8), K.glow(Color("8f7dff"), 1.7), Vector3(0, 0.18, 0))
	for tm in 2:
		var a0: float = PI * 0.72 if tm == 0 else -PI * 0.28
		K.part(arena, K.torus(R + 0.77, 0.075, 60, 8, a0, a0 + PI * 0.56), K.glow(side_col(tm), 2.2), Vector3(0, 0.185, 0))
	_stands(R)
	var t = gm.terrain
	if t != null:
		for pl in t.circles:
			_pillar(p3(pl[0]), float(pl[1]) * U)
		for rc in t.rects:
			_wall(rc)
		for i in t.brush.size():
			_brush(p3(t.brush[i][0]), float(t.brush[i][1]) * U, i)
	for tm in 2:
		_pad(tm)
	_core()

func _pillar(p: Vector3, r: float) -> void:
	var n := K.pivot(arena, p)
	var stone := K.mat(Color("8d86c9"), {"rim": 0.45, "gloss": 0.2})
	var dark := K.mat(Color("565092"), {"rim": 0.35})
	K.part(n, K.lathe([Vector2(0, 0.24), Vector2(r * 0.98, 0.24), Vector2(r * 1.06, 0.18), Vector2(r * 1.10, 0.0)], 6), dark)
	K.part(n, K.lathe([Vector2(0, 0.62), Vector2(r * 0.74, 0.62), Vector2(r * 0.84, 0.56), Vector2(r * 0.80, 0.28), Vector2(r * 0.90, 0.20)], 6), stone)
	K.part(n, K.lathe([Vector2(0, 0.80), Vector2(r * 0.70, 0.79), Vector2(r * 0.98, 0.72), Vector2(r * 0.98, 0.62), Vector2(r * 0.74, 0.58)], 6), dark)
	K.part(n, K.torus(r * 1.00, 0.030, 6, 6), K.glow(Color("b9a2ff"), 1.8), Vector3(0, 0.67, 0))
	K.part(n, K.crystal(r * 0.34, 0.30, 0.16, 6), K.mat(Color("d8c8ff"), {"emit": 0.7, "flat": true}), Vector3(0, 0.98, 0))

func _wall(rc: Rect2) -> void:
	var c := p3(rc.get_center())
	var s := Vector3(rc.size.x * U, 0.50, rc.size.y * U)
	var n := K.pivot(arena, c)
	var body := K.mat(Color("7f78bd"), {"rim": 0.45, "gloss": 0.2})
	var dark := K.mat(Color("544e90"), {"rim": 0.35})
	K.part(n, K.rbox(Vector3(s.x + 0.10, 0.22, s.z + 0.10), 0.05), dark, Vector3(0, 0.10, 0))
	K.part(n, K.rbox(s, 0.09), body, Vector3(0, 0.30, 0))
	var along_x: bool = s.x >= s.z
	var L: float = maxf(s.x, s.z)
	var led := K.glow(Color("a48bff"), 1.8)
	K.part(n, K.rbox(Vector3(L - 0.35, 0.05, 0.07) if along_x else Vector3(0.07, 0.05, L - 0.35), 0.02), led, Vector3(0, 0.565, 0))
	var k: int = maxi(2, int(L / 1.2))
	for i in k + 1:
		var o: float = -L / 2.0 + 0.16 + (L - 0.32) * i / k
		var pp := Vector3(o, 0.32, 0) if along_x else Vector3(0, 0.32, o)
		K.part(n, K.rbox(Vector3(0.22, 0.66, s.z + 0.14) if along_x else Vector3(s.x + 0.14, 0.66, 0.22), 0.06), dark, pp)

func _brush(p: Vector3, r: float, seed_i: int) -> void:
	var rg := RandomNumberGenerator.new()
	rg.seed = 99 + seed_i
	var blade := K.loft([Vector3(0, 0, 0), Vector3(0.03, 0.26, 0.02), Vector3(0.16, 0.56, 0.04)], [Vector2(0.10, 0.05), Vector2(0.15, 0.05), Vector2(0.006, 0.006)], 6, Vector3(0, 0, 1), 4, false)
	var cols := [Color("3fb894"), Color("63d6a4"), Color("2f9488")]
	for q in 3:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = blade
		var cnt: int = int(r * r * 11.0)
		mm.instance_count = cnt
		for i in cnt:
			var a: float = rg.randf() * TAU
			var d: float = sqrt(rg.randf()) * r * 0.96
			var b := Basis(Vector3.UP, rg.randf() * TAU).scaled(Vector3.ONE * rg.randf_range(0.75, 1.25))
			mm.set_instance_transform(i, Transform3D(b, p + Vector3(cos(a) * d, 0, sin(a) * d)))
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.material_override = K.mat(cols[q], {"rim": 0.30, "rim_col": Color("c8ffe6"), "line": 0.6, "line_col": Color("14404a")})
		arena.add_child(mi)
	var ground := MeshInstance3D.new()
	ground.mesh = _quad(r * 2.3)
	var gm2 := _area_mat(1, Color(0.18, 0.62, 0.52, 0.55), r)
	ground.material_override = gm2
	ground.position = p + Vector3(0, 0.012, 0)
	arena.add_child(ground)

func _pad(tm: int) -> void:
	var p := p3(gm.home_pos(tm))
	var c := side_col(tm)
	var n := K.pivot(arena, p)
	K.part(n, K.lathe([Vector2(0, 0.055), Vector2(1.55, 0.055), Vector2(1.70, 0.0)], 6), K.mat(Color("3d3878").lerp(c, 0.18), {"line": 0.6, "rim": 0.0}))
	K.part(n, K.torus(1.58, 0.035, 6, 6), K.glow(c, 1.9), Vector3(0, 0.07, 0))
	K.part(n, K.torus(0.62, 0.028, 6, 6), K.glow(c, 1.6), Vector3(0, 0.07, 0))
	K.part(n, K.plate(K.star_poly(4, 0.42, 0.13), 0.05, 0.02), K.glow(c, 1.3), Vector3(0, 0.075, 0), Vector3(-90, 0, 0))
	St.omni(w3, p + Vector3(0, 1.6, 0), c, 1.6, 5.5)

func _core() -> void:
	core_node = K.pivot(arena, p3(gm.rounds.core_pos()))
	var r: float = gm.rounds.CORE_R * U
	var q := MeshInstance3D.new()
	q.mesh = _quad(r * 2.0 * 1.06)
	core_mat = _area_mat(2, ALLY, r)
	core_mat.set_shader_parameter("col2", FOE)
	core_mat.set_shader_parameter("boost", 1.5)
	q.material_override = core_mat
	q.position.y = 0.022
	core_node.add_child(q)
	var cr := K.pivot(core_node, Vector3(0, 1.55, 0), Vector3.ZERO, "crystal")
	K.part(cr, K.crystal(0.30, 0.58, 0.46, 6), K.mat(Color("b9a4ff"), {"emit": 0.22, "emit_col": Color("9a80ff"), "flat": true, "gloss": 0.5, "shade": Color("7d62d8")}))
	K.part(cr, K.torus(0.55, 0.022, 40, 6), K.glow(Color("cfc4ff"), 1.5), Vector3.ZERO, Vector3(20, 0, 14))
	core_beam = K.part(core_node, K.lathe([Vector2(0.42, 5.0), Vector2(0.55, 0.0)], 24), K.add_glow(Color(0.55, 0.5, 1.0, 0.055), 1.0))
	core_beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for mi in cr.find_children("*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).layers = 2      # not lit by the lamp that sits inside it
	core_light = St.omni(w3, p3(gm.rounds.core_pos()) + Vector3(0, 1.8, 0), Color("b9a8ff"), 1.3, 5.0)
	core_light.light_cull_mask = 1

## the venue around the platform: stands with a crowd and light sticks, big screens, light cones
func _stands(R: float) -> void:
	var rg := RandomNumberGenerator.new()
	rg.seed = 4
	K.part(arena, K.lathe([Vector2(R + 3.2, -2.2), Vector2(R + 16.0, 3.4), Vector2(R + 16.2, -3.0)], 72), K.mat(Color("1d1842"), {"line": 0.0, "rim": 0.0}))
	var body := K.loft([Vector3(0, 0, 0), Vector3(0, 0.34, 0)], [0.17, 0.13], 7, Vector3(0, 0, 1), 2)
	var headm := K.ell(Vector3(0.13, 0.13, 0.13), 8, 6)
	var stick := K.loft([Vector3(0, 0, 0), Vector3(0, 0.34, 0)], [0.028, 0.028], 5, Vector3(0, 0, 1), 1)
	var pts := []
	for ring in 13:
		var rr: float = R + 3.9 + ring * 0.92
		var y: float = -2.2 + (rr - R - 3.2) * 0.4375
		var n: int = int(TAU * rr / 0.66)
		for i in n:
			if rg.randf() < 0.86:
				var a: float = TAU * i / n + rg.randf_range(-0.012, 0.012)
				pts.append(Transform3D(Basis(Vector3.UP, -a + PI / 2).scaled(Vector3.ONE * rg.randf_range(0.80, 1.0)), Vector3(cos(a) * rr, y + 0.05, sin(a) * rr)))
	var cols := [Color("4a3f8a"), Color("5a4596"), Color("3d3478")]
	for q in 3:
		for part_i in 2:
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.mesh = body if part_i == 0 else headm
			var sel := []
			for i in range(q, pts.size(), 3):
				sel.append(pts[i])
			mm.instance_count = sel.size()
			for i in sel.size():
				var tf: Transform3D = sel[i]
				mm.set_instance_transform(i, tf if part_i == 0 else tf.translated(Vector3(0, 0.50, 0)))
			var mi := MultiMeshInstance3D.new()
			mi.multimesh = mm
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mi.material_override = K.mat(cols[q] if part_i == 0 else Color("c79a8a") if q == 0 else Color("a87c78") if q == 1 else Color("8c6a72"), {"line": 0.0, "rim": 0.5, "rim_col": Color("8f7dff")})
			arena.add_child(mi)
	var sc := [ALLY, FOE, Color("ffd36a"), Color("d08bff")]
	for q in 4:
		var mm2 := MultiMesh.new()
		mm2.transform_format = MultiMesh.TRANSFORM_3D
		mm2.mesh = stick
		var sel2 := []
		for i in pts.size():
			var tf: Transform3D = pts[i]
			var left: bool = tf.origin.x < 0
			var pick: int = (0 if left else 1) if rg.randf() < 0.72 else 2 + rg.randi() % 2
			if pick == q and rg.randf() < 0.42:
				sel2.append(tf.translated(Vector3(rg.randf_range(-0.12, 0.12), 0.52, 0)).rotated_local(Vector3(0, 0, 1), rg.randf_range(-0.5, 0.5)))
		mm2.instance_count = sel2.size()
		for i in sel2.size():
			mm2.set_instance_transform(i, sel2[i])
		var mi2 := MultiMeshInstance3D.new()
		mi2.multimesh = mm2
		mi2.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi2.material_override = K.glow(sc[q], 1.9)
		arena.add_child(mi2)
	for a in [35.0, 145.0, 215.0, 325.0]:
		var d := Vector3(cos(deg_to_rad(a)), 0, sin(deg_to_rad(a)))
		var n3 := K.pivot(arena, d * (R + 1.9) + Vector3(0, -0.4, 0))
		n3.rotation.y = atan2(-d.x, -d.z)
		var col: Color = ALLY if d.x < 0 else FOE
		K.part(n3, K.rbox(Vector3(0.20, 3.2, 0.20), 0.05), K.mat(Color("3b3672")), Vector3(0, 1.2, 0))
		K.part(n3, K.rbox(Vector3(1.9, 1.15, 0.14), 0.06), K.mat(Color("2b2658")), Vector3(0, 2.9, 0))
		K.part(n3, K.rbox(Vector3(1.72, 0.97, 0.05), 0.03), K.glow(col.darkened(0.45), 1.0), Vector3(0, 2.9, 0.07))
		K.part(n3, K.plate(K.star_poly(4, 0.40, 0.13), 0.05, 0.02), K.glow(col.lightened(0.35), 1.6), Vector3(0, 2.9, 0.11))

# ============================================================ heroes
func _hero_node(h) -> Dictionary:
	var n: Node3D = Hs.make(str(h.hid), str(h.def["role"]), _hcol(h))
	w3.add_child(n)
	var c := side_col(h.team)
	var sc := Color("5e0f28") if h.team != _viewer() else Color("10285e")
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		mi.set_instance_shader_parameter("side", Color(sc, 0.75))
	var base := MeshInstance3D.new()
	base.mesh = _quad(1.0)
	var bm := _area_mat(3, c, 0.6)
	bm.set_shader_parameter("boost", 1.25)
	base.material_override = bm
	base.position.y = 0.03
	w3.add_child(base)
	return {"n": n, "base": base, "bm": bm, "pos": h.position, "phase": 0.0, "flash": 0.0, "hp": h.hp, "yaw": PI / 2 - h.face, "lean": 0.0, "dead": false,
		"body": n.get_node("body"), "armL": n.find_child("armL", true, false), "armR": n.find_child("armR", true, false), "head": n.find_child("head", true, false),
		"legL": n.find_child("legL", true, false), "legR": n.find_child("legR", true, false), "scarf": n.find_child("scarf", true, false), "weapon": n.find_child("weapon", true, false),
		"meshes": n.find_children("*", "MeshInstance3D", true, false), "act": 0.0, "act_kind": ""}

func _sync_heroes(d: float) -> void:
	for h in gm.heroes:
		if not hs.has(h):
			hs[h] = _hero_node(h)
		var s: Dictionary = hs[h]
		var n: Node3D = s["n"]
		var vis: bool = not h.dead and _seen(h)
		n.visible = vis
		(s["base"] as Node3D).visible = vis
		if h.dead:
			if not bool(s["dead"]):
				s["dead"] = true
				_shards(p3(s["pos"], 0.6), side_col(h.team), 26, 3.4, 0.9)
			continue
		s["dead"] = false
		var mv: Vector2 = h.position - (s["pos"] as Vector2)
		s["pos"] = h.position
		var spd: float = mv.length() / maxf(d, 0.001)
		var run: float = clampf(spd / 180.0, 0.0, 1.6)
		s["phase"] = float(s["phase"]) + d * (3.0 + 9.0 * run)
		var ph: float = s["phase"]
		n.position = p3(h.position)
		s["yaw"] = lerp_angle(float(s["yaw"]), PI / 2 - h.face, 1.0 - exp(-18.0 * d))
		n.rotation.y = s["yaw"]
		var body: Node3D = s["body"]
		var legs: bool = s["legL"] != null
		var fwd := Vector2.from_angle(h.face)
		var along: float = fwd.dot(mv.normalized()) if mv.length() > 0.01 else 0.0
		s["lean"] = lerpf(float(s["lean"]), run * along * 0.20, 1.0 - exp(-10.0 * d))
		body.rotation.x = s["lean"]
		body.position.y = absf(sin(ph)) * 0.075 * minf(run, 1.0) + sin(ph * 0.6) * 0.012
		body.rotation.z = sin(ph) * 0.06 * minf(run, 1.0)
		if legs:
			(s["legL"] as Node3D).rotation.x = sin(ph) * 0.75 * minf(run, 1.0)
			(s["legR"] as Node3D).rotation.x = -sin(ph) * 0.75 * minf(run, 1.0)
		var al: Node3D = s["armL"]
		var ar: Node3D = s["armR"]
		var swing: float = sin(ph) * 0.35 * minf(run, 1.0)
		var tl := Vector3(swing, 0, 0)
		var trr := Vector3(-swing, 0, 0)
		var melee: bool = bool(h.def["melee"])
		if h.atk_phase == 1:
			var k: float = clampf(1.0 - h.atk_t / maxf(h.atk_total, 0.01), 0.0, 1.0)
			if melee:
				trr = Vector3(-1.9 * k, 0.5 * k, 0)
			else:
				tl = Vector3(-0.7 * k, 0, 0)
		elif h.atk_phase == 2:
			var k2: float = clampf(h.atk_t / maxf(h.atk_bs_total, 0.01), 0.0, 1.0)
			if melee:
				trr = Vector3(0.9 * k2, -0.9 * k2, 0)
			else:
				tl = Vector3(-0.5 * k2, 0, 0)
		if h.casting() or h.charging != "":
			tl = Vector3(-1.25, 0, 0.25)
			trr = Vector3(-1.25, 0, -0.25)
			body.position.y += 0.05
		al.rotation = al.rotation.lerp(tl, 1.0 - exp(-24.0 * d))
		ar.rotation = ar.rotation.lerp(trr, 1.0 - exp(-24.0 * d))
		if s["scarf"] != null:
			(s["scarf"] as Node3D).rotation = Vector3(0.12 + sin(tt * 5.0) * 0.08 - 0.10 * run, sin(tt * 3.1) * 0.16, 0)
		if h.stun > 0.0:
			(s["head"] as Node3D).rotation.z = sin(tt * 9.0) * 0.18
		else:
			(s["head"] as Node3D).rotation.z = 0.0
		if float(h.hp) < float(s["hp"]) - 4.0:
			s["flash"] = 1.0
		s["hp"] = h.hp
		s["flash"] = maxf(0.0, float(s["flash"]) - d * 9.0)
		for mi in s["meshes"]:
			(mi as MeshInstance3D).set_instance_shader_parameter("flash", float(s["flash"]) * 0.5)
		var b: MeshInstance3D = s["base"]
		b.position = p3(h.position, 0.03)
		b.scale = Vector3.ONE * (1.05 + h.radius * 0.012)
		(s["bm"] as ShaderMaterial).set_shader_parameter("k", h.face)

# ============================================================ projectiles and ground areas
func _sync_shots() -> void:
	var i := 0
	for b in gm.bolts:
		if i >= bolt_pool.size():
			var n := Node3D.new()
			w3.add_child(n)
			K.part(n, K.loft([Vector3(0, 0, -0.16), Vector3(0, 0, 0.14)], [0.045, 0.062], 8, Vector3.UP, 1), K.glow(Color.WHITE, 2.2))
			var tail := K.part(n, K.loft([Vector3(0, 0, -0.95), Vector3(0, 0, -0.30), Vector3(0, 0, 0.10)], [0.004, 0.055, 0.085], 8, Vector3.UP, 2, false), K.add_glow(Color(1, 1, 1, 0.7), 1.0))
			bolt_pool.append([n, tail])
		var e: Array = bolt_pool[i]
		var nn: Node3D = e[0]
		nn.visible = true
		nn.position = p3(b["pos"], 0.72)
		var dir: Vector2 = b["dir"]
		nn.rotation = Vector3(0, atan2(dir.x, dir.y), 0)
		var ow = b["owner"]
		var c := side_col(int(b["team"]))
		if ow != null and is_instance_valid(ow) and int(b["team"]) == _viewer():
			c = c.lerp(_hcol(ow), 0.45)
		var m: StandardMaterial3D = (e[1] as MeshInstance3D).material_override
		m.albedo_color = Color(c.r * 1.6, c.g * 1.6, c.b * 1.6, 0.75)
		i += 1
	for j in range(i, bolt_pool.size()):
		(bolt_pool[j][0] as Node3D).visible = false
	i = 0
	var ai := 0
	for h in gm.heroes:
		if "shots" in h.kit:
			for sh in h.kit.shots:
				if i >= shot_pool.size():
					var n2 := Node3D.new()
					w3.add_child(n2)
					K.part(n2, K.ell(Vector3(0.5, 0.5, 0.62)), K.glow(Color.WHITE, 2.0), Vector3.ZERO, Vector3.ZERO, Vector3.ONE * 0.55)
					var hull := K.part(n2, K.ell(Vector3(0.5, 0.5, 0.75)), K.add_glow(Color(1, 1, 1, 0.5), 1.0))
					var tl := K.part(n2, K.loft([Vector3(0, 0, -3.6), Vector3(0, 0, -1.4), Vector3(0, 0, 0.1)], [0.02, 0.26, 0.46], 10, Vector3.UP, 3, false), K.add_glow(Color(1, 1, 1, 0.4), 1.0))
					var ol := St.omni(n2, Vector3(0, 0.4, 0), Color.WHITE, 2.2, 3.6)
					shot_pool.append([n2, hull, tl, ol])
				var e2: Array = shot_pool[i]
				var n3: Node3D = e2[0]
				n3.visible = true
				n3.position = p3(sh["pos"], 0.62)
				var d2: Vector2 = sh["dir"]
				n3.rotation = Vector3(0, atan2(d2.x, d2.y), 0)
				var ss: float = maxf(0.45, float(sh["w"]) * U * 0.72)
				n3.scale = Vector3.ONE * ss
				var trl: Array = sh.get("trail", [])
				var tlen: float = 1.2
				if trl.size() >= 1:
					tlen = clampf((sh["pos"] as Vector2).distance_to(trl[0]) * U, 0.8, 5.5)
				(e2[2] as Node3D).scale = Vector3(1, 1, tlen / ss / 3.6)
				var c2: Color = _norm(sh["col"])
				((e2[1] as MeshInstance3D).material_override as StandardMaterial3D).albedo_color = Color(c2.r * 1.5, c2.g * 1.5, c2.b * 1.5, 0.55)
				((e2[2] as MeshInstance3D).material_override as StandardMaterial3D).albedo_color = Color(c2.r * 1.3, c2.g * 1.3, c2.b * 1.3, 0.45)
				(e2[3] as OmniLight3D).light_color = c2
				i += 1
		if "zones" in h.kit:
			for z in h.kit.zones:
				if ai >= area_pool.size():
					var q := MeshInstance3D.new()
					q.mesh = _quad(2.0)
					q.material_override = _area_mat(0, FOE, 2.0)
					w3.add_child(q)
					var cur := K.part(q, K.lathe([Vector2(1.0, 0.42), Vector2(1.0, 0.0)], 48), K.add_glow(Color(1, 1, 1, 0.12), 1.0))
					area_pool.append([q, cur])
				var q2: MeshInstance3D = area_pool[ai][0]
				q2.visible = true
				var r: float = float(z["r"]) * U
				q2.position = p3(z["pos"], 0.035 + 0.002 * ai)
				q2.scale = Vector3(r, 1.0, r)
				var mm: ShaderMaterial = q2.material_override
				var c3: Color = HEALC if bool(z["heal"]) else side_col(int(z["team"]))
				mm.set_shader_parameter("kind", 0 if str(z["kind"]) == "delay" else 1)
				mm.set_shader_parameter("col", c3)
				mm.set_shader_parameter("rad", r)
				mm.set_shader_parameter("k", clampf(float(z["t"]) / maxf(float(z["dur"]), 0.01), 0.0, 1.0))
				mm.set_shader_parameter("t", tt)
				mm.set_shader_parameter("boost", 1.35)
				((area_pool[ai][1] as MeshInstance3D).material_override as StandardMaterial3D).albedo_color = Color(c3.r, c3.g, c3.b, 0.07)
				ai += 1
	for j in range(i, shot_pool.size()):
		(shot_pool[j][0] as Node3D).visible = false
	for j in range(ai, area_pool.size()):
		(area_pool[j][0] as Node3D).visible = false

## pixels of the 3D picture per unit of the 2D canvas (they differ when the window is not 1280 x 720)
func _s2() -> Vector2:
	return Vector2(sv.size) / get_viewport().get_visible_rect().size

## the point of the arena floor (2D world units) under a point of the canvas; used for aiming (proto3d/input3d.gd)
func ground_at(mp: Vector2) -> Vector2:
	var q0: Vector2 = mp * _s2()
	var a: Vector3 = cam3.project_ray_origin(q0)
	var d: Vector3 = cam3.project_ray_normal(q0)
	if d.y > -0.0001:
		return gm.player.position
	var q: Vector3 = a + d * ((0.35 - a.y) / d.y)
	return Vector2(q.x, q.z) / U

func mouse_ground() -> Vector2:
	return ground_at(get_viewport().get_mouse_position())

func menu_frame(delta: float) -> void:
	super(delta)
	screen3.visible = false
	sv.render_target_update_mode = SubViewport.UPDATE_DISABLED

func _norm(c: Color) -> Color:
	var m: float = maxf(c.r, maxf(c.g, c.b))
	return Color(c.r / m, c.g / m, c.b / m) if m > 1.0 else Color(c.r, c.g, c.b)

func _hcol(h) -> Color:
	return _norm(h.def["col"])

# ============================================================ one-off effects (called by the match)
func _shards(p: Vector3, col: Color, n: int, spd: float, life: float, size := 0.09) -> void:
	var q := CPUParticles3D.new()
	q.one_shot = true
	q.amount = n
	q.lifetime = life
	q.explosiveness = 1.0
	q.direction = Vector3(0, 1, 0)
	q.spread = 85.0
	q.gravity = Vector3(0, -7.0, 0)
	q.initial_velocity_min = spd * 0.5
	q.initial_velocity_max = spd
	q.scale_amount_min = 0.5
	q.scale_amount_max = 1.2
	var cv := Curve.new()
	cv.add_point(Vector2(0, 1))
	cv.add_point(Vector2(1, 0))
	q.scale_amount_curve = cv
	q.mesh = K.crystal(size * 0.6, size, size, 4)
	q.material_override = K.glow(col, 1.7)
	q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	q.position = p
	fx3.add_child(q)
	q.emitting = true
	var tw := q.create_tween()
	tw.tween_interval(life + 0.2)
	tw.tween_callback(q.queue_free)

func _burst(pos: Vector2, col: Color, amount := 14, spd := 300.0, life := 0.5, scl := 3.0) -> void:
	_shards(p3(pos, 0.55), _norm(col), mini(amount, 26), clampf(spd * 0.012, 1.4, 4.5), life + 0.15, 0.045 + 0.014 * scl)

func _ring(pos: Vector2, r0: float, r1: float, life: float, col: Color, width: float) -> void:
	var c := _norm(col)
	var mi := MeshInstance3D.new()
	mi.mesh = K.torus(1.0, 0.014 + width * 0.0008, 64, 6)
	var m := K.add_glow(Color(c.r, c.g, c.b, 0.95), 1.7)
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = p3(pos, 0.12)
	mi.scale = Vector3.ONE * maxf(0.05, r0 * U)
	fx3.add_child(mi)
	var dome := K.part(fx3, K.ell(Vector3(1.0, 0.62, 1.0), 24, 12), K.add_glow(Color(c.r, c.g, c.b, 0.13), 1.0), p3(pos, 0.0))
	dome.scale = mi.scale
	dome.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var tw := mi.create_tween().set_parallel(true)
	tw.tween_property(mi, "scale", Vector3(r1 * U, 1.0, r1 * U), life).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tw.tween_property(m, "albedo_color:a", 0.0, life).set_ease(Tween.EASE_IN)
	tw.tween_property(dome, "scale", Vector3(r1 * U, r1 * U * 0.8, r1 * U), life).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tw.tween_property(dome.material_override, "albedo_color:a", 0.0, life * 0.8)
	tw.chain().tween_callback(mi.queue_free)
	tw.tween_callback(dome.queue_free)

func swing_fx(h, dir: Vector2, strong: bool) -> void:
	var c: Color = side_col(h.team).lerp(_hcol(h), 0.5)
	var reach: float = h.melee_reach() * U
	var arc: float = h.melee_arc()
	var base: float = dir.angle()
	var P := []
	for ring in 5:
		var row := PackedVector3Array()
		for i in 21:
			var k: float = float(i) / 20.0
			var a: float = base - arc / 2.0 + arc * k
			var w: float = sin(k * PI)
			var rr: float = reach * (1.0 - 0.34 * w * float(ring) / 4.0)
			row.append(Vector3(cos(a) * rr, 0.62 + 0.10 * sin(float(ring) / 4.0 * PI), sin(a) * rr))
		P.append(row)
	var m := K.add_glow(Color(c.r, c.g, c.b, 0.85), 1.9)
	var mi := K.part(fx3, K.surf(P, false, true), m, p3(h.position))
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var tw := mi.create_tween()
	tw.tween_property(m, "albedo_color:a", 0.0, 0.22).set_ease(Tween.EASE_IN)
	tw.tween_callback(mi.queue_free)
	sfx("ahit", rng.randf_range(0.6, 0.75), -8.0, 0.04)

func slash_fx(h, tgt, strong: bool) -> void:
	swing_fx(h, (tgt.position - h.position).normalized(), strong)

func x_slash_fx(p: Vector2, col: Color) -> void:
	_shards(p3(p, 0.7), _norm(col), 18, 3.5, 0.5)

func beam_fx(a: Vector2, b: Vector2, col: Color, scl := 1.0) -> void:
	var c := _norm(col)
	var d := p3(b, 0.7) - p3(a, 0.7)
	for k in 2:
		var m: StandardMaterial3D = K.add_glow(Color(1, 1, 1, 1), 2.0) if k == 0 else K.add_glow(Color(c.r, c.g, c.b, 0.6), 1.5)
		var mi := K.part(fx3, K.loft([Vector3.ZERO, d], [0.09 * scl, 0.09 * scl] if k == 0 else [0.26 * scl, 0.26 * scl], 10, Vector3.UP, 1), m, p3(a, 0.7))
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var tw := mi.create_tween()
		tw.tween_property(m, "albedo_color:a", 0.0, 0.35)
		tw.tween_callback(mi.queue_free)

func ghost(h, p: Vector2, col: Color) -> void:
	_shards(p3(p, 0.6), _norm(col), 12, 1.6, 0.5)

func _popup(pos: Vector2, text: String, style := "set", _always := true, jitter := 0.0) -> void:
	var col := Color.WHITE
	var size := 20
	match style:
		"big": col = Color("ffd34f"); size = 32
		"skill": col = Color("9ff0ff"); size = 26
		"skill_tank": col = Tok.TANK; size = 24
		"skill_carry": col = Tok.CARRY; size = 24
		"skill_support": col = Tok.SUPPORT; size = 24
		"crit": col = Tok.AMBER; size = 30
		"heal": col = HEALC; size = 24
		"gold": col = Color("ffd34f"); size = 18
	pop.append({"p": p3(pos + Vector2(rng.randf_range(-1, 1) * maxf(jitter, 12.0), 0), 1.5), "t": 0.0, "text": text, "col": col, "size": size})

# ============================================================ overlay: bars, names, numbers
func _draw_bars() -> void:
	if gm.state != C.S.PLAY and gm.state != C.S.END:
		return
	for h in gm.heroes:
		if h.dead or not _seen(h) or not hs.has(h):
			continue
		var tall: float = 2.05 if str(h.hid) in ["seer", "frost", "anchor", "lumen"] else 1.85
		var c: Vector2 = cam3.unproject_position(p3(h.position, tall)) / _s2()
		var w := 74.0
		var o := c + Vector2(-w / 2, -8)
		var col: Color = side_col(h.team) if not h.is_player else Color("6ff06f")
		bars.draw_style_box(_sb(Color(0.05, 0.03, 0.13, 0.92), 4), Rect2(o - Vector2(3, 3), Vector2(w + 6, 15)))
		var k: float = clampf(h.hp / h.max_hp, 0.0, 1.0)
		bars.draw_rect(Rect2(o, Vector2(w * k, 6)), col)
		bars.draw_rect(Rect2(o, Vector2(w * k, 2)), col.lightened(0.45))
		if h.barrier > 0.0:
			bars.draw_rect(Rect2(o + Vector2(w * k, 0), Vector2(minf(w - w * k + 6.0, w * h.barrier / h.max_hp), 6)), Color.WHITE)
		for q in range(1, 5):
			bars.draw_rect(Rect2(o + Vector2(w * q / 5.0 - 0.5, 0), Vector2(1, 6)), Color(0.05, 0.03, 0.13, 0.8))
		bars.draw_rect(Rect2(o + Vector2(0, 7.5), Vector2(w * clampf(h.mana / h.mana_max, 0.0, 1.0), 2)), Color(0.45, 0.6, 1.0))
		var nm: String = str(h.def["short"])
		bars.draw_string_outline(ui_font, o + Vector2(0, -7), nm, HORIZONTAL_ALIGNMENT_CENTER, w, 13, 5, Color(0.05, 0.03, 0.13, 0.95))
		bars.draw_string(ui_font, o + Vector2(0, -7), nm, HORIZONTAL_ALIGNMENT_CENTER, w, 13, Color.WHITE if h.is_player else col.lightened(0.35))
	for q in pop:
		var pp: Vector2 = cam3.unproject_position(q["p"]) / _s2() + Vector2(0, -44.0 * (1.0 - pow(1.0 - minf(float(q["t"]) / 0.6, 1.0), 3.0)))
		var al: float = clampf((0.75 - float(q["t"])) / 0.35, 0.0, 1.0)
		var sz: int = int(q["size"])
		bars.draw_string_outline(ui_font, pp + Vector2(-60, 0), str(q["text"]), HORIZONTAL_ALIGNMENT_CENTER, 120, sz, 7, Color(0.05, 0.03, 0.13, al))
		bars.draw_string(ui_font, pp + Vector2(-60, 0), str(q["text"]), HORIZONTAL_ALIGNMENT_CENTER, 120, sz, Color(q["col"], al))

var _sbs := {}
func _sb(c: Color, r: int) -> StyleBoxFlat:
	var key := "%s%d" % [c.to_html(), r]
	if not _sbs.has(key):
		var s := StyleBoxFlat.new()
		s.bg_color = c
		s.set_corner_radius_all(r)
		_sbs[key] = s
	return _sbs[key]

# ============================================================ frame
func _v_match_started() -> void:
	super()
	for h in hs:
		(hs[h]["n"] as Node).queue_free()
		(hs[h]["base"] as Node).queue_free()
	hs.clear()
	_build_arena()
	_built = true

func frame(delta: float) -> void:
	super(delta)
	if not _built or gm.rounds == null:
		return
	screen3.visible = true
	sv.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	var want: Vector2i = get_window().size / pix
	if sv.size != want and want.x > 0:
		sv.size = want
	tt += delta
	floor_mat.set_shader_parameter("t", tt)
	_sync_heroes(maxf(delta, 0.0001))
	_sync_shots()
	var r = gm.rounds
	core_mat.set_shader_parameter("t", tt if r.core_open() else 0.0)
	core_mat.set_shader_parameter("k", r.capture[_viewer()])
	core_mat.set_shader_parameter("k2", r.capture[1 - _viewer()])
	core_mat.set_shader_parameter("boost", 1.6 if r.core_open() else 0.7)
	core_beam.visible = r.core_open()
	(core_node.get_node("crystal") as Node3D).rotation.y = tt * 0.9
	(core_node.get_node("crystal") as Node3D).position.y = 1.55 + sin(tt * 1.7) * 0.07
	var keep := []
	for q in pop:
		q["t"] = float(q["t"]) + delta
		if float(q["t"]) < 0.75:
			keep.append(q)
	pop = keep
	# the 3D camera frames what the 2D camera frames
	var wide: float = 12.8 / maxf(_zoom, 0.1) * cam_scale
	var dist: float = wide / (2.0 * tan(deg_to_rad(cam_fov * 0.5)) * 16.0 / 9.0)
	var tg := p3(cam.get_screen_center_position(), 0.3) + Vector3(0, 0, 0.55)
	var sh := Vector3(rng.randf_range(-1, 1), rng.randf_range(-1, 1), 0) * gm.shake * 0.006
	cam3.position = tg + Vector3(0, sin(deg_to_rad(cam_pitch)), cos(deg_to_rad(cam_pitch))) * dist + sh
	cam3.look_at(tg + sh, Vector3.UP)
	bars.queue_redraw()
