extends "res://game/objectives/objective.gd"
## 移动据点 (prototype, docs/design/长局与新地图设计案.md 五): three quarters of QUARTER s. One of five points is lit at a time, the light
## moves on every MOVE s and says WARN s before where to. A side with anybody in the circle gets a point a second, both sides at
## the same time if both are there; more heroes do not count for more, so the others are free to hold the ways in
## (2026-12-30, as in Brawl Stars). rule = "more" is the first version, kept for comparison in the GM panel: only the side with more
## heroes in the circle scores, which packed all six into it. The fallen come back at home after RESPAWN s. First to GOAL wins at once; after three
## quarters the higher total wins; level = overtime: only a side that is alone in the circle scores, the first point wins.
## Uses the same names as throne.gd where rounds.gd, the HUD and the AI ask for them (obj.scored maps).

const QUARTERS := 3
const QUARTER := 90.0
const MOVE := 45.0
const WARN := 10.0
const LEAVE := 4.0                # the AI sets off for the next point this long before the light moves
const PLAN := [["mid", "top"], ["left", "right"], ["low", "mid"]]
const OT_MAX := 60.0
const GOALS := {"any": 180, "more": 150}      # "any" pays both sides at once: with 150 every map ended early in the last quarter
const RESPAWN := 6.0
const SAFE := 1.5
const FOUNTAIN := 0.20

var overtime := false
var crown = null                  # nobody wears one here
var drop := {}                    # and nothing falls from the sky
var who := -1                     # who scores now: a side, -1 nobody, 2 both sides ("any") / as many on both, so nobody ("more")
var rule := "any"                 # "any" | "more" (setup["zone_rule"])
var GOAL := 180
var inside_n := [0, 0]
var q_from := [0, 0]
var zones := {}                   # id -> [name, centre, radius] (sized)
var _acc := [0.0, 0.0]            # the part of the next point each side has
var _said := -1
var _pack_last := {}

func _init() -> void:
	id = "zone"
	scored = true
	buy_time = 12.0               # with the 3 s of the result: 15 s between two quarters
	pay = 5000.0
	pay_help = 0.0

func setup(rounds) -> void:
	super(rounds)
	zones = r.g.map_def()["zones"]
	set_rule(str((r.g.last_cfg.get("setup", {}) as Dictionary).get("zone_rule", "any")))

func set_rule(v: String) -> void:
	rule = v
	GOAL = int(GOALS[v])

func round_start() -> void:
	overtime = false
	who = -1
	inside_n = [0, 0]
	_acc = [0.0, 0.0]
	_said = -1
	q_from = r.score.duplicate()

# ------------------------------------------------------------ which point is lit
func _step() -> int:
	return clampi(int(r.phase_t / MOVE), 0, 1) if r.phase == "live" else (1 if r.phase == "post" else 0)

func _plan() -> Array:
	return PLAN[clampi(r.round_n - 1, 0, QUARTERS - 1)]

func zone_id() -> String:
	return str(_plan()[_step()])

## the one after this in the same quarter, "" = none (the next quarter begins with a shop)
func next_id() -> String:
	return str(_plan()[1]) if _step() == 0 else ""

## seconds until the light moves, -1 = it stays until the end of the quarter
func moves_in() -> float:
	return MOVE - r.phase_t if r.phase == "live" and _step() == 0 else -1.0

func warned() -> bool:
	return moves_in() >= 0.0 and moves_in() <= WARN

## the match turned by 180° has to see the same thing
func zone_pos(z: String) -> Vector2:
	return (zones[z][1] as Vector2) * r.g.turn(r.g.first_side)

func zone_name(z: String) -> String:
	if r.g.first_side == 1:
		z = {"top": "low", "low": "top", "left": "right", "right": "left"}.get(z, z)
	return str(zones[z][0])

func pos() -> Vector2:
	return zone_pos(zone_id()) if r != null and not zones.is_empty() else Vector2.ZERO

func radius() -> float:
	return float(zones[zone_id()][2]) if r != null and not zones.is_empty() else 230.0 * Tune.field

func unlock_time() -> float:
	return 0.0

func live_max() -> float:
	return QUARTER

func progress(tm: int) -> float:
	return clampf(float(r.score[tm]) / float(GOAL), 0.0, 1.0)

func gm_set(tm: int, k: float) -> void:
	r.score = [0, 0]
	if tm >= 0:
		r.score[tm] = int(k * GOAL)

func quarter_points(tm: int) -> int:
	return int(r.score[tm]) - int(q_from[tm])

# ------------------------------------------------------------ rules
func on_kill(v, _k) -> void:
	v.revive_t = RESPAWN
	v.respawn_t = RESPAWN

func update(d: float) -> void:
	inside_n = [0, 0]
	for h in r.g.heroes:
		if h.dead:
			h.revive_t -= d
			h.respawn_t = maxf(0.0, h.revive_t)
			if h.revive_t <= 0.0:
				r.come_back(h)
				h.invuln = SAFE
			continue
		if h.position.distance_to(r.g.home_pos(h.team)) <= r.SPAWN_R:
			h.hp = minf(h.max_hp, h.hp + h.max_hp * FOUNTAIN * d)
			h.mana = minf(h.mana_max, h.mana + h.mana_max * FOUNTAIN * d)
		if inside(h):
			inside_n[h.team] += 1
			h.stat_add("core_time", d)
	if inside_n[0] > 0 and inside_n[1] > 0 and (rule == "any" or inside_n[0] == inside_n[1]):
		who = 2
	elif inside_n[0] == inside_n[1]:
		who = -1
	else:
		who = 0 if inside_n[0] > inside_n[1] else 1
	for tm in 2:
		if scoring(tm):
			_acc[tm] += d
			if _acc[tm] >= 1.0 - 0.0001:
				_acc[tm] = maxf(0.0, _acc[tm] - 1.0)
				r.score[tm] += 1
				for h in r.g.heroes:
					if h.team == tm and inside(h):
						h.stat_add("points", 1.0 / float(inside_n[tm]))
				r.g.zone_tick(tm, pos())
	# announce: 0 = the point of this quarter, 1 = where it goes next, 2 = it has moved
	var say: int = 2 if _step() == 1 else (1 if warned() else 0)
	if say > _said:
		_said = say
		r.g.announce_zone(["open", "warn", "moved"][say], zone_name(next_id() if say == 1 else zone_id()), zone_pos(next_id() if say == 1 else zone_id()))

func scoring(tm: int) -> bool:
	return who == tm or (who == 2 and rule == "any" and not overtime)

## where the next pack goes: next to a point that is neither lit nor about to be, the one that has waited longest
func pack_spot() -> Dictionary:
	var best := []
	var old := 1 << 30
	for z in zones:
		var taken := false
		for p in r.packs:
			taken = taken or str(p["sec"]) == z
		if taken or z == zone_id() or (warned() and z == next_id()):
			continue
		var n: int = int(_pack_last.get(z, -1))
		if n < old:
			old = n
			best = []
		if n == old:
			best.append(z)
	if best.is_empty():
		return {}
	var z: String = best[r.g.rng.randi() % best.size()]
	_pack_last[z] = r.pack_n
	var a: float = r.g.rng.randf() * TAU
	var p: Vector2 = (zones[z][1] as Vector2) + Vector2.from_angle(a) * float(zones[z][2]) * 0.6
	p = r.g.terrain.bound(r.g.terrain.push_out(p, 70.0), 70.0)
	return {"pos": p * r.g.turn(r.g.first_side), "sec": z}

func drop_landed() -> bool:
	return false

# ------------------------------------------------------------ when a quarter and the map are over
func decided() -> int:
	for tm in 2:
		if int(r.score[tm]) >= GOAL and int(r.score[tm]) > int(r.score[1 - tm]):
			return tm
	if overtime and int(r.score[0]) != int(r.score[1]):
		return 0 if int(r.score[0]) > int(r.score[1]) else 1
	return -1

func last_quarter() -> bool:
	return r.round_n >= QUARTERS

func match_point() -> bool:
	var gap: int = absi(int(r.score[0]) - int(r.score[1]))
	return overtime or maxi(int(r.score[0]), int(r.score[1])) >= GOAL - 10 or (last_quarter() and r.phase_t >= QUARTER - 20.0 and gap <= 15)

func far_behind(tm: int) -> bool:
	return int(r.score[1 - tm]) - int(r.score[tm]) >= 40

func ahead() -> int:
	return -1 if int(r.score[0]) == int(r.score[1]) else (0 if int(r.score[0]) > int(r.score[1]) else 1)

func critical(_tm: int) -> bool:
	return false

func brief(tm: int) -> Dictionary:
	if r.phase != "live":
		return {}
	var home: Vector2 = r.g.home_pos(tm)
	var p: Vector2 = pos()
	if moves_in() >= 0.0 and moves_in() < LEAVE:
		p = zone_pos(next_id())
	var urgent: bool = who == 1 - tm or overtime or (last_quarter() and r.phase_t >= QUARTER - 15.0 and ahead() == 1 - tm)
	# too weak: wait on the way there, half the distance, never further than a short walk
	var wait: Vector2 = p + (home - p).limit_length(620.0 * Tune.field)
	# out of a wall or the pool in front of the middle: worked out as if for the left side, or both would step aside to the same edge
	var k: float = r.g.turn(tm)
	wait = r.g.terrain.push_out(wait * k, 40.0) * k
	return {"pos": p, "open": true, "urgency": 1.0 if urgent and overtime else 0.5, "respawn": true, "stage": r.g.terrain.push_out(wait, 40.0)}

# ------------------------------------------------------------ words
func order_words() -> Array:
	return ["占据点", "占据点！"]

func win_reason() -> String:
	return "得分"

func unit_word() -> String:
	return "节"

func hud_line(na: String, nb: String, _air: bool) -> String:
	if overtime:
		return "加时：把对手赶出圈，独占据点得 1 分就赢" if rule == "any" else "加时：下一个得分的一方直接获胜"
	if warned():
		return "%d 秒后换到「%s」据点" % [int(ceil(moves_in())), zone_name(next_id())]
	var t := "「%s」据点 " % zone_name(zone_id())
	if rule == "any":
		match who:
			0, 1: return t + "只有 %s 在圈里，每秒得 1 分" % (na if who == 0 else nb)
			2: return t + "双方都在圈里，各自每秒得 1 分"
		return t + "没有人，站进去就能得分"
	match who:
		0, 1: return t + "%d 比 %d，%s 每秒得 1 分" % [inside_n[0], inside_n[1], na if who == 0 else nb]
		2: return t + "%d 比 %d，人数一样，都不得分" % [inside_n[0], inside_n[1]]
	return t + "没有人，站进去就能得分"

func start_line() -> String:
	return "亮起的据点里有自己人，每秒得 1 分" if rule == "any" else "站进亮起的据点，圈里人多的一方每秒得 1 分"

func short_line() -> String:
	return "三小节比总分，先到 %d 分直接获胜" % GOAL

func intro() -> String:
	return "移动据点分三小节，每节 %d 秒。%s。\n每 %d 秒换一个据点，提前 %d 秒预告。按 Tab 看完整规则。" % [int(QUARTER), start_line(), int(MOVE), int(WARN)]

func menu_line() -> String:
	return "三小节，每节 %d 秒，节间购买装备 · 亮起的据点里有自己人就每秒得 1 分 · 先到 %d 分直接获胜" % [int(QUARTER), GOAL]

func rule_line() -> String:
	return ("亮起的据点里有自己人就每秒得 1 分，双方各算各的，站几个人都一样，所以留一个人占圈，其他人守住路口" if rule == "any" else "亮起的据点里，人多的一方每秒得 1 分，人数一样都不得分") + "；每 %d 秒换一个据点，提前 %d 秒预告；倒下 %d 秒后在出生点免费复活；爆炸打不到墙后面的人；水池挡路，不挡子弹；大招能打碎带裂纹的墙；三节打完平分就加时，独占据点先得 1 分的一方获胜" % [
		int(MOVE), int(WARN), int(RESPAWN)]

func say_open() -> String:
	return "开打！第一个据点已经亮了。"

func say_close(team: String, _pct: int) -> String:
	return "%s 离 %d 分不远了！" % [team, GOAL]
