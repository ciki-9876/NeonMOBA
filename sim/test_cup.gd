extends SceneTree
## Checks of M4-3 联赛杯 (跨层级杯赛): the draw, the bracket, the calendar weeks, prizes, the human club knocked out,
## determinism, saves, old saves without a cup.   godot --headless --script res://sim/test_cup.gd
const Season = preload("res://game/league/season.gd")
const Cup = preload("res://game/league/cup.gd")
const Calendar = preload("res://game/league/calendar.gd")
const Series = preload("res://game/league/series.gd")
const Finance = preload("res://game/league/finance.gd")
const Story = preload("res://game/story/story.gd")
const Save = preload("res://game/save.gd")
var fails := 0

func check(name: String, ok: bool, info := "") -> void:
	print(("PASS " if ok else "FAIL ") + name + ("" if info == "" else "  (" + info + ")"))
	if not ok:
		fails += 1

## play one season stage by stage; returns {"phases": [phase per stage], "idx": [calendar week index per stage]}
func play(s: Dictionary) -> Dictionary:
	var phases := []
	var idx := []
	var g := 0
	while str(s["phase"]) != "done" and g < 80:
		g += 1
		phases.append(str(s["phase"]))
		idx.append(Calendar.week_index(s))
		Season.quick_rest(s, false)
		Season.advance(s)
	while not Story.pending(s).is_empty():
		Story.auto_resolve(s)
	return {"phases": phases, "idx": idx}

func _init() -> void:
	var s: Dictionary = Season.create(31, {"pick": "mute"})
	var pro0: Array = (s["leagues"]["pro"]["teams"] as Array).duplicate()
	var r := play(s)
	var C: Dictionary = s["cup"]
	check("a cup exists, finished, with a champion and a runner-up", Cup.has(s) and bool(C["over"]) and str(C["champion"]) != "" and str(C["runner"]) != "")
	var sizes := []
	for rd in C["rounds"]:
		sizes.append((rd as Array).size())
	check("bracket 8 / 4 / 2 / 1", sizes == [8, 4, 2, 1], str(sizes))
	var r1 := true
	var seen := {}
	for t in C["rounds"][0]:
		var pa: bool = pro0.has(str(t["a"]))
		var pb: bool = pro0.has(str(t["b"]))
		r1 = r1 and (pa != pb) and not seen.has(str(t["a"])) and not seen.has(str(t["b"]))
		seen[str(t["a"])] = true
		seen[str(t["b"])] = true
	check("round 1: 16 clubs once each, every tie 职业 vs 次级", r1 and seen.size() == 16)
	var bo_ok := true
	for i in 4:
		for t in C["rounds"][i]:
			bo_ok = bo_ok and int(t["best_of"]) == Cup.BEST_OF[i] and (Cup.BEST_OF[i] == 3 or int(t["veto"]["bo"]) == 1)
	check("BO1 / BO1 / BO3 / BO3", bo_ok)
	var bracket := true
	for i in range(1, 4):
		for k in (C["rounds"][i] as Array).size():
			var prev: Array = C["rounds"][i - 1]
			bracket = bracket and str(C["rounds"][i][k]["a"]) == str(prev[2 * k]["winner"]) and str(C["rounds"][i][k]["b"]) == str(prev[2 * k + 1]["winner"])
	check("fixed bracket: winners of ties 2k and 2k+1 meet", bracket)
	var fin: Dictionary = C["rounds"][3][0]
	check("champion won the final", str(fin["winner"]) == str(C["champion"]))
	# calendar: one week per stage, no gaps and no repeats
	var idx: Array = r["idx"]
	var mono := true
	for i in range(1, idx.size()):
		mono = mono and int(idx[i]) == int(idx[i - 1]) + 1
	var n_cup: int = (r["phases"] as Array).count("cup")
	check("calendar weeks are consecutive across the season", mono, str(idx))
	check("cup weeks sit after regular weeks 2, 3, 4, 5", n_cup == Cup.stages(s) and (n_cup == 0 or str(r["phases"][Cup.FIRST_WEEK]) == "cup"), str(r["phases"]))
	var place: String = Cup.human_place(s)
	check("the human placing matches the weeks played (%s, %d cup weeks)" % [place, n_cup], place != "" and n_cup == (4 if place in ["冠军", "亚军"] else (3 if place == "四强" else (2 if place == "八强" else 1))))
	# the league table is untouched by the cup
	var st: Array = Season.standings(s, "sec")
	var all7 := true
	for row in st:
		all7 = all7 and int(row["w"]) + int(row["l"]) == 7
	check("standings count only the 7 regular series", all7)
	# prizes
	var win_sum := 0
	var cup_lines := 0
	for e in Finance.club(s["world"])["ledger"]:
		if str(e["text"]).begins_with("联赛杯"):
			win_sum += int(e["amt"])
			cup_lines += 1
	var expect := 0
	var h: String = str(s["human"])
	for rd in C["rounds"]:
		for t in rd:
			if str(t["winner"]) == h:
				expect += int(Cup.WIN_PRIZE[int(t["round"])])
	if place == "冠军":
		expect += Cup.TITLE_PRIZE
	elif place == "亚军":
		expect += Cup.RUNNER_PRIZE
	check("prize money booked for the human club", win_sum == expect and cup_lines > 0 or expect == 0, "%d vs %d" % [win_sum, expect])
	# history and the career record
	var nx: Dictionary = Season.next_season(s)
	check("history keeps the cup", nx["history"][0]["cup"]["champion"] == str(C["champion"]) and nx["history"][0]["human"]["cup"] == place)
	check("the next season has its own, fresh cup", not nx.has("cup"))
	# over many seeds: monotonic calendar and sane placings
	var places := {}
	var bad := 0
	var champs := {"pro": 0, "sec": 0}
	for sd in range(100, 120):
		var t: Dictionary = Season.create(sd, {"pick": "mute"})
		var rr := play(t)
		var ix: Array = rr["idx"]
		for i in range(1, ix.size()):
			if int(ix[i]) != int(ix[i - 1]) + 1:
				bad += 1
		places[Cup.human_place(t)] = int(places.get(Cup.human_place(t), 0)) + 1
		champs[Season.league_of(t, str(t["cup"]["champion"]))] = int(champs.get(Season.league_of(t, str(t["cup"]["champion"])), 0)) + 1
		if not bool(t["cup"]["over"]):
			bad += 1
	check("20 seasons: calendar always consecutive, cup always finished", bad == 0, str(bad))
	print("  human placings: ", places, "  cup champions by league (league of the club after the season): ", champs)
	# determinism and a save in the middle of the cup
	var a: Dictionary = Season.create(77, {"pick": "mute"})
	var b: Dictionary = Season.create(77, {"pick": "mute"})
	play(a)
	play(b)
	check("same seed, same cup", hash(a["cup"]) == hash(b["cup"]) and hash(a["world"]) == hash(b["world"]))
	var m: Dictionary = Season.create(77, {"pick": "mute"})
	var g := 0
	while str(m["phase"]) != "cup" and str(m["phase"]) != "done" and g < 40:
		g += 1
		Season.quick_rest(m, false)
		Season.advance(m)
	check("reached a cup week", str(m["phase"]) == "cup", str(m["phase"]))
	Save.save_season(m, "cuptest")
	var ld: Dictionary = Save.load_season("cuptest")
	Save.delete("cuptest")
	check("save in a cup week reads back identical", hash(ld) == hash(m))
	play(m)
	play(ld)
	check("loaded save continues to the same cup", hash(m["cup"]) == hash(ld["cup"]) and hash(m["world"]) == hash(ld["world"]))
	# an old save (no cup) that is already past week 2 never grows a cup
	var o: Dictionary = Season.create(88, {"pick": "mute"})
	Season.quick_rest(o, false)
	Season.advance(o)
	Season.quick_rest(o, false)
	Season.advance(o)
	Season.quick_rest(o, false)
	Season.advance(o)
	o.erase("cup")
	var ro := play(o)
	check("old save without a cup: no cup weeks, season completes", not o.has("cup") and not (ro["phases"] as Array).has("cup") and str(o["phase"]) == "done")
	print("FAILS: %d" % fails)
	quit(1 if fails > 0 else 0)
