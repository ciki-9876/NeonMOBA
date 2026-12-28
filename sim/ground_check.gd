extends SceneTree
## Can every hero be told from the ground? Puts all 18 on the court, six at a time, takes the picture with and without them, and writes both.
## tools/ground_check.py reads the pair and prints how far each hero is from the ground in colour (CIE Lab).
##   xvfb-run -a -s "-screen 0 1280x720x24" godot --rendering-driver vulkan --audio-driver Dummy --fixed-fps 60 --path . --script res://sim/ground_check.gd -- out=/tmp/gc
const St := preload("res://toy/stage.gd")
const HeroesDB := preload("res://heroes_db.gd")
var out := "/tmp/gc"
var main: Node
func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("out="):
			out = a.substr(4)
	GameSettings.path = "user://settings_ground.cfg"
	GameSettings.load_all()
	GameSettings.fine_art = true
	DirAccess.make_dir_recursive_absolute(out)
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	St.tap(root)
	_run()
func _wait(n: int) -> void:
	for i in n:
		await process_frame
func _run() -> void:
	await _wait(6)
	var gm = main.gm
	var ids: Array = HeroesDB.ORDER
	var rows := []
	for g in range(0, ids.size(), 6):
		gm._start_rounds(ids.slice(g, g + 3), ids.slice(g + 3, g + 6), 1, 5, {"map": "core_pillars", "player_slot": 1, "orders": false, "human": false})
		await _wait(3)
		main.set_process(false)
		for i in 6:                                   # in two rows below the core ring, away from everything else
			var h = gm.heroes[i]
			h.position = Vector2(-220 + (i % 3) * 220, 80 + 190 * (i / 3))
			h.dead = false
		main.hd.hud.visible = false
		main.vw.sun3.shadow_enabled = false
		main.vw.fine.gem.visible = false
		for r in main.vw.fine.rings:
			(r as Node3D).visible = false
		await _wait(4)
		main.vw.set_process(false)
		var c3: Camera3D = main.vw.cam3
		c3.look_at_from_position(Vector3(0, 11.0, 9.2), Vector3(0, 0.3, 1.75), Vector3.UP)
		c3.fov = 34.0
		for h in gm.heroes:
			var s: Dictionary = main.vw.hs[h]
			(s["n"] as Node3D).position = main.vw.p3(h.position)
			(s["base"] as Node3D).visible = false
		await _wait(3)
		for q in 2:
			for i in 6:
				var h = gm.heroes[i]
				if q == 0:
					var s = main.vw.cam3
					var a: Vector2 = s.unproject_position(main.vw.p3(h.position, 0.0)) / main.vw._s2()
					var b: Vector2 = s.unproject_position(main.vw.p3(h.position, 1.45)) / main.vw._s2()
					rows.append("%d %s %d %d %d %d" % [g / 6, h.hid, a.x, a.y, b.x, b.y])
				(main.vw.hs[h]["n"] as Node3D).visible = q == 0
			await _wait(4)
			await RenderingServer.frame_post_draw
			St.grab(root).save_png("%s/%d_%d.png" % [out, g / 6, q])
		main.vw.set_process(true)
		main.set_process(true)
		gm.state = 0
	var fa := FileAccess.open(out + "/where.txt", FileAccess.WRITE)
	fa.store_string("\n".join(PackedStringArray(rows)))
	fa.close()
	quit()
