extends PanelContainer
## 一个应用窗口：标题栏可以拖，边和右下角可以拉大小，最小化、最大化、关闭都是真的。双击标题栏 = 最大化 / 还原。
## 内容放进 page（软件自己排版）；body / tabs / actions 是老式整页用的（系列赛、选人、记忆空间），见 ui/shell.gd。
const AK := preload("res://ui/apps/ak.gd")
const Kit := preload("res://ui/kit/kit.gd")
const EDGE := 6.0
const BAR := 40.0
const FOOT := 9.0                      # a strip under the page: the scale along the lower edge stands on it, not on the words
signal to_front(id: String)
signal hid(id: String)
signal closed(id: String)
signal laid(id: String)               # its size changed for good (the end of a drag, maximise, restore)

var id := ""
var frame := {}
var small := Vector2(760, 460)         # the smallest size it can be pulled to
var maxed := false
var rest := Rect2()                    # where it goes back to
var on := false
var bar: Control
var foot: Control
var mx: Button
var _drag := ""                        # "" | "move" | edges like "rb"
var _from := Vector2.ZERO
var _r0 := Rect2()
var _rim: Control

func setup(app: String, title: String, icon: Texture2D, decorated := true) -> void:
	id = app
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_meta("window", true)
	set_meta("noghost", true)             # dense pages: the pattern, but no big word behind them
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 0)
	v.mouse_filter = Control.MOUSE_FILTER_PASS
	add_child(v)
	bar = PanelContainer.new()
	bar.set_meta("bare", true)
	bar.add_theme_stylebox_override("panel", AK.pad(AK.sb(AK.a(Tok.BG0, 0.55), 0), 12, 0, 4, 0))
	bar.custom_minimum_size.y = BAR
	bar.mouse_filter = Control.MOUSE_FILTER_STOP
	bar.gui_input.connect(_bar_input)
	v.add_child(bar)
	var h := AK.hb(bar, 8)
	var ic := TextureRect.new()
	ic.texture = icon
	ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ic.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	ic.custom_minimum_size = Vector2(24, 24)
	ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(ic)
	var tl := AK.b(h, title, 14)
	var st := AK.t(h, "", 12, Tok.T3, AK.L, 0.0, true)
	if decorated:
		AK.ibtn(h, "minus", "最小化", func() -> void: hid.emit(id), 32)
		mx = AK.ibtn(h, "max", "最大化", toggle_max, 32)
		var x := AK.ibtn(h, "x", "关闭", func() -> void: closed.emit(id), 32)
		x.add_theme_stylebox_override("hover", AK.sb(Tok.LOSE.darkened(0.15), 7))
	var inner := Control.new()               # a page never pushes its window: what does not fit scrolls or is cut
	inner.size_flags_vertical = Control.SIZE_EXPAND_FILL
	inner.mouse_filter = Control.MOUSE_FILTER_PASS
	inner.clip_contents = true
	v.add_child(inner)
	foot = Control.new()
	foot.custom_minimum_size.y = FOOT
	foot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(foot)
	var page := VBoxContainer.new()
	page.add_theme_constant_override("separation", 0)
	page.set_anchors_preset(Control.PRESET_FULL_RECT)
	page.mouse_filter = Control.MOUSE_FILTER_PASS
	inner.add_child(page)
	if decorated:
		_handles()
	frame = {"root": self, "win": self, "title": tl, "status": st, "page": page, "icon": ic}
	look()

## the plain column of the old whole pages: tabs, one scrolling body, buttons under it
func old_body() -> void:
	var m := MarginContainer.new()
	m.size_flags_vertical = Control.SIZE_EXPAND_FILL
	for k in ["left", "right", "top", "bottom"]:
		m.add_theme_constant_override("margin_" + k, Tok.SP_12)
	(frame["page"] as Control).add_child(m)
	var v := AK.vb(m, 8)
	var tabs := AK.hb(v, Tok.SP_4)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(scroll)
	var body := AK.vb(scroll, 10)
	var actions := AK.hb(v, Tok.SP_8)
	actions.alignment = BoxContainer.ALIGNMENT_CENTER
	frame.merge({"tabs": tabs, "scroll": scroll, "body": body, "actions": actions}, true)

func look() -> void:
	var s := AK.sb(Tok.BG1, 0 if maxed else 12, 0, AK.a(Tok.T1, 0.34) if on else AK.a(Tok.T1, 0.12), 0 if maxed else 1)
	s.corner_radius_bottom_left = 0          # pages run into the lower corners
	s.corner_radius_bottom_right = 0
	s.shadow_color = AK.shade(0.75 if on else 0.45)
	s.shadow_size = 0 if maxed else (22 if on else 10)
	s.shadow_offset = Vector2(0, 6)
	AK.pad(s, 1, 1, 1, 1)
	add_theme_stylebox_override("panel", s)
	if frame.has("title"):
		(frame["title"] as Label).add_theme_color_override("font_color", Tok.T1 if on else Tok.T3)
	if bar != null:
		var r := 0 if maxed else 11
		var bs := AK.pad(AK.sb(AK.a(Tok.BG0, 0.72 if on else 0.42), 0), 12, 0, 4, 0)
		bs.corner_radius_top_left = r
		bs.corner_radius_top_right = r
		bar.add_theme_stylebox_override("panel", bs)
	if _rim != null:
		_rim.visible = not maxed
	if mx != null:
		mx.icon = load(AK.GL % ("restore" if maxed else "max"))
		mx.tooltip_text = "还原" if maxed else "最大化"

func set_on(v: bool) -> void:
	if on != v:
		on = v
		look()

func area() -> Vector2:
	return (get_parent() as Control).size

func put(r: Rect2) -> void:
	var a := area()
	r.size = r.size.max(small).min(a)
	r.position = Vector2(clampf(r.position.x, -r.size.x + 160.0, a.x - 160.0), clampf(r.position.y, 0.0, maxf(0.0, a.y - BAR)))
	position = r.position.round()
	size = r.size.round()

func toggle_max() -> void:
	to_front.emit(id)
	if maxed:
		maxed = false
		look()
		put(rest)
	else:
		rest = Rect2(position, size)
		maxed = true
		look()
		position = Vector2.ZERO
		size = area()
	laid.emit(id)

func fit() -> void:
	if maxed:
		position = Vector2.ZERO
		size = area()
	else:
		put(Rect2(position, size))

func _bar_input(ev: InputEvent) -> void:
	if ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT:
		if ev.pressed and ev.double_click and mx != null:
			_drag = ""
			toggle_max()
		elif ev.pressed:
			to_front.emit(id)
			_grab("move")
		else:
			_drop()

func _gui_input(ev: InputEvent) -> void:
	if ev is InputEventMouseButton and ev.pressed:
		accept_event()                    # a click on a window never falls through to the desktop

## the edges that can be pulled: thin strips over the rim
func _handles() -> void:
	var rim := Control.new()
	rim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(rim)
	for q in [["l", 0, 0, 0, 1, 0, 40, EDGE, -EDGE, Control.CURSOR_HSIZE], ["r", 1, 0, 1, 1, -EDGE, 40, 0, -14, Control.CURSOR_HSIZE], ["b", 0, 1, 1, 1, EDGE, -EDGE, -14, 0, Control.CURSOR_VSIZE],
			["rb", 1, 1, 1, 1, -14, -14, 0, 0, Control.CURSOR_FDIAGSIZE], ["lb", 0, 1, 0, 1, 0, -14, 14, 0, Control.CURSOR_BDIAGSIZE]]:
		var c := Control.new()
		c.anchor_left = q[1]
		c.anchor_top = q[2]
		c.anchor_right = q[3]
		c.anchor_bottom = q[4]
		c.offset_left = q[5]
		c.offset_top = q[6]
		c.offset_right = q[7]
		c.offset_bottom = q[8]
		c.mouse_default_cursor_shape = q[9]
		c.gui_input.connect(func(ev: InputEvent) -> void:
			if ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT and not maxed:
				if ev.pressed:
					to_front.emit(id)
					_grab(str(q[0]))
				else:
					_drop())
		rim.add_child(c)
	_rim = rim

func _grab(what: String) -> void:
	_drag = what
	_from = get_global_mouse_position()
	_r0 = Rect2(position, size)

func _drop() -> void:
	if _drag == "":
		return
	var was := _drag
	_drag = ""
	if was == "move" and not maxed and mx != null and get_global_mouse_position().y <= (get_parent() as Control).global_position.y + 2.0:
		toggle_max()                      # pulled against the upper edge
		return
	if was != "move":
		laid.emit(id)

func _process(_d: float) -> void:
	if _drag == "":
		return
	if not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		_drop()
		return
	var d := get_global_mouse_position() - _from
	if _drag == "move":
		if maxed:
			if d.length() < 8.0:
				return
			# a maximised window comes loose under the mouse
			maxed = false
			look()
			var k: float = clampf((_from.x - global_position.x) / maxf(1.0, size.x), 0.1, 0.9)
			var lp := _from - (get_parent() as Control).global_position
			_r0 = Rect2(Vector2(lp.x - rest.size.x * k, 0), rest.size)
			laid.emit(id)
		put(Rect2(_r0.position + d, _r0.size))
		return
	var r := _r0
	if _drag.contains("r"):
		r.size.x = maxf(small.x, _r0.size.x + d.x)
	if _drag.contains("l"):
		r.size.x = maxf(small.x, _r0.size.x - d.x)
		r.position.x = _r0.end.x - r.size.x
	if _drag.contains("b"):
		r.size.y = maxf(small.y, _r0.size.y + d.y)
	position = r.position
	size = r.size.min(area())
