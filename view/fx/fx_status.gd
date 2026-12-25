extends RefCounted
## 挂在英雄身上的状态：护盾、眩晕、定身、沉默、减速、嘲讽、放逐、加速、攻速、血印、感电、蓄力、放大招前的起手。
## 只读英雄的状态，出现和消失都由这里补上；光环类的常驻增益（剩余时间总是很短）不画，免得满屏都是。
const Fx := preload("res://view/fx/fx3d.gd")
const Sk := preload("res://view/fx/fx_skills.gd")
const K := preload("res://toy/kit.gd")
const AURA := 0.65        # auras refresh for 0.6 s: anything longer comes from a skill

var f: Fx
var sk: Sk
var vw
var on := {}               # hero -> {name: El or Array of El}
var memo := {}             # hero -> {"bar", "full"}

static func _ring_of(make: Callable, n: int, r: float) -> Node3D:
	var o := Node3D.new()
	for i in n:
		var a := TAU * i / n
		var c: Node3D = make.call()
		c.position = Vector3(cos(a) * r, 0, sin(a) * r)
		c.rotation.y = -a
		o.add_child(c)
	return o

static func stars() -> Node3D:
	return _ring_of(func() -> Node3D:
		var n := Node3D.new()
		K.part(n, K.plate(K.star_poly(5, 0.15, 0.068), 0.05, 0.012), K.glow(Color("ffe66b"), 1.8), Vector3.ZERO, Vector3(-40, 0, 0))
		return n, 4, 0.44)

static func shackle() -> Node3D:
	return _ring_of(func() -> Node3D:
		var n := Node3D.new()
		K.part(n, K.torus(0.12, 0.038, 12, 6), K.mat(Color("c9b8ff"), {"gloss": 0.5, "emit": 0.25}), Vector3.ZERO, Vector3(0, 0, 90))
		return n, 10, 0.56)

static func mute() -> Node3D:
	var n := Node3D.new()
	K.part(n, K.ell(Vector3(0.24, 0.20, 0.05), 20, 10), K.mat(Color("f2ecff"), {"emit": 0.4}))
	K.part(n, K.plate([Vector2(-0.10, -0.12), Vector2(0.04, -0.14), Vector2(-0.12, -0.30)], 0.06, 0.01), K.mat(Color("f2ecff"), {"emit": 0.4}))
	for a in [45.0, -45.0]:
		K.part(n, K.rbox(Vector3(0.27, 0.060, 0.05), 0.015, 1), K.glow(Color("ff3d62"), 1.6), Vector3(0, 0, 0.055), Vector3(0, 0, a))
	return n

static func rage() -> Node3D:
	var n := Node3D.new()
	for i in 4:
		var c := K.pivot(n, Vector3.ZERO, Vector3(0, 0, 90.0 * i))
		K.part(c, K.rbox(Vector3(0.055, 0.17, 0.05), 0.02, 1), K.glow(Color("ff4a3c"), 1.8), Vector3(0.075, 0.15, 0))
		K.part(c, K.rbox(Vector3(0.17, 0.055, 0.05), 0.02, 1), K.glow(Color("ff4a3c"), 1.8), Vector3(0.15, 0.075, 0))
	return n

func clear() -> void:
	on = {}
	memo = {}

func _want(h, name: String, yes: bool, make: Callable, out := 0.25) -> void:
	var m: Dictionary = on[h]
	if yes and not m.has(name):
		m[name] = make.call()
	elif not yes and m.has(name):
		for e in (m[name] if m[name] is Array else [m[name]]):
			if e.m == null:
				f.drop(e)
			else:
				f.let_go(e, out)
		m.erase(name)

func _over(key: String, make: Callable, y: float, spin: float, h) -> Fx.El:
	var e := f.prop(key, make, Sk.P(h.position, y), 1.0, {"held": true})
	e.tick = func(x: Fx.El, d: float) -> void:
		x.n.position = Sk.P(h.position, y + (0.05 * sin(x.t * 6.0) if spin == 0.0 else 0.0))
		x.n.rotation.y += spin * d
		x.n.scale = Vector3.ONE * Sk.Fx_ease(x.t / 0.18)
	return e

func _at(e: Fx.El, h, y := 0.0) -> Fx.El:
	var y0: float = e.n.position.y + y
	e.tick = func(x: Fx.El, _d: float) -> void: x.n.position = Sk.P(h.position, y0)
	return e

## the mark on the ground under a hero: a drawn circle, in the new look the painted sign of the hero
const SIGN := {"aegis": "wave", "blade": "moon", "lumen": "sun"}
func _sign(id: String, p: Vector3, r: float, c: Array, n: float, spin: float) -> Fx.El:
	if GameSettings.fine_art and SIGN.has(id):
		return f.ground(SIGN[id], p, r, 1.0, c, {"held": true, "spin": spin, "from": 1.5, "grow": 0.22, "e": 1.3, "body": 0.5})
	return f.decal(Fx.CIRCLE, p, r, 1.0, c, {"held": true, "n": n, "spin": spin, "grow": 0.2})

func sync(h, vis: bool, top: float) -> void:
	if not on.has(h):
		on[h] = {}
		memo[h] = {"bar": 0.0, "full": false, "zap": 0.0}
	var m: Dictionary = memo[h]
	var c: Array = sk.pal(str(h.hid))
	var p := Sk.P(h.position)
	var sc: Color = vw.side_col(h.team)
	var bf: Dictionary = h.buffs
	var held := {"held": true}
	var ban: bool = vis and bf.has("banish")
	_want(h, "banish", ban, func() -> Fx.El: return _at(f.dome(3, p + Vector3(0, 0.75, 0), 0.95, 1.0, sk.pal("seer"), {"held": true, "tall": 1.15}), h))
	# the shield: a shell of plates in the colour of the side, lights up when it is hit, bursts when it is broken
	var bar: float = h.barrier if vis else 0.0
	var has: bool = bar > 1.0 and not ban
	if has and not on[h].has("shield"):
		vw.sfx("shield_up", 1.0, -10.0, 0.15)
	_want(h, "shield", has, func() -> Fx.El: return _at(f.dome(0, p + Vector3(0, 0.72, 0), 0.80, 1.0, [Color.WHITE, sc.lightened(0.35), sc, sc], {"held": true, "tall": 1.20, "al0": 0.85 if not GameSettings.fine_art else 0.50}), h), 0.12)
	if has:
		m["hit"] = maxf(0.0, float(m.get("hit", 0.0)) - 0.10)
		if bar < float(m["bar"]) - 6.0:
			m["hit"] = 1.0
		on[h]["shield"].m.set_shader_parameter("hit", m["hit"])
	elif float(m["bar"]) > 6.0 and vis and h.barrier <= 1.0 and h.barrier_t > 0.05:
		vw.sfx("shield_break", 1.0, -6.0, 0.1)
		f.sparks(p + Vector3(0, 0.8, 0), "hex", 13, 0.55, [Color.WHITE, sc.lightened(0.35), sc, sc], {"speed": 3.6, "up": 3.0, "r0": 0.6, "ring": 1.0, "face": 0.0, "size": 1.2})
		f.flash(Fx.RING, p + Vector3(0, 0.8, 0), 2.2, 0.22, [Color.WHITE, sc.lightened(0.35), sc, sc])
	m["bar"] = bar
	_want(h, "stun", vis and h.stun > 0.05 and not ban, func() -> Fx.El: return _over("st_stars", stars, top + 0.05, 5.0, h))
	_want(h, "root", vis and bf.has("root"), func() -> Fx.El: return _over("st_shackle", shackle, 0.22, 1.2, h))
	_want(h, "silence", vis and h.silence > 0.05, func() -> Fx.El: return _over("st_mute", mute, top + 0.30, 0.0, h))
	_want(h, "taunt", vis and bf.has("taunt"), func() -> Fx.El: return _over("st_rage", rage, top + 0.35, 0.0, h))
	_want(h, "slow", vis and h.slow > 0.05, func() -> Array:
		var cold := [Color("eaf6ff"), Color("7fb4ff"), Color("3f63d8"), Color("20307e")]
		return [_at(f.decal(Fx.SWIRL, p, 0.78, 1.0, cold, {"held": true, "n": 3.0, "spin": -0.25, "prio": -3}), h),
			_at(f.sparks(p + Vector3(0, 1.2, 0), "drop", 6, 0.8, cold, {"held": true, "loop": 1.0, "speed": 0.05, "up": -1.0, "grav": -2.5, "r0": 0.5, "ring": 1.0, "size": 1.0}), h)])
	var quick: bool = bf.has("haste") and float(bf["haste"]["t"]) > AURA
	_want(h, "haste", vis and quick, func() -> Fx.El:
		var e := f.ribbon(Fx.TAIL, p, p, 0.55, 1.0, [Color("f2ffff"), Color("8ff5e4"), Color("38c0d8"), Color("20607e")], held)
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
	_want(h, "dr", vis and bf.has("dr") and float(bf["dr"]["t"]) > AURA, func() -> Fx.El: return _at(f.decal(Fx.HEX, p, 0.95, 1.0, [Color.WHITE, sc.lightened(0.3), sc, sc], held), h))
	_want(h, "mark", vis and h.mark > 0.05, func() -> Fx.El: return _at(_sign("blade", p, 0.92, sk.pal("blade"), 3.0, 1.4), h))
	if vis and h.charged > 0.05:
		m["zap"] = float(m["zap"]) + 1.0
		if int(m["zap"]) % 16 == 0:
			var a := f.rng.randf() * TAU
			f.ribbon(Fx.BOLT, p + Sk.dir_of(a) * 0.55 + Vector3(0, 0.2, 0), p + Sk.dir_of(a + 1.8) * 0.45 + Vector3(0, 1.3, 0), 0.45, 0.2, sk.pal("drift"))
	# charging: light gathers in the hand; a ring when it is full
	var chg: bool = vis and h.charging != ""
	_want(h, "charge", chg, func() -> Array:
		return [f.flash(Fx.ORB, p, 0.4, 1.0, c, held),
			f.sparks(p, "streak", 13, 0.34, c, {"held": true, "loop": 1.0, "speed": -2.6, "up": 0.0, "grav": 0.0, "drag": 0.0, "r0": 0.95, "ring": 1.0, "size": 0.9}),
			_at(_sign(str(h.hid), p, 0.95, c, 6.0, 2.0), h)], 0.08)
	if chg:
		var fw := Sk.dir_of(h.face)
		var o: Array = on[h]["charge"]
		o[0].n.position = p + fw * 0.62 + Vector3(0, 0.85, 0)
		o[0].n.scale = Vector3.ONE * (0.30 + 0.60 * h.charge)
		o[1].n.position = o[0].n.position
		if h.charge >= 1.0 and not bool(m["full"]):
			f.flash(Fx.RING, o[0].n.position, 2.4, 0.28, c)
			f.flash(Fx.STAR, o[0].n.position, 1.7, 0.14, c, {"n": 4.0})
		m["full"] = h.charge >= 1.0
	else:
		m["full"] = false
	# the ultimate is announced: the circle under the caster closes while he winds up
	_want(h, "wind", vis and h.casting() and h.cast_skill == "r", func() -> Array:
		return [_at(_sign(str(h.hid), p, 1.35, c, 6.0, 3.0), h),
			_at(f.sparks(p + Vector3(0, 0.2, 0), "streak", 18, 0.35, c, {"held": true, "loop": 1.0, "speed": -3.0, "up": 1.6, "grav": 0.0, "drag": 0.0, "r0": 1.5, "ring": 1.0, "size": 1.1}), h)], 0.1)
	# 绯刃 Q: as many blades as attacks left
	if "oath_n" in h.kit:
		for i in 3:
			_want(h, "oath%d" % i, vis and i < h.kit.oath_n, func() -> Fx.El:
				var e := f.prop("swordS", preload("res://view/fx/fx_props.gd").sword, p, 1.0, {"held": true, "size": 0.42})
				e.tick = func(x: Fx.El, _d: float) -> void:
					var a: float = vw.tt * 3.6 + TAU * i / 3.0
					x.n.position = Sk.P(h.position, 0.62) + Sk.dir_of(a) * 0.78
					x.n.rotation = Vector3(0, -a, 0)
				return e)
