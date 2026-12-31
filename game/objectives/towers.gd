extends "res://game/objectives/long.gd"
## 双路推塔 (prototype, docs/design/四种玩法设计案.md 五): two lanes, on each of them a tower per side, the base behind. Every WAVE s a few toy
## soldiers set out on every lane and fight whatever they meet. A tower or a base hardly takes damage while no soldier of the
## attackers is near it (shielded). A fallen tower is a point; one of them has to fall before the base can be hit; the base wins the map.
## After three quarters: more towers down, then who has more health left in his buildings. Soldiers give nothing; a lane whose soldiers got
## to the opponents' building sends one BIG more with the next wave, a lane whose tower they have taken with every wave. Buildings keep their health from quarter to quarter.
## A side counts its lanes from its own view: lane 0 of one side is lane 1 of the other (the map is turned by 180°).

const MobT = preload("res://game/mob.gd")
const FIRST := 1.0
const WAVE := 15.0
const SIZE := 3
const LANE_MAX := 9               # soldiers of one side on one lane
const RANGE := 480.0              # of a tower; also how close a soldier has to be to open it up
const SHIELD := 0.10
const SKILL_K := 0.5              # skills and items against buildings
const TOWER_HP := 2500.0
const BASE_HP := 3000.0
const GROW := [1.0, 1.4, 1.8]     # soldiers and shots get stronger from quarter to quarter, as the heroes do
const MOB_HP := 300.0
const BIG_HP := 1300.0
const SPEED := 132.0
const BLOW := 1.0                 # seconds between two blows of a soldier or two shots of a tower
const HIT := {"mob": 60.0, "hero": 14.0, "build": 36.0}
const BIG_K := 2.0
const SHOT_MOB := 125.0
const SHOT_HERO := 85.0
const RAMP := 0.25                # each shot in a row at the same hero hurts this much more, up to double
const SHELL := 950.0
const BEND := 160.0
const SEE := 250.0                # a soldier leaves its way for what is this close

var ways: Array = []              # [side][lane] -> points
var acc: Array = []               # distance from the start of every point (all four are as long)
var length := 1.0
var towers: Array = []            # [side][lane] -> mob
var bases: Array = []             # [side] -> mob
var shells: Array = []            # {"pos", "tgt", "dmg", "from", "team"}
var reached := [[false, false], [false, false]]     # soldiers of this lane got to the opponents' building since the last wave
var _next := FIRST
var _tick := 0
var _jobs := {}                   # side -> {uid: lane} for this quarter
var _jobs_round := -1
var _float := {}                  # side -> [lane, until when]
var _told := -99.0

func _init() -> void:
	super()
	id = "towers"
	GOAL = 3

func setup(rounds) -> void:
	super(rounds)
	var def: Dictionary = r.g.map_def()
	var up: Array = bend(def["lane"], BEND * Tune.field, 4)
	var low: Array = up.map(func(p): return Vector2(p.x, -p.y))
	ways = [[up, low], [up.map(func(p): return -p), low.map(func(p): return -p)]]
	acc = [0.0]
	for i in range(1, up.size()):
		acc.append(float(acc[i - 1]) + (up[i] as Vector2).distance_to(up[i - 1]))
	length = acc[-1]
	towers = []
	bases = []
	for tm in 2:
		var tw: Vector2 = def["tower"][0]
		towers.append([_build(tm, 0, "tower", tw, TOWER_HP, 56.0), _build(tm, 1, "tower", Vector2(tw.x, -tw.y), TOWER_HP, 56.0)])
		bases.append(_build(tm, 0, "base", def["base"][0], BASE_HP, 88.0))
	for tm in ([0, 1] if r.g.first_side == 0 else [1, 0]):
		r.g.mobs.append_array(towers[tm] + [bases[tm]])

func _build(tm: int, l: int, what: String, p: Vector2, life: float, body: float):
	var m := MobT.new()
	m.kind = what
	m.lane = l
	m.make_at(r.g, self, tm, p * r.g.turn(tm), life, body)
	return m

func round_start() -> void:
	super()
	_next = FIRST
	shells = []
	reached = [[false, false], [false, false]]
	for m in r.g.mobs.duplicate():
		if not m.is_structure():
			_gone(m)
		else:
			m.goal = null
			m.ramp = 0
			m.invuln = 0.0

# ------------------------------------------------------------ geometry
func way_point(tm: int, l: int, v: float) -> Vector2:
	var w: Array = ways[tm][l]
	v = clampf(v, 0.0, length)
	for i in range(1, w.size()):
		if v <= acc[i]:
			return (w[i - 1] as Vector2).lerp(w[i], (v - acc[i - 1]) / maxf(0.001, acc[i] - acc[i - 1]))
	return w[-1]

## how far along the lane the point closest to p is
func along(tm: int, l: int, p: Vector2) -> float:
	var w: Array = ways[tm][l]
	var best := 0.0
	var bd := 1e18
	for i in range(1, w.size()):
		var c: Vector2 = Geometry2D.get_closest_point_to_segment(p, w[i - 1], w[i])
		var dd: float = c.distance_squared_to(p)
		if dd < bd:
			bd = dd
			best = acc[i - 1] + c.distance_to(w[i - 1])
	return best

func foe_tower(tm: int, l: int):
	return towers[1 - tm][1 - l]

## what the soldiers of this lane walk up to
func ahead_of(tm: int, l: int):
	return foe_tower(tm, l) if not foe_tower(tm, l).dead else bases[1 - tm]

func soldiers(tm: int, l := -1) -> Array:
	return r.g.mobs.filter(func(m): return m.team == tm and not m.dead and not m.is_structure() and (l < 0 or m.lane == l))

## no soldier of the attackers near it
func shielded(b) -> bool:
	for m in r.g.mobs:
		if m.team != b.team and not m.dead and not m.is_structure() and m.position.distance_to(b.position) <= RANGE:
			return false
	return true

func open_base(tm: int) -> bool:
	return towers[tm][0].dead or towers[tm][1].dead

func grow() -> float:
	return float(GROW[clampi(r.round_n - 1, 0, 2)])

## all of a side's health that is left, 0..1
func health(tm: int) -> float:
	return (towers[tm][0].hp + towers[tm][1].hp + bases[tm].hp) / (2.0 * TOWER_HP + BASE_HP)

func radius() -> float:
	return 200.0 * Tune.field

func inside(h) -> bool:
	return not h.dead and (h.position.distance_to(ahead_of(h.team, 0).position) <= RANGE or h.position.distance_to(ahead_of(h.team, 1).position) <= RANGE)

# ------------------------------------------------------------ rules
func update(d: float) -> void:
	home_step(d)
	for h in r.g.heroes:
		if inside(h):
			h.stat_add("core_time", d)
	if r.phase_t >= _next:
		_next += WAVE
		_wave()
	_tick += 1
	var list: Array = r.g.mobs.duplicate()
	if _tick % 2 == 1:
		list.reverse()                     # neither side has the first word
	for m in list:
		if m.dead:
			continue
		m.tick_status(d)
		if m.is_structure():
			_guard_step(m, d)
		else:
			_soldier_step(m, d)
		m.mire = 0.0
		m.ac_v = 0.0
		m.shiva_v = 0.0
	_shells_step(d)
	for m in r.g.mobs:
		if not m.dead and m.is_structure():
			_solid(m)

func _wave() -> void:
	for tm in ([0, 1] if r.g.first_side == 0 else [1, 0]):
		for l in 2:
			var n: int = mini(SIZE, LANE_MAX - soldiers(tm, l).size())
			for i in n:
				_soldier(tm, l, "mob", i, n)
			var broke: bool = foe_tower(tm, l).dead
			if (reached[tm][l] or broke) and n > 0:
				_soldier(tm, l, "big", n, n)
				if not broke:
					r.g.announce_towers("big", tm, way_point(tm, l, 200.0), l)
			reached[tm][l] = false

func _soldier(tm: int, l: int, what: String, i: int, n: int) -> void:
	var m := MobT.new()
	m.kind = what
	m.lane = l
	m.u = 110.0 if what == "mob" else 60.0          # the big one walks behind
	m.off = (i - (n - 1) * 0.5) * 46.0 if what == "mob" else 0.0
	var p: Vector2 = way_point(tm, l, m.u)
	var side: Vector2 = (way_point(tm, l, m.u + 20.0) - p).normalized().orthogonal()
	m.make_at(r.g, self, tm, p + side * m.off, (MOB_HP if what == "mob" else BIG_HP) * grow(), 18.0 if what == "mob" else 28.0)
	m.hit_t = 0.3 * i
	r.g.mobs.append(m)

func _gone(m) -> void:
	m.dead = true
	r.g.mobs.erase(m)
	r.g.fallen.append(m)

func on_fall(m, src) -> void:
	if not m.is_structure():
		r.g.mobs.erase(m)
		r.g.fallen.append(m)
		return
	var w: int = 1 - m.team
	if m.kind == "tower":
		r.score[w] += 1
	else:
		r.score[w] = maxi(GOAL, int(r.score[m.team]) + 1)
	r.g.announce_towers(m.kind, w, m.position, m.lane)
	for q in r.g.mobs:
		if q.goal == m:
			q.goal = null

func _reach_of(m, x) -> float:
	return m.radius + float(x.radius) + 34.0

## the closest one of the kind it likes best: soldiers, then a building, then a hero
func _look(m) -> void:
	m.goal = null
	var bd := SEE
	for q in r.g.mobs:
		if q.team == m.team or q.dead or q.is_structure():
			continue
		var dd: float = q.position.distance_to(m.position)
		if dd < bd:
			bd = dd
			m.goal = q
	if m.goal != null:
		return
	var b = ahead_of(m.team, m.lane)
	if not b.dead and b.targetable() and (b.kind == "tower" or open_base(b.team)) and b.position.distance_to(m.position) < SEE:
		m.goal = b
		return
	bd = SEE * 0.8
	for h in r.g.heroes:
		if h.team != m.team and h.targetable() and h.position.distance_to(m.position) < bd:
			bd = h.position.distance_to(m.position)
			m.goal = h

func _soldier_step(m, d: float) -> void:
	m.hit_t -= d
	m.look_t -= d
	if m.stun > 0.0 or m.buffs.has("banish"):
		m.vel = Vector2.ZERO
		return
	if m.look_t <= 0.0 or (m.goal != null and (m.goal.dead or not m.goal.targetable())):
		m.look_t = 0.25
		_look(m)
		if m.goal == null:
			m.u = maxf(m.u, along(m.team, m.lane, m.position))
	var was: Vector2 = m.position
	var to: Vector2
	var go := true
	if m.goal != null:
		to = m.goal.position
		go = m.position.distance_to(to) > _reach_of(m, m.goal)
		if not go and m.hit_t <= 0.0:
			m.hit_t = BLOW
			_blow(m)
	else:
		var p: Vector2 = way_point(m.team, m.lane, m.u + 70.0)
		var dir: Vector2 = (way_point(m.team, m.lane, m.u + 90.0) - way_point(m.team, m.lane, m.u + 50.0)).normalized()
		to = p + dir.orthogonal() * m.off
		go = m.u < length - 40.0
	if go and not m.buffs.has("root"):
		var sp: float = SPEED * (1.0 - m.slow_pct if m.slow > 0.0 else 1.0) * (1.0 - m.mire)
		m.position += (to - m.position).limit_length(sp * d)
		if m.goal == null:
			m.u += sp * d
	# they do not stand in each other
	var push := Vector2.ZERO
	for q in r.g.mobs:
		if q == m or q.dead or q.team != m.team or q.lane != m.lane or q.is_structure():
			continue
		var dv: Vector2 = m.position - q.position
		var need: float = m.radius + q.radius + 4.0
		if absf(dv.x) < need and absf(dv.y) < need and dv.length() < need:
			push += (dv.normalized() if dv.length() > 0.5 else Vector2(0, 1.0 if m.uid > q.uid else -1.0) * r.g.turn(m.team)) * (need - dv.length()) * 0.25
	m.position += push
	if m.goal != null or push != Vector2.ZERO:
		var k: float = r.g.turn(m.team)
		m.position = r.g.terrain.bound(r.g.terrain.push_out(m.position * k, m.radius), m.radius) * k
	m.vel = (m.position - was) / d
	if m.goal != null:
		m.face = (m.goal.position - m.position).angle()
	elif m.vel.length() > 20.0:
		m.face = m.vel.angle()
	if ahead_of(m.team, m.lane).position.distance_to(m.position) <= RANGE:
		reached[m.team][m.lane] = true

func _blow(m) -> void:
	var x = m.goal
	var k: float = grow() * (BIG_K if m.kind == "big" else 1.0)
	var a: float = float(HIT["hero" if x.is_hero else "build" if x.is_structure() else "mob"]) * k
	r.g.damage(m, x, a, "enemy", "phys")

# ------------------------------------------------------------ towers
## an opponent who has just hurt one of ours near the tower, a soldier, any opponent; nobody behind a wall
func _aim(b):
	var g = r.g
	var ok := func(x) -> bool: return x != null and is_instance_valid(x) and not x.dead and x.targetable() and x.position.distance_to(b.position) <= RANGE + float(x.radius) and g.has_los(b.position, x.position)
	for a in g.heroes:
		if a.team != b.team or a.dead or a.position.distance_to(b.position) > RANGE + 120.0:
			continue
		for key in a.dmg_log:
			var e: Array = a.dmg_log[key]
			if g.t - float(e[1]) < 1.2 and ok.call(e[0]):
				return e[0]
	if b.goal != null and ok.call(b.goal) and (not b.goal.is_hero or shielded(b)):
		return b.goal                       # stays on what it has
	var best = null
	var bd := 1e9
	for m in g.mobs:
		if m.team != b.team and not m.is_structure() and ok.call(m) and m.position.distance_to(b.position) < bd:
			bd = m.position.distance_to(b.position)
			best = m
	if best != null:
		return best
	for h in g.heroes:
		if h.team != b.team and ok.call(h) and g.visible_to(h, b.team) and h.position.distance_to(b.position) < bd:
			bd = h.position.distance_to(b.position)
			best = h
	return best

func _guard_step(b, d: float) -> void:
	if b.kind == "base":
		b.invuln = 0.0 if open_base(b.team) else 9.0
		return
	b.hit_t -= d
	var x = _aim(b)
	if x != b.goal:
		b.goal = x
		b.ramp = 0
		b.hit_t = maxf(b.hit_t, 0.45)       # a line shows whom it means before the shot goes off
	if x == null:
		return
	b.face = (x.position - b.position).angle()
	if b.hit_t > 0.0:
		return
	b.hit_t = BLOW
	var a: float = SHOT_MOB * grow()
	if x.is_hero:
		a = SHOT_HERO * grow() * (1.0 + minf(1.0, RAMP * b.ramp))
		b.ramp += 1
	shells.append({"pos": b.position, "tgt": x, "dmg": a, "from": b, "team": b.team})
	r.g.announce_towers("shot", b.team, b.position, b.lane)

func _shells_step(d: float) -> void:
	var keep := []
	for s in shells:
		var x = s["tgt"]
		if x == null or not is_instance_valid(x) or x.dead:
			continue
		var dv: Vector2 = x.position - s["pos"]
		if dv.length() <= SHELL * d + 10.0:
			r.g.damage(s["from"], x, float(s["dmg"]), "tower" if x.is_hero else "enemy", "phys")
			continue
		s["pos"] += dv.normalized() * SHELL * d
		keep.append(s)
	shells = keep

## buildings are solid for whoever walks: he slides around, never sticks head-on
func _solid(b) -> void:
	var need: float = b.radius + 6.0
	for x in r.g.heroes + r.g.mobs:
		if x.dead or x == b or (x.is_hero and not x.dash.is_empty()) or (not x.is_hero and x.is_structure()):
			continue
		var v: Vector2 = x.position - b.position
		var full: float = need + (float(x.radius) if not x.is_hero else 14.0)
		if v.length() < full:
			if v.length() < 1.0:
				v = Vector2(r.g.turn(x.team), 0.0)
			v = v.normalized().rotated(0.035 if x.uid % 2 == 0 else -0.035)
			x.position = r.g.clamp_pos(b.position + v * full, x.radius)

## the player shoots at a building that is closed: tell him once in a while why nothing happens
func on_shield(src, _b) -> void:
	if src != null and is_instance_valid(src) and src.is_hero and src.is_player and r.g.t - _told > 12.0:
		_told = r.g.t
		r.g.toast("附近没有我方小兵，几乎打不动。跟着小兵一起推", r.g.TokW.WARN, 3.0)

func settle() -> String:
	var a: float = health(0)
	var b: float = health(1)
	if int(r.score[0]) != int(r.score[1]) or absf(a - b) < 0.01:
		return ""
	r.score[0 if a > b else 1] += 1
	return "塔和基地剩的血更多"

func settle_overtime() -> void:
	var a: float = health(0)
	var b: float = health(1)
	r.score[(0 if a > b else 1) if not is_equal_approx(a, b) else maxi(0, r._stronger())] += 1

func gm_scores() -> Array:
	return [[0, 0], [1, 1], [0, 1], [2, 1]]

func gm_score() -> void:
	for tm in 2:
		for l in 2:
			var up: bool = l >= int(r.score[1 - tm])
			var b = towers[tm][l]
			b.dead = not up
			b.hp = TOWER_HP if up else 0.0

func gm_set(tm: int, k: float) -> void:
	for x in 2:
		r.score[x] = 0
	if tm >= 0:
		r.score[tm] = 1
	gm_score()
	for x in 2:
		bases[x].dead = false
		bases[x].hp = BASE_HP * (1.0 - k if x == 1 - tm else 1.0)

func progress(tm: int) -> float:
	return 1.0 - health(1 - tm)

func match_point() -> bool:
	return overtime or minf(bases[0].hp, bases[1].hp) < BASE_HP * 0.4 or (last_quarter() and r.phase_t >= QUARTER - 20.0 and int(r.score[0]) == int(r.score[1]))

func far_behind(tm: int) -> bool:
	return int(r.score[1 - tm]) - int(r.score[tm]) >= 2

# ------------------------------------------------------------ the AI
## one man per lane, the third one where the opponents' soldiers have come further. With their own soldiers at a building they hit it,
## without them they stay out of its range; three against one: everybody on the lane that is furthest
func front(tm: int, l: int) -> float:
	var v := 0.0
	for m in r.g.mobs:
		if m.team == tm and not m.dead and not m.is_structure() and m.lane == l:
			v = maxf(v, m.u)
	return v

func _lane_of(brain, h) -> int:
	var tm: int = h.team
	if _jobs_round != r.round_n:
		_jobs_round = r.round_n
		_jobs = {}
	if not _jobs.has(tm):
		var team: Array = r.g.team_heroes(tm)
		var third = null
		for x in team:
			if x.role() == "support":
				third = x
		if third == null:
			third = team[-1]
		var first: int = 0 if brain.rnd.randf() < 0.5 else 1
		var jobs := {third.uid: -1}
		for x in team:
			if x != third:
				jobs[x.uid] = first
				first = 1 - first
		_jobs[tm] = jobs
	var mine: Array = up(tm)
	if mine.size() == 3 and up(1 - tm).size() <= 1:
		return 0 if front(tm, 0) >= front(tm, 1) else 1
	var l: int = int(_jobs[tm].get(h.uid, -1))
	if l >= 0:
		return l
	for q in 2:                             # nobody else is up for this lane
		if not mine.any(func(x): return int(_jobs[tm].get(x.uid, -1)) == q):
			return q
	var f: Array = _float.get(tm, [0, -1.0])
	if r.g.t >= float(f[1]):
		var need := [0.0, 0.0]
		for q in 2:
			need[q] = front(1 - tm, 1 - q) + 400.0 * near(1 - tm, way_point(tm, q, maxf(front(tm, q), 900.0)), 700.0) + (200.0 if int(f[0]) == q else 0.0)
			need[q] += 500.0 if foe_tower(tm, q).dead else 0.0          # their base stands open there
		f = [0 if need[0] >= need[1] else 1, r.g.t + 4.0]
		_float[tm] = f
	return int(f[0])

func post(brain, h) -> Dictionary:
	var tm: int = h.team
	var l: int = _lane_of(brain, h)
	for q in 2:                             # out of a tower's range when it has nobody else to shoot at
		var tw = towers[1 - tm][q]
		if not tw.dead and h.position.distance_to(tw.position) < RANGE + 30.0 and shielded(tw):
			var back: float = along(tm, 1 - q, h.position) - 260.0
			return {"job": "leave", "go": brain._off_walls(way_point(tm, 1 - q, back)), "lane": l}
	var b = ahead_of(tm, l)
	var ub: float = along(tm, l, b.position)
	if not shielded(b) and b.targetable():
		var dist: float = b.radius + 22.0 + (h.melee_reach() * 0.45 if bool(h.def["melee"]) else minf(h.atk_range() * 0.8, 400.0))
		var from: Vector2 = way_point(tm, l, ub - 260.0)
		return {"job": "siege", "go": brain._off_walls(b.position + (from - b.position).normalized() * dist), "lane": l, "build": b}
	var own = towers[tm][l]
	var lo: float = along(tm, l, own.position) + 130.0 if not own.dead else 420.0
	var v: float = clampf(front(tm, l) + 40.0, lo, maxf(lo, ub - RANGE - 90.0))
	var at_p: Vector2 = brain._off_walls(way_point(tm, l, v))
	return {"job": "lane", "at": at_p, "centre": at_p, "inner": 300.0, "zone": 700.0, "lane": l}

func brief(tm: int) -> Dictionary:
	if r.phase != "live":
		return {}
	var l: int = int((_float.get(tm, [0, 0.0]) as Array)[0])
	var own = towers[tm][l]
	var stage: Vector2 = way_point(tm, l, along(tm, l, own.position) + 60.0) if not own.dead else way_point(tm, l, 260.0)
	var p: Vector2 = way_point(tm, l, maxf(front(tm, l), 900.0))
	return {"pos": p, "open": true, "urgency": 0.5, "respawn": true, "stage": stage}

# ------------------------------------------------------------ words
func order_words() -> Array:
	return ["推塔", "推塔！"]

func win_reason() -> String:
	return "拆掉基地"

func overtime_words() -> String:
	return "加时！先拆一座的赢"

func goal_words() -> String:
	return "拆掉基地"

func hud_line(_na: String, _nb: String, air: bool) -> String:
	if overtime:
		return "加时：先拆掉一座塔或基地的一方获胜"
	var me: int = r.g.viewer_team()
	if not air:
		for l in 2:
			var b = ahead_of(me, l)
			if not shielded(b) and b.targetable():
				return "%s：我方小兵到了对手的%s下，快去推" % [lane_word(me, l), "塔" if b.kind == "tower" else "基地"]
		for l in 2:
			var b = ahead_of(1 - me, l)
			if not shielded(b) and b.targetable():
				return "%s：对手的小兵到了我方%s下，回去守" % [lane_word(1 - me, l), "塔" if b.kind == "tower" else "基地"]
	return "下一波小兵 %d 秒后出发" % int(ceil(maxf(0.0, _next - r.phase_t)))

func lane_word(tm: int, l: int) -> String:
	return "上路" if (l == 0) == (tm == 0) else "下路"

func start_line() -> String:
	return "跟着小兵推倒对手的塔，再拆掉基地"

func short_line() -> String:
	return "先拆掉对手的基地，或者三小节后拆塔更多"

func intro() -> String:
	return "双路推塔分三小节，每节 %d 秒。%s。\n塔下没有我方小兵时，塔几乎打不动。按 Tab 看完整规则。" % [int(QUARTER), start_line()]

func menu_line() -> String:
	return "三小节，每节 %d 秒，节间购买装备 · %s，拆掉基地直接获胜" % [int(QUARTER), start_line()]

func rule_line() -> String:
	return "上下两路，每路一座塔，每 %d 秒出一波小兵；附近没有自己的小兵时，塔和基地只受一成伤害；技能打塔和基地减半；拆掉任意一座塔以后才能打基地，拆掉基地直接获胜；塔优先打小兵，你在塔下打对方英雄，它就改打你，连续打你越来越疼；小兵推到对手塔下，这一路下一波多一个大兵，拆了塔以后每波都多一个；小兵挡普攻，不挡技能，打倒它们不给钱；塔的血量留到下一节；倒下 %d 秒后在出生点免费复活；三节打完先比拆了几座塔，再比塔和基地剩的血" % [int(WAVE), int(RESPAWN)]

func say_open() -> String:
	return "开打！第一波小兵已经出发。"

func say_close(team: String, _pct: int) -> String:
	return "%s 快要推平对手了！" % team
