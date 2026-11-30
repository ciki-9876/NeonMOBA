extends RefCounted
## M4-3 跨层级杯赛 (联赛杯): every season, all 16 clubs (8 职业 + 8 次级) in a single-elimination cup. Round 1 is always a
## 职业 club against a 次级 club (random draw, so small clubs get a chance to upset the big ones); later rounds follow a fixed bracket.
## Rounds: 16 强 (BO1), 8 强 (BO1), 半决赛 (BO3), 决赛 (BO3). One round is played after each of regular weeks 2, 3, 4 and 5
## (phase "cup", one calendar week each). When the human club is knocked out, the rest of the cup is resolved at once and
## takes no calendar weeks. Cup games count for no standings and no domestic stats.
## season["cup"] = {"teams": [tid], "rounds": [[series]], "stages": calendar weeks used by the human club so far,
##                  "out": {tid: round index it lost in}, "champion", "runner", "over": bool}
## Design: docs/design/杯赛设计.md
const World = preload("res://game/league/world.gd")
const Series = preload("res://game/league/series.gd")
const Stories = preload("res://game/league/stories.gd")
const People = preload("res://game/league/people.gd")
const Finance = preload("res://game/league/finance.gd")

const FIRST_WEEK := 2                       # the first round follows regular week 2
const N_ROUNDS := 4
const ROUND_NAMES := ["16 强", "8 强", "半决赛", "决赛"]
const BEST_OF := [1, 1, 3, 3]
## prize for the human club: winning a series of round i, and the cup title / runner-up on top
const WIN_PRIZE := [500, 1000, 2000, 4000]
const TITLE_PRIZE := 8000
const RUNNER_PRIZE := 3000
## placing of the human club by the round it lost in
const PLACE_BY_ROUND := ["十六强", "八强", "四强", "亚军"]

static func has(season: Dictionary) -> bool:
	return season.has("cup")

## calendar weeks the human club has been given by the cup (0 when it was out or there is no cup)
static func stages(season: Dictionary) -> int:
	return int(season.get("cup", {}).get("stages", 0))

static func round_no(season: Dictionary) -> int:
	return (season["cup"]["rounds"] as Array).size()

static func round_name(season: Dictionary) -> String:
	return "联赛杯 · " + str(ROUND_NAMES[clampi(round_no(season) - 1, 0, N_ROUNDS - 1)])

static func current(season: Dictionary) -> Array:
	var rs: Array = season["cup"]["rounds"]
	return rs[rs.size() - 1]

static func human_in(season: Dictionary) -> bool:
	return has(season) and not bool(season["cup"]["over"]) and not season["cup"]["out"].has(str(season.get("human", "")))

# ------------------------------------------------------------ setup and rounds
## the draw: every pro club meets a sec club in round 1
static func setup(season: Dictionary) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([int(season["seed"]), int(season.get("no", 1)), 4242])
	var pro: Array = (season["leagues"]["pro"]["teams"] as Array).duplicate()
	var sec: Array = (season["leagues"]["sec"]["teams"] as Array).duplicate()
	_shuffle(rng, pro)
	_shuffle(rng, sec)
	var teams := []
	var first := []
	for i in mini(pro.size(), sec.size()):
		var a: String = str(pro[i])
		var b: String = str(sec[i])
		if rng.randi() % 2 == 1:
			var t := a
			a = b
			b = t
		teams.append(a)
		teams.append(b)
		first.append(_series(season, 0, i, a, b))
	season["cup"] = {"teams": teams, "rounds": [first], "stages": 0, "out": {}, "champion": "", "runner": "", "over": false}

static func _shuffle(rng: RandomNumberGenerator, a: Array) -> void:
	for i in range(a.size() - 1, 0, -1):
		var j := rng.randi() % (i + 1)
		var t = a[i]
		a[i] = a[j]
		a[j] = t

static func _series(season: Dictionary, r: int, i: int, a: String, b: String) -> Dictionary:
	var s: Dictionary = Series.create("cup_r%d_%d" % [r + 1, i + 1], a, b, "cup", FIRST_WEEK + r)
	s["league"] = "cup"
	s["round"] = r
	s["best_of"] = int(BEST_OF[r])
	if int(BEST_OF[r]) == 1:
		s["veto"]["bo"] = 1
	return s

## the next round from the winners of the last one (fixed bracket: winners of ties 2k and 2k+1 meet)
static func open_next(season: Dictionary) -> void:
	var C: Dictionary = season["cup"]
	var prev: Array = C["rounds"][(C["rounds"] as Array).size() - 1]
	var r: int = (C["rounds"] as Array).size()
	var out := []
	for k in prev.size() / 2:
		out.append(_series(season, r, k, str(prev[2 * k]["winner"]), str(prev[2 * k + 1]["winner"])))
	C["rounds"].append(out)

static func _loser(s: Dictionary) -> String:
	return str(s["b"]) if str(s["winner"]) == str(s["a"]) else str(s["a"])

# ------------------------------------------------------------ the season calls these
## after a regular week is played (Season.advance, week already incremented): is a cup round due? Returns true when
## the human club has a cup week now (the caller switches the phase to "cup").
static func on_week(season: Dictionary, rng: RandomNumberGenerator) -> bool:
	var w: int = int(season["week"])
	var r: int = w - FIRST_WEEK
	if r < 0 or r >= N_ROUNDS:
		return false
	if r == 0:
		if has(season):
			return false
		setup(season)
		Stories.add(season, "联赛杯抽签完成：16 支战队单败淘汰，第一轮职业联赛对阵次级联赛。", "stage")
	elif not has(season) or bool(season["cup"]["over"]) or round_no(season) != r:
		return false          # no cup in this (old) save, already over, or this round was already opened
	else:
		open_next(season)
	if str(season.get("human", "")) == "" or not human_in(season):
		run_quick(season, rng)
		return false
	season["cup"]["stages"] = int(season["cup"]["stages"]) + 1
	Stories.add(season, "联赛杯 %s 开打。" % ROUND_NAMES[r], "stage")
	return true

## the cup stage is played (Season.advance, phase "cup"): who goes out, and the end of the cup
static func after_stage(season: Dictionary, rng: RandomNumberGenerator) -> void:
	_close_round(season)
	if not bool(season["cup"]["over"]) and not human_in(season):
		run_quick(season, rng)          # the human club is out: the rest takes no calendar weeks

## record the losers of the round just finished; the final decides champion and runner-up
static func _close_round(season: Dictionary) -> void:
	var C: Dictionary = season["cup"]
	var r: int = round_no(season) - 1
	for s in current(season):
		C["out"][_loser(s)] = r
	if r == N_ROUNDS - 1:
		var fin: Dictionary = current(season)[0]
		C["champion"] = str(fin["winner"])
		C["runner"] = _loser(fin)
		C["over"] = true
		Stories.add(season, "%s 夺得联赛杯冠军！决赛 %d:%d 击败 %s。" % [Stories.team_name(season, str(C["champion"])), maxi(int(fin["score"][0]), int(fin["score"][1])),
			mini(int(fin["score"][0]), int(fin["score"][1])), Stories.team_name(season, str(C["runner"]))], "award")
		var h: String = str(season.get("human", ""))
		if h == str(C["champion"]):
			Finance.book(season, TITLE_PRIZE, "联赛杯冠军奖金")
		elif h == str(C["runner"]):
			Finance.book(season, RUNNER_PRIZE, "联赛杯亚军奖金")

## resolve everything that is left (instantly)
static func run_quick(season: Dictionary, rng: RandomNumberGenerator) -> void:
	var guard := 0
	while guard < 8 and not bool(season["cup"]["over"]):
		guard += 1
		for s in current(season):
			if not Series.done(s):
				Series.quick_play(s, season, rng)
				finish(season, s)
		_close_round(season)
		if not bool(season["cup"]["over"]):
			open_next(season)

## bookkeeping of a finished cup series (Season.finish_series sends them here): the prize, the news, the people
static func finish(season: Dictionary, s: Dictionary) -> void:
	season["done"].append(s)
	People.after_series(season["world"], s)
	Stories.on_series(season, s)
	var Story = load("res://game/story/story.gd")
	Story.on_series(season, s)
	var h: String = str(season.get("human", ""))
	if h != "" and str(s.get("winner", "")) == h:
		Finance.book(season, int(WIN_PRIZE[int(s["round"])]), "联赛杯奖金（%s）" % ROUND_NAMES[int(s["round"])])

# ------------------------------------------------------------ queries
## the human club's placing: "冠军" | "亚军" | "四强" | "八强" | "十六强" | "" (no cup)
static func human_place(season: Dictionary) -> String:
	if not has(season):
		return ""
	var C: Dictionary = season["cup"]
	var h: String = str(season.get("human", ""))
	if str(C["champion"]) == h:
		return "冠军"
	if C["out"].has(h):
		return str(PLACE_BY_ROUND[int(C["out"][h])])
	return ""
