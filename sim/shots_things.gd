extends SceneTree
## Contact sheet of the things (tools/hero3d/fx_things.py): from the side and from the camera of the match.
##   xvfb-run -a godot --rendering-driver vulkan --audio-driver Dummy --path . --script res://sim/shots_things.gd -- out.png whale,fish,...
const S = preload("res://toy/stage.gd")
const Fx := preload("res://view/fx/fx3d.gd")
var names: Array
var i := -1
var f := 0
var sv: SubViewport
var sheet: Image
var out := ""
const W := 300
func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	out = a[0]
	names = Array(a[1].split(","))
	sheet = Image.create(W * names.size(), W * 2, false, Image.FORMAT_RGB8)
func _process(_d: float) -> bool:
	f += 1
	if f % 8 != 1:
		return false
	if i >= 0:
		var im := sv.get_texture().get_image()
		im.convert(Image.FORMAT_RGB8)
		sheet.blit_rect(im, Rect2i(0, 0, W, W), Vector2i(i / 2 * W, i % 2 * W))
		sv.queue_free()
	i += 1
	if i >= names.size() * 2:
		sheet.save_png(out)
		return true
	sv = SubViewport.new()
	sv.size = Vector2i(W, W)
	sv.own_world_3d = true
	sv.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(sv)
	var g := Node3D.new()
	sv.add_child(g)
	S.env(g, Color("34343c"), Color("c9c6f6"), 0.50, {"ssao": false, "glow": 0.35, "curve": 1.0, "sat": 1.05})
	S.sun(g, Vector3(-48, 32, 0), Color("fff1da"), 1.22)
	S.sun(g, Vector3(-20, -150, 0), Color("8f96ff"), 0.35, false)
	var n: String = names[i / 2]
	var m := MeshInstance3D.new()
	m.mesh = Fx.thing_mesh(n)
	m.material_override = Fx.thing_mat(n)
	m.rotation.y = 0.7
	g.add_child(m)
	var bb := m.mesh.get_aabb()
	var c := bb.get_center()
	var r: float = bb.size.length()
	S.cam(g, Basis(Vector3.UP, 0.7) * c + (Vector3(0, 0.25, 1.0) if i % 2 == 0 else Vector3(0, 1.0, 0.8)).normalized() * r * 2.9, Basis(Vector3.UP, 0.7) * c, 22.0)
	return false
