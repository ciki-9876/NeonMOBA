extends SceneTree
## 新画面（样片，GameSettings.fine_art）的无画面冒烟：同一个种子用现在的画面和新画面各跑完一张图，结果必须完全一样；中途来回切换不出错；
## 战队页的三个标签、单图结算的赢和输都能打开。godot --headless --fixed-fps 60 --script res://sim/smoke_fine.gd
const C = preload("res://game/consts.gd")
const Skins := preload("res://ui/kit/skins.gd")
var main: Node
var run := 0
var f := 0
var res := []
var fails := 0
var pages := 0

func ok(c: bool, what: String) -> void:
	print(("PASS " if c else "FAIL ") + what)
	if not c:
		fails += 1

func _initialize() -> void:
	GameSettings.path = "user://settings_smoke_fine.cfg"
	GameSettings.load_all()

func _process(_d: float) -> bool:
	if main == null:
		OS.set_environment("NEON_VIEW3D", "1")
		GameSettings.fine_art = run == 1
		main = load("res://main.tscn").instantiate()
		root.add_child(main)
		f = 0
		return false
	f += 1
	if run == 2:
		return _pages()
	var gm = main.gm
	if f == 3:
		main.mnu.menu_root.visible = false
		gm._start_rounds(["blade", "aegis", "lumen"], ["lumen", "blade", "aegis"], 1, 777, {"human": false, "map": "core_pillars"})
		Engine.time_scale = 5.0
	if f < 4:
		return false
	if run == 1 and f in [500, 560]:
		GameSettings.fine_art = f == 560
		main.vw.apply_look()
	if f == 200 and run == 1:
		ok(main.vw.fine != null and main.vw.fover != null and main.hd.skin != null, "arena, bars and HUD of the new look are up")
		ok(main.vw.hs.values().all(func(s): return s.has("rig")), "all six heroes have a skeleton")
	if run == 1 and f in [300, 330, 360]:            # another colour scheme in the middle of a fight
		GameSettings.fine_skin = {300: "sky", 330: "crimson", 360: "neon"}[f]
		main.hd._skin()
		ok(Skins.id == GameSettings.fine_skin and main.hd.skin.plate == Skins.f["plate"], "colours of the HUD: " + Skins.id)
	if f == 530 and run == 1:
		ok(Tok.AMBER == Color("FF9F43"), "today's look has today's colours")
		ok(main.vw.fine == null and main.hd.skin == null and main.vw.hs.values().all(func(s): return not s.has("rig")), "switched back to today's look in the middle of a match")
	if gm.state == C.S.END or f > 60000:
		var o := ""
		for h in gm.heroes:
			o += "%d/%d/%d/%d " % [h.kills, h.deaths, int(h.stats.get("dmg_hero", 0.0)), int(h.gold)]
		res.append("%s t=%.2f %s" % [str(gm.rounds.score), gm.t, o])
		print("run %d: %s" % [run, res[run]])
		run += 1
		Engine.time_scale = 1.0
		if run == 2:
			ok(res[0] == res[1], "the new look does not change the match")
			f = 0
			return false
		main.free()
		main = null
	return false

func _pages() -> bool:
	var gp = main.gmp
	match f:
		2: gp._sample("team")
		20:
			var t = main.lg.pg.fine_team
			ok(t != null and t.figs.size() == t.who.size() and t.who.size() >= 3, "战队页: everybody stands on the stage")
			for tab in ["grow", "rune", "attr"]:
				t._tab(tab)
			for pid in t.who:
				t.pick(str(pid))
			for sid in Skins.ORDER:                      # every colour scheme on the open page, from the GM panel
				gp._skin(str(sid))
				t = main.lg.pg.fine_team
				ok(Tok.AMBER == Skins.f["tok"]["AMBER"] and t.stage.look == Skins.f["team"], "战队页 in " + str(sid))
		24:
			var t = main.lg.pg.fine_team
			ok(main.lg.pg.sel == str(t.who[-1]) and is_instance_valid(t.panel), "picking a player and the three tabs")
		40:
			main.lg._set_tab("base")
		50:
			ok(main.lg.pg.fine_team.stage.render_target_update_mode == SubViewport.UPDATE_DISABLED, "the stage rests when the page is closed")
			gp._sample("win")
		70:
			ok(main.lg.bc.fine != null and is_instance_valid(main.lg.bc.fine.stage) and main.lg.bc.fine.stage.figs.size() == 3, "单图结算, won")
			gp._sample("lose")
		90:
			ok(main.lg.bc.fine.stage.figs.size() == 3, "单图结算, lost")
			for sid in Skins.ORDER:
				gp._skin(str(sid))
				ok(main.lg.bc.fine.look == Skins.f["lose"] and main.lg.bc.fine.stage.figs.size() == 3, "单图结算 in " + str(sid))
			main.lg.bc._ack_map()
		100:
			print("RESULT %s" % ("OK" if fails == 0 else "FAIL"))
			quit(0 if fails == 0 else 1)
			return true
	return false
