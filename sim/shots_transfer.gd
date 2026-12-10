extends SceneTree
## Screenshot of the D20 转会周 market page: a career started through the menu, the season played out instantly,
## then the task-bar button opens the window.
##   xvfb-run -a -s "-screen 0 1280x720x24" godot --rendering-driver opengl3 --path . --script res://sim/shots_transfer.gd
const Season = preload("res://game/league/season.gd")
const Story = preload("res://game/story/story.gd")
var main: Node
var f := 0

func _initialize() -> void:
	load("res://game/save.gd").delete()
	main = load("res://main.tscn").instantiate()
	root.add_child(main)

func key(k: Key) -> void:
	for pressed in [true, false]:
		var ev := InputEventKey.new()
		ev.keycode = k
		ev.physical_keycode = k
		ev.pressed = pressed
		Input.parse_input_event(ev)

func _process(_d: float) -> bool:
	f += 1
	var lg = main.lg
	if f == 5:
		main.mnu.open_league()
	elif f == 8:
		lg._choose_pick(str(load("res://game/league/world.gd").pick_options(lg.pick_world)[0]))
	elif f == 10:
		var s: Dictionary = lg.season
		s["prologue"] = false
		var g := 0
		while str(s["phase"]) != "done" and g < 80:
			g += 1
			Story.auto_resolve(s)
			Season.quick_rest(s, false)
			Season.advance(s)
		var n := 0
		while not Story.pending(s).is_empty() and n < 30:
			n += 1
			Story.auto_resolve(s)
		lg.prologue_stage = 0
		if lg.shell.playing():
			lg.shell._close()
		lg.view = "hub"
		lg.shell.set_device("pc")
		lg._next_season()
	elif f > 10 and f < 40:
		if lg.shell.playing():
			lg.shell._close()
		if f == 38:
			lg._open_app("market")
	elif f == 48:
		root.get_texture().get_image().save_png("/tmp/tw_market.png")
		print("market app %s, window %s, rumours %d" % [lg.pc_app, lg.season.has("window"), Season.window_plan(lg.season).size()])
		return true
	return false
