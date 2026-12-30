extends SceneTree
## Contact sheet of the tools/hero3d heroes: every cell is a hero, an animation, a moment and a view.
##   xvfb-run -a godot --rendering-driver vulkan --audio-driver Dummy --path . --script res://sim/shots_rig.gd -- out.png w h cols "aegis:idle:0.3:20[:eye cell]" ...
## view = degrees the hero is turned; add "t" in front (t20) for the camera of the match, "f" for a close-up of the face
const Rig = preload("res://toy/rig.gd")
const S = preload("res://toy/stage.gd")
var cells := []
var sheet: Image
var sv: SubViewport
var w := 420
var h := 520
var cols := 4
var out := ""
var i := -1
var f := 0
var n: Node3D
var ap: AnimationPlayer
func _initialize() -> void:
	var a := Array(OS.get_cmdline_user_args())
	out = a[0]; w = int(a[1]); h = int(a[2]); cols = int(a[3])
	cells = a.slice(4)
	sheet = Image.create(w * cols, h * int(ceil(float(cells.size()) / cols)), false, Image.FORMAT_RGB8)
func _next() -> void:
	i += 1
	if i >= cells.size():
		sheet.save_png(out)
		quit()
		return
	if sv != null:
		sv.queue_free()
	var c: PackedStringArray = cells[i].split(":")
	sv = SubViewport.new()
	sv.size = Vector2i(w, h)
	sv.own_world_3d = true
	sv.msaa_3d = Viewport.MSAA_4X
	sv.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(sv)
	var g := Node3D.new()
	sv.add_child(g)
	S.env(g, Color("5b5f8f"), Color("c9c6f6"), 0.50, {"ssao": false, "glow": 0.35, "curve": 1.0, "sat": 1.05})
	S.sun(g, Vector3(-48, 32, 0), Color("fff1da"), 1.22)
	S.sun(g, Vector3(-20, -150, 0), Color("8f96ff"), 0.35, false)
	var fl := MeshInstance3D.new()
	var pm := PlaneMesh.new(); pm.size = Vector2(30, 30)
	fl.mesh = pm
	var fm := StandardMaterial3D.new(); fm.albedo_color = Color("55588a"); fl.material_override = fm
	g.add_child(fl)
	n = Rig.make(c[0]) if Rig.has(c[0]) else load("res://toy/heroes.gd").make(c[0].trim_prefix("old_"), "carry")
	g.add_child(n)
	var v: String = c[3]
	n.rotation_degrees.y = float(v.trim_prefix("t").trim_prefix("f"))
	if v.begins_with("t"):
		S.cam(g, Vector3(0, 9.2, 7.6), Vector3(0, 0.8, 0), 14.0)
	elif v.begins_with("f"):
		S.cam(g, Vector3(0, 1.5, 4.0), Vector3(0, 1.28, 0), 17.0)
	else:
		S.cam(g, Vector3(0, 1.9, 7.0), Vector3(0, 0.92, 0), 20.0)
	ap = n.get_node_or_null("ap")
	if ap != null and c[1].begins_with("cafe/") and not ap.has_animation_library("cafe"):
		ap.add_animation_library("cafe", Rig.cafe_library())
	if ap != null and ap.has_animation(c[1]):
		ap.play(c[1])
		ap.advance(maxf(0.0, float(c[2]) - 0.25))
	if c.size() > 4:
		for m in n.find_children("eyes*", "MeshInstance3D", true, false):
			(m as MeshInstance3D).set_instance_shader_parameter("cell", float(c[4]))
func _process(d: float) -> bool:
	f += 1
	if f % 18 == 1:
		if i >= 0 and i < cells.size():
			var im := sv.get_texture().get_image()
			im.convert(Image.FORMAT_RGB8)
			sheet.blit_rect(im, Rect2i(0, 0, w, h), Vector2i((i % cols) * w, (i / cols) * h))
		_next()
	return false
