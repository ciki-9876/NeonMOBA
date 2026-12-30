extends SceneTree
## Pictures of what a fight tells the player (docs/design/实机反馈_2026-12-29.md): the share of the core, why a skill did not go
## off, whose numbers are large, the last scene, and the old and the new battle space side by side.
##   xvfb-run -a -s "-screen 0 1280x720x24" godot --rendering-driver vulkan --audio-driver Dummy --path . --script res://sim/shots_feel.gd -- out=/tmp/feel map=core_pillars
var o := {"out": "/tmp/feel", "map": "core_pillars", "space": "1", "a": "aegis,blade,lumen", "b": "ember,anchor,tide", "only": ""}
var main: Node
var gm

func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		var kv := a.split("=")
		o[kv[0]] = kv[1]
	GameSettings.path = "user://settings_feel.cfg"
	GameSettings.load_all()
	GameSettings.fine_art = true
	GameSettings.light = OS.get_environment("LIGHT") == "1"
	load("res://view/view3d.gd").adapt = false
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	_run()

func _wait(sec: float) -> void:
	for i in int(sec * 30.0):
		await process_frame

func _shot(n: String) -> void:
	await RenderingServer.frame_post_draw
	var im := root.get_texture().get_image()
	if root.use_hdr_2d:
		im.convert(Image.FORMAT_RGB8)
		im.linear_to_srgb()
	im.convert(Image.FORMAT_RGB8)
	im.save_png("%s_%s.png" % [o["out"], n])

func _hover(p: Vector2) -> void:
	for i in 2:
		var m := InputEventMouseMotion.new()
		m.position = p + Vector2(i, 0)
		m.global_position = m.position
		root.push_input(m, true)
		await _wait(0.25)

func _icon(n: Node, key: String) -> Vector2:
	for c in n.find_children("*", "Control", true, false):
		if c.has_meta("skill") and c.get_meta("skill")[1] == key and (c as Control).is_visible_in_tree():
			return (c as Control).get_global_rect().get_center()
	push_error("no skill icon")
	return Vector2.ZERO

## the pages: every place with skill icons, the shop with the substitutions, the results
func _pages(want: Callable) -> void:
	var gp = main.gmp
	if want.call("menu"):
		await _hover(_icon(main.mnu.main_menu, "q"))
		await _shot("menu")
	if want.call("gm"):
		gp.visible = true
		gp.toggle()
		gp.tab = "match"
		gp.refresh()
		await _wait(0.3)
		await _shot("gm_match")
		gp._go("space")
		await _wait(1.5)
		gp.toggle()
		gp.tab = "live"
		gp.refresh()
		await _wait(0.3)
		await _shot("gm_live")
		gp.close()
		gp.visible = false
	if want.call("draft"):
		gp._series_at("draft")
		await _wait(2.0)
		await _hover(_icon(main.lg.bc.root, "r"))
		await _shot("draft")
	if want.call("lineup"):
		gp._series_at("lineup")
		await _wait(1.5)
		await _shot("lineup")
	if want.call("result"):
		gp._series_at("map_result")
		var m: Dictionary = main.lg.cur["maps"][0]
		for pid in m["players"]:
			var e: Dictionary = m["players"][pid]
			e["by"] = {"atk": e["dmg"] * 0.35, "w": e["dmg"] * 0.2, "q": e["dmg"] * 0.15, "e": e["dmg"] * 0.05, "r": e["dmg"] * 0.2, "item": e["dmg"] * 0.05}
		main.lg.bc._clear()
		main.lg.bc._show_map_result(main.lg.cur, 0)
		await _wait(3.0)
		await _shot("result")
		main.lg.bc.fine._details(main.lg.cur, m, maxi(main.lg.human_side, 0))
		await _wait(0.8)
		await _shot("result_details")
	if want.call("series"):
		gp._series_at("series_result")
		await _wait(1.0)
		await _shot("series")
		for b in main.lg.bc.root.find_children("*", "Button", true, false):
			if b.text == "详细数据" and b.is_visible_in_tree():
				b.pressed.emit()
				break
		await _wait(0.5)
		await _shot("series_details")
	if want.call("shop"):
		var mk := func(n: String, hid: String) -> Dictionary: return load("res://game/profiles.gd").make(n, 14, {hid: 70.0}, {})
		var pr := [[mk.call("阿岩", "aegis"), mk.call("你", "blade"), mk.call("小鱼", "lumen")], [mk.call("甲", "ember"), mk.call("乙", "anchor"), mk.call("丙", "tide")]]
		var bench: Dictionary = mk.call("老K", "aegis")
		for i in 3:
			pr[0][i]["id"] = "p%d" % i
		bench["id"] = "p9"
		gm._start_rounds(["aegis", "blade", "lumen"], ["ember", "anchor", "tide"], 1, 7, {"map": "core_pillars", "player_slot": 1, "profiles": pr, "bench": [[bench], []], "captain": "p1"})
		main.mnu.menu_root.visible = false
		await _wait(0.8)
		await _shot("subs")
		main.shp._open_shop()
		main.shp._buy("blade1")
		main.shp._refresh_inv()
		await _wait(0.4)
		await _hover((main.shp.inv_slots[0] as Control).get_global_rect().get_center())
		await _wait(0.8)
		await _shot("shop")
		main.shp._close_shop()
	if want.call("dock"):
		await _start(true)
		await _hover((main.hd.slots["w"]["box"] as Control).get_global_rect().get_center())
		await _shot("dock")

func _start(space: bool) -> void:
	var T = load("res://game/tuning.gd")
	gm._start_rounds(Array(str(o["a"]).split(",")), Array(str(o["b"]).split(",")), 1, 7, {"map": str(o["map"]), "player_slot": 1, "orders": false, "pace": T.SPACE.duplicate() if space else {}})
	for h in gm.heroes:
		if h != gm.player:
			h.ai = null
	gm.rounds.ready_now = true
	gm.rounds.phase_t = 3.0
	await _wait(0.3)
	gm.rounds.phase_t = 6.0
	var f: float = T.field
	var spots := [Vector2(-150, -120), Vector2(-60, 60), Vector2(-330, 20), Vector2(130, -60), Vector2(330, 90), Vector2(60, 190)]
	for i in 6:
		gm.heroes[i].position = spots[i] * f
	main.vw.cam.position = gm.player.position
	await _wait(0.6)

func _run() -> void:
	await _wait(0.3)
	if main.gmp != null:
		main.gmp.visible = false
	gm = main.gm
	var want := func(n: String) -> bool: return str(o["only"]) == "" or n in str(o["only"]).split(",")
	await _pages(want)
	if want.call("space"):
		await _start(false)
		await _shot("space_old")
		await _start(true)
		await _shot("space_new")
	await _start(str(o["space"]) == "1")
	var p = gm.player
	if want.call("core"):
		for q in [["a", [0.18, 0.0], 0], ["b", [0.62, 0.30], 0], ["c", [0.35, 0.80], 2]]:
			for i in 3:
				gm.heroes[i].position = Vector2(-40 - 60 * i, -60 + 80 * i) if q[2] == 0 or i < 2 else Vector2(-500, 0)
			for i in 3:
				gm.heroes[3 + i].position = Vector2(480, 90 * i - 90) if q[2] == 0 else Vector2(90, 90 * i - 90)
			await _wait(0.1)
			gm.rounds.obj.bar = (q[1] as Array).duplicate()
			await _wait(0.35)
			gm.rounds.obj.bar = (q[1] as Array).duplicate()
			await _wait(0.05)
			await _shot("core_" + q[0])
	if want.call("deny"):
		p.mana = 12.0
		main.inp._begin("r")
		await _wait(0.2)
		await _shot("deny_mana")
		p.mana = p.mana_max
		p.cds["q"] = 6.3
		main.inp._begin("q")
		await _wait(0.2)
		await _shot("deny_cd")
		main.inp.targeting = "r"
		p.stun = 1.6
		await _wait(0.2)
		await _shot("deny_stun")
		p.stun = 0.0
		p.cds["q"] = 0.0
	if want.call("packs"):
		gm.rounds.packs = []
		var k := 0
		for kind in ["heal", "mana", "might", "haste", "guard"]:
			gm.rounds.packs.append({"pos": p.position + Vector2(-420 + 210 * k, 260), "kind": kind, "t": 5.0, "sec": k})
			k += 1
		await _wait(0.6)
		await _shot("packs")
	if want.call("back"):
		for c in [["ok", 2600], ["poor", 180], ["go", 2600]]:
			p.gold = c[1]
			p.hp = 1.0
			gm.damage(gm.heroes[4], p, 900.0, "skill")
			await _wait(1.0)
			if c[0] == "go":
				gm.rounds.request_revive(p)
				await _wait(1.0)
			await _shot("back_" + c[0])
			p.revive_wait = true
			gm.rounds.request_revive(p)
			p.gold = 9000
			gm.rounds.request_revive(p)
			await _wait(3.6)
	if want.call("num"):
		gm.damage(p, gm.heroes[3], 140.0, "skill")
		gm.damage(gm.heroes[4], p, 90.0, "skill")
		gm.heroes[0].hp *= 0.5
		gm.heroes[5].hp *= 0.5
		gm.heroes[4].hp *= 0.5
		gm.heal(gm.heroes[2], gm.heroes[0], 120.0)
		gm.heal(gm.heroes[5], gm.heroes[4], 120.0)
		p.hp *= 0.6
		gm.heal(gm.heroes[2], p, 120.0)
		await _wait(0.16)
		await _shot("num")
	if want.call("end"):
		gm.heroes[0].hp = 1.0
		gm.damage(gm.heroes[4], gm.heroes[0], 500.0, "skill")
		await _wait(1.0)
		gm.rounds.score = [3, 1]
		gm.rounds.end_round(0, "全歼")
		await _wait(1.6)
		for i in 4:
			await _shot("end_%d" % i)
			await _wait(0.75)
		for h in gm.heroes:
			for q in ["atk", "w", "q", "r", "item"]:
				h.stat_add("by_" + q, randf_range(200, 4200))
				h.stat_add("dmg_hero", h.stats["by_" + q])
		await _wait(0.6)
		await _shot("end_card")
	quit()
