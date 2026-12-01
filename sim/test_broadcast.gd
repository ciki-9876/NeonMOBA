extends SceneTree
## Checks of M4-5 转播包装 (logic part): series statistics and MVP, 研究对手 hero usage, commentary text.
## The screens themselves are covered by sim/smoke_broadcast.gd.
##   godot --headless --script res://sim/test_broadcast.gd
const Season = preload("res://game/league/season.gd")
const Series = preload("res://game/league/series.gd")
const Commentary = preload("res://game/league/commentary.gd")
var fails := 0

func check(name: String, ok: bool, info := "") -> void:
	print(("PASS " if ok else "FAIL ") + name + ("" if info == "" else "  (" + info + ")"))
	if not ok:
		fails += 1

func _initialize() -> void:
	var s: Dictionary = Season.create(41, {"pick": "mute"})
	var g := 0
	while (s["done"] as Array).size() < 6 and g < 20:
		g += 1
		Season.quick_rest(s, false)
		Season.advance(s)
	var done: Array = s["done"]
	check("some series were played", done.size() >= 6, str(done.size()))
	var ser: Dictionary = done[0]
	var st := Series.series_stats(ser)
	check("stats cover 6 players", st.size() == 6, str(st.size()))
	var k := 0
	var kk := 0
	for m in ser["maps"]:
		for pid in m["players"]:
			kk += int(m["players"][pid]["k"])
	for pid in st:
		k += int(st[pid]["k"])
	check("series kills = sum of the maps' kills", k == kk, "%d %d" % [k, kk])
	var maps_ok := true
	for pid in st:
		maps_ok = maps_ok and int(st[pid]["maps"]) == (ser["maps"] as Array).size() and int(st[pid]["wins"]) <= int(st[pid]["maps"])
	check("every starter played every map; wins <= maps", maps_ok)
	var mvp := Series.series_mvp(ser)
	var win_side: int = 0 if str(ser["winner"]) == str(ser["a"]) else 1
	check("series MVP comes from the winning side", mvp != "" and int(st[mvp]["side"]) == win_side, mvp)
	var best := -1e9
	for pid in st:
		if int(st[pid]["side"]) == win_side:
			best = maxf(best, float(st[pid]["score"]))
	check("series MVP has the best score of the winners", absf(float(st[mvp]["score"]) - best) < 0.0001)
	check("no maps = no MVP", Series.series_mvp(Series.create("x", "a", "b")) == "")
	# usage
	var t: String = str(ser["a"])
	var picks := Series.hero_usage(s, t, "picks")
	var n := 0
	for hid in picks:
		n += int(picks[hid])
	var maps_of_t := 0
	for x in done:
		for side in 2:
			if Series.tid(x, side) == t:
				maps_of_t += (x["maps"] as Array).size()
	check("a club picks 3 heroes per map it played", n == maps_of_t * 3, "%d vs %d" % [n, maps_of_t * 3])
	var bans := Series.hero_usage(s, t, "bans")
	var nb := 0
	for hid in bans:
		nb += int(bans[hid])
	check("a club bans 2 heroes per map it played", nb == maps_of_t * 2, "%d vs %d" % [nb, maps_of_t * 2])
	var top := Series.top_heroes(picks, 3)
	check("top heroes are sorted and at most 3", top.size() <= 3 and (top.size() < 2 or int(top[0][1]) >= int(top[1][1])))
	check("no usage for an unknown club", Series.hero_usage(s, "nobody").is_empty())
	# commentary
	var all_text := true
	for i in 6:
		all_text = all_text and Commentary.kill("星火", "阿杰", "小王", "烬线", 0, false, i) != ""
	check("kill lines are never empty", all_text)
	check("kill variants rotate", Commentary.kill("星火", "A", "B", "烬线", 0, false, 0) != Commentary.kill("星火", "A", "B", "烬线", 0, false, 1))
	check("first blood mentions the killer", Commentary.kill("星火", "阿杰", "小王", "烬线", 1, true, 0).contains("阿杰"))
	check("streak 3 / 5 / 7 have their own lines", Commentary.kill("星火", "阿杰", "小王", "烬线", 3, false, 0).contains("3") and Commentary.kill("星火", "阿杰", "小王", "烬线", 5, false, 0).contains("5") and Commentary.kill("星火", "阿杰", "小王", "烬线", 7, false, 0).contains("超神"))
	check("match point is called", Commentary.round_end("星火", "占领核心", [3, 1], 4, 0).contains("赛点"))
	check("the last round ends the map", Commentary.round_end("星火", "占领核心", [4, 1], 4, 0).contains("结束"))
	check("a draw round is a draw", Commentary.round_end("", "同归于尽", [1, 1], 4, 0).contains("战平"))
	check("economy: tight and lead", Commentary.economy("A", "B", 100).contains("紧") and Commentary.economy("A", "B", -900).contains("B"))
	print("fails: %d" % fails)
	quit(1 if fails > 0 else 0)
