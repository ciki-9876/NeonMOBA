extends Control
## 演法试看（样片）：凌晨四点的网咖，一场 80 多秒的戏。只为判断演出方式，台词是临时的，还没有接剧本格式和存档。
## 单独运行 ui/story/play_sample.tscn 可以自己选；录屏用 sim/play_rec.gd（auto = 自动选第三项）。
const Stage := preload("res://ui/cafe/stage.gd")
const C3 := preload("res://toy/cafe/cafe3.gd")
const K := preload("res://toy/kit.gd")
const AK := preload("res://ui/apps/ak.gd")
const Tok := preload("res://ui/kit/tok.gd")
const BOLD := "res://art/fonts/RHRounded-Heavy-subset.ttf"
const INK := Color("1d1b28")
const BAR := 62.0
const NIGHT := 0.80                  # at four only half the lamps burn
signal finished
var auto := false
var pick_to := 2
var st: Stage
var over: Control
var grade: ShaderMaterial
var bars := [null, null]
var bar_k := 1.0
var bar_to := 1.0
var t := 0.0
var ge := {"past": 0.0, "held": 0.0, "flash": 0.0, "black": 1.0}
var cut := {}                       # the running shot
var free := false                   # the camera belongs to the room again
var who := {"zhou": "周叔", "me": "江驰"}
var bub := {}
var bold: Font
var marks := []

func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	bold = load(BOLD)
	get_window().use_hdr_2d = false                           # the same picture in the recording and on the screen
	var c := SubViewportContainer.new()
	c.stretch = true
	add_child(c)
	c.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	st = Stage.new()
	c.add_child(st)
	st.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	var g := ColorRect.new()
	g.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	g.mouse_filter = MOUSE_FILTER_IGNORE
	grade = ShaderMaterial.new()
	grade.shader = preload("res://ui/story/grade.gdshader")
	g.material = grade
	add_child(g)
	for i in 2:
		var b := ColorRect.new()
		b.color = Color("050409")
		b.size = Vector2(size.x, BAR)
		b.mouse_filter = MOUSE_FILTER_IGNORE
		add_child(b)
		bars[i] = b
	over = Control.new()
	over.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	over.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(over)
	_login()
	_scene(false)
	st.leave_chair(true)
	st.mode = "play"
	C3.lamp(NIGHT)
	_play()

func _exit_tree() -> void:
	C3.lamp(1.0)
	get_window().use_hdr_2d = bool(ProjectSettings.get_setting("rendering/viewport/hdr_2d", true))

func _scene(before: bool) -> void:
	var ppl := [{"id": "zhou", "role": "zhou", "stand": "counter", "anim": "cf_wipe"}]
	if not before:
		ppl.append({"id": "guest_a", "role": "guest", "seat": "row1", "anim": "cf_sleep", "rig": "f_hood", "col": ["2f7f86", "e8b48c", "3a2a2a"]})
		ppl.append({"id": "guest_b", "role": "guest", "seat": "row3", "anim": "cf_game", "rig": "f_track", "col": ["8a4a9c", "f0c8a0", "2a2230"]})
	st.show_scene({"levels": {"gym": 0 if before else 1, "lounge": 0, "data": 0, "studio": 0}, "day": false, "people": ppl})

# ============================================================ the clock, the camera
func _process(d: float) -> void:
	t += d
	for id in ["zhou", "me"]:                                 # steps
		var p = st.people.get(id)
		if p != null and p.walking():
			var k := int(t * 3.1)
			if int(p.get_meta("st", -1)) != k:
				p.set_meta("st", k)
				snd("step", -15.0 if id == "zhou" else -13.0, 0.9 + 0.2 * float(k % 2))
	if free and not auto and st.mode == "walk":
		var key := func(k: Key) -> float: return float(Input.is_physical_key_pressed(k))
		st.steer = Vector2(key.call(KEY_D) - key.call(KEY_A), key.call(KEY_S) - key.call(KEY_W))
	st.step(d)
	if screen_on:
		st.me.visible = false                                 # the camera is where his head is
	_lips(d)
	if not free and not cut.is_empty():
		cut["t"] += d
		var k := clampf(float(cut["t"]) / maxf(float(cut["sec"]), 0.01), 0.0, 1.0)
		k = k * k * (3.0 - 2.0 * k) if cut["ease"] else k
		var a: Array = cut["a"]
		var b: Array = cut["b"]
		var pos: Vector3 = (a[0] as Vector3).lerp(b[0], k)
		var to: Vector3 = (a[1] as Vector3).lerp(b[1], k)
		if cut.has("on"):
			var o: Vector3 = st.people[cut["on"]].position
			pos += o
			to += o
		var hand := Vector3(sin(t * 0.9) + sin(t * 1.7) * 0.5, sin(t * 1.1 + 1.0) * 0.7, 0) * 0.006 * float(cut.get("hand", 1.0))
		st.cam.fov = lerpf(a[2], b[2], k)
		st.cam.look_at_from_position(pos + hand, to + hand * 1.6, Vector3.UP)
		_blur(pos.distance_to(to))
	elif free:
		st.cam.attributes = null
	bar_k = lerpf(bar_k, bar_to, 1.0 - exp(-5.0 * d))
	(bars[0] as ColorRect).position.y = -BAR * (1.0 - bar_k)
	(bars[1] as ColorRect).position.y = size.y - BAR * bar_k
	for k in ge:
		grade.set_shader_parameter(k, ge[k])
	grade.set_shader_parameter("tt", fmod(t * 7.13, 10.0))
	_bubbles(d)

var _at: CameraAttributesPractical
func _blur(dist: float) -> void:
	if _at == null:
		_at = CameraAttributesPractical.new()
		_at.dof_blur_far_enabled = true
		_at.dof_blur_amount = 0.055
	st.cam.attributes = _at if dist < 4.2 else null
	_at.dof_blur_far_distance = dist + 0.9
	_at.dof_blur_far_transition = 3.0

# ============================================================ his mouth: a small piece of the skin is exchanged
var screen_on := false
var lips := "flat"                  # what the mouth does when he is silent
var _mouths := {}
var _mouth_now := ""
var _lip_t := 0.0
func _mouth(kind: String) -> void:
	if kind == _mouth_now:
		return
	_mouth_now = kind
	if not _mouths.has(kind):
		var im: Image = (load("res://art/hero3d/p_hero_pc_col.png") as Texture2D).get_image()
		im.clear_mipmaps()
		im.convert(Image.FORMAT_RGB8)
		var q: Image = (load("res://ui/story/mouth_%s.png" % kind) as Texture2D).get_image()
		q.clear_mipmaps()
		q.convert(Image.FORMAT_RGB8)
		im.blit_rect(q, Rect2i(0, 0, 64, 64), Vector2i(404, 808))
		im.generate_mipmaps()
		_mouths[kind] = ImageTexture.create_from_image(im)
	for m in st.me.bodies:
		((m as MeshInstance3D).material_override as ShaderMaterial).set_shader_parameter("tex", _mouths[kind])

func _lips(d: float) -> void:
	_lip_t += d
	var talk := false
	if bub.has("me"):
		var l: Label = bub["me"]["l"]
		talk = l.visible_characters < l.text.length()
	if talk:
		_mouth(["talk", "open", "flat", "talk", "flat"][int(_lip_t / 0.09) % 5])
	else:
		_mouth(lips)

func shot(p0: Vector3, t0: Vector3, f0: float, p1 = null, t1 = null, f1 := 0.0, sec := 6.0, o := {}) -> void:
	cut = {"a": [p0, t0, f0], "b": [p0 if p1 == null else p1, t0 if t1 == null else t1, f0 if f1 == 0.0 else f1], "sec": sec, "t": 0.0, "ease": o.get("ease", false)}
	cut.merge(o, true)

func wait(sec: float) -> void:
	var to := t + sec
	while t < to:
		await get_tree().process_frame

func fade(k: String, to: float, sec: float) -> void:
	var from: float = ge[k]
	var t0 := t
	while t - t0 < sec:
		await get_tree().process_frame
		ge[k] = lerpf(from, to, clampf((t - t0) / sec, 0.0, 1.0))
	ge[k] = to

func tw() -> Tween:
	return create_tween()

func snd(n: String, vol := 0.0, pitch := 1.0) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.stream = load("res://sfx/story/%s.wav" % n)
	p.volume_db = vol
	p.pitch_scale = pitch
	add_child(p)
	p.finished.connect(p.queue_free)
	p.play()
	return p

# ============================================================ words
func _text(parent: Node, s: String, px: int, col: Color, f: Font = null) -> Label:
	var l := AK.t(parent, s, px, col)
	l.add_theme_font_override("font", f if f != null else get_theme_default_font())
	return l

## somebody says something: a bubble at his head, letter by letter. o = loud, side (he is out of the picture: "r"), hold
func say(id: String, words: String, o := {}) -> void:
	if bub.has(id):
		(bub[id]["n"] as Control).queue_free()
	var mine: bool = id == "me"
	var p := PanelContainer.new()
	p.mouse_filter = MOUSE_FILTER_IGNORE
	var s := AK.pad(AK.sb(Color("22202f") if mine else Color("fbf8f1"), 16), 18, 10, 18, 12)
	s.shadow_color = Color(0, 0, 0, 0.40)
	s.shadow_size = 8
	p.add_theme_stylebox_override("panel", s)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 1)
	p.add_child(v)
	_text(v, who[id], 14, Color("8fd3ff") if mine else Color("8a5a2b"))
	var l := _text(v, words, 30 if o.has("loud") else 24, Color.WHITE if mine else INK, bold if o.has("loud") else null)
	l.visible_characters_behavior = TextServer.VC_CHARS_AFTER_SHAPING
	l.visible_characters = 0
	over.add_child(p)
	p.pivot_offset = p.get_combined_minimum_size() * Vector2(0.5, 1.0)
	p.scale = Vector2.ONE * 0.6
	tw().tween_property(p, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	var tail := Polygon2D.new()
	tail.color = s.bg_color
	tail.polygon = PackedVector2Array([Vector2(-11, 0), Vector2(11, 0), Vector2(2, 15)])
	over.add_child(tail)
	bub[id] = {"n": p, "l": l, "tail": tail, "o": o, "t": 0.0, "say": 0}
	var per := 0.050 if not o.has("slow") else 0.13
	var n := words.length()
	var person = st.people[id]
	if o.has("mood"):
		person.face = o["mood"]
		person.face_t = n * per + 0.8
	await wait(n * per + float(o.get("hold", 0.75 + n * 0.055)))
	hush(id)

func hush(id: String) -> void:
	if not bub.has(id):
		return
	var b: Dictionary = bub[id]
	bub.erase(id)
	(b["tail"] as Node).queue_free()
	var w := tw()
	w.tween_property(b["n"], "modulate:a", 0.0, 0.12)
	w.tween_callback((b["n"] as Node).queue_free)

func _bubbles(d: float) -> void:
	for id in bub:
		var b: Dictionary = bub[id]
		b["t"] += d
		var l: Label = b["l"]
		var o: Dictionary = b["o"]
		var n := mini(int(float(b["t"]) / (0.13 if o.has("slow") else 0.050)), l.text.length())
		l.visible_characters = n
		if n > int(b["say"]) + 1:
			b["say"] = n
			snd("say_" + id, -9.0 if not o.has("loud") else -5.0, randf_range(0.92, 1.10) * (1.15 if o.has("loud") else 1.0))
		var p: Control = b["n"]
		var z := p.get_combined_minimum_size()
		p.size = z
		var person = st.people[id]
		var h: Vector3 = person.head() + Vector3(0, person.head_r() * 1.02, 0)
		var at := st.screen_at(h) * size
		var tail: Polygon2D = b["tail"]
		tail.visible = true
		if o.has("side"):
			at = Vector2(size.x - z.x * 0.5 - 34.0, size.y * 0.36)
			tail.polygon = PackedVector2Array([Vector2(0, -10), Vector2(0, 10), Vector2(16, 3)])
			tail.position = Vector2(at.x + z.x * 0.5 - 1.0, at.y - z.y * 0.5)
		var x := clampf(at.x - z.x * 0.5, 30.0, size.x - z.x - 30.0)
		var y := clampf(at.y - z.y - 16.0, BAR + 14.0, size.y - BAR - z.y - 20.0)
		if o.has("side"):
			y = at.y - z.y
		else:
			tail.position = Vector2(clampf(at.x, x + 26.0, x + z.x - 26.0), y + z.y - 1.0)
			tail.visible = y < at.y - z.y + 24.0
		p.position = Vector2(x, y)
		if o.has("loud") and float(b["t"]) < 0.5:
			p.position += Vector2(sin(t * 90.0), cos(t * 77.0)) * 4.0 * (1.0 - float(b["t"]) * 2.0)

## what he thinks: under the picture, no frame
func think(s: String, hold := 1.7) -> void:
	var l := _text(over, s, 26, Color("e9f1ff"))
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_color_override("font_outline_color", Color(0.03, 0.03, 0.07, 0.85))
	l.add_theme_constant_override("outline_size", 9)
	l.size = Vector2(size.x, 40)
	l.position = Vector2(0, size.y - BAR + 18.0)          # in the black below the picture, so that it covers nothing
	l.modulate.a = 0.0
	var w := tw()
	w.tween_property(l, "modulate:a", 1.0, 0.45)
	w.parallel().tween_property(l, "position:y", l.position.y - 8.0, 0.6).set_ease(Tween.EASE_OUT)
	w.tween_interval(hold + s.length() * 0.04)
	w.tween_property(l, "modulate:a", 0.0, 0.35)
	w.tween_callback(l.queue_free)
	await wait(0.6 + hold + s.length() * 0.04 + 0.3)

func card(big: String, small: String, sec: float) -> void:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 0)
	over.add_child(v)
	_text(v, big, 76, Color.WHITE, bold)
	_text(v, small, 22, Color(1, 1, 1, 0.72))
	v.position = Vector2(84, size.y * 0.5 - 76.0)
	v.modulate.a = 0.0
	var w := tw()
	w.tween_property(v, "modulate:a", 1.0, 0.7)
	w.tween_interval(sec)
	w.tween_property(v, "modulate:a", 0.0, 0.6)
	w.tween_callback(v.queue_free)

func emote(id: String, s: String) -> void:
	snd("emote", -8.0)
	var person = st.people[id]
	var l := _text(over, s, 64, Color.WHITE, bold)
	l.add_theme_color_override("font_outline_color", INK)
	l.add_theme_constant_override("outline_size", 14)
	l.reset_size()
	var at: Vector2 = st.screen_at(person.head() + Vector3(0, person.head_r() * 1.1, 0)) * size
	l.position = Vector2(at.x - l.size.x * 0.5, maxf(BAR + 6.0, at.y - 92.0))
	l.pivot_offset = l.size * Vector2(0.5, 1)
	l.scale = Vector2(0.2, 0.2)
	var w := tw()
	w.tween_property(l, "scale", Vector2.ONE * 1.12, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	w.tween_property(l, "scale", Vector2.ONE, 0.10)
	w.tween_interval(0.7)
	w.tween_property(l, "modulate:a", 0.0, 0.2)
	w.tween_callback(l.queue_free)

func mood(id: String, f: float, sec: float) -> void:
	st.people[id].face = f
	st.people[id].face_t = sec

func turn(id: String, deg: float) -> void:
	st.people[id].yaw = deg_to_rad(deg)

func go(id: String, to: Vector2, speed := 1.7) -> void:
	var p = st.people[id]
	p.speed = speed
	p.walk(st.route(Vector2(p.position.x, p.position.z), to))
	while p.walking():
		await get_tree().process_frame

# ============================================================ the screen on his desk
var pc: SubViewport
var f_name: Label
var f_msg: Label
var f_head: Label
var f_btn: Label
func _login() -> void:
	pc = SubViewport.new()
	pc.size = Vector2i(1024, 576)
	pc.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(pc)
	var bg := ColorRect.new()
	bg.color = Color("171327")
	bg.size = pc.size
	pc.add_child(bg)
	for i in 7:
		var s := ColorRect.new()
		s.color = Color(0.45, 0.35, 0.85, 0.05 + 0.02 * i)
		s.position = Vector2(0, 400 + i * 26)
		s.size = Vector2(1024, 26)
		pc.add_child(s)
	var ti := _text(pc, "NEON DRIFT", 76, Color.WHITE, bold)
	ti.size = Vector2(1024, 90)
	ti.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ti.position.y = 58
	f_head = _text(pc, "登录", 26, Color(1, 1, 1, 0.6))
	f_head.position = Vector2(262, 186)
	var box := Panel.new()
	box.add_theme_stylebox_override("panel", AK.sb(Color("0c0a16"), 12, 0, Color("6e63b8"), 2))
	box.position = Vector2(262, 226)
	box.size = Vector2(500, 78)
	pc.add_child(box)
	f_name = _text(pc, "", 42, Color.WHITE)
	f_name.position = Vector2(286, 236)
	f_msg = _text(pc, "", 32, Color("ff6b78"))
	f_msg.size = Vector2(1024, 50)
	f_msg.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	f_msg.position.y = 314
	var bt := Panel.new()
	bt.add_theme_stylebox_override("panel", AK.sb(Color("ffd23f"), 12))
	bt.position = Vector2(412, 412)
	bt.size = Vector2(200, 60)
	pc.add_child(bt)
	f_btn = _text(bt, "登录", 28, INK, bold)
	f_btn.size = bt.size
	f_btn.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	f_btn.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	C3.desk(pc.get_texture())

func type(s: String, per: float) -> void:
	f_msg.text = ""
	for i in s.length() + 1:
		f_name.text = s.substr(0, i) + "|"
		if i > 0:
			snd("key%d" % (randi() % 4), -7.0, randf_range(0.94, 1.08))
		await wait(per)
	f_name.text = s

# ============================================================ the choice
const OPTS := [["照旧", "「哦，放那儿吧。」"], ["人之常情", "「周叔，您也坐会儿。」"], ["我记得", "「电费，欠了三个月了吧？」"]]
var chosen := -1
func ask() -> int:
	chosen = -1
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	over.add_child(v)
	var rows := []
	for i in 3:
		var mem: bool = i == 2
		var r := PanelContainer.new()
		var s := AK.pad(AK.sb(Color(0.07, 0.06, 0.11, 0.90), 12, 0, Color("8fd3ff") if mem else Color(1, 1, 1, 0.20), 2 if mem else 1), 14, 11, 22, 12)
		r.add_theme_stylebox_override("panel", s)
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 14)
		r.add_child(h)
		var key := PanelContainer.new()
		key.size_flags_vertical = SIZE_SHRINK_CENTER
		key.add_theme_stylebox_override("panel", AK.pad(AK.sb(Color("ffd23f"), 7), 11, 2, 11, 3))
		_text(key, str(i + 1), 20, INK, bold)
		h.add_child(key)
		var tx := VBoxContainer.new()
		tx.add_theme_constant_override("separation", 0)
		h.add_child(tx)
		_text(tx, OPTS[i][0] + ("　上一世的记忆" if mem else ""), 14, Color("8fd3ff") if mem else Color(1, 1, 1, 0.55))
		_text(tx, OPTS[i][1], 24, Color.WHITE)
		r.custom_minimum_size.x = 430
		r.modulate.a = 0.0
		r.gui_input.connect(func(e: InputEvent) -> void:
			if e is InputEventMouseButton and e.pressed and not auto:
				chosen = i)
		v.add_child(r)
		rows.append([r, s])
		var w := tw()
		w.tween_interval(0.12 * i)
		w.tween_property(r, "modulate:a", 1.0, 0.22)
	v.reset_size()
	v.position = Vector2(size.x - 430 - 84, size.y * 0.5 - v.get_combined_minimum_size().y * 0.5)
	if auto:
		await wait(1.5)
		for i in [0, 1, 2]:                                   # looks at each of them
			for q in 3:
				(rows[q][1] as StyleBoxFlat).bg_color = Color(0.20, 0.18, 0.30, 0.95) if q == i else Color(0.07, 0.06, 0.11, 0.90)
			snd("key1", -14.0, 1.3)
			await wait(0.55 if i < pick_to else 0.9)
			if i == pick_to:
				break
		chosen = pick_to
	while chosen < 0:
		await get_tree().process_frame
	snd("emote", -10.0, 0.7)
	for q in 3:
		if q != chosen:
			tw().tween_property(rows[q][0], "modulate:a", 0.0, 0.2)
	await wait(0.45)
	v.queue_free()
	return chosen

func _unhandled_key_input(e: InputEvent) -> void:
	if e.pressed and not auto and e.keycode >= KEY_1 and e.keycode <= KEY_3:
		chosen = e.keycode - KEY_1

func toast(s: String) -> void:
	var p := PanelContainer.new()
	var b := AK.pad(AK.sb(Color(0.07, 0.06, 0.11, 0.88), 10), 16, 9, 18, 10)
	b.border_width_left = 4
	b.border_color = Color("8fd3ff")
	p.add_theme_stylebox_override("panel", b)
	_text(p, s, 20, Color.WHITE)
	over.add_child(p)
	p.position = Vector2(-360, BAR + 26.0)
	var w := tw()
	w.tween_property(p, "position:x", 34.0, 0.35).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	w.tween_interval(2.6)
	w.tween_property(p, "modulate:a", 0.0, 0.4)
	w.tween_callback(p.queue_free)

# ============================================================ the scene
func _play() -> void:
	var me = st.me
	var zhou = st.people["zhou"]
	st.sit_down(true)
	me.play("cf_sleep", 0.0)
	var room := snd("room", -17.0)
	room.finished.disconnect(room.queue_free)
	room.finished.connect(room.play)
	await wait(0.6)
	# 1 the place, the time
	mark("open")
	shot(Vector3(4.4, 4.6, 7.8), Vector3(-0.4, 0.6, -0.4), 34.0, Vector3(1.9, 2.3, 5.2), Vector3(-0.8, 0.8, 0.6), 32.0, 7.5, {"ease": true})
	card("4:07", "凌晨，星火网咖", 3.0)
	await fade("black", 0.0, 2.0)
	await wait(4.4)
	# 2 he wakes
	mark("wake")
	shot(Vector3(-2.95, 1.05, 1.15), Vector3(-0.75, 0.86, 1.10), 31.0, Vector3(-2.75, 1.05, 1.12), Vector3(-0.75, 0.87, 1.10), 30.0, 2.0)
	await wait(1.6)
	shot(Vector3(-2.75, 1.05, 1.12), Vector3(-0.75, 0.87, 1.10), 30.0, Vector3(-2.90, 1.16, 1.16), Vector3(-0.80, 1.10, 1.16), 35.0, 0.28, {"ease": true})
	lips = "open"
	snd("hit", -6.0)
	me.play("cf_type", 0.18)
	mood("me", 6.0, 1.6)
	emote("me", "！")
	await wait(1.3)
	lips = "flat"
	await think("我不是已经输了吗？", 1.1)
	# 3 the screen
	mark("screen")
	f_name.text = "|"
	shot(Vector3(0.10, 1.42, 2.35), Vector3(-0.95, 1.00, 0.40), 36.0, Vector3(0.0, 1.38, 2.15), Vector3(-0.95, 1.00, 0.40), 35.0, 2.0)
	await wait(1.2)
	screen_on = true
	shot(Vector3(-0.86, 1.00, 1.36), Vector3(-0.858, 0.955, 0.2), 33.0, Vector3(-0.86, 0.99, 1.12), Vector3(-0.858, 0.945, 0.2), 32.0, 6.5, {"hand": 0.4})
	await wait(0.4)
	await type("Ash", 0.17)
	await wait(0.4)
	f_msg.text = "账号不存在。"
	snd("err", -6.0)
	await wait(1.3)
	await type("A s h", 0.24)
	await wait(0.35)
	f_msg.text = "账号不存在。"
	snd("err", -6.0, 0.94)
	await wait(1.0)
	mark("face")
	screen_on = false
	turn("me", 158.0)
	shot(Vector3(0.98, 1.20, 0.64), Vector3(-0.74, 1.15, 1.34), 33.0, Vector3(0.86, 1.20, 0.69), Vector3(-0.74, 1.15, 1.34), 31.0, 5.0)
	mood("me", 1.0, 3.0)
	await think("用了五年的名字，没了。", 1.0)
	# 4 the boss
	say("zhou", "哎哟喂！几点了几点了！", {"loud": 1, "side": "r", "hold": 0.8})
	await wait(0.35)
	mood("me", 6.0, 1.4)
	turn("me", 140.0)
	lips = "open"
	await wait(0.5)
	lips = "flat"
	await wait(1.1)
	mark("boss")
	zhou.put(Vector2(3.15, -1.15), 0.0)
	zhou.play("cf_stand", 0.0)
	shot(Vector3(-1.05, 1.12, 2.90), Vector3(0, 1.00, 0), 36.0, Vector3(-1.45, 1.12, 2.60), Vector3(0, 1.00, 0), 34.0, 4.0, {"on": "zhou"})
	go("zhou", Vector2(-0.02, 1.98), 1.75)
	st._prop(zhou, "cf_eat")
	await wait(0.4)
	await say("zhou", "又通宵？！", {"loud": 1, "mood": 3.0, "hold": 0.6})
	while zhou.walking():
		await get_tree().process_frame
	# 5 side by side
	mark("two")
	turn("zhou", -118.0)
	turn("me", 72.0)
	shot(Vector3(-2.62, 1.34, 3.42), Vector3(-0.36, 1.03, 1.60), 34.0, Vector3(-2.42, 1.30, 3.28), Vector3(-0.32, 1.03, 1.62), 32.0, 9.0)
	await wait(0.5)
	st._prop(zhou, "")
	_bowl(true)
	zhou.play("cf_talk")
	snd("bowl", -4.0)
	await say("zhou", "吃！吃完把报名表交了去！", {"mood": 3.0})
	zhou.play("cf_cross")
	await say("zhou", "天天亮着灯，电费你交啊？", {"mood": 1.0, "hold": 0.7})
	# 6 the past
	mark("past")
	snd("whoosh", -4.0)
	fade("held", 1.0, 0.35)
	await wait(0.35)
	room.volume_db = -34.0
	await fade("flash", 1.0, 0.16)
	_before(true)
	ge["held"] = 0.0
	ge["past"] = 1.0
	snd("past", -7.0)
	shot(Vector3(1.55, 1.25, 6.15), Vector3(-0.1, 0.95, 1.2), 34.0, Vector3(1.15, 1.22, 5.55), Vector3(-0.15, 0.95, 1.0), 33.0, 6.0)
	_tag(true)
	await fade("flash", 0.0, 0.55)
	await wait(0.3)
	await think("上一世，星火关门那天，我才知道。", 1.3)
	mark("past2")
	shot(Vector3(3.15, 1.18, 0.75), Vector3(5.30, 0.92, -1.35), 31.0, Vector3(3.35, 1.16, 0.45), Vector3(5.35, 0.92, -1.35), 29.0, 6.0)
	await think("电费欠了三个月。他一个字都没提。", 1.7)
	snd("whoosh", -5.0, 1.2)
	await fade("flash", 1.0, 0.16)
	_before(false)
	ge["past"] = 0.0
	_tag(false)
	room.volume_db = -17.0
	# 7 now it is up to you
	mark("ask")
	ge["held"] = 1.0
	shot(Vector3(-2.30, 1.30, 3.05), Vector3(0.60, 1.04, 1.46), 34.0, Vector3(-2.20, 1.28, 2.99), Vector3(0.62, 1.04, 1.46), 33.0, 9.0)
	fade("flash", 0.0, 0.4)
	var c: int = await ask()
	fade("held", 0.0, 0.4)
	me.play("cf_stalk", 0.2)
	mark("answer")
	match c:
		0:
			await say("me", "哦，放那儿吧。")
			await say("zhou", "哼。趁热！")
		1:
			await say("me", "周叔，您也坐会儿。", {"mood": 4.0})
			await say("zhou", "坐什么坐！我地还没拖呢！", {"mood": 4.0})
		_:
			await say("me", "周叔。电费，欠了三个月了吧？")
	if c == 2:
		mark("shock")
		zhou.play("cf_stand", 0.1)
		shot(Vector3(-1.72, 1.14, 2.62), Vector3(0.05, 1.13, 1.96), 33.0, Vector3(-1.55, 1.14, 2.56), Vector3(0.05, 1.13, 1.96), 30.0, 7.0)
		mood("zhou", 6.0, 2.6)
		snd("hit", -8.0, 1.2)
		emote("zhou", "！")
		await wait(1.7)
		await say("zhou", "谁跟你说的？！", {"mood": 3.0, "hold": 0.8})
		turn("zhou", -40.0)
		await wait(0.9)
		mood("zhou", 1.0, 9.0)
		await say("zhou", "小驰。", {"slow": 1, "hold": 0.7})
		turn("zhou", -100.0)
		await say("zhou", "这事，别告诉他们。", {"slow": 1, "hold": 0.9})
		mark("reply")
		shot(Vector3(0.98, 1.20, 0.62), Vector3(-0.66, 1.21, 1.42), 36.0, Vector3(0.88, 1.20, 0.67), Vector3(-0.68, 1.21, 1.42), 34.0, 5.0)
		lips = "smile"
		mood("me", 4.0, 3.5)
		await say("me", "这回，我来想办法。", {"hold": 0.9})
	toast(["周叔回去拖地了", "周叔记住了这句话", "周叔的反应和上一世不一样了"][c])
	# 8 a new name, and straight into the game
	mark("leave")
	shot(Vector3(-2.7, 1.6, 3.6), Vector3(0.4, 0.85, 1.1), 32.0, Vector3(-2.2, 1.5, 3.2), Vector3(0.0, 0.85, 0.9), 32.0, 4.0)
	go("zhou", Vector2(3.1, -1.1), 1.5)
	turn("me", 180.0)
	me.play("cf_type", 0.3)
	snd("now", -8.0)
	await wait(2.6)
	mark("name")
	f_head.text = "注册新账号"
	f_btn.text = "就叫这个"
	f_msg.text = ""
	f_name.text = "|"
	screen_on = true
	shot(Vector3(-0.86, 1.00, 1.30), Vector3(-0.858, 0.955, 0.2), 33.0, Vector3(-0.86, 1.00, 1.20), Vector3(-0.858, 0.955, 0.2), 32.0, 5.0, {"hand": 0.4})
	await wait(0.7)
	await type("Relight", 0.15)
	await wait(0.5)
	snd("emote", -10.0, 0.7)
	(f_btn.get_parent() as Control).visible = false
	f_msg.add_theme_color_override("font_color", Color("9be7c0"))
	f_msg.text = "欢迎你，Relight。\n这是你第一次来到这里。"
	await wait(2.3)
	mark("rise")
	shot(st.cam.position, Vector3(-0.858, 0.945, 0.2), 32.0, Stage.SCR[0], Stage.SCR[1], 32.0, 0.6, {"ease": true, "hand": 0.0})
	await wait(0.6)
	screen_on = false
	_bowl(false)
	st.people["zhou"].path = []
	st._settle(st.people["zhou"], st.info["zhou"])
	free = true
	bar_to = 0.0
	st.mode = "rise"
	st.u = 0.0
	st.strolls = 99.0
	st.passer = 99.0
	while st.mode == "rise":
		await get_tree().process_frame
		C3.lamp(lerpf(NIGHT, 1.0, st.u))
	_keys()
	await wait(0.7)
	mark("walk")
	if auto:
		for q in [[Vector2(-0.5, 0.86), 0.5], [Vector2(1, 0.12), 1.7], [Vector2(0.86, -0.5), 0.9]]:
			st.steer = q[0]
			await wait(q[1])
		st.steer = Vector2.ZERO
		await wait(0.9)
		await fade("black", 1.0, 0.8)
	finished.emit()

func mark(n: String) -> void:
	marks.append([n, t])

func _keys() -> void:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	over.add_child(h)
	for k in [["WASD", "走动"]]:
		var p := PanelContainer.new()
		p.add_theme_stylebox_override("panel", AK.pad(AK.sb(Color(0.07, 0.06, 0.11, 0.86), 10), 8, 6, 14, 7))
		h.add_child(p)
		var r := HBoxContainer.new()
		r.add_theme_constant_override("separation", 9)
		p.add_child(r)
		var key := PanelContainer.new()
		key.add_theme_stylebox_override("panel", AK.pad(AK.sb(Color("ffd23f"), 6), 9, 1, 9, 2))
		_text(key, k[0], 16, INK, bold)
		r.add_child(key)
		_text(r, k[1], 18, Color.WHITE)
	h.reset_size()
	h.position = Vector2(size.x * 0.5 - h.get_combined_minimum_size().x * 0.5, size.y - 74.0)
	h.modulate.a = 0.0
	tw().tween_property(h, "modulate:a", 1.0, 0.4)

# ============================================================ things and the past
var bowl: Node3D
func _bowl(yes: bool) -> void:
	if bowl == null:
		bowl = Node3D.new()
		st.w3.add_child(bowl)
		K.part(bowl, K.lathe([Vector2(0, 0.15), Vector2(0.098, 0.15), Vector2(0.066, 0.0), Vector2(0, 0)], 16), K.mat(Color("d8362c"), {"line": 0.6}), Vector3.ZERO)
		K.part(bowl, K.lathe([Vector2(0, 0.152), Vector2(0.088, 0.152)], 16), K.mat(Color("f0c060"), {"line": 0.0}), Vector3(0, 0.002, 0))
		bowl.scale = Vector3.ONE * 0.8
		bowl.position = Vector3(-0.42, 0.715, 0.98)
		for mi in bowl.find_children("*", "MeshInstance3D", true, false):
			(mi as MeshInstance3D).layers = 1
			(mi as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	bowl.visible = yes

var box: Node3D
func _before(yes: bool) -> void:
	var me = st.me
	var zhou = st.people["zhou"]
	for id in st.people:
		if str(id).begins_with("guest"):
			st.people[id].visible = not yes
	if bowl != null:
		bowl.visible = not yes
	st.room.set_level("gym", 0 if yes else 1)
	C3.lamp(0.62 if yes else NIGHT)
	if yes:
		me.put(Vector2(-0.12, 3.0), 178.0)
		me.play("cf_stand", 0.0)
		var s: Array = st.seats["bar1"]
		zhou.put(Vector2(s[0], s[1]), s[2], 0.0, s[3])
		zhou.play("cf_sleep", 0.0)
		if box == null:
			box = Node3D.new()
			st.w3.add_child(box)
			K.part(box, K.rbox(Vector3(0.62, 0.46, 0.46), 0.02), K.mat(Color("5f4830"), {"line": 0.6}), Vector3(0, 0.23, 0))
			K.part(box, K.rbox(Vector3(0.40, 0.26, 0.006), 0.002, 1), K.mat(Color("a8a498"), {"line": 0.0}), Vector3(0, 0.25, 0.234))
			var l := Label3D.new()
			l.text = "停业转让"
			l.font = bold
			l.font_size = 64
			l.pixel_size = 0.00135
			l.modulate = Color("5a1512")
			l.outline_size = 0
			l.position = Vector3(0, 0.25, 0.240)
			box.add_child(l)
			box.position = Vector3(0.70, 0, 1.85)
			box.scale = Vector3.ONE * 1.25
			box.rotation.y = deg_to_rad(14.0)
			for mi in box.find_children("*", "MeshInstance3D", true, false):
				(mi as MeshInstance3D).layers = 1
	else:
		var s: Array = st.L.SEATS["me"]
		me.put(Vector2(s[0], s[1]), 72.0, st.ground(Vector2(s[0], s[1])), s[3])
		me.play("cf_type", 0.0)
		zhou.put(Vector2(-0.02, 1.98), -118.0, st.ground(Vector2(-0.02, 1.98)))
		zhou.play("cf_cross", 0.0)
	box.visible = yes

var tag_: Label
func _tag(yes: bool) -> void:
	if tag_ == null:
		tag_ = _text(over, "上一世", 20, Color(0.86, 0.93, 1.0, 0.85), bold)
		tag_.position = Vector2(40, BAR + 20.0)
	tag_.visible = yes
