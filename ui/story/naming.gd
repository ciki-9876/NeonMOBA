extends Control
## 起名：游戏登录框。名字以后就是这一世的 ID（登录、赛场名牌、论坛都用它）。
const AK := preload("res://ui/apps/ak.gd")
const LONG := 10
const IDEAS := ["Ash", "Relight", "十七", "Rainy", "不睡觉", "Kiln", "夜班", "Nine"]
var result := ""
var play
var edit: LineEdit
var ok: Button
var note: Label
var _i := 0

func build(p) -> void:
	play = p
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_STOP
	var bg := ColorRect.new()
	bg.color = Color("171327")
	bg.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(bg)
	for i in 7:
		var s := ColorRect.new()
		s.color = Color(0.45, 0.35, 0.85, 0.05 + 0.02 * i)
		s.set_anchors_preset(PRESET_BOTTOM_WIDE)
		s.offset_top = -220 + i * 32
		s.offset_bottom = -188 + i * 32
		add_child(s)
	var c := CenterContainer.new()
	c.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(c)
	var v := VBoxContainer.new()
	v.custom_minimum_size.x = 520
	v.add_theme_constant_override("separation", 12)
	c.add_child(v)
	var t: Label = play._text(v, "NEON DRIFT", 84, Color.WHITE, play.bold)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	AK.gap(v, 14)
	play._text(v, "注册新账号", 24, Color(1, 1, 1, 0.72))
	edit = LineEdit.new()
	edit.max_length = LONG
	edit.placeholder_text = "给自己起个名字"
	edit.custom_minimum_size.y = 74
	edit.add_theme_font_size_override("font_size", 38)
	edit.add_theme_color_override("font_color", Color.WHITE)
	edit.add_theme_color_override("caret_color", Color.WHITE)
	edit.add_theme_color_override("font_placeholder_color", Color(1, 1, 1, 0.34))
	for k in ["normal", "focus"]:
		edit.add_theme_stylebox_override(k, AK.sb(Color("0c0a16"), 12, 18, Color("6e63b8") if k == "normal" else Color("a89cff"), 2))
	v.add_child(edit)
	note = play._text(v, "2 到 10 个字，中英文都行", 16, Color(1, 1, 1, 0.55))
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 12)
	v.add_child(h)
	var dice := _btn(h, "换一个", false)
	dice.pressed.connect(func() -> void:
		edit.text = IDEAS[_i % IDEAS.size()]
		_i += 1
		edit.caret_column = edit.text.length()
		play.snd("tap", -10.0)
		_check())
	ok = _btn(h, "就叫这个", true)
	ok.pressed.connect(func() -> void: take(edit.text))
	edit.text_changed.connect(func(_s: String) -> void:
		play.snd("key%d" % (randi() % 4), -10.0, randf_range(0.94, 1.08))
		_check())
	edit.text_submitted.connect(func(s: String) -> void: take(s))
	_check()
	edit.grab_focus.call_deferred()

func _btn(p: Node, s: String, main: bool) -> Button:
	var b := Button.new()
	b.text = s
	b.custom_minimum_size.y = 60
	b.size_flags_horizontal = SIZE_EXPAND_FILL
	b.size_flags_stretch_ratio = 2.0 if main else 1.0
	b.focus_mode = FOCUS_NONE
	b.add_theme_font_size_override("font_size", 24)
	b.add_theme_font_override("font", play.bold)
	var bg := Color("ffd23f") if main else Color(1, 1, 1, 0.10)
	for k in ["normal", "hover", "pressed", "disabled"]:
		b.add_theme_stylebox_override(k, AK.sb({"hover": bg.lightened(0.12), "disabled": Color(1, 1, 1, 0.08)}.get(k, bg), 12))
	for k in ["font_color", "font_hover_color", "font_pressed_color"]:
		b.add_theme_color_override(k, Color("1d1b28") if main else Color.WHITE)
	b.add_theme_color_override("font_disabled_color", Color(1, 1, 1, 0.35))
	p.add_child(b)
	return b

static func clean(s: String) -> String:
	var out := ""
	for ch in s.strip_edges():
		if ch.unicode_at(0) >= 32 and not ch in "{}[]<>\\/|\"":
			out += ch
	return out.substr(0, LONG).strip_edges()

func _check() -> bool:
	var good := clean(edit.text).length() >= 2
	ok.disabled = not good
	return good

func take(s: String) -> void:
	s = clean(s)
	if s.length() < 2 or result != "":
		return
	edit.text = s
	_check()
	play.snd("emote", -10.0, 0.7)
	result = s
