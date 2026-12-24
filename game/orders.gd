extends RefCounted
## Captain commands (队长指挥, docs/design/队长指挥设计.md): the player's orders to the team mates. Pure rules: no view,
## no random numbers. Two lines live side by side, the newest of each counts:
##   stance  gather / fight / back / core   where the team mates stand and whether they push
##   mark    focus / protect                which hero the orders are about
## Team mates always obey, only sooner or later: delay_of() comes from 配合 (hero_ai.gd team01) and the captain's 决断
## (hero_ai.gd lead_mult). Orders are player input: give() is called between two simulation steps (like pressing a
## skill), tick() once per step before the AI. With no order, stance_for() / mark_for() return {} and nothing changes.

const C = preload("res://game/consts.gd")

const DEFS := {
	"gather": {"name": "集合", "shout": "集合！", "dur": 5.0, "line": "stance"},
	"fight": {"name": "开打", "shout": "开打！", "dur": 6.0, "line": "stance"},
	"back": {"name": "撤", "shout": "撤！", "dur": 4.0, "line": "stance"},
	"core": {"name": "守核心", "shout": "守核心！", "dur": 8.0, "line": "stance"},
	"focus": {"name": "集火", "shout": "打他！", "dur": 6.0, "line": "mark"},
	"protect": {"name": "保护", "shout": "保护他！", "dur": 8.0, "line": "mark"},
}
const REACT := 1.6           # seconds a team mate with 配合 0 needs to react
const LOST_AFTER := 1.5      # a focus target out of sight this long is dropped

var g
var by_ai := false           # experiments only (sim/pv_command.gd): orders while the AI plays the captain
## {} = none, else {id, t0, until, unit (mark only), lost, seen: {uid: true}, low: {uid: true}}
var stance := {}
var mark := {}

func setup(game, ai_gives := false) -> void:
	g = game
	by_ai = ai_gives

## the name on the order bar; "core" is called what the map is about (守核心 / 推车)
func title(id: String) -> String:
	return str(g.rounds.obj.order_words()[0]) if id == "core" and g.rounds != null else str(DEFS[id]["name"])

func _shout(id: String, unit) -> String:
	if id == "protect" and unit == g.player:
		return "保护我！"
	return str(g.rounds.obj.order_words()[1]) if id == "core" else str(DEFS[id]["shout"])

func clear() -> void:
	stance = {}
	mark = {}

## why the player is not the one giving orders right now ("" = he is): 替补席 / 托管 / 观战
func locked() -> String:
	if g.player == null:
		return "观战中，不能指挥"
	if by_ai:
		return ""
	if g.captain != "" and str(g.player.profile.get("id", "")) != g.captain:
		return "队长在替补席上，不能指挥"
	if g.autopilot:
		var watching: bool = bool((g.last_cfg.get("setup", {}) as Dictionary).get("league_watch", false))
		return "观战中，不能指挥" if watching else "AI 托管中，不能指挥"
	return ""

## why no order at all can be given now ("" = it can)
func block_reason() -> String:
	if g.state != C.S.PLAY or g.rounds == null or g.rounds.phase != "live":
		return "开战后才能指挥"
	var why := locked()
	if why != "":
		return why
	for h in mates():
		if not h.dead:
			return ""
	return "没有队友可以指挥"

## the heroes that take orders: the player's team without the player
func mates() -> Array:
	var out := []
	if g.player == null:
		return out
	for h in g.heroes:
		if h.team == g.player.team and h != g.player:
			out.append(h)
	return out

## "" = the order is out, otherwise the reason to show the player
func give(id: String, unit = null) -> String:
	var why := block_reason()
	if why != "":
		return why
	var d: Dictionary = DEFS[id]
	if id == "gather" and g.player.dead:
		return "你倒下了，没法集合到你身边"
	var is_mark: bool = d["line"] == "mark"
	if not is_mark:
		unit = null
	elif unit == null or not is_instance_valid(unit) or unit.dead or not g.visible_to(unit, g.player.team) \
			or (unit.team == g.player.team) != (id == "protect"):
		return "把鼠标指向对手或队友"
	var cur: Dictionary = mark if is_mark else stance
	if not cur.is_empty() and cur["id"] == id and cur["unit"] == unit:
		cur["until"] = g.t + float(d["dur"])     # the same order again: more time, nobody has to react again
	else:
		var o := {"id": id, "t0": g.t, "until": g.t + float(d["dur"]), "unit": unit, "lost": 0.0, "seen": {}, "low": {}}
		if is_mark:
			mark = o
		else:
			stance = o
	if not g.player.dead:
		g.order_say(g.player, _shout(id, unit))
	return ""

## seconds from the order until this team mate follows it
func delay_of(h) -> float:
	if h.ai == null:
		return 0.0
	return REACT * (1.0 - float(h.ai.team01)) * float(h.ai.lead_mult)

func _of(o: Dictionary, h) -> Dictionary:
	if o.is_empty() or h == g.player or h.team != g.player.team or not o["seen"].has(h.uid):
		return {}
	return o

## the stance this team mate is carrying out now ({} = none, or not reacted yet)
func stance_for(h) -> Dictionary:
	return _of(stance, h)

func mark_for(h) -> Dictionary:
	var o := _of(mark, h)
	if not o.is_empty() and o["id"] == "protect" and o["unit"] == h:
		return {}            # nothing to do for the one being protected
	return o

## for the order bar: "" nothing to do, "wait" sent but not reacted yet, "go" carrying it out
func state_of(h) -> String:
	if h.dead or (stance.is_empty() and mark.is_empty()):
		return ""
	for o in [stance, mark]:
		if not o.is_empty() and not o["seen"].has(h.uid):
			return "wait"
	return "go"

## "开打" and this team mate is too hurt to go in: says so once per order
func note_low(h) -> void:
	if stance.is_empty() or stance["id"] != "fight" or (stance["low"] as Dictionary).has(h.uid):
		return
	stance["low"][h.uid] = true
	g.order_say(h, "残了")

## once per step: expiry, a fallen or vanished target, who starts following
func tick() -> void:
	if stance.is_empty() and mark.is_empty():
		return
	if g.state != C.S.PLAY or g.rounds == null or g.rounds.phase != "live":
		clear()
		return
	if not stance.is_empty() and (g.t >= float(stance["until"]) or (stance["id"] == "gather" and g.player.dead)):
		stance = {}
	if not mark.is_empty():
		var u = mark["unit"]
		if g.t >= float(mark["until"]) or not is_instance_valid(u) or u.dead:
			mark = {}
		elif mark["id"] == "focus":
			mark["lost"] = 0.0 if g.visible_to(u, g.player.team) else float(mark["lost"]) + g.DT
			if float(mark["lost"]) >= LOST_AFTER:
				mark = {}
	for h in mates():
		if h.dead:
			continue
		var started := false
		for o in [stance, mark]:
			if not o.is_empty() and not o["seen"].has(h.uid) and g.t - float(o["t0"]) >= delay_of(h) - 0.000001:
				o["seen"][h.uid] = true
				started = true
		if started:
			g.order_say(h, "收到")
