extends SceneTree
## Screenshots of the tutorial story (前世 · 开端): the opening prompt, a picture scene, the phone, the training dummy with its hint bar,
## the rounds hint, and the simplified draft at each human step. Files: /tmp/tut_<name>.png
##   xvfb-run -a -s "-screen 0 1280x720x24" godot --rendering-driver opengl3 --path . --script res://sim/shots_tutorial.gd
const C = preload("res://game/consts.gd")
const Meta = preload("res://game/league/meta.gd")
const T = preload("res://game/story/tutorial.gd")
var main: Node
var f := 0
var wait := 0
var last_match := ""
var mf := 0
var shots := {}
var pending_shot := ""
var stage := 0

func _initialize() -> void:
	load("res://game/save.gd").delete()
	Meta.path = "user://meta_tshots.sav"
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Meta.path))
	main = load("res://main.tscn").instantiate()
	root.add_child(main)

func key(k: Key) -> void:
	for pressed in [true, false]:
		var ev := InputEventKey.new()
		ev.keycode = k
		ev.physical_keycode = k
		ev.pressed = pressed
		Input.parse_input_event(ev)

func snap(n: String) -> void:
	if shots.has(n):
		return
	shots[n] = true
	root.get_texture().get_image().save_png("/tmp/tut_%s.png" % n)
	print("shot ", n)

func _process(_d: float) -> bool:
	f += 1
	var lg = main.lg
	if pending_shot != "":
		snap(pending_shot)
		pending_shot = ""
		return false
	if wait > 0:
		wait -= 1
		return false
	if f == 5:
		main.mnu.open_league()
		return false
	if f < 10:
		return false
	if not lg.tut.running:
		if stage == 0:
			return false
		snap("pick_after")
		print("done")
		return true
	stage = 1
	if lg.shell.playing():
		var t: String = str(lg.shell._desc.get("title", ""))
		if lg.shell._phase == "choices" and t == "前世 · 开端":
			snap("prompt")
		if t == "前世 · 临江理工电竞社" and lg.shell._bi == 1:
			snap("cg")
		if t == "临江理工校队" and lg.shell._bi >= 2:
			snap("phone")
		if t == "论坛 · 校际赛专区" and lg.shell._phase == "choices":
			snap("forum_choice")
		if lg.shell._phase == "choices":
			lg.shell._choose(0)
		elif lg.shell._bi >= lg.shell._beats.size() and lg.shell._phase == "reply":
			lg.shell._close()
		else:
			lg.shell._next()
		wait = 2 if t in ["前世 · 开端", "前世 · 临江理工电竞社", "临江理工校队", "论坛 · 校际赛专区"] else 0
		return false
	if lg.tut.draft.visible():
		var dr = lg.tut.draft
		if T.draft_done(dr.d):
			snap("draft_done")
			dr._start_match()
			return false
		if dr._human_turn():
			var cur: Array = T.draft_current(dr.d)
			var opts: Array = T.available(dr.d, str(cur[0]), 0)
			var pick: String = "falcon" if str(cur[0]) == "ban" and opts.has("falcon") else str(opts[0])
			if str(cur[0]) == "pick" and T.our_pick_role(dr.d) == "carry":
				pick = "ember" if opts.has("ember") else str(opts[0])
			dr._choose(pick)
			snap("draft_%s_%d" % [str(cur[0]), dr.d["step"]])
			wait = 3
			dr._choose(pick)
		return false
	if lg.in_match:
		var id: String = lg.tut._match_id
		if id != last_match:
			last_match = id
			mf = 0
		mf += 1
		var p = main.gm.player
		if id == "m1_dummy":
			if mf == 40:
				pending_shot = "dummy_hint1"
			if mf == 60:
				p.position += Vector2(450, 0)
			if mf == 70:
				pending_shot = "dummy_ok"
			if mf == 90:
				pending_shot = "dummy_hint2"
			if mf == 130:
				lg.on_match_done(true)
		elif id == "m1_bots":
			main.gm.autopilot = true
			if mf == 120:
				pending_shot = "bots_live"
			if mf == 130:
				lg.on_match_done(true)
		elif id == "m2_trial":
			if mf == 55:
				main.shp._open_shop()
			if mf == 60:
				pending_shot = "m2_buy"
			if mf == 70:
				lg.on_match_done(true)
		elif id == "m5_final":
			if mf == 30:
				pending_shot = "m5_buy"
			if mf == 40:
				lg.on_match_done(true)
	return false
