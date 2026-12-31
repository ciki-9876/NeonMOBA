extends "res://view/presenter.gd"
## 3D 玩具风的对战画面（默认）。读同一份对局状态（gm），规则、AI 和随机数都不变；设置里可以换回「经典像素画面」
## （GameSettings.classic_view），那时所有调用原样交给 2D 的 presenter。模型和材质在 toy/。
const K := preload("res://toy/kit.gd")
const Hs := preload("res://toy/heroes.gd")
const St := preload("res://toy/stage.gd")
const CartModel := preload("res://toy/cart_model.gd")
const ThroneModel := preload("res://toy/throne_model.gd")
const AREA := preload("res://toy/area.gdshader")
const FLOOR := preload("res://toy/floor.gdshader")
const U := 0.01
const ALLY := Color("4fc8ff")
const FOE := Color("ff5a6e")
const HEALC := Color("6ff0b8")

var w3: Node3D
var arena: Node3D
var cam3: Camera3D
var bars: Control
var floor_mat: ShaderMaterial
var core_mat: ShaderMaterial
var core_node: Node3D
var core_beam: MeshInstance3D
var core_light: OmniLight3D
var hs := {}             # hero -> {"n": Node3D, "base": mat, ...}
const FineStage := preload("res://view/fine_stage.gd")
const FineOver := preload("res://view/fine_over.gd")
const RigHero := preload("res://view/rig_hero.gd")
const FxT := preload("res://view/fx/fx3d.gd")
const FxSkills := preload("res://view/fx/fx_skills.gd")
const FxFine := preload("res://view/fx/fx_fine.gd")
const FxStatus := preload("res://view/fx/fx_status.gd")
const FxStatusFine := preload("res://view/fx/fx_status_fine.gd")
var fxl: FxT                 # the effect library (view/fx/)
var fsk: FxSkills
var fst: FxStatus
var bolt_live: Array = []    # {"b": the bolt of the match, "e": ribbon, "h": head}
var shot_live: Array = []    # what fx_skills made for every shot / area / black hole of the kits
var zone_live: Array = []
var hole_live: Array = []
var area_pool: Array = []
var pop: Array = []      # damage numbers {"p": Vector3, "t", "text", "col", "size"}
var tt := 0.0
var toy := true          # false: the classic 2D pixel view
var cur3: Node3D         # nodes made for this match only (spawn rings, orb)
var orb_node: Node3D
var orb_ring: ShaderMaterial
var orb_ringq: MeshInstance3D
var spawn_q: Array = []
var aim_strip: MeshInstance3D
var ward_ring: Node3D    # 队长指挥 保护: a dashed mint ring round the protected team mate
var aim_m: StandardMaterial3D
var pv_pool: Array = []    # quads of the skill preview (see _sync_preview)
var sticks: MultiMeshInstance3D
var _built := false
var arena_lights: Array = []
var cam_pitch := 52.0
const Tune3 := preload("res://game/tuning.gd")
const FAR: float = Tune3.SPACE["far"]
static var far := FAR        # new look: how much more of the field the camera shows
var cam_fov := 27.0
var cam_scale := 1.0

func side_col(tm: int) -> Color:
	return ALLY if tm == _viewer() else FOE

# ============================================================ set-up
var sv: SubViewport
var world2d: Node2D
const MAX_H := 1080        # the 3D picture is never drawn larger than this (Retina screens would ask for 4x the pixels)
var screen3: TextureRect
func _build_env() -> void:
	super()
	toy = not GameSettings.classic_view
	# the 3D world lives in its own viewport, so its colour grading never touches the HUD
	sv = SubViewport.new()
	sv.size = Vector2i(1280, 720)
	sv.own_world_3d = true
	sv.msaa_3d = Viewport.MSAA_2X
	RenderingServer.directional_shadow_atlas_set_size(2048, true)
	sv.use_hdr_2d = false
	sv.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(sv)
	var cl0 := CanvasLayer.new()
	cl0.layer = -20
	add_child(cl0)
	screen3 = TextureRect.new()
	screen3.texture = sv.get_texture()
	screen3.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	screen3.set_anchors_preset(Control.PRESET_FULL_RECT)
	screen3.mouse_filter = Control.MOUSE_FILTER_IGNORE
	screen3.visible = false
	cl0.add_child(screen3)
	K.outline_px = 2.0
	w3 = Node3D.new()
	sv.add_child(w3)
	env3 = St.env(w3, Color("191337"), Color("b3a9f2"), 0.70, {"fog": Color("33256b"), "fog_d": 0.0105, "ssao": false, "glow": 0.62, "sat": 1.04, "con": 1.03, "curve": 1.95})
	var s := St.sun(w3, Vector3(-58, 34, 0), Color("fff0d8"), 1.42)
	s.directional_shadow_max_distance = 48.0
	sun3 = s
	fill3 = St.sun(w3, Vector3(-22, -150, 0), Color("8a8cff"), 0.30, false)
	_curve3 = env3.adjustment_color_correction
	cam3 = St.cam(w3, Vector3(0, 18, 14), Vector3.ZERO, cam_fov)
	arena = Node3D.new()
	w3.add_child(arena)
	fxl = FxT.new()
	w3.add_child(fxl)
	fsk = FxFine.new() if GameSettings.fine_art else FxSkills.new()
	fsk.f = fxl
	fsk.vw = self
	_new_status()
	# one frame with every effect in it while the main menu is up: the graphics card compiles the shaders then, not when a match starts
	if toy:
		fxl.warm()
		sv.render_target_update_mode = SubViewport.UPDATE_ONCE

func build_above(world: Node2D) -> void:
	super(world)
	world2d = world
	world.visible = not toy
	_glow2d(not toy)
	var cl := CanvasLayer.new()
	cl.layer = 0
	add_child(cl)
	bars = Control.new()
	bars.set_anchors_preset(Control.PRESET_FULL_RECT)
	bars.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cl.add_child(bars)
	bars.draw.connect(_draw_bars)

## the glow of the 2D canvas is for the neon pixel view; the 3D picture has its own, a second one only costs time
func _glow2d(on: bool) -> void:
	for n in get_children():
		if n is WorldEnvironment:
			(n as WorldEnvironment).environment.glow_enabled = on

## the settings page switches between the 3D and the classic pixel picture; works in the middle of a match
func apply_style() -> void:
	toy = not GameSettings.classic_view
	if world2d != null:
		world2d.visible = not toy
	_glow2d(not toy)
	if bars != null:
		bars.visible = toy
	if not toy:
		screen3.visible = false
		sv.render_target_update_mode = SubViewport.UPDATE_DISABLED
		floor_layer.queue_redraw()
	elif gm.rounds != null and gm.state == C.S.PLAY and not _built:
		_reset3()

## the new look or today's (GameSettings.fine_art, 样片): can be switched in the middle of a match
func apply_look() -> void:
	if not gm.TEX.is_empty() and DisplayServer.get_name() != "headless":
		Art.patch(gm.TEX, preload("res://heroes_db.gd").HEROES, [])          # the skill icons of this look
	if gm.rounds != null and gm.state == C.S.PLAY and toy:
		_reset3()
	if hd != null:
		hd._skin()
		if gm.player != null:
			hd.hero_pic.texture = Art.hero(str(gm.player.hid))

func _pick_fx() -> void:
	if (fsk is FxFine) == GameSettings.fine_art:
		return
	fsk = FxFine.new() if GameSettings.fine_art else FxSkills.new()
	fsk.f = fxl
	fsk.vw = self
	_new_status()

func _new_status() -> void:
	fst = FxStatusFine.new() if GameSettings.fine_art else FxStatus.new()
	fst.f = fxl
	fst.sk = fsk
	fst.vw = self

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

var env3: Environment
var sun3: DirectionalLight3D
var fill3: DirectionalLight3D
var _curve3: Texture
var fover: FineOver = null    # bars and numbers of the new look
var fine: FineStage = null    # the arena of the new look, null = the look of today

## light and colour of the whole picture: today's, or the ones of the new look
func _grade(on: bool) -> void:
	env3.ambient_light_color = Color("d6d8e2") if on else Color("b3a9f2")
	env3.ambient_light_energy = 0.31 if on else 0.70
	env3.adjustment_color_correction = null if on else _curve3
	env3.fog_light_color = Color("16171c") if on else Color("33256b")
	env3.adjustment_saturation = 1.20 if on else 1.04
	env3.adjustment_contrast = 1.10 if on else 1.03
	env3.glow_intensity = 0.20 if on else 0.62
	env3.fog_density = 0.0045 if on else 0.0105
	env3.background_color = Color("0d0e12") if on else Color("191337")
	sun3.light_color = Color("fff0d8")
	sun3.light_energy = 0.84 if on else 1.42
	sun3.rotation_degrees = Vector3(-52, 36, 0) if on else Vector3(-58, 34, 0)
	fill3.light_energy = 0.22 if on else 0.30

func _build_arena() -> void:
	_pick_fx()
	fine = null
	fover = null
	wall_n = []
	if GameSettings.fine_art:
		fover = FineOver.new()
		fover.vw = self
	_grade(false)
	if GameSettings.fine_art and FineStage.has(gm.map_id):
		for c in arena.get_children():
			c.queue_free()
		_grade(true)
		fine = FineStage.new()
		fine.build(self)
		return
	for c in arena.get_children():
		c.queue_free()
	var R: float = C.ARENA_R * U
	floor_mat = ShaderMaterial.new()
	floor_mat.shader = FLOOR
	floor_mat.set_shader_parameter("R", R)
	if GameSettings.fine_art:              # maps without a painted ground yet (推车、乱战): the same quiet grey
		for q in [["base", "35363b"], ["base2", "3b3c41"], ["seam", "6a675c"], ["shade", "7e8088"]]:
			floor_mat.set_shader_parameter(q[0], Color(q[1]))
	var F: Vector2 = gm.terrain.field * U if gm.terrain != null else Vector2.ZERO
	var ground: Mesh = K.disc(R + 0.55, 96)
	if F != Vector2.ZERO:
		ground = PlaneMesh.new()
		ground.size = (F + Vector2(0.55, 0.55)) * 2.0
	var fl := K.part(arena, ground, floor_mat)
	fl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# platform edge
	var trim := K.mat(Color("4a4390"), {"rim": 0.5, "gloss": 0.3})
	for sg in ([-1.0, 1.0] if F != Vector2.ZERO else []):
		K.part(arena, K.rbox(Vector3(F.x * 2 + 2.0, 0.5, 0.5), 0.05), trim, Vector3(0, -0.09, sg * (F.y + 0.76)))
		K.part(arena, K.rbox(Vector3(0.5, 0.5, F.y * 2 + 2.0), 0.05), K.glow(side_col(0 if sg < 0.0 else 1), 1.2), Vector3(sg * (F.x + 0.76), -0.09, 0))
	if F == Vector2.ZERO:
		K.part(arena, K.lathe([Vector2(R + 0.50, 0.0), Vector2(R + 0.58, 0.16), Vector2(R + 0.95, 0.16), Vector2(R + 1.05, 0.02), Vector2(R + 0.98, -0.5), Vector2(R + 0.55, -1.6)], 96), trim)
		K.part(arena, K.torus(R + 0.77, 0.055, 120, 8), K.glow(Color("8f7dff"), 1.7), Vector3(0, 0.18, 0))
	for tm in (2 if F == Vector2.ZERO else 0):
		var a0: float = PI * 0.72 if tm == 0 else -PI * 0.28
		K.part(arena, K.torus(R + 0.77, 0.075, 60, 8, a0, a0 + PI * 0.56), K.glow(side_col(tm), 2.2), Vector3(0, 0.185, 0))
	_stands(R)
	var t = gm.terrain
	if t != null:
		for pl in t.circles:
			_pillar(p3(pl[0]), float(pl[1]) * U)
		wall_n = []
		for rc in t.rects:
			_wall(rc)
			if t.breaks.has(rc):
				wall_n.append([rc, arena.get_child(-1)])
		for rc in t.water:
			K.part(arena, K.rbox(Vector3(rc.size.x * U, 0.05, rc.size.y * U), 0.02), K.mat(Color("2b7fa8"), {"rim": 0.0, "line": 0.6, "gloss": 0.6}), p3(rc.get_center(), 0.01))
		for i in t.brush.size():
			_brush(p3(t.brush[i][0]), float(t.brush[i][1]) * U, i)
	for tm in 2:
		_pad(tm)
	match str(gm.rounds.obj.id):
		"cart": _cart()
		"throne": _throne()
		"zone": _zone()
		_: _core() if mv == null else mv.build()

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
	var led := K.glow(Color("ff9a3c") if gm.terrain.breaks.has(rc) else Color("a48bff"), 1.8)       # orange = an ultimate can smash it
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
	arena_lights.append(St.omni(w3, p + Vector3(0, 1.6, 0), c, 1.6, 5.5))

func _core() -> void:
	core_node = K.pivot(arena, p3(gm.rounds.obj.pos()))
	var r: float = gm.rounds.obj.radius() * U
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
	core_light = St.omni(w3, p3(gm.rounds.obj.pos()) + Vector3(0, 1.8, 0), Color("b9a8ff"), 1.3, 5.0)
	core_light.light_cull_mask = 1
	arena_lights.append(core_light)

## 推车: the cart in its circle, the lamps along the track, a gate at each end
var cart_n: Node3D
var cart_flag: ShaderMaterial
var cart_lamps: MultiMesh
var cart_way := 0.0          # wheels: how far it has rolled
var cart_s := 0.0
const LAMPS := 41

func _cart() -> void:
	var o = gm.rounds.obj
	core_node = K.pivot(arena, p3(o.pos()))
	var r: float = o.radius() * U
	var q := MeshInstance3D.new()
	q.mesh = _quad(r * 2.0)
	core_mat = _area_mat(4, Color(1, 1, 1), r)
	q.material_override = core_mat
	q.position.y = 0.024
	core_node.add_child(q)
	cart_n = fine.cart() if fine != null else CartModel.cart()
	core_node.add_child(cart_n)
	cart_flag = K.mat(Color.WHITE, {"emit": 0.35}).duplicate()
	for mi in cart_n.get_node("flag").get_children():
		(mi as MeshInstance3D).material_override = cart_flag
	core_light = St.omni(w3, p3(o.pos()) + Vector3(0, 2.0, 0), Color("ffe2b8"), 0.9, 4.5)
	core_light.light_cull_mask = 1
	for mi in cart_n.find_children("*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).layers = 2      # not lit by its own lamp
	arena_lights.append(core_light)
	cart_s = 0.0
	# the bed of the track, then its lamps: they take the colour of the side that is ahead, up to the cart
	var bed := K.mat(Color("4a4390"), {"rim": 0.0, "line": 0.0})
	for i in range(1, o.pts.size() if fine == null else 1):      # painted on the ground in the new look
		var a: Vector2 = o.pts[i - 1]
		var b: Vector2 = o.pts[i]
		var seg := K.part(arena, K.rbox(Vector3(a.distance_to(b) * U + 0.05, 0.02, 0.62), 0.008), bed, p3((a + b) * 0.5, 0.008))
		seg.rotation.y = -(b - a).angle()
		seg.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	cart_lamps = MultiMesh.new()
	cart_lamps.transform_format = MultiMesh.TRANSFORM_3D
	cart_lamps.use_colors = true
	cart_lamps.mesh = K.rbox(Vector3(0.07, 0.035, 0.50) if fine == null else Vector3(0.06, 0.03, 0.30), 0.015)
	cart_lamps.instance_count = LAMPS
	for i in LAMPS:
		var v: float = lerpf(-o.length, o.length, float(i) / float(LAMPS - 1))
		var dv: Vector2 = o.point(v + 4.0) - o.point(v - 4.0)
		cart_lamps.set_instance_transform(i, Transform3D(Basis(Vector3.UP, -dv.angle()), p3(o.point(v), 0.03)))
		cart_lamps.set_instance_color(i, _lamp_off())
	var li := MultiMeshInstance3D.new()
	li.multimesh = cart_lamps
	li.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var lm := StandardMaterial3D.new()
	lm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	lm.vertex_color_use_as_albedo = true
	li.material_override = lm
	arena.add_child(li)
	for tm in 2:
		var e: float = -o.length if tm == 0 else o.length
		var gt := fine.gate(side_col(tm)) if fine != null else CartModel.gate(side_col(tm))
		gt.position = p3(o.point(e))
		gt.rotation.y = -(o.point(0.99 * e) - o.point(e)).angle()
		arena.add_child(gt)

func _lamp_off() -> Color:
	return Color(0.55, 0.50, 0.85) if fine == null else Color(0.30, 0.27, 0.17)

func _sync_cart(d: float) -> void:
	var o = gm.rounds.obj
	var ps := p3(o.pos())
	core_node.position = ps
	core_light.position = ps + Vector3(0, 2.0, 0)
	cart_way += (o.s - cart_s) * U / 0.24
	cart_s = o.s
	cart_n.rotation.y = lerp_angle(cart_n.rotation.y, -o.heading().angle(), 1.0 - exp(-6.0 * d))
	for i in 4:
		(cart_n.get_node("wheel%d" % i) as Node3D).rotation.z = -cart_way
	var cr := cart_n.get_node("crystal") as Node3D
	cr.rotation.y = tt * 0.9
	cr.position.y = (1.12 if fine == null else 1.24) + sin(tt * 1.7) * 0.05
	(cart_n.get_node("flag") as Node3D).rotation.y = sin(tt * 3.4) * 0.22
	var who: int = o.pushing
	var c := Color(0.80, 0.78, 1.0) if fine == null else Color("ffd23c")      # nobody's = yellow, like the core
	if who == 2:
		c = TokW.WARN
	elif who >= 0:
		c = side_col(who)
	core_mat.set_shader_parameter("col", Color(c, 1.0 if o.is_open() else 0.45))
	core_mat.set_shader_parameter("t", tt if o.is_open() else 0.0)
	core_mat.set_shader_parameter("k", (o.heading() * (1.0 if who == 0 else -1.0)).angle())
	core_mat.set_shader_parameter("k2", 1.0 if who == 0 or who == 1 else 0.0)
	core_mat.set_shader_parameter("boost", 1.5 if fine == null else 1.05)
	if fine != null:
		fine.gem_m.set_shader_parameter("own", c)
	cart_flag.set_shader_parameter("base", c)
	cart_flag.set_shader_parameter("emit_col", c)
	var lead: int = o.ahead()
	for i in LAMPS:
		var v: float = lerpf(-o.length, o.length, float(i) / float(LAMPS - 1))
		var on: bool = lead >= 0 and v * o.s >= 0.0 and absf(v) <= absf(o.s)
		cart_lamps.set_instance_color(i, side_col(lead).lightened(0.1) if on else _lamp_off())

## 乱战: the throne in its circle (the two arcs around it are the points, full at 30), the crown over the one who wears it,
## the supply crate with its parachute and the ring where it lands
var throne_n: Node3D
var crown_n: Node3D
var crate_n: Node3D
var chute_n: Node3D
var drop_ringq: MeshInstance3D
var drop_ring: ShaderMaterial
var drop_beam: MeshInstance3D
var _crown_pop := 0.0
var _crown_of = null

func _throne() -> void:
	core_node = K.pivot(arena, Vector3.ZERO)
	var r: float = gm.rounds.obj.radius() * U
	var q := MeshInstance3D.new()
	q.mesh = _quad(r * 2.0 * 1.06)
	core_mat = _area_mat(2, ALLY, r)
	core_mat.set_shader_parameter("col2", FOE)
	core_mat.set_shader_parameter("boost", 1.5)
	q.material_override = core_mat
	q.position.y = 0.022
	core_node.add_child(q)
	throne_n = fine.throne() if fine != null else ThroneModel.throne()
	core_node.add_child(throne_n)
	core_light = St.omni(w3, Vector3(0, 2.3, 0.9), Color("ffd98a"), 1.3, 5.0)
	core_light.light_cull_mask = 1
	arena_lights.append(core_light)
	crown_n = ThroneModel.crown()
	arena.add_child(crown_n)
	crate_n = fine.crate() if fine != null else ThroneModel.crate()
	arena.add_child(crate_n)
	chute_n = ThroneModel.chute()
	crate_n.add_child(chute_n)
	drop_ringq = MeshInstance3D.new()
	drop_ringq.mesh = _quad(2.0)
	var dr: float = gm.rounds.obj.DROP_R * U
	drop_ring = _area_mat(0, Color("ffe08a"), dr)
	drop_ring.set_shader_parameter("boost", 1.4)
	drop_ringq.material_override = drop_ring
	drop_ringq.scale = Vector3(dr, 1, dr)
	arena.add_child(drop_ringq)
	drop_beam = K.part(arena, K.lathe([Vector2(0.30, 7.0), Vector2(0.42, 0.0)], 20), K.add_glow(Color(1.0, 0.8, 0.35, 0.10), 1.0))
	drop_beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for x in [crown_n, crate_n, drop_ringq, drop_beam]:
		(x as Node3D).visible = false

func _sync_throne(d: float) -> void:
	var o = gm.rounds.obj
	core_mat.set_shader_parameter("t", tt if o.is_open() else 0.0)
	core_mat.set_shader_parameter("k", o.progress(_viewer()))
	core_mat.set_shader_parameter("k2", o.progress(1 - _viewer()))
	core_mat.set_shader_parameter("boost", (1.6 if o.is_open() else 0.9) * (1.0 if fine == null else 0.70))
	(throne_n.get_node("star") as Node3D).rotation.z = sin(tt * 1.3) * 0.25
	# the crown
	var c = o.crown
	if c != _crown_of:
		_crown_of = c
		_crown_pop = 0.0
	_crown_pop = minf(1.0, _crown_pop + d * 2.6)
	crown_n.visible = c != null and not c.dead and _seen(c)
	if crown_n.visible:
		var e: float = 1.0 - pow(1.0 - _crown_pop, 3.0)
		crown_n.position = p3(c.position, tall(c) + 0.12 + (1.0 - e) * 1.4 + sin(tt * 2.4) * 0.03)
		crown_n.rotation.y = tt * 1.1
		crown_n.scale = Vector3.ONE * (0.6 + 0.55 * e)
	# the crate
	var on: bool = not o.drop.is_empty()
	crate_n.visible = on
	drop_ringq.visible = on
	drop_beam.visible = on
	if not on:
		return
	var p: Vector2 = o.drop["pos"]
	var k: float = clampf(float(o.drop["t"]) / o.DROP_FALL, 0.0, 1.0)
	var down: bool = o.drop_landed()
	var since: float = float(o.drop["t"]) - o.DROP_FALL
	crate_n.position = p3(p, 11.0 * (1.0 - k) + (absf(sin(minf(since, 0.5) * TAU)) * 0.22 * (1.0 - since * 2.0) if down and since < 0.5 else 0.0))
	crate_n.rotation = Vector3(sin(tt * 1.9) * 0.06, 0.35 + (0.0 if down else sin(tt * 1.1) * 0.3), cos(tt * 1.6) * 0.06) if not down else Vector3(0, 0.35, 0)
	chute_n.scale = Vector3.ONE * (1.0 if not down else maxf(0.001, 1.0 - since * 3.0))
	drop_ringq.position = p3(p, 0.045)
	drop_beam.position = p3(p)
	var by: int = int(o.drop["by"])
	drop_ring.set_shader_parameter("t", tt)
	drop_ring.set_shader_parameter("k", k if not down else clampf(maxf(float(o.drop["hold"][0]), float(o.drop["hold"][1])) / o.DROP_HOLD, 0.0, 1.0))
	drop_ring.set_shader_parameter("col", Color("ffe08a") if by in [-1, 2] else side_col(by))

## 移动据点: the lit circle in the colour of the side that scores, a column of light over it; the ring of the next one fills up while
## it is announced. The five empty circles are painted on the ground
var next_q: MeshInstance3D
var next_mat: ShaderMaterial
var next_beam: MeshInstance3D
var zone_m: ShaderMaterial              # the column
var _zone_at := Vector2.INF
var _zone_pop := 1.0
var wall_n: Array = []

func _zone() -> void:
	core_node = K.pivot(arena, p3(gm.rounds.obj.pos()))
	var r: float = gm.rounds.obj.radius() * U
	var q := MeshInstance3D.new()
	q.mesh = _quad(r * 2.0)
	core_mat = _area_mat(4, Color(1, 1, 1), r)
	q.material_override = core_mat
	q.position.y = 0.030
	core_node.add_child(q)
	core_beam = K.part(core_node, K.lathe([Vector2(r * 0.985, 0.9), Vector2(r * 0.985, 0.0)], 64), K.add_glow(Color(1.0, 0.86, 0.42, 0.05), 1.0))
	core_beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	core_light = St.omni(w3, p3(gm.rounds.obj.pos(), 2.2), Color("ffe08a"), 0.9, 6.0)
	core_light.light_cull_mask = 1
	arena_lights.append(core_light)
	next_q = MeshInstance3D.new()
	next_q.mesh = _quad(r * 2.0)
	next_mat = _area_mat(0, Color("ffd23c"), r)
	next_mat.set_shader_parameter("boost", 0.85)
	next_q.material_override = next_mat
	next_q.visible = false
	arena.add_child(next_q)
	_zone_at = Vector2.INF

func _sync_zone(d: float) -> void:
	var o = gm.rounds.obj
	if o.pos() != _zone_at:
		_zone_at = o.pos()
		_zone_pop = 0.0
	_zone_pop = minf(1.0, _zone_pop + d * 2.2)
	var e1: float = 1.0 - pow(1.0 - _zone_pop, 3.0)
	core_node.position = p3(o.pos())
	core_node.scale = Vector3.ONE * (0.25 + 0.75 * e1)
	core_light.position = p3(o.pos(), 2.2)
	var on: bool = o.is_open()
	var c := Color("ffd23c")
	if on and o.who == 2:
		c = Color("fff3d0")
	elif on and o.who >= 0:
		c = side_col(o.who)
	core_mat.set_shader_parameter("col", Color(c, 1.0 if on else 0.55))
	core_mat.set_shader_parameter("t", tt * (2.2 if on and o.who in [0, 1] else 1.0) if on else 0.0)
	core_mat.set_shader_parameter("k2", 0.0)
	core_mat.set_shader_parameter("boost", 1.15 if fine != null else 1.5)
	core_light.light_color = c
	core_beam.material_override = K.add_glow(Color(c, 0.07 if on else 0.03), 1.0)
	next_q.visible = o.warned()
	if next_q.visible:
		next_q.position = p3(o.zone_pos(o.next_id()), 0.032)
		next_mat.set_shader_parameter("k", 1.0 - o.moves_in() / o.WARN)
		next_mat.set_shader_parameter("t", tt)

func _zone_state(o) -> String:
	if o.rule != "any":
		return "%d : %d" % [o.inside_n[_viewer()], o.inside_n[1 - _viewer()]]
	match o.who:
		-1: return "没人"
		2: return "争夺中" if o.overtime else "双方得分"
	return "我方得分" if o.who == _viewer() else "对手得分"

## what the player has to know about the points, wherever he is: the head count under the lit one, the countdown at the next one,
## an arrow at the edge of the screen when one of them is out of sight
func _zone_words() -> void:
	var o = gm.rounds.obj
	var list := [[o.pos(), o.zone_name(o.zone_id()), Color("ffd23c") if o.who in [-1, 2] else side_col(o.who).lightened(0.2), _zone_state(o) if gm.rounds.phase == "live" else "", o.radius()]]
	if o.warned():
		list.append([o.zone_pos(o.next_id()), o.zone_name(o.next_id()), Color("ffd23c"), "%d 秒后" % int(ceil(o.moves_in())), o.radius()])
	_mark_points(list)

## [[place, its short name, colour, what goes on there, radius], ...]: a line under each circle in sight, an arrow at the edge for the others
func _mark_points(list: Array) -> void:
	var box := Rect2(Vector2(120, 140), Vector2(1280 - 330, 720 - 350))
	for q in list:
		var at: Vector2 = to_screen(q[0], 0.0)
		if box.grow(60.0).has_point(at):
			var low: Vector2 = to_screen(q[0] + Vector2(0, float(q[4])), 0.0) + Vector2(0, 26)
			_label(low + Vector2(-90, 0), ("%s   %s" % [q[1], q[3]]).strip_edges(), 180, 20, q[2])
			continue
		var c: Vector2 = box.get_center()
		var dv: Vector2 = at - c
		var k: float = minf(box.size.x * 0.5 / maxf(absf(dv.x), 1.0), box.size.y * 0.5 / maxf(absf(dv.y), 1.0))
		var p: Vector2 = c + dv * k
		var dir: Vector2 = dv.normalized()
		var tip: Vector2 = p + dir * 30.0
		bars.draw_circle(p, 21.0, Color(0.06, 0.06, 0.08, 0.88))
		bars.draw_arc(p, 21.0, 0, TAU, 32, q[2], 3.0)
		bars.draw_colored_polygon(PackedVector2Array([tip + dir * 9.0, tip + dir.orthogonal() * 9.0 - dir * 5.0, tip - dir.orthogonal() * 9.0 - dir * 5.0]), q[2])
		_label(p + Vector2(-30, 6), str(q[1]), 60, 15, q[2])
		if str(q[3]) != "":
			_label(p + Vector2(-60, 40 if dir.y < 0.6 else -30), str(q[3]), 120, 13, Color.WHITE)          # at the lower edge above it: below are the buffs

## the venue around the platform: stands with a crowd and light sticks, big screens, light cones
func _stands(R: float) -> void:
	var rg := RandomNumberGenerator.new()
	rg.seed = 4
	var F: Vector2 = gm.terrain.field * U if gm.terrain != null else Vector2.ZERO           # a long map: rows along the four sides
	var bowl := K.mat(Color("131418") if GameSettings.fine_art else Color("1d1842"), {"line": 0.0, "rim": 0.0})
	if F == Vector2.ZERO:
		K.part(arena, K.lathe([Vector2(R + 3.2, -2.2), Vector2(R + 16.0, 3.4), Vector2(R + 16.2, -3.0)], 72), bowl)
	else:
		for sg in [-1.0, 1.0]:
			K.part(arena, K.rbox(Vector3(F.x * 2 + 30.0, 0.2, 14.0), 0.02), bowl, Vector3(0, 0.55, sg * (F.y + 9.6)), Vector3(-23.6 * sg, 0, 0))
			K.part(arena, K.rbox(Vector3(14.0, 0.2, F.y * 2 + 30.0), 0.02), bowl, Vector3(sg * (F.x + 9.6), 0.55, 0), Vector3(0, 0, 23.6 * sg))
	# thousands of them, a few pixels each: as few triangles as the shape allows (measured on an M1: the first version cost 3 ms)
	var body := K.loft([Vector3(0, 0, 0), Vector3(0, 0.34, 0)], [0.17, 0.13], 5, Vector3(0, 0, 1), 1)
	var headm := K.ell(Vector3(0.14, 0.14, 0.14), 6, 4)
	var stick := K.loft([Vector3(0, 0, 0), Vector3(0, 0.34, 0)], [0.030, 0.030], 3, Vector3(0, 0, 1), 1, false)
	var pts := []
	for ring in 9:
		var rr: float = R + 3.9 + ring * 0.92
		var y: float = -2.2 + (rr - R - 3.2) * 0.4375
		if F != Vector2.ZERO:
			var out: float = 3.9 + ring * 0.92
			for sg in [-1.0, 1.0]:
				for along in [true, false]:
					var half: float = (F.x if along else F.y) + (out if along else 2.0)
					for i in int(half * 2.0 / 0.66):
						if rg.randf() < 0.86:
							var o: float = -half + i * 0.66 + rg.randf_range(-0.05, 0.05)
							var at := Vector3(o, y + 0.05, sg * (F.y + out)) if along else Vector3(sg * (F.x + out), y + 0.05, o)
							pts.append(Transform3D(Basis(Vector3.UP, atan2(at.x, at.z) if not along else (0.0 if sg > 0.0 else PI)).scaled(Vector3.ONE * rg.randf_range(0.80, 1.0)), at))
			continue
		var n: int = int(TAU * rr / 0.66)
		for i in n:
			if rg.randf() < 0.86:
				var a: float = TAU * i / n + rg.randf_range(-0.012, 0.012)
				pts.append(Transform3D(Basis(Vector3.UP, -a + PI / 2).scaled(Vector3.ONE * rg.randf_range(0.80, 1.0)), Vector3(cos(a) * rr, y + 0.05, sin(a) * rr)))
	var dark: bool = GameSettings.fine_art          # the new look: a dark hall, so nothing at the edge asks for attention
	var cols := [Color("34353c"), Color("3e3f47"), Color("2a2b31")] if dark else [Color("4a3f8a"), Color("5a4596"), Color("3d3478")]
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
			mi.material_override = K.mat(cols[q] if part_i == 0 else Color("c79a8a").darkened(0.35 if dark else 0.0) if q == 0 else Color("a87c78").darkened(0.35 if dark else 0.0) if q == 1 else Color("8c6a72").darkened(0.35 if dark else 0.0), {"line": 0.0, "rim": 0.2 if dark else 0.5, "rim_col": Color("8a8b94") if dark else Color("8f7dff")})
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
		mi2.set_meta("stick", sc[q])
		arena.add_child(mi2)
	for a in [35.0, 145.0, 215.0, 325.0]:
		var d := Vector3(cos(deg_to_rad(a)), 0, sin(deg_to_rad(a)))
		var n3 := K.pivot(arena, (d * (R + 1.9) if F == Vector2.ZERO else Vector3(signf(d.x) * (F.x + 1.9), 0, signf(d.z) * (F.y + 1.9))) + Vector3(0, -0.4, 0))
		n3.rotation.y = atan2(-d.x, -d.z)
		var col: Color = ALLY if d.x < 0 else FOE
		K.part(n3, K.rbox(Vector3(0.20, 3.2, 0.20), 0.05), K.mat(Color("2c2d33") if dark else Color("3b3672")), Vector3(0, 1.2, 0))
		K.part(n3, K.rbox(Vector3(1.9, 1.15, 0.14), 0.06), K.mat(Color("1d1e23") if dark else Color("2b2658")), Vector3(0, 2.9, 0))
		K.part(n3, K.rbox(Vector3(1.72, 0.97, 0.05), 0.03), K.glow(col.darkened(0.45), 1.0), Vector3(0, 2.9, 0.07))
		K.part(n3, K.plate(K.star_poly(4, 0.40, 0.13), 0.05, 0.02), K.glow(col.lightened(0.35), 1.6), Vector3(0, 2.9, 0.11))

# ============================================================ heroes
func _hero_node(h) -> Dictionary:
	if GameSettings.fine_art and RigHero.can(str(h.hid)):
		return _rig_node(h)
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
	return {"n": n, "base": base, "bm": bm, "fade": 0.0, "pos": h.position, "phase": 0.0, "flash": 0.0, "hp": h.hp, "yaw": PI / 2 - h.face, "lean": 0.0, "dead": false,
		"body": n.get_node("body"), "armL": n.find_child("armL", true, false), "armR": n.find_child("armR", true, false), "head": n.find_child("head", true, false),
		"legL": n.find_child("legL", true, false), "legR": n.find_child("legR", true, false), "scarf": n.find_child("scarf", true, false), "weapon": n.find_child("weapon", true, false),
		"meshes": n.find_children("*", "MeshInstance3D", true, false), "act": 0.0, "act_kind": ""}

## a hero with a skeleton (view/rig_hero.gd), and the ring under him
func _rig_node(h) -> Dictionary:
	var pace: Dictionary = (gm.last_cfg.get("setup", {}) as Dictionary).get("pace", {})
	RigHero.body = float(pace.get("body", RigHero.BODY))
	RigHero.head = float(pace.get("head", RigHero.HEAD))
	far = float(pace.get("far", FAR))
	var rh := RigHero.new()
	rh.setup(h, self, w3)
	var sc := Color(FOE if h.team != _viewer() else ALLY, 0.75)
	rh._all("side", sc)
	var base := MeshInstance3D.new()
	base.mesh = _quad(1.0)
	var bm := _area_mat(3, side_col(h.team), 0.6)
	bm.set_shader_parameter("boost", 1.25)
	base.material_override = bm
	w3.add_child(base)
	var calm := MeshInstance3D.new()                     # quiet ground round his feet: takes the light out of the effects he stands in
	calm.mesh = _quad(1.0)
	calm.material_override = _calm_mat()
	calm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	calm.scale = Vector3.ONE * 1.25
	w3.add_child(calm)
	return {"n": rh.n, "base": base, "bm": bm, "rig": rh, "fade": 0.0, "calm": calm}

var _calm: ShaderMaterial
func _calm_mat() -> ShaderMaterial:
	if _calm == null:
		_calm = ShaderMaterial.new()
		_calm.shader = Shader.new()
		_calm.shader.code = "shader_type spatial;\nrender_mode unshaded, depth_draw_never, shadows_disabled;\nvoid fragment() { float d = length(UV - 0.5) * 2.0; ALBEDO = vec3(0.035, 0.036, 0.045); ALPHA = 0.62 * smoothstep(1.0, 0.30, d); }"
		_calm.render_priority = 30                         # after everything that lies on the ground, before the heroes (rig.gd)
	return _calm

func _sync_rig(h, s: Dictionary, d: float) -> void:
	var rh: RigHero = s["rig"]
	var over: bool = gm.state == C.S.END
	var vis: bool = over or (not h.dead and _seen(h))
	if over and rh.fin < 0.0:
		rh.finale(h.team == int(gm.winner), 0.0)             # everybody turns to the camera
	rh.sync(d, vis)
	fst.sync(h, vis, tall(h) - 0.10)
	var fade: float = 0.5 if vis and not over and h.team == _viewer() and gm.terrain != null and gm.terrain.brush_at(h.position) >= 0 else 0.0
	if absf(fade - float(s["fade"])) > 0.01:
		s["fade"] = fade
		rh.fade(fade)
	var b: MeshInstance3D = s["base"]
	b.visible = vis
	b.position = p3(h.position, 0.03)
	b.scale = Vector3.ONE * (h.hit_r * U / 0.40)
	var cm: MeshInstance3D = s["calm"]
	cm.visible = vis
	cm.position = p3(h.position, 0.075)
	(s["bm"] as ShaderMaterial).set_shader_parameter("k", h.face)

func _sync_heroes(d: float) -> void:
	for h in gm.heroes:
		if not hs.has(h):
			hs[h] = _hero_node(h)
		var s: Dictionary = hs[h]
		if s.has("rig"):
			_sync_rig(h, s, d)
			continue
		var n: Node3D = s["n"]
		var vis: bool = not h.dead and _seen(h)
		n.visible = vis
		(s["base"] as Node3D).visible = vis
		fst.sync(h, vis, tall(h) - 0.10)
		# own heroes hiding in the brush are see-through
		var fade: float = 0.5 if vis and h.team == _viewer() and gm.terrain != null and gm.terrain.brush_at(h.position) >= 0 else 0.0
		if absf(fade - float(s["fade"])) > 0.01:
			s["fade"] = fade
			for mi in s["meshes"]:
				(mi as GeometryInstance3D).transparency = fade
		if h.dead:
			if not bool(s["dead"]):
				s["dead"] = true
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
		b.scale = Vector3.ONE * (h.hit_r * U / 0.40)      # the ring (0.80 of the half quad) is exactly the hit radius
		(s["bm"] as ShaderMaterial).set_shader_parameter("k", h.face)

# ============================================================ projectiles and ground areas
func _sync_shots(d: float) -> void:
	# basic attacks: a tracer with a bright head, in the colours of the shooter; the head's rim is the colour of the side
	bolt_live = _track(bolt_live, gm.bolts, func(b: Dictionary) -> Dictionary:
		var ow = b["owner"]
		var c: Array = fsk.pal(str(ow.hid)) if ow != null and is_instance_valid(ow) else fsk.pal("_gold")
		var sc := side_col(int(b["team"]))
		var p := p3(b["pos"], 0.72)
		return {"b": b, "c": c, "p0": p, "e": fxl.ribbon(FxT.TRACER, p, p, 0.20, 1.0, [c[0], c[1].lerp(sc, 0.35), sc, sc], {"held": true}),
			"h": fsk.bolt_head(ow, b, p, c, sc)}, func(s: Dictionary) -> void:
		var b: Dictionary = s["b"]
		fxl.drop(s["h"])
		fxl.let_go(s["e"], 0.08)
		if not (b["hit"] as Array).is_empty() or float(b["left"]) > 1.0:
			fsk.bolt_end(b["pos"], (b["dir"] as Vector2).angle(), s["c"]), "b")
	for s in bolt_live:
		var p := p3(s["b"]["pos"], 0.72)
		var dv: Vector2 = s["b"]["dir"]
		fxl.span(s["e"], p - Vector3(dv.x, 0, dv.y) * minf(1.5, p.distance_to(s["p0"])), p)
		s["h"].n.position = p
	var shots := []
	var zones := []
	var holes := []
	for h in gm.heroes:
		if "shots" in h.kit:
			for x in h.kit.shots:
				shots.append(x)
				_owner[shots.size() - 1] = h
		if "zones" in h.kit:
			for x in h.kit.zones:
				zones.append([x, h])
		if "sings" in h.kit:
			for x in h.kit.sings:
				holes.append([x, h])
	shot_live = _track(shot_live, shots, func(x: Dictionary) -> Dictionary: return fsk.shot_new(_owner[_index(shots, x)], x), fsk.shot_end, "sh")
	for s in shot_live:
		fsk.shot_move(s, d)
	zone_live = _track(zone_live, zones.map(func(q): return q[0]), func(x: Dictionary) -> Dictionary:
		for q in zones:
			if is_same(q[0], x):
				return fsk.zone_new(q[1], x)
		return {}, fsk.zone_end, "z")
	for s in zone_live:
		fsk.zone_move(s, d)
	hole_live = _track(hole_live, holes.map(func(q): return q[0]), func(x: Dictionary) -> Dictionary: return fsk.hole_new(holes[0][1], x), fsk.zone_end, "z")
	for s in hole_live:
		fsk.zone_move(s, d)
	# the outline of every area: one language for all heroes, by side (docs/design/对战美术评估与优化方案.md A2)
	var ai := 0
	for q in zones:
		var z: Dictionary = q[0]
		if ai >= area_pool.size():
			var qm := MeshInstance3D.new()
			qm.mesh = _quad(2.0)
			var am := _area_mat(0, FOE, 2.0)
			am.render_priority = -1
			qm.material_override = am
			w3.add_child(qm)
			area_pool.append(qm)
		var q2: MeshInstance3D = area_pool[ai]
		q2.visible = true
		var r: float = float(z["r"]) * U
		q2.position = p3(z["pos"], 0.050 + 0.002 * ai)
		q2.scale = Vector3(r, 1.0, r)
		var mm: ShaderMaterial = q2.material_override
		mm.set_shader_parameter("kind", 0 if str(z["kind"]) == "delay" else 5)
		mm.set_shader_parameter("col", HEALC if bool(z["heal"]) else side_col(int(z["team"])))
		mm.set_shader_parameter("rad", r)
		mm.set_shader_parameter("k", clampf(float(z["t"]) / maxf(float(z["dur"]), 0.01), 0.0, 1.0))
		mm.set_shader_parameter("t", tt)
		mm.set_shader_parameter("boost", 1.35)
		ai += 1
	for j in range(ai, area_pool.size()):
		(area_pool[j] as Node3D).visible = false

var _owner := {}
static func _index(list: Array, x) -> int:
	for i in list.size():
		if is_same(list[i], x):
			return i
	return -1

## keeps one record per thing of the match: makes it when the thing appears, ends it when the thing is gone.
## The dictionaries of the match are compared by identity; nothing is written into them.
func _track(have: Array, now: Array, make: Callable, end: Callable, key: String) -> Array:
	var out := []
	for s in have:
		if _index(now, s[key]) >= 0:
			out.append(s)
		else:
			end.call(s)
	for x in now:
		var known := false
		for s in out:
			if is_same(s[key], x):
				known = true
				break
		if not known:
			out.append(make.call(x))
	return out

## pixels of the 3D picture per unit of the 2D canvas
func _s2() -> Vector2:
	return Vector2(sv.size) / get_viewport().get_visible_rect().size

## the point of the arena floor (2D world units) under a point of the canvas
func ground_at(mp: Vector2) -> Vector2:
	var q0: Vector2 = mp * _s2()
	var a: Vector3 = cam3.project_ray_origin(q0)
	var d: Vector3 = cam3.project_ray_normal(q0)
	if d.y > -0.0001:
		return gm.player.position
	var q: Vector3 = a + d * ((0.35 - a.y) / d.y)
	return Vector2(q.x, q.z) / U

## keeps the frame rate: when the average frame of 1.5 s is slower than 60 a second, the 3D picture is drawn a little
## smaller (never below 60 %) and scaled up; the HUD keeps its full resolution. If that does not help (the processor is the
## limit, not the graphics), the size goes back up and stays.
static var adapt := true          # pictures and films (sim/) turn it off
var _q_t := 0.0
var _q_n := 0
var _q_prev := 0.0
var _q_fail := 0
var _q_skip := 2.0             # the first seconds of a match load things: they say nothing about the speed of the computer
func _adapt(delta: float) -> void:
	if OS.has_feature("movie") or not adapt:         # a film is written frame by frame: slow, but nobody waits for it
		return
	var d: float = delta / maxf(Engine.time_scale, 0.01)
	_q_skip = maxf(0.0, _q_skip - d)
	if d > 0.1 or _q_skip > 0.0 or _q_fail >= 2:            # a hitch (loading, window moved) is not a slow computer
		return
	_q_t += d
	_q_n += 1
	if _q_t < 1.5:
		return
	var avg: float = _q_t / _q_n
	_q_t = 0.0
	_q_n = 0
	if _q_prev > 0.0:
		if avg > _q_prev * 0.96:
			_q_fail += 1
			sv.scaling_3d_scale = minf(1.0, sv.scaling_3d_scale + 0.1)
		_q_prev = 0.0
		return
	if avg > 0.0182 and sv.scaling_3d_scale > 0.61:
		_q_prev = avg
		sv.scaling_3d_scale -= 0.1

## where the mouse points in the arena
func aim_point() -> Vector2:
	if not toy or not _built:
		return super()
	return ground_at(get_viewport().get_mouse_position())

## a point of the arena on the canvas (for tests and the tutorial)
func to_screen(p: Vector2, y := 0.0) -> Vector2:
	return cam3.unproject_position(p3(p, y)) / _s2()

func menu_frame(delta: float) -> void:
	super(delta)
	if screen3.visible:
		screen3.visible = false
		sv.render_target_update_mode = SubViewport.UPDATE_DISABLED

func _norm(c: Color) -> Color:
	var m: float = maxf(c.r, maxf(c.g, c.b))
	return Color(c.r / m, c.g / m, c.b / m) if m > 1.0 else Color(c.r, c.g, c.b)

func _hcol(h) -> Color:
	return _norm(h.def["col"])

# ============================================================ one-off effects (called by the match)
func _burst(pos: Vector2, col: Color, amount := 14, spd := 300.0, life := 0.5, scl := 3.0) -> void:
	if not toy:
		super(pos, col, amount, spd, life, scl)
		return
	fsk.generic_burst(pos, mini(amount, 26), spd, life + 0.15, _norm(col))

func _ring(pos: Vector2, r0: float, r1: float, life: float, col: Color, width: float) -> void:
	if not toy:
		super(pos, r0, r1, life, col, width)
		return
	fsk.generic_ring(pos, maxf(r0, r1), life, _norm(col))

func swing_fx(h, dir: Vector2, strong: bool) -> void:
	if not toy:
		super(h, dir, strong)
		return
	fsk.swing(h, dir, strong)
	sfx("swing", rng.randf_range(0.9, 1.15) * (0.85 if strong else 1.0), -18.0, 0.04)

## what a skill looks like (view/fx/fx_skills.gd); the classic picture says false and gets its rings and bursts
func skill_fx(h, s: String, ev: String, p: Vector2, r: float, o: Dictionary) -> bool:
	if not toy or fsk == null:
		return false
	if ev == "down":
		fsk.knocked_out(p, side_col(h.team))
		return true
	return fsk.play(h, s, ev, p, r, o)

func slash_fx(h, tgt, strong: bool) -> void:
	if not toy:
		super(h, tgt, strong)
		return
	swing_fx(h, (tgt.position - h.position).normalized(), strong)

func x_slash_fx(p: Vector2, col: Color) -> void:
	if not toy:
		super(p, col)
		return
	fxl.flash(FxT.CROSS, p3(p, 0.8), 2.6, 0.35, [Color.WHITE, _norm(col), _norm(col), _norm(col)])

func beam_fx(a: Vector2, b: Vector2, col: Color, scl := 1.0) -> void:
	if not toy:
		super(a, b, col, scl)
		return
	var c := _norm(col)
	fxl.ribbon(FxT.BEAM, p3(a, 0.7), p3(b, 0.7), 0.55 * scl, 0.35, [Color.WHITE, c, c.darkened(0.3), c])

func _bolt(a: Vector2, b: Vector2, col := Color(2.4, 2.2, 0.8)) -> void:
	if not toy:
		super(a, b, col)
		return
	var c := _norm(col)
	fxl.ribbon(FxT.BOLT, p3(a, 0.75), p3(b, 0.75), 0.75, 0.30, [Color.WHITE, c.lightened(0.2), c, c])
	fxl.flash(FxT.STAR, p3(b, 0.75), 0.9, 0.10, [Color.WHITE, c.lightened(0.2), c, c], {"n": 5.0})

func ghost(h, p: Vector2, col: Color) -> void:
	if not toy:
		super(h, p, col)
		return
	fxl.flash(FxT.SOFT, p3(p, 0.75), 1.5, 0.35, [Color.WHITE, _norm(col), _norm(col), _norm(col)])

func _popup(pos: Vector2, text: String, style := "set", always := true, jitter := 0.0) -> void:
	if not toy:
		super(pos, text, style, always, jitter)
		return
	if fover != null:
		fover.pop(pos, text, style, always or hd.bc_watch or gm.autopilot)
		return
	var col := Color.WHITE
	var size := 20
	match style:
		"big": col = Color("ffd34f"); size = 32
		"skill": col = Color("9ff0ff"); size = 26
		"skill_tank": col = TokW.TANK; size = 24
		"skill_carry": col = TokW.CARRY; size = 24
		"skill_support": col = TokW.SUPPORT; size = 24
		"crit": col = TokW.AMBER; size = 30
		"heal": col = HEALC; size = 24
		"gold": col = Color("ffd34f"); size = 18
		"hurt": col = Color("ff6a78"); size = 22
		"memory": col = TokW.MEMORY; size = 26
	if pop.size() > 44:
		pop.pop_front()
	if not (always or hd.bc_watch or gm.autopilot):
		size /= 2
	pop.append({"p": p3(pos + Vector2(rng.randf_range(-1, 1) * maxf(jitter, 12.0), 0), 1.5), "t": 0.0, "text": text, "col": col, "size": size})

# ============================================================ overlay: bars, names, numbers
const ST_ICON := {"stun": "status_stun", "root": "status_root", "silence": "status_silence", "taunt": "status_taunt", "mark": "status_mark", "charged": "status_charged"}
var _st_tex := {}
func _st(n: String) -> Texture2D:
	if not _st_tex.has(n):
		var p := "res://art/toy/%s.png" % n
		_st_tex[n] = load(p) if ResourceLoader.exists(p) else null
	return _st_tex[n]

func tall(h) -> float:
	return float(TALL.get(str(h.hid), 1.85)) * (RigHero.body if fine != null else 1.0)

const TALL := {"seer": 2.35, "frost": 1.95, "anchor": 2.0, "lumen": 2.0, "banner": 2.15, "harborlight": 2.1, "aegis": 2.0, "rail": 1.95, "breakwater": 1.95, "bedrock": 2.0, "falcon": 2.1, "echo": 2.05, "drift": 2.05}
const INK := Color(0.08, 0.05, 0.18, 0.94)

func _draw_bars() -> void:
	if not toy or not _built or gm.state != C.S.PLAY:
		return
	var w := 76.0
	for h in gm.heroes:
		if h.dead or not _seen(h) or not hs.has(h):
			continue
		if fover != null:
			fover.bar(bars, h, w)
			continue
		var o := _bar_at(h, w)
		var col: Color = side_col(h.team) if not h.is_player or hd.bc_watch else Color("6fe39a")
		bars.draw_style_box(_sb(INK, 5), Rect2(o - Vector2(4, 4), Vector2(w + 8, 18)))
		var k: float = clampf(h.hp / h.max_hp, 0.0, 1.0)
		bars.draw_style_box(_sb(Color(0.24, 0.19, 0.44), 3), Rect2(o, Vector2(w, 7)))
		if k > 0.03:
			bars.draw_style_box(_sb(col, 3), Rect2(o, Vector2(w * k, 7)))
			bars.draw_rect(Rect2(o + Vector2(2, 1), Vector2(maxf(0.0, w * k - 4), 2)), col.lightened(0.45))
		if h.barrier > 0.0:
			bars.draw_rect(Rect2(o + Vector2(w * k, 0), Vector2(minf(w - w * k + 4.0, w * h.barrier / h.max_hp), 7)), Color.WHITE)
		for q in range(1, 5):
			bars.draw_rect(Rect2(o + Vector2(w * q / 5.0 - 0.5, 0), Vector2(1, 7)), Color(INK, 0.7))
		bars.draw_rect(Rect2(o + Vector2(0, 8.5), Vector2(w * clampf(h.mana / h.mana_max, 0.0, 1.0), 2)), Color(0.45, 0.62, 1.0))
		# role badge on the left end
		bars.draw_circle(o + Vector2(-8, 5), 10.0, INK)
		bars.draw_circle(o + Vector2(-8, 5), 8.0, {"tank": TokW.TANK, "carry": TokW.CARRY, "support": TokW.SUPPORT}.get(h.role(), TokW.T2))
		Art.draw_role(bars, o + Vector2(-8, 5), 5.0, h.role(), INK)
		var nm: String = str(h.display_name())
		_label(o + Vector2(-20, -8), nm, w + 40, 13, Color.WHITE if h.is_player else col.lightened(0.45))
		# what the hero is casting or charging
		var kc := -1.0
		if h.charging != "":
			kc = h.charge
		elif h.casting() and h.cast_t > 0.0:
			kc = clampf(1.0 - h.cast_t / maxf(h.cast_point_total(), 0.01), 0.0, 1.0)
		if kc >= 0.0:
			var cc := TokW.WARN if kc >= 1.0 else _hcol(h).lightened(0.2)
			bars.draw_style_box(_sb(INK, 3), Rect2(o + Vector2(-1, 14), Vector2(w + 2, 7)))
			bars.draw_style_box(_sb(cc, 2), Rect2(o + Vector2(0, 15), Vector2(maxf(4.0, w * kc), 5)))
			if h.casting() and not h.is_player and h.sdef.has(h.cast_skill):
				_label(o + Vector2(-20, 34), str(h.sdef[h.cast_skill]["name"]), w + 40, 12, cc.lightened(0.3))
		var x: float = o.x + w + 6.0
		for sn in ST_ICON:
			var on: bool = h.stun > 0.0 if sn == "stun" else h.silence > 0.0 if sn == "silence" else h.mark > 0.0 if sn == "mark" else h.charged > 0.0 if sn == "charged" else h.has_buff(sn)
			var tx := _st(str(ST_ICON[sn]))
			if on and tx != null:
				bars.draw_texture_rect(tx, Rect2(Vector2(x, o.y - 7), Vector2(22, 22)), false)
				x += 22.0
	# captain's orders, over every bar: the focus mark and the bubbles, above the names
	var focus = marked()[0]
	var taken: Array = []     # every bar with its level badge and name
	for h in gm.heroes:
		if not h.dead and _seen(h) and hs.has(h):
			taken.append(Rect2(_bar_at(h, w) + Vector2(-18 if fover == null else -30, -20), Vector2(w + (24 if fover == null else 36), 34)))
	if focus != null and not focus.dead and _seen(focus) and hs.has(focus):
		var tip: Vector2 = _bar_at(focus, w) + Vector2(w / 2.0, -22.0)
		draw_focus_mark(bars, tip)
		taken.append(Rect2(tip + Vector2(-13, -16), Vector2(26, 16)))
	for h in gm.heroes:
		var say := say_of(h)
		if say == "" or h.dead or not _seen(h) or not hs.has(h):
			continue
		var at: Vector2 = _bar_at(h, w) + Vector2(w / 2.0, -21.0 if h != focus else -40.0)
		var box := Rect2(at + Vector2(-bubble_width(say) / 2.0, -33), Vector2(bubble_width(say), 33))
		var up := lift_clear(box, taken, 70.0)
		taken.append(Rect2(box.position - Vector2(0, up), box.size))
		draw_bubble(bars, at - Vector2(0, up), say)
	_draw_reticle()
	if not gm.rounds.orb.is_empty():
		var od: Vector2 = cam3.unproject_position(p3(gm.rounds.orb["pos"], 1.75)) / _s2()
		_label(od + Vector2(-60, 0), (hd._short(gm.team_names[int(gm.rounds.orb["team"])]) + "的能量球") if hd.bc_watch else "救援能量球" if int(gm.rounds.orb["team"]) == _viewer() else "对手的能量球", 120, 13, Color("ffe08a"))
	if gm.rounds.obj.id == "core" and gm.rounds.phase == "live" and gm.rounds.obj.is_open():
		_core_share()
	if gm.rounds.obj.id == "zone" and gm.rounds.phase != "post" and gm.state == C.S.PLAY:
		_zone_words()
	if mv != null and gm.rounds.phase != "post" and gm.state == C.S.PLAY:
		mv.words()
	if gm.rounds.obj.id == "throne" and not gm.rounds.obj.drop.is_empty():
		var o2 = gm.rounds.obj
		var dd: Vector2 = cam3.unproject_position(p3(o2.drop["pos"], 1.35)) / _s2()
		_label(dd + Vector2(-60, 0), "空投" if o2.drop_landed() else "空投 %d" % int(ceil(o2.DROP_FALL - float(o2.drop["t"]))), 120, 15, Color("ffe08a"))
	for q in gm.rounds.packs:
		var pd: Vector2 = to_screen(q["pos"], 0.0) + Vector2(0, 40)
		_label(pd + Vector2(-60, 0), str(gm.rounds.PACK_KINDS[q["kind"]]["name"]), 120, 13, (MatchT.PACK_COL[q["kind"]] as Color).lightened(0.35))
	for q in mem_say:
		var ms: Vector2 = to_screen(q[0], 0.1)
		_label(ms + Vector2(-90, 6), str(q[1]), 180, 18, TokW.MEMORY)
	if fover != null:
		fover.draw_pops(bars)
	for q in pop:
		var pp: Vector2 = cam3.unproject_position(q["p"]) / _s2() + Vector2(0, -44.0 * (1.0 - pow(1.0 - minf(float(q["t"]) / 0.6, 1.0), 3.0)))
		var al: float = clampf((0.75 - float(q["t"])) / 0.35, 0.0, 1.0)
		var sz: int = int(q["size"])
		bars.draw_string_outline(Tok.pixel, pp + Vector2(-60, 0), str(q["text"]), HORIZONTAL_ALIGNMENT_CENTER, 120, sz, 7, Color(0.05, 0.03, 0.13, al))
		bars.draw_string(Tok.pixel, pp + Vector2(-60, 0), str(q["text"]), HORIZONTAL_ALIGNMENT_CENTER, 120, sz, Color(q["col"], al))

## how much of the core each side has, written under the near rim of the circle, where the fewest bars are
func _core_share() -> void:
	var o = gm.rounds.obj
	var at: Vector2 = to_screen(o.pos() + Vector2(0, o.radius()), 0.0) + Vector2(0, 30)
	var a: float = o.progress(_viewer())
	var b: float = o.progress(1 - _viewer())
	var who: int = int(o.who)
	var up: float = 1.0 + 0.10 * absf(sin(tt * 5.0)) if who in [0, 1] else 1.0
	var parts: Array = []
	if a > 0.005:
		parts.append(["%d%%" % int(a * 100.0), ALLY, 30 if a >= b else 20, who == _viewer()])
	if b > 0.005:
		parts.append(["%d%%" % int(b * 100.0), FOE, 30 if b > a else 20, who == 1 - _viewer()])
	if who == 2:
		parts.append(["争夺中", TokW.WARN, 20, false])
	var w := 0.0
	for q in parts:
		w += Tok.pixel.get_string_size(q[0], HORIZONTAL_ALIGNMENT_LEFT, -1, q[2]).x + 14.0
	var x: float = at.x - (w - 14.0) * 0.5
	for q in parts:
		var sz: int = int(q[2] * (up if q[3] else 1.0))
		bars.draw_string_outline(Tok.pixel, Vector2(x, at.y), q[0], HORIZONTAL_ALIGNMENT_LEFT, -1, sz, 8, Color(0.04, 0.04, 0.06, 0.95))
		bars.draw_string(Tok.pixel, Vector2(x, at.y), q[0], HORIZONTAL_ALIGNMENT_LEFT, -1, sz, (q[1] as Color).lightened(0.25))
		x += Tok.pixel.get_string_size(q[0], HORIZONTAL_ALIGNMENT_LEFT, -1, q[2]).x + 14.0

## top left corner of a hero's health bar on the canvas; in the new look it has made room for the bars below it (fine_over.gd)
func _bar_at(h, w: float) -> Vector2:
	return _bar_raw(h, w) - Vector2(0, float(fover.lift.get(h, 0.0)) if fover != null else 0.0)

func _bar_raw(h, w: float) -> Vector2:
	var c: Vector2 = cam3.unproject_position(p3(h.position, tall(h))) / _s2()
	return c + Vector2(-w / 2 + 7, -8)

## the aiming circle: as wide as the captain's shots scatter at that distance; the dot is where the hero aims right now
func _draw_reticle() -> void:
	if gm.hands == null or gm.autopilot or hd.bc_watch or gm.player == null or gm.player.dead or not GameSettings.reticle:
		return
	var mp: Vector2 = get_viewport().get_mouse_position()
	var c0: Vector2 = to_screen(gm.player.position, 0.35)
	var r: float = clampf(tan(deg_to_rad(gm.hands.spread)) * mp.distance_to(c0), 5.0, 60.0)
	bars.draw_arc(mp, r + 1.0, 0, TAU, 40, INK, 4.0)
	bars.draw_arc(mp, r + 1.0, 0, TAU, 40, Color(1, 1, 1, 0.85), 1.8)
	bars.draw_circle(to_screen(gm.player.ctl_aim, 0.35), 3.0, TokW.WARN)

func _label(p: Vector2, t: String, w: float, size: int, col: Color) -> void:
	bars.draw_string_outline(ui_font, p, t, HORIZONTAL_ALIGNMENT_CENTER, w, size, 5, INK)
	bars.draw_string(ui_font, p, t, HORIZONTAL_ALIGNMENT_CENTER, w, size, col)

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
func _v_world_cleared() -> void:
	super()
	_clear_fx()
	pop = []

func _clear_fx() -> void:
	if fxl == null:
		return
	fxl.clear()
	fst.clear()
	bolt_live = []
	shot_live = []
	zone_live = []
	hole_live = []

func _rig_round_end(_n: int, w: int, _why: String) -> void:
	for h in hs:
		if hs[h].has("rig") and w >= 0:
			hs[h]["rig"].round_over(h.team == w)

func _rig_round_start(_n: int) -> void:
	for h in hs:
		if hs[h].has("rig") and is_instance_valid(hs[h]["rig"].h):      # the first round of a new match starts before the old heroes are cleared
			hs[h]["rig"].reset()

func _v_match_started() -> void:
	super()
	if not gm.round_ended.is_connected(_rig_round_end):
		gm.round_ended.connect(_rig_round_end)
		gm.round_started.connect(_rig_round_start)
	_built = false
	if toy:
		_reset3()

## build the arena and the heroes of the match that runs now
func _reset3() -> void:
	for h in hs:
		if hs[h].has("rig"):
			hs[h]["rig"].trail.queue_free()
		for k in ["n", "base"]:
			(hs[h][k] as Node).queue_free()
	hs.clear()
	_clear_fx()
	for l in arena_lights:
		l.queue_free()
	arena_lights = []
	_build_arena()
	if GameSettings.fine_art:
		FxFine.ready_for(gm.heroes.map(func(h): return h.hid))
	_match_nodes()
	fxl.warm()
	_q_skip = 2.0
	_built = true

## markers that belong to one match: spawn circles, the energy orb, the aim strip
func _match_nodes() -> void:
	if cur3 != null:
		cur3.queue_free()
	cur3 = Node3D.new()
	w3.add_child(cur3)
	spawn_q = []
	for tm in 2:
		var q := MeshInstance3D.new()
		q.mesh = _quad(2.0)
		var r: float = gm.rounds.SPAWN_R * U
		var m := _area_mat(1, side_col(tm), r)
		m.set_shader_parameter("boost", 1.3)
		q.material_override = m
		q.position = p3(gm.home_pos(tm), 0.03)
		q.scale = Vector3(r, 1, r)
		cur3.add_child(q)
		spawn_q.append(q)
	pack_nodes = []
	orb_node = Node3D.new()
	cur3.add_child(orb_node)
	K.part(orb_node, K.ell(Vector3(0.30, 0.30, 0.30), 20, 14), K.glow(Color("ffe08a"), 1.8), Vector3(0, 0.75, 0))
	for k in 3:
		K.part(orb_node, K.torus(0.46, 0.028, 36, 6), K.glow(Color("fff4d0"), 1.6), Vector3(0, 0.75, 0), Vector3(60 * k, 40 * k, 0), Vector3.ONE).name = "ring%d" % k
	K.part(orb_node, K.plate(K.star_poly(4, 0.20, 0.07), 0.05, 0.01), K.glow(Color("ffffff"), 2.0), Vector3(0, 1.45, 0)).name = "mark"
	orb_ringq = MeshInstance3D.new()
	orb_ringq.mesh = _quad(2.0)
	orb_ring = _area_mat(0, ALLY, 0.75)
	orb_ring.set_shader_parameter("boost", 1.4)
	orb_ringq.material_override = orb_ring
	orb_ringq.position.y = 0.04
	orb_ringq.scale = Vector3(1.05, 1, 1.05)
	orb_node.add_child(orb_ringq)
	orb_node.visible = false
	ward_ring = Node3D.new()
	cur3.add_child(ward_ring)
	var dash := K.torus(0.92, 0.075, 6, 6, 0.0, TAU / 16.0)
	var under_dash := K.torus(0.92, 0.125, 6, 6, -0.03, TAU / 16.0 + 0.03)       # a dark edge: mint alone fades on the light floor
	for i in 10:
		for e in [[under_dash, K.glow(TokW.BG1, 1.0), 0.05], [dash, K.glow(TokW.SUPPORT, 1.0), 0.14]]:
			K.part(ward_ring, e[0], e[1], Vector3(0, e[2], 0), Vector3(0, 36 * i, 0)).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ward_ring.visible = false
	aim_m = K.add_glow(Color(0.6, 0.95, 1.0, 0.16), 1.0)
	aim_strip = K.part(cur3, K.rbox(Vector3(1.0, 0.005, 0.05), 0.002, 1), aim_m)
	aim_strip.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	pv_pool = []
	mem_pool = []
	mem_ghost = {}
	mem_line = null

const AIM := preload("res://toy/aim.gdshader")
const PV_HARM := Color("5fd8ff")
const PV_FRIEND := Color("6fe39a")

## one flat quad of the preview, taken from the pool: centre and size in world units of the 2D plane, yaw = direction
func _pv_quad(i: int, kind: int, c: Vector2, sz: Vector2, ang: float, col: Color, y: float, full := 1.0, pool := pv_pool) -> int:
	if i >= pool.size():
		var q := MeshInstance3D.new()
		q.mesh = _quad(1.0)
		var m := ShaderMaterial.new()
		m.shader = AIM
		q.material_override = m
		q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		cur3.add_child(q)
		pool.append(q)
	var n: MeshInstance3D = pool[i]
	n.visible = true
	n.position = p3(c, y)
	n.rotation.y = -ang
	n.scale = Vector3(sz.x * U, 1.0, sz.y * U)
	var mm: ShaderMaterial = n.material_override
	mm.set_shader_parameter("kind", kind)
	mm.set_shader_parameter("col", col)
	mm.set_shader_parameter("size", sz * U if kind == 0 else Vector2(sz.x * U * 0.5, 0.0))
	mm.set_shader_parameter("t", tt)
	mm.set_shader_parameter("full", full)
	return i + 1

## what the held skill would cover (game/preview.gd), and a turning mark around everybody it would touch
func _sync_preview(o: Dictionary) -> void:
	var i := 0
	if not o.is_empty():
		var col: Color = PV_FRIEND if bool(o["friend"]) else PV_HARM
		var a: Vector2 = o["a"]
		var b: Vector2 = o["b"]
		var h = gm.player
		if float(o["range"]) > 0.0 and float(o["range"]) < 2000.0:
			i = _pv_quad(i, 2, a, Vector2.ONE * float(o["range"]) * 2.0, 0.0, Color(1, 1, 1, 0.9), 0.028)
		var kind: String = str(o["kind"])
		if kind == "line" or kind == "dash":
			var ln: float = a.distance_to(b)
			if ln > 4.0:
				var c := col
				if h.charging != "" and h.charge >= 1.0:
					c = Color("ffd76a")
				i = _pv_quad(i, 0, a.lerp(b, 0.5), Vector2(ln, float(o["w"])), (b - a).angle(), c, 0.044)
		elif kind == "ally" and o["unit"] != null and o["unit"] != h:
			i = _pv_quad(i, 0, a.lerp(b, 0.5), Vector2(a.distance_to(b), 16.0), (b - a).angle(), Color(col, 0.7), 0.044)
		if float(o["r"]) > 0.0:
			i = _pv_quad(i, 1, o["c"], Vector2.ONE * float(o["r"]) * 2.0, 0.0, col, 0.040)
		for u in o["hit"]:
			i = _pv_quad(i, 3, u.position, Vector2.ONE * u.hit_r * 2.7, 0.0, PV_FRIEND if u.team == h.team else Color("ff8a5c"), 0.052)
	for j in range(i, pv_pool.size()):
		(pv_pool[j] as Node3D).visible = false

# ------------------------------------------------------------ 回合重来 (game/rewind.gd): what the opponents did the first time
const MEM_COL := Color("b45cff")     # TokW.MEMORY, stronger: the pale one turns grey on the floor
var mem_pool: Array = []     # quads of the skills that are coming
var mem_ghost := {}          # hero -> a see-through copy of his model, 1.3 s ahead of him
var mem_line: MeshInstance3D # the way he is going to take
var mem_say: Array = []      # [canvas point, text] of the skills that are coming

func _ghost_of(h) -> Node3D:
	if not mem_ghost.has(h):
		var n: Node3D = Hs.make(str(h.hid), str(h.def["role"]), _hcol(h))
		cur3.add_child(n)
		for mi in n.find_children("*", "MeshInstance3D", true, false):
			(mi as GeometryInstance3D).transparency = 0.55
			(mi as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mi.set_instance_shader_parameter("side", Color(MEM_COL, 1.0))
			mi.set_instance_shader_parameter("flash", 0.35)
		mem_ghost[h] = n
	return mem_ghost[h]

func _sync_memory() -> void:
	mem_say = []
	for h in mem_ghost:
		(mem_ghost[h] as Node3D).visible = false
	var paths := memory_paths()
	if paths.is_empty() and mem_pool.is_empty() and mem_line == null:
		return
	if mem_line == null:
		mem_line = MeshInstance3D.new()
		mem_line.mesh = ImmediateMesh.new()
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.vertex_color_use_as_albedo = true
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		m.disable_fog = true
		m.albedo_color = Color(1.5, 1.5, 1.5)
		mem_line.material_override = m
		mem_line.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		cur3.add_child(mem_line)
	var im: ImmediateMesh = mem_line.mesh
	im.clear_surfaces()
	var quads: Array = []        # dashes that run along the way: [a, b, alpha]
	for e in paths:
		var pts: PackedVector2Array = e[0]
		var h = e[1]
		if pts.size() < 2:
			continue
		var gi: int = mini(int(GHOST_AT / 0.05), pts.size() - 1)
		if pts[gi].distance_to(h.position) > 45.0 or not _seen(h):      # standing still: no second figure on top of him
			var gn := _ghost_of(h)
			gn.visible = true
			gn.position = p3(pts[gi])
			gn.rotation.y = PI / 2 - gm.rewind.facing(h.uid, gm.rounds.phase_t + gi * 0.05)
		var run := 0.0
		for i in pts.size() - 1:
			var l: float = pts[i].distance_to(pts[i + 1])
			if l > 0.5 and fposmod(run - tt * 90.0, 64.0) < 40.0:
				quads.append([pts[i], pts[i + 1], 0.85 * (1.0 - 0.75 * i / float(pts.size()))])
			run += l
	if not quads.is_empty():
		im.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
		for q in quads:
			var nrm: Vector2 = ((q[1] - q[0]) as Vector2).normalized().orthogonal() * 12.0
			im.surface_set_color(Color(MEM_COL.lightened(0.45), q[2]))
			for v in [q[0] - nrm, q[0] + nrm, q[1] + nrm, q[0] - nrm, q[1] + nrm, q[1] - nrm]:
				im.surface_add_vertex(p3(v, 0.05))
		im.surface_end()
	var n := 0
	if gm.rewind != null and gm.rewind.again and gm.rounds.phase == "live":
		for c in gm.rewind.casts_soon(CAST_AHEAD):
			var k: float = 1.0 - float(c["in"]) / CAST_AHEAD
			var col := Color(MEM_COL, 0.4 + 0.6 * k)
			var at: Vector2 = c["from"]
			if str(c.get("kind", "")) in ["line", "dash"]:
				var a: Vector2 = c["a"]
				var b: Vector2 = c["b"]
				if a.distance_to(b) > 4.0:
					n = _pv_quad(n, 0, a.lerp(b, 0.5), Vector2(a.distance_to(b), maxf(40.0, float(c["w"]))), (b - a).angle(), col, 0.046, k, mem_pool)
			if float(c.get("r", 0.0)) > 0.0 and float(c["r"]) < 2000.0:
				n = _pv_quad(n, 1, c["c"], Vector2.ONE * float(c["r"]) * 2.0, 0.0, col, 0.042, 1.0, mem_pool)
				at = c["c"]
			for u in gm.heroes:
				if u.uid == int(c["uid"]):
					mem_say.append([at, "%s %.1f" % [str(u.sdef[c["s"]]["name"]), float(c["in"])]])
	for j in range(n, mem_pool.size()):
		(mem_pool[j] as Node3D).visible = false

func forget() -> void:
	super()
	if toy:
		_clear_fx()
		pop = []

func memory_broke(h) -> void:
	if not toy:
		super(h)
		return
	fsk.generic_ring(h.position, 190.0, 0.5, TokW.MEMORY)
	fsk.generic_burst(h.position, 18, 320.0, 0.6, TokW.MEMORY)
	_popup(h.position + Vector2(0, -20), "变了", "memory", true)

## 场地道具: a sign of its own shape over a ring in its colour, so it is told apart without reading
var pack_nodes: Array = []       # [{"pack", "n", "sign", "ring"}]
func _pack_node(p: Dictionary) -> Dictionary:
	var kind: String = str(p["kind"])
	var c: Color = MatchT.PACK_COL[kind]
	var n := Node3D.new()
	cur3.add_child(n)
	n.position = p3(p["pos"])
	var q := MeshInstance3D.new()
	q.mesh = _quad(2.0)
	var m := _area_mat(0, c, gm.rounds.PACK_R * U)
	m.set_shader_parameter("boost", 1.2)
	q.material_override = m
	q.position.y = 0.045
	q.scale = Vector3.ONE * gm.rounds.PACK_R * U
	n.add_child(q)
	var sg := Node3D.new()
	sg.position.y = 0.85
	n.add_child(sg)
	var body := K.mat(c.darkened(0.15), {"rim": 0.6, "gloss": 0.7, "emit": 0.45, "emit_col": c})
	var white := K.glow(Color("ffffff"), 1.25)
	var dark := K.mat(Color("26272d"), {"rim": 0.3, "gloss": 0.5})
	match kind:
		"heal":                                    # a case with a cross
			K.part(sg, K.rbox(Vector3(0.62, 0.46, 0.34), 0.09), body)
			K.part(sg, K.torus(0.12, 0.03, 16, 6, 0.0, PI), dark, Vector3(0, 0.23, 0), Vector3(-90, 0, 0))
			for z in [0.18, -0.18]:
				K.part(sg, K.rbox(Vector3(0.28, 0.09, 0.03), 0.02), white, Vector3(0, 0, z))
				K.part(sg, K.rbox(Vector3(0.09, 0.28, 0.03), 0.02), white, Vector3(0, 0, z))
		"mana":                                    # a flask
			K.part(sg, K.lathe([Vector2(0.0, 0.44), Vector2(0.10, 0.44), Vector2(0.09, 0.20), Vector2(0.27, -0.08), Vector2(0.27, -0.24), Vector2(0.18, -0.31), Vector2(0.0, -0.31)], 20), body)
			K.part(sg, K.lathe([Vector2(0.0, 0.58), Vector2(0.09, 0.56), Vector2(0.09, 0.42), Vector2(0.0, 0.42)], 14), dark)
			K.part(sg, K.torus(0.275, 0.018, 28, 6), white, Vector3(0, -0.10, 0))
		"might":                                   # two blades up
			for x in [-1.0, 1.0]:
				K.part(sg, K.plate([Vector2(0, 0.46), Vector2(0.11, 0.22), Vector2(0.07, -0.18), Vector2(-0.07, -0.18), Vector2(-0.11, 0.22)], 0.07, 0.02), body, Vector3(0.15 * x, 0, 0), Vector3(0, 0, -16 * x))
				K.part(sg, K.rbox(Vector3(0.26, 0.06, 0.10), 0.02), dark, Vector3(0.10 * x, -0.20, 0), Vector3(0, 0, -16 * x))
		"haste":                                   # three chevrons
			for i in 3:
				K.part(sg, K.plate([Vector2(0.0, 0.16), Vector2(0.28, -0.08), Vector2(0.28, -0.20), Vector2(0.0, 0.04), Vector2(-0.28, -0.20), Vector2(-0.28, -0.08)], 0.09, 0.02), body, Vector3(0, -0.20 + 0.22 * i, 0))
		"guard":                                   # a shield
			K.part(sg, K.plate([Vector2(0, 0.36), Vector2(0.30, 0.26), Vector2(0.27, -0.08), Vector2(0.0, -0.38), Vector2(-0.27, -0.08), Vector2(-0.30, 0.26)], 0.11, 0.03), body)
			for z in [0.075, -0.075]:
				K.part(sg, K.plate(K.star_poly(4, 0.15, 0.05), 0.02, 0.005), white, Vector3(0, 0.02, z))
	var beam := K.part(n, K.lathe([Vector2(0.20, 3.2), Vector2(0.30, 0.0)], 18), K.add_glow(Color(c, 0.10), 1.0))
	beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return {"pack": p, "n": n, "sign": sg, "ring": m}

func _sync_packs() -> void:
	var keep := []
	for e in pack_nodes:
		if _index(gm.rounds.packs, e["pack"]) >= 0:
			keep.append(e)
		else:
			(e["n"] as Node).queue_free()
	pack_nodes = keep
	for p in gm.rounds.packs:
		var known := false
		for e in pack_nodes:
			known = known or is_same(e["pack"], p)
		if not known:
			pack_nodes.append(_pack_node(p))
	for e in pack_nodes:
		var k: float = clampf(float(e["pack"]["t"]) / gm.rounds.PACK_WARN, 0.0, 1.0)
		var up: float = 1.0 - pow(1.0 - k, 3.0)
		var sg: Node3D = e["sign"]
		sg.scale = Vector3.ONE * maxf(0.001, up * 1.15)
		sg.position.y = 0.85 + (1.0 - up) * 2.2 + sin(tt * 2.2) * 0.06
		sg.rotation.y = tt * 1.5
		(e["ring"] as ShaderMaterial).set_shader_parameter("k", k)
		(e["ring"] as ShaderMaterial).set_shader_parameter("t", tt)

func _sync_marks() -> void:
	_sync_packs()
	var r = gm.rounds
	for q in spawn_q:
		(q as Node3D).visible = r.phase == "buy"
		((q as MeshInstance3D).material_override as ShaderMaterial).set_shader_parameter("t", tt)
	orb_node.visible = not r.orb.is_empty()
	if orb_node.visible:
		var k: float = clampf(float(r.orb["t"]) / r.ORB_WARN, 0.0, 1.0)
		orb_node.position = p3(r.orb["pos"])
		orb_ring.set_shader_parameter("col", side_col(int(r.orb["team"])))
		orb_ring.set_shader_parameter("k", k)
		orb_ring.set_shader_parameter("t", tt)
		for c in orb_node.get_children():
			if c == orb_ringq:
				continue
			(c as Node3D).scale = Vector3.ONE * (0.25 + 0.75 * k) * (1.0 + 0.06 * sin(tt * 6.0))
		for i in 3:
			(orb_node.get_node("ring%d" % i) as Node3D).rotation += Vector3(0.03, 0.02 + i * 0.01, 0.0)
	var ward = marked()[1]
	ward_ring.visible = ward != null and _seen(ward)
	if ward_ring.visible:
		ward_ring.position = p3(ward.position)
		ward_ring.rotation.y = tt * 0.8
	var h = gm.player
	var pv: Dictionary = inp.preview() if h != null and not hd.bc_watch else {}
	_sync_preview(pv)
	aim_strip.visible = h != null and not h.dead and not hd.bc_watch and r.phase != "post" and pv.is_empty()
	if aim_strip.visible:
		var reach: float = h.melee_reach() if bool(h.def["melee"]) else h.bolt_reach()
		var col := Color(0.6, 0.95, 1.0, 0.15)
		if h.charging != "":
			reach = float(h.kit.ai_meta(h.charging).get("reach", 800.0)) * lerpf(0.8, 1.4, h.charge) / 1.4
			col = Color(1.0, 0.85, 0.3, 0.55) if h.charge >= 1.0 else Color(1.0, 0.5, 0.4, 0.2 + 0.3 * h.charge)
		aim_m.albedo_color = col
		var a := Vector2.from_angle(h.face)
		aim_strip.position = p3(h.position + a * (h.radius + reach) * 0.5, 0.05)
		aim_strip.rotation.y = -h.face
		aim_strip.scale = Vector3(maxf(0.1, (reach - h.radius) * U), 1, 1.0 + 1.5 * h.charge)

func frame(delta: float) -> void:
	super(delta)
	if not toy or gm.rounds == null:
		return
	if not _built:
		_reset3()
	screen3.visible = true
	sv.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	var ws: Vector2 = Vector2(get_window().size)
	var fit: float = minf(1.0, float(MAX_H) / maxf(ws.y, 1.0))
	var want := Vector2i(ws * fit)
	if sv.size != want and want.x > 0:
		sv.size = want
	tt += delta
	_adapt(delta)
	if fine != null:
		fine.step(delta)
	else:
		floor_mat.set_shader_parameter("t", tt)
	_sync_heroes(maxf(delta, 0.0001))
	if fine != null:
		var men: Array = []
		for h in gm.heroes:
			if not h.dead and hs.has(h) and _seen(h):
				men.append(p3(h.position))
		FxT.tell(men)
	_sync_shots(delta)
	_sync_marks()
	_sync_memory()
	fxl.step(delta)
	var r = gm.rounds
	for e in wall_n:                     # smashed by an ultimate
		(e[1] as Node3D).visible = gm.terrain.breaks.has(e[0])
	if mv != null:
		mv.sync(maxf(delta, 0.0001))
	elif r.obj.id == "cart":
		_sync_cart(maxf(delta, 0.0001))
	elif r.obj.id == "throne":
		_sync_throne(maxf(delta, 0.0001))
	elif r.obj.id == "zone":
		_sync_zone(maxf(delta, 0.0001))
	else:
		core_mat.set_shader_parameter("t", tt if r.obj.is_open() else 0.0)
		core_mat.set_shader_parameter("k", r.obj.progress(_viewer()))
		core_mat.set_shader_parameter("k2", r.obj.progress(1 - _viewer()))
		core_mat.set_shader_parameter("boost", 1.6 if r.obj.is_open() else 0.7)
		core_mat.set_shader_parameter("solid", 1.0)
		var in_it: int = int(r.obj.who) if r.obj.is_open() else -1
		core_mat.set_shader_parameter("busy", float(in_it) if in_it in [-1, 2] else (0.0 if in_it == _viewer() else 1.0))
		core_beam.visible = r.obj.is_open()
		(core_node.get_node("crystal") as Node3D).rotation.y = tt * 0.9
		(core_node.get_node("crystal") as Node3D).position.y = 1.55 + sin(tt * 1.7) * 0.07
	if fover != null:
		fover.step(delta)
	var keep := []
	for q in pop:
		q["t"] = float(q["t"]) + delta
		if float(q["t"]) < 0.75:
			keep.append(q)
	pop = keep
	# the 3D camera frames what the 2D camera frames
	var wide: float = 12.8 / maxf(_zoom, 0.1) * cam_scale * (0.90 * far if fine != null else 1.0)
	var dist: float = wide / (2.0 * tan(deg_to_rad(cam_fov * 0.5)) * 16.0 / 9.0)
	var tg := p3(cam.get_screen_center_position(), 0.3) + Vector3(0, 0, 0.55)
	var sh := Vector3(rng.randf_range(-1, 1), rng.randf_range(-1, 1), 0) * (gm.shake if FxPrefs.shake else 0.0) * 0.006
	cam3.position = tg + Vector3(0, sin(deg_to_rad(cam_pitch)), cos(deg_to_rad(cam_pitch))) * dist + sh
	cam3.look_at(tg + sh, Vector3.UP)
	bars.queue_redraw()
