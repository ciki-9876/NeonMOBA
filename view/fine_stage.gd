extends RefCounted
## The arena of the new look (样片): painted ground, baked props (tools/hero3d), living bushes, a crystal heart, crowd and
## light. Built into the same `arena` node by view3d.gd when GameSettings.fine_art is on and the map has a painted ground.
## It draws the same terrain the match uses; nothing here changes the rules.
const K := preload("res://toy/kit.gd")
const St := preload("res://toy/stage.gd")
const DIR := "res://art/hero3d/"
const PROP := preload("res://toy/rig.gdshader")
const U := 0.01
const Maps := preload("res://game/maps.gd")
const WALL_TOP := 0.80

var vw
var arena: Node3D
var gm
var tt := 0.0
var hype := 0.0
var floor_m: ShaderMaterial
var leaf_m: Array = []
var crowd_m: Array = []
var gem_m: ShaderMaterial
var gem: Node3D
var rings: Array = []
var lift := 0.0
var motes: GPUParticles3D
var water_m: Array = []
var break_n: Array = []          # [[Rect2, node], ...] the walls an ultimate can smash

static func has(map_id: String) -> bool:
	return ResourceLoader.exists(DIR + "floor_%s.webp" % map_id)

static func _prop_mat(id: String) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = PROP
	m.set_shader_parameter("tex", load(DIR + id + "_col.png"))
	m.set_shader_parameter("mask", load(DIR + id + "_mask.png"))
	m.set_shader_parameter("glow", 1.5)
	m.set_shader_parameter("bright", 0.56)
	m.set_shader_parameter("stone", 1.0)
	m.set_shader_parameter("shade", Color(0.50, 0.51, 0.58))
	return m

func _prop(id: String, p: Vector3, rot := 0.0, sc := Vector3.ONE, mat: ShaderMaterial = null) -> Node3D:
	var n: Node3D = (load(DIR + id + ".glb") as PackedScene).instantiate()
	arena.add_child(n)
	n.position = p
	n.rotation.y = rot
	n.scale = sc
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).material_override = mat if mat != null else _prop_mat(id)
	return n

func build(view) -> void:
	vw = view
	gm = vw.gm
	arena = vw.arena
	var R: float = gm.C.ARENA_R * U
	floor_m = ShaderMaterial.new()
	floor_m.shader = preload("res://toy/fine/floor.gdshader")
	floor_m.set_shader_parameter("tex", load(DIR + "floor_%s.webp" % gm.map_id))
	floor_m.set_shader_parameter("neon", load(DIR + "neon_%s.png" % gm.map_id))
	var F: Vector2 = gm.terrain.field * U           # a long map: a rectangle (tools/hero3d/floor_long.py)
	floor_m.set_shader_parameter("ext", 13.0 * R / 12.5)
	if F != Vector2.ZERO:
		var pic: Vector2 = F + Vector2.ONE * F.x / float(Maps.MAPS[gm.map_id]["field"].x * U)      # field + 1 m before sizing
		floor_m.set_shader_parameter("ext", pic.x)
		floor_m.set_shader_parameter("ratio", pic.y / pic.x)
	floor_m.set_shader_parameter("ally", vw.side_col(0))
	floor_m.set_shader_parameter("foe", vw.side_col(1))
	var ground: Mesh = K.disc(R + 0.45, 96)
	if F != Vector2.ZERO:
		ground = PlaneMesh.new()
		ground.size = (F + Vector2(0.45, 0.45)) * 2.0
	var fl := K.part(arena, ground, floor_m)
	fl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if F != Vector2.ZERO:
		_rim_box(F)
	else:
		_rim(R)
	_crowd(R)
	var t = gm.terrain
	var pm := _prop_mat("pillar")
	for i in t.circles.size():
		var pl: Array = t.circles[i]
		_prop("pillar", vw.p3(pl[0]), 0.4 * i, Vector3.ONE * (float(pl[1]) * U / 0.62), pm)
		vw.arena_lights.append(St.omni(vw.w3, vw.p3(pl[0], 1.7), Color("ffe6b0"), 0.30, 2.4))
	var wm := _prop_mat("wall")
	var weak := _prop_mat("wall")            # the ones that break: warm brick, cracks that glow
	weak.set_shader_parameter("bright", 0.74)
	weak.set_shader_parameter("shade", Color(0.80, 0.42, 0.26))
	break_n = []
	for rc in t.rects:
		var along: bool = rc.size.x >= rc.size.y
		var ln: float = (rc.size.x if along else rc.size.y) * U
		var can: bool = t.breaks.has(rc)
		var wn := _prop("wall", vw.p3(rc.get_center()), 0.0 if along else PI / 2, Vector3(ln / 6.0, 1, (rc.size.y if along else rc.size.x) * U / 0.6), weak if can else wm)
		if can:
			break_n.append([rc, wn, _cracks(rc), _rubble(rc)])
	_pools(t.water)
	_bushes(t.brush)
	match str(gm.rounds.obj.id):
		"cart": vw._cart()
		"throne": vw._throne()
		"zone": vw._zone()
		_: _core() if vw.mv == null else vw.mv.build()
	_motes(R)
	for tm in 2:
		var c: Color = vw.side_col(tm)
		var bm := K.part(arena, K.lathe([Vector2(2.02 * R / 12.5, 1.5), Vector2(2.02 * R / 12.5, 0.0)], 48), K.add_glow(Color(c, 0.05), 1.0), vw.p3(gm.home_pos(tm)))
		bm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		vw.arena_lights.append(St.omni(vw.w3, vw.p3(gm.home_pos(tm), 1.4), c, 1.0, 5.0))

## the edge of the platform: pale stone, a dark step, a line of light in the colour of the side
func _rim(R: float) -> void:
	var stone := K.mat(Color("77787e"), {"rim": 0.15, "line": 0.0, "shade": Color(0.50, 0.51, 0.58)})
	var dark := K.mat(Color("2a2b30"), {"rim": 0.1, "line": 0.0})
	K.part(arena, K.lathe([Vector2(R + 0.40, 0.0), Vector2(R + 0.44, 0.13), Vector2(R + 0.52, 0.17), Vector2(R + 0.98, 0.17), Vector2(R + 1.06, 0.11), Vector2(R + 1.06, -0.12)], 96), stone)
	K.part(arena, K.lathe([Vector2(R + 1.06, -0.10), Vector2(R + 1.22, -0.16), Vector2(R + 1.10, -0.9), Vector2(R + 0.6, -2.4)], 96), dark)
	for tm in 2:
		var a0: float = PI * 0.53 if tm == 0 else -PI * 0.47
		K.part(arena, K.torus(R + 0.75, 0.050, 90, 8, a0, a0 + PI * 0.94), K.glow(vw.side_col(tm), 1.45), Vector3(0, 0.185, 0)).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# studs with a lamp every few metres
	var stud := MultiMesh.new()
	stud.transform_format = MultiMesh.TRANSFORM_3D
	stud.mesh = K.rbox(Vector3(0.34, 0.16, 0.62), 0.05)
	stud.instance_count = 36
	for i in 36:
		var a: float = TAU * i / 36.0
		stud.set_instance_transform(i, Transform3D(Basis(Vector3.UP, -a + PI / 2), Vector3(cos(a) * (R + 0.75), 0.17, sin(a) * (R + 0.75))))
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = stud
	mi.material_override = K.mat(Color("b39a4e"), {"rim": 0.2, "gloss": 0.5, "line": 0.0})
	arena.add_child(mi)

## ... of a long map: the same three materials as straight pieces
func _rim_box(F: Vector2) -> void:
	var stone := K.mat(Color("77787e"), {"rim": 0.15, "line": 0.0, "shade": Color(0.50, 0.51, 0.58)})
	var dark := K.mat(Color("2a2b30"), {"rim": 0.1, "line": 0.0})
	for sg in [-1.0, 1.0]:
		K.part(arena, K.rbox(Vector3(F.x * 2 + 2.1, 0.30, 0.66), 0.05), stone, Vector3(0, 0.02, sg * (F.y + 0.73)))
		K.part(arena, K.rbox(Vector3(0.66, 0.30, F.y * 2 + 2.1), 0.05), stone, Vector3(sg * (F.x + 0.73), 0.02, 0))
		K.part(arena, K.rbox(Vector3(F.x * 2 + 2.0, 2.4, 0.5), 0.05), dark, Vector3(0, -1.3, sg * (F.y + 0.72)))
		K.part(arena, K.rbox(Vector3(0.5, 2.4, F.y * 2 + 2.0), 0.05), dark, Vector3(sg * (F.x + 0.72), -1.3, 0))
	for tm in 2:
		var sx: float = -1.0 if tm == 0 else 1.0
		var g := K.glow(vw.side_col(tm), 1.45)
		var bits := [K.part(arena, K.rbox(Vector3(0.09, 0.05, F.y * 2 + 1.5), 0.02), g, Vector3(sx * (F.x + 0.75), 0.185, 0))]
		for sg in [-1.0, 1.0]:
			bits.append(K.part(arena, K.rbox(Vector3(F.x + 0.35, 0.05, 0.09), 0.02), g, Vector3(sx * (F.x + 1.1) * 0.5, 0.185, sg * (F.y + 0.75))))
		for b in bits:
			b.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

## glowing cracks on top and on the near face of a wall that breaks
func _cracks(rc: Rect2) -> Node3D:
	var n := K.pivot(arena, vw.p3(rc.get_center()))
	var m := K.glow(Color("ff8a2c"), 1.5)
	var along: bool = rc.size.x >= rc.size.y
	var ln: float = (rc.size.x if along else rc.size.y) * U
	var rg := RandomNumberGenerator.new()
	rg.seed = int(rc.position.x * 7.0 + rc.position.y)
	var a := Vector2(-ln * 0.42, 0.0)
	var i := 0
	var bits := []
	while a.x < ln * 0.40:
		var b := Vector2(a.x + rg.randf_range(0.16, 0.30), (0.24 if i % 2 == 0 else -0.24) * rg.randf_range(0.5, 1.0))
		var c: Vector2 = (a + b) * 0.5
		var tf := Transform3D(Basis(Vector3.UP, -(b - a).angle()).scaled_local(Vector3(a.distance_to(b) + 0.04, 1, 1)), Vector3(c.x, 0.0, c.y))
		bits.append(tf if along else Transform3D(Basis(Vector3.UP, PI / 2), Vector3.ZERO) * tf)
		a = b
		i += 1
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = K.rbox(Vector3(1.0, 0.03, 0.08), 0.010)
	mm.instance_count = bits.size()
	for q in bits.size():
		mm.set_instance_transform(q, bits[q])
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.add_child(mi)
	n.position.y = WALL_TOP
	return n

## what is left of it: flat stones nobody trips over
func _rubble(rc: Rect2) -> Node3D:
	var n := K.pivot(arena, vw.p3(rc.get_center()))
	var m := K.mat(Color("8a6f60"), {"rim": 0.1, "line": 0.0, "shade": Color(0.50, 0.46, 0.50)})
	var rg := RandomNumberGenerator.new()
	rg.seed = int(rc.position.x * 3.0 - rc.position.y)
	var h: Vector2 = rc.size * U * 0.5
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = K.rbox(Vector3(0.2, 0.07, 0.15), 0.02)
	mm.instance_count = int(h.x * h.y * 4.0 * 9.0)
	for i in mm.instance_count:
		var b := Basis.from_euler(Vector3(rg.randf_range(-0.14, 0.14), rg.randf() * PI, rg.randf_range(-0.14, 0.14))).scaled(Vector3.ONE * rg.randf_range(0.5, 1.3))
		mm.set_instance_transform(i, Transform3D(b, Vector3(rg.randf_range(-h.x, h.x), 0.03, rg.randf_range(-h.y, h.y))))
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = m
	n.add_child(mi)
	n.visible = false
	return n

func _pools(list: Array) -> void:
	water_m = []
	var stone := K.mat(Color("6d6e75"), {"rim": 0.15, "line": 0.0, "shade": Color(0.50, 0.51, 0.58)})
	for rc in list:
		var n := K.pivot(arena, vw.p3(rc.get_center()))
		var h: Vector2 = rc.size * U * 0.5
		var m := ShaderMaterial.new()
		m.shader = preload("res://toy/fine/water.gdshader")
		m.set_shader_parameter("half_size", h - Vector2(0.12, 0.12))
		water_m.append(m)
		var pm := PlaneMesh.new()
		pm.size = (h - Vector2(0.10, 0.10)) * 2.0
		K.part(n, pm, m, Vector3(0, 0.03, 0)).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for sg in [-1.0, 1.0]:
			K.part(n, K.rbox(Vector3(h.x * 2, 0.16, 0.16), 0.04), stone, Vector3(0, 0.05, sg * (h.y - 0.08)))
			K.part(n, K.rbox(Vector3(0.16, 0.16, h.y * 2), 0.04), stone, Vector3(sg * (h.x - 0.08), 0.05, 0))

func _crowd(R: float) -> void:
	vw._stands(R)
	# the sticks of the old stands wave now
	crowd_m = []
	for c in arena.get_children():
		if c is MultiMeshInstance3D and (c as MultiMeshInstance3D).material_override is ShaderMaterial and c.has_meta("stick"):
			var m := ShaderMaterial.new()
			m.shader = preload("res://toy/fine/crowd.gdshader")
			m.set_shader_parameter("col", c.get_meta("stick"))
			(c as MultiMeshInstance3D).material_override = m
			crowd_m.append(m)

func _bushes(list: Array) -> void:
	leaf_m = []
	var blade := K.loft([Vector3(0, 0, 0), Vector3(0.02, 0.20, 0.03), Vector3(0.05, 0.42, 0.10), Vector3(0.12, 0.60, 0.24)], [Vector2(0.055, 0.012), Vector2(0.115, 0.014), Vector2(0.085, 0.010), Vector2(0.004, 0.004)], 4, Vector3(0, 0, 1), 3, false)
	var pal := [[Color("16302a"), Color("2c6e52"), Color("7fb064")], [Color("1a352c"), Color("38805a"), Color("9cbc6e")], [Color("142b2a"), Color("286354"), Color("68a47a")]]
	for q in 3:
		var m := ShaderMaterial.new()
		m.shader = preload("res://toy/fine/leaf.gdshader")
		m.set_shader_parameter("root", pal[q][0])
		m.set_shader_parameter("mid", pal[q][1])
		m.set_shader_parameter("tip", pal[q][2])
		leaf_m.append(m)
	var flower := K.ell(Vector3(0.055, 0.035, 0.055), 6, 4)
	for bi in list.size():
		var p: Vector3 = vw.p3(list[bi][0])
		var r: float = float(list[bi][1]) * U
		var rg := RandomNumberGenerator.new()
		rg.seed = 300 + bi
		for q in 3:
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.mesh = blade
			var tufts: int = int(r * r * 5.2)
			mm.instance_count = tufts * 5
			for i in tufts:
				var a: float = rg.randf() * TAU
				var d: float = sqrt(rg.randf()) * r * 0.97
				var c := p + Vector3(cos(a) * d, 0, sin(a) * d)
				var h0: float = rg.randf_range(0.85, 1.35) * lerpf(1.12, 0.78, d / r)
				for j in 5:                        # leaves of one tuft lean away from each other
					var b := Basis(Vector3.UP, TAU * j / 5.0 + a * 3.0).rotated(Vector3(sin(a), 0, cos(a)), 0.10) * Basis(Vector3.RIGHT, rg.randf_range(0.10, 0.42))
					mm.set_instance_transform(i * 5 + j, Transform3D(b.scaled(Vector3.ONE * h0 * rg.randf_range(0.8, 1.1)), c + Vector3(rg.randf_range(-0.05, 0.05), 0, rg.randf_range(-0.05, 0.05))))
			var mi := MultiMeshInstance3D.new()
			mi.multimesh = mm
			mi.material_override = leaf_m[q]
			arena.add_child(mi)
		var fm := MultiMesh.new()
		fm.transform_format = MultiMesh.TRANSFORM_3D
		fm.mesh = flower
		fm.instance_count = int(r * 3.0)
		for i in fm.instance_count:
			var a2: float = rg.randf() * TAU
			var d2: float = sqrt(rg.randf()) * r * 0.9
			fm.set_instance_transform(i, Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * rg.randf_range(0.8, 1.3)), p + Vector3(cos(a2) * d2, rg.randf_range(0.50, 0.68), sin(a2) * d2)))
		var fi := MultiMeshInstance3D.new()
		fi.multimesh = fm
		fi.material_override = K.mat(Color("e8dfc0"), {"rim": 0.2, "line": 0.0, "emit": 0.10})
		arena.add_child(fi)

func _core() -> void:
	vw.core_node = K.pivot(arena, vw.p3(gm.rounds.obj.pos()))
	var cn: Node3D = vw.core_node
	var r: float = gm.rounds.obj.radius() * U
	var q := MeshInstance3D.new()
	q.mesh = vw._quad(r * 2.0 * 1.06)
	vw.core_mat = vw._area_mat(2, vw.side_col(0), r)
	vw.core_mat.set_shader_parameter("col2", vw.side_col(1))
	vw.core_mat.set_shader_parameter("boost", 1.10)
	q.material_override = vw.core_mat
	q.position.y = 0.032
	cn.add_child(q)
	_prop("pedestal", vw.p3(gm.rounds.obj.pos(), -0.050))
	gem = K.pivot(cn, Vector3(0, 1.75, 0), Vector3.ZERO, "crystal")
	gem_m = ShaderMaterial.new()
	gem_m.shader = preload("res://toy/fine/crystal.gdshader")
	var g := K.part(gem, K.crystal(0.36, 0.66, 0.52, 7), gem_m)
	g.layers = 2
	for i in 4:                        # splinters that circle it
		var s := K.part(gem, K.crystal(0.075, 0.16, 0.11, 5), gem_m, Vector3(cos(TAU * i / 4.0) * 0.66, 0.12 * (1 if i % 2 == 0 else -1), sin(TAU * i / 4.0) * 0.66), Vector3(18, 0, 14))
		s.layers = 2
	for c in gem.get_children():
		c.set_meta("y0", (c as Node3D).position.y)
	rings = []
	for k in 2:
		var rg := K.pivot(cn, Vector3(0, 1.75, 0))
		var rm := K.part(rg, K.torus(0.86 + 0.16 * k, 0.026, 56, 8, 0.0, TAU * 0.82), K.mat(Color("ffd84a"), {"gloss": 0.9, "emit": 0.35, "line": 0.0, "rim": 0.6}))
		rm.layers = 2
		rings.append(rg)
	vw.core_beam = K.part(cn, K.lathe([Vector2(0.50, 6.0), Vector2(0.62, 0.0)], 32), K.add_glow(Color(1.0, 0.86, 0.42, 0.016), 1.0))
	vw.core_beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	vw.core_light = St.omni(vw.w3, vw.p3(gm.rounds.obj.pos(), 1.7), Color("ffe08a"), 0.7, 4.6)
	vw.core_light.light_cull_mask = 1
	vw.arena_lights.append(vw.core_light)

## a prop as a node of its own, not placed yet
func _loose(id: String, glow := 1.5, bright := 0.62) -> Node3D:
	var n: Node3D = (load(DIR + id + ".glb") as PackedScene).instantiate()
	var m := _prop_mat(id)
	m.set_shader_parameter("glow", glow)
	m.set_shader_parameter("bright", bright)
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).material_override = m
	return n

func _gem_mat() -> ShaderMaterial:
	gem_m = ShaderMaterial.new()
	gem_m.shader = preload("res://toy/fine/crystal.gdshader")
	return gem_m

## 推车: the same children as toy/cart_model.gd (wheel0..3, crystal, flag), so view3d.gd moves both the same way
func cart() -> Node3D:
	var n := Node3D.new()
	n.add_child(_loose("cart"))
	var i := 0
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			var w := K.pivot(n, Vector3(0.50 * sx, 0.245, 0.50 * sz), Vector3.ZERO, "wheel%d" % i)
			var g := _loose("cart_wheel")
			g.rotation.y = 0.0 if sz < 0.0 else PI        # the flange runs on the inside of the rail
			w.add_child(g)
			i += 1
	var c := K.pivot(n, Vector3(0, 1.22, 0), Vector3.ZERO, "crystal")
	K.part(c, K.crystal(0.24, 0.44, 0.34, 7), _gem_mat())
	var f := K.pivot(n, Vector3(-0.66, 1.80, 0), Vector3.ZERO, "flag")
	K.part(f, K.plate([Vector2(0.0, 0.20), Vector2(-0.66, 0.14), Vector2(-0.48, 0.0), Vector2(-0.66, -0.14), Vector2(0.0, -0.20)], 0.05, 0.02), K.mat(Color.WHITE, {"emit": 0.2}))
	return n

func gate(col: Color) -> Node3D:
	var n := Node3D.new()
	for sz in [-1.0, 1.0]:
		var p := _loose("gatepost", 1.5, 0.56)
		p.position = Vector3(0, 0, 0.98 * sz)
		n.add_child(p)
		K.part(n, K.crystal(0.12, 0.24, 0.12, 6), K.glow(col, 1.25), Vector3(0, 1.38, 0.98 * sz))
	K.part(n, K.rbox(Vector3(0.10, 0.03, 1.62), 0.012), K.glow(col, 1.4), Vector3(0, 0.03, 0))
	for q in 3:
		K.part(n, K.rbox(Vector3(0.09, 0.02, 1.2 - 0.3 * q), 0.008), K.glow(col, 0.8 - 0.15 * q), Vector3(0.24 + 0.22 * q, 0.025, 0))
	return n

func throne() -> Node3D:
	var n := Node3D.new()
	n.add_child(_loose("throne", 1.2, 0.66))
	var st := K.pivot(n, Vector3(0, 1.10, -0.235), Vector3.ZERO, "star")
	K.part(st, K.plate(K.star_poly(5, 0.17, 0.075), 0.05, 0.015), K.glow(Color("fff0b0"), 1.15))
	return n

func crate() -> Node3D:
	var n := Node3D.new()
	n.add_child(_loose("crate", 1.2, 0.66))
	return n

## petals and sparks that drift through the light
func _motes(R: float) -> void:
	motes = GPUParticles3D.new()
	motes.amount = 36
	motes.lifetime = 9.0
	motes.preprocess = 9.0
	motes.visibility_aabb = AABB(Vector3(-R, -1, -R), Vector3(R * 2, 6, R * 2))
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(R * 0.95, 1.4, R * 0.95)
	pm.direction = Vector3(1, 0.1, 0.3)
	pm.spread = 40.0
	pm.initial_velocity_min = 0.10
	pm.initial_velocity_max = 0.42
	pm.gravity = Vector3(0, -0.03, 0)
	pm.angle_min = -180.0
	pm.angle_max = 180.0
	pm.angular_velocity_min = -60.0
	pm.angular_velocity_max = 60.0
	pm.scale_min = 0.5
	pm.scale_max = 1.3
	pm.turbulence_enabled = true
	pm.turbulence_noise_strength = 0.35
	pm.turbulence_noise_scale = 1.6
	var gr := Gradient.new()
	gr.offsets = PackedFloat32Array([0.0, 0.2, 0.8, 1.0])
	gr.colors = PackedColorArray([Color(1, 1, 1, 0), Color(1, 1, 1, 1), Color(1, 1, 1, 1), Color(1, 1, 1, 0)])
	var gt := GradientTexture1D.new()
	gt.gradient = gr
	pm.color_ramp = gt
	motes.process_material = pm
	var pmesh := K.plate([Vector2(0, 0.055), Vector2(0.030, 0.01), Vector2(0, -0.055), Vector2(-0.030, 0.01)], 0.006, 0.002)
	motes.draw_pass_1 = pmesh
	var mm := StandardMaterial3D.new()
	mm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mm.vertex_color_use_as_albedo = true
	mm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mm.albedo_color = Color(0.86, 0.84, 0.78, 0.55)
	mm.cull_mode = BaseMaterial3D.CULL_DISABLED
	motes.material_override = mm
	motes.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	motes.position.y = 1.7
	arena.add_child(motes)

func cheer(v: float) -> void:
	hype = maxf(hype, v)

func step(d: float) -> void:
	tt += d
	hype = maxf(0.0, hype - d * 0.35)
	floor_m.set_shader_parameter("t", tt)
	for m in water_m:
		m.set_shader_parameter("t", tt)
	for e in break_n:                    # smashed (or whole again: a new map)
		var there: bool = gm.terrain.breaks.has(e[0])
		(e[1] as Node3D).visible = there
		(e[2] as Node3D).visible = there
		(e[3] as Node3D).visible = not there
	var who := PackedVector3Array()
	for h in gm.heroes:
		who.append(Vector3(h.position.x * U, h.position.y * U, 0.0 if h.dead else 1.0))
	while who.size() < 6:
		who.append(Vector3.ZERO)
	for m in leaf_m:
		m.set_shader_parameter("t", tt)
		m.set_shader_parameter("who", who.slice(0, 6))
	for m in crowd_m:
		m.set_shader_parameter("t", tt)
		m.set_shader_parameter("hype", 0.22 + 0.78 * hype)
	if gem_m != null:
		gem_m.set_shader_parameter("t", tt)
	if gem == null:                      # 推车、乱战: what stands in the middle is moved by view3d.gd
		return
	var ow: float = gm.rounds.obj.progress(0) - gm.rounds.obj.progress(1)
	var own := Color("ffd23c")           # nobody's: the yellow of the interface = "here is something to do"
	if absf(ow) > 0.02:
		own = own.lerp(vw.side_col(0 if ow > 0 else 1), clampf(absf(ow) * 1.6, 0.0, 0.85))
	gem_m.set_shader_parameter("own", own)
	# the heart rises out of the way while somebody stands under it
	var near := false
	for h in gm.heroes:
		if not h.dead and h.position.distance_to(gm.rounds.obj.pos()) < 150.0:
			near = true
	lift = lerpf(lift, 1.25 if near else 0.0, 1.0 - exp(-5.0 * d))
	for c in gem.get_children():
		(c as Node3D).position.y = float(c.get_meta("y0")) + lift
	for r in rings:
		(r as Node3D).position.y = 1.75 + lift * 1.15
		(r as Node3D).scale = Vector3.ONE * (1.0 - 0.22 * lift)
	var open: bool = gm.rounds.obj.is_open()
	rings[0].rotation = Vector3(0.45 + 0.1 * sin(tt * 0.7), tt * (1.1 if open else 0.35), 0.0)
	rings[1].rotation = Vector3(-0.55, -tt * (0.8 if open else 0.25), 0.3 + 0.1 * sin(tt * 0.9))
	vw.core_light.light_color = own
