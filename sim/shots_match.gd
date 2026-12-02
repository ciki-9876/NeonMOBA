extends SceneTree
## Screenshots of a 3V3 round match under AI control, for art reviews (docs/design/对战美术评估与优化方案.md):
##   xvfb-run -a -s "-screen 0 1280x720x24" godot --rendering-driver opengl3 --fixed-fps 60 --path . --script res://sim/shots_match.gd
## writes /tmp/mt_*.png (buy phase, shop, every 2 s of play, the first 4 knock-outs, Tab, C). Software GL is slow: ~5 min.
var main: Node
var f := 0
var n := 0
var last_alive := -1
var kills_shot := 0
func _initialize() -> void:
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
func key(k: Key) -> void:
	for pressed in [true, false]:
		var ev := InputEventKey.new()
		ev.keycode = k
		ev.physical_keycode = k
		ev.pressed = pressed
		Input.parse_input_event(ev)
func shot(name: String) -> void:
	root.get_texture().get_image().save_png("/tmp/mt_%s.png" % name)
func _process(_d: float) -> bool:
	f += 1
	var gm = main.gm
	if f == 10:
		gm._start_rounds(["frost", "ember", "tide"], ["aegis", "blade", "lumen"], 1, 7, {"map": "core_pillars"})
	elif f == 20:
		gm.set_autopilot(true)
	elif f == 60:
		shot("buy")
	elif f == 90:
		key(KEY_B)
	elif f == 110:
		shot("shop")
		key(KEY_B)
	elif f > 700 and f % 120 == 0 and n < 26:
		n += 1
		shot("t%02d" % n)
	if f > 700:
		var alive := 0
		for h in gm.heroes:
			if is_instance_valid(h) and h.hp > 0:
				alive += 1
		if last_alive >= 0 and alive < last_alive and kills_shot < 4:
			kills_shot += 1
			shot("kill%d" % kills_shot)
		last_alive = alive
	if f == 1500:
		key(KEY_TAB)
	elif f == 1510:
		shot("tab")
		key(KEY_TAB)
	elif f == 1520:
		key(KEY_C)
	elif f == 1530:
		shot("attr")
		key(KEY_C)
	if f > 3900:
		quit()
	return false
