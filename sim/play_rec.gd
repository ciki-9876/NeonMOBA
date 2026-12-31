extends SceneTree
## 录剧情。一场：-- play=op_6_match [out=目录 at=1.0,5.5,...] [pick=n] [shots=1 每个机位各一张]；整段录像：--write-movie x.avi --fixed-fps 24
var play
func _initialize() -> void:
	root.size = Vector2i(1280, 720)
	_go.call_deferred()
func _go() -> void:
	seed(5)
	var at := []
	var out := ""
	var every := 0.0
	var shots := false
	play = load("res://ui/story/play.gd").new()
	play.auto = true
	play.rec = {"name": "Relight"}
	var id := "op_6_match"
	var from := 0.0
	for x in OS.get_cmdline_user_args():
		var v: String = x.get_slice("=", 1)
		match x.get_slice("=", 0):
			"at": at = Array(v.split(",")).map(func(q): return float(q))
			"out": out = v
			"play": id = v
			"every": every = float(v)
			"from": from = float(v)
			"shots": shots = true
			"pick": play.picks["*"] = int(v)
			"forum": play.picks["forum"] = int(v)
			"told": play.rec["told"] = v
	var done := [false]
	play.finished.connect(func(): done[0] = true)
	play.setup(id, play.rec)
	root.add_child(play)
	if out != "":
		DirAccess.make_dir_recursive_absolute(out)
		RenderingServer.render_loop_enabled = false
		if every > 0.0:
			for i in 400:
				at.append(from + every * i)
		var i := 0
		var n := 0
		var next := -1.0
		while not done[0]:
			await process_frame
			if shots:
				while n < play.marks.size():                         # one picture a while after each new camera
					next = play.t + 1.1
					n += 1
				if next > 0.0 and play.t >= next - 0.09 and not RenderingServer.render_loop_enabled:
					RenderingServer.render_loop_enabled = true
				elif next > 0.0 and play.t >= next:
					_save(out, play.t, str(play.marks[n - 1][0]))
					next = -1.0
					RenderingServer.render_loop_enabled = false
				continue
			if i < at.size() and play.t >= at[i] - 0.10 and not RenderingServer.render_loop_enabled:
				RenderingServer.render_loop_enabled = true
			if i < at.size() and play.t >= at[i]:
				_save(out, at[i], "")
				while i < at.size() and at[i] <= play.t:
					i += 1
				RenderingServer.render_loop_enabled = false
	else:
		RenderingServer.render_loop_enabled = from <= 0.0        # from=88：前面不画（很快），从这一秒起才真画，剪掉前面就能接上
		while not done[0]:
			await process_frame
			if play.t >= from:
				RenderingServer.render_loop_enabled = true
	print("MARKS ", play.marks.map(func(m): return "%s %.1f" % m), " END %.1f" % play.t)
	quit()

func _save(out: String, sec: float, what: String) -> void:
	root.get_texture().get_image().save_jpg("%s/%06.1f_%s.jpg" % [out, sec, what.replace("/", "")], 0.88)
