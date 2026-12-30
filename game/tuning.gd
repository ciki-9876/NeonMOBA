extends RefCounted
## Global combat tuning knobs (no dependencies, safe to preload from hero.gd / kit scripts).

## Global multipliers on top of hero data, so individual values keep their relative scale.
## Latest adjustment: 30% slower movement and 100% faster basic and skill projectiles.
const BOLT_SPEED_MULT := 2.7      # basic-attack bolts (hero proj_speed incl. item bonuses): 1.35 × 2
const SHOT_SPEED_MULT := 2.6      # skill shots of data heroes (kit_data "shot"): 1.3 × 2
const HERO_RADIUS_MULT := 1.3     # hero collision radius: walking, walls, spacing (the sprite is scaled with it)
## The hit radius is the ring on the ground, not the collision radius: what touches the ring hits. A basic-attack bolt adds
## its own BOLT_R on top, so an aim line just outside the ring still hits. view3d.gd draws the ring from this same number.
const HIT_BASE := 42.0
const HIT_PER_RADIUS := 0.48      # collision radius 20.8 -> 52, 26 -> 54.5, 27.3 -> 55.1
const BOLT_R := 8.0

static func hit_radius(body: float) -> float:
	return HIT_BASE + HIT_PER_RADIUS * body

## AI aim error grows with the hit size, so the AI lands as many shots as it did with the small hit radius (= the ability
## curve and the hero balance stay); half = half the width / the radius of what is being thrown
static func aim_scale(body: float, half: float) -> float:
	return (hit_radius(body) + half) / (body + half)
const MS_MULT := 0.708            # hero move speed: 0.88 × 0.7 × 1.15 (D63)
const HERO_GAP := 1.275           # heroes keep this × the sum of their collision radii apart (0.85 until D63)
## Trial factors for one match (setup "pace", from the GM panel and sim_cli --pace): see SPACE
static var ms_k := 1.0            # hero move speed
static var gap_k := 1.3           # how far heroes keep from each other
## 战斗空间 (docs/design/实机反馈_2026-12-29.md point 2): tried in the GM panel and accepted on 2026-12-29, since then the numbers of
## every match. setup["pace"] (GM panel, sim_cli --pace) can still replace any of them for one match.
const SPACE := {"field": 1.2, "reach": 1.25, "area": 1.25, "atk": 1.0, "gap": 1.3, "block": 0.85, "ms": 1.0, "far": 1.36}
static var field: float = SPACE["field"]     # the arena: radius, spawns, walls, brush, objective circle, the distances the AI thinks in
static var reach: float = SPACE["reach"]     # how far skills go: cast range, length of a shot, dashes, blinks
static var area: float = SPACE["area"]       # how wide skills are: radius, width
static var atk_k: float = SPACE["atk"]       # range of the basic attack
static var block: float = SPACE["block"]     # who gives way when a hero walks into a standing opponent: 0.5 = both the same, 1 = only the one who walks

static func use_pace(p: Dictionary) -> void:
	var v := SPACE.duplicate()
	v.merge(p, true)
	ms_k = float(v["ms"])
	gap_k = float(v["gap"])
	field = float(v["field"])
	reach = float(v["reach"])
	area = float(v["area"])
	atk_k = float(v["atk"])
	block = float(v["block"])

const REACH_KEYS := ["range", "dist", "len", "jump", "reach"]
const AREA_KEYS := ["r", "radius", "width", "w"]
static var _sk_cache := {}

## the skills of a hero with the distances of this match in them; everything reads them from here (hero.sdef): rules, AI,
## previews, effects, texts. At 1.0 it is the shared table itself.
static func skills(hid: String, raw: Dictionary) -> Dictionary:
	if is_equal_approx(reach, 1.0) and is_equal_approx(area, 1.0):
		return raw
	var key := "%s/%.3f/%.3f" % [hid, reach, area]
	if not _sk_cache.has(key):
		var out := {}
		for s in raw:
			out[s] = _far(raw[s])
		_sk_cache[key] = out
	return _sk_cache[key]

static func _far(v):
	if v is Array:
		return (v as Array).map(func(x): return _far(x))
	if not v is Dictionary:
		return v
	var out := {}
	var is_dash: bool = str(v.get("do", "")) == "dash"
	for k in v:
		var x = v[k]
		if k in REACH_KEYS or (k == "max" and is_dash):
			out[k] = _times(x, reach)
		elif k in AREA_KEYS:
			out[k] = _times(x, area)
		else:
			out[k] = _far(x)
	return out

static func _times(x, k: float):
	if x is Dictionary:                 # {"v": .., "charge": [..]}
		var d: Dictionary = (x as Dictionary).duplicate(true)
		d["v"] = float(d.get("v", 0.0)) * k
		return d
	return roundf(float(x) * k) if (x is int or x is float) and float(x) < 5000.0 else x
const ATTACK_SPEED_MULT := 4.0    # global hero basic-attack rate
const ATTACK_DAMAGE_MULT := 0.5   # global hero attack power, including bonus attack damage
