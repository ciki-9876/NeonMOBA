## 特效新画法小样（方案见 docs/design/技能特效优化方案.md）：现在的爆炸、挥砍和新画法各渲染 5 个时刻，拼成 /tmp/fx_sheet.png
## xvfb-run -a godot --rendering-driver opengl3 --script res://tools/fx_proto/proto.gd
extends SceneTree
const K = preload("res://toy/kit.gd")
const St = preload("res://toy/stage.gd")
const Hs = preload("res://toy/heroes.gd")
const TIMES := [0.04, 0.10, 0.20, 0.36, 0.60]
var f := 0
var i := 0
var row := 0
var w: Node3D
var out: Array = []
func _initialize() -> void:
	root.size = Vector2i(1280, 720)
func ease3(x: float) -> float: return 1.0 - pow(1.0 - clampf(x, 0, 1), 3.0)
func base() -> void:
	if w != null: w.free()
	w = Node3D.new(); root.add_child(w)
	St.env(w, Color("4a3f8c"), Color("a9a0ff"), 0.45, {"ssao": false, "glow": 0.6})
	St.sun(w, Vector3(-55, -35, 0), Color("fff1dc"), 0.8)
	St.cam(w, Vector3(0, 7.6, 5.9), Vector3(0, 0.35, 0), 38)
	K.part(w, K.rbox(Vector3(30, 0.1, 30), 0.02), K.mat(Color("7a6bd0")), Vector3(0, -0.06, 0))
	for x in range(-4, 5):
		K.part(w, K.rbox(Vector3(0.03, 0.02, 16), 0.005, 1), K.glow(Color("6f60c4"), 1.0), Vector3(x * 1.3, 0, 0))
		K.part(w, K.rbox(Vector3(16, 0.02, 0.03), 0.005, 1), K.glow(Color("6f60c4"), 1.0), Vector3(0, 0, x * 1.3))
func plane(sz: float, sh: String) -> MeshInstance3D:
	var m := MeshInstance3D.new(); var p := PlaneMesh.new(); p.size = Vector2(sz, sz); m.mesh = p
	var mm := ShaderMaterial.new(); mm.shader = load(sh); m.material_override = mm; w.add_child(m); return m
func boom_old(t: float) -> void:
	var k := ease3(t / 0.45); var a := 1.0 - pow(clampf(t / 0.45, 0, 1), 2.0)
	var c := Color(1.0, 0.45, 0.15)
	var r := lerpf(0.1, 2.2, k)
	if a > 0.02:
		K.part(w, K.torus(1.0, 0.022, 48, 5), K.add_glow(Color(c, 0.95 * a), 1.7), Vector3(0, 0.12, 0), Vector3.ZERO, Vector3.ONE * r)
		K.part(w, K.ell(Vector3(1, 0.62, 1), 20, 10), K.add_glow(Color(c, 0.13 * a), 1.0), Vector3.ZERO, Vector3.ZERO, Vector3(r, r * 0.8, r))
	var rng := RandomNumberGenerator.new(); rng.seed = 3
	for j in 20:
		var d := Vector3(rng.randf_range(-1, 1), rng.randf_range(0.5, 1.4), rng.randf_range(-1, 1)).normalized() * rng.randf_range(1.8, 3.6)
		var p := Vector3(0, 0.5, 0) + d * t + Vector3(0, -3.5, 0) * t * t
		var s := maxf(0.0, 1.0 - t / 0.65)
		if s > 0: K.part(w, K.crystal(0.05, 0.09, 0.09, 4), K.glow(c, 1.7), p, Vector3.ZERO, Vector3.ONE * s)
func boom_new(t: float) -> void:
	var g := plane(4.4, "res://tools/fx_proto/ground.gdshader"); g.position.y = 0.03
	(g.material_override as ShaderMaterial).set_shader_parameter("t", t)
	var rng := RandomNumberGenerator.new(); rng.seed = 5
	if t < 0.09:
		var s := 1.0 - t / 0.12
		for q in 2:
			K.part(w, K.plate(K.star_poly(6, 1.9 * s, 0.35 * s, q * 0.4), 0.02, 0.005), K.glow(Color(1, 0.95, 0.75), 3.0), Vector3(0, 0.9, 0), Vector3(-52, 0, 0))
	for j in 13:
		var a := rng.randf() * TAU; var rr := 0.25 + 1.25 * sqrt(float(j) / 13.0)
		var dl := 0.02 + rng.randf() * 0.07 + 0.05 * float(j) / 13.0
		var life := rng.randf_range(0.50, 0.78)
		var k := (t - dl) / life
		if k <= 0.0 or k >= 1.0: continue
		var e := ease3(k * 1.6)
		var m := ShaderMaterial.new(); m.shader = load("res://tools/fx_proto/puff.gdshader")
		m.set_shader_parameter("k", k); m.set_shader_parameter("seed", float(j))
		var sz := rng.randf_range(0.48, 0.78) * (0.35 + 0.65 * e)
		K.part(w, K.ell(Vector3.ONE, 28, 18), m, Vector3(cos(a) * rr * e, 0.25 + e * rng.randf_range(0.2, 0.95) + k * 0.4, sin(a) * rr * e), Vector3.ZERO, Vector3.ONE * sz)
	for j in 16:
		var a2 := rng.randf() * TAU; var up := rng.randf_range(1.5, 5.0); var sp := rng.randf_range(3.0, 6.5); var lf := rng.randf_range(0.3, 0.6)
		var v := Vector3(cos(a2) * sp, up - 9.0 * t, sin(a2) * sp)
		if t < lf:
			var p := Vector3(0, 0.4, 0) + Vector3(cos(a2) * sp, up, sin(a2) * sp) * t + Vector3(0, -4.5, 0) * t * t
			var s2 := 1.0 - t / lf
			var n := K.part(w, K.loft([Vector3(0, 0, -0.42), Vector3(0, 0, 0.12)], [0.005, 0.045], 6, Vector3.UP, 1), K.glow(Color(1, 0.8, 0.35), 2.2), p, Vector3.ZERO, Vector3.ONE * (0.4 + s2))
			n.look_at_from_position(p, p - v, Vector3.UP)
func arc_mesh() -> ArrayMesh:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var N := 40
	for x in N:
		for q in [[x, 0], [x + 1, 0], [x + 1, 1], [x, 0], [x + 1, 1], [x, 1]]:
			var u := float(q[0]) / N; var v := float(q[1])
			var a := -PI / 2 - 1.05 + 2.1 * u
			var r := lerpf(0.45, 1.95, v)
			st.set_uv(Vector2(u, v)); st.add_vertex(Vector3(cos(a) * r, 0.55 + 0.12 * v, sin(a) * r))
	return st.commit()
func slash_old(t: float) -> void:
	var P := []
	for ring in 5:
		var rw := PackedVector3Array()
		for q in 21:
			var k := q / 20.0; var a := -PI / 2 - 1.05 + 2.1 * k
			var rr: float = 1.9 * (1.0 - 0.34 * sin(k * PI) * ring / 4.0)
			rw.append(Vector3(cos(a) * rr, 0.62 + 0.10 * sin(ring / 4.0 * PI), sin(a) * rr))
		P.append(rw)
	var al := 0.85 * (1.0 - pow(clampf(t / 0.22, 0, 1), 2.0))
	if al > 0.01: K.part(w, K.surf(P, false, true), K.add_glow(Color(1.0, 0.3, 0.4, al), 1.9))
func slash_new(t: float) -> void:
	var m := ShaderMaterial.new(); m.shader = load("res://tools/fx_proto/slash.gdshader")
	m.set_shader_parameter("t", clampf(t / 0.34, 0, 1))
	if t < 0.34: 
		var mi := MeshInstance3D.new(); mi.mesh = arc_mesh(); mi.material_override = m; w.add_child(mi)
	var rng := RandomNumberGenerator.new(); rng.seed = 9
	for j in 9:
		var u := rng.randf(); var t0 := u * 0.13; var lf := rng.randf_range(0.12, 0.24)
		if t > t0 and t < t0 + lf:
			var a := -PI / 2 - 1.05 + 2.1 * u; var tt := t - t0
			var tg := Vector3(-sin(a), 0.25, cos(a)) * 3.5 + Vector3(cos(a), 0, sin(a)) * 2.0
			var p := Vector3(cos(a), 0.4, sin(a)) * 1.85 + tg * tt
			var n := K.part(w, K.loft([Vector3(0, 0, -0.32), Vector3(0, 0, 0.08)], [0.004, 0.035], 6, Vector3.UP, 1), K.glow(Color(1, 0.7, 0.7), 2.2), p, Vector3.ZERO, Vector3.ONE * (1.2 - tt / lf))
			n.look_at_from_position(p, p - tg, Vector3.UP)
func hero(id: String, p: Vector3, yaw: float) -> void:
	var n: Node3D = Hs.make(id, "carry", Color("ff5a4a")); n.position = p; n.rotation.y = yaw; w.add_child(n)
func _process(_d: float) -> bool:
	f += 1
	if f % 3 == 1:
		if row >= 4: 
			var W := 384; var H := 300
			var sheet := Image.create(W * TIMES.size(), H * 4, false, Image.FORMAT_RGB8)
			for k in out.size():
				var im: Image = out[k]; im.convert(Image.FORMAT_RGB8)
				sheet.blit_rect(im, Rect2i(0, 0, W, H), Vector2i((k % TIMES.size()) * W, (k / TIMES.size()) * H))
			sheet.save_png("/tmp/fx_sheet.png"); quit(); return true
		base()
		var t: float = TIMES[i]
		if row >= 2:
			t *= 0.55
			hero("blade", Vector3(0, 0, 0.1), PI)
		else:
			hero("anchor", Vector3(-0.2, 0, -0.2), 0.3)
		match row:
			0: boom_old(t)
			1: boom_new(t)
			2: slash_old(t)
			3: slash_new(t)
	elif f % 3 == 0:
		var im: Image = root.get_texture().get_image()
		if i == 0 and row == 0: print("size ", im.get_size())
		var hh: int = im.get_height(); var ww: int = int(hh * 1.28)
		im = im.get_region(Rect2i((im.get_width() - ww) / 2, 0, ww, hh))
		im.resize(384, 300, Image.INTERPOLATE_LANCZOS)
		out.append(im)
		i += 1
		if i >= TIMES.size(): i = 0; row += 1
	return false
