extends RefCounted
## Generic hero AI. It knows nothing about specific heroes:
##  * skills are read through kit.ai_meta(s) — roles / aim / radius / est_dmg / est_heal
##    (data kits infer this from their effects; hand-written kits declare it in heroes_db.gd)
##  * team play comes from the team brain (team_ai.gd): intent, focus target, peel requests,
##    formation slot by role (tank front, carry behind, support at the back)
##  * the player's team mates also follow the captain's orders (game/orders.gd); dodging, crowd control and staying
##    alive below 12% health always come first
## The same AI plays any hero, as an ally or as an enemy.

const Profiles = preload("res://game/profiles.gd")
const ItemsDB = preload("res://items_db.gd")
const Tune = preload("res://game/tuning.gd")
const Builds = preload("res://game/builds.gd")

var h
var g
var rnd: RandomNumberGenerator      # match.gd ai_rng()
var think := 0.0
var react := 0.22
var aim_err := 40.0
var greed := 1.0
var target = null
var retreating := false
var shop_t := 0.0
var cast_lock := 0.0
var last_cast := ""

# ---- player abilities (game/profiles.gd). Defaults = a neutral 精通 player; apply_profile() sets them.
## each ability changes concrete behaviour, so a better player measurably plays better:
##   reaction  -> think interval (react), chance to dodge telegraphs / skillshots (dodge)
##   mechanics -> skillshot aim error (aim_err), how much combos are valued (combo)
##   awareness -> noise in target choice (aware_noise)
##   decision  -> error in the retreat threshold and premature commits (decide_err)
##   teamwork  -> following the team focus / not stacking disables (follow), engage delay
##   composure -> swing of all of the above under pressure (match point, last alive)
var profile := {}
var stage_i := 2            # proficiency stage: 0 生疏 1 熟悉 2 精通 3 大师
var dodge := 0.45
var combo := 1.0
var aware_noise := 20.0
var decide_err := 0.3
var follow := 0.8
var engage_delay := 0.4
var _eng_t := 0.0
var mech01 := 0.5           # mechanics 0..1 (hesitation)
var lone := 0.15            # teamwork: chance to break formation and fight alone
var obj_discipline := 0.7   # awareness: chance to stay on the objective instead of chasing
## personality rolls are held for a while (not re-rolled every think), so thinking faster only
## means reacting sooner, never flip-flopping more: key -> [value, expires_at]
var _rolls := {}
var _pressure := false
var team01 := 0.5           # teamwork 0..1 on the D41 curve: how fast a captain's order is followed (game/orders.gd)
var lead_mult := 1.0        # the captain's 决断 (game/hands.gd follow): × how long team mates take to follow
## the captain's orders this think (game/orders.gd); "" / {} = none
var _stance := ""
var _mark := {}
## how far from the captain / beyond the core circle the fight may go under 集合 / 守核心
const GATHER_ZONE := 420.0
const CORE_ZONE := 260.0
var _hold_ground := false   # holding a spot: fight what is in reach, never chase
var _no_wait := false       # ordered in: the backline does not wait for the frontline

## stored apart from engage_delay, which apply_profile() computes again whenever the pressure changes
func set_lead(m: float) -> void:
	engage_delay *= m / lead_mult
	lead_mult = m

func setup(hero, game, difficulty: int) -> void:
	h = hero
	g = game
	rnd = g.ai_rng()
	difficulty = clampi(difficulty, 0, 2)
	react = [0.42, 0.26, 0.14][difficulty]
	aim_err = [110.0, 50.0, 14.0][difficulty]
	greed = [0.7, 1.0, 1.2][difficulty]
	think = rnd.randf_range(0.0, 0.5)
	apply_profile(Profiles.from_difficulty(difficulty))

const DODGE_CAP := 0.72
## D41 tuning: composure mean shift under pressure, in ability points (comp 0..1 → (comp - 0.5) * this)
const COMPOSURE_SHIFT := 20.0
## D41 tuning: decision (premature commit chance = decide_err × COMMIT_K); teamwork ranges at ability 0
const COMMIT_K := 0.25
const FOLLOW_LO := 0.35
const ENGAGE_HI := 1.2
const LONE_HI := 0.45

## D41: reaction, decision and teamwork act through a curve that is steeper around the average player and unchanged
## AT the average player (0.526 = ability 11): an 11 plays exactly as before, so hero balance and matchups measured
## with average players still hold; above 11 these three improve faster, below 11 they fall off faster
## (after the sensitivity scaling, 11 vs 19 were otherwise only ~0.18 apart, too little for them to decide a fight).
const AVG01 := 0.5263
const STEEP := 2.0
static func _steep(e: float) -> float:
	return clampf(AVG01 + (e - AVG01) * STEEP, 0.0, 1.0)

## map a player profile to behaviour parameters (see the table above)
func apply_profile(p: Dictionary, swing := {}) -> void:
	profile = p
	var e: Dictionary = Profiles.effective(p, str(h.hid), swing)
	stage_i = Profiles.STAGES.find(Profiles.stage(p, str(h.hid)))
	var rx: float = _steep(float(e["reaction"]))
	react = lerpf(0.45, 0.10, rx)
	# capped (D32, 2026-12-04): above ~0.72 the AI sidesteps nearly every bolt and stops shooting back, so a 19 lost to a 16
	dodge = minf(lerpf(0.0, 0.9, rx), DODGE_CAP)
	aim_err = lerpf(140.0, 6.0, e["mechanics"])
	combo = lerpf(0.3, 1.3, e["mechanics"])
	mech01 = e["mechanics"]
	aware_noise = lerpf(70.0, 0.0, e["awareness"])
	obj_discipline = lerpf(0.35, 1.0, e["awareness"])
	decide_err = lerpf(0.6, 0.04, _steep(float(e["decision"])))
	greed = 1.0
	var tw: float = _steep(float(e["teamwork"]))
	team01 = tw
	follow = lerpf(FOLLOW_LO, 1.0, tw)
	engage_delay = lerpf(ENGAGE_HI, 0.0, tw) * lead_mult
	lone = lerpf(LONE_HI, 0.0, tw)
	# tuning hook: profile["ai_over"] = {"dodge": 0.0, ...} overrides any parameter above (sim --ai_a)
	var over: Dictionary = p.get("ai_over", {})
	for k in over:
		set(k, float(over[k]))

## a random value in [0, 1) that stays the same for `period` seconds (per key)
func _roll(key, period := 2.5) -> float:
	var r = _rolls.get(key)
	if r == null or g.t >= float(r[1]):
		r = [rnd.randf(), g.t + period * rnd.randf_range(0.8, 1.2)]
		_rolls[key] = r
	return float(r[0])

## a gaussian value that stays the same for `period` seconds (per key)
func _roll_n(key, sd: float, period := 2.5) -> float:
	var u := _roll(key, period)
	return sd * (sqrt(-2.0 * log(maxf(1e-6, _roll([key, "b"], period)))) * cos(TAU * u))

## composure: when the pressure state changes, re-roll a swing on every ability
func _check_pressure() -> void:
	var p := false
	var r = g.rounds
	if r != null:
		p = r.obj.match_point()
		var alive := 0
		for a in g.heroes:
			if a.team == h.team and not a.dead:
				alive += 1
		p = p or (alive == 1 and not r.obj.scored)
		# D41: also trailing by 2+ rounds, or a man down in the fight (alive allies < alive foes)
		var foes_alive := 0
		for a in g.heroes:
			if a.team != h.team and not a.dead:
				foes_alive += 1
		p = p or r.obj.far_behind(h.team) or (alive < foes_alive and not r.obj.scored)
	if p == _pressure or profile.is_empty():
		return
	_pressure = p
	var swing := {}
	if p:
		var comp: float = (float(profile["attrs"].get("composure", 10)) - 1.0) / 19.0
		for k in Profiles.ATTRS:
			if k != "composure":
				# D41: mean shift −4 .. +4 points (was −1 .. +1, invisible after the sensitivity scaling); spread 3 .. 0.5
				swing[k] = rnd.randfn((comp - 0.5) * COMPOSURE_SHIFT, lerpf(3.0, 0.5, comp))
	apply_profile(profile, swing)

func update(d: float) -> void:
	if h.dead:
		retreating = false
		_go_home = false
		return
	cast_lock -= d
	think -= d
	_drive(d)
	if think > 0.0:
		return
	think = react * rnd.randf_range(0.8, 1.25)
	shop_t -= react
	if shop_t <= 0.0:
		shop_t = 1.5
		_shop()
	if h.busy() or h.stun > 0.0:
		return
	_check_pressure()
	if _try_dodge():
		return
	if (h.casting() or h.charging != "") and cast_lock > 0.0:
		return
	_stance = ""
	_mark = {}
	_hold_ground = false
	_no_wait = false
	if g.orders != null:
		_stance = str(g.orders.stance_for(h).get("id", ""))
		_mark = g.orders.mark_for(h)
	var brain = g.brain(h.team)
	if brain != null and brain.engage_ok:
		_eng_t += react
	else:
		_eng_t = 0.0
	var foes: Array = g.seen_foes(h.team, h.position, 1500.0 * Tune.field)
	var foe_heroes := []
	for u in foes:
		if bool(u.is_hero):
			foe_heroes.append(u)
	if not g.mobs.is_empty():              # 双路推塔: a building nobody can hurt yet is no target
		foes = foes.filter(func(u): return u.is_hero or not u.is_structure() or not g.rounds.obj.shielded(u))
	var hpf: float = h.hp / h.max_hp
	var was_retreating := retreating
	_update_retreat(hpf, foe_heroes, brain)
	if retreating and not was_retreating:
		_cover_end = -1.0
	if not _stance in ["gather", "back", "core"] and (_try_orb() or _try_drop() or _try_pack()):
		return
	if retreating:
		if _try_support(foe_heroes, brain):
			return
		if _stance == "back":
			_fall_back(foe_heroes, brain.order_slot(h, "back"))
		else:
			_do_retreat(foe_heroes)
		return
	# supports look after the team first
	if _try_support(foe_heroes, brain):
		return
	target = _pick_target(foes, brain)
	if _stance != "":
		_follow_stance(foes, foe_heroes, brain)
		return
	if _mark.get("id", "") == "protect" and _threatened(_mark["unit"], foe_heroes):
		_follow_protect(foes, foe_heroes, brain)
		return
	if g.rounds != null and g.rounds.obj.scored and target != null and not (_mark.get("id", "") == "focus" and target == _mark["unit"]) \
			and target.position.distance_to(g.home_pos(1 - h.team)) < (420.0 if g.mobs.is_empty() else 200.0) * Tune.field and float(target.hp) > float(target.max_hp) * 0.25:
		target = null            # 乱战: nobody is chased onto his fountain, the gold is in the middle
	if _hold_zone(foes, foe_heroes, brain):
		return
	if not (_mark.get("id", "") == "focus" and target == _mark["unit"]) and _objective_leash(brain):
		return
	if target == null:
		_roam(brain)
		return
	if _try_skills(target, foes, brain):
		return
	_attack(target, foe_heroes, brain)

# ------------------------------------------------------------ helpers
func meta(s: String) -> Dictionary:
	var m: Dictionary = h.kit.ai_meta(s)
	if stage_i >= 2:
		return m
	# 熟悉: no combo knowledge; 生疏: also only the skill's main use
	var m2 := m.duplicate()
	m2.erase("prefer_status")
	m2.erase("setup_status")
	if stage_i == 0 and _roll(["roles", s], 3.0) < 0.5:
		# 生疏: about half the time only thinks of the skill's main use
		var roles: Array = m.get("roles", [])
		var keep := []
		if not roles.is_empty():
			keep.append(roles[0])
		for r in ["ult", "heal", "team_heal"]:
			if r in roles and not r in keep:
				keep.append(r)
		m2["roles"] = keep
	return m2

## the long maps: everybody has a job at the objective and fights from there. 移动据点: team_ai.gd zone_post. The same
## behaviour as the captain's order "占据点", unless the team waits for the others or runs
func _hold_zone(foes: Array, foe_heroes: Array, brain) -> bool:
	if g.rounds == null or not g.rounds.obj.has_method("post") or g.rounds.phase != "live" or brain == null or (brain.intent in ["regroup", "retreat"] and g.mobs.is_empty()) or _mark.get("id", "") == "focus":
		return false
	if g.rounds.obj.id != "zone":              # the other long maps: the rules hand out the jobs themselves (long.gd post)
		var job: Dictionary = g.rounds.obj.post(brain, h)
		if job.is_empty():
			return false
		if job.has("go"):
			_hold_ground = true
			if target != null and _reachable(target) and _try_skills(target, foes, brain):
				return true
			_guard(job["go"], target)
		else:
			_hold_area(job["centre"], job["at"], float(job["inner"]), float(job["zone"]), foes, foe_heroes, brain)
		return true
	var o: Dictionary = g.objective(h.team)
	var r: float = g.rounds.obj.radius()
	if g.rounds.obj.rule == "any":
		# one in the circle is enough: the others stand where the opponents come from and at the side, and fight from there
		var post: Array = brain.zone_post(h)
		if str(post[0]) != "hold":
			_hold_area(post[1], post[1], 200.0, 560.0, foes, foe_heroes, brain)
			return true
		_hold_area(post[2], post[1], r - 20.0, r + CORE_ZONE, foes, foe_heroes, brain)
		return true
	_hold_area(o["pos"], brain.slot(h), r - 20.0, r + CORE_ZONE, foes, foe_heroes, brain)
	return true

## awareness (objective play, round mode): once the core is open, don't chase far away from it;
## walk back in when outside it. Returns true when it issued the order.
func _objective_leash(brain) -> bool:
	var obj: Dictionary = g.objective(h.team)
	if obj.is_empty() or not bool(obj["open"]) or brain == null or brain.intent in ["retreat", "regroup"]:
		return false
	# D32 (2026-12-04): awareness = playing the point at the right moment. A blind leash (chance = awareness) made
	# awareness 19 lose 60% of maps: most rounds end in a wipe, and walking back mid-fight gave up kills and fed 1v3.
	#   the bar is about to decide the round, or no foe near (a free capture): the aware player goes (chance = discipline)
	#   mid-fight with the bar not urgent: only the unaware one drops the fight and walks back (bad habit)
	var goal_obj = g.rounds.obj
	var urgent: bool = goal_obj.critical(h.team)
	var near_foe = g.nearest_foe_hero(h.team, h.position)
	var calm: bool = near_foe == null or h.position.distance_to(near_foe.position) > 900.0 * Tune.field
	if urgent or calm:
		if _roll("objective") > obj_discipline:
			return false
	elif _roll("objective") > (1.0 - obj_discipline) * 0.6:
		return false
	var core: Vector2 = obj["pos"]
	var r: float = goal_obj.radius()
	if target != null and h.valid(target) and target.position.distance_to(core) > r + h.atk_range() + 60.0:
		target = null
	var dist_core: float = h.position.distance_to(core)
	if dist_core > r * 0.85:
		# nobody of ours on the point but they are (or we still need to capture): the closest one walks in
		var mine := 0
		var theirs := 0
		var closest := true
		for u in g.heroes:
			if u.dead:
				continue
			if goal_obj.inside(u):
				if u.team == h.team: mine += 1
				else: theirs += 1
			elif u.team == h.team and u != h and u.position.distance_to(core) < dist_core:
				closest = false
		# ... but not alone into a crowd unless the bar is about to decide the round
		if mine == 0 and closest and (theirs > 0 or goal_obj.progress(h.team) < 1.0) and (theirs <= 1 or urgent):
			_move(core + (h.position - core).normalized() * r * 0.35)
			return true
		if target == null or h.position.distance_to(target.position) > h.atk_range() + float(target.radius) + 20.0:
			_amove(brain.slot(h))
			return true
	return false

## the energy orb: the closest hero of the outnumbered side goes for it (it brings a teammate back); an aware hero of the
## leading side takes it away when it is near. Returns true when it issued the order.
func _try_orb() -> bool:
	if g.rounds == null or (g.rounds.orb as Dictionary).is_empty() or h.casting():
		return false
	var o: Dictionary = g.rounds.orb
	var p: Vector2 = o["pos"]
	var mine: bool = int(o["team"]) == h.team
	var d: float = h.position.distance_to(p)
	if not mine and (d > 520.0 * Tune.field or _roll("orb", 3.0) > 0.15 + 0.6 * _aware01()):
		return false
	if mine and _roll("orb", 3.0) > 0.55 + 0.45 * _aware01():
		return false
	for u in g.heroes:
		if u.team == h.team and u != h and not u.dead and u.position.distance_to(p) < d:
			return false
	target = null
	_move(p)
	return true

## 场地道具: he takes what he needs when it lies close and nobody of his side is closer (a first rule of thumb)
func _try_pack() -> bool:
	if g.rounds == null or g.rounds.packs.is_empty() or h.casting():
		return false
	for p in g.rounds.packs:
		var kind: String = str(p["kind"])
		if kind == "heal" and h.hp > h.max_hp * 0.6 or kind == "mana" and h.mana > h.mana_max * 0.45:
			continue
		var d: float = h.position.distance_to(p["pos"])
		if d > (620.0 if kind in ["heal", "mana"] else 380.0) or float(p["t"]) < 0.5:
			continue
		var closer := false
		for u in g.heroes:
			closer = closer or (u.team == h.team and u != h and not u.dead and u.position.distance_to(p["pos"]) < d)
		if not closer:
			target = null
			_move(p["pos"])
			return true
	return false

## 乱战 (game/objectives/throne.gd): the supply crate. The closest one goes, in time for the landing; the side that is behind
## wants it more (what it finds inside is worth more), a side with nobody around the throne keeps everybody there
func _try_drop() -> bool:
	if g.rounds == null or not g.rounds.obj.scored or (g.rounds.obj.drop as Dictionary).is_empty() or h.casting():
		return false
	var ob = g.rounds.obj
	var p: Vector2 = ob.drop["pos"]
	var d: float = h.position.distance_to(p)
	if d / maxf(h.move_speed(), 60.0) + 0.5 < ob.DROP_FALL - float(ob.drop["t"]):
		return false                  # too early to leave
	if h.hp / h.max_hp < 0.35 or _roll("drop", 6.0) > 0.45 + 0.35 * _aware01() + (0.2 if ob.ahead() == 1 - h.team else 0.0):
		return false
	var near := 0
	for u in g.heroes:
		if u.team == h.team and u != h and not u.dead and u.position.distance_to(p) < d:
			near += 1
	if near > (1 if int(ob.drop["by"]) in [2, 1 - h.team] else 0):
		return false
	# somebody is there already: fight him, do not just stand next to him
	var foe = g.nearest_foe(h.team, h.position, h.atk_range() + 60.0)
	if d < ob.DROP_R * 0.7 and foe != null:
		target = foe
		if _try_skills(foe, [foe], null):
			return true
		_guard(p, foe)
		return true
	target = null
	_guard(p, null)
	return true

func _aware01() -> float:
	return clampf(1.0 - aware_noise / 70.0, 0.0, 1.0)

## reaction: step out of telegraphed areas and the path of skillshots
func _try_dodge() -> bool:
	if dodge <= 0.0 or h.has_buff("root") or h.casting():
		return false
	for th in g.threats_for(h.team):
		var p: Vector2 = th["pos"]
		var away := Vector2.ZERO
		if th["kind"] == "area":
			var dist: float = h.position.distance_to(p)
			if dist > float(th["r"]) + h.hit_r or float(th["t"]) > 1.0:
				continue
			# dead centre: any way out is as good, so back to his own side (the direction would be a rounding error)
			var out: Vector2 = (h.position - p) / dist if dist > 1.0 else Vector2.LEFT * g.turn(h.team)
			away = out * (float(th["r"]) - dist + h.hit_r + 30.0)
		else:
			var dir: Vector2 = th["dir"]
			var rel: Vector2 = h.position - p
			var along: float = rel.dot(dir)
			if along < 0.0 or along > minf(float(th["left"]), float(th["speed"]) * 0.7):
				continue
			var side: float = rel.dot(dir.orthogonal())     # about 0 = aimed right at him: he goes the way he strafes anyway
			if absf(side) > float(th["w"]) * 0.5 + h.hit_r + 6.0:
				continue
			away = dir.orthogonal() * (signf(side) if absf(side) > 0.5 else _strafe) * (float(th["w"]) * 0.5 + h.hit_r + 40.0)
		if away == Vector2.ZERO:
			continue
		var is_bolt: bool = bool(th.get("bolt", false))
		h.stat_add("bolt_seen" if is_bolt else "dodge_seen")
		if rnd.randf() < dodge:
			h.stat_add("bolt_dodge" if is_bolt else "dodge_try")
			_move(g.clamp_pos(h.position + away, h.radius))
			cast_lock = 0.0
			return true
		return false
	return false

## how much the aim error is stretched so that the bigger hit radius does not make the AI land more (Tune.aim_scale).
## extra: a bigger target also forgives strafing and a late lead; measured, bolts 72% -> 71%, skill shots 76% -> 74–80%
const AIM_BOLT := 1.3
const AIM_SKILL := 1.12
func _aim_k(half: float, extra: float) -> float:
	return Tune.aim_scale(20.8, half) * extra

func _roles(s: String) -> Array:
	return meta(s).get("roles", [])

func _reach(s: String) -> float:
	var st: Dictionary = h.sdef[s]
	var cast_bonus := 0.0
	var m := meta(s)
	if float(m.get("reach", 0.0)) > 0.0:
		return float(m["reach"])
	if st.has("dist"):
		return h.sv(s, "dist") + cast_bonus
	return h.sv(s, "range") + cast_bonus

func _ready_skill(s: String, tgt) -> bool:
	return h.sdef[s]["type"] != "passive" and not meta(s).is_empty() and h.cast_error(s, tgt) == ""

func _status(u, key: String) -> float:
	if key == "" or u == null:
		return 0.0
	var v = u.get(key)
	return float(v) if v != null else 0.0

func _count_in(units: Array, p: Vector2, r: float) -> Vector2:
	var hc := 0.0
	var oc := 0.0
	for u in units:
		if p.distance_to(u.position) < r + float(u.hit_r) * 0.5:
			if bool(u.is_hero):
				hc += 1.0
			else:
				oc += 1.0
	return Vector2(hc, oc)

func _best_cluster(foes: Array, r: float, max_d: float) -> Array:
	var best_p: Vector2 = h.position
	var best_v := -1.0
	var best_c := Vector2.ZERO
	var cands := []
	for u in foes:
		if bool(u.is_hero) or foes.size() < 30:
			cands.append(u.position)
	var n0 := cands.size()
	for i in n0:
		for j in range(i + 1, mini(n0, i + 4)):
			cands.append((cands[i] + cands[j]) * 0.5)
	for p in cands:
		if h.position.distance_to(p) > max_d:
			continue
		var c := _count_in(foes, p, r)
		var v := c.x + c.y * 0.12
		if v > best_v:
			best_v = v
			best_p = p
			best_c = c
	return [best_p, best_c]

# ------------------------------------------------------------ retreat
func _burst_potential() -> float:
	var total: float = h.atk_dmg() * 3.0
	for s in ["q", "w", "e", "r"]:
		if h.sdef[s]["type"] == "passive":
			continue
		if float(h.cds[s]) <= 0.0 and h.mana >= h.sv(s, "mana"):
			total += float(h.kit.est_damage(s))
	return total

## the health share below which this hero disengages on his own judgement
func _retreat_limit(near: int) -> float:
	var limit := 0.18 / greed
	if h.role() == "tank":
		limit = 0.15
	limit *= maxf(0.2, 1.0 + _roll_n("retreat", decide_err, 3.0))
	if near >= 2:
		limit += 0.08
	if g.rounds != null and g.rounds.obj.scored:
		limit += 0.10 if g.rounds.obj.crown == h else 0.04       # home heals here, and going down is a point for them
	return limit

func _killable() -> bool:
	return target != null and h.valid(target) and bool(target.is_hero) and float(target.hp) < _burst_potential() * 0.6

func _update_retreat(hpf: float, foe_heroes: Array, brain) -> void:
	if _stance == "back":
		retreating = true
		return
	var near := 0
	for u in foe_heroes:
		if h.position.distance_to(u.position) < 900.0 * Tune.field:
			near += 1
	if _stance != "":
		# an order replaces the team's read of the fight: only his own health still sends him back.
		# 开打: half the usual line; below 12% he still runs
		var line := _retreat_limit(near)
		if _stance == "fight":
			line *= 0.5
		if retreating:
			retreating = hpf < 0.12 or (hpf < line and near > 0)
		else:
			retreating = hpf < 0.12 or (hpf < line and near > 0 and not _killable())
		if retreating and _stance == "fight":
			g.orders.note_low(h)
		return
	if g.rounds != null and g.rounds.obj.scored:
		_update_retreat_brawl(hpf, near, brain)
		return
	if retreating:
		var team_ok: bool = brain == null or brain.intent != "retreat"
		if g.rounds != null:
			# round mode has no fountain and no respawn: a retreat is only a short disengage.
			# Come back once nobody is close, or when the objective is about to be lost.
			var obj: Dictionary = g.objective(h.team)
			var urgent: bool = not obj.is_empty() and float(obj["urgency"]) >= 1.0
			if (near == 0 or urgent) and team_ok:
				retreating = false
			return
		if (hpf > 0.85 or (near == 0 and hpf > 0.55)) and team_ok:
			retreating = false
		return
	var limit := _retreat_limit(near)
	var killable := _killable()
	if brain != null and brain.intent == "retreat" and not killable and near > 0:
		retreating = true
	elif hpf < limit and near > 0 and not killable:
		retreating = true
	elif hpf < 0.12:
		retreating = true

## 乱战: hurt = home to the fountain and back when healed; the team falling back = to the staging point, with the others
var _go_home := false
func _update_retreat_brawl(hpf: float, near: int, brain) -> void:
	if _go_home:
		var home_d: float = h.position.distance_to(g.home_pos(h.team))
		if hpf > 0.85 or (hpf > 0.6 and near == 0 and home_d > 500.0 * Tune.field) or g.rounds.obj.overtime and hpf > 0.5:
			_go_home = false
		retreating = _go_home
		if _go_home:
			return
	if (hpf < _retreat_limit(near) and near > 0 and not _killable()) or hpf < 0.12 or (hpf < 0.42 and near == 0):
		_go_home = true
		retreating = true
		return
	retreating = brain != null and brain.intent == "regroup" and near > 0 and not _killable() \
		and h.position.distance_to(brain.front) > 160.0

## "撤": skills to get away while someone is on him, otherwise straight to the spot; no attacking
func _fall_back(foe_heroes: Array, dest: Vector2) -> void:
	for u in foe_heroes:
		if h.position.distance_to(u.position) < 550.0:
			_do_retreat(foe_heroes, dest)
			return
	_move(dest)

func _do_retreat(foe_heroes: Array, dest := Vector2.INF) -> void:
	var home: Vector2 = g.home_pos(h.team)
	if dest != Vector2.INF:
		home = dest
	elif g.rounds != null:
		# disengage toward the team (or just away from the nearest foe), not all the way home
		var brain = g.brain(h.team)
		var pull: Vector2 = home
		if g.rounds.obj.scored:
			pull = home if _go_home or brain == null else brain.front
		elif brain != null:
			pull = brain.front + (home - brain.front).normalized() * 260.0 * Tune.field
		home = pull
	var away: Vector2 = (home - h.position).normalized()
	var chaser = null
	var cd := 1e9
	for u in foe_heroes:
		var dd: float = h.position.distance_to(u.position)
		if dd < cd:
			cd = dd
			chaser = u
	if chaser != null and cd < 550.0 * Tune.field:
		for s in ["q", "w", "e", "r"]:
			var typ: String = h.sdef[s]["type"]
			var roles := _roles(s)
			if "escape" in roles and typ in ["point", "unit_or_point"] and _ready_skill(s, null):
				if _cast(s, null, h.position + away * _reach(s)) == "":
					cast_lock = 0.6
					return
			# self-save: shield / banish / heal on myself
			if typ == "ally" and ("save" in roles or "heal" in roles) and _ready_skill(s, h):
				if _cast(s, h, h.position) == "":
					cast_lock = 0.5
					return
			# peel the chaser with a disable
			if "disable" in roles and typ in ["unit", "point"] and _ready_skill(s, chaser) and cd < _reach(s) + 40.0:
				if _cast(s, chaser if typ == "unit" else null, chaser.position) == "":
					cast_lock = 0.5
					return
	# terrain: break line of sight behind a pillar / wall instead of running in the open
	# (not when the captain called everybody back: then straight to the spot)
	if dest == Vector2.INF and g.terrain != null and chaser != null and cd < 480.0 * Tune.field and (_cover_end < 0.0 or g.t < _cover_end) and _roll("cover", 2.0) < _aware01():
		var threats := []
		for u in foe_heroes:
			if h.position.distance_to(u.position) < 900.0 * Tune.field:
				threats.append(u.position)
		var cp: Vector2 = g.terrain.best_cover(h.position, threats, 380.0 * Tune.field, home)
		if cp != Vector2.INF:
			if _cover_end < 0.0:
				_cover_end = g.t + 1.8
			if h.position.distance_to(cp) > 20.0:
				h.stat_add("cover_t", react)
			_move(cp)
			return
	_move(home)

# ------------------------------------------------------------ team support (heal / save / buff allies)
func _try_support(foe_heroes: Array, brain) -> bool:
	var allies: Array = g.allies_in(h.team, h.position, 1400.0 * Tune.field)
	if allies.is_empty():
		return false
	var best_s := ""
	var best_u := 0.0
	var best_t = null
	for s in ["r", "q", "w", "e"]:
		var st: Dictionary = h.sdef[s]
		var typ: String = st["type"]
		if typ == "passive":
			continue
		var m := meta(s)
		var roles: Array = m.get("roles", [])
		var is_ult: bool = bool(m.get("ult", false))
		if not ("heal" in roles or "save" in roles or "buff_ally" in roles or "team_heal" in roles):
			continue
		if "team_heal" in roles and typ == "no_target":
			if not _ready_skill(s, null):
				continue
			var missing := 0.0
			var low := 0
			for a in g.allies_in(h.team, h.position, maxf(float(m.get("radius", 600.0)), 300.0)):
				missing += float(a.max_hp) - float(a.hp)
				if float(a.hp) / float(a.max_hp) < 0.45:
					low += 1
			var u0 := 0.0
			if missing > float(m.get("est_heal", 200.0)) * (1.6 if is_ult else 0.9):
				u0 = 50.0 + 25.0 * float(low)
			if is_ult and low < 2 and missing < float(m.get("est_heal", 200.0)) * 2.5:
				u0 = 0.0
			if u0 > best_u:
				best_u = u0
				best_s = s
				best_t = null
			continue
		if typ != "ally":
			continue
		var reach: float = _reach(s)
		for a in allies:
			if not _ready_skill(s, a):
				break
			var dist: float = h.position.distance_to(a.position)
			if dist > reach + 350.0:
				continue
			var hpf: float = float(a.hp) / float(a.max_hp)
			var u := 0.0
			var danger: bool = brain != null and brain.in_danger(a)
			var hurt_recent: bool = g.t - float(a.last_hurt) < 1.5
			if "heal" in roles:
				var miss: float = float(a.max_hp) - float(a.hp)
				if miss > float(m.get("est_heal", 150.0)) * 0.6:
					u = maxf(u, 40.0 + 70.0 * (1.0 - hpf) + (20.0 if hurt_recent else 0.0))
			if "save" in roles:
				var save_hp: float = float(m.get("save_hp", 0.45))
				if hpf < save_hp and (danger or hurt_recent):
					u = maxf(u, 70.0 + 60.0 * (save_hp - hpf))
				elif not is_ult and (danger or (hurt_recent and hpf < 0.8)):
					u = maxf(u, 48.0 + 30.0 * (1.0 - hpf))
				if is_ult and hpf >= save_hp:
					u = 0.0
			if "buff_ally" in roles and not ("save" in roles):
				var at = a.ai.target if a.ai != null else null
				var engaged: bool = at != null and h.valid(at) and a.position.distance_to(at.position) < a.atk_range() + 150.0
				if engaged:
					u = maxf(u, 46.0 + (15.0 if a.role() == "carry" else 0.0))
			if a == h:
				u *= 0.9
			if _mark.get("id", "") == "protect" and a == _mark["unit"]:
				u *= 1.35
			if u > best_u:
				best_u = u
				best_s = s
				best_t = a
	if best_s == "" or best_u < 45.0:
		return false
	var p: Vector2 = best_t.position if best_t != null else h.position
	if _cast(best_s, best_t, p) == "":
		cast_lock = 0.7
		last_cast = best_s
		return true
	return false

# ------------------------------------------------------------ target selection
## D41 decision: how reliably this player spots a foe charging up and reacts (0 at decide_err 0.6, 1 at 0.04)
func _interrupt_read() -> float:
	return clampf(1.0 - (decide_err - 0.04) / 0.56, 0.0, 1.0)

## a ready skill that would interrupt a charge (stun / silence / pull...) reaches this far
func _can_interrupt(dist: float) -> bool:
	for s in ["q", "e", "r", "w"]:
		var st: Dictionary = h.sdef[s]
		if str(st["type"]) in ["passive", "ally"]:
			continue
		var m := meta(s)
		if m.is_empty() or not ("interrupt" in m.get("roles", [])):
			continue
		if _ready_skill(s, null) and dist <= _reach(s) + 60.0:
			return true
	return false

func _pick_target(foes: Array, brain):
	var ward = null
	if not _mark.is_empty():
		var mu = _mark["unit"]
		if _mark["id"] == "protect":
			ward = mu
		elif h.valid(mu) and mu.targetable() and g.visible_to(mu, h.team) and h.position.distance_to(mu.position) <= 1300.0 * Tune.field:
			return mu       # 集火: no second thoughts
	var best = null
	var bs := -1e9
	var peel_t = null
	if brain != null and (h.role() == "tank" or h.role() == "support"):
		var pd := 1e9
		for a in brain.peel:
			if not is_instance_valid(a) or a == h:
				continue
			var dv = brain.peel[a]
			if h.valid(dv) and h.position.distance_to(dv.position) < pd:
				pd = h.position.distance_to(dv.position)
				peel_t = dv
	for u in foes:
		if not u.targetable():
			continue
		var dist: float = h.position.distance_to(u.position)
		if dist > 1300.0 * Tune.field:
			continue
		var s := 0.0
		if bool(u.is_hero):
			s += 100.0
			s += (1.0 - float(u.hp) / float(u.max_hp)) * 100.0
			s -= float(u.hp) * 0.015
			if brain != null and u == brain.focus and _roll("focus") < follow:
				s += 140.0
			if u == peel_t:
				s += 140.0
			if ward != null and u.position.distance_to(ward.position) < 600.0 * Tune.field:
				s += 90.0 if h.role() == "carry" else 200.0
			if u.disabled():
				s += 30.0
			if g.rounds != null and g.rounds.obj.scored and g.rounds.obj.crown == u:
				s += 60.0 * _aware01()
			# D36/D41: an enemy charging a shot / a charge can be interrupted by hard crowd control. Seeing it in time
			# and switching to him is a read: chance 0 .. 1 with the decision attribute
			if str(u.charging) != "" and _roll("interrupt", 0.6) < _interrupt_read() and _can_interrupt(dist):
				s += 220.0
		else:
			s += 25.0 - float(u.hp) * 0.005
		s -= dist * 0.08
		if g.terrain != null and not g.has_los(h.position, u.position):
			s -= 70.0
		if u == target:
			s += 30.0
		if aware_noise > 0.0:
			s += _roll_n(u, aware_noise, 2.5)
		if s > bs:
			bs = s
			best = u
	return best

# ------------------------------------------------------------ offensive skills
func _try_skills(t, foes: Array, brain) -> bool:
	var best_s := ""
	var best_u := 0.0
	var best_tgt = null
	var best_pos := Vector2.ZERO
	var dist: float = h.position.distance_to(t.position)
	var t_hero: bool = bool(t.is_hero)
	var t_disabled: float = t.disable_left() if t_hero else 0.0
	var los: bool = g.has_los(h.position, t.position)
	var committed: bool = _stance == "fight" or brain == null or (brain.engage_ok and _eng_t >= engage_delay) or h.role() == "tank" or dist < h.atk_range() + 60.0
	if not committed and _roll("commit", 3.0) < decide_err * COMMIT_K:
		committed = true   # poor decision making: commits before the frontline is in
	for s in ["r", "q", "w", "e"]:
		var st: Dictionary = h.sdef[s]
		var typ: String = st["type"]
		if typ == "passive" or typ == "ally":
			continue
		if not los and typ != "self":
			continue
		var m := meta(s)
		if m.is_empty():
			continue
		var roles: Array = m.get("roles", [])
		if "team_heal" in roles:
			continue
		if _hold_ground and "gap_close" in roles and dist > h.atk_range() + float(t.radius) + 20.0:
			continue    # holding a spot: no dashing out after someone
		var aim: String = str(m.get("aim", "target"))
		var as_unit: bool = typ == "unit" or (typ == "unit_or_point" and aim == "unit")
		if not _ready_skill(s, t if as_unit else null):
			continue
		var reach: float = _reach(s)
		var rad: float = float(h.kit.skill_radius(s))
		var est: float = float(h.kit.est_damage(s))
		var lead: Vector2 = t.vel * 0.3 if t_hero else Vector2.ZERO
		var err: Vector2 = Vector2.from_angle(rnd.randf() * TAU) * rnd.randf() * aim_err * _aim_k(rad if rad > 0.0 else 0.5 * float(h.sdef[s].get("width", 60.0)), AIM_SKILL) * g.turn(h.team)
		var pos: Vector2 = t.position + lead + err
		var tgt = t if as_unit else null
		var cnt := Vector2(1.0 if t_hero else 0.0, 0.0 if t_hero else 1.0)
		var self_aoe: bool = aim == "self" and rad > 0.0
		if aim == "self":
			pos = h.position
			cnt = _count_in(foes, h.position, rad)
		elif aim == "cluster":
			var bc: Array = _best_cluster(foes, rad, reach + rad * 0.5)
			pos = bc[0]
			cnt = bc[1]
		var u := 0.0
		var in_reach: bool = dist <= reach + rad * 0.6 + 40.0
		if self_aoe:
			in_reach = cnt.x + cnt.y > 0.0
		if "nuke" in roles and in_reach:
			if t_hero:
				u = maxf(u, 40.0 + 60.0 * minf(1.0, est / maxf(float(t.hp) + float(t.barrier), 1.0)))
				if t_disabled > 0.3:
					u += 22.0   # follow up on a disabled target
			elif foes.size() >= 4:
				u = maxf(u, 30.0)
		if "disable" in roles and in_reach and t_hero:
			if t_disabled > 0.5 and _roll("chain") < follow:
				u = maxf(u, 10.0)   # don't stack disables, chain them (bad teamwork stacks them)
			else:
				u = maxf(u, 52.0 + (20.0 if h.role() == "tank" else 0.0))
		if "interrupt" in roles and in_reach and t_hero and str(t.charging) != "":
			u = maxf(u, 95.0)   # interrupt the charge (D36)
		if "gap_close" in roles and dist > h.atk_range() + 120.0 and in_reach and t_hero:
			u = maxf(u, 52.0 if committed else 20.0)
		if "aoe" in roles or self_aoe:
			var need_h: float = float(m.get("min_heroes", 1))
			var need_c: float = float(m.get("min_creeps", 6))
			if aim != "cluster" and aim != "self":
				cnt = _count_in(foes, pos, rad)
			if (cnt.x >= need_h or cnt.y >= need_c) and (self_aoe or h.position.distance_to(pos) <= reach + rad):
				u = maxf(u, 45.0 + 22.0 * cnt.x + 2.0 * cnt.y)
		if "buff_attack" in roles or "buff_self" in roles:
			if dist <= h.atk_range() + float(t.radius) + 120.0:
				u = maxf(u, 55.0)
		if "soft" in roles and in_reach and t_hero:
			u = maxf(u, 42.0)
		if "ult" in roles or bool(m.get("ult", false)):
			var group: float = cnt.x
			if aim != "cluster" and aim != "self":
				group = _count_in(foes, t.position, maxf(rad, 300.0)).x
			var finisher: bool = t_hero and float(t.hp) <= est * 1.2 and float(t.hp) > est * 0.15
			var teamfight: bool = group >= float(m.get("min_heroes", 2))
			if not (finisher or teamfight) or not in_reach:
				u = 0.0
			elif u < 62.0:
				u = 62.0 + 10.0 * group
		if u <= 0.0:
			continue
		if not committed and not ("disable" in roles and h.role() != "carry"):
			u -= 30.0
		var pref: String = str(m.get("prefer_status", ""))
		if pref != "":
			u += (40.0 if _status(t, pref) > 0.0 else -18.0) * combo
		var setup_st: String = str(m.get("setup_status", ""))
		if setup_st != "" and _status(t, setup_st) <= 0.0:
			u += 8.0
		if s != "r" and float(h.cds["r"]) < 3.0 and h.mana - h.sv(s, "mana") < h.sv("r", "mana"):
			u -= 25.0
		if u > best_u:
			best_u = u
			best_s = s
			best_tgt = tgt
			best_pos = pos
	if best_s == "" or best_u < 45.0:
		return false
	# mechanics: a less skilled player hesitates / fumbles the timing (the cast comes a moment later)
	if _roll("hesitate", 0.8) < (1.0 - mech01) * 0.6:
		return false
	if _cast(best_s, best_tgt, best_pos) == "":
		cast_lock = 0.8
		last_cast = best_s
		return true
	return false

# ------------------------------------------------------------ attacking & positioning
func _attack(t, foe_heroes: Array, brain) -> void:
	var dist: float = h.position.distance_to(t.position)
	# kite melee divers
	if not bool(h.def["melee"]) and h.atk_phase == 0 and h.atk_ready > 0.3:
		for u in foe_heroes:
			if bool(u.def["melee"]) and h.position.distance_to(u.position) < 240.0:
				var away: Vector2 = (h.position - u.position).normalized()
				_move(h.position + away * 150.0)
				return
	# backline waits for the frontline before walking into the fight
	var lone_wolf: bool = _roll("lone", 3.0) < lone
	if brain != null and not _no_wait and bool(t.is_hero) and not lone_wolf and (h.role() != "tank" or brain.intent == "setup"):
		var in_range: bool = dist <= h.atk_range() + float(t.radius) + 40.0
		if not in_range and (not brain.engage_ok or brain.intent in ["group", "hold", "setup", "regroup"]):
			var slot: Vector2 = brain.slot(h)
			if h.position.distance_to(slot) > 60.0:
				_move(slot)
			return
	_engage(t)

# ------------------------------------------------------------ the captain's orders (game/orders.gd)
## a stance replaces the objective leash, the roaming and the brush checks ("撤" is the retreat branch in update())
func _follow_stance(foes: Array, foe_heroes: Array, brain) -> void:
	match _stance:
		"fight":
			_no_wait = true
			if target == null:
				_amove(_hunt_point(brain))
			elif not _try_skills(target, foes, brain):
				_attack(target, foe_heroes, brain)
		"gather":
			var p: Vector2 = brain.order_slot(h, "gather")
			_hold_area(g.player.position, p, GATHER_ZONE, GATHER_ZONE, foes, foe_heroes, brain)
		"core":
			var obj: Dictionary = g.objective(h.team)
			var center: Vector2 = obj["pos"] if bool(obj["open"]) else obj["stage"]
			_hold_area(center, brain.order_slot(h, "core"), g.rounds.obj.radius() + 40.0, g.rounds.obj.radius() + CORE_ZONE, foes, foe_heroes, brain)

## "开打" with nobody in sight: to where someone was last seen, otherwise the core
func _hunt_point(brain) -> Vector2:
	var best: Vector2 = g.rounds.obj.pos()
	var bd := 1e9
	for gh in brain.ghosts:
		var p: Vector2 = gh[1]
		var d: float = h.position.distance_to(p)
		if d < bd and d > 100.0:
			bd = d
			best = p
	return best

## the fight belongs around `center`: whoever comes into the zone is fought as usual (skills, dashes, kiting; the focus
## target first), nobody is chased out of it, and with nobody there everyone stands on his slot. (First version: stand
## still and only hit what is in reach. It lost 25 points of win rate: a team that does not move gets kited.)
func _hold_area(center: Vector2, slot: Vector2, inner: float, zone: float, foes: Array, foe_heroes: Array, brain) -> void:
	if h.position.distance_to(center) > zone:
		_guard(slot, target)
		return
	var t = target
	if t == null or t.position.distance_to(center) > zone:
		t = null
		var bd := 1e9
		for u in foes:
			var d: float = h.position.distance_to(u.position)
			if d < bd and u.targetable() and u.position.distance_to(center) <= zone:
				bd = d
				t = u
	if t != null:
		_no_wait = true
		if _try_skills(t, foes, brain):
			return
		# on the spot: fight as usual (kiting may lead a step out of it). Pushed or drawn out of it: walk back in, shooting;
		# only a melee hero steps up to someone, and only when that one is at the spot himself
		var here: bool = h.position.distance_to(center) <= inner - 40.0
		var at_spot: bool = t.position.distance_to(center) <= inner
		var in_reach: bool = h.position.distance_to(t.position) <= h.atk_range() + float(t.radius) + 20.0
		if (here and (at_spot or in_reach)) or (at_spot and bool(h.def["melee"])):
			_attack(t, foe_heroes, brain)
		else:
			_guard(slot, t)
		return
	_hold_ground = true
	if target != null and _reachable(target) and _try_skills(target, foes, brain):
		return
	_guard(slot, target)

## within reach of the basic attack or of a ready offensive skill, without dashing to him
func _reachable(u) -> bool:
	var d: float = h.position.distance_to(u.position) - float(u.radius)
	if d <= h.atk_range() + 20.0:
		return true
	for s in ["q", "w", "e", "r"]:
		var typ: String = h.sdef[s]["type"]
		if typ == "passive" or typ == "ally" or float(h.cds[s]) > 0.0:
			continue
		var roles: Array = _roles(s)
		if "gap_close" in roles or not ("nuke" in roles or "disable" in roles or "aoe" in roles or "soft" in roles):
			continue
		if d <= _reach(s):
			return true
	return false

## is an opponent close to the one being protected? If not, nobody has to stand guard: the team plays on as usual
func _threatened(ward, foe_heroes: Array) -> bool:
	for u in foe_heroes:
		if u.position.distance_to(ward.position) < 600.0 * Tune.field:
			return true
	return false

## "保护" without a stance: stand near the protected one, fight who comes close to him. Tanks and supports do not
## chase anyone further than 500 from him; a carry keeps picking his own fights
func _follow_protect(foes: Array, foe_heroes: Array, brain) -> void:
	var ward = _mark["unit"]
	var t = target
	var free: bool = h.role() == "carry"
	var near_ward: bool = t != null and t.position.distance_to(ward.position) <= 500.0 * Tune.field
	if t != null and (free or near_ward or (h.position.distance_to(ward.position) <= 500.0 * Tune.field and _reachable(t))):
		_no_wait = near_ward or not free
		_hold_ground = not (near_ward or free)
		if not _try_skills(t, foes, brain):
			if near_ward or free:
				_attack(t, foe_heroes, brain)
			else:
				_engage(t)
		return
	_guard(brain.order_slot(h, "protect"), t)

func _roam(brain) -> void:
	if brain != null and _roll("lone", 3.0) < lone:
		# poor teamwork: wanders toward the enemy instead of holding the formation
		var e2 = g.nearest_foe_hero(h.team, h.position)
		if e2 != null:
			_amove(e2.position)
			return
	if brain != null and brain.check_pos != Vector2.INF and brain.intent != "retreat" \
			and (h.role() == "tank" or (h.role() != "support" and _roll("check", 3.0) < 0.3)) and _roll("check_aw", 3.0) < _aware01() + 0.2:
		h.stat_add("brush_check", react)
		_amove(brain.check_pos)
		return
	if brain != null:
		var slot: Vector2 = brain.slot(h)
		if brain.intent in ["fight", "group", "regroup"]:
			_amove(slot)
		else:
			_move(slot)
		return
	var tgt = g.nearest_foe_hero(h.team, h.position)
	if tgt == null:
		_amove(g.arena_center())
	else:
		_amove(tgt.position)

# ------------------------------------------------------------ growth (items only)
## items that answer what hurts us (after a lost round), first one that can still be reached: [tank, others]
const COUNTERS := {"phys": [["plate3b", "plate3d", "plate4b"], ["plate2b", "plate3d"]], "magic": [["coat3a", "coat3c", "coat4a"], ["coat2a", "coat3a"]],
	"heal_pow": ["core3d"], "heal_atk": ["scope3b"], "tanky_pow": ["core3b"], "tanky_atk": ["blade3a", "chip3b"]}
## 1 = adapts its build to the opponent after a lost round (tuning: --ai_b adapt=0 turns it off)
var adapt := 1.0

## round-mode revive decision (game/rounds.gd ai_wants_revive): thinking time and misjudgement grow with a
## poor decision-making attribute (decide_err 0.04 .. 0.6)
func revive_delay() -> float:
	return 0.6 + decide_err * 3.0

func revive_noise() -> float:
	return 0.05 + decide_err * 0.5
var _cover_end := -1.0      # cover is a short break of line of sight per retreat, not a place to camp

## what is killing us: after a lost round, an answer to the damage that dominates what our team has taken so far.
## Returns the next step toward it, "" = nothing to answer (or answered already)
func _counter_item() -> String:
	if adapt <= 0.0 or g.rounds.loss_streak[h.team] <= 0:
		return ""
	var phys := 0.0
	var magic := 0.0
	var foe_heal := 0.0
	var foe_hp := 0.0
	var n_foes := 0
	for a in g.heroes:
		if a.team == h.team:
			phys += float(a.stats.get("taken_phys", 0.0))
			magic += float(a.stats.get("taken_magic", 0.0))
		else:
			foe_heal += float(a.heal_done)
			foe_hp += float(a.max_hp) / g.def_mult(float(a.armor_val()))
			n_foes += 1
	var idx := 0 if h.role() == "tank" else 1
	var total := phys + magic
	var caster: bool = float(h.ST.get("pow", 0.0)) * 40.0 >= float(h.ST.get("dmg_bonus", 0.0)) * 0.5
	var want := []
	if total >= 1500.0 and phys / total >= 0.6:
		want = COUNTERS["phys"][idx]
	elif total >= 1500.0 and magic / total >= 0.6:
		want = COUNTERS["magic"][idx]
	elif foe_heal >= 1200.0 and h.role() != "tank" and (caster or not bool(h.def["melee"])):
		want = COUNTERS["heal_pow" if caster else "heal_atk"]
	elif n_foes > 0 and foe_hp / n_foes > 2000.0 and h.role() == "carry":
		want = COUNTERS["tanky_pow" if caster else "tanky_atk"]
	if want.is_empty():
		return ""
	var fam: String = h.item_of(str(ItemsDB.DB[want[0]]["fam"]))
	if fam != "" and int(ItemsDB.DB[fam]["lv"]) >= (3 if idx == 0 else 2):
		return ""                        # already a real answer in the bag
	for id in want:
		var path: Array = g.item_path(h, str(id))
		if not path.is_empty() and (fam != "" or h.inv.size() < g.SLOTS):
			return str(path[0])
	return ""

## the loser's one full-price sale: the item that helps least against what hurts us and (if possible) just covers the shortfall
func _refund_pick(shortfall: float, fam: String) -> int:
	var best := -1
	var best_c := 1e9
	for i in h.inv.size():
		var id: String = h.inv[i]
		if str(ItemsDB.DB[id]["fam"]) in [fam, "plate", "coat"] or int(ItemsDB.DB[id]["lv"]) > 2:
			continue
		var c: float = g.item_worth(id)
		if c >= shortfall and c < best_c:
			best_c = c
			best = i
	return best

## buy phase: the answer to what hurts first, then along the plan: the first step that can be paid. A step that is nearly
## affordable (60 %) is saved for instead of buying something further down the list
func _shop() -> void:
	if g.rounds == null or g.rounds.phase != "buy":
		return
	var want := _counter_item()
	if want != "":
		var price: float = float(g.shop_price_for(h, want))
		if h.gold < price and h.refund_tokens > 0:
			var idx := _refund_pick(price - h.gold, str(ItemsDB.DB[want]["fam"]))
			if idx >= 0:
				g.sell_for(h, idx)
				h.stat_add("refund_used")
		if h.gold >= price and g.buy_for(h, want, false) == "":
			h.stat_add("counter_buy")
	for i in 12:
		if not _buy_next():
			break

func _buy_next() -> bool:
	# from the third round on he keeps the money for a 买活 back (a first rule of thumb: the AI pass comes later)
	var keep: float = g.rounds.revive_cost(h) if g.rounds.round_n >= 3 and not g.rounds.obj.scored and int(g.rounds.revives_left[h.team]) > 0 else 0.0
	for id in Builds.steps(g, h, Builds.plan_of(h)["list"]):
		var price: float = float(g.shop_price_for(h, id)) + keep
		if h.gold >= price:
			return g.buy_for(h, id, false) == ""
		if h.gold >= price * 0.6:
			return false
	return false

# ============================================================ 3C driver
## The decision code above sets an intent (_move / _amove / _engage / _cast). Every step, _drive() turns it into
## the hero's controller input exactly like a player would: a move direction, an aim point, fire, held keys.
##   mechanics -> aim error of every basic attack (sampled per shot) and how well it strafes
##   reaction  -> how quickly the aim follows the target (aim lag) and dodging (bolts included, see _try_dodge)
var mode := "idle"          # idle | move | amove | attack | guard
var goal := Vector2.ZERO
var goal_unit = null
var _cast_aim := Vector2.ZERO
var _cast_unit = null
var _charge_goal := 1.0
var _charge_unit = null
var _aim_pt := Vector2.ZERO
var _aim_off := Vector2.ZERO
var _last_phase := 0
var _strafe := 1.0
var _strafe_t := 0.0

func _move(p: Vector2) -> void:
	mode = "move"
	goal = p
	goal_unit = null

func _amove(p: Vector2) -> void:
	mode = "amove"
	goal = p
	goal_unit = null

func _engage(u) -> void:
	mode = "attack"
	goal_unit = u

## walk to p, shooting whatever is in range (u first) without stepping after it
func _guard(p: Vector2, u) -> void:
	mode = "guard"
	goal = p
	goal_unit = u

## cast toward a unit or a point; charge skills are held until the wanted charge is reached
func _cast(s: String, tgt, pos: Vector2) -> String:
	var unit_ok: bool = tgt != null and is_instance_valid(tgt) and not tgt.dead
	h.ctl_aim = tgt.position if unit_ok else pos
	_aim_pt = h.ctl_aim
	var err: String = h.press(s)
	if err != "":
		return err
	h.stat_add("cast_" + s)    # batch statistics only (sim_cli --out): which skills the AI actually uses
	_cast_unit = tgt if unit_ok else null
	_cast_aim = pos
	if h.charging == s:
		_charge_unit = tgt if unit_ok and tgt != h else null
		# good mechanics: waits for a fuller charge (but not when the target is about to walk out of reach)
		_charge_goal = clampf(0.55 + 0.45 * mech01 + rnd.randf_range(-0.15, 0.1), 0.3, 1.0)
		h.ctl_hold = true
	return ""

func _steer(p: Vector2) -> void:
	if h.position.distance_to(p) < 10.0:
		h.ctl_move = Vector2.ZERO
		return
	h.ctl_move = (h.steer_point(p) - h.position).normalized()

## where to shoot at u: lead by the projectile flight time (velocity estimate is the target's current one)
func _lead(u, speed: float) -> Vector2:
	var p: Vector2 = u.position
	if speed <= 0.0 or not ("vel" in u):
		return p
	var tt: float = h.position.distance_to(p) / speed
	return p + (u.vel as Vector2) * tt

func _aim_at(p: Vector2, d: float) -> void:
	# reaction: the aim catches up with a time constant ~ half the think interval
	var tau: float = maxf(0.03, react * 0.5)
	_aim_pt = _aim_pt.lerp(p, 1.0 - exp(-d / tau))
	h.ctl_aim = _aim_pt + _aim_off

func _drive(d: float) -> void:
	h.ctl_move = Vector2.ZERO
	h.ctl_fire = false
	# a new swing / shot starts: sample this shot's aim error
	if h.atk_phase == 1 and _last_phase != 1:
		_aim_off = Vector2.from_angle(rnd.randf() * TAU) * sqrt(rnd.randf()) * aim_err * 0.6 * _aim_k(Tune.BOLT_R, AIM_BOLT) * g.turn(h.team)
	_last_phase = h.atk_phase
	if h.casting():
		_aim_at(_cast_unit.position if _cast_unit != null and is_instance_valid(_cast_unit) else _cast_aim, d)
		return
	if h.charging != "":
		var cu = _charge_unit
		var cp: Vector2 = _cast_aim
		if cu != null and is_instance_valid(cu) and not cu.dead:
			var sh_speed := 1500.0
			cp = _lead(cu, sh_speed)
		_aim_at(cp, d)
		var reach: float = _reach(h.charging)
		var leaving: bool = cu != null and is_instance_valid(cu) and h.position.distance_to(cu.position) > reach * 0.9
		h.ctl_hold = h.charge < _charge_goal and not leaving
		if mode == "attack":
			_kite(goal_unit, d)
		elif mode == "guard":
			_steer(goal)
		return
	h.ctl_hold = false
	match mode:
		"move":
			_steer(goal)
			_aim_at(goal, d)
		"amove":
			var f = g.nearest_foe(h.team, h.position, h.atk_range() + 160.0)
			if f != null:
				_shoot(f, d)
				_kite(f, d)
			else:
				_steer(goal)
				_aim_at(goal, d)
		"guard":
			_steer(goal)
			var gu = goal_unit
			if gu == null or not h.is_foe(gu) or h.position.distance_to(gu.position) > h.atk_range() + float(gu.radius):
				gu = g.nearest_foe(h.team, h.position, h.atk_range() + 40.0)
			if gu != null:
				_shoot(gu, d)
			else:
				_aim_at(goal, d)
		"attack":
			var u = goal_unit
			if u == null or not h.is_foe(u):
				mode = "idle"
				return
			_shoot(u, d)
			_kite(u, d)
		_:
			var f2 = g.nearest_foe(h.team, h.position, h.atk_range() + 60.0)
			if f2 != null:
				_shoot(f2, d)

## aim and fire at u when it is worth a shot
func _shoot(u, d: float) -> void:
	var melee: bool = bool(h.def["melee"])
	var dist: float = h.position.distance_to(u.position)
	if melee:
		_aim_at(u.position, d)
		h.ctl_fire = dist <= h.melee_reach() + float(u.hit_r) - 4.0
	else:
		_aim_at(_lead(u, h.proj_speed()), d)
		h.ctl_fire = dist <= h.bolt_reach() * 0.85 and g.has_los(h.position, u.position)

## footwork around a target: melee closes in; ranged holds ~85% of its range and strafes (mechanics)
func _kite(u, d: float) -> void:
	if u == null or not is_instance_valid(u) or u.dead:
		return
	var to: Vector2 = u.position - h.position
	var dist := to.length()
	if bool(h.def["melee"]):
		if dist > h.melee_reach() * 0.7 + float(u.radius):
			_steer(u.position)
		return
	var want: float = h.atk_range() * 0.85
	if dist > h.atk_range() or not g.has_los(h.position, u.position):
		_steer(u.position)
		return
	_strafe_t -= d
	if _strafe_t <= 0.0:
		_strafe_t = rnd.randf_range(0.35, 0.9)
		_strafe = -_strafe if rnd.randf() < 0.7 else _strafe
	var dirn := to / maxf(dist, 1.0)
	var mv: Vector2 = dirn.orthogonal() * _strafe * (0.25 + 0.75 * mech01)
	if dist < want * 0.6:
		mv -= dirn
	elif dist > want * 1.1:
		mv += dirn * 0.6
	h.ctl_move = mv.limit_length(1.0)
	# don't strafe into a wall
	if g.terrain != null and g.terrain.no_ground(h.position + h.ctl_move * 40.0, h.radius):
		_strafe = -_strafe
		h.ctl_move = (dirn.orthogonal() * _strafe).limit_length(1.0)
