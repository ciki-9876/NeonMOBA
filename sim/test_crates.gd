extends SceneTree
## 空投大乱斗 (game/objectives/crates.gd).   godot --headless --script res://sim/test_crates.gd
const MatchT = preload("res://game/match.gd")
const Maps = preload("res://game/maps.gd")
const C = preload("res://game/consts.gd")
const DT := MatchT.DT
const Far := Vector2(-900, 700)          # nothing lands here
var fails := 0
var gm
var o
var r

func check(name: String, ok: bool, detail := "") -> void:
	if not ok:
		fails += 1
	print("%s %s%s" % ["ok  " if ok else "FAIL", name, ("  (" + detail + ")") if detail != "" else ""])

func fresh(first := 0) -> void:
	if gm.rounds != null:
		gm.rounds.obj.r = null
	gm._start_rounds(["aegis", "ember", "tide"], ["frost", "rail", "lumen"], 1, 5, {"human": false, "map": "crate_docks", "first": first})
	for h in gm.heroes:
		h.ai = null
		h.invuln = 999.0
	r = gm.rounds
	o = r.obj
	live()

func live() -> void:
	while r.phase != "live":
		gm.step(DT)

func run(sec: float) -> void:
	for i in int(round(sec / DT)):
		if gm.state == C.S.PLAY and r.phase == "live":
			gm.step(DT)

func kill(v, k) -> void:
	v.invuln = 0.0
	gm._hero_died(v, k)

func where() -> Array:
	var out: Array = o.crates.map(func(c): return int(c["spot"]))
	out.sort()
	return out

func play(mseed: int, turned: bool) -> Array:
	gm.rounds.obj.r = null
	gm.reseed(mseed)
	var a := ["", "", ""]
	var b := ["", "", ""]
	gm._fill_random(a)
	gm._fill_random(b)
	gm._start_rounds(b if turned else a, a if turned else b, 1, mseed, {"human": false, "map": "crate_docks", "first": 1 if turned else 0})
	gm.terrain.breaks.clear()
	var out := []
	for i in int(60.0 / DT):
		gm.step(DT)
		out.append(gm.heroes.map(func(h): return h.position * (-1.0 if turned else 1.0)))
	return out

func _initialize() -> void:
	gm = MatchT.new()
	root.add_child(gm)
	fresh()
	var t = gm.terrain
	var a = gm.heroes[0]
	var b = gm.heroes[3]
	check("only the GM panel knows the map", "crate_docks" in Maps.GM_ORDER and not "crate_docks" in Maps.ORDER and not "crate_docks" in Maps.POOL)
	check("the objective", o.id == "crates" and o.scored and t.symmetric and o.GOAL == 25 and o.live_max() == 90.0)
	check("above, middle, below", o.spots[0].y < -700.0 and o.spots[1] == Vector2.ZERO and o.spots[2] == -o.spots[0] and o.spots[0].x == 0.0)
	# ---- landings
	check("nothing at first, and the HUD knows what comes", o.crates.is_empty() and o.next_wave()["kind"] == "pair" and absf(float(o.next_wave()["in"]) - 12.0) < 0.1)
	run(4.1)
	check("8 s before: two are announced, above and below", where() == [0, 2] and not o.landed(o.crates[0]) and not o.crates[0]["big"], str(where()))
	a.position = o.spots[0]
	run(7.0)
	check("in the air nobody opens them", o.crates.size() == 2 and float(o.crates[0]["hold"][0]) == 0.0)
	run(1.0)
	check("landed after 12 s", o.landed(o.crates[0]))
	# ---- opening one
	b.position = o.spots[0] + Vector2(40, 0)
	run(3.0)
	check("nobody opens it while both are there", o.crates.size() == 2 and int(o.crates[0]["by"]) == 2, str(o.crates[0]["hold"]))
	b.position = -Far
	run(DT * 2)
	o.crates[0]["hold"] = [0.0, 0.0]
	var gear: int = a.inv.size()
	var gold: float = a.gold
	var worth := func(h) -> float: return h.gold + h.inv.reduce(func(s, i): return s + float(gm.ItemsDB.DB[i]["cost"]), 0.0)
	var before: float = worth.call(a)
	run(1.3)
	check("not before 1.5 s", o.crates.size() == 2)
	a.position = Far
	run(DT * 2)
	check("walking off starts it again", o.crates.size() == 2 and float(o.crates[0]["hold"][0]) == 0.0)
	a.position = o.spots[0]
	run(1.6)
	check("open: he gets 800 worth of it", where() == [2] and absf(worth.call(a) - before - 800.0) < 160.0, "%d -> %d, %d -> %d items, gold %d" % [before, worth.call(a), gear, a.inv.size(), gold])
	check("no points for that", r.score == [0, 0])
	a.position = Far
	run(30.5 - r.phase_t)
	check("the big one in the middle, the one below still lies there", where() == [1, 2] and o.crates.any(func(c): return c["big"] and int(c["spot"]) == 1), str(where()))
	run(49.0 - r.phase_t)
	check("where one lies no other lands", where() == [0, 1, 2], str(where()))
	# ---- what is in it
	r.score = [0, 4]
	check("behind: more, ahead: less", o.value(0, false) == 800.0 * 1.4 and o.value(1, false) == 800.0 * 0.7 and o.value(0, true) == 1600.0 * 1.4)
	r.score = [0, 3]
	check("three points are close", o.value(0, false) == 800.0 and o.value(1, true) == 1600.0)
	r.score = [0, 0]
	# ---- knock-outs and the crown
	kill(b, a)
	check("a knock-out is a point, back after 4 s", r.score == [1, 0] and absf(b.revive_t - 4.0) < 0.01 and o.respawn == 4.0)
	run(3.8)
	check("... not yet", b.dead)
	run(0.4)
	check("... now, at home and safe", not b.dead and b.position.distance_to(gm.home_pos(1)) < 200.0 and b.invuln > 1.0)
	for i in 2:
		kill(gm.heroes[4], a)
		gm.heroes[4].revive_t = 0.0
		run(DT * 2)
	check("no crown with three points", r.score == [3, 0] and o.crown == null)
	kill(gm.heroes[5], gm.heroes[1])
	check("four ahead: the best fighter of that side wears it", r.score == [4, 0] and o.crown == a)
	run(5.0)
	kill(a, b)
	check("knocking him out is worth two, and the crown is gone with the lead", r.score == [4, 2] and o.crown == null, str(r.score))
	# ---- quarters
	run(89.9 - r.phase_t)
	run(0.3)
	live()
	check("the next quarter: the ground is empty, the points stay", o.crates.is_empty() and r.score == [4, 2] and r.round_n == 2)
	check("5000 in between", o.pay == 5000.0 and o.buy_time == 12.0)
	# ---- the end
	r.score = [24, 10]
	o.crown = null
	kill(b, a)
	run(DT * 3)
	check("25 win at once", r.phase == "post" and r.map_over() and r.score == [25, 10], str(r.score))
	fresh()
	r.round_n = 3
	r.score = [9, 7]
	r.phase_t = 89.95
	run(0.2)
	check("time is up: more points", r.map_over() and r.score == [9, 7])
	fresh()
	r.round_n = 3
	r.score = [9, 9]
	r.phase_t = 89.95
	run(0.2)
	check("level: overtime without new crates", o.overtime and r.phase == "live" and o.next_wave().is_empty())
	kill(gm.heroes[0], gm.heroes[4])
	run(DT * 3)
	check("... the next knock-out wins", r.map_over() and r.score == [9, 10], str(r.score))
	fresh()
	r.round_n = 3
	r.score = [9, 9]
	r.phase_t = 89.95
	run(61.0)
	check("nobody does in 60 s: it ends all the same", r.map_over() and r.score[0] != r.score[1], str(r.score))
	# ---- words: every line of it can be made
	fresh()
	var said := []
	for air in [false, true]:
		said.append(o.hud_line("甲", "乙", air))
		o.crown = gm.heroes[1]
		said.append(o.hud_line("甲", "乙", air))
		o.crown = null
	for w in [o.rule_line(), o.menu_line(), o.intro(), o.short_line(), o.start_line(), o.overtime_words(), o.goal_words(), o.say_open(), o.say_close("甲", 90)]:
		said.append(w)
	check("no empty words and no %", said.all(func(s): return str(s).length() > 3 and not str(s).contains("%")), str(said.filter(func(s): return str(s).contains("%"))))
	# ---- the AI and the packs
	gm.rounds.obj.r = null
	gm._start_rounds(["aegis", "ember", "tide"], ["frost", "rail", "lumen"], 1, 5, {"human": false, "map": "crate_docks"})
	r = gm.rounds
	o = r.obj
	live()
	var jobs := {}
	var opened := 0
	var fine := true
	var packs := 0
	for i in int(88.0 / DT):
		gm.step(DT)
		if i % 30 == 0:
			for tm in 2:
				var mine := {}
				for x in gm.team_heroes(tm):
					if not x.dead:
						var p: Dictionary = o.post(gm.brains[tm], x)
						jobs[str(p.get("job", "none"))] = true
						if p.get("job", "") == "open":
							fine = fine and not mine.has(p["at"])
							mine[p["at"]] = true
						fine = fine and not t.no_ground(p["at"], 20.0)
		for p in r.packs:
			if float(p["t"]) < DT * 1.5:
				packs += 1
	for h in gm.heroes:
		opened += int(h.stats.get("drops", 0))
	check("the AI: one man per crate, the others beside it, all on free ground", fine and jobs.has("open") and jobs.has("side") and not jobs.has("none"), str(jobs.keys()))
	check("it opens crates", opened >= 4, str(opened))
	check("packs come too", packs >= 4, str(packs))
	var apart := []
	for s in 4:
		var x := play(31 + s, false)
		var y := play(31 + s, true)
		for i in x.size():
			if range(6).any(func(k): return (x[i][k] as Vector2).distance_to(y[i][k]) > 5.0):
				apart.append(i * DT)
				break
	check("turned by 180° it is the same match", apart.size() <= 2 and (apart.is_empty() or float(apart.min()) > 20.0), str(apart))
	gm.rounds.obj.r = null
	gm._clear_world()
	gm.free()
	print("RESULT %s (%d failed)" % ["OK" if fails == 0 else "FAILED", fails])
	quit(1 if fails > 0 else 0)
