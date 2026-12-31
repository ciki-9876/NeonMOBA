extends SceneTree
## 双路推塔 (game/objectives/towers.gd, game/mob.gd).   godot --headless --script res://sim/test_towers.gd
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

func fresh(a := ["aegis", "ember", "tide"], b := ["frost", "rail", "lumen"]) -> void:
	gm._start_rounds(a, b, 1, 5, {"human": false, "map": "twin_towers"})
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

func no_waves() -> void:                 # nobody but the ones the test puts there
	o._next = 9999.0
	for m in o.soldiers(0) + o.soldiers(1):
		o._gone(m)

func one(tm: int, l: int, v: float):     # a soldier that far along its lane
	o._soldier(tm, l, "mob", 0, 1)
	var m = gm.mobs[-1]
	m.u = v
	m.position = o.way_point(tm, l, v)
	return m

func play(mseed: int, turned: bool) -> Array:
	gm.reseed(mseed)
	var a := ["", "", ""]
	var b := ["", "", ""]
	gm._fill_random(a)
	gm._fill_random(b)
	gm._start_rounds(b if turned else a, a if turned else b, 1, mseed, {"human": false, "map": "twin_towers", "first": 1 if turned else 0})
	gm.terrain.breaks.clear()
	var out := []
	for i in int(50.0 / DT):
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
	check("only the GM panel knows the map", "twin_towers" in Maps.GM_ORDER and not "twin_towers" in Maps.ORDER and not "twin_towers" in Maps.POOL)
	check("the objective", o.id == "towers" and o.scored and t.symmetric)
	check("two towers and a base each, turned by 180°", o.towers[0][0].position.is_equal_approx(-o.towers[1][0].position) and o.bases[0].position.is_equal_approx(-o.bases[1].position) and gm.mobs.size() == 6)
	check("the same lane from both sides", o.foe_tower(0, 0).position.y < 0.0 and o.towers[0][0].position.y < 0.0 and o.foe_tower(0, 0).position.x > 0.0)
	var free := true
	for l in 2:
		for i in 200:
			var p: Vector2 = o.way_point(0, l, o.length * (0.03 + 0.94 * i / 199.0))
			free = free and not t.no_ground(p, 50.0)
	check("nothing stands on the lanes", free)
	# ---- waves
	run(1.2)
	check("three soldiers per side and lane", o.soldiers(0, 0).size() == 3 and o.soldiers(0, 1).size() == 3 and o.soldiers(1).size() == 6 and gm.mobs.size() == 18)
	run(8.0)
	check("they walk along it", o.front(0, 0) > 900.0 and absf(o.front(0, 0) - o.front(1, 0)) < 2.0, "%.0f" % o.front(0, 0))
	run(16.0)
	check("they meet in the middle and fight", gm.fallen.size() > 0 and absf(o.soldiers(0, 0)[0].position.x) < 1400.0, str(gm.fallen.size()))
	run(50.0)
	check("never more than %d of a side on a lane" % (o.LANE_MAX + 1), o.soldiers(0, 0).size() <= o.LANE_MAX + 1 and gm.mobs.size() <= 46, str(gm.mobs.size()))
	# ---- hitting them
	fresh()
	no_waves()
	var h = gm.heroes[1]                  # ember, a shooter
	var m = one(1, 1, 1400.0)
	m.goal = null
	h.position = m.position + Vector2(-260, 0)
	check("a hero's blast finds a soldier", m in gm.foes_in(0, m.position, 50.0) and m in gm.foes_all(0) and m in gm.blast(0, m.position + Vector2(20, 0), 90.0) and not m in gm.foes_in(1, m.position, 50.0))
	var gold: float = h.gold
	var kills: int = h.kills
	gm.spawn_bolt(h, h.position, Vector2.RIGHT, 5000.0, {"proc": false, "bonus": 0.0, "ls": 0.0})
	run(0.4)
	check("a basic attack stops at him; nothing is paid for him", m.dead and not m in gm.mobs and m in gm.fallen and gm.bolts.is_empty() and h.gold == gold and h.kills == kills and gm.team_kills == [0, 0])
	var m1 = one(1, 1, 1400.0)
	var foe = gm.heroes[3]
	foe.invuln = 0.0
	foe.position = m1.position + Vector2(160, 0)
	h.position = m1.position + Vector2(-200, 0)
	var hp0: float = foe.hp
	h.kit.shots.append({"pos": h.position, "dir": Vector2.RIGHT, "speed": 1500.0, "left": 900.0, "w": 60.0, "col": Color.WHITE, "pierce": false,
		"then": [{"do": "damage", "on": "enemies", "r": 120.0, "amt": 40.0}, {"do": "stun", "dur": 1.0}], "ctx": {"s": "q", "target": null, "pos": h.position, "dir": Vector2.RIGHT, "origin": h.position}, "hit": {}, "trail": []})
	run(0.5)
	check("a skill shot hurts him and flies on to the hero behind", m1.hp < m1.max_hp and foe.hp < hp0 and h.kit.shots.is_empty(), "%.0f %.0f" % [m1.hp, foe.hp - hp0])
	foe.invuln = 999.0
	# ---- buildings
	no_waves()
	var tw = o.foe_tower(0, 0)
	h.position = Vector2(-1500, 500)
	check("nobody near: closed", o.shielded(tw))
	var full: float = tw.hp
	gm.damage(h, tw, 100.0, "attack", "phys", Vector2.ZERO, true)
	check("a tenth gets through", absf(full - tw.hp - 10.0) < 0.1, "%.1f" % (full - tw.hp))
	var s0 = one(0, 0, o.along(0, 0, tw.position) - 300.0)
	check("a soldier of ours opens it", not o.shielded(tw))
	full = tw.hp
	gm.damage(h, tw, 60.0, "attack", "phys", Vector2.ZERO, true)
	check("... a basic attack counts in full", absf(full - tw.hp - 60.0) < 0.1)
	full = tw.hp
	gm.damage(h, tw, 60.0, "skill", "pure")
	check("... a skill half", absf(full - tw.hp - 30.0 * h.pow_mult() * h.skill_amp()) < 0.5, "%.1f" % (full - tw.hp))
	full = o.bases[1].hp
	check("the base cannot be hit while both towers stand", gm.damage(h, o.bases[1], 500.0, "attack", "phys", Vector2.ZERO, true) == 0.0 and o.bases[1].hp == full and not o.bases[1] in gm.foes_in(0, o.bases[1].position, 100.0))
	run(3.0)
	check("a tower shoots at soldiers", s0.dead or s0.hp < s0.max_hp)
	# ---- what a tower shoots at
	no_waves()
	var hh = gm.heroes[2]
	hh.invuln = 0.0
	var at: Vector2 = tw.position + Vector2(-300, 120)
	s0 = one(0, 0, o.along(0, 0, tw.position) - 260.0)
	s0.max_hp = 9e5
	s0.hp = 9e5
	hh.position = at
	hh.hp_mult = 50.0
	hh.recalc()
	hh.hp = hh.max_hp
	full = hh.hp
	for i in int(2.5 / DT):
		hh.position = at
		gm.step(DT)
	check("soldiers first", tw.goal == s0 and hh.hp == full)
	foe.position = tw.position + Vector2(100, 200)
	foe.invuln = 0.0
	gm.damage(hh, foe, 5.0, "skill", "magic")
	for i in int(1.5 / DT):
		hh.position = at
		gm.step(DT)
	check("... then who hurts one of theirs under it", tw.goal == hh or hh.hp < full, "%.1f" % (full - hh.hp))
	no_waves()
	hh.hp = hh.max_hp
	var hits := []
	var last: float = hh.hp
	for i in int(6.5 / DT):
		hh.position = at
		hh.hp = minf(hh.hp, last)
		gm.step(DT)
		if hh.hp < last - 20.0:
			hits.append(last - hh.hp)
		last = hh.hp
	check("shots in a row hurt more and more, up to double", hits.size() >= 5 and hits[1] > hits[0] * 1.1 and hits[-1] <= hits[0] * 2.05, str(hits.map(func(x): return int(x))))
	foe.invuln = 999.0
	hh.invuln = 999.0
	# ---- a wall in between
	var rc: Rect2 = t.rects.filter(func(q): return q.position.y < 0.0 and q.position.x > 300.0 and q.size.x > 200.0)[0]
	hh.position = Vector2(tw.position.x, rc.end.y + 40.0)
	hh.invuln = 0.0
	hh.dmg_log = {}
	foe.dmg_log = {}
	tw.goal = null
	check("nobody behind a wall", hh.position.distance_to(tw.position) < o.RANGE and o._aim(tw) == null, "%.0f" % hh.position.distance_to(tw.position))
	hh.invuln = 999.0
	hh.position = Vector2(-1500, 0)
	# ---- walking into a building
	h.position = tw.position + Vector2(-20, 0)
	run(DT)
	check("buildings are solid", h.position.distance_to(tw.position) > tw.radius + 10.0)
	h.position = Vector2(-1500, 0)
	# ---- pushing pays
	no_waves()
	s0 = one(0, 0, o.along(0, 0, tw.position) - 200.0)
	run(0.3)
	check("they got there", o.reached[0][0] and not o.reached[0][1])
	o._next = r.phase_t
	run(DT * 2)
	check("one big one more on this lane", o.soldiers(0, 0).filter(func(x): return x.kind == "big").size() == 1 and o.soldiers(0, 1).filter(func(x): return x.kind == "big").is_empty())
	# ---- a tower falls
	no_waves()
	s0 = one(0, 0, o.along(0, 0, tw.position) - 200.0)
	tw.hp = 5.0
	gm.damage(h, tw, 50.0, "attack", "phys", Vector2.ZERO, true)
	check("a tower down is a point", tw.dead and r.score == [1, 0] and tw in gm.mobs)
	run(DT * 2)
	check("... and opens the base", o.open_base(1) and not o.open_base(0) and o.bases[1].targetable() and not o.bases[0].targetable())
	check("the lane goes on to the base", o.ahead_of(0, 0) == o.bases[1] and o.ahead_of(0, 1) == o.foe_tower(0, 1))
	var keep: float = o.foe_tower(0, 1).hp
	o.foe_tower(0, 1).hp = keep - 300.0
	r.phase_t = 89.95
	run(0.2)
	live()
	check("the next quarter: no soldiers, the buildings as they were", o.soldiers(0).is_empty() and o.foe_tower(0, 1).hp == keep - 300.0 and tw.dead and r.score == [1, 0])
	no_waves()
	s0 = one(0, 0, o.length - 260.0)
	run(DT)
	o.bases[1].hp = 5.0
	gm.damage(h, o.bases[1], 50.0, "attack", "phys", Vector2.ZERO, true)
	run(DT * 2)
	check("the base down wins the map", r.phase == "post" and r.map_over() and r.score[0] >= 3 and r.last_reason == "拆掉基地", "%s %s" % [r.score, r.last_reason])
	# ---- on the clock
	fresh()
	no_waves()
	r.round_n = 3
	o.towers[1][0].hp -= 900.0
	r.phase_t = 89.95
	run(0.2)
	check("level: more health left in the buildings", r.map_over() and r.score == [1, 0] and r.last_reason == "塔和基地剩的血更多", "%s %s" % [r.score, r.last_reason])
	fresh()
	no_waves()
	r.round_n = 3
	r.phase_t = 89.95
	run(0.2)
	check("as much: overtime", o.overtime and r.phase == "live")
	no_waves()
	tw = o.foe_tower(1, 0)
	tw.hp = 1.0
	one(1, 0, o.along(1, 0, tw.position) - 200.0)
	gm.damage(gm.heroes[4], tw, 50.0, "attack", "phys", Vector2.ZERO, true)
	run(DT * 2)
	check("... the next building wins", r.map_over() and r.score == [0, 1], str(r.score))
	# ---- the AI and the packs
	gm._start_rounds(["aegis", "ember", "tide"], ["frost", "rail", "lumen"], 1, 5, {"human": false, "map": "twin_towers"})
	r = gm.rounds
	o = r.obj
	live()
	var fine := true
	var seen := 0
	var lanes := {}
	for i in int(85.0 / DT):
		gm.step(DT)
		if i % 60 == 0:
			for tm in 2:
				var l := {}
				for x in gm.team_heroes(tm):
					if not x.dead:
						l[int(o.post(gm.brains[tm], x)["lane"])] = true
				lanes[l.size()] = int(lanes.get(l.size(), 0)) + 1
		for p in r.packs:
			if float(p["t"]) < DT * 1.5:
				seen += 1
				fine = fine and not t.no_ground(p["pos"], 40.0)
	check("packs lie on free ground", fine and seen >= 4, str(seen))
	check("the AI keeps both lanes", int(lanes.get(2, 0)) > 6 * int(lanes.get(1, 0)), str(lanes))
	var apart := []
	for s in 3:
		var a := play(31 + s, false)
		var b := play(31 + s, true)
		for i in a.size():
			var far := false
			for k in 6:
				far = far or (a[i][k] as Vector2).distance_to(b[i][k]) > 5.0
			if far:
				apart.append(i * DT)
				break
	check("turned by 180° it is the same match", apart.size() <= 1 and (apart.is_empty() or float(apart.min()) > 20.0), str(apart))
	gm._start_rounds(["aegis", "ember", "tide"], ["frost", "rail", "lumen"], 1, 5, {"human": false, "map": "zone_yard"})
	check("another map has none of this", gm.mobs.is_empty() and gm.fallen.is_empty())
	print("RESULT %s (%d failed)" % ["OK" if fails == 0 else "FAILED", fails])
	quit(1 if fails > 0 else 0)
