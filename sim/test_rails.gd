extends SceneTree
## 双路推车 (game/objectives/rails.gd).   godot --headless --script res://sim/test_rails.gd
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

func fresh(first := 0) -> void:
	gm._start_rounds(["aegis", "ember", "tide"], ["frost", "rail", "lumen"], 1, 5, {"human": false, "map": "twin_rails", "first": first})
	for h in gm.heroes:
		h.ai = null
	r = gm.rounds
	o = r.obj
	live()

func live() -> void:
	while r.phase != "live":
		gm.step(DT)

## index -> which cart he walks along with; everybody else at home. Nobody dies
var with := {}
func run(sec: float) -> void:
	for i in int(round(sec / DT)):
		if gm.state != C.S.PLAY or r.phase != "live":
			return
		for k in 6:
			var h = gm.heroes[k]
			h.invuln = 999.0
			h.position = gm.home_pos(h.team) + Vector2(0, (k % 3 - 1) * 70.0)
			if with.has(k):
				h.position = gm.terrain.push_out(o.cart(int(with[k])) + Vector2.from_angle(k * TAU / 6.0) * 150.0, 30.0)
		gm.step(DT)

func play(mseed: int, turned: bool) -> Array:
	gm.reseed(mseed)
	var a := ["", "", ""]
	var b := ["", "", ""]
	gm._fill_random(a)
	gm._fill_random(b)
	gm._start_rounds(b if turned else a, a if turned else b, 1, mseed, {"human": false, "map": "twin_rails", "first": 1 if turned else 0})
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
	check("only the GM panel knows the map", "twin_rails" in Maps.GM_ORDER and not "twin_rails" in Maps.ORDER and not "twin_rails" in Maps.POOL)
	check("the objective", o.id == "rails" and o.scored and t.symmetric)
	check("two tracks, turned by 180°", o.point(0, 0.0).is_equal_approx(-o.point(1, 0.0)) and o.cart(0).x < -1000.0 and o.cart(1).x > 1000.0)
	var free := true
	for i in 200:
		free = free and not t.no_ground(o.point(0, o.length * i / 199.0), 62.0)
	check("nothing stands on the tracks", free)
	for tm in 2:
		for c in 2:
			var clear := true
			var from: Vector2 = gm.home_pos(tm)
			for q in t.path(from, gm.clamp_pos(o.cart(c) + Vector2(0, 90), 24.0), 26.0):
				clear = clear and not t.walk_blocked(from, q, 20.0)
				from = q
			check("a way from home %d to cart %d" % [tm, c], clear)
	# ---- pushing
	run(3.0)
	check("nobody there: they stand", o.s == [0.0, 0.0] and r.score == [0, 0])
	with = {0: 0}
	run(5.0)
	var one: float = o.s[0]
	check("one pushes", absf(one - 5.0 * o.speed()) < 1.0 and o.s[1] == 0.0, "%.1f" % one)
	with = {0: 0, 1: 0, 2: 0}
	run(5.0)
	check("three are no faster", absf(o.s[0] - one * 2.0) < 1.0, "%.1f" % o.s[0])
	with = {0: 0, 3: 0}
	run(5.0)
	check("an opponent halves it", o.state[0] == 2 and absf(o.s[0] - one * 2.5) < 1.5, "%.1f" % o.s[0])
	with = {3: 0}
	run(3.0)
	check("only opponents: it stands", o.state[0] == 0 and absf(o.s[0] - one * 2.5) < 1.5)
	with = {4: 1}
	run(10.0)
	check("the other side's cart the same", absf(o.s[1] - 10.0 * o.speed()) < 1.0 and o.cart(1).x < o.point(1, 0.0).x, "%.1f" % o.s[1])
	check("the score is the way in per cent", r.score == [int(100.0 * o.s[0] / o.length), int(100.0 * o.s[1] / o.length)], str(r.score))
	var h = gm.heroes[0]
	with = {}
	run(DT)
	h.position = o.cart(0) + Vector2(5, 0)
	gm.step(DT)
	check("nobody stands inside a cart", h.position.distance_to(o.cart(0)) >= o.BODY)
	# ---- quarters
	var was: Array = o.s.duplicate()
	r.phase_t = 89.9
	run(0.5)
	check("a quarter ends on the clock", r.phase == "post" and r.round_n == 1)
	live()
	check("the carts stay where they are", o.s == was and r.round_n == 2)
	h.invuln = 0.0
	gm._hero_died(h, gm.heroes[3])
	for i in int(6.2 / DT):
		gm.step(DT)
	check("back at home after 6 s", not h.dead and h.position.distance_to(gm.home_pos(0)) < r.SPAWN_R)
	# ---- the end
	o.s[0] = o.length - 20.0
	with = {0: 0}
	run(2.0)
	check("at the end of the track the map is won", r.phase == "post" and r.map_over() and r.score[0] == 100 and r.last_reason == "推到终点", str(r.last_reason))
	fresh()
	with = {}
	r.round_n = 3
	o.s = [o.length * 0.40, o.length * 0.43]
	r.phase_t = 89.9
	run(0.5)
	check("after three quarters the one further on wins", r.map_over() and r.score == [40, 43], str(r.score))
	fresh()
	r.round_n = 3
	o.s = [o.length * 0.401, o.length * 0.406]
	r.phase_t = 89.9
	run(0.5)
	check("the same per cent: overtime", o.overtime and r.phase == "live" and r.score == [40, 40], str(r.score))
	with = {0: 0}
	run(4.0)
	check("a little ahead is not enough", r.phase == "live" and r.score[0] > r.score[1], str(r.score))
	run(6.0)
	check("five per cent ahead wins", r.phase == "post" and r.map_over() and o.decided() == 0, str(r.score))
	fresh()
	with = {}
	r.round_n = 3
	o.s = [o.length * 0.401, o.length * 0.406]
	r.phase_t = 89.9
	run(61.0)
	check("overtime runs out: the one in front", r.phase == "post" and r.map_over() and r.score[1] > r.score[0], str(r.score))
	# ---- the AI and the packs
	with = {}
	gm._start_rounds(["aegis", "ember", "tide"], ["frost", "rail", "lumen"], 1, 5, {"human": false, "map": "twin_rails"})
	r = gm.rounds
	o = r.obj
	live()
	for tm in 2:
		var jobs: Array = gm.team_heroes(tm).map(func(x): return str(o.post(gm.brains[tm], x)["job"]))
		jobs.sort()
		check("side %d: one pushes, one stops theirs, one helps" % tm, jobs == ["help", "push", "stop"], str(jobs))
	var fine := true
	var seen := 0
	for i in int(50.0 / DT):
		gm.step(DT)
		for p in r.packs:
			if float(p["t"]) < DT * 1.5:
				seen += 1
				fine = fine and not t.no_ground(p["pos"], 40.0)
	check("packs lie on free ground", fine and seen >= 3, str(seen))
	check("both carts have moved", o.s[0] > 100.0 and o.s[1] > 100.0, str(o.s))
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
