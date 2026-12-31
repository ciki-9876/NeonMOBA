extends RefCounted
const TokW := preload("res://ui/kit/tok_world.gd")
## Round-based 3V3 rules (stage 1 core mode). Owned by game/match.gd while mode == C.M.ROUNDS.
##
## A map is won by the first team to win ROUNDS_TO_WIN rounds. Every round:
##   buy   (BUY_TIME s)  heroes are held inside their spawn, the shop is open, everyone is reset
##   live  (<= LIVE_MAX) the teams fight over the map's objective (game/objectives/, `obj`): winning it or wiping
##                       the enemy wins the round. From OVERTIME_AT it goes faster; at LIVE_MAX the side ahead wins.
##   post  (POST_TIME s) result banner, payouts, then the next round
## 买活 (2026-11-26, for gold since 2026-12-29): a hero killed in the live phase may pay revive_cost(), and after REVIVE_TIME come back at its
## spawn with full hp / mana (cooldowns keep running, they are not refreshed). Each team has REVIVES_PER_MAP
## revives for the whole map; reviving is a choice (the player presses R, the AI decides in ai_wants_revive).
## A team with no hero standing (everyone dead or counting down) loses the round. New rounds revive for free.
## Comeback rules (D47, 2026-12-21): the core opens at 5 s, so the teams meet early; ultimates keep their cooldown between
## rounds (the side two rounds behind gets them back at once); a side that loses a hero rallies (heal, basic skills sooner)
## and the outnumbered heroes hit harder and take less; and an energy orb appears (one when a side is one down, one more at two down) on the outnumbered side of
## the core — picking it up brings a fallen teammate back on the spot, the leading side can take it away (orb below).
## No levels, no creeps, no passive income: growth comes only from items.
## 乱战 (obj.scored) keeps the buy phase and the shop, but is played for points over three quarters: game/objectives/throne.gd.
## The map mechanic (占领核心, ...) is a replaceable object: game/objectives/objective.gd says how to add one.

const C = preload("res://game/consts.gd")
const Tune = preload("res://game/tuning.gd")
const MECHANICS := {"core": preload("res://game/objectives/core.gd"), "cart": preload("res://game/objectives/cart.gd"),
	"throne": preload("res://game/objectives/throne.gd"), "zone": preload("res://game/objectives/zone.gd"),
	"rails": preload("res://game/objectives/rails.gd"), "charge": preload("res://game/objectives/charge.gd"),
	"towers": preload("res://game/objectives/towers.gd"), "crates": preload("res://game/objectives/crates.gd")}

const ROUNDS_TO_WIN := 4
## rounds needed to win this map; the tutorial matches (docs/design/新手流程设计.md) lower it, set by match.gd from setup["to_win"]
var to_win: int = ROUNDS_TO_WIN
## training-dummy practice (新手剧情第 1 幕): no buy phase, no core, no time limit; the tutorial ends the match itself
var practice := false
var foe_hp := 1.0          # tutorial matches: the health multiplier of team 1 (the numbers of the players barely move a match, this does)
const BUY_TIME := 10.0
const FIRST_BUY_TIME := 10.0
const LIVE_MAX := 80.0
const OVERTIME_AT := 60.0
const POST_TIME := 3.0
static var SPAWN_R := 170.0      # heroes are held inside this radius during the buy phase
const HP_MULT := 0.55            # hero max hp multiplier in round mode (fight length knob). 2026-11-26: 0.8 -> 0.55 with the hit-rate pass and revives (TTK ~6.4 s -> ~5 s)
const START_GOLD := 3000.0
const WIN_PAY := 2000.0
const LOSS_PAY_BASE := 1500.0     # loss payout: 1500 / 2000 / 2500 / ... (+500 per consecutive loss)
const LOSS_PAY_STEP := 500.0

static func loss_pay(streak: int) -> float:
	return LOSS_PAY_BASE + LOSS_PAY_STEP * float(maxi(streak, 1) - 1)
const KILL_PAY := 150.0
const REVIVE_TIME := 3.0          # 2026-12-29: 10 -> 3, but it costs gold now (revive_cost)
const REVIVE_COST := 500.0        # the first one of a hero on this map; every further one REVIVE_MORE more
const REVIVE_MORE := 250.0
var revive_free := false          # the tutorial matches
const REVIVES_PER_MAP := 5
const ASSIST_PAY := 50.0
## --- comeback rules; TUNE is a static var so sim/pv_combat.gd --set can sweep it
static var TUNE := {"rally": 0.35, "rally_cd": 0.5, "last": 0.22, "orb": 1.0, "orb_hp": 0.6, "behind_pay": 400.0}
const ORB_WARN := 1.2            # seconds from the first loss until the orb can be picked up
const ORB_LIFE := 14.0
const ORB_DIST := 430.0          # from the objective towards the outnumbered side's home
const ORB_R := 75.0
var ready_now := false           # the player pressed 准备: the buy phase ends at once (every AI has already shopped)
var orb := {}                    # {"pos", "team": the side it appeared for, "t": age}; {} = none
var orb_lv := [0, 0]             # how many heroes down each side was when its last orb came: one orb at -1, one more at -2

## --- 场地道具 (2026-12-29, 占领核心 only): something to run for near the edge while the round goes on. Every PACK_EVERY s one
## appears, at most PACK_MAX lie there at once; both sides can take it. The ring is cut into PACK_SECTORS, the one that has waited
## longest is next, left and right in turn, so nobody's half gets more.
const PACK_FIRST := 8.0
const PACK_EVERY := 12.0
const PACK_MAX := 3
const PACK_WARN := 1.5                    # seconds from the mark on the ground until it can be taken
const PACK_R := 70.0
const PACK_SECTORS := 12
const PACK_KINDS := {
	"heal": {"name": "补血包", "text": "回复 30% 生命"},
	"mana": {"name": "补蓝瓶", "text": "回复 45% 法力"},
	"might": {"name": "强攻", "text": "伤害 +20%，8 秒"},
	"haste": {"name": "疾行", "text": "移速 +25%，8 秒"},
	"guard": {"name": "坚守", "text": "受到的伤害 -20%，8 秒"},
}
const PACK_BUFFS := ["might", "haste", "guard"]
var packs: Array = []                     # [{"pos", "kind", "t": age, "sec": sector}]
var pack_t := 0.0                         # until the next one
var pack_seen: Array = []                 # sector -> number of the pack that last lay there
var pack_n := 0

var g
var phase := "buy"
var phase_t := 0.0
var round_n := 0
var score := [0, 0]
var loss_streak := [0, 0]
var obj                          # game/objectives/objective.gd: what this map is about
var last_winner := -1
var last_reason := ""
var lanes := [-1, -1]               # staging lane each team picked this round (team AI)
var history: Array = []          # [{round, winner, reason, time}]
var revives_left := [REVIVES_PER_MAP, REVIVES_PER_MAP]

func setup(game, mechanic := "core") -> void:
	g = game
	obj = MECHANICS[mechanic if MECHANICS.has(mechanic) else "core"].new()
	obj.setup(self)

func time_left() -> float:
	if practice and phase == "live":
		return LIVE_MAX
	match phase:
		"buy": return buy_time() - phase_t
		"live": return obj.live_max() + (obj.OT_MAX if obj.scored and obj.overtime else 0.0) - phase_t
	return post_time() - phase_t

## the round that ends the map: the winners and losers of the map have their own scene (match.gd _end)
func post_time() -> float:
	return 1.2 if map_over() else POST_TIME

func buy_time() -> float:
	if practice:
		return 0.6
	if g.rewind != null and g.rewind.again:
		return g.rewind.BUY_TIME
	return FIRST_BUY_TIME if round_n == 1 else (BUY_TIME if obj == null else float(obj.buy_time))

func spawn_pos(tm: int, i: int) -> Vector2:
	if practice and tm == 1:           # the dummies stand in front of the player from the first second
		return g.home_pos(0) + Vector2(430.0, (i - 1) * 170.0)
	var home: Vector2 = g.home_pos(tm)
	return home + Vector2(0, (i - 1) * 70.0 * Tune.field) * g.turn(tm)

## called once when the map starts (after the heroes exist)
func start_map() -> void:
	SPAWN_R = 170.0 * Tune.field
	round_n = 0
	score = [0, 0]
	loss_streak = [0, 0]
	history = []
	revives_left = [REVIVES_PER_MAP, REVIVES_PER_MAP]
	for h in g.heroes:
		h.hp_mult = HP_MULT * (foe_hp if h.team == 1 else 1.0)
		h.gold = START_GOLD
		h.refund_tokens = 0
		h.fresh = {}
		h.revives_used = 0
	start_round()

var _kills_at_start := [0, 0]

func note_lane(tm: int, l: int) -> void:
	lanes[tm] = l

func start_round() -> void:
	round_n += 1
	_kills_at_start = g.team_kills.duplicate()
	lanes = [-1, -1]
	phase = "buy"
	phase_t = 0.0
	ready_now = false
	obj.round_start()
	orb = {}
	orb_lv = [0, 0]
	packs = []
	pack_t = PACK_FIRST
	var idx := [0, 0]
	g.bolts.clear()
	for h in g.heroes:
		var p := spawn_pos(h.team, idx[h.team])
		idx[h.team] += 1
		h.respawn(p)
		h.kit.round_reset()
		h.recalc()
		h.hp = h.max_hp
		h.mana = h.mana_max
		# ultimates carry their cooldown over; the side two rounds behind starts with everything ready
		var fresh: bool = round_n == 1 or obj.far_behind(h.team)
		for s in h.cds:
			if fresh or s != "r":
				h.cds[s] = 0.0
		h.face = (obj.pos() - p).angle()
		h.respawn_t = 0.0
		h.revive_t = -1.0
		h.revive_wait = false
		h.dmg_log = {}
		h.streak = 0
	for tm in g.brains:
		g.brains[tm].intent = "group"
	g.round_started.emit(round_n)

func update(d: float) -> void:
	phase_t += d
	match phase:
		"buy":
			for h in g.heroes:
				var home: Vector2 = g.home_pos(h.team)
				if h.position.distance_to(home) > SPAWN_R and not practice:
					h.position = home + (h.position - home).limit_length(SPAWN_R)
			if phase_t >= buy_time() or (ready_now and phase_t >= 2.0):
				phase = "live"
				phase_t = 0.0
				for h in g.heroes:
					h.refund_tokens = 0
					h.undo = []
					h.fresh = {}
				g.round_live.emit(round_n)
		"live":
			if obj.scored:
				_update_packs(d)
				obj.update(d)
				_check_quarter_end()
			else:
				_update_revives(d)
				_update_orb(d)
				_update_packs(d)
				obj.update(d)
				_check_round_end()
		"post":
			if g.rewind != null and g.rewind.asking:
				phase_t = minf(phase_t, post_time() - 0.5)       # waits for the answer
			if phase_t >= post_time():
				if map_over():
					g.winner = 0 if score[0] > score[1] else 1
					g._end(g.winner == 0)
				else:
					start_round()

func map_over() -> bool:
	if obj.scored:
		return obj.decided() >= 0 or (obj.last_quarter() and int(score[0]) != int(score[1]))
	return score[0] >= to_win or score[1] >= to_win

func _alive(tm: int) -> int:
	var n := 0
	for h in g.heroes:
		if h.team == tm and not h.dead:
			n += 1
	return n

func _check_round_end() -> void:
	if practice:
		return
	var a0 := _alive(0)
	var a1 := _alive(1)
	if a0 == 0 and a1 == 0:
		end_round(-1, "同归于尽")
	elif a1 == 0:
		end_round(0, "全歼")
	elif a0 == 0:
		end_round(1, "全歼")
	elif obj.winner() >= 0:
		end_round(obj.winner(), obj.win_reason())
	elif phase_t >= obj.live_max():
		var w: int = obj.ahead()
		end_round(w if w >= 0 else _stronger(), "时间到")

## who has more heroes standing, then more health; -1 = level
func _stronger() -> int:
	var a0 := _alive(0)
	var a1 := _alive(1)
	if a0 != a1:
		return 0 if a0 > a1 else 1
	var hp := [0.0, 0.0]
	for h in g.heroes:
		if not h.dead:
			hp[h.team] += h.hp / h.max_hp
	if hp[0] != hp[1]:
		return 0 if hp[0] > hp[1] else 1
	return -1

## 乱战 (obj.scored): a quarter ends on the clock, the map at once when it is decided; level after the last quarter = overtime
func _check_quarter_end() -> void:
	if practice:
		return
	if obj.decided() >= 0:
		_end_quarter("加时决胜" if obj.overtime else obj.goal_words())
	elif phase_t >= obj.live_max():
		var why: String = obj.settle() if obj.last_quarter() and not obj.overtime else ""
		if obj.last_quarter() and obj.level():
			if not obj.overtime:
				obj.overtime = true
				g.announce_brawl("overtime", -1, null)
			elif phase_t >= obj.live_max() + obj.OT_MAX:
				obj.settle_overtime()
				_end_quarter("加时决胜")
		else:
			_end_quarter(why if why != "" else "时间到")

func _end_quarter(reason: String) -> void:
	var pts := [obj.quarter_points(0), obj.quarter_points(1)]
	var w: int = -1 if pts[0] == pts[1] else (0 if pts[0] > pts[1] else 1)
	_record(w, reason, {"points": pts, "total": score.duplicate()})
	var over: bool = map_over()
	for h in g.heroes:
		h.refund_tokens = 0
		if not over:
			h.gold += obj.pay + (obj.pay_help if obj.ahead() == 1 - h.team else 0.0)
	g.round_ended.emit(round_n, w, reason)

func _record(w: int, reason: String, more := {}) -> void:
	var kills_now: Array = g.team_kills.duplicate()
	var e := {"round": round_n, "winner": w, "reason": reason, "time": snappedf(g.t, 0.1), "live": snappedf(phase_t, 0.1),
		"kills": [kills_now[0] - _kills_at_start[0], kills_now[1] - _kills_at_start[1]], "alive": [_alive(0), _alive(1)],
		"capture": [snappedf(obj.progress(0), 0.01), snappedf(obj.progress(1), 0.01)], "lanes": lanes.duplicate()}
	e.merge(more)
	history.append(e)
	phase = "post"
	phase_t = 0.0
	last_winner = w
	last_reason = reason

## a draw (w == -1) gives both teams the loss payout and no point
func end_round(w: int, reason: String) -> void:
	_record(w, reason)
	if w >= 0:
		score[w] += 1
	for tm in 2:                 # the score is final before anybody is paid: both sides are measured the same way (D52)
		var won := tm == w
		loss_streak[tm] = 0 if won else int(loss_streak[tm]) + 1
		var pay: float = WIN_PAY if won else loss_pay(loss_streak[tm])
		if int(score[1 - tm]) - int(score[tm]) >= 2:
			pay += float(TUNE["behind_pay"])      # two rounds behind: a little more to buy back into the map
		for h in g.heroes:
			if h.team == tm:
				h.gold += pay
				h.refund_tokens = 0 if won else 1
	if g.rewind != null:
		g.rewind.on_round_end(w)
	g.round_ended.emit(round_n, w, reason)

## kill rewards inside a round; the dead hero may now choose to revive
func on_hero_killed(v, k, helpers: Array) -> void:
	v.respawn_t = 9999.0
	v.revive_t = -1.0
	v.revive_wait = phase == "live"
	v.revive_ask_t = g.t
	if k != null:
		k.gold += KILL_PAY
	for hh in helpers:
		hh.gold += ASSIST_PAY
	if phase != "live" or practice:
		return
	if obj.scored:
		v.revive_wait = false
		obj.on_kill(v, k)
		return
	# the teammates still standing rally
	var up := [0, 0]
	for hh in g.heroes:
		if hh != v and not hh.dead:
			up[hh.team] += 1
			if hh.team == v.team and float(TUNE["rally"]) > 0.0:
				hh.hp = minf(hh.max_hp, hh.hp + hh.max_hp * float(TUNE["rally"]))
				for s in ["w", "q", "e"]:
					hh.cds[s] = float(hh.cds[s]) * float(TUNE["rally_cd"])
	var down: int = up[1 - v.team] - up[v.team]
	if up[v.team] > 0 and down > int(orb_lv[v.team]) and float(TUNE["orb"]) > 0.0:
		orb_lv[v.team] = down
		_spawn_orb(v.team)

# ------------------------------------------------------------ the energy orb
func _spawn_orb(tm: int) -> void:
	var p: Vector2 = obj.orb_from() + (g.home_pos(tm) - obj.orb_from()).normalized() * ORB_DIST * Tune.field
	if g.terrain != null:
		p = g.terrain.push_out(p, 60.0)
	orb = {"pos": p, "team": tm, "t": 0.0}
	g._announce_orb("spawn", tm, p)

func orb_ready() -> bool:
	return not orb.is_empty() and float(orb["t"]) >= ORB_WARN

func _update_orb(d: float) -> void:
	if orb.is_empty():
		return
	orb["t"] = float(orb["t"]) + d
	if float(orb["t"]) > ORB_LIFE:
		orb = {}
		return
	if not orb_ready():
		return
	var who = null
	var bd := ORB_R
	for h in g.heroes:
		if not h.dead and h.position.distance_to(orb["pos"]) < bd:
			bd = h.position.distance_to(orb["pos"])
			who = h
	if who == null:
		return
	var p: Vector2 = orb["pos"]
	var mine: bool = who.team == int(orb["team"])
	orb = {}
	who.stat_add("orbs")
	if not mine:
		who.hp = minf(who.max_hp, who.hp + who.max_hp * 0.25)
		g._announce_orb("denied", who.team, p)
		return
	# a fallen teammate comes back on the spot: first one who is not already on his way
	var back = null
	for h in g.heroes:
		if h.team == who.team and h.dead and (back == null or (float(back.revive_t) >= 0.0 and float(h.revive_t) < 0.0)):
			back = h
	if back == null:
		who.hp = minf(who.max_hp, who.hp + who.max_hp * 0.4)
	else:
		_revive(back, p + (g.home_pos(who.team) - p).normalized() * 70.0, float(TUNE["orb_hp"]))
	g._announce_orb("taken", who.team, p)

# ------------------------------------------------------------ 场地道具
func has_packs() -> bool:
	return (obj.id == "core" or obj.has_method("pack_spot")) and not practice

func _update_packs(d: float) -> void:
	if not has_packs():
		return
	for p in packs:
		p["t"] = float(p["t"]) + d
	pack_t -= d
	if pack_t <= 0.0:
		if packs.size() < PACK_MAX:
			_spawn_pack()
			pack_t += PACK_EVERY
		else:
			pack_t = 1.0                  # the ground is full: look again soon
	var keep := []
	for p in packs:
		var who = null
		var bd := PACK_R
		if float(p["t"]) >= PACK_WARN:
			for h in g.heroes:
				var dd: float = h.position.distance_to(p["pos"])
				if not h.dead and dd < bd:
					bd = dd
					who = h
		if who == null:
			keep.append(p)
		else:
			_take_pack(who, p)
	packs = keep

## life and mana in turn, every third one is one of the three buffs
func _pack_kind() -> String:
	return PACK_BUFFS[g.rng.randi() % 3] if pack_n % 3 == 2 else ["heal", "mana"][(pack_n - pack_n / 3) % 2]

## the sector that has waited longest on the side whose turn it is; never in front of a spawn
func _spawn_pack() -> void:
	if obj.has_method("pack_spot"):
		var spot: Dictionary = obj.pack_spot()
		if not spot.is_empty():
			packs.append({"pos": spot["pos"], "kind": _pack_kind(), "t": 0.0, "sec": spot["sec"]})
			pack_n += 1
		return
	if pack_seen.is_empty():
		for i in PACK_SECTORS:
			pack_seen.append(-1)
	var right: bool = pack_n % 2 == 1
	var best := []
	var old := 1 << 30
	for i in PACK_SECTORS:
		var a: float = TAU * (float(i) + 0.5) / PACK_SECTORS
		if absf(sin(a)) < 0.40 or (cos(a) > 0.0) != right:
			continue
		var busy := false
		for p in packs:
			busy = busy or int(p["sec"]) == i
		if busy or int(pack_seen[i]) > old:
			continue
		if int(pack_seen[i]) < old:
			old = int(pack_seen[i])
			best = []
		best.append(i)
	if best.is_empty():
		return
	var sec: int = best[g.rng.randi() % best.size()]
	var ang: float = TAU * (float(sec) + g.rng.randf_range(0.2, 0.8)) / PACK_SECTORS
	var pos: Vector2 = Vector2.from_angle(ang) * g.C.ARENA_R * g.rng.randf_range(0.66, 0.86)
	if g.terrain != null:
		pos = g.terrain.push_out(pos, 70.0)
	pos *= g.turn(g.first_side)          # the match turned by 180° has to see the same thing
	var kind: String = _pack_kind()
	pack_seen[sec] = pack_n
	pack_n += 1
	packs.append({"pos": pos, "kind": kind, "t": 0.0, "sec": sec})

func _take_pack(h, p: Dictionary) -> void:
	h.stat_add("packs")
	match str(p["kind"]):
		"heal": h.hp = minf(h.max_hp, h.hp + h.max_hp * 0.30)
		"mana": h.mana = minf(h.mana_max, h.mana + h.mana_max * 0.45)
		"might": h.add_buff("might", 8.0, 0.20)
		"haste": h.add_buff("haste", 8.0, 0.25)
		"guard": h.add_buff("dr", 8.0, 0.20)
	g._announce_pack(h, p)

## damage factor of the side with fewer heroes standing (match.gd damage())
func last_stand(src_team: int) -> float:
	if phase != "live" or practice or obj.scored:
		return 1.0
	var df: int = _alive(1 - src_team) - _alive(src_team)
	return clampf(1.0 + float(TUNE["last"]) * float(df), 0.6, 1.4)

## what coming back costs this hero now (paid from what he has in hand: gold kept in the shop)
func revive_cost(h) -> float:
	return 0.0 if revive_free else REVIVE_COST + REVIVE_MORE * float(h.revives_used)

## why he cannot buy himself back, "" = he can
func revive_block(h) -> String:
	if int(revives_left[h.team]) <= 0:
		return "本图的买活次数用完了"
	if h.gold < revive_cost(h):
		return "金币不够买活（要 %d，还差 %d）" % [int(revive_cost(h)), int(ceil(revive_cost(h) - h.gold))]
	return ""

## the dead hero spends one of its team's revives and starts the countdown. Returns false if not possible.
func request_revive(h) -> bool:
	if obj.scored or phase != "live" or not h.dead or not h.revive_wait or revive_block(h) != "":
		return false
	revives_left[h.team] -= 1
	h.gold -= revive_cost(h)
	h.revives_used += 1
	h.revive_wait = false
	h.revive_t = REVIVE_TIME
	h.respawn_t = REVIVE_TIME
	h.stat_add("revives")
	g._announce_revive(h)
	return true

## the hero decides to stay down this round (frees the HUD prompt; the AI may still change its mind)
func decline_revive(h) -> void:
	h.revive_wait = false

func _update_revives(d: float) -> void:
	for h in g.heroes:
		if not h.dead:
			continue
		if h.revive_t >= 0.0:
			h.revive_t -= d
			h.respawn_t = maxf(0.0, h.revive_t)
			if h.revive_t <= 0.0:
				_revive(h)
		elif h.revive_wait and h.ai != null and not (h.is_player and not g.autopilot):
			# AI: think for a moment (better decision-making = faster), then re-check every 2 s
			if g.t - h.revive_ask_t >= h.ai.revive_delay():
				h.revive_ask_t = g.t + 1.0
				if ai_wants_revive(h):
					request_revive(h)

## 乱战: back at home
func come_back(h) -> void:
	_revive(h)

func _revive(h, at := Vector2.INF, frac := 1.0) -> void:
	var i := 0
	for o in g.heroes:
		if o == h:
			break
		if o.team == h.team:
			i += 1
	var p := spawn_pos(h.team, i)
	h.revive_t = -1.0
	h.respawn_t = 0.0
	if at != Vector2.INF:
		p = g.terrain.push_out(at, 30.0) if g.terrain != null else at
	h.respawn(p)                 # full hp / mana, statuses cleared; cooldowns are kept
	h.hp = h.max_hp * frac
	h.revive_wait = false
	h.face = (obj.pos() - p).angle()
	h.dmg_log = {}
	g._ring(p, 24, 220, 0.6, Tok.hdr(h.team_color()), 8)

## AI revive strategy. A revive costs one of the map's 5 shared revives and 10 s; it is worth it when the
## round can still be saved (time, enemy capture), the team is not hopelessly behind, and the budget allows:
## spend freely on match point (either side), otherwise keep about one revive per remaining round.
func ai_wants_revive(h) -> bool:
	var tm: int = h.team
	var left: int = int(revives_left[tm])
	if left <= 0 or _alive(tm) == 0 or revive_block(h) != "":
		return false
	var t_left := time_left()
	if t_left < REVIVE_TIME + 6.0:
		return false
	var foe_eta: float = obj.eta(1 - tm)
	var foe_there := false
	for o in g.heroes:
		if o.team != tm and obj.inside(o):
			foe_there = true
	if foe_there and foe_eta < REVIVE_TIME + 4.0:
		return false   # the round is decided before we are back
	var rounds_max: int = (to_win - int(score[tm])) + (to_win - int(score[1 - tm])) - 1
	# about 70% of the possible remaining rounds are actually played
	var budget: float = float(left) / maxf(1.0, float(rounds_max) * 0.7)
	var v := 0.6
	v += 0.3 if budget >= 1.0 else -0.3 * (1.0 - budget)
	if int(score[0]) == to_win - 1 or int(score[1]) == to_win - 1:
		v += 0.4
	v += 0.15 * float(_alive(tm) - _alive(1 - tm))
	v += g.rng.randfn(0.0, h.ai.revive_noise())
	return v > 0.5

## the shop only works in the buy phase
func shop_block_reason() -> String:
	if phase != "buy":
		return "只能在购买阶段购物"
	return ""
