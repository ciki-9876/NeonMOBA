extends RefCounted
## How things move in the new look. One set of numbers for every page, so that they feel like one game:
##   in: 0.34 s, slides 26 px, one after the other (0.055 s apart), strong ease-out, a touch of overshoot for big words
##   numbers roll up in 0.6 s; a press sinks 0.08 s and springs back; nothing moves longer than 0.7 s
const IN := 0.34
const GAP := 0.055

static func ok() -> bool:
	return DisplayServer.get_name() != "headless"

static func slide(c: Control, i := 0, from := Vector2(0, 26), base := 0.0) -> void:
	if not ok():
		return
	var to := c.position
	c.modulate.a = 0.0
	c.position = to + from
	var tw := c.create_tween().set_parallel()
	var dl: float = base + GAP * i
	tw.tween_property(c, "modulate:a", 1.0, IN * 0.7).set_delay(dl)
	tw.tween_property(c, "position", to, IN).set_delay(dl).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)

static func pop(c: Control, i := 0, base := 0.0, from := 0.6) -> void:
	if not ok():
		return
	c.pivot_offset = c.size * 0.5
	c.modulate.a = 0.0
	c.scale = Vector2.ONE * from
	var tw := c.create_tween().set_parallel()
	var dl: float = base + GAP * i
	tw.tween_property(c, "modulate:a", 1.0, 0.12).set_delay(dl)
	tw.tween_property(c, "scale", Vector2.ONE, IN + 0.08).set_delay(dl).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

## a number that counts up; fmt gets the value
static func roll(l: Label, to: float, fmt: Callable, delay := 0.0, sec := 0.6, from := 0.0) -> void:
	if not ok():
		l.text = fmt.call(to)
		return
	l.text = fmt.call(from)
	l.create_tween().tween_method(func(v: float) -> void: l.text = fmt.call(v), from, to, sec).set_delay(delay).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)

## every button gives in when pressed and lifts a little under the mouse
static func press(b: BaseButton) -> void:
	b.set_meta("press", true)
	b.resized.connect(func() -> void: b.pivot_offset = b.size * 0.5)
	b.pivot_offset = b.size * 0.5
	var to := func(s: float, sec: float) -> void:
		b.create_tween().tween_property(b, "scale", Vector2.ONE * s, sec).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	b.mouse_entered.connect(func() -> void: to.call(1.04, 0.14))
	b.mouse_exited.connect(func() -> void: to.call(1.0, 0.14))
	b.button_down.connect(func() -> void: to.call(0.94, 0.07))
	b.button_up.connect(func() -> void: to.call(1.04, 0.20))
