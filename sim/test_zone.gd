extends SceneTree
## 移动据点 (game/objectives/zone.gd) and what the long maps add to the terrain: the rectangle, water, walls that break, blasts that stop
## at a wall.   godot --headless --script res://sim/test_zone.gd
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

func fresh(first := 0, rule := "any") -> void:
	gm._start_rounds(["aegis", "ember", "tide"], ["frost", "rail", "lumen"], 1, 5, {"human": false, "map": "zone_yard", "first": first, "zone_rule": rule})
	for h in gm.heroes:
		h.ai = null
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

func put(list: Array) -> void:          # index -> in the lit circle; everybody else at home. Far enough apart, nobody dies
	for i in 6:
		var h = gm.heroes[i]
		h.invuln = 999.0
		h.position = gm.home_pos(h.team) + Vector2(0, (i % 3 - 1) * 70.0)
		if i in list:
			h.position = gm.terrain.push_out(o.pos() + Vector2.from_angle(i * TAU / 6.0) * 170.0, 40.0)

func play(mseed: int, turned: bool) -> Array:
	gm.reseed(mseed)
	var a := ["", "", ""]
	var b := ["", "", ""]
	gm._fill_random(a)
	gm._fill_random(b)
	gm._start_rounds(b if turned else a, a if turned else b, 1, mseed, {"human": false, "map": "zone_yard", "first": 1 if turned else 0})
	gm.terrain.breaks.clear()              # a broken wall makes the map uneven; from then on the two matches may differ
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
	check("only the GM panel knows the map", not "zone_yard" in Maps.ORDER and not "zone_yard" in Maps.POOL and "zone_yard" in Maps.GM_ORDER)
	check("the objective", o.id == "zone" and o.scored and t.symmetric)
	# ---- terrain
	check("a rectangle", gm.clamp_pos(Vector2(5000, 0), 24.0).is_equal_approx(Vector2(1776, 0)) and absf(gm.clamp_pos(Vector2(200, 5000), 24.0).y - 1116.0) < 0.1, str(gm.clamp_pos(Vector2(200, 5000), 24.0)))
	check("the spawns", gm.home_pos(0).is_equal_approx(Vector2(-1620, 0)) and gm.home_pos(1).is_equal_approx(Vector2(1620, 0)))
	var pool: Rect2 = t.water[0]
	var w0 := Vector2(pool.get_center().x, pool.position.y - 60.0)
	var w1 := Vector2(pool.get_center().x, pool.end.y + 60.0)
	check("water: nobody stands in it, shots and eyes pass", t.no_ground(pool.get_center(), 0.0) and not t.no_ground(gm.clamp_pos(pool.get_center(), 24.0), 23.0) and gm.has_los(w0, w1) and not gm.blocked_at(pool.get_center()))
	check("water: a dash stops, a shot does not", t.sweep(w0, w1, 24.0, true).distance_to(w1) > 60.0 and t.sweep(w0, w1, 1.0) == w1)
	var way: PackedVector2Array = t.path(w0, w1, 26.0)
	check("water: the way leads around", way.size() > 1 and way[way.size() - 1] == w1)
	for z in o.zones:
		for tm in 2:
			var p: PackedVector2Array = t.path(gm.home_pos(tm), gm.clamp_pos(o.zone_pos(z) + Vector2(110, 0), 24.0), 26.0)
			var clear := true
			var from: Vector2 = gm.home_pos(tm)
			for q in p:
				clear = clear and not t.walk_blocked(from, q, 20.0)
				from = q
			check("a way from home %d to %s" % [tm, z], clear)
	# ---- blasts and breaking walls
	var wall: Rect2 = t.breaks[0]
	var h = gm.heroes[0]
	var foe = gm.heroes[3]
	put([])
	foe.invuln = 0.0
	foe.position = Vector2(wall.position.x - 40.0, wall.get_center().y)
	var at := Vector2(wall.end.x + 60.0, wall.get_center().y)
	check("a blast stops at the wall", foe in gm.foes_in(0, at, 260.0) and not foe in gm.blast(0, at, 260.0))
	check("... aimed at the wall itself it hits the side it is on", foe in gm.blast(0, Vector2(wall.position.x + 10.0, wall.get_center().y), 260.0))
	var n: int = t.rects.size()
	gm.blast(0, at, 260.0, "q")
	check("a basic skill breaks nothing", t.rects.size() == n)
	check("an ultimate breaks it and hits whoever is behind", foe in gm.blast(0, at, 260.0, "r") and t.rects.size() == n - 1 and t.broken == 1 and gm.has_los(at, foe.position) and not t.no_ground(wall.get_center(), 20.0))
	var solid: Rect2 = t.rects[0]
	gm.blast(0, solid.get_center(), 300.0, "r")
	check("... but not an ordinary wall", t.rects.has(solid))
	# ---- points
	fresh()
	check("anybody inside scores, 180 wins", o.rule == "any" and o.GOAL == 180)
	put([0, 1, 2])
	run(5.05)
	check("three in the circle: a point a second all the same", r.score == [5, 0], str(r.score))
	put([0, 3, 4])
	run(4.0)
	check("both sides inside: both score", r.score == [9, 4] and o.who == 2, str(r.score))
	r.round_n = 3
	r.phase_t = 89.9
	r.score = [50, 50]
	run(3.0)
	check("overtime: nobody scores while both are inside", o.overtime and r.phase == "live" and r.score == [50, 50], str(r.score))
	put([4])
	run(1.2)
	check("... alone in the circle wins", r.map_over() and r.score == [50, 51], str(r.score))
	# the AI: one holds the circle, the others stand outside
	gm._start_rounds(["aegis", "ember", "tide"], ["frost", "rail", "lumen"], 1, 5, {"human": false, "map": "zone_yard"})
	r = gm.rounds
	o = r.obj
	live()
	for tm in 2:
		var jobs: Array = gm.team_heroes(tm).map(func(x): return str(gm.brains[tm].zone_post(x)[0]))
		jobs.sort()
		check("side %d: one job each, the tank holds" % tm, jobs == ["front", "hold", "side"] and gm.team_heroes(tm).any(func(x): return x.role() == "tank" and gm.brains[tm].zone_post(x)[0] == "hold"), str(jobs))
	# the first version of the rule, still in the GM panel
	fresh(0, "more")
	put([0])
	run(5.05)
	check("alone in the circle: a point a second", r.score == [5, 0], str(r.score))
	put([0, 3])
	run(3.0)
	check("one each: nobody scores", r.score == [5, 0] and o.who == 2, str(r.score))
	put([0, 3, 4])
	run(3.05)
	check("two against one: the two score", r.score[1] == 3 and r.score[0] == 5, str(r.score))
	h = gm.heroes[0]
	h.invuln = 0.0
	gm._hero_died(h, gm.heroes[3])
	check("a knock-out is no point", r.score == [5, 3])
	put([])
	run(5.8)
	var down: bool = h.dead
	run(0.4)
	check("back at home after 6 s", down and not h.dead and h.position.distance_to(gm.home_pos(0)) < r.SPAWN_R)
	# ---- the light moves
	put([])
	check("first the middle", o.zone_id() == "mid" and not o.warned())
	run(35.2 - r.phase_t)
	check("10 s before: where to", o.warned() and o.next_id() == "top" and o.pos() == Vector2.ZERO)
	run(45.2 - r.phase_t)
	check("then it moves", o.zone_id() == "top" and o.pos().y < -700.0 and not o.warned())
	var gold: float = gm.heroes[1].gold
	run(60.0)
	check("a quarter is 90 s", r.phase == "post" and absf(float(r.history[0]["live"]) - 90.0) < 0.1)
	check("5000 for everybody", is_equal_approx(gm.heroes[1].gold - gold, 5000.0))
	var t0: float = gm.t
	live()
	check("15 s until the next one", absf(gm.t - t0 - 15.0) < 0.1, "%.2f" % (gm.t - t0))
	check("the second quarter: the left corner, then the right one", o.zone_id() == "left" and o.next_id() == "right")
	check("the points stay", r.score == [5, 3])
	# ---- the end
	r.score = [149, 100]
	put([0])
	run(1.5)
	check("150 wins at once (first version)", r.phase == "post" and r.map_over())
	fresh()
	r.round_n = 3
	r.phase_t = 89.5
	put([])
	run(1.0)
	check("level after three: overtime in the middle", o.overtime and r.phase == "live" and o.zone_id() == "mid")
	put([4])
	run(1.5)
	check("... the next one ahead wins", r.map_over() and r.score == [0, 1])
	# ---- packs lie at the dark points
	fresh()
	put([])
	var fine := true
	var seen := 0
	for i in int(40.0 / DT):
		gm.step(DT)
		for p in r.packs:
			if float(p["t"]) < DT * 1.5:
				seen += 1
				fine = fine and str(p["sec"]) != o.zone_id() and not t.no_ground(p["pos"], 40.0)
	check("packs lie at the dark points", fine and seen >= 2, str(seen))
	# ---- both sides play the same map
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
