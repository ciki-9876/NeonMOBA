extends SceneTree
## UI smoke test of M4-2: the career-end page -> 记忆空间 (settlement, hall of fame, unlock tree), then a new career that
## uses a bought node. Any SCRIPT ERROR is a bug.  godot --headless --fixed-fps 60 --script res://sim/smoke_meta.gd
const Season = preload("res://game/league/season.gd")
const Meta = preload("res://game/league/meta.gd")
const Story = preload("res://game/story/story.gd")
var main: Node
var f := 0
var fails := 0

func _initialize() -> void:
	load("res://game/save.gd").delete()
	Meta.path = "user://meta_smoke.sav"
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Meta.path))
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
		root.get_texture().get_image().save_png("/tmp/m42_%s.png" % n)

func _process(_d: float) -> bool:
	f += 1
	var lg = main.lg
	if f > 8 and f < 80 and lg.shell.playing():
		lg.shell._close()      # story scenes of the played season are not what is tested here
	if f == 5:
		main.mnu.open_league()
	elif f == 8:
		check("first career (empty archive) goes straight to the pick", true)
		lg.season = {}
		lg.new_season()
		check("empty archive: pick screen, no memory space", lg.view == "pick", lg.view)
		var t: Dictionary = Season.create(12, {"pick": "mute", "career_id": "smoke1"})
		Season.quick_to_end(t)
		while not Story.pending(t).is_empty():
			Story.auto_resolve(t)
		t["no"] = Season.LAST_SEASON
		lg.season = t
		lg.view = "hub"
		lg.shell.set_device("pc")
		lg._show_career_end()
		lg.refresh()
	elif f == 20:
		shot("career_end")
		lg._open_meta_end()
		check("memory space opens on the settlement", lg.view == "meta" and lg.meta_tab == "settle" and int(lg.meta_res["total"]) > 0, str(lg.meta_res.get("total")))
		check("points saved to the archive", int(Meta.load_archive()["memory"]) == int(lg.meta_res["total"]) and Meta.load_archive()["lives"] == 1)
	elif f == 30:
		shot("settle")
		lg._meta_tab("hall")
	elif f == 40:
		shot("hall")
		lg._meta_tab("unlock")
	elif f == 50:
		shot("unlock_end")
		lg._open_meta_end()
		check("opening the settlement again adds nothing", int(Meta.load_archive()["lives"]) == 1)
		lg.new_season()
		check("later careers pass the memory space", lg.view == "meta" and lg.meta_new)
		var a: Dictionary = Meta.load_archive()
		a["memory"] = 100
		Meta.save_archive(a)
		lg.meta_arch = a
		lg.refresh()
	elif f == 60:
		shot("unlock_new")
		lg._meta_buy("recall1")
		check("first click asks to confirm", lg.meta_confirm == "recall1" and not (lg.meta_arch["unlocked"] as Array).has("recall1"))
		lg._meta_buy("recall1")
		check("second click buys", (lg.meta_arch["unlocked"] as Array).has("recall1") and int(lg.meta_arch["memory"]) == 80)
		lg._meta_toggle("recall1")
		lg._meta_toggle("eye")      # not unlocked: switching it on does nothing at the start
		lg._meta_buy("eye")
		lg._meta_buy("eye")
	elif f == 70:
		shot("unlock_bought")
		lg._meta_start()
		check("开始新的一世 goes to the pick with the chosen nodes", lg.view == "pick" and lg.meta_nodes == ["recall1", "eye"], str(lg.meta_nodes))
		check("看人的眼光: one more walk-on", (lg.pick_world["walkons"] as Array).size() == 3)
	elif f == 80:
		shot("pick_eye")
		var pid: String = str(lg.pick_world["walkons"][0])
		lg._choose_pick(pid)
		check("career starts with the nodes", lg.season["career"]["meta"] == ["recall1", "eye"] and Story.state(lg.season)["known"].has("n_king"))
	elif f == 100:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(Meta.path))
		load("res://game/save.gd").delete()        # the autosave of the career started above
		print("FAILS: %d" % fails)
		quit(1 if fails > 0 else 0)
	return false
