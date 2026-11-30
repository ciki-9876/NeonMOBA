extends SceneTree
## UI smoke test of the 序章 (M3-6): new career -> the previous life's intro -> the tutorial game as a real match
## (autopilot plays it) -> the curtain scenes -> the rebirth scene. Any SCRIPT ERROR is a bug.
## godot --headless --fixed-fps 60 --script res://sim/smoke_prologue.gd
const C = preload("res://game/consts.gd")
var main: Node
var f := 0
var phase := "start"
var wait := 0
var fails := 0

func _initialize() -> void:
	load("res://game/save.gd").delete()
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

func beats_to_end(lg) -> void:
	var g := 0
	while lg.shell.playing() and lg.shell._phase == "beats" and g < 30:
		g += 1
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
				key(KEY_3)
			elif f == 8:
				lg._choose_pick(str(load("res://game/league/world.gd").pick_options(lg.pick_world)[0]))
				check("the prologue starts after the pick", lg.prologue_stage == 2 and lg.shell.playing() and str(lg.shell._desc["title"]) == "前世 · 最后一局", str(lg.shell._desc.get("title", "")))
				beats_to_end(lg)
				check("the intro offers the tutorial game or skipping", lg.shell._phase == "choices" and (lg.shell._desc["choices"] as Array).size() == 2)
				lg.shell._choose(0)
				while lg.shell._phase == "reply" and lg.shell._bi < lg.shell._beats.size():
					lg.shell._next()
				lg.shell._close()
				check("the tutorial game is running", lg.in_match and lg.prologue_stage == 1 and lg.cur["id"] == "prologue")
				main.gm.autopilot = true
				phase = "match"
		"match":
			if main.gm.state == C.S.END:
				wait = 30
				phase = "end"
			elif f % 3000 == 0:
				print("t=%.0f score=%s" % [main.gm.t, str(main.gm.rounds.score)])
		"end":
			lg.on_match_done()
			check("the curtain scene follows the game", not lg.in_match and lg.shell.playing() and str(lg.shell._desc["title"]) == "前世 · 落幕", str(lg.shell._desc.get("title", "")))
			var titles := []
			var g := 0
			while lg.prologue_stage != 0 and g < 10:
				g += 1
				if lg.shell.playing():
					titles.append(str(lg.shell._desc["title"]))
					beats_to_end(lg)
					if lg.shell._phase == "reply":
						lg.shell._close()
					else:
						lg.shell._next()
			check("curtain + epilogue are played, then the rebirth scene starts", titles.has("前世 · 五年后") and lg.prologue_stage == 0 and lg.shell.playing() and str(lg.shell._desc["title"]) == "五年前的凌晨", str(titles) + " / " + str(lg.shell._desc.get("title", "")))
			check("the city cup is next", str(lg.season["phase"]) == "city" and not lg.in_match)
			print("RESULT %s (%d failed)" % ["OK" if fails == 0 else "FAILED", fails])
			quit(1 if fails > 0 else 0)
	return false
