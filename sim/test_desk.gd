extends SceneTree
## 电脑和手机里自己发起的小事（game/league/desk.gd）和每个软件、每一页都能排出来。
## godot --headless --path . --script res://sim/test_desk.gd
const Season = preload("res://game/league/season.gd")
const Story = preload("res://game/story/story.gd")
const Desk = preload("res://game/league/desk.gd")
const World = preload("res://game/league/world.gd")
const Finance = preload("res://game/league/finance.gd")
const Calendar = preload("res://game/league/calendar.gd")
const Schema = preload("res://game/league/save_schema.gd")
var main
var f := 0
var fails := 0

func check(n: String, ok: bool, d := "") -> void:
	if not ok:
		fails += 1
	print("%s %s%s" % ["ok  " if ok else "FAIL", n, ("  (" + d + ")") if d != "" else ""])

func _initialize() -> void:
	load("res://game/save.gd").delete()
	main = load("res://main.tscn").instantiate()
	root.add_child(main)

func _season(weeks: int) -> Dictionary:
	var s: Dictionary = Season.create(77, {"pick": "mute"})
	Story.auto_resolve(s)
	for _k in weeks:
		Season.quick_rest(s, false)
		Season.advance(s)
	Story.auto_resolve(s)
	return s

func _rules() -> void:
	var s := _season(2)
	var sat: float = s["world"]["players"]["fish"]["sat"]
	check("two talks a day", Desk.talks_left(s) == 2 and Desk.openers(s, "fish").size() == 3)
	check("asking how he is", Desk.talk(s, "fish", "care", "你好") != "" and is_equal_approx(float(s["world"]["players"]["fish"]["sat"]), minf(100.0, sat + 2.0)))
	check("the same man once a day", Desk.talk(s, "fish", "joke", "你好") == "" and Desk.talk_block(s, "fish") != "")
	var r0: float = World.rel(s["world"], "hero_pc", "bear")
	Desk.talk(s, "bear", "game", "你好")
	check("talking about the match brings us closer", is_equal_approx(World.rel(s["world"], "hero_pc", "bear"), minf(100.0, r0 + 1.5)))
	check("then the day is full", Desk.talk_block(s, "mute") != "" and Desk.chat(s, "bear").size() == 2)
	Calendar.run_day(s)
	check("a new day, two more", Desk.talks_left(s) == 2)
	# plans
	check("not on a day that is over", Desk.add_plan(s, 0, "meal") != "")
	check("one in the evening", Desk.add_plan(s, 2, "meal") == "" and Desk.add_plan(s, 2, "walk") != "")
	check("moved to another day", Desk.move_plan(s, 2, 3) == "" and Desk.plan_on(s, 3) == "meal" and Desk.plan_on(s, 2) == "")
	check("two a week at most", Desk.add_plan(s, 4, "walk") == "" and Desk.add_plan(s, 2, "recap") != "")
	Calendar.run_day(s)
	Calendar.run_day(s)
	var m: int = Finance.money(s["world"])
	Calendar.run_day(s)
	check("the dinner is paid when the day is over", Finance.money(s["world"]) == m - 200 and str(Calendar.ensure(s)["log"][-1]["text"]).contains("一起吃饭"), str(Calendar.ensure(s)["log"][-1]["text"]))
	# the live room
	check("on air once a week", Desk.stream_block(s) == "" and Desk.questions(s).size() == 3)
	m = Finance.money(s["world"])
	var e := Desk.end_stream(s, 6)
	check("the evening pays", int(e["tips"]) > 0 and Finance.money(s["world"]) == m + int(e["tips"]) and Desk.stream_block(s) != "")
	check("the hot list and the album", Desk.hot(s).size() > 5 and Desk.album(s).size() > 0 and Desk.comments("x").size() >= 3)
	check("the save knows all of it", Schema.check(s).is_empty(), str(Schema.check(s).slice(0, 3)))

## every page of every app at its own size, at the smallest and maximised: something is there and nothing is wider than the window
func _pages(s: Dictionary, name: String) -> void:
	var lg = main.lg
	lg.season = s
	lg.view = "hub"
	lg.prologue_stage = 0
	main.mnu.menu_root.visible = false
	lg._enter()
	if lg.shell.playing():
		lg.shell._close()
	Story.auto_resolve(s)
	lg.shell.set_device("pc")
	var todo := {"chat": ["chat"], "cal": ["calendar"], "league": ["schedule"], "team": ["home", "teams", "base", "rivals", "p:fish"], "market": ["pick", "free", "clubs", "mine", "rumour"], "hire": ["hire"],
		"finance": ["home", "bill", "sheet", "loan"], "web": ["home", "rank", "top", "results", "p:king", "t:sky"], "notes": ["notes", "people"], "live": ["live"]}
	for id in todo:
		lg._open_app(id)
		var win = lg.shell.wins[id]
		for pg in todo[id]:
			match id:
				"web": lg.apps[id].view = pg
				"market": lg.pg.market_view = pg
				_: lg.apps[id].page = pg
			for big in 3:
				if big == 2:
					win.toggle_max()
				elif big == 0:
					win.put(Rect2(0, 0, 10, 10))
				else:
					win.put(Rect2(40, 20, lg.apps[id].SIZE.x, lg.apps[id].SIZE.y))
				lg.draw_app(id)
				var page: Control = win.frame["page"]
				var need: float = page.get_combined_minimum_size().x
				check("%s %s/%s at %d" % [name, id, pg, int(win.size.x)], page.get_child_count() > 0 and need <= win.size.x + 0.5, "needs %d" % int(need))
				if big == 2:
					win.toggle_max()
		lg._close_app(id)
	lg.shell.set_device("phone")
	for t in lg.PHONE_TABS:
		lg._open_phone(str(t[0]))
		var pp: Control = lg.shell.phone["page"]
		check("%s phone/%s" % [name, t[0]], pp.get_child_count() > 0 and pp.get_combined_minimum_size().x <= 368.5, "needs %d" % int(pp.get_combined_minimum_size().x))
	lg.shell.set_device("room")

func _process(_d: float) -> bool:
	f += 1
	if f == 4:
		_rules()
	elif f == 6:
		_pages(Season.create(77, {"pick": "mute", "prologue": true}), "城市赛")
	elif f == 8:
		_pages(_season(4), "第 5 周")
	elif f == 10:
		var s := _season(2)
		Season.quick_to_end(s)
		_pages(s, "赛季结束")
	elif f == 14:
		print("RESULT %s" % ("OK" if fails == 0 else "FAIL %d" % fails))
		quit(1 if fails > 0 else 0)
	return false
