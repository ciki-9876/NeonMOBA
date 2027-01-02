extends SceneTree
## Exercise the actual GM menu, not a second match launcher.
const C = preload("res://game/consts.gd")
const Save = preload("res://game/save.gd")
const Base = preload("res://team_ai.gd")
const MAPS := ["zone_yard","charge_works","twin_rails","twin_towers","crate_docks"]
var app
var g
var p
var lab
var fails := 0
var count := 0

func _initialize() -> void:
	GameSettings.path = "user://gm_compare_test.cfg"
	app = load("res://main.tscn").instantiate()
	root.add_child(app)
	run.call_deferred()

func check(ok: bool, msg: String) -> void:
	count += 1
	if not ok:
		print("FAIL ", msg)
		fails += 1

func press(title: String) -> void:
	for b in p.body.find_children("*", "Button", true, false):
		if not b.disabled and b.text.begins_with(title):
			b.pressed.emit()
			return
	check(false, "missing "+title)

func key(code: Key) -> void:
	var ev := InputEventKey.new()
	ev.physical_keycode = code
	ev.keycode = code
	ev.pressed = true
	root.push_input(ev, true)

func saves() -> Array:
	var files := ["league_auto.sav","league_1.sav","meta.sav","gm_checks.cfg"]
	return files.map(func(f):
		var path: String = "user://"+f
		return FileAccess.get_sha256(path) if FileAccess.file_exists(path) else "-")

func menu() -> void:
	p.btn.pressed.emit()
	check(p.drawer.visible and p.tab == "r7_compare", "resume panel")
	check(p.body.get_combined_minimum_size().x <= p.W - 24, "drawer fits")

func live(seconds := 4) -> void:
	for i in 1800:
		g.step(g.DT)
		if g.rounds.phase == "live" and g.rounds.phase_t >= seconds:
			break
	check(g.rounds.phase == "live", "entered live")
	lab._update(true)
	check(lab.model.actions.size() == 3, "three command rows")

func frame() -> Array:
	return [g.rng.state, g._tick, g.rounds.score.duplicate(), g.heroes.map(func(h):
		return [h.hid, h.position, h.hp, h.ai.mode if h.ai != null else "manual"])]

func verify_side(side: int, version: int) -> void:
	check(g.brains[1-side].get_script() == Base, "reference keeps legacy controller")
	var expected = Base
	if version == 1:
		expected = lab.model.Sixth.Captain if g.map_id in ["zone_yard","charge_works"] else lab.model.Sixth.Fifth.Captain
	elif version == 2:
		expected = lab.model.Seventh.ChargeCaptain if g.map_id == "charge_works" else lab.model.Seventh.Captain
	check(g.brains[side].get_script() == expected, "controller %d, side %d" % [version,side])

func run() -> void:
	await process_frame
	await process_frame
	app.set_process(false) # deterministic match clock, still use real input and UI
	g = app.gm
	p = app.gmp
	var before := saves()
	check(not Save.sandbox and p.comparison == null, "no default opt-in")
	g._start_rounds(["aegis","falcon","echo"],["rail","cinderline","banner"],1,68700000,
		{"map":"zone_yard","human":false})
	check(g.brains[0].get_script() == Base and g.brains[1].get_script() == Base, "plain baseline")
	for i in 1800:
		g.step(g.DT)
		if g.rounds.phase == "live" and g.rounds.phase_t >= 4:
			break
	var baseline := frame()
	p.open("check")
	press("去测")
	lab = p.comparison
	check(not lab.allowed() and frame() == baseline, "do not replace a running game")
	p.close()
	g.rounds.obj.r = null
	app.mnu._show_menu()
	await process_frame
	p.btn.pressed.emit()
	p._set_tab("check")
	press("去测")
	check(lab.allowed(), "entry enabled only from menu")
	var opts = lab.model
	for i in 5:
		press(["据点","充能","推车","推塔","空投"][i])
		for j in 3:
			press("第 %d 组"%(j+1))
			check(opts.lineup().size() == 6 and opts.heroes(0).size() == 3 and opts.heroes(3).size() == 3, "legal fixture")
		press("第 1 组")
		for v in 3:
			press(["原版","R6","R7"][v])
			check(g.map_id == MAPS[i] and g.seed_used == 68700000+1000*i, "map and replay seed")
			check(g.autopilot and not g.paused and not p.drawer.visible, "real watch")
			verify_side(0, v)
			check(g.heroes.map(func(h): return h.hid) == opts.lineup(), "same teams")
			live()
			if not i and not v:
				check(frame() == baseline, "legacy trajectory exactly matches the normal launcher")
			if v == 2:
				var ref := frame()
				menu()
				press("R7")
				live()
				check(frame() == ref, "R7 replay deterministic")
			menu()
			await process_frame
		press("换边")
		press("R7")
		verify_side(1, 2)
		check(g.team_heroes(1).map(func(h):return h.hid) == opts.lineup().slice(0,3), "swap preserves roster")
		live()
		menu()
		press("换边")
		press("我测队友")
		press(opts.heroes(0)[i%3])
		for mode in ["我测队友","我测对手"]:
			press(mode)
			for v in 3:
				press(["原版","R6","R7"][v])
				var human = g.player
				verify_side(int(mode == "我测对手"), v)
				check(human.hid == opts.lineup()[i%3] and human.is_player and not g.autopilot and human.ai == null, "manual slot")
				key(KEY_F6)
				check(not g.autopilot and human.ai == null, "no takeover")
				human.ctl_move = Vector2.RIGHT
				live(7 if v > 0 else 1)
				check(human.ctl_move == Vector2.RIGHT and app.inp.selected == human, "human input survives")
				var text: String = lab.rows.text
				for h in g.team_heroes(1):
					check(not text.contains(h.def.name), "do not show enemy actions")
				menu()
				await process_frame
		press("观战")
		print("MAP OK ",MAPS[i])
	press("盲测新局")
	var mask: Array = opts.order.duplicate()
	var sorted := mask.duplicate()
	sorted.sort()
	check(sorted == [0,1,2], "one clip per version")
	for i in 3:
		menu()
		press(["甲","乙","丙"][i])
		live()
		check(not lab.caption.text.contains("R7") and not lab.caption.text.contains("R6") and not lab.caption.text.contains("原版") and not lab.rows.text.contains("/"), "blind fields")
		check(mask == opts.order, "fixed mask")
		verify_side(0, mask[i])
	menu()
	var snapshot := frame()
	press("揭晓")
	check(snapshot == frame() and lab.caption.text.contains(opts.NAMES[mask[2]]), "reveal without stepping")
	press("继续本局")
	g.winner = 0
	g._end(true)
	g.dead_timer = 1.0
	key(KEY_R)
	check(g.state == C.S.PLAY and g.seed_used == 68704000 and lab.current.index == 2, "keyboard replay after end")
	verify_side(0, mask[2])
	Engine.time_scale = 2.0
	menu()
	press("退出对照")
	check(not lab.active() and not lab.visible and g.state == C.S.MENU and Engine.time_scale == 1.0, "restore on exit")
	p.btn.pressed.emit()
	press("去测")
	press("R7")
	key(KEY_ESCAPE)
	key(KEY_Q)
	check(g.state == C.S.MENU and not lab.active() and not g.paused, "pause exit")
	p.btn.pressed.emit()
	press("去测")
	press("R7")
	menu()
	p._set_tab("match")
	p._start_match({"map": p.ALL_MAPS.find("twin_rails")})
	check(not lab.active() and not lab.visible, "other GM launches release the session")
	check(g.brains[0].get_script() == Base and g.brains[1].get_script() == Base and g.player.is_player and not g.autopilot, "ordinary game unchanged")
	check(not Save.sandbox and saves() == before, "save and test marks unchanged")
	g.rounds.obj.r = null
	app.mnu._show_menu()
	await process_frame
	print("RESULT %s checks=%d failures=%d" % ["OK" if not fails else "FAIL",count,fails])
	quit(1 if fails else 0)
