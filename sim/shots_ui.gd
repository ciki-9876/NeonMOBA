extends SceneTree
## Screenshots of every club page, the room, the phone, the pick page, a scene and the reward window, as the player sees
## them (HDR root converted to sRGB). Output: $SHOTS_OUT (default /tmp/ui). Needs a display and Vulkan:
##   xvfb-run -a -s "-screen 0 1280x720x24" godot --rendering-driver vulkan --fixed-fps 60 --path . --script res://sim/shots_ui.gd -- [names...]
const Season = preload("res://game/league/season.gd")
const Growth = preload("res://game/league/growth.gd")
const World = preload("res://game/league/world.gd")
const Story = preload("res://game/story/story.gd")
const Calendar = preload("res://game/league/calendar.gd")
var f := 0
var main: Node
var lg
var plan := []
var i := 0
var wait := 0
var want := []
var out := "/tmp/ui"

func _initialize() -> void:
	seed(5)
	want = Array(OS.get_cmdline_user_args())
	if OS.get_environment("SHOTS_OUT") != "":
		out = OS.get_environment("SHOTS_OUT")
	DirAccess.make_dir_recursive_absolute(out)
	if OS.get_environment("FINE") == "1":
		GameSettings.path = "user://settings_fine.cfg"
		GameSettings.load_all()
		GameSettings.fine_art = true
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	var sv := SubViewport.new()
	sv.name = "tap"
	sv.size = Vector2i(1280, 720)
	sv.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(sv)
	var tr := TextureRect.new()
	tr.set_anchors_preset(Control.PRESET_FULL_RECT)
	tr.texture = root.get_texture()
	var sh := Shader.new()
	sh.code = "shader_type canvas_item; void fragment() { vec3 c = max(texture(TEXTURE, UV).rgb, vec3(0.0)); COLOR = vec4(mix(c * 12.92, 1.055 * pow(c, vec3(1.0 / 2.4)) - 0.055, step(vec3(0.0031308), c)), 1.0); }"
	var m := ShaderMaterial.new()
	m.shader = sh
	tr.material = m
	sv.add_child(tr)

func _season(weeks: int) -> Dictionary:
	var s: Dictionary = Season.create(77, {"pick": "mute", "prologue": weeks < 0})
	Story.auto_resolve(s)
	for _k in maxi(0, weeks):
		Season.quick_rest(s, false)
		Season.advance(s)
	Story.auto_resolve(s)
	Growth.settle(s)
	return s

func _app(app: String, tab: String) -> void:
	lg.view = "hub"
	lg._open_app(app)
	lg._set_tab(tab)

func _process(_d: float) -> bool:
	f += 1
	if f == 4:
		lg = main.lg
		for k in ["menu", "city_room", "city_cal", "room", "calendar", "team", "team2", "team3", "team4", "base", "rivals", "market", "market_coach", "market_free", "market_mine", "schedule", "table", "stats",
			"finance", "news", "inbox", "notes", "people", "desktop", "phone_home", "phone_inbox", "phone_notes", "pick", "reward", "reward_city", "series_veto", "series_lineup", "series_draft", "series_vs", "map_win", "map_lose", "series_result", "meta", "codex", "settings", "help", "chat", "scene"]:
			if want.is_empty() or want.has(k):
				plan.append(k)
	if f < 6:
		return false
	if wait > 0:
		wait -= 1
		if wait == 0:
			var im: Image = (root.get_node("tap") as SubViewport).get_texture().get_image()
			im.convert(Image.FORMAT_RGB8)
			im.save_jpg("%s/%02d_%s.jpg" % [out, i, plan[i - 1]], 0.9)
			print("shot ", plan[i - 1])
		return false
	if i >= plan.size():
		return true
	_show(str(plan[i]))
	i += 1
	wait = int(OS.get_environment("WAIT")) if OS.get_environment("WAIT") != "" else 5
	return false

func _hub(s: Dictionary) -> void:
	lg.season = s
	lg.prologue_stage = 0
	lg.view = "hub"
	main.mnu.menu_root.visible = false
	lg._enter()
	if lg._reward != null and is_instance_valid(lg._reward):
		lg._reward.queue_free()
		lg._reward = null
	if lg.shell.playing():
		lg.shell._close()

var s5: Dictionary = {}
func _show(k: String) -> void:
	if s5.is_empty() and k != "menu":
		s5 = _season(4)
		Growth.add_rune(s5["world"], "fatal")
		Growth.add_rune(s5["world"], "swift", 2)
		Growth.add_rune(s5["world"], "ward")
		Growth.upgrade(s5, "gym")
		lg.shell.history.clear()
	if k == "menu":
		return
	if main.mnu.menu_root.visible or lg.season != s5:
		_hub(s5)
	lg.shell.close_popups()
	match k:
		"city_room", "city_cal", "reward_city":
			var c := _season(-1)
			_hub(c)
			if k == "city_room": lg.shell.set_device("room")
			elif k == "city_cal": _app("cal", "calendar")
			else:
				Growth.city_prize(c)
				_app("team", "teams")
				lg.pg.reward_window(main.hd.ui_root, func() -> void: pass)
		"scene":
			lg.shell.set_device("room")
			Story.offer(s5, "sc_bear_breakfast")
			lg._play_scene(Story.pending(s5)[0])
		"chat":
			lg.shell._close()
			Story.auto_resolve(s5)
			Story.offer(s5, "sc_group_chat")
			lg._play_scene(Story.pending(s5)[0])
		"room":
			lg.shell._close()
			Story.auto_resolve(s5)
			lg.shell.set_device("room")
		"calendar": _app("cal", "calendar")
		"team": _app("team", "teams")
		"team2" when GameSettings.fine_art:
			lg.pg.fine_team.tab = "grow"
			lg.pg.fine_team.pick("hero_pc")
		"team3":
			lg.pg.fine_team.tab = "rune"
			lg.pg.fine_team.pick("fish")
		"team4":
			lg.pg.fine_team.tab = "attr"
			lg.pg.fine_team.pick("mute")
		"team2":
			_app("team", "teams")
			lg.pg._pick(str(World.team(s5["world"], "spark")["players"][2]))
		"base": _app("team", "base")
		"rivals": _app("team", "rivals")
		"market":
			lg.pg.market_view = "pick"
			_app("market", "market")
		"market_coach", "market_free", "market_mine":
			lg.pg.market_view = k.substr(7)
			_app("market", "market")
		"schedule", "table", "stats": _app("league", k)
		"finance": _app("finance", k)
		"news": _app("web", k)
		"inbox": _app("chat", "chat")
		"notes", "people": _app("notes", k)
		"desktop":
			lg.view = "hub"
			lg.shell.set_device("pc")
			lg._close_app()
		"phone_home":
			lg.shell.set_device("phone")
			lg.shell.phone_show("home")
		"phone_inbox", "phone_notes":
			lg.shell.set_device("phone")
			lg._set_tab(k.substr(6))
		"pick":
			lg.shell.set_device("pc")
			lg._begin_pick()
		"reward":
			_app("team", "teams")
			Growth.offer(s5, "x", "击败钢铁意志")
			lg._maybe_reward()
		"series_veto":
			while Calendar.day(s5) < Calendar.MATCH_DAY:
				Calendar.run_day(s5)
			lg._open_series(Season.human_series(s5))
		"series_lineup":
			var Draft = load("res://game/league/draft.gd")
			while Draft.veto_action(lg.cur["veto"]) != "done":
				Draft.veto_apply(lg.cur["veto"], str(Draft.veto_left(lg.cur["veto"])[0]))
			lg.refresh()
		"series_draft":
			lg._start_map_draft()
			lg._step_timer.stop()
			for _q in 5:
				lg._ai_step()
				lg._step_timer.stop()
		"series_vs":
			var g := 0
			var Draft2 = load("res://game/league/draft.gd")
			while not Draft2.done(lg.cur["draft"]) and g < 12:
				g += 1
				lg._ai_step()
				lg._step_timer.stop()
		"map_win", "map_lose":
			if (lg.cur["maps"] as Array).is_empty():
				lg._quick_map()
				lg._step_timer.stop()
			preload("res://ui/fine/result.gd").demo(lg.cur["maps"][0], lg.human_side, k == "map_win")
			lg.bc._clear()
			lg.bc._show_map_result(lg.cur, 0)
		"series_result":
			lg._quick_map()
			var g2 := 0
			while lg.cur["winner"] == "" and g2 < 3:
				g2 += 1
				lg._skip_series()
		"meta": lg._open_meta(false)
		"codex", "settings", "help":
			lg.root.visible = false
			lg.bc.hide_all()
			main.mnu._show_menu()
			main.mnu.open_page(k)
