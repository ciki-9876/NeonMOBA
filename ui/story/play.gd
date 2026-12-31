extends Control
## 演出播放器：照剧本文件（game/story/plays/*.txt）把一场戏演出来：3D 场景里的人走位、说话、镜头、选项、黑屏字幕、大屏幕、手机。
## 一份剧本一个实例，演完发 finished；要跳过时直接释放它。剧本怎么写见 docs/design/剧本格式.md，机位在 ui/story/shots.gd。
const Text := preload("res://game/story/play_text.gd")
const Cast := preload("res://ui/story/cast.gd")
const Shots := preload("res://ui/story/shots.gd")
const Stage := preload("res://ui/cafe/stage.gd")
const Set3 := preload("res://ui/story/set3.gd")
const Boards := preload("res://ui/story/boards.gd")
const C3 := preload("res://toy/cafe/cafe3.gd")
const AK := preload("res://ui/apps/ak.gd")
const Person := preload("res://toy/cafe/person.gd")
const St := preload("res://toy/stage.gd")
const BOLD := "res://art/fonts/RHRounded-Heavy-subset.ttf"
const INK := Color("1d1b28")
const BAR := 62.0
const YES := Color("ffd23f")         # what one can press now, nothing else
signal finished
signal noted(k: String, v: String)  # something the player did that later scenes ask for

var id := ""
var rec := {}                        # what he did so far (asked, told, name ...), shared by all scenes
var auto := false                    # plays by itself (recording, tests): takes option pick[..] or the first
var picks := {}                      # auto: line number of the choice -> option
var rate := 1                        # tests: how many steps per frame
var play := {}
var st                               # the stage: ui/cafe/stage.gd or ui/story/set3.gd
var over: Control                    # words over the picture
var top: Control                     # black, dates, results
var grade: ShaderMaterial
var bars := []
var bar_k := 1.0
var bar_to := 1.0
var t := 0.0
var ge := {"past": 0.0, "held": 0.0, "flash": 0.0, "black": 1.0}
var cut := {}
var key: DirectionalLight3D
var free := false                    # the player walks about
var bub := {}
var bold: Font
var marks := []
var nudge := false                   # the player pressed on
var amb := {}
var screens := {}                    # "大屏" / "电视" -> Boards
var ids := {}                        # name in the script -> id on the stage
var pitch := {}
var names := {}
var hint: Control

func setup(which: String, record: Dictionary) -> void:
	id = which
	rec = record

func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_STOP
	bold = load(BOLD)
	play = Text.load_play(id)
	for e in play.get("errors", []):
		push_error("%s：%s" % [id, e])
	get_window().use_hdr_2d = false
	var black := ColorRect.new()
	black.color = Color.BLACK
	black.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	black.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(black)
	if str(play["set"]) != "黑屏":
		_stage()
	var g := ColorRect.new()
	g.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	g.mouse_filter = MOUSE_FILTER_IGNORE
	grade = ShaderMaterial.new()
	grade.shader = preload("res://ui/story/grade.gdshader")
	grade.set_shader_parameter("black", 1.0)
	g.material = grade
	add_child(g)
	for i in 2:
		var b := ColorRect.new()
		b.color = Color("050409")
		b.set_anchors_preset(PRESET_TOP_WIDE if i == 0 else PRESET_BOTTOM_WIDE)
		b.mouse_filter = MOUSE_FILTER_IGNORE
		add_child(b)
		bars.append(b)
	over = _layer()
	top = _layer()
	_hint()
	_run()

func _layer() -> Control:
	var c := Control.new()
	c.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	c.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(c)
	return c

func _exit_tree() -> void:
	C3.lamp(1.0)
	C3.desk(null)
	get_window().use_hdr_2d = bool(ProjectSettings.get_setting("rendering/viewport/hdr_2d", true))

func _run() -> void:
	await _do(play["body"])
	finished.emit()

# ============================================================ the place and the people
func _stage() -> void:
	var where: String = str(play["set"])
	var c := SubViewportContainer.new()
	c.stretch = true
	c.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(c)
	c.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	st = Stage.new([], "p_me0") if where == "网咖" else Set3.new(where)
	if where == "网咖":
		st.stands = Cast.CAFE_STAND
	key = St.sun(st.w3, Vector3.ZERO, Color("fff3e4"), 0.34, false)          # a light that goes with the camera: faces are never in the shade
	key.light_cull_mask = 1
	c.add_child(st)
	st.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	ids["我"] = "me"
	names["me"] = "江驰"
	pitch["me"] = 1.0
	var ppl := []
	var mine := {}
	for x in play["people"]:
		if x["who"] == "我":
			mine = x
		elif str(x["who"]) in ["观众", "客人"]:
			ppl.append_array(_crowd(str(x["who"]), str(x["at"])))
		else:
			ppl.append(_entry(str(x["who"]), str(x["at"]), str(x["do"])))
	st.mode = "play"
	st.show_scene({"levels": {"gym": 0, "lounge": 0, "data": 0, "studio": 0}, "day": str(play["day"]) == "白天", "people": ppl})
	if where == "网咖":
		st.leave_chair(true)
		st.mode = "play"
	if not mine.is_empty():
		_place("me", str(mine["at"]), str(mine["do"]))
	else:
		st.me.visible = false
	screens = Boards.hang(self, where)
	for k in st.people:
		if not str(k).begins_with("guest"):
			lips[k] = "flat"

func _entry(who: String, at: String, act: String) -> Dictionary:
	var d := Cast.of(who)
	var k: String = str(d["id"])
	if ids.values().has(k) and not ids.has(who):              # the second one of a kind
		k += str(ids.size())
	ids[who] = k
	names[k] = str(d.get("name", who))
	pitch[k] = float(d["p"])
	var x := {"id": k, "role": "guest", "rig": str(d["rig"]), "col": d.get("col", [])}
	var p := _spot(at)
	x[p[0]] = p[1]
	x["anim"] = _anim(act if act != "" else ("坐着" if p[0] == "seat" else "站着"), p[0] == "seat")
	return x

## a name of a place in the script -> ["seat" | "stand", its key on the stage]
func _spot(at: String) -> Array:
	if str(play["set"]) == "网咖":
		var k: String = str(Cast.CAFE.get(at, at))
		if Cast.CAFE_STAND.has(at):
			return ["stand", at]
		return ["seat", k] if st.L.seats({"gym": 0, "lounge": 0, "data": 0, "studio": 0}).has(k) else ["stand", k]
	return ["seat", at] if st.seats.has(at) else ["stand", at]

func _where(at: String) -> Array:                            # [x, z, turn, seat height, out x, out z]
	if Cast.CAFE_STAND.has(at) and str(play["set"]) == "网咖":
		var q: Array = Cast.CAFE_STAND[at]
		return [q[0], q[1], q[2], 0.0, q[0], q[1]]
	var p := _spot(at)
	return st.spot({p[0]: p[1]})

func _place(pid: String, at: String, act := "") -> void:
	var s := _where(at)
	var p = st.people[pid]
	var v := Vector2(s[0], s[1])
	p.visible = true
	p.put(v, s[2], st.ground(v), float(s[3]))
	p.lit = st.light(v)
	_act(pid, [act if act != "" else ("坐着" if float(s[3]) > 0.0 else "站着")], 0.0)

func _crowd(who: String, _at: String) -> Array:
	var out := []
	var list: Array = ["台下1", "台下2", "台下3", "台下4", "台下5", "台下6", "台下7", "台下8", "最后排2"] if who == "观众" else ["后排1", "后排2", "后排3", "后排4", "看电视4", "看电视5"]
	for i in list.size():
		var f: Array = Cast.FOLK[i % Cast.FOLK.size()]
		var p := _spot(list[i])
		var x := {"id": "guest_%s%d" % ["c" if who == "观众" else "g", i], "role": "guest", "rig": f[0], "col": [f[1], f[2], f[3]], "anim": "cf_rest" if p[0] == "seat" else "cf_stand"}
		x[p[0]] = p[1]
		out.append(x)
	return out

func _anim(w: String, seated: bool) -> String:
	var a: String = str(Cast.DO.get(w, "cf_stand"))
	return a.get_slice("/", 1) if seated and a.contains("/") else a.get_slice("/", 0)

## words in brackets: moves, faces and ways to talk. Returns the ways to talk
func _act(pid: String, words: Array, fade := 0.2) -> Dictionary:
	var how := {}
	var p = st.people.get(pid)
	for w in words:
		if w in Cast.HOW:
			how[w] = true
		if p == null:
			continue
		if Cast.FACE.has(w):
			p.face = Cast.FACE[w]
			p.face_t = 0.0 if w == "平常" else 1.5 if w == "笑" else 9999.0        # a laugh passes, the smile stays
			lips[pid] = str(Cast.MOUTH.get(w, "flat"))
		elif w in ["难过", "强笑"]:
			p.face = 7.0 if w == "难过" else 0.0
			p.face_t = 9999.0
			lips[pid] = str(Cast.MOUTH[w])
		elif Cast.DO.has(w):
			var a := _anim(w, p.seat_h > 0.0)
			if a.ends_with("1"):
				var keep: String = p.base
				p.once(a, 4.0 if w in ["欢呼", "握拳"] else p.face, 0.0 if not w in ["欢呼", "握拳"] else 1.6)
				p.base = keep
			else:
				p.play(a, fade)
			st._prop(p, str(Cast.HAND.get(w, a)))
		elif not w in Cast.HOW:
			push_error("%s：没有这个动作「%s」" % [id, w])
	return how

func pid(who: String) -> String:
	return str(ids.get(who, str(Cast.of(who).get("id", ""))))

# ============================================================ the script, line by line
func _do(body: Array) -> void:
	for c in body:
		if c.get("side", false):
			_one(c)
		else:
			await _one(c)

func _one(c: Dictionary) -> void:
	var v: String = str(c.get("v", ""))
	match str(c["c"]):
		"说":
			await say(str(c["who"]), _fill(v), c["act"])
		"做":
			if str(c["who"]) in ["观众", "客人"]:                 # everybody down there
				for k in st.people:
					if str(k).begins_with("guest_"):
						_act(str(k), c["act"])
			else:
				_act(pid(str(c["who"])), c["act"])
		"镜头":
			camera(v)
		"停":
			await wait(float(v))
		"声音":
			snd(v.get_slice("，", 0), float(v.get_slice("，", 1)) if v.contains("，") else -6.0)
		"音乐", "环境声":
			loop(str(c["c"]), v)
		"心声":
			await think(_fill(v))
		"旁白":
			await think(_fill(v), true)
		"黑屏":
			await black(_fill(v))
		"幕":
			await _curtain(v)
		"日期":
			_date(v)
		"字":
			_word(v)
		"灯":
			C3.lamp(float(v))
		"站":
			_place(pid(v.get_slice(" 在 ", 0)), v.get_slice(" 在 ", 1).get_slice("，", 0), v.get_slice("，", 1) if v.contains("，") else "")
		"转":
			_turn(v)
		"走":
			await _walk(pid(v.get_slice(" 到 ", 0)), v.get_slice(" 到 ", 1))
		"进":
			var a := v.split(" 从 ")
			var x := _entry(a[0], a[1], "")
			st.mode = "play"
			st._person(x)
		"出":
			var a := v.split(" 去 ")
			if a.size() > 1:
				await _walk(pid(a[0]), a[1])
			if st.people.has(pid(a[0])):
				st.people[pid(a[0])].visible = false
		"大屏", "电视", "登录":
			if screens.has(str(c["c"])):
				screens[str(c["c"])].show_page(v)
		"物":
			if screens.has(v.get_slice(" ", 0)):
				screens[v.get_slice(" ", 0)].show_page(v.get_slice(" ", 1))
		"结算":
			await _result(v)
		"起名":
			await _naming()
		"战斗":
			await _fight(c)
		"手机":
			await _phone(v)
		"选":
			await _choice(c)
		"走动":
			await _roam(c)
		"若":
			await _do(c["body"] if str(rec.get(c["key"], "")) == str(c["is"]) else c["else"])
		"记住":
			for k in c["set"]:
				rec[k] = c["set"][k]
				noted.emit(k, str(rec[k]))
		"车":
			await _car()
		_:
			push_error("%s：第 %d 行的「%s」还不会演" % [id, c["n"], c["c"]])

func _fill(s: String) -> String:
	return s.replace("{ID}", str(rec.get("name", "Ash")))

# ============================================================ time
func _process(d: float) -> void:
	if st != null and not auto and free and st.mode == "walk":
		var key := func(k: Key) -> float: return float(Input.is_physical_key_pressed(k))
		st.steer = Vector2(key.call(KEY_D) + key.call(KEY_RIGHT) - key.call(KEY_A) - key.call(KEY_LEFT), key.call(KEY_S) + key.call(KEY_DOWN) - key.call(KEY_W) - key.call(KEY_UP)).limit_length(1.0)
		if talking != "":
			st.steer = Vector2.ZERO
	for i in rate:
		_tick(d)

func _tick(d: float) -> void:
	t += d
	if st != null:
		for k in st.people:
			var p = st.people[k]
			if p.walking() and p.visible and not str(k).begins_with("guest"):
				var n := int(t * 3.1)
				if int(p.get_meta("st", -1)) != n:
					p.set_meta("st", n)
					snd("step", -15.0, 0.9 + 0.2 * float(n % 2))
		st.step(d)
		if screen_on:
			st.me.visible = false
		_lips(d)
		_camera(d)
	bar_k = lerpf(bar_k, bar_to, 1.0 - exp(-5.0 * d))
	(bars[0] as Control).offset_bottom = BAR * bar_k
	(bars[1] as Control).offset_top = -BAR * bar_k
	for k in ge:
		grade.set_shader_parameter(k, ge[k])
	grade.set_shader_parameter("tt", fmod(t * 7.13, 10.0))
	_bubbles(d)
	if hint != null:
		hint.modulate.a = move_toward(hint.modulate.a, 1.0 if bar_to > 0.5 and float(ge["black"]) < 0.5 and not busy else 0.0, d * 3.0)

func wait(sec: float) -> void:
	var to := t + sec
	while t < to:
		await get_tree().process_frame

## waits, but a click goes on
func hold(sec: float) -> void:
	nudge = false
	var to := t + sec
	while t < to and not nudge:
		await get_tree().process_frame
	nudge = false

func fade(k: String, to: float, sec: float) -> void:
	var from: float = ge[k]
	var t0 := t
	while t - t0 < sec:
		await get_tree().process_frame
		ge[k] = lerpf(from, to, clampf((t - t0) / sec, 0.0, 1.0))
	ge[k] = to

func _curtain(v: String) -> void:
	var sec := float(v.get_slice("，", 1)) if v.contains("，") else 0.8
	match v.get_slice("，", 0):
		"拉开": await fade("black", 0.0, sec)
		"合上": await fade("black", 1.0, sec)
		"亮": ge["black"] = 0.0
		"黑": ge["black"] = 1.0
		"闪":
			await fade("flash", 1.0, 0.14)
			fade("flash", 0.0, 0.40)
		"白":
			ge["flash"] = 1.0
			fade("flash", 0.0, sec)
		"定住": await fade("held", 1.0, sec)
		"放开": await fade("held", 0.0, sec)

func tw() -> Tween:
	var w := create_tween()
	w.set_speed_scale(rate)
	return w

func mark(n: String) -> void:
	marks.append([n, t])

# ============================================================ the camera
func camera(v: String) -> void:
	var a := v.split("，", false)
	var s: Array = Shots.get_shot(id, str(play["set"]), a[0])
	var sec := 6.0
	var move := ""
	for q in a.slice(1):
		if q.is_valid_float():
			sec = float(q)
		elif q in ["推", "拉", "左移", "右移", "升", "降"]:
			move = q
	mark(a[0])
	if s.is_empty():
		s = _frame(a)
	if s.is_empty():
		push_error("%s：没有机位「%s」" % [id, v])
		return
	if s.size() < 6:
		s = s + [s[0], s[1], s[2]]
		var dir: Vector3 = ((s[1] as Vector3) - (s[0] as Vector3))
		var side := dir.cross(Vector3.UP).normalized()
		var by: float = clampf(dir.length() * 0.09, 0.08, 0.6)
		match move if move != "" else "推":
			"推": s[3] += dir.normalized() * by
			"拉": s[3] -= dir.normalized() * by
			"左移": s[3] -= side * by; s[4] -= side * by * 0.5
			"右移": s[3] += side * by; s[4] += side * by * 0.5
			"升": s[3] += Vector3.UP * by
			"降": s[3] -= Vector3.UP * by
	elif s.size() > 6 and not v.contains("，"):
		sec = float(s[6])
	cut = {"a": [s[0], s[1], s[2]], "b": [s[3], s[4], s[5]], "sec": sec, "t": 0.0, "ease": s.size() > 7}
	if s.size() > 8:
		cut["on"] = pid(str(s[8]))

## 大熊，近 / 我和陈一帆，中 / 陈一帆，近，左
func _frame(a: Array) -> Array:
	var who: PackedStringArray = a[0].split("和")
	var pts := []
	var face := Vector3.ZERO
	for w in who:
		var p = st.people.get(pid(w))
		if p == null:
			return []
		pts.append(p.head())
		face += Vector3(sin(p.yaw), 0, cos(p.yaw))
	var size := "中"
	var side := 1.0
	for q in a.slice(1):
		if q in ["近", "中", "远", "特写"]:
			size = q
		elif q == "左":
			side = -1.0
		elif q == "正":
			side = 0.0
	if pts.size() == 1:
		var yaw := atan2(face.x, face.z) + side * deg_to_rad(36.0)
		var far: float = {"特写": 1.45, "近": 1.85, "中": 2.6, "远": 4.0}[size]
		var up: float = {"特写": 0.02, "近": 0.05, "中": 0.16, "远": 0.65}[size]
		var low: float = {"特写": 0.04, "近": 0.13, "中": 0.26, "远": 0.35}[size]
		var h: Vector3 = pts[0]
		return [h + Vector3(sin(yaw), 0, cos(yaw)) * far + Vector3(0, up, 0), h - Vector3(0, low, 0), 33.0]
	var mid := Vector3.ZERO
	for h in pts:
		mid += h / pts.size()
	var across: Vector3 = pts[pts.size() - 1] - pts[0]
	across.y = 0
	var n := across.cross(Vector3.UP).normalized()
	if n.dot(face) < 0.0 if face.length() > 0.3 else n.z < 0.0:
		n = -n
	var far: float = maxf(2.2, across.length() * 1.20 + 1.15) * {"特写": 0.8, "近": 0.9, "中": 1.0, "远": 1.6}[size]
	n = n.rotated(Vector3.UP, side * deg_to_rad(12.0))
	return [mid + n * far + Vector3(0, 0.12, 0), mid - Vector3(0, 0.12, 0), 36.0]

func _camera(d: float) -> void:
	if free:
		st.cam.attributes = null
		return
	if cut.is_empty():
		return
	cut["t"] += d
	var k := clampf(float(cut["t"]) / maxf(float(cut["sec"]), 0.01), 0.0, 1.0)
	k = k * k * (3.0 - 2.0 * k) if cut["ease"] else k
	var a: Array = cut["a"]
	var b: Array = cut["b"]
	var pos: Vector3 = (a[0] as Vector3).lerp(b[0], k)
	var to: Vector3 = (a[1] as Vector3).lerp(b[1], k)
	if cut.has("on") and st.people.has(cut["on"]):
		pos += st.people[cut["on"]].position
		to += st.people[cut["on"]].position
	var hand := Vector3(sin(t * 0.9) + sin(t * 1.7) * 0.5, sin(t * 1.1 + 1.0) * 0.7, 0) * 0.005
	st.cam.fov = lerpf(a[2], b[2], k)
	st.cam.look_at_from_position(pos + hand, to + hand * 1.6, Vector3.UP)
	key.rotation = Vector3(-0.42, st.cam.rotation.y + 0.5, 0)
	_blur(pos.distance_to(to))

var _at: CameraAttributesPractical
func _blur(dist: float) -> void:
	if _at == null:
		_at = CameraAttributesPractical.new()
		_at.dof_blur_far_enabled = true
		_at.dof_blur_amount = 0.055
	st.cam.attributes = _at if dist < 2.9 else null
	_at.dof_blur_far_distance = dist + 0.9
	_at.dof_blur_far_transition = 3.0

func _turn(v: String) -> void:
	var a := v.split(" 向 ")
	var p = st.people.get(pid(a[0]))
	if p == null:
		return
	if a[1].is_valid_float():
		p.yaw = deg_to_rad(float(a[1]))
		return
	var q = st.people.get(pid(a[1]))
	if q != null:
		var dv: Vector3 = q.position - p.position
		var y := atan2(dv.x, dv.z)
		if p.seat_h > 0.0:                                     # a chair turns, but not all the way
			y = p.yaw + clampf(angle_difference(p.yaw, y), -1.15, 1.15)
		p.yaw = y

func _walk(k: String, at: String) -> void:
	var p = st.people[k]
	var s := _where(at)
	if p.seat_h > 0.0:
		var o: Vector2 = st._out_of(p)
		p.put(o, rad_to_deg(p.yaw), st.ground(o))
	p.speed = 1.75
	st._prop(p, "")
	var way: PackedVector2Array = st.route(Vector2(p.position.x, p.position.z), Vector2(s[4], s[5]))
	p.walk(way)
	var to := t + 14.0
	while p.walking() and t < to:
		await get_tree().process_frame
	p.path = []
	var v := Vector2(s[0], s[1])
	if float(s[3]) > 0.0:
		p.put(v, s[2], st.ground(v), float(s[3]))
		_act(k, ["坐着"])
	else:
		p.yaw = deg_to_rad(s[2])
		p.play("cf_stand")

func _car() -> void:
	var car: Node3D = st.room.parts.get("gate_car")
	if car == null:
		return
	snd("cargo", -3.0)
	var w := tw()
	w.tween_property(car, "position:x", 16.0, 3.4).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	await wait(3.2)

# ============================================================ sound
func snd(n: String, vol := 0.0, p_ := 1.0) -> AudioStreamPlayer:
	var f := "res://sfx/story/%s.wav" % n
	if not ResourceLoader.exists(f):
		push_error("%s：没有声音「%s」" % [id, n])
		return null
	var p := AudioStreamPlayer.new()
	p.stream = load(f)
	p.volume_db = vol
	p.pitch_scale = p_
	add_child(p)
	p.finished.connect(p.queue_free)
	p.play()
	return p

func loop(kind: String, v: String) -> void:
	var old: AudioStreamPlayer = amb.get(kind)
	if old != null and is_instance_valid(old):
		var w := tw()
		w.tween_property(old, "volume_db", -60.0, 0.5 if v != "断" else 0.02)
		w.tween_callback(old.queue_free)
	amb.erase(kind)
	if v in ["停", "断", ""]:
		return
	var p := snd(v.get_slice("，", 0), float(v.get_slice("，", 1)) if v.contains("，") else -14.0)
	if p != null:
		p.finished.disconnect(p.queue_free)
		p.finished.connect(p.play)
		amb[kind] = p

# ============================================================ mouths: a small piece of the face is exchanged
var lips := {}                       # id -> what the mouth does when he is silent
var _mouths := {}
var _mouth_now := {}
var _lip_t := 0.0
static var _mpos := {}
func _mouth(k: String, kind: String) -> void:
	if str(_mouth_now.get(k, "")) == kind:
		return
	_mouth_now[k] = kind
	var p = st.people.get(k)
	if p == null:
		return
	if _mpos.is_empty():
		_mpos = JSON.parse_string(FileAccess.get_file_as_string("res://ui/story/mouths/pos.json"))
	if not _mpos.has(p.rig):
		return
	var key: String = p.rig + kind
	if not _mouths.has(key):
		var im: Image = (load("res://art/hero3d/%s_col.png" % p.rig) as Texture2D).get_image()
		im.clear_mipmaps()
		im.convert(Image.FORMAT_RGB8)
		var q: Image = (load("res://ui/story/mouths/%s_%s.png" % [p.rig, kind]) as Texture2D).get_image()
		q.clear_mipmaps()
		q.convert(Image.FORMAT_RGB8)
		im.blit_rect(q, Rect2i(Vector2i.ZERO, q.get_size()), Vector2i(_mpos[p.rig][0], _mpos[p.rig][1]))
		im.generate_mipmaps()
		_mouths[key] = ImageTexture.create_from_image(im)
	for m in p.bodies:
		((m as MeshInstance3D).material_override as ShaderMaterial).set_shader_parameter("tex", _mouths[key])

func _lips(d: float) -> void:
	_lip_t += d
	for k in st.people:
		if str(k).begins_with("guest"):
			continue
		var talk := false
		if bub.has(k):
			var l: Label = bub[k]["l"]
			talk = l.visible_characters < l.text.length()
		if talk:
			_mouth(k, ["talk", "open", "flat", "talk", "flat"][int(_lip_t / 0.09) % 5])
		elif lips.has(k) or _mouth_now.has(k):
			_mouth(k, str(lips.get(k, "flat")))

# ============================================================ words
func _text(parent: Node, s: String, px: int, col: Color, f: Font = null) -> Label:
	var l := AK.t(parent, s, px, col)
	l.add_theme_font_override("font", f if f != null else get_theme_default_font())
	return l

## a bubble at his head, letter by letter; who is not in the picture speaks from its edge or from the television
func say(who: String, words: String, act: Array) -> void:
	var k := pid(who)
	var how := _act(k, act)
	if bub.has(k):
		_drop(k)
	var mine: bool = k == "me"
	var loud: bool = how.has("大声")
	var p := PanelContainer.new()
	p.mouse_filter = MOUSE_FILTER_IGNORE
	var s := AK.pad(AK.sb(Color("22202f") if mine else Color("fbf8f1"), 16), 18, 10, 18, 12)
	s.shadow_color = Color(0, 0, 0, 0.40)
	s.shadow_size = 8
	p.add_theme_stylebox_override("panel", s)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 1)
	p.add_child(v)
	_text(v, str(names.get(k, Cast.of(who).get("name", who))), 14, Color("8fd3ff") if mine else Color("8a5a2b"))
	var px := 30 if loud else 20 if how.has("小声") else 24
	var l := _text(v, words, px, Color.WHITE if mine else INK, bold if loud else null)
	l.visible_characters_behavior = TextServer.VC_CHARS_AFTER_SHAPING
	l.visible_characters = 0
	over.add_child(p)
	p.pivot_offset = p.get_combined_minimum_size() * Vector2(0.5, 1.0)
	p.scale = Vector2.ONE * 0.6
	tw().tween_property(p, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	var tail := Polygon2D.new()
	tail.color = s.bg_color
	over.add_child(tail)
	var per := 0.13 if how.has("慢") else 0.032 if how.has("快") else 0.048
	bub[k] = {"n": p, "l": l, "tail": tail, "how": how, "t": 0.0, "say": 0, "per": per, "who": who, "p": float(pitch.get(k, Cast.of(who).get("p", 1.0)))}
	var mybub: Dictionary = bub[k]
	var end := t + words.length() * per
	nudge = false
	while t < end:
		if nudge:
			mybub["t"] = 99.0
			break
		await get_tree().process_frame
	await hold(0.80 + words.length() * 0.060)
	if bub.get(k, {}) == mybub:
		_drop(k)

func _drop(k: String) -> void:
	var b: Dictionary = bub[k]
	bub.erase(k)
	(b["tail"] as Node).queue_free()
	var w := tw()
	w.tween_property(b["n"], "modulate:a", 0.0, 0.12)
	w.tween_callback((b["n"] as Node).queue_free)

func _bubbles(d: float) -> void:
	for k in bub:
		var b: Dictionary = bub[k]
		b["t"] += d
		var l: Label = b["l"]
		var how: Dictionary = b["how"]
		var n := mini(int(float(b["t"]) / float(b["per"])), l.text.length())
		l.visible_characters = n
		if n > int(b["say"]) + 1 and float(b["t"]) < 90.0:
			b["say"] = n
			snd("say_me", -9.0 if not how.has("大声") else -5.0, float(b["p"]) * randf_range(0.93, 1.08))
		var p: Control = b["n"]
		var z := p.get_combined_minimum_size()
		p.size = z
		var tail: Polygon2D = b["tail"]
		tail.visible = true
		var person = st.people.get(k) if st != null else null
		var at := Vector2(size.x * 0.5, size.y * 0.42)
		var off := true
		if person != null and person.visible and not how.has("画外"):
			var h: Vector3 = person.head() + Vector3(0, person.head_r() * 1.02, 0)
			if not st.cam.is_position_behind(h):
				at = st.screen_at(h) * size
				off = at.x < 20.0 or at.x > size.x - 20.0 or at.y > size.y - BAR or at.y < -260.0
		elif person == null and screens.has("电视") and not how.has("画外"):
			var h: Vector3 = screens["电视"].at + Vector3(0, -0.10, 0)
			at = st.screen_at(screens["电视"].at + Vector3(0, -0.40, 0)) * size
			if not st.cam.is_position_behind(h) and at.x > 0.0 and at.x < size.x and at.y < size.y - BAR - z.y:      # under the set, so that the picture stays free
				tail.polygon = PackedVector2Array([Vector2(-11, 0), Vector2(11, 0), Vector2(0, -14)])
				p.position = Vector2(clampf(at.x - z.x * 0.5, 30.0, size.x - z.x - 30.0), at.y + 14.0)
				tail.position = Vector2(at.x, p.position.y + 1.0)
				continue
		if off:                                                 # from outside the picture
			var right: bool = at.x > size.x * 0.5 or how.has("画外")
			at = Vector2(size.x - z.x * 0.5 - 34.0 if right else z.x * 0.5 + 34.0, size.y * 0.40)
			tail.polygon = PackedVector2Array([Vector2(0, -10), Vector2(0, 10), Vector2(16, 3)]) if right else PackedVector2Array([Vector2(0, -10), Vector2(0, 10), Vector2(-16, 3)])
			tail.position = Vector2(at.x + (z.x * 0.5 - 1.0) * (1.0 if right else -1.0), at.y - z.y * 0.5)
			p.position = Vector2(at.x - z.x * 0.5, at.y - z.y)
			continue
		tail.polygon = PackedVector2Array([Vector2(-11, 0), Vector2(11, 0), Vector2(2, 15)])
		var x := clampf(at.x - z.x * 0.5, 30.0, size.x - z.x - 30.0)
		var y := clampf(at.y - z.y - 16.0, BAR * bar_k + 14.0, size.y - BAR - z.y - 20.0)
		for q in bub:                                           # two at once: the later one goes above
			if q != k and bub[q]["t"] > b["t"]:
				var r := Rect2((bub[q]["n"] as Control).position, (bub[q]["n"] as Control).size).grow(8)
				if r.intersects(Rect2(x, y, z.x, z.y)):
					y = maxf(BAR + 10.0, r.position.y - z.y) if r.position.y - z.y > BAR else r.end.y
		tail.position = Vector2(clampf(at.x, x + 26.0, x + z.x - 26.0), y + z.y - 1.0)
		tail.visible = y < at.y - z.y + 24.0
		p.position = Vector2(x, y)
		if how.has("大声") and float(b["t"]) < 0.5:
			p.position += Vector2(sin(t * 90.0), cos(t * 77.0)) * 4.0 * (1.0 - float(b["t"]) * 2.0)

## what he thinks (or what the story says): in the black below the picture
func think(s: String, told := false) -> void:
	var l := _text(over, s, 25, Color("d8d4e4") if told else Color("e9f1ff"))
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_color_override("font_outline_color", Color(0.03, 0.03, 0.07, 0.85))
	l.add_theme_constant_override("outline_size", 9)
	l.size = Vector2(size.x, 40)
	l.position = Vector2(0, size.y - BAR + 10.0)
	l.modulate.a = 0.0
	var w := tw()
	w.tween_property(l, "modulate:a", 1.0, 0.40)
	busy = true
	await wait(0.4)
	await hold(1.3 + s.length() * 0.085)
	w = tw()
	w.tween_property(l, "modulate:a", 0.0, 0.25)
	w.tween_callback(l.queue_free)
	await wait(0.25)
	busy = false

## the date of a scene, bottom left
func _date(v: String) -> void:
	var a := v.split("｜")
	var b := VBoxContainer.new()
	b.add_theme_constant_override("separation", 2)
	top.add_child(b)
	_text(b, a[0], 34, Color.WHITE, bold).add_theme_constant_override("outline_size", 0)
	if a.size() > 1:
		_text(b, a[1], 20, Color(1, 1, 1, 0.75))
	for l in b.get_children():
		(l as Label).add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.7))
		(l as Label).add_theme_constant_override("shadow_offset_y", 2)
	b.position = Vector2(56, size.y - BAR - 28.0 - b.get_combined_minimum_size().y)
	b.modulate.a = 0.0
	var w := tw()
	w.tween_property(b, "modulate:a", 1.0, 0.6)
	w.tween_interval(3.4)
	w.tween_property(b, "modulate:a", 0.0, 0.6)
	w.tween_callback(b.queue_free)

func _word(v: String) -> void:                               # a month in the quick part
	var l := _text(top, v, 64, Color.WHITE, bold)
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.6))
	l.add_theme_constant_override("shadow_offset_y", 3)
	l.position = Vector2(56, size.y - BAR - 110.0)
	var w := tw()
	w.tween_interval(1.9)
	w.tween_property(l, "modulate:a", 0.0, 0.4)
	w.tween_callback(l.queue_free)

## words on black; stays black afterwards
func black(v: String) -> void:
	if float(ge["black"]) < 1.0:
		await fade("black", 1.0, 0.35)
	var a := v.split("｜")
	var b := VBoxContainer.new()
	b.add_theme_constant_override("separation", 10)
	b.alignment = BoxContainer.ALIGNMENT_CENTER
	top.add_child(b)
	b.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	b.mouse_filter = MOUSE_FILTER_IGNORE
	var n := 0
	for i in a.size():
		var l := _text(b, a[i], 40 if i == 0 else 24, Color.WHITE if i == 0 else Color(1, 1, 1, 0.72), bold if i == 0 else null)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		n += a[i].length()
	b.modulate.a = 0.0
	tw().tween_property(b, "modulate:a", 1.0, 0.35)
	await wait(0.35)
	await hold(1.2 + n * 0.075)
	tw().tween_property(b, "modulate:a", 0.0, 0.25)
	await wait(0.28)
	b.queue_free()

## a fight that is not there yet: words on black, one after the other. The real fight will take the place of this one command
func _fight(c: Dictionary) -> void:
	await fade("black", 1.0, 0.4)
	busy = true
	loop("环境声", "停")
	var tag := _text(top, "对战画面待接入：" + str(c["v"]), 14, Color(1, 1, 1, 0.38))
	tag.position = Vector2(56, size.y - 46.0)
	mark("战斗 " + str(c["v"]))
	for s in c["body"]:
		if str(s).begins_with("声音："):
			var q: String = str(s).substr(3)
			snd(q.get_slice("，", 0), float(q.get_slice("，", 1)) if q.contains("，") else -4.0)
		elif str(s).begins_with("停："):
			await wait(float(str(s).substr(2)))
		else:
			await black(_fill(str(s)))
	tag.queue_free()
	busy = false

# ============================================================ keys at the edge, choices
var busy := false                    # no hint now
func key_cap(parent: Node, s: String, px := 15) -> PanelContainer:
	var key := PanelContainer.new()
	key.size_flags_vertical = SIZE_SHRINK_CENTER
	key.mouse_filter = MOUSE_FILTER_IGNORE
	key.add_theme_stylebox_override("panel", AK.pad(AK.sb(YES, 6), 8, 1, 8, 2))
	_text(key, s, px, INK, bold)
	parent.add_child(key)
	return key

func _hint() -> void:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 7)
	h.mouse_filter = MOUSE_FILTER_IGNORE
	for q in [["空格", "继续"], ["Esc", "跳过"]]:
		key_cap(h, q[0], 13)
		_text(h, q[1] + "　", 14, Color(1, 1, 1, 0.62))
	add_child(h)
	h.reset_size()
	h.set_anchors_and_offsets_preset(PRESET_TOP_RIGHT, PRESET_MODE_MINSIZE, 18)
	h.modulate.a = 0.0
	hint = h

func _choice(c: Dictionary) -> void:
	var o: Array = c["opts"]
	mark("选")
	busy = true
	fade("held", 0.75, 0.35)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	over.add_child(v)
	chosen = -1
	n_opts = o.size()
	var rows := []
	for i in o.size():
		var r := PanelContainer.new()
		var s := AK.pad(AK.sb(Color(0.07, 0.06, 0.11, 0.92), 12, 0, Color(1, 1, 1, 0.20), 1), 14, 11, 22, 12)
		r.add_theme_stylebox_override("panel", s)
		r.custom_minimum_size.x = 440
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 14)
		h.mouse_filter = MOUSE_FILTER_IGNORE
		r.add_child(h)
		key_cap(h, str(i + 1), 20)
		var tx := VBoxContainer.new()
		tx.add_theme_constant_override("separation", 0)
		tx.alignment = BoxContainer.ALIGNMENT_CENTER
		tx.mouse_filter = MOUSE_FILTER_IGNORE
		h.add_child(tx)
		if str(o[i]["kind"]) != "":
			_text(tx, o[i]["kind"], 14, Color(1, 1, 1, 0.55))
		_text(tx, _fill(o[i]["t"]), 24, Color.WHITE)
		r.modulate.a = 0.0
		r.mouse_default_cursor_shape = CURSOR_POINTING_HAND
		r.mouse_entered.connect(func() -> void: s.bg_color = Color(0.20, 0.18, 0.30, 0.96))
		r.mouse_exited.connect(func() -> void: s.bg_color = Color(0.07, 0.06, 0.11, 0.92))
		r.gui_input.connect(func(e: InputEvent) -> void:
			if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
				chosen = i)
		v.add_child(r)
		rows.append(r)
		var w := tw()
		w.tween_interval(0.10 * i)
		w.tween_property(r, "modulate:a", 1.0, 0.20)
	v.reset_size()
	v.position = Vector2(size.x - v.get_combined_minimum_size().x - 84, size.y * 0.5 - v.get_combined_minimum_size().y * 0.5)
	if auto:
		await wait(1.6)
		chosen = int(picks.get("%s:%d" % [id, int(c["n"])], picks.get("*", 0))) % o.size()
	while chosen < 0:
		await get_tree().process_frame
	n_opts = 0
	snd("tap", -6.0)
	for q in rows.size():
		if q != chosen:
			tw().tween_property(rows[q], "modulate:a", 0.0, 0.15)
	await wait(0.4)
	v.queue_free()
	busy = false
	fade("held", 0.0, 0.3)
	await _do(o[chosen]["body"])

var chosen := -1
var n_opts := 0
func _unhandled_key_input(e: InputEvent) -> void:
	if not e.pressed or e.echo:
		return
	if n_opts > 0 and e.keycode >= KEY_1 and e.keycode < KEY_1 + n_opts:
		chosen = e.keycode - KEY_1
		accept_event()
	elif e.keycode in [KEY_SPACE, KEY_ENTER, KEY_KP_ENTER] and n_opts == 0:
		nudge = true
		accept_event()
	elif e.keycode == KEY_E and free:
		want_talk = true
		accept_event()

func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
		if free and talking == "" and st.mode == "walk":
			var uv: Vector2 = e.position / size
			for k in _roam_ids:
				if (st.screen_at(st.people[k].head()) * size).distance_to(e.position) < 46.0:
					st.go_to(st.beside(k), {"id": k})
					return
			st.go_to(st.floor_at(uv))
		elif n_opts == 0:
			nudge = true

# ============================================================ walking about: talk to who you like, one of them goes on
var talking := ""
var want_talk := false
var _roam_ids := []
func _roam(c: Dictionary) -> void:
	var goal: String = str(c["v"]).get_slice("｜", 0)
	var target := pid(str(c["v"]).get_slice("｜", 1))
	var lines := {}
	for q in c["body"]:
		if q["c"] == "说":
			var k := pid(str(q["who"]))
			lines[k] = lines.get(k, []) + [q]
	mark("走动")
	_roam_ids = lines.keys()
	if not _roam_ids.has(target):
		_roam_ids.append(target)
	await fade("black", 1.0, 0.3)
	st.mode = "walk"
	st.u = 1.0
	st.strolls = 999.0
	st.passer = 999.0
	st.steer = Vector2.ZERO
	st.look = Vector2(st.me.position.x, st.me.position.z)
	free = true
	bar_to = 0.0
	busy = true
	var ui := _roam_ui(goal)
	await fade("black", 0.0, 0.5)
	var came := [""]
	var cb := func(x: Dictionary) -> void: came[0] = str(x.get("id", ""))
	st.came.connect(cb)
	var order := _roam_ids.duplicate()
	while true:
		await get_tree().process_frame
		var near := ""
		var bd := 1.35
		for k in _roam_ids:
			var p = st.people[k]
			var dd := Vector2(p.position.x - st.me.position.x, p.position.z - st.me.position.z).length()
			if k == "zhou" or k == "tang":
				dd -= 0.55                                      # over the counter
			if dd < bd:
				bd = dd
				near = k
		_roam_tags(ui, near, target)
		if auto:
			if not st.me.walking() and came[0] == "" and not order.is_empty():
				st.go_to(st.beside(order[0]), {"id": order[0]})
				order.remove_at(0)
		if (want_talk and near != "") or (came[0] != "" and _roam_ids.has(came[0])):
			var k: String = came[0] if came[0] != "" else near
			came[0] = ""
			want_talk = false
			talking = k
			st.steer = Vector2.ZERO
			st.me.path = []
			st.face_me(k)
			st.zoom_to = 0.62
			(ui["tags"] as Control).visible = false
			for q in lines.get(k, []):
				await say(str(q["who"]), _fill(str(q["v"])), q["act"])
			(ui["tags"] as Control).visible = true
			lines[k] = lines.get(k, []).slice(-1)                 # asked again he says the last thing
			talking = ""
			st.zoom_to = 0.0
			if k == target:
				break
		want_talk = false
	st.came.disconnect(cb)
	await fade("black", 1.0, 0.4)
	(ui["root"] as Node).queue_free()
	free = false
	busy = false
	st.mode = "play"
	st.zoom = 0.0
	bar_to = 1.0
	bar_k = 1.0

func _roam_ui(goal: String) -> Dictionary:
	var root := Control.new()
	root.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	root.mouse_filter = MOUSE_FILTER_IGNORE
	over.add_child(root)
	over.move_child(root, 0)
	var g := PanelContainer.new()
	var s := AK.pad(AK.sb(Color(0.07, 0.06, 0.11, 0.90), 12), 16, 10, 20, 11)
	s.border_width_left = 4
	s.border_color = YES
	g.add_theme_stylebox_override("panel", s)
	_text(g, goal, 20, Color.WHITE)
	root.add_child(g)
	g.position = Vector2(34, 30)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 8)
	var bg := PanelContainer.new()
	bg.add_theme_stylebox_override("panel", AK.pad(AK.sb(Color(0.07, 0.06, 0.11, 0.86), 10), 10, 6, 14, 7))
	bg.add_child(h)
	for q in [["WASD", "走动"], ["E", "说话"]]:
		key_cap(h, q[0], 15)
		_text(h, q[1] + "　", 17, Color.WHITE)
	root.add_child(bg)
	bg.reset_size()
	bg.position = Vector2(size.x * 0.5 - bg.get_combined_minimum_size().x * 0.5, size.y - 66.0)
	var tags := Control.new()
	tags.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	tags.mouse_filter = MOUSE_FILTER_IGNORE
	root.add_child(tags)
	var out := {"root": root, "tags": tags}
	for k in _roam_ids:
		var p := PanelContainer.new()
		p.add_theme_stylebox_override("panel", AK.pad(AK.sb(Color(0.07, 0.06, 0.11, 0.80), 8), 8, 2, 8, 3))
		var r := HBoxContainer.new()
		r.add_theme_constant_override("separation", 6)
		p.add_child(r)
		var e := key_cap(r, "E", 14)
		e.visible = false
		_text(r, names[k], 15, Color.WHITE)
		tags.add_child(p)
		out[k] = [p, e]
	var arrow := Polygon2D.new()
	arrow.color = YES
	arrow.polygon = PackedVector2Array([Vector2(-11, -16), Vector2(11, -16), Vector2(0, 0)])
	tags.add_child(arrow)
	out["arrow"] = arrow
	return out

func _roam_tags(ui: Dictionary, near: String, target: String) -> void:
	for k in _roam_ids:
		var p = st.people[k]
		var a: Vector2 = st.screen_at(p.top()) * size
		var n: PanelContainer = ui[k][0]
		(ui[k][1] as Control).visible = k == near
		n.reset_size()
		n.position = Vector2(clampf(a.x - n.size.x * 0.5, 8, size.x - n.size.x - 8), maxf(a.y - n.size.y - 6.0, 6.0))
		if k == target:
			(ui["arrow"] as Polygon2D).position = Vector2(a.x, n.position.y - 6.0 - 4.0 * absf(sin(t * 3.0)))

# ============================================================ other pages
var screen_on := false               # the camera is where his head is
func _result(v: String) -> void:
	busy = true
	mark("结算")
	var r: Control = load("res://ui/story/result.gd").new()
	top.add_child(r)
	r.build(self, v)
	ge["black"] = 0.0
	await wait(1.4)
	await hold(r.sec if not auto else 2.0)
	await fade("black", 1.0, 0.0)
	r.queue_free()
	busy = false

func _naming() -> void:
	busy = true
	mark("起名")
	var n: Control = load("res://ui/story/naming.gd").new()
	top.add_child(n)
	n.build(self)
	if auto:
		await wait(1.0)
		n.take(str(picks.get("name", "Relight")))
	while str(n.result) == "":
		await get_tree().process_frame
	rec["name"] = str(n.result)
	noted.emit("name", str(n.result))
	await wait(0.2)
	n.queue_free()
	busy = false

func _phone(v: String) -> void:
	busy = true
	mark("手机")
	fade("held", 0.55, 0.4)
	var f: Control = load("res://ui/story/forum.gd").new()
	over.add_child(f)
	f.build(self, v)
	while not f.done:
		await get_tree().process_frame
	await wait(0.4)
	f.queue_free()
	fade("held", 0.0, 0.3)
	busy = false
