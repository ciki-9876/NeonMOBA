extends SceneTree
## UI smoke test of M4-4 教练系统: the coach market in 转会 (hire, fire with two clicks, change), the coach card on the
## 战队 page, the 网吧老人 with the unlock. Any SCRIPT ERROR is a bug.
##   godot --headless --fixed-fps 60 --script res://sim/smoke_coach.gd      (SHOTS=1: screenshots in /tmp/m44_*.png)
const Season = preload("res://game/league/season.gd")
const Coach = preload("res://game/league/coach.gd")
const World = preload("res://game/league/world.gd")
const Finance = preload("res://game/league/finance.gd")
const Story = preload("res://game/story/story.gd")
var main: Node
var f := 0
var fails := 0
var t: Dictionary = {}

func _initialize() -> void:
	load("res://game/save.gd").delete()
	main = load("res://main.tscn").instantiate()
	root.add_child(main)

func check(name: String, ok: bool, info := "") -> void:
	print(("PASS " if ok else "FAIL ") + name + ("" if info == "" else "  (" + info + ")"))
	if not ok:
		fails += 1

func key(k: Key) -> void:
	for pressed in [true, false]:
		var ev := InputEventKey.new()
		ev.keycode = k
		ev.physical_keycode = k
		ev.pressed = pressed
		Input.parse_input_event(ev)

func shot(n: String) -> void:
	if OS.get_environment("SHOTS") != "":
		root.get_texture().get_image().save_png("/tmp/m44_%s.png" % n)

func _process(_d: float) -> bool:
	f += 1
	var lg = main.lg
	if f > 8 and lg.shell.playing():
		lg.shell._close()
	if f == 5:
		main.mnu.open_league()
	elif f == 8:
		t = Season.create(91, {"pick": "mute", "meta": ["recall1", "oldman"]})
		while not Story.pending(t).is_empty():
			Story.auto_resolve(t)
		lg.season = t
		lg.prologue_stage = 0
		lg.view = "hub"
		lg.shell.set_device("pc")
		lg._open_app("market")
		lg._set_tab("market")
		check("no coach at the start", Coach.of(t["world"], "spark").is_empty())
	elif f == 25:
		shot("market_no_coach")
		lg._market_do("coach", "chenmo")
		check("hire from the market", str(World.team(t["world"], "spark")["coach"]) == "chenmo", lg.market_msg)
	elif f == 40:
		shot("market_with_coach")
		var m0: int = Finance.money(t["world"])
		lg._coach_fire()
		check("the first click only arms the button", str(World.team(t["world"], "spark")["coach"]) == "chenmo" and lg.coach_fire_armed)
		lg._coach_fire()
		check("the second click fires (4 weeks of pay)", str(World.team(t["world"], "spark")["coach"]) == "" and Finance.money(t["world"]) == m0 - 1200)
	elif f == 55:
		lg._market_do("coach", "oldman")
		check("钟伯 with the unlock", str(World.team(t["world"], "spark")["coach"]) == "oldman", lg.market_msg)
		lg._open_app("team")
		lg._set_tab("teams")
	elif f == 70:
		shot("team_coach_card")
		print("RESULT %s (%d failed)" % ["OK" if fails == 0 else "FAILED", fails])
		quit(1 if fails > 0 else 0)
	return false
