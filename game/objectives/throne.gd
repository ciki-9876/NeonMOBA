extends "res://game/objectives/objective.gd"
## 乱战: three quarters of QUARTER s, the points of all three count. A knock-out is a point; the fallen come back at home
## after RESPAWN s, as often as it takes. Whoever stands around the throne in the middle earns gold. A side that is
## CROWN_LEAD ahead gets a crown on its best fighter: knocking him out is worth two. Once per quarter a supply crate
## lands in the upper or lower lane; the further behind a side is, the better what it finds inside. First to GOAL wins at
## once; level after three quarters = overtime, the next point wins.
## rounds.gd asks `scored` and leaves wipes, revives, the energy orb and the last stand out of such a map.

const R := 230.0
const BODY := 46.0                # the throne itself is solid for whoever walks
const QUARTERS := 3
const QUARTER := 70.0
const OT_MAX := 60.0              # overtime nobody can finish: health decides (never seen with two sides that fight)
const GOAL := 30
const RESPAWN := 6.0
const SAFE := 1.5                 # seconds of invulnerability after coming back
const FOUNTAIN := 0.20            # share of health and mana per second at home
const CROWN_LEAD := 4
const CROWN_KEEP := 2             # the crown stays until the lead is down to this
const DROP_WARN := 30.0           # seconds into a quarter
const DROP_FALL := 6.0
const DROP_R := 110.0
const DROP_HOLD := 1.0            # seconds one side has to stand there alone
const DROP_VALUE := [1500.0, 1000.0, 700.0]   # behind by DROP_GAP or more / close / ahead by DROP_GAP or more
const DROP_GAP := 3
## what sim/pv_brawl.gd --set can sweep
static var TUNE := {"gold": 12.0, "crown": 1.0, "drop": 1.0}

var overtime := false
var crown = null                  # the hero who wears it
var drop := {}                    # {"pos", "t": seconds since it was announced, "hold": [0, 0], "by": side standing there, -1 nobody, 2 both}
var _dropped := false
var _beat := 0.0
var q_from := [0, 0]              # the points when this quarter began

func _init() -> void:
	id = "throne"
	scored = true

func round_start() -> void:
	drop = {}
	_dropped = false
	overtime = false
	q_from = r.score.duplicate()

func radius() -> float:
	return R * Tune.field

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
func on_kill(v, k) -> void:
	var tm: int = 1 - int(v.team)
	var pts: int = 2 if v == crown else 1
	r.score[tm] += pts
	r.g.announce_brawl("crown_down" if pts == 2 else "point", tm, v)
	v.revive_t = RESPAWN
	v.respawn_t = RESPAWN
	_update_crown()
	if k != null:
		k.stat_add("points", pts)

func _update_crown() -> void:
	if float(TUNE["crown"]) <= 0.0:
		return
	var lead: int = int(r.score[0]) - int(r.score[1])
	var tm: int = 0 if lead > 0 else 1
	var old = crown
	if crown != null and (crown.team != tm or absi(lead) <= CROWN_KEEP):
		crown = null
	if crown == null and absi(lead) < CROWN_LEAD:
		return
	for h in r.g.heroes:              # the best fighter of that side; the one who wears it keeps it when level
		if h.team == tm and (crown == null or h.kills > crown.kills):
			crown = h
	if crown != old and crown != null:
		r.g.announce_brawl("crown", tm, crown)

func update(d: float) -> void:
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
			h.gold += float(TUNE["gold"]) * d
			h.stat_add("core_time", d)
			h.stat_add("throne_gold", float(TUNE["gold"]) * d)
	solid(BODY)
	_beat += d
	if _beat >= 1.0:
		_beat -= 1.0
		for h in r.g.heroes:
			if inside(h):
				r.g.throne_tick(h, float(TUNE["gold"]))
	_update_drop(d)

func _update_drop(d: float) -> void:
	if not _dropped and r.phase_t >= DROP_WARN and float(TUNE["drop"]) > 0.0:
		_dropped = true
		var spots: Array = r.g.map_def().get("drops", [Vector2(0, -640)])
		var p: Vector2 = spots[r.g.rng.randi() % spots.size()]
		# up or down; the match turned by 180° has to see the same thing
		p *= (1.0 if r.g.rng.randf() < 0.5 else -1.0) * r.g.turn(r.g.first_side)
		drop = {"pos": p, "t": 0.0, "hold": [0.0, 0.0], "by": -1}
		r.g.announce_brawl("drop", -1, null, p)
	if drop.is_empty():
		return
	drop["t"] = float(drop["t"]) + d
	if not drop_landed():
		return
	var n := [0, 0]
	for h in r.g.heroes:
		if not h.dead and h.position.distance_to(drop["pos"]) <= DROP_R:
			n[h.team] += 1
	drop["by"] = 2 if n[0] > 0 and n[1] > 0 else (0 if n[0] > 0 else (1 if n[1] > 0 else -1))
	for tm in 2:
		if n[tm] > 0 and n[1 - tm] == 0:
			drop["hold"][tm] = float(drop["hold"][tm]) + d
			if float(drop["hold"][tm]) >= DROP_HOLD:
				_open_drop(tm)
				return
		elif n[tm] == 0:
			drop["hold"][tm] = 0.0

func drop_landed() -> bool:
	return not drop.is_empty() and float(drop["t"]) >= DROP_FALL

func drop_value(tm: int) -> float:
	var lead: int = int(r.score[tm]) - int(r.score[1 - tm])
	return float(DROP_VALUE[0] if lead <= -DROP_GAP else (DROP_VALUE[2] if lead >= DROP_GAP else DROP_VALUE[1]))

func _open_drop(tm: int) -> void:
	var who = null
	for h in r.g.heroes:
		if h.team == tm and not h.dead and (who == null or h.position.distance_to(drop["pos"]) < who.position.distance_to(drop["pos"])):
			who = h
	var p: Vector2 = drop["pos"]
	drop = {}
	who.stat_add("drops")
	var got: String = r.g.gift(who, drop_value(tm))
	r.g.announce_brawl("opened", tm, who, p, got)

# ------------------------------------------------------------ when a quarter and the map are over
## -1 = still going on, otherwise the side that has won the map at once
func decided() -> int:
	for tm in 2:
		if int(r.score[tm]) >= GOAL and int(r.score[tm]) > int(r.score[1 - tm]):
			return tm
	if overtime and int(r.score[0]) != int(r.score[1]):
		return 0 if int(r.score[0]) > int(r.score[1]) else 1
	return -1

func last_quarter() -> bool:
	return r.round_n >= QUARTERS

## the pressure of a match point: overtime, or a point or two decides and time runs out
func match_point() -> bool:
	var gap: int = absi(int(r.score[0]) - int(r.score[1]))
	return overtime or maxi(int(r.score[0]), int(r.score[1])) >= GOAL - 2 or (last_quarter() and r.phase_t >= QUARTER - 20.0 and gap <= 3)

func far_behind(tm: int) -> bool:
	return int(r.score[1 - tm]) - int(r.score[tm]) >= 6

func ahead() -> int:
	return -1 if int(r.score[0]) == int(r.score[1]) else (0 if int(r.score[0]) > int(r.score[1]) else 1)

func critical(_tm: int) -> bool:
	return false

func brief(tm: int) -> Dictionary:
	var b: Dictionary = super(tm)
	if b.is_empty():
		return b
	b["respawn"] = true
	b["open"] = true
	b["urgency"] = 1.0 if last_quarter() and r.phase_t >= QUARTER - 15.0 and ahead() == 1 - tm else 0.5
	b["stage"] = (r.g.home_pos(tm) as Vector2) * 0.47
	return b

# ------------------------------------------------------------ words
func order_words() -> Array:
	return ["占王座", "占王座！"]

func win_reason() -> String:
	return "得分"

func unit_word() -> String:
	return "节"

func hud_line(na: String, nb: String, air: bool) -> String:
	if overtime:
		return "加时：下一个得分的一方直接获胜"
	var t := ""
	if not drop.is_empty():
		t = "空投 %d 秒后落地" % int(ceil(DROP_FALL - float(drop["t"]))) if not drop_landed() else "空投已落地，站上去就能打开"
	elif crown != null:
		t = "%s 头上有王冠，击倒他得 2 分" % ("%s的 %s" % [na if crown.team == 0 else nb, crown.display_name()] if air else ("你" if crown.is_player and not r.g.autopilot else crown.display_name()))
	else:
		t = "击倒得 1 分 · 站在王座旁每秒 +%d 金" % int(TUNE["gold"])
	return t

func start_line() -> String:
	return "击倒对手得分，三小节总分高的一方获胜"

func short_line() -> String:
	return "三小节比总分，先到 %d 分直接获胜" % GOAL

func intro() -> String:
	return "乱战分三小节，每节 %d 秒。%s。\n按 Tab 看完整规则。" % [int(QUARTER), start_line()]

func menu_line() -> String:
	return "三小节，每节 %d 秒，节间购买装备 · 击倒得 1 分，倒下 %d 秒后自动复活 · 三节总分高的赢，先到 %d 分直接获胜" % [int(QUARTER), int(RESPAWN), GOAL]

func rule_line() -> String:
	return "击倒对手得 1 分，倒下 %d 秒后在出生点复活；站在王座旁每秒 +%d 金；领先 %d 分时，领先方击倒最多的人戴上王冠，击倒他得 2 分；每节第 %d 秒空投落下，落后的一方开出的东西更好；三节打完平分就加时，下一分决胜" % [
		int(RESPAWN), int(TUNE["gold"]), CROWN_LEAD, int(DROP_WARN + DROP_FALL)]

func say_open() -> String:
	return "开打！王座旁边每一秒都是钱。"

func say_close(team: String, _pct: int) -> String:
	return "%s 离 %d 分不远了！" % [team, GOAL]
