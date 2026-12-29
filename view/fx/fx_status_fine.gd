extends "res://view/fx/fx_status.gd"
## The marks on a hero in the new look. A shield and a root look like the thing of the hero who gave them (unit.by, written by kit_data.gd);
## winding up an ultimate and charging gather his own thing. Stun, silence, taunt and slow are signs: the same for everybody.
## No domes, no rings on the ground.
const GATHER := {"aegis": ["shield", 0.36], "blade": ["petal", 1.20], "lumen": ["feather", 0.46], "frost": ["ice", 0.40], "ember": ["chunk", 1.40], "tide": ["fish", 1.15], "anchor": ["link", 1.60],
	"falcon": ["plume", 0.46], "echo": ["note", 0.80], "rail": ["gear", 1.0], "drift": ["pixel", 1.90], "seer": ["star", 0.85], "breakwater": ["gate", 0.32], "cinderline": ["rope", 1.0], "harborlight": ["lantern", 0.44],
	"bedrock": ["slab", 0.46], "downpour": ["duck", 0.55], "banner": ["flag", 0.36]}

static func _k(t: float, d := 0.18) -> float:
	return 1.0 - pow(1.0 - clampf(t / d, 0.0, 1.0), 3.0)

func _want(h, name: String, yes: bool, make: Callable, out := 0.22) -> void:      # everything fades, nothing is cut off
	var m: Dictionary = on[h]
	if yes and not m.has(name):
		m[name] = make.call()
	elif not yes and m.has(name):
		for e in (m[name] if m[name] is Array else [m[name]]):
			f.let_go(e, out)
		m.erase(name)

## n things round him, held. o: r, y, size, spin, lean, spread, low (those in front sink), inward, big (how much larger they start), slow_in
func _orbit(h, name: String, n: int, o := {}) -> Fx.El:
	var R: float = float(o.get("r", 0.82))
	var y: float = float(o.get("y", 0.45))
	var size: float = float(o.get("size", 0.4))
	var spin: float = float(o.get("spin", 1.6))
	var lean: float = float(o.get("lean", 0.0))
	var spread: float = float(o.get("spread", 0.0))
	var low: float = float(o.get("low", 0.0))
	var big: float = float(o.get("big", 0.0))
	return f.flock(name, n, 1.0, func(i: int, t: float) -> Transform3D:
		var a: float = float(o.get("turn", 0.0)) + TAU * i / n + t * spin
		var k: float = _k(t - 0.02 * i, 0.20)
		var sz: float = size * k * (1.0 + big * (1.0 - smoothstep(0.7, 1.3, t)))
		return Transform3D(sk._basis(a, maxf(sz, 0.001)) * Basis(Vector3.RIGHT, lean), Sk.P(h.position, y + spread * ((i % 3) - 1) - low * maxf(0.0, sin(a)) + 0.04 * sin(t * 5.0 + i * 1.9)) + Sk.dir_of(a) * R * (1.5 - 0.5 * k)), {"held": true, "worn": true, "shadow": false})

func _worn(h, name: String, size: float, move: Callable) -> Fx.El:
	return f.thing(name, Sk.P(h.position), 1.0, {"held": true, "worn": true, "how": "pop", "in": 0.16, "size": size, "move": move})

## stars joined by a line, held. at(i, t) -> where
func _stars(n: int, order: Array, size: float, at: Callable) -> Array:
	return [f.string("thread", 0.30, 1.0, func(t: float) -> PackedVector3Array:
			var out := PackedVector3Array()
			var m: float = clampf(t / 0.18, 0.0, 1.0) * (order.size() - 1)
			for i in order.size():
				if i <= m:
					out.append(at.call(order[i], t))
				elif i - m < 1.0:
					out.append((at.call(order[i - 1], t) as Vector3).lerp(at.call(order[i], t), 1.0 - (i - m)))
			return out if out.size() > 1 else PackedVector3Array([Vector3.ZERO, Vector3.ZERO]), {"held": true, "most": 48, "worn": true, "shadow": false}),
		f.flock("star", n, 1.0, func(i: int, t: float) -> Transform3D:
			return Transform3D(Basis(Vector3.RIGHT, -0.75) * Basis(Vector3(0, 0, 1), 0.4 * sin(t * 3.0 + i)) * Basis.from_scale(Vector3.ONE * maxf(size * _k(t - 0.018 * i, 0.12) * (1.0 + 0.10 * sin(t * 8.0 + i * 1.7)), 0.001)), at.call(i, t)), {"held": true, "worn": true, "shadow": false})]

func _shield(h, by: String, sc: Color) -> Array:
	match by:
		"aegis": return [_orbit(h, "shield", 3, {"r": 0.80, "y": 0.36, "size": 0.44, "spin": 1.7})]
		"frost": return [_orbit(h, "icewall", 4, {"r": 0.95, "y": 0.0, "size": 0.56, "spin": 0.45, "turn": PI / 4, "low": 0.26, "lean": 0.08, "big": 0.75})]
		"rail": return [_orbit(h, "magnet", 3, {"r": 0.82, "y": 0.62, "size": 0.42, "spin": 1.9, "spread": 0.16})]
		"bedrock": return [_orbit(h, "slab", 5, {"r": 0.86, "y": 0.60, "size": 0.70, "spin": 1.8, "spread": 0.20})]
		"seer":
			return _stars(6, [5, 0, 1, 5, 2, 3, 5, 4, 0], 0.95, func(i: int, t: float) -> Vector3:
				if i == 5:
					return Sk.P(h.position, 2.0) + Vector3(0, 0, -0.10)
				return Sk.P(h.position, 0.42) + Sk.dir_of(TAU * i / 5.0 + 0.9 * t + 0.3) * 0.92)
		"echo":
			return [_worn(h, "phones", 0.72, func(x: Fx.El, t: float) -> void:
					x.n.position = Sk.P(h.position, 1.16 + 0.05 * absf(sin(t * 9.5)))
					x.n.rotation = Vector3(-0.20, 0, 0.10 * sin(t * 9.5))), _orbit(h, "note", 2, {"r": 0.80, "y": 0.75, "size": 0.75, "spin": 1.4})]
		"breakwater":
			return [_worn(h, "gate", 0.74, func(x: Fx.El, _t: float) -> void:
					x.n.position = Sk.P(h.position) + Sk.dir_of(h.face) * 0.64
					x.n.rotation = Vector3(0, -float(h.face) - PI / 2, 0))]
		"harborlight":
			return [_worn(h, "lantern", 0.80, func(x: Fx.El, t: float) -> void:
					x.n.position = Sk.P(h.position, 1.28 + 0.06 * sin(t * 4.0)) + Vector3(0.66, 0, -0.10)
					x.n.rotation = Vector3(0, 0, 0.24 * sin(t * 5.5))),
				_at(f.decal(Fx.GLOW, Sk.P(h.position), 0.85, 1.0, [sk.pal("_lamp")[1], sk.pal("_lamp")[1], sk.pal("_lamp")[2], sk.pal("_lamp")[3]], {"held": true, "pw": 0.9, "prio": -4}), h)]
		"banner":
			return [_worn(h, "flag", 0.62, func(x: Fx.El, t: float) -> void:
					x.n.position = Sk.P(h.position, 0.72) + Vector3(-0.10, 0, -0.26)
					x.n.rotation = Vector3(-0.10, 0.2 * sin(t * 7.0), 0.16 + 0.05 * sin(t * 9.0)))]
	# from an item: a thin shell in the colour of the side
	return [_at(f.dome(0, Sk.P(h.position, 0.72), 0.78, 1.0, [Color.WHITE, sc.lightened(0.35), sc, sc], {"held": true, "tall": 1.20, "al0": 0.26}), h)]

## what a broken shield is made of
const BROKEN := {"aegis": ["shield", 0.34], "frost": ["ice", 0.34], "rail": ["gear", 0.9], "bedrock": ["slab", 0.38], "seer": ["star", 0.7], "echo": ["note", 0.7], "breakwater": ["gate", 0.28], "harborlight": ["chunk", 0.8], "banner": ["petal", 1.2]}

func _bound(h, by: String) -> Array:                            # rooted: his feet, and what holds them
	match by:
		"frost": return [_orbit(h, "ice", 7, {"r": 0.50, "y": 0.0, "size": 0.62, "spin": 0.0, "lean": 0.42, "low": 0.14})]
		"bedrock": return [_orbit(h, "slab", 5, {"r": 0.52, "y": 0.22, "size": 0.66, "spin": 0.0, "lean": 0.30, "low": 0.10})]
		"falcon": return [_orbit(h, "plume", 6, {"r": 0.62, "y": 0.16, "size": 0.62, "spin": 0.0, "lean": -0.55, "low": 0.05})]
		"breakwater": return [_orbit(h, "gate", 4, {"r": 0.50, "y": -0.06, "size": 0.62, "spin": 0.0, "turn": PI / 4, "low": 0.24})]
		"seer":
			return _stars(5, [0, 2, 4, 1, 3, 0], 1.15, func(i: int, t: float) -> Vector3:
				return Sk.P(h.position, 0.28 + 0.10 * sin(i * 2.0)) + Sk.dir_of(TAU * i / 5.0 + 0.5 * t) * lerpf(2.0, 0.95, minf(t / 0.12, 1.0)))
		"cinderline":
			return [f.string("rope", 0.30, 1.0, func(t: float) -> PackedVector3Array:
				var out := PackedVector3Array()
				var k: float = _k(t, 0.14)
				for i in int(30 * k) + 2:
					out.append(Sk.P(h.position, 0.35 + 0.42 * i / 31.0) + Sk.dir_of(i / 31.0 * TAU * 2.0 + 0.6) * (0.56 + 0.9 * (1.0 - k)))
				return out, {"held": true, "most": 26, "worn": true, "shadow": false})]
	return [_over("st_shackle", shackle, 0.22, 1.2, h)]

func _gather(h, n: int, R: float, speed: float) -> Fx.El:       # his own things are drawn in, again and again
	var g: Array = GATHER.get(str(h.hid), ["star", 0.8])
	return f.flock(g[0], n, 1.0, func(i: int, t: float) -> Transform3D:
		var u: float = fposmod(t * speed + float(i) / n, 1.0)
		var a: float = TAU * i / n * 3.0 + t * 2.5 + 1.6 * u
		var s: float = float(g[1]) * smoothstep(0.0, 0.25, u) * (1.0 - smoothstep(0.75, 1.0, u)) * _k(t, 0.12)
		return Transform3D(sk._basis(a + PI / 2, maxf(s, 0.001)) * Basis(Vector3(0, 0, 1), t * 4.0 + i), Sk.P(h.position, 0.18 + 0.75 * u * u) + Sk.dir_of(a) * R * (1.0 - 0.62 * u)), {"held": true, "worn": true, "shadow": false})

func _lit(e, v: float) -> void:
	if e is Fx.El and e.on:
		if e.m != null:
			e.m.set_shader_parameter("hit", v)
		elif e.n is GeometryInstance3D:
			(e.n as GeometryInstance3D).set_instance_shader_parameter("flash", v * 0.85)

func sync(h, vis: bool, top: float) -> void:
	if not on.has(h):
		on[h] = {}
		memo[h] = {"bar": 0.0, "full": false, "by": ""}
	var m: Dictionary = memo[h]
	var c: Array = sk.pal(str(h.hid))
	var p := Sk.P(h.position)
	var sc: Color = vw.side_col(h.team)
	var bf: Dictionary = h.buffs
	var held := {"held": true}
	var ban: bool = vis and bf.has("banish")                       # the armillary sphere itself: fx_fine.gd, 星语 R
	# ---- the shield
	var bar: float = h.barrier if vis else 0.0
	var has: bool = bar > 1.0 and not ban
	var by: String = str(h.by.get("barrier", ""))
	if has and by != str(m["by"]) and on[h].has("shield"):         # a new one from somebody else takes its place
		_want(h, "shield", false, Callable())
	if has and not on[h].has("shield"):
		vw.sfx("shield_up", 1.0, -10.0, 0.15)
		m["by"] = by
	_want(h, "shield", has, func() -> Array: return _shield(h, by, sc), 0.18)
	if has:
		m["hit"] = maxf(0.0, float(m.get("hit", 0.0)) - 0.10)
		if bar < float(m["bar"]) - 6.0:
			m["hit"] = 1.0
		for e in on[h]["shield"]:
			_lit(e, m["hit"])
	elif float(m["bar"]) > 6.0 and vis and h.barrier <= 1.0 and h.barrier_t > 0.05:
		vw.sfx("shield_break", 1.0, -6.0, 0.1)
		if BROKEN.has(str(m["by"])):
			var b: Array = BROKEN[str(m["by"])]
			sk._toss(b[0], p + Vector3(0, 0.7, 0), 1.5, 7, b[1], 0.0, PI, 0.6, 0.9)
		else:
			f.sparks(p + Vector3(0, 0.8, 0), "hex", 13, 0.55, [Color.WHITE, sc.lightened(0.35), sc, sc], {"speed": 3.6, "up": 3.0, "r0": 0.6, "ring": 1.0, "face": 0.0, "size": 1.2})
	m["bar"] = bar
	# ---- what stops him. Rooted: the thing of whoever did it; the others are signs over his head
	_want(h, "root", vis and bf.has("root"), func() -> Array: return _bound(h, str(h.by.get("root", ""))))
	_want(h, "stun", vis and h.stun > 0.05 and not ban, func() -> Fx.El: return _over("st_stars", stars, top + 0.05, 5.0, h))
	_want(h, "silence", vis and h.silence > 0.05, func() -> Fx.El: return _over("st_mute", mute, top + 0.30, 0.0, h))
	_want(h, "taunt", vis and bf.has("taunt"), func() -> Fx.El: return _over("st_rage", rage, top + 0.35, 0.0, h))
	_want(h, "slow", vis and h.slow > 0.05 and not bf.has("root"), func() -> Fx.El:      # cold drops running off him; no target under his feet
		var cold := [Color("eaf6ff"), Color("7fb4ff"), Color("3f63d8"), Color("20307e")]
		return _at(f.sparks(p + Vector3(0, 1.15, 0), "drop", 9, 0.8, cold, {"held": true, "loop": 1.0, "speed": 0.05, "up": -1.0, "grav": -2.5, "r0": 0.52, "ring": 1.0, "size": 1.25}), h))
	# ---- what helps him
	var quick: bool = bf.has("haste") and float(bf["haste"]["t"]) > AURA
	_want(h, "haste", vis and quick, func() -> Fx.El:
		var e := f.ribbon(Fx.TAIL, p, p, 0.50, 1.0, [Color("f2ffff"), Color("8ff5e4"), Color("38c0d8"), Color("20607e")], held)
		var last := [p]
		e.tick = func(x: Fx.El, d: float) -> void:
			var q := Sk.P(h.position, 0.28)
			last[0] = (last[0] as Vector3).lerp(q, 1.0 - exp(-7.0 * d))
			f.span(x, last[0], q)
		return e)
	_want(h, "as", vis and bf.has("as") and float(bf["as"]["t"]) > AURA, func() -> Fx.El:
		return _at(f.sparks(p, "arrow", 6, 0.8, [Color("fff0c0"), Color("ffb04a"), Color("ff7a3c"), Color("ff7a3c")], {"held": true, "loop": 1.0, "speed": 0.05, "up": 2.2, "grav": 0.0, "r0": 0.62, "ring": 1.0, "face": 2.0, "size": 1.0}), h))
	_want(h, "regen", vis and bf.has("regen") and float(bf["regen"]["t"]) > AURA, func() -> Fx.El:
		return _at(f.sparks(p, "plus", 4, 1.0, sk.pal("_heal"), {"held": true, "loop": 1.0, "speed": 0.05, "up": 1.7, "grav": 0.0, "r0": 0.6, "face": 2.0, "size": 1.0}), h))
	_want(h, "dr", vis and not has and bf.has("dr") and float(bf["dr"]["t"]) > AURA, func() -> Fx.El:      # tougher for a while: small plates rise, nothing on the floor
		return _at(f.sparks(p, "hex", 4, 1.1, [Color.WHITE, sc.lightened(0.3), sc, sc], {"held": true, "loop": 1.0, "speed": 0.05, "up": 1.5, "grav": 0.0, "r0": 0.62, "ring": 1.0, "face": 2.0, "size": 0.9}), h))
	# ---- the marks of two heroes
	_want(h, "mark", vis and h.mark > 0.05, func() -> Fx.El: return _orbit(h, "petal", 3, {"r": 0.60, "y": 0.10, "size": 1.35, "spin": 1.6, "lean": 0.25}))
	_want(h, "zap", vis and h.charged > 0.05, func() -> Fx.El:
		return f.flock("pixel", 5, 1.0, func(i: int, t: float) -> Transform3D:
			var n: float = floorf(t * 9.0 + i * 0.37)
			var a: float = 43.7 * absf(sin(n * 12.9 + i * 7.1))
			return Transform3D(Basis.from_scale(Vector3.ONE * (0.6 + 1.1 * absf(sin(n * 3.1 + i)))), Sk.P(h.position, snappedf(0.2 + 1.1 * absf(sin(n * 5.3 + i * 2.0)), 0.15)) + sk._grid(Sk.dir_of(a) * 0.58, 0.12)), {"held": true, "worn": true, "shadow": false}))
	# ---- he is about to do something
	var chg: bool = vis and h.charging != ""
	_want(h, "charge", chg, func() -> Array: return [f.flash(Fx.ORB, p, 0.4, 1.0, c, held), _gather(h, 5, 0.95, 1.5)], 0.08)
	if chg:
		var fw := Sk.dir_of(h.face)
		var o: Array = on[h]["charge"]
		o[0].n.position = p + fw * 0.62 + Vector3(0, 0.85, 0)
		o[0].n.scale = Vector3.ONE * (0.30 + 0.60 * h.charge)
		if h.charge >= 1.0 and not bool(m["full"]):
			f.flash(Fx.STAR, o[0].n.position, 2.1, 0.16, c, {"n": 4.0})
		m["full"] = h.charge >= 1.0
	else:
		m["full"] = false
	_want(h, "wind", vis and h.casting() and h.cast_skill == "r", func() -> Array:
		return [_gather(h, 9, 1.55, 2.4), _at(f.sparks(p + Vector3(0, 0.2, 0), "streak", 13, 0.35, c, {"held": true, "loop": 1.0, "speed": -3.0, "up": 1.6, "grav": 0.0, "drag": 0.0, "r0": 1.5, "ring": 1.0, "size": 1.0}), h)], 0.1)
	# 绯刃 Q: as many small moons as attacks left
	if "oath_n" in h.kit:
		for i in 3:
			_want(h, "oath%d" % i, vis and i < h.kit.oath_n, func() -> Fx.El:
				return _worn(h, "moon", 0.62, func(x: Fx.El, _t: float) -> void:
					var a: float = vw.tt * 3.6 + TAU * i / 3.0
					x.n.position = Sk.P(h.position, 0.66) + Sk.dir_of(a) * 0.80
					x.n.rotation = Vector3(-0.6, 0, a * 1.5)))
