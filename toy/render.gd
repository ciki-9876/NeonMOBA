extends SceneTree
## Renders the toy models to pictures (the flat art of the game is made this way; run by tools/render_art.sh):
##   godot --rendering-driver vulkan --path . --script res://toy/render.gd -- --set heroes|lineup|... --only a,b --out DIR
## Every job builds a small scene in a SubViewport and saves one PNG; "alpha" jobs keep a transparent background.
const K := preload("res://toy/kit.gd")
const S := preload("res://toy/stage.gd")
var jobs: Array = []       # [{"name", "w", "h", "ss" (supersample), "alpha", "fn": Callable(w: Node3D, sv)}]
var out := "/tmp/toy"
var only := []
var keep := []
var sv: SubViewport
var i := -1
var f := 0
var t0 := 0

func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	var set_name := "lineup"
	for k in range(0, a.size() - 1):
		match a[k]:
			"--set": set_name = a[k + 1]
			"--out": out = a[k + 1]
			"--only": only = Array(a[k + 1].split(","))
	DirAccess.make_dir_recursive_absolute(out)
	for sn in set_name.split(","):
		var o = load("res://toy/art_%s.gd" % sn).new()
		keep.append(o)          # the build callables need the object alive
		jobs.append_array(o.jobs())
	if not only.is_empty():
		jobs = jobs.filter(func(j): return only.has(str(j["name"])))
	print("jobs ", jobs.size())
	t0 = Time.get_ticks_msec()

func _start(j: Dictionary) -> void:
	if sv != null:
		sv.free()
	sv = SubViewport.new()
	var ss: int = int(j.get("ss", 1))
	sv.size = Vector2i(int(j["w"]) * ss, int(j["h"]) * ss)
	sv.own_world_3d = true
	sv.msaa_3d = Viewport.MSAA_4X
	sv.use_hdr_2d = false
	sv.transparent_bg = bool(j.get("alpha", false))
	sv.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(sv)
	var w := Node3D.new()
	sv.add_child(w)
	K.outline_px = float(j.get("line", 2.2)) * ss
	K._mats.clear()
	(j["fn"] as Callable).call(w, sv)

func _process(_d: float) -> bool:
	f += 1
	if f % 4 == 1:
		i += 1
		if i >= jobs.size():
			print("done in %d s" % [(Time.get_ticks_msec() - t0) / 1000])
			return true
		_start(jobs[i])
	elif f % 4 == 0:
		var j: Dictionary = jobs[i]
		var im: Image = sv.get_texture().get_image()
		im.convert(Image.FORMAT_RGBA8 if bool(j.get("alpha", false)) else Image.FORMAT_RGB8)
		if int(j.get("ss", 1)) > 1:
			im.resize(int(j["w"]), int(j["h"]), Image.INTERPOLATE_LANCZOS)
		var p: String = out.path_join(str(j["name"]) + ".png")
		DirAccess.make_dir_recursive_absolute(p.get_base_dir())
		im.save_png(p)
		print("ok ", j["name"])
	return false
