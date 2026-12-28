extends SceneTree
const St := preload("res://toy/stage.gd")
## Frames of the 样片 (docs/design/美术样片.md): a team fight played by the AI, drawn frame by frame.
##   xvfb-run -a -s "-screen 0 1280x720x24" godot --rendering-driver vulkan --audio-driver Dummy --fixed-fps 60 --path . --script res://sim/shots_sample.gd -- key=value ...
##   movie=1 with --write-movie x.avi --fixed-fps 30 and fps=30: a film with sound (the first 45 frames are the match being set up)
##   out=/tmp/sm  from=<phase second>  len=<seconds>  every=<frames per picture>  seed=  map=  old=1 (the look of today)  zoom=<cam scale>  round=
var main: Node
var o := {"out": "/tmp/sm", "from": "4.5", "len": "4", "every": "12", "seed": "7", "map": "core_pillars", "old": "0", "zoom": "1.0", "round": "1", "a": "aegis,blade,lumen", "b": "blade,aegis,lumen", "slot": "1", "hud": "1", "fps": "60", "movie": "0"}
var f := 0
var t0 := -1
var n := 0
func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		var kv := a.split("=")
		o[kv[0]] = kv[1]
	GameSettings.path = "user://settings_sample.cfg"
	GameSettings.load_all()
	GameSettings.fine_art = o["old"] == "0"
	if o.has("skin"): GameSettings.fine_skin = o["skin"]
	DirAccess.make_dir_recursive_absolute(o["out"])
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	St.tap(root)
func _process(_d: float) -> bool:
	f += 1
	var gm = main.gm
	if f == 5:
		gm._start_rounds(Array(o["a"].split(",")), Array(o["b"].split(",")), 1, int(o["seed"]), {"map": o["map"], "player_slot": int(o["slot"]), "orders": false})
		gm.set_autopilot(true)
		main.hd.toast_box.visible = false
		if main.gmp != null:
			main.gmp.visible = false
		if o["hud"] == "0":
			main.hd.hud.visible = false
		main.vw.cam_scale = float(o["zoom"])
	elif f == 8:
		while gm.rounds.phase != "live" or gm.rounds.round_n < int(o["round"]) or gm.rounds.phase_t < float(o["from"]) - 0.5:
			gm.step(gm.DT)
			if gm.state != 2 and gm.rounds.round_n > 20:
				break
		main.vw.cam.position = gm.player.position
	elif f > 40:
		if t0 < 0:
			t0 = f
		if o["movie"] == "0" and (f - t0) % int(o["every"]) == 0:
			St.grab(root).save_jpg("%s/f%05d.jpg" % [o["out"], n], 0.92)
			n += 1
		if f - t0 >= int(float(o["len"]) * float(o["fps"])):
			print("frames %d, draw calls %d, primitives %d" % [n, Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)])
			quit()
	return false
