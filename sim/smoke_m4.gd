extends SceneTree
## UI smoke test of M4-1: the 世界赛 pages (schedule, tables, a BO1 series), the end-of-season status and the
## 生涯结算 screen. Any SCRIPT ERROR is a bug.  godot --headless --fixed-fps 60 --script res://sim/smoke_m4.gd
const Season = preload("res://game/league/season.gd")
const Worlds = preload("res://game/league/worlds.gd")
var main: Node
var f := 0
var fails := 0
var phase_t := {}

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

var shot_at := -1
var shot_name := ""
func shot(n: String) -> void:
	if OS.get_environment("SHOTS") != "":
		var img := root.get_texture().get_image()
		img.save_png("/tmp/m4_%s.png" % n)

func _process(_d: float) -> bool:
	f += 1
	var lg = main.lg
	if f == 5:
		main.mnu.open_league()
	elif f == 8:
		var t: Dictionary = Season.create(12, {"pick": "mute"})
		var g := 0
		while str(t["phase"]) != "promo" and g < 40:
			g += 1
			Season.quick_rest(t, false)
			Season.advance(t)
		Season.quick_rest(t, false)
		t["leagues"]["pro"]["champion"] = "spark"
		t["leagues"]["pro"]["runner"] = "sky"
		Season.advance(t)
		lg.season = t
		lg.prologue_stage = 0
		lg.view = "hub"
		lg.shell.set_device("pc")
		for app in ["league", "cal"]:
			lg._open_app(app)
			lg.refresh()
		lg._set_tab("table")
		lg.refresh()
		check("worlds stage label", lg._stage_label().find("世界赛") >= 0, lg._stage_label())
		phase_t = t
	elif f == 25:
		shot("worlds_table")
		var t: Dictionary = phase_t
		lg._open_series(Season.human_series(t))
		lg.refresh()
		check("BO1 series opens", lg.view == "series" and int(lg.cur["best_of"]) == 1)
	elif f == 40:
		shot("bo1_series")
		var t: Dictionary = phase_t
		lg._back_to_hub()
		var g := 0
		while str(t["phase"]) == "worlds" and g < 10:
			g += 1
			Season.quick_rest(t, false)
			Season.advance(t)
			lg._set_tab("schedule")
			lg.refresh()
			lg._set_tab("table")
			lg.refresh()
		check("worlds done, place shown", str(t["phase"]) == "done" and Worlds.human_place(t) != "")
		var St0 = load("res://game/story/story.gd")
		while not St0.pending(t).is_empty():
			St0.auto_resolve(t)
		if lg.shell.playing():
			lg.shell._close()
		lg._set_tab("table")
		lg.refresh()
	elif f == 55:
		shot("done_table")
		var t: Dictionary = phase_t
		t["no"] = Season.LAST_SEASON
		lg.refresh()
		check("career over at S6", Season.career_over(t))
		var St = load("res://game/story/story.gd")
		while not St.pending(t).is_empty():
			St.auto_resolve(t)
		if lg.shell.playing():
			lg.shell._close()
		lg._show_career_end()
		check("career end screen", str(lg.title.text) == "生涯结算", str(lg.title.text))
	elif f == 70:
		shot("career_end")
		print("RESULT %s (%d failed)" % ["OK" if fails == 0 else "FAILED", fails])
		quit(1 if fails > 0 else 0)
	return false
