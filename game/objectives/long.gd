extends "res://game/objectives/objective.gd"
## What every long map shares (docs/design/四种玩法设计案.md 二): one game = one map of three quarters of QUARTER s with a shop in between, the
## fallen come back at home after RESPAWN s, the fountain heals. zone.gd, rails.gd, charge.gd, towers.gd extend this one.
## r.score is what decides the map; the names rounds.gd, the HUD and the AI ask obj.scored maps for are the ones of throne.gd.

const QUARTERS := 3
const QUARTER := 90.0
const OT_MAX := 60.0
const RESPAWN := 6.0
const SAFE := 1.5
const FOUNTAIN := 0.20

var GOAL := 0                     # this many points win at once
var overtime := false
var crown = null                  # nobody wears one here
var drop := {}                    # and nothing falls from the sky
var q_from := [0, 0]              # the score when the quarter began
var _pack_seen := {}              # spot -> number of the pack that last lay there

func _init() -> void:
	scored = true
	buy_time = 12.0               # with the 3 s of the result: 15 s between two quarters
	pay = 5000.0
	pay_help = 0.0

func round_start() -> void:
	overtime = false
	q_from = r.score.duplicate()

func unlock_time() -> float:
	return 0.0

func live_max() -> float:
	return QUARTER

func quarter_points(tm: int) -> int:
	return int(r.score[tm]) - int(q_from[tm])

func on_kill(v, _k) -> void:
	v.revive_t = RESPAWN
	v.respawn_t = RESPAWN

## the fallen come back, whoever stands at home is healed
func home_step(d: float) -> void:
	for h in r.g.heroes:
		if h.dead:
			h.revive_t -= d
			h.respawn_t = maxf(0.0, h.revive_t)
			if h.revive_t <= 0.0:
				r.come_back(h)
				h.invuln = SAFE
		elif h.position.distance_to(r.g.home_pos(h.team)) <= r.SPAWN_R:
			h.hp = minf(h.max_hp, h.hp + h.max_hp * FOUNTAIN * d)
			h.mana = minf(h.mana_max, h.mana + h.mana_max * FOUNTAIN * d)

func drop_landed() -> bool:
	return false

func last_quarter() -> bool:
	return r.round_n >= QUARTERS

func decided() -> int:
	for tm in 2:
		if int(r.score[tm]) >= GOAL and int(r.score[tm]) > int(r.score[1 - tm]):
			return tm
	if overtime and int(r.score[0]) != int(r.score[1]):
		return 0 if int(r.score[0]) > int(r.score[1]) else 1
	return -1

func ahead() -> int:
	return -1 if int(r.score[0]) == int(r.score[1]) else (0 if int(r.score[0]) > int(r.score[1]) else 1)

func critical(_tm: int) -> bool:
	return false

func progress(tm: int) -> float:
	return clampf(float(r.score[tm]) / float(maxi(1, GOAL)), 0.0, 1.0)

func order_words() -> Array:
	return ["去目标", "去目标！"]

func unit_word() -> String:
	return "节"

func win_reason() -> String:
	return "得分"

## a way of points with its corners rounded, from `cut` before a corner to `cut` after it (tools/hero3d/floor_long.py paints the same)
static func bend(raw: Array, cut: float, steps := 8) -> Array:
	var out := [raw[0]]
	for i in range(1, raw.size() - 1):
		var c: Vector2 = raw[i]
		var a: Vector2 = c + ((raw[i - 1] as Vector2) - c).limit_length(cut)
		var b: Vector2 = c + ((raw[i + 1] as Vector2) - c).limit_length(cut)
		for k in steps + 1:
			var u: float = float(k) / steps
			out.append(a.lerp(c, u).lerp(c.lerp(b, u), u))
	out.append(raw[-1])
	return out

# ------------------------------------------------------------ 场地道具
## where the next pack goes: one of the map's "packs" (point pairs, the second turned by 180°), the half whose turn it is, the spot
## that has waited longest
func pack_spot() -> Dictionary:
	var spots: Array = r.g.map_def().get("packs", [])
	var best := []
	var old := 1 << 30
	for i in spots.size():
		if i % 2 != r.pack_n % 2:
			continue
		var taken := false
		for p in r.packs:
			taken = taken or int(p["sec"]) == i
		var n: int = int(_pack_seen.get(i, -1))
		if taken or n > old:
			continue
		if n < old:
			old = n
			best = []
		best.append(i)
	if best.is_empty():
		return {}
	var i: int = best[r.g.rng.randi() % best.size()]
	_pack_seen[i] = r.pack_n
	return {"pos": (spots[i] as Vector2) * r.g.turn(r.g.first_side), "sec": i}

# ------------------------------------------------------------ the AI: who does what, simple on purpose (D70 comes later)
## what hero h of the team of `brain` (team_ai.gd) does now: {"job", "at": where he stands,
##   "centre", "inner", "zone": the fight belongs around this point (hero_ai.gd _hold_area)} or {"job", "go": just walk there, shooting}
func post(_brain, _h) -> Dictionary:
	return {}

func up(tm: int) -> Array:
	return r.g.heroes.filter(func(h): return h.team == tm and not h.dead)

## the one of `list` closest to p; keep = uid of the one who has the job: he keeps it unless somebody is clearly closer
func closest(list: Array, p: Vector2, keep := -1):
	var best = null
	var bd := 1e9
	for h in list:
		var dd: float = h.position.distance_to(p) - (160.0 if h.uid == keep else 0.0)
		if h.ai != null and h.ai.retreating:
			dd += 100000.0
		if dd < bd:
			bd = dd
			best = h
	return best

func near(tm: int, p: Vector2, rad: float) -> int:
	var n := 0
	for h in r.g.heroes:
		if h.team == tm and not h.dead and h.position.distance_to(p) <= rad:
			n += 1
	return n
