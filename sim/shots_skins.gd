extends SceneTree
## The same moments in every colour scheme of the new look (ui/kit/skins.gd): a team fight, 战队页, 成长, 单图结算 won and lost.
##   xvfb-run -a -s "-screen 0 1280x720x24" godot --rendering-driver vulkan --audio-driver Dummy --fixed-fps 60 --path . --script res://sim/shots_skins.gd -- out=/tmp/sk skins=night,sky what=fight,team,grow,win,lose at=8.6
## Frames that nobody sees are not drawn (render_loop_enabled), so a run is short even without a graphics card.
const St := preload("res://toy/stage.gd")
const Skins := preload("res://ui/kit/skins.gd")
const Season = preload("res://game/league/season.gd")
const Growth = preload("res://game/league/growth.gd")
const Story = preload("res://game/story/story.gd")
const Calendar = preload("res://game/league/calendar.gd")
var o := {"out": "/tmp/sk", "skins": "", "what": "fight,team,win", "at": "8.6", "seed": "7", "old": "0", "round": "1", "map": "core_pillars", "a": "aegis,blade,lumen", "b": "blade,aegis,lumen"}
var main: Node
var lg
var plan := []
var s5: Dictionary = {}
var n := 0

func _initialize() -> void:
	seed(5)
	for a in OS.get_cmdline_user_args():
		var kv := a.split("=")
		o[kv[0]] = kv[1]
	GameSettings.path = "user://settings_skins.cfg"
	GameSettings.load_all()
	GameSettings.fine_art = o["old"] == "0"
	DirAccess.make_dir_recursive_absolute(o["out"])
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	St.tap(root)
	_run()

func _wait(frames: int, seen := 0) -> void:
	RenderingServer.render_loop_enabled = seen >= frames
	for i in frames:
		if frames - i <= seen:
			RenderingServer.render_loop_enabled = true
		await process_frame

func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	St.grab(root).save_png("%s/%s.png" % [o["out"], name])
	print("shot ", name)

func _run() -> void:
	await _wait(6)
	lg = main.lg
	if main.gmp != null:
		main.gmp.visible = false
	var skins: Array = Array(str(o["skins"]).split(",")) if o["skins"] != "" else Skins.ORDER
	for w in str(o["what"]).split(","):
		for i in skins.size():
			Skins.use(skins[i], self)
			match w:
				"fight":
					if i == 0:
						await _fight()
					await _wait(3, 3)
				"team", "grow", "rune":
					_club()
					if lg.pg.fine_team != null:
						lg.pg.fine_team.tab = {"team": "attr", "grow": "grow", "rune": "rune"}[w]
						lg.pg.fine_team.seen = false
					lg._open_app("team")
					lg._set_tab("teams")
					if lg.pg.fine_team != null:
						lg.pg.fine_team.pick("hero_pc")
					await _wait(150, 4)
				"win", "lose":
					_club()
					if lg.cur == null or lg.cur.is_empty() or (lg.cur["maps"] as Array).is_empty():
						_series()
					preload("res://ui/fine/result.gd").demo(lg.cur["maps"][0], lg.human_side, w == "win")
					lg.bc._clear()
					lg.bc._show_map_result(lg.cur, 0)
					await _wait(170, 40)
				_:
					_club()
					if w == "room":
						lg.shell.set_device("room")
					else:
						lg._open_app({"calendar": "cal", "market": "market", "schedule": "league", "table": "league", "base": "team", "finance": "finance", "news": "web", "people": "notes"}[w])
						lg._set_tab(w)
					await _wait(60, 4)
			await _shot("%s_%s" % [w, skins[i]])
	quit()

func _fight() -> void:
	var gm = main.gm
	gm._start_rounds(Array(o["a"].split(",")), Array(o["b"].split(",")), 1, int(o["seed"]), {"map": o["map"], "player_slot": 1, "orders": false})
	gm.set_autopilot(true)
	main.hd.toast_box.visible = false
	await _wait(3)
	while gm.rounds.phase != "live" or gm.rounds.round_n < int(o["round"]) or gm.rounds.phase_t < float(o["at"]) - 1.2:
		gm.step(gm.DT)
	main.vw.cam.position = gm.player.position
	await _wait(66, 20)
	for c in main.hd.banner_box.get_children():
		c.queue_free()
	await _wait(6, 6)
	main.set_process(false)

func _club() -> void:
	main.set_process(true)
	if s5.is_empty():
		s5 = Season.create(77, {"pick": "mute", "prologue": false})
		Story.auto_resolve(s5)
		for _k in 4:
			Season.quick_rest(s5, false)
			Season.advance(s5)
		Story.auto_resolve(s5)
		Growth.settle(s5)
		for r in ["fatal", "swift", "swift", "ward"]:
			Growth.add_rune(s5["world"], r)
		Growth.upgrade(s5, "gym")
		main.gm.state = 0
		main.hd.hud.visible = false
	if lg.season != s5 or main.mnu.menu_root.visible:
		lg.season = s5
		lg.prologue_stage = 0
		lg.view = "hub"
		main.mnu.menu_root.visible = false
		lg._enter()
		if lg._reward != null and is_instance_valid(lg._reward):
			lg._reward.queue_free()
			lg._reward = null
		if lg.shell.playing():
			lg.shell._close()
	lg.shell.close_popups()

func _series() -> void:
	while Calendar.day(s5) < Calendar.MATCH_DAY:
		Calendar.run_day(s5)
	lg._open_series(Season.human_series(s5))
	var Draft = load("res://game/league/draft.gd")
	while Draft.veto_action(lg.cur["veto"]) != "done":
		Draft.veto_apply(lg.cur["veto"], str(Draft.veto_left(lg.cur["veto"])[0]))
	lg.refresh()
	lg._start_map_draft()
	lg._step_timer.stop()
	for _q in 40:
		if Draft.done(lg.cur["draft"]):
			break
		lg._ai_step()
		lg._step_timer.stop()
	lg._quick_map()
	lg._step_timer.stop()
