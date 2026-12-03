extends SceneTree
## Screenshots of a spectated league-style map (broadcast HUD, director camera), for art reviews:
##   xvfb-run -a -s "-screen 0 1280x720x24" godot --rendering-driver opengl3 --fixed-fps 60 --path . --script res://sim/shots_watch.gd
## writes /tmp/wt_*.png (buy phase, every 2 s of play, the first 4 knock-outs, follow camera). ~5 min under software GL.
const Profiles = preload("res://game/profiles.gd")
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
	root.get_texture().get_image().save_png("/tmp/wt_%s.png" % name)
func _process(_d: float) -> bool:
	f += 1
	var gm = main.gm
	if f == 10:
		var names := [["阿杰", "小鱼", "老K"], ["Rex", "Tower", "风铃"]]
		var profs := [[], []]
		for tm in 2:
			for i in 3:
				var p: Dictionary = Profiles.from_difficulty(1).duplicate()
				p["name"] = names[tm][i]
				profs[tm].append(p)
		gm._start_rounds(["frost", "ember", "tide"], ["aegis", "blade", "lumen"], 1, 7, {"map": "core_pillars", "human": false,
			"league": true, "league_watch": true, "team_names": ["霓虹队", "赤潮队"], "profiles": profs,
			"broadcast": {"watch": true, "label": "常规赛 BO3", "series_score": [1, 0], "map_no": 2, "map_name": "立柱核心"}})
	elif f == 60:
		shot("buy")
	elif f > 700 and f % 120 == 0 and n < 22:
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
	if f == 2000:
		key(KEY_F)
	elif f == 2100:
		shot("follow")
		key(KEY_V)
		key(KEY_V)
	if f > 3400:
		quit()
	return false
