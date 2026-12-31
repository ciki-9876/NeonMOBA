extends RefCounted
## One season of the two-tier league (M1): 职业联赛 "pro" and 次级联赛 "sec", 8 clubs each, played in lockstep:
## single round robin (7 weeks) -> playoffs (top 4: semis, final; BO3) -> 升降级附加赛 (pro 7th vs sec runner-up) -> done.
## Promotion / relegation: sec champion up, pro 8th down, the play-off winner plays in pro next season.
## next_season() runs the off-season (aging, retirement, contracts, rosters, the story's off-season events) and returns
## the next season, which carries the same world and the career history.
## Pure data, reproducible from the seed. Design: docs/design/游戏框架与开发路线.md (联赛层级).
##
## season = {"seed", "no": season number (1 = S1), "world", "week", "phase": "regular"|"playoffs"|"promo"|"done",
##           "leagues": {"pro"|"sec": {"teams": [tid], "weeks": [[series]], "playoffs": [[series]], "champion", "runner"}},
##           "promo": [series] (附加赛), "done": [finished series], "pstats", "hstats", "news", "rng_state",
##           "human": tid, "champion": pro champion, "moves": {"up": [tid], "down": [tid]}, "history": [past seasons], "train"}
const World = preload("res://game/league/world.gd")
const Series = preload("res://game/league/series.gd")
const Stories = preload("res://game/league/stories.gd")
const Training = preload("res://game/league/training.gd")
const People = preload("res://game/league/people.gd")
const Cast = preload("res://game/league/cast_db.gd")
const Story = preload("res://game/story/story.gd")
const Finance = preload("res://game/league/finance.gd")
const Market = preload("res://game/league/market.gd")
const Calendar = preload("res://game/league/calendar.gd")
const Worlds = preload("res://game/league/worlds.gd")
const Meta = preload("res://game/league/meta.gd")
const Cup = preload("res://game/league/cup.gd")
const Growth = preload("res://game/league/growth.gd")

const LEAGUES := ["pro", "sec"]
const LAST_SEASON := 6        # the career ends after S6 (M4-1)

## a new career at S1. opts: {"pick": 4th player of the human team, "random": true = 平行世界 (random world), "prologue": bool,
## "meta": [unlocked nodes switched on, see game/league/meta.gd], "career_id": id of this life (settled once into the archive),
## "flags": [story flag names to set from the start, e.g. the prelife record of the tutorial: game/story/tutorial.gd]}
static func create(seed: int, opts := {}) -> Dictionary:
	var world: Dictionary
	var pick_id := ""
	if bool(opts.get("random", false)):
		world = World.generate(seed)
	else:
		world = World.build_fixed(seed, "", (opts.get("meta", []) as Array).has("eye"))
		var pick: String = str(opts.get("pick", ""))
		if pick == "":
			pick = str(Cast.CANDIDATES[absi(seed) % Cast.CANDIDATES.size()])
		World.assign_pick(world, pick)
		pick_id = pick
	var rng := RandomNumberGenerator.new()
	rng.seed = seed * 7919 + 13
	for t in world["teams"]:
		World.fix_roster(world, str(t["id"]), rng)
	var season := _make(world, seed, 1, [])
	if bool(opts.get("prologue", false)):
		_start_city(season)
		if str(season["phase"]) == "city":
			season["news"] = []       # the league preview comes when the city cup is over
	Story.start_career(season)
	if str(opts.get("name", "")) != "" and season["world"]["players"].has("hero_pc"):      # the account he opened at the beginning of this life
		season["world"]["players"]["hero_pc"]["name"] = str(opts["name"])
	for f in opts.get("flags", []):
		Story.state(season)["flags"][str(f)] = true
	var nodes: Array = (opts.get("meta", []) as Array).duplicate()
	season["career"] = {"id": str(opts.get("career_id", "c%d" % seed)), "meta": nodes, "pick": pick_id}
	Meta.apply(season, nodes)
	_open_stage(season)
	return season

## 序章城市赛 (opt-in, S1 only): the human club + 3 amateur clubs, single elimination, semi + final (BO3). Plays before week 1.
const CITY_FIELD := ["ns", "rfx", "blg"]

static func _start_city(season: Dictionary) -> void:
	var h: String = str(season["human"])
	var ids := [h]
	for t in CITY_FIELD:
		if World.team(season["world"], t).has("id"):
			ids.append(t)
	if ids.size() < 4:
		return
	var semi := []
	for pair in [[0, 1, "semi1"], [2, 3, "semi2"]]:
		var s: Dictionary = Series.create("city_%s" % pair[2], str(ids[pair[0]]), str(ids[pair[1]]), "semi", -2)
		s["league"] = "city"
		semi.append(s)
	season["city"] = {"teams": ids, "rounds": [semi], "champion": "", "runner": ""}
	season["phase"] = "city"

static func _make(world: Dictionary, seed: int, no: int, history: Array) -> Dictionary:
	var season := {"seed": seed, "no": no, "world": world, "week": 0, "phase": "regular", "leagues": {}, "promo": [], "done": [],
		"pstats": {}, "hstats": {}, "news": [], "rng_state": 0, "human": World.human_team(world), "champion": "",
		"moves": {"up": [], "down": []}, "history": history}
	for lg in LEAGUES:
		var ids: Array = World.league_teams(world, lg)
		season["leagues"][lg] = {"teams": ids, "weeks": _round_robin(ids, lg), "playoffs": [], "champion": "", "runner": ""}
	var rng := RandomNumberGenerator.new()
	rng.seed = seed * 7919 + 13 + no * 104729
	season["rng_state"] = rng.state
	Training.ensure(season)
	if str(season["human"]) != "" and bool(world.get("fixed", false)):
		for role in ["tank", "carry", "support"]:
			World.new_specialist(world, "spec_s%d_%s" % [no, role], role, seed)
	Stories.preseason(season)
	return season

## circle method: n-1 weeks, n/2 series per week, every pair meets once
static func _round_robin(ids: Array, lg: String) -> Array:
	var n := ids.size()
	var arr := ids.duplicate()
	var weeks := []
	for w in n - 1:
		var week := []
		for i in n / 2:
			var a: String = arr[i]
			var b: String = arr[n - 1 - i]
			if w % 2 == 1:
				var t := a
				a = b
				b = t
			var s: Dictionary = Series.create("%s_w%d_%d" % [lg, w + 1, i], a, b, "regular", w)
			s["league"] = lg
			week.append(s)
		weeks.append(week)
		arr.insert(1, arr.pop_back())
	return weeks

static func rng_of(season: Dictionary) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.state = int(season["rng_state"])
	return rng

static func save_rng(season: Dictionary, rng: RandomNumberGenerator) -> void:
	season["rng_state"] = rng.state

static func n_weeks(season: Dictionary) -> int:
	return (season["leagues"]["pro"]["weeks"] as Array).size()

static func league_of(season: Dictionary, tid: String) -> String:
	for lg in LEAGUES:
		if (season["leagues"][lg]["teams"] as Array).has(tid):
			return lg
	return ""

static func human_league(season: Dictionary) -> String:
	return league_of(season, str(season["human"]))

## the series of the current stage, both leagues (human's league first)
static func current_series(season: Dictionary) -> Array:
	var out := []
	var order := [human_league(season)]
	for lg in LEAGUES:
		if not order.has(lg):
			order.append(lg)
	match str(season["phase"]):
		"regular":
			for lg in order:
				if lg != "":
					out.append_array(season["leagues"][lg]["weeks"][int(season["week"])])
		"playoffs":
			for lg in order:
				if lg != "":
					var po: Array = season["leagues"][lg]["playoffs"]
					if not po.is_empty():
						out.append_array(po[po.size() - 1])
		"promo":
			out.append_array(season["promo"])
		"city":
			var rd: Array = season["city"]["rounds"]
			out.append_array(rd[rd.size() - 1])
		"worlds":
			out.append_array(Worlds.current(season))
		"cup":
			out.append_array(Cup.current(season))
	return out

static func human_series(season: Dictionary) -> Dictionary:
	for s in current_series(season):
		if str(season["human"]) != "" and (str(s["a"]) == str(season["human"]) or str(s["b"]) == str(season["human"])):
			return s
	return {}

## resolve every unfinished series of the current stage instantly (skip_human: leave the human's series alone)
static func quick_rest(season: Dictionary, skip_human := true) -> void:
	if not skip_human:
		Training.commit_human(season)
		Story.auto_resolve(season)
		Growth.settle(season)
	var rng := rng_of(season)
	var hs := human_series(season)
	for s in current_series(season):
		if Series.done(s):
			continue
		if skip_human and not hs.is_empty() and str(s["id"]) == str(hs["id"]):
			continue
		Series.quick_play(s, season, rng)
		finish_series(season, s)
	save_rng(season, rng)

## bookkeeping of a finished series (call exactly once per series)
static func finish_series(season: Dictionary, s: Dictionary) -> void:
	Growth.on_series(season, s)
	if str(s.get("league", "")) == "cup":         # 联赛杯: own prizes, no standings, no domestic stats
		Cup.finish(season, s)
		return
	if str(s.get("league", "")) == "worlds":      # 世界赛: no domestic stats, no series prize (placing prizes at the end)
		Worlds.finish(season, s)
		return
	season["done"].append(s)
	for m in s["maps"]:
		for side in 2:
			var won: bool = int(m["winner"]) == side
			for i in 3:
				var hid: String = str(m["picks"][side][i])
				var hs: Dictionary = season["hstats"].get(hid, {"picks": 0, "bans": 0, "wins": 0})
				hs["picks"] = int(hs["picks"]) + 1
				hs["wins"] = int(hs["wins"]) + (1 if won else 0)
				season["hstats"][hid] = hs
			for hid in m["bans"][side]:
				var hb: Dictionary = season["hstats"].get(hid, {"picks": 0, "bans": 0, "wins": 0})
				hb["bans"] = int(hb["bans"]) + 1
				season["hstats"][hid] = hb
		for pid in m["players"]:
			var r: Dictionary = m["players"][pid]
			var ps: Dictionary = season["pstats"].get(pid, {"maps": 0, "wins": 0, "k": 0, "d": 0, "a": 0, "dmg": 0.0, "heal": 0.0, "mvp": 0, "heroes": {}})
			ps["maps"] = int(ps["maps"]) + 1
			ps["wins"] = int(ps["wins"]) + (1 if int(m["winner"]) == int(r.get("side", 0)) else 0)
			for k in ["k", "d", "a"]:
				ps[k] = int(ps[k]) + int(r[k])
			ps["dmg"] = float(ps["dmg"]) + float(r["dmg"])
			ps["heal"] = float(ps["heal"]) + float(r["heal"])
			ps["mvp"] = int(ps["mvp"]) + (1 if str(m["mvp"]) == str(pid) else 0)
			ps["heroes"][r["hero"]] = int(ps["heroes"].get(r["hero"], 0)) + 1
			season["pstats"][pid] = ps
	People.after_series(season["world"], s)
	Finance.on_series(season, s)
	Stories.on_series(season, s)
	Story.on_series(season, s)

static func stage_done(season: Dictionary) -> bool:
	for s in current_series(season):
		if not Series.done(s):
			return false
	return true

## per-club rank in its league: {tid: [rank, teams]}
static func ranks(season: Dictionary) -> Dictionary:
	var out := {}
	for lg in LEAGUES:
		var st: Array = standings(season, lg)
		for i in st.size():
			out[str(st[i]["id"])] = [i + 1, st.size()]
	return out

## next stage (call when stage_done)
static func advance(season: Dictionary) -> void:
	if not stage_done(season):
		return
	load("res://game/league/coach.gd").ensure(season["world"])     # old saves: the M4-4 coaches
	Training.commit_human(season)
	Calendar.end_week(season)
	var playing := {}
	for s in current_series(season):
		playing[str(s["a"])] = true
		playing[str(s["b"])] = true
	People.weekly(season["world"], ranks(season), playing)
	Stories.on_stage_end(season)
	if str(season["phase"]) != "city":      # the amateur city cup has no payroll
		for line in Finance.pay_day(season):
			Stories.add(season, str(line), "story")
	match str(season["phase"]):
		"city":
			var cy: Dictionary = season["city"]
			var rds: Array = cy["rounds"]
			if rds.size() == 1:
				var f0: Dictionary = Series.create("city_final", str(rds[0][0]["winner"]), str(rds[0][1]["winner"]), "final", -1)
				f0["league"] = "city"
				rds.append([f0])
				# lost the semi: a match for third place, so the last week of the cup still has something to play for
				for sm in rds[0]:
					if str(season["human"]) in [str(sm["a"]), str(sm["b"])] and str(sm["winner"]) != str(season["human"]):
						var oth: Dictionary = rds[0][1] if sm == rds[0][0] else rds[0][0]
						var lo: String = str(oth["b"]) if str(oth["winner"]) == str(oth["a"]) else str(oth["a"])
						var t0: Dictionary = Series.create("city_third", str(season["human"]), lo, "third", -1)
						t0["league"] = "city"
						rds[1].append(t0)
			else:
				var fin: Dictionary = rds[1][0]
				cy["champion"] = str(fin["winner"])
				cy["runner"] = str(fin["b"]) if str(fin["winner"]) == str(fin["a"]) else str(fin["a"])
				if (rds[1] as Array).size() > 1:
					cy["third"] = str(rds[1][1]["winner"])
				season["phase"] = "regular"
				Stories.preseason(season)
				Story.on_city_end(season)
				if str(cy["champion"]) == str(season["human"]):
					Growth.city_prize(season)
		"cup":
			var cr := rng_of(season)
			Cup.after_stage(season, cr)
			save_rng(season, cr)
			season["phase"] = "regular"
		"regular":
			season["week"] = int(season["week"]) + 1
			var kr := rng_of(season)
			var cup_week: bool = Cup.on_week(season, kr)
			save_rng(season, kr)
			if cup_week:
				season["phase"] = "cup"
			elif int(season["week"]) >= n_weeks(season):
				season["phase"] = "playoffs"
				for lg in LEAGUES:
					var st := standings(season, lg)
					var semi := []
					for pair in [[0, 3, "semi1"], [1, 2, "semi2"]]:
						var s: Dictionary = Series.create("%s_%s" % [lg, pair[2]], str(st[pair[0]]["id"]), str(st[pair[1]]["id"]), "semi", int(season["week"]))
						s["league"] = lg
						semi.append(s)
					season["leagues"][lg]["playoffs"] = [semi]
				Stories.playoffs_start(season)
		"playoffs":
			var po: Array = season["leagues"]["pro"]["playoffs"]
			if str(po[po.size() - 1][0]["kind"]) == "semi":
				for lg in LEAGUES:
					var stg: Array = season["leagues"][lg]["playoffs"][0]
					var f: Dictionary = Series.create("%s_final" % lg, str(stg[0]["winner"]), str(stg[1]["winner"]), "final", int(season["week"]) + 1)
					f["league"] = lg
					season["leagues"][lg]["playoffs"].append([f])
			else:
				for lg in LEAGUES:
					var f2: Dictionary = season["leagues"][lg]["playoffs"][1][0]
					season["leagues"][lg]["champion"] = str(f2["winner"])
					season["leagues"][lg]["runner"] = str(f2["b"]) if str(f2["winner"]) == str(f2["a"]) else str(f2["a"])
				season["champion"] = str(season["leagues"]["pro"]["champion"])
				var pro_st := standings(season, "pro")
				var p7: String = str(pro_st[6]["id"])
				var s2: Dictionary = Series.create("promo", p7, str(season["leagues"]["sec"]["runner"]), "promo", int(season["week"]) + 2)
				s2["league"] = "promo"
				season["promo"] = [s2]
				season["phase"] = "promo"
				season["moves"] = {"up": [str(season["leagues"]["sec"]["champion"])], "down": [str(pro_st[7]["id"])]}
		"promo":
			var pm: Dictionary = season["promo"][0]
			if str(pm["winner"]) != str(pm["a"]):
				season["moves"]["up"].append(str(pm["winner"]))
				season["moves"]["down"].append(str(pm["a"]))
			Stories.on_season_end(season)
			Finance.on_season_end(season)
			Market.on_season_done(season)
			# 世界赛: played week by week if the human club qualified, otherwise resolved at once
			if Worlds.qualifiers(season).has(str(season["human"])) and str(season["human"]) != "":
				Worlds.setup(season)
				season["phase"] = "worlds"
			else:
				var wr := rng_of(season)
				Worlds.run_quick(season, wr)
				save_rng(season, wr)
				season["phase"] = "done"
		"worlds":
			if Worlds.next_round(season):
				Worlds.teardown(season)
				season["phase"] = "done"
	_open_stage(season)

## start of a stage: AI clubs train, the story looks at its calendar
static func _open_stage(season: Dictionary) -> void:
	Training.start_stage(season)
	Story.on_stage_start(season)

## table of one league: series wins, then map difference, then id
static func standings(season: Dictionary, league := "") -> Array:
	if league == "":
		league = human_league(season) if human_league(season) != "" else "pro"
	var rows := {}
	for tid in season["leagues"][league]["teams"]:
		var t := World.team(season["world"], str(tid))
		rows[str(tid)] = {"id": str(tid), "name": str(t.get("name", tid)), "w": 0, "l": 0, "mw": 0, "ml": 0, "streak": 0, "form": []}
	for s in season["done"]:
		if str(s["kind"]) != "regular" or str(s.get("league", "")) != league:
			continue
		for side in 2:
			if not rows.has(Series.tid(s, side)):
				continue
			var r: Dictionary = rows[Series.tid(s, side)]
			var won: bool = str(s["winner"]) == Series.tid(s, side)
			r["w"] = int(r["w"]) + (1 if won else 0)
			r["l"] = int(r["l"]) + (0 if won else 1)
			r["mw"] = int(r["mw"]) + int(s["score"][side])
			r["ml"] = int(r["ml"]) + int(s["score"][1 - side])
			r["form"].append(won)
			var sk: int = int(r["streak"])
			r["streak"] = (maxi(sk, 0) + 1) if won else (mini(sk, 0) - 1)
	var out: Array = rows.values()
	out.sort_custom(func(x, y):
		if int(x["w"]) != int(y["w"]): return int(x["w"]) > int(y["w"])
		var dx: int = int(x["mw"]) - int(x["ml"])
		var dy: int = int(y["mw"]) - int(y["ml"])
		if dx != dy: return dx > dy
		return str(x["id"]) < str(y["id"]))
	return out

## play the rest of the season instantly
static func quick_to_end(season: Dictionary) -> void:
	var guard := 0
	while str(season["phase"]) != "done" and guard < 60:
		guard += 1
		quick_rest(season, false)
		advance(season)

# ============================================================ off-season
## D20 转会周: the off-season is split in two. open_window() runs what happens as soon as the season is over
## (history record, promotion / relegation, the story's off-season, aging, retirement, contracts running out) and
## leaves the season "done" with a "window" record; the human club can then sign free agents and coaches while
## window_plan() shows who is about to be taken (the story's "pre" moves of the next season, AI clubs' signings).
## next_season() closes the window: AI clubs sign, rosters are filled, the next season starts.
static func open_window(season: Dictionary) -> void:
	if season.has("window"):
		return
	var world: Dictionary = season["world"]
	var rng := rng_of(season)
	var win := {"summary": summary(season), "news": []}
	season["window"] = win
	for tid in season["moves"]["up"]:
		World.team(world, str(tid))["league"] = "pro"
	for tid in season["moves"]["down"].duplicate():
		World.team(world, str(tid))["league"] = "sec"
	Story.on_offseason(season, rng)
	# clubs thrown out by the story (scandal): the best sec club not yet promoted takes the place
	for tid in season.get("forced_down", []):
		if str(World.team(world, str(tid))["league"]) != "pro":
			continue
		World.team(world, str(tid))["league"] = "sec"
		season["moves"]["down"].append(str(tid))
		for r in standings(season, "sec"):
			if str(World.team(world, str(r["id"]))["league"]) == "sec" and str(r["id"]) != str(tid):
				World.team(world, str(r["id"]))["league"] = "pro"
				season["moves"]["up"].append(str(r["id"]))
				break
	win["news"] = People.offseason(world, rng, int(season["no"]))
	save_rng(season, rng)

## who is about to move when the window closes: [{"id", "kind": "player" | "coach", "to": tid, "src": "story" | "ai", "p"}]
## (the story's "pre" entries of the next season whose conditions hold now, and what AI clubs would sign with the
## current free-agent pool — worked out on a copy, so it shifts when the human club signs someone first)
static func window_plan(season: Dictionary) -> Array:
	var out := []
	var world: Dictionary = season["world"]
	var Rules = load("res://game/story/rules.gd")
	var StoryDB = load("res://game/story/events_db.gd")
	var st: Dictionary = Story.state(season)
	for e in StoryDB.TIMELINE:
		if int(e["s"]) != int(season["no"]) + 1 or str(e["at"]) != "pre":
			continue
		if st["happened"].has(str(e["id"])) or st["failed"].has(str(e["id"])) or not Rules.all(season, e.get("if", [])):
			continue
		for d in e.get("do", []):
			if str(d[0]) == "move" and str(d[2]) != "":
				out.append({"id": str(d[1]), "kind": "player", "to": str(d[2]), "src": "story", "p": float(e.get("p", 1.0))})
			elif str(d[0]) == "coach" and str(d[2]) != "":
				out.append({"id": str(d[1]), "kind": "coach", "to": str(d[2]), "src": "story", "p": float(e.get("p", 1.0))})
	var copy: Dictionary = world.duplicate(true)
	var rng := rng_of(season)
	Market.ai_offseason(copy, rng)
	for pid in world["free"]:
		var t2: String = str(copy["players"][pid].get("team", ""))
		if t2 != "":
			out.append({"id": str(pid), "kind": "player", "to": t2, "src": "ai", "p": 1.0})
	load("res://game/league/coach.gd").ai_offseason(copy)
	for sid in world.get("staff", {}):
		var before: String = str(world["staff"][sid].get("team", ""))
		var after: String = str(copy["staff"][sid].get("team", ""))
		if before == "" and after != "":
			out.append({"id": str(sid), "kind": "coach", "to": after, "src": "ai", "p": 1.0})
	return out

## the next season: closes the transfer window (opening it first if the caller skipped it), AI clubs sign, history
static func next_season(season: Dictionary) -> Dictionary:
	open_window(season)
	var world: Dictionary = season["world"]
	var rng := rng_of(season)
	var win: Dictionary = season["window"]
	var hist: Array = (season.get("history", []) as Array).duplicate()
	hist.append(win["summary"])
	var news: Array = (win["news"] as Array).duplicate()
	news.append_array(Market.ai_offseason(world, rng))
	news.append_array(load("res://game/league/coach.gd").ai_offseason(world))
	for t in world["teams"]:
		World.fix_roster(world, str(t["id"]), rng)
		var lg: String = str(t["league"])
		t["tier"] = clampi(int(t["tier"]), 1, 3) if lg == "pro" else 3
	var nxt := _make(world, int(season["seed"]), int(season["no"]) + 1, hist)
	nxt["career"] = season.get("career", {})
	nxt["train"] = season.get("train", {})
	nxt["train"]["ai_key"] = -1
	nxt["train"]["human_key"] = -1
	nxt["train"]["plans"] = {}
	for line in news:
		Stories.add(nxt, str(line), "stage")
	for tid in season["moves"]["up"]:
		Stories.add(nxt, "%s 升入职业联赛。" % Stories.team_name(nxt, str(tid)), "stage")
	for tid in season["moves"]["down"]:
		Stories.add(nxt, "%s 降入次级联赛。" % Stories.team_name(nxt, str(tid)), "stage")
	Story.on_new_season(nxt)
	_open_stage(nxt)
	return nxt

## the human club's season in one record (history, 生涯结算): league, rank, playoffs, moves, 世界赛
static func human_record(season: Dictionary) -> Dictionary:
	var h: String = str(season.get("human", ""))
	var lg := league_of(season, h)
	var rec := {"tid": h, "league": lg, "rank": 0, "teams": 8, "playoff": "", "up": false, "down": false, "worlds": Worlds.human_place(season),
		"city": "", "cup": Cup.human_place(season)}
	if lg == "":
		return rec
	var st := standings(season, lg)
	for i in st.size():
		if str(st[i]["id"]) == h:
			rec["rank"] = i + 1
	var L: Dictionary = season["leagues"][lg]
	if str(L.get("champion", "")) == h:
		rec["playoff"] = "冠军"
	elif str(L.get("runner", "")) == h:
		rec["playoff"] = "亚军"
	elif rec["rank"] >= 1 and int(rec["rank"]) <= 4 and not (L.get("playoffs", []) as Array).is_empty():
		rec["playoff"] = "四强"
	rec["up"] = (season.get("moves", {}).get("up", []) as Array).has(h)
	rec["down"] = (season.get("moves", {}).get("down", []) as Array).has(h)
	if season.has("city"):
		var cy: Dictionary = season["city"]
		rec["city"] = "冠军" if str(cy["champion"]) == h else ("亚军" if str(cy["runner"]) == h else "四强")
	return rec

## the career is over: S6 has ended, or the club went bankrupt
static func career_over(season: Dictionary) -> bool:
	return Finance.bankrupt(season["world"]) or (str(season["phase"]) == "done" and int(season["no"]) >= LAST_SEASON)

## what the history keeps of a finished season
static func summary(season: Dictionary) -> Dictionary:
	var out := {"no": int(season["no"]), "cup": {"champion": str(season.get("cup", {}).get("champion", "")), "runner": str(season.get("cup", {}).get("runner", "")), "human": Cup.human_place(season)},
		"champions": {}, "runners": {}, "tables": {}, "moves": season.get("moves", {}).duplicate(true), "awards": season.get("awards", {}).duplicate(),
		"human": human_record(season)}
	if season.has("worlds"):
		var W: Dictionary = season["worlds"]
		out["worlds"] = {"champion": str(W["champion"]), "runner": str(W["runner"]), "names": (W["names"] as Dictionary).duplicate(),
			"human": Worlds.human_place(season)}
	for lg in LEAGUES:
		out["champions"][lg] = str(season["leagues"][lg]["champion"])
		out["runners"][lg] = str(season["leagues"][lg]["runner"])
		var rows := []
		for r in standings(season, lg):
			rows.append(str(r["id"]))
		out["tables"][lg] = rows
	return out
