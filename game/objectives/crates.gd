extends "res://game/objectives/long.gd"
## 空投大乱斗 (docs/design/空投大乱斗_设计案.md): a knock-out is a point, GOAL of them win at once. Supply crates come down all the time, WAVES per
## quarter: two small ones, above and below, then a big one in the middle, and so on. Whoever stands at one for HOLD s without an
## opponent there opens it and gets the next steps of his equipment; the side that trails finds more in it. A side CROWN_LEAD ahead
## gets a crown on its best fighter: knocking him out is worth two. The one long map where the fallen are back after 4 s, not 6.

const WAVES := [[12.0, "pair"], [30.0, "big"], [48.0, "pair"], [66.0, "big"], [80.0, "pair"]]      # seconds into the quarter they land at
const WARN := 8.0                 # announced this long before
const HOLD := 1.5
const DROP_R := 110.0
const VALUE := {"small": 800.0, "big": 1600.0}      # gold
const BEHIND := 1.4               # times this for a side DROP_GAP or more behind,
const AHEAD := 0.7                # and this for one as far ahead
const DROP_GAP := 4
const CROWN_LEAD := 4
const CROWN_KEEP := 2             # the crown stays until the lead is down to this

var crates: Array = []            # {"id", "spot": 0 above 1 middle 2 below, "pos", "big", "t": since it was announced, "hold": [0, 0], "by": -1 nobody, 2 both}
var spots: Array = [Vector2(0, -792), Vector2.ZERO, Vector2(0, 792)]
var _w := 0                       # the next one of WAVES
var _id := 0
var _keep := {}

func _init() -> void:
	super()
	id = "crates"
	GOAL = 25
	respawn = 4.0

func setup(rounds) -> void:
	super(rounds)
	var up: Vector2 = r.g.map_def()["drops"][0]
	spots = [up, r.g.map_def()["drops"][1], -up]      # both land at once or neither: nothing here depends on the side

func round_start() -> void:
	super()
	crates = []
	_w = 0

func radius() -> float:
	return DROP_R

func pos() -> Vector2:
	return Vector2.ZERO

func landed(c: Dictionary) -> bool:
	return float(c["t"]) >= WARN

## seconds until the next ones land and what they are; {} when this quarter has no more
func next_wave() -> Dictionary:
	if r.phase != "live" or overtime or _w >= WAVES.size():
		return {}
	return {"in": float(WAVES[_w][0]) - r.phase_t, "kind": WAVES[_w][1]}

# ------------------------------------------------------------ rules
func on_kill(v, k) -> void:
	super(v, k)
	var tm: int = 1 - int(v.team)
	var pts: int = 2 if v == crown else 1
	r.score[tm] += pts
	r.g.announce_brawl("crown_down" if pts == 2 else "point", tm, v)
	_update_crown()
	if k != null:
		k.stat_add("points", pts)

func _update_crown() -> void:
	var lead: int = int(r.score[0]) - int(r.score[1])
	var tm: int = 0 if lead > 0 else 1
	var old = crown
	if crown != null and (crown.team != tm or absi(lead) <= CROWN_KEEP):
		crown = null
	if crown == null and absi(lead) >= CROWN_LEAD:
		for h in r.g.heroes:          # the best fighter of that side; who wears it keeps it when another one draws level
			if h.team == tm and (crown == null or h.kills > crown.kills):
				crown = h
	if crown != old and crown != null:
		r.g.announce_brawl("crown", tm, crown)

func update(d: float) -> void:
	home_step(d)
	if not overtime and _w < WAVES.size() and r.phase_t >= float(WAVES[_w][0]) - WARN:
		_announce_wave(str(WAVES[_w][1]))
		_w += 1
	for c in crates.duplicate():
		c["t"] = float(c["t"]) + d
		if not landed(c):
			continue
		var n := [near(0, c["pos"], DROP_R), near(1, c["pos"], DROP_R)]
		c["by"] = 2 if n[0] > 0 and n[1] > 0 else (0 if n[0] > 0 else (1 if n[1] > 0 else -1))
		for tm in 2:
			if n[tm] == 0:
				c["hold"][tm] = 0.0
			elif n[1 - tm] == 0:
				c["hold"][tm] = float(c["hold"][tm]) + d
				if float(c["hold"][tm]) >= HOLD:
					_open(c, tm)
					break
	for h in r.g.heroes:
		if not h.dead and crates.any(func(c): return landed(c) and h.position.distance_to(c["pos"]) <= DROP_R):
			h.stat_add("core_time", d)

## where one still lies, no other lands
func _announce_wave(kind: String) -> void:
	var came := false
	for i in ([1] if kind == "big" else [0, 2]):
		if crates.any(func(c): return int(c["spot"]) == i):
			continue
		came = true
		_id += 1
		crates.append({"id": _id, "spot": i, "pos": spots[i], "big": kind == "big", "t": 0.0, "hold": [0.0, 0.0], "by": -1})
	if came:
		r.g.announce_crates("drop", -1, null, spots[1], kind)

func value(tm: int, big: bool) -> float:
	var lead: int = int(r.score[tm]) - int(r.score[1 - tm])
	return float(VALUE["big" if big else "small"]) * (BEHIND if lead <= -DROP_GAP else (AHEAD if lead >= DROP_GAP else 1.0))

func _open(c: Dictionary, tm: int) -> void:
	var who = null
	for h in r.g.heroes:
		if h.team == tm and not h.dead and (who == null or h.position.distance_to(c["pos"]) < who.position.distance_to(c["pos"])):
			who = h
	crates.erase(c)
	who.stat_add("drops")
	r.g.announce_crates("opened", tm, who, c["pos"], r.g.gift(who, value(tm, bool(c["big"]))))

func progress(tm: int) -> float:
	return clampf(float(r.score[tm]) / float(GOAL), 0.0, 1.0)

func gm_set(tm: int, k: float) -> void:
	r.score = [0, 0]
	if tm >= 0:
		r.score[tm] = int(k * GOAL)
	_update_crown()

func gm_score() -> void:
	_update_crown()

func gm_scores() -> Array:
	return [[0, 0], [12, 12], [8, 15], [15, 8]]

## the GM panel: the next wave now
func gm_wave() -> void:
	if _w < WAVES.size():
		r.phase_t = maxf(r.phase_t, float(WAVES[_w][0]) - WARN)

func match_point() -> bool:
	var gap: int = absi(int(r.score[0]) - int(r.score[1]))
	return overtime or maxi(int(r.score[0]), int(r.score[1])) >= GOAL - 2 or (last_quarter() and r.phase_t >= QUARTER - 20.0 and gap <= 3)

func far_behind(tm: int) -> bool:
	return int(r.score[1 - tm]) - int(r.score[tm]) >= 6

# ------------------------------------------------------------ the AI
## "open": one man per crate, or per place where the next ones will land. "side": the others stand off it, towards where the opponents
## come from: with two crates at the one where we are fewer, with one crate above and below it
func post(brain, h) -> Dictionary:
	return _posts(brain, h.team).get(h.uid, {})

## the spots with a crate, or where the next ones land; the upper one first, as side tm sees the map
func _goals(tm: int) -> Array:
	var k: float = r.g.turn(tm)
	var out: Array = crates.map(func(c): return int(c["spot"]))
	if out.is_empty():
		var nx: Dictionary = next_wave()
		out = [1] if nx.is_empty() or nx["kind"] == "big" else [0, 2]
	out.sort_custom(func(a, b): return spots[a].y * k < spots[b].y * k)
	return out

func _posts(brain, tm: int) -> Dictionary:
	var out := {}
	var keep: Dictionary = _keep.get(tm, {})
	var now := {}
	var free: Array = up(tm)
	var k: float = r.g.turn(tm)
	var goals: Array = _goals(tm)
	for i in goals:
		if free.is_empty():
			break
		var h = closest(free, spots[i], int(keep.get(i, -1)))
		now[i] = h.uid
		free.erase(h)
		out[h.uid] = {"job": "open", "at": spots[i], "centre": spots[i], "inner": DROP_R + 60.0, "zone": 620.0}
	for h in free:
		var g: Vector2 = spots[goals[0]]
		if goals.size() == 1:
			var s: float = 1.0 if h.uid % 2 == 0 else -1.0
			var at: Vector2 = brain._off_walls(g + Vector2(120.0, 420.0 * s) * k)
			out[h.uid] = {"job": "side", "at": at, "centre": at, "inner": 220.0, "zone": 600.0}
			continue
		var need := []
		for i in goals:
			need.append(near(1 - tm, spots[i], 700.0) - near(tm, spots[i], 700.0) + (1 if h.position.distance_to(spots[i]) <= 700.0 else 0))
		var best := 0
		for j in range(1, goals.size()):
			if need[j] > need[best]:
				best = j
		g = brain._off_walls(spots[goals[best]] + Vector2(260.0, 0.0) * k)
		out[h.uid] = {"job": "side", "at": g, "centre": g, "inner": 220.0, "zone": 600.0}
	_keep[tm] = now
	return out

func brief(tm: int) -> Dictionary:
	if r.phase != "live":
		return {}
	var late: bool = overtime or (last_quarter() and r.phase_t >= QUARTER - 15.0 and ahead() == 1 - tm)
	# where most of us are; as many above as below = above, seen from our side
	var p := Vector2.ZERO
	var most := -1
	for i in _goals(tm):
		var n: int = near(tm, spots[i], 700.0)
		if n > most:
			most = n
			p = spots[i]
	return {"pos": p, "open": true, "urgency": 1.0 if late else 0.5, "respawn": true, "stage": (r.g.home_pos(tm) as Vector2) * 0.5}

# ------------------------------------------------------------ words
func order_words() -> Array:
	return ["抢空投", "抢空投！"]

func overtime_words() -> String:
	return "加时！下一次击倒决胜"

func hud_line(na: String, nb: String, air: bool) -> String:
	if overtime:
		return "加时：先击倒对手的一方获胜"
	var fall := 99.0
	var big := false
	for c in crates:
		if not landed(c) and WARN - float(c["t"]) < fall:
			fall = WARN - float(c["t"])
			big = c["big"]
	if fall < 99.0:
		return ("%d 秒后中间落下大空投" if big else "%d 秒后上下各落一个空投") % int(ceil(fall))
	if crown != null:
		return "%s 戴着王冠，击倒他得 2 分" % ("%s的 %s" % [na if crown.team == 0 else nb, crown.display_name()] if air else ("你" if crown.is_player and not r.g.autopilot else crown.display_name()))
	if not crates.is_empty():
		return "空投已落地，在旁边站 %s 秒就能打开" % String.num(HOLD, 1)
	return "击倒对手得 1 分"

func start_line() -> String:
	return "击倒对手得 1 分，抢空投换更好的装备"

func short_line() -> String:
	return "三小节比总分，先到 %d 分直接获胜" % GOAL

func intro() -> String:
	return "空投大乱斗分三小节，每节 %d 秒。%s。\n按 Tab 看完整规则。" % [int(QUARTER), start_line()]

func menu_line() -> String:
	return "三小节，每节 %d 秒，节间购买装备 · 击倒得 1 分，倒下 %d 秒后复活 · 空投里有装备 · 先到 %d 分直接获胜" % [int(QUARTER), int(respawn), GOAL]

func rule_line() -> String:
	return "击倒对手得 1 分，倒下 %d 秒后在出生点复活；每节落 %d 次空投，提前 %d 秒预告：上下各一个小的，和中间一个大的，轮流来；在箱子旁边站 %s 秒打开，对手也在就打不开；落后 %d 分以上，开出的东西更好；领先 %d 分时，领先方击倒最多的人戴上王冠，击倒他得 2 分；三节打完平分就加时，下一次击倒决胜" % [
		int(respawn), WAVES.size(), int(WARN), String.num(HOLD, 1), DROP_GAP, CROWN_LEAD]

func say_open() -> String:
	return "开打！盯紧天上的箱子。"

func say_close(team: String, _pct: int) -> String:
	return "%s 离 %d 分不远了！" % [team, GOAL]
