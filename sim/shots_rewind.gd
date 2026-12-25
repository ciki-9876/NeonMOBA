extends SceneTree
## Pictures of 回合重来 (ui/rewind_ui.gd, view/view3d.gd _sync_memory): the question, the memory in the buy phase, the ghosts in the
## fight. The first hero is driven by a few fixed moves, so the opponents change their mind at some point.
##   xvfb-run -a -s "-screen 0 1280x720x24" godot --rendering-driver vulkan --audio-driver Dummy --fixed-fps 60 --path . --script res://sim/shots_rewind.gd -- [map]
## writes /tmp/rw_*.png
var main: Node
var f := 0
var stage := 0
var at := 0
var map := "core_pillars"
func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	if not a.is_empty():
		map = a[0]
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
func shot(n: String) -> void:
	root.get_texture().get_image().save_png("/tmp/rw_%s.png" % n)
func skip(sec: float) -> void:
	for i in int(sec * 60.0):
		main.gm.step(main.gm.DT)
func _process(_d: float) -> bool:
	f += 1
	var gm = main.gm
	if f == 10:
		gm._start_rounds(["frost", "ember", "tide"], ["aegis", "blade", "lumen"], 1, 7, {"map": map, "rewind": 1})
		gm.set_autopilot(true)
		while gm.rounds.phase != "live" or gm.rounds.round_n < 2:
			gm.step(gm.DT)
		skip(16.0)
		while gm.rounds.phase == "live" and gm.rounds.phase_t < 26.0:
			gm.step(gm.DT)
		gm.set_autopilot(false)
		if gm.rounds.phase == "live":
			gm.rounds.end_round(1, "全歼")
		stage = 1
		at = f
	elif stage == 1 and f == at + 40:
		shot("ask")
		main.rwu.yes()
		stage = 2
		at = f
	elif stage == 2:
		if f == at + 12:
			shot("flash")
		elif f == at + 300:
			shot("mem2")
			gm.rounds.ready_now = true
			stage = 3
			at = f
	elif stage == 3 and gm.rounds.phase == "live":
		var p = gm.player
		gm.autopilot = true                    # the AI plays him, except that he goes another way at first
		if gm.rounds.phase_t < 1.5:
			p.position = gm.clamp_pos(p.position + Vector2(0, -3), p.radius)
		var n: int = int(gm.rounds.phase_t / 0.8)
		if n > at and n < 11:
			at = n
			shot("live%02d" % n)
		if at > 1000:
			at = 0
		if n >= 11:
			quit()
	elif stage == 3 and gm.rounds.phase == "post":
		quit()
	if stage == 3 and gm.rounds.phase == "buy":
		at = 0
	if f > 3000:
		quit()
	return false
