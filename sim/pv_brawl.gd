extends SceneTree
## 乱战（game/objectives/throne.gd）的数据：每张图一行 JSON。tools/pv_brawl_an.py 汇总。
##   godot --headless --script res://sim/pv_brawl.gd -- --games 40 --seed 1 --out /tmp/x.jsonl [--attr_a 16] [--set gold=12,crown=0,drop=0]
const MatchT = preload("res://game/match.gd")
const C = preload("res://game/consts.gd")
const Profiles = preload("res://game/profiles.gd")
var gm: MatchT
var opt := {"games": "10", "seed": "1", "map": "throne_court", "out": "/tmp/pv_brawl.jsonl", "attr_a": "11", "attr_b": "11", "set": ""}

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	for i in range(0, args.size() - 1, 2):
		opt[args[i].trim_prefix("--")] = args[i + 1]
	for kv in str(opt["set"]).split(",", false):
		load("res://game/objectives/throne.gd").TUNE[kv.get_slice("=", 0)] = float(kv.get_slice("=", 1))
	gm = MatchT.new()
	root.add_child(gm)
	var f := FileAccess.open(str(opt["out"]), FileAccess.WRITE)
	for gi in int(opt["games"]):
		f.store_line(JSON.stringify(play(int(opt["seed"]) + gi)))
		f.flush()
	quit()

func play(seed: int) -> Dictionary:
	gm.reseed(seed)
	var a := ["", "", ""]
	var b := ["", "", ""]
	gm._fill_random(a)
	gm._fill_random(b)
	var pr := [[], []]
	for i in 3:
		pr[0].append(Profiles.make("A%d" % i, int(opt["attr_a"]), {str(a[i]): 60.0}, {}))
		pr[1].append(Profiles.make("B%d" % i, int(opt["attr_b"]), {str(b[i]): 60.0}, {}))
	gm._start_rounds(a, b, 1, seed, {"human": false, "map": str(opt["map"]), "profiles": pr, "runes": [{}, {}]})
	var r = gm.rounds
	var o = r.obj
	var res := {"seed": seed, "a": a, "b": b}
	var live := 0.0
	var fight := 0.0
	var thr := [0.0, 0.0, 0.0]          # nobody / one side / both at the throne
	var last_dmg := -99.0
	var dmg0 := 0.0
	var leader := -1
	var turns := 0
	var home_t := 0.0
	var regroup := 0.0
	var steps := 0
	while gm.state == C.S.PLAY and steps < int(900.0 / MatchT.DT):
		gm.step(MatchT.DT)
		steps += 1
		if r.phase != "live":
			continue
		live += MatchT.DT
		var n := [0, 0]
		var dm := 0.0
		for h in gm.heroes:
			dm += float(h.stats.get("dmg_hero", 0.0))
			if o.inside(h):
				n[h.team] += 1
			if not h.dead and h.ai != null and h.ai._go_home:
				home_t += MatchT.DT / 6.0
		if gm.brains[0].intent == "regroup": regroup += MatchT.DT * 0.5
		if gm.brains[1].intent == "regroup": regroup += MatchT.DT * 0.5
		thr[2 if n[0] > 0 and n[1] > 0 else (1 if n[0] + n[1] > 0 else 0)] += MatchT.DT
		if dm > dmg0:
			last_dmg = gm.t
		dmg0 = dm
		if gm.t - last_dmg < 1.0:
			fight += MatchT.DT
		var l: int = o.ahead()
		if l >= 0 and l != leader:
			if leader >= 0:
				turns += 1
			leader = l
	res["time"] = gm.t
	res["live"] = live
	res["fight"] = fight
	res["thr"] = thr
	res["turns"] = turns
	res["home"] = home_t
	res["regroup"] = regroup
	res["score"] = r.score.duplicate()
	res["winner"] = gm.winner
	res["quarters"] = r.history.map(func(e): return {"points": e["points"], "reason": e["reason"], "live": e["live"]})
	res["ot"] = o.overtime
	var hs := []
	for h in gm.heroes:
		hs.append({"id": h.hid, "team": h.team, "k": h.kills, "d": h.deaths, "dmg": int(h.stats.get("dmg_hero", 0.0)), "heal": int(h.heal_done),
			"throne": int(h.stats.get("throne_gold", 0.0)), "drops": int(h.stats.get("drops", 0.0)), "pts": int(h.stats.get("points", 0.0)), "inv": h.inv.duplicate(), "plan": h.plan})
	res["heroes"] = hs
	return res
