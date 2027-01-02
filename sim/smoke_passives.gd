extends SceneTree
## 通过 main.tscn 的真实 GM 抽屉、Q 按下/松开和虚拟控制器验证。
const DB = preload("res://heroes_db.gd")
var app
var panel
var gm
var frame := 0
var failures := 0

func check(label: String, ok: bool) -> void:
	print("ok " if ok else "FAIL ", label)
	if not ok:
		failures += 1

func _initialize() -> void:
	GameSettings.path = "user://settings_e.cfg"
	app = load("res://main.tscn").instantiate()
	root.add_child(app)

func click(label: String) -> void:
	for b in panel.body.find_children("*", "Button", true, false):
		if b.text == label and not b.disabled:
			b.pressed.emit()
			return
	check("按钮 " + label, false)

func trial(on: bool, mode := 0) -> Array:
	panel.opts["hero"] = DB.ORDER.find("frost")
	panel.opts["mode"] = mode
	panel.opts["map"] = panel.ALL_MAPS.find("core_open")
	panel.open("match")
	click("新被动 · 同种子" if on else "对照 · 关闭新版被动")
	var ids: Array = gm.heroes.map(func(u): return u.hid)
	check(str(ids), gm.player.hid == "frost" and gm.seed_used == 216 and gm.autopilot == (mode == 1))
	check("双方开关相同", gm.heroes.all(func(u): return not u.sdef["e"].has("rule") or u.kit.passive.enabled == on))
	gm.rounds.ready_now = true
	for i in 1200:
		if gm.rounds.phase == "live":
			break
		gm.step(gm.DT)
	check("进入对局", gm.rounds.phase == "live")
	return ids

func exercise(on: bool) -> Array:
	var ids := trial(on)
	for u in gm.heroes:
		u.ai = null
		u.ctl_move = Vector2.ZERO
		u.ctl_fire = false
	var p = gm.player
	var foe = gm.heroes[3]
	p.position = Vector2.ZERO
	foe.position = Vector2(110, 0)
	foe.invuln = 0
	var key := InputEventKey.new()
	key.physical_keycode = KEY_Q
	key.pressed = true
	app.inp._unhandled_input(key)
	check("Q 进入预览", app.inp.targeting == "q")
	key.pressed = false
	app.inp._unhandled_input(key)
	p.ctl_aim = foe.position
	p.ctl_fire = true
	for i in 28:
		gm.step(gm.DT)
	check("两组 Q 均减速且普攻命中", foe.slow > 0.0 and p.stats.get("atk_hit", 0) > 0)
	check("封冻只在实验组生效", foe.has_buff("root") == on and p.stats.get("e_proc", 0) == int(on))
	panel.open("live")
	var found := false
	for label in panel.body.find_children("*", "Label", true, false):
		if label.text.contains("封冻") and label.text.contains("触发 %d 次" % int(on)):
			found = true
	check("GM 局内记录", found and panel.body.get_combined_minimum_size().x <= panel.W - 24)
	panel.close()
	return ids

func _process(_delta: float) -> bool:
	frame += 1
	if frame < 5:
		return false
	panel = app.gmp
	gm = app.gm
	panel.open("check")
	click("去测")
	check("待测直达", gm.player.hid == "frost" and gm.seed_used == 216)
	var a := exercise(true)
	var b := exercise(false)
	check("同阵容", a == b)
	trial(true, 1)
	for i in 900:
		gm.step(gm.DT)
	var total := 0
	for u in gm.heroes:
		total += int(u.stats.get("e_proc", 0))
		print("AI ", u.hid, " E=", u.stats.get("e_proc", 0), " damage=", u.stats.get("by_e", 0))
	check("托管实战有触发", total > 0)
	print("RESULT ", "OK" if failures == 0 else "FAIL", " failures=", failures)
	quit(1 if failures > 0 else 0)
	return true
