extends Node
## M3 UI shell (界面形态): the base room (星火网咖, pixel art), the simulated PC and phone that hold the league apps,
## and the story-scene player (picture + dialogue, or a phone chat). ui/league_ui.gd fills the frames; this file only
## builds and switches them. Design: docs/design/界面形态设计.md.
##
## A frame = {"root": Control, "title": Label, "status": Label, "tabs": HBoxContainer, "scroll", "body", "actions"}.
## The PC frame is a desktop (wallpaper, app icons, task bar with the date and the time controls) and the frame's
## title / tabs / body live in an app window that opens over it; extra keys: "win", "icons", "clock", "task".

const BASE := "res://art/m3/base_spark.png"
## hotspots of the base room as fractions of the 320x180 picture: [x0, y0, x1, y1, label]
const BASE_HOT := {"pc": [0.29, 0.45, 0.56, 0.72, "电脑"], "phone": [0.60, 0.66, 0.68, 0.75, "手机"]}
const FACE_DIR := "res://art/m3/face_%s.png"
const CG_DIR := "res://art/m3/%s.png"

var hd: Node
var shp: Node

var root: Control                 # everything of the league screens
var room: Control                 # the base room (16:9 picture + hotspots)
var room_info: RichTextLabel      # club / week / money over the room
var room_hint: Label              # what to do next, under the room picture
var badge: Label                  # unread messages on the phone hotspot
var pc := {}
var phone := {}
var device := "room"              # room | pc | phone

# story-scene player
var cg: Control
var cg_bg: TextureRect
var cg_title: Label
var cg_box: PanelContainer        # picture scenes: the dialogue box
var cg_face: TextureRect
var cg_name: Label
var cg_text: RichTextLabel
var cg_btns: VBoxContainer
var chat_box: PanelContainer      # phone scenes: the chat window
var chat_list: VBoxContainer
var chat_scroll: ScrollContainer
var chat_btns: VBoxContainer
var _beats: Array = []
var _bi := 0
var _desc: Dictionary = {}
var _on_choice: Callable
var _on_close: Callable
var _phase := ""                  # beats | choices | reply

signal device_changed(dev: String)
signal close_window

# ============================================================ build
func build(parent: Control) -> void:
	root = Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.visible = false
	parent.add_child(root)
	var dark := ColorRect.new()
	dark.color = Color(0.03, 0.02, 0.06)
	dark.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(dark)
	# the room: a 16:9 picture with hotspots placed by fractions
	var arc := AspectRatioContainer.new()
	arc.ratio = 16.0 / 9.0
	arc.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(arc)
	room = Control.new()
	arc.add_child(room)
	var pic := TextureRect.new()
	pic.texture = load(BASE)
	pic.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode = TextureRect.STRETCH_SCALE
	pic.set_anchors_preset(Control.PRESET_FULL_RECT)
	room.add_child(pic)
	var sign: Label = hd._label(22, Color(1.0, 0.72, 0.4), HORIZONTAL_ALIGNMENT_CENTER)
	sign.text = "星 火 网 咖"
	_frac(sign, 0.37, 0.055, 0.63, 0.17)
	sign.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	room.add_child(sign)
	for k in BASE_HOT:
		var h: Array = BASE_HOT[k]
		var b := Button.new()
		b.flat = true
		b.focus_mode = Control.FOCUS_NONE
		b.tooltip_text = str(h[4])
		b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		var hover := StyleBoxFlat.new()
		hover.bg_color = Color(1, 1, 1, 0.08)
		hover.border_color = Color(1.0, 0.85, 0.3)
		hover.set_border_width_all(2)
		b.add_theme_stylebox_override("hover", hover)
		b.add_theme_stylebox_override("normal", StyleBoxEmpty.new())
		b.add_theme_stylebox_override("pressed", hover)
		_frac(b, h[0], h[1], h[2], h[3])
		b.pressed.connect(set_device.bind(k))
		room.add_child(b)
		var tag: Label = hd._label(14, Color(1.0, 0.95, 0.8), HORIZONTAL_ALIGNMENT_CENTER)
		tag.text = "[ %s ]" % h[4]
		_frac(tag, h[0] - 0.05, h[1] - 0.05, h[2] + 0.05, h[1])
		room.add_child(tag)
	badge = hd._label(15, Color(1.0, 0.4, 0.4), HORIZONTAL_ALIGNMENT_CENTER)
	_frac(badge, 0.60, 0.585, 0.68, 0.65)
	room.add_child(badge)
	room_info = shp._rt(16)
	room_info.fit_content = true
	_frac(room_info, 0.015, 0.015, 0.36, 0.25)
	room.add_child(room_info)
	room_hint = hd._label(16, Color(0.9, 0.92, 1.0), HORIZONTAL_ALIGNMENT_CENTER)
	room_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_frac(room_hint, 0.1, 0.9, 0.9, 0.99)
	room.add_child(room_hint)
	pc = _make_desktop()
	phone = _make_frame("phone")
	_build_cg()
	set_device("room")

func _frac(c: Control, x0: float, y0: float, x1: float, y1: float) -> void:
	c.anchor_left = x0
	c.anchor_top = y0
	c.anchor_right = x1
	c.anchor_bottom = y1
	c.offset_left = 0
	c.offset_top = 0
	c.offset_right = 0
	c.offset_bottom = 0

## a device window: the PC is a monitor with a task bar of apps, the phone a tall narrow screen with an app row
func _make_frame(kind: String) -> Dictionary:
	var f := PanelContainer.new()
	var is_pc := kind == "pc"
	var sb: StyleBoxFlat = hd._panel_style(Color(0.03, 0.03, 0.08, 0.97), Color(0.16, 0.16, 0.2) if is_pc else Color(0.25, 0.25, 0.3))
	sb.set_border_width_all(10 if is_pc else 12)
	sb.set_corner_radius_all(8 if is_pc else 28)
	sb.set_content_margin_all(12 if is_pc else 18)
	sb.shadow_color = Color(0.2, 0.6, 1.0, 0.25) if is_pc else Color(0.2, 1.0, 0.8, 0.2)
	sb.shadow_size = 18
	f.add_theme_stylebox_override("panel", sb)
	if is_pc:
		f.set_anchors_preset(Control.PRESET_FULL_RECT)
		f.offset_left = 28
		f.offset_top = 18
		f.offset_right = -28
		f.offset_bottom = -18
	else:
		f.anchor_left = 0.5
		f.anchor_right = 0.5
		f.anchor_top = 0.0
		f.anchor_bottom = 1.0
		f.offset_left = -230
		f.offset_right = 230
		f.offset_top = 14
		f.offset_bottom = -14
	root.add_child(f)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	f.add_child(v)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 8)
	v.add_child(top)
	var title: Label = hd._label(22 if is_pc else 18, Color(1.0, 0.85, 0.35))
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.clip_text = true
	top.add_child(title)
	var close: Button = shp._small_btn("关闭" if is_pc else "收起", 64)
	close.pressed.connect(set_device.bind("room"))
	top.add_child(close)
	var tabs: HBoxContainer = HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 6)
	var status: Label = hd._label(15 if is_pc else 14, Color(0.75, 0.85, 1.0))
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 6)
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(body)
	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 10)
	actions.alignment = BoxContainer.ALIGNMENT_CENTER
	if is_pc:
		v.add_child(tabs)               # the task bar sits under the title, like a desktop's app row
		v.add_child(status)
		v.add_child(scroll)
		v.add_child(actions)
	else:
		v.add_child(status)
		v.add_child(scroll)
		v.add_child(actions)
		tabs.alignment = BoxContainer.ALIGNMENT_CENTER
		v.add_child(tabs)               # phone: the app row at the bottom
	return {"root": f, "title": title, "status": status, "tabs": tabs, "scroll": scroll, "body": body, "actions": actions}

## the PC: a monitor bezel around a desktop with a wallpaper, app icons on the left, a window and a task bar
func _make_desktop() -> Dictionary:
	var bezel := PanelContainer.new()
	var sb: StyleBoxFlat = hd._panel_style(Color(0.03, 0.03, 0.06, 1.0), Color(0.16, 0.16, 0.2))
	sb.set_border_width_all(10)
	sb.set_corner_radius_all(8)
	sb.set_content_margin_all(0)
	sb.shadow_color = Color(0.2, 0.6, 1.0, 0.25)
	sb.shadow_size = 18
	bezel.add_theme_stylebox_override("panel", sb)
	bezel.set_anchors_preset(Control.PRESET_FULL_RECT)
	bezel.offset_left = 20
	bezel.offset_top = 12
	bezel.offset_right = -20
	bezel.offset_bottom = -12
	root.add_child(bezel)
	var screen := Control.new()
	screen.clip_contents = true
	bezel.add_child(screen)
	var wall := TextureRect.new()
	wall.texture = load("res://art/m3/wallpaper.png")
	wall.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	wall.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	wall.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	wall.set_anchors_preset(Control.PRESET_FULL_RECT)
	screen.add_child(wall)
	var icons := GridContainer.new()
	icons.columns = 2
	icons.add_theme_constant_override("h_separation", 6)
	icons.add_theme_constant_override("v_separation", 8)
	hd._place(icons, Control.PRESET_TOP_LEFT, 12, 12, 170, 520)
	screen.add_child(icons)
	# task bar
	var bar := PanelContainer.new()
	bar.add_theme_stylebox_override("panel", hd._panel_style(Color(0.04, 0.03, 0.1, 0.92), Color(0.3, 0.8, 1.0, 0.35)))
	bar.anchor_left = 0.0
	bar.anchor_right = 1.0
	bar.anchor_top = 1.0
	bar.anchor_bottom = 1.0
	bar.offset_top = -46
	screen.add_child(bar)
	var bh := HBoxContainer.new()
	bh.add_theme_constant_override("separation", 10)
	bar.add_child(bh)
	var os_lbl: Label = hd._label(15, Color(1.0, 0.72, 0.4))
	os_lbl.text = "星火 OS"
	bh.add_child(os_lbl)
	var close: Button = shp._small_btn("关机", 56)
	close.pressed.connect(set_device.bind("room"))
	bh.add_child(close)
	var task := HBoxContainer.new()
	task.add_theme_constant_override("separation", 8)
	task.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	task.alignment = BoxContainer.ALIGNMENT_END
	bh.add_child(task)
	var clock: Label = hd._label(16, Color(0.9, 0.95, 1.0))
	clock.custom_minimum_size = Vector2(150, 0)
	clock.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	clock.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	bh.add_child(clock)
	# the app window
	var win := PanelContainer.new()
	var ws: StyleBoxFlat = hd._panel_style(Color(0.03, 0.03, 0.08, 0.97), Color(0.35, 0.75, 1.0, 0.8))
	ws.set_corner_radius_all(6)
	ws.set_content_margin_all(10)
	win.add_theme_stylebox_override("panel", ws)
	win.set_anchors_preset(Control.PRESET_FULL_RECT)
	win.offset_left = 196
	win.offset_top = 10
	win.offset_right = -10
	win.offset_bottom = -54
	win.visible = false
	screen.add_child(win)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	win.add_child(v)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 8)
	v.add_child(top)
	var title: Label = hd._label(20, Color(1.0, 0.85, 0.35))
	title.clip_text = true
	title.custom_minimum_size = Vector2(160, 0)
	top.add_child(title)
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 6)
	tabs.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(tabs)
	var x: Button = shp._small_btn("×", 34)
	x.pressed.connect(func(): close_window.emit())
	top.add_child(x)
	var status: Label = hd._label(15, Color(0.75, 0.85, 1.0))
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(status)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(scroll)
	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 6)
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(body)
	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 10)
	actions.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_child(actions)
	return {"root": bezel, "title": title, "status": status, "tabs": tabs, "scroll": scroll, "body": body, "actions": actions,
		"win": win, "icons": icons, "clock": clock, "task": task}

## a desktop icon (64 px picture + name); returns the badge label (unread counts)
func add_desktop_app(label: String, icon: String, cb: Callable) -> Label:
	var b := Button.new()
	b.flat = true
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(80, 92)
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var hover := StyleBoxFlat.new()
	hover.bg_color = Color(0.4, 0.7, 1.0, 0.18)
	hover.set_corner_radius_all(6)
	b.add_theme_stylebox_override("hover", hover)
	b.add_theme_stylebox_override("normal", StyleBoxEmpty.new())
	b.add_theme_stylebox_override("pressed", hover)
	b.pressed.connect(cb)
	var v := VBoxContainer.new()
	v.set_anchors_preset(Control.PRESET_FULL_RECT)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	b.add_child(v)
	var t := TextureRect.new()
	t.texture = load(icon)
	t.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.custom_minimum_size = Vector2(56, 56)
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(t)
	var l: Label = hd._label(14, Color(1, 1, 1), HORIZONTAL_ALIGNMENT_CENTER)
	l.text = label
	v.add_child(l)
	var badge: Label = hd._label(13, Color(1.0, 0.45, 0.45), HORIZONTAL_ALIGNMENT_RIGHT)
	hd._place(badge, Control.PRESET_TOP_RIGHT, -34, 0, 34, 18)
	b.add_child(badge)
	pc["icons"].add_child(b)
	return badge

func show_window(on: bool) -> void:
	pc["win"].visible = on

func add_app(frame: Dictionary, label: String, cb: Callable, w := 80.0) -> Button:
	var b: Button = shp._small_btn(label, w)
	b.pressed.connect(cb)
	frame["tabs"].add_child(b)
	return b

func set_device(dev: String) -> void:
	device = dev
	if pc.is_empty():
		return
	pc["root"].visible = dev == "pc"
	phone["root"].visible = dev == "phone"
	room.modulate = Color(1, 1, 1) if dev == "room" else Color(0.45, 0.42, 0.55)
	device_changed.emit(dev)

func set_room_info(info_bb: String, hint: String, unread: int) -> void:
	room_info.text = info_bb
	room_hint.text = hint
	badge.text = "（%d 条未读）" % unread if unread > 0 else ""

# ============================================================ story scenes
func _build_cg() -> void:
	cg = Control.new()
	cg.set_anchors_preset(Control.PRESET_FULL_RECT)
	cg.visible = false
	cg.mouse_filter = Control.MOUSE_FILTER_STOP
	cg.gui_input.connect(_cg_input)
	root.add_child(cg)
	var dark := ColorRect.new()
	dark.color = Color(0, 0, 0, 1)
	dark.set_anchors_preset(Control.PRESET_FULL_RECT)
	dark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cg.add_child(dark)
	var arc := AspectRatioContainer.new()
	arc.ratio = 16.0 / 9.0
	arc.set_anchors_preset(Control.PRESET_FULL_RECT)
	arc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cg.add_child(arc)
	cg_bg = TextureRect.new()
	cg_bg.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	cg_bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	cg_bg.stretch_mode = TextureRect.STRETCH_SCALE
	cg_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	arc.add_child(cg_bg)
	cg_title = hd._label(20, Color(1.0, 0.85, 0.35))
	hd._place(cg_title, Control.PRESET_TOP_LEFT, 24, 16, 600, 30)
	cg.add_child(cg_title)
	# picture scenes: dialogue box at the bottom with a portrait
	cg_box = PanelContainer.new()
	cg_box.add_theme_stylebox_override("panel", hd._panel_style(Color(0.02, 0.02, 0.06, 0.88), Color(1.0, 0.7, 0.35, 0.7)))
	cg_box.anchor_left = 0.0
	cg_box.anchor_right = 1.0
	cg_box.anchor_top = 1.0
	cg_box.anchor_bottom = 1.0
	cg_box.offset_left = 40
	cg_box.offset_right = -40
	cg_box.offset_top = -230
	cg_box.offset_bottom = -20
	cg_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cg.add_child(cg_box)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 16)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cg_box.add_child(h)
	cg_face = TextureRect.new()
	cg_face.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	cg_face.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	cg_face.custom_minimum_size = Vector2(168, 168)
	cg_face.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	h.add_child(cg_face)
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 6)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(v)
	cg_name = hd._label(20, Color(1.0, 0.85, 0.35))
	v.add_child(cg_name)
	cg_text = shp._rt(19)
	v.add_child(cg_text)
	cg_btns = VBoxContainer.new()
	cg_btns.add_theme_constant_override("separation", 6)
	v.add_child(cg_btns)
	# phone scenes: a chat window in the middle
	chat_box = PanelContainer.new()
	var sb: StyleBoxFlat = hd._panel_style(Color(0.05, 0.06, 0.1, 0.98), Color(0.25, 0.25, 0.3))
	sb.set_border_width_all(12)
	sb.set_corner_radius_all(28)
	sb.set_content_margin_all(16)
	chat_box.add_theme_stylebox_override("panel", sb)
	chat_box.anchor_left = 0.5
	chat_box.anchor_right = 0.5
	chat_box.anchor_top = 0.0
	chat_box.anchor_bottom = 1.0
	chat_box.offset_left = -230
	chat_box.offset_right = 230
	chat_box.offset_top = 14
	chat_box.offset_bottom = -14
	chat_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cg.add_child(chat_box)
	var cv := VBoxContainer.new()
	cv.add_theme_constant_override("separation", 8)
	cv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	chat_box.add_child(cv)
	chat_scroll = ScrollContainer.new()
	chat_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	chat_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	cv.add_child(chat_scroll)
	chat_list = VBoxContainer.new()
	chat_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	chat_list.add_theme_constant_override("separation", 8)
	chat_scroll.add_child(chat_list)
	chat_btns = VBoxContainer.new()
	chat_btns.add_theme_constant_override("separation", 6)
	cv.add_child(chat_btns)

## play a scene (Story.describe of a scene). on_choice(choice) resolves it and returns the reply beats; on_close()
## is called when the player has read everything.
func play_scene(desc: Dictionary, on_choice: Callable, on_close: Callable, on_pc := false) -> void:
	_style_chat(on_pc)
	_desc = desc
	_on_choice = on_choice
	_on_close = on_close
	_beats = (desc["beats"] as Array).duplicate()
	_bi = 0
	_phase = "beats"
	var is_chat: bool = str(desc.get("show", "cg")) == "phone"
	var bg: String = str(desc.get("bg", ""))
	var tex_path: String = CG_DIR % bg if bg != "" else BASE
	cg_bg.texture = load(tex_path) if ResourceLoader.exists(tex_path) else load(BASE)
	if is_chat and on_pc:
		cg_bg.texture = load("res://art/m3/wallpaper.png")
	cg_bg.modulate = Color(0.4, 0.38, 0.5) if is_chat else Color(1, 1, 1)
	cg_title.text = (("飞讯 · " if on_pc else "手机 · ") if is_chat else "") + str(desc.get("title", ""))
	cg_box.visible = not is_chat
	chat_box.visible = is_chat
	for n in chat_list.get_children():
		n.queue_free()
	cg.visible = true
	_show_beat()

## phone chats in a phone; on the PC the same chat opens in the desktop chat app's window
func _style_chat(on_pc: bool) -> void:
	var sb: StyleBoxFlat = hd._panel_style(Color(0.05, 0.06, 0.1, 0.98), Color(0.25, 0.25, 0.3) if not on_pc else Color(0.1, 0.63, 0.82))
	sb.set_border_width_all(12 if not on_pc else 3)
	sb.set_corner_radius_all(28 if not on_pc else 6)
	sb.set_content_margin_all(16)
	chat_box.add_theme_stylebox_override("panel", sb)
	var half: float = 230.0 if not on_pc else 400.0
	chat_box.offset_left = -half
	chat_box.offset_right = half
	chat_box.offset_top = 14 if not on_pc else 60
	chat_box.offset_bottom = -14 if not on_pc else -60

func playing() -> bool:
	return cg != null and cg.visible

func _is_chat() -> bool:
	return str(_desc.get("show", "cg")) == "phone"

func _cg_input(ev: InputEvent) -> void:
	if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
		_next()

func _unhandled_input(ev: InputEvent) -> void:
	if playing() and ev is InputEventKey and ev.pressed and not ev.echo and (ev.keycode == KEY_SPACE or ev.keycode == KEY_ENTER):
		_next()
		get_viewport().set_input_as_handled()

func _next() -> void:
	if _phase == "choices":
		return
	_bi += 1
	_show_beat()

func _show_beat() -> void:
	_clear(cg_btns)
	_clear(chat_btns)
	if _bi < _beats.size():
		var b: Dictionary = _beats[_bi]
		if _is_chat():
			_chat_line(b)
			_add_btn("继续", _next)
		else:
			_say(b)
			cg_btns.add_child(_hint("点击或按空格继续"))
		return
	if _phase == "beats" and not (_desc.get("choices", []) as Array).is_empty():
		_phase = "choices"
		_choices_at = Time.get_ticks_msec()
		for i in (_desc["choices"] as Array).size():
			if not bool(_desc["avail"][i]):
				continue
			var cb := _add_btn(str(_desc["choices"][i]), _choose.bind(i))
			# the first option appears right where the 「继续」 button was: lock them briefly so a click that was
			# meant to advance the previous line cannot pick an answer (playtest 2026-12-01)
			cb.disabled = true
			cb.modulate.a = 0.45
			_unlock_later(cb)
		return
	if _phase == "beats":
		_phase = "reply"
		_on_choice.call(-1)
	_add_btn("结束", _close)

const CHOICE_LOCK_MS := 600
## the lock only makes sense for a human (the headless smoke tests answer at once)
var choice_lock_ms: int = 0 if DisplayServer.get_name() == "headless" else CHOICE_LOCK_MS
var _choices_at := 0

func _unlock_later(b: Button) -> void:
	if choice_lock_ms <= 0:
		b.disabled = false
		b.modulate.a = 1.0
		return
	await get_tree().create_timer(choice_lock_ms / 1000.0).timeout
	if is_instance_valid(b):
		b.disabled = false
		b.modulate.a = 1.0

func _choose(i: int) -> void:
	if _phase != "choices" or Time.get_ticks_msec() - _choices_at < choice_lock_ms:
		return
	_phase = "reply"
	if _is_chat():
		_chat_line({"s": "hero_pc", "name": "", "t": str(_desc["choices"][i])})
	var reply: Array = _on_choice.call(i)
	_beats = reply
	_bi = 0
	_show_beat()

func _close() -> void:
	cg.visible = false
	_phase = ""
	if _on_close.is_valid():
		_on_close.call()

func _say(b: Dictionary) -> void:
	var spk: String = str(b.get("s", ""))
	cg_name.text = str(b.get("name", ""))
	var fp: String = FACE_DIR % spk
	cg_face.texture = load(fp) if spk != "" and ResourceLoader.exists(fp) else null
	cg_face.visible = cg_face.texture != null
	cg_text.text = ("[color=#c8c8d8][i]%s[/i][/color]" % b["t"]) if spk == "" else str(b["t"])

func _chat_line(b: Dictionary) -> void:
	var spk: String = str(b.get("s", ""))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	var mine := spk == "hero_pc"
	var txt: RichTextLabel = shp._rt(16)
	txt.custom_minimum_size = Vector2(300, 0)
	txt.size_flags_horizontal = Control.SIZE_SHRINK_END if mine else Control.SIZE_SHRINK_BEGIN
	if spk == "":
		txt.text = "[center][color=#9aa0b8]%s[/color][/center]" % b["t"]
		txt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(txt)
	else:
		var bubble := PanelContainer.new()
		bubble.add_theme_stylebox_override("panel", hd._panel_style(Color(0.1, 0.35, 0.25, 0.95) if mine else Color(0.14, 0.14, 0.22, 0.95), Color(0, 0, 0, 0)))
		var bv := VBoxContainer.new()
		if not mine and str(b.get("name", "")) != "":
			var nm: Label = hd._label(13, Color(1.0, 0.85, 0.35))
			nm.text = str(b["name"])
			bv.add_child(nm)
		bv.add_child(txt)
		txt.text = str(b["t"])
		bubble.add_child(bv)
		var face := TextureRect.new()
		var fp: String = FACE_DIR % spk
		if ResourceLoader.exists(fp):
			face.texture = load(fp)
		face.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		face.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		face.custom_minimum_size = Vector2(40, 40)
		face.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		if mine:
			var pad := Control.new()
			pad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			row.add_child(pad)
			row.add_child(bubble)
			row.add_child(face)
		else:
			row.add_child(face)
			row.add_child(bubble)
	chat_list.add_child(row)
	await get_tree().process_frame
	chat_scroll.scroll_vertical = int(chat_scroll.get_v_scroll_bar().max_value)

func _add_btn(text: String, cb: Callable) -> Button:
	var b: Button = shp._small_btn(text, (chat_box.offset_right * 2.0 - 80.0) if _is_chat() else 520.0)
	b.custom_minimum_size.y = 36
	b.pressed.connect(cb)
	(chat_btns if _is_chat() else cg_btns).add_child(b)
	return b

func _hint(text: String) -> Label:
	var l: Label = hd._label(13, Color(0.6, 0.62, 0.75))
	l.text = text
	return l

func _clear(c: Node) -> void:
	for n in c.get_children():
		c.remove_child(n)
		n.queue_free()
