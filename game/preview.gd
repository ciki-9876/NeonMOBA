extends RefCounted
## What a skill would cover if it were let go right now: the picture the player sees while the key is held.
## Pure geometry, read from the same numbers the skill itself uses (hero sdef, effects, runes); changes nothing in the match.
##   of(h, s, aim, chg) -> {"s", "kind": "line" | "circle" | "dash" | "self" | "ally", "a": start, "b": end, "w": full width,
##                          "c": centre, "r": radius (0 = none), "range": cast range ring (0 = none), "friend": helps allies,
##                          "unit": the ally it locks on, "hit": heroes it would touch now}

const FRIEND := ["heal", "barrier", "buff", "cleanse", "banish"]
const HARM := ["damage", "stun", "root", "slow", "silence", "taunt", "pull"]

## {"len", "w"} of the first shot / beam, {"max"} of a dash, {"r_foe", "r_ally", "all"} the biggest areas in an effect list
static func _scan(h, effects: Array, chg: float, out: Dictionary) -> void:
	for e in effects:
		var op: String = str(e.get("do", ""))
		var on: String = str(e.get("on", ""))
		if op == "shot" or on == "line":
			if not out.has("len"):
				out["len"] = h.kit.scaled(e.get("len", 900.0 if op == "shot" else 800.0), chg)
				out["w"] = h.kit.scaled(e.get("w", 60.0 if op == "shot" else 80.0), chg)
				if op == "shot":
					out["first"] = float(e.get("speed", 900.0)) / 60.0        # a shot is looked at after its first step
					out["one"] = not bool(e.get("pierce", false))
		elif op == "dash":
			out["max"] = h.kit.scaled(e.get("max", 0.0), chg)
		elif on == "all_allies":
			out["all"] = maxf(float(out.get("all", 0.0)), h.kit.scaled(e.get("r", 99999.0), chg))
		elif on == "enemies" and op in HARM:
			out["r_foe"] = maxf(float(out.get("r_foe", 0.0)), h.kit.scaled(e.get("r", 200.0), chg))
		elif on == "allies" and op in FRIEND:
			out["r_ally"] = maxf(float(out.get("r_ally", 0.0)), h.kit.scaled(e.get("r", 200.0), chg))
		for k in ["then", "each"]:
			if e.has(k):
				_scan(h, e[k], chg, out)

static func of(h, s: String, aim: Vector2, chg := 0.0) -> Dictionary:
	var st: Dictionary = h.sdef[s]
	if st["type"] == "passive":
		return {}
	var kit = h.kit
	var sc := {}
	_scan(h, st.get("effects", []), chg, sc)
	var dir: Vector2 = (aim - h.position).normalized()
	if dir == Vector2.ZERO:
		dir = Vector2.from_angle(h.face)
	var ind: String = str(st.get("ind", "self"))
	var o := {"s": s, "kind": ind, "a": h.position, "b": h.position, "c": h.position, "w": 0.0, "r": 0.0,
		"range": float(kit.cast_range(s, null)), "friend": false, "unit": null, "hit": []}
	var foe_r: float = float(sc.get("r_foe", 0.0))
	var ally_r: float = float(sc.get("r_ally", 0.0))
	if not st.has("effects") and st.has("radius"):   # the two hand-written kits
		foe_r = float(kit.skill_radius(s))
	match ind:
		"line":
			var ln: float = float(sc["len"]) if sc.has("len") else float(kit.scaled(st.get("len", 800.0), chg))
			o["w"] = float(sc["w"]) if sc.has("w") else float(st.get("width", 60.0)) * lerpf(0.8, 1.3, chg)
			o["b"] = h.position + dir * ln
			if h.g.terrain != null:
				o["b"] = h.g.terrain.sweep(h.position, o["b"], 1.0)
			o["range"] = 0.0
			o["first"] = minf(float(sc.get("first", 0.0)), ln)
			o["splash"] = foe_r if bool(sc.get("one", false)) else 0.0        # what bursts where it stops
		"dash", "blink":
			o["kind"] = "dash"
			var mx: float = float(sc.get("max", 0.0))
			if mx <= 0.0:
				mx = float(kit.blink_dist()) if kit.has_method("blink_dist") else float(st.get("dist", 500.0))
			# a slash always runs its full length, everything else stops at the mouse
			var d: float = mx if s == "w" and str(h.hid) == "blade" else minf(mx, h.position.distance_to(aim))
			o["b"] = h.g.clamp_pos(h.position + dir * d, h.radius)
			if ind == "dash" and h.g.terrain != null:
				o["b"] = h.g.terrain.sweep(h.position, o["b"], h.radius, true)
			o["w"] = float(st["width"]) if st.has("width") else h.radius * 2.0
			o["body"] = not st.has("width")          # only a body moving: the path itself hurts nobody
			o["c"] = o["b"]
			o["r"] = foe_r if not st.has("width") else 0.0
			o["range"] = mx
		"circle":
			o["c"] = h.cast_pos_for(s, aim)
			o["r"] = maxf(foe_r, ally_r)
			o["friend"] = foe_r <= 0.0
		"ally":
			var u = h.soft_target(s)
			o["unit"] = u
			o["c"] = u.position if u != null else h.position
			o["b"] = o["c"]
			o["friend"] = true
		_:
			o["kind"] = "self"
			o["r"] = maxf(foe_r, ally_r)
			o["friend"] = foe_r <= 0.0
			o["range"] = 0.0
	o["hit"] = _hits(h, o, foe_r, ally_r, float(sc.get("all", 0.0)))
	return o

static func _hits(h, o: Dictionary, foe_r: float, ally_r: float, all_r: float) -> Array:
	var out := []
	var g = h.g
	if o["unit"] != null:
		out.append(o["unit"])
	var a0: Vector2 = o["a"]
	if float(o.get("first", 0.0)) > 0.0:
		a0 = a0.move_toward(o["b"], float(o["first"]))
	var struck = null                 # the first one a shot that does not go through runs into
	for u in g.heroes:
		if u.dead:
			continue
		if u.team == h.team:
			if u in out:
				continue
			if (all_r > 0.0 and h.position.distance_to(u.position) < all_r + u.radius) or (ally_r > 0.0 and (o["c"] as Vector2).distance_to(u.position) < ally_r + u.radius):
				out.append(u)
			continue
		if not g.visible_to(u, h.team) or not u.targetable():
			continue
		if float(o["w"]) > 0.0 and not bool(o.get("body", false)):
			var cp: Vector2 = Geometry2D.get_closest_point_to_segment(u.position, a0, o["b"])
			if g.touches(u, cp, float(o["w"]) * 0.5):
				out.append(u)
				if struck == null or cp.distance_squared_to(a0) < struck.position.distance_squared_to(a0):
					struck = u
				continue
		if foe_r > 0.0 and float(o["r"]) > 0.0 and (o["c"] as Vector2).distance_to(u.position) < foe_r + u.hit_r and (not g.cover_blasts or g.has_los(o["c"], u.position)):
			out.append(u)
	if struck != null and float(o.get("splash", 0.0)) > 0.0:
		for u in g.heroes:
			if not u.dead and u.team != h.team and not (u in out) and u.targetable() and g.visible_to(u, h.team) and struck.position.distance_to(u.position) < float(o["splash"]) + u.hit_r and (not g.cover_blasts or g.has_los(struck.position, u.position)):
				out.append(u)
	return out
