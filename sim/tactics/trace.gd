extends RefCounted
## Observer only. All paths are geometric estimates at the event, never orders.
## Do not pass this data (including invisible units) back into a strategy.
static func route(g, h, p: Vector2, radius: float) -> int:
	if h.dead:
		return -1
	var at: Vector2 = h.position
	var length := 0.0
	if at.distance_to(p) <= radius:
		return 0
	for q in g.terrain.path(at, p, h.radius, h.team != g.first_side):
		var end: Vector2 = q
		if q == p:
			end = q.move_toward(at, radius)
		if g.terrain.walk_blocked(at, end, h.radius):
			return -1
		length += at.distance_to(end)
		at = end
	return ceili(length)

static func site(g, key: String, p: Vector2, radius: float, extra := []) -> Array:
	var costs := []
	for h in g.heroes:
		costs.append(route(g, h, p, radius))
	return [key, roundi(p.x), roundi(p.y), roundi(radius), costs] + extra

static func sites(g) -> Array:
	var o = g.rounds.obj
	var out := []
	match o.id:
		"zone":
			out.append(site(g, "z", o.pos(), o.radius(), [o.zone_id(), o.inside_n]))
			if o.warned():
				out.append(site(g, "next", o.zone_pos(o.next_id()), o.zones[o.next_id()][2] + 180.0))
			out.append(site(g, "cover", o.pos(), 600))
		"charge":
			for tm in 2:
				out.append(site(g, "base%d" % tm, o.cannon(tm), o.spot_r, [o.power[tm]]))
			for i in g.heroes.size():
				var h = g.heroes[i]
				if o.carried(h) > 0:
					out.append(site(g, "load%d" % i, h.position, 480, [o.carried(h)]))
			for c in o.cells:
				out.append(site(g, "cell%d" % c.id, c.pos, o.PICK_R, [roundi(c.t*60)]))
			out.append(site(g, "mid", Vector2.ZERO, 400))
		"rails":
			for tm in 2:
				out.append(site(g, "cart%d" % tm, o.cart(tm), o.radius(), [o.state[tm], o.crowd[tm], roundi(o.s[tm])]))
		"towers":
			for tm in 2:
				for lane in 2:
					var b = o.ahead_of(tm, lane)
					var name := "%d%d" % [tm, lane]
					var soldiers: Array = o.soldiers(tm, lane)
					var near := false
					if not soldiers.is_empty():
						var f = soldiers[0]
						for x in soldiers:
							if x.u > f.u:
								f = x
							if x.position.distance_to(b.position) <= 900.0:
								near = true
						out.append(site(g, "wave"+name, f.position, 420, [f.uid, soldiers.size()]))
					out.append(site(g, "siege"+name, b.position, 480, [b.uid, roundi(b.hp), not o.shielded(b), near]))
					out.append(site(g, "def"+name, b.position, 540, [b.uid]))
		"crates":
			for c in o.crates:
				out.append(site(g, "box%d" % c.id, c.pos, 340 if c.t < o.WARN else o.DROP_R,
					[roundi(c.t*60), c.big, c.by, o.value(0,c.big), o.value(1,c.big)]))
	return out

static func unit(g, h) -> Array:
	var ai = h.ai
	var p: Vector2 = h.position
	var goal: Vector2 = ai.goal
	if ai.mode == "attack" and is_instance_valid(ai.goal_unit):
		goal = ai.goal_unit.position
	var home := p.move_toward(g.home_pos(h.team), 240.0)
	return [roundi(p.x), roundi(p.y), 0 if h.dead else maxi(1, roundi(100*h.hp/h.max_hp)),
		h.dead, h.stun > 0 or h.busy(), roundi(h.move_speed()), roundi(h.atk_range()),
		g.visible_to(h, 1-h.team), ai.mode, roundi(goal.x), roundi(goal.y), ai.retreating,
		not g.terrain.walk_blocked(p, home, h.radius) and home.distance_to(p) >= 239.9,
		h.deaths, int(h.stats.get("packs",0)), roundi(h.stats.get("points",0)*4),
		int(h.stats.get("drops",0)), int(h.stats.get("atk_fired",0))]

static func frame(g) -> Array:
	var r = g.rounds
	return [r.round_n, roundi(r.phase_t), r.score.duplicate(), sites(g).duplicate(true),
		g.heroes.map(func(h): return unit(g,h)), [g.brains[0].intent, g.brains[1].intent]]

static func totals(g) -> Array:
	var o = g.rounds.obj
	var result := []
	for tm in 2:
		var seconds := 0.0
		var deaths := 0
		var qty := 0.0
		for h in g.team_heroes(tm):
			seconds += float(h.stats.get("core_time",0))
			deaths += h.deaths
			if o.id == "charge":
				qty += h.stats.get("points",0) * 4
			if o.id == "crates":
				qty += h.stats.get("drops",0)
		if o.id == "zone":
			qty = g.rounds.score[tm]
		if o.id == "towers":
			qty = o.progress(tm)*100
		if o.id == "rails":
			qty = o.s[tm]
		result.append([qty, deaths, seconds])
	return result
