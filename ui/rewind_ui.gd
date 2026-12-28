extends CanvasLayer
const TokW := preload("res://ui/kit/tok_world.gd")
## 回合重来的界面 (rules: game/rewind.gd):
##   the question    after a lost round: 重来 (T) or 接受 (空格); the match waits
##   the memory      in the buy phase of the second try: a map that plays the first seconds of the first try again and again,
##                   and one line per opponent. Hold the mouse over the time line to look at one moment
##   the strip       in the fight: which opponents still do what they did (the ghosts on the ground: view/view3d.gd)

const MatchT = preload("res://game/match.gd")
const C = preload("res://game/consts.gd")
const MAP := 356.0
const SPEED := 1.6
const SHOW := 15.0            # seconds of the first try worth remembering: later nobody is where he was anyway

var gm: MatchT
var vw
var hd
var shp
var inp

var ask: PanelContainer
var ask_title: Label
var ask_body: Label
var ask_yes: Button
var mem: PanelContainer
var map: Control
var strip: Control
var veil: ColorRect
var dim: ColorRect
var play_t := 0.0
var _rw = null
var _said := false
var _told := false
var _lines: Array = []       # [uid, text, text] of the opponents in the memory panel
var _sum := ""

func _ready() -> void:
	layer = 6
	veil = ColorRect.new()
	veil.set_anchors_preset(Control.PRESET_FULL_RECT)
	veil.color = Tok.a(Tok.MEMORY, 0.0)
	veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(veil)
	dim = ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Tok.a(Tok.BG0, 0.6)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dim)
	ask = Kit.panel("PanelFloat")
	add_child(ask)
	ask.set_anchors_preset(Control.PRESET_CENTER)
	ask.custom_minimum_size = Vector2(520, 0)
	ask.position = Vector2(380, 190)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", Tok.SP_12)
	ask.add_child(v)
	ask_title = Kit.label("这一波，你见过了", "LabelH", HORIZONTAL_ALIGNMENT_CENTER)
	ask_title.add_theme_color_override("font_color", Tok.MEMORY)
	v.add_child(ask_title)
	ask_body = Kit.label("", "LabelBody", HORIZONTAL_ALIGNMENT_CENTER)
	ask_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	ask_body.custom_minimum_size = Vector2(480, 0)
	v.add_child(ask_body)
	var h := HBoxContainer.new()
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	h.add_theme_constant_override("separation", Tok.SP_12)
	v.add_child(h)
	ask_yes = Kit.button("重来  T", "ButtonPrimary", yes)
	h.add_child(ask_yes)
	h.add_child(Kit.button("接受这个结果  空格", "", no))
	mem = Kit.panel("PanelFloat")
	add_child(mem)
	mem.position = Vector2(268, 104)
	map = Control.new()
	map.custom_minimum_size = Vector2(716, MAP + 74)
	map.draw.connect(_draw_mem)
	mem.add_child(map)
	strip = Control.new()
	strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	strip.position = Vector2(16, 10)
	strip.size = Vector2(290, 28)
	strip.draw.connect(_draw_strip)
	add_child(strip)
	ask.visible = false
	dim.visible = false
	mem.visible = false
	strip.visible = false

## a new match (main.gd connects match_started)
func on_match() -> void:
	ask.visible = false
	dim.visible = false
	mem.visible = false
	strip.visible = false
	_rw = gm.rewind
	if _rw == null:
		return
	_rw.asked.connect(_on_asked)
	_rw.rewound.connect(_on_rewound)
	_rw.broke.connect(_on_broke)
	gm.round_ended.connect(_on_round_ended)

func off() -> void:
	if gm.round_ended.is_connected(_on_round_ended):
		gm.round_ended.disconnect(_on_round_ended)
	_rw = null

func _on_asked() -> void:
	var n: int = _rw.left
	ask_body.text = "回到第 %d 回合的购买阶段，再打一次。\n对手开局会照旧来，你变了，他们才会变。\n第二次的结果必须接受。%s" % [gm.rounds.round_n, "" if n >= 99 else "这张图还能重来 %d 次。" % n]
	vw.sfx("rune", 0.55, -2.0)

func yes() -> void:
	if _rw != null and _rw.asking:
		_rw.use()

func no() -> void:
	if _rw != null:
		_rw.decline()

func _input(ev: InputEvent) -> void:
	if not ask.visible or not (ev is InputEventKey and ev.pressed and not ev.echo):
		return
	if ev.physical_keycode == KEY_T:
		yes()
	elif ev.physical_keycode == KEY_SPACE:
		no()
	else:
		return
	get_viewport().set_input_as_handled()

func _on_rewound(n: int) -> void:
	vw.forget()
	inp.targeting = ""
	hd.kf_entries.clear()
	for box in [hd.feed_box, hd.toast_box]:
		for c in box.get_children():
			c.queue_free()
	hd._hud_round_started(n)
	hd._announce("第 %d 回合，再来一次" % n, Tok.MEMORY, 2.0)
	vw.sfx("collapse", 0.7, -6.0)
	veil.color.a = 0.85
	var tw := create_tween()
	tw.tween_property(veil, "color:a", 0.0, 0.9).set_ease(Tween.EASE_IN)
	play_t = 0.0
	_said = false
	_told = false
	_sum_up()

func _on_broke(h) -> void:
	if not vw._seen(h):
		return
	vw.memory_broke(h)
	if _rw.holding() == 0 and not _told:
		_told = true
		hd.toast("他们全变了。从这里开始，没有人见过。", Tok.MEMORY, 4.0)

func _on_round_ended(_n: int, w: int, _reason: String) -> void:
	if _rw == null or not _rw.again or gm.player == null or gm.autopilot:
		return
	var a = _mate()
	if w == gm.player.team:
		hd.toast("%s：你怎么知道他们会这么打？" % (a.display_name() if a != null else "队友"), Tok.MEMORY, 5.0)
	else:
		hd.toast("见过一次，也不一定赢。", Tok.MEMORY, 4.0)

func _mate():
	for h in gm.heroes:
		if h.team == gm.player.team and h != gm.player:
			return h
	return null

# ============================================================ the memory in words
func _dir_of(uid: int) -> String:
	var y := 0.0
	var n := 0
	for i in 12:
		var p: Vector2 = _rw.place(uid, 2.5 + i * 0.25)
		if p != Vector2.INF:
			y += p.y
			n += 1
	y /= maxf(1.0, n)
	return "从上面来" if y < -170.0 else ("从下面来" if y > 170.0 else "从中间来")

func _unit(uid: int):
	for h in gm.heroes:
		if h.uid == uid:
			return h
	return null

func _sum_up() -> void:
	_lines = []
	for h in _rw.foes():
		var first := "一直没放技能"
		for e in _rw.past["casts"]:
			if int(e["uid"]) == h.uid:
				first = "%.1f 秒放「%s」" % [float(e["t"]), str(h.sdef[e["s"]]["name"])]
				break
		_lines.append([h, _dir_of(h.uid), first])
	_sum = ""
	for e in _rw.past["downs"]:
		var u = _unit(int(e["uid"]))
		_sum = "%.1f 秒，%s第一个倒下。" % [float(e["t"]), "你" if u == gm.player else ("队友%s" % u.display_name() if u.team == gm.player.team else "对手%s" % u.display_name())]
		break

# ============================================================ every frame
func _process(d: float) -> void:
	if _rw == null or gm.rewind != _rw or gm.rounds == null or gm.state != C.S.PLAY:
		ask.visible = false
		dim.visible = false
		mem.visible = false
		strip.visible = false
		return
	ask.visible = _rw.asking
	dim.visible = _rw.asking
	if ask.visible:
		ask_yes.text = "重来  T（%d）" % int(ceil(_rw.ask_t))
	var on: bool = _rw.again and not _rw.past.is_empty()
	mem.visible = on and gm.rounds.phase == "buy" and not shp.shop_open and not hd.board.visible and not hd.stats_panel.visible
	if mem.visible:
		var hold := _hover()
		if hold >= 0.0:
			play_t = hold
		elif not gm.paused:
			play_t += d * SPEED
			if play_t > _end() + 1.0:
				play_t = 0.0
		map.queue_redraw()
	strip.visible = on and gm.rounds.phase == "live"
	if strip.visible:
		strip.queue_redraw()
		if not _said and gm.rounds.phase_t > 1.2 and not gm.autopilot:
			_said = true
			var a = _mate()
			if a != null and not a.dead:
				vw.order_say(a, "你看哪儿呢？")

func _end() -> float:
	return minf(SHOW, float(_rw.past["len"]))

func _bar() -> Rect2:
	return Rect2(8, MAP + 34, MAP - 16, 10)

## the second under the mouse while it is over the time line, else -1
func _hover() -> float:
	var p: Vector2 = map.get_local_mouse_position()
	var b := _bar()
	return clampf((p.x - b.position.x) / b.size.x, 0.0, 1.0) * _end() if b.grow(9).has_point(p) else -1.0

# ============================================================ drawing
func _face(o: Control, h, at: Vector2, r: float, ring: Color, a := 1.0) -> void:
	o.draw_circle(at, r + 2.5, Tok.a(ring, a))
	o.draw_circle(at, r, Tok.a(ring.lerp(Tok.BG0, 0.7), a))
	var tex: Texture2D = h.portrait()
	if tex != null:
		o.draw_texture_rect(tex, Rect2(at - Vector2(r, r), Vector2(r, r) * 2.0), false, Color(1, 1, 1, a))

func _draw_mem() -> void:
	if _rw == null or _rw.past.is_empty():
		return
	var o := map
	var f: Font = Tok.sans if Tok.sans != null else ThemeDB.fallback_font
	var big: Font = Tok.pixel if Tok.pixel != null else f
	var past: Dictionary = _rw.past
	var c := Vector2(MAP, MAP) / 2.0 + Vector2(0, 14)
	var far := 1120.0                     # the part of the arena where things happen, as large as it fits
	for b in gm.terrain.brush:
		far = maxf(far, (b[0] as Vector2).length() + float(b[1]))
	var k: float = (MAP / 2.0 - 6.0) / minf(far, C.ARENA_R)
	var vt: int = gm.viewer_team()
	var t: float = minf(play_t, _end())
	o.draw_circle(c, MAP / 2.0, Tok.LINE)
	o.draw_circle(c, MAP / 2.0 - 3.0, Tok.BG0)
	for b in gm.terrain.brush:
		o.draw_circle(c + b[0] * k, float(b[1]) * k, Tok.a(vw.BRUSH_FILL, 0.8))
	for pl in gm.terrain.circles:
		o.draw_circle(c + pl[0] * k, float(pl[1]) * k, Tok.T3)
	for rc in gm.terrain.rects:
		o.draw_rect(Rect2(c + rc.position * k, rc.size * k), Tok.T3)
	if gm.rounds.obj.id == "cart":
		var tp := PackedVector2Array()
		for q in gm.rounds.obj.pts:
			tp.append(c + q * k)
		o.draw_polyline(tp, Tok.a(Tok.WARN, 0.6), 2.0)
	else:
		o.draw_arc(c + gm.rounds.obj.pos() * k, gm.rounds.obj.radius() * k, 0, TAU, 40, Tok.a(Tok.T1, 0.5), 2.0)
	# the way everybody has come so far, opponents bright, own side thin
	for h in gm.heroes:
		var foe: bool = h.team != vt
		var pts := PackedVector2Array()
		var s: float = float(past["t0"])
		while s <= t:
			var p: Vector2 = _rw.place(h.uid, s)
			if p != Vector2.INF:
				pts.append(c + p * k)
			s += 0.1
		if pts.size() > 1:
			o.draw_polyline(pts, Tok.a(TokW.MEMORY if foe else TokW.side(h.team, vt), 0.9 if foe else 0.45), 3.0 if foe else 1.5, true)
	for e in past["casts"]:
		var age: float = t - float(e["t"])
		if age < 0.0 or age > 1.6 or int(e["team"]) == vt:
			continue
		var al: float = 1.0 - age / 1.6
		var a: Vector2 = c + (e["from"] as Vector2) * k
		if float(e.get("r", 0.0)) > 0.0 and float(e["r"]) < 2000.0:
			o.draw_circle(c + (e["c"] as Vector2) * k, float(e["r"]) * k, Tok.a(Tok.LOSE, 0.30 * al))
		if str(e.get("kind", "")) in ["line", "dash"]:
			o.draw_line(a, c + (e["b"] as Vector2) * k, Tok.a(Tok.LOSE, 0.8 * al), maxf(2.0, float(e["w"]) * k))
	for h in gm.heroes:
		var p2: Vector2 = _rw.place(h.uid, t)
		if p2 == Vector2.INF:
			continue
		_face(o, h, c + p2 * k, 13.0 if h.team != vt or h == gm.player else 10.0, TokW.side(h.team, vt) if h != gm.player else TokW.WIN)
	for e in past["downs"]:
		if float(e["t"]) > t:
			continue
		var q: Vector2 = c + (e["at"] as Vector2) * k
		var dc: Color = TokW.side(int(e["team"]), vt)
		o.draw_line(q - Vector2(6, 6), q + Vector2(6, 6), dc, 3.0)
		o.draw_line(q - Vector2(6, -6), q + Vector2(6, -6), dc, 3.0)
	for e in past["casts"]:
		var age2: float = t - float(e["t"])
		if age2 >= 0.0 and age2 <= 1.6 and int(e["team"]) != vt:
			var u = _unit(int(e["uid"]))
			var q2: Vector2 = c + (e["from"] as Vector2) * k + Vector2(-60, -20)
			o.draw_string_outline(f, q2, str(u.sdef[e["s"]]["name"]), HORIZONTAL_ALIGNMENT_CENTER, 120, 14, 6, Tok.BG0)
			o.draw_string(f, q2, str(u.sdef[e["s"]]["name"]), HORIZONTAL_ALIGNMENT_CENTER, 120, 14, Tok.T1)
	# the time line: a tick for every skill of theirs, a cross where somebody went down
	var b := _bar()
	o.draw_style_box(hd._dsb(Tok.BG0, 5), b)
	o.draw_style_box(hd._dsb(Tok.MEMORY, 5), Rect2(b.position, Vector2(maxf(10.0, b.size.x * t / _end()), b.size.y)))
	for e in past["casts"]:
		if int(e["team"]) != vt and float(e["t"]) <= _end():
			var tx: float = b.position.x + b.size.x * float(e["t"]) / _end()
			o.draw_rect(Rect2(tx - 1.5, b.position.y - 6, 3, 6), Tok.LOSE)
	o.draw_string(f, Vector2(b.position.x, b.end.y + 18), "%.1f 秒" % t, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Tok.T1)
	o.draw_string(f, Vector2(b.position.x, b.end.y + 18), "鼠标放在时间条上可以停住看", HORIZONTAL_ALIGNMENT_RIGHT, b.size.x, 12, Tok.T3)
	# the words
	var x := MAP + 24.0
	var w: float = 716.0 - x
	o.draw_string(big, Vector2(x, 30), "上一次", HORIZONTAL_ALIGNMENT_LEFT, -1, 24, Tok.MEMORY)
	o.draw_string(f, Vector2(x, 54), _sum, HORIZONTAL_ALIGNMENT_LEFT, w, 14, Tok.T2)
	var y := 74.0
	for l in _lines:
		o.draw_style_box(hd._dsb(Tok.BG2, 12), Rect2(x, y, w, 72))
		_face(o, l[0], Vector2(x + 36, y + 36), 24.0, Tok.LOSE)
		o.draw_string(big, Vector2(x + 74, y + 30), "%s · %s" % [l[0].display_name(), l[1]], HORIZONTAL_ALIGNMENT_LEFT, w - 80, 16, Tok.T1)
		o.draw_string(f, Vector2(x + 74, y + 53), str(l[2]), HORIZONTAL_ALIGNMENT_LEFT, w - 80, 14, Tok.T2)
		y += 80.0
	o.draw_string(f, Vector2(x, y + 22), "他们开局会照旧来。", HORIZONTAL_ALIGNMENT_LEFT, w, 16, Tok.T1)
	o.draw_string(f, Vector2(x, y + 46), "你一变，他们也会变。", HORIZONTAL_ALIGNMENT_LEFT, w, 16, Tok.T1)
	o.draw_string(f, Vector2(x, y + 74), "空格 准备好了    B 商店", HORIZONTAL_ALIGNMENT_LEFT, w, 14, Tok.T3)

func _draw_strip() -> void:
	if _rw == null:
		return
	var l: Array = _rw.foes()
	var n: int = _rw.holding()
	var f: Font = Tok.sans if Tok.sans != null else ThemeDB.fallback_font
	var txt: String = "照旧 %d / %d" % [n, l.size()] if n > 0 else "没有人见过的一回合"
	var tw: float = f.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
	var w: float = l.size() * 26.0 + tw + 26.0
	var x := 0.0
	strip.draw_style_box(hd._dsb(Tok.a(Tok.BG1, 0.95), 14), Rect2(x, 0, w, 28))
	x += 14.0
	for h in l:
		var ok: bool = _rw.holds(h)
		_face(strip, h, Vector2(x + 2, 14), 9.0, Tok.MEMORY if ok else Tok.T3, 1.0 if ok else 0.45)
		x += 26.0
	strip.draw_string(f, Vector2(x, 19), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Tok.MEMORY if n > 0 else Tok.T3)
