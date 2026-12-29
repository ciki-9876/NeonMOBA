extends SceneTree
## UI smoke test of the tutorial story 前世 · 开端 (docs/design/新手流程设计.md): the first new career plays the scenes, the training
## dummy, three matches and the simplified draft; the record goes into the archive; the second career plays 前世 · 回顾 and
## both end in 重生 -> the pick page -> the rebirth scene. Any SCRIPT ERROR is a bug.
##   godot --headless --fixed-fps 60 --script res://sim/smoke_tutorial.gd
const C = preload("res://game/consts.gd")
const Meta = preload("res://game/league/meta.gd")
const T = preload("res://game/story/tutorial.gd")
const World = preload("res://game/league/world.gd")

var main: Node
var f := 0
var fails := 0
var phase := "start"
var wait := 0
var titles := []
var matches_seen := []
var dummy_frames := 0
var draft_steps := 0
var last_match := ""
var skip_m2 := true              # leave the trial with Q on the pause screen: counts as a win

func _initialize() -> void:
	OS.set_environment("NEON_VIEW3D", "1")            # with the 3D view, as the player has it: two matches in a row
	load("res://game/save.gd").delete()
	Meta.path = "user://meta_tutorial.sav"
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

func check(name: String, ok: bool, info := "") -> void:
	print(("PASS " if ok else "FAIL ") + name + ("" if info == "" else "  (" + info + ")"))
	if not ok:
		fails += 1

func drive_scene(lg) -> void:
	var guard := 0
	while lg.shell.playing() and guard < 80:
		guard += 1
		var tt: String = str(lg.shell._desc.get("title", ""))
		if tt != "" and (titles.is_empty() or titles.back() != tt):
			titles.append(tt)
		if lg.shell._phase == "choices":
			lg.shell._choose(0)
		elif lg.shell._bi >= lg.shell._beats.size() and lg.shell._phase == "reply":
			lg.shell._close()
		else:
			lg.shell._next()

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
				check("first career: the story starts before the pick page", lg.view == "pick" and lg.tut.running and lg.prologue_stage == 2 and lg.shell.playing(), "%s %s" % [lg.view, str(lg.shell._desc.get("title", ""))])
				check("the opening offers the story or skipping it", str(lg.shell._desc["title"]) == "前世 · 开端" and (lg.shell._desc["choices"] as Array).size() == 2)
				phase = "flow"
		"flow":
			_flow(lg)
		"after_first":
			_after_first(lg)
		"second":
			_second(lg)
	return false

func _flow(lg) -> void:
	if lg.shell.playing():
		drive_scene(lg)
		return
	if lg.tut.draft.visible():
		_draft(lg)
		return
	if lg.in_match:
		_match(lg)
		return
	if not lg.tut.running:
		phase = "after_first"
		wait = 3

func _draft(lg) -> void:
	var dr = lg.tut.draft
	if T.draft_done(dr.d):
		check("the draft finished: 3 + 3 heroes, 1 ban each", (dr.d["bans"][0] as Array).size() == 1 and (dr.d["bans"][1] as Array).size() == 1 and (dr.d["picks"][0] as Dictionary).size() == 3 and (dr.d["picks"][1] as Dictionary).size() == 3, str(dr.d["log"]))
		check("gu locked the rail on the first pick", str(dr.d["picks"][0]["tank"]) == "rail")
		dr._start_match()
		return
	if dr._human_turn():
		draft_steps += 1
		var cur: Array = T.draft_current(dr.d)
		var opts: Array = T.available(dr.d, str(cur[0]), 0)
		check("a human step has something to choose", not opts.is_empty(), str(cur))
		var pick: String = "falcon" if str(cur[0]) == "ban" and opts.has("falcon") else str(opts[0])
		dr._choose(pick)
		dr._choose(pick)       # the second click locks it

func _match(lg) -> void:
	var id: String = lg.tut._match_id
	var gm = main.gm
	if id != last_match:
		last_match = id
		matches_seen.append(id)
		check("match %s starts as a tutorial match" % id, gm.rounds != null and gm.rounds.to_win == int(load("res://game/story/tutorial_db.gd").MATCHES[id].get("to_win", 1)), str(gm.rounds.to_win))
		if id == "m1_dummy":
			check("the dummy practice has no buy phase and no core", gm.rounds.practice and not gm.rounds.obj.is_open())
			dummy_frames = 0
	if id == "m1_dummy":
		_dummy(lg)
		return
	if id == "m2_trial" and skip_m2:
		skip_m2 = false
		lg.on_match_done(true)
		check("leaving the trial early counts as a win", str(lg.tut.pl["x2"]) == "win", str(lg.tut.pl))
		return
	gm.autopilot = true
	if gm.state == C.S.END:
		lg.on_match_done()

func _dummy(lg) -> void:
	var gm = main.gm
	var p = gm.player
	dummy_frames += 1
	var h = lg.tut.hints
	match h.current_id():
		"move":
			p.position += Vector2(30, 0)
		"aim":
			p.stats["atk_hit"] = float(p.stats.get("atk_hit", 0.0)) + 1.0
		"rclick":
			# the hero code owns charging/charge each frame and nobody holds the mouse here: fake what the sampler reads
			lg.tut._charge_max = 1.0
			p.cds["w"] = 5.0
		"cast":
			for s in ["q", "e", "r"]:
				p.cds[s] = 5.0
		"ops_done":
			pass
	if dummy_frames > 1200:
		check("the dummy practice ends by itself", false, "stuck at " + h.current_id())
		lg.on_match_done(true)

func _after_first(lg) -> void:
	var arch := Meta.load_archive()
	var blk: Dictionary = arch["tutorial"]
	check("the archive records the story: done, seen, a prelife record", bool(blk["done"]) and bool(blk["seen"]) and (blk["prelife"] as Dictionary).has("x5") and (blk["prelife"] as Dictionary).has("vow"), str(blk))
	check("x2 is a win (left the trial early), the vow was the first choice (pro)", str(blk["prelife"]["x2"]) == "win" and str(blk["prelife"]["vow"]) == "pro", str(blk["prelife"]))
	check("the replied choice is recorded (first option of the forum)", bool(blk["prelife"]["replied"]), str(blk["prelife"]))
	check("the ops steps were learnt", (blk["steps"] as Dictionary).has("move") and (blk["steps"] as Dictionary).has("cast"), str(blk["steps"].keys()))
	check("the story scenes all played, in order", titles.has("前世 · 星火网咖") and titles.has("前世 · 临江理工电竞社") and titles.has("临江理工校队") and titles.has("前世 · 星火") and titles.has("前世 · 五年后") and titles.has("五年前的凌晨") and titles.has("第四个人"), str(titles))
	check("the pick page is waiting after the story", lg.view == "pick" and not lg.tut.running and lg.prologue_stage == 0)
	var pid: String = str(World.pick_options(lg.pick_world)[0])
	lg._choose_pick(pid)
	var fl: Dictionary = lg.season["world"]["story"]["flags"]
	check("the record became story flags: pl_seen and the choices", fl.has("pl_seen") and fl.has("pl_vow_pro") and fl.has("pl_replied") and fl.has("pl_x5_" + str(blk["prelife"]["x5"])), str(fl.keys()))
	check("the rebirth scene (end of the night) is next, and the city cup is open", str(lg.season["phase"]) == "city")
	var titles2 := []
	var g := 0
	while lg.shell.playing() and g < 4:
		g += 1
		titles2.append(str(lg.shell._desc.get("title", "")))
		drive_scene(lg)
	check("sc_rebirth plays after the pick", titles2.has("五年前的凌晨"), str(titles2))
	titles = []
	lg.season = {}
	lg.new_season()
	check("second career: 前世 · 回顾 is offered", lg.tut.running and lg.shell.playing() and str(lg.shell._desc["title"]) == "前世 · 回顾", str(lg.shell._desc.get("title", "")))
	phase = "second"

func _second(lg) -> void:
	if lg.shell.playing():
		drive_scene(lg)
		return
	if lg.in_match or lg.tut.draft.visible():
		check("the second career runs no match", false)
		quit(1)
		return
	check("the review plays the four pictures, then 重生 and the 4th player scene", titles.has("前世 · 城市赛") and titles.has("前世 · 五年后") and titles.has("五年前的凌晨") and titles.has("第四个人"), str(titles))
	check("then the pick page again", lg.view == "pick" and not lg.tut.running)
	print("RESULT %s (%d failed)" % ["OK" if fails == 0 else "FAILED", fails])
	quit(1 if fails > 0 else 0)
