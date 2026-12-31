extends Control
## 开篇：按顺序演完八场戏（game/story/plays/op_*.txt），从总决赛那晚到组成星火。每场都能跳过；中途退出，下次从那一场接着看。
## 对战部分现在是剧本里的「战斗：」黑屏字幕，等战斗改完再接真的，见 docs/design/剧本格式.md「战斗」。
const Play := preload("res://ui/story/play.gd")
const AK := preload("res://ui/apps/ak.gd")
const LIST := [["op_1_final", "总决赛"], ["op_2_first", "先开一把"], ["op_3_trial", "校队选拔"], ["op_4_months", "三个月"], ["op_5_eve", "前夜"], ["op_6_match", "校际赛"], ["op_7_forum", "论坛"], ["op_8_spark", "星火"]]
signal step(i: int)                  # a scene is over; i = the next one
signal ended(whole: bool)           # false: the rest was skipped
signal left                          # back to the main menu
var rec := {}
var at := 0
var last := 99                       # GM: only up to this scene
var play: Play
var menu: Control
var auto := false
var picks := {}
var rate := 1

func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_STOP
	var b := ColorRect.new()
	b.color = Color.BLACK
	b.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	b.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(b)

func begin(from: int, record: Dictionary, ask := true) -> void:
	rec = record
	at = from
	if from > 0 and ask:
		_panel("上次看到：" + str(LIST[from][1]), [["接着看", _next], ["从头开始", func() -> void:
			at = 0
			_next()]])
	else:
		_next()

func _next() -> void:
	_close_menu()
	if at >= LIST.size() or at > last:
		ended.emit(true)
		return
	if play != null:
		play.queue_free()
		play = null
		await get_tree().process_frame
	play = Play.new()
	play.setup(str(LIST[at][0]), rec)
	play.auto = auto
	play.picks = picks
	play.rate = rate
	play.finished.connect(_over)
	add_child(play)

func _over() -> void:
	at += 1
	step.emit(at)
	_next.call_deferred()

func _skip_one() -> void:
	_defaults(str(LIST[at][0]))
	_over()

## what is remembered when a scene with a choice was not seen
func _defaults(id: String) -> void:
	for q in {"op_1_final": [["joke", "ask"], ["name", "Ash"]], "op_3_trial": [["gu", "dare"]], "op_4_months": [["told", "no"], ["replied", "false"]], "op_6_match": [["asked", "silent"]], "op_7_forum": [["reply", "none"]], "op_8_spark": [["vow", "city"]]}.get(id, []):
		if not rec.has(q[0]):
			rec[q[0]] = q[1]

func skip_all() -> void:
	for q in LIST.slice(at):
		_defaults(str(q[0]))
	_close_menu()
	ended.emit(false)

func _unhandled_key_input(e: InputEvent) -> void:
	if not e.pressed or e.echo:
		return
	if e.keycode == KEY_ESCAPE:
		if menu == null:
			_pause()
		elif play != null:
			_resume()
		accept_event()
	elif menu != null and e.keycode >= KEY_1 and e.keycode < KEY_1 + _keys.size():
		(_keys[e.keycode - KEY_1] as Callable).call()
		accept_event()
	elif not e.keycode in [KEY_F1, KEY_F2, KEY_F3, KEY_F4, KEY_F9, KEY_F11, KEY_F12, KEY_QUOTELEFT]:
		accept_event()                                          # nothing behind the story hears the keys

func _pause() -> void:
	if play == null:
		return
	play.process_mode = PROCESS_MODE_DISABLED
	_panel(str(LIST[at][1]), [["继续看", _resume], ["跳过这一段", _skip_one], ["跳过整个开篇", skip_all], ["返回主菜单", func() -> void: left.emit()]])

func _resume() -> void:
	_close_menu()
	if play != null:
		play.process_mode = PROCESS_MODE_INHERIT

var _keys := []
func _close_menu() -> void:
	if menu != null:
		menu.queue_free()
		menu = null
	_keys = []

func _panel(title: String, list: Array) -> void:
	_close_menu()
	menu = Control.new()
	menu.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(menu)
	var d := ColorRect.new()
	d.color = Color(0, 0, 0, 0.62)
	d.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	menu.add_child(d)
	var c := CenterContainer.new()
	c.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	menu.add_child(c)
	var v := VBoxContainer.new()
	v.custom_minimum_size.x = 380
	v.add_theme_constant_override("separation", 10)
	c.add_child(v)
	var bold: Font = load(Play.BOLD)
	var t := AK.t(v, title, 34, Color.WHITE)
	t.add_theme_font_override("font", bold)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	AK.gap(v, 8)
	for i in list.size():
		var cb: Callable = list[i][1]
		var p := PanelContainer.new()
		var s := AK.pad(AK.sb(Color(0.12, 0.11, 0.18, 0.96), 12), 14, 10, 18, 11)
		p.add_theme_stylebox_override("panel", s)
		p.mouse_default_cursor_shape = CURSOR_POINTING_HAND
		p.mouse_entered.connect(func() -> void: s.bg_color = Color(0.22, 0.20, 0.32, 0.98))
		p.mouse_exited.connect(func() -> void: s.bg_color = Color(0.12, 0.11, 0.18, 0.96))
		p.gui_input.connect(func(e: InputEvent) -> void:
			if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
				cb.call())
		v.add_child(p)
		var h := AK.hb(p, 12)
		h.mouse_filter = MOUSE_FILTER_IGNORE
		var k := PanelContainer.new()
		k.mouse_filter = MOUSE_FILTER_IGNORE
		k.add_theme_stylebox_override("panel", AK.pad(AK.sb(Play.YES, 6), 9, 1, 9, 2))
		h.add_child(k)
		AK.t(k, str(i + 1), 16, Play.INK).add_theme_font_override("font", bold)
		AK.t(h, str(list[i][0]), 21, Color.WHITE)
		_keys.append(cb)
