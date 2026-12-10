extends SceneTree
## UI smoke test of M4-3: a cup week in the schedule, the cup bracket page, a cup series, the calendar.
## Any SCRIPT ERROR is a bug.  godot --headless --fixed-fps 60 --script res://sim/smoke_cup.gd
const Season = preload("res://game/league/season.gd")
const Cup = preload("res://game/league/cup.gd")
const Story = preload("res://game/story/story.gd")
var main: Node
var f := 0
var fails := 0
var t: Dictionary = {}

func _initialize() -> void:
	load("res://game/save.gd").delete()
	main = load("res://main.tscn").instantiate()
	root.add_child(main)

func check(name: String, ok: bool, info := "") -> void:
	print(("PASS " if ok else "FAIL ") + name + ("" if info == "" else "  (" + info + ")"))
	if not ok:
		fails += 1

func key(k: Key) -> void:
	for pressed in [true, false]:
		var ev := InputEventKey.new()
		ev.keycode = k
		ev.physical_keycode = k
		ev.pressed = pressed
		Input.parse_input_event(ev)

func shot(n: String) -> void:
	if OS.get_environment("SHOTS") != "":
		root.get_texture().get_image().save_png("/tmp/m43_%s.png" % n)

func _process(_d: float) -> bool:
	f += 1
	var lg = main.lg
	if f > 8 and lg.shell.playing():
		lg.shell._close()
	if f == 5:
		main.mnu.open_league()
	elif f == 8:
		t = Season.create(77, {"pick": "mute"})
		var g := 0
		while str(t["phase"]) != "cup" and g < 40:
			g += 1
			Season.quick_rest(t, false)
			Season.advance(t)
		while not Story.pending(t).is_empty():
			Story.auto_resolve(t)
		lg.season = t
		lg.prologue_stage = 0
		lg.view = "hub"
		lg.shell.set_device("pc")
		lg._open_app("league")
		lg._set_tab("schedule")
		check("a cup week", str(t["phase"]) == "cup")
		check("stage label", lg._stage_label().find("联赛杯") >= 0, lg._stage_label())
	elif f == 25:
		shot("cup_schedule")
		lg._set_tab("table")
	elif f == 40:
		shot("cup_bracket")
		lg._open_series(Season.human_series(t))
		lg.refresh()
		check("cup series opens", lg.view == "series" and int(lg.cur["best_of"]) == 1)
	elif f == 55:
		shot("cup_series")
		lg._back_to_hub()
		while str(t["phase"]) == "cup":
			Season.quick_rest(t, false)
			Season.advance(t)
		while not Story.pending(t).is_empty():
			Story.auto_resolve(t)
		if lg.shell.playing():
			lg.shell._close()
		lg._set_tab("table")
	elif f == 70:
		shot("regular_table_with_cup")
		lg._set_tab("schedule")
		lg._open_app("cal")
		lg._set_tab("calendar")
		check("back to regular play, cup kept", str(t["phase"]) != "cup" and Cup.has(t))
	elif f == 85:
		shot("calendar")
		print("RESULT %s (%d failed)" % ["OK" if fails == 0 else "FAILED", fails])
		quit(1 if fails > 0 else 0)
	return false
