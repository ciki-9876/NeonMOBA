extends SceneTree
## UI smoke test for the league (stages 2–3, M1/M2): menu [3] -> new career (pick the 4th player) -> hub tabs ->
## my series: map veto, lineup (4 选 3), hero draft (human choices made by this script), one map watched as a real match
## with a substitution in the first buy phase, one map skipped, watch / skip other series, messages, next week,
## simulate to the end of the season, next season. M3: the room / PC / phone shell, story scenes played through the
## scene player, the market (sell, sign, coach) and finance pages. Any SCRIPT ERROR is a bug.
## godot --headless --fixed-fps 60 --script res://sim/smoke_league.gd
const C = preload("res://game/consts.gd")
const Draft = preload("res://game/league/draft.gd")
const Series = preload("res://game/league/series.gd")
const Season = preload("res://game/league/season.gd")
var main: Node
var f := 0
var phase := "start"
var wait := 0
var subbed := false
var skipped := false

func _initialize() -> void:
	load("res://game/save.gd").delete()     # start from a fresh season, not from an old autosave
	main = load("res://main.tscn").instantiate()
	root.add_child(main)

func key(k: Key) -> void:
	for pressed in [true, false]:
		var ev := InputEventKey.new()
		ev.keycode = k
		ev.physical_keycode = k
		ev.pressed = pressed
		Input.parse_input_event(ev)

## click through the scene on screen (first available choice)
func drive_scene(lg) -> void:
	var guard := 0
	while lg.shell.playing() and guard < 60:
		guard += 1
		if lg.shell._phase == "choices":
			for i in (lg.shell._desc["choices"] as Array).size():
				if bool(lg.shell._desc["avail"][i]):
					lg.shell._choose(i)
					break
		elif lg.shell._bi >= lg.shell._beats.size() and lg.shell._phase == "reply":
			lg.shell._close()
		else:
			lg.shell._next()

func resolve_all(lg) -> void:
	var Story = load("res://game/story/story.gd")
	for it in Story.pending(lg.season).duplicate():
		lg._choose_event(int(it["uid"]), 0)
		drive_scene(lg)

func note(t: String) -> void:
	print("f%d [%s] %s" % [f, phase, t])

func _process(_d: float) -> bool:
	f += 1
	var lg = main.lg
	if wait > 0:
		wait -= 1
		return false
	match phase:
		"start":
			if f == 5:
				main.mnu.open_league()
			elif f == 8:
				# a new career starts with the tutorial prompt ("前世 · 开端"): take "skip", play the two rebirth lines up to the pick page
				var guard := 0
				while lg.view != "pick" and guard < 40:
					guard += 1
					if lg.shell.playing():
						var gb := 0
						while lg.shell._phase == "beats" and gb < 20:
							gb += 1
							lg.shell._next()
						if lg.shell._phase == "choices":
							lg.shell._choose(1)
						else:
							lg.shell._next()
					else:
						break
				note("view %s, options %s" % [lg.view, str(load("res://game/league/world.gd").pick_options(lg.pick_world))])
				lg._choose_pick(str(load("res://game/league/world.gd").pick_options(lg.pick_world)[0]))
			elif f == 10:
				note("prologue: stage %d, scene playing %s (%s)" % [lg.prologue_stage, lg.shell.playing(), str(lg.shell._desc.get("title", ""))])
				# choose "skip the tutorial game" (the real game is covered by the headless test), then the two curtain scenes
				var seen := []
				var gp := 0
				while lg.prologue_stage != 0 and gp < 12:
					gp += 1
					if lg.shell.playing():
						seen.append(str(lg.shell._desc.get("title", "")))
						var gq := 0
						while lg.shell._phase == "beats" and gq < 20:
							gq += 1
							lg.shell._next()
						if lg.shell._phase == "choices":
							lg.shell._choose(1)
						drive_scene(lg)
					else:
						break
				note("prologue scenes %s, stage now %d, phase %s" % [str(seen), lg.prologue_stage, str(lg.season["phase"])])
				note("room: device %s, scene playing %s (%s)" % [lg.shell.device, lg.shell.playing(), str(lg.shell._desc.get("title", ""))])
				drive_scene(lg)
				note("scene done, stage of hero_pc: %s" % load("res://game/story/scenes.gd").stage_of(lg.season, "hero_pc"))
				lg.shell.set_device("phone")
				for t in ["inbox", "notes", "news", "people"]:
					lg._set_tab(t)
				note("phone ok: %s, pending %d" % [lg.title.text, load("res://game/story/story.gd").pending(lg.season).size()])
				resolve_all(lg)
				lg.shell.set_device("pc")
				note("desktop: window %s" % lg.shell.pc["win"].visible)
				for a in lg.PC_APPS:
					lg._open_app(str(a[0]))
					for pg in a[2]:
						lg._set_tab(str(pg[0]))
				lg._close_app()
				note("apps ok, window %s" % lg.shell.pc["win"].visible)
				var Cal = load("res://game/league/calendar.gd")
				lg._open_app("cal")
				lg._set_day_act(4, 1)                   # Tuesday: team building
				lg._toggle_off(str(lg.season["world"]["players"].keys()[0]) if false else str(load("res://game/league/world.gd").team(lg.season["world"], "spark")["players"][1]), 2)
				var money0: int = load("res://game/league/finance.gd").money(lg.season["world"])
				lg._advance_cal()
				note("advance -> %s, day %d, msg %s" % [Cal.today_text(lg.season), Cal.day(lg.season), lg.cal_msg])
				resolve_all(lg)
				var g := 0
				while Cal.day(lg.season) < Cal.MATCH_DAY and g < 10:
					g += 1
					lg._advance_cal()
					resolve_all(lg)
				note("match day: %s, log %d lines, money %d -> %d" % [Cal.today_text(lg.season), (Cal.ensure(lg.season)["log"] as Array).size(), money0, load("res://game/league/finance.gd").money(lg.season["world"])])
				var tm = lg.season["world"]["teams"][0]
				load("res://game/league/training.gd").set_plan(lg.season, str(tm["players"][0]), "attr:reaction")
				lg._open_series(Season.human_series(lg.season))
				note("trained: %s" % str(load("res://game/league/training.gd").committed(lg.season)))
				phase = "veto"
		"veto":
			var v: Dictionary = lg.cur["veto"]
			if Draft.veto_action(v) == "done":
				note("maps %s" % str(v["maps"]))
				lg._start_map_draft()
				phase = "draft"
			elif Draft.veto_side(v) == lg.human_side:
				lg._human_veto(str(Draft.veto_left(v)[0]))
			else:
				wait = 30
		"draft":
			var d: Dictionary = lg.cur["draft"]
			if Draft.done(d):
				note("picks %s vs %s" % [str(d["picks"][0]), str(d["picks"][1])])
				lg._play_map(false)
				phase = "match"
			elif int(Draft.current(d)[1]) == lg.human_side:
				var cur: Array = Draft.current(d)
				lg._human_draft(str(Draft.available(d, lg.human_side, str(cur[0]))[0]))
			else:
				wait = 30
		"match":
			if not subbed and main.gm.can_substitute() and not (main.gm.bench[0] as Array).is_empty():
				subbed = true
				var ok: bool = main.gm.substitute(0, 1, 0)
				note("substitution %s: slot 1 now %s, bench %s" % [ok, main.gm.team_heroes(0)[1].profile.get("name", "?"), main.gm.bench[0][0].get("name", "?")])
			if main.gm.state == C.S.END:
				wait = 60
				phase = "end"
			elif f % 3000 == 0:
				note("t=%.0f score=%s" % [main.gm.t, str(main.gm.rounds.score)])
		"end":
			key(KEY_ENTER)
			phase = "after"
			wait = 10
		"after":
			note("series %s score %s maps %d" % [lg.cur["id"], str(lg.cur["score"]), (lg.cur["maps"] as Array).size()])
			# next map: draft by AI for both (human picks the first option), then skip it
			if not Series.done(lg.cur):
				lg._start_map_draft()
				phase = "draft2"
			else:
				phase = "hub"
		"watch2":
			note("watching map 2: skip button visible %s (autopilot %s)" % [lg.skip_btn.visible, main.gm.autopilot])
			lg._skip_live_map()
			note("skipped -> score %s, in_match %s" % [str(lg.cur["score"]), lg.in_match])
			if Series.done(lg.cur):
				phase = "hub"
			else:
				lg._start_map_draft()
				phase = "draft2"
		"draft2":
			var d2: Dictionary = lg.cur["draft"]
			if Draft.done(d2) and not skipped:
				skipped = true
				lg._play_map(false)
				phase = "watch2"
				wait = 120
			elif Draft.done(d2):
				lg._quick_map()
				note("quick map -> score %s" % str(lg.cur["score"]))
				if Series.done(lg.cur):
					phase = "hub"
				else:
					lg._start_map_draft()
			elif int(Draft.current(d2)[1]) == lg.human_side:
				var c2: Array = Draft.current(d2)
				lg._human_draft(str(Draft.available(d2, lg.human_side, str(c2[0]))[0]))
			else:
				wait = 20
		"hub":
			lg._back_to_hub()
			# watch-mode series of two AI teams: open it, skip it
			for s in Season.current_series(lg.season):
				if not Series.done(s):
					lg._open_series(s)
					lg._skip_series()
					break
			lg._skip_others()
			var Story = load("res://game/story/story.gd")
			for it in Story.pending(lg.season).duplicate():
				lg._choose_event(int(it["uid"]), 0)
			lg._advance()
			note("week now %d, news %d" % [int(lg.season["week"]), (lg.season["news"] as Array).size()])
			drive_scene(lg)
			# M3-5: the weekend of week 2 through the task bar: the club chat comes by itself, a card is played
			var CalW = load("res://game/league/calendar.gd")
			var WkS = load("res://game/story/weekend.gd")
			lg._back_to_hub()
			var gw := 0
			while gw < 30 and not (lg.shell.playing() and str(lg.shell._desc.get("title", "")) == "星火战队群"):
				gw += 1
				if lg.shell.playing():
					drive_scene(lg)
				elif not load("res://game/story/story.gd").pending(lg.season).is_empty():
					resolve_all(lg)
				elif CalW.day(lg.season) == CalW.MATCH_DAY and not Series.done(Season.human_series(lg.season)):
					lg._quick_my_series()
				else:
					lg._advance_cal()
			note("weekend chat: playing %s, %d cards, week %d day %d" % [lg.shell.playing(), (lg.shell._desc.get("choices", []) as Array).size() - 1, int(lg.season["week"]), CalW.day(lg.season)])
			drive_scene(lg)
			note("weekend picked: %s (state %s), pending %d" % [str(WkS.state(lg.season)["picked"]), str(WkS.state(lg.season)["state"]), load("res://game/story/story.gd").pending(lg.season).size()])
			lg._set_tab("calendar")
			lg._sim_to_end()
			drive_scene(lg)
			for t in ["table", "teams", "stats", "news", "chat", "notes", "people", "market", "finance", "calendar", "schedule"]:
				lg._set_tab(t)
			note("season %s champion %s, money %d, pending %d" % [lg.season["phase"], lg.season["champion"], load("res://game/league/finance.gd").money(lg.season["world"]), load("res://game/story/story.gd").pending(lg.season).size()])
			lg._next_season()
			note("next season blocked by messages: still S%d, tab %s" % [int(lg.season["no"]), lg.tab])
			resolve_all(lg)
			lg._set_tab("market")
			var sell_pid := ""
			for pid in load("res://game/league/world.gd").team(lg.season["world"], "spark")["players"]:
				if str(pid) != "hero_pc":
					sell_pid = str(pid)
			lg._market_do("release", sell_pid)
			note("market: %s" % lg.market_msg)
			var fa: Array = load("res://game/league/market.gd").free_agents(lg.season)
			lg._market_do("offer", str(fa[0]["pid"]))
			note("market: %s" % lg.market_msg)
			lg._market_do("coach", "qin")
			note("market: %s" % lg.market_msg)
			lg._next_season()
			note("D20 transfer week: still S%d (%s), window %s, app %s, rumours %d" % [int(lg.season["no"]), lg.season["phase"], lg.season.has("window"), lg.pc_app, Season.window_plan(lg.season).size()])
			phase = "transfer"
			wait = 4
			return false
		"transfer":
			if OS.get_environment("SHOTS") != "":
				root.get_texture().get_image().save_png("/tmp/tw_market.png")
			resolve_all(lg)
			lg._next_season()
			drive_scene(lg)
			note("next season S%d, phase %s, human league %s" % [int(lg.season["no"]), lg.season["phase"], Season.human_league(lg.season)])
			for t in ["table", "teams", "notes", "schedule", "market", "finance", "calendar"]:
				lg._set_tab(t)
			lg.new_season()
			key(KEY_ESCAPE)
			phase = "done"
			wait = 20
		"done":
			note("state %d (menu=%d)" % [main.gm.state, C.S.MENU])
			return true
	return f > 60 * 60 * 12
