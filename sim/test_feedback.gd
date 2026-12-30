extends SceneTree
## 实机反馈 2026-12-29, the rules behind it (docs/design/实机反馈_2026-12-29.md):
##   sell    what was spent in this buy phase comes back in full, the rest at half; undo brings everything back
##   parts   the damage of every hero is the sum of 普攻 + the four skills + 装备, and it survives a substitution
##   space   the trial numbers reach the arena, the skills and their texts, and are gone after the match
##   block   a hero who stands still is hard to push for an opponent, not for a friend
##   why     a skill that cannot be used names the reason
##   end     nobody moves or gets hurt after the end of the map
const MatchT = preload("res://game/match.gd")
const Tune = preload("res://game/tuning.gd")
const C = preload("res://game/consts.gd")
const DB = preload("res://heroes_db.gd")
const Items = preload("res://items_db.gd")
var fails := 0
var gm

func check(name: String, ok: bool, detail := "") -> void:
	if not ok:
		fails += 1
	print("%s %s%s" % ["ok  " if ok else "FAIL", name, ("  (" + detail + ")") if detail != "" else ""])

func near(a: float, b: float, e := 0.51) -> bool:
	return absf(a - b) <= e

func start(setup := {}, a := ["aegis", "drift", "lumen"], b := ["ember", "blade", "tide"]) -> void:
	var s := {"human": false, "map": "core_pillars"}
	s.merge(setup, true)
	gm._start_rounds(a, b, 1, 11, s)

func _initialize() -> void:
	gm = MatchT.new()
	root.add_child(gm)
	await process_frame
	_sell()
	_parts()
	_space()
	_packs()
	_block()
	_why()
	_end()
	print("RESULT %s" % ("OK" if fails == 0 else "FAIL %d" % fails))
	quit(1 if fails > 0 else 0)

func _sell() -> void:
	start()
	var h = gm.heroes[0]
	h.gold = 9000.0
	h.inv = []
	check("buy", gm.buy_for(h, "blade2a", false) == "" or gm.buy_for(h, str(Items.DB["blade1"]["to"][0]), false) == "")
	var id: String = h.inv[0]
	var w: float = gm.item_worth(id)
	check("bought now: all of it", near(gm.sell_value(h, id), w), "%s %s" % [gm.sell_value(h, id), w])
	h.refund_tokens = 1
	gm.sell_for(h, 0)
	check("... and the loser keeps his one sale", near(h.gold, 9000.0) and h.refund_tokens == 1 and h.fresh.is_empty(), str(h.gold))
	check("undo", gm.undo_for(h) and h.inv == [id] and near(gm.sell_value(h, id), w))
	h.refund_tokens = 0
	h.fresh = {}                                  # the next round
	check("bought earlier: half", near(gm.sell_value(h, id), w * 0.5))
	var up: String = str(Items.DB[id]["to"][0])
	var step: float = float(gm.shop_price_for(h, up))
	h.gold = step
	check("one step more", gm.buy_for(h, up, false) == "")
	check("the step in full, the rest at half", near(gm.sell_value(h, up), step + w * 0.5), "%s" % gm.sell_value(h, up))
	h.refund_tokens = 1
	check("the loser's sale: everything", near(gm.sell_value(h, up), step + w))
	gm.sell_for(h, 0)
	check("... uses it up", h.refund_tokens == 0 and near(h.gold, step + w))

func _parts() -> void:
	start()
	for i in 60 * 90:
		if gm.state != C.S.PLAY:
			break
		gm.step(MatchT.DT)
	var ok := true
	var total := 0.0
	for h in gm.heroes:
		var n: Dictionary = gm.numbers_of(h)
		var sum := 0.0
		for p in gm.PARTS:
			sum += float(n["by"][p])
		total += sum
		ok = ok and near(sum, float(n["dmg"]), 1.0)
	check("parts add up to the damage", ok and total > 1000.0, str(int(total)))
	var h0 = gm.heroes[0]
	var before: Dictionary = gm.numbers_of(h0)
	h0.set_meta("sub_base", gm._tally(h0))
	check("a substitute starts at nothing", float(gm.numbers_of(h0)["dmg"]) == 0.0 and float(gm.numbers_of(h0)["by"]["atk"]) == 0.0)
	check("and the numbers of two spells add up", near(float(gm.add_numbers(before, before)["by"]["atk"]), 2.0 * float(before["by"]["atk"])))

func _space() -> void:
	start({"pace": preload("res://ui/gm_panel.gd").SPACE_OLD})
	var hook: float = float(gm.heroes[3].sdef["q"]["range"])
	var r0: float = gm.rounds.obj.radius()
	check("the old space is still there for comparison: the shared table as it is", is_same(gm.heroes[0].sdef, DB.HEROES["aegis"]["skills"]) and near(C.ARENA_R, 1250.0))
	start()
	var e = gm.heroes[3]
	check("arena", near(C.ARENA_R, 1500.0) and near(gm.home_pos(1).x, 1200.0) and near(gm.rounds.obj.radius(), r0 * 1.2))
	check("walls", near(float(gm.terrain.circles[0][1]), 58.0 * 1.2, 0.01) and near(gm.terrain.rects[0].size.x, 720.0))
	check("range and radius", near(float(e.sdef["q"]["range"]), hook * 1.25) and near(float(e.sdef["q"]["effects"][0]["r"]), 275.0))
	check("damage unchanged", float(e.sdef["q"]["effects"][0]["then"][0]["amt"]) == float(DB.HEROES["ember"]["skills"]["q"]["effects"][0]["then"][0]["amt"]))
	check("a length that grows with the charge", near(float(e.sdef["w"]["effects"][1]["len"]["v"]), 900.0))
	check("dash", near(float(gm.heroes[0].sdef["w"]["effects"][0]["max"]), 600.0))
	check("the text says so", str(e.kit.tip("q")).contains("875"))
	check("the shared table is untouched", near(float(DB.HEROES["ember"]["skills"]["q"]["range"]), hook))

func _packs() -> void:
	start()
	var R = gm.rounds
	check("packs lie only on the maps with a circle", R.has_packs())
	R.pack_t = 0.0
	R._update_packs(0.02)
	check("one pack comes, on the outer ground", R.packs.size() == 1 and (R.packs[0]["pos"] as Vector2).length() > R.obj.radius() * 1.5, str(R.packs))
	for _i in 20:
		R.pack_t = 0.0
		R._update_packs(0.02)
	check("never more than the limit", R.packs.size() == R.PACK_MAX, str(R.packs.size()))
	var secs := {}
	for p in R.packs:
		secs[p["sec"]] = true
	check("each in its own part of the ground", secs.size() == R.packs.size())
	var h = gm.heroes[0]
	h.hp = h.max_hp * 0.3
	var before: float = h.hp
	R._take_pack(h, {"pos": h.position, "kind": "heal", "t": 9.0, "sec": 0})
	check("a red cross heals", h.hp > before, "%d -> %d" % [int(before), int(h.hp)])
	h.mana = 0.0
	R._take_pack(h, {"pos": h.position, "kind": "mana", "t": 9.0, "sec": 0})
	check("a blue drop fills the mana", h.mana > 0.0, str(int(h.mana)))
	# 买活: gold, count, 3 seconds
	h.gold = 100
	R.revive_free = false
	check("without the gold there is no 买活", R.revive_block(h) != "", R.revive_block(h))
	h.gold = 3000
	h.revives_used = 1
	check("the second one costs more", R.revive_cost(h) == R.REVIVE_COST + R.REVIVE_MORE and near(R.REVIVE_TIME, 3.0))

func _block() -> void:
	start({"pace": Tune.SPACE})
	var a = gm.heroes[0]
	var b = gm.heroes[3]
	for h in gm.heroes:
		h.position = Vector2(900, 60 * h.uid)
	for foe in [true, false]:
		var o = b if foe else gm.heroes[1]
		a.position = Vector2(0, 0)
		o.position = Vector2(50, 0)
		a.ctl_move = Vector2.RIGHT
		o.ctl_move = Vector2.ZERO
		gm._separate_heroes()
		var moved_a: float = -a.position.x
		var moved_o: float = o.position.x - 50.0
		if foe:
			check("the one who walks gives way", moved_a > moved_o * 3.0, "%.1f / %.1f" % [moved_a, moved_o])
		else:
			check("friends share it", near(moved_a, moved_o))
		o.position = Vector2(900, 700)

func _why() -> void:
	start()
	var h = gm.heroes[1]
	h.mana = 0.0
	check("no mana", h.ready_error("w").begins_with("蓝不够"))
	h.mana = h.mana_max
	h.cds["q"] = 3.2
	check("cooldown", h.ready_error("q") == "冷却中 3.2 秒")
	h.silence = 1.0
	check("silenced", h.ready_error("w").contains("沉默"))
	h.silence = 0.0
	h.stun = 1.0
	check("stunned", h.press("w").contains("晕眩"))
	h.stun = 0.0
	check("ready", h.ready_error("w") == "")

func _end() -> void:
	start()
	for i in 60 * 14:
		gm.step(MatchT.DT)
	gm._end(true)
	var was: Array = gm.heroes.map(func(h): return [h.position, h.hp])
	for i in 120:
		gm.step(MatchT.DT)
	check("everybody stays as he was", was == gm.heroes.map(func(h): return [h.position, h.hp]) and gm.dead_timer > 1.9)
