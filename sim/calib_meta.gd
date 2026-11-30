extends SceneTree
## Calibration of M4-2 局外成长 (docs/design/局外成长设计.md 第七节).
##   godot --headless --script res://sim/calib_meta.gd -- --mode careers --n 30 --train smart --nodes none --seed 1000
##     full careers: the distribution of 前世记忆 earned (no first-time bonus: an empty archive is passed to settle only for the lines)
##   godot --headless --script res://sim/calib_meta.gd -- --mode s1 --n 40 --seed 1000
##     the same seeds, S1 only, with no unlocks vs all unlocks: promotion rate and average rank
const Season = preload("res://game/league/season.gd")
const Meta = preload("res://game/league/meta.gd")
const Training = preload("res://game/league/training.gd")
const World = preload("res://game/league/world.gd")
const Story = preload("res://game/story/story.gd")
const HeroesDB = preload("res://heroes_db.gd")
const Profiles = preload("res://game/profiles.gd")
const ALL := ["recall1", "recall2", "money1", "money2", "feel2", "eye", "bond"]

func _initialize() -> void:
	var opt := {"mode": "careers", "n": "20", "train": "smart", "nodes": "none", "seed": "1000"}
	var args := OS.get_cmdline_user_args()
	var i := 0
	while i < args.size():
		if i + 1 < args.size():
			opt[args[i].trim_prefix("--")] = args[i + 1]
		i += 2
	if str(opt["mode"]) == "s1":
		_s1(int(opt["n"]), int(opt["seed"]), str(opt["train"]))
	else:
		_careers(int(opt["n"]), int(opt["seed"]), str(opt["train"]), ALL if str(opt["nodes"]) == "all" else [])
	quit()

func _plan(season: Dictionary) -> void:
	for pid in World.team(season["world"], str(season["human"]))["players"]:
		var p: Dictionary = season["world"]["players"][pid]
		var plan := ""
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
		Training.set_plan(season, str(pid), plan)

func _play_season(s: Dictionary, train: String) -> void:
	var g := 0
	while str(s["phase"]) != "done" and g < 80 and not Season.career_over(s):
		g += 1
		if train == "smart":
			_plan(s)
		Season.quick_rest(s, false)
		Season.advance(s)
	while not Story.pending(s).is_empty():
		Story.auto_resolve(s)

func _careers(n: int, seed0: int, train: String, nodes: Array) -> void:
	var pts := []
	var ends := {}
	var empty := Meta.empty()
	for k in n:
		var s: Dictionary = Season.create(seed0 + k, {"pick": "mute", "meta": nodes})
		for y in Season.LAST_SEASON:
			_play_season(s, train)
			if Season.career_over(s):
				break
			s = Season.next_season(s)
		var r := Meta.settle(s, empty)
		var base: int = int(r["total"]) - (int(r["lines"][1][1]) if bool(r["first"]) else 0)   # without the first-time bonus
		pts.append(base)
		ends[r["ending_title"]] = int(ends.get(r["ending_title"], 0)) + 1
	pts.sort()
	var sum := 0
	for v in pts:
		sum += int(v)
	print("careers=%d train=%s nodes=%s  points: mean %.1f  min %d  p25 %d  median %d  p75 %d  max %d" % [n, train, "all" if not nodes.is_empty() else "none",
		float(sum) / n, pts[0], pts[n / 4], pts[n / 2], pts[(3 * n) / 4], pts[n - 1]])
	print("endings: ", ends)

func _s1(n: int, seed0: int, train: String) -> void:
	for variant in [[], ALL]:
		var up := 0
		var champ := 0
		var rank := 0.0
		for k in n:
			var s: Dictionary = Season.create(seed0 + k, {"pick": "mute", "meta": variant})
			_play_season(s, train)
			if (s["moves"]["up"] as Array).has(str(s["human"])):
				up += 1
			var st: Array = Season.standings(s, Season.human_league(s))
			for i in st.size():
				if str(st[i]["id"]) == str(s["human"]):
					rank += i + 1
		print("S1 %s  seasons %d  promoted %d%%  avg rank %.2f" % ["all unlocks" if not (variant as Array).is_empty() else "no unlocks", n, int(100.0 * up / n), rank / n])
