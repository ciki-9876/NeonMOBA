extends RefCounted
## Team brain: one per team. Reads the whole fight and publishes a shared plan that every
## hero AI on the team follows (the player is counted as an ally but never commanded):
##   intent  : group (form up) / fight / hold (wait for respawns) / retreat / setup (hold the line until the objective opens) /
##             regroup (乱战: fall back a little and wait for the ones who are coming back)
##   focus   : the enemy hero the whole team should burst
##   peel    : ally -> the diver that is on top of it (tanks & supports react)
##   engage_ok : whether the backline may commit (the frontline is in, or we are being dived)
##   front   : where the frontline stands; carries and supports form up behind it

## The captain's orders (game/orders.gd) change none of the reading below: order_slot() only answers where a team mate
## who follows an order stands; team mates who have not reacted yet, and everyone after it ran out, use the plan as usual.

## D41 tuning (decision): misread of a fight = exp(N(0, team decide_err × JUDGE_K)); retreat below RETREAT_POWER × their power
const Tune = preload("res://game/tuning.gd")
const JUDGE_K := 1.2
const RETREAT_POWER := 0.4

var g
var rnd: RandomNumberGenerator      # match.gd ai_rng()
var team := 0
var t := 0.0
var intent := "group"
var focus = null
var peel := {}
var engage_ok := false
var front := Vector2.ZERO
var enemy_dir := Vector2.RIGHT
var my_power := 0.0
var their_power := 0.0
var _judge := 1.0
var _judge_t := 0.0
## terrain: staging lane chosen each round, enemy memory (brush), brush to check
var lane := 0
var _lane_round := -1
var lane_brush := -1
var last_seen := {}        # enemy uid -> [position, time]
var ghosts := []           # alive enemies we can't see but remember: [[unit, last_pos], ...]
var check_pos := Vector2.INF
var aware01 := 0.5
var _check_brush := false    # this round: does the team scout brush when enemies are unaccounted for?
var _scout_side := 0.0       # this round: which of two brushes about as far away it scouts first (-1 upper, 1 lower, seen from its spawn on the left)

func setup(game, tm: int) -> void:
	g = game
	team = tm
	rnd = g.ai_rng()

func _alive(tm: int) -> Array:
	var out := []
	for h in g.heroes:
		if h.team == tm and not h.dead:
			out.append(h)
	return out

func _centroid(list: Array, fallback: Vector2) -> Vector2:
	if list.is_empty():
		return fallback
	var c := Vector2.ZERO
	for h in list:
		c += h.position
	return c / float(list.size())

## rough Lanchester-style strength: total effective hp × total dps
func _power(list: Array) -> float:
	var hp := 0.0
	var dps := 0.0
	for h in list:
		hp += (float(h.hp) + float(h.barrier)) / maxf(0.25, h.armor_mult(h.armor_val()))
		dps += h.atk_dmg() / maxf(h.atk_interval(), 0.2) + 72.0
		for s in ["q", "w", "r"]:
			if h.sdef[s]["type"] != "passive" and float(h.cds[s]) <= 0.0:
				dps += float(h.kit.est_damage(s)) * 0.12 + float(h.kit.est_heal(s)) * 0.08
	return hp * dps

func update(d: float) -> void:
	t -= d
	if t > 0.0:
		return
	t = 0.3
	var allies := _alive(team)
	var foes := []
	for h in _alive(1 - team):
		if h.targetable() and g.visible_to(h, team):
			foes.append(h)
	if allies.is_empty():
		intent = "hold"
		return
	_update_memory(allies, foes)
	var home: Vector2 = g.home_pos(team)
	var c := _centroid(allies, home)
	var ec := _centroid(foes, g.home_pos(1 - team))
	enemy_dir = (ec - c).normalized()
	if enemy_dir == Vector2.ZERO:
		enemy_dir = (g.home_pos(1 - team) - home).normalized()
	# power near the fight
	var near_foes := []
	for f in foes:
		if f.position.distance_to(c) < 1300.0 * Tune.field:
			near_foes.append(f)
	# remembered (hidden) enemies still count: an aware team doesn't forget who went into the brush
	var near_ghosts := []
	var all_ghosts := []
	for gh in ghosts:
		all_ghosts.append(gh[0])
		if (gh[1] as Vector2).distance_to(c) < 1300.0 * Tune.field:
			near_ghosts.append(gh[0])
	my_power = _power(allies)
	their_power = _power(near_foes + near_ghosts)
	# decision: the team's read of a fight is noisy (average of its players' decision error)
	var err := 0.0
	for a in allies:
		if a.ai != null:
			err += float(a.ai.decide_err)
	err /= maxf(1.0, float(allies.size()))
	if g.t >= _judge_t:
		_judge_t = g.t + 3.0
		_judge = exp(rnd.randfn(0.0, err * JUDGE_K))
	my_power *= _judge
	var total_foes := _power(foes + all_ghosts)
	# ---- intent
	var dist := c.distance_to(ec)
	var obj: Dictionary = g.objective(team)
	if foes.is_empty():
		intent = "group"
	elif my_power < their_power * RETREAT_POWER and not near_foes.is_empty():
		intent = "retreat"
	elif dist < 1100.0 * Tune.field and my_power >= their_power * 0.8:
		intent = "fight"
	elif allies.size() < foes.size() and my_power < total_foes * 0.9:
		intent = "hold"
	else:
		intent = "group" if dist > 900.0 * Tune.field else "fight"
	if bool(obj.get("respawn", false)):
		intent = _brawl_intent(obj, allies, foes)
	elif not obj.is_empty():
		# round mode: nobody respawns, so never "hold"; when the objective is urgent, contest it
		if intent == "hold":
			intent = "group"
		if bool(obj["open"]) and float(obj["urgency"]) >= 1.0 and not foes.is_empty():
			intent = "fight"
		elif not bool(obj["open"]) and intent != "retreat":
			# before the core opens: hold the staging line, only take clearly favourable fights
			intent = "fight" if (not near_foes.is_empty() and my_power >= their_power * 1.3) else "setup"
	# ---- frontline position
	var tank = null
	for h in allies:
		if h.role() == "tank":
			tank = h
			break
	var lead: Vector2 = tank.position if tank != null else c + enemy_dir * 80.0
	match intent:
		"group":
			# advance together toward the middle / the enemy, but stay compact
			front = c.lerp(ec, 0.35) if not foes.is_empty() else c.lerp(Vector2.ZERO, 0.6)
			if tank != null:
				front = front.lerp(lead, 0.5)
			if not obj.is_empty():
				front = _stage(obj) if not bool(obj["open"]) else obj["pos"]
		"setup":
			front = _stage(obj)
		"fight":
			front = lead
			if not obj.is_empty() and bool(obj["open"]):
				front = obj["pos"]
		"hold":
			front = home.lerp(Vector2.ZERO, 0.35)
		"regroup":
			front = obj["stage"]
			if g.terrain != null:
				front = g.terrain.push_out(front, 30.0)
		"retreat":
			front = home
			if not obj.is_empty():
				front = home.lerp(obj["stage"], 0.5)   # round mode: fall back, but stay in the fight
				if g.terrain != null:
					front = g.terrain.push_out(front, 30.0)
	# ---- focus target: low effective hp, disabled, squishy, close to our front
	var crowned = g.rounds.obj.crown if g.rounds != null and g.rounds.obj.scored else null
	var best = null
	var bs := -1e9
	for f in foes:
		var s := 200.0
		s -= (float(f.hp) + float(f.barrier)) / maxf(0.25, f.armor_mult(f.armor_val())) * 0.08
		s += 90.0 if f.disabled() or f.has_buff("root") else 0.0
		match f.role():
			"support": s += 45.0
			"carry": s += 35.0
		s -= f.position.distance_to(front) * 0.12
		if f == focus:
			s += 40.0
		if crowned == f:
			s += 70.0
		if s > bs:
			bs = s
			best = f
	focus = best
	# ---- peel requests: divers on top of our backline
	peel = {}
	for a in allies:
		if a.role() == "tank":
			continue
		var diver = null
		var dd := 330.0
		for f in foes:
			var x: float = a.position.distance_to(f.position)
			if x < dd:
				dd = x
				diver = f
		if diver != null:
			peel[a] = diver
	# ---- may the backline commit?
	engage_ok = tank == null or not peel.is_empty()
	if tank != null and not engage_ok:
		for f in foes:
			if tank.position.distance_to(f.position) < 320.0 * Tune.field or f.disabled():
				engage_ok = true
				break

## 乱战: everybody comes back after a few seconds, so what counts is not to walk in one by one. The strength of a side is
## that of the heroes who are together (around the one closest to the throne); too weak = wait at the staging point
func _brawl_intent(obj: Dictionary, allies: Array, foes: Array) -> String:
	var first = null
	for a in allies:
		if first == null or a.position.distance_to(obj["pos"]) < first.position.distance_to(obj["pos"]):
			first = a
	var van := []
	for a in allies:
		if a.position.distance_to(first.position) < 800.0 * Tune.field:
			van.append(a)
	var there := []            # who would fight them: seen or remembered, close to our heroes in front or to the throne
	for f in foes:
		if f.position.distance_to(first.position) < 1000.0 * Tune.field:
			there.append(f)
	for gh in ghosts:
		if (gh[1] as Vector2).distance_to(first.position) < 1000.0 * Tune.field:
			there.append(gh[0])
	my_power = _power(van) * _judge
	their_power = _power(there)
	if float(obj["urgency"]) >= 1.0:
		return "fight" if not there.is_empty() else "group"
	var k: float = 0.55 if intent != "regroup" else 0.8        # once back, wait until it is really worth it
	if there.is_empty():
		# nobody in sight: a side that has just lost two waits for them instead of sending the last one in
		return "regroup" if allies.size() + 1 < _alive(1 - team).size() else "group"
	if my_power >= their_power * k:
		return "fight"
	return "regroup"

## where a hero of this role should stand right now
func slot(h) -> Vector2:
	var back := -enemy_dir
	var side := back.orthogonal()
	var idx: int = int(h.uid % 3) - 1
	var obj: Dictionary = g.objective(team)
	if intent == "setup" and lane_brush >= 0:
		# ambush lane: everybody hides inside the brush
		var bc: Vector2 = g.terrain.brush[lane_brush][0]
		var br: float = float(g.terrain.brush[lane_brush][1]) * 0.5
		match h.role():
			"tank": return bc + enemy_dir * br * 0.6
			"carry": return bc - enemy_dir * br * 0.3 + side * br * 0.8
		return bc - enemy_dir * br * 0.5 - side * br * 0.8
	if not obj.is_empty() and bool(obj["open"]) and not intent in ["retreat", "regroup"]:
		# round mode, core open: everybody stands inside the core (capture needs presence)
		return _core_slot(h, obj["pos"])
	match h.role():
		"tank":
			return front + enemy_dir * (60.0 if intent == "fight" else 0.0)
		"carry":
			var rng: float = minf(h.atk_range() * 0.8, 380.0 * Tune.field)
			return front + back * maxf(120.0, rng) + side * 90.0 * Tune.field * float(idx)
	return front + back * 360.0 * Tune.field + side * 70.0 * Tune.field * float(idx)

## 移动据点: who does what, simple on purpose (the mode is a prototype). [job, where, the centre of the circle for "hold"]:
##   "hold"  in the circle: the tank, or whoever is closest while he is down or runs
##   "front" outside it, on the side the opponents come from
##   "side"  outside it, across from the front man; he leaves first for the next point
var _side_of := ""          # the point the side was picked for
var _side := 1.0
var _holder := -1           # uid of the one in the circle; he keeps the job unless somebody is clearly closer
func zone_post(h) -> Array:
	var o = g.rounds.obj
	var brief: Dictionary = g.objective(team)
	var c: Vector2 = brief["pos"]
	var r: float = o.radius()
	var up: Array = _alive(team)
	var holder = null
	var best := 1e9
	for a in up:
		var cost: float = a.position.distance_to(c) - (100000.0 if a.role() == "tank" else 0.0) - (120.0 if a.uid == _holder else 0.0)
		if a.ai != null and a.ai.retreating:
			cost += 1000000.0
		if cost < best:
			best = cost
			holder = a
	_holder = holder.uid if holder != null else -1
	var key := "%d %s" % [g.rounds.round_n, o.zone_id()]
	if key != _side_of:                # which way round changes from point to point
		_side_of = key
		_side = -1.0 if rnd.randf() < 0.5 else 1.0
	if h == holder:
		if up.size() > 1:
			c = o.pos()             # the side man is already on his way to the next one: he takes the last points here
		return ["hold", _off_walls(c + (g.home_pos(team) - c).normalized() * r * 0.3), c]
	# the carry in front, the support at the side; with two of a kind the order in the team decides
	var rest: Array = up.filter(func(a): return a != holder)
	rest.sort_custom(func(a, b): return a.uid < b.uid if (a.role() == "support") == (b.role() == "support") else b.role() == "support")
	var dir: Vector2 = (g.home_pos(1 - team) - c).normalized()
	if rest[0] == h:
		return ["front", _off_walls(c + dir.rotated(_side * 0.7) * (r + 150.0))]
	if o.moves_in() >= 0.0 and o.moves_in() < 8.0:
		c = o.zone_pos(o.next_id())
		return ["side", _off_walls(c + (g.home_pos(team) - c).normalized() * r * 0.5)]
	return ["side", _off_walls(c + dir.rotated(-_side * 1.75) * (r + 110.0))]

## worked out as if for the left side, so both sides step out of a wall the same way (zone.gd brief)
func _off_walls(p: Vector2) -> Vector2:
	var k: float = g.turn(team)
	return g.terrain.bound(g.terrain.push_out(p * k, 40.0), 40.0) * k

func _core_slot(h, core: Vector2) -> Vector2:
	var back := -enemy_dir
	var side := back.orthogonal()
	var idx: int = int(h.uid % 3) - 1
	var r: float = g.rounds.obj.radius() * 0.55
	var p: Vector2 = core + back * r + side * r * 0.5 * float(idx)
	match h.role():
		"tank":
			p = core + enemy_dir * r * 0.5
		"carry":
			p = core + back * r * 0.6 + side * r * 0.7 * float(idx if idx != 0 else 1)
	return g.terrain.push_out(p, 30.0) if g.terrain != null else p

## where a team mate who follows the captain's order `id` stands (gather / back / core / protect).
## No random numbers here: _stage() draws one, so the core order uses the map's default staging point.
func order_slot(h, id: String) -> Vector2:
	var back := -enemy_dir
	var side := back.orthogonal()
	var obj: Dictionary = g.objective(team)
	var home: Vector2 = g.home_pos(team)
	var p: Vector2 = front
	match id:
		"gather":
			var cap: Vector2 = g.player.position
			match h.role():
				"tank": p = cap + enemy_dir * 90.0
				"carry": p = cap + back * 110.0 * Tune.field + side * 70.0 * Tune.field
				_: p = cap + back * 110.0 * Tune.field - side * 70.0 * Tune.field
		"back":
			p = home.lerp(obj["stage"] if not obj.is_empty() else Vector2.ZERO, 0.5)
		"core":
			if not obj.is_empty() and bool(obj["open"]):
				return _core_slot(h, obj["pos"])
			var stage: Vector2 = obj["stage"] if not obj.is_empty() else front
			match h.role():
				"tank": p = stage + enemy_dir * 60.0
				"carry": p = stage + side * 80.0
				_: p = stage - side * 80.0
		"protect":
			var ward = g.orders.mark["unit"]
			var foe = g.nearest_foe_hero(team, ward.position)
			var dir: Vector2 = (foe.position - ward.position).normalized() if foe != null else enemy_dir
			p = ward.position + dir * 110.0 if h.role() == "tank" else ward.position - dir * 160.0 * Tune.field
	if g.terrain != null:
		p = g.terrain.push_out(p, 30.0)
	return p

# ------------------------------------------------------------ terrain: lanes, memory, brush checks
func _team_aware() -> float:
	var s := 0.0
	var n := 0
	for a in _alive(team):
		if a.ai != null:
			s += clampf(1.0 - float(a.ai.aware_noise) / 70.0, 0.0, 1.0)
			n += 1
	return s / float(n) if n > 0 else 0.5

## staging point for this round (lane choice); falls back to the map's default stage
func _stage(obj: Dictionary) -> Vector2:
	if g.terrain == null or g.terrain.stages.is_empty():
		return obj["stage"]
	var st: Array = g.terrain.stages_for(team)
	if g.rounds.round_n != _lane_round:
		_lane_round = g.rounds.round_n
		lane = _pick_lane(st.size())
		lane_brush = g.terrain.brush_at(st[lane])
		_check_brush = rnd.randf() < aware01
		_scout_side = -1.0 if rnd.randf() < 0.5 else 1.0
		g.rounds.note_lane(team, lane)
	return st[lane]

## the front (the centre, or one of the gaps) half the time; after a lost round, try something different (a better decision maker
## changes lanes more reliably), otherwise a coin flip between the two ambush flanks
func _pick_lane(n: int) -> int:
	if n <= 1:
		return 0
	var lost := false
	var h: Array = g.rounds.history
	if not h.is_empty() and int(h[h.size() - 1]["winner"]) != team:
		lost = true
	var prev := lane
	var r: float = rnd.randf()
	var m: int = clampi(g.terrain.mains, 1, n - 1)
	var pick: int
	if r < 0.5:
		pick = 0 if m == 1 else rnd.randi_range(0, m - 1)
	else:
		pick = m + rnd.randi_range(0, n - m - 1)
	if lost and pick == prev and rnd.randf() < 0.4 + 0.5 * aware01:
		pick = (prev + 1 + rnd.randi_range(0, n - 2)) % n
	return pick

func _update_memory(allies: Array, foes: Array) -> void:
	if g.terrain == null:
		ghosts = []
		check_pos = Vector2.INF
		return
	aware01 = _team_aware()
	for f in foes:
		last_seen[f.uid] = [f.position, g.t]
	# memory span grows with awareness: 1.5 s (forgets at once) .. 7 s
	var span: float = lerpf(1.5, 7.0, aware01)
	ghosts = []
	check_pos = Vector2.INF
	var best_d := 1e9
	var c := _centroid(allies, g.home_pos(team))
	for e in _alive(1 - team):
		if foes.has(e) or not last_seen.has(e.uid):
			continue
		var ls: Array = last_seen[e.uid]
		if g.t - float(ls[1]) > span:
			continue
		ghosts.append([e, ls[0]])
		# someone vanished into a brush near us: the frontline goes to check it
		var b: int = g.terrain.brush_at(ls[0])
		if b >= 0:
			var bp: Vector2 = g.terrain.brush[b][0]
			var dd: float = bp.distance_to(c)
			if dd < 700.0 * Tune.field and dd < best_d:
				best_d = dd
				check_pos = bp
	# enemies we haven't seen at all (an ambush?): scout the nearest brush before the core opens
	if check_pos == Vector2.INF and _check_brush and foes.size() + ghosts.size() < _alive(1 - team).size():
		var obj: Dictionary = g.objective(team)
		if not obj.is_empty() and not bool(obj["open"]):
			for i in g.terrain.brush.size():
				var bp2: Vector2 = g.terrain.brush[i][0]
				var dd2: float = bp2.distance_to(c)
				# the upper and the lower one are about as far, but the team never stands exactly in between: without this the
				# same one would be scouted every round
				var mine: bool = bp2.y * g.turn(team) * _scout_side > 0.0
				if dd2 > (710.0 if mine else 650.0) * Tune.field:
					continue
				if mine:
					dd2 -= 150.0 * Tune.field
				if dd2 >= best_d:
					continue
				var ours := false
				for a in allies:
					if g.terrain.brush_at(a.position) == i:
						ours = true
				if not ours:
					best_d = dd2
					check_pos = bp2

func in_danger(a) -> bool:
	return peel.has(a) or (float(a.hp) / float(a.max_hp) < 0.4 and g.t - float(a.last_hurt) < 1.5)
