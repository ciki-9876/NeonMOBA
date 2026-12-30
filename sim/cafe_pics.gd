extends SceneTree
## 用网咖的 3D 场景渲染界面和剧情要的图片：设施缩略图、猫的头像、剧情背景、主菜单背景。改了 tools/cafe3d 重新烘焙以后跑一遍：
##   xvfb-run godot --rendering-driver vulkan --path . --script res://sim/cafe_pics.gd -- [名字 …]      （cg_empty_cafe 由 tools/cafe3d/build.py empty 渲染）
const Stage := preload("res://ui/cafe/stage.gd")
const C3 := preload("res://toy/cafe/cafe3.gd")
const Person := preload("res://toy/cafe/person.gd")
const ZCAM := {"gym": [Vector3(0.4, 7.4, 7.6), Vector3(-0.1, 0.2, -0.4), 30.0], "lounge": [Vector3(1.9, 4.9, 6.6), Vector3(5.35, 0.35, 1.75), 38.0],
	"data": [Vector3(-1.9, 4.9, 6.6), Vector3(-5.45, 0.45, 1.85), 38.0], "studio": [Vector3(-2.2, 4.3, 1.7), Vector3(-5.5, 0.65, -2.95), 38.0]}
var st

func _initialize() -> void:
	_run.call_deferred()

func _want(n: String) -> bool:
	var a := OS.get_cmdline_user_args()
	return a.is_empty() or a.has(n)

func _shot(path: String, w: int, h: int, p: Vector3, t: Vector3, fov: float, over := 2) -> void:
	st.size = Vector2i(w, h) * over
	st.cam.fov = fov
	st.cam.look_at_from_position(p, t, Vector3.UP)
	st.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	for i in 5:
		await process_frame
	await RenderingServer.frame_post_draw
	var im: Image = st.get_texture().get_image()
	im.convert(Image.FORMAT_RGB8)
	if over > 1:
		im.resize(w, h, Image.INTERPOLATE_LANCZOS)
	im.save_png(ProjectSettings.globalize_path(path))
	print("pic ", path)

func _levels(o: Dictionary) -> void:
	for z in C3.ZONES:
		st.room.set_level(z, int(o.get(z, 1)))
		st.lv[z] = int(o.get(z, 1))

func _someone(rig: String, at: Vector2, deg: float, anim: String, t := 0.4, seat := 0.0, face := 0.0, col := []) -> Node3D:
	var p := Person.new()
	st.w3.add_child(p)
	p.setup(rig, rig, col)
	p.put(at, deg, st.ground(at), seat)
	p.play(anim, 0.0)
	p.face = face
	p.face_t = 99.0
	p.blink = 99.0
	p.lit = st.light(at)
	p.update(0.0, st.ground, st.light)
	p.ap.seek(t, true)
	p.ap.pause()
	return p

## portraits of those who have a model of their own, same frame as toy/art_faces.gd: [rig, colours, backdrop, clip, second, eyes, turn]
const FACES := {"hero_pc": ["p_hero_pc", [], "4f5da6", "cf_stand", 0.3, 0.0, 16.0], "bear": ["p_bear", [], "b88a3a", "cf_stand", 0.3, 0.0, 14.0], "fish": ["p_fish", [], "3f8fc4", "cf_stand", 0.2, 0.0, 16.0],
	"rin": ["p_rin", [], "8f98b8", "cf_stand", 0.3, 0.0, 14.0], "rock": ["p_rock", [], "5f7480", "cf_stand", 0.3, 0.0, 14.0], "mute": ["p_mute", [], "5a3f9e", "cf_stand", 0.3, 0.0, 14.0],
	"zhou": ["p_zhou", [], "8a6248", "cf_stand", 0.3, 0.0, 14.0], "qin": ["p_qin", [], "8e2f3c", "cf_stand", 0.3, 0.0, 14.0], "oldman": ["p_oldman", [], "5d6650", "cf_stand", 0.3, 0.0, 14.0],
	"cafe_kid": ["f_track", ["f2caa8", "2c2628", "3a62b8"], "3f7ac0", "cf_stand", 0.3, 0.0, 14.0], "cafe_girl": ["f_girl", ["fadcc6", "3a2a34", "d8c8a0"], "8a7ab0", "cf_stand", 0.3, 0.0, 14.0],
	"cafe_loud": ["f_tie", ["d8a67e", "2c2628", "d86a4a"], "4a7a70", "cf_stand", 0.3, 0.0, 14.0]}
func _faces() -> void:
	const K := preload("res://toy/kit.gd")
	const S := preload("res://toy/stage.gd")
	var sv := SubViewport.new()
	sv.own_world_3d = true
	sv.size = Vector2i(768, 768)
	sv.msaa_3d = Viewport.MSAA_4X
	sv.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(sv)
	for id in FACES:
		if not (_want("face") or _want("face_" + id)):
			continue
		var q: Array = FACES[id]
		var w := Node3D.new()
		sv.add_child(w)
		var c := Color(str(q[2]))
		var l := c.lerp(Color("fff2e0"), 0.45)
		S.env(w, c, Color("c0b6f0"), 0.62, {"glow": 0.15, "ssao": false, "sat": 1.05, "con": 1.03, "curve": 1.0})
		S.sun(w, Vector3(-34, 34, 0), Color("fff0da"), 1.05)
		S.sun(w, Vector3(-14, -150, 0), l, 0.55, false)
		K.part(w, K.rbox(Vector3(6, 6, 0.05), 0.01, 1), K.glow(c.darkened(0.16), 1.0), Vector3(0, 1, -1.6))
		var star := K.part(w, K.plate(K.star_poly(4, 1.25, 0.40), 0.04, 0.01), K.glow(c.lerp(l, 0.30), 1.0), Vector3(0.12, 1.12, -1.5), Vector3(0, 0, 12))
		star.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var p := Person.new()
		w.add_child(p)
		p.setup(id, q[0], q[1])
		p.put(Vector2.ZERO, float(q[6]))
		p.play(str(q[3]), 0.0)
		p.face = float(q[5])
		p.face_t = 99.0
		p.blink = 99.0
		p.update(0.0, func(_a): return 0.0, func(_a): return Color.WHITE)
		p.ap.seek(float(q[4]), true)
		p.ap.pause()
		S.cam(w, Vector3(0, 1.13, 3.4), Vector3(0, 1.06, 0), 21.0)
		for i in 5:
			await process_frame
		await RenderingServer.frame_post_draw
		var im: Image = sv.get_texture().get_image()
		im.convert(Image.FORMAT_RGB8)
		im.resize(256, 256, Image.INTERPOLATE_LANCZOS)
		im.save_png(ProjectSettings.globalize_path("res://art/m3/face_%s.png" % id))
		print("pic ", id)
		w.free()
	sv.queue_free()

func _run() -> void:
	if OS.get_cmdline_user_args().is_empty() or Array(OS.get_cmdline_user_args()).any(func(a): return str(a).begins_with("face")):
		await _faces()
	st = Stage.new()
	root.add_child(st)
	await process_frame
	st.me.visible = false
	C3.lamp(1.0)
	C3.day(0.0)
	for z in C3.ZONES:
		for l in [1, 2, 3]:
			if _want("zone") or _want("zone_%s%d" % [z, l]):
				_levels({z: l})
				await _shot("res://art/cafe/zone_%s%d.png" % [z, l], 384, 232, ZCAM[z][0], ZCAM[z][1], ZCAM[z][2], 3)
	_levels({})
	if _want("face_cat"):
		st._cat({"id": "cat", "role": "cat", "stand": "cat_mat", "anim": "sit"})
		st.cat.position = Vector3(0.0, 0.02, 2.9)
		st.cat.rotation.y = 0.32
		st.cat.scale = Vector3.ONE * 0.46
		var bg := MeshInstance3D.new()
		var q := QuadMesh.new()
		q.size = Vector2(6, 6)
		bg.mesh = q
		bg.material_override = preload("res://toy/kit.gd").glow(Color("35506e"), 1.0)
		bg.position = Vector3(0.0, 0.5, 2.3)
		st.w3.add_child(bg)
		await _shot("res://art/cafe/face_cat.png", 160, 160, Vector3(0.05, 0.62, 4.6), Vector3(0.005, 0.40, 2.9), 17.0, 4)
		bg.queue_free()
		st.cat.queue_free()
		st.cat = null
	if _want("cg_cafe_night"):
		await _shot("res://art/m3/cg_cafe_night.png", 1280, 720, Vector3(3.15, 2.05, 1.9), Vector3(-1.35, 0.95, -3.1), 44.0, 2)
	if _want("menu_bg"):
		var a := _someone("p_hero_pc", Vector2(0.80, 2.75), -4.0, "cf_cross", 0.6)
		var b := _someone("p_bear", Vector2(1.62, 2.45), -14.0, "cf_wave1", 0.55, 0.0, 4.0)
		var c := _someone("p_fish", Vector2(0.02, 2.45), 10.0, "cf_talk", 0.35, 0.0, 4.0)
		await _shot("res://art/m3/menu_bg.png", 1600, 900, Vector3(-0.15, 1.50, 7.7), Vector3(-0.08, 1.12, 0.0), 30.0, 2)
		for p in [a, b, c]:
			p.queue_free()
	quit()
