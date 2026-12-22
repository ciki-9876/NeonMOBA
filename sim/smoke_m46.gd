extends SceneTree
## UI smoke test of M4-6: new scenes are played by the story player with the new portraits (an S2 picture scene with
## 熊妈, an S3 phone scene, a 世界赛 rival scene with Kael), the 人物 page lists only the people the story touched, the
## career summary shows everyone's ending. Any SCRIPT ERROR is a bug.
##   godot --headless --fixed-fps 60 --script res://sim/smoke_m46.gd
##   SHOTS=1 xvfb-run -a godot --fixed-fps 60 --script res://sim/smoke_m46.gd      (screenshots in /tmp/m46_*.png)
const Season = preload("res://game/league/season.gd")
const Story = preload("res://game/story/story.gd")
const Scenes = preload("res://game/story/scenes.gd")
const Worlds = preload("res://game/league/worlds.gd")
const World = preload("res://game/league/world.gd")
var main: Node
var f := 0
var fails := 0
var phase := "boot"
var wait := 0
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

func shot(name: String) -> void:
	if OS.get_environment("SHOTS") != "":
		root.get_texture().get_image().save_png("/tmp/m46_%s.png" % name)

## offer a scene to the player and open it in the story player
func play(id: String, device: String) -> void:
	var lg = main.lg
	lg.shell.set_device(device)
	Story.offer(t, id)
	var it: Dictionary = Story.pending(t)[Story.pending(t).size() - 1]
	lg._play_scene(it)

func _process(_d: float) -> bool:
	f += 1
	var lg = main.lg
	if wait > 0:
		wait -= 1
		return false
	match phase:
		"boot":
			if f == 5:
				main.mnu.open_league()
			elif f == 8:
				if lg.shell.playing():
					lg.shell._close()
				t = Season.create(31, {"pick": "rin"})
				Story.auto_resolve(t)
				t["no"] = 2
				lg.season = t
				lg.prologue_stage = 0
				lg.view = "hub"
				play("sc_bear_mom", "pc")
				check("an S2 picture scene plays", lg.shell.playing() and str(lg.shell._desc.get("title", "")) == "一兜包子", str(lg.shell._desc.get("title", "")))
				phase = "cg"
				wait = 20
		"cg":
			# step to the 熊妈 line (the second beat)
			lg.shell._next()
			wait = 10
			shot("cg_bear_mom")
			phase = "cg_close"
		"cg_close":
			lg.shell._close()
			Story.auto_resolve(t)
			t["no"] = 3
			Story.state(t)["flags"]["sulian_crash"] = true
			Story.state(t)["flags"]["sulian_deal"] = true
			play("sc_sulian_crash", "phone")
			check("an S3 phone scene plays", lg.shell.playing() and str(lg.shell._desc.get("show", "")) == "phone")
			phase = "phone"
			wait = 40
		"phone":
			shot("phone_sulian")
			lg.shell._close()
			Story.auto_resolve(t)
			# a 世界赛 week with the rivals in the world
			t["leagues"]["pro"]["champion"] = "spark"
			t["leagues"]["pro"]["runner"] = "sky"
			Worlds.setup(t)
			t["phase"] = "worlds"
			check("Kael is in the world during the 世界赛", t["world"]["players"].has("kael"))
			play("sc_w_kael", "pc")
			check("the rival scene plays", lg.shell.playing() and str(lg.shell._desc.get("title", "")) == "苍鹰的 Kael")
			phase = "rival"
			wait = 20
		"rival":
			lg.shell._next()
			wait = 10
			phase = "rival2"
		"rival2":
			shot("cg_kael")
			lg.shell._close()
			Story.auto_resolve(t)
			Worlds.teardown(t)
			t["phase"] = "done"
			var shown: Array = Scenes.shown_people(t)
			check("人物 page: the brothers and the people the story touched, not everyone", shown.has("bear") and shown.size() < Scenes.DB.STAGES.size(), str(shown))
			phase = "end"
			lg.shell.set_device("pc")
			lg._open_app("notes")
			lg._set_tab("people")
			wait = 5
		"end":
			check("endings are judged for the core characters", Story.endings(t).size() >= 20, str(Story.endings(t).size()))
			print("RESULT %s (%d failed)" % ["OK" if fails == 0 else "FAILED", fails])
			quit(1 if fails > 0 else 0)
	return false
