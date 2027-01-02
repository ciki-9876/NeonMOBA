extends SceneTree
## godot --headless --script res://sim/test_passives.gd
## 走真实技能解释器和 Match 结算，不直接调用被动效果。每例一局，避免前一例残留。
const MatchT = preload("res://game/match.gd")
const DB = preload("res://heroes_db.gd")
const DT := MatchT.DT
var g
var h
var ally
var other
var foe
var foe2
var count := 0
var fails := 0

func check(label: String, ok: bool) -> void:
	count += 1
	if not ok:
		fails += 1
	print("ok " if ok else "FAIL ", h.hid, " ", label)

func fresh(id: String, human := true) -> void:
	g._start_rounds([id, "blade", "drift"], ["aegis", "anchor", "rail"], 1, 216, {"human": human, "map": "core_open"})
	h = g.heroes[0]
	ally = g.heroes[1]
	other = g.heroes[2]
	foe = g.heroes[3]
	foe2 = g.heroes[4]
	for i in 6:
		var u = g.heroes[i]
		u.ai = null
		u.inv = []
		u.recalc()
		u.hp = u.max_hp
		u.mana = u.mana_max
		u.invuln = 0.0
		u.position = Vector2(-700 + 120 * i, 690)
	h.position = Vector2.ZERO
	ally.position = Vector2(0, 120)
	foe.position = Vector2(120, 0)
	foe.max_hp = 5000.0
	foe.hp = foe.max_hp

func step(n: int) -> void:
	for i in n:
		g.t += DT
		for unit in g.heroes:
			unit.update(DT)
			unit.kit.tick_world(DT)
		g._update_bolts(DT)

func cast(s: String, aim: Vector2, target = null, charge := 1.0) -> void:
	h._finish_cast(s, target, aim, charge)

func hit(target) -> void:
	var info := {"proc": false, "bonus": 0.0, "ls": 0.0}
	h.kit.on_attack_fire(null, info)
	h.attack_hit(target, 20.0, info)

func procs() -> int:
	return int(h.stats.get("e_proc", 0))

func metric(key: String) -> float:
	return float(h.stats.get(key, 0.0))

func _initialize() -> void:
	g = MatchT.new()
	root.add_child(g)
	for id in DB.ORDER:
		fresh(id)
		var tip: String = h.kit.tip("e")
		check("E 有说明且不可主动释放", tip.length() > 18 and not tip.contains("{") and h.press("e") != "")
		if id not in ["drift", "blade"]:
			check("无常驻数值或光环", not h.sdef["e"].has("passive") and procs() == 0)
	_tanks()
	_carries()
	_support()
	_regression()
	print("RESULT ", "OK" if fails == 0 else "FAIL", " checks=", count, " failures=", fails)
	g.free()
	quit(1 if fails else 0)

func _tanks() -> void:
	fresh("aegis")
	ally.hp -= 250
	h.hp -= 250
	cast("q", ally.position, ally)
	check("只有护盾不触发", procs() == 0)
	cast("w", foe.position)
	step(13)
	check("冲锋后双人回血", procs() == 1 and is_equal_approx(metric("e_heal"), 200))
	fresh("aegis")
	cast("q", ally.position, ally)
	ally.position = Vector2(-900, 0)
	cast("r", h.position)
	check("誓约越界", procs() == 0)

	fresh("anchor")
	foe.position.x = 550
	hit(foe)
	check("无钩无追击", procs() == 0)
	cast("w", foe.position)
	step(35)
	hit(foe)
	hit(foe)
	check("拉回后一次补击和护盾", procs() == 1 and h.barrier == 160 and metric("by_e") > 0)
	fresh("anchor")
	cast("w", foe.position)
	step(20)
	hit(foe)
	check("贴脸短钩不算远拉", procs() == 0)

	fresh("frost")
	cast("w", foe.position)
	step(10)
	hit(foe)
	check("已有定身不续控", foe.has_buff("root") and procs() == 0)
	step(65)
	hit(foe)
	check("留下减速后补定身", foe.has_buff("root") and procs() == 1)
	foe.cleanse(false)
	check("可驱散", not foe.has_buff("root"))

	fresh("rail")
	cast("w", foe.position)
	step(20)
	check("短冲无回收", procs() == 0)
	fresh("rail")
	foe.position.x = 540
	cast("w", foe.position)
	step(20)
	check("长冲命中回蓝并成盾", procs() == 1 and metric("e_mana") == 30 and h.barrier > 0)
	fresh("rail")
	foe.position.y = 520
	cast("w", Vector2(540, 0))
	step(20)
	check("长冲落空", procs() == 0)

	fresh("breakwater")
	ally.hp -= 220
	ally.slow = 1.0
	foe.position.x = 720
	cast("w", h.position)
	check("堤门只护人", procs() == 0)
	fresh("breakwater")
	ally.hp -= 220
	ally.slow = 1.0
	cast("w", h.position)
	check("堤门同时控敌护人", procs() == 1 and ally.slow == 0 and metric("e_heal") == 115)

	fresh("bedrock")
	cast("q", h.position)
	g.damage(foe, h, 50, "skill", "pure")
	step(2)
	check("部分吸收", procs() == 0 and h.barrier > 0)
	g.damage(foe, h, h.barrier / h.dmg_taken_mult() + 1.0, "skill", "pure")
	step(2)
	check("敌方破盾反震", procs() == 1 and foe.has_buff("root") and metric("by_e") > 0)
	fresh("bedrock")
	cast("q", h.position)
	step(250)
	check("自然到期不反震", procs() == 0 and h.barrier == 0.0)

func _carries() -> void:
	fresh("ember")
	cast("w", foe.position, null, 0.3)
	step(12)
	cast("q", foe.position)
	step(35)
	check("蓄力不足", procs() == 0)
	fresh("ember")
	cast("w", foe.position)
	step(12)
	foe.position.x = 600
	cast("q", foe.position)
	step(35)
	check("离开火种", procs() == 0)
	fresh("ember")
	h.inv = ["hero3b"]
	h.recalc()
	cast("w", foe.position)
	step(12)
	cast("r", foe.position)
	step(135)
	var want: float = 135 * h.pow_mult() * g.def_mult(foe.mr_val())
	check("初击只引燃一次，E 独立归因", procs() == 1 and is_equal_approx(metric("by_e"), want) and metric("by_r") > want)
	fresh("ember")
	cast("r", foe.position)
	step(66)
	cast("w", foe.position)
	step(75)
	check("陨星持续伤害不能引燃", procs() == 0)

	fresh("falcon")
	cast("w", foe.position)
	step(20)
	check("近距离狙击", procs() == 0)
	fresh("falcon")
	foe.position.x = 980
	cast("w", foe.position)
	h.position.x = 720
	step(16)
	check("按射击原点判距", procs() == 1 and h.barrier > 0 and h.buff_v("as") == 45)
	step(190)
	check("鹰眼到期", not h.has_buff("as") and h.barrier == 0)

	fresh("cinderline")
	cast("r", foe.position)
	step(16)
	check("单人双伤去重", procs() == 0 and metric("by_r") > 0)
	fresh("cinderline")
	foe2.position = Vector2(420, 0)
	g.heroes[5].position = Vector2(700, 0)
	cast("w", foe.position)
	step(20)
	var pair: float = 95 * (g.def_mult(foe.armor_val()) + g.def_mult(foe2.armor_val())) * h.pow_mult()
	check("贯穿三人只奖前两人", procs() == 1 and is_equal_approx(metric("by_e"), pair))

	fresh("downpour")
	hit(foe)
	hit(foe)
	check("站桩无补射", procs() == 0)
	cast("w", Vector2(-220, 0))
	step(12)
	hit(foe)
	check("翻滚换位补射", procs() == 1 and metric("by_e") > 0)
	fresh("downpour")
	hit(foe)
	h.position.x = -200
	hit(foe2)
	check("换目标中断", procs() == 0)

func _support() -> void:
	fresh("lumen")
	h.hp -= 200
	cast("w", ally.position, ally)
	check("过量治疗不折光", procs() == 0)
	fresh("lumen")
	ally.hp *= 0.25
	h.hp -= 200
	cast("w", ally.position, ally)
	check("危急治疗传递", procs() == 1 and metric("e_heal") == 105)
	fresh("seer")
	ally.position.y = 750
	cast("w", foe.position)
	step(20)
	check("附近无队友", procs() == 0)
	fresh("seer")
	cast("w", foe.position)
	step(20)
	check("定身护队友不护自己", procs() == 1 and ally.barrier == 175 and h.barrier == 0)

	fresh("tide")
	ally.slow = 1.5
	cast("q", foe.position)
	foe.position.x = 740
	step(34)
	check("空漩涡", procs() == 0)
	foe.position.x = 120
	step(39)
	check("入场后解慢并加速", procs() == 1 and ally.slow == 0 and ally.has_buff("haste"))
	step(115)
	check("多拍去重", procs() == 1)

	fresh("echo")
	ally.hp -= 250
	cast("w", ally.position, ally)
	hit(foe)
	check("缺沉默", procs() == 0)
	cast("q", foe.position)
	step(10)
	hit(foe)
	check("链接沉默后回声", procs() == 1 and metric("e_heal") == 130 and metric("e_mana") == 40)
	fresh("echo")
	cast("w", ally.position, ally)
	step(250)
	foe.silence = 1
	hit(foe)
	check("链接过期", procs() == 0)

	fresh("harborlight")
	ally.hp *= 0.4
	cast("w", ally.position, ally)
	check("空驱散", procs() == 0)
	fresh("harborlight")
	ally.hp *= 0.4
	ally.mana -= 90
	ally.add_buff("root", 1.0)
	cast("w", ally.position, ally)
	check("实驱散后补给", procs() == 1 and metric("e_heal") == 120 and metric("e_mana") == 45)
	fresh("banner")
	ally.position.y = 640
	cast("w", h.position)
	step(38)
	check("单人守旗", procs() == 0)
	ally.position.y = 150
	ally.mana -= 100
	ally.slow = 1.5
	step(32)
	check("增援入旗同拍交战", procs() == 1 and metric("e_mana") >= 100 and ally.slow == 0)
	step(180)
	check("同旗不重复", procs() == 1)

func _regression() -> void:
	fresh("drift")
	cast("w", foe.position)
	hit(foe)
	check("保留感电连锁", foe.charged > 0 and metric("by_e") > 0)
	fresh("blade")
	cast("w", Vector2(220, 0))
	step(20)
	var cd: float = h.cds["w"]
	hit(foe)
	check("保留血印处决", foe.mark == 0 and metric("by_e") > 0 and h.cds["w"] < cd)
	fresh("frost")
	foe.slow = 1.0
	foe.add_barrier(500, 1.0)
	hit(foe)
	check("全吸收不触发", procs() == 0)
	fresh("downpour")
	hit(foe)
	h.respawn(Vector2(-180, 0))
	hit(foe)
	check("复活清空窗口", procs() == 0)
	fresh("frost")
	foe.slow = 10.0
	hit(foe)
	foe.cleanse(false)
	foe.slow = 10.0
	h._item_cast("r")
	hit(foe)
	check("一次横扫和接连普攻不连续封冻", procs() == 1 and not foe.has_buff("root"))
	step(241)
	hit(foe)
	check("内置冷却走完可重触发", procs() == 2 and foe.has_buff("root"))
	fresh("seer")
	ally.add_barrier(600, 5.0)
	cast("w", foe.position)
	step(20)
	check("不冒领旧强盾", ally.barrier == 600 and procs() == 0)
	fresh("seer")
	ally.add_buff("grievous", 4.0, 0.4)
	cast("w", foe.position)
	step(20)
	check("重伤压低 E 盾", is_equal_approx(ally.barrier, 105))
	fresh("bedrock")
	cast("q", h.position)
	g.damage(foe, h, 10000, "skill", "pure")
	step(2)
	check("击倒不反震", h.dead and procs() == 0)
	fresh("falcon")
	foe.position.x = 980
	cast("w", foe.position)
	h.respawn(Vector2.ZERO)
	step(20)
	check("旧飞行物保留主动但不跨命触发 E", procs() == 0 and metric("by_w") > 0)
	fresh("falcon", false)
	foe.position.x = 980
	cast("w", foe.position)
	step(18)
	check("非玩家也生效", not h.is_player and procs() == 1)
