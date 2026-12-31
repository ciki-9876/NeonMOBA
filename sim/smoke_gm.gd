extends SceneTree
## GM 测试台 (ui/gm_panel.gd): presses every button of every tab, starts every match / act / scene / career it offers, and
## checks that the player's own save and memory archive are byte for byte the same afterwards. The script errors are what
## sim/run_all.sh looks for.
##   godot --headless --fixed-fps 60 --script res://sim/smoke_gm.gd      (all scenes: -- --all)
const C = preload("res://game/consts.gd")
const Save = preload("res://game/save.gd")
const Meta = preload("res://game/league/meta.gd")
const Season = preload("res://game/league/season.gd")
const Story = preload("res://game/story/story.gd")
const Checks = preload("res://game/gm_checks.gd")

var main: Node
var f := 0
var fails := 0
var plan: Array = []
var hash0 := []
var g
var real_id := ""

func check(name: String, ok: bool, detail := "") -> void:
	if not ok:
		fails += 1
	print("%s %s%s" % ["ok  " if ok else "FAIL", name, ("  (" + detail + ")") if detail != "" else ""])

func files() -> Array:
	return ["user://league_auto.sav", "user://league_1.sav", "user://meta.sav"].map(func(p): return FileAccess.get_md5(p) if FileAccess.file_exists(p) else "-")

func _initialize() -> void:
	GameSettings.path = "user://settings_gm.cfg"
	var s: Dictionary = Season.create(4242, {"pick": "mute", "career_id": "mine"})
	Story.auto_resolve(s)
	real_id = "mine"
	Save.save_season(s)
	Save.save_season(s, "1")
	Meta.save_archive(Meta.empty())
	hash0 = files()
	main = load("res://main.tscn").instantiate()
	root.add_child(main)

func press(text: String) -> bool:
	for b in g.body.find_children("*", "Button", true, false):
		if (b as Button).text.begins_with(text) and not (b as Button).disabled:
			(b as Button).pressed.emit()
			return true
	check("button 「%s」 on tab %s" % [text, g.tab], false)
	return false

func step(sec: float) -> void:
	for i in int(sec * 60.0):
		if main.gm.state == C.S.PLAY:
			main.gm.paused = false
			main.gm.step(main.gm.DT)

func playing() -> bool:
	return main.gm.state == C.S.PLAY

func build_plan() -> void:
	plan.append(func() -> void:
		check("the button is there", g != null and g.btn.visible)
		for t in g.TABS:
			g.open(str(t[0]))
			check("tab %s has content" % t[1], g.body.get_child_count() > 0)
			check("tab %s fits into the drawer" % t[1], g.body.get_combined_minimum_size().x <= g.W - 24.0, str(g.body.get_combined_minimum_size().x))
		g.close())
	# 待测: every item says since when it is there, the newest first
	var days: Array = Checks.LIST.map(func(it): return str(it.get("date", "")))
	var sorted_days := days.duplicate()
	sorted_days.sort()
	sorted_days.reverse()
	check("every check has its date, newest first", days == sorted_days and days.all(func(x): return x.length() == 10 and x.begins_with("20")))
	# 待测: every jump
	for it in Checks.LIST:
		if not str(it["go"]).begins_with("career_end"):
			plan.append(func() -> void:
				g._go(str(it["go"]))
				step(1.0))
	plan.append(func() -> void:
		g.open("check")
		g._mark("cart", "bad")
		check("a mark is kept", str(Checks.load_marks()["cart"]["mark"]) == "bad" and Checks.report(g.marks).contains("推车 · 长街（2026-12-24）：有问题"))
		g._mark("cart", "bad")
		g.close())
	# 对战 + 局内
	for o in [{"score": 1, "gear": 1}, {"map": 4, "mode": 2}, {"hands": 1, "me": 3}, {"score": 2, "mode": 1}]:
		plan.append(func() -> void:
			g._start_match(o)
			check("match %s started" % str(o), playing() and not g.drawer.visible)
			if o.get("gear", 0) == 1:
				check("full gear", main.gm.heroes.all(func(h): return h.inv.size() >= 4), str(main.gm.heroes.map(func(h): return h.inv.size())))
			if o.has("score"):
				check("score set", main.gm.rounds.score == [[0, 0], [3, 3], [0, 2]][o["score"]])
			step(3.0))
	# 回合重来: lose a round, say yes, the memory is on the screen, the ghosts are in the fight
	plan.append(func() -> void:
		g._start_match({"map": 0, "rewind": 1})
		while main.gm.rounds.phase != "live":
			step(0.1)
		step(6.0)
		main.gm.rounds.end_round(1, "test"))
	plan.append(func() -> void:
		check("rewind: the question is on the screen", main.rwu.ask.visible)
		var ev := InputEventKey.new()
		ev.physical_keycode = KEY_T
		ev.pressed = true
		main.rwu._input(ev))
	plan.append(func() -> void:
		check("rewind: the memory is on the screen", main.rwu.mem.visible and main.gm.rounds.phase == "buy" and main.gm.rounds.score == [0, 0])
		main.gm.rounds.ready_now = true
		step(4.0)
		check("rewind: they come the same way", main.gm.rewind.holding() > 0 and not main.vw.memory_paths().is_empty()))
	plan.append(func() -> void:
		check("rewind: the strip is on the screen", main.rwu.strip.visible and not main.rwu.mem.visible)
		main.gm.rounds.end_round(1, "test"))
	plan.append(func() -> void:
		check("rewind: only once", not main.rwu.ask.visible))
	plan.append(func() -> void:
		g._start_match({"map": 4})
		g.open()
		check("in a match the drawer opens on 局内 and pauses", g.tab == "live" and main.gm.paused)
		press("马上开战")
		check("closing goes on", not main.gm.paused)
		step(1.0)
		check("live", main.gm.rounds.phase == "live")
		for t in ["无敌", "技能无冷却", "+3000", "全员成装", "AI 托管", "AI 托管", "对手停手", "2.0 倍速", "买活次数补满"]:
			g.open()
			press(t)
		check("speed", is_equal_approx(Engine.time_scale, 2.0))
		check("the foes stand still", g.frozen.size() == 3)
		g._freeze()
		Engine.time_scale = 1.0
		for t in ["我方快完成", "对手快完成", "回到开头", "跳到决战时间", "一名队友倒下", "我倒下", "全部复活", "一名对手倒下"]:
			g.open()
			press(t)
		var n: int = main.gm.rounds.round_n
		g.open()
		press("本回合我方赢")
		check("the round is ours", int(main.gm.rounds.history.back()["winner"]) == 0)
		step(4.0)
		check("next round", main.gm.rounds.round_n == n + 1)
		main.gm.rounds.ready_now = true
		step(3.0)
		g.open()
		press("对手只剩一人")
		g.open()
		press("本图对手赢")
		step(4.0)
		check("the map is over", main.gm.state == C.S.END and main.gm.winner == 1))
	# 剧情
	for i in range(-1, g.ACTS.size()):
		plan.append(func() -> void:
			g._tutorial(i)
			step(0.5)
			check("act %d runs" % i, main.lg.tut.running))
	var groups: Array = g._scene_groups()
	var all: bool = OS.get_cmdline_user_args().has("--all")
	for gr in groups:
		var ids: Array = gr[1]
		plan.append(func() -> void:
			var bad := []
			for k in ids.size():
				if not all and k % 6 != 0:
					continue
				if str(gr[0]) == "周末事件": g._weekend(str(ids[k]))
				else: g._scene(str(ids[k]))
				if not main.lg.shell.playing():
					bad.append(ids[k])
			check("scenes of %s play" % gr[0], bad.is_empty(), str(bad)))
	# 赛事
	for st in g.STEPS:
		plan.append(func() -> void:
			g._series_at(str(st[0]))
			var ok: bool = playing() if str(st[0]) in ["play", "watch"] else main.lg.view == "series"
			check("series screen %s" % st[1], ok)
			step(1.0))
	# 生涯
	for c in g.CAREERS:
		plan.append(func() -> void:
			g._career(str(c[0]))
			var s: Dictionary = main.lg.season
			var want: Dictionary = {"city": "city", "playoffs": "playoffs", "champion": "done", "window": "done", "worlds": "worlds", "end": "done"}
			check("career %s" % c[1], str(s["phase"]) == str(want.get(c[0], "regular")) and Save.sandbox, "S%d %s" % [int(s["no"]), s["phase"]])
			if str(c[0]) == "worlds":
				check("we are in the draw", not Season.human_series(s).is_empty())
			if str(c[0]) == "s1w4":
				check("week 4", int(s["week"]) == 3, str(s["week"]))
				for t in ["过一天", "到比赛日", "过一周", "资金 +10000", "基地全部", "每种符文", "能力全部设为 12", "英雄熟练度", "成长方向", "疲劳", "前世记忆 +300", "三选一奖励", "到赛季末", "进入下一赛季"]:
					g.open("career")
					press(t)
				check("season 2", int(main.lg.season["no"]) == 2))
	plan.append(func() -> void:
		for t in ["对战画面", "屏幕震动", "屏幕震动", "命中顿帧", "命中顿帧", "attack", "对战画面"]:
			g.open("view")
			press(t)
		g.close()
		check("the own files did not change", files() == hash0, "%s / %s" % [files(), hash0])
		g._reset_stage()
		main.mnu._show_menu())
	plan.append(func() -> void:
		check("the main menu ends the sandbox", not Save.sandbox and Meta.path == "user://meta.sav")
		main.lg.open_continue()
		check("continue: the own career", str(main.lg.season["career"]["id"]) == real_id)
		g.open("career")
		check("the own career cannot be changed", g._own_career())
		press("复制到测试环境")
		check("the copy runs in the sandbox", Save.sandbox and str(main.lg.season["career"]["id"]) == real_id)
		press("资金 +100000")
		g.close()
		g._reset_stage()
		main.mnu._show_menu())
	plan.append(func() -> void:
		var s := Save.load_season()
		check("the own save is still the old one", int(s["world"]["club"]["money"]) < 90000 and str(s["career"]["id"]) == real_id))

func _process(_d: float) -> bool:
	f += 1
	if f < 5:
		return false
	if f == 5:
		g = main.gmp
		build_plan()
		return false
	if f % 3 != 0:
		return false
	if plan.is_empty():
		print("RESULT %s (%d failed)" % ["OK" if fails == 0 else "FAILED", fails])
		quit(1 if fails > 0 else 0)
		return true
	(plan.pop_front() as Callable).call()
	return false
