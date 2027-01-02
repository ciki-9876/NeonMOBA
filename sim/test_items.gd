extends SceneTree
## The item trees (docs/design/装备分叉升级.md): shape of the data, buying, undo, selling, every item effect, both build plans of
## every hero. godot --headless --script res://sim/test_items.gd      prints PASS/FAIL lines, exit code 1 on any failure
const MatchT = preload("res://game/match.gd")
const Tune = preload("res://game/tuning.gd")   # global attack-speed / attack-damage multipliers (2026-11-27)
const ItemsDB = preload("res://items_db.gd")
const HeroesDB = preload("res://heroes_db.gd")
const Builds = preload("res://game/builds.gd")
var gm: MatchT
var fails := 0
var a      # aegis, tank
var s      # lumen, healer
var d      # drift, ranged carry
var e      # frost, the other side
var used := {}      # special keys a test has looked at

func check(name: String, ok: bool, info := "") -> void:
	print(("PASS " if ok else "FAIL ") + name + ("" if info == "" else "  (" + info + ")"))
	if not ok:
		fails += 1

## a number of an item effect, so tuning an item does not break its test
func num(id: String, key: String, i := -1) -> float:
	var v = ItemsDB.DB[id]["special"][key]
	return float(v[i]) if i >= 0 else float(v)

func near(x: float, y: float, eps := 0.01) -> bool:
	return absf(x - y) <= eps * maxf(1.0, absf(y))

func _initialize() -> void:
	gm = MatchT.new()
	root.add_child(gm)
	_data()
	_plans()
	gm._start_rounds(["aegis", "lumen", "drift"], ["frost", "seer", "ember"], 1, 7, {"human": false, "map": "core_open"})
	a = gm.heroes[0]
	s = gm.heroes[1]
	d = gm.heroes[2]
	e = gm.heroes[3]
	_base()
	_shop()
	_attack_items()
	_skill_items()
	_support_items()
	_defence_items()
	_adapt_transitions()
	_hero_items()
	_every_special_tested()
	gm.rounds.obj.r = null
	_whole_match()
	gm.rounds.obj.r = null
	gm._clear_world()
	gm.free()
	print("RESULT %s (%d failed)" % ["OK" if fails == 0 else "FAILED", fails])
	quit(1 if fails > 0 else 0)

## puts exactly these items on and starts from a clean hero
func wear(h, ids: Array) -> void:
	h.inv = ids.duplicate()
	h.recalc()
	for id in ids:
		for k in ItemsDB.DB[id]["special"]:
			used[k] = true
	h.hp = h.max_hp
	h.mana = h.mana_max
	h.barrier = 0.0
	h.buffs = {}
	h.stun = 0.0
	h.slow = 0.0
	h.silence = 0.0
	h.burn = {}
	h.regen_buffs = []
	h.dead = false

func clean() -> void:
	for h in gm.heroes:
		wear(h, [])

# ------------------------------------------------------------ data
func _data() -> void:
	var bad := []
	var names := {}
	for f in ItemsDB.FAM_ORDER:
		for n in ItemsDB.NODES:
			if not ItemsDB.DB.has(str(f) + str(n)):
				bad.append("missing " + str(f) + str(n))
	for id in ItemsDB.ORDER:
		var it: Dictionary = ItemsDB.DB[id]
		var lv: int = int(it["lv"])
		if (it["to"] as Array).size() != [0, 2, 2, 1, 0][lv]:
			bad.append("%s has %d ways up" % [id, it["to"].size()])
		if (lv == 1) != (str(it["from"]) == "") or (lv > 1 and int(ItemsDB.DB[it["from"]]["lv"]) != lv - 1):
			bad.append("%s comes from %s" % [id, it["from"]])
		var c := 0
		for i in lv:
			c += int(ItemsDB.STEP[i])
		if int(it["cost"]) != c or int(it["step"]) != int(ItemsDB.STEP[lv - 1]):
			bad.append("%s price" % id)
		if names.has(it["name"]):
			bad.append("two items called " + str(it["name"]))
		names[it["name"]] = true
		if lv == 4:          # the last step keeps the effect of level 3 and makes the item stronger
			for k in ItemsDB.DB[it["from"]]["special"]:
				if not (it["special"] as Dictionary).has(k):
					bad.append("%s loses %s" % [id, k])
		for k in it["special"]:
			if not gm.Builds.ItemsDB.DB.is_empty() and k != "shard" and not (load("res://hero.gd").SP0 as Dictionary).has(k):
				bad.append("%s: unknown effect %s" % [id, k])
	check("13 families of 11 nodes: 1 -> 2 choices -> 2 choices each -> 4 different level 4 items", bad.is_empty() and ItemsDB.ORDER.size() == 13 * 11, str(bad))

func _plans() -> void:
	var bad := []
	var used_nodes := {}
	for hid in HeroesDB.ORDER:
		var ps: Array = Builds.plans(hid)
		if ps.size() != 2:
			bad.append("%s has %d plans" % [hid, ps.size()])
		for p in ps:
			var fam := {}
			for id in p["list"]:
				if not ItemsDB.DB.has(id):
					bad.append("%s %s: no %s" % [hid, p["name"], id])
					continue
				used_nodes[id] = true
				var f: String = ItemsDB.DB[id]["fam"]
				if fam.has(f) and str(ItemsDB.DB[id]["from"]) != str(fam[f]) and not gm._above(str(id), str(fam[f])):
					bad.append("%s %s: %s does not follow %s" % [hid, p["name"], id, fam[f]])
				fam[f] = id
			if fam.size() > gm.SLOTS:
				bad.append("%s %s: %d families" % [hid, p["name"], fam.size()])
		if ps.size() == 2 and str(ps[0]["list"]) == str(ps[1]["list"]):
			bad.append(hid + ": both plans are the same")
	check("every hero has two different plans that fit the bag and never turn back", bad.is_empty(), str(bad))
	var lone := []
	for id in ItemsDB.ORDER:
		if int(ItemsDB.DB[id]["lv"]) == 3 and not used_nodes.has(id):
			lone.append(str(ItemsDB.DB[id]["name"]))
	print("     level 3 items no plan uses: ", lone)

# ------------------------------------------------------------ the fixed panel and the stats
func _base() -> void:
	check("defense curve", near(gm.def_mult(100.0), 0.5) and near(gm.def_mult(0.0), 1.0) and gm.def_mult(-50.0) > 1.0)
	check("aegis panel def", near(a.armor_val(), 53.0), str(a.armor_val()))
	var as0: float = float(d.ST["as"])
	check("drift interval (E passive +40%)", near(d.atk_interval(), 0.97 / (as0 / 100.0 * Tune.ATTACK_SPEED_MULT)), str(d.atk_interval()))
	var hp0: float = a.max_hp
	a.recalc()
	check("recalc is stable", near(a.max_hp, hp0))
	# no levels (2026-12-23): every skill has one number per field and is castable from the first second
	var arrays := []
	for hid in HeroesDB.ORDER:
		var sks: Dictionary = HeroesDB.HEROES[hid]["skills"]
		for k in sks:
			for f in ["mana", "cd", "range", "radius"]:
				if (sks[k] as Dictionary).get(f, 0.0) is Array:
					arrays.append("%s.%s.%s" % [hid, k, f])
	check("no per-level numbers left in the hero data", arrays.is_empty(), str(arrays))
	check("the ultimate works from the first round", a.sv("r", "cd") > 0.0 and a.cast_error("r", null) == "", a.cast_error("r", null))
	wear(d, ["chip1", "blade1", "core1"])
	var st: Array = [ItemsDB.DB["chip1"]["stats"]["as"], ItemsDB.DB["blade1"]["stats"]["atk"], ItemsDB.DB["core1"]["stats"]["pow"]]
	check("attack speed shortens the interval", near(d.atk_interval(), 0.97 / ((as0 + st[0]) / 100.0 * Tune.ATTACK_SPEED_MULT)), str(d.atk_interval()))
	check("attack", near(d.atk_dmg(), (float(HeroesDB.HEROES["drift"]["stats"]["atk"]) + st[1]) * Tune.ATTACK_DAMAGE_MULT), str(d.atk_dmg()))
	check("skill power", near(d.pow_mult(), 1.0 + st[2] / 100.0))
	var pw: float = d.pow_mult()
	e.hp = e.max_hp
	var got: float = gm.damage(d, e, 100.0, "skill", "magic")
	check("skill dmg = 100 x pow x res", near(got, 100.0 * pw * gm.def_mult(e.mr_val())), "%.1f" % got)
	got = gm.damage(d, e, 100.0, "attack", "phys", Vector2.ZERO, true)
	check("attack dmg = 100 x def", near(got, 100.0 * gm.def_mult(e.armor_val())), "%.1f" % got)

# ------------------------------------------------------------ the shop
func _shop() -> void:
	clean()
	d.gold = 10000.0
	d.undo = []
	check("a level 1 item costs 500", gm.buy_for(d, "blade1", false) == "" and near(d.gold, 9500.0) and d.inv == ["blade1"])
	check("jumping to level 3 buys the missing levels and replaces the item", gm.shop_price_for(d, "blade3c") == 2200 and gm.buy_for(d, "blade3c", false) == "" and d.inv == ["blade3c"] and near(d.gold, 7300.0), str(d.inv))
	check("the other branch is closed", gm.buy_for(d, "blade3a", false) != "" and gm.buy_for(d, "blade4d", false) != "" and d.inv == ["blade3c"])
	check("a level already passed cannot be bought again", gm.buy_for(d, "blade1", false) != "" and gm.buy_for(d, "blade3c", false) != "")
	check("level 3 leads to exactly one level 4", gm.item_open(d, "blade4c") and not gm.item_open(d, "blade4d"))
	d.gold = 100.0
	check("no money, no item", gm.buy_for(d, "blade4c", false) != "" and near(d.gold, 100.0))
	d.gold = 7300.0
	check("undo takes back the last purchase", gm.undo_for(d) and d.inv == ["blade1"] and near(d.gold, 9500.0), "%s %.0f" % [d.inv, d.gold])
	check("... and the one before", gm.undo_for(d) and d.inv.is_empty() and near(d.gold, 10000.0) and not gm.undo_for(d))
	gm.buy_for(d, "blade3c", false)
	d.refund_tokens = 0
	d.fresh = {}                      # as if it had been bought a round ago (the same round: sim/test_feedback.gd)
	check("selling gives back half of everything paid", near(gm.sell_for(d, 0), 1350.0) and d.inv.is_empty())
	check("undo takes back a sale", gm.undo_for(d) and d.inv == ["blade3c"])
	d.refund_tokens = 1
	check("the loser's one sale at full price", near(gm.sell_for(d, 0), 2700.0) and d.refund_tokens == 0)
	gm.undo_for(d)
	check("... undone with its token", d.refund_tokens == 1 and d.inv == ["blade3c"])
	d.gold = 20000.0
	for f in ["chip1", "leech1", "scope1", "core1", "loop1"]:
		gm.buy_for(d, f, false)
	check("six slots, no seventh item, but upgrades still work", d.inv.size() == 6 and gm.buy_for(d, "boots1", false) != "" and gm.buy_for(d, "chip2a", false) == "", str(d.inv))
	# the plan buttons
	clean()
	d.gold = 60000.0
	d.plan = 0
	var n := 0
	while Builds.next(gm, d) != "" and n < 40:
		if gm.buy_for(d, Builds.next(gm, d), false) != "":
			break
		n += 1
	var goals: Array = Builds.plan_of(d)["list"]
	check("following the plan step by step reaches its goals", Builds.next(gm, d) == "" and d.inv.size() >= 5 and d.inv.has(goals.back()), str(d.inv))
	check("the crate gives the next steps of the plan and the rest in gold", _gift())
	gm.rounds.phase = "live"
	check("no shopping and no undo in a fight", gm.buy_for(a, "blade1", false) != "" and not gm.undo_for(d))
	gm.rounds.phase = "buy"
	d.undo = []

func _gift() -> bool:
	clean()
	d.undo = []
	d.gold = 100.0
	gm.rounds.phase = "live"
	gm.gift(d, 2000.0)
	gm.rounds.phase = "buy"
	var v: float = d.gold - 100.0
	for id in d.inv:
		v += gm.item_worth(id)
	return near(v, 2000.0) and not d.inv.is_empty() and d.undo.is_empty()

# ------------------------------------------------------------ attack items
func hit(h, t, dmg := 50.0) -> float:
	var b: float = t.hp
	h.attack_hit(t, dmg, {})
	return b - t.hp

func _attack_items() -> void:
	clean()
	var def0: float = e.armor_val()
	wear(d, ["blade3a"])
	hit(d, e)
	check("碎甲刃: breaks the defense", near(e.armor_val(), def0 - num("blade3a", "armor_break", 0)), "%.1f" % e.armor_val())
	clean()
	wear(d, ["blade4a"])
	hit(d, e)
	check("裂甲王刃: the target takes more", near(e.dmg_taken_mult(), 1.0 + num("blade4a", "expose_hit", 0)), "%.3f" % e.dmg_taken_mult())
	clean()
	wear(d, ["blade3b"])
	check("贯穿刃: pierce 1", int(d.sp()["pierce"]) == 1)
	var blade = gm.Hero.new()
	blade.setup(gm, "blade", 0, false)
	var arc0: float = float(blade.ST["arc"])
	blade.inv = ["blade4b"]
	blade.recalc()
	check("贯星: a melee hero swings wider", near(float(blade.ST["arc"]), arc0 + num("blade4b", "arc_deg")), "%.0f -> %.0f" % [arc0, blade.ST["arc"]])
	blade.trail.free()  # Standalone fixture, never added to the match scene.
	blade.free()
	clean()
	wear(d, ["blade3c"])
	d.sp()["crit"] = [0.0, 1.0]
	var full: float = hit(d, e)
	e.hp = e.max_hp * 0.3
	check("处决刃: more on a wounded target", near(hit(d, e) / full, 1.0 + num("blade3c", "execute", 1)), "%.3f" % 1.0)
	clean()
	wear(d, ["blade4d"])
	check("歼灭者: crit chance and size", near(float(d.sp()["crit"][0]), num("blade4d", "crit", 0)) and near(float(d.sp()["crit"][1]), num("blade4d", "crit", 1)))
	# chip
	clean()
	wear(d, ["chip3a"])
	d.arc_n = 0
	for i in 3:
		hit(d, e, 10.0)
	var b3: bool = d.arc_n == 3
	hit(d, e, 10.0)
	check("连锁线圈: an arc on the 4th hit", b3 and d.arc_n == 0)
	clean()
	wear(d, ["chip3b"])
	d.giant_n = 0
	for i in 3:
		hit(d, e, 10.0)
	d.giant_n = 0
	var once: float = hit(d, e, 10.0)
	var plain: float = e.hp - once
	d.giant_n = 3
	d.attack_hit(e, 10.0, {})
	check("猎巨芯片: a share of the target's life", near(plain - e.hp, e.max_hp * num("chip3b", "giant", 1) * gm.def_mult(e.mr_val()), 0.05), "%.1f" % (plain - e.hp))
	clean()
	wear(d, ["chip4c"])
	d.frenzy_n = 0
	var r0: float = d.atk_rate()
	for i in 12:
		hit(d, e, 1.0)
	check("永动引擎: 9 stacks", d.frenzy_n == 9 and near(d.atk_rate() - r0, 0.09 * num("chip4c", "frenzy", 0) * Tune.ATTACK_SPEED_MULT), "%d %.2f" % [d.frenzy_n, d.atk_rate() - r0])
	for i in 320:
		d._tick_items(MatchT.DT)
	check("... gone after 5 s without a hit", d.frenzy_n == 0)
	clean()
	wear(d, ["chip2b"])
	d.frenzy_n = 0
	hit(d, e, 1.0)
	var had: int = d.frenzy_n
	wear(d, ["chip3d"])            # what a crate does in the middle of a fight
	check("狂热芯片 upgraded to one without stacks: they are gone", had == 1 and d.frenzy_n == 0 and d.atk_rate() > 0.0, "%d %d" % [had, d.frenzy_n])
	clean()
	wear(d, ["chip3d"])
	hit(d, e)
	check("寒流芯片: slowed", near(e.slow, num("chip3d", "chill", 1)) and near(e.slow_pct, num("chip3d", "chill", 0)))
	# leech
	clean()
	wear(d, ["leech3a"])
	d.hp = d.max_hp * 0.3
	var h0: float = d.hp
	var dealt: float = hit(d, e, 100.0)
	check("狂血爪: double lifesteal when wounded", near(d.hp - h0, dealt * 2.0 * float(d.ST["ls"]), 0.03), "%.1f of %.1f" % [d.hp - h0, dealt])
	clean()
	wear(d, ["leech3b"])
	dealt = hit(d, e, 100.0)
	check("血盾爪: what heals over becomes a shield", d.barrier > 0.0 and near(d.barrier, dealt * float(d.ST["ls"]), 0.03), "%.1f" % d.barrier)
	for i in 60:
		e.hp = e.max_hp
		hit(d, e, 100.0)
	check("... up to its limit", d.barrier <= d.max_hp * num("leech3b", "overheal") + 0.1, "%.1f / %.1f" % [d.barrier, d.max_hp])
	clean()
	wear(d, ["leech3c"])
	d.hp = 100.0
	dealt = gm.damage(d, e, 100.0, "skill", "magic")
	check("汲魂环: a share of the skill damage", near(d.hp - 100.0, dealt * num("leech3c", "spell_vamp"), 0.02), "%.1f" % (d.hp - 100.0))
	clean()
	wear(d, ["leech3d"])
	d.hp = 100.0
	d.on_takedown()
	check("收割环: a takedown heals", near(d.hp - 100.0, d.max_hp * num("leech3d", "reap")), "%.1f" % (d.hp - 100.0))
	# scope
	clean()
	wear(d, ["scope3a"])
	check("狙击镜: reach and far bonus", near(float(d.sp()["far_bonus"]), num("scope3a", "far_bonus")) and near(float(d.ST["range"]), float(HeroesDB.HEROES["drift"]["range"]) + float(ItemsDB.DB["scope3a"]["stats"]["range"])), str(d.ST["range"]))
	clean()
	wear(d, ["scope3b"])
	hit(d, e)
	e.hp = 300.0
	gm.heal(null, e, 100.0)
	check("腐蚀镜: attacks cut healing", near(e.hp, 400.0 - 100.0 * num("scope3b", "atk_grievous", 0)), "%.1f" % e.hp)
	clean()
	wear(d, ["scope4d"])
	d.charging = "w"
	check("磐石之眼: harder to kill while charging", near(d.dmg_taken_mult(), 1.0 - float(d.sp()["charge_dr"])) and float(d.sp()["charge_dr"]) > 0.0 and float(d.sp()["charge_move"]) < 0.5 and float(d.sp()["charge_fast"]) > 0.0)
	d.charging = ""

# ------------------------------------------------------------ skill items
func _skill_items() -> void:
	clean()
	wear(d, ["core3a"])
	var pw: float = d.pow_mult() * gm.def_mult(e.mr_val())
	var x: float = gm.damage(d, e, 100.0, "skill", "magic")
	e.hp = e.max_hp * 0.5
	var y: float = gm.damage(d, e, 100.0, "skill", "magic")
	check("爆裂核心: more on a healthy target only", near(x, 100.0 * (1.0 + num("core3a", "opener", 1)) * pw) and near(y, 100.0 * pw), "%.1f %.1f" % [x, y])
	clean()
	wear(d, ["core3b"])
	x = gm.damage(d, e, 100.0, "skill", "magic")
	check("穿透核心: ignores a part of the defense", near(x, 100.0 * d.pow_mult() * gm.def_mult(e.mr_val() * (1.0 - num("core3b", "magic_pen")))), "%.1f" % x)
	clean()
	wear(d, ["core3c"])
	x = gm.damage(d, e, 100.0, "skill", "magic")
	var h1: float = e.hp
	for i in int(3.6 / MatchT.DT):
		e._tick_items(MatchT.DT)
	check("灼烧核心: a share again over 3 s", near(h1 - e.hp, x * num("core3c", "burn"), 0.03) and e.burn.is_empty(), "%.1f of %.1f" % [h1 - e.hp, x])
	clean()
	wear(d, ["core3d"])
	gm.damage(d, e, 10.0, "skill", "magic")
	e.hp = 300.0
	gm.heal(null, e, 100.0)
	check("重创核心: healing cut", near(e.hp, 400.0 - 100.0 * num("core3d", "grievous", 0)), "%.1f" % e.hp)
	# loop
	clean()
	var cd0: float = d.skill_cd("q")
	wear(d, ["loop4a"])
	check("奇点回路: shorter cooldowns", near(d.skill_cd("q"), cd0 * (1.0 - float(ItemsDB.DB["loop4a"]["stats"]["cdr"]) / 100.0), 0.02), "%.2f -> %.2f" % [cd0, d.skill_cd("q")])
	clean()
	wear(d, ["loop3b"])
	d._item_cast("q")
	check("共鸣回路: loaded by a skill", d.blade_ready)
	var info := {"blade": float(d.sp()["spellblade"]) * d.atk_dmg()}
	h1 = e.hp - hit(d, e, 10.0) * 2.0
	d.attack_hit(e, 10.0, info)
	check("... a hit with extra magic damage", near(h1 - e.hp, num("loop3b", "spellblade") * d.atk_dmg() * gm.def_mult(e.mr_val()), 0.03), "%.1f" % (h1 - e.hp))
	clean()
	wear(d, ["loop3c"])
	check("蓄能回路: mana makes skills stronger", near(float(d.ST["pow"]), float(ItemsDB.DB["loop3c"]["stats"]["pow"]) / 100.0 + d.mana_max * num("loop3c", "mana_pow") / 100.0), "%.3f" % d.ST["pow"])
	clean()
	wear(d, ["loop4d"])
	d.cds = {"w": 4.0, "q": 6.0, "e": 5.0, "r": 50.0}
	d.on_takedown()
	check("余音回路: a takedown readies the skills", d.cds["q"] == 0.0 and d.cds["w"] == 0.0 and near(d.cds["r"], 40.0), str(d.cds))
	d.cds = {"w": 0.0, "q": 0.0, "e": 0.0, "r": 0.0}

# ------------------------------------------------------------ support items
func _support_items() -> void:
	clean()
	for h in gm.heroes:
		h.position = Vector2(400, 400) if h.team == 0 else Vector2(4000, 400)
	wear(s, ["beacon3a"])
	a.hp = 100.0
	d.hp = 100.0
	gm.heal(s, a, 100.0)
	check("涌动信标: the healed one and a share for the next", near(a.hp - 100.0, 100.0 * s.support_mult()) and near(d.hp - 100.0, 100.0 * num("beacon3a", "heal_splash") * s.support_mult(), 0.02), "%.1f %.1f" % [a.hp - 100.0, d.hp - 100.0])
	clean()
	wear(s, ["beacon3b"])
	a.hp = 100.0
	a.slow = 2.0
	a.slow_pct = 0.5
	gm.heal(s, a, 50.0)
	check("净化信标: no slow, less damage", a.slow == 0.0 and near(a.dmg_taken_mult(), 1.0 - num("beacon3b", "heal_guard", 0)), "%.3f" % a.dmg_taken_mult())
	clean()
	var rate: float = d.atk_rate()
	var ms: float = d.move_speed()
	wear(s, ["beacon3c"])
	gm._apply_auras()
	check("冲锋战鼓: the team attacks and walks faster", near(d.atk_rate() - rate, float(ItemsDB.DB["beacon3c"]["special"]["aura"]["as"]) / 100.0 * Tune.ATTACK_SPEED_MULT) and d.move_speed() > ms * 1.02, "%.2f %.0f->%.0f" % [d.atk_rate() - rate, ms, d.move_speed()])
	d.position = Vector2(1400, 400)
	gm._apply_auras()
	check("... only within 700", near(d.atk_rate(), rate))
	d.position = Vector2(400, 400)
	clean()
	var arm: float = d.armor_val()
	wear(s, ["beacon3d", "coat3d"])
	gm._apply_auras()
	check("守护战鼓 + 庇护涂层: the stronger aura per stat", near(d.armor_val(), arm + float(ItemsDB.DB["beacon3d"]["special"]["aura"]["def"])) and near(d.mr_val() - float(d.ST["res"]), maxf(float(ItemsDB.DB["beacon3d"]["special"]["aura"]["res"]), float(ItemsDB.DB["coat3d"]["special"]["aura"]["res"]))), "%.1f %.1f" % [d.armor_val() - arm, d.mr_val() - float(d.ST["res"])])

# ------------------------------------------------------------ defence items
func _defence_items() -> void:
	clean()
	gm._apply_auras()
	wear(a, ["plate3a"])
	var h1: float = e.hp
	gm.damage(e, a, 100.0, "attack", "phys", Vector2.ZERO, true)
	check("荆棘装甲: a share of the raw attack goes back", near(h1 - e.hp, 100.0 * num("plate3a", "thorns") * gm.def_mult(e.mr_val()), 0.03), "%.1f" % (h1 - e.hp))
	e.position = a.position + Vector2(100, 0)
	var iv: float = e.atk_interval()
	wear(a, ["plate3b"])
	gm._apply_auras()
	check("寒霜装甲: foes close by attack slower", near(e.atk_interval() / iv, 1.0 + num("plate3b", "as_aura", 0), 0.02), "%.3f" % (e.atk_interval() / iv))
	clean()
	wear(e, ["plate3c"])
	e.stun = 1.0
	e.tick_status(0.38)
	check("不屈装甲: control ends 24% sooner", near(e.stun, 0.5, 0.02), "%.2f" % e.stun)
	clean()
	wear(a, ["plate3d"])
	var k0: float = a.dmg_taken_mult()
	a.hp = a.max_hp * 0.3
	check("坚守装甲: less damage when wounded", near(k0, 1.0) and near(a.dmg_taken_mult(), 1.0 - num("plate3d", "last_dr", 1)))
	clean()
	wear(e, ["coat3a"])
	e.spell_shield_used = false
	h1 = e.hp
	gm.damage(a, e, 150.0, "skill", "pure")
	var held: bool = near(e.hp, h1)
	e.barrier = 0.0
	gm.damage(a, e, 50.0, "skill", "pure")
	var open: bool = e.hp < h1
	for i in int(18.2 / MatchT.DT):
		e._tick_items(MatchT.DT)
	check("屏障发生器: stops the first skill, back after 18 s", held and open and not e.spell_shield_used)
	clean()
	wear(e, ["coat3b"])
	e.hp = 500.0
	var got: float = gm.damage(a, e, 100.0, "skill", "magic")
	var back := 0.0
	for r in e.regen_buffs:
		back += float(r["hp"]) * float(r["t"])
	check("吸能屏障: a share comes back over 2 s", near(back, got * num("coat3b", "absorb"), 0.02), "%.1f of %.1f" % [back, got])
	clean()
	wear(e, ["coat3c"])
	var mr: float = e.mr_val()
	for i in 7:
		e.hp = e.max_hp
		gm.damage(a, e, 10.0, "skill", "magic")
	check("进化涂层: stacks up to its limit", near(e.mr_val(), mr + num("coat3c", "adapt", 0) * num("coat3c", "adapt", 1)), "%.1f" % (e.mr_val() - mr))
	e.adapt_n = 0
	# cell
	clean()
	var hp0: float = a.max_hp
	wear(a, ["cell4c"])
	check("泰坦之心: flat life and a share on top", near(a.max_hp, (float(HeroesDB.HEROES["aegis"]["stats"]["hp"]) + float(ItemsDB.DB["cell4c"]["stats"]["hp"])) * a.hp_mult * (1.0 + num("cell4c", "hp_pct")), 0.01), "%.0f -> %.0f" % [hp0, a.max_hp])
	clean()
	wear(a, ["cell3a"])
	var hr: float = a.hp_regen()
	wear(a, ["cell4a"])
	check("不灭心核: a share of the life every second", a.hp_regen() - hr > a.max_hp * 0.005, "%.1f -> %.1f" % [hr, a.hp_regen()])
	wear(a, ["cell2a"])
	a.last_hurt = -99.0
	hr = a.hp_regen()
	a.last_hurt = gm.t
	check("再生电池: more out of combat", hr > a.hp_regen() * 1.3, "%.1f / %.1f" % [hr, a.hp_regen()])
	clean()
	wear(e, ["cell3b"])
	e.lifeline_used = false
	gm.damage(a, e, e.max_hp * 0.75, "skill", "pure")
	back = 0.0
	for r in e.regen_buffs:
		back += float(r["hp"]) * float(r["t"])
	check("急救电池: heals, once per life", e.lifeline_used and near(back, e.max_hp * num("cell3b", "lifeline", 1), 0.02), "%.1f" % back)
	clean()
	e.position = Vector2(4000, 400)
	wear(a, ["cell3d"])
	gm._apply_auras()
	var ha: float = a.hp
	var hd: float = d.hp
	gm.damage(e, d, 100.0, "skill", "pure")
	check("守护电池: the tank takes a share for him", near(ha - a.hp, 50.0 * num("cell3d", "guard_ally")) and near(hd - d.hp, 100.0 - 100.0 * num("cell3d", "guard_ally")), "%.1f %.1f" % [ha - a.hp, hd - d.hp])
	# shock
	clean()
	gm._apply_auras()
	wear(a, ["shock3a"])
	check("重力震荡器: longer control", near(a.cc_mult(), 1.0 + num("shock3a", "cc_long")))
	wear(a, ["shock3b"])
	a.note_cc(e)
	check("弱点震荡器: the controlled one takes more", near(e.dmg_taken_mult(), 1.0 + num("shock3b", "cc_expose", 0)))
	clean()
	wear(a, ["shock3c"])
	e.position = a.position + Vector2(150, 0)
	h1 = e.hp
	for i in int(2.02 / MatchT.DT):
		a._tick_items(MatchT.DT)
	check("熔炉: burns everybody around him", near(h1 - e.hp, 2.0 * num("shock3c", "immolate", 0) * gm.def_mult(e.mr_val()), 0.3), "%.1f" % (h1 - e.hp))
	clean()
	var ms: float = e.move_speed()
	wear(a, ["shock3d"])
	gm._apply_auras()
	check("泥沼力场: foes walk slower", near(e.move_speed(), ms * (1.0 - num("shock3d", "slow_aura", 0))), "%.0f -> %.0f" % [ms, e.move_speed()])
	wear(e, ["boots3b"])
	e.mire = 0.0
	ms = e.move_speed()
	gm._apply_auras()
	check("稳固护靴: half of it", near(e.move_speed(), ms * (1.0 - num("shock3d", "slow_aura", 0) * (1.0 - num("boots3b", "slow_res")))), "%.0f -> %.0f" % [ms, e.move_speed()])
	# boots
	clean()
	gm._apply_auras()
	wear(e, ["boots3a"])
	e.last_hurt = -99.0
	ms = e.move_speed()
	gm.damage(a, e, 20.0, "skill", "pure")
	check("迅捷护靴: faster when hurt", near(e.move_speed(), minf(550.0, ms * (1.0 + num("boots3a", "hurt_haste", 0)))), "%.0f -> %.0f" % [ms, e.move_speed()])
	clean()
	wear(e, ["boots3c"])
	ms = e.move_speed()
	e.ctl_move = Vector2.LEFT
	e._pulse = 0.0
	e._tick_items(MatchT.DT)
	var to: float = e.move_speed()
	e.ctl_move = Vector2.RIGHT
	e._pulse = 0.0
	e._tick_items(MatchT.DT)
	check("猎手靴: faster toward a foe, not away", to > ms * 1.05 and near(e.move_speed(), ms), "%.0f %.0f %.0f" % [ms, to, e.move_speed()])
	clean()
	wear(e, ["boots3d"])
	ms = e.move_speed()
	e._item_cast("q")
	check("滑步靴: faster after a skill", near(e.move_speed(), minf(550.0, ms * (1.0 + num("boots3d", "cast_haste", 0)))), "%.0f -> %.0f" % [ms, e.move_speed()])

func _adapt_transitions() -> void:
	clean()
	wear(e, ["coat2b"])
	e.gold = 20000.0
	for i in 3:
		gm.damage(a, e, 10.0, "skill", "magic")
	e._tick_items(0.5)
	var remaining: float = e.adapt_t
	check("coat2b is active before upgrade", e.adapt_n == 3 and remaining > 0)
	check("supply upgrade to aura", gm.buy_for(e, "coat3d", false, true) == "")
	check("lost passive clears both fields", e.adapt_n == 0 and e.adapt_t == 0.0)
	var base: float = e.mr_val()
	e.adapt_n = 3
	e.adapt_t = 2.0
	check("a stale counter cannot read an absent passive", near(e.mr_val(), base))
	e.recalc()
	check("first magic hit after replacement", gm.damage(a, e, 10.0, "skill", "magic") > 0.0 and e.adapt_n == 0)
	wear(e, ["coat2b"])
	gm.damage(a, e, 10.0, "skill", "magic")
	e._tick_items(0.5)
	remaining = e.adapt_t
	check("same passive retains stacks without restarting timer",
		gm.buy_for(e, "coat3c", false, true) == "" and e.adapt_n == 1 and e.adapt_t == remaining)
	e._tick_items(remaining + 0.01)
	check("expired passive clears stacks and timer", e.adapt_n == 0 and e.adapt_t == 0.0)
	gm.damage(a, e, 10.0, "skill", "magic")
	check("selling an active coat clears stacks", e.adapt_n == 1 and gm.sell_for(e, 0) > 0 and e.adapt_n == 0 and e.adapt_t == 0.0)
	check("rebuy does not restore stacks", gm.buy_for(e, "coat2b", false, true) == "" and e.adapt_n == 0 and e.adapt_t == 0.0)
	clean()

# ------------------------------------------------------------ 英雄芯片
func _hero_items() -> void:
	clean()
	var cd0: float = a.sv("w", "cd")
	var rcd: float = a.sv("r", "cd")
	wear(a, ["hero2a"])
	check("右键特化 patches the right-click", near(a.sv("w", "cd"), cd0 - 3.0) and a.shard_owned, "%.1f" % a.sv("w", "cd"))
	var c0: float = a.skill_cd("w")
	wear(a, ["hero3a"])
	check("右键连发: shorter cooldown on top", near(a.skill_cd("w"), c0 * (1.0 - num("hero3a", "w_cd"))), "%.2f -> %.2f" % [c0, a.skill_cd("w")])
	wear(d, ["hero3b"])
	d.skill_now = "w"
	var pw: float = d.pow_mult() * gm.def_mult(e.mr_val())
	var x: float = gm.damage(d, e, 100.0, "skill", "magic")
	d.skill_now = "q"
	var y: float = gm.damage(d, e, 100.0, "skill", "magic")
	d.skill_now = ""
	check("右键重击: stronger right-click only", near(x, 100.0 * (1.0 + num("hero3b", "w_amp")) * pw) and near(y, 100.0 * pw), "%.1f %.1f" % [x, y])
	wear(a, ["hero3c"])
	check("大招特化 patches R and not the right-click", a.has_scepter() and near(a.sv("r", "cd"), rcd - 10.0) and near(a.sv("w", "cd"), cd0), "%.1f" % a.sv("r", "cd"))
	wear(a, ["hero4c"])
	a.skill_now = "r"
	check("终极协议: stronger ultimate", near(a.skill_amp(), 1.0 + num("hero4c", "r_amp")) and a.has_scepter())
	a.skill_now = ""
	wear(a, [])
	check("taking it off restores both", near(a.sv("r", "cd"), rcd) and near(a.sv("w", "cd"), cd0) and not a.shard_owned)
	var rc: float = d.skill_cd("r")
	wear(d, ["hero4d"])
	check("连携协议: shorter ultimate cooldown", near(d.skill_cd("r"), rc * (1.0 - num("hero4d", "r_cd"))), "%.1f -> %.1f" % [rc, d.skill_cd("r")])
	d.cds = {"w": 4.0, "q": 6.0, "e": 5.0, "r": 0.0}
	var p0: float = d.pow_mult()
	var r0: float = d.atk_rate()
	d._item_cast("r")
	check("... the ultimate readies the rest and makes him stronger", d.cds["q"] == 0.0 and near(d.pow_mult(), p0 + num("hero4d", "r_rush", 1)) and near(d.atk_rate(), r0 + num("hero4d", "r_rush", 1) * Tune.ATTACK_SPEED_MULT))
	d.rush_t = 0.0
	check("shared HeroesDB untouched", near(float(HeroesDB.HEROES["aegis"]["skills"]["w"]["cd"]), cd0))

func _every_special_tested() -> void:
	var miss := []
	for id in ItemsDB.ORDER:
		for k in ItemsDB.DB[id]["special"]:
			if not used.has(k) and not miss.has(k):
				miss.append(k)
	check("every item effect has a test", miss.is_empty(), str(miss))

## AI against AI, both plans of a few heroes: they buy along the plan and finish items
func _whole_match() -> void:
	gm._start_rounds(["anchor", "echo", "cinderline"], ["bedrock", "harborlight", "blade"], 1, 11, {"human": false, "map": "core_open", "plans": [[1, 1, 1], [0, 0, 0]]})
	while gm.state == gm.C.S.PLAY:
		gm.step(MatchT.DT)
	var off := []
	var top := 0
	for h in gm.heroes:
		for id in h.inv:
			top = maxi(top, int(ItemsDB.DB[id]["lv"]))
			var ok := false
			for t in Builds.plan_of(h)["list"]:
				ok = ok or gm._above(str(t), id)
			if not ok:
				off.append("%s: %s" % [h.hid, id])
	print("     bags: ", gm.heroes.map(func(h): return "%s %s" % [h.hid, h.inv]))
	check("the AI follows its plan (answers to the enemy aside) and gets items up to level 3 or more", off.size() <= 6 and top >= 3, str(off))
