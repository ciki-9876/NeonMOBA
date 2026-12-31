extends SceneTree
## A picture of a map while the AI plays it, to look at before handing it in (docs/地图制作规范.md).
##   godot --fixed-fps 60 --path . --script res://sim/shot_map.gd -- <map> [seconds, 40] [classic]      -> /tmp/shot_<map>.png
## Without a screen: xvfb-run -a -s "-screen 0 1280x720x24" godot --rendering-driver opengl3 --fixed-fps 60 ...
## Nothing is drawn until shortly before the picture, so it is quick without a graphics card too. That needs --fixed-fps.
const DRAW := 20                  # frames drawn before the picture (the particles need a few)
var m
var n := 0
var a: PackedStringArray

func _initialize() -> void:
	a = OS.get_cmdline_user_args()
	m = load("res://main.tscn").instantiate()
	root.add_child(m)

func _process(_d: float) -> bool:
	n += 1
	var last: int = 12 + int(60.0 * (float(a[1]) if a.size() > 1 else 40.0))
	if n == 5:                        # not earlier: the settings file is read first
		GameSettings.fine_art = true
		GameSettings.classic_view = a.has("classic")
		m.vw.apply_style()
		m.gm._start_rounds(["aegis", "ember", "tide"], ["frost", "rail", "lumen"], 1, 5, {"human": false, "map": a[0]})
	if n == 12:
		RenderingServer.render_loop_enabled = false
	if n == last:
		RenderingServer.render_loop_enabled = true
	if n == last + DRAW:
		var out: String = "/tmp/shot_%s%s.png" % [a[0], "_classic" if a.has("classic") else ""]
		root.get_texture().get_image().save_png(out)
		print(out)
		quit()
	return false
