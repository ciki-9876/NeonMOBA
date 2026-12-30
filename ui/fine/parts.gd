extends RefCounted
## The pieces the pages of the new look are made of (ui/fine). No frames: size, light and distance do the ordering.
const M := preload("res://ui/fine/motion.gd")
const GLASS := preload("res://ui/fine/glass.gdshader")
const Skins := preload("res://ui/kit/skins.gd")
# colours of the scheme in use (ui/kit/skins.gd)
static var FLAME: Color:                 # the accent: brush strokes, the big button; ON = words on it
	get: return s("accent")
static var ON: Color:
	get: return s("on")
static var PALE: Color:                  # words on the stage: strong, quiet, faint, highlighted
	get: return s("pale")
static var SOFT: Color:
	get: return s("soft")
static var DIM: Color:
	get: return s("dim")
static var SUN: Color:
	get: return s("sun")
static var TXT: Color:                   # words on a pane: strong, quiet, faint, highlighted
	get: return s("txt")
static var SUB: Color:
	get: return s("sub")
static var MUT: Color:
	get: return s("mut")
static var KEY: Color:
	get: return s("key")
static func skin() -> Dictionary:
	return Skins.f if not Skins.f.is_empty() else Skins.get_skin("night")
static func s(k: String) -> Color:
	return skin()[k]
## the four corners of a club's band at the top of a match page: deep on the dark page, a pale wash of its colour on the light one
static func band(col: Color) -> PackedColorArray:
	if bool(skin()["light"]):
		return PackedColorArray([col.lerp(Color.WHITE, 0.52), Color(col.lerp(Color.WHITE, 0.84), 0.97), Color(col.lerp(Color.WHITE, 0.90), 0.97), col.lerp(Color.WHITE, 0.64)])
	return PackedColorArray([col.darkened(0.58), Color(col.darkened(0.88), 0.95), Color(col.darkened(0.93), 0.95), col.darkened(0.78)])

static var _lean: FontVariation
static var _heavy: FontVariation

class Paint extends Control:
	var fn: Callable
	var t := 0.0
	var live := false
	func _init(f: Callable = Callable(), anim := false) -> void:
		fn = f
		live = anim
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _process(d: float) -> void:
		if live:
			t += d
			queue_redraw()
	func _draw() -> void:
		if fn.is_valid():
			fn.call(self)

## the big face: heavy, leaning forward a little
static func lean() -> Font:
	if _lean == null:
		_lean = FontVariation.new()
		_lean.base_font = Tok.pixel
		_lean.variation_transform = Transform2D(Vector2(1, 0.0), Vector2(0.16, 1), Vector2.ZERO)
	return _lean

static func text(parent: Node, words: String, size: int, col := PALE, pos := Vector2.ZERO, w := 0.0, align := HORIZONTAL_ALIGNMENT_LEFT, big := false) -> Label:
	var l := Label.new()
	l.text = words
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	if big:
		l.add_theme_font_override("font", lean())
		if col.get_luminance() > 0.45:           # dark words on a light stage throw no shadow
			l.add_theme_color_override("font_shadow_color", Color(s("shade").darkened(0.3), 0.50))
		l.add_theme_constant_override("shadow_offset_x", 0)
		l.add_theme_constant_override("shadow_offset_y", maxi(2, size / 18))
	elif size >= 22 and Tok.pixel != null:
		l.add_theme_font_override("font", Tok.pixel)
	l.horizontal_alignment = align
	l.position = pos
	if w > 0.0:
		l.size = Vector2(w, size * 1.4)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(l)
	return l

static func glass(parent: Node, r: Rect2, tint := s("glass"), radius := 24.0, lean_px := 0.0, accent := FLAME) -> ColorRect:
	var g := ColorRect.new()
	var m := ShaderMaterial.new()
	m.shader = GLASS
	m.set_shader_parameter("tint", tint)
	m.set_shader_parameter("edge", s("edge"))
	m.set_shader_parameter("accent", accent)
	m.set_shader_parameter("seed", fposmod(r.position.x * 0.0013 + r.size.x * 0.0007, 1.0))
	m.set_shader_parameter("radius", radius)
	m.set_shader_parameter("lean", lean_px)
	g.material = m
	g.position = r.position
	g.size = r.size
	m.set_shader_parameter("size", r.size)
	g.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(g)
	return g

static func pic(parent: Node, path: String, r: Rect2, col := Color.WHITE, cover := false) -> TextureRect:
	var t := TextureRect.new()
	t.texture = load(path)
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED if cover else TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	t.position = r.position
	t.size = r.size
	t.modulate = col
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(t)
	return t

static func brush(parent: Node, r: Rect2, col := FLAME, name := "under") -> TextureRect:
	var t := pic(parent, "res://art/ui/fine_%s.png" % name, r, col)
	t.stretch_mode = TextureRect.STRETCH_SCALE
	return t

static func role(parent: Node, pos: Vector2, r: float, role_id: String, back := true) -> Control:
	var col := Tok.role_color(role_id)
	var p := Paint.new(func(c: Control) -> void:
		if back:
			c.draw_circle(Vector2(r, r), r, col)
			Art.draw_role(c, Vector2(r, r), r * 0.52, role_id, Color("1c1440") if col.get_luminance() > 0.4 else Color.WHITE)
		else:
			Art.draw_role(c, Vector2(r, r), r * 0.8, role_id, col))
	p.position = pos
	p.size = Vector2(r, r) * 2
	parent.add_child(p)
	return p

## the one button that matters on a page
static func cta(parent: Node, words: String, r: Rect2, cb: Callable, col := FLAME, on := ON) -> Button:
	var b := Button.new()
	b.text = words
	b.position = r.position
	b.size = r.size
	b.focus_mode = Control.FOCUS_ALL
	b.add_theme_font_override("font", lean())
	b.add_theme_font_size_override("font_size", 24)
	for st in ["normal", "hover", "pressed", "focus", "disabled"]:
		var sb := StyleBoxFlat.new()
		sb.bg_color = col if st != "hover" else col.lightened(0.14)
		if st == "pressed":
			sb.bg_color = col.darkened(0.12)
		if st == "focus":
			sb.bg_color = Color(0, 0, 0, 0)
			sb.border_color = Color(PALE, 0.8)
			sb.set_border_width_all(2)
		sb.set_corner_radius_all(int(r.size.y * 0.5))
		sb.shadow_color = Color(col.darkened(0.55), 0.55)
		sb.shadow_size = 0 if st in ["focus", "pressed"] else 7
		sb.shadow_offset = Vector2(0, 4)
		sb.anti_aliasing = true
		b.add_theme_stylebox_override(st, sb)
	for k in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(k, on)
	b.pressed.connect(cb)
	b.set_meta("cta", true)                 # the sheen and the thump (feel.gd)
	parent.add_child(b)
	M.press(b)
	return b

## a quiet button: words on a dark pill
static func pill(parent: Node, words: String, r: Rect2, cb: Callable, on := false, fg := TXT) -> Button:
	var b := Button.new()
	b.text = words
	b.position = r.position
	b.size = r.size
	b.add_theme_font_size_override("font_size", 14)
	for st in ["normal", "hover", "pressed", "focus", "disabled"]:
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(FLAME, 0.95) if on else Color(fg, 0.10 if st == "normal" else 0.20 if st == "hover" else 0.06)
		if st == "focus":
			sb.bg_color = Color(0, 0, 0, 0)
		sb.set_corner_radius_all(int(r.size.y * 0.5))
		sb.anti_aliasing = true
		b.add_theme_stylebox_override(st, sb)
	for k in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(k, ON if on else fg)
	b.pressed.connect(cb)
	parent.add_child(b)
	M.press(b)
	return b

## a slim gauge without a frame; it fills when it appears
static func gauge(parent: Node, r: Rect2, v: float, col: Color, delay := 0.0) -> Paint:
	var st := {"k": 0.0}
	var p := Paint.new(func(c: Control) -> void:
		var h: float = c.size.y
		c.draw_style_box(_round(Color("CDD0D8") if TXT.get_luminance() < 0.5 else Color(TXT, 0.14), int(h * 0.5)), Rect2(Vector2.ZERO, c.size))
		var w: float = c.size.x * v * float(st["k"])
		if w > h * 0.6:
			c.draw_style_box(_round(col, int(h * 0.5)), Rect2(0, 0, maxf(w, h), h)))
	p.position = r.position
	p.size = r.size
	parent.add_child(p)
	var set_k := func(x: float) -> void:
		st["k"] = x
		p.queue_redraw()
	if M.ok():
		p.create_tween().tween_method(set_k, 0.0, 1.0, 0.6).set_delay(delay).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	else:
		st["k"] = 1.0
	return p

static var _rb := {}
static func _round(c: Color, r: int) -> StyleBoxFlat:
	var k := "%s%d" % [c.to_html(), r]
	if not _rb.has(k):
		var sb := StyleBoxFlat.new()
		sb.bg_color = c
		sb.set_corner_radius_all(r)
		sb.anti_aliasing = true
		_rb[k] = sb
	return _rb[k]
