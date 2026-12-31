extends RefCounted
## 低多边形玩具风格的建模工具：模型全部由代码生成（圆角块、放样、旋转体、拉伸多边形），卡通着色 + 描边。
const TOON := preload("res://toy/toon.gdshader")
const OUTL := preload("res://toy/outline.gdshader")
static var outline_px := 2.2
static var _mats := {}
static var _meshes := {}

# ============================================================ meshes
## a surface from rows of points; wrap = the columns close; normals are averaged over the faces (poles are handled)
static func surf(P: Array, wrap := true, flip := false) -> ArrayMesh:
	var R: int = P.size()
	var Cn: int = (P[0] as PackedVector3Array).size()
	var N := []
	for r in R:
		var a := PackedVector3Array()
		a.resize(Cn)
		N.append(a)
	var idx := PackedInt32Array()
	var cols: int = Cn if wrap else Cn - 1
	for r in R - 1:
		for c in cols:
			var c2: int = (c + 1) % Cn
			var p00: Vector3 = P[r][c]
			var p01: Vector3 = P[r][c2]
			var p10: Vector3 = P[r + 1][c]
			var p11: Vector3 = P[r + 1][c2]
			var n: Vector3 = (p11 - p00).cross(p10 - p01)
			if not flip:
				n = -n
			N[r][c] += n
			N[r][c2] += n
			N[r + 1][c] += n
			N[r + 1][c2] += n
			var i00: int = r * Cn + c
			var i01: int = r * Cn + c2
			var i10: int = (r + 1) * Cn + c
			var i11: int = (r + 1) * Cn + c2
			# Godot: clockwise front faces
			if flip:
				idx.append_array([i00, i10, i01, i01, i10, i11])
			else:
				idx.append_array([i00, i01, i10, i01, i11, i10])
	var V := PackedVector3Array()
	var NN := PackedVector3Array()
	for r in R:
		var pole := true
		for c in range(1, Cn):
			if (P[r][c] as Vector3).distance_squared_to(P[r][0]) > 1e-8:
				pole = false
				break
		if pole:
			var s := Vector3.ZERO
			for c in Cn:
				s += N[r][c]
			for c in Cn:
				N[r][c] = s
		for c in Cn:
			V.append(P[r][c])
			var nn: Vector3 = N[r][c]
			NN.append(nn.normalized() if nn.length_squared() > 1e-14 else Vector3.UP)
	return _mk(V, NN, idx)

static func _mk(v: PackedVector3Array, n: PackedVector3Array, idx: PackedInt32Array) -> ArrayMesh:
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = v
	a[Mesh.ARRAY_NORMAL] = n
	a[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return m

## rounded box, full size s, corner radius r
static func rbox(s: Vector3, r: float, n := 5) -> ArrayMesh:
	var key := "rb%s|%.4f|%d" % [str(s), r, n]
	if _meshes.has(key):
		return _meshes[key]
	r = minf(r, minf(s.x, minf(s.y, s.z)) * 0.5)
	var inner := s * 0.5 - Vector3(r, r, r)
	var V := PackedVector3Array()
	var N := PackedVector3Array()
	var I := PackedInt32Array()
	var axes := [[Vector3.RIGHT, Vector3.UP, Vector3.BACK], [Vector3.LEFT, Vector3.BACK, Vector3.UP], [Vector3.UP, Vector3.BACK, Vector3.RIGHT],
		[Vector3.DOWN, Vector3.RIGHT, Vector3.BACK], [Vector3.BACK, Vector3.RIGHT, Vector3.UP], [Vector3.FORWARD, Vector3.UP, Vector3.RIGHT]]
	for f in axes:
		var b0: int = V.size()
		for i in n + 1:
			for j in n + 1:
				var a: float = tan((-1.0 + 2.0 * i / n) * PI / 4.0)
				var b: float = tan((-1.0 + 2.0 * j / n) * PI / 4.0)
				var d: Vector3 = (f[0] + f[1] * a + f[2] * b).normalized()
				V.append(Vector3(signf(d.x) * inner.x, signf(d.y) * inner.y, signf(d.z) * inner.z) + d * r)
				N.append(d)
		for i in n:
			for j in n:
				var q: int = b0 + i * (n + 1) + j
				I.append_array([q, q + 1, q + n + 1, q + 1, q + n + 2, q + n + 1])
	var m := _mk(V, N, I)
	_meshes[key] = m
	return m

static func ell(r: Vector3, seg := 18, rings := 12) -> ArrayMesh:
	var key := "el%s|%d|%d" % [str(r), seg, rings]
	if _meshes.has(key):
		return _meshes[key]
	var P := []
	for i in rings + 1:
		var th: float = PI * i / rings
		var row := PackedVector3Array()
		for j in seg:
			var ph: float = TAU * j / seg
			row.append(Vector3(sin(th) * cos(ph) * r.x, cos(th) * r.y, sin(th) * sin(ph) * r.z))
		P.append(row)
	var m := surf(P, true, true)
	_meshes[key] = m
	return m

## a hair cap / helmet shell: the part of an ellipsoid above a hairline that depends on the direction.
## front / side / back = polar angle (degrees from the top) where the cap ends; +z is the face
static func cap(size: Vector3, corner: float, off: float, front: float, side: float, back: float, seg := 40, rings := 12, thick := 0.05) -> ArrayMesh:
	var inner := size * 0.5 - Vector3(corner, corner, corner)
	var P := []
	var edge := PackedFloat32Array()
	for j in seg:
		var z: float = sin(TAU * (j + 0.5) / seg)          # +1 = front
		var e: float = lerpf(side, front, smoothstep(0.30, 0.80, z)) if z >= 0.0 else lerpf(side, back, smoothstep(0.1, 0.8, -z))
		edge.append(deg_to_rad(e))
	var at := func(th: float, ph: float, r: float) -> Vector3:
		var d := Vector3(sin(th) * cos(ph), cos(th), sin(th) * sin(ph))
		var sy: float = clampf(d.y * 6.0, -1.0, 1.0)
		return Vector3(clampf(d.x * 6.0, -1.0, 1.0) * inner.x, sy * inner.y, clampf(d.z * 6.0, -1.0, 1.0) * inner.z) + d * r
	for i in rings + 1:
		var row := PackedVector3Array()
		for j in seg:
			row.append(at.call(edge[j] * i / rings, TAU * (j + 0.5) / seg, corner + off))
		P.append(row)
	for q in [[0.72, 0.02], [0.05, 0.03], [-0.6, 0.0]]:           # fold the rim inwards
		var row2 := PackedVector3Array()
		for j in seg:
			row2.append(at.call(edge[j] + float(q[1]), TAU * (j + 0.5) / seg, corner + off * float(q[0])))
		P.append(row2)
	return surf(P, true, true)

static func _cr(a: Vector3, b: Vector3, c: Vector3, d: Vector3, t: float) -> Vector3:
	return 0.5 * ((2.0 * b) + (c - a) * t + (2.0 * a - 5.0 * b + 4.0 * c - d) * t * t + (3.0 * b - a - 3.0 * c + d) * t * t * t)

## tube along a smooth path with elliptic sections. rad: Array of float or Vector2 (x = across `up`, y = along `up`)
static func loft(path: Array, rad: Array, seg := 10, up := Vector3.UP, sub := 4, caps := true) -> ArrayMesh:
	var pts := []
	var rs := []
	var n: int = path.size()
	for i in n - 1:
		var a: Vector3 = path[maxi(0, i - 1)]
		var b: Vector3 = path[i]
		var c: Vector3 = path[i + 1]
		var d: Vector3 = path[mini(n - 1, i + 2)]
		var r0: Vector2 = rad[i] if rad[i] is Vector2 else Vector2(rad[i], rad[i])
		var r1: Vector2 = rad[i + 1] if rad[i + 1] is Vector2 else Vector2(rad[i + 1], rad[i + 1])
		for k in sub:
			var t: float = float(k) / sub
			pts.append(_cr(a, b, c, d, t))
			rs.append(r0.lerp(r1, t))
	pts.append(path[n - 1])
	rs.append(rad[n - 1] if rad[n - 1] is Vector2 else Vector2(rad[n - 1], rad[n - 1]))
	var P := []
	var m: int = pts.size()
	var side := Vector3.ZERO
	for i in m:
		var t: Vector3 = ((pts[mini(m - 1, i + 1)] as Vector3) - (pts[maxi(0, i - 1)] as Vector3)).normalized()
		if i == 0:
			side = t.cross(up)
			if side.length() < 0.01:
				side = t.cross(Vector3.RIGHT)
			side = side.normalized()
		else:
			side = (side - t * side.dot(t)).normalized()
		var u2: Vector3 = side.cross(t).normalized()
		var r: Vector2 = rs[i]
		if i == 0 and caps and maxf(r.x, r.y) > 0.002:
			for k in [80.0, 55.0, 28.0]:
				var ca: float = cos(deg_to_rad(k))
				var sa: float = sin(deg_to_rad(k))
				P.append(_ring3(pts[i] - t * minf(r.x, r.y) * sa, side * r.x * ca, u2 * r.y * ca, seg))
			P.push_front(_ring3(pts[i] - t * minf(r.x, r.y), Vector3.ZERO, Vector3.ZERO, seg))
		P.append(_ring3(pts[i], side * r.x, u2 * r.y, seg))
		if i == m - 1 and caps and maxf(r.x, r.y) > 0.002:
			for k in [28.0, 55.0, 80.0]:
				var ca2: float = cos(deg_to_rad(k))
				var sa2: float = sin(deg_to_rad(k))
				P.append(_ring3(pts[i] + t * minf(r.x, r.y) * sa2, side * r.x * ca2, u2 * r.y * ca2, seg))
			P.append(_ring3(pts[i] + t * minf(r.x, r.y), Vector3.ZERO, Vector3.ZERO, seg))
	return surf(P, true, false)

static func _ring3(c: Vector3, a: Vector3, b: Vector3, seg: int) -> PackedVector3Array:
	var row := PackedVector3Array()
	for j in seg:
		var ph: float = TAU * j / seg
		row.append(c + a * cos(ph) + b * sin(ph))
	return row

## solid of revolution around y; prof = [Vector2(radius, y)] from top to bottom
static func lathe(prof: Array, seg := 24, sub := 1) -> ArrayMesh:
	var p2 := []
	if sub > 1:
		for i in prof.size() - 1:
			for k in sub:
				var a: Vector2 = prof[maxi(0, i - 1)]
				var b: Vector2 = prof[i]
				var c: Vector2 = prof[i + 1]
				var d: Vector2 = prof[mini(prof.size() - 1, i + 2)]
				var v := _cr(Vector3(a.x, a.y, 0), Vector3(b.x, b.y, 0), Vector3(c.x, c.y, 0), Vector3(d.x, d.y, 0), float(k) / sub)
				p2.append(Vector2(maxf(0.0, v.x), v.y))
		p2.append(prof[prof.size() - 1])
	else:
		p2 = prof
	var P := []
	for q in p2:
		var row := PackedVector3Array()
		for j in seg:
			var ph: float = TAU * j / seg
			row.append(Vector3(cos(ph) * q.x, q.y, sin(ph) * q.x))
		P.append(row)
	return surf(P, true, true)

## extruded polygon (xy plane, counter-clockwise, star-shaped around its centre) with a bevel; thickness along z
static func plate(poly_in: Array, th: float, bev: float) -> ArrayMesh:
	var poly: Array = poly_in
	var area := 0.0
	for i in poly.size():
		area += (poly[i] as Vector2).cross(poly[(i + 1) % poly.size()])
	if area < 0.0:                  # clockwise outlines are turned round, the caller does not have to care
		poly = poly.duplicate()
		poly.reverse()
	var c := Vector2.ZERO
	for q in poly:
		c += q
	c /= poly.size()
	var mx := 0.0
	for q in poly:
		mx = maxf(mx, (q - c).length())
	var ins: float = maxf(0.2, 1.0 - bev / mx)
	var P := []
	for lv in [[0.0, -th / 2], [ins, -th / 2], [1.0, -th / 2 + bev], [1.0, th / 2 - bev], [ins, th / 2], [0.0, th / 2]]:
		var row := PackedVector3Array()
		for q in poly:
			var w: Vector2 = c + (q - c) * float(lv[0])
			row.append(Vector3(w.x, w.y, float(lv[1])))
		P.append(row)
	return surf(P, true, true)

static func star_poly(n: int, r1: float, r2: float, rot := 0.0) -> Array:
	var out := []
	for i in n * 2:
		var a: float = TAU * i / (n * 2) + PI / 2 + rot
		out.append(Vector2(cos(a), sin(a)) * (r1 if i % 2 == 0 else r2))
	return out

## pointed crystal along y (flat shaded by its material)
static func crystal(r: float, h1: float, h2: float, n := 6) -> ArrayMesh:
	var P := []
	for q in [[0.0, h1], [r * 0.86, h1 * 0.45], [r, 0.0], [r * 0.7, -h2 * 0.5], [0.0, -h2]]:
		var row := PackedVector3Array()
		for j in n:
			var ph: float = TAU * j / n
			row.append(Vector3(cos(ph) * float(q[0]), float(q[1]), sin(ph) * float(q[0])))
		P.append(row)
	return surf(P, true, true)

static func torus(R: float, r: float, seg := 40, sec := 10, a0 := 0.0, a1 := TAU) -> ArrayMesh:
	var P := []
	var full: bool = absf(a1 - a0 - TAU) < 0.001
	for i in seg + 1:
		var a: float = a0 + (a1 - a0) * i / seg
		var d := Vector3(cos(a), 0, sin(a))
		P.append(_ring3(d * R, d * r, Vector3.UP * r, sec))
	if not full:
		pass
	return surf(P, true, true)

static func disc(r: float, seg := 48) -> ArrayMesh:
	var P := []
	for k in [0.0, 0.5, 1.0]:
		var row := PackedVector3Array()
		for j in seg:
			var ph: float = TAU * j / seg
			row.append(Vector3(cos(ph) * r * k, 0, sin(ph) * r * k))
		P.append(row)
	return surf(P, true, true)

# ============================================================ materials
## o: shade, emit, rim, rim_col, gloss, flat, line (outline px, 0 = none), line_col
static func mat(col: Color, o := {}) -> ShaderMaterial:
	var key := "%s|%s" % [col.to_html(), str(o)]
	if _mats.has(key):
		return _mats[key]
	var m := ShaderMaterial.new()
	m.shader = TOON
	m.set_shader_parameter("base", col)
	var sh: Color = o.get("shade", Color(0.60, 0.54, 0.80))
	m.set_shader_parameter("shade", sh)
	m.set_shader_parameter("emit", float(o.get("emit", 0.0)))
	m.set_shader_parameter("emit_col", o.get("emit_col", col))
	m.set_shader_parameter("rim", float(o.get("rim", 0.32)))
	m.set_shader_parameter("rim_col", o.get("rim_col", Color(0.6, 0.8, 1.0)))
	m.set_shader_parameter("gloss", float(o.get("gloss", 0.0)))
	m.set_shader_parameter("flat_n", 1.0 if bool(o.get("flat", false)) else 0.0)
	var px: float = float(o.get("line", 1.0)) * outline_px
	if px > 0.0:
		var ol := ShaderMaterial.new()
		ol.shader = OUTL
		ol.set_shader_parameter("px", px)
		ol.set_shader_parameter("col", o.get("line_col", Color(0.055, 0.04, 0.12)))
		m.next_pass = ol
	_mats[key] = m
	return m

static func glow(col: Color, e := 2.0) -> StandardMaterial3D:
	var key := "g%s|%.2f" % [col.to_html(), e]
	if _mats.has(key):
		return _mats[key]
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(col.r * e, col.g * e, col.b * e, col.a)
	_mats[key] = m
	return m

static func add_glow(col: Color, e := 1.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.albedo_color = Color(col.r * e, col.g * e, col.b * e, col.a)
	return m

# ============================================================ nodes
static func part(parent: Node3D, mesh: Mesh, m: Material, pos := Vector3.ZERO, rot := Vector3.ZERO, sc := Vector3.ONE) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = m
	mi.position = pos
	mi.rotation_degrees = rot
	mi.scale = sc
	parent.add_child(mi)
	return mi

## several meshes as one: [[mesh, Transform3D], ...]
static func join(parts: Array) -> ArrayMesh:
	var st := SurfaceTool.new()
	for q in parts:
		st.append_from(q[0], 0, q[1])
	return st.commit()

## a model that is done: the parts of a node that share a material become one mesh (one draw call instead of ten); the nodes the view moves
## (pivots, and parts with a name in keep) stay what they are, their own parts are joined the same way
static func fuse(n: Node3D, keep := []) -> Node3D:
	var by := {}
	for c in n.get_children():
		if c is MeshInstance3D and not str(c.name) in keep:
			var key := "%d|%d" % [c.material_override.get_instance_id(), c.cast_shadow]
			if not by.has(key):
				by[key] = []
			by[key].append(c)
		elif c is Node3D and not c is MeshInstance3D and not c is Light3D:
			fuse(c, keep)
	for key in by:
		var list: Array = by[key]
		if list.size() < 2:
			continue
		var mi := part(n, join(list.map(func(c): return [c.mesh, c.transform])), list[0].material_override)
		mi.cast_shadow = list[0].cast_shadow
		for c in list:
			n.remove_child(c)
			c.free()
	return n

static func pivot(parent: Node3D, pos := Vector3.ZERO, rot := Vector3.ZERO, nm := "") -> Node3D:
	var n := Node3D.new()
	n.position = pos
	n.rotation_degrees = rot
	if nm != "":
		n.name = nm
	parent.add_child(n)
	return n
