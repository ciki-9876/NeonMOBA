extends Node2D
const TokW := preload("res://ui/kit/tok_world.gd")
## Simulation of one match: units, combat, rules, spawning. Runs without any view/UI (headless).
## (split out of the old monolithic main.gd — see docs/架构说明.md)

const C = preload("res://game/consts.gd")
const Unit = preload("res://unit.gd")
const Hero = preload("res://hero.gd")
const HeroAI = preload("res://hero_ai.gd")
const TeamAI = preload("res://team_ai.gd")
const HeroesDB = preload("res://heroes_db.gd")
const ItemsDB = preload("res://items_db.gd")
const Grid = preload("res://view/grid.gd")
const Ring = preload("res://view/ring.gd")
const Rounds = preload("res://game/rounds.gd")
const Profiles = preload("res://game/profiles.gd")
const RunesDB = preload("res://game/runes_db.gd")
const Growth = preload("res://game/league/growth.gd")
const Hands = preload("res://game/hands.gd")
const Orders = preload("res://game/orders.gd")
const Terrain = preload("res://game/terrain.gd")
const Maps = preload("res://game/maps.gd")
const Commentary = preload("res://game/league/commentary.gd")
const Tune = preload("res://game/tuning.gd")
const Builds = preload("res://game/builds.gd")
const Rewind = preload("res://game/rewind.gd")

signal world_cleared
signal match_started
signal match_ended(win: bool)
signal round_started(n: int)
signal round_live(n: int)
signal round_ended(n: int, winner: int, reason: String)

## optional presentation / UI modules (null when running headless)
var vw = null
var hd = null
var shp = null

## fixed simulation step: the match always advances in DT slices, so results only depend on the seed
const DT := 1.0 / 60.0
var seed_used := 0
var next_uid := 0
## round-mode rules (game/rounds.gd); null in the other modes
var rounds = null
var home_x := 1200.0             # how far the spawns are from the middle
var cover_blasts := false        # a wall protects from a blast behind it: blast()
## terrain of the current map (game/terrain.gd); null = open ground (survival / old arena)
var terrain = null
var map_id := ""
## per team: hero uid -> visible to that team (brush), recomputed every step
var _vis := [{}, {}]

# ============================================================ state
var state := C.S.MENU
var mode := C.M.ROUNDS
var paused := false
var rng := RandomNumberGenerator.new()
var TEX := {}
var layer_trails: Node2D
var layer_heroes: Node2D
var player: Hero = null
var heroes: Array = []
var mobs: Array = []              # 双路推塔: soldiers and buildings that stand (game/mob.gd); empty on every other map
var fallen: Array = []            # ... the ones that are gone; freed with the match, somebody may still look at them
## 3C: ranged basic attacks — straight projectiles, not homing: {owner, team, pos, dir, speed, left, dmg, info, r, trail}
var bolts: Array = []
var team0: Array = []
var god := false
var autopilot := false
var sfx_origin := Vector2.INF
# run
var t := 0.0
var shake := 0.0
var hitstop := 0.0
var dead_timer := 0.0
var team_kills := [0, 0]
var first_side := 0               # the team that was built first (setup["first"])
var first_blood := false
var winner := -1
var difficulty := 1
var brains := {}
var last_cfg := {}
var hands = null                  # game/hands.gd: the captain's abilities on the player's own hands (D35)
var hands_ai := false
var orders = null                 # game/orders.gd: the captain's commands to the team mates; null = none in this match
var rewind = null                 # game/rewind.gd: 回合重来 (setup["rewind"] = how often per map); null = not in this match
var last_seen := {}
## display names of team 0 / team 1 (league matches pass the real team names)
var team_names := ["霓虹队", "赤潮队"]
func _slice(path: String, rows: Array) -> void:
	var atlas: Texture2D = load(path)
	var y := 0
	for r in rows:
		var at := AtlasTexture.new()
		at.atlas = atlas
		at.region = Rect2(0, y, r[1] * r[3], r[2])
		TEX[r[0]] = at
		if r[3] == 2:
			var f0 := AtlasTexture.new()
			f0.atlas = atlas
			f0.region = Rect2(0, y, r[1], r[2])
			TEX[r[0] + "_0"] = f0
		y += r[2] + 1

func _load_assets() -> void:
	_slice("res://art/sprites.png", C.ATLAS_ROWS)
	_slice("res://art/sprites2.png", C.ATLAS2_ROWS)
	_slice("res://art/heroes.png", C.HERO_ROWS)
	_slice("res://art/heroes2.png", C.HERO_ROWS2)
	_slice("res://art/heroes3.png", C.HERO_ROWS3)
	_slice("res://art/heroes4.png", C.HERO_ROWS4)
	_slice("res://art/heroes5.png", C.HERO_ROWS5)
	_slice("res://art/heroes6.png", C.HERO_ROWS6)
	if DisplayServer.get_name() != "headless":
		Art.patch(TEX, HeroesDB.HEROES, ItemsDB.ORDER)

# ============================================================ flow
func _clear_world() -> void:
	_init_once()
	next_uid = 0
	for n in heroes:
		if is_instance_valid(n):
			n.queue_free()
	heroes.clear()
	for m in mobs + fallen:
		m.free()
	mobs = []
	fallen = []
	_big_told = -99.0
	_order_a = []
	_order_b = []
	for c in layer_trails.get_children():
		c.queue_free()
	bolts.clear()
	team0.clear()
	Tune.use_pace({})
	C.ARENA_R = C.ARENA_BASE * Tune.field
	player = null
	rounds = null
	hands = null
	orders = null
	rewind = null
	last_seen = {}
	terrain = null
	brains = {}
	autopilot = false
	world_cleared.emit()

func _make_hero(id: String, tm: int, is_player: bool, diff: int) -> Hero:
	var h := Hero.new()
	h.uid = next_uid
	next_uid += 1
	layer_heroes.add_child(h)
	h.setup(self, id, tm, is_player)
	layer_trails.add_child(h.trail)
	heroes.append(h)
	if not is_player:
		var ai := HeroAI.new()
		ai.setup(h, self, diff)
		h.ai = ai
	return h

func _begin_common() -> void:
	t = 0.0
	shake = 0.0
	hitstop = 0.0
	team_kills = [0, 0]
	first_blood = false
	winner = -1
	state = C.S.PLAY
	paused = false
	match_started.emit()
	sfx("levelup", 0.8, -4.0)

## "随机" slots pick a hero for the role the team is still missing (tank / carry / support)
func _fill_random(lst: Array) -> void:
	var have := {}
	for id in lst:
		if id != "":
			have[HeroesDB.HEROES[id]["role"]] = true
	for i in lst.size():
		if lst[i] != "":
			continue
		var want := ""
		for r in ["tank", "support", "carry"]:
			if not have.has(r):
				want = r
				break
		var pool := []
		for id in HeroesDB.ORDER:
			if want == "" or HeroesDB.HEROES[id]["role"] == want:
				pool.append(id)
		var pick: String = str(pool[rng.randi() % pool.size()])
		lst[i] = pick
		have[HeroesDB.HEROES[pick]["role"]] = true

## round-based 3V3 (stage 1 core mode).
## setup (all optional):
##   "profiles": [[p, p, p], [p, p, p]]  players per team (game/profiles.gd); default = from difficulty
##   "runes":    [{hero_id: {rune_id: stacks}}, {...}]   team rune pages (game/runes_db.gd)
##   "human":    false to let the AI play every hero (headless simulation)
##   "first": which team is built first (0; sim/test_sides.gd builds the same match turned by 180° with 1)
##   "player_slot": index of the human-controlled hero in team 0 (default 0)
##   "pace":     trial sizes and speeds of this match {"ms", "gap", "field", "reach", ...} (rules, game/tuning.gd) and {"body", "head", "far"} (only the picture)
##   "rewind":   how many lost rounds of this map may be played again (0 = none, game/rewind.gd)
##   "bench":    [[p...], [p...]] substitutes of each team (league 4 选 3); "captain": pid of the human's captain
func _start_rounds(a: Array, b: Array, diff: int, match_seed := -1, setup := {}) -> void:
	_clear_world()
	reseed(match_seed)
	mode = C.M.ROUNDS
	difficulty = diff
	last_cfg = {"mode": C.M.ROUNDS, "a": a, "b": b, "diff": diff, "setup": setup}
	var pace: Dictionary = setup.get("pace", {})
	Tune.use_pace(pace)
	C.ARENA_R = C.ARENA_BASE * Tune.field
	map_id = str(setup.get("map", Maps.DEFAULT))
	if not Maps.MAPS.has(map_id):
		map_id = Maps.DEFAULT
	terrain = Terrain.new()
	var mdef: Dictionary = map_def()
	if mdef.has("field"):
		C.ARENA_R = maxf(mdef["field"].x, mdef["field"].y)
	terrain.setup(mdef, C.ARENA_R)
	home_x = float(mdef.get("home", 1000.0 * Tune.field))
	cover_blasts = bool(mdef.get("cover", false))
	_vis = [{}, {}]
	var human: bool = bool(setup.get("human", true))
	team_names = setup.get("team_names", ["霓虹队", "赤潮队"])
	var profs: Array = setup.get("profiles", [[], []])
	var runes: Array = setup.get("runes", [{}, {}])
	team_runes = runes
	bench = [(setup.get("bench", [[], []])[0] as Array).duplicate(), (setup.get("bench", [[], []])[1] as Array).duplicate()]
	sub_records = {}
	captain = str(setup.get("captain", ""))
	var pslot: int = int(setup.get("player_slot", 0))
	if int(setup.get("rewind", 0)) > 0:
		rewind = Rewind.new()
		rewind.setup(self, int(setup["rewind"]))
	var first: int = int(setup.get("first", 0))
	first_side = first
	for tm in [first, 1 - first]:
		var ids: Array = a if tm == 0 else b
		for i in ids.size():
			var hid := str(ids[i])
			var is_p: bool = tm == 0 and i == pslot
			var h := _make_hero(hid, tm, is_p and human, diff)
			var tp: Array = profs[tm] if tm < profs.size() else []
			h.profile = tp[i] if i < tp.size() else Profiles.from_difficulty(diff)
			var page: Dictionary = (runes[tm] if tm < runes.size() else {}).get(hid, {})
			var mods: Array = RunesDB.rune_mods(page, hid)
			mods.append_array(Growth.mods_for(h.profile, hid))
			h.apply_mods(mods)
			# GM matched control. Applies equally to both sides, never to a hand-written kit.
			if not setup.get("trial_e", true) and h.sdef["e"].has("rule"):
				h.kit.passive.enabled = false
			if h.ai != null:
				h.ai.apply_profile(h.profile)
				h.plan = rng.randi() % maxi(1, Builds.plans(hid).size())
			var pl: Array = setup.get("plans", [[], []])[tm]        # sim: a fixed plan per hero slot
			if i < pl.size():
				h.plan = int(pl[i])
			if is_p:
				player = h
	hands = null
	hands_ai = bool(setup.get("hands_ai", false))
	if bool(setup.get("hands", false)) and player != null and (human or hands_ai):
		hands = Hands.new()
		hands.setup(setup.get("hands_profile", player.profile), str(player.hid), match_seed if hands_ai else -1)
		_lead_team()
	brains = {}
	for tm in [first, 1 - first]:
		brains[tm] = TeamAI.new()
		brains[tm].setup(self, tm)
	_order_a = team_heroes(first) + team_heroes(1 - first)
	_order_b = team_heroes(1 - first) + team_heroes(first)
	_tick = 0
	team_kills = [0, 0]
	rounds = Rounds.new()
	rounds.setup(self, str(Maps.MAPS[map_id].get("mechanic", "core")))
	rounds.to_win = int(setup.get("to_win", Rounds.ROUNDS_TO_WIN))
	rounds.practice = bool(setup.get("practice", false))
	rounds.foe_hp = float(setup.get("foe_hp", 1.0))
	rounds.revive_free = bool(setup.get("revive_free", false))
	rounds.start_map()
	if bool(setup.get("orders", true)) and not rounds.practice:
		orders = Orders.new()
		orders.setup(self, bool(setup.get("orders_ai", false)))
	if rounds.practice:           # the training dummy: stands still, takes whatever you give it
		for hh in heroes:
			if hh.team == 1:
				hh.ai = null
				hh.hp_mult = 30.0
				hh.recalc()
				hh.hp = hh.max_hp
	_begin_common()
	if not human:
		set_autopilot(true)
	if bool(setup.get("league", false)):
		return   # league matches: the rules are known, keep the screen clean
	toast(rounds.obj.intro(), TokW.T2, 5.0)

# ------------------------------------------------------------ substitutions (league 4 选 3)
var tut_recommend: Array = []     # item ids the shop marks instead of the plan (the tutorial matches: its first two goals)
var bench: Array = [[], []]
var team_runes: Array = [{}, {}]
var sub_records := {}      # pid -> numbers of a player who was substituted out {"team", "hero", "k", "d", "a", "dmg", "heal"}
var captain := ""          # the human's captain (protagonist) pid in league matches

func team_heroes(tm: int) -> Array:
	var out := []
	for h in heroes:
		if h.team == tm:
			out.append(h)
	return out

## everything the result page shows of a hero, since the start of the map
const PARTS := ["atk", "w", "q", "e", "r", "item"]
func _tally(h) -> Dictionary:
	var out := {"k": h.kills, "d": h.deaths, "a": h.assists, "dmg": float(h.stats.get("dmg_hero", 0.0)), "heal": float(h.heal_done),
		"taken": float(h.stats.get("dmg_taken", 0.0)), "by": {}}
	for p in PARTS:
		out["by"][p] = float(h.stats.get("by_" + p, 0.0))
	return out

## the same for the player who plays him now (without what the one before him did)
func numbers_of(h) -> Dictionary:
	return add_numbers(_tally(h), h.get_meta("sub_base", {}), -1.0)

static func add_numbers(x: Dictionary, y: Dictionary, k := 1.0) -> Dictionary:
	var out := x.duplicate(true)
	for q in ["k", "d", "a"]:
		out[q] = int(x.get(q, 0)) + int(k) * int(y.get(q, 0))
	for q in ["dmg", "heal", "taken"]:
		out[q] = float(x.get(q, 0.0)) + k * float(y.get(q, 0.0))
	if x.has("by") or y.has("by"):
		out["by"] = {}
		for p in PARTS:
			out["by"][p] = float((x.get("by", {}) as Dictionary).get(p, 0.0)) + k * float((y.get("by", {}) as Dictionary).get(p, 0.0))
	return out

func can_substitute() -> bool:
	return rounds != null and rounds.phase == "buy" and state == C.S.PLAY

## bench player bi of team tm takes over hero slot si (buy phase only). The hero, its items and gold stay; the new
## player brings his own ability, proficiency and signature ability. The human control follows the captain.
func substitute(tm: int, si: int, bi: int) -> bool:
	if not can_substitute() or bi < 0 or bi >= (bench[tm] as Array).size():
		return false
	var hs := team_heroes(tm)
	if si < 0 or si >= hs.size():
		return false
	var h: Hero = hs[si]
	var out_p: Dictionary = h.profile
	var in_p: Dictionary = bench[tm][bi]
	# the outgoing player's numbers on this map so far
	var oid: String = str(out_p.get("id", ""))
	var rec: Dictionary = numbers_of(h)
	rec["team"] = tm
	rec["hero"] = h.hid
	if sub_records.has(oid):
		rec = add_numbers(rec, sub_records[oid])
	sub_records[oid] = rec
	h.set_meta("sub_base", _tally(h))
	sub_records.erase(str(in_p.get("id", "")))   # coming back in: his earlier numbers continue on the hero
	bench[tm][bi] = out_p
	h.profile = in_p
	var page: Dictionary = (team_runes[tm] if tm < team_runes.size() else {}).get(h.hid, {})
	var mods: Array = RunesDB.rune_mods(page, h.hid)
	mods.append_array(Growth.mods_for(in_p, h.hid))
	h.apply_mods(mods)
	if h.ai != null:
		h.ai.apply_profile(in_p)
	if tm == 0 and captain != "":
		if oid == captain and h == player:
			set_autopilot(true)       # the captain sits down: his old hero is played by the substitute (AI)
		elif str(in_p.get("id", "")) == captain:
			_give_control(h)
	_feed("%s 换人：%s 上场，替下 %s" % [team_names[tm] if tm < team_names.size() else "", str(in_p.get("name", "?")), str(out_p.get("name", "?"))], Color(0.8, 0.9, 1.0))
	return true

func _give_control(h: Hero) -> void:
	if player != null and player != h:
		player.is_player = false
		if player.ai == null:
			var ai := HeroAI.new()
			ai.setup(player, self, maxi(difficulty, 1))
			ai.apply_profile(player.profile)
			player.ai = ai
	player = h
	h.is_player = true
	if hands != null:
		hands.setup(h.profile, str(h.hid))
		_lead_team()
	autopilot = false

## D35: the captain's 决断 sets how fast the team mates follow him. Kept on their AI (hero_ai.gd lead_mult), so it
## survives the profile being read again when the pressure changes. The captain's orders use it too.
func _lead_team() -> void:
	for h2 in heroes:
		if h2.team == player.team and h2.ai != null:
			h2.ai.set_lead(hands.follow if h2 != player else 1.0)

## telegraphed areas and skillshots of the other team, for AI dodging (kit.threats())
func threats_for(tm: int) -> Array:
	var out := []
	for h in heroes:
		if h.team != tm:
			out.append_array(h.kit.threats())
	out.append_array(bolt_threats(tm))
	return out

func map_def() -> Dictionary:
	return Maps.sized(map_id, Tune.field)

## the team objective for the AI brain (round mode); {} when there is none
func objective(tm: int) -> Dictionary:
	return rounds.obj.brief(tm) if rounds != null else {}

func _restart() -> void:
	_start_rounds(last_cfg["a"], last_cfg["b"], int(last_cfg["diff"]), -1, last_cfg.get("setup", {}))

func _end(win: bool) -> void:
	state = C.S.END
	dead_timer = 0.0
	bolts.clear()
	for h in heroes:
		h.ctl_move = Vector2.ZERO
		h.ctl_fire = false
		h.ctl_hold = false
		h.interrupt()
		h.dash = {}
		h.kit.round_reset()
	if win:
		sfx("levelup", 0.7)
	else:
		sfx("boom", 0.8)
		shake = 20.0
	match_ended.emit(win)

# ============================================================ hero API (used by hero.gd, kits and the AI)
func clamp_pos(p: Vector2, r := 16.0) -> Vector2:
	if terrain != null and terrain.field != Vector2.ZERO:
		# out of a wall may mean out of the arena, and back in into the next wall
		return terrain.bound(terrain.push_out(terrain.bound(p, r), r), r)
	if p.length() > C.ARENA_R - r:
		p = p.normalized() * (C.ARENA_R - r)
	if terrain != null:
		p = terrain.push_out(p, r)
	return p

## line of sight between two points (terrain blocks it)
func has_los(a: Vector2, b: Vector2) -> bool:
	return terrain == null or terrain.has_los(a, b)

## does terrain occupy this point? (skillshots stop here)
func blocked_at(p: Vector2) -> bool:
	return terrain != null and terrain.blocked(p, 0.0)

# ------------------------------------------------------------ brush visibility (草丛)
## a hero standing in brush is hidden from the other team, unless one of them is in the same brush
## or very close, or it attacked / cast in the last 1.2 s
## which team the screen shows the world for: the player's, or team 0 (the left side) when spectating
func viewer_team() -> int:
	return player.team if player != null else 0

func visible_to(u, tm: int) -> bool:
	if terrain == null or u.team == tm or not bool(u.is_hero):
		return true
	return bool(_vis[tm].get(u.uid, true))

func _update_vis() -> void:
	if terrain == null:
		return
	for tm in 2:
		var d := {}
		for u in heroes:
			if u.team != tm:
				d[u.uid] = _compute_vis(u, tm)
		_vis[tm] = d

## 3C: a team sees what is inside the vision radius of any of its living heroes (shared vision);
## inside that, brush still hides (see visible_to)
func _compute_vis(u, tm: int) -> bool:
	if u.dead:
		return true
	var in_sight := false
	for v in heroes:
		if v.team == tm and not v.dead and v.position.distance_to(u.position) <= v.vision():
			in_sight = true
			break
	if not in_sight:
		return false
	var b: int = terrain.brush_at(u.position)
	if b < 0 or t - float(u.revealed_t) < 1.2:
		return true
	for v in heroes:
		if v.team == tm and not v.dead and (terrain.brush_at(v.position) == b or v.position.distance_to(u.position) < 150.0):
			return true
	return false

# ------------------------------------------------------------ 3C basic attacks
## foes (any team but tm) whose body touches the swing arc: within reach of p and inside the cone around dir
func foes_in_arc(tm: int, p: Vector2, dir: Vector2, reach: float, arc: float) -> Array:
	var out := []
	for u in foes_in(tm, p, reach):
		var rel: Vector2 = u.position - p
		var dl := rel.length()
		if dl < 1.0:
			out.append(u)
			continue
		# angular half-size of the body widens the cone slightly
		var slack: float = asin(clampf(float(u.hit_r) / dl, 0.0, 1.0))
		if absf(dir.angle_to(rel)) <= arc * 0.5 + slack and has_los(p, u.position):
			out.append(u)
	return out

func spawn_bolt(h, p: Vector2, dir: Vector2, dmg: float, info: Dictionary) -> void:
	bolts.append({"owner": h, "team": h.team, "pos": p, "dir": dir, "speed": h.proj_speed(), "left": h.bolt_reach(),
		"dmg": dmg, "info": info, "r": Tune.BOLT_R, "trail": p, "start": p, "range": h.atk_range(),
		"pierce": int(h.sp().get("pierce", 0)), "hit": []})
	sfx("attack", rng.randf_range(1.1, 1.3), -19.0)

func _update_bolts(d: float) -> void:
	if bolts.is_empty():
		return
	var keep := []
	for b in bolts:
		var p0: Vector2 = b["pos"]
		var step: float = minf(float(b["speed"]) * d, float(b["left"]))
		var p1: Vector2 = p0 + b["dir"] * step
		b["left"] = float(b["left"]) - step
		b["trail"] = p0
		var done := float(b["left"]) <= 0.0
		if terrain != null and terrain.seg_blocked(p0, p1, 0.0):
			p1 = terrain.sweep(p0, p1, 1.0)
			done = true
		var hit = null
		var best := 1e9
		for u in foes_in(int(b["team"]), p0.lerp(p1, 0.5), step * 0.5 + float(b["r"]) + 40.0):
			if (b["hit"] as Array).has(u):
				continue
			var cp: Vector2 = Geometry2D.get_closest_point_to_segment(u.position, p0, p1)
			if touches(u, cp, float(b["r"])):
				var along: float = p0.distance_to(cp)
				if along < best:
					best = along
					hit = u
		if hit != null:
			(b["hit"] as Array).append(hit)
			if int(b["pierce"]) > 0:
				b["pierce"] = int(b["pierce"]) - 1   # 穿甲弹匣: keeps flying through the first target
			else:
				p1 = hit.position
				done = true
			var o = b["owner"]
			if o != null and is_instance_valid(o):
				var far: bool = (b["start"] as Vector2).distance_to(hit.position) > float(b["range"])
				var hinfo: Dictionary = b["info"]
				hinfo["far"] = far
				o.attack_hit(hit, float(b["dmg"]), hinfo)
				if bool(hit.is_hero):
					o.stat_add("atk_hit")
					hit.stat_add("atk_taken")
		b["pos"] = p1
		if not done:
			keep.append(b)
	bolts = keep

## AI: basic-attack projectiles flying at team tm (for dodging), same format as kit threats()
func bolt_threats(tm: int) -> Array:
	var out := []
	for b in bolts:
		if int(b["team"]) != tm:
			out.append({"kind": "shot", "pos": b["pos"], "dir": b["dir"], "w": float(b["r"]) * 2.0, "speed": float(b["speed"]), "left": float(b["left"]), "bolt": true})
	return out

func reveal(u) -> void:
	u.revealed_t = t

## the foes a team can actually see (AI perception, auto-acquire)
func seen_foes(tm: int, p: Vector2, r: float) -> Array:
	var out := []
	for u in foes_in(tm, p, r):
		if visible_to(u, tm):
			out.append(u)
	return out

func home_pos(tm: int) -> Vector2:
	return Vector2(-home_x if tm == 0 else home_x, 0.0)

## the two sides are the same map turned by 180°: +1 for team 0, -1 for team 1 (spawn order, random offsets)
func turn(tm: int) -> float:
	return 1.0 if tm == 0 else -1.0

func arena_center() -> Vector2:
	return Vector2.ZERO

func foes_in(tm: int, p: Vector2, r: float) -> Array:
	var out := []
	for h in heroes:
		if h.team != tm and h.targetable() and p.distance_to(h.position) < r + h.hit_r:
			out.append(h)
	for m in mobs:
		if m.team != tm and m.targetable() and p.distance_to(m.position) < r + m.hit_r:
			out.append(m)
	return out

## ... whom a blast around p reaches: on the maps with "cover" not the ones behind a wall. An ultimate (by = "r") first smashes the breakable walls in the inner half
func blast(tm: int, p: Vector2, r: float, by := "") -> Array:
	if not cover_blasts:
		return foes_in(tm, p, r)
	if by == "r":
		smash(p, r * 0.5)
	var o: Vector2 = terrain.push_out(p, 2.0) if terrain.blocked(p) else p
	return foes_in(tm, p, r).filter(func(u): return terrain.has_los(o, u.position))

func smash(p: Vector2, r: float) -> void:
	if terrain == null or terrain.breaks.is_empty():
		return
	for rc in terrain.smash(p, r):
		var c: Vector2 = (rc as Rect2).get_center()
		sfx("boom", 1.1, -4.0)
		_burst(c, Tok.hdr(TokW.WARN), 26, 320.0)
		add_shake(6.0, null)

## does something half wide (a bolt, a skill shot, a beam) passing through p hit u? The ring counts, but not through a wall
func touches(u, p: Vector2, half: float) -> bool:
	var dd: float = p.distance_to(u.position)
	return dd <= half + float(u.radius) or (dd <= half + float(u.hit_r) and has_los(p, u.position))

func foes_all(tm: int) -> Array:
	var out := []
	for h in heroes + mobs:
		if h.team != tm and h.targetable():
			out.append(h)
	return out

func nearest_foe(tm: int, p: Vector2, max_d: float):
	var best_u = null
	var bd := max_d
	for u in seen_foes(tm, p, max_d):
		var dd: float = p.distance_to(u.position) - u.radius
		if dd < bd:
			bd = dd
			best_u = u
	return best_u

func nearest_foe_hero(tm: int, p: Vector2):
	var best_u = null
	var bd := 1e9
	for h in heroes:
		if h.team == tm or not h.targetable() or not visible_to(h, tm):
			continue
		var dd: float = p.distance_to(h.position)
		if dd < bd:
			bd = dd
			best_u = h
	return best_u

func allies_of(hh) -> Array:
	var out := []
	for h in heroes:
		if h != hh and h.team == hh.team and not h.dead:
			out.append(h)
	return out

func team_focus(tm: int, u) -> int:
	var n := 0
	for h in heroes:
		if h.team != tm or h.dead:
			continue
		if h.ai != null and h.ai.target == u:
			n += 1
	return n

func _team_heroes(tm: int) -> Array:
	var out := []
	for h in heroes:
		if h.team == tm and h.targetable():
			out.append(h)
	return out

func on_hero_cast(h, s: String, p: Vector2, chg := 0.0) -> void:
	if rewind != null:
		rewind.on_cast(h, s, p, chg)

## the random numbers an AI decides with: the match's own, or a stream per AI when rounds can be played again (then one more
## shot of the player does not change everybody's luck)
func ai_rng() -> RandomNumberGenerator:
	if rewind == null:
		return rng
	var r := RandomNumberGenerator.new()
	r.seed = rng.randi()
	return r

func item_chain(h, first, bounces: int, dmg: float) -> void:
	var hit := {}
	var cur = first
	var prev: Vector2 = first.position
	for i in bounces + 1:
		if cur == null:
			break
		hit[cur] = true
		_bolt(prev, cur.position, Color(0.8, 1.8, 2.8))
		if not cur.dead:
			damage(h, cur, dmg, "proc", "magic")
		prev = cur.position
		var nxt = null
		var bd := 500.0
		for o in foes_in(h.team, prev, 500.0):
			if hit.has(o):
				continue
			var dd: float = prev.distance_to(o.position)
			if dd < bd:
				bd = dd
				nxt = o
		cur = nxt
	sfx("zap", rng.randf_range(1.1, 1.4), -10.0, 0.08)

## damage that gets through x points of def / res: 100 / (100 + x); negative values amplify
func def_mult(x: float) -> float:
	return 100.0 / (100.0 + x) if x >= 0.0 else 2.0 - 100.0 / (100.0 - x)

func armor_mult(a: float) -> float:
	return def_mult(a)

func brain(tm: int):
	return brains.get(tm, null)

func allies_in(tm: int, p: Vector2, r: float) -> Array:
	var out := []
	for h in heroes:
		if h.team == tm and not h.dead and p.distance_to(h.position) < r + h.radius:
			out.append(h)
	return out

## skill heals: src is the casting hero (skill power and 支援信标 apply); lifesteal passes src = null
func heal(src, tgt, amount: float) -> void:
	if tgt == null or not is_instance_valid(tgt) or tgt.dead or amount <= 0.0:
		return
	amount *= 1.0 - tgt.buff_v("grievous")
	var by_skill: bool = src != null and is_instance_valid(src) and src.is_hero
	if by_skill:
		if tgt != src and not _splash:
			var sp_k: float = float(src.sp().get("heal_splash", 0.0))
			if sp_k > 0.0:
				_splash_heal(src, tgt, amount * sp_k)
		amount *= src.support_mult()
		on_support(src, tgt)
	var before: float = tgt.hp
	tgt.hp = minf(tgt.max_hp, tgt.hp + amount)
	var done: float = tgt.hp - before
	if src != null and is_instance_valid(src) and src.is_hero:
		src.heal_done += done
		if done >= 1.0:
			_popup(tgt.position + Vector2(0, -tgt.radius - 10.0), "+%d" % int(done), "heal", src.is_player or tgt.is_player, 10.0)

var _splash := false
## 涌动信标: the team mate closest to the healed one gets a share
func _splash_heal(src, tgt, amount: float) -> void:
	var best = null
	for u in allies_in(src.team, tgt.position, 700.0 * Tune.field):
		if u != tgt and u.hp < u.max_hp and (best == null or u.position.distance_to(tgt.position) < best.position.distance_to(tgt.position)):
			best = u
	if best != null:
		_splash = true
		heal(src, best, amount)
		_splash = false

## src has healed or shielded tgt with a skill: 净化信标
func on_support(src, tgt) -> void:
	var gd: Array = src.sp().get("heal_guard", [])
	if not gd.is_empty() and tgt != src:
		tgt.slow = 0.0
		tgt.add_buff("dr", float(gd[1]), float(gd[0]), src)

## forced movement (hooks, vortex pulls). Heroes are carried by their dash; creeps snap.
func displace(u, dest: Vector2, speed: float) -> void:
	if u == null or not is_instance_valid(u) or u.dead:
		return
	if u.is_hero:
		u.start_dash(dest, speed, Callable())
	else:
		u.position = dest

## what a hit is booked under in the result: the basic attack, one of the four skills, or the items
var _by := ""
func _part_of(src, kind: String, is_attack: bool) -> String:
	if is_attack:
		return "atk"
	match kind:
		"skill", "dot": return str(src.skill_now) if src.skill_now != "" else "w"
		"chain", "crit": return "e"            # 霓虹漂移者 超载, 绯刃 处决: passives of the E slot
	return "item"

## the one damage entry point for every source (heroes, creeps, zones, items)
func damage(src, tgt, amount: float, kind: String, dtype := "magic", kb := Vector2.ZERO, is_attack := false) -> float:
	if tgt == null or not is_instance_valid(tgt) or tgt.dead or tgt.invuln > 0.0:
		return 0.0
	var src_hero: bool = src != null and is_instance_valid(src) and src.is_hero
	var a := amount
	var skill_dmg: bool = kind in ["skill", "dot", "chain"]
	var spx: Dictionary = src.sp() if src_hero else {}
	if kind != "guard":
		_by = _part_of(src, kind, is_attack) if src_hero else ""
	var part_of := _by
	if src_hero and skill_dmg:
		a *= src.pow_mult() * src.skill_amp()
		var op: Array = spx.get("opener", [])
		if not op.is_empty() and float(tgt.hp) > float(tgt.max_hp) * float(op[0]):
			a *= 1.0 + float(op[1])
	var raw := a
	if dtype == "phys":
		a *= def_mult(tgt.armor_val())
	elif dtype == "magic":
		var mr: float = tgt.mr_val()
		a *= def_mult(mr * (1.0 - float(spx.get("magic_pen", 0.0))) if mr > 0.0 else mr)
	if kind != "burn":                          # burn is a share of damage that has been through all of this already
		a *= tgt.dmg_taken_mult()
	if src_hero and not kind in ["burn", "guard"]:
		a *= 1.0 + src.buff_v("might")          # 场地道具 强攻
	if src_hero and tgt.is_hero and src.team != tgt.team and rounds != null and not kind in ["burn", "guard"]:
		a *= rounds.last_stand(src.team)       # D47: the outnumbered side hits harder and takes less
	if src_hero and kind == "skill" and tgt.is_hero:
		var gv: Array = spx.get("grievous", [])
		if not gv.is_empty():
			tgt.add_buff("grievous", float(gv[1]), float(gv[0]), src)
		# 相位涂层: a skill hit raises a shield before the damage lands, then the shield has to recharge
		var ssh: float = float(tgt.sp().get("spell_shield", 0.0))
		if ssh > 0.0 and not tgt.spell_shield_used:
			tgt.spell_shield_used = true
			tgt.spell_shield_cd = float(tgt.sp().get("shield_cd", 9999.0))
			tgt.add_barrier(ssh, 4.0)
		var ad: Array = tgt.sp().get("adapt", [])
		if not ad.is_empty():
			tgt.adapt_n = mini(int(ad[1]), tgt.adapt_n + 1)
			tgt.adapt_t = 6.0
	# 守护电池: a share is taken off, a team mate close by takes half of that share (never passed on again)
	if kind != "guard" and tgt.is_hero and tgt.guard_by != null and is_instance_valid(tgt.guard_by) and not tgt.guard_by.dead:
		var part: float = a * tgt.guard_v
		a -= part
		damage(src, tgt.guard_by, part * 0.5, "guard", "pure")
	# 反应装甲: a share of a basic attack goes back
	if is_attack and src_hero and tgt.is_hero and float(tgt.sp().get("thorns", 0.0)) > 0.0:
		damage(tgt, src, raw * float(tgt.sp()["thorns"]), "thorns", "magic")
	if not tgt.is_hero:                         # a soldier or a building (game/mob.gd)
		a = tgt.take(src, a, is_attack)
		if src_hero and src.is_player and a >= 1.0 and not kind in ["dot", "burn", "heat"]:
			_popup(tgt.position + Vector2(0, -tgt.radius), str(int(a)), "crit" if kind == "crit" else "set", true, 12.0)
		return a
	if tgt.barrier > 0.0:
		var absorbed: float = minf(a, tgt.barrier)
		tgt.barrier -= absorbed
		if tgt.barrier <= 0.0 and absorbed > 0.0:
			tgt.kit.on_shield_broken(src)
		a -= absorbed
		if a <= 0.0:
			tgt.flash = 0.04
			return 0.0
	var show: bool = kind not in ["dot", "enemy", "burn", "heat", "thorns", "guard"] and src_hero and src.is_player
	if tgt.is_player and not show and kind not in ["dot", "enemy"] and a >= 1.0:
		_popup(tgt.position + Vector2(0, -tgt.radius), "-%d" % int(a), "hurt", true, 12.0)
	if show:
		var ls := "set"
		var txt := str(int(a))
		if kind == "skill": ls = "skill_" + str(src.role())
		elif kind == "chain" or kind == "proc": ls = "chain"
		elif kind == "crit":
			ls = "crit"
			txt += "!"
		_popup(tgt.position + Vector2(0, -tgt.radius), txt, ls, true, 12.0)
	if tgt.is_hero:
		if tgt.god or (tgt.is_player and god):
			return 0.0
		tgt.hp -= a
		tgt.stat_add("dmg_taken", a)
		tgt.stat_add("taken_" + dtype, a)
		if src_hero:
			src.stat_add("dmg_hero", a)
			src.stat_add("by_" + part_of, a)
			var vamp: float = float(spx.get("spell_vamp", 0.0))
			if vamp > 0.0 and skill_dmg:
				heal(null, src, a * vamp)
			var bn: float = float(spx.get("burn", 0.0))
			if bn > 0.0 and skill_dmg:
				var left: float = float(tgt.burn["dps"]) * float(tgt.burn["t"]) if not tgt.burn.is_empty() else 0.0
				tgt.burn = {"dps": (left + a * bn) / 3.0, "t": 3.0, "src": src}
			var ab: float = float(tgt.sp().get("absorb", 0.0))
			if ab > 0.0 and skill_dmg:
				tgt.regen_buffs.append({"hp": a * ab * 0.5, "t": 2.0})
			var bf = brain(src.team)
			if bf != null and bf.focus == tgt:
				src.stat_add("focus_dmg", a)
		tgt.log_damage(src)
		if tgt.is_hero and t - tgt.last_hurt > 3.0:
			tgt.engage_t = t   # start of this fight for the TTK measure (first hit after 3 s without damage)
		tgt.last_hurt = t
		var ll: Array = tgt.sp().get("lifeline", [])
		if not ll.is_empty() and not tgt.lifeline_used and tgt.hp > 0.0 and tgt.hp < tgt.max_hp * float(ll[0]):
			tgt.lifeline_used = true
			tgt.regen_buffs.append({"hp": tgt.max_hp * float(ll[1]) / 3.0, "t": 3.0})
			_popup(tgt.position + Vector2(0, -60), "急救", "heal", tgt.is_player)
			sfx("mend", 1.1, -4.0)
		if not kind in ["dot", "burn", "heat", "guard"]:
			tgt.flash = 0.1
			if kind in ["skill", "crit"]:
				hit_stop(0.05, tgt.position)
		if tgt.is_player and tgt.hurt_cd <= 0.0 and not kind in ["dot", "burn", "heat", "guard"]:
			tgt.hurt_cd = 0.35
			sfx("hurt", rng.randf_range(0.9, 1.1), -8.0)
			if a > tgt.max_hp * 0.04:
				_flash(Color(1.0, 0.1, 0.25, 0.1 + minf(0.2, a / tgt.max_hp)))
				shake = maxf(shake, 5.0)
		if tgt.hp <= 0.0:
			_hero_died(tgt, src)
		return a
	return 0.0

# ============================================================ hero death & arena rules
func _hero_died(v, killer) -> void:
	if v.dead:
		return
	v.hp = 0.0
	if rewind != null:
		rewind.on_down(v)
	var c: Color = Tok.hdr(v.team_color())
	hit_stop(0.12, v.position, true)
	if vw != null:
		vw.add_shake(9.0, v)
	if not skill_fx(v, "", "down", v.position):
		_burst(v.position, c, 50, 480.0, 0.9, 4.0)
		_ring(v.position, 20, 360, 0.7, c, 10)
	sfx("boom", 0.9, -4.0)
	v.die()
	v.deaths += 1
	v.stat_add("ttk_sum", t - v.engage_t)
	v.stat_add("ttk_n")
	v.streak = 0
	var k = null
	if killer != null and is_instance_valid(killer) and killer.is_hero and killer.team != v.team:
		k = killer
	var helpers := []
	var newest := -1.0
	for key in v.dmg_log:
		var entry: Array = v.dmg_log[key]
		var hh = entry[0]
		if not is_instance_valid(hh) or t - float(entry[1]) > 12.0:
			continue
		if k == null and float(entry[1]) > newest:
			newest = float(entry[1])
		if hh != k:
			helpers.append(hh)
	if k == null and not helpers.is_empty():
		for hh in helpers:
			if float(v.dmg_log[hh.get_instance_id()][1]) >= newest:
				k = hh
		helpers.erase(k)
	v.dmg_log = {}
	var kt: int = 1 - int(v.team)
	team_kills[kt] += 1
	if k != null:
		k.kills += 1
		k.streak += 1
	for hh in helpers:
		hh.assists += 1
	if k != null:
		k.on_takedown()
	for hh in helpers:
		hh.on_takedown()
	rounds.on_hero_killed(v, k, helpers)
	_kill_feed(v, k, kt)

func _announce_revive(h) -> void:
	var n: String = str(team_names[h.team]).trim_suffix("队")
	if hd != null and hd.bc_watch:
		hd.comment(Commentary.revive(n, hd.cname(h), int(rounds.revives_left[h.team])))
	_feed("%s %s 买活（%d 秒后归队，全队剩余 %d 次）" % [n, ("你" if h.is_player and not autopilot else h.display_name()), int(rounds.REVIVE_TIME), int(rounds.revives_left[h.team])],
		Color(0.6, 1.8, 1.2) if h.team == 0 else Color(1.8, 1.0, 0.6))

## somebody has picked up a 场地道具 (game/rounds.gd)
const PACK_COL := {"heal": Color("6ff0a0"), "mana": Color("5fa8ff"), "might": Color("ff6a5c"), "haste": Color("8ff4ff"), "guard": Color("d9d3ff")}
func _announce_pack(h, p: Dictionary) -> void:
	var c: Color = PACK_COL[p["kind"]]
	var mine: bool = h.is_player and not autopilot
	_burst(p["pos"], c, 16, 220.0)
	_ring(p["pos"], 20.0, 130.0, 0.4, c, 6)
	sfx("pickup", 1.0 if mine else 0.85, -3.0 if mine else -14.0)
	var def: Dictionary = rounds.PACK_KINDS[p["kind"]]
	_popup(h.position + Vector2(0, -50), str(def["name"]), "big" if mine else "gold", mine)
	if mine:
		toast("%s：%s" % [def["name"], def["text"]], TokW.T1, 2.5)

## the energy orb (game/rounds.gd): what = "spawn" | "taken" | "denied", tm = the side it is about
func _announce_orb(what: String, tm: int, p: Vector2) -> void:
	var mine: bool = tm == (player.team if player != null else 0)
	var col: Color = Tok.hdr(TokW.WARN)
	_ring(p, 30, 240, 0.6, col, 8)
	match what:
		"spawn":
			sfx("rune", 1.2)
			toast("能量球出现在我们这一侧！捡起它，队友当场回到战场" if mine else "对手那侧出现了能量球，抢掉它！", TokW.WARN, 3.0)
			_feed("能量球出现", col)
		"taken":
			sfx("levelup", 1.1)
			_burst(p, col, 24, 260.0)
			_feed("%s 捡到能量球，队友当场归队" % str(team_names[tm]).trim_suffix("队"), col)
		"denied":
			sfx("rune", 0.8)
			_feed("%s 抢走了能量球" % str(team_names[tm]).trim_suffix("队"), col)

## 乱战 (game/objectives/throne.gd). what = "point" | "crown_down" | "crown" | "drop" | "opened" | "overtime"; tm = the side it is about
func announce_brawl(what: String, tm: int, h, p := Vector2.ZERO, text := "") -> void:
	var gold: Color = Tok.hdr(TokW.WARN)
	var side: String = str(team_names[tm]).trim_suffix("队") if tm >= 0 else ""
	match what:
		"point", "crown_down":
			_popup(h.position + Vector2(0, -60), "+%d 分" % (2 if what == "crown_down" else 1), "big", true)
			if what == "crown_down":
				sfx("levelup", 0.9, -2.0)
				_feed("%s 击倒了戴王冠的 %s，得 2 分" % [side, h.display_name()], gold)
				if hd != null:
					hd.comment("王冠掉了！%s 一口气拿下 2 分。" % side)
		"crown":
			sfx("rune", 0.9)
			_ring(h.position, 30, 240, 0.6, gold, 8)
			var me: bool = h.is_player and not autopilot
			toast("你戴上了王冠，对手击倒你得 2 分" if me else "%s 的 %s 戴上了王冠，击倒他得 2 分" % [side, h.display_name()], TokW.WARN, 3.0)
			if hd != null:
				hd.comment("%s 领先不少，%s 戴上了王冠。" % [side, hd.cname(h)])
		"drop":
			sfx("warning", 1.1, -4.0)
			toast("空投 %d 秒后落在%s通道" % [int(rounds.obj.DROP_FALL), "上方" if p.y < 0.0 else "下方"], TokW.WARN, 3.0)
			if hd != null:
				hd.comment("空投来了，落点在%s通道。" % ("上方" if p.y < 0.0 else "下方"))
		"opened":
			sfx("levelup", 1.15)
			_burst(p, gold, 26, 280.0)
			_feed("%s 的 %s 打开空投：%s" % [side, h.display_name(), text], gold)
			if h.is_player and not autopilot:
				toast("空投：%s" % text, TokW.WARN, 3.5)
		"overtime":
			sfx("warning", 0.9)
			_announce(rounds.obj.overtime_words(), Color(1.0, 0.85, 0.3), 2.0)

## 移动据点 (game/objectives/zone.gd). what = "open" | "warn" | "moved"; name / p = the point it is about
func announce_zone(what: String, name: String, p: Vector2) -> void:
	var gold: Color = Tok.hdr(TokW.WARN)
	match what:
		"open":
			_announce("「%s」据点亮起" % name, Color(1.0, 0.85, 0.3), 1.6)
		"warn":
			sfx("warning", 1.1, -6.0)
			toast("%d 秒后换到「%s」据点" % [int(rounds.obj.WARN), name], TokW.WARN, 3.0)
			if hd != null:
				hd.comment("下一个据点在「%s」，该动身了。" % name)
		"moved":
			sfx("rune", 0.9)
			_ring(p, 40, rounds.obj.radius(), 0.6, gold, 8)
			_announce("据点换到「%s」" % name, Color(1.0, 0.85, 0.3), 1.6)

## 双路推车 (game/objectives/rails.gd): a cart has passed a third of its way
func announce_rails(tm: int, third: int) -> void:
	var mine: bool = tm == viewer_team()
	sfx("rune", 1.1 if mine else 0.85, -3.0)
	var words := "走完三分之%s" % ["", "一", "二"][third]
	toast(("我方小车%s" if mine else "对手的小车%s，去拦住它") % words, TokW.WARN, 2.5)
	if hd != null:
		hd.comment("%s 的车%s了。" % [str(team_names[tm]).trim_suffix("队"), words])

## 充能战 (game/objectives/charge.gd). what = "pick" | "load" | "fire" | "steal"; n = how many he carries / has put in / the score
func announce_charge(what: String, tm: int, h, p: Vector2, n: int) -> void:
	var mine: bool = tm == viewer_team()
	var side: String = str(team_names[tm]).trim_suffix("队")
	var own: bool = h != null and h.is_player and not autopilot
	match what:
		"pick":
			sfx("pickup", 0.9 + 0.12 * n, -4.0 if own else -15.0)
			_popup(h.position + Vector2(0, -50), "电池 %d/%d" % [n, rounds.obj.CARRY], "gold", own)
		"load":
			sfx("fuse", 1.1, -5.0 if mine else -10.0)
			_popup(p + Vector2(0, -70), "+%d 节" % n, "big", true)
		"fire":
			sfx("boom", 0.75, 0.0)
			add_shake(10.0, null)
			_ring(p, 30, 320, 0.5, Tok.hdr(TokW.WARN), 10)
			_announce("%s开炮！  %d : %d" % ["我方" if mine else "对手", int(rounds.score[0]), int(rounds.score[1])], Color(1.0, 0.85, 0.3) if mine else Color(2.0, 0.55, 0.55), 1.6)
			if hd != null:
				hd.comment("%s 的大炮响了，%d 比 %d。" % [side, int(rounds.score[0]), int(rounds.score[1])])
		"steal":
			sfx("zap", 0.9, -3.0)
			_feed("%s 的 %s 拔走一节电池" % [side, h.display_name()], Tok.hdr(TokW.WARN))
			if not mine:
				toast("有人在拔我方大炮的电池！", TokW.LOSE, 2.5)

var _drop_told := -99.0
## 空投大乱斗 (game/objectives/crates.gd). what = "drop" (text = "pair" | "big") | "opened" (tm, h did it, text = what was in it); points and
## the crown: announce_brawl
func announce_crates(what: String, tm: int, h, p: Vector2, text: String) -> void:
	var gold: Color = Tok.hdr(TokW.WARN)
	match what:
		"drop":
			sfx("warning", 1.1, -7.0)
			if t < _drop_told or t - _drop_told > 45.0:          # the line under the clock says it every time
				_drop_told = t
				toast("%d 秒后%s" % [int(rounds.obj.WARN), "中间落下大空投" if text == "big" else "上下各落一个空投"], TokW.WARN, 3.0)
			if hd != null:
				hd.comment("大空投要落在正中间了！" if text == "big" else "上下两边都有空投，得分兵。")
		"opened":
			sfx("levelup", 1.15, 0.0 if tm == viewer_team() else -6.0)
			_burst(p, gold, 26, 280.0)
			_feed("%s 的 %s 打开空投：%s" % [str(team_names[tm]).trim_suffix("队"), h.display_name(), text], gold)
			if h.is_player and not autopilot:
				toast("空投：%s" % text, TokW.WARN, 3.5)

var _big_told := -99.0
## 双路推塔 (game/objectives/towers.gd). what = "tower" | "base" (has fallen, tm = who did it) | "big" (tm sends one) | "shot"
func announce_towers(what: String, tm: int, p: Vector2, l: int) -> void:
	var mine: bool = tm == viewer_team()
	var side: String = str(team_names[tm]).trim_suffix("队")
	match what:
		"shot":
			sfx_origin = p
			sfx("shoot", 0.7, -12.0, 0.05)
			sfx_origin = Vector2.INF
		"big":
			var w: String = rounds.obj.lane_word(tm, l)
			if mine:
				_popup(p, "%s多一个大兵" % w, "gold", true)
				if hd != null and t - _big_told > 45.0:         # the first time in a while in words
					_big_told = t
					toast("%s的小兵推到了塔下，这一波多一个大兵" % w, TokW.WARN, 2.5)
		"tower", "base":
			sfx("boom", 0.7, 1.0)
			add_shake(14.0, null)
			_ring(p, 30, 420, 0.7, Tok.hdr(TokW.WARN), 12)
			_burst(p, Tok.hdr(TokW.WARN), 60, 520.0, 0.9, 4.0)
			var it: String = "塔" if what == "tower" else "基地"
			_announce(("拆掉一座塔！" if mine else "我方一座塔倒了") if what == "tower" else ("拆掉基地！" if mine else "我方基地倒了"), Color(1.0, 0.85, 0.3) if mine else Color(2.0, 0.55, 0.55), 1.8)
			if what == "tower":
				toast("对手的基地可以打了" if mine else "我方基地没有保护了", TokW.WARN if mine else TokW.LOSE, 3.0)
			if hd != null:
				hd.comment("%s 拆掉了对手的%s！" % [side, it])

## one side has scored a second at the point
func zone_tick(tm: int, p: Vector2) -> void:
	if tm == viewer_team():
		_popup(p + Vector2(0, -40), "+1", "gold", true)

## a hero stands at the throne: his gold of this second
func throne_tick(h, gold: float) -> void:
	if h.is_player or (hd != null and hd.bc_watch):
		_popup(h.position + Vector2(0, -34), "+%d" % int(gold), "gold", true)

func _kill_feed(v, k, kt: int) -> void:
	var kname: String = k.display_name() if k != null else "环境"
	var who_k: String = ("你" if k != null and k.is_player else kname)
	var who_v: String = ("你" if v.is_player else v.display_name())
	var fc := Color(0.5, 1.6, 1.8) if kt == 0 else Color(2.0, 0.55, 0.55)
	var n0: String = str(team_names[0]).trim_suffix("队")
	var n1: String = str(team_names[1]).trim_suffix("队")
	if hd != null:
		hd.kill_entry(k, v)
	if vw != null:
		vw.on_knockout(v.position)
	if hd != null and hd.bc_watch:
		if k != null:
			hd.comment(Commentary.kill(n0 if kt == 0 else n1, hd.cname(k), hd.cname(v), str(k.display_name()), int(k.streak), not first_blood, team_kills[0] + team_kills[1]))
			# M4-6 外赛区宿敌: every other kill of a rival star, the commentary quotes them
			var rq: Array = Commentary.rival_quotes(str(k.profile.get("id", "")))
			if not rq.is_empty() and (team_kills[0] + team_kills[1]) % 2 == 1:
				hd.comment("%s：「%s」" % [str(k.profile.get("name", "")), str(rq[(team_kills[0] + team_kills[1]) / 2 % rq.size()])])
		else:
			hd.comment(Commentary.fall(hd.cname(v)))
	if not first_blood:
		first_blood = true
		_announce("第一滴血！", Color(1.0, 0.3, 0.35), 1.4)
	elif k != null and k.streak in [3, 5, 7]:
		_announce({3: "%s 势不可挡！", 5: "%s 主宰比赛！", 7: "%s 超神了！"}[k.streak] % who_k, fc, 1.4)
	if v.is_player:
		_flash(Color(0.6, 0.0, 0.1, 0.35))
		shake = 14.0

## the share of the push a takes. Opponents block each other: the one who walks into the other gives way (Tune.block); friends
## and two who both walk (or both stand) share it
func _gives_way(a, b) -> float:
	if a.team == b.team or Tune.block <= 0.5:
		return 0.5
	var to: Vector2 = (b.position - a.position).normalized()
	var ia: bool = a.ctl_move.dot(to) > 0.25 and not a.has_buff("root") and a.stun <= 0.0
	var ib: bool = b.ctl_move.dot(-to) > 0.25 and not b.has_buff("root") and b.stun <= 0.0
	return 0.5 if ia == ib else (Tune.block if ia else 1.0 - Tune.block)

## all pushes are worked out from where everybody stands and applied together: pair after pair, the result would depend on
## the order of the list, and with it on the side a team plays on (sim/test_sides.gd)
func _separate_heroes() -> void:
	var push := []
	for a in heroes:
		var v := Vector2.ZERO
		if not a.dead and a.dash.is_empty():
			for mates in [true, false]:            # friends first, then the others: the same sum for both teams, to the last bit
				for b in heroes:
					if b == a or (b.team == a.team) != mates or b.dead or not b.dash.is_empty():
						continue
					var dv: Vector2 = a.position - b.position
					var dl := dv.length()
					var minl: float = (a.radius + b.radius) * Tune.HERO_GAP * Tune.gap_k
					if dl >= minl:
						continue
					# one on top of the other (a dash that ends on its target): the direction would be a rounding error, so
					# each goes back to his own side, and of two friends the later one in the list gives way backwards
					var away: Vector2 = dv / dl if dl > 1.0 else Vector2.LEFT * turn(a.team) * (1.0 if mates and a.uid > b.uid or not mates else -1.0)
					v += away * (minl - dl) * _gives_way(a, b)
		push.append(v)
	for k in heroes.size():
		if push[k] != Vector2.ZERO:
			heroes[k].position = clamp_pos(heroes[k].position + push[k], heroes[k].radius)

# ============================================================ survival timeline & spawning
# ============================================================ creeps (survival)
func _apply_auras() -> void:
	for h in heroes:
		h.ac_v = 0.0
		h.shiva_v = 0.0
		h.mire = 0.0
		h.guard_by = null
		for k in h.aur:
			h.aur[k] = 0.0
	for h in heroes:
		if h.dead: continue
		var x: Dictionary = h.sp()
		var aura: Array = x.get("as_aura", [])
		if not aura.is_empty():
			for u in foes_in(h.team, h.position, float(aura[1])):
				u.shiva_v = maxf(u.shiva_v, float(aura[0]))
		var sl: Array = x.get("slow_aura", [])
		if not sl.is_empty():
			for u in foes_in(h.team, h.position, float(sl[1])):
				u.mire = maxf(u.mire, float(sl[0]))
		var au: Dictionary = x.get("aura", {})
		var gv: float = float(x.get("guard_ally", 0.0))
		if au.is_empty() and gv <= 0.0: continue
		for u in heroes:
			if u.team != h.team or u.dead: continue
			var dd: float = u.position.distance_to(h.position)
			if dd <= 700.0 * Tune.field:
				for k in au:
					u.aur[k] = maxf(float(u.aur[k]), float(au[k]))
			if gv > 0.0 and u != h and dd <= 600.0 * Tune.field and (u.guard_by == null or gv > u.guard_v):
				u.guard_by = h
				u.guard_v = gv

# ============================================================ projectiles & zones
# ============================================================ shop & inventory (works for any hero)
## Items are trees (items_db.gd, docs/design/装备分叉升级.md): a hero carries at most one item of a family and moves up its tree.
const SLOTS := 6

## what is missing on the way from what the hero wears to this node, lowest first; [] = he has it or stands on another branch
func item_path(h, id: String) -> Array:
	var have: String = h.item_of(str(ItemsDB.DB[id]["fam"]))
	var out := []
	var cur := id
	while cur != "" and cur != have:
		out.push_front(cur)
		cur = str(ItemsDB.DB[cur]["from"])
	return out if cur == have else []

## can this node still be reached (or is it on the way already taken)?
func item_open(h, id: String) -> bool:
	return h.item_of(str(ItemsDB.DB[id]["fam"])) == id or not item_path(h, id).is_empty()

func shop_price_for(h, id: String) -> int:
	var c := 0
	for x in item_path(h, id):
		c += int(ItemsDB.DB[x]["step"])
	return c

## what an item in the bag has cost altogether
func item_worth(id: String) -> float:
	return float(ItemsDB.DB[id]["cost"])

func sell_cheapest(h) -> void:
	var bi := -1
	var bc := 1e9
	for i in h.inv.size():
		var c := item_worth(h.inv[i])
		if c < bc:
			bc = c
			bi = i
	if bi >= 0:
		sell_for(h, bi)

## buys the node and everything still missing below it. Returns "" on success, otherwise the reason.
## free: outside the buy phase (the supply crate of 乱战)
func buy_for(h, id: String, verbose: bool, free := false) -> String:
	if not ItemsDB.DB.has(id):
		return "没有这件装备"
	var it: Dictionary = ItemsDB.DB[id]
	if rounds != null and not free:
		var why: String = rounds.shop_block_reason()
		if why != "":
			return why
	var have: String = h.item_of(str(it["fam"]))
	var path := item_path(h, id)
	if path.is_empty():
		if have == id:
			return "已经有了"
		if int(ItemsDB.DB[have]["lv"]) > int(it["lv"]) and _above(have, id):
			return "已经升过这一级了"
		return "这件装备已经选了另一个方向（可以先出售，再重新买）"
	if have == "" and h.inv.size() >= SLOTS:
		return "六个格子满了（右键物品可出售）"
	var cost: int = shop_price_for(h, id)
	if h.gold < float(cost):
		return "金钱不足（还差 %d）" % int(ceil(cost - h.gold))
	if not free:
		h.undo.append([h.inv.duplicate(), h.gold, h.refund_tokens, h.fresh.duplicate()])
		if rounds != null:
			h.fresh[str(it["fam"])] = float(h.fresh.get(str(it["fam"]), 0.0)) + float(cost)
	h.gold -= float(cost)
	if have == "":
		h.inv.append(id)
	else:
		h.inv[h.inv.find(have)] = id
	h.recalc()
	if verbose:
		sfx("rune" if int(it["lv"]) > 1 else "pickup", 1.0 + 0.08 * int(it["lv"]), -6.0)
		toast(("升级到 %d 级：%s" % [int(it["lv"]), it["name"]]) if have != "" else "购买 %s" % it["name"], Color(1.0, 0.85, 0.3), 2.5)
	return ""

func _above(top: String, id: String) -> bool:
	var cur := top
	while cur != "":
		if cur == id:
			return true
		cur = str(ItemsDB.DB[cur]["from"])
	return false

## takes back the last purchase or sale of this buy phase
func undo_for(h) -> bool:
	if h.undo.is_empty() or (rounds != null and rounds.shop_block_reason() != ""):
		return false
	var u: Array = h.undo.pop_back()
	h.inv = u[0]
	h.gold = float(u[1])
	h.refund_tokens = int(u[2])
	h.fresh = u[3]
	h.recalc()
	return true

## the part of its price that was paid in an earlier round
func _old_part(h, id: String) -> float:
	return maxf(0.0, item_worth(id) - float(h.fresh.get(str(ItemsDB.DB[id]["fam"]), 0.0)))

## what it brings: everything that was spent on it in this buy phase, and half of the rest (all of it while the loser of the
## last round has his one sale at full price)
func sell_value(h, id: String) -> float:
	var old := _old_part(h, id)
	return item_worth(id) - old + old * (1.0 if rounds != null and h.refund_tokens > 0 else 0.5)

func sell_for(h, i: int) -> float:
	if i >= h.inv.size(): return 0.0
	if rounds != null and rounds.shop_block_reason() != "": return 0.0
	h.undo.append([h.inv.duplicate(), h.gold, h.refund_tokens, h.fresh.duplicate()])
	var id: String = h.inv[i]
	var v := sell_value(h, id)
	if rounds != null and h.refund_tokens > 0 and _old_part(h, id) > 0.0:
		h.refund_tokens -= 1
	h.fresh.erase(str(ItemsDB.DB[id]["fam"]))
	h.gold += v
	h.inv.remove_at(i)
	h.recalc()
	return v

## something worth `value` gold for free, in the middle of a fight: the next steps of the hero's plan that fit, the rest in
## gold. Returns what it was, in words
func gift(h, value: float) -> String:
	var had: float = h.gold
	var got := []
	h.gold = value
	for i in 4:
		var id: String = Builds.next(self, h)
		if id == "" or float(shop_price_for(h, id)) > h.gold or buy_for(h, id, false, true) != "":
			break
		if not got.is_empty() and str(ItemsDB.DB[id]["from"]) == str(got.back()):
			got.pop_back()
		got.append(id)
	var rest: float = h.gold
	h.gold = had + rest
	var names := got.map(func(x): return str(ItemsDB.DB[x]["name"]))
	if names.is_empty():
		return "%d 金" % int(rest)
	return "、".join(PackedStringArray(names)) + (" 和 %d 金" % int(rest) if rest >= 50.0 else "")

# ============================================================ setup & fixed-step loop
func _ready() -> void:
	_init_once()

var _inited := false
## load textures and build the unit layers (also called lazily, e.g. by the headless runner before _ready)
func _init_once() -> void:
	if _inited:
		return
	_inited = true
	_load_assets()
	_build_layers()

func _build_layers() -> void:
	layer_trails = Node2D.new()
	add_child(layer_trails)
	layer_heroes = Node2D.new()
	add_child(layer_heroes)

## seed the match RNG; s < 0 picks a random seed. Returns the seed actually used (for replays / bug reports).
func reseed(s: int) -> int:
	if s < 0:
		s = randi() & 0x7fffffff
	rng.seed = s
	seed_used = s
	return s

## advance the match by one fixed step (DT). Everything that changes game state happens in here.
## let the AI drive the player's hero (F6 in game; always on in headless simulation)
func set_autopilot(on: bool) -> void:
	autopilot = on
	if on and player != null and player.ai == null:
		var ai := HeroAI.new()
		ai.setup(player, self, maxi(difficulty, 1))
		if not player.profile.is_empty():
			ai.apply_profile(player.profile)
		player.ai = ai
	if on and orders != null:
		orders.clear()

## heroes act one after another inside a step; which team goes first alternates, so neither side has the first word (D52)
var _order_a: Array = []
var _order_b: Array = []
var _tick := 0

func step(d: float) -> void:
	if state == C.S.PLAY:
		t += d
		rounds.update(d)
	elif state == C.S.END:
		dead_timer += d          # everybody stands still: the picture plays the winners and the losers (view3d.gd)
		return
	else:
		return
	_tick += 1
	var order: Array = _order_a if _tick % 2 == 0 else _order_b
	team0 = _team_heroes(0)
	_update_vis()
	_apply_auras()
	if state == C.S.PLAY:
		if orders != null:
			orders.tick()
		for tm in brains:
			brains[tm].update(d)
		for h in order:
			if h.ai != null and (not h.is_player or autopilot):
				h.ai.update(d)
	if hands != null and not player.dead and (hands_ai or (player.is_player and not autopilot)):
		if hands_ai:
			hands.raw = player.ctl_aim      # experiment: the AI plays through the player's hands
		player.ctl_aim = hands.step(player, d)
	_note_seen()
	for h in order:
		sfx_origin = h.position if not h.is_player else Vector2.INF
		h.update(d)
		h.kit.tick_world(d)
	sfx_origin = Vector2.INF
	_update_bolts(d)
	_separate_heroes()
	if rewind != null and state == C.S.PLAY:
		rewind.after_step()

## where the viewer's team last saw each opponent: {uid: [position, time]} (the minimap shows it for hands.memory seconds)
func _note_seen() -> void:
	if vw == null or player == null:
		return
	for u in heroes:
		if u.team != player.team and not u.dead and visible_to(u, player.team):
			last_seen[u.uid] = [u.position, t]

# ============================================================ forwarding stubs
# Presentation/UI calls made by the simulation. They do nothing when the match runs headless.
## a skill does something visible (view/fx/fx_skills.gd). false = the picture has nothing for it (the classic 2D view): draw the old ring or burst
func skill_fx(h, s: String, ev: String, p: Vector2, r := 0.0, o := {}) -> bool:
	return true if vw == null else vw.skill_fx(h, s, ev, p, r, o)

func _announce(text: String, col: Color, dur := 1.6) -> void:
	if hd != null:
		hd._announce(text, col, dur)

func _bolt(a: Vector2, b: Vector2, col := Color(2.4, 2.2, 0.8)) -> void:
	if vw != null:
		vw._bolt(a, b, col)

func _burst(pos: Vector2, col: Color, amount := 14, spd := 300.0, life := 0.5, scl := 3.0) -> void:
	if vw != null:
		vw._burst(pos, col, amount, spd, life, scl)

func _feed(text: String, col: Color) -> void:
	if hd != null:
		hd._feed(text, col)

func _flash(c: Color) -> void:
	if hd != null:
		hd._flash(c)

## freeze frame (presentation only: main.gd stops stepping the simulation while it runs, nothing in the sim reads it)
func hit_stop(v: float, at: Vector2, strong := false) -> void:
	if vw != null:
		vw.hit_stop(v, at, strong)

func _popup(pos: Vector2, text: String, style := "set", always := true, jitter := 0.0) -> void:
	if vw != null:
		vw._popup(pos, text, style, always, jitter)

func _ring(pos: Vector2, r0: float, r1: float, life: float, col: Color, width: float) -> void:
	if vw != null:
		vw._ring(pos, r0, r1, life, col, width)

func add_shake(v: float, src) -> void:
	if vw != null:
		vw.add_shake(v, src)

func beam_fx(a: Vector2, b: Vector2, col: Color, scl := 1.0) -> void:
	if vw != null:
		vw.beam_fx(a, b, col, scl)

func ghost(h, p: Vector2, col: Color) -> void:
	if vw != null:
		vw.ghost(h, p, col)

func grid_pulse(v: float) -> void:
	if vw != null:
		vw.grid_pulse(v)

func sfx(n: String, pitch := 1.0, vol := 0.0, min_gap := 0.0) -> void:
	if vw != null:
		vw.sfx(n, pitch, vol, min_gap)

## the player's own basic attack lands; soft = a shield took it all
func own_hit(strong: bool, soft: bool) -> void:
	if vw != null:
		var o := sfx_origin
		sfx_origin = Vector2.INF
		vw.sfx("ahit_crit" if strong else "ahit_own", vw.rng.randf_range(0.94, 1.07) * (1.25 if soft else 1.0), (1.0 if strong else -1.5) - (5.0 if soft else 0.0), 0.03)
		sfx_origin = o

func slash_fx(h, tgt, strong: bool) -> void:
	if vw != null:
		vw.slash_fx(h, tgt, strong)

func swing_fx(h, dir: Vector2, strong: bool) -> void:
	if vw != null:
		vw.swing_fx(h, dir, strong)

## a short line over a hero's head (captain commands)
func order_say(h, text: String) -> void:
	if vw != null:
		vw.order_say(h, text)

func toast(text: String, col := Color.WHITE, dur := 4.0) -> void:
	if hd != null:
		hd.toast(text, col, dur)

func x_slash_fx(p: Vector2, col: Color) -> void:
	if vw != null:
		vw.x_slash_fx(p, col)
