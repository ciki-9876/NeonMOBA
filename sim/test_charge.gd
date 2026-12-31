extends SceneTree
## 充能战 (game/objectives/charge.gd).   godot --headless --script res://sim/test_charge.gd
const MatchT = preload("res://game/match.gd")
const Maps = preload("res://game/maps.gd")
const C = preload("res://game/consts.gd")
const DT := MatchT.DT
var fails := 0
var gm
var o
var r

func check(name: String, ok: bool, detail := "") -> void:
	if not ok:
		fails += 1
	print("%s %s%s" % ["ok  " if ok else "FAIL", name, ("  (" + detail + ")") if detail != "" else ""])

func fresh() -> void:
	gm._start_rounds(["aegis", "ember", "tide"], ["frost", "rail", "lumen"], 1, 5, {"human": false, "map": "charge_works"})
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

func give(h, n: int) -> void:
	o.bag[h.uid] = n

func play(mseed: int, turned: bool) -> Array:
	gm.reseed(mseed)
	var a := ["", "", ""]
	var b := ["", "", ""]
	gm._fill_random(a)
	gm._fill_random(b)
	gm._start_rounds(b if turned else a, a if turned else b, 1, mseed, {"human": false, "map": "charge_works", "first": 1 if turned else 0})
	gm.terrain.breaks.clear()
	var out := []
	for i in int(60.0 / DT):
		gm.step(DT)
		var row := []
		for h in gm.heroes:
			row.append(h.position * (-1.0 if turned else 1.0))
		out.append(row)
	return out

func _initialize() -> void:
	gm = MatchT.new()
	root.add_child(gm)
	fresh()
	var t = gm.terrain
	var h = gm.heroes[0]
	var foe = gm.heroes[3]
	check("only the GM panel knows the map", "charge_works" in Maps.GM_ORDER and not "charge_works" in Maps.ORDER and not "charge_works" in Maps.POOL)
	check("the objective", o.id == "charge" and o.scored and t.symmetric and o.GOAL == 7)
	check("two cannons, turned by 180°", o.cannon(0).is_equal_approx(-o.cannon(1)) and o.cannon(0).x < -900.0 and not t.no_ground(o.cannon(0), 60.0))
	for tm in 2:
		for to in [Vector2(60, 60), o.cannon(1 - tm)]:
			var clear := true
			var from: Vector2 = gm.home_pos(tm)
			for q in t.path(from, to, 26.0):
				clear = clear and not t.walk_blocked(from, q, 20.0)
				from = q
			check("a way from home %d to %s" % [tm, str(to.round())], clear)
	# ---- batteries
	run(1.5)
	check("none at first", o.cells.is_empty())
	run(1.0)
	check("the first after 2 s", o.cells.size() == 1 and (o.cells[0]["pos"] as Vector2).length() < 230.0)
	run(10.0)
	check("one more every 5 s", o.cells.size() == 3, str(o.cells.size()))
	run(40.0)
	check("never more than six on the ground", o.cells.size() == 6, str(o.cells.size()))
	var free := true
	for c in o.cells:
		free = free and not t.no_ground(c["pos"], 25.0)
	check("on free ground", free)
	var ms: float = h.move_speed()
	for i in 4:
		h.position = o.cells[0]["pos"]
		run(DT)
	check("three is all he can carry", o.carried(h) == 3 and o.cells.size() == 3, "%d, %d left" % [o.carried(h), o.cells.size()])
	run(DT)
	check("they make him slower", absf(h.move_speed() / ms - 0.8) < 0.001, "%.3f" % (h.move_speed() / ms))
	h.position = o.cannon(0)
	run(DT * 2)
	check("into the own cannon at once", o.carried(h) == 0 and o.power == [3, 0] and r.score == [0, 0], str(o.power))
	run(DT)
	check("... and he runs again", absf(h.move_speed() / ms - 1.0) < 0.001)
	give(h, 3)
	run(DT)
	check("every fourth fires: a point, the rest stays in", r.score == [1, 0] and o.power == [2, 0] and o.shots.size() == 1, "%s %s" % [r.score, o.power])
	# ---- taking one out
	foe.position = o.cannon(0) + Vector2(60, 0)
	run(2.8)
	check("not before 3 s", o.power[0] == 2 and o.carried(foe) == 0)
	foe.last_hurt = gm.t
	run(1.0)
	check("a hit starts it again", o.power[0] == 2 and float(o.theft.get(foe.uid, 9.0)) < 1.1, str(o.theft))
	run(2.3)
	check("one battery out", o.power[0] == 1 and o.carried(foe) == 1, "%s %d" % [o.power, o.carried(foe)])
	foe.position = o.cannon(1)
	run(DT * 2)
	check("... into the other one", o.power == [1, 1], str(o.power))
	# ---- going down
	give(foe, 3)
	foe.position = Vector2(300, 60)
	run(DT)
	var before: int = o.cells.size()
	foe.invuln = 0.0
	gm._hero_died(foe, h)
	check("all of them on the ground", o.cells.size() == before + 3 and o.carried(foe) == 0, str(o.cells.size() - before))
	# ---- quarters
	r.phase_t = 89.9
	give(h, 2)
	h.position = Vector2(-300, 0)
	run(0.5)
	live()
	check("the next quarter: hands and ground are empty, the cannons are not", o.cells.is_empty() and o.carried(h) == 0 and o.power == [1, 1] and r.score == [1, 0], "%s %s" % [o.power, r.score])
	# ---- the end
	r.score = [6, 2]
	o.power = [3, 0]
	give(h, 1)
	h.position = o.cannon(0)
	run(DT * 3)
	check("seven wins at once", r.phase == "post" and r.map_over() and r.score == [7, 2], str(r.score))
	fresh()
	r.round_n = 3
	r.score = [4, 4]
	o.power = [1, 3]
	r.phase_t = 89.95
	run(0.2)
	check("level: the fuller cannon gets a point", r.map_over() and r.score == [4, 5] and r.last_reason == "炮里的电量更多", "%s %s" % [r.score, r.last_reason])
	fresh()
	r.round_n = 3
	r.score = [4, 4]
	o.power = [3, 3]
	r.phase_t = 89.95
	run(0.2)
	check("as full: overtime", o.overtime and r.phase == "live")
	h = gm.heroes[0]
	give(h, 1)
	h.position = o.cannon(0)
	run(DT * 3)
	check("... the next shot wins", r.map_over() and r.score == [5, 4], str(r.score))
	# ---- the AI and the packs
	gm._start_rounds(["aegis", "ember", "tide"], ["frost", "rail", "lumen"], 1, 5, {"human": false, "map": "charge_works"})
	r = gm.rounds
	o = r.obj
	live()
	var fine := true
	var seen := 0
	var jobs := {}
	for i in int(85.0 / DT):
		gm.step(DT)
		if i % 30 == 0:
			for tm in 2:
				for x in gm.team_heroes(tm):
					if not x.dead:
						jobs[str(o.post(gm.brains[tm], x).get("job", "none"))] = true
		for p in r.packs:
			if float(p["t"]) < DT * 1.5:
				seen += 1
				fine = fine and not t.no_ground(p["pos"], 40.0)
	check("packs lie on free ground", fine and seen >= 4, str(seen))
	check("the AI does all of it", jobs.has("pick") and jobs.has("bring") and jobs.has("mid") and jobs.has("escort") and not jobs.has("none"), str(jobs.keys()))
	check("somebody has scored or loaded", int(r.score[0]) + int(r.score[1]) + int(o.power[0]) + int(o.power[1]) > 0, "%s %s" % [r.score, o.power])
	var apart := []
	for s in 4:
		var a := play(31 + s, false)
		var b := play(31 + s, true)
		for i in a.size():
			var far := false
			for k in 6:
				far = far or (a[i][k] as Vector2).distance_to(b[i][k]) > 5.0
			if far:
				apart.append(i * DT)
				break
	check("turned by 180° it is the same match", apart.size() <= 2 and (apart.is_empty() or float(apart.min()) > 25.0), str(apart))
	print("RESULT %s (%d failed)" % ["OK" if fails == 0 else "FAILED", fails])
	quit(1 if fails > 0 else 0)
