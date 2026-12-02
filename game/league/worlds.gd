extends RefCounted
## M4-1 世界赛: the end of every season, after the promotion series. 8 clubs: the 职业联赛 champion and runner-up +
## 6 clubs of other regions (fixed names and players, generated from the cast seed). Two groups of 4, single round
## robin BO1 (3 rounds), the top 2 of each group play BO3 semis (A1-B2, B1-A2) and a BO3 final.
## If the human club is in it, every round is a calendar week (phase "worlds", 5 weeks); otherwise the whole event is
## resolved instantly at the end of the season and only the news report it.
## The foreign clubs exist in the world only while the event runs (league "intl"); names stay in season["worlds"].
## Design: docs/design/生涯主干设计.md
const World = preload("res://game/league/world.gd")
const Series = preload("res://game/league/series.gd")
const Stories = preload("res://game/league/stories.gd")
const People = preload("res://game/league/people.gd")
const Finance = preload("res://game/league/finance.gd")
const Cast = preload("res://game/league/cast_db.gd")

## the 6 clubs of other regions, strongest first. players: [handle, role, gender]. mean = ability mean in S1; the other
## regions get stronger every season (MEAN_GROWTH, 难度平衡 2026-11-30: before, the 世界赛 was easier than the home league)
const INTL := {
	"x_hwk": {"name": "苍鹰", "short": "HWK", "region": "韩国赛区", "nation": "KR", "mean": 16.0, "col": Color(0.4, 0.6, 1.0),
		"players": [["Doran", "tank", "m"], ["Kael", "carry", "m"], ["Minji", "support", "f"], ["Seo", "carry", "m"]]},
	"x_vlk": {"name": "维京", "short": "VLK", "region": "欧洲赛区", "nation": "DE", "mean": 15.5, "col": Color(0.85, 0.55, 0.3),
		"players": [["Bjorn", "tank", "m"], ["Felix", "carry", "m"], ["Mira", "support", "f"], ["Lars", "tank", "m"]]},
	"x_szr": {"name": "旋风", "short": "SZR", "region": "日本赛区", "nation": "JP", "mean": 15.1, "col": Color(0.95, 0.4, 0.5),
		"players": [["Kenta", "tank", "m"], ["Haru", "carry", "m"], ["Mei", "support", "f"], ["Ren", "support", "m"]]},
	"x_cdr": {"name": "秃鹫", "short": "CDR", "region": "北美赛区", "nation": "US", "mean": 14.8, "col": Color(0.6, 0.8, 0.4),
		"players": [["Ryder", "tank", "m"], ["Ace", "carry", "m"], ["Skye", "support", "f"], ["Max", "carry", "m"]]},
	"x_jgr": {"name": "美洲豹", "short": "JGR", "region": "巴西赛区", "nation": "BR", "mean": 14.4, "col": Color(0.95, 0.8, 0.2),
		"players": [["Tico", "tank", "m"], ["Duda", "carry", "f"], ["Luna", "support", "f"], ["Caio", "tank", "m"]]},
	"x_nga": {"name": "那伽", "short": "NGA", "region": "东南亚赛区", "nation": "VN", "mean": 14.0, "col": Color(0.4, 0.85, 0.75),
		"players": [["Bao", "tank", "m"], ["Nam", "carry", "m"], ["Linh", "support", "f"], ["Ploy", "carry", "f"]]},
}
const MEAN_GROWTH := 0.3
const GROUP_PAIRS := [[[0, 1], [2, 3]], [[0, 2], [1, 3]], [[0, 3], [1, 2]]]
const ROUND_NAMES := ["小组赛第 1 轮", "小组赛第 2 轮", "小组赛第 3 轮", "半决赛", "总决赛"]
const N_ROUNDS := 5
## prize of the human club by placing
const PRIZE := {"冠军": 40000, "亚军": 20000, "四强": 10000, "小组赛": 5000}

static func qualifiers(season: Dictionary) -> Array:
	var pro: Dictionary = season["leagues"]["pro"]
	return [str(pro.get("champion", "")), str(pro.get("runner", ""))]

static func human_in(season: Dictionary) -> bool:
	return season.has("worlds") and (season["worlds"]["teams"] as Array).has(str(season.get("human", "")))

# ------------------------------------------------------------ setup / teardown
## create the foreign clubs and the draw. quals: override the two domestic qualifiers (tests)
static func setup(season: Dictionary, quals := []) -> void:
	var world: Dictionary = season["world"]
	var q: Array = quals if not quals.is_empty() else qualifiers(season)
	var names := {}
	var shorts := {}
	var intl_ids: Array = INTL.keys()
	for tid in intl_ids:
		_add_club(world, str(tid), int(season["no"]))
	for tid in q + intl_ids:
		var t: Dictionary = World.team(world, str(tid))
		names[str(tid)] = str(t.get("name", tid))
		shorts[str(tid)] = str(t.get("short", tid))
	# snake seeding: A = champion, intl 2, intl 3, intl 6; B = runner-up, intl 1, intl 4, intl 5
	var ga := [str(q[0]), intl_ids[1], intl_ids[2], intl_ids[5]]
	var gb := [str(q[1]), intl_ids[0], intl_ids[3], intl_ids[4]]
	season["worlds"] = {"teams": ga + gb, "groups": [ga, gb], "rounds": [], "names": names, "shorts": shorts,
		"champion": "", "runner": "", "place": {}, "over": false}
	_open_round(season)
	var hs: String = str(season.get("human", ""))
	Stories.add(season, "世界赛开幕：%s、%s 代表职业联赛出战，对手来自六个赛区。" % [names[str(q[0])], names[str(q[1])]], "stage")
	if q.has(hs):
		Stories.add(season, "%s 第一次站上世界赛的舞台。" % names[hs], "story")

static func _add_club(world: Dictionary, tid: String, season_no: int) -> void:
	if not World.team(world, tid).is_empty():
		return
	var td: Dictionary = INTL[tid]
	var t := {"id": tid, "name": td["name"], "short": td["short"], "tier": 1, "col": td["col"], "league": "intl",
		"players": [], "runes": {}, "human": false, "coach": "", "region": td["region"]}
	world["teams"].append(t)
	var i := 0
	for pd in td["players"]:
		var pid := "%s_%d" % [tid, i + 1]
		var prng := World.keyed_rng(pid)
		var age: int = 19 + prng.randi() % 6 + season_no - 1
		var p := World._gen_player(prng, pid, str(pd[0]), str(pd[1]), float(td["mean"]) + MEAN_GROWTH * (season_no - 1) - (0.8 if i == 3 else 0.0), age, str(pd[2]), str(td["nation"]))
		# M4-6 外赛区宿敌: the star gets an identity card (Cast.RIVALS); the numbers stay generated from the old key
		var rid := rival_at(tid, i)
		if rid != "":
			var rc: Dictionary = Cast.RIVALS[rid]
			pid = rid
			p["id"] = rid
			p["real"] = str(rc["name"])
			p["tagline"] = str(rc["tagline"])
			p["fame"] = 75
			for k in 5:
				p["persona"][World.PERSONA_KEYS[k]] = int(rc["persona"][k])
		p["team"] = tid
		p["cast"] = "intl"
		p["fame"] = int(p.get("fame", 40)) if rid != "" else 40
		p["wt"] = 52        # an established team: no 磨合 penalty
		World._add_player(world, p, "bench" if i == 3 else "starter")
		i += 1
	t["runes"] = World._rune_pages(1, t, world["players"])

## the rival (Cast.RIVALS id) who is player idx of an intl club, "" = a generated player
static func rival_at(tid: String, idx: int) -> String:
	for rid in Cast.RIVALS:
		if str(Cast.RIVALS[rid]["club"]) == tid and int(Cast.RIVALS[rid]["idx"]) == idx:
			return str(rid)
	return ""

## the foreign clubs leave the world again (their names stay in season["worlds"]["names"])
static func teardown(season: Dictionary) -> void:
	var world: Dictionary = season["world"]
	for tid in INTL:
		var t: Dictionary = World.team(world, str(tid))
		if t.is_empty():
			continue
		for pid in t["players"]:
			world["players"].erase(pid)
		world["teams"].erase(t)

# ------------------------------------------------------------ rounds
static func current(season: Dictionary) -> Array:
	var rd: Array = season["worlds"]["rounds"]
	return rd[rd.size() - 1] if not rd.is_empty() else []

static func round_no(season: Dictionary) -> int:
	return (season["worlds"]["rounds"] as Array).size()

static func round_name(season: Dictionary) -> String:
	return ROUND_NAMES[clampi(round_no(season) - 1, 0, N_ROUNDS - 1)]

static func _open_round(season: Dictionary) -> void:
	var W: Dictionary = season["worlds"]
	var n: int = (W["rounds"] as Array).size()
	var out := []
	if n < 3:
		for g in 2:
			for pr in GROUP_PAIRS[n]:
				var s: Dictionary = Series.create("w_g%d_%s%d" % [n + 1, "AB"[g], out.size() + 1], str(W["groups"][g][pr[0]]), str(W["groups"][g][pr[1]]), "group", -1)
				_bo1(s)
				s["league"] = "worlds"
				s["group"] = g
				out.append(s)
	elif n == 3:
		var a := group_table(season, 0)
		var b := group_table(season, 1)
		for pr in [[a[0]["id"], b[1]["id"], "semi1"], [b[0]["id"], a[1]["id"], "semi2"]]:
			var s2: Dictionary = Series.create("w_%s" % pr[2], str(pr[0]), str(pr[1]), "semi", -1)
			s2["league"] = "worlds"
			out.append(s2)
		for g in 2:
			var tb := group_table(season, g)
			for k in [2, 3]:
				W["place"][str(tb[k]["id"])] = "小组赛"
	else:
		var sm: Array = W["rounds"][3]
		var f: Dictionary = Series.create("w_final", str(sm[0]["winner"]), str(sm[1]["winner"]), "final", -1)
		f["league"] = "worlds"
		out.append(f)
		for s3 in sm:
			W["place"][_loser(s3)] = "四强"
	W["rounds"].append(out)

static func _bo1(s: Dictionary) -> void:
	s["best_of"] = 1
	s["veto"]["bo"] = 1

static func _loser(s: Dictionary) -> String:
	return str(s["b"]) if str(s["winner"]) == str(s["a"]) else str(s["a"])

## the stage is played: open the next round, or close the event. Returns true when the event is over.
static func next_round(season: Dictionary) -> bool:
	var W: Dictionary = season["worlds"]
	if round_no(season) < N_ROUNDS:
		_open_round(season)
		if round_no(season) == 4:
			Stories.add(season, "世界赛小组赛结束，四强出炉：%s。" % "、".join(PackedStringArray(current(season).map(func(s): return "%s vs %s" % [W["names"][str(s["a"])], W["names"][str(s["b"])]]))), "stage")
		return false
	var fin: Dictionary = W["rounds"][N_ROUNDS - 1][0]
	W["champion"] = str(fin["winner"])
	W["runner"] = _loser(fin)
	W["place"][str(W["champion"])] = "冠军"
	W["place"][str(W["runner"])] = "亚军"
	W["over"] = true
	Stories.add(season, "%s 夺得世界赛冠军！总决赛 %d:%d 击败 %s。" % [W["names"][str(W["champion"])], maxi(int(fin["score"][0]), int(fin["score"][1])),
		mini(int(fin["score"][0]), int(fin["score"][1])), W["names"][str(W["runner"])]], "award")
	var h: String = str(season.get("human", ""))
	if W["place"].has(h):
		var pl: String = str(W["place"][h])
		Finance.book(season, int(PRIZE.get(pl, 0)), "世界赛%s奖金" % pl)
	return true

## bookkeeping of a finished worlds series (Season.finish_series sends worlds series here)
static func finish(season: Dictionary, s: Dictionary) -> void:
	People.after_series(season["world"], s)
	var h: String = str(season.get("human", ""))
	if h != "" and (str(s["a"]) == h or str(s["b"]) == h):
		var W: Dictionary = season["worlds"]
		var opp: String = str(s["b"]) if str(s["a"]) == h else str(s["a"])
		var won: bool = str(s["winner"]) == h
		var sc: Array = s["score"]
		Stories.add(season, "世界赛%s：%s %d:%d %s，%s。" % [ROUND_NAMES[clampi(round_no(season) - 1, 0, 4)], W["names"].get(h, h), int(sc[0]) if str(s["a"]) == h else int(sc[1]),
			int(sc[1]) if str(s["a"]) == h else int(sc[0]), W["names"].get(opp, opp), "赢了" if won else "输了"], "story")

## the whole event, instantly (the human club is not in it)
static func run_quick(season: Dictionary, rng: RandomNumberGenerator) -> void:
	setup(season)
	var guard := 0
	while guard < 10:
		guard += 1
		for s in current(season):
			if not Series.done(s):
				Series.quick_play(s, season, rng)
				finish(season, s)
		if next_round(season):
			break
	teardown(season)

# ------------------------------------------------------------ tables and text
## group standings: [{"id", "w", "l"}], wins → wins among the teams on the same wins → seed
static func group_table(season: Dictionary, g: int) -> Array:
	var W: Dictionary = season["worlds"]
	var ids: Array = W["groups"][g]
	var wins := {}
	var losses := {}
	var beat := {}
	for t in ids:
		wins[t] = 0
		losses[t] = 0
		beat[t] = []
	for r in mini(3, (W["rounds"] as Array).size()):
		for s in W["rounds"][r]:
			if int(s.get("group", -1)) != g or not Series.done(s):
				continue
			var w: String = str(s["winner"])
			wins[w] = int(wins[w]) + 1
			losses[_loser(s)] = int(losses[_loser(s)]) + 1
			beat[w].append(_loser(s))
	var rows := []
	for i in ids.size():
		var t: String = str(ids[i])
		var mini_w := 0
		for o in beat[t]:
			if int(wins[o]) == int(wins[t]):
				mini_w += 1
		rows.append({"id": t, "w": int(wins[t]), "l": int(losses[t]), "key": int(wins[t]) * 100 + mini_w * 10 + (9 - i)})
	rows.sort_custom(func(x, y): return int(x["key"]) > int(y["key"]))
	return rows

static func name_of(season: Dictionary, tid: String) -> String:
	return str(season.get("worlds", {}).get("names", {}).get(tid, Stories.team_name(season, tid)))

static func region_of(tid: String) -> String:
	return str(INTL[tid]["region"]) if INTL.has(tid) else "职业联赛"

## the human club's placing this season ("" = not in it)
static func human_place(season: Dictionary) -> String:
	if not season.has("worlds"):
		return ""
	return str(season["worlds"]["place"].get(str(season.get("human", "")), ""))
