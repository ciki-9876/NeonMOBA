extends SceneTree
## Portraits of the new figures (tools/hero3d) for the pages and the HUD: art/ui/face_<id>.png, transparent, 384 px.
##   xvfb-run -a godot --rendering-driver vulkan --audio-driver Dummy --path . --script res://tools/render_faces.gd
const Rig = preload("res://toy/rig.gd")
const S = preload("res://toy/stage.gd")
const LIST := [["aegis", "aegis_pose", 24.0, 1.18, 0.0], ["blade", "blade_pose", 18.0, 1.06, 3.0], ["lumen", "lumen_pose", 16.0, 1.10, 0.0],
	["frost", "frost_idle", 20.0, 1.24, 0.0], ["ember", "ember_pose", 16.0, 1.20, 0.0], ["tide", "tide_pose", 16.0, 1.08, 0.0],
	["anchor", "anchor_pose", 14.0, 1.18, 0.0], ["falcon", "falcon_pose", 16.0, 1.12, 0.0], ["echo", "echo_pose", 16.0, 1.10, 0.0],
	["rail", "rail_pose", 16.0, 1.20, 0.0], ["drift", "drift_pose", 18.0, 1.14, 0.0], ["seer", "seer_pose", 16.0, 1.16, 0.0],
	["breakwater", "breakwater_pose", 16.0, 1.18, 0.0], ["cinderline", "cinderline_pose", 18.0, 1.14, 0.0], ["harborlight", "harborlight_pose", 16.0, 1.20, 0.0],
	["bedrock", "bedrock_pose", 16.0, 1.22, 0.0], ["downpour", "downpour_pose", 16.0, 1.12, 0.0], ["banner", "banner_pose", 16.0, 1.16, 0.0],
	["p_hero_pc", "pl_ash", 16.0, 1.12, 0.0], ["p_bear", "pl_cross", 14.0, 1.10, 0.0], ["p_fish", "pl_shy", 16.0, 1.04, 0.0], ["p_rin", "pl_cool", 30.0, 1.06, 0.0], ["p_rock", "pl_cross", 14.0, 1.10, 0.0], ["p_mute", "pl_shy", 20.0, 1.04, 0.0]]
var i := -1
var f := 0
var sv: SubViewport
func _process(_d: float) -> bool:
	f += 1
	if f % 20 != 1:
		return false
	if i >= 0:
		var im := sv.get_texture().get_image()
		im.resize(384, 384, Image.INTERPOLATE_LANCZOS)
		im.save_png("res://art/ui/face_%s.png" % str(LIST[i][0]))
		sv.queue_free()
	i += 1
	if i >= LIST.size():
		return true
	var q: Array = LIST[i]
	sv = SubViewport.new()
	sv.size = Vector2i(1024, 1024)
	sv.own_world_3d = true
	sv.transparent_bg = true
	sv.msaa_3d = Viewport.MSAA_4X
	sv.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(sv)
	var g := Node3D.new()
	sv.add_child(g)
	var e := S.env(g, Color(0, 0, 0, 0), Color("c9c6f6"), 0.50, {"ssao": false, "glow": 0.0, "curve": 1.0, "sat": 1.08})
	e.background_mode = Environment.BG_CLEAR_COLOR
	S.sun(g, Vector3(-40, 34, 0), Color("fff1da"), 1.25)
	S.sun(g, Vector3(-18, 165, 0), Color("ffb070"), 0.8, false)
	var n := Rig.make(str(q[0]))
	g.add_child(n)
	n.rotation_degrees.y = q[2]
	var ap: AnimationPlayer = n.get_node("ap")
	ap.play(q[1])
	ap.advance(0.1)
	for m in n.find_children("eyes*", "MeshInstance3D", true, false):
		(m as MeshInstance3D).set_instance_shader_parameter("cell", q[4])
	S.cam(g, Vector3(0, q[3] + 0.18, 5.4), Vector3(0, q[3], 0), 14.5)
	return false
