extends "res://game/objectives/long.gd"
## 双路推车 (prototype, docs/design/四种玩法设计案.md 四): every side has a cart of its own, on a track of its own, the two the same map turned
## by 180°. Somebody of ours at our cart = it rolls, one is as good as three; an opponent at it too = half as fast, it never stops for
## him; nobody of ours = it stands where it is. At the end of its track it wins the map; after three quarters the one that has come
## further wins. Where the carts are stays from quarter to quarter. The score is the way done in per cent, the whole part counts:
## level = overtime, OT_LEAD per cent further ahead wins it.
## Why nobody just pushes his own: a second pusher adds nothing, but he can halve their cart, or stop it by knocking out who pushes.

const SPEED := 20.0               # units a second before Tune.field
const SLOW := 0.5
const R := 200.0
const BODY := 52.0                # nobody stands inside a cart
const OT_LEAD := 0.05
const BEND := 110.0               # how much of the track before and after a corner is a curve (tools/hero3d/floor_long.py too)

var pts: Array = []               # the track of side 0, start -> end; the one of side 1 is the same turned by 180°
var at := PackedFloat32Array()    # distance from the start of every point
var length := 1.0
var s := [0.0, 0.0]               # how far each cart has come
var state := [0, 0]               # 0 stands, 1 rolls, 2 rolls at half speed; for the picture and the words
var crowd := [[0, 0], [0, 0]]     # [cart][side]: who is at it
var _said := [0, 0]
var _keep := {}                   # side -> {job: uid}
var _flex := {}                   # side -> [which cart the third man helps at, until when]

func _init() -> void:
	super()
	id = "rails"
	GOAL = 100

func setup(rounds) -> void:
	super(rounds)
	load_track(r.g.map_def()["track"])

static func bend(raw: Array, cut: float) -> Array:
	var out := [raw[0]]
	for i in range(1, raw.size() - 1):
		var c: Vector2 = raw[i]
		var a: Vector2 = c + ((raw[i - 1] as Vector2) - c).limit_length(cut)
		var b: Vector2 = c + ((raw[i + 1] as Vector2) - c).limit_length(cut)
		for k in 9:
			var u: float = k / 8.0
			out.append(a.lerp(c, u).lerp(c.lerp(b, u), u))
	out.append(raw[-1])
	return out

func load_track(raw: Array) -> void:
	pts = bend(raw, BEND * Tune.field)
	at = PackedFloat32Array([0.0])
	for i in range(1, pts.size()):
		at.append(at[i - 1] + (pts[i] as Vector2).distance_to(pts[i - 1]))
	length = at[at.size() - 1]

## the point v along the track of side tm
func point(tm: int, v: float) -> Vector2:
	v = clampf(v, 0.0, length)
	var p: Vector2 = pts[pts.size() - 1]
	for i in range(1, pts.size()):
		if v <= at[i]:
			p = (pts[i - 1] as Vector2).lerp(pts[i], (v - at[i - 1]) / maxf(0.001, at[i] - at[i - 1]))
			break
	return p * r.g.turn(tm)

func cart(tm: int) -> Vector2:
	return point(tm, s[tm])

func way(tm: int) -> Vector2:
	return (point(tm, s[tm] + 6.0) - point(tm, s[tm] - 6.0)).normalized()

func radius() -> float:
	return R * Tune.field

func inside(h) -> bool:
	return not h.dead and h.position.distance_to(cart(h.team)) <= radius()

func speed() -> float:
	return SPEED * Tune.field

# ------------------------------------------------------------ rules
func update(d: float) -> void:
	home_step(d)
	for c in 2:
		crowd[c] = [near(0, cart(c), radius()), near(1, cart(c), radius())]
	for tm in 2:
		state[tm] = 0 if crowd[tm][tm] == 0 else (1 if crowd[tm][1 - tm] == 0 else 2)
		if state[tm] > 0:
			s[tm] = minf(length, s[tm] + speed() * (SLOW if state[tm] == 2 else 1.0) * d)
	for h in r.g.heroes:
		if inside(h):
			h.stat_add("core_time", d)
	_score()
	for tm in 2:
		_solid(cart(tm), way(tm))
		var third: int = int(progress(tm) * 3.0)
		if third > int(_said[tm]) and third < 3:
			_said[tm] = third
			r.g.announce_rails(tm, third)

func _score() -> void:
	for tm in 2:
		r.score[tm] = 100 if s[tm] >= length - 0.01 else int(progress(tm) * 100.0)

## as objective.gd solid(), for two of them
func _solid(c: Vector2, along: Vector2) -> void:
	for h in r.g.heroes:
		if h.dead or not h.dash.is_empty():
			continue
		var v: Vector2 = h.position - c
		if v.length() < BODY + 4.0:
			if v.length() < 1.0:
				v = along.orthogonal() * r.g.turn(h.team)
			h.position = r.g.clamp_pos(c + v.normalized() * (BODY + 4.0), h.radius)

func progress(tm: int) -> float:
	return clampf(s[tm] / length, 0.0, 1.0)

func gm_set(tm: int, k: float) -> void:
	for x in 2:
		s[x] = length * k if x == tm or tm < 0 else 0.0
	_score()

## the GM panel sets the score: the carts go with it
func gm_score() -> void:
	for tm in 2:
		s[tm] = length * float(r.score[tm]) / 100.0

func gm_scores() -> Array:
	return [[0, 0], [50, 50], [40, 60], [94, 90]]

func decided() -> int:
	for tm in 2:
		if s[tm] >= length - 0.01 and s[tm] >= s[1 - tm]:
			return tm
	if overtime and absf(s[0] - s[1]) >= OT_LEAD * length:
		return 0 if s[0] > s[1] else 1
	return -1

func level() -> bool:
	return overtime or int(r.score[0]) == int(r.score[1])

func settle_overtime() -> void:
	var w: int = maxi(0, r._stronger()) if is_equal_approx(s[0], s[1]) else (0 if s[0] > s[1] else 1)
	r.score[w] = maxi(int(r.score[w]), int(r.score[1 - w]) + 1)

func overtime_words() -> String:
	return "加时！多推出 %d%% 就赢" % int(OT_LEAD * 100.0)

func goal_words() -> String:
	return "推到终点"

func match_point() -> bool:
	return overtime or maxf(progress(0), progress(1)) >= 0.9 or (last_quarter() and r.phase_t >= QUARTER - 20.0 and absf(progress(0) - progress(1)) <= 0.10)

func far_behind(tm: int) -> bool:
	return progress(1 - tm) - progress(tm) >= 0.25

# ------------------------------------------------------------ the AI
## "push": at our own cart, behind it. "stop": at theirs, on our side of it. The third man helps where we are fewer
func post(brain, h) -> Dictionary:
	var tm: int = h.team
	var list: Array = up(tm)
	var keep: Dictionary = _keep.get(tm, {})
	var tanks: Array = list.filter(func(a): return a.role() == "tank" and not (a.ai != null and a.ai.retreating))
	var pusher = tanks[0] if not tanks.is_empty() else closest(list, cart(tm), int(keep.get("push", -1)))
	var rest: Array = list.filter(func(a): return a != pusher)
	var stopper = closest(rest, cart(1 - tm), int(keep.get("stop", -1)))
	_keep[tm] = {"push": pusher.uid if pusher != null else -1, "stop": stopper.uid if stopper != null else -1}
	if h == pusher:
		return _stand(brain, tm, tm, 0.0, "push")
	if h == stopper:
		return _stand(brain, tm, 1 - tm, 0.0, "stop")
	var f: Array = _flex.get(tm, [1 - tm, -1.0])
	if r.g.t >= float(f[1]):
		var need := [0.0, 0.0]
		for c in 2:
			var p: Vector2 = cart(c)
			need[c] = float(near(1 - tm, p, 600.0 * Tune.field)) - float(near(tm, p, 600.0 * Tune.field)) + (1.0 if h.position.distance_to(p) <= 600.0 * Tune.field else 0.0)
			need[c] += progress(c) * 0.5        # and rather where a cart is close to its end
		f = [0 if need[0] > need[1] or (need[0] == need[1] and tm == 1) else 1, r.g.t + 4.0]
		_flex[tm] = f
	return _stand(brain, tm, int(f[0]), 1.0, "help")

func _stand(brain, tm: int, c: int, aside: float, job: String) -> Dictionary:
	var p: Vector2 = cart(c)
	var back: Vector2 = -way(c) if c == tm else way(c)         # behind our own cart; in front of theirs, which is on our side of it
	var side: Vector2 = Vector2(0, 1.0 if p.y < 0.0 else -1.0)  # towards the middle of the map
	var at_p: Vector2 = p + (back * (1.0 - 0.5 * aside) + side * aside).normalized() * radius() * 0.62
	return {"job": job, "at": brain._off_walls(at_p), "centre": p, "inner": radius() - 20.0, "zone": radius() + 260.0}

func brief(tm: int) -> Dictionary:
	if r.phase != "live":
		return {}
	var p: Vector2 = cart(tm)
	var home: Vector2 = r.g.home_pos(tm)
	var k: float = r.g.turn(tm)
	var wait: Vector2 = r.g.terrain.push_out((p + (home - p).limit_length(620.0 * Tune.field)) * k, 40.0) * k
	var late: bool = overtime or progress(1 - tm) >= 0.9 or (last_quarter() and r.phase_t >= QUARTER - 15.0 and ahead() == 1 - tm)
	return {"pos": p, "open": true, "urgency": 1.0 if late else 0.5, "respawn": true, "stage": wait}

# ------------------------------------------------------------ words
func order_words() -> Array:
	return ["推车", "推车！"]

func win_reason() -> String:
	return "推到终点"

func hud_line(na: String, nb: String, air: bool) -> String:
	if overtime:
		return "加时：比对手多推出 %d%% 就赢" % int(OT_LEAD * 100.0)
	var said := []
	for tm in ([0, 1] if air or r.g.viewer_team() == 0 else [1, 0]):
		var nm: String = (na if tm == 0 else nb) if air else ("我方小车" if tm == r.g.viewer_team() else "对手小车")
		said.append(nm + ["：没人推", "：前进中", "：被拦住，速度减半"][state[tm]])
	return "　".join(PackedStringArray(said))

func start_line() -> String:
	return "站在自己的车旁，车就往前走；站到对手的车旁，它会慢一半"

func short_line() -> String:
	return "先把自己的车推到终点，或者三小节后推得更远"

func intro() -> String:
	return "双路推车分三小节，每节 %d 秒。%s。\n先到终点直接获胜。按 Tab 看完整规则。" % [int(QUARTER), start_line()]

func menu_line() -> String:
	return "三小节，每节 %d 秒，节间购买装备 · 每队一辆车，先推到终点直接获胜" % int(QUARTER)

func rule_line() -> String:
	return "每队一辆车，站在自己的车旁它就往前走，站几个人都一样快；有对手站在旁边，车速减半，不会停；没人推就停在原地，不会倒退。车的位置留到下一节；倒下 %d 秒后在出生点免费复活；爆炸打不到墙后面的人；大招能打碎带裂纹的墙；三节打完比谁推得远，整数百分比相同就加时，多推出 %d%% 的一方获胜" % [int(RESPAWN), int(OT_LEAD * 100.0)]

func say_open() -> String:
	return "开打！两辆车都可以推了。"

func say_close(team: String, pct: int) -> String:
	return "%s 的车已经走了 %d%%，快到终点了！" % [team, pct]
