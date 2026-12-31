extends "res://unit.gd"
## 双路推塔 (game/objectives/towers.gd): a toy soldier, a tower or a base. It is a unit like a hero, so blasts, shots, bolts and swings find it
## (match.gd foes_in, foes_all), but it has no skills, no items and gives nothing when it falls. boss = true: nothing pulls or taunts it.
## Not in the scene tree; match.gd keeps every one of the match in g.mobs / g.fallen and frees them with the match.

var g
var o                       # the objective
var lane := 0               # which of its side's two lanes
var u := 0.0                # soldiers: how far along the lane
var off := 0.0              # ... and how far beside it
var goal = null             # what it hits
var look_t := 0.0           # until it looks for something better
var hit_t := 0.0            # until its next blow
var ramp := 0               # towers: shots in a row at the same hero
var face := 0.0
var vel := Vector2.ZERO
var mire := 0.0
var last_hurt := -99.0
var fell_t := 0.0
var is_player := false

func make_at(game, obj, tm: int, at: Vector2, life: float, body: float) -> void:
	g = game
	o = obj
	team = tm
	uid = g.next_uid
	g.next_uid += 1
	boss = true
	position = at
	hp = life
	max_hp = life
	radius = body
	hit_r = body + (8.0 if is_structure() else 12.0)
	face = 0.0 if tm == 0 else PI

func is_structure() -> bool:
	return kind in ["tower", "base"]

## control does nothing to a building
func disabled() -> bool:
	return false if is_structure() else super()

func dmg_taken_mult() -> float:
	return 1.0 if is_structure() else super()

func sp() -> Dictionary:
	return {}

func stat_add(_key: String, _v := 1.0) -> void:
	pass

func take(src, a: float, is_attack: bool) -> float:
	if is_structure():
		if o.shielded(self):
			a *= o.SHIELD
			o.on_shield(src, self)
		if src != null and is_instance_valid(src) and src.is_hero and not is_attack:
			a = minf(a * o.SKILL_K, max_hp * 0.03)
	hp -= a
	flash = 0.10
	last_hurt = g.t
	if hp <= 0.0 and not dead:
		hp = 0.0
		dead = true
		fell_t = g.t
		o.on_fall(self, src)
	return a
