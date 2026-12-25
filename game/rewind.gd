extends RefCounted
## 回合重来（原型，2026-12-25）：输掉的回合可以回到它的购买阶段，再打一次。只在 setup["rewind"] > 0 的比赛里存在。
##   * 每回合第一步结束时存一份「买装备前」的快照，开战那一步再存一份「开战时」的快照。
##   * 第一次打的时候记下所有人的走位、放技能的时机和倒下的时间（rec）。
##   * 重来 = 恢复「买装备前」，比分、金币、装备、复活次数、大招冷却都回到那一刻；上一次的记录变成「记忆」（past）。
##   * 第二次开战时，除玩家以外的人恢复成上一次开战那一刻的样子：不管你在购买阶段花了多久、买了什么，
##     他们都照旧开局。之后按同样的规则打，对手看见你变了，自己就会变，没有任何脚本。
##   * 某个对手离开记忆里的路线（BREAK 以外，超过 BREAK_T 秒），或者该倒下时没倒下，他的那份记忆就失效。
## 为了让玩家多开一枪不会改变所有人的运气，有重来的比赛里每个 AI 用自己的随机序列（match.gd ai_rng）。
## 纯规则，不碰画面：画面读 place() / casts_soon() / holds()，界面在 ui/rewind_ui.gd。

const Preview = preload("res://game/preview.gd")

const BREAK := 130.0         # world units off the remembered place
const BREAK_T := 0.35        # ... for this long: he has changed his mind
const EVERY := 3             # simulation steps between two remembered places (0.05 s)
const ASK_TIME := 12.0       # the question stays this long, then the result stands
const BUY_TIME := 25.0       # buy phase of the second try: time to study the memory (空格 ends it)

## kept as they are, never copied: shared definitions and the league's own player records
const BY_REF := ["profile", "def", "sdef", "g", "h", "r", "kit", "ai", "spr", "trail"]
const MATCH_VARS := ["t", "team_kills", "first_blood", "winner", "_tick", "last_seen", "sub_records", "shake", "hitstop"]

signal asked()
signal rewound(round_n: int)
signal broke(unit)

var g
var uses := 1                # rewinds per map; 99 = no limit
var left := 1
var asking := false
var ask_t := 0.0
var again := false           # this round is being played for the second time
var past := {}               # the first try of the round played again: see _new_rec()
var rec := {}
var broken := {}             # uid of an opponent -> phase time his memory ended
var _off := {}               # uid -> seconds off the route
var _start := {}
var _live := {}
var _old_live := {}
var _n := 0

func setup(game, n: int) -> void:
	g = game
	uses = n
	left = n

# ============================================================ snapshots
static var _names := {}
static func _vars(o: Object) -> Array:
	var sc: Script = o.get_script()
	if not _names.has(sc):
		var l := []
		for p in o.get_property_list():
			if int(p["usage"]) & PROPERTY_USAGE_SCRIPT_VARIABLE:
				l.append(str(p["name"]))
		_names[sc] = l
	return _names[sc]

static func _copy(v):
	if v is Array or v is Dictionary:
		return v.duplicate(true)       # objects inside stay the same objects
	if v is PackedVector2Array or v is PackedFloat32Array:
		return v.duplicate()
	return v

static func _save(o: Object) -> Dictionary:
	var d := {}
	for n in _vars(o):
		var v = o.get(n)
		if v is RandomNumberGenerator:
			d[n] = [v, v.state]
		else:
			d[n] = v if n in BY_REF else _copy(v)
	return d

static func _load(o: Object, d: Dictionary) -> void:
	for n in d:
		var v = d[n]
		if v is Array and v.size() == 2 and v[0] is RandomNumberGenerator:
			o.set(n, v[0])
			v[0].state = v[1]
		else:
			o.set(n, v if n in BY_REF else _copy(v))

static func _save_hero(h) -> Dictionary:
	return {"h": _save(h), "pos": h.position, "vis": h.visible, "kit": _save(h.kit), "ai": _save(h.ai) if h.ai != null else {}, "sub": h.get_meta("sub_base", {})}

func _load_hero(h, d: Dictionary) -> void:
	_load(h, d["h"])
	h.position = d["pos"]
	h.visible = d["vis"]
	_load(h.kit, d["kit"])
	if h.ai != null and not (d["ai"] as Dictionary).is_empty():
		_load(h.ai, d["ai"])
	h.set_meta("sub_base", d["sub"])
	h.trail.clear_points()

func _snap() -> Dictionary:
	var s := {"m": {}, "heroes": {}, "brains": {}, "rounds": _save(g.rounds), "obj": _save(g.rounds.obj), "rng": g.rng.state,
		"player": g.player, "autopilot": g.autopilot, "hands": _save(g.hands) if g.hands != null else {},
		"bench": [(g.bench[0] as Array).duplicate(), (g.bench[1] as Array).duplicate()], "vis": _copy(g._vis)}
	for n in MATCH_VARS:
		s["m"][n] = _copy(g.get(n))
	for h in g.heroes:
		s["heroes"][h] = _save_hero(h)
	for tm in g.brains:
		s["brains"][tm] = _save(g.brains[tm])
	return s

## everything back to that step
func _restore(s: Dictionary) -> void:
	for n in s["m"]:
		g.set(n, _copy(s["m"][n]))
	g.bolts.clear()
	g._vis = _copy(s["vis"])
	g.bench = [(s["bench"][0] as Array).duplicate(), (s["bench"][1] as Array).duplicate()]
	_load(g.rounds, s["rounds"])
	_load(g.rounds.obj, s["obj"])
	for h in s["heroes"]:
		_load_hero(h, s["heroes"][h])
	for tm in s["brains"]:
		_load(g.brains[tm], s["brains"][tm])
	if g.hands != null and not (s["hands"] as Dictionary).is_empty():
		_load(g.hands, s["hands"])
	if g.orders != null:
		g.orders.clear()
	if g.player != s["player"]:              # a substitution of this buy phase moved the control
		g.player = s["player"]
		g.autopilot = bool(s["autopilot"])
	if g.autopilot and g.player != null and g.player.ai == null:
		g.set_autopilot(true)
	g.rng.state = s["rng"]

# ============================================================ called by match.gd
## the end of every step (match.gd)
func after_step() -> void:
	var r = g.rounds
	if r.obj.scored or r.practice:
		return
	if asking:
		ask_t -= g.DT
		if ask_t <= 0.0:
			decline()
	match r.phase:
		"buy":
			if _start.is_empty() or int(_start["rounds"]["round_n"]) != int(r.round_n):
				_start = _snap()
				_live = {}
				again = false
				past = {}
				rec = {}
		"live":
			if _live.is_empty():
				if again and not _old_live.is_empty():
					_start_as_before()
				_live = _snap()
				rec = _new_rec()
				_n = 0
			if _n % EVERY == 0:
				_note()
			_n += 1
			if again:
				_compare()

## the first live step of the second try: the others stand and think exactly as they did after the first live step of the first
func _start_as_before() -> void:
	var s: Dictionary = _old_live
	var solo: bool = g.player != null and (g.player.ai == null or not g.autopilot)
	for h in s["heroes"]:
		if (solo and h == g.player) or h.profile != s["heroes"][h]["h"]["profile"]:
			continue                          # the player's own choices of this buy phase count, and so does a substitution
		_load_hero(h, s["heroes"][h])
	for tm in s["brains"]:
		_load(g.brains[tm], s["brains"][tm])
	g.t = float(s["m"]["t"])
	g._tick = int(s["m"]["_tick"])
	g._vis = _copy(s["vis"])
	g.rng.state = s["rng"]
	g.rounds.lanes = (s["rounds"]["lanes"] as Array).duplicate()

func on_cast(h, s: String, p: Vector2, chg: float) -> void:
	if rec.is_empty() or g.rounds.phase != "live":
		return
	var pv := Preview.of(h, s, p, chg)
	var e := {"t": g.rounds.phase_t, "uid": h.uid, "team": h.team, "s": s, "from": h.position, "at": p}
	for k in ["kind", "a", "b", "c", "w", "r", "friend"]:
		if pv.has(k):
			e[k] = pv[k]
	rec["casts"].append(e)

## a hero goes down (match.gd _hero_died)
func on_down(h) -> void:
	if not rec.is_empty() and g.rounds.phase == "live":
		rec["downs"].append({"t": g.rounds.phase_t, "uid": h.uid, "team": h.team, "at": h.position})

func on_round_end(w: int) -> void:
	if not rec.is_empty():
		rec["winner"] = w
		rec["lanes"] = g.rounds.lanes.duplicate()
	if can_ask() and w == 1 - g.player.team:
		asking = true
		ask_t = ASK_TIME
		asked.emit()

func _new_rec() -> Dictionary:
	var d := {"track": {}, "face": {}, "casts": [], "downs": [], "len": 0.0, "winner": -1, "t0": g.rounds.phase_t, "lanes": [-1, -1]}
	for h in g.heroes:
		d["track"][h.uid] = PackedVector2Array()
		d["face"][h.uid] = PackedFloat32Array()
	return d

func _note() -> void:
	rec["len"] = g.rounds.phase_t
	for h in g.heroes:
		rec["track"][h.uid].append(Vector2.INF if h.dead else h.position)
		rec["face"][h.uid].append(h.face)

# ============================================================ the question
## can the player go back at all (a human plays, there is one left, and this round was the first try)?
func can_ask() -> bool:
	return left > 0 and (not again or uses >= 99) and not asking and not _start.is_empty() and not rec.is_empty() and g.player != null and not g.autopilot

func decline() -> void:
	asking = false

## back to the buy phase of this round. force: also when the round was won or is still running (GM 测试台, simulations)
func use(force := false) -> bool:
	if not force and (not asking or left <= 0):
		return false
	if _start.is_empty() or _live.is_empty():
		return false
	asking = false
	if left < 99 and not force:
		left = maxi(0, left - 1)
	past = rec
	rec = {}
	_old_live = _live
	_restore(_start)
	_live = {}
	again = true
	broken = {}
	_off = {}
	g.shake = 0.0
	g.hitstop = 0.0
	rewound.emit(int(g.rounds.round_n))
	return true

# ============================================================ the memory
func foes() -> Array:
	if g.player == null:
		return []
	return g.heroes.filter(func(h): return h.team != g.player.team)

## is this opponent still doing what he did the first time?
func holds(h) -> bool:
	return again and not past.is_empty() and not broken.has(h.uid)

func holding() -> int:
	return foes().filter(func(h): return holds(h)).size()

func _at(uid: int, sec: float) -> int:
	return clampi(int((sec - float(past["t0"])) / (EVERY * g.DT)), 0, (past["track"][uid] as PackedVector2Array).size() - 1)

## where he was at that second of the first try; Vector2.INF = he was down
func place(uid: int, sec: float) -> Vector2:
	var tr: PackedVector2Array = past["track"][uid]
	var i: int = _at(uid, sec)
	var j: int = mini(i + 1, tr.size() - 1)
	if tr[i] == Vector2.INF or tr[j] == Vector2.INF:
		return tr[i]
	return tr[i].lerp(tr[j], clampf((sec - float(past["t0"])) / (EVERY * g.DT) - i, 0.0, 1.0))

func facing(uid: int, sec: float) -> float:
	return past["face"][uid][_at(uid, sec)]

func _compare() -> void:
	var now: float = g.rounds.phase_t
	for h in foes():
		if broken.has(h.uid):
			continue
		var p: Vector2 = place(h.uid, now)
		var off: bool = now > float(past["len"]) or (p == Vector2.INF) != h.dead or (not h.dead and p.distance_to(h.position) > BREAK)
		_off[h.uid] = float(_off.get(h.uid, 0.0)) + g.DT if off else 0.0
		if float(_off[h.uid]) > BREAK_T:
			broken[h.uid] = now
			broke.emit(h)

## what the memory says about the next `sec` seconds: [{the cast event, "in": seconds until it}] of opponents who still hold;
## only skills that can hurt
func casts_soon(sec: float) -> Array:
	var out := []
	var now: float = g.rounds.phase_t if g.rounds.phase == "live" else 0.0
	for e in past.get("casts", []):
		var dt: float = float(e["t"]) - now
		if dt > 0.0 and dt <= sec and g.player != null and int(e["team"]) != g.player.team and not bool(e.get("friend", false)) and not broken.has(int(e["uid"])):
			var x: Dictionary = e.duplicate()
			x["in"] = dt
			out.append(x)
	return out
