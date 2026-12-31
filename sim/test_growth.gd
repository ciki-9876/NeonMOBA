extends SceneTree
## 养成 v2（成长方向、符文、招牌、基地）、目标条、亲手上场的手感、战斗补偿规则、素材齐全。
##   godot --headless --path . --script res://sim/test_growth.gd
const Season = preload("res://game/league/season.gd")
const World = preload("res://game/league/world.gd")
const Growth = preload("res://game/league/growth.gd")
const Goals = preload("res://game/league/goals.gd")
const Hands = preload("res://game/hands.gd")
const RunesDB = preload("res://game/runes_db.gd")
const Draft = preload("res://game/league/draft.gd")
const Rig = preload("res://toy/rig.gd")
const HeroesDB = preload("res://heroes_db.gd")
const ItemsDB = preload("res://items_db.gd")
const Profiles = preload("res://game/profiles.gd")
const Maps = preload("res://game/maps.gd")
const MatchT = preload("res://game/match.gd")
const C = preload("res://game/consts.gd")
var fails := 0

func check(name: String, ok: bool, info := "") -> void:
	print(("PASS " if ok else "FAIL ") + name + ("" if info == "" else "  (" + info + ")"))
	if not ok:
		fails += 1

func _initialize() -> void:
	_growth()
	_goals()
	_hands()
	_combat()
	_art()
	print("RESULT %s" % ("OK" if fails == 0 else "FAIL %d" % fails))
	quit(0 if fails == 0 else 1)

func _growth() -> void:
	var s: Dictionary = Season.create(31, {"pick": "rin"})
	var w: Dictionary = s["world"]
	var h: String = str(s["human"])
	for role in ["tank", "carry", "support"]:
		check("three directions for %s" % role, Growth.dirs_of(role).size() == 3)
	for d in Growth.DIRS:
		check("direction %s: 3 nodes, 2 key abilities" % d, (Growth.DIRS[d]["nodes"] as Array).size() == 3 and (Growth.DIRS[d]["keys"] as Array).size() == 2)
	var p: Dictionary = w["players"]["hero_pc"]
	check("a player has a direction of his own role", Growth.DIRS[Growth.dir_of(p)]["role"] == p["role"])
	var n0: int = Growth.nodes(p)
	Growth.add_points(p, 200.0)
	check("points open the nodes", n0 == 0 and Growth.nodes(p) == 3)
	check("the third node opens a third rune slot", Growth.slots(p) == 3)
	# runes
	Growth.add_rune(w, "edge")
	check("a rune of the right role goes on", Growth.equip(w, "hero_pc", "edge") and Growth.worn(p).has("edge") and not Growth.stock(w).has("edge"))
	Growth.add_rune(w, "mercy")
	check("a support rune does not fit a carry", not Growth.equip(w, "hero_pc", "mercy"))
	var hid := Growth.main_hero(p)
	check("runes and nodes reach the match", Growth.mods_for(p, hid).size() >= 4, str(Growth.mods_for(p, hid).size()))
	Growth.unequip(w, "hero_pc", "edge")
	check("taking a rune off puts it back", int(Growth.stock(w).get("edge", 0)) == 1)
	# every hero has a signature ability, and it switches on at 大师
	for id in HeroesDB.ORDER:
		check("signature of %s" % id, RunesDB.default_signature(str(id)) != "")
		check("draft prior of %s (game/league/draft.gd, HERO_PRIOR; 0.0 until measured)" % id, Draft.HERO_PRIOR.has(id))
		check("rigged model of %s (toy/rig.gd DEF and art/hero3d)" % id, Rig.has(str(id)) and ResourceLoader.exists(Rig.DIR + str(id) + "_col.png") and ResourceLoader.exists(Rig.DIR + str(id) + "_mask.png"))
	for id in Draft.HERO_PRIOR:
		check("draft prior %s belongs to a hero" % id, HeroesDB.ORDER.has(id))
	p["prof"][hid] = 80.0
	var off: bool = Growth.sig_ready(p, hid)
	p["prof"][hid] = 91.0
	check("the signature needs mastery", not off and Growth.sig_ready(p, hid))
	var bad_runes := []
	for id in RunesDB.POOL:
		if not RunesDB.RUNES.has(id) or RunesDB.POOL.count(id) != 1:
			bad_runes.append(id)
	check("every wearable rune is in RUNES, once", bad_runes.is_empty() and RunesDB.POOL.size() >= 3, str(bad_runes))
	# specialisation pays: the same total, concentrated on the key abilities, is worth more
	var a: Dictionary = p.duplicate(true)
	var b: Dictionary = p.duplicate(true)
	for k in Profiles.ATTRS:
		a["attrs"][k] = 12
		b["attrs"][k] = 12
	var keys: Array = Growth.DIRS[Growth.dir_of(p)]["keys"]
	for k in keys:
		b["attrs"][k] = 16
	for k in Profiles.ATTRS:
		if not keys.has(k) and k != "teamwork":
			b["attrs"][k] = 10
	check("a specialist is worth more than an all-rounder", Growth.peak(b) + Growth.role_bonus(b) > Growth.peak(a) + Growth.role_bonus(a))
	# base
	World.team(w, h)["money"] = 30000
	var r1: Dictionary = Growth.upgrade(s, "gym")
	check("base upgrade", Growth.level(w, "gym") == 1 and Growth.train_mult(w) > 1.0, str(r1))
	check("upkeep grows", Growth.upkeep(w) == Growth.BASE_UPKEEP)
	# the reward after a win
	Growth.offer(s, "x1", "测试")
	var pend: Dictionary = Growth.pending(s)
	check("three different runes on offer", (pend["opts"] as Array).size() == 3 and pend["opts"][0] != pend["opts"][1] and pend["opts"][1] != pend["opts"][2])
	var got := Growth.take(s, 1)
	check("the chosen one is on the shelf", int((Growth.stock(w) as Dictionary).get(got, 0)) >= 1 and Growth.pending(s).is_empty())
	Growth.city_prize(s)
	for o in Growth.pending(s)["opts"]:
		var oi: Dictionary = Growth.option_info(s, str(o))
		check("city prize option %s" % o, str(oi["name"]) != "" and str(oi["desc"]) != "")
	# transfer market in S1: two or three affordable players with something special
	var rec: Array = load("res://game/league/market.gd").recommend(s, 3)
	check("S1 market has distinctive players", rec.size() >= 2, str(rec.size()))

func _goals() -> void:
	var s: Dictionary = Season.create(32, {"pick": "mute"})
	var g: Dictionary = Goals.all(s)
	for k in ["week", "season", "career"]:
		check("goal %s has a text" % k, str((g[k] as Dictionary).get("title", "")) != "", str(g[k]))
	check("notes as goals", Goals.note_goals(s).size() >= 3)
	check("only key maps are played by default", Goals.play_mode(s) == "key")

func _hands() -> void:
	check("ability 20: no scatter, no turn limit", Hands.curve(Hands.SPREAD, 20.0) == 0.0 and Hands.curve(Hands.TURN, 20.0) > 1.0e8)
	check("ability 11 and 5 as designed", absf(Hands.curve(Hands.SPREAD, 11.0) - 2.0) < 0.01 and absf(Hands.curve(Hands.SPREAD, 5.0) - 5.0) < 0.01 and absf(Hands.curve(Hands.TURN, 11.0) - 900.0) < 1.0)
	var gm := MatchT.new()
	root.add_child(gm)
	var top: Dictionary = Profiles.make("x", 20, {"ember": 60.0}, {})
	gm._start_rounds(["ember", "frost", "tide"], ["blade", "aegis", "lumen"], 1, 5, {"human": true, "hands": true, "profiles": [[top, Profiles.make("b", 11), Profiles.make("c", 11)], []]})
	var h = gm.player
	gm.hands.raw = h.position + Vector2(300, 77)
	check("at 20 the input passes unchanged", gm.hands.step(h, 0.02) == gm.hands.raw and gm.hands.now(h) == gm.hands.raw)
	gm.hands.setup(Profiles.make("y", 5, {"ember": 60.0}, {}), "ember", 3)
	gm.hands.raw = h.position + Vector2(300, 0)
	gm.hands.step(h, 0.02)
	gm.hands.raw = h.position + Vector2(-300, 0)
	var a1: Vector2 = gm.hands.step(h, 0.02)
	check("at 5 the hero turns slowly", absf((a1 - h.position).angle()) < deg_to_rad(20.0), str(rad_to_deg((a1 - h.position).angle())))
	for i in 40:
		gm.hands.step(h, 0.02)
	var err: float = absf(rad_to_deg(angle_difference((gm.hands.step(h, 0.02) - h.position).angle(), PI)))
	check("the scatter stays inside the circle", err <= 5.01, str(err))
	gm._clear_world()
	gm._start_rounds(["ember", "frost", "tide"], ["blade", "aegis", "lumen"], 1, 5, {"human": true})
	check("free matches keep the raw input", gm.hands == null)
	gm.queue_free()

func _combat() -> void:
	var gm := MatchT.new()
	root.add_child(gm)
	gm._start_rounds(["ember", "frost", "tide"], ["blade", "aegis", "lumen"], 1, 77, {"human": false})
	var r = gm.rounds
	while r.phase != "live" and gm.t < 60.0:
		gm.step(MatchT.DT)
	gm.heroes[3].position = gm.heroes[0].position + Vector2(60, 0)
	gm.damage(gm.heroes[3], gm.heroes[0], 99999.0, "skill", "pure")
	check("one down: the energy orb appears for that side", gm.heroes[0].dead and not r.orb.is_empty() and int(r.orb["team"]) == 0, str(r.orb))
	check("the outnumbered side fights harder", r.last_stand(0) > 1.0 and r.last_stand(1) < 1.0)
	if not r.orb.is_empty():
		r.orb["t"] = r.ORB_WARN + 0.1
		var pos: Vector2 = r.orb["pos"]
		for h in gm.heroes:
			if h != gm.heroes[1] and h.position.distance_to(pos) < 200.0:
				h.position += (h.position - pos).normalized() * 300.0
		gm.heroes[1].position = pos
		gm.step(MatchT.DT)
		check("picking it up brings the team mate back", not gm.heroes[0].dead and r.orb.is_empty())
	gm.queue_free()

func _art() -> void:
	var miss := []
	for hid in HeroesDB.ORDER:
		for f in ["hero_%s", "full_%s", "skill_%s_w", "skill_%s_q", "skill_%s_e", "skill_%s_r"]:
			if not ResourceLoader.exists("res://art/toy/%s.png" % (f % hid)):
				miss.append(f % hid)
	for id in ItemsDB.ORDER:
		if not ResourceLoader.exists("res://art/toy/item_%s.png" % id):
			miss.append("item_" + str(id))
	for id in RunesDB.POOL:
		if not ResourceLoader.exists("res://art/toy/rune_%s.png" % id):
			miss.append("rune_" + str(id))
	for id in Maps.ORDER:
		if not ResourceLoader.exists("res://art/toy/map_%s.png" % id):
			miss.append("map_" + str(id))
	for r in Growth.BASE_ORDER:
		for l in range(1, 4):
			if not ResourceLoader.exists("res://art/m3/base_%s%d.png" % [r, l]):
				miss.append("base_%s%d" % [r, l])
	check("every hero, skill, item, rune, map and room has its picture", miss.is_empty(), str(miss))
