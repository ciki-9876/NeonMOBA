extends RefCounted
## 能力决定手感（D35 方案 A）：玩家亲自上场时，主角的四项能力塑造这双手。
##   操作 mechanics  -> 每次出手的随机偏角（准星圈的大小）         20: 0°    11: 2°     5: 5°
##   反应 reaction   -> 朝向跟随鼠标的最大转速                     20: 不限  11: 900°/s 5: 500°/s
##   意识 awareness  -> 对手离开视野后，小地图上「最后位置」留多久   20: 7 s   11: 4 s    5: 1.5 s（18 起：进草丛会标出是哪一丛）
##   决断 decision   -> 队友跟上你开团的速度                       20: ×0.5  11: ×1.0   5: ×1.3（延迟）
## 能力 20 时输入原样通过。只在生涯比赛里生效（setup["hands"]），自由对战和前世教学不受影响。
## 随机数是自己的一份，不动对局的 rng，所以没有人操作的比赛结果不变。
const Profiles = preload("res://game/profiles.gd")
const SPREAD := [[1.0, 6.0], [5.0, 5.0], [11.0, 2.0], [16.0, 0.8], [20.0, 0.0]]                # degrees
const TURN := [[1.0, 350.0], [5.0, 500.0], [11.0, 900.0], [16.0, 1800.0], [19.0, 4000.0], [20.0, 1.0e9]]   # degrees / s
const MEMORY := [[1.0, 1.0], [5.0, 1.5], [11.0, 4.0], [20.0, 7.0]]                            # seconds
const FOLLOW := [[1.0, 1.4], [5.0, 1.3], [11.0, 1.0], [20.0, 0.5]]                            # × the team mates' engage delay
const BRUSH_HINT := 18.0

var spread := 0.0        # degrees
var turn := 1.0e9        # degrees / s
var memory := 4.0
var follow := 1.0
var brush_hint := false
var raw := Vector2.ZERO  # where the mouse (or the test AI) points
var off := 0.0           # this shot's angle error, radians
var _ang := 0.0
var _on := false
var _last_phase := 0
var _was_busy := false
var rng := RandomNumberGenerator.new()

static func curve(tab: Array, v: float) -> float:
	if v <= float(tab[0][0]):
		return float(tab[0][1])
	for i in range(1, tab.size()):
		if v <= float(tab[i][0]):
			var a: Array = tab[i - 1]
			var b: Array = tab[i]
			if float(b[1]) > 1.0e8:          # the last step to "no limit"
				return float(b[1]) if v >= float(b[0]) else float(a[1])
			return lerpf(float(a[1]), float(b[1]), (v - float(a[0])) / (float(b[0]) - float(a[0])))
	return float(tab[tab.size() - 1][1])

func setup(profile: Dictionary, hid: String, seed_ := -1) -> void:
	var at: Dictionary = profile.get("attrs", {})
	var m: float = float(Profiles.stage(profile, hid)[2])       # 生疏 hands are a little worse, 大师 a little better
	spread = curve(SPREAD, float(at.get("mechanics", 11)) * m)
	turn = curve(TURN, float(at.get("reaction", 11)) * m)
	memory = curve(MEMORY, float(at.get("awareness", 11)) * m)
	follow = curve(FOLLOW, float(at.get("decision", 11)) * m)
	brush_hint = float(at.get("awareness", 11)) * m >= BRUSH_HINT
	if seed_ >= 0:
		rng.seed = seed_
	else:
		rng.randomize()
	_roll()

func _roll() -> void:
	off = deg_to_rad(spread) * (rng.randf() - rng.randf())      # triangular: most shots land near the middle

## one simulation step: turns toward the mouse, adds this shot's error; returns the point the hero aims at
func step(h, d: float) -> Vector2:
	var dv: Vector2 = raw - h.position
	if dv.length() < 1.0:
		return raw
	var want: float = dv.angle()
	if not _on or turn > 1.0e8:
		_ang = want
		_on = true
	else:
		_ang = rotate_toward(_ang, want, deg_to_rad(turn) * d)
	var busy: bool = h.casting()
	if (h.atk_phase == 1 and _last_phase != 1) or (_was_busy and not busy):
		_roll()
	_last_phase = h.atk_phase
	_was_busy = busy
	if spread <= 0.0 and turn > 1.0e8:
		return raw
	return h.position + Vector2.from_angle(_ang + off) * dv.length()

## a skill pressed right now aims here (no time passes)
func now(h) -> Vector2:
	var dv: Vector2 = raw - h.position
	if dv.length() < 1.0 or (spread <= 0.0 and turn > 1.0e8):
		return raw
	return h.position + Vector2.from_angle((_ang if _on else dv.angle()) + off) * dv.length()
