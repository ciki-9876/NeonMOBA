extends SceneTree
## 录演法试看。stills: -- out=/tmp/ps at=1.0,5.5,... ；整段录像：--write-movie x.avi --fixed-fps 24 --script res://sim/play_rec.gd
var play
func _initialize() -> void:
	root.size = Vector2i(1280, 720)
	_go.call_deferred()
func _go() -> void:
	seed(5)
	var at := []
	var out := ""
	play = load("res://ui/story/play_sample.tscn").instantiate()
	play.auto = true
	for x in OS.get_cmdline_user_args():
		if x.begins_with("at="):
			at = Array(x.substr(3).split(",")).map(func(q): return float(q))
		elif x.begins_with("out="):
			out = x.substr(4)
		elif x.begins_with("pick="):
			play.pick_to = int(x.substr(5))
	var done := [false]
	play.finished.connect(func(): done[0] = true)
	root.add_child(play)
	if out != "":
		DirAccess.make_dir_recursive_absolute(out)
		RenderingServer.render_loop_enabled = false
		var i := 0
		while not done[0]:
			await process_frame
			if i < at.size() and play.t >= at[i] - 0.10 and not RenderingServer.render_loop_enabled:
				RenderingServer.render_loop_enabled = true
			if i < at.size() and play.t >= at[i]:
				root.get_texture().get_image().save_jpg("%s/%05.1f.jpg" % [out, at[i]], 0.9)
				i += 1
				RenderingServer.render_loop_enabled = false
	else:
		while not done[0]:
			await process_frame
	print("MARKS ", play.marks.map(func(m): return "%s %.1f" % m), " END %.1f" % play.t)
	quit()
