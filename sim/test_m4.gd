extends SceneTree
## Checks of M4-1 生涯主干: 世界赛 (instant and week by week), BO1 veto, the S6 end, the ending, the career record.
## godot --headless --script res://sim/test_m4.gd
const Season = preload("res://game/league/season.gd")
const Worlds = preload("res://game/league/worlds.gd")
const Career = preload("res://game/league/career.gd")
const Calendar = preload("res://game/league/calendar.gd")
const Training = preload("res://game/league/training.gd")
const Finance = preload("res://game/league/finance.gd")
const Draft = preload("res://game/league/draft.gd")
const Story = preload("res://game/story/story.gd")
const Save = preload("res://game/save.gd")
var fails := 0

func check(name: String, ok: bool, info := "") -> void:
	print(("PASS " if ok else "FAIL ") + name + ("" if info == "" else "  (" + info + ")"))
	if not ok:
		fails += 1

func n_teams(s: Dictionary) -> int:
	return (s["world"]["teams"] as Array).size()

func career(seed: int) -> Dictionary:
	var s: Dictionary = Season.create(seed, {"pick": "mute"})
	for i in 7:
		Season.quick_to_end(s)
		if Season.career_over(s):
			break
		while not Story.pending(s).is_empty():
			Story.auto_resolve(s)
		s = Season.next_season(s)
	return s

func _init() -> void:
	# a whole career, instantly
	var s := career(11)
	check("the career ends after S6", int(s["no"]) == Season.LAST_SEASON and Season.career_over(s) and str(s["phase"]) == "done", "S%d %s" % [s["no"], s["phase"]])
	var hist: Array = s["history"]
	var all_worlds := true
	for h in hist:
		all_worlds = all_worlds and h.has("worlds") and str(h["worlds"]["champion"]) != "" and h.has("human")
	check("every season has a 世界赛 champion and a human record in the history", hist.size() == 5 and all_worlds, str(hist.size()))
	check("the foreign clubs leave the world after the event", n_teams(s) == 16, str(n_teams(s)))
	var recs := Career.seasons(s)
	var end := Career.ending(s)
	check("the career record has 6 seasons and an ending", recs.size() == 6 and str(end.get("title", "")) != "", "%d %s" % [recs.size(), end.get("title", "")])
	var s2: Dictionary = Season.create(11, {"pick": "mute"})
	Season.quick_to_end(s2)
	check("same seed, same 世界赛 result", str(s2["worlds"]["champion"]) == str(hist[0]["worlds"]["champion"]) and str(s2["worlds"]["runner"]) == str(hist[0]["worlds"]["runner"]))
	# endings by hand
	var fake: Dictionary = Season.create(3, {"pick": "mute"})
	fake["history"] = [{"no": 1, "human": {"league": "sec", "rank": 3, "playoff": "", "up": false, "worlds": ""}}]
	check("never promoted = 未完成的梦", str(Career.ending(fake)["id"]) == "sec_team", str(Career.ending(fake)["id"]))
	fake["history"].append({"no": 2, "human": {"league": "pro", "rank": 1, "playoff": "冠军", "up": false, "worlds": "亚军"}})
	check("a worlds final beats a domestic title", str(Career.ending(fake)["id"]) == "world_final", str(Career.ending(fake)["id"]))
	Finance.money(fake["world"])
	fake["world"]["club"]["bankrupt"] = true
	check("bankruptcy = 散场", str(Career.ending(fake)["id"]) == "bankrupt")
	# BO1 veto
	var v := Draft.new_veto()
	v["bo"] = 1
	check("BO1 veto: one pick by A, then done", Draft.veto_side(v) == 0 and Draft.veto_action(v) == "pick")
	Draft.veto_apply(v, str(v["pool"][0]))
	check("BO1 veto done after the pick", Draft.veto_action(v) == "done" and (v["maps"] as Array).size() == 1, str(v))
	# week by week, the human club in it
	var t: Dictionary = Season.create(12, {"pick": "mute"})
	var g := 0
	while str(t["phase"]) != "promo" and g < 40:
		g += 1
		Season.quick_rest(t, false)
		Season.advance(t)
	Season.quick_rest(t, false)
	t["leagues"]["pro"]["champion"] = "spark"
	t["leagues"]["pro"]["runner"] = "sky"
	Season.advance(t)
	check("the qualified human club plays the 世界赛 week by week", str(t["phase"]) == "worlds" and Worlds.human_in(t) and n_teams(t) == 22, "%s %d" % [t["phase"], n_teams(t)])
	var hs: Dictionary = Season.human_series(t)
	check("group games are BO1", int(hs.get("best_of", 0)) == 1 and str(hs.get("kind", "")) == "group")
	var keys := []
	var idx := []
	var money0: int = Finance.money(t["world"])
	g = 0
	while str(t["phase"]) == "worlds" and g < 10:
		g += 1
		keys.append(Training.stage_key(t))
		idx.append(Calendar.week_index(t))
		if g == 2:
			var bytes := var_to_bytes(t)
			var back: Dictionary = bytes_to_var(bytes)
			check("a season in the middle of the 世界赛 survives a save round-trip", var_to_bytes(back) == bytes)
		Season.quick_rest(t, false)
		Season.advance(t)
	check("5 rounds: 3 group rounds, semis, final", g == 5 and str(t["phase"]) == "done", "%d %s" % [g, t["phase"]])
	var uniq := {}
	for k in keys:
		uniq[k] = true
	check("each round is its own calendar week and training stage", uniq.size() == 5 and idx == [idx[0], idx[0] + 1, idx[0] + 2, idx[0] + 3, idx[0] + 4], str(idx))
	var pl := Worlds.human_place(t)
	check("the human club gets a placing and its prize", pl != "" and t["worlds"]["place"].size() == 8, pl)
	check("the foreign clubs are gone afterwards, names kept", n_teams(t) == 16 and Worlds.name_of(t, "x_hwk") == "苍鹰")
	var tb := Worlds.group_table(t, 0)
	var wsum := 0
	for r in tb:
		wsum += int(r["w"])
	check("a group table has 6 games", wsum == 6 and tb.size() == 4, str(tb))
	print("RESULT %s (%d failed)" % ["OK" if fails == 0 else "FAILED", fails])
	quit(1 if fails > 0 else 0)
