extends RefCounted
## 日历 (M3): the player's time runs day by day. Every stage of the season (a regular-season week, a playoff round,
## the promotion series) is one calendar week, Monday to Sunday:
##   Mon–Fri  one team activity a day (训练 / 研究对手 / 休息 / 直播 / 团建), single players can be given a day off
##   Sat      match day (比赛日): the BO3 of the week
##   Sun      free day (rest; weekend events come here later)
## Training follows the player's own focus (game/league/training.gd plans); four training days ≈ one weekly session of
## the old weekly model, so AI clubs (still trained once a week) stay comparable.
## State: season["cal"] = {"key": stage key, "day": next day to live (0..6), "plan": [5 activities], "off": {pid: [days]},
##   "focus": {pid: plan of the week}, "trained": {pid: {hid: true}}, "scouted": bool, "log": [{"day", "text"}]}
## Design: docs/design/日历系统设计.md.
const World = preload("res://game/league/world.gd")
const Training = preload("res://game/league/training.gd")
const Finance = preload("res://game/league/finance.gd")
const Desk = preload("res://game/league/desk.gd")
const Weekend = preload("res://game/story/weekend.gd")
const Coach = preload("res://game/league/coach.gd")
const Growth = preload("res://game/league/growth.gd")

const DAY_NAMES := ["周一", "周二", "周三", "周四", "周五", "周六", "周日"]
const MATCH_DAY := 5
const FREE_DAY := 6
const WORK_DAYS := 5
const ACTS := {
	"train": {"name": "训练", "desc": "每人按自己的训练重点练（能力或英雄），疲劳 +5"},
	"scout": {"name": "研究对手", "desc": "看对手的录像：比赛日全队状态 +0.3，疲劳 +2"},
	"rest": {"name": "休息", "desc": "疲劳 -12"},
	"stream": {"name": "直播", "desc": "收入约 200 + 人气 ×15，可能涨人气，疲劳 +4"},
	"bond": {"name": "团建", "desc": "花 500：队员之间关系 +2、满意度 +3，疲劳 -6"},
}
const ACT_ORDER := ["train", "scout", "rest", "stream", "bond"]
const DEFAULT_WEEK := ["train", "train", "train", "train", "scout"]
const DAY_TRAIN := 0.25        # one training day = a quarter of the old weekly session
const TRAIN_FATIGUE := 5.0
const REST := 12.0
const DAILY_RECOVER := 2.5     # natural recovery every day
const SCOUT_FORM := 0.3
const BOND_COST := 500

# ============================================================ state
static func ensure(season: Dictionary) -> Dictionary:
	var key: int = Training.stage_key(season)
	var c: Dictionary = season.get("cal", {})
	if c.is_empty() or int(c.get("key", -2)) != key:
		var plan: Array = (c.get("plan", DEFAULT_WEEK) as Array).duplicate()
		c = {"key": key, "day": 0, "plan": plan, "off": {}, "focus": {}, "trained": {}, "scouted": false, "log": []}
		season["cal"] = c
	return c

static func day(season: Dictionary) -> int:
	return int(ensure(season)["day"])

static func activity(season: Dictionary, d: int) -> String:
	if d == MATCH_DAY:
		return "match"
	if d == FREE_DAY:
		return "free"
	return str(ensure(season)["plan"][d])

static func set_activity(season: Dictionary, d: int, act: String) -> void:
	var c := ensure(season)
	if d >= int(c["day"]) and d < WORK_DAYS and ACTS.has(act):
		c["plan"][d] = act

static func is_off(season: Dictionary, pid: String, d: int) -> bool:
	return (ensure(season)["off"].get(pid, []) as Array).has(d)

static func toggle_off(season: Dictionary, pid: String, d: int) -> void:
	var c := ensure(season)
	if d < int(c["day"]) or d >= WORK_DAYS:
		return
	var a: Array = c["off"].get(pid, [])
	if a.has(d):
		a.erase(d)
	else:
		a.append(d)
	c["off"][pid] = a

# ============================================================ dates
## calendar week index within the season (regular weeks first, then playoff rounds, the promotion series, the off-season)
static func week_index(season: Dictionary) -> int:
	var Season = load("res://game/league/season.gd")
	var Cup = load("res://game/league/cup.gd")
	var cw: int = Cup.stages(season)       # calendar weeks the 联赛杯 took from the human club (M4-3)
	match str(season["phase"]):
		"regular": return int(season["week"]) + cw
		"cup": return int(season["week"]) + cw - 1
		"playoffs": return Season.n_weeks(season) + cw + (season["leagues"]["pro"]["playoffs"] as Array).size() - 1
		"promo": return Season.n_weeks(season) + cw + 2
		"city": return -2 + (season["city"]["rounds"] as Array).size() - 1
		"worlds": return Season.n_weeks(season) + cw + 3 + (season["worlds"]["rounds"] as Array).size() - 1
	if season.has("worlds") and (season["worlds"]["teams"] as Array).has(str(season.get("human", ""))):
		return Season.n_weeks(season) + cw + 3 + (season["worlds"]["rounds"] as Array).size()
	return Season.n_weeks(season) + cw + 3

## {"m", "d", "text"} of a day: season N starts on the first Monday of March
static func date(season: Dictionary, week: int, d: int) -> Dictionary:
	var year: int = 2026 + int(season.get("no", 1))
	var t0: int = Time.get_unix_time_from_datetime_dict({"year": year, "month": 3, "day": 1, "hour": 12, "minute": 0, "second": 0})
	var wd: int = int(Time.get_datetime_dict_from_unix_time(t0)["weekday"])     # 0 = Sunday
	var to_monday: int = (8 - wd) % 7
	var t: int = t0 + 86400 * (to_monday + week * 7 + d)
	var dt: Dictionary = Time.get_datetime_dict_from_unix_time(t)
	return {"m": int(dt["month"]), "d": int(dt["day"]), "text": "%d月%d日 %s" % [int(dt["month"]), int(dt["day"]), DAY_NAMES[d]]}

static func today_text(season: Dictionary) -> String:
	if str(season["phase"]) == "done":
		return "休赛期"
	return str(date(season, week_index(season), mini(day(season), FREE_DAY))["text"])

# ============================================================ living the days
## live today (Mon–Fri activities, or Sunday's rest) and move to the next day. Match day is not lived here.
static func run_day(season: Dictionary) -> void:
	var c := ensure(season)
	var d: int = int(c["day"])
	if d == MATCH_DAY or d > FREE_DAY or str(season.get("human", "")) == "":
		return
	var w: Dictionary = season["world"]
	var ids: Array = World.team(w, str(season["human"]))["players"]
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([int(season["seed"]), int(c["key"]), d, 77])
	var act: String = str(c["plan"][d]) if d != FREE_DAY else ("weekend" if Weekend.active(season) else "rest")
	var lines := []
	# team-level effects (once a day)
	if act == "stream":
		var fame := 0.0
		for pid in ids:
			fame += float(w["players"][pid].get("fame", 0))
		fame /= maxf(1.0, float(ids.size()))
		var amt: int = 200 + int(fame * 15.0)
		Finance.book(season, amt, "直播收入")
		lines.append("直播收入 +%d" % amt)
	elif act == "bond":
		var bc: int = int(BOND_COST * Coach.cost_mult(w, str(season["human"])))
		Finance.book(season, -bc, "团建")
		for i in ids.size():
			for j in range(i + 1, ids.size()):
				if not is_off(season, str(ids[i]), d) and not is_off(season, str(ids[j]), d):
					World.add_rel(w, str(ids[i]), str(ids[j]), 2.0)
		lines.append("团建 -%d，关系变好了" % bc)
	elif act == "scout":
		c["scouted"] = true
		lines.append("研究了下一个对手的录像")
	for pid in ids:
		var p: Dictionary = w["players"][pid]
		var a: String = "rest" if is_off(season, str(pid), d) else act
		var f: float = float(p.get("fatigue", 0.0))
		match a:
			"train":
				var focus := _focus(season, str(pid), rng)
				if focus == "rest":
					f -= REST
				else:
					var r: Dictionary = Training.apply_session(p, focus, rng, DAY_TRAIN * Coach.train_mult(w, str(season["human"]), p, focus) * Growth.train_mult(w))
					var nd: int = Growth.add_points(p, Growth.DIR_TRAIN)
					if nd > 0:
						lines.append("%s 解锁「%s」" % [p["name"], Growth.DIRS[Growth.dir_of(p)]["nodes"][Growth.nodes(p) - 1][1]])
					f = float(p.get("fatigue", 0.0)) + TRAIN_FATIGUE + Coach.train_fatigue_extra(w, str(season["human"]))
					if focus.begins_with("hero:"):
						var tr: Dictionary = c["trained"].get(str(pid), {})
						tr[focus.substr(5)] = true
						c["trained"][str(pid)] = tr
					if str(r.get("up", "")) != "":
						lines.append("%s %s" % [p["name"], r["up"]])
			"rest": f -= REST
			"scout": f += 2.0
			"stream":
				f += 4.0
				if rng.randf() < 0.35:
					p["fame"] = mini(100, int(p.get("fame", 0)) + 1)
			"bond":
				f -= 6.0
				p["sat"] = clampf(float(p.get("sat", 70.0)) + 3.0, 0.0, 100.0)
		p["fatigue"] = clampf(f - DAILY_RECOVER - Growth.recover_extra(w), 0.0, 100.0)
	if d == FREE_DAY:
		_week_decay(season, ids)
	elif d == WORK_DAYS - 1 and bool(c["scouted"]):
		for pid in ids:
			var q: Dictionary = w["players"][pid]
			q["form"] = clampf(float(q.get("form", 0.0)) + SCOUT_FORM * Coach.scout_mult(w, str(season["human"])), -3.0, 3.0)
	var eve: String = Desk.live_plan(season, d)          # what the player put into the evening himself
	if eve != "":
		lines.append("晚上 · " + eve)
	c["log"].append({"day": d, "text": "%s · %s%s" % [DAY_NAMES[d], "周末活动" if act == "weekend" else ACTS.get(act, {}).get("name", "休息"), ("：" + "；".join(PackedStringArray(lines))) if not lines.is_empty() else ""]})
	c["day"] = d + 1

## the week's training focus of a player: his plan, else an automatic one (fixed for the week)
static func _focus(season: Dictionary, pid: String, rng: RandomNumberGenerator) -> String:
	var c := ensure(season)
	var plan := Training.plan_of(season, pid)
	if plan != "":
		return plan
	if not c["focus"].has(pid):
		var p: Dictionary = season["world"]["players"][pid]
		var r := RandomNumberGenerator.new()
		r.seed = hash([int(season["seed"]), int(c["key"]), pid])
		var auto := Growth.auto_plan(p)
		c["focus"][pid] = "attr:" + str(Training.Profiles.ATTRS[0]) if auto == "rest" else auto
	return str(c["focus"][pid])

## heroes nobody trained this week slowly lose proficiency (as in the weekly model)
static func _week_decay(season: Dictionary, ids: Array) -> void:
	var c := ensure(season)
	var dm: float = Coach.decay_mult(season["world"], str(season["human"]))
	for pid in ids:
		var p: Dictionary = season["world"]["players"][pid]
		var tr: Dictionary = c["trained"].get(str(pid), {})
		for hid in (p["prof"] as Dictionary):
			if tr.has(hid):
				continue
			var pr: float = float(p["prof"][hid])
			if pr > 60.0:
				p["prof"][hid] = maxf(60.0, pr - dm * (Training.DECAY * 0.5 if (p["sig"] as Dictionary).has(hid) else Training.DECAY))

## live every day up to (not including) day `to`
static func run_to(season: Dictionary, to: int) -> void:
	var guard := 0
	while day(season) < mini(to, MATCH_DAY) and guard < 8:
		guard += 1
		run_day(season)

## the end of a stage (Season.advance): the remaining weekdays, then Sunday
static func end_week(season: Dictionary) -> void:
	if Training.stage_key(season) < 0:
		return
	run_to(season, MATCH_DAY)
	var c := ensure(season)
	if int(c["day"]) <= MATCH_DAY:
		c["day"] = FREE_DAY
	if int(c["day"]) == FREE_DAY:
		run_day(season)

# ============================================================ the player's "advance" button
## one step: a weekday is lived; on match day the player has to play (or skip) his series first; after match day the
## other series are resolved, Sunday is lived and the next stage starts. Returns "day" | "match" | "week" | "done"
static func step(season: Dictionary) -> String:
	var Season = load("res://game/league/season.gd")
	if str(season["phase"]) == "done":
		return "done"
	var d := day(season)
	if d < MATCH_DAY:
		run_day(season)
		return "day"
	if d == MATCH_DAY:
		var hs: Dictionary = Season.human_series(season)
		if not hs.is_empty() and not load("res://game/league/series.gd").done(hs):
			return "match"
		Training.commit_human(season)
		Season.quick_rest(season, true)
		ensure(season)["day"] = FREE_DAY
		return "day"
	if Weekend.waiting(season):      # Sunday of a weekend week: the teammates propose what to do
		Weekend.offer(season)
		return "messages"
	Season.quick_rest(season, true)
	Season.advance(season)         # runs Sunday (end_week) and opens the next stage
	return "done" if str(season["phase"]) == "done" else "week"

## advance until something needs the player: a message, his match, a new week, the end of the season, bankruptcy
static func advance(season: Dictionary) -> String:
	var Story = load("res://game/story/story.gd")
	var guard := 0
	var r := ""
	while guard < 12:
		guard += 1
		if not Story.pending(season).is_empty():
			return "messages"
		r = step(season)
		if r != "day" or Finance.bankrupt(season["world"]):
			return r
	return r

## the coming fixtures of the human club: [{"week", "date", "opp", "kind"}] (regular season only; later rounds are TBD)
static func fixtures(season: Dictionary) -> Array:
	var Season = load("res://game/league/season.gd")
	var out := []
	var h: String = str(season.get("human", ""))
	var lg: String = Season.human_league(season)
	if h == "" or lg == "":
		return out
	var weeks: Array = season["leagues"][lg]["weeks"]
	var cw: int = load("res://game/league/cup.gd").stages(season)      # weeks the 联赛杯 took so far
	for wi in weeks.size():
		for s in weeks[wi]:
			if str(s["a"]) == h or str(s["b"]) == h:
				out.append({"week": wi, "date": date(season, wi + (cw if wi >= int(season["week"]) else 0), MATCH_DAY)["text"], "opp": str(s["b"]) if str(s["a"]) == h else str(s["a"]), "kind": "regular",
					"series": s})
	return out
