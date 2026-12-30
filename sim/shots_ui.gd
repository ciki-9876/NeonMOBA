extends SceneTree
## Screenshots of every club page, the room, the phone, the pick page, a scene and the reward window, as the player sees
## them (HDR root converted to sRGB). Output: $SHOTS_OUT (default /tmp/ui). Needs a display and Vulkan:
##   xvfb-run -a -s "-screen 0 1280x720x24" godot --rendering-driver vulkan --fixed-fps 60 --path . --script res://sim/shots_ui.gd -- [names...]
const St := preload("res://toy/stage.gd")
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
		GameSettings.light = OS.get_environment("LIGHT") == "1"
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	St.tap(root)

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
	for k in lg.shell.wins.keys():
		if k != app:
			lg.shell.drop_win(k)
	lg._open_app(app, tab)

func _ph(t: String, sub := "") -> void:
	lg.shell.set_device("phone")
	lg._open_phone(t)
	if sub != "":
		lg.phone_ui._in(sub)

func _process(_d: float) -> bool:
	f += 1
	if f == 4:
		lg = main.lg
		for k in ["menu", "city_room", "city_cal", "room", "calendar", "team", "team2", "team3", "team4", "base", "rivals", "market", "market_coach", "market_free", "market_clubs", "market_mine", "schedule", "table", "stats", "league_cup", "league_team", "league_day", "hire", "live", "live_on", "live_end", "chat_app", "chat_scene", "chat_choice", "phone_scene", "chat_talk", "chat_book", "chat_find", "web_rank", "web_top", "web_results", "web_player", "web_team", "web_find", "club", "club_player", "bill", "sheet", "cal_month", "cal_team", "cal_plan", "notes_list", "note", "person", "multi", "small", "start", "notif",
			"phone_lock", "phone_chat", "phone_talk", "phone_hot", "phone_topic", "phone_news", "phone_post", "phone_report", "phone_games", "phone_table", "phone_album", "phone_photo", "phone_note", "phone_people", "phone_person", "phone_agenda", "phone_recent",
			"finance", "news", "inbox", "notes", "people", "desktop", "phone_home", "phone_inbox", "phone_notes", "pick", "reward", "reward_city", "series_veto", "series_lineup", "series_draft", "series_vs", "map_win", "map_lose", "series_result", "meta", "codex", "settings", "help", "chat", "scene"]:
			if want.is_empty() or want.has(k):
				plan.append(k)
	if f < 6:
		return false
	if wait > 0:
		wait -= 1
		if wait == 0:
			var im: Image = St.grab(root)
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
	lg.shell._on_close = Callable()
	if lg.shell.playing():
		lg.shell._close()
	for c in lg.shell.toast_box.get_children():
		c.queue_free()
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
		"scene_cafe", "scene_empty":
			lg.shell.set_device("room")
			Story.offer(s5, "sc_rin_cold" if k == "scene_cafe" else "sc_coach_intro")
			lg._play_scene(Story.pending(s5).back())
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
		"market_free", "market_mine", "market_clubs":
			lg.pg.market_view = k.substr(7)
			_app("market", "market")
		"market_coach", "hire": _app("hire", "hire")
		"live":
			_app("live", "live")
		"live_on":
			_app("live", "live")
			lg.apps["live"].start()
			lg.apps["live"]._answer(0)
		"live_end":
			_app("live", "live")
			while lg.apps["live"].on:
				lg.apps["live"]._answer(0)
		"chat_app": 
			Story.auto_resolve(s5)
			Story.offer(s5, "sc_group_chat")
			_app("chat", "chat")
		"chat_scene", "chat_choice", "phone_scene":
			lg.shell._close()
			Story.auto_resolve(s5)
			Story.offer(s5, "sc_group_chat")
			if k == "phone_scene":
				lg.shell.set_device("phone")
				lg.shell.phone_show("home")
			else:
				_app("chat", "chat")
			lg._play_scene(Story.pending(s5)[0])
			if k == "chat_choice":
				while lg.shell._phase == "beats":
					lg.shell._next()
				lg.shell.choice_lock_ms = 0
		"chat_talk":
			Story.auto_resolve(s5)
			_app("chat", "chat")
			for q in ["fish", "bear"]:
				var o: Dictionary = lg.apps["chat"].Desk.openers(s5, q)[1]
				lg.apps["chat"].conv = q
				lg.apps["chat"]._send(q, o)
			lg.apps["chat"]._pick("mute")
			lg.apps["chat"]._pick("fish")
		"chat_book":
			_app("chat", "chat")
			lg.apps["chat"].mode = "book"
			lg.apps["chat"]._pick("bear")
		"chat_find":
			_app("chat", "chat")
			lg.apps["chat"].mode = "chat"
			lg.apps["chat"].q = "我"
			lg.apps["chat"].redraw()
			lg.apps["chat"].q = ""
		"web_rank", "web_top", "web_results":
			_app("web", "news")
			lg.apps["web"]._to(k.substr(4))
		"web_player":
			_app("web", "news")
			lg.apps["web"]._to("p:king")
		"web_team":
			_app("web", "news")
			lg.apps["web"]._to("t:sky")
		"web_find":
			_app("web", "news")
			lg.apps["web"].q = "星"
			lg.apps["web"].redraw()
			lg.apps["web"].q = ""
		"league_cup":
			_app("league", "schedule")
			lg.apps["league"]._open("cup")
		"league_day":                     # match day: everything that can be pressed is there
			var s6 := _season(5)
			_hub(s6)
			while Calendar.day(s6) < Calendar.MATCH_DAY:
				Calendar.run_day(s6)
			Story.auto_resolve(s6)
			_app("league", "schedule")
		"league_team":
			_app("league", "schedule")
			lg.apps["league"]._open("t:sky")
		"club": _app("team", "home")
		"club_player":
			_app("team", "p:fish")
		"bill", "sheet": _app("finance", k)
		"cal_month", "cal_team", "cal_plan":
			_app("cal", "calendar")
			var ca = lg.apps["cal"]
			ca.mode = "month" if k == "cal_month" else "week"
			ca.tab = "team" if k == "cal_team" else "day"
			if k == "cal_plan":
				ca.Desk.add_plan(s5, 2, "meal")
				ca.day = 2
			ca.redraw()
			ca.mode = "week"
		"notes_list":
			_app("notes", "notes")
			lg.apps["notes"].mode = "list"
			lg.apps["notes"].redraw()
			lg.apps["notes"].mode = "board"
		"note": 
			_app("notes", "notes")
			lg.apps["notes"]._go_to("notes", str(lg.apps["notes"].all_notes()[0]["id"]))
		"person":
			_app("notes", "people")
			lg.apps["notes"]._go_to("people", "fish")
		"multi":
			_app("web", "news")
			lg._open_app("chat")
			lg._open_app("cal")
			for q in [["web", Rect2(20, 10, 900, 520)], ["cal", Rect2(330, 120, 900, 530)], ["chat", Rect2(200, 60, 800, 500)]]:
				lg.shell.wins[q[0]].put(q[1])
				lg.draw_app(q[0])
			lg.shell.front("chat")
		"small":
			_app(OS.get_environment("SMALL") if OS.get_environment("SMALL") != "" else "web", "")
			var sw = lg.shell.wins[lg.pc_app]
			sw.put(Rect2(100, 60, 10, 10))
			lg.draw_app(lg.pc_app)
		"start", "notif":
			_app("web", "news")
			lg.shell.notify("league", "星火 2:0 胜 北极星", "次级联赛 · 第 3 周")
			lg.shell._toggle(lg.shell.start_menu if k == "start" else lg.shell.notif_panel)
		"phone_lock":
			Story.auto_resolve(s5)
			Story.offer(s5, "sc_group_chat")
			lg.shell.set_device("room")
			lg.shell.set_device("phone")
			lg.shell.phone_show("lock")
		"phone_chat": _ph("inbox")
		"phone_talk": _ph("inbox", "fish")
		"phone_hot": _ph("hot")
		"phone_topic": _ph("hot", "2")
		"phone_post": _ph("news", str(lg.Desk.forum(s5)[1]["id"]))
		"phone_report": _ph("news", "report")
		"phone_games", "phone_table":
			lg.phone_ui.kind = "" if k == "phone_games" else "table"
			_ph("games")
			lg.phone_ui.kind = "" if k == "phone_games" else "table"
			lg.refresh()
		"phone_news": _ph("news")
		"phone_album": _ph("album")
		"phone_photo": _ph("album", "0")
		"phone_note": _ph("notes", str(lg.apps["notes"].all_notes()[0]["id"]))
		"phone_people": _ph("people")
		"phone_person": _ph("people", "bear")
		"phone_agenda": _ph("agenda")
		"phone_recent":
			_ph("hot")
			_ph("album")
			lg.shell.phone_show("recent")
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
			_ph(k.substr(6))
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
