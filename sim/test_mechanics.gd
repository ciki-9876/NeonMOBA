extends SceneTree
## godot --headless --script res://sim/test_mechanics.gd [-- --export]
const Registry = preload("res://game/mechanics.gd")
const Data = preload("res://game/mechanic_catalog.gd")
const MatchT = preload("res://game/match.gd")
const Items = preload("res://items_db.gd")
const Heroes = preload("res://heroes_db.gd")
var fails := 0
var files := {}

func check(label: String, ok: bool) -> void:
	print("ok " if ok else "FAIL ", label)
	if not ok:
		fails += 1

func binding(source: String) -> bool:
	var bits := source.split("#")
	if not files.has(bits[0]):
		files[bits[0]] = FileAccess.get_file_as_string("res://" + bits[0])
	if files[bits[0]] == "":
		return false
	return bits.size() == 1 or files[bits[0]].contains("func " + bits[1] + "(")

func _initialize() -> void:
	var book := Registry.build()
	var errors := Registry.validate(book)
	for error in errors:
		print("FAIL ", error)
	check("全库校验", errors.is_empty())
	var groups := {"direct":0, "wire":0, "engine":0}
	var missing := []
	for id in book.terms:
		var t = book.terms[id]
		groups[t.status] += 1
		if not binding(t.source):
			missing.append(t.source)
	for key in Data.SPECIAL:
		if not binding(Data.SPECIAL[key][3]):
			missing.append(Data.SPECIAL[key][3])
	print("schema=", book.schema, " terms=", book.terms.size(), " status=", groups, " records=", book.records.size(),
		" heroes=", book.heroes.size(), " items=", Items.ORDER.size(), " special=", Data.SPECIAL.size())
	check("引用函数存在 " + str(missing), missing.is_empty())
	check("五槽含普攻与全部装备", book.records.size() == Heroes.ORDER.size() * 5 + Items.ORDER.size())
	var r: Dictionary = book.records
	var rules := {}
	var fields := {}
	for key in r:
		if r[key].has("rule"):
			rules[r[key].rule] = true
		if key.begins_with("item/"):
			for op in r[key].operations:
				fields[op.field] = true
	check("全部被动规则与特殊字段有实例", rules.size() == Data.RULES.size() and fields.size() == Data.SPECIAL.size())
	check("含强驱散与放逐", "stun" in r["hero/seer/r"].counters and "banish" in r["hero/seer/r"].provides)
	check("普通驱散不解眩晕", "stun" not in r["hero/harborlight/w"].counters and "silence" in r["hero/harborlight/w"].counters)
	check("追踪二级延迟区", "pulse" in r["hero/ember/r"].provides and "stun" in r["hero/ember/r"].provides)
	check("射弹穿透与非贯穿", "pierce" in r["hero/cinderline/w"].provides and "pierce" not in r["hero/cinderline/r"].provides)
	check("物理和法术同槽", "phys" in r["hero/cinderline/r"].provides and "magic" in r["hero/cinderline/r"].provides)
	check("生命缩放与纯伤", "hp" in r["hero/anchor/w"].benefits and "pure" in r["hero/anchor/w"].provides)
	check("手写连锁与血印", "arc" in r["hero/drift/e"].provides and "mark" in r["hero/blade/e"].requires)
	check("寒流芯片提供减速", "slow" in Registry.links(r["item/chip4d"], r["hero/frost/e"]).supports)
	check("重伤可压护盾与治疗", "barrier" in Registry.links(r["item/core4d"], r["hero/seer/q"]).counters and "heal" in Registry.links(r["item/core4d"], r["hero/lumen/w"]).counters)
	check("韧性应对封冻", "root" in Registry.links(r["item/boots4b"], r["hero/frost/e"]).counters)
	check("蓄力装备与英雄交集", "charge" in Registry.links(r["hero/falcon/w"], r["item/scope4d"]).supports)
	check("同族两个分支不同能力", "heal_splash" in r["item/beacon4a"].provides and "heal_splash" not in r["item/beacon4b"].provides)
	check("反查带牵引英雄", "hero/anchor/w" in Registry.find(book, "provides", "pull", "hero/"))
	check("不向 BP 提供未接线机制", Registry.find(book, "provides", "zone_leave").is_empty())
	var context := Registry.context(book, "twin_rails", ["frost", "tide"], ["harborlight"])
	check("双轨场景可追溯双方条件与反制", context.map.long_map and "hero/tide/q" in context.ally.tide.provides.slow and "hero/harborlight/w" in context.enemy.harborlight.counters.root)
	check("无效地图或重复阵容不推断", Registry.context(book, "missing", [], []).is_empty() and Registry.context(book, "core_open", ["echo","echo"], []).is_empty())
	_negative(book)
	_live()
	if OS.get_cmdline_user_args().has("--export") and fails == 0:
		var path := "user://mechanics-v1.json"
		var out := FileAccess.open(path, FileAccess.WRITE)
		if out != null:
			out.store_string(JSON.stringify(book, "\t", true, true))
			out.close()
			var readback = JSON.parse_string(FileAccess.get_file_as_string(path))
			var problems := Registry.validate(readback) if readback is Dictionary else ["not a dictionary"]
			if not problems.is_empty():
				print("roundtrip: ", problems.slice(0, 6))
			check("JSON 可回读且再次校验", problems.is_empty())
			print(ProjectSettings.globalize_path(path))
		else:
			check("写出 JSON", false)
	print("RESULT ", "OK" if fails == 0 else "FAIL", " failures=", fails)
	quit(1 if fails > 0 else 0)

func _negative(book: Dictionary) -> void:
	var bad := book.duplicate(true)
	var row: Dictionary = bad.records["hero/frost/e"]
	check("拒绝重名", not Registry.register_term(bad, "slow", bad.terms.slow))
	check("登记独立扩展", Registry.register_term(bad, "sample_slow", bad.terms.slow))
	check("拒绝重复记录", not Registry.register_record(bad, "hero/frost/e", row))
	check("可登记独立记录", Registry.register_record(bad, "sample/slow", row))
	row.provides.append("shield_layers")
	check("拒绝未来能力冒充实装", not Registry.register_record(bad, "sample/fake", row))
	row.provides.pop_back()
	row.requires.append("unknown")
	check("拒绝未知依赖", not Registry.validate(bad).is_empty())
	row.requires.pop_back()
	bad.records["item/chip4d"].operations.clear()
	check("拒绝装备字段缺失", not Registry.validate(bad).is_empty())
	bad = book.duplicate(true)
	bad.records.erase("hero/falcon/q")
	check("拒绝漏槽", not Registry.validate(bad).is_empty())
	bad = book.duplicate(true)
	bad.records["item/chip4d"].operations[0].value[0] = 0.99
	check("拒绝篡改实值", not Registry.validate(bad).is_empty())
	bad = book.duplicate(true)
	bad.terms.zone_enter.status = "direct"
	check("拒绝擅自提升支持等级", not Registry.validate(bad).is_empty())
	check("原表未污染", Registry.validate(book).is_empty())

func _live() -> void:
	var g = MatchT.new()
	root.add_child(g)
	g._start_rounds(["aegis", "frost", "ember"], ["blade", "drift", "seer"], 1, 216, {"map":"core_open"})
	var a = g.heroes[0]
	var base := Registry.skill(a.hid, "w", a.sdef.w)
	a.inv = ["hero2a"]
	a.recalc()
	var chip := Registry.skill(a.hid, "w", a.sdef.w)
	check("英雄芯片实际改变 W 的冷却和嵌套眩晕", is_equal_approx(base.cadence.cooldown - chip.cadence.cooldown, 3.0) and is_equal_approx(chip.operations[2].dur - base.operations[2].dur, 0.4))
	var f = g.heroes[1]
	var foe = g.heroes[3]
	f.inv = ["chip4d"]
	f.recalc()
	f.attack_hit(foe, 30.0, {})
	var report := Registry.observe(f.stats, 15.0)
	check("真实装备先减速，霜铠同次普攻封冻", foe.slow > 0.0 and foe.has_buff("root") and report.triggers == 1 and report.e_root == 1)
	check("单位换算样例，非实测战斗频率", report.per_min == 4.0 and report.per_trigger.e_root == 1.0 and Registry.observe({}, 0).is_empty())
	g.free()
