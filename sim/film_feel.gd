extends SceneTree
## A film of how the interface answers (ui/fine/feel.gd): a hand moves over the club pages and clicks, a map result, a fight.
##   xvfb-run -a -s "-screen 0 1280x720x24" godot --rendering-driver vulkan --audio-driver Dummy --path . --write-movie /tmp/x.avi --fixed-fps 30 --script res://sim/film_feel.gd -- what=club|win|fight
const Season = preload("res://game/league/season.gd")
const Growth = preload("res://game/league/growth.gd")
const Story = preload("res://game/story/story.gd")
const Calendar = preload("res://game/league/calendar.gd")
const P := preload("res://ui/fine/parts.gd")
var o := {"what": "club", "at": "3.0", "len": "13", "seed": "7"}
var main: Node
var lg
var s5: Dictionary
var hand := Vector2(900, 640)
var cur

func _initialize() -> void:
	seed(5)
	for a in OS.get_cmdline_user_args():
		var kv := a.split("=")
		o[kv[0]] = kv[1]
	GameSettings.path = "user://settings_feel.cfg"
	GameSettings.load_all()
	GameSettings.fine_art = true
	load("res://view/view3d.gd").adapt = false
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	_run()

func _wait(sec: float) -> void:
	for i in int(sec * 30.0):
		await process_frame

func _event(down := false, up := false) -> void:
	if down or up:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = down
		e.position = hand
		e.global_position = hand
		root.push_input(e)
	else:
		var m := InputEventMouseMotion.new()
		m.position = hand
		m.global_position = hand
		root.push_input(m)

func _to(p: Vector2, sec := 0.45) -> void:
	var a := hand
	var n := maxi(1, int(sec * 30.0))
	for i in n:
		var u: float = float(i + 1) / n
		hand = a.lerp(p, u * u * (3.0 - 2.0 * u))
		_event()
		await process_frame

func _click(p: Vector2, sec := 0.45) -> void:
	await _to(p, sec)
	await _wait(0.16)
	_event(true)
	await _wait(0.07)
	_event(false, true)

func _btn(n: Node, text: String) -> Vector2:
	for b in n.find_children("*", "Button", true, false):
		if (b as Button).text.contains(text) and (b as Button).is_visible_in_tree():
			return (b as Button).get_global_rect().get_center()
	push_error("no button " + text)
	return Vector2(640, 360)

func _hand() -> void:
	var cl := CanvasLayer.new()
	cl.layer = 110
	cur = P.Paint.new(func(c: Control) -> void:
		var pts := PackedVector2Array([Vector2(0, 0), Vector2(0, 21), Vector2(5.5, 16.5), Vector2(9.5, 25), Vector2(13, 23.4), Vector2(9.2, 15.2), Vector2(16, 15)])
		for i in pts.size():
			pts[i] += hand
		c.draw_colored_polygon(pts, Color.WHITE)
		pts.append(pts[0])
		c.draw_polyline(pts, Color.BLACK, 1.8, true), true)
	cl.add_child(cur)
	root.add_child(cl)

func _run() -> void:
	await _wait(0.3)
	lg = main.lg
	if main.gmp != null:
		main.gmp.visible = false
	match str(o["what"]):
		"club": await _club()
		"win": await _win()
		"fight": await _fight()
	quit()

func _enter() -> void:
	s5 = Season.create(77, {"pick": "mute", "prologue": false})
	Story.auto_resolve(s5)
	for _k in 4:
		Season.quick_rest(s5, false)
		Season.advance(s5)
	Story.auto_resolve(s5)
	Growth.settle(s5)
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

func _club() -> void:
	_enter()
	_hand()
	lg._open_app("team")
	await _wait(1.1)
	var t = lg.pg.fine_team
	var tag := func(pid: String) -> Vector2:
		for c in t.tags.get_children():
			if str(c.get_meta("pid")) == pid:
				return (c as Control).get_global_rect().get_center()
		return Vector2(300, 300)
	await _click(tag.call(str(t.who[0])))
	await _wait(0.8)
	await _click(tag.call(str(t.who[3])))
	await _wait(0.7)
	await _click(_btn(t.panel, "成长"))
	await _wait(0.7)
	await _click(_btn(t.panel, "符文"))
	await _wait(0.6)
	await _click(lg.shell.app_btns["cal"]["btn"].get_global_rect().get_center())
	await _wait(1.0)
	await _click(lg.shell.app_btns["market"]["btn"].get_global_rect().get_center())
	await _wait(0.8)
	await _click(_btn(lg.root, "签下"))
	await _wait(1.0)
	await _click(lg.shell.app_btns["league"]["btn"].get_global_rect().get_center())
	await _wait(0.9)
	await _click(_btn(lg.root, "下一件事"))
	await _wait(1.0)

func _win() -> void:
	_enter()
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
	preload("res://ui/fine/result.gd").demo(lg.cur["maps"][0], lg.human_side, true)
	lg.bc._clear()
	lg.bc._show_map_result(lg.cur, 0)
	_hand()
	await _wait(3.2)
	await _to(Vector2(1146, 664), 0.6)
	await _wait(0.6)

func _pace() -> Dictionary:
	var p: Dictionary = load("res://game/tuning.gd").SPACE.duplicate() if str(o.get("space", "0")) == "1" else {}
	for k in ["body", "head", "far", "ms", "gap", "field", "reach", "area", "atk", "block"]:
		if o.has(k):
			p[k] = float(o[k])
	return p

func _fight() -> void:
	var gm = main.gm
	gm._start_rounds(Array(str(o.get("a", "aegis,blade,lumen")).split(",")), Array(str(o.get("b", "blade,aegis,lumen")).split(",")), 1, int(o["seed"]), {"map": str(o.get("map", "core_pillars")), "player_slot": 1, "orders": false, "pace": _pace()})
	gm.set_autopilot(true)
	main.hd.toast_box.visible = false
	await _wait(0.1)
	while gm.rounds.phase != "live" or gm.rounds.phase_t < float(o["at"]):
		gm.step(gm.DT)
	main.vw.cam.position = gm.player.position
	await _wait(float(o["len"]))
