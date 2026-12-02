class_name Kit
extends RefCounted
## Base components for the in-game "apps". They only pick Theme variants (see UITheme) —
## no colours or font sizes here. Later steps (taskbar, windows, phone shell) are built from these.

static func label(text: String, variant := "", align := HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var l := Label.new()
	l.text = text
	if variant != "":
		l.theme_type_variation = variant
	l.horizontal_alignment = align
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l

## variant: "" (secondary) | "ButtonPrimary" | "ButtonDanger" | "ButtonText"
## A danger button never fires directly: it asks for a second click within 2.5 s ("确认?" state).
static func button(text: String, variant := "", cb: Callable = Callable()) -> Button:
	var b := Button.new()
	b.text = text
	if variant != "":
		b.theme_type_variation = variant
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	if cb.is_valid():
		if variant == "ButtonDanger":
			b.set_meta("armed", false)
			b.pressed.connect(func() -> void: _danger_press(b, text, cb))
		else:
			b.pressed.connect(cb)
	return b

static func _danger_press(b: Button, text: String, cb: Callable) -> void:
	if b.get_meta("armed", false):
		b.set_meta("armed", false)
		b.text = text
		cb.call()
		return
	b.set_meta("armed", true)
	b.text = "再点一次确认"
	var loop := Engine.get_main_loop() as SceneTree
	if loop == null:
		return
	loop.create_timer(2.5).timeout.connect(func() -> void:
		if is_instance_valid(b):
			b.set_meta("armed", false)
			b.text = text)

## variant: "" (level 1) | "PanelL2" | "PanelFloat" | "PanelBar"
static func panel(variant := "") -> PanelContainer:
	var p := PanelContainer.new()
	if variant != "":
		p.theme_type_variation = variant
	return p

## kind: ok | bad | warn | info — mood, status, role and score tags
static func chip(text: String, kind := "info") -> PanelContainer:
	var p := PanelContainer.new()
	p.theme_type_variation = "Chip" + kind.capitalize()
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var l := label(text, "LabelHint", HORIZONTAL_ALIGNMENT_CENTER)
	l.add_theme_color_override("font_color", {"ok": Tok.WIN, "bad": Tok.LOSE, "warn": Tok.WARN}.get(kind, Tok.CYAN))
	p.add_child(l)
	return p

## attribute / fatigue bar. kind: "" (cyan; callers pass high=true for values above 15) | warn | danger | fatigue
static func bar(value: float, max_value := 20.0, kind := "") -> ProgressBar:
	var b := ProgressBar.new()
	b.min_value = 0.0
	b.max_value = max_value
	b.value = value
	b.show_percentage = false
	b.custom_minimum_size = Vector2(0, Tok.SP_8)
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if kind != "":
		b.theme_type_variation = "Bar" + kind.capitalize()
	return b

## rule explanations go into tooltips, not onto the screen
static func tip(c: Control, text: String) -> Control:
	c.tooltip_text = text
	if c.mouse_filter == Control.MOUSE_FILTER_IGNORE:
		c.mouse_filter = Control.MOUSE_FILTER_PASS
	return c

static func spacer(h := Tok.SP_8) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(0, h)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c
