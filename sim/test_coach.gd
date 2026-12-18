extends SceneTree
## Checks of M4-4 教练系统: who coaches whom, attributes and the settling-in ramp, the effects (draft, match, training,
## satisfaction, 磨合, costs), hiring and firing, the story (秦岚 to 天穹), AI clubs, the 网吧老人 unlock, old saves.
##   godot --headless --script res://sim/test_coach.gd
const Season = preload("res://game/league/season.gd")
const Coach = preload("res://game/league/coach.gd")
const World = preload("res://game/league/world.gd")
const Draft = preload("res://game/league/draft.gd")
const Finance = preload("res://game/league/finance.gd")
const Story = preload("res://game/story/story.gd")
const Rules = preload("res://game/story/rules.gd")
const Meta = preload("res://game/league/meta.gd")
const People = preload("res://game/league/people.gd")
const Training = preload("res://game/league/training.gd")
const Series = preload("res://game/league/series.gd")
var fails := 0

func check(name: String, ok: bool, info := "") -> void:
	print(("PASS " if ok else "FAIL ") + name + ("" if info == "" else "  (" + info + ")"))
	if not ok:
		fails += 1

func play_season(s: Dictionary) -> void:
	var g := 0
	while str(s["phase"]) != "done" and g < 80:
		g += 1
		Season.quick_rest(s, false)
		Season.advance(s)
	while not Story.pending(s).is_empty():
		Story.auto_resolve(s)

func prof(attrs_v: float, pid := "p") -> Dictionary:
	var a := {}
	for k in ["reaction", "mechanics", "awareness", "decision", "teamwork", "composure"]:
		a[k] = attrs_v
	return {"id": pid, "attrs": a}

func _initialize() -> void:
	var s: Dictionary = Season.create(31, {"pick": "mute"})
	var w: Dictionary = s["world"]
	# --- who coaches whom
	var pro_coached := 0
	for tid in s["leagues"]["pro"]["teams"]:
		if str(World.team(w, str(tid)).get("coach", "")) != "":
			pro_coached += 1
	check("every 职业联赛 club has a head coach", pro_coached == 8, str(pro_coached))
	check("零点 and 钢铁意志 have coaches, 星火 has none", str(World.team(w, "zp")["coach"]) == "suqing" and str(World.team(w, "iw")["coach"]) == "wangmeng"
		and str(World.team(w, "spark")["coach"]) == "")
	check("秦岚, 陈默, 阿丽, Hans, 钟伯 start free", ["qin", "chenmo", "ali", "hans", "oldman"].all(func(x): return str(w["staff"][x]["team"]) == ""))
	check("coaches of the clubs are settled in", Coach.ramp(w["staff"]["lin"]) == 1.0 and int(w["staff"]["lin"]["wt"]) == 4)
	check("a club without a coach counts as the NONE sheet", Coach.attr(w, "spark", "t") == 4.0 and Coach.attr(w, "spark", "r") == 5.0)
	# --- effects (林泽 战术 17 since D39: draft noise 1 − 0.06 × 12)
	check("draft noise: 禁选大师 0, no coach by tier, 林泽 by 战术", Coach.draft_noise(w, World.team(w, "spark")) == 1.0
		and is_equal_approx(Coach.draft_noise(w, World.team(w, "sky")), 1.0 - 0.06 * 12.0), str(Coach.draft_noise(w, World.team(w, "sky"))))
	check("Draft.noise_for goes through the coach", Draft.noise_for(World.team(w, "sky"), w) == Coach.draft_noise(w, World.team(w, "sky")))
	var ps := [prof(12.0, "a"), prof(12.0, "b"), prof(12.0, "c")]
	Coach.apply_match(w, "spark", {}, ps)
	check("no coach: every match attribute -0.42, composure also -0.6", is_equal_approx(float(ps[0]["attrs"]["mechanics"]), 12.0 - 0.42)
		and is_equal_approx(float(ps[0]["attrs"]["composure"]), 12.0 - 0.42 - 0.6), str(ps[0]["attrs"]))
	var ps2 := [prof(14.0, "a"), prof(12.0, "b"), prof(12.0, "c")]
	Coach.apply_match(w, "aur", {}, ps2)      # Park: t 16, m 11, 众星捧月
	check("众星捧月: the best starter +1.5, the others -0.5", is_equal_approx(float(ps2[0]["attrs"]["mechanics"]), 14.0 + 0.42 + 1.5)
		and is_equal_approx(float(ps2[1]["attrs"]["mechanics"]), 12.0 + 0.42 - 0.5), str(ps2[0]["attrs"]["mechanics"]))
	var reg := {"a": "sky", "b": "rf", "kind": "regular", "score": [0, 0]}
	var semi := {"a": "sky", "b": "rf", "kind": "semi", "score": [0, 0]}
	var p_reg := [prof(12.0)]
	var p_semi := [prof(12.0)]
	Coach.apply_match(w, "sky", reg, p_reg)
	Coach.apply_match(w, "sky", semi, p_semi)
	check("定海神针 only in knock-out games: composure +2, decision +1", is_equal_approx(float(p_semi[0]["attrs"]["composure"]) - float(p_reg[0]["attrs"]["composure"]), 2.0)
		and is_equal_approx(float(p_semi[0]["attrs"]["decision"]) - float(p_reg[0]["attrs"]["decision"]), 1.0))
	check("big games: semis, finals, cup, worlds knock-outs; not regular weeks or worlds groups", Coach.big_game(semi) and not Coach.big_game(reg)
		and Coach.big_game({"kind": "cup"}) and not Coach.big_game({"kind": "group", "league": "worlds"}) and Coach.big_game({"kind": "final", "league": "worlds"}))
	var p_mute := {"age": 17}
	var p_old := {"age": 25}
	check("training multiplier: none ×0.85, 林泽 (训练 11) ×1.03", is_equal_approx(Coach.train_mult(w, "spark", p_old, "attr:mechanics"), 0.85)
		and is_equal_approx(Coach.train_mult(w, "sky", p_old, "attr:mechanics"), 0.7 + 0.03 * 11))
	check("青训体系 (何敏, 狂澜): +0.3 for players 20 and under", is_equal_approx(Coach.train_mult(w, "tdl", p_mute, "attr:x") - Coach.train_mult(w, "tdl", p_old, "attr:x"), 0.3))
	check("百变 (Erik, 深空): hero training ×1.5, decay halved", is_equal_approx(Coach.train_mult(w, "ds", p_old, "hero:frost") / Coach.train_mult(w, "ds", p_old, "attr:x"), 1.5)
		and Coach.decay_mult(w, "ds") == 0.5)
	check("磨合专家 (苏晴, 零点): 3 weeks, language malus halved", Coach.gel_weeks(w, "zp") == 3.0 and Coach.comm_mult(w, "zp") == 0.5 and Coach.gel_weeks(w, "sky") == 6.0)
	check("勤俭持家 (马冲, 雷霆) halves costs", Coach.cost_mult(w, "thd") == 0.5 and Coach.cost_mult(w, "sky") == 1.0)
	check("satisfaction: 心态 13 → +2.4, no coach → -3.2", is_equal_approx(Coach.sat_bonus(w, "sky"), 2.4) and is_equal_approx(Coach.sat_bonus(w, "spark"), -3.2))
	# --- hiring
	check("秦岚: not for a stranger in the 次级联赛", not bool(Coach.available(s, "qin")["ok"]))
	check("Hans only joins 职业联赛 clubs", not bool(Coach.available(s, "hans")["ok"]) and bool(Coach.available(s, "hans")["show"]))
	check("钟伯 is hidden without the 局外成长 node", not bool(Coach.available(s, "oldman")["show"]))
	var money0: int = Finance.money(w)
	var r: Dictionary = Coach.hire(s, "chenmo")
	check("hire 陈默", bool(r["ok"]) and str(World.team(w, "spark")["coach"]) == "chenmo" and str(w["staff"]["chenmo"]["team"]) == "spark" and int(w["staff"]["chenmo"]["wt"]) == 0, str(r))
	var sheet: Dictionary = Finance.weekly_sheet(s)
	var has_pay := false
	for x in sheet["costs"]:
		if str(x[0]).contains("陈默") and int(x[1]) == 300:
			has_pay = true
	check("his pay is on the weekly sheet", has_pay)
	check("a new coach starts at 50%: 战术 9 counts as 9.5", is_equal_approx(Coach.attr(w, "spark", "t"), 9.5))
	r = Coach.hire(s, "ali")
	check("hiring another coach lets the first go and pays him off (4 weeks)", bool(r["ok"]) and str(World.team(w, "spark")["coach"]) == "ali"
		and str(w["staff"]["chenmo"]["team"]) == "" and Finance.money(w) == money0 - 4 * 300 and not Finance.club(w)["staff_pay"].has("chenmo"), "%d %d" % [Finance.money(w), money0])
	for i in 4:
		Season.quick_rest(s, false)
		Season.advance(s)
	check("after 4 weeks the coach is settled in", Coach.ramp(w["staff"]["ali"]) == 1.0, str(w["staff"]["ali"]["wt"]))
	var m1: int = Finance.money(w)
	r = Coach.fire(s)
	check("fire: 4 weeks of pay, the club has no coach", bool(r["ok"]) and Finance.money(w) == m1 - 1200 and str(World.team(w, "spark")["coach"]) == "")
	check("firing without a coach does nothing", not bool(Coach.fire(s)["ok"]))
	# --- the story: 秦岚 to 天穹 frees 林泽, an AI pro club without a coach hires one
	var t: Dictionary = Season.create(32, {"pick": "mute"})
	play_season(t)
	var n: Dictionary = Season.next_season(t)
	var nw: Dictionary = n["world"]
	var g := 0
	while not (str(n["phase"]) == "regular" and int(n["week"]) >= 1) and g < 10:
		g += 1
		Season.quick_rest(n, false)
		Season.advance(n)
	check("S2: 秦岚 coaches 天穹 and 林泽 is free again", str(World.team(nw, "sky")["coach"]) == "qin" and str(nw["staff"]["lin"]["team"]) == "", "%s %s" % [World.team(nw, "sky")["coach"], nw["staff"]["lin"]["team"]])
	var all_coached := true
	for tt in nw["teams"]:
		if str(tt["league"]) == "pro" and not bool(tt.get("human", false)) and str(tt.get("coach", "")) == "":
			all_coached = false
	check("S2: every AI 职业联赛 club still has a coach (promoted clubs hired one)", all_coached)
	# AI off-season directly
	var u: Dictionary = Season.create(33, {"pick": "mute"})
	Coach.assign(u["world"], "erik", "")
	var news: Array = Coach.ai_offseason(u["world"])
	check("AI off-season: 深空 hires the best free coach that is not a story character", str(World.team(u["world"], "ds")["coach"]) != ""
		and not ["qin", "oldman"].has(str(World.team(u["world"], "ds")["coach"])) and news.size() == 1, str(news))
	# --- the 网吧老人 unlock
	check("the 网吧老人 node is in the tree", Meta.visible_nodes().has("oldman"))
	var o: Dictionary = Season.create(34, {"pick": "mute", "meta": ["recall1", "oldman"]})
	check("with the node 钟伯 can be hired at once", bool(Coach.available(o, "oldman")["ok"]))
	Coach.hire(o, "oldman")
	check("钟伯: 静水 + 百变, lowest pay", Coach.has_skill(o["world"], "spark", "still") and Coach.has_skill(o["world"], "spark", "pool") and Coach.pay_of(o["world"]["staff"]["oldman"]) == 300)
	check("the weekend event of the old man does not come while he coaches 星火", not Rules.test(o, ["staff_free", "oldman"]))
	# --- training: a good coach makes the club grow faster (same seed, same plans)
	var gains := []
	for who in ["", "oldman"]:
		var x: Dictionary = Season.create(35, {"pick": "mute", "meta": ["recall1", "oldman"]})
		if who != "":
			Coach.hire(x, who)
		for pid in World.team(x["world"], "spark")["players"]:
			Training.set_plan(x, str(pid), "attr:mechanics")
		var before := 0.0
		for pid in World.team(x["world"], "spark")["players"]:
			before += float(x["world"]["players"][pid]["attrs"]["mechanics"]) + float(x["world"]["players"][pid]["xp"].get("mechanics", 0.0)) / 3.0
		for i in 3:
			Season.quick_rest(x, false)
			Season.advance(x)
		var after := 0.0
		for pid in World.team(x["world"], "spark")["players"]:
			after += float(x["world"]["players"][pid]["attrs"]["mechanics"]) + float(x["world"]["players"][pid]["xp"].get("mechanics", 0.0)) / 3.0
		gains.append(after - before)
	check("训练 17 grows the players faster than no coach", float(gains[1]) > float(gains[0]) * 1.2, str(gains))
	# --- old saves: no new coaches yet, qin with the old placeholder skill
	var v: Dictionary = Season.create(36, {"pick": "mute"})
	var vw: Dictionary = v["world"]
	for sid in ["lin", "park", "chenmo", "ali", "hans", "oldman"]:
		vw["staff"].erase(sid)
	for tt in vw["teams"]:
		if ["lin", "park"].has(str(tt.get("coach", ""))):
			tt["coach"] = ""
	vw["staff"]["qin"].erase("coach")
	vw["staff"]["qin"]["skill"] = "bp_master"
	vw.erase("coach_v")
	Season.quick_rest(v, false)
	Season.advance(v)
	check("old save: the missing coaches are added as free agents, 秦岚 gets her sheet", vw["staff"].has("lin") and str(vw["staff"]["lin"]["team"]) == ""
		and int(vw["staff"]["qin"]["coach"]["t"]) == 17 and not vw["staff"]["qin"].has("skill"))
	play_season(v)
	check("old save: the season completes", str(v["phase"]) == "done")
	# --- determinism with coaches
	var d1: Dictionary = Season.create(37, {"pick": "mute"})
	var d2: Dictionary = Season.create(37, {"pick": "mute"})
	Coach.hire(d1, "chenmo")
	Coach.hire(d2, "chenmo")
	play_season(d1)
	play_season(d2)
	check("same seed, same coach: same season", hash(d1["world"]) == hash(d2["world"]) and str(d1["leagues"]["sec"]["champion"]) == str(d2["leagues"]["sec"]["champion"]))
	# --- series profiles carry the coach
	var e: Dictionary = Season.create(38, {"pick": "mute"})
	var ser: Dictionary = Series.create("x", "sky", "spark")
	Series.start_draft(ser, e["world"])
	var rs: Dictionary = Series.roles_of(ser, e["world"], 1)
	var raw: Dictionary = People.match_profile(e["world"], e["world"]["players"][str(ser["lineup"][1]["carry"])], [str(ser["lineup"][1]["tank"]), str(ser["lineup"][1]["carry"]), str(ser["lineup"][1]["support"])])
	check("Series.roles_of applies the coach (星火 without one: -0.42)", is_equal_approx(float(rs["carry"]["attrs"]["mechanics"]), maxf(1.0, float(raw["attrs"]["mechanics"]) - 0.42)))
	print("FAILS: %d" % fails)
	quit(1 if fails > 0 else 0)
