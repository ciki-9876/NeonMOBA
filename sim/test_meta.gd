extends SceneTree
## Checks of M4-2 局外成长: 前世记忆 settling, the unlock tree, the opening effects, the hall of fame, the archive file.
## godot --headless --script res://sim/test_meta.gd
const Season = preload("res://game/league/season.gd")
const Meta = preload("res://game/league/meta.gd")
const Career = preload("res://game/league/career.gd")
const Finance = preload("res://game/league/finance.gd")
const World = preload("res://game/league/world.gd")
const Story = preload("res://game/story/story.gd")
const Cast = preload("res://game/league/cast_db.gd")
var fails := 0

func check(name: String, ok: bool, info := "") -> void:
	print(("PASS " if ok else "FAIL ") + name + ("" if info == "" else "  (" + info + ")"))
	if not ok:
		fails += 1

func rec(no: int, lg: String, playoff := "", worlds := "", up := false, city := "") -> Dictionary:
	return {"no": no, "human": {"tid": "spark", "league": lg, "rank": 1, "teams": 8, "playoff": playoff, "up": up, "down": false, "worlds": worlds, "city": city}}

## a finished career whose records are exactly `hist` (the season in progress is neutral: the human club is "nobody")
func fake(hist: Array, seed := 7, no := 6) -> Dictionary:
	var s: Dictionary = Season.create(seed, {"pick": "mute", "career_id": "t%d" % seed})
	s["history"] = hist
	s["no"] = no
	s["human"] = "nobody"
	for b in ["bear", "fish"]:
		s["world"]["players"][b]["team"] = "gone"
	return s

func line_pts(res: Dictionary, label: String) -> int:
	for l in res["lines"]:
		if str(l[0]).begins_with(label):
			return int(l[1])
	return 0

func _init() -> void:
	Meta.path = "user://meta_test.sav"
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Meta.path))
	# ---- settle: a great career
	var hist := [rec(1, "sec", "冠军", "", true, "冠军"), rec(2, "pro", "冠军"), rec(3, "pro", "四强", "冠军"), rec(4, "pro", "冠军"), rec(5, "pro", "亚军", "亚军")]
	var s := fake(hist)
	var st := Story.state(s)
	for pair in [["n_sky_s1", "sky_s1_title"], ["n_zp_up", "zp_s1_up"], ["n_bear", "bear_quit"]]:
		st["known"][pair[0]] = true
		st["failed"][pair[1]] = "S1W1"
	var arch := Meta.empty()
	var res := Meta.settle(s, arch)
	check("ending of the great career is 世界之巅", res["ending"] == "world_champ", str(res["ending"]))
	check("ending 60 + first bonus 30", line_pts(res, "结局") == 60 and line_pts(res, "第一次") == 30)
	check("city cup 3, one promotion 5", line_pts(res, "城市赛冠军") == 3 and line_pts(res, "升入职业联赛") == 5)
	check("two league titles 16, two worlds 10, one world title 15", line_pts(res, "职业联赛冠军") == 16 and line_pts(res, "参加世界赛") == 10 and line_pts(res, "世界赛冠军") == 15)
	check("three changed notes 6", line_pts(res, "改写历史") == 6 and int(res["changed"]) == 3, str(res["changed"]))
	check("no brother kept, finished S6 5", line_pts(res, "留住兄弟") == 0 and line_pts(res, "撑到最后") == 5)
	var sum := 0
	for l in res["lines"]:
		sum += int(l[1])
	check("total equals the lines", int(res["total"]) == sum and sum == 60 + 30 + 3 + 5 + 16 + 10 + 15 + 6 + 5, str(res["total"]))
	check("settle does not touch the archive", int(arch["memory"]) == 0 and (arch["hall"] as Array).is_empty())
	# repeat endings: no first bonus, brothers count
	arch["endings_seen"].append("world_champ")
	var kept := fake(hist)
	kept["world"]["players"]["fish"]["team"] = "nobody"
	kept["world"]["players"]["bear"]["team"] = "nobody"
	var res2 := Meta.settle(kept, arch)
	check("seen ending: no first-time bonus", line_pts(res2, "第一次") == 0 and not bool(res2["first"]))
	check("both brothers still at the club: 10", line_pts(res2, "留住兄弟") == 10 and int(res2["brothers"]) == 2)
	# ---- caps
	var caps := fake([rec(1, "pro", "冠军", "冠军", true, "冠军"), rec(2, "pro", "冠军", "冠军", true), rec(3, "pro", "冠军", "冠军", true), rec(4, "pro", "冠军", "冠军"), rec(5, "pro", "冠军", "冠军")], 9)
	var rc := Meta.settle(caps, Meta.empty())
	check("caps: 2 promotions 10, 3 league titles 24, 3 worlds 15, 2 world titles 30", line_pts(rc, "升入职业联赛") == 10 and line_pts(rc, "职业联赛冠军") == 24 and line_pts(rc, "参加世界赛") == 15 and line_pts(rc, "世界赛冠军") == 30)
	# ---- bankrupt halves the total
	var bk := fake([rec(1, "sec", "", "", false, "冠军"), rec(2, "sec")], 5, 3)
	bk["world"]["club"] = {"money": -100, "ledger": [], "crisis": 4, "bankrupt": true, "loans": [], "staff_pay": {}}
	var rb := Meta.settle(bk, Meta.empty())
	var before := 0
	for l in rb["lines"]:
		if not str(l[0]).begins_with("破产"):
			before += int(l[1])
	check("bankrupt: ending 散场, total halved (floor)", rb["ending"] == "bankrupt" and bool(rb["bankrupt"]) and int(rb["total"]) == int(floor(before * 0.5)) and line_pts(rb, "撑到最后") == 0, "%d / %d" % [before, int(rb["total"])])
	# ---- claim once
	var a2 := Meta.empty()
	var s2 := fake(hist, 21)
	var c1 := Meta.claim(s2, a2, 1000)
	var c2 := Meta.claim(s2, a2, 2000)
	check("claim: points added once", bool(c1["claimed"]) and not bool(c2["claimed"]) and int(a2["memory"]) == int(c1["total"]) and int(a2["lives"]) == 1)
	check("claim: hall entry, ending seen", (a2["hall"] as Array).size() == 1 and (a2["endings_seen"] as Array).has("world_champ") and int(a2["hall"][0]["points"]) == int(c1["total"]))
	check("hall entry fields", int(a2["hall"][0]["worlds_titles"]) == 1 and str(a2["hall"][0]["pick"]) != "" and (a2["hall"][0]["nodes"] as Array).is_empty())
	var s3 := fake(hist, 22)
	var c3 := Meta.claim(s3, a2, 3000)
	check("second career with the same ending: no first bonus", not bool(c3["first"]) and int(a2["lives"]) == 2)
	check("never claimed without claim(): a career abandoned earns nothing", int(Meta.empty()["memory"]) == 0)
	# ---- hall limit
	var a3 := Meta.empty()
	for i in 55:
		var sx := fake([rec(1, "sec")] if i % 2 == 0 else hist, 100 + i)
		Meta.claim(sx, a3, i)
	check("hall keeps at most 50 entries", (a3["hall"] as Array).size() == Meta.HALL_MAX and int(a3["lives"]) == 55)
	var lowest := 1000
	for e in a3["hall"]:
		lowest = mini(lowest, int(e["points"]))
	check("the lowest-point entries were dropped first", lowest >= 10, str(lowest))
	var r := Meta.records(a2)
	check("records: best ending, titles", r["best_ending"] == "world_champ" and int(r["worlds_titles"]) == 1 and int(r["endings_seen"]) == 1 and r["naked_best"] == "world_champ")
	# ---- the tree
	var t := Meta.empty()
	check("tree: 9 nodes shown, 265 points", Meta.visible_nodes().size() == 9 and Meta.total_cost() == 265, str(Meta.total_cost()))
	check("tree: 老人 is open since the coach system (M4-4)", Meta.visible_nodes().has("oldman"))
	t["memory"] = 30
	var poor := Meta.empty()
	poor["memory"] = 10
	check("node states", Meta.node_state(t, "recall1") == "buyable" and Meta.node_state(t, "recall2") == "locked" and Meta.node_state(poor, "recall1") == "poor")
	check("buy: deducts and unlocks", Meta.buy(t, "recall1") and int(t["memory"]) == 10 and Meta.node_state(t, "recall1") == "unlocked")
	check("buy: refuses poor, locked, hidden, repeat", not Meta.buy(t, "feel1") and not Meta.buy(t, "recall2") and not Meta.buy(t, "oldman") and not Meta.buy(t, "recall1") and int(t["memory"]) == 10)
	t["unlocked"].append("money1")
	check("usable: only unlocked ones, in tree order", Meta.usable(t, ["money1", "feel2", "recall1", "oldman"]) == ["recall1", "money1"])
	# ---- the archive file
	var f := Meta.empty()
	Meta.claim(fake(hist, 31), f, 5)
	f["unlocked"] = ["recall1", "money1"]
	f["enabled"] = ["money1"]
	check("archive saves", Meta.save_archive(f))
	var g := Meta.load_archive()
	check("archive round trip", g == f)
	check("no temp file left", not FileAccess.file_exists(Meta.path + ".tmp"))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Meta.path))
	check("missing file: an empty archive that counts as new", Meta.is_new(Meta.load_archive()))
	var bad := FileAccess.open(Meta.path, FileAccess.WRITE)
	bad.store_var({"magic": "nope"})
	bad.close()
	check("broken file: an empty archive", Meta.is_new(Meta.load_archive()))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Meta.path))
	# ---- the opening effects
	var base: Dictionary = Season.create(77, {"pick": "mute", "career_id": "x"})
	var m_all: Array = ["recall1", "recall2", "money1", "money2", "feel2", "eye", "bond"]
	var full: Dictionary = Season.create(77, {"pick": "mute", "meta": m_all, "career_id": "y"})
	var none: Dictionary = Season.create(77, {"pick": "mute", "meta": []})
	check("no nodes: the same opening as without the option", hash(base["world"]) == hash(none["world"]) and hash(base["leagues"]) == hash(none["leagues"]))
	check("career info carried", full["career"]["id"] == "y" and full["career"]["pick"] == "mute" and (full["career"]["meta"] as Array).size() == m_all.size())
	check("money +10000", Finance.money(full["world"]) == Finance.money(base["world"]) + 10000, "%d vs %d" % [Finance.money(full["world"]), Finance.money(base["world"])])
	var kb: Dictionary = Story.state(base)["known"]
	var kf: Dictionary = Story.state(full)["known"]
	var all_known := true
	for n in Meta.RECALL1 + Meta.RECALL2:
		all_known = all_known and kf.has(n) and not kb.has(n)
	check("recall I and II: 8 more notes known at the start", all_known)
	var tm: Dictionary = World.team(full["world"], "spark")
	var runes_ok: bool = not tm["runes"].is_empty()
	for pid in tm["players"]:
		for hid in full["world"]["players"][pid]["sig"]:
			runes_ok = runes_ok and tm["runes"][hid] == {"r_vital": 2, "r_edge": 2, "r_guard": 2}
	check("feel II: 2 layers on every signature hero", runes_ok and World.team(base["world"], "spark")["runes"].is_empty())
	var one: Dictionary = Season.create(77, {"pick": "mute", "meta": ["feel1"]})
	var l1: bool = true
	for pid in World.team(one["world"], "spark")["players"]:
		for hid in one["world"]["players"][pid]["sig"]:
			l1 = l1 and World.team(one["world"], "spark")["runes"][hid]["r_edge"] == 1
	check("feel I: 1 layer", l1)
	check("bond: relations +15", World.rel(full["world"], Cast.PROTAGONIST, "bear") == minf(100.0, World.rel(base["world"], Cast.PROTAGONIST, "bear") + 15.0) and World.rel(full["world"], Cast.PROTAGONIST, "fish") == minf(100.0, World.rel(base["world"], Cast.PROTAGONIST, "fish") + 15.0))
	check("bond: satisfaction +10 (capped at 100)", float(full["world"]["players"]["bear"]["sat"]) == minf(100.0, float(base["world"]["players"]["bear"].get("sat", 70.0)) + 10.0))
	check("eye: one more walk-on candidate, the others unchanged", (full["world"]["walkons"] as Array).size() == (base["world"]["walkons"] as Array).size() + 1 and full["world"]["walkons"].slice(0, 2) == base["world"]["walkons"])
	var pw := World.build_fixed(77, "", true)
	check("eye: the pick screen world matches the career world", World.pick_options(pw).size() == World.pick_options(World.build_fixed(77)).size() + 1 and pw["walkons"] == full["world"]["walkons"])
	# the opening still plays: a season runs and the career id survives the next season
	Season.quick_to_end(full)
	while not Story.pending(full).is_empty():
		Story.auto_resolve(full)
	var nx: Dictionary = Season.next_season(full)
	check("the career info carries into the next season", nx["career"]["id"] == "y" and nx["career"]["pick"] == "mute")
	print("FAILS: %d" % fails)
	quit(1 if fails > 0 else 0)
