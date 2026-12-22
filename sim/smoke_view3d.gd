extends SceneTree
## 3D 对战画面的无画面冒烟：同一个种子分别用 2D 和 3D 画面跑完一张图（每帧都走画面代码），结果必须完全一样；
## 中途切换「经典像素画面」不出错。godot --headless --fixed-fps 60 --script res://sim/smoke_view3d.gd
const C = preload("res://game/consts.gd")
var main: Node
var run := 0
var f := 0
var res := []

func _start() -> void:
	OS.set_environment("NEON_VIEW3D", "1" if run == 1 else "")
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	f = 0

func _process(_d: float) -> bool:
	if main == null:
		_start()
		return false
	f += 1
	var gm = main.gm
	if f == 3:
		main.mnu.menu_root.visible = false
		gm._start_rounds(["drift", "aegis", "seer"], ["blade", "anchor", "banner"], 1, 4242, {"human": false, "map": "core_gate"})
		Engine.time_scale = 5.0
	if f < 4:
		return false
	if run == 1 and f in [600, 700]:
		GameSettings.classic_view = f == 600
		main.vw.apply_style()
	if gm.state == C.S.END or f > 60000:
		var o := ""
		for h in gm.heroes:
			o += "%d/%d/%d/%d " % [h.kills, h.deaths, int(h.stats.get("dmg_hero", 0.0)), int(h.gold)]
		res.append("%s t=%.2f %s" % [str(gm.rounds.score), gm.t, o])
		print("run %d: %s" % [run, res[run]])
		if run == 1:
			check_done()
			return true
		run = 1
		Engine.time_scale = 1.0
		main.free()
		main = null
	return false

func check_done() -> void:
	var ok: bool = res[0] == res[1] and main.vw.has_method("apply_style") and main.vw._built
	print("%s the 3D picture does not change the match" % ("PASS" if ok else "FAIL"))
	print("RESULT %s" % ("OK" if ok else "FAIL"))
