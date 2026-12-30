extends SceneTree
## Pictures of the 3D cafe: xvfb-run godot --rendering-driver vulkan --path . --script res://sim/shots_cafe.gd -- cam=over,seat gym=2 lounge=1 day=0 out=/tmp/cg
const C3 := preload("res://toy/cafe/cafe3.gd")
const St := preload("res://toy/stage.gd")
const CAMS := {"over": [Vector3(0, 19.6, 17.6), Vector3(0, 0, 0.55), 23.5], "seat": [Vector3(-0.85, 1.55, 2.25), Vector3(-0.75, 1.12, -2.0), 58.0], "counter": [Vector3(3.0, 4.2, 2.8), Vector3(5.2, 0.7, -2.8), 40.0], "row": [Vector3(-0.9, 3.6, 1.6), Vector3(-0.9, 0.9, -3.9), 44.0],
	"lounge": [Vector3(3.0, 4.8, 8.0), Vector3(5.3, 0.4, 2.0), 38.0], "data": [Vector3(-3.2, 4.8, 8.2), Vector3(-5.4, 0.5, 2.1), 38.0], "studio": [Vector3(-3.4, 4.2, 2.6), Vector3(-5.4, 0.7, -2.9), 38.0], "gym": [Vector3(0, 6.0, 7.8), Vector3(0, 0.4, 0.4), 36.0], "street": [Vector3(0.2, 5.0, 11.0), Vector3(0.2, 0.2, 4.7), 40.0]}
func _initialize() -> void:
	_run.call_deferred()
func _run() -> void:
	var a := {"cam": "over", "day": "0", "out": "/tmp/cg"}
	for x in OS.get_cmdline_user_args():
		if x.contains("="):
			a[x.split("=")[0]] = x.split("=")[1]
	root.size = Vector2i(1280, 720)
	St.tap(root)
	var w := Node3D.new()
	root.add_child(w)
	var c := C3.new()
	w.add_child(c)
	for z in C3.ZONES:
		c.set_level(z, int(a.get(z, "1")))
	C3.day(float(a["day"]))
	St.env(w, Color("0c0b16"), Color("c6c2ee"), 0.4, {"ssao": false, "glow": 0.35, "curve": 1.0, "sat": 1.08, "con": 1.04})
	St.sun(w, Vector3(-62, 24, 0), Color("fff0da"), 1.0)
	root.msaa_3d = Viewport.MSAA_4X
	DirAccess.make_dir_recursive_absolute(a["out"])
	for k in str(a["cam"]).split(","):
		var q: Array = CAMS[k]
		var cam := St.cam(w, q[0], q[1], q[2])
		for i in 6:
			await process_frame
		St.grab(root).save_jpg("%s/%s.jpg" % [a["out"], k], 0.92)
		cam.queue_free()
		print("shot ", k)
	quit()
