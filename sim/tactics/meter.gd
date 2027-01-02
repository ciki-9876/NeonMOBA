extends RefCounted
## Preserve the original RNG instances, profile, shop timers and all other setup state.
## No new setup() calls, orders or AI decisions in the measuring wrapper.

class HeroMeter extends "res://hero_ai.gd":
	var micros := 0
	var calls := 0

	func update(d: float) -> void:
		if h.dead or think > d or g.rounds.phase != "live":
			super.update(d)
			return
		var start := Time.get_ticks_usec()
		super.update(d)
		micros += Time.get_ticks_usec() - start
		calls += 1

class TeamMeter extends "res://team_ai.gd":
	var micros := 0
	var calls := 0

	func update(d: float) -> void:
		if t > d or g.rounds.phase != "live":
			super.update(d)
			return
		var start := Time.get_ticks_usec()
		super.update(d)
		micros += Time.get_ticks_usec() - start
		calls += 1

static func transfer(original, replacement):
	for p in original.get_property_list():
		if int(p.usage) & PROPERTY_USAGE_SCRIPT_VARIABLE:
			replacement.set(p.name, original.get(p.name))
	return replacement

static func attach(g) -> void:
	for tm in 2:
		g.brains[tm] = transfer(g.brains[tm], TeamMeter.new())
	for h in g.heroes:
		h.ai = transfer(h.ai, HeroMeter.new())

static func timings(g) -> Array:
	var costs := []
	for tm in 2:
		var ai = g.brains[tm]
		var c := [0, 0, ai.calls, ai.micros]
		for h in g.team_heroes(tm):
			c[0] += h.ai.calls
			c[1] += h.ai.micros
		costs.append(c)
	return costs
