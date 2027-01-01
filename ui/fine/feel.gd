extends CanvasLayer
## How the interface answers, everywhere (新画面 only). It watches the tree: every button that appears gets the same manners, whichever page
## built it. All of it is drawn on one layer on top, so it also outlives a button that a click takes away with its page.
##   under the mouse   four yellow corners close in on it, a tick
##   pressed           it sinks, a ring and sparks fly from the pointer, its outline bursts outwards, a click (main buttons: a thump)
##   main buttons      carry the sheen (sheen.gdshader)
##   another page      a slanted black and yellow band runs over the window, the cards of the page come in one after the other
##   money             the change floats up from the account
const M := preload("res://ui/fine/motion.gd")
const P := preload("res://ui/fine/parts.gd")
const SHEEN := preload("res://ui/fine/sheen.gdshader")
const DARK := Color("0c0d10")
var app                         # main.gd
var o: P.Paint
var over: Control                # the button under the mouse
var over_t := 0.0
var rings: Array = []            # {p, t, r, big}
var boxes: Array = []            # {r, t, rad}
var bits: Array = []             # {p, v, t, life, s, col}
var words: Array = []            # {p, t, text, col}
var wipe_t := -1.0
var wipe_r := Rect2()
var rng := RandomNumberGenerator.new()
var money := -INF
var here := ""
var quiet := 0.0

func _ready() -> void:
	layer = 90
	o = P.Paint.new(_draw_all)
	o.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(o)
	get_tree().node_added.connect(_meet)
	_sweep(get_tree().root)

func on() -> bool:
	return P.Skins.id != ""

func _sweep(n: Node) -> void:
	_meet(n)
	for c in n.get_children():
		_sweep(c)

func _meet(n: Node) -> void:
	if not n is BaseButton or n.has_meta("feel"):
		return
	n.set_meta("feel", true)
	var b := n as BaseButton
	b.mouse_entered.connect(_enter.bind(b))
	b.mouse_exited.connect(_leave.bind(b))
	b.button_down.connect(_down.bind(b))
	b.button_up.connect(_up.bind(b))
	b.pressed.connect(_pressed.bind(b))
	b.ready.connect(_dress.bind(b), CONNECT_ONE_SHOT) if not b.is_node_ready() else _dress(b)

static func main_one(b: BaseButton) -> bool:
	return b.theme_type_variation == &"ButtonPrimary" or b.has_meta("cta")

## the sheen of a main button
func _dress(b: BaseButton) -> void:
	if not on() or not main_one(b) or b.has_meta("sheen") or b.disabled:
		return
	var m := ShaderMaterial.new()
	m.shader = SHEEN
	m.set_shader_parameter("seed", rng.randf())
	var c := ColorRect.new()
	c.material = m
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.set_anchors_preset(Control.PRESET_FULL_RECT)
	b.add_child(c, false, Node.INTERNAL_MODE_BACK)
	b.set_meta("sheen", m)
	var fit := func() -> void:
		m.set_shader_parameter("size", c.size)
		var sb := b.get_theme_stylebox("normal") as StyleBoxFlat
		m.set_shader_parameter("radius", minf(float(sb.corner_radius_top_left) if sb != null else 12.0, c.size.y * 0.5))
	c.resized.connect(fit)
	fit.call()

func _set_sheen(b: BaseButton, k: String, to: float, sec: float) -> void:
	if b.has_meta("sheen"):
		var m: ShaderMaterial = b.get_meta("sheen")
		b.create_tween().tween_method(func(v: float) -> void: m.set_shader_parameter(k, v), float(m.get_shader_parameter(k)) if m.get_shader_parameter(k) != null else 0.0, to, sec)

func _scale(b: BaseButton, s: float, sec: float) -> void:
	if b.has_meta("press") or b.size.x > 420.0:             # it has its own (motion.gd), or it is a whole row
		return
	b.pivot_offset = b.size * 0.5
	b.create_tween().tween_property(b, "scale", Vector2.ONE * s, sec).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

func _sfx(n: String, pitch := 1.0, vol := 0.0) -> void:
	if app != null and app.vw != null and app.vw.SND.has(n):
		app.gm.sfx_origin = Vector2.INF
		app.vw.sfx(n, pitch, vol, 0.04)

func _enter(b: BaseButton) -> void:
	if b.disabled:
		return
	_sfx("ui_hover", rng.randf_range(0.95, 1.08), -12.0)
	if not on() or not M.ok():
		return
	over = b
	over_t = 0.0
	_scale(b, 1.035, 0.13)
	_set_sheen(b, "hover", 1.0, 0.18)

func _leave(b: BaseButton) -> void:
	if over == b:
		over = null
	if on() and M.ok():
		_scale(b, 1.0, 0.13)
		_set_sheen(b, "hover", 0.0, 0.25)

func _down(b: BaseButton) -> void:
	if on() and M.ok():
		_scale(b, 0.94, 0.06)

func _up(b: BaseButton) -> void:
	if on() and M.ok():
		_scale(b, 1.035 if over == b else 1.0, 0.18)

func _pressed(b: BaseButton) -> void:
	# A navigation callback can already have hidden the button before this signal.
	var big := main_one(b)
	if not b.disabled:
		_sfx("ui_confirm" if big else "ui_click", rng.randf_range(0.97, 1.04), -5.0 if big else -8.0)
	if not on() or not M.ok() or not b.is_visible_in_tree():
		return
	var r := b.get_global_rect()
	var at := b.get_global_mouse_position()
	if not r.grow(6.0).has_point(at):
		at = r.get_center()
	burst(at, big)
	var sb := b.get_theme_stylebox("normal") as StyleBoxFlat
	boxes.append({"r": r, "t": 0.0, "rad": minf(float(sb.corner_radius_top_left) if sb != null else 10.0, r.size.y * 0.5), "big": big})
	if b.has_meta("sheen"):
		(b.get_meta("sheen") as ShaderMaterial).set_shader_parameter("hit", 1.0)
		_set_sheen(b, "hit", 0.0, 0.30)

## a ring and sparks at a point of the screen
func burst(at: Vector2, big := false, col := Color.TRANSPARENT) -> void:
	if not M.ok():
		return
	var c: Color = P.FLAME if col.a <= 0.0 else col
	rings.append({"p": at, "t": 0.0, "r": 74.0 if big else 34.0, "big": big, "col": c})
	for i in (16 if big else 7):
		var a := rng.randf() * TAU
		bits.append({"p": at, "v": Vector2.from_angle(a) * rng.randf_range(90.0, 330.0 if big else 190.0) + Vector2(0, -60), "t": 0.0, "life": rng.randf_range(0.26, 0.55), "s": rng.randf_range(3.0, 7.5 if big else 5.0), "col": c if i % 3 else Color.WHITE})

func word(at: Vector2, text: String, col: Color) -> void:
	if M.ok():
		words.append({"p": at, "t": 0.0, "text": text, "col": col})

# ============================================================ another page
## called after a page was built: `key` says which one it is; the same page again is only a refresh
func page(key: String, body: Control, win: Control) -> void:
	if key == here:
		return
	var first := here == ""
	here = key
	if not win.is_visible_in_tree():
		return
	_sfx("ui_swipe", 1.0, -8.0 if not first else -14.0)
	if not on() or not M.ok():
		return
	wipe_r = win.get_global_rect()
	wipe_t = 0.0
	_cards.call_deferred(body)

func _cards(body: Control) -> void:
	if not is_instance_valid(body) or not body.is_inside_tree():
		return
	var list: Array = []
	_find(body, list, 0)
	list.sort_custom(func(a, b) -> bool: return a.global_position.y * 1.6 + a.global_position.x < b.global_position.y * 1.6 + b.global_position.x)
	for i in mini(list.size(), 22):
		var c: Control = list[i]
		c.pivot_offset = c.size * 0.5
		c.scale = Vector2(0.92, 0.86)
		c.modulate.a = 0.0
		var tw := c.create_tween().set_parallel()
		var dl: float = 0.07 + 0.026 * i
		tw.tween_property(c, "modulate:a", 1.0, 0.16).set_delay(dl)
		tw.tween_property(c, "scale", Vector2.ONE, 0.30).set_delay(dl).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

func _find(n: Control, list: Array, depth: int) -> void:
	for c in n.get_children():
		if c is PanelContainer and (c as Control).size.y > 24.0 and (c as Control).modulate.a > 0.99:
			list.append(c)
		elif c is Control and depth < 3:
			_find(c, list, depth + 1)

func cash(now: float, lbl: Control) -> void:
	if money != -INF and absf(now - money) >= 1.0 and on() and lbl.is_visible_in_tree():
		var d: float = now - money
		word(lbl.get_global_rect().get_center() + Vector2(0, -26), "%+d" % int(d), Tok.WIN if d > 0.0 else Tok.LOSE)
		burst(lbl.get_global_rect().get_center(), false, P.FLAME if d > 0.0 else Tok.LOSE)
		_sfx("ui_coin", 1.0 if d > 0.0 else 0.75, -10.0)
	money = now

# ============================================================ drawing
func _process(d: float) -> void:
	if not on():
		return
	if over != null and (not is_instance_valid(over) or not over.is_visible_in_tree()):
		over = null
	over_t += d
	for q in rings: q["t"] += d
	for q in boxes: q["t"] += d
	for q in words: q["t"] += d
	for q in bits:
		q["t"] += d
		q["v"] = (q["v"] as Vector2) * exp(-4.5 * d) + Vector2(0, 520.0 * d)
		q["p"] += q["v"] * d
	rings = rings.filter(func(q): return q["t"] < 0.42)
	boxes = boxes.filter(func(q): return q["t"] < 0.30)
	words = words.filter(func(q): return q["t"] < 1.1)
	bits = bits.filter(func(q): return q["t"] < q["life"])
	if wipe_t >= 0.0:
		wipe_t += d
		if wipe_t > 0.42:
			wipe_t = -1.0
	var busy: bool = over != null or not rings.is_empty() or not boxes.is_empty() or not bits.is_empty() or not words.is_empty() or wipe_t >= 0.0
	if busy or quiet > 0.0:
		o.queue_redraw()
	quiet = 1.0 if busy else 0.0

func _draw_all(c: Control) -> void:
	if not on():
		return
	var y: Color = P.FLAME
	if wipe_t >= 0.0:
		_wipe(c, y)
	if over != null:
		var r := over.get_global_rect()
		var k: float = 1.0 - pow(1.0 - clampf(over_t / 0.16, 0.0, 1.0), 3.0)
		var g: float = lerpf(13.0, 4.0 + 0.8 * sin(over_t * 5.0), k)
		r = r.grow(g)
		var l: float = minf(13.0, minf(r.size.x, r.size.y) * 0.32)
		for q in [[r.position, Vector2(1, 1)], [Vector2(r.end.x, r.position.y), Vector2(-1, 1)], [r.end, Vector2(-1, -1)], [Vector2(r.position.x, r.end.y), Vector2(1, -1)]]:
			var a: Vector2 = q[0]
			var s: Vector2 = q[1]
			c.draw_polyline(PackedVector2Array([a + Vector2(l * s.x, 0), a, a + Vector2(0, l * s.y)]), Color(DARK, 0.7 * k), 5.0, true)
			c.draw_polyline(PackedVector2Array([a + Vector2(l * s.x, 0), a, a + Vector2(0, l * s.y)]), Color(y, k), 2.4, true)
	for q in boxes:
		var k: float = q["t"] / 0.30
		var e: float = 1.0 - pow(1.0 - k, 3.0)
		var sb := P._round(Color(0, 0, 0, 0), int(q["rad"] + 14.0 * e)).duplicate() as StyleBoxFlat
		sb.border_color = Color(y, (1.0 - k) * (0.9 if q["big"] else 0.6))
		sb.set_border_width_all(maxi(1, int(round(5.0 * (1.0 - k)))) if q["big"] else 2)
		sb.draw_center = false
		c.draw_style_box(sb, (q["r"] as Rect2).grow((20.0 if q["big"] else 9.0) * e))
	for q in rings:
		var k: float = q["t"] / 0.42
		var e: float = 1.0 - pow(1.0 - k, 3.0)
		c.draw_circle(q["p"], q["r"] * e, Color(q["col"], 0.22 * (1.0 - k)))
		c.draw_arc(q["p"], maxf(1.0, q["r"] * e), 0, TAU, 40, Color(q["col"], 1.0 - k), lerpf(6.0, 1.0, k), true)
	for q in bits:
		var k: float = q["t"] / q["life"]
		var v: Vector2 = (q["v"] as Vector2).normalized() * q["s"] * 1.7
		var n := v.orthogonal() * 0.28
		var p: Vector2 = q["p"]
		c.draw_colored_polygon(PackedVector2Array([p - v, p + n, p + v, p - n]), Color(q["col"], 1.0 - k * k))
	for q in words:
		var k: float = q["t"] / 1.1
		preload("res://ui/fine/num.gd").draw(c, q["p"] + Vector2(0, -34.0 * (1.0 - pow(1.0 - k, 3.0))), q["text"], 24, q["col"], clampf((1.0 - k) * 3.0, 0.0, 1.0), 1.0 + 0.7 * pow(maxf(0.0, 1.0 - q["t"] / 0.12), 2.0))

## three slanted bands cross the window from left to right: yellow, black with stripes, a thin yellow one behind
func _wipe(c: Control, y: Color) -> void:
	var r := wipe_r
	var k: float = clampf(wipe_t / 0.42, 0.0, 1.0)
	k = k * k * (3.0 - 2.0 * k)
	var h: float = r.size.y
	var sl: float = h * 0.38
	var span: float = r.size.x + sl + 420.0
	var x0: float = r.position.x - 420.0 + span * k
	var band := func(a: float, w: float, col: Color) -> void:
		var pts := PackedVector2Array([Vector2(a + sl, r.position.y), Vector2(a + w + sl, r.position.y), Vector2(a + w, r.end.y), Vector2(a, r.end.y)])
		var cut := Geometry2D.intersect_polygons(pts, PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]))
		for g in cut:
			c.draw_colored_polygon(g, col)
	band.call(x0, 300.0, Color(DARK, 0.96))
	band.call(x0 + 292.0, 34.0, y)
	band.call(x0 + 338.0, 8.0, Color.WHITE)
	for i in 5:
		band.call(x0 + 30.0 + i * 46.0, 18.0, Color(y, 0.16 + 0.10 * i))
	band.call(x0 - 46.0, 10.0, Color(y, 0.8))
