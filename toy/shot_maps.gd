extends SceneTree
## 地图缩略图：把 3D 场地从正上方拍下来，写到 --out 目录的 map_<id>.png（tools/render_art.sh maps 会调用）
const Maps := preload("res://game/maps.gd")
var main: Node
var out := "/tmp/toy/maps"
var i := -1
var f := 0

func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	for k in range(0, a.size() - 1):
		if a[k] == "--out":
			out = a[k + 1]
	DirAccess.make_dir_recursive_absolute(out)
	GameSettings.path = "user://settings_maps.cfg"
	GameSettings.fine_art = a.has("--fine")      # the new look: map_fine_<id>.png
	main = load("res://main.tscn").instantiate()
	root.add_child(main)

func _process(_d: float) -> bool:
	f += 1
	if f < 6:
		return false
	var k: int = (f - 6) % 12
	var vw = main.vw
	if k == 0:
		i += 1
		if i >= Maps.ORDER.size():
			return true
		main.set_process(true)
		main.gm._start_rounds(["ember", "anchor", "seer"], ["blade", "frost", "lumen"], 1, 3, {"human": false, "map": str(Maps.ORDER[i])})
	elif k == 4:
		main.set_process(false)
		for h in vw.hs:
			for n in ["n", "base"]:
				(vw.hs[h][n] as Node3D).visible = false
		vw.sv.size = Vector2i(560, 560)
		vw.cur3.visible = false
		if main.gm.rounds.obj.id == "cart":
			vw.cart_n.scale = Vector3.ONE * 1.15
		elif main.gm.rounds.obj.id == "throne":
			vw.core_mat.set_shader_parameter("boost", 1.6)
			vw.throne_n.scale = Vector3.ONE * 1.25
		else:
			vw.core_beam.visible = false
			vw.core_mat.set_shader_parameter("boost", 1.6)
			vw.core_node.get_node("crystal").scale = Vector3.ONE * 1.4
		vw.cam3.projection = Camera3D.PROJECTION_ORTHOGONAL
		vw.cam3.size = 28.0
		vw.cam3.position = Vector3(0, 40, 4.0)
		vw.cam3.look_at(Vector3.ZERO, Vector3.UP)
	elif k == 10:
		var im: Image = vw.sv.get_texture().get_image()
		im.convert(Image.FORMAT_RGBA8)
		im.resize(280, 280, Image.INTERPOLATE_LANCZOS)
		for y in 280:                    # a round picture: only the platform
			for x in 280:
				var r: float = Vector2(x - 139.5, y - 139.5).length()
				if r > 136.0:
					var c := im.get_pixel(x, y)
					c.a = clampf(137.5 - r, 0.0, 1.0)
					im.set_pixel(x, y, c)
		im.save_png(out.path_join("map_%s%s.png" % ["fine_" if GameSettings.fine_art else "", Maps.ORDER[i]]))
		print("ok ", Maps.ORDER[i])
	return false
