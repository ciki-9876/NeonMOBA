extends "res://game/objectives/long.gd"
## 充能战 (prototype, docs/design/四种玩法设计案.md 三): a battery comes out of the middle every EVERY s. A hero carries up to CARRY of them (the
## more the slower) and drops all when he goes down. In the circle of his own cannon they go in at once; every FULL of them it fires at the
## other side: one point. In the circle of the opponents' cannon STEAL s without being hurt take one battery out again. First to GOAL
## wins; after three quarters the higher score; level = the fuller cannon gets one more point; as full = overtime, the next point wins.
## At the end of a quarter the batteries on the ground and in the hands are gone, the ones in the cannons stay.

const FIRST := 2.0
const EVERY := 5.0
const ON_GROUND := 6              # no new one while this many lie around
const CARRY := 3
const LOAD_SLOW := [0.0, 0.0, 0.10, 0.20]
const FULL := 4
const STEAL := 3.0
const PICK_R := 72.0
const POP := 0.6                  # seconds a battery flies before it can be taken
const SHOT := 0.9                 # seconds the shell of the cannon is in the air (the picture; the point counts at once)

var cells: Array = []             # on the ground: {"id", "pos", "from", "t": age}
var bag := {}                    # uid -> how many he carries
var power := [0, 0]
var theft := {}                   # uid -> seconds he has been at their cannon undisturbed
var shots: Array = []             # {"team", "t"}: shells in the air, for the picture
var fired := [0, 0]
var _next := FIRST
var _n := 0
var _keep := {}                   # side -> {job: uid}
var spot := Vector2(-984, 0)      # the cannon of side 0
var spot_r := 180.0

func _init() -> void:
	super()
	id = "charge"
	GOAL = 7

func setup(rounds) -> void:
	super(rounds)
	var c: Array = r.g.map_def()["cannon"][0]
	spot = c[0]
	spot_r = float(c[1])

func round_start() -> void:
	super()
	cells = []
	bag = {}
	theft = {}
	shots = []
	_next = FIRST
	for h in r.g.heroes:
		h.load_slow = 0.0

func cannon(tm: int) -> Vector2:
	return spot * r.g.turn(tm)

func radius() -> float:
	return 200.0 * Tune.field

func carried(h) -> int:
	return int(bag.get(h.uid, 0))

# ------------------------------------------------------------ rules
func update(d: float) -> void:
	home_step(d)
	for c in cells:
		c["t"] = float(c["t"]) + d
	for x in shots:
		x["t"] = float(x["t"]) + d
	shots = shots.filter(func(x): return float(x["t"]) < SHOT)
	if r.phase_t >= _next:
		_next += EVERY
		if cells.size() < ON_GROUND:
			_spawn()
	_pick()
	for h in r.g.heroes:
		h.load_slow = float(LOAD_SLOW[carried(h)])
		if h.dead:
			theft.erase(h.uid)
			continue
		if inside(h):
			h.stat_add("core_time", d)
		var n: int = carried(h)
		if n > 0 and h.position.distance_to(cannon(h.team)) <= spot_r:
			bag.erase(h.uid)
			power[h.team] += n
			h.stat_add("points", float(n) / FULL)
			r.g.announce_charge("load", h.team, h, cannon(h.team), n)
			while power[h.team] >= FULL:
				power[h.team] -= FULL
				_fire(h.team)
		_steal(h, d)

func _spawn() -> void:
	var a: float = r.g.rng.randf() * TAU
	var p: Vector2 = Vector2.from_angle(a) * r.g.rng.randf_range(80.0, 170.0) * Tune.field
	_put(p * r.g.turn(r.g.first_side), Vector2.ZERO)

func _put(p: Vector2, from: Vector2) -> void:
	_n += 1
	var k: float = 1.0 if p.x < 0.0 else -1.0             # out of a wall the same way on both halves
	cells.append({"id": _n, "pos": r.g.clamp_pos(p * k, 30.0) * k, "from": from, "t": 0.0})

## the closest one gets it; who has his hands full gets nothing
func _pick() -> void:
	var keep := []
	for c in cells:
		var who = null
		var bd := PICK_R
		if float(c["t"]) >= POP:
			for h in r.g.heroes:
				var dd: float = h.position.distance_to(c["pos"])
				if not h.dead and carried(h) < CARRY and dd < bd:
					bd = dd
					who = h
		if who == null:
			keep.append(c)
		else:
			bag[who.uid] = carried(who) + 1
			who.stat_add("packs")
			r.g.announce_charge("pick", who.team, who, c["pos"], carried(who))
	cells = keep

func _steal(h, d: float) -> void:
	var c: Vector2 = cannon(1 - h.team)
	if power[1 - h.team] <= 0 or carried(h) >= CARRY or h.position.distance_to(c) > spot_r or r.g.t - float(h.last_hurt) < 0.1:
		theft.erase(h.uid)
		return
	theft[h.uid] = float(theft.get(h.uid, 0.0)) + d
	if float(theft[h.uid]) >= STEAL:
		theft.erase(h.uid)
		power[1 - h.team] -= 1
		bag[h.uid] = carried(h) + 1
		r.g.announce_charge("steal", h.team, h, c, 1)

func _fire(tm: int) -> void:
	r.score[tm] += 1
	fired[tm] += 1
	shots.append({"team": tm, "t": 0.0})
	r.g.announce_charge("fire", tm, null, cannon(tm), int(r.score[tm]))

## whoever goes down drops everything
func on_kill(v, k) -> void:
	super(v, k)
	var n: int = carried(v)
	bag.erase(v.uid)
	for i in n:
		var a: float = r.g.rng.randf() * TAU
		_put(v.position + Vector2.from_angle(a) * (45.0 if n == 1 else 80.0) * r.g.turn(r.g.first_side), v.position)

func settle() -> String:
	if int(r.score[0]) != int(r.score[1]) or power[0] == power[1]:
		return ""
	r.score[0 if power[0] > power[1] else 1] += 1
	return "炮里的电量更多"

func gm_scores() -> Array:
	return [[0, 0], [3, 3], [2, 5], [6, 5]]

func gm_set(tm: int, k: float) -> void:
	for x in 2:
		power[x] = 0
		r.score[x] = int(round(GOAL * k)) if x == tm else 0
		if x == tm:
			power[x] = FULL - 1

func match_point() -> bool:
	var gap: int = absi(int(r.score[0]) - int(r.score[1]))
	return overtime or maxi(int(r.score[0]), int(r.score[1])) >= GOAL - 1 or (last_quarter() and r.phase_t >= QUARTER - 20.0 and gap <= 1)

func far_behind(tm: int) -> bool:
	return int(r.score[1 - tm]) - int(r.score[tm]) >= 3

# ------------------------------------------------------------ the AI
## "bring" the batteries home; "pick" the closest one up; "guard" the own cannon when somebody comes for it; "steal"; "escort" who brings;
## "mid": fight for the middle
func post(brain, h) -> Dictionary:
	return _posts(brain, h.team).get(h.uid, {})

func _posts(brain, tm: int) -> Dictionary:
	var out := {}
	var keep: Dictionary = _keep.get(tm, {})
	var now := {}
	var mine: Vector2 = cannon(tm)
	var theirs: Vector2 = cannon(1 - tm)
	var free: Array = up(tm)
	var bring: Array = []
	for h in free.duplicate():
		var n: int = carried(h)
		if n == 0:
			continue
		var more := false
		for c in cells:
			more = more or h.position.distance_to(c["pos"]) < 420.0 * Tune.field
		if n >= 2 or not more:
			out[h.uid] = {"job": "bring", "go": mine}
			bring.append(h)
			free.erase(h)
	var best = null
	var cell := {}
	var bd := 1e9
	for h in free:
		for c in cells:
			var dd: float = h.position.distance_to(c["pos"]) - (160.0 if h.uid == int(keep.get("pick", -1)) else 0.0)
			if dd < bd:
				bd = dd
				best = h
				cell = c
	if best != null:
		out[best.uid] = {"job": "pick", "go": cell["pos"]}
		now["pick"] = best.uid
		free.erase(best)
	if not free.is_empty() and power[tm] > 0 and near(1 - tm, mine, 620.0 * Tune.field) > 0:
		var g = closest(free, mine, int(keep.get("guard", -1)))
		out[g.uid] = {"job": "guard", "at": mine, "centre": mine, "inner": spot_r, "zone": spot_r + 380.0}
		now["guard"] = g.uid
		free.erase(g)
	if not free.is_empty():
		var g = closest(free, theirs, int(keep.get("steal", -1)))
		var on: bool = g.uid == int(keep.get("steal", -1))
		if power[1 - tm] >= (1 if on else 2) and g.hp > g.max_hp * 0.5 and carried(g) < CARRY and near(1 - tm, theirs, 620.0 * Tune.field) <= (1 if on else 0):
			out[g.uid] = {"job": "steal", "go": brain._off_walls(theirs + (Vector2.ZERO - theirs).normalized() * spot_r * 0.5)}
			now["steal"] = g.uid
			free.erase(g)
	for h in free:
		if not bring.is_empty():
			var b = closest(bring, h.position)
			var from: Vector2 = -mine
			var foe = r.g.nearest_foe_hero(tm, b.position)
			if foe != null:
				from = foe.position
			out[h.uid] = {"job": "escort", "at": brain._off_walls(b.position + (from - b.position).limit_length(150.0)), "centre": b.position, "inner": 260.0, "zone": 620.0}
		else:
			var side: float = (1.0 if h.uid % 2 == 0 else -1.0) * r.g.turn(tm)
			out[h.uid] = {"job": "mid", "at": brain._off_walls(Vector2(60.0 * -r.g.turn(tm), 150.0 * side) * Tune.field), "centre": Vector2.ZERO, "inner": radius(), "zone": radius() + 300.0}
	_keep[tm] = now
	return out

func brief(tm: int) -> Dictionary:
	if r.phase != "live":
		return {}
	var late: bool = overtime or (last_quarter() and r.phase_t >= QUARTER - 15.0 and ahead() == 1 - tm)
	var mine: Vector2 = cannon(tm)
	return {"pos": Vector2.ZERO, "open": true, "urgency": 1.0 if late else 0.5, "respawn": true, "stage": mine + (Vector2.ZERO - mine).normalized() * spot_r * 0.6}

# ------------------------------------------------------------ words
func order_words() -> Array:
	return ["抢电池", "抢电池！"]

func win_reason() -> String:
	return "开炮"

func overtime_words() -> String:
	return "加时！先开一炮的赢"

func goal_words() -> String:
	return "先开满 %d 炮" % GOAL

func hud_line(_na: String, _nb: String, air: bool) -> String:
	if overtime:
		return "加时：先开一炮的一方获胜"
	var me = r.g.player
	if not air and me != null and not me.dead:
		var n: int = carried(me)
		if theft.has(me.uid):
			return "正在拔电池 %.1f 秒，挨打会重来" % maxf(0.0, STEAL - float(theft[me.uid]))
		if n >= CARRY:
			return "带着 %d 节，拿满了，送回我方大炮" % n
		if n > 0:
			return "带着 %d 节电池，送回我方大炮；倒下会全部掉出来" % n
		return "我方大炮再装 %d 节就开火" % (FULL - int(power[me.team]))
	return "地上有 %d 节电池，下一节 %d 秒后" % [cells.size(), int(ceil(maxf(0.0, _next - r.phase_t)))]

func start_line() -> String:
	return "抢中间的电池，送回自己的大炮，每 %d 节开一炮得 1 分" % FULL

func short_line() -> String:
	return "先开满 %d 炮，或者三小节后开炮更多" % GOAL

func intro() -> String:
	return "充能战分三小节，每节 %d 秒。%s。\n先到 %d 分直接获胜。按 Tab 看完整规则。" % [int(QUARTER), start_line(), GOAL]

func menu_line() -> String:
	return "三小节，每节 %d 秒，节间购买装备 · %s · 先到 %d 分直接获胜" % [int(QUARTER), start_line(), GOAL]

func rule_line() -> String:
	return "中间每 %d 秒出一节电池，走过去就捡起来，每人最多带 %d 节，带 2 节慢 10%%，带 3 节慢 20%%，倒下时全部掉在地上；走进自己大炮的圈就全部装上，每 %d 节自动开一炮，得 1 分；在对手大炮的圈里站 %d 秒不挨打，能拔走一节还没用掉的；一节打完，地上和手里的电池清掉，炮里的留下；倒下 %d 秒后在出生点免费复活；爆炸打不到墙后面的人；大招能打碎带裂纹的墙；三节打完平分，炮里电量多的一方再得 1 分，还一样就加时，先开一炮的赢" % [
		int(EVERY), CARRY, FULL, int(STEAL), int(RESPAWN)]

func say_open() -> String:
	return "开打！第一节电池马上出来。"

func say_close(team: String, _pct: int) -> String:
	return "%s 离 %d 炮不远了！" % [team, GOAL]
