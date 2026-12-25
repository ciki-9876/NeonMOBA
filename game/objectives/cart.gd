extends "res://game/objectives/objective.gd"
## 推车: a cart stands in the middle and unlocks after UNLOCK s. While one side alone stands around it, it rolls towards the
## other side's gate; both sides there = it stops; nobody there = it stays where it is. At the gate the round is won. From
## OVERTIME_AT it rolls twice as fast; when the time is up, the side in whose half the cart stands has lost.
## The track is the map's "track": points from the middle to the RIGHT gate; the left half is the same turned by 180°.

const UNLOCK := 5.0
const R := 230.0
const SPEED := [100.0, 115.0, 130.0]      # by the number of heroes pushing
const BODY := 52.0                        # nobody stands inside the cart
const EVEN := 12.0                        # closer to the middle than this at the end = level
static var speed_k := 1.0                 # sim/pv_combat.gd --set cart=..

var pts: Array = []             # the whole track, left gate -> middle -> right gate
var at := PackedFloat32Array()  # signed distance along the track of every point (0 = middle)
var length := 450.0             # middle to a gate
var s := 0.0                    # where the cart is: > 0 = in the right half
var pushing := -1               # team moving it right now (-1 = nobody, 2 = contested); for the view and the HUD

func _init() -> void:
	id = "cart"

func setup(rounds) -> void:
	super(rounds)
	if r != null and r.g != null:
		load_track(r.g.map_def().get("track", [Vector2.ZERO, Vector2(450, 0)]))

func load_track(half: Array) -> void:
	pts = []
	at = PackedFloat32Array()
	var d := [0.0]
	for i in range(1, half.size()):
		d.append(float(d[i - 1]) + (half[i] as Vector2).distance_to(half[i - 1]))
	for i in range(half.size() - 1, 0, -1):
		pts.append(-(half[i] as Vector2))
		at.append(-float(d[i]))
	for i in half.size():
		pts.append(half[i])
		at.append(float(d[i]))
	length = float(d[d.size() - 1])

## the point s along the track
func point(v: float) -> Vector2:
	v = clampf(v, -length, length)
	for i in range(1, pts.size()):
		if v <= at[i]:
			return (pts[i - 1] as Vector2).lerp(pts[i], (v - at[i - 1]) / maxf(0.001, at[i] - at[i - 1]))
	return pts[pts.size() - 1]

func heading() -> Vector2:
	return (point(s + 6.0) - point(s - 6.0)).normalized()

func round_start() -> void:
	s = 0.0
	pushing = -1

func pos() -> Vector2:
	return point(s)

func radius() -> float:
	return R

func unlock_time() -> float:
	return UNLOCK

func _speed(n: int) -> float:
	return float(SPEED[clampi(n, 1, SPEED.size()) - 1]) * speed_k * (2.0 if r.phase_t >= r.OVERTIME_AT else 1.0)

func _dir(tm: int) -> float:
	return 1.0 if tm == 0 else -1.0

func update(d: float) -> void:
	_roll(d)
	# the cart is solid for whoever walks (it does not stop shots): heroes slide around it
	var c := pos()
	for h in r.g.heroes:
		if h.dead or not h.dash.is_empty():
			continue
		var v: Vector2 = h.position - c
		if v.length() < BODY + 4.0:
			if v.length() < 1.0:
				v = heading().orthogonal() * r.g.turn(h.team)
			h.position = r.g.clamp_pos(c + v.normalized() * (BODY + 4.0), h.radius)

func _roll(d: float) -> void:
	pushing = -1
	if not is_open():
		return
	var n := [0, 0]
	for h in r.g.heroes:
		if inside(h):
			n[h.team] += 1
			h.stat_add("core_time", d)
	if n[0] > 0 and n[1] > 0:
		pushing = 2
	elif n[0] + n[1] > 0:
		pushing = 0 if n[0] > 0 else 1
		s = clampf(s + _dir(pushing) * _speed(n[pushing]) * d, -length, length)

func progress(tm: int) -> float:
	return clampf(s * _dir(tm) / length, 0.0, 1.0)

func gm_set(tm: int, k: float) -> void:
	s = _dir(tm) * k * length if tm >= 0 else 0.0

func eta(tm: int) -> float:
	return (length - s * _dir(tm)) / _speed(1)

func winner() -> int:
	return 0 if s >= length - 0.5 else (1 if s <= -length + 0.5 else -1)

func ahead() -> int:
	return -1 if absf(s) < EVEN else (0 if s > 0.0 else 1)

func order_words() -> Array:
	return ["推车", "推车！"]

func win_reason() -> String:
	return "推到终点"

func hud_line(na: String, nb: String, air: bool) -> String:
	if not is_open():
		return "小车 %d 秒后解锁" % int(ceil(UNLOCK - r.phase_t))
	var t := ""
	if air:
		t = "小车在正中间" if ahead() < 0 else "%s 已推进 %d%%" % [na if ahead() == 0 else nb, int(progress(ahead()) * 100.0)]
	else:
		var me: int = r.g.viewer_team()
		if pushing == 2:
			t = "双方都在车边，车停住了"
		elif pushing == me:
			t = "我们正在推车，跟着它走"
		elif pushing == 1 - me:
			t = "对手在推车，站到车边把它停住"
		else:
			t = "站到车边，把它推进对面的门"
	return t + (" · 决战：车速 ×2" if r.phase_t >= r.OVERTIME_AT else "")

func start_line() -> String:
	return "站在小车旁边，把它推进对面的门"

func short_line() -> String:
	return "把小车推进对面的门或全歼对手赢下回合"

func rule_line() -> String:
	return "第 %d 秒起小车解锁，只有一方站在车边时车往对面的门走，双方都在就停住；推进对面的门或全歼对手赢下回合，时间到时车在谁的半场谁输" % int(UNLOCK)

func say_open() -> String:
	return "小车解锁，双方都在往车边赶。"

func say_close(team: String, _pct: int) -> String:
	return "%s 快把车推到门口了，对手必须出手！" % team
