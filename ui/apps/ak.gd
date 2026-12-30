extends RefCounted
## 软件零件（电脑和手机里的软件共用）：分栏、侧边导航、搜索框、表格、标签、数据块。
## 排版规矩：字号只用 12 / 14 / 16 / 20 / 24 / 36；间距只用 4 的倍数；表格每列定宽、超长省略；一行只放一种信息，数字右对齐；
## 黄色只给「现在能做的事」，软件自己的颜色（acc）只用在选中和小标记上。所有底板都带 "bare"：不叠机甲边框（ui/fine/dress.gd）。
const Kit = preload("res://ui/kit/kit.gd")
const Pages = preload("res://ui/pages.gd")
const GL := "res://art/ui/gl_%s.svg"
const L := HORIZONTAL_ALIGNMENT_LEFT
const C := HORIZONTAL_ALIGNMENT_CENTER
const R := HORIZONTAL_ALIGNMENT_RIGHT
const WHITE := Color("F8F7F1")          # words on a plate that is dark or strong in both modes
const RED := Color("D8404C")
const DARK := Color("08090B")           # the body of the phone

# ------------------------------------------------------------ boxes
## a colour laid over the page. The root blends in linear light (HDR 2D), where a little white over black is already a lot of grey and a
## little black over white is hardly seen: the strength asked for is what the eye should see, in both modes
static func a(c: Color, k: float) -> Color:
	if k <= 0.0 or k >= 0.97:
		return Tok.a(c, k)
	var x := _y(c)
	var y := _y(Tok.BG1)
	if absf(x - y) < 0.08:
		return Tok.a(c, k)
	if y > 0.5 and c.is_equal_approx(Tok.T1):
		k *= 0.68                          # grey on white weighs more than grey on black
	var to: float = lerpf(y, x, k)
	return Tok.a(c, clampf((pow(to, 2.2) - pow(y, 2.2)) / (pow(x, 2.2) - pow(y, 2.2)), 0.0, 1.0))

static func _y(c: Color) -> float:
	return 0.30 * c.r + 0.59 * c.g + 0.11 * c.b

## a colour as words: a touch lighter on the dark page, darker on the pale one
static func ink(c: Color, k := 0.25) -> Color:
	if Tok.BG1.get_luminance() < 0.5:
		return c.lightened(k)
	var o := c.darkened(0.12)
	for _i in 12:                          # as dark as it takes to read well on a tinted pale plate
		if contrast(o, Color("E4E6EC")) >= 4.6:
			break
		o = o.darkened(0.09)
	return o

## the colour of an app, dark enough in the light mode to stand out from the page and from the track of a bar (3 : 1)
static func tint(c: Color) -> Color:
	if not day():
		return c
	var o := c
	for _i in 16:
		if contrast(o, Color("D3D6DD")) >= 3.1:
			break
		o = Color.from_hsv(o.h, minf(1.0, o.s + 0.04), o.v * 0.93)
	return o

static func day() -> bool:
	return Tok.BG1.get_luminance() > 0.5

## WCAG contrast of two solid colours
static func contrast(x: Color, y: Color) -> float:
	var l := func(c: Color) -> float:
		var q := c.srgb_to_linear()
		return 0.2126 * q.r + 0.7152 * q.g + 0.0722 * q.b
	var a1: float = l.call(x)
	var b1: float = l.call(y)
	return (maxf(a1, b1) + 0.05) / (minf(a1, b1) + 0.05)

static func shade(k: float) -> Color:
	return Color(0.02, 0.02, 0.04, k if Tok.BG1.get_luminance() < 0.5 else k * 0.42)

static func sb(bg: Color, r := 0, pad := 0, border = null, bw := 1) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.set_corner_radius_all(r)
	s.corner_detail = 8
	s.set_content_margin_all(pad)
	if border != null:
		s.border_color = border
		s.set_border_width_all(bw)
	return s

static func pad(s: StyleBoxFlat, l: int, t: int, r: int, b: int) -> StyleBoxFlat:
	s.content_margin_left = l
	s.content_margin_top = t
	s.content_margin_right = r
	s.content_margin_bottom = b
	return s

## a bare box with a VBox (or HBox) inside; returns the inner container. w = fixed width, 0 = takes the rest
static func pane(parent: Node, style: StyleBoxFlat, w := 0.0, sep := 8, row := false) -> BoxContainer:
	var p := PanelContainer.new()
	p.set_meta("bare", true)
	p.add_theme_stylebox_override("panel", style)
	p.mouse_filter = Control.MOUSE_FILTER_PASS
	if w > 0.0:
		p.custom_minimum_size.x = w
	else:
		p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(p)
	var v: BoxContainer = HBoxContainer.new() if row else VBoxContainer.new()
	v.add_theme_constant_override("separation", sep)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(v)
	return v

static func box_of(inner: Node) -> PanelContainer:
	return inner.get_parent() as PanelContainer

## a side column, darker than the page, with a hair line on its inner edge
static func side(parent: Node, w: float, right := false, pd := 12) -> VBoxContainer:
	var s := sb(a(Tok.BG0, 0.62), 0, pd, a(Tok.T1, 0.07), 0)
	if right:
		s.border_width_left = 1
	else:
		s.border_width_right = 1
	var v := pane(parent, s, w, 4) as VBoxContainer
	box_of(v).size_flags_vertical = Control.SIZE_EXPAND_FILL
	return v

## a strip over or under a page
static func strip(parent: Node, h: float, under := true, px := 16, alpha := 0.40) -> HBoxContainer:
	var s := pad(sb(a(Tok.BG0, alpha), 0, 0, a(Tok.T1, 0.07), 0), px, 0, px, 0)
	if under:
		s.border_width_bottom = 1
	else:
		s.border_width_top = 1
	var v := pane(parent, s, 0.0, 12, true) as HBoxContainer
	box_of(v).custom_minimum_size.y = h
	return v

static func card(parent: Node, pd := 12, sep := 8, on = null) -> VBoxContainer:
	return pane(parent, sb(a(Tok.T1, 0.045), 10, pd, a(Tok.T1, 0.09) if on == null else on, 1 if on == null else 2), 0.0, sep) as VBoxContainer

static func hb(parent: Node, sep := 8) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", sep)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(h)
	return h

static func vb(parent: Node, sep := 4) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", sep)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(v)
	return v

static func grow(c: Control, k := 1.0) -> Control:
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	c.size_flags_stretch_ratio = k
	return c

static func tall(c: Control) -> Control:
	c.size_flags_vertical = Control.SIZE_EXPAND_FILL
	return c

static func mid(c: Control) -> Control:
	c.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return c

static func gap(parent: Node, h := 8.0) -> void:
	parent.add_child(Kit.spacer(int(h)))

static func push(parent: Node) -> void:
	var c := Control.new()
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if parent is HBoxContainer:
		c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	else:
		c.size_flags_vertical = Control.SIZE_EXPAND_FILL
	parent.add_child(c)

static func hair(parent: Node, alpha := 0.08) -> void:
	var r := ColorRect.new()
	r.color = a(Tok.T1, alpha)
	r.custom_minimum_size = Vector2(0, 1) if not (parent is HBoxContainer) else Vector2(1, 0)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(r)

## a scrolling column. key: the place is kept when the page is built again (ui/league_ui.gd)
static func scroll(parent: Node, key: String, sep := 8, px := 16, py := 12) -> VBoxContainer:
	var s := ScrollContainer.new()
	s.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	s.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_RESERVE      # a page keeps its right edge whether it scrolls or not
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.size_flags_vertical = Control.SIZE_EXPAND_FILL
	s.set_meta("keep", key)
	parent.add_child(s)
	var m := MarginContainer.new()
	m.mouse_filter = Control.MOUSE_FILTER_PASS
	m.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	m.add_theme_constant_override("margin_left", px)
	_rim(s, m, px, 2)
	s.resized.connect(func() -> void: _at_rim.call_deferred(s, m, px))
	m.add_theme_constant_override("margin_top", py)
	m.add_theme_constant_override("margin_bottom", py)
	s.add_child(m)
	return vb(m, sep)

## the bar stands off beyond the edge of the column, the page gets the same air on the right as on the left
static func _rim(s: ScrollContainer, m: MarginContainer, px: int, off: int) -> void:
	var e := StyleBoxEmpty.new()
	e.content_margin_right = off
	e.content_margin_top = 0 if off < 8 else 6
	e.content_margin_bottom = 0 if off < 8 else 6
	s.add_theme_stylebox_override("panel", e)
	m.add_theme_constant_override("margin_right", maxi(6 if px > 8 else 0, px - off - int(s.get_v_scroll_bar().get_combined_minimum_size().x)))
	s.set_meta("off", off)

## a column along the right side of a window: its bar must not lie on the frame
static func _at_rim(s: ScrollContainer, m: MarginContainer, px: int) -> void:
	if not is_instance_valid(s) or not s.is_inside_tree():
		return
	var n: Node = s
	var x: float = s.size.x                 # added up by hand: a window that is just opening is drawn a little smaller
	while n != null and not n.has_meta("window"):
		if n is Control:
			x += (n as Control).position.x
		n = n.get_parent()
	if n == null:
		return
	var off: int = 10 if (n as Control).size.x - x < 4.0 else 2
	if off != int(s.get_meta("off")):
		_rim(s, m, px, off)

static func scroll_of(inner: Node) -> ScrollContainer:
	return inner.get_parent().get_parent() as ScrollContainer

# ------------------------------------------------------------ words
## one line that never pushes its neighbours: too long = "…" (the whole text in the tooltip)
static func t(parent: Node, text: String, size := 14, col = null, al := L, w := 0.0, ex := false) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", Tok.T1 if col == null else col)
	if size >= Tok.PX_24 and Tok.pixel != null:
		l.add_theme_font_override("font", Tok.pixel)
	l.horizontal_alignment = al
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if w > 0.0:
		l.custom_minimum_size.x = w
	if ex:
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if w > 0.0 or ex:
		l.clip_text = true
		l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	parent.add_child(l)
	return l

static func b(parent: Node, text: String, size := 14, col = null, al := L, w := 0.0, ex := false) -> Label:
	var l := t(parent, text, size, col, al, w, ex)
	if Tok.pixel != null:
		l.add_theme_font_override("font", Tok.pixel)
	return l

## names and terms a line must not break in the middle (names of clubs come from ui/league_ui.gd)
static var whole := {}
static func keep(text: String) -> String:
	for w in whole:
		if text.contains(w):
			text = text.replace(w, whole[w])
	return text

static func keep_words(list: Array) -> void:
	whole = {}
	for w in ["疲劳", "心情", "状态", "能力", "关系", "训练"] + list:
		if str(w).length() > 1:
			whole[str(w)] = "\u2060".join(PackedStringArray(Array(str(w).split(""))))

## words that wrap. It takes the width it is given
static func para(parent: Node, text: String, size := 14, col = null) -> Label:
	var l := t(parent, keep(text), size, Tok.T2 if col == null else col)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	l.add_theme_constant_override("line_spacing", 4)
	return l

static func gl(parent: Node, nm: String, px := 16, col = null) -> TextureRect:
	var i := TextureRect.new()
	i.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	i.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	i.texture = load(GL % nm)
	i.set_meta("gl", true)
	i.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	i.custom_minimum_size = Vector2(px, px)
	i.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	i.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	i.modulate = Tok.T2 if col == null else col
	i.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if parent != null:
		parent.add_child(i)
	return i

## the title of a part of a page, with something small on the right
static func sect(parent: Node, title: String, note := "", acc = null) -> HBoxContainer:
	var h := hb(parent, 8)
	h.custom_minimum_size.y = 24
	if acc != null:
		var r := ColorRect.new()
		r.color = acc
		r.custom_minimum_size = Vector2(3, 14)
		r.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		r.mouse_filter = Control.MOUSE_FILTER_IGNORE
		h.add_child(r)
	b(h, title, 16)
	push(h)
	if note != "":
		t(h, note, 12, Tok.T3)
	return h

static func tag(parent: Node, text: String, col: Color, tip := "", solid := false) -> PanelContainer:
	var p := PanelContainer.new()
	p.set_meta("bare", true)
	p.add_theme_stylebox_override("panel", pad(sb((ink(col) if day() else col) if solid else a(col, 0.16), 5), 6, 1, 6, 1))
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	p.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	p.mouse_filter = Control.MOUSE_FILTER_PASS if tip != "" else Control.MOUSE_FILTER_IGNORE
	p.tooltip_text = tip
	parent.add_child(p)
	t(p, text, 12, (WHITE if day() else DARK) if solid else ink(col), C)
	return p

static func role(parent: Node, r: String) -> PanelContainer:
	return tag(parent, Pages.role_name(r), Tok.role_color(r))

## a number with its name under it
static func stat(parent: Node, value: String, name: String, col = null, size := 24, ex := true) -> VBoxContainer:
	var v := vb(parent, 0)
	if not ex:
		v.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	b(v, value, size, col)
	t(v, name, 12, Tok.T3)
	return v

## name on the left, value on the right
static func kv(parent: Node, k: String, v: String, col = null, kw := 0.0) -> HBoxContainer:
	var h := hb(parent, 8)
	h.custom_minimum_size.y = 24
	if kw > 0.0:
		t(h, k, 12, Tok.T3, L, kw)
		t(h, v, 14, col, L, 0.0, true)
	else:
		t(h, k, 12, Tok.T3)
		t(h, v, 14, col, R, 0.0, true)
	return h

static func meter(parent: Node, k: float, col: Color, h := 6.0, w := 0.0) -> ProgressBar:
	var m := ProgressBar.new()
	m.show_percentage = false
	m.max_value = 1.0
	m.step = 0.001
	m.value = clampf(k, 0.0, 1.0)
	m.custom_minimum_size = Vector2(w, h)
	m.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	m.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if w <= 0.0:
		m.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	m.add_theme_stylebox_override("background", sb(a(Tok.T1, 0.24 if day() else 0.12), int(h / 2)))
	m.add_theme_stylebox_override("fill", sb(col, int(h / 2)))
	parent.add_child(m)
	return m

static func empty(parent: Node, glyph: String, text: String, sub := "") -> VBoxContainer:
	var v := vb(parent, 8)
	v.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.custom_minimum_size.y = 120
	gl(v, glyph, 32, a(Tok.T1, 0.28))
	t(v, text, 14, Tok.T2, C)
	if sub != "":
		t(v, sub, 12, Tok.T3, C)
	return v

# ------------------------------------------------------------ pictures
static func pic(parent: Node, path: String, w: float, h: float, r := 6.0, cover := true) -> TextureRect:
	var i := Pages.pic(path, int(w), int(h))
	i.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED if cover else TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	if r > 0.0 and cover and absf(w - h) < 1.0:
		Art.round_off(i, r / w)
	parent.add_child(i)
	return i

## round corners for a picture of any shape: [left top, right top, right bottom, left bottom] in pixels
static func rounded(i: Control, r: Vector4) -> void:
	var m := ShaderMaterial.new()
	m.shader = preload("res://ui/kit/round_rect.gdshader")
	m.set_shader_parameter("r", r)
	i.material = m
	i.resized.connect(func() -> void: m.set_shader_parameter("size", i.size))
	m.set_shader_parameter("size", i.size)

## a face in a soft tile; col = the colour behind it
static func face(parent: Node, p: Dictionary, px: int, col = null, round := false) -> PanelContainer:
	var f := PanelContainer.new()
	f.set_meta("bare", true)
	var bg: Color = Tok.role_color(str(p.get("role", ""))) if col == null else col
	var r := px / 2 if round else int(px * 0.22)
	f.add_theme_stylebox_override("panel", sb(a(bg, 0.26), r))
	f.custom_minimum_size = Vector2(px, px)
	f.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	f.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	f.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var i := Pages.pic(Pages.face_path(p, str(p.get("id", ""))), px)
	Art.round_off(i, float(r) / px)
	f.add_child(i)
	parent.add_child(f)
	return f

## the badge of a club: two letters on its colour
static func crest(parent: Node, team: Dictionary, px := 28) -> PanelContainer:
	var col: Color = team["col"] if team.get("col") is Color else Tok.T3
	if col.h > 0.02 and col.h < 0.115:          # no orange in the interface: such a club gets its red
		col.h = 0.975
	col = Color.from_hsv(col.h, clampf(col.s, 0.25, 0.72), clampf(col.v, 0.50, 0.86))
	var f := PanelContainer.new()
	f.set_meta("bare", true)
	var s := sb(col.darkened(0.42), int(px * 0.26), 0, col, 2 if px >= 40 else 1)
	f.add_theme_stylebox_override("panel", s)
	f.custom_minimum_size = Vector2(px, px)
	f.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	f.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	f.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(f)
	var nm := str(team.get("name", "?"))
	b(f, nm.substr(1, 1) if nm.length() > 1 and nm.left(1) in ["星", "赤"] else nm.left(1), 36 if px >= 70 else (24 if px >= 48 else (20 if px >= 40 else (14 if px >= 26 else 12))), WHITE, C)
	return f

# ------------------------------------------------------------ things to press
static func btn(parent: Node, text: String, cb: Callable, kind := "", w := 0.0, h := 32.0, glyph := "") -> Button:
	var x := Button.new()
	x.text = text
	x.focus_mode = Control.FOCUS_NONE
	x.custom_minimum_size = Vector2(w, h)
	x.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	x.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	x.add_theme_font_size_override("font_size", 14)
	dress(x, kind)
	if glyph != "":
		x.icon = load(GL % glyph)
		x.add_theme_constant_override("icon_max_width", 16)
		x.add_theme_constant_override("h_separation", 8)
		if text != "":
			x.resized.connect(centre.bind(x))
			centre(x)
	if cb.is_valid():
		x.pressed.connect(cb)
	parent.add_child(x)
	return x

## a glyph and its words stand together in the middle of the button, however wide it is
static func centre(x: Button) -> void:
	if x.icon == null or x.text == "":
		return
	x.alignment = L                        # the left margin does the centring: icon and words cannot part
	var f := x.get_theme_font("font")
	if f == null:
		return
	var need: float = 16.0 + 8.0 + f.get_string_size(x.text, HORIZONTAL_ALIGNMENT_LEFT, -1, x.get_theme_font_size("font_size")).x
	var m := maxf(10.0, floorf((x.size.x - need) * 0.5) - 1.0)
	for k in ["normal", "hover", "pressed", "disabled"]:
		var q := x.get_theme_stylebox(k) as StyleBoxFlat
		if q != null and absf(q.content_margin_left - m) > 0.5:
			q.content_margin_left = m
			q.content_margin_right = minf(m, 10.0)

## kinds: "line" = a red outline: something that cannot be undone; "" soft, "go" the yellow one, "bad" red, "text" no body, "on" chosen (pass the accent in acc)
static func dress(x: Button, kind := "", acc = null) -> void:
	var q: Array = {"": [a(Tok.T1, 0.09), a(Tok.T1, 0.16), Tok.T1], "go": [Tok.ACC, Tok.ACC.lightened(0.25), Tok.ON], "bad": [a(Tok.LOSE, 0.16), a(Tok.LOSE, 0.30), ink(Tok.LOSE, 0.2)],
		"solid": [Tok.BG2, Tok.BG2.lerp(Tok.T1, 0.12), Tok.T1], "text": [a(Tok.T1, 0.0), a(Tok.T1, 0.09), Tok.T2], "line": [a(Tok.LOSE, 0.0), a(Tok.LOSE, 0.16), ink(Tok.LOSE, 0.15)], "on": [a(Tok.T1 if acc == null else acc, 0.20), a(Tok.T1 if acc == null else acc, 0.28), Tok.T1]}[kind]
	x.set_meta("bare", true)
	x.set_meta("kind", kind)
	x.add_theme_stylebox_override("normal", pad(sb(q[0], 7), 12, 4, 12, 4))
	x.add_theme_stylebox_override("hover", pad(sb(q[1], 7), 12, 4, 12, 4))
	x.add_theme_stylebox_override("pressed", pad(sb((q[1] as Color).darkened(0.2), 7), 12, 5, 12, 3))
	x.add_theme_stylebox_override("disabled", pad(sb(a(Tok.T1, 0.04 if kind != "text" else 0.0), 7), 12, 4, 12, 4))
	if kind == "line":
		for k in ["normal", "hover", "pressed"]:
			var ls := x.get_theme_stylebox(k) as StyleBoxFlat
			ls.set_border_width_all(1)
			ls.border_color = a(Tok.LOSE, 0.75)
	if x.icon != null and x.text != "":
		centre(x)
	x.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	for k in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "icon_normal_color", "icon_hover_color", "icon_pressed_color"]:
		x.add_theme_color_override(k, q[2])
	x.add_theme_color_override("font_disabled_color", a(Tok.T1, 0.86 if day() else 0.46))
	x.add_theme_color_override("icon_disabled_color", a(Tok.T1, 0.86 if day() else 0.46))
	if kind == "go" and Tok.pixel != null:
		x.add_theme_font_override("font", Tok.pixel)

## a square button that is only a glyph
static func ibtn(parent: Node, glyph: String, tip: String, cb: Callable, px := 32, on := false, acc = null) -> Button:
	var x := btn(parent, "", cb, "on" if on else "text", px, px)
	if on:
		dress(x, "on", acc)
	for k in ["normal", "hover", "pressed", "disabled"]:
		(x.get_theme_stylebox(k) as StyleBoxFlat).set_content_margin_all(0)
	x.tooltip_text = tip
	x.icon = load(GL % glyph)
	x.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	x.add_theme_constant_override("icon_max_width", int(px * 0.56))
	return x

## a line of a side menu
static func nav(parent: Node, glyph: String, text: String, on: bool, cb: Callable, acc: Color, n := 0, h := 36.0) -> Button:
	var x := btn(parent, "", cb, "on" if on else "text", 0, h)
	if on:
		dress(x, "on", acc)
	x.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var row := HBoxContainer.new()
	row.set_anchors_preset(Control.PRESET_FULL_RECT)
	row.offset_left = 10
	row.offset_right = -10
	row.add_theme_constant_override("separation", 10)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	x.add_child(row)
	if glyph != "":
		gl(row, glyph, 18, ink(acc, 0.2) if on else Tok.T3)
	t(row, text, 14, Tok.T1 if on else Tok.T2, L, 0.0, true)
	if n > 0:
		count(row, n)
	return x

static func count(parent: Node, n: int) -> void:
	var p := PanelContainer.new()
	p.set_meta("bare", true)
	p.add_theme_stylebox_override("panel", pad(sb(Color("D8404C"), 9), 5, 0, 5, 1))
	p.custom_minimum_size = Vector2(18, 18)
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(p)
	t(p, str(mini(n, 99)), 12, WHITE, C)

## tabs in a row: [[id, name]...]
static func tabs(parent: Node, list: Array, cur: String, cb: Callable, acc: Color, h := 40.0) -> HBoxContainer:
	var row := hb(parent, 4)
	for q in list:
		var on: bool = str(q[0]) == cur
		var x := btn(row, str(q[1]), cb.bind(str(q[0])), "text", 0, h)
		for k in ["normal", "hover", "pressed"]:
			var s: StyleBoxFlat = pad(sb(a(Tok.T1, 0.06 if k == "hover" and not on else 0.0), 0), 12, 4, 12, 4)
			if on:
				s.border_width_bottom = 3
				s.border_color = acc
			x.add_theme_stylebox_override(k, s)
		for k in ["font_color", "font_hover_color", "font_pressed_color"]:
			x.add_theme_color_override(k, Tok.T1 if on else Tok.T2)
	return row

## small round choices: [[id, name]...]
static func pills(parent: Node, list: Array, cur: String, cb: Callable, acc: Color, one_line := false, px := 12) -> Container:
	var f: Container = HBoxContainer.new() if one_line else HFlowContainer.new()
	f.add_theme_constant_override("separation", 6)
	f.add_theme_constant_override("h_separation", 6)
	f.add_theme_constant_override("v_separation", 6)
	f.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(f)
	for q in list:
		var on: bool = str(q[0]) == cur
		var x := btn(f, str(q[1]), cb.bind(str(q[0])), "", 0, 28)
		x.add_theme_stylebox_override("normal", pad(sb(a(acc, 0.30) if on else a(Tok.T1, 0.07), 14, 0, acc if on else a(Tok.T1, 0.0), 1), px, 3, px, 3))
		x.add_theme_stylebox_override("hover", pad(sb(a(acc, 0.36) if on else a(Tok.T1, 0.14), 14, 0, acc if on else a(Tok.T1, 0.0), 1), px, 3, px, 3))
		if not on:
			x.add_theme_color_override("font_color", Tok.T2)
	return f

static func drop(parent: Node, items: Array, cur: String, cb: Callable, w := 120.0, h := 32.0) -> OptionButton:
	var o := OptionButton.new()
	o.focus_mode = Control.FOCUS_NONE
	o.fit_to_longest_item = false
	o.clip_text = true
	o.custom_minimum_size = Vector2(w, h)
	o.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	o.add_theme_constant_override("modulate_arrow", 1)
	for fc in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		o.add_theme_color_override(fc, Tok.T1)
	var k := 0
	for q in items:
		o.add_item(str(q[1]))
		o.set_item_metadata(k, str(q[0]))
		if str(q[0]) == cur:
			o.select(k)
		k += 1
	o.item_selected.connect(func(i: int) -> void: cb.call(str(o.get_item_metadata(i))))
	parent.add_child(o)
	return o

## a search box. cb(text) on every letter: it should rebuild only the list, never the box itself
static func search(parent: Node, hint: String, val: String, cb: Callable, w := 0.0, h := 32.0) -> LineEdit:
	var e := LineEdit.new()
	e.text = val
	e.placeholder_text = hint
	e.clear_button_enabled = true
	e.add_theme_icon_override("clear", preload("res://art/ui/clear16.svg"))
	e.custom_minimum_size = Vector2(w, h)
	e.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if w <= 0.0:
		e.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	e.add_theme_font_size_override("font_size", 14)
	e.add_theme_stylebox_override("normal", pad(sb(a(Tok.T1, 0.07), 7), 32, 4, 8, 4))
	e.add_theme_stylebox_override("focus", pad(sb(a(Tok.T1, 0.10), 7, 0, a(Tok.T1, 0.45), 1), 32, 4, 8, 4))
	e.add_theme_color_override("font_placeholder_color", Tok.T3)
	e.add_theme_color_override("font_color", Tok.T1)
	var g := gl(e, "search", 16, Tok.T3)
	g.set_anchors_preset(Control.PRESET_CENTER_LEFT)
	g.offset_left = 9
	g.offset_right = 25
	g.offset_top = -8
	g.offset_bottom = 8
	if cb.is_valid():
		e.text_changed.connect(cb)
	parent.add_child(e)
	return e

static func click(c: Control, cb: Callable) -> Control:
	return Pages.click(c, cb)

# ------------------------------------------------------------ a clickable line and a table
## a flat box that lights up under the mouse; returns the HBox inside
static func line(parent: Node, cb: Callable = Callable(), h := 40.0, on := false, acc = null, px := 12, sep := 12) -> HBoxContainer:
	var n: StyleBoxFlat = pad(sb(a(Tok.T1 if acc == null else acc, 0.16 if on else 0.0), 6), px, 0, px, 0)
	var row := pane(parent, n, 0.0, sep, true) as HBoxContainer
	var p := box_of(row)
	p.custom_minimum_size.y = h
	if cb.is_valid():
		var o: StyleBoxFlat = n.duplicate()
		o.bg_color = a(Tok.T1 if acc == null or not on else acc, 0.22 if on else 0.07)
		click(p, cb)
		p.mouse_entered.connect(func() -> void: p.add_theme_stylebox_override("panel", o))
		p.mouse_exited.connect(func() -> void: p.add_theme_stylebox_override("panel", n))
	return row

## the last results as small marks, newest on the right
static func form(parent: Node, list: Array, n := 5) -> HBoxContainer:
	var h := hb(parent, 3)
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	for x in list.slice(maxi(0, list.size() - n)):
		var p := PanelContainer.new()
		p.set_meta("bare", true)
		p.add_theme_stylebox_override("panel", sb(a(Tok.WIN if x else Tok.LOSE, 0.22), 4))
		p.custom_minimum_size = Vector2(18, 18)
		p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		p.mouse_filter = Control.MOUSE_FILTER_IGNORE
		h.add_child(p)
		t(p, "胜" if x else "负", 12, ink(Tok.WIN if x else Tok.LOSE, 0.15), C)
	return h

static func money(n: int) -> String:
	var s := str(absi(n))
	var o := ""
	while s.length() > 3:
		o = "," + s.right(3) + o
		s = s.left(s.length() - 3)
	return ("-" if n < 0 else "") + s + o

static func clear(c: Node) -> void:
	for x in c.get_children():
		c.remove_child(x)
		x.queue_free()

## a pinned foot under a scrolling page
static func foot(parent: Node, px := 16, py := 12) -> VBoxContainer:
	var st := pad(sb(a(Tok.BG0, 0.50), 0, 0, a(Tok.T1, 0.07), 0), px, py, px, py)
	st.border_width_top = 1
	return pane(parent, st, 0.0, 8) as VBoxContainer

## one message: a face, a name (in groups) and a bubble as wide as its words, up to lim
static func bubble(parent: Node, tex: Texture2D, text: String, mine: bool, acc: Color, lim: float, who := "", icon: Callable = Callable()) -> void:
	var row := hb(parent, 10)
	var side := func() -> void:
		var hold := vb(row, 0)
		hold.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		if icon.is_valid():
			icon.call(hold)
			return
		var i := TextureRect.new()
		i.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		i.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		i.texture = tex
		i.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		i.custom_minimum_size = Vector2(36, 36)
		Art.round_off(i, 0.22)
		hold.add_child(i)
	if mine:
		push(row)
	else:
		side.call()
	var v := vb(row, 3)
	v.size_flags_horizontal = Control.SIZE_SHRINK_END if mine else Control.SIZE_SHRINK_BEGIN
	if who != "":
		t(v, who, 12, Tok.T3)
	var p := pane(v, pad(sb(a(acc, 0.34) if mine else Tok.BG2, 10), 12, 8, 12, 9), 0.0, 0)
	box_of(p).size_flags_horizontal = Control.SIZE_SHRINK_END if mine else Control.SIZE_SHRINK_BEGIN
	var l := t(p, text, 14)
	var f: Font = l.get_theme_font("font")
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = minf(ceilf(f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x) + 4.0 if f != null else 200.0, lim)
	l.add_theme_constant_override("line_spacing", 4)
	if mine:
		side.call()

## after the mode was switched: the buttons that stay (taskbar, phone) get their colours again
static func redress(n: Node) -> void:
	if n is Button and n.has_meta("kind"):
		var h: float = (n.get_theme_stylebox("normal") as StyleBoxFlat).content_margin_left
		dress(n, str(n.get_meta("kind")))
		if h <= 0.0:
			for k in ["normal", "hover", "pressed", "disabled"]:
				(n.get_theme_stylebox(k) as StyleBoxFlat).set_content_margin_all(0)
	for c in n.get_children():
		redress(c)

## a picture across the whole width. focus 0 = keep the top (that is where the words on our stage pictures are), 0.5 = the middle
static func banner(parent: Node, path: String, h: float, r := Vector4.ZERO, focus := 0.0, zoom := 1.0, side := 0.5) -> TextureRect:
	var i := TextureRect.new()
	i.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	i.stretch_mode = TextureRect.STRETCH_SCALE
	i.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	i.custom_minimum_size = Vector2(0, h)
	i.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	i.mouse_filter = Control.MOUSE_FILTER_PASS
	var at := AtlasTexture.new()
	at.atlas = load(path)
	i.texture = at
	var fit := func() -> void:
		if i.size.x < 2.0 or at.atlas == null:
			return
		var full: Vector2 = at.atlas.get_size()
		var k: float = minf(full.x / i.size.x, full.y / i.size.y) / zoom
		var part := i.size * k
		at.region = Rect2(Vector2((full.x - part.x) * side, (full.y - part.y) * focus), part)
	i.resized.connect(fit)
	if r != Vector4.ZERO:
		rounded(i, r)
	parent.add_child(i)
	return i

## a box that looks like the place where one types; here one picks a ready line instead
static func ghost_input(parent: Node, text: String) -> Label:
	var p := pane(parent, pad(sb(a(Tok.T1, 0.07), 8, 0, a(Tok.T1, 0.10), 1), 12, 0, 12, 0), 0.0, 8, true)
	box_of(p).custom_minimum_size.y = 36
	return t(p, text, 14, Tok.T3, L, 0.0, true)

## one line with the words that were searched for in colour
static func hit(parent: Node, text: String, q: String, size := 12, col = null, acc = null) -> RichTextLabel:
	var l := RichTextLabel.new()
	l.bbcode_enabled = false
	l.scroll_active = false
	l.autowrap_mode = TextServer.AUTOWRAP_OFF
	l.clip_contents = true
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.custom_minimum_size.y = size + 7
	l.add_theme_font_size_override("normal_font_size", size)
	l.add_theme_color_override("default_color", Tok.T1 if col == null else col)
	var fill := func() -> void:
		l.clear()
		var f := l.get_theme_font("normal_font")
		var w := func(x: String) -> float: return f.get_string_size(x, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x if f != null else 0.0
		var one: String = text
		var k := one.to_lower().find(q.to_lower())
		if k > 5 and w.call(one) > l.size.x:                  # the hit has to be in sight
			one = "…" + one.substr(k - 4)
			k = 5
		if l.size.x > 20.0 and w.call(one) > l.size.x:
			while one.length() > 2 and w.call(one + "…") > l.size.x:
				one = one.left(one.length() - 1)
			one += "…"
		if k < 0:
			l.add_text(one)
			return
		l.add_text(one.left(k))
		l.push_color(ink(Tok.CYAN if acc == null else acc, 0.15))
		l.add_text(one.substr(k, q.length()))
		l.pop()
		l.add_text(one.substr(k + q.length()))
	l.resized.connect(fill)
	parent.add_child(l)
	return l

## a round mark one can choose; smooth at this size, where a style box shows its corners
class Ring extends Control:
	var col := Color.WHITE
	var on := false
	func _init(c: Color, chosen: bool) -> void:
		col = c
		on = chosen
		custom_minimum_size = Vector2(14, 14)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _draw() -> void:
		var o := size * 0.5
		draw_arc(o, 5.5, 0.0, TAU, 40, col, 1.6, true)
		if on:
			draw_circle(o, 3.2, col, true, -1.0, true)

## a line round a solid panel: a solid colour. A see-through one is drawn twice where the corners are smoothed and shines there
static func rim(k := 0.16) -> Color:
	return Tok.BG1.lerp(Tok.T1, k)

## a hero on a small tile of its own: the pictures have uneven air round them, the tiles stand evenly
static func hero(parent: Node, path: String, px := 34) -> PanelContainer:
	var f := PanelContainer.new()
	f.set_meta("bare", true)
	f.add_theme_stylebox_override("panel", sb(a(Tok.T1, 0.08), 8, 2))
	f.custom_minimum_size = Vector2(px, px)
	f.mouse_filter = Control.MOUSE_FILTER_PASS
	parent.add_child(f)
	pic(f, path, px - 4, px - 4, 0, false)
	return f
