extends SceneTree
## Difficulty calibration (docs/design/难度平衡.md). Full careers with quick results, the human team trains by a strategy.
##   godot --headless --script res://sim/calib_diff.gd -- --n 30 --train smart --seed 2000 [--nodes all] [--verbose 1] [--coach 0]
## --train none | auto | smart; --coach 1 (default): the club hires the best coach it can get and afford
## Prints the endings, how far careers get, and per season: the human team's strength vs the pro league and the
## 世界赛 teams (ability points, best player of each role), money at the end of the season.
const Season = preload("res://game/league/season.gd")
const Career = preload("res://game/league/career.gd")
const Meta = preload("res://game/league/meta.gd")
const Training = preload("res://game/league/training.gd")
const World = preload("res://game/league/world.gd")
const Worlds = preload("res://game/league/worlds.gd")
const Finance = preload("res://game/league/finance.gd")
const Story = preload("res://game/story/story.gd")
const HeroesDB = preload("res://heroes_db.gd")
const Profiles = preload("res://game/profiles.gd")
const Coach = preload("res://game/league/coach.gd")
const Draft = preload("res://game/league/draft.gd")
const People = preload("res://game/league/people.gd")
const ALL := ["recall1", "recall2", "money1", "money2", "feel2", "eye", "bond", "oldman"]
static var HIRE := true

func _initialize() -> void:
	var opt := {"n": "30", "train": "smart", "nodes": "none", "seed": "2000", "verbose": "0", "coach": "1"}
	var args := OS.get_cmdline_user_args()
	var i := 0
	while i < args.size():
		if i + 1 < args.size():
			opt[args[i].trim_prefix("--")] = args[i + 1]
		i += 2
	HIRE = int(opt["coach"]) > 0
	_run(int(opt["n"]), int(opt["seed"]), str(opt["train"]), ALL if str(opt["nodes"]) == "all" else [], int(opt["verbose"]) > 0)
	quit()

## a sensible owner: hire the best coach he can get and afford (20 weeks of pay in the bank)
func _coach(season: Dictionary) -> void:
	var w: Dictionary = season["world"]
	var h: String = str(season["human"])
	var cur := Coach.of(w, h)
	var cur_v: float = -1.0 if cur.is_empty() else _cv(cur)
	var best := ""
	var best_v := cur_v + 3.0
	for sid in w["staff"]:
		var st: Dictionary = w["staff"][sid]
		if not bool(Coach.available(season, str(sid))["ok"]):
			continue
		if Finance.money(w) < 20 * Coach.pay_of(st) + Coach.fire_cost(season):
			continue
		if _cv(st) > best_v:
			best_v = _cv(st)
			best = str(sid)
	if best != "":
		Coach.hire(season, best)

func _cv(st: Dictionary) -> float:
	var b: Dictionary = st["coach"]
	return float(b["t"]) + float(b["r"]) + float(b["m"]) + 4.0 * (b["skills"] as Array).size()

func _plan(season: Dictionary, train: String) -> void:
	if HIRE:
		_coach(season)
	for pid in World.team(season["world"], str(season["human"]))["players"]:
		var p: Dictionary = season["world"]["players"][pid]
		var plan := ""
		if train == "none":
			plan = "none"
		elif train == "smart":
			if float(p["fatigue"]) >= 66.0:
				plan = "rest"
			else:
				var best := ""
				var best_v := -1.0
				for hid in p["prof"]:
					var pr: float = float(p["prof"][hid])
					if str(HeroesDB.HEROES[hid]["role"]) == str(p["role"]) and pr < 88.0 and pr > best_v:
						best_v = pr
						best = str(hid)
				var weakest := str(Profiles.ATTRS[0])
				for k in Profiles.ATTRS:
					if int(p["attrs"][k]) < int(p["attrs"][weakest]):
						weakest = str(k)
				plan = ("hero:" + best) if (best != "" and best_v < 78.0) else ("attr:" + weakest)
		if plan != "":
			Training.set_plan(season, str(pid), plan)

## strength of a club as the quick results see it: the best lineup's match profiles (fatigue, form, 磨合, language,
## the head coach), for each role the best hero value (Draft.value) + its rune stacks; averaged over the roles
static func club(world: Dictionary, tid: String) -> float:
	var t := World.team(world, tid)
	if (t["players"] as Array).size() < 3:
		return 0.0
	var l: Dictionary = People.best_lineup(world, tid)
	var mates := [str(l["tank"]), str(l["carry"]), str(l["support"])]
	var profs := []
	for r in ["tank", "carry", "support"]:
		profs.append(People.match_profile(world, world["players"][str(l[r])], mates))
	Coach.apply_match(world, tid, {}, profs)
	var tot := 0.0
	var roles := ["tank", "carry", "support"]
	for i in 3:
		var best := -99.0
		for hid in HeroesDB.ORDER:
			if str(HeroesDB.HEROES[hid]["role"]) != roles[i]:
				continue
			var stacks := 0
			var page: Dictionary = t.get("runes", {}).get(hid, {})
			for r in page:
				stacks += int(page[r])
			best = maxf(best, Draft.value(profs[i], hid) + 0.37 * stacks)
		tot += best
	return tot / 3.0

func _run(n: int, seed0: int, train: String, nodes: Array, verbose: bool) -> void:
	var ends := {}
	var by_no := {}     # season no -> {"n", "human", "pro_top", "pro_avg", "intl_top", "money", "pro": count, "pro_title", "worlds", "worlds_title"}
	var bankrupt := 0
	var first_pro := []
	var first_title := []
	var t0 := Time.get_ticks_msec()
	var pts := []
	var empty := Meta.empty()
	for k in n:
		var s: Dictionary = Season.create(seed0 + k, {"pick": "mute", "meta": nodes})
		var got_pro := 0
		var got_title := 0
		for y in Season.LAST_SEASON:
			var intl := []
			var g := 0
			while str(s["phase"]) != "done" and g < 80 and not Season.career_over(s):
				g += 1
				_plan(s, train)
				if str(s["phase"]) == "worlds" and intl.is_empty():
					for t in s["world"]["teams"]:
						if str(t["league"]) == "intl":
							intl.append(club(s["world"], str(t["id"])))
				Season.quick_rest(s, false)
				Season.advance(s)
			while not Story.pending(s).is_empty():
				Story.auto_resolve(s)
			var w: Dictionary = s["world"]
			var no: int = int(s["no"])
			var b: Dictionary = by_no.get(no, {"n": 0, "human": 0.0, "pro_top": 0.0, "pro_avg": 0.0, "intl_top": 0.0, "intl_n": 0, "money": 0.0,
				"pro": 0, "pro_title": 0, "worlds": 0, "worlds_title": 0})
			b["n"] += 1
			b["human"] += club(w, str(s["human"]))
			var pros := []
			for tid in s["leagues"]["pro"]["teams"]:
				if str(tid) != str(s["human"]):
					pros.append(club(w, str(tid)))
			pros.sort()
			b["pro_top"] += float(pros[-1])
			var sm := 0.0
			for v in pros:
				sm += float(v)
			b["pro_avg"] += sm / pros.size()
			if not intl.is_empty():
				intl.sort()
				b["intl_top"] += float(intl[-1])
				b["intl_n"] += 1
			b["money"] += float(Finance.money(w))
			var rec := Season.human_record(s)
			if str(rec["league"]) == "pro":
				b["pro"] += 1
				if got_pro == 0:
					got_pro = no
				if str(rec["playoff"]) == "冠军":
					b["pro_title"] += 1
					if got_title == 0:
						got_title = no
			if str(rec["worlds"]) != "":
				b["worlds"] += 1
			if str(rec["worlds"]) == "冠军":
				b["worlds_title"] += 1
			by_no[no] = b
			if verbose:
				var co := Coach.of(w, str(s["human"]))
				print("  career %d  %s  human %.2f  pro top %.2f  money %d  coach %s" % [k, Career.season_line(rec.merged({"no": no})), club(w, str(s["human"])), float(pros[-1]), Finance.money(w), str(co.get("name", "-"))])
			if Season.career_over(s):
				break
			s = Season.next_season(s)
		if Finance.bankrupt(s["world"]):
			bankrupt += 1
		var mr := Meta.settle(s, empty)
		pts.append(int(mr["total"]) - (int(mr["lines"][1][1]) if bool(mr["first"]) else 0))     # without the first-time bonus
		var e: Dictionary = Career.ending(s)
		ends[e["title"]] = int(ends.get(e["title"], 0)) + 1
		first_pro.append(got_pro)
		first_title.append(got_title)
	print("careers=%d train=%s nodes=%s  (%.0fs)" % [n, train, "all" if not nodes.is_empty() else "none", (Time.get_ticks_msec() - t0) / 1000.0])
	var order := ["世界之巅", "差一步的世界", "走出国门", "国内王者", "站稳职业联赛", "未完成的梦", "散场"]
	var line := []
	for title in order:
		line.append("%s %d%%" % [title, int(round(100.0 * int(ends.get(title, 0)) / n))])
	print("endings: ", "  ".join(PackedStringArray(line)))
	print("season  n   human  pro_top pro_avg intl_top  money   in_pro pro_title worlds worlds_title")
	var nos: Array = by_no.keys()
	nos.sort()
	for no in nos:
		var b: Dictionary = by_no[no]
		var c: float = float(b["n"])
		print("S%d     %3d  %5.2f  %5.2f   %5.2f   %5.2f  %7d   %3d%%    %3d%%     %3d%%   %3d%%" % [no, int(c), b["human"] / c, b["pro_top"] / c, b["pro_avg"] / c,
			b["intl_top"] / maxf(1, b["intl_n"]), int(b["money"] / c), int(100 * b["pro"] / c), int(100 * b["pro_title"] / c), int(100 * b["worlds"] / c), int(100 * b["worlds_title"] / c)])
	pts.sort()
	var psum := 0
	for v in pts:
		psum += int(v)
	print("前世记忆 (no first-time bonus): mean %.1f  p25 %d  median %d  p75 %d  max %d" % [float(psum) / n, pts[n / 4], pts[n / 2], pts[(3 * n) / 4], pts[n - 1]])
	print("bankrupt %d   first pro season %s   first pro title %s" % [bankrupt, str(first_pro), str(first_title)])
