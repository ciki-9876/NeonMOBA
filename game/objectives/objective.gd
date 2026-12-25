extends RefCounted
## The win condition of a round map ("mechanic" in game/maps.gd), owned by game/rounds.gd as `rounds.obj`.
## rounds.gd keeps what every map shares (buy / live / post phases, revives, the energy orb, payouts, wipe = win);
## an objective is the thing the teams fight over: where it is, who is ahead, when it decides the round, and the
## words the HUD, the commentary and the scoreboard use for it. The AI only sees brief() and the queries below, so a
## new mechanic normally needs no AI change:
##   1. a script here that extends this one, 2. a line in MECHANICS (rounds.gd), 3. a map with "mechanic": "<id>",
##   4. its look in view/view3d.gd and view/presenter.gd (they switch on obj.id).
## Rules: deterministic (random only from r.g.rng), no nodes; the same for both sides turned by 180° (sim/test_sides.gd).

var r                       # game/rounds.gd
var id := ""

func setup(rounds) -> void:
	r = rounds

func round_start() -> void:
	pass

## live phase only, once per step
func update(_d: float) -> void:
	pass

# ------------------------------------------------------------ state
## where the fight is about (it may move)
func pos() -> Vector2:
	return Vector2.ZERO

## a hero this close to pos() takes part
func radius() -> float:
	return 230.0

func unlock_time() -> float:
	return 5.0

func is_open() -> bool:
	return not r.practice and r.phase == "live" and r.phase_t >= unlock_time()

func inside(h) -> bool:
	return not h.dead and h.position.distance_to(pos()) <= radius()

## 0..1: how far team tm is on its way to winning the round through the objective
func progress(_tm: int) -> float:
	return 0.0

## seconds until tm wins through the objective if nobody stops it from now on
func eta(_tm: int) -> float:
	return 1e9

## team that has won the round through the objective, -1 = nobody yet
func winner() -> int:
	return -1

## who is ahead when the time is up, -1 = level (rounds.gd then compares heroes and health)
func ahead() -> int:
	if progress(0) == progress(1):
		return -1
	return 0 if progress(0) > progress(1) else 1

## where the outnumbered side's energy orb appears: this far from here towards its home
func orb_from() -> Vector2:
	return pos()

## GM 测试台: put team tm at k (0..1) of the way, the other side at nothing; tm = -1: back to the start
func gm_set(_tm: int, _k: float) -> void:
	pass

# ------------------------------------------------------------ the team AI's view
## {} outside the live phase, else {"pos", "open", "urgency": 0..1 (1 = contest it now), "stage": where to wait before it opens}
func brief(tm: int) -> Dictionary:
	if r.phase != "live":
		return {}
	var p := pos()
	var home: Vector2 = r.g.home_pos(tm)
	var urgency := 0.0
	if is_open():
		urgency = 0.5
		if progress(1 - tm) >= 0.35 or (r.time_left() < 20.0 and progress(tm) <= progress(1 - tm)) or r.phase_t >= r.OVERTIME_AT:
			urgency = 1.0
	return {"pos": p, "open": is_open(), "urgency": urgency, "stage": p + (home - p).normalized() * (radius() + 140.0)}

## the objective is about to decide the round for one side
func critical(tm: int) -> bool:
	return progress(1 - tm) >= 0.6 or progress(tm) >= 0.75

# ------------------------------------------------------------ words
## the captain's order "go to the objective" (game/orders.gd "core"): its name on the order bar and what he shouts
func order_words() -> Array:
	return ["守核心", "守核心！"]

func win_reason() -> String:
	return "目标"

## one line under the clock; na / nb = team names, air = a broadcast match (shows the numbers)
func hud_line(_na: String, _nb: String, _air: bool) -> String:
	return ""

## the toast at the start of a map
func start_line() -> String:
	return ""

## how a round is won, in a few words (free battle)
func short_line() -> String:
	return ""

## the rule on the scoreboard (Tab)
func rule_line() -> String:
	return ""

func say_open() -> String:
	return ""

func say_close(_team: String, _pct: int) -> String:
	return ""
