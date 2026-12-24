extends SceneTree
## 玩家视角评估：对战节奏统计。每张图一行 JSON。
##   godot --headless --path . --script res://sim/pv_combat.gd -- --games 60 --seed 1 --map core_pillars --out /tmp/x.jsonl
const MatchT = preload("res://game/match.gd")
const C = preload("res://game/consts.gd")
const Profiles = preload("res://game/profiles.gd")
var gm: MatchT
var opt := {"games": "20", "seed": "1", "map": "core_pillars", "out": "/tmp/pv_combat.jsonl", "attr_a": "11", "attr_b": "11", "set": ""}

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var i := 0
	while i < args.size():
		if i + 1 < args.size():
			opt[args[i].trim_prefix("--")] = args[i + 1]
		i += 2
	for kv in str(opt["set"]).split(",", false):          # --set rally=0.3,last=0.15,orb=0
		if kv.get_slice("=", 0) == "cap":
			load("res://game/objectives/core.gd").fill_time = float(kv.get_slice("=", 1))
			continue
		if kv.get_slice("=", 0) == "cart":
			load("res://game/objectives/cart.gd").speed_k = float(kv.get_slice("=", 1))
			continue
		load("res://game/rounds.gd").TUNE[kv.get_slice("=", 0)] = float(kv.get_slice("=", 1))
	gm = MatchT.new()
	root.add_child(gm)
	var f := FileAccess.open(str(opt["out"]), FileAccess.WRITE)
	for gi in int(opt["games"]):
		f.store_line(JSON.stringify(play(int(opt["seed"]) + gi)))
		f.flush()
	quit()

func _prof(n: String, v: int, hid: String) -> Dictionary:
	return Profiles.make(n, v, {hid: 60.0}, {})

func play(seed: int) -> Dictionary:
	gm.reseed(seed)
	var a := ["", "", ""]
	var b := ["", "", ""]
	gm._fill_random(a)
	gm._fill_random(b)
	var pa := []
	var pb := []
	for i in 3:
		pa.append(_prof("A%d" % i, int(opt["attr_a"]), str(a[i])))
		pb.append(_prof("B%d" % i, int(opt["attr_b"]), str(b[i])))
	gm._start_rounds(a, b, 1, seed, {"human": false, "map": str(opt["map"]), "profiles": [pa, pb], "runes": [{}, {}]})
	var res := {"seed": seed, "map": opt["map"], "a": a, "b": b, "rounds": []}
	var r = gm.rounds
	var steps := 0
	var cur := {}
	var last_round := -1
	var last_phase := ""
	var dmg0 := []
	var taken0 := []
	var last_act := []
	var kills0: Array = [0, 0]
	var st := []          # per hero sums over the map
	for h in gm.heroes:
		st.append({"id": str(h.hid), "role": str(h.def["role"]), "team": h.team, "live": 0.0, "dead": 0.0, "act": 0.0, "near": 0.0, "k": 0, "d": 0})
		dmg0.append(0.0)
		taken0.append(0.0)
		last_act.append(-99.0)
	var kill_times := {}
	var nh: int = gm.heroes.size()
	while gm.state == C.S.PLAY and steps < int(1500.0 / MatchT.DT):
		var hist_n: int = r.history.size()
		gm.step(MatchT.DT)
		steps += 1
		if r.phase == "live":
			if r.round_n != last_round:
				last_round = r.round_n
				cur = {"n": r.round_n, "contact": -1.0, "kill1": -1.0, "kills": [], "ults": 0, "casts": 0, "behind": [0, 0], "swing": 0, "lead": 0, "cap_max": [0.0, 0.0], "both": 0.0, "fight": 0.0, "last_dmg": -99.0, "gaps": 0.0}
				cur["ult0"] = _casts("r")
				cur["cast0"] = _casts("w") + _casts("q") + _casts("e") + _casts("r")
				kills0 = gm.team_kills.duplicate()
				for hj in nh:
					dmg0[hj] = float(gm.heroes[hj].stats.get("dmg_hero", 0.0))
					taken0[hj] = float(gm.heroes[hj].stats.get("dmg_taken", 0.0))
					last_act[hj] = -99.0
			var pt: float = r.phase_t
			# deaths
			if gm.team_kills[0] != kills0[0] or gm.team_kills[1] != kills0[1]:
				for tm in 2:
					for x in int(gm.team_kills[tm]) - int(kills0[tm]):
						(cur["kills"] as Array).append([snappedf(pt, 0.1), tm])
				kills0 = gm.team_kills.duplicate()
				if float(cur["kill1"]) < 0.0:
					cur["kill1"] = snappedf(pt, 0.1)
			var alive := [0, 0]
			for h in gm.heroes:
				if not h.dead:
					alive[h.team] += 1
			var df: int = alive[0] - alive[1]
			cur["behind"][0] = mini(int(cur["behind"][0]), df)
			cur["behind"][1] = mini(int(cur["behind"][1]), -df)
			var ld: int = signi(df)
			if ld != 0 and int(cur["lead"]) != 0 and ld != int(cur["lead"]):
				cur["swing"] = int(cur["swing"]) + 1
			if ld != 0:
				cur["lead"] = ld
			for tm in 2:
				cur["cap_max"][tm] = maxf(float(cur["cap_max"][tm]), r.obj.progress(tm))
			var inn := [0, 0]
			var any_dmg := false
			for hi in nh:
				var h = gm.heroes[hi]
				var s: Dictionary = st[hi]
				if h.dead:
					s["dead"] += MatchT.DT
					continue
				s["live"] += MatchT.DT
				if r.obj.inside(h):
					inn[h.team] += 1
				var dm: float = float(h.stats.get("dmg_hero", 0.0))
				var tk: float = float(h.stats.get("dmg_taken", 0.0))
				if dm > float(dmg0[hi]) or tk > float(taken0[hi]):
					last_act[hi] = gm.t
					any_dmg = true
				dmg0[hi] = dm
				taken0[hi] = tk
				if gm.t - float(last_act[hi]) < 1.0:
					s["act"] += MatchT.DT
				for o in gm.heroes:
					if o.team != h.team and not o.dead and o.position.distance_to(h.position) < 600.0:
						s["near"] += MatchT.DT
						break
			if inn[0] > 0 and inn[1] > 0:
				cur["both"] += MatchT.DT
			if any_dmg:
				if float(cur["contact"]) < 0.0:
					cur["contact"] = snappedf(pt, 0.1)
				cur["last_dmg"] = pt
			if pt - float(cur["last_dmg"]) < 1.0:
				cur["fight"] += MatchT.DT
		if r.history.size() > hist_n:
			var hh: Dictionary = r.history[r.history.size() - 1]
			var k2: Array = gm.team_kills.duplicate()
			for tm in 2:
				for x in int(k2[tm]) - int(kills0[tm]):
					(cur["kills"] as Array).append([float(hh["live"]), tm])
			kills0 = k2
			cur["winner"] = hh["winner"]
			cur["reason"] = hh["reason"]
			cur["live"] = hh["live"]
			cur["alive"] = hh["alive"]
			cur["ults"] = _casts("r") - int(cur["ult0"])
			cur["casts"] = _casts("w") + _casts("q") + _casts("e") + _casts("r") - int(cur["cast0"])
			cur["fight"] = snappedf(float(cur["fight"]), 0.1)
			cur["both"] = snappedf(float(cur["both"]), 0.1)
			for k in ["ult0", "cast0", "last_dmg", "gaps", "lead"]:
				cur.erase(k)
			(res["rounds"] as Array).append(cur.duplicate(true))
	for hi in nh:
		st[hi]["k"] = gm.heroes[hi].kills
		st[hi]["d"] = gm.heroes[hi].deaths
		for k in ["live", "dead", "act", "near"]:
			st[hi][k] = snappedf(float(st[hi][k]), 0.1)
		st[hi]["dmg"] = int(gm.heroes[hi].stats.get("dmg_hero", 0.0))
		st[hi]["casts"] = int(gm.heroes[hi].stats.get("cast_w", 0.0) + gm.heroes[hi].stats.get("cast_q", 0.0) + gm.heroes[hi].stats.get("cast_e", 0.0) + gm.heroes[hi].stats.get("cast_r", 0.0))
		st[hi]["fired"] = int(gm.heroes[hi].stats.get("atk_fired", 0.0))
		st[hi]["items"] = gm.heroes[hi].inv.duplicate()
	res["heroes"] = st
	res["score"] = r.score.duplicate()
	res["time"] = snappedf(gm.t, 0.1)
	res["revives_left"] = r.revives_left.duplicate()
	return res

func _casts(s: String) -> int:
	var n := 0
	for h in gm.heroes:
		n += int(h.stats.get("cast_" + s, 0.0))
	return n
