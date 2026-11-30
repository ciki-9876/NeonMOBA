extends SceneTree
## Checks of M3: story scenes (director, stages, memories, callbacks, coverage, person logs), club money and the
## transfer market. godot --headless --script res://sim/test_m3.gd
const Season = preload("res://game/league/season.gd")
const World = preload("res://game/league/world.gd")
const Series = preload("res://game/league/series.gd")
const Story = preload("res://game/story/story.gd")
const Scenes = preload("res://game/story/scenes.gd")
const ScenesDB = preload("res://game/story/scenes_db.gd")
const Rules = preload("res://game/story/rules.gd")
const Finance = preload("res://game/league/finance.gd")
const Market = preload("res://game/league/market.gd")
var fails := 0

func check(name: String, ok: bool, info := "") -> void:
	print(("PASS " if ok else "FAIL ") + name + ("" if info == "" else "  (" + info + ")"))
	if not ok:
		fails += 1

func pending_ids(s: Dictionary) -> Array:
	return Story.pending(s).map(func(x): return str(x["event"]))

func take(s: Dictionary, id: String, choice: int) -> Array:
	for it in Story.pending(s).duplicate():
		if str(it["event"]) == id:
			return Story.resolve(s, int(it["uid"]), choice)
	return ["<missing>"]

## play the human's series of this stage quickly, then advance
func week(s: Dictionary) -> void:
	Season.quick_rest(s, true)
	var hs := Season.human_series(s)
	if not hs.is_empty() and not Series.done(hs):
		Series.quick_play(hs, s, Season.rng_of(s))
		Season.finish_series(s, hs)
	Season.advance(s)

func _initialize() -> void:
	# ---------------------------------------------------------------- scene data
	var bad := []
	for id in ScenesDB.SCENES:
		var sc: Dictionary = ScenesDB.SCENES[id]
		var n_past := 0
		for c in sc.get("choices", []):
			n_past += 1 if bool(c.get("past", false)) else 0
			if bool(c.get("past", false)) and c.has("if"):
				bad.append("%s: past choice has a condition" % id)
		if not (sc.get("choices", []) as Array).is_empty() and n_past != 1:
			bad.append("%s: %d past choices" % [id, n_past])
		for b in sc.get("beats", []):
			if b.has("cb") and not b.has("alt"):
				bad.append("%s: callback without alt" % id)
	check("scene data: one past choice, no conditions on it, callbacks have a fallback", bad.is_empty(), str(bad))

	# ---------------------------------------------------------------- S1 opening
	var s: Dictionary = Season.create(7, {"pick": "rin"})
	check("week 1: the rebirth scene and the group chat are offered", pending_ids(s).has("sc_rebirth") and pending_ids(s).has("sc_group_chat"), str(pending_ids(s)))
	var it: Dictionary = {}
	for x in Story.pending(s):
		if str(x["event"]) == "sc_rebirth":
			it = x
	var d: Dictionary = Story.describe(s, it)
	check("a scene describes itself with beats and choices", bool(d.get("scene", false)) and (d["beats"] as Array).size() >= 4 and (d["choices"] as Array).size() == 2,
		str((d["beats"] as Array).size()))
	var d2: Dictionary = Story.describe(s, it)
	check("variants are fixed for a career", var_to_str(d["beats"]) == var_to_str(d2["beats"]))
	var rep: Array = take(s, "sc_rebirth", 0)
	check("a choice returns its reply beats", rep.size() == 1 and str(rep[0]["name"]) != "", str(rep))
	check("enter effect: the protagonist's stage moved", Scenes.stage_of(s, "hero_pc") == "带队的人")
	check("choice effect: a memory", Scenes.remembers(s, "hero_pc", "promise_zhou"))
	take(s, "sc_group_chat", 0)
	check("the support memory 「失误了我来背」", Scenes.remembers(s, "fish", "ash_backs_him"))
	check("callback: the strongest memory of 小鱼", Scenes.callback(s, "best:fish").find("我来背") >= 0, Scenes.callback(s, "best:fish"))
	check("callback: nothing remembered = empty (the beat uses alt)", Scenes.callback(s, "best:bear") == "")

	# ---------------------------------------------------------------- the season with the player's choices
	var seen := {}
	var guard := 0
	while str(s["phase"]) != "done" and guard < 40:
		guard += 1
		for x in Story.pending(s).duplicate():
			var id: String = str(x["event"])
			seen[id] = true
			var dd: Dictionary = Story.describe(s, x)
			var ch := 0
			match id:
				"bear_family_call": ch = 1 if (dd["avail"] as Array)[1] else 0
				"sc_fish_slump": ch = 0
				"sc_bear_breakfast": ch = 0
				"sc_qin_sighting": ch = 0
				"fin_crisis": ch = 1
				_: ch = 0 if not bool(dd.get("scene", false)) else maxi(0, Scenes.past_choice(ScenesDB.SCENES[id]))
			if bool(dd.get("scene", false)) and (dd["choices"] as Array).is_empty():
				ch = -1
			Story.resolve(s, int(x["uid"]), ch)
		week(s)
	check("the season reaches the end", str(s["phase"]) == "done")
	check("bear: the breakfast-shop visit unlocks the extra option", Story.state(s)["flags"].has("bear_knows_family") and Story.state(s)["flags"].has("bear_stayed"),
		str(Story.state(s)["flags"].keys()))
	check("bear's stage: 定海神针", Scenes.stage_of(s, "bear") == "定海神针", Scenes.stage_of(s, "bear"))
	check("秦岚 noticed (qin_interest) and her note recalled", Story.state(s)["flags"].has("qin_interest") and Story.state(s)["known"].has("n_qin"))
	check("the end-of-season scenes are waiting (fish offer, rooftop)", pending_ids(s).has("fish_sky_offer") and pending_ids(s).has("sc_s1_roof"), str(pending_ids(s)))
	var fd: Dictionary = {}
	for x in Story.pending(s):
		if str(x["event"]) == "fish_sky_offer":
			fd = Story.describe(s, x)
	var cb_line := ""
	for b in fd.get("beats", []):
		if str(b["t"]).begins_with("你还记得"):
			cb_line = str(b["t"])
	check("the offer scene calls back what 小鱼 remembers", cb_line != "", cb_line)
	take(s, "fish_sky_offer", 0)
	check("小鱼 stays: stage and memory", Scenes.stage_of(s, "fish") == "留下来的兄弟" and Scenes.remembers(s, "fish", "chose_to_stay"))
	var roof: Dictionary = {}
	for x in Story.pending(s):
		if str(x["event"]) == "sc_s1_roof":
			roof = Story.describe(s, x)
	var roof_txt := " / ".join((roof.get("beats", []) as Array).map(func(b): return str(b["t"])))
	check("rooftop: three people, the text follows what happened", roof_txt.find("三个人") >= 0, roof_txt.left(120))
	take(s, "sc_s1_roof", -1)
	var cov: Dictionary = Scenes.coverage(s)
	print("  coverage: played %d / %d, missed %s" % [(cov["played"] as Array).size(), int(cov["total"]), str(cov["missed"])])
	check("coverage: most S1 scenes were played", (cov["played"] as Array).size() >= 10, str(cov["played"]))
	for pid in ["hero_pc", "bear", "fish"]:
		for line in Scenes.person_log(s, pid):
			print("  " + str(line))
	check("epilogue of 大熊 uses his stage and memories", Scenes.epilogue(s, "bear").find("留了下来") >= 0 and Scenes.epilogue(s, "bear").find("记得") >= 0,
		Scenes.epilogue(s, "bear"))

	# ---------------------------------------------------------------- money
	var c: Dictionary = Finance.club(s["world"])
	check("the books have entries", (c["ledger"] as Array).size() > 10, str((c["ledger"] as Array).size()))
	var sheet: Dictionary = Finance.weekly_sheet(s)
	check("weekly sheet: income and costs", (sheet["income"] as Array).size() >= 1 and (sheet["costs"] as Array).size() >= 4, str(sheet["net"]))
	print("  money at the end of S1: %d (net per week %d)" % [Finance.money(s["world"]), int(sheet["net"])])

	# ---------------------------------------------------------------- market (off-season window)
	check("the window is open after the season", Market.window_open(s))
	var w: Dictionary = s["world"]
	var vs := []
	for pid in ["zero", "rin", "bear", "hero_pc"]:
		vs.append("%s %d" % [pid, Market.value(w["players"][pid])])
	print("  values: " + ", ".join(vs))
	check("a star is worth more than a rookie", Market.value(w["players"]["zero"]) > 3 * Market.value(w["players"]["bear"]))
	var wz := Market.willingness(s, "zero", "spark", "top")
	check("Zero does not want to join a sec club", Market.will_label(wz) == "不愿意", "%.0f" % wz)
	var r0: Dictionary = Market.offer(s, {"pid": "zero", "fee": 999999999, "pay": "top", "years": 2})
	check("an offer while the roster is full fails", not bool(r0["ok"]), str(r0["why"]))
	var full := (World.team(w, "spark")["players"] as Array).size()
	check("spark has 4 players", full == 4, str(full))
	var fa: Array = Market.free_agents(s)
	check("free agents are listed", not fa.is_empty())
	var r1: Dictionary = Market.offer(s, {"pid": str(fa[0]["pid"]), "fee": int(fa[0]["fee"]), "pay": str(fa[0]["pay"]), "years": 2})
	check("roster full: sign nobody", not bool(r1["ok"]) and str(r1["why"]).find("阵容已满") >= 0, str(r1["why"]))
	var sell_pid := ""
	for pid in World.team(w, "spark")["players"]:
		if pid != "hero_pc" and pid != "bear" and pid != "fish":
			sell_pid = str(pid)
	var money0 := Finance.money(w)
	var rs: Dictionary = Market.release(s, sell_pid) if Market.buyer(s, sell_pid).is_empty() else Market.sell(s, sell_pid)
	check("selling or releasing frees a slot", bool(rs["ok"]) and (World.team(w, "spark")["players"] as Array).size() == 3, str(rs["why"]))
	print("  " + str(rs["why"]) + "  money %d -> %d" % [money0, Finance.money(w)])
	var signed := false
	for x in Market.free_agents(s, 60):
		if str(x["label"]) != "不愿意" and int(x["fee"]) <= Finance.money(w):
			var r2: Dictionary = Market.offer(s, {"pid": str(x["pid"]), "fee": int(x["fee"]), "pay": str(x["pay"]), "years": 2})
			if bool(r2["ok"]):
				signed = true
				print("  " + str(r2["why"]))
				break
	check("a willing free agent signs", signed)
	var rq: Dictionary = Market.hire_coach(s, "qin")
	check("秦岚 can be hired after the night at the cafe", bool(rq["ok"]) and str(World.team(w, "spark")["coach"]) == "qin", str(rq["why"]))
	check("her wage is on the weekly sheet", str(Finance.weekly_sheet(s)["costs"]).find("秦岚") >= 0)
	# renewals
	var renew_n := 0
	for x in Story.pending(s):
		if str(x["event"]) == "renew_talk":
			renew_n += 1
	print("  renewal talks waiting: %d" % renew_n)
	var nxt := Season.next_season(s)
	check("qin stays with spark (her S2 move to 天穹 did not happen)", str(nxt["world"]["staff"]["qin"]["team"]) == "spark" and Story.state(nxt)["failed"].has("qin_to_sky"))
	check("S2 starts with a full spark roster", (World.team(nxt["world"], "spark")["players"] as Array).size() == 4)

	# ---------------------------------------------------------------- crisis and bankruptcy
	var b: Dictionary = Season.create(9, {"pick": "rock"})
	Story.auto_resolve(b)
	Finance.club(b["world"])["money"] = -3000
	week(b)
	check("in the red: the crisis event arrives", pending_ids(b).has("fin_crisis"), str(pending_ids(b)))
	var before := Finance.money(b["world"])
	take(b, "fin_crisis", 1)
	check("the loan pays in and is paid back weekly", Finance.money(b["world"]) == before + 12000 and (Finance.club(b["world"])["loans"] as Array).size() == 1)
	Finance.club(b["world"])["money"] = -50000
	for i in 4:
		Story.auto_resolve(b)
		week(b)
	check("4 pay days in the red: bankrupt", Finance.bankrupt(b["world"]), str(Finance.club(b["world"])["crisis"]))

	# ---------------------------------------------------------------- calendar
	var Cal = load("res://game/league/calendar.gd")
	var k: Dictionary = Season.create(11, {"pick": "mute"})
	Story.auto_resolve(k)
	check("S1 starts on Monday 3/1", str(Cal.today_text(k)) == "3月1日 周一", Cal.today_text(k))
	check("the first match is on Saturday 3/6", str(Cal.fixtures(k)[0]["date"]) == "3月6日 周六", str(Cal.fixtures(k)[0]["date"]))
	var bear_f0: float = float(k["world"]["players"]["bear"].get("fatigue", 0.0))
	Cal.set_activity(k, 0, "rest")
	Cal.toggle_off(k, "fish", 1)
	check("step: one weekday", Cal.step(k) == "day" and Cal.day(k) == 1)
	check("a rest day lowers fatigue (or keeps it at 0)", float(k["world"]["players"]["bear"]["fatigue"]) <= bear_f0)
	var r: String = Cal.advance(k)
	check("advance stops on match day", r == "match" and Cal.day(k) == Cal.MATCH_DAY, "%s %d" % [r, Cal.day(k)])
	check("the week's log has 5 days", (Cal.ensure(k)["log"] as Array).size() == 5)
	var hs2 := Season.human_series(k)
	Series.quick_play(hs2, k, Season.rng_of(k))
	Season.finish_series(k, hs2)
	Story.auto_resolve(k)
	r = Cal.advance(k)
	check("after the match: the next week begins on Monday", (r == "week" or r == "messages") and int(k["week"]) == 1 and Cal.day(k) == 0, "%s week %d day %d" % [r, int(k["week"]), Cal.day(k)])
	check("the week's plan carries over", Cal.activity(k, 0) == "rest")

	print("RESULT %s (%d failed)" % ["OK" if fails == 0 else "FAILED", fails])
	quit(1 if fails > 0 else 0)
