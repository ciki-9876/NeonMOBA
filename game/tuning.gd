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
## Trial factors for one match (setup "pace", from the GM panel and sim_cli --pace): 1.0 = the game as it is
static var ms_k := 1.0            # hero move speed
static var gap_k := 1.0           # how far heroes keep from each other
const ATTACK_SPEED_MULT := 4.0    # global hero basic-attack rate
const ATTACK_DAMAGE_MULT := 0.5   # global hero attack power, including bonus attack damage
