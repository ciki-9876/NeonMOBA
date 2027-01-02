extends RefCounted
## 每个数据英雄各持有一个实例。只接收已结算的主动效果、有效普攻与破盾事件。
## 伤害、治疗、装备与支援归属仍由 Match 处理。E 不回到主动效果解释器。
## 只收各条规则订阅的主动结算事件。普攻与破盾由对应钩子转发。
const LISTEN := {
	"oath": ["barrier", "stun", "taunt"], "haul": ["pull"], "relay": ["critical_heal"],
	"guide": ["root"], "freeze": [], "rekindle": ["damage"], "surf": ["damage"],
	"induction": ["stun"], "sight": ["damage"], "duet": ["barrier"],
	"shelter": ["shield", "root", "taunt"], "crossfire": ["damage"], "rescue": ["cleanse"],
	"fault": ["shield"], "strafe": [], "rally": ["haste", "slow"],
}
const ATTACK_RULES := ["haul", "freeze", "duet", "strafe"]
var listens: Array
var h
var g
var rule := ""
var enabled := true
var life := 0
var ready_at := 0.0
var until := 0.0
var partner
var partner_deaths := 0
var point := Vector2.ZERO
var fractured := false

func _init(hero, game) -> void:
	h = hero
	g = game
	rule = str(h.sdef["e"].get("rule", ""))
	listens = LISTEN.get(rule, [])

func reset() -> void:
	life += 1
	until = 0.0
	partner = null
	fractured = false

func remaining() -> float:
	return maxf(0.0, ready_at - g.t)

func _ready_now() -> bool:
	return enabled and not h.dead and rule != "" and g.t >= ready_at

func _cue(u, label: String) -> void:
	if g.vw != null and g.visible_to(u, g.viewer_team()):
		g._popup(u.position + Vector2(0, -u.radius - 46), label, "skill_" + h.role())

func _arm(u, p: Vector2, label: String) -> void:
	until = g.t + h.sdef["e"]["window"]
	partner = u
	partner_deaths = u.deaths
	point = p
	h.stat_add("e_armed")
	if label != "":
		_cue(h, label)

func _linked() -> bool:
	return g.t < until and h.valid(partner) and partner.deaths == partner_deaths

func _proc() -> void:
	ready_at = g.t + h.sdef["e"]["icd"]
	until = 0.0
	h.stat_add("e_proc")
	_cue(h, h.sdef["e"]["name"])

func _heal(u) -> void:
	var before: float = u.hp
	g.heal(h, u, h.sdef["e"]["heal"])
	h.stat_add("e_heal", u.hp - before)

func _mana(u) -> void:
	var before: float = u.mana
	u.mana = minf(u.mana_max, before + h.sdef["e"]["mp"])
	h.stat_add("e_mana", u.mana - before)

func _shield(u) -> bool:
	var e: Dictionary = h.sdef["e"]
	var before: float = u.barrier
	var amount: float = e["shield"] * h.support_mult()
	# 避免用弱盾延长原本较强的盾或夺走原来的来源。
	if amount * (1.0 - u.buff_v("grievous")) <= before:
		return false
	u.add_barrier(amount, e["dur"])
	u.by["barrier"] = h.hid
	g.on_support(h, u)
	h.stat_add("e_shield", u.barrier - before)
	return true

func _hurt(u, dtype := "phys") -> void:
	if h.dead or not h.valid(u):
		return
	var e: Dictionary = h.sdef["e"]
	var amount: float = e["dmg"] + float(e.get("scale", 0.0)) * h.atk_dmg()
	g.damage(h, u, amount, "skill", dtype)

func _root(u) -> void:
	if h.valid(u):
		u.add_buff("root", h.sdef["e"]["dur"] * h.cc_mult())
		u.by["root"] = h.hid
		h.note_cc(u)
		h.stat_add("e_root")

func _lowest(group: Array, skip = null, wounded := true):
	var best = null
	for u in group:
		if u == skip or not h.valid(u) or (wounded and u.hp >= u.max_hp):
			continue
		if best == null or u.hp / u.max_hp < best.hp / best.max_hp:
			best = u
	return best

func _near(p: Vector2) -> Array:
	var r: float = h.sdef["e"]["r"]
	return g.allies_in(h.team, p, r).filter(func(u): return p.distance_to(u.position) <= r)

## An event batch belongs to one resolution (one bolt contact, blast, dash landing or zone tick).
## Only the cast-local memo is shared across shallow copies of ctx, never across casts.
func resolve(ctx: Dictionary, events: Dictionary) -> void:
	if not _ready_now() or ctx.get("life", -1) != life:
		return
	var saved: String = h.skill_now
	h.skill_now = "e"
	_resolve(ctx, events, h.sdef["e"])
	h.skill_now = saved

func _resolve(ctx: Dictionary, events: Dictionary, e: Dictionary) -> void:
	var s: String = ctx["s"]
	var hits: Array = events.get("damage", [])
	var shields: Array = events.get("shield", [])
	match rule:
		"oath":
			if s == "q" and ctx["target"] != h and events.has("barrier"):
				_arm(ctx["target"], h.position, "誓约")
			elif (events.has("stun") or events.has("taunt")) and _linked() and h.position.distance_to(partner.position) <= e["r"]:
				_proc()
				_heal(h)
				_heal(partner)
		"haul":
			if s == "w" and events.has("pull"):
				var u = events["pull"][0]
				if not u.dash.is_empty() and u.position.distance_to(u.dash["to"]) >= e["dist"]:
					_arm(u, u.position, "收缆待击")
		"relay":
			for patient in events.get("critical_heal", []):
				var ally = _lowest(_near(patient.position), patient)
				if ally != null:
					_proc()
					_heal(ally)
					return
		"guide":
			if s == "w" and events.has("root"):
				var p: Vector2 = events["root"][0].position
				var best = null
				for ally in _near(p):
					if ally != h and (best == null or p.distance_squared_to(ally.position) < p.distance_squared_to(best.position)):
						best = ally
				if best != null and _shield(best):
					_proc()
		"rekindle":
			if s == "w" and ctx["charge"] * 100.0 >= e["charge_pct"] and not hits.is_empty() and not ctx["memo"].has("seed"):
				ctx["memo"]["seed"] = true
				_arm(h, hits[0].position, "火种")
				if g.vw != null and g.visible_to(hits[0], g.viewer_team()):
					g._ring(point, e["r"] * 0.86, e["r"], e["window"], h.def["col"], 4.0)
			elif s in ["q", "r"] and ctx.has("tele") and not ctx.has("pulse") and g.t < until:
				for u in hits:
					if point.distance_to(u.position) <= e["r"]:
						_proc()
						_hurt(u, "magic")
						return
		"surf":
			if s == "q" and not hits.is_empty():
				var friends := _near(ctx["pos"])
				if not friends.is_empty():
					_proc()
					for ally in friends:
						ally.slow = 0.0
						ally.add_buff("haste", e["dur"], e["haste_pct"] * 0.01, h)
						h.stat_add("e_surf")
		"induction":
			if s == "w" and events.has("stun") and ctx.get("travel", 0.0) >= e["dist"]:
				_proc()
				_shield(h)
				_mana(h)
		"sight":
			for u in hits:
				if s in ["w", "r"] and ctx["origin"].distance_to(u.position) >= e["dist"]:
					_proc()
					_shield(h)
					h.add_buff("as", e["dur"], e["as"], h)
					return
		"duet":
			if s == "w" and events.has("barrier") and ctx["target"] != h:
				_arm(ctx["target"], h.position, "和声待击")
		"shelter":
			if events.has("taunt") or events.has("root"):
				var ally = _lowest(shields, h)
				if ally != null:
					_proc()
					ally.slow = 0.0
					_heal(ally)
		"crossfire":
			var memo: Dictionary = ctx["memo"]
			for u in hits:
				if not memo.has("first"):
					memo["first"] = u
				elif memo["first"] != u and not memo.has("spent"):
					memo["spent"] = true
					_proc()
					_hurt(memo["first"])
					_hurt(u)
					return
		"rescue":
			var ally = _lowest(events.get("cleanse", []), null, false)
			if ally != null:
				_proc()
				_heal(ally)
				_mana(ally)
		"fault":
			if s == "q" and h in shields:
				_arm(h, h.position, "岩甲蓄震")
		"rally":
			var friends: Array = events.get("haste", [])
			if s == "w" and friends.size() >= 2 and events.has("slow"):
				_proc()
				for ally in friends:
					ally.slow = 0.0
					_mana(ally)

func attack(u, info: Dictionary) -> void:
	if rule not in ATTACK_RULES or not _ready_now() or not h.valid(u) or not u.is_hero or h.team == u.team or info.get("life", life) != life:
		return
	var saved: String = h.skill_now
	h.skill_now = "e"
	var e: Dictionary = h.sdef["e"]
	match rule:
		"haul":
			if _linked() and u == partner and point.distance_to(u.position) >= e["dist"] and u.dash.is_empty():
				_proc()
				_shield(h)
				_hurt(u)
		"freeze":
			if u.slow > 0.0 and not u.has_buff("root"):
				_proc()
				_root(u)
		"duet":
			if u.silence > 0.0 and _linked() and h.position.distance_to(partner.position) <= e["r"]:
				_proc()
				_heal(partner)
				_mana(h)
		"strafe":
			var origin: Vector2 = info.get("fire_pos", h.position)
			if _linked() and u == partner and origin.distance_to(point) >= e["dist"]:
				_proc()
				_hurt(u)
			else:
				_arm(u, origin, "")
	h.skill_now = saved

## Never call damage recursively inside shield absorption. Resolve after the breaking blow,
## on the next living update. Expiry, creep hits and a lethal breakthrough cannot retaliate.
func shield_broken(src) -> void:
	if enabled and rule == "fault" and g.t < until:
		until = 0.0
		fractured = is_instance_valid(src) and src.is_hero and src.team != h.team

func tick() -> void:
	if not fractured:
		return
	fractured = false
	if not _ready_now():
		return
	var saved: String = h.skill_now
	h.skill_now = "e"
	_proc()
	var r: float = h.sdef["e"]["r"]
	if g.vw != null and g.visible_to(h, g.viewer_team()):
		g._ring(h.position, 12.0, r, 0.35, h.def["col"], 7.0)
	for u in g.blast(h.team, h.position, r):
		if u.is_hero:
			_hurt(u)
			_root(u)
	h.skill_now = saved
