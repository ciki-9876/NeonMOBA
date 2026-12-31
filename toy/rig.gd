extends RefCounted
## Heroes made with tools/hero3d (art/hero3d): a mesh on a skeleton, painted textures, the shared animation library.
##   Rig.has("blade")    Rig.make("blade") -> Node3D with children "Rig/Skeleton3D", an AnimationPlayer "ap"; "eyes" shows the face
const DIR := "res://art/hero3d/"
const BODY := preload("res://toy/rig.gdshader")
const LINE := preload("res://toy/rig_line.gdshader")
const EYES := preload("res://toy/rig_eyes.gdshader")
## the same three for a match: over the flat effects, and seen through what hides them
const F_BODY := preload("res://toy/rig_front.gdshader")
const F_LINE := preload("res://toy/rig_front_line.gdshader")
const F_EYES := preload("res://toy/rig_front_eyes.gdshader")
const F_GHOST := preload("res://toy/rig_ghost.gdshader")
const FRONT := 40                     # their place in the drawing order; the flash of a blow (fx3d.gd) comes after them
const LOOPS := ["bedrock_idle", "bedrock_run", "bedrock_pose", "downpour_idle", "downpour_run", "downpour_pose", "banner_idle", "banner_run", "banner_pose", "breakwater_idle", "breakwater_run", "breakwater_pose", "cinderline_idle", "cinderline_run", "cinderline_pose", "cinderline_charge", "harborlight_idle", "harborlight_run", "harborlight_pose", "stunned", "sad", "aegis_idle", "aegis_run", "blade_idle", "blade_run", "blade_pose", "aegis_pose", "lumen_idle", "lumen_run", "lumen_pose", "frost_idle", "frost_run", "frost_pose", "ember_idle", "ember_run", "ember_pose", "ember_charge", "tide_idle", "tide_run", "tide_pose", "anchor_idle", "anchor_run", "anchor_pose", "falcon_idle", "falcon_run", "falcon_pose", "falcon_charge", "echo_idle", "echo_run", "echo_pose", "rail_idle", "rail_run", "rail_pose", "rail_charge", "drift_idle", "drift_run", "drift_pose", "drift_charge", "seer_idle", "seer_run", "seer_pose", "pl_ash", "pl_cross", "pl_ear", "pl_shy", "pl_cool", "idle", "run", "run_l", "run_r", "back", "block", "big_idle", "whirl", "channel", "sit"]
## game size of the model (the KayKit skeleton is 2.4 units tall) and what hangs from springs: [first bone, last bone, stiffness, drag, gravity]
const DEF := {
	"aegis": {"scale": 0.72, "glow": 1.5, "eye_glow": 1.5, "springs": [["cape1", "cape3", 1.1, 0.35, 0.55], ["plume2", "plume4", 2.2, 0.35, 0.1]]},
	"blade": {"scale": 0.66, "glow": 1.8, "eye_glow": 1.0, "springs": [["scarfa1", "scarfa4", 0.45, 0.28, 0.30], ["scarfb1", "scarfb4", 0.45, 0.28, 0.35], ["pony1", "pony3", 1.0, 0.3, 0.4]]},
	"p_hero_pc": {"scale": 0.66, "glow": 1.2, "eye_glow": 1.0, "springs": []}, "p_bear": {"scale": 0.70, "glow": 1.2, "eye_glow": 1.0, "springs": []}, "p_fish": {"scale": 0.62, "glow": 1.4, "eye_glow": 1.0, "springs": []},
	"p_rin": {"scale": 0.64, "glow": 1.2, "eye_glow": 1.0, "springs": [["pony1", "pony3", 1.0, 0.3, 0.5]]}, "p_rock": {"scale": 0.68, "glow": 1.2, "eye_glow": 1.0, "springs": []}, "p_mute": {"scale": 0.62, "glow": 1.2, "eye_glow": 1.0, "springs": []},
	# people of the cafe and players without a face of their own (tools/hero3d/folk.py): recolour() dresses them differently
	"p_zhou": {"scale": 0.68, "glow": 1.2, "eye_glow": 1.0, "springs": []}, "p_qin": {"scale": 0.65, "glow": 1.2, "eye_glow": 1.0, "springs": []}, "p_oldman": {"scale": 0.63, "glow": 1.2, "eye_glow": 1.0, "springs": []}, "p_coach": {"scale": 0.67, "glow": 1.2, "eye_glow": 1.0, "springs": []},
	# the opening of the story: people with a face of their own; the three friends before there was a club jacket
	"p_chen": {"scale": 0.65, "glow": 1.2, "eye_glow": 1.0, "springs": []}, "p_guwb": {"scale": 0.67, "glow": 1.2, "eye_glow": 1.0, "springs": []}, "p_prince": {"scale": 0.66, "glow": 1.2, "eye_glow": 1.0, "springs": []}, "p_tang": {"scale": 0.62, "glow": 1.2, "eye_glow": 1.0, "springs": []},
	"p_shen": {"scale": 0.68, "glow": 1.2, "eye_glow": 1.0, "springs": []}, "p_me0": {"scale": 0.66, "glow": 1.2, "eye_glow": 1.0, "springs": []}, "p_bear0": {"scale": 0.70, "glow": 1.2, "eye_glow": 1.0, "springs": []}, "p_fish0": {"scale": 0.62, "glow": 1.4, "eye_glow": 1.0, "springs": []},
	"f_hood": {"scale": 0.65, "glow": 1.2, "eye_glow": 1.0, "springs": []}, "f_tie": {"scale": 0.67, "glow": 1.2, "eye_glow": 1.0, "springs": []}, "f_girl": {"scale": 0.62, "glow": 1.2, "eye_glow": 1.0, "springs": []}, "f_track": {"scale": 0.63, "glow": 1.2, "eye_glow": 1.0, "springs": []},
	"tm_slick": {"scale": 0.66, "glow": 1.2, "eye_glow": 1.0, "springs": []}, "tm_bangs": {"scale": 0.64, "glow": 1.2, "eye_glow": 1.0, "springs": []}, "tm_crop": {"scale": 0.68, "glow": 1.2, "eye_glow": 1.0, "springs": []}, "tf_bob": {"scale": 0.62, "glow": 1.2, "eye_glow": 1.0, "springs": []}, "tf_pony": {"scale": 0.64, "glow": 1.2, "eye_glow": 1.0, "springs": [["pony1", "pony3", 1.0, 0.3, 0.5]]},
	"lumen": {"scale": 0.66, "glow": 1.7, "eye_glow": 1.0, "springs": [["cloak1", "cloak3", 0.9, 0.35, 0.5]]},
	"frost": {"scale": 0.71, "glow": 1.4, "eye_glow": 1.5, "springs": [["cape1", "cape3", 1.1, 0.35, 0.55]]},
	"ember": {"scale": 0.66, "glow": 1.6, "eye_glow": 1.0, "springs": [["flame1", "flame3", 3.2, 0.3, -0.8]]},
	"tide": {"scale": 0.65, "glow": 1.5, "eye_glow": 1.0, "springs": [["taill1", "taill4", 0.7, 0.3, 0.45], ["tailr1", "tailr4", 0.7, 0.3, 0.45]]},
	"anchor": {"scale": 0.72, "glow": 1.4, "eye_glow": 1.7, "springs": []},
	"falcon": {"scale": 0.66, "glow": 1.6, "eye_glow": 1.0, "springs": [["cloak1", "cloak3", 1.0, 0.35, 0.5]]},
	"echo": {"scale": 0.65, "glow": 1.7, "eye_glow": 1.0, "springs": [["pony1", "pony4", 0.8, 0.3, 0.45]]},
	"rail": {"scale": 0.71, "glow": 1.7, "eye_glow": 1.8, "springs": []},
	"drift": {"scale": 0.66, "glow": 1.8, "eye_glow": 1.9, "springs": [["ribl1", "ribl3", 0.5, 0.28, 0.30], ["ribr1", "ribr3", 0.5, 0.28, 0.35]]},
	"seer": {"scale": 0.64, "glow": 1.6, "eye_glow": 1.0, "springs": [["hat2", "hat3", 1.6, 0.3, 0.35], ["cloak1", "cloak3", 0.9, 0.35, 0.5]]},
	"breakwater": {"scale": 0.72, "glow": 1.6, "eye_glow": 1.0, "springs": []},
	"cinderline": {"scale": 0.67, "glow": 1.7, "eye_glow": 1.0, "springs": [["tail1", "tail2", 1.2, 0.35, 0.5]]},
	"harborlight": {"scale": 0.64, "glow": 1.8, "eye_glow": 1.0, "springs": [["lant1", "lant2", 0.35, 0.18, 1.6], ["scarf1", "scarf3", 0.6, 0.3, 0.4]]},
	"bedrock": {"scale": 0.74, "glow": 1.7, "eye_glow": 1.9, "springs": [["sprout1", "sprout2", 2.6, 0.22, -0.3]]},
	"downpour": {"scale": 0.64, "glow": 1.5, "eye_glow": 1.0, "springs": [["tuft1", "tuft2", 2.0, 0.22, 0.0]]},
	"banner": {"scale": 0.66, "glow": 1.4, "eye_glow": 1.0, "springs": [["flag1", "flag4", 1.0, 0.30, 0.22], ["tailc1", "tailc2", 1.2, 0.35, 0.5], ["pony1", "pony3", 1.0, 0.3, 0.45]]},
}
static var line_px := 1.7
static var _lib: AnimationLibrary
static var _mats := {}

static func has(id: String) -> bool:
	return DEF.has(id) and ResourceLoader.exists(DIR + id + ".glb")

static func library() -> AnimationLibrary:
	if _lib == null:
		var n: Node = (load(DIR + "anims.glb") as PackedScene).instantiate()
		var ap: AnimationPlayer = n.find_children("*", "AnimationPlayer", true, false)[0]
		_lib = ap.get_animation_library("").duplicate(true)
		for a in _lib.get_animation_list():
			var an := _lib.get_animation(a)
			an.loop_mode = Animation.LOOP_LINEAR if a in LOOPS else Animation.LOOP_NONE
			for t in range(an.get_track_count() - 1, -1, -1):         # sizes never change; they would only cost time
				if an.track_get_type(t) == Animation.TYPE_SCALE_3D:
					an.remove_track(t)
		n.free()
	return _lib

## the moves of the cafe (tools/hero3d/cafe_moves.py), as "cafe/cf_walk" ...
static var _cafe: AnimationLibrary
static func cafe_library() -> AnimationLibrary:
	if _cafe == null:
		var n: Node = (load(DIR + "anims_cafe.glb") as PackedScene).instantiate()
		var ap: AnimationPlayer = n.find_children("*", "AnimationPlayer", true, false)[0]
		_cafe = ap.get_animation_library("").duplicate(true)
		for a in _cafe.get_animation_list():
			var an := _cafe.get_animation(a)
			an.loop_mode = Animation.LOOP_NONE if str(a).ends_with("1") else Animation.LOOP_LINEAR
			for t in range(an.get_track_count() - 1, -1, -1):
				if an.track_get_type(t) == Animation.TYPE_SCALE_3D:
					an.remove_track(t)
		n.free()
	return _cafe

## what the folk models were painted with (tools/hero3d/folk.py): skin, hair, cloth
const PAINT := {
	"p_zhou": ["e3ac86", "b9b4c4", "7a5236"], "p_qin": ["f6d0b2", "2a1f2e", "a22a42"], "p_oldman": ["d8a985", "e4e2ea", "4f5f4c"], "p_coach": ["efc4a0", "3a3440", "3f4f78"],
	"f_hood": ["f4cfae", "4a3a34", "6f9a5e"], "f_tie": ["ecc09a", "2c2834", "dfe6f2"], "f_girl": ["fadcc6", "7a4634", "e8a0a8"], "f_track": ["e2b088", "2c2628", "3a62b8"],
	"tm_slick": ["f2caa8", "3a3446", "ffffff"], "tm_bangs": ["f2caa8", "6a4a3a", "ffffff"], "tm_crop": ["d8a67e", "33292a", "ffffff"], "tf_bob": ["f8dcc6", "4a3040", "ffffff"], "tf_pony": ["f4d0b2", "b07a42", "ffffff"],
}
## other skin, hair and cloth on a folk model; "" keeps what it has
static func recolour(n: Node3D, id: String, skin: String, hair: String, cloth := "") -> void:
	if not PAINT.has(id):
		return
	var to := [skin, hair, cloth]
	var key := id + str(to)
	if not _mats.has(key):
		var m: ShaderMaterial = _mat(id, "body").duplicate()
		for i in 3:
			if to[i] != "":
				var a := Color(PAINT[id][i]).srgb_to_linear()
				var b := Color(to[i]).srgb_to_linear()
				m.set_shader_parameter(["to_skin", "to_hair", "to_cloth"][i], Vector3(b.r / maxf(a.r, 0.01), b.g / maxf(a.g, 0.01), b.b / maxf(a.b, 0.01)))
		m.set_shader_parameter("zones", 1.0)
		_mats[key] = m
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		if not str(mi.name).begins_with("eyes"):
			(mi as MeshInstance3D).material_override = _mats[key]

static func _mat(id: String, kind: String, front := false) -> ShaderMaterial:
	var key := "%s %s %.2f %s" % [id, kind, line_px, front]
	if not _mats.has(key):
		var m := ShaderMaterial.new()
		if kind == "eyes":
			m.shader = F_EYES if front else EYES
			m.set_shader_parameter("tex", load(DIR + id + "_eyes.png"))
			m.set_shader_parameter("glow", DEF[id]["eye_glow"])
		else:
			m.shader = F_BODY if front else BODY
			m.set_shader_parameter("tex", load(DIR + id + "_col.png"))
			m.set_shader_parameter("mask", load(DIR + id + "_mask.png"))
			m.set_shader_parameter("glow", DEF[id]["glow"])
			var l := ShaderMaterial.new()
			l.shader = F_LINE if front else LINE
			l.set_shader_parameter("tex", load(DIR + id + "_col.png"))
			l.set_shader_parameter("px", line_px * (1.4 if front else 1.0))
			m.next_pass = l
			if front:
				var g := ShaderMaterial.new()
				g.shader = F_GHOST
				g.render_priority = FRONT + 1
				l.render_priority = FRONT - 1
				l.next_pass = g
		if front:
			m.render_priority = FRONT
		_mats[key] = m
	return _mats[key]

## a thing without bones made by the same tools (a cat)
static func thing(id: String) -> ShaderMaterial:
	if not _mats.has("thing " + id):
		var m := ShaderMaterial.new()
		m.shader = BODY
		m.set_shader_parameter("tex", load(DIR + id + "_col.png"))
		m.set_shader_parameter("mask", load(DIR + id + "_mask.png"))
		var l := ShaderMaterial.new()
		l.shader = LINE
		l.set_shader_parameter("tex", load(DIR + id + "_col.png"))
		l.set_shader_parameter("px", line_px)
		m.next_pass = l
		_mats["thing " + id] = m
	return _mats["thing " + id]

static func make(id: String, front := false) -> Node3D:
	var n: Node3D = (load(DIR + id + ".glb") as PackedScene).instantiate()
	n.scale = Vector3.ONE * float(DEF[id]["scale"])
	var sk: Skeleton3D = n.find_children("*", "Skeleton3D", true, false)[0]
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		var eye: bool = str(mi.name).begins_with("eyes")
		(mi as MeshInstance3D).material_override = _mat(id, "eyes" if eye else "body", front)
		(mi as MeshInstance3D).extra_cull_margin = 1.5
		if eye:
			(mi as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var ap := AnimationPlayer.new()
	ap.name = "ap"
	n.add_child(ap)
	ap.root_node = NodePath("..")
	ap.add_animation_library("", library())
	for s in DEF[id]["springs"]:
		if sk.find_bone(s[0]) < 0:
			continue
		var sp := SpringBoneSimulator3D.new()
		sk.add_child(sp)
		sp.setting_count = 1
		sp.set_root_bone_name(0, s[0])
		sp.set_end_bone_name(0, s[1])
		sp.set_extend_end_bone(0, true)
		sp.set_end_bone_length(0, 0.2)
		sp.set_stiffness(0, s[2])
		sp.set_drag(0, s[3])
		sp.set_gravity(0, s[4])
		sp.set_radius(0, 0.04)
	return n
