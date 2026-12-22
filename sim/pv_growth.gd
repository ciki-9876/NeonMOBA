extends SceneTree
## 玩家视角评估：不同经营策略的生涯对照（全部即时结算）。
##   godot --headless --path . --script res://sim/pv_growth.gd -- --n 100 --years 1 --train auto --plan default --coach 0 --market 0 --seed 7000
const Season = preload("res://game/league/season.gd")
const Series = preload("res://game/league/series.gd")
const Career = preload("res://game/league/career.gd")
const Training = preload("res://game/league/training.gd")
const World = preload("res://game/league/world.gd")
const Finance = preload("res://game/league/finance.gd")
const Market = preload("res://game/league/market.gd")
const Story = preload("res://game/story/story.gd")
const HeroesDB = preload("res://heroes_db.gd")
const Profiles = preload("res://game/profiles.gd")
const Coach = preload("res://game/league/coach.gd")
const Calendar = preload("res://game/league/calendar.gd")
const Diff = preload("res://sim/calib_diff.gd")
const Cast = preload("res://game/league/cast_db.gd")

var opt := {"n": "100", "years": "1", "train": "auto", "plan": "default", "coach": "0", "market": "0", "seed": "7000", "pick": "mute", "out": ""}
var rng := RandomNumberGenerator.new()

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var i := 0
	while i < args.size():
		if i + 1 < args.size():
			opt[args[i].trim_prefix("--")] = args[i + 1]
		i += 2
	rng.seed = 5
	_run()
	quit()

func _weakest(p: Dictionary) -> String:
	var b := str(Profiles.ATTRS[0])
	for k in Profiles.ATTRS:
		if int(p["attrs"][k]) < int(p["attrs"][b]):
			b = str(k)
	return b

func _strongest(p: Dictionary) -> String:
	var b := str(Profiles.ATTRS[0])
	for k in Profiles.ATTRS:
		if int(p["attrs"][k]) > int(p["attrs"][b]) and int(p["attrs"][k]) < 20:
			b = str(k)
	return b

func _train(season: Dictionary) -> void:
	var how: String = str(opt["train"])
	for pid in World.team(season["world"], str(season["human"]))["players"]:
		var p: Dictionary = season["world"]["players"][pid]
		var plan := ""
		match how:
			"none": plan = "none"
			"weak": plan = "attr:" + _weakest(p)
			"strong": plan = "attr:" + _strongest(p)
			"mech": plan = "attr:mechanics"
			"random": plan = "attr:" + str(Profiles.ATTRS[rng.randi() % 6])
			"smart":
				var best := ""
				var best_v := -1.0
				for hid in p["prof"]:
					var pr: float = float(p["prof"][hid])
					if str(HeroesDB.HEROES[hid]["role"]) == str(p["role"]) and pr < 88.0 and pr > best_v:
						best_v = pr
						best = str(hid)
				plan = ("hero:" + best) if (best != "" and best_v < 78.0) else ("attr:" + _weakest(p))
				if float(p["fatigue"]) >= 66.0:
					plan = "rest"
		if plan != "":
			Training.set_plan(season, str(pid), plan)

const PLANS := {
	"default": ["train", "train", "train", "train", "scout"],
	"train5": ["train", "train", "train", "train", "train"],
	"rest": ["train", "train", "train", "rest", "rest"],
	"scout": ["scout", "scout", "scout", "scout", "scout"],
	"stream": ["stream", "stream", "stream", "stream", "stream"],
	"bond": ["train", "train", "train", "bond", "scout"],
	"idle": ["rest", "rest", "rest", "rest", "rest"],
}

func _plan(season: Dictionary) -> void:
	if str(season["phase"]) == "done":
		return
	var c := Calendar.ensure(season)
	c["plan"] = (PLANS[str(opt["plan"])] as Array).duplicate()

## a greedy owner: replace the least useful player when a better one is affordable and willing (never the protagonist)
var bought := 0
func _market(season: Dictionary) -> void:
	if not Market.window_open(season):
		return
	var w: Dictionary = season["world"]
	var h: String = str(season["human"])
	for _it in 3:
		var ids: Array = (World.team(w, h)["players"] as Array).duplicate()
		var cur: float = World._roster_strength(w, ids)
		var best: Dictionary = {}
		var best_gain := 0.35
		var reserve: int = 6 * maxi(0, -int(Finance.weekly_sheet(season)["net"])) + 3000
		for x in Market.free_agents(season, 40) + Market.targets(season):
			if float(x["will"]) < Market.ACCEPT or int(x["fee"]) > Finance.money(w) - reserve:
				continue
			var nx: Array = Market._with(ids, str(x["pid"]), w)
			if not nx.has(Cast.PROTAGONIST):
				continue
			var g: float = World._roster_strength(w, nx) - cur
			if g > best_gain:
				best_gain = g
				best = x.duplicate()
				best["nx"] = nx
		if best.is_empty():
			return
		for q in ids:
			if not (best["nx"] as Array).has(q):
				var r: Dictionary = Market.sell(season, str(q))
				if not bool(r["ok"]):
					Market.release(season, str(q))
		var ok: Dictionary = Market.offer(season, {"pid": str(best["pid"]), "fee": int(best["fee"]), "pay": str(best["pay"]), "years": 2})
		if bool(ok["ok"]):
			bought += 1
		else:
			World.fix_roster(w, h, rng)
			return

var dh = null
func _run() -> void:
	var n := int(opt["n"])
	var years := int(opt["years"])
	var up1 := 0
	var city := 0
	var rank_sum := 0.0
	var ser_w := 0
	var ser_n := 0
	var first3 := {0: 0, 1: 0, 2: 0, 3: 0}
	var max_lose := []
	var str_end := {}
	var ends := {}
	var broke := 0
	var first_title := []
	var weeks_n := 0
	var money_end := {}
	var rating_gain := []
	var S = Diff
	var t0 := Time.get_ticks_msec()
	var lose_open := 0
	var rows := []
	for k in n:
		var s: Dictionary = Season.create(int(opt["seed"]) + k, {"pick": str(opt["pick"]), "prologue": true})
		var r0 := _team_rating(s)
		var streak := 0
		var mx := 0
		var res := []
		var title_at := 0
		for y in years:
			var g := 0
			while str(s["phase"]) != "done" and g < 90 and not Season.career_over(s):
				g += 1
				if int(opt["coach"]) > 0:
					_coach(s)
				if int(opt["market"]) > 0:
					_market(s)
				_train(s)
				_plan(s)
				var hs: Dictionary = Season.human_series(s)
				var ph: String = str(s["phase"])
				Season.quick_rest(s, false)
				if not hs.is_empty() and Series.done(hs):
					var won: bool = str(hs["winner"]) == str(s["human"])
					ser_n += 1
					ser_w += 1 if won else 0
					streak = 0 if won else streak + 1
					mx = maxi(mx, streak)
					res.append([ph, won])
				Season.advance(s)
				if y == 0:
					weeks_n += 1
				while not Story.pending(s).is_empty():
					Story.auto_resolve(s)
			while not Story.pending(s).is_empty():
				Story.auto_resolve(s)
			if y == 0:
				if (s["moves"]["up"] as Array).has(str(s["human"])):
					up1 += 1
				if str(s["city"]["champion"]) == str(s["human"]):
					city += 1
				rank_sum += float(Season.ranks(s).get(str(s["human"]), [8, 8])[0])
				rating_gain.append(_team_rating(s) - r0)
				var reg := res.filter(func(x): return str(x[0]) == "regular").slice(0, 3)
				var w3 := 0
				for x in reg:
					w3 += 1 if bool(x[1]) else 0
				first3[w3] += 1
				max_lose.append(mx)
			var no: int = int(s["no"])
			str_end[no] = float(str_end.get(no, 0.0)) + S.club(s["world"], str(s["human"]))
			money_end[no] = float(money_end.get(no, 0.0)) + float(Finance.money(s["world"]))
			var rec := Season.human_record(s)
			if title_at == 0 and str(rec["playoff"]) == "冠军":
				title_at = no
			if Season.career_over(s) or y == years - 1:
				break
			s = Season.next_season(s)
			if int(opt["market"]) > 0:
				_market(s)
		first_title.append(title_at)
		if Finance.bankrupt(s["world"]):
			broke += 1
		var e: Dictionary = Career.ending(s)
		ends[e["title"]] = int(ends.get(e["title"], 0)) + 1
	max_lose.sort()
	rating_gain.sort()
	var line := {"train": opt["train"], "plan": opt["plan"], "coach": opt["coach"], "market": opt["market"], "n": n, "years": years,
		"city_champ": 100.0 * city / n, "s1_up": 100.0 * up1 / n, "s1_rank": rank_sum / n, "series_win": 100.0 * ser_w / maxf(1, ser_n), "series": ser_n / float(n),
		"first3": first3, "max_lose_med": max_lose[n / 2], "max_lose_p75": max_lose[(3 * n) / 4], "gain_med": rating_gain[n / 2], "stages_s1": weeks_n / float(n),
		"ends": ends, "broke": broke, "bought": bought / float(n), "sec": (Time.get_ticks_msec() - t0) / 1000.0}
	var se := {}
	for no in str_end:
		se["S%d" % no] = [snappedf(float(str_end[no]) / n, 0.01), int(float(money_end[no]) / n)]
	line["strength_money"] = se
	print("ROW ", JSON.stringify(line))

func _team_rating(s: Dictionary) -> float:
	var t := 0.0
	var ids: Array = World.team(s["world"], str(s["human"]))["players"]
	for pid in ids:
		t += World.rating(s["world"]["players"][pid])
	return t / maxf(1, ids.size())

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
