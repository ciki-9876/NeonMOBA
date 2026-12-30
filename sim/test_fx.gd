extends SceneTree
## 技能特效检查（无画面）：18 个英雄的右键、Q、R 逐个放一遍。
##   每个技能都有自己的画法（没有退回旧的圆环碎块）；放完以后所有特效件都还回池子，没有东西留在场上；声音文件都在。
## godot --headless --fixed-fps 60 --script res://sim/test_fx.gd
const C = preload("res://game/consts.gd")
const DB = preload("res://heroes_db.gd")
const FxSkills = preload("res://view/fx/fx_skills.gd")
var main: Node
var f := 0
var hi := 0
var si := 0
var t := 0
var fails := 0
var peak := 0
var seen := 0

func check(name: String, ok: bool, detail := "") -> void:
	if not ok:
		fails += 1
		print("FAIL %s%s" % [name, ("  (" + detail + ")") if detail != "" else ""])

func _initialize() -> void:
	OS.set_environment("NEON_VIEW3D", "1")
	GameSettings.classic_view = false
	main = load("res://main.tscn").instantiate()
	root.add_child(main)

func _start() -> void:
	var gm = main.gm
	main.mnu.menu_root.visible = false
	gm._start_rounds([DB.ORDER[hi], "aegis", "lumen"], ["anchor", "falcon", "tide"], 1, 7, {"map": "core_open"})
	gm.god = true
	for h in gm.heroes:
		h.ai = null
		h.god = true
	while gm.rounds.phase != "live":
		gm.step(gm.DT)

func _calm() -> void:
	var gm = main.gm
	var spots := [Vector2(-160, 260), Vector2(-250, 150), Vector2(-60, 390), Vector2(150, 230), Vector2(270, 150), Vector2(290, 330)]
	for i in gm.heroes.size():
		var h = gm.heroes[i]
		h.ctl_fire = false
		h.ctl_move = Vector2.ZERO
		h.interrupt()
		h.buffs = {}
		h.barrier = 0.0
		h.mark = 0.0
		h.charged = 0.0
		h.slow = 0.0
		h.silence = 0.0
		h.stun = 0.0
		h.position = spots[i]
		h.mana = h.mana_max
		for q in h.cds:
			h.cds[q] = 0.0
		h.kit.round_reset()

func _process(_d: float) -> bool:
	f += 1
	if f < 4:
		return false
	var gm = main.gm
	var fx = main.vw.fxl
	if f == 4:
		var miss := []
		for id in DB.ORDER:
			check("palette " + id, FxSkills.HEX.has(id))
			for s in ["w", "q", "r"]:
				if not main.vw.SND.has("%s_%s" % [id, s]):
					miss.append("%s_%s" % [id, s])
		check("every skill has its sound", miss.is_empty(), str(miss))
		for id in DB.ORDER:
			_scan_sfx(DB.HEROES[id]["skills"], id)
	if t == 0:
		if si == 0:
			_start()
		_calm()
		if gm.rounds.obj.get("bar") != null:
			gm.rounds.obj.bar = [0.0, 0.0]        # nobody wins the round while we look
		main.vw._clear_fx()
		main.vw.fsk.plain = 0
	elif t == 3:
		var h = gm.heroes[0]
		var s: String = ["w", "q", "r"][si]
		var aim: Vector2 = Vector2(180, 230) if h.sdef[s]["type"] != "ally" else gm.heroes[2].position
		h.face = (aim - h.position).angle()
		h.ctl_aim = aim
		seen = 0
		h._finish_cast(s, h.soft_target(s), aim, 1.0)
	elif t > 3:
		gm.hitstop = 0.0
		peak = maxi(peak, fx.live.size())
		seen = maxi(seen, fx.live.size())
	if t == 60 * 5:
		_calm()
	if t == 60 * 8:
		var name: String = "%s %s" % [DB.ORDER[hi], ["右键", "Q", "R"][si]]
		check(name + " 有自己的特效", main.vw.fsk.plain == 0 and seen >= 4, "件数 %d，退回旧画法 %d 次" % [seen, main.vw.fsk.plain])
		var left := []
		for e in fx.live:
			if e.on:
				left.append(e.key)
		check(name + " 放完没有残留", left.is_empty(), str(left))
		t = -1
		si += 1
		if si >= 3:
			si = 0
			hi += 1
			if hi >= DB.ORDER.size():
				check("pieces at once", peak < 160, str(peak))
				print("%d skills, most pieces at once %d, nodes in the pool %d" % [DB.ORDER.size() * 3, peak, fx.made])
				print("RESULT %s" % ("OK" if fails == 0 else "FAIL %d" % fails))
				quit(0 if fails == 0 else 1)
				return true
	t += 1
	return false

func _scan_sfx(v, id: String) -> void:
	if v is Dictionary:
		if str(v.get("do", "")) == "sfx":
			check("%s: sound %s" % [id, v["name"]], main.vw.SND.get(v["name"]) != null)
		for k in v:
			_scan_sfx(v[k], id)
	elif v is Array:
		for x in v:
			_scan_sfx(x, id)
