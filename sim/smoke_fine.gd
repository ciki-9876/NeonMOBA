extends SceneTree
## 新画面（样片，GameSettings.fine_art）的无画面冒烟：同一个种子用现在的画面和新画面各跑完一张图，结果必须完全一样；中途来回切换不出错；
## 战队页的三个标签、单图结算的赢和输都能打开。godot --headless --fixed-fps 60 --script res://sim/smoke_fine.gd
const Draft := preload("res://game/league/draft.gd")
const HeroesDB := preload("res://heroes_db.gd")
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
		gm._start_rounds(["blade", "aegis", "lumen"], ["ember", "frost", "tide"], 1, 777, {"human": false, "map": "core_pillars"})
		Engine.time_scale = 5.0
	if f < 4:
		return false
	if run == 1 and f in [500, 560]:
		GameSettings.fine_art = f == 560
		main.vw.apply_look()
	if f == 200 and run == 1:
		ok(main.vw.fine != null and main.vw.fover != null and main.hd.skin != null, "arena, bars and HUD of the new look are up")
		ok(main.vw.hs.values().all(func(s): return s.has("rig")), "all six heroes have a skeleton")
	if run == 1 and f == 300:
		ok(Skins.id == "night" and main.hd.skin.plate == Skins.f["plate"], "the HUD wears 黑黄")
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
			ok(Tok.AMBER == Skins.f["tok"]["AMBER"] and t.stage.look == Skins.f["team"], "战队页 in 黑黄")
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
			ok(main.lg.bc.fine.look == Skins.f["lose"], "单图结算 in 黑黄")
			main.lg.bc._ack_map()
		100:
			gp._sample("draft")
		102:
			_draft()
			for tab in ["calendar", "base", "rivals", "schedule", "table", "stats", "finance", "news", "notes", "people", "market"]:
				ok(load("res://ui/fine/dress.gd").PAGES.has(tab), "%s has a pattern of its own" % tab)
				main.lg._set_tab(tab)
		112:
			_dress()
			print("RESULT %s" % ("OK" if fails == 0 else "FAIL"))
			quit(0 if fails == 0 else 1)
			return true
	return false

## 禁选 and 对阵: the page follows the draft step by step, a click chooses, the button locks, and the last pick opens 对阵
func _draft() -> void:
	var lg = main.lg
	var bc = lg.bc
	var pg = bc.pages.get("draft")
	ok(bc.stage == "draft" and pg != null and pg.alive() and pg.tiles.size() == HeroesDB.ORDER.size(), "禁选页: all heroes stand in the row")
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var n := 0
	while not Draft.done(lg.cur["draft"]) and n < 40:
		n += 1
		var d: Dictionary = lg.cur["draft"]
		if int(Draft.current(d)[1]) != lg.human_side:
			lg._ai_step()
			continue
		var before: int = int(d["step"])
		ok(bc.t_active and bc.t_left > 0.0, "step %d: the clock runs for us" % before)
		var free: Array = Draft.available(d, lg.human_side, str(Draft.current(d)[0]))
		for h in pg.state["gone"]:                                  # what is gone cannot be chosen
			pg._click(str(h))
			ok(bc.sel != str(h), "%s is gone" % h)
		var id := str(free[rng.randi() % free.size()])
		pg._over(id)
		pg._click(id)
		ok(bc.sel == id and pg.go.visible, "%s is chosen" % id)
		pg._out(id)
		bc._lock()
		ok(int(lg.cur["draft"]["step"]) == before + 1 and (not pg.alive() or pg.state["gone"].has(id)), "%s is locked" % id)
	var vs = bc.pages.get("versus")
	ok(not pg.alive() and vs != null and vs.alive() and vs.figs.size() == 6, "对阵页: six heroes stand opposite each other")
	lg._back_to_hub()
	ok(not vs.alive(), "the page is gone with the series")

## 暗纹和边框: every kind of page has its ground, cards are dressed, and today's look takes all of it off again
func _dress() -> void:
	var lg = main.lg
	var Dress = load("res://ui/fine/dress.gd")
	var win: Control = lg.shell.pc["win"]
	ok(win.material == Dress.mat and Dress.mat != null, "the window has its ground")
	var n := [0, 0]
	_count(win, Dress.mat, n)
	ok(n[0] >= 1, "%d boxes are dressed (the parts of an app are plain, only the ground has the pattern)" % n[0])
	GameSettings.fine_art = false
	main.vw.apply_look()
	n = [0, 0]
	_count(main, Dress.mat, n)
	ok(n[0] == 0, "today's look has none of it (%d left)" % n[0])
	GameSettings.fine_art = true
	main.vw.apply_look()
	ok(win.material == Dress.mat, "and back")

func _count(n: Node, m: Material, out: Array) -> void:
	if n is CanvasItem and (n as CanvasItem).material == m:
		out[0] += 1
	for c in n.get_children():
		_count(c, m, out)
