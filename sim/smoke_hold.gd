extends SceneTree
## 按住预览、松开释放（真实按键事件）：按下不放技能、松开才放、右键取消、被动不能按、3D 预览画得出来。
## godot --headless --fixed-fps 60 --script res://sim/smoke_hold.gd     （SHOTS=1 配 xvfb-run 会存图到 /tmp/hold_*.png）
const C = preload("res://game/consts.gd")
var main: Node
var f := 0
var step := 0
var fails := 0
var wait := 0
var shots := OS.get_environment("SHOTS") == "1"
var hero := OS.get_environment("HERO") if OS.get_environment("HERO") != "" else "ember"

func check(name: String, ok: bool, detail := "") -> void:
	if not ok:
		fails += 1
	print("%s %s%s" % ["ok  " if ok else "FAIL", name, ("  (" + detail + ")") if detail != "" else ""])

func _initialize() -> void:
	main = load("res://main.tscn").instantiate()
	root.add_child(main)

func key(k: Key, down: bool) -> void:
	var ev := InputEventKey.new()
	ev.keycode = k
	ev.physical_keycode = k
	ev.pressed = down
	Input.parse_input_event(ev)

func mouse(b: MouseButton, down: bool) -> void:
	var ev := InputEventMouseButton.new()
	ev.button_index = b
	ev.pressed = down
	ev.position = Vector2(820, 300)
	Input.parse_input_event(ev)

func shot(n: String) -> void:
	if shots:
		root.get_texture().get_image().save_png("/tmp/hold_%s_%s.png" % [hero, n])

func place() -> void:
	var gm = main.gm
	for i in gm.heroes.size():
		var h = gm.heroes[i]
		if h != gm.player:
			h.ai = null
			h.ctl_move = Vector2.ZERO
			h.ctl_fire = false
			h.position = [Vector2(0, 0), Vector2(-420, 120), Vector2(-300, 230), Vector2(120, -190), Vector2(260, -60), Vector2(330, -240)][i]
	gm.player.position = Vector2(-120, 60)
	gm.player.mana = gm.player.mana_max

func _process(_d: float) -> bool:
	f += 1
	var gm = main.gm
	var inp = main.inp
	if f == 5:
		main.mnu._hide_menu() if main.mnu.has_method("_hide_menu") else null
		gm._start_rounds([hero, "aegis", "tide"], ["anchor", "falcon", "lumen"], 1, 7, {"map": "core_pillars"})
		gm.god = true
		return false
	if f < 10:
		return false
	var p = gm.player
	if gm.rounds.phase == "buy":
		gm.rounds.ready_now = true
		return false
	wait -= 1
	if wait > 0:
		if step < 20:
			place()
		return false
	place()
	match step:
		0:
			wait = 70
		1:
			var m := InputEventMouseMotion.new()
			m.position = Vector2(820, 300)
			Input.parse_input_event(m)
			key(KEY_Q, true); wait = 20
		2:
			check("按住 Q：只预览，不释放", inp.targeting == "q" and p.cds["q"] <= 0.0 and not p.casting())
			check("预览有形状", not inp.preview().is_empty(), str(inp.preview().get("kind", "")))
			check("提示条说明松开会怎样", main.hd.hold_lbl.visible, main.hd.hold_lbl.text)
			var n := 0
			for q in main.vw.pv_pool if "pv_pool" in main.vw else []:
				if q.visible: n += 1
			if "pv_pool" in main.vw:                    # headless runs use the plain 2D presenter
				check("地面上画出了预览", n > 0, str(n))
			shot("q")
			key(KEY_Q, false); wait = 40
		3:
			check("松开 Q：放出去了", p.cds["q"] > 0.0 and inp.targeting == "")
			p.cds["q"] = 0.0
			key(KEY_Q, true); wait = 6
		4:
			mouse(MOUSE_BUTTON_RIGHT, true); wait = 4
		5:
			mouse(MOUSE_BUTTON_RIGHT, false); key(KEY_Q, false); wait = 20
		6:
			check("按住 Q 时点右键：取消，两个技能都没放", p.cds["q"] <= 0.0 and p.cds["w"] <= 0.0 and p.charging == "")
			key(KEY_E, true); wait = 4
		7:
			check("被动：按 E 没有预览，只有一句提示", inp.targeting == "" and "被动" in main.hd.deny_lbl.text, main.hd.deny_lbl.text)
			check("技能栏：被动的标签写「被动」", main.hd.slots["e"]["key"].text == "被动" and main.hd.slots["q"]["key"].text == "Q")
			key(KEY_E, false); key(KEY_R, true); wait = 20
		8:
			shot("r")
			key(KEY_Q, true); wait = 6
		9:
			check("按住 R 再按 Q：换成 Q", inp.targeting == "q")
			key(KEY_R, false); wait = 6
		10:
			check("松开旧的 R 不会放出去", p.cds["r"] <= 0.0 and inp.targeting == "q")
			key(KEY_ESCAPE, true); key(KEY_ESCAPE, false); wait = 4
		11:
			check("Esc 取消预览，不暂停", inp.targeting == "" and not gm.paused)
			key(KEY_Q, false); wait = 6
		12:
			mouse(MOUSE_BUTTON_RIGHT, true); wait = 45
		13:
			check("右键：蓄力的在蓄力，其他的在预览", p.charging == "w" if p.sdef["w"].has("charge") else inp.targeting == "w")
			shot("w")
			mouse(MOUSE_BUTTON_RIGHT, false); wait = 30
		14:
			if not p.sdef["w"].has("charge"):          # headless input cannot hold a real mouse button, so a charge ends at once
				check("松开右键：放出去了", p.cds["w"] > 0.0)
			print("RESULT %s" % ("OK" if fails == 0 else "FAIL %d" % fails))
			quit(1 if fails > 0 else 0)
			return true
	step += 1
	return false
