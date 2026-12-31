extends SceneTree
## 开篇（ui/story/opening.gd）整条走一遍，不看画面：八场都演完、选项记下来、名字带进生涯、第一世不提前世；再试跳过一段、跳过全部、中途退出后接着看。
##   godot --headless --fixed-fps 30 --script res://sim/smoke_opening.gd
const Meta = preload("res://game/league/meta.gd")
const T = preload("res://game/story/tutorial.gd")
const World = preload("res://game/league/world.gd")
const Tut = preload("res://ui/tutorial_ui.gd")
var main: Node
var fails := 0
var steps := []

func _initialize() -> void:
	load("res://game/save.gd").delete()
	Meta.path = "user://meta_opening.sav"
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Meta.path))
	Tut.plain = false
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	_go.call_deferred()

func check(name: String, ok: bool, info := "") -> void:
	print(("PASS " if ok else "FAIL ") + name + ("" if info == "" else "  (" + info + ")"))
	if not ok:
		fails += 1

func frames(n: int) -> void:
	for i in n:
		await process_frame

func _go() -> void:
	await frames(6)
	var lg = main.lg
	var labels := _words(main.mnu.mm if "mm" in main.mnu else main.mnu)
	check("the menu of a first game tells nothing of an earlier life", not labels.contains("前世") and not labels.contains("重新打一遍") and not labels.contains("记忆空间"), labels.substr(0, 160))
	main.mnu.app.lg.open_new()
	await frames(2)
	var op = lg.tut.opening
	check("a first career begins with the opening", op != null and op.at == 0 and lg.tut.running and lg.prologue_stage == 2)
	# all of it, played by itself, many steps per frame
	op.auto = true
	op.rate = 24
	op.picks = {"*": 0, "name": "测试员"}
	op.play.auto = true
	op.play.rate = 24
	op.play.picks = op.picks
	op.step.connect(func(i): steps.append(i))
	var guard := 0
	while lg.tut.running and guard < 60000:
		guard += 1
		await process_frame
	check("eight scenes one after the other", steps == [1, 2, 3, 4, 5, 6, 7, 8], "%s after %d frames" % [str(steps), guard])
	var blk: Dictionary = Meta.load_archive()["tutorial"]
	var pl: Dictionary = blk["prelife"]
	check("done and seen, no half-way mark left", bool(blk["done"]) and bool(blk["seen"]) and not blk.has("op"))
	check("the choices are kept", str(pl["told"]) == "yes" and str(pl["asked"]) == "press" and str(pl["reply"]) == "shield" and bool(pl["replied"]) and str(pl["vow"]) == "pro" and str(pl["x5"]) == "lose", str(pl))
	check("the pick page comes next and tells nothing", lg.view == "pick" and lg.prologue_stage == 0 and not str(lg.status.text).contains("前世") and not _words(lg.body).contains("前世"), str(lg.status.text))
	lg._choose_pick(str(World.pick_options(lg.pick_world)[0]))
	var w: Dictionary = lg.season["world"]
	check("his name goes with him", str(w["players"]["hero_pc"]["name"]) == "测试员", str(w["players"]["hero_pc"]["name"]))
	check("flags of the first life", w["story"]["flags"].has("first_life") and w["story"]["flags"].has("pl_told_yes") and w["story"]["flags"].has("pl_x5_lose"), str(w["story"]["flags"].keys()))
	check("the first scene has no other title", lg.shell.playing() and str(lg.shell._desc["title"]) == "星火的第一天", str(lg.shell._desc.get("title", "")))
	# skip one, leave, come back
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Meta.path))
	lg.shell._on_close = Callable()
	lg.shell._close()
	lg.season = {}
	lg.open_new()
	await frames(3)
	op = lg.tut.opening
	op._pause()
	check("Esc: go on, skip this, skip all, menu", op._keys.size() == 4 and op.play.process_mode == Node.PROCESS_MODE_DISABLED)
	op._skip_one()
	await frames(4)
	check("skipping goes to the next scene", op.at == 1 and op.play != null and op.play.id == "op_2_first" and str(op.rec.get("name", "")) == "Ash")
	op.left.emit()
	await frames(3)
	check("back in the menu", lg.tut.opening == null and not lg.tut.running)
	check("the place is kept", int(Meta.load_archive()["tutorial"].get("op", 0)) == 1)
	lg.open_new()
	await frames(3)
	op = lg.tut.opening
	check("coming back asks: go on or from the start", op.menu != null and op._keys.size() == 2)
	op._keys[0].call()
	await frames(4)
	check("goes on where he left", op.play != null and op.play.id == "op_2_first")
	op.skip_all()
	await frames(3)
	check("skipping all leads to the pick page", lg.view == "pick" and not lg.tut.running and str(Meta.load_archive()["tutorial"]["prelife"]["asked"]) == "silent")
	# the forum: who scrolls to the end sees the one line nobody answers
	var p = load("res://ui/story/play.gd").new()
	p.setup("op_7_forum", {"told": "yes"})
	p.auto = true
	p.rate = 6
	p.picks = {"forum": 2}
	root.add_child(p)
	var done := [false]
	p.finished.connect(func(): done[0] = true)
	var g := 0
	while not done[0] and g < 6000:
		g += 1
		await process_frame
		for c in p.over.get_children():
			if "lone" in c and c.lone != null and is_instance_valid(c.sc):
				c.sc.scroll_vertical = 99999
	check("scrolled to the end: the line about the shield was seen, no answer given", str(p.rec.get("saw", "")) == "yes" and str(p.rec.get("reply", "")) == "none", str(p.rec))
	p.queue_free()
	await frames(2)
	print("RESULT %s (%d failed)" % ["OK" if fails == 0 else "FAILED", fails])
	quit(1 if fails > 0 else 0)

func _words(n: Node) -> String:
	var out := ""
	if n is Label or n is Button:
		out += str(n.text) + " "
	for c in n.get_children():
		out += _words(c)
	return out
