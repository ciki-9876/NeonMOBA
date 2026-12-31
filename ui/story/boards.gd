extends SubViewport
## 场景里的屏幕：礼堂的大屏、网咖墙上的电视。画面是普通界面，贴在 3D 的一块板上。
##   hang(播放器, 场) -> {"大屏" | "电视": 这块屏}；show_page("比分 1 2")
const AK := preload("res://ui/apps/ak.gd")
const St := preload("res://toy/stage.gd")
const Person := preload("res://toy/cafe/person.gd")
const Cast := preload("res://ui/story/cast.gd")
const US := Color("2c5fb8")          # 临江理工
const THEM := Color("9a2746")        # 金桥学院
var at := Vector3.ZERO               # where it hangs
var box: Control
var bold: Font
var play

static func hang(p, where: String) -> Dictionary:
	var out := {}
	for q in {"礼堂": [["大屏", Vector2i(1280, 640), Vector3(0, 2.34, -2.925), Vector2(4.48, 2.24), 0.0]], 
		"网咖": [["电视", Vector2i(1024, 576), Vector3(2.4485, 1.94, -4.196), Vector2(1.16, 0.655), -10.0], ["白板", Vector2i(824, 552), Vector3(1.698, 0.98, -1.355), Vector2(1.04, 0.70), -4.0]]}.get(where, []):
		var b = load("res://ui/story/boards.gd").new()
		b.play = p
		b.size = q[1]
		b.at = q[2]
		p.add_child(b)
		b._build()
		var mi := MeshInstance3D.new()
		var m := QuadMesh.new()
		m.size = q[3]
		mi.mesh = m
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.albedo_texture = b.get_texture()
		mat.albedo_color = Color(1.12, 1.12, 1.12) if q[0] != "白板" else Color(0.74, 0.69, 0.70)       # paper does not shine
		mi.material_override = mat
		mi.position = q[2]
		mi.rotation.y = deg_to_rad(q[4])
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		p.st.w3.add_child(mi)
		out[q[0]] = b
		b.show_page("待机" if q[0] != "白板" else "空")
	return out

func _build() -> void:
	render_target_update_mode = SubViewport.UPDATE_ALWAYS
	bold = load("res://art/fonts/RHRounded-Heavy-subset.ttf")

func _page(bg: Color) -> Control:
	if box != null:
		box.queue_free()
	box = Control.new()
	box.size = size
	add_child(box)
	var c := ColorRect.new()
	c.color = bg
	c.size = size
	box.add_child(c)
	return box

func _t(p: Node, s: String, px: int, col: Color, r: Rect2, al := HORIZONTAL_ALIGNMENT_CENTER) -> Label:
	var l := AK.t(p, s, px, col)
	l.add_theme_font_override("font", bold)
	l.horizontal_alignment = al
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.position = r.position
	l.size = r.size
	return l

func _bar(p: Node, r: Rect2, c: Color, rad := 0) -> Panel:
	var b := Panel.new()
	b.add_theme_stylebox_override("panel", AK.sb(c, rad))
	b.position = r.position
	b.size = r.size
	p.add_child(b)
	return b

func _poly(p: Node, pts: Array, c: Color) -> void:
	var q := Polygon2D.new()
	q.polygon = PackedVector2Array(pts)
	q.color = c
	p.add_child(q)

func show_page(v: String) -> void:
	var a := v.split(" ", false)
	match a[0]:
		"待机", "关":
			var b := _page(Color("0d0b17"))
			if size.x > 1100:
				_t(b, "NEON", 150, Color(1, 1, 1, 0.10), Rect2(Vector2.ZERO, size))
		"比分": _score(int(a[1]), int(a[2]))
		"最后": _last(int(a[1]), int(a[2]), int(a[3]))
		"空": _wipe()
		"星火": _write()
		"决赛": _final()
		"采访": _talk()

## the white board of the cafe: nothing on it yet; then two words, stroke after stroke
func _wipe() -> Control:
	var b := _page(Color("f2f3f5"))
	for i in 4:
		_bar(b, Rect2(90 + i * 40, 150 + i * 96, 520 - i * 70, 26), Color(0.80, 0.83, 0.88, 0.35), 13)
	return b

func _write() -> void:
	var b := _wipe()
	var c := Control.new()
	c.clip_contents = true
	c.size = Vector2(0, 552)
	b.add_child(c)
	_t(c, "星 火", 250, Color("27324e"), Rect2(20, 90, 784, 330))
	_poly(c, [Vector2(120, 440), Vector2(700, 418), Vector2(702, 434), Vector2(121, 456)], Color("d43a48"))
	var w := c.create_tween()
	w.tween_property(c, "size:x", 824.0, 1.3)

## the series: 临江 us on the left, as they sit on the stage
func _score(us: int, them: int) -> void:
	var b := _page(Color("14122a"))
	_poly(b, [Vector2(0, 0), Vector2(620, 0), Vector2(520, 640), Vector2(0, 640)], US.darkened(0.45))
	_poly(b, [Vector2(1280, 0), Vector2(760, 0), Vector2(660, 640), Vector2(1280, 640)], THEM.darkened(0.45))
	_poly(b, [Vector2(600, 0), Vector2(780, 0), Vector2(680, 640), Vector2(500, 640)], Color("14122a"))
	_t(b, "校际赛总决赛　五局三胜", 34, Color(1, 1, 1, 0.75), Rect2(0, 24, 1280, 50))
	_t(b, "临江理工", 72, Color.WHITE, Rect2(30, 120, 520, 96))
	_t(b, "金桥学院", 72, Color.WHITE, Rect2(730, 120, 520, 96))
	_t(b, str(us), 270, Color.WHITE, Rect2(90, 200, 400, 300))
	_t(b, str(them), 270, Color.WHITE, Rect2(790, 200, 400, 300))
	_t(b, ":", 170, Color(1, 1, 1, 0.8), Rect2(560, 220, 160, 240))
	for s in 2:
		var n: int = [us, them][s]
		for i in 3:
			_bar(b, Rect2([190, 890][s] + i * 74 - 0.0, 530, 58, 20), Color.WHITE if i < n else Color(1, 1, 1, 0.18), 6)
	if maxi(us, them) == 2 and us != them:
		_bar(b, Rect2(530, 556, 220, 56), Color.WHITE, 12)
		_t(b, "赛 点", 36, Color("14122a"), Rect2(530, 554, 220, 56))
	elif us == 2 and them == 2:
		_bar(b, Rect2(530, 556, 220, 56), Color.WHITE, 12)
		_t(b, "决 胜 局", 34, Color("14122a"), Rect2(530, 554, 220, 56))

## the last seconds of the last game
func _last(sec: int, us: int, them: int) -> void:
	var b := _page(Color("14122a"))
	_t(b, "决胜局", 40, Color(1, 1, 1, 0.7), Rect2(0, 24, 1280, 56))
	var l := _t(b, "00:%02d" % sec, 210, Color("ff5a6a"), Rect2(0, 90, 1280, 250))
	l.pivot_offset = l.size * 0.5
	var w := l.create_tween().set_loops(8)
	w.tween_property(l, "scale", Vector2.ONE * 1.06, 0.12)
	w.tween_property(l, "scale", Vector2.ONE, 0.88)
	for s in 2:
		var x: float = [70, 660][s]
		var v: int = [us, them][s]
		_t(b, ["临江理工", "金桥学院"][s], 40, Color.WHITE, Rect2(x, 372, 550, 60), HORIZONTAL_ALIGNMENT_LEFT if s == 0 else HORIZONTAL_ALIGNMENT_RIGHT)
		_t(b, "%d" % v, 60, Color.WHITE, Rect2(x, 362, 550, 74), HORIZONTAL_ALIGNMENT_RIGHT if s == 0 else HORIZONTAL_ALIGNMENT_LEFT)
		_bar(b, Rect2(x, 450, 550, 62), Color(1, 1, 1, 0.12), 14)
		var ww := 550.0 * v / 100.0
		_bar(b, Rect2(x if s == 1 else x + 550.0 - ww, 450, ww, 62), [US, THEM][s].lightened(0.12), 14)
	_t(b, "先到 100 分的队伍夺冠", 30, Color(1, 1, 1, 0.6), Rect2(0, 548, 1280, 50))

## the world final on the television
func _final() -> void:
	var b := _page(Color("0b1022"))
	_poly(b, [Vector2(0, 0), Vector2(420, 0), Vector2(300, 576), Vector2(0, 576)], Color("0f4a3c"))
	_poly(b, [Vector2(1024, 0), Vector2(640, 0), Vector2(520, 576), Vector2(1024, 576)], Color("23418f"))
	var r := RandomNumberGenerator.new()
	r.seed = 4
	for i in 70:                                             # the paper falls on the winners' side
		var q := ColorRect.new()
		q.color = [Color("cfe0ff"), Color("ffffff"), Color("7fa6ff")][i % 3]
		q.size = Vector2(9, 15)
		q.position = Vector2(r.randf_range(540, 1020), r.randf_range(-600, 560))
		q.rotation = r.randf() * 3.0
		b.add_child(q)
		var w := q.create_tween().set_loops(0)
		w.tween_property(q, "position:y", 620.0, r.randf_range(3.0, 5.0)).from(-40.0)
	_t(b, "世界赛总决赛", 40, Color.WHITE, Rect2(0, 26, 1024, 56))
	_t(b, "极光", 92, Color(1, 1, 1, 0.75), Rect2(20, 120, 360, 120))
	_t(b, "苍鹰", 92, Color.WHITE, Rect2(640, 120, 360, 120))
	_t(b, "2", 210, Color(1, 1, 1, 0.65), Rect2(60, 230, 280, 240))
	_t(b, "3", 210, Color.WHITE, Rect2(680, 230, 280, 240))
	_t(b, ":", 120, Color(1, 1, 1, 0.8), Rect2(412, 250, 200, 180))
	_bar(b, Rect2(660, 486, 320, 60), Color.WHITE, 12)
	_t(b, "世 界 冠 军", 36, Color("23418f"), Rect2(660, 484, 320, 60))

## an interview: two people of the models in front of a wall with names
func _talk() -> void:
	var b := _page(Color("10131f"))
	var c := SubViewportContainer.new()
	c.stretch = true
	c.size = size
	b.add_child(c)
	var v := SubViewport.new()
	v.own_world_3d = true
	v.use_hdr_2d = false
	v.msaa_3d = Viewport.MSAA_4X
	c.add_child(v)
	var w := Node3D.new()
	v.add_child(w)
	St.env(w, Color("1a2440"), Color("c9d4f4"), 0.55, {"ssao": false, "glow": 0.2, "curve": 1.0, "sat": 1.05, "con": 1.05})
	St.sun(w, Vector3(-40, 28, 0), Color("fff4e6"), 0.95, false)
	St.sun(w, Vector3(-20, 200, 0), Color("7fb8ff"), 0.4, false)
	for i in 5:                                              # the wall
		for j in 3:
			var l := Label3D.new()
			l.text = ["天穹", "SKYVAULT"][(i + j) % 2]
			l.font = bold
			l.font_size = 64 if (i + j) % 2 == 0 else 38
			l.pixel_size = 0.004
			l.modulate = Color(0.45, 0.75, 1.0, 0.55)
			l.position = Vector3(-1.7 + i * 0.85, 0.75 + j * 0.42, -0.9)
			w.add_child(l)
	for q in [["沈总", Vector3(-0.30, 0, 0), 8.0, "cf_stand"], ["凌霄", Vector3(0.62, 0, -0.42), -14.0, "cf_cross"]]:
		var d := Cast.of(q[0])
		var p := Person.new()
		w.add_child(p)
		p.setup(str(d["id"]), str(d["rig"]), d.get("col", []))
		p.position = q[1]
		p.yaw = deg_to_rad(q[2])
		p.rotation.y = p.yaw
		p.play(q[3], 0.0)
		talkers.append(p)
	(talkers[0] as Person).face = 4.0
	(talkers[0] as Person).face_t = 9999.0
	var cam := St.cam(w, Vector3(0.10, 1.22, 2.35), Vector3(0.10, 1.02, 0), 30.0)
	cam.current = true
	_bar(b, Rect2(0, 470, 1024, 78), Color(0.05, 0.10, 0.22, 0.92))
	_bar(b, Rect2(0, 470, 14, 78), Color("57b6f0"))
	_t(b, "沈总", 44, Color.WHITE, Rect2(40, 470, 200, 76), HORIZONTAL_ALIGNMENT_LEFT)
	_t(b, "天穹俱乐部　老板", 28, Color("a8d8ff"), Rect2(170, 472, 500, 76), HORIZONTAL_ALIGNMENT_LEFT)

var talkers := []
func _process(d: float) -> void:
	for p in talkers:
		if is_instance_valid(p):
			(p as Person).update(d, func(_q) -> float: return 0.0, func(_q) -> Color: return Color(0.95, 0.95, 1.0))
