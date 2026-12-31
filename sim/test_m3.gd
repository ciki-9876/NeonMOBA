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
const RARITIES_OK := ["common", "rare", "legend"]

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
	check("a scene describes itself with beats and choices", bool(d.get("scene", false)) and (d["beats"] as Array).size() >= 2 and (d["choices"] as Array).size() == 2,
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
	# a weak club may have to pay more than the asking salary (willingness rises with pay for greedy players)
	for x in Market.free_agents(s, 60):
		if int(x["fee"]) > Finance.money(w):
			continue
		var tiers: Array = World.PAY_TIERS.slice(maxi(0, World.PAY_TIERS.find(str(x["pay"]))))
		for pay in tiers:
			var r2: Dictionary = Market.offer(s, {"pid": str(x["pid"]), "fee": int(x["fee"]), "pay": str(pay), "years": 2})
			if bool(r2["ok"]):
				signed = true
				print("  " + str(r2["why"]) + "（薪资档 %s）" % pay)
				break
		if signed:
			break
	check("a free agent signs (at the asking pay or more)", signed)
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

	# ---------------------------------------------------------------- weekend (M3-5)
	var WK = load("res://game/story/weekend.gd")
	var WDB = load("res://game/story/weekend_db.gd")
	var bad_wk := []
	for id in WDB.EVENTS:
		var e: Dictionary = WDB.EVENTS[id]
		if not ["team", "role", "social", "minigame", "adventure", "prep"].has(str(e.get("type", ""))) or not RARITIES_OK.has(str(e.get("rarity", ""))):
			bad_wk.append(str(id) + ": type/rarity")
		var chs: Array = e.get("choices", [])
		var pasts := 0
		for ch in chs:
			if bool(ch.get("past", false)):
				pasts += 1
			for ef in ch.get("effects", []):
				if not Rules.EFFECTS.has(str(ef[0])):
					bad_wk.append("%s: effect %s" % [id, ef[0]])
		if pasts != 1:
			bad_wk.append("%s: %d past choices" % [id, pasts])
		for ef in e.get("enter", []):
			if not Rules.EFFECTS.has(str(ef[0])):
				bad_wk.append("%s: enter effect %s" % [id, ef[0]])
		for cnd in e.get("if", []):
			if not Rules.CONDITIONS.has(str(cnd[0])):
				bad_wk.append("%s: condition %s" % [id, cnd[0]])
		for wt in e.get("weight", []):                     # [[condition...], factor]: a misspelled condition is silently never true
			if not Rules.CONDITIONS.has(str(wt[0][0])):
				bad_wk.append("%s: weight condition %s" % [id, wt[0][0]])
		if str(e.get("title", "")) == "" or (e.get("beats", []) as Array).is_empty():
			bad_wk.append(str(id) + ": no title or beats")
	check("weekend events: vocabulary, one past choice each", bad_wk.is_empty(), str(bad_wk))
	# the cards: the same weekend always draws the same cards; 2–3 cards of different types where possible
	var wk1: Dictionary = Season.create(21, {"pick": "mute"})
	Story.auto_resolve(wk1)
	check("week 1 has no weekend (every second week)", not WK.due(wk1))
	wk1["week"] = 1
	Cal.ensure(wk1)
	check("week 2 is a weekend week", WK.due(wk1) and not WK.is_prep(wk1))
	var cards_a: Array = WK.draw(wk1.duplicate(true), WK._rng(wk1, 1))
	var cards_b: Array = WK.draw(wk1.duplicate(true), WK._rng(wk1, 1))
	check("the draw is reproducible and offers 2–3 cards", cards_a == cards_b and cards_a.size() >= 2 and cards_a.size() <= 3, str(cards_a))
	var ty := {}
	for id in cards_a:
		ty[str(WDB.EVENTS[id]["type"])] = true
	check("the cards are of different types", ty.size() == cards_a.size(), str(cards_a))
	var n_rare := 0
	var seed_rng := RandomNumberGenerator.new()
	var pity_w: Dictionary = wk1.duplicate(true)
	pity_w["world"]["story"]["wk_pity"] = 3
	check("pity: a rare card after 3 weekends without one", WK._has_rare(WK.draw(pity_w, WK._rng(pity_w, 5))))
	var last: Dictionary = wk1.duplicate(true)
	last["week"] = Season.n_weeks(last) - 1
	check("the last regular week is the prep weekend", WK.due(last) and WK.is_prep(last))
	var pc: Array = WK.candidates(last)
	check("prep weekends offer the prep events; others do not", pc.has("wk_prep_tapes") and not WK.candidates(wk1).has("wk_prep_tapes"))
	# playing a weekend through the calendar
	var wk2: Dictionary = Season.create(22, {"pick": "mute"})
	Story.auto_resolve(wk2)
	var rr: String = Cal.advance(wk2)       # to week 1's match day
	var hs3 := Season.human_series(wk2)
	Series.quick_play(hs3, wk2, Season.rng_of(wk2))
	Season.finish_series(wk2, hs3)
	Story.auto_resolve(wk2)
	rr = Cal.advance(wk2)                    # week 2 begins
	check("week 1 passes without a weekend", rr == "week" and int(wk2["week"]) == 1, rr)
	rr = Cal.advance(wk2)
	hs3 = Season.human_series(wk2)
	Series.quick_play(hs3, wk2, Season.rng_of(wk2))
	Season.finish_series(wk2, hs3)
	Story.auto_resolve(wk2)
	rr = Cal.advance(wk2)
	check("after the match of week 2: the weekend is offered", rr == "messages" and pending_ids(wk2).has("wk_pick"), "%s %s" % [rr, str(pending_ids(wk2))])
	var dsc: Dictionary = {}
	for it3 in Story.pending(wk2):
		if str(it3["event"]) == "wk_pick":
			dsc = Story.describe(wk2, it3)
	check("the chat has the cards and 宅着休息 last, and it plays by itself", (dsc["choices"] as Array).size() >= 3 and str(dsc["choices"][-1]) == "宅着休息" and bool(dsc["auto"]))
	var wk_rest: Dictionary = wk2.duplicate(true)
	var fat0: float = float(wk2["world"]["players"]["bear"]["fatigue"])
	take(wk2, "wk_pick", 0)
	var picked: String = str(WK.state(wk2)["picked"])
	check("the first card was picked and its event is waiting", picked != "" and picked != "rest" and pending_ids(wk2).has(picked), "%s %s" % [picked, str(pending_ids(wk2))])
	var evd: Dictionary = {}
	for it2 in Story.pending(wk2):
		if str(it2["event"]) == picked:
			evd = Story.describe(wk2, it2)
	check("the event shows names for $a / $b", str(evd["beats"]).find("$") < 0, str(evd["beats"]))
	take(wk2, picked, int(Scenes.past_choice(Scenes.get_scene(picked))))
	rr = Cal.advance(wk2)
	check("then the next week starts", rr == "week" and int(wk2["week"]) == 2, "%s %d" % [rr, int(wk2["week"])])
	# staying home rests more than any activity
	take(wk_rest, "wk_pick", int(Story.describe(wk_rest, Story.pending(wk_rest)[0])["choices"].size()) - 1)
	check("staying home is recorded", str(WK.state(wk_rest)["picked"]) == "rest" and not WK.active(wk_rest))
	Cal.advance(wk_rest)
	var f_home: float = float(wk_rest["world"]["players"]["bear"]["fatigue"])
	check("staying home rests about 20 on top (fatigue %.1f vs %.1f)" % [f_home, fat0], f_home < fat0 - 10.0)
	# simulating through a weekend takes the original choice (stay home)
	var wk3: Dictionary = wk2.duplicate(true)
	wk3["week"] = 3
	wk3["cal"] = {}
	Cal.ensure(wk3)
	WK.offer(wk3)
	Story.auto_resolve(wk3)
	check("auto-resolving a weekend stays at home", str(WK.state(wk3)["picked"]) == "rest" and Story.pending(wk3).is_empty())
	# the exhibition
	var ex: Dictionary = Season.create(23, {"pick": "mute"})
	Story.auto_resolve(ex)
	var money_ex: int = Finance.money(ex["world"])
	var fame_ex: int = int(ex["world"]["players"]["hero_pc"]["fame"]) if ex["world"]["players"].has("hero_pc") else 0
	Story.offer(ex, "wk_exhibition", {"$a": "bear", "$b": "fish"})
	var rep_ex: Array = take(ex, "wk_exhibition", 0)
	check("the exhibition pays, and the reply tells the result", Finance.money(ex["world"]) > money_ex and str(rep_ex).find("表演赛") >= 0 and str(rep_ex).find("{game}") < 0, str(rep_ex))
	# the stream: three rounds then the end card
	var sm: Dictionary = Season.create(24, {"pick": "mute"})
	Story.auto_resolve(sm)
	Story.offer(sm, "wk_stream", {"$a": "bear", "$b": "fish"})
	take(sm, "wk_stream", 0)
	var rounds_n := 0
	var guard_n := 0
	while pending_ids(sm).has("wk_stream_round") and guard_n < 6:
		guard_n += 1
		rounds_n += 1
		take(sm, "wk_stream_round", 0)
	check("the stream has 3 rounds and then an end card", rounds_n == 3 and pending_ids(sm).has("wk_stream_end"), "%d %s" % [rounds_n, str(pending_ids(sm))])
	take(sm, "wk_stream_end", -1)
	check("the end card is read and nothing is left", Story.pending(sm).is_empty())

	# M3-6 序章: the city cup, the tutorial game of the previous life
	var pl: Dictionary = Season.create(31, {"pick": "mute", "prologue": true})
	check("a prologue career opens in the city cup", str(pl["phase"]) == "city" and pl["city"]["teams"].size() == 4, str(pl["phase"]))
	check("the city cup stage is week 0 for the story, the rebirth scene is offered", Rules.week_no(pl) == 0 and pending_ids(pl).has("sc_rebirth"), str(pending_ids(pl)))
	var money_pl: int = Finance.money(pl["world"])
	take(pl, "sc_rebirth", 0)
	Story.auto_resolve(pl)
	var Cal2 = load("res://game/league/calendar.gd")
	var steps := 0
	var seen_final := false
	while str(pl["phase"]) == "city" and steps < 20:
		steps += 1
		Story.auto_resolve(pl)
		var adv_r: String = Cal2.advance(pl)
		if (pl["city"]["rounds"] as Array).size() == 2:
			seen_final = true
		if adv_r == "match":
			Season.quick_rest(pl, false)
	check("the city cup is semi + final and then the season starts", str(pl["phase"]) == "regular" and int(pl["week"]) == 0 and seen_final and str(pl["city"]["champion"]) != "", "%s champion %s" % [pl["phase"], pl["city"]["champion"]])
	var fl: Dictionary = pl["world"]["story"]["flags"]
	check("the city result is a story flag", fl.has("city_champ") or fl.has("city_runner") or fl.has("city_third") or fl.has("city_out"), str(fl))
	check("no payroll was paid during the city cup (only prizes)", Finance.money(pl["world"]) >= money_pl, "%d -> %d" % [money_pl, Finance.money(pl["world"])])
	check("the regular season follows, S1 league table is empty", Season.standings(pl, "sec")[0]["w"] == 0)
	var plain: Dictionary = Season.create(32, {"pick": "mute"})
	check("without the prologue a career opens in week 1 as before", str(plain["phase"]) == "regular" and not plain.has("city"))
	var TT = load("res://game/story/tutorial.gd")
	var TDB = load("res://game/story/tutorial_db.gd")
	var tb: Dictionary = TT.build_match("m1_bots")
	var ts: Dictionary = tb["setup"]
	check("the tutorial game is set: human plays, 3 v 3, first to 1 round, the other side is handicapped",
		bool(ts["human"]) and (tb["a"] as Array).size() == 3 and (tb["b"] as Array).size() == 3 and int(ts["to_win"]) == 1
		and float(ts["profiles"][1][0]["attrs"]["reaction"]) < float(TT.ATTR_BASE), str(ts["profiles"][1][0]["attrs"]))
	var tf: Dictionary = TT.build_match("m5_final", "", _tut_draft(TT))
	check("the final is set from the draft: first to 3, 金桥 +1", int(tf["setup"]["to_win"]) == 3 and float(tf["setup"]["profiles"][1][0]["attrs"]["reaction"]) > float(TT.ATTR_BASE), str(tf["setup"]["profiles"][1][0]["attrs"]))
	var okc := true
	for sid in TDB.REVIEW:
		okc = okc and not (TDB.SCENES[sid]["beats"] as Array).is_empty()
	check("the tutorial scenes are well-formed", okc and not (TDB.SCENES["rebirth"]["beats"] as Array).is_empty())

	print("RESULT %s (%d failed)" % ["OK" if fails == 0 else "FAILED", fails])
	quit(1 if fails > 0 else 0)

## a finished simplified draft: we ban frost, they ban blade; ours rail + ember + seer, theirs falcon + anchor + lumen
func _tut_draft(TT) -> Dictionary:
	var d: Dictionary = TT.new_draft()
	for hid in ["frost", "blade", "rail", "falcon", "anchor", "ember", "seer", "lumen"]:
		if TT.draft_done(d):
			break
		TT.apply(d, hid)
	return d
