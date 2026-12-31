extends RefCounted
## The HUD of the new look (样片): no boxes. A dark breath of air along the lower edge, a round portrait, slanted bars, big skill
## tiles with a clock hand for the cooldown; above, two blades of colour with the score between them; words come with a brush.
## It draws over the old controls (they stay where they are, invisible, so tooltips and clicks work as before).
const P := preload("res://ui/fine/parts.gd")
const M := preload("res://ui/fine/motion.gd")
const Result := preload("res://ui/fine/result.gd")
const TokW := preload("res://ui/kit/tok_world.gd")
const INK := Color(0.055, 0.04, 0.15)          # behind words that lie on the fight itself, in every colour scheme
const AKT := preload("res://ui/apps/ak.gd")
const OVER := Color("fff8f0")
const Maps := preload("res://game/maps.gd")
var plate: Color                               # the scheme in use: plates, the words on them, the empty part of a bar, the breath below
var ink: Color
var inks: Color
var well: Color
var shade: Color
var hd                          # ui/hud.gd
var gm
var dock: P.Paint
var floor_shade: P.Paint
var chip := 1.0
var hurt := 0.0
var ready_t := {"w": 0.0, "q": 0.0, "e": 0.0, "r": 0.0}
var cd_was := {}
var press := {"w": 0.0, "q": 0.0, "e": 0.0, "r": 0.0}
var face: Texture2D
var face_id := ""
var tt := 0.0
var bits: Array = []             # sparks on the dock {p, v, t, life, s, col}
var sheen := {"w": 9.0, "q": 9.0, "e": 9.0, "r": 9.0}      # seconds since the skill came back: a band of light runs over the tile
var kick := {"w": 9.0, "q": 9.0, "e": 9.0, "r": 9.0}       # seconds since it was cast
var no := {"w": 0.0, "q": 0.0, "e": 0.0, "r": 0.0}         # it was asked for and refused: red, shaking
var dry := 0.0                   # the mana bar flashes: not enough for the skill that was asked for
var jolt := 0.0                  # the bar shakes
var was_hp := -1.0
var mend := 0.0
var was_gold := -1.0
var was_ult := true
var was_score := [0, 0]
var score_t := [9.0, 9.0]
var was_sec := -1
var tick := 0.0
var danger: ColorRect            # the red edge of the screen when life is low
var stamp_box: Control
var back: P.Paint                # 买活: the offer while one lies on the ground, then the countdown
var rng := RandomNumberGenerator.new()

func recolor() -> void:
	plate = P.s("plate")
	ink = P.s("ink")
	inks = P.s("inks")
	well = P.s("well")
	shade = P.s("shade")
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(plate, 0.90 if bool(P.skin()["light"]) else 0.62)
	sb.set_corner_radius_all(24)
	sb.set_content_margin_all(12)
	hd.inv_panel.add_theme_stylebox_override("panel", sb)
	if dock != null:
		floor_shade.queue_redraw()

func attach(hud) -> void:
	hd = hud
	gm = hd.gm
	recolor()
	floor_shade = P.Paint.new(_shade)
	floor_shade.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	floor_shade.offset_top = -190
	hd.hud.add_child(floor_shade)
	hd.hud.move_child(floor_shade, 0)
	dock = P.Paint.new(_dock)
	hd._place(dock, Control.PRESET_CENTER_BOTTOM, -262, -150, 524, 140)
	hd.hud.add_child(dock)
	hd.hud.move_child(dock, hd.hero_bar.get_index() + 1)
	danger = ColorRect.new()
	danger.set_anchors_preset(Control.PRESET_FULL_RECT)
	danger.mouse_filter = Control.MOUSE_FILTER_IGNORE
	danger.material = hd.flash_rect.material
	danger.color = Color(0.85, 0.02, 0.08, 0.0)
	hd.hud.add_child(danger)
	hd.hud.move_child(danger, 0)
	back = P.Paint.new(_back_card)
	hd._place(back, Control.PRESET_CENTER, -230, 62, 460, 104)
	hd.hud.add_child(back)
	stamp_box = Control.new()
	stamp_box.set_anchors_preset(Control.PRESET_CENTER_TOP)
	stamp_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hd.hud.add_child(stamp_box)
	was_hp = -1.0
	was_gold = -1.0
	hd.hero_bar.self_modulate.a = 0.0
	hd.hero_bar.get_child(0).modulate.a = 0.0
	hd.hold_lbl.reparent(hd.hud)
	hd._place(hd.hold_lbl, Control.PRESET_CENTER_BOTTOM, -175, -212, 350, 28)
	hd.silence_icon.modulate.a = 0.0
	hd._place(hd.buff_lbl, Control.PRESET_CENTER_BOTTOM, -262, -182, 524, 26)
	hd.buff_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

func detach() -> void:
	dock.queue_free()
	danger.queue_free()
	stamp_box.queue_free()
	back.queue_free()
	hd.respawn_lbl.modulate.a = 1.0
	floor_shade.queue_free()
	hd.hero_bar.self_modulate.a = 1.0
	hd.hero_bar.get_child(0).modulate.a = 1.0
	hd.silence_icon.modulate.a = 1.0
	hd._place(hd.buff_lbl, Control.PRESET_TOP_LEFT, 20, 42, 500, 60)
	hd.buff_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	(hd.end_dim.get_child(0) as Control).visible = true
	hd.inv_panel.add_theme_stylebox_override("panel", hd._block(Tok.a(Tok.BG1, 0.95), Tok.LINE, 18, 8))

func _shade(c: Control) -> void:
	var s: Vector2 = c.size
	c.draw_polygon(PackedVector2Array([Vector2.ZERO, Vector2(s.x, 0), s, Vector2(0, s.y)]), PackedColorArray([Color(shade, 0), Color(shade, 0), shade, shade]))

func step(d: float) -> void:
	tt += d
	var p = gm.player
	if p == null:
		return
	var live: bool = gm.rounds == null or gm.rounds.phase == "live"
	dock.visible = hd.hero_bar.visible
	var k: float = clampf(p.hp / p.max_hp, 0.0, 1.0)
	if chip > k + 0.002:
		if chip - k > 0.01 and hurt <= 0.0:
			hurt = 1.0
			jolt = clampf((chip - k) * 5.0, 0.35, 1.0)
		chip = maxf(k, chip - d * (0.15 + (chip - k) * 2.0))
	else:
		chip = k
	hurt = maxf(0.0, hurt - d * 4.0)
	for s in ["w", "q", "e", "r"]:
		var on: bool = p.sdef[s]["type"] != "passive"
		var cd: float = float(p.cds.get(s, 0.0)) if on else 0.0
		if cd <= 0.0 and float(cd_was.get(s, 0.0)) > 0.0:
			ready_t[s] = 1.0
			sheen[s] = 0.0
			if live and s != "r":
				_sfx("ui_ready", {"w": 0.94, "q": 1.0, "e": 1.12}[s], -17.0)
		if cd > float(cd_was.get(s, 0.0)) + 0.5:
			press[s] = 1.0
			kick[s] = 0.0
			_sparks(_tile_rect(s).get_center() + Vector2(0, -20), 22 if s == "r" else 11, 260.0 if s == "r" else 170.0)
		cd_was[s] = cd
		ready_t[s] = maxf(0.0, float(ready_t.get(s, 0.0)) - d * 2.2)
		press[s] = maxf(0.0, float(press.get(s, 0.0)) - d * 5.0)
		sheen[s] = float(sheen[s]) + d
		kick[s] = float(kick[s]) + d
		no[s] = maxf(0.0, float(no[s]) - d * 2.8)
	jolt = maxf(0.0, jolt - d * 3.2)
	mend = maxf(0.0, mend - d * 1.8)
	dry = maxf(0.0, dry - d * 1.1)
	# life came back in one go
	if was_hp >= 0.0 and p.hp > was_hp + p.max_hp * 0.035:
		mend = 1.0
	was_hp = p.hp
	# the ultimate: a burst when it comes back, embers while it waits
	var ult: bool = p.sdef["r"]["type"] != "passive" and float(p.cds.get("r", 0.0)) <= 0.0 and p.mana >= p.sv("r", "mana") and not p.dead
	if ult and not was_ult and live:
		_sparks(_tile_rect("r").get_center(), 30, 300.0)
		_sfx("ui_ult", 1.0, -8.0)
		_pop("大招就绪", Vector2(_tile_rect("r").get_center().x, -8), P.FLAME, 20)
	was_ult = ult
	if ult and rng.randf() < d * 16.0:
		var r := _tile_rect("r")
		bits.append({"p": Vector2(rng.randf_range(r.position.x, r.end.x), r.end.y - 4.0), "v": Vector2(rng.randf_range(-12, 12), rng.randf_range(-120, -60)), "t": 0.0, "life": rng.randf_range(0.5, 1.0), "s": rng.randf_range(2.0, 4.0), "col": P.FLAME, "g": 0.0})
	# money
	if was_gold >= 0.0 and p.gold >= was_gold + 20.0 and live:
		_coin(int(p.gold - was_gold))
	was_gold = p.gold
	for q in bits:
		q["t"] += d
		q["v"] = (q["v"] as Vector2) * exp(-3.4 * d) + Vector2(0, float(q["g"]) * d)
		q["p"] += q["v"] * d
	bits = bits.filter(func(q): return q["t"] < q["life"])
	for q in pops:
		q["t"] += d
	pops = pops.filter(func(q): return q["t"] < 1.2)
	# the clock of the last ten seconds, the score
	var rd = gm.rounds
	if rd != null:
		var sec := int(ceil(rd.time_left()))
		tick = maxf(0.0, tick - d * 3.0)
		if sec != was_sec and sec <= 10 and sec > 0 and rd.phase == "live":
			tick = 1.0
			_sfx("ui_tick", 1.0 + (10 - sec) * 0.03, -9.0)
		was_sec = sec
		for tm in 2:
			score_t[tm] = float(score_t[tm]) + d
			if int(rd.score[tm]) != int(was_score[tm]):
				if int(rd.score[tm]) > int(was_score[tm]):
					score_t[tm] = 0.0
				was_score[tm] = int(rd.score[tm])
		hd.top_bar.queue_redraw()
	# low life: the edge of the screen beats like a heart
	var beat: float = pow(maxf(0.0, sin(tt * 6.6)), 6.0) + 0.6 * pow(maxf(0.0, sin(tt * 6.6 - 1.1)), 6.0)
	danger.color.a = 0.0 if p.dead or k >= 0.32 or k <= 0.0 or not live else (0.32 - k) / 0.32 * 0.26 + 0.17 * beat
	dock.queue_redraw()
	hd.respawn_lbl.modulate.a = 0.0
	back.visible = p.dead and gm.state == hd.C.S.PLAY and rd != null and rd.phase == "live" and not hd.bc_watch
	if back.visible:
		back.queue_redraw()

## one card, three states: the offer (key, price, what it brings), why it cannot be done, the countdown
func _back_card(c: Control) -> void:
	var p = gm.player
	var r = gm.rounds
	if p == null or r == null:
		return
	var w: float = c.size.x
	c.draw_style_box(hd._dsb(Color(plate, 0.95), 16), Rect2(0, 0, w, 104))
	var f: Font = Tok.pixel
	var txt := func(at: Vector2, t: String, size: int, col: Color, al := HORIZONTAL_ALIGNMENT_LEFT, ww := -1.0) -> void:
		c.draw_string(f, at, t, al, ww, size, col)
	if p.revive_t >= 0.0:
		var total: float = r.obj.RESPAWN if r.obj.scored else r.REVIVE_TIME
		var k: float = clampf(p.revive_t / total, 0.0, 1.0)
		c.draw_arc(Vector2(58, 52), 34.0, 0, TAU, 48, Color(ink, 0.14), 7.0, true)
		c.draw_arc(Vector2(58, 52), 34.0, -PI / 2, -PI / 2 + TAU * (1.0 - k), 48, Tok.WIN, 7.0, true)
		txt.call(Vector2(24, 64), str(int(ceil(p.revive_t))), 34, ink, HORIZONTAL_ALIGNMENT_CENTER, 68.0)
		txt.call(Vector2(116, 48), "马上归队", 26, ink)
		txt.call(Vector2(116, 78), "满血满蓝回到出生点，技能冷却不重置", 14, Color(ink, 0.66))
		return
	var why: String = "" if r.obj.scored else r.revive_block(p)
	if r.obj.scored or not p.revive_wait or gm.autopilot:
		txt.call(Vector2(0, 48), "已阵亡", 26, ink, HORIZONTAL_ALIGNMENT_CENTER, w)
		txt.call(Vector2(0, 78), "等下一回合归队", 14, Color(ink, 0.66), HORIZONTAL_ALIGNMENT_CENTER, w)
		return
	var can: bool = why == ""
	var beat: float = 0.5 + 0.5 * sin(tt * 5.0)
	if can:
		c.draw_style_box(hd._dsb(Color(P.FLAME, snappedf(0.20 + 0.18 * beat, 0.02)), 16), Rect2(20, 18, 68, 68))
	c.draw_style_box(hd._dsb(P.FLAME if can else Color(ink, 0.14), 13), Rect2(24, 22, 60, 60))
	txt.call(Vector2(24, 65), "R", 36, P.ON if can else Color(ink, 0.45), HORIZONTAL_ALIGNMENT_CENTER, 60.0)
	var cost: int = int(r.revive_cost(p))
	txt.call(Vector2(106, 46), "买活", 26, ink)
	txt.call(Vector2(172, 46), "免费" if cost == 0 else "%d 金" % cost, 26, P.KEY if can else Tok.LOSE)
	txt.call(Vector2(106, 74), "%d 秒后满血归队 · 全队还剩 %d 次" % [int(r.REVIVE_TIME), int(r.revives_left[p.team])] if can else why, 14, Color(ink, 0.70) if can else AKT.ink(Tok.LOSE))
	c.draw_style_box(hd._dsb(Color(ink, 0.14), 8), Rect2(w - 82, 36, 26, 26))
	txt.call(Vector2(w - 82, 55), "X", 16, ink, HORIZONTAL_ALIGNMENT_CENTER, 26.0)
	txt.call(Vector2(w - 50, 55), "放弃", 14, Color(ink, 0.70))

const TILES := {"w": 0, "q": 1, "e": 2, "r": 3}
func _tile_rect(s: String) -> Rect2:
	var i: int = TILES[s]
	return Rect2(106 + i * 103 + (4 if s != "r" else -2), 56, 66 if s != "r" else 76, 66 if s != "r" else 76)

func _sfx(n: String, pitch: float, vol: float) -> void:
	if gm.vw != null and M.ok() and gm.vw.SND.has(n):
		gm.sfx_origin = Vector2.INF
		gm.vw.sfx(n, pitch, vol, 0.05)

func _sparks(at: Vector2, n: int, v: float, col := Color.TRANSPARENT) -> void:
	if not M.ok():
		return
	for i in n:
		var a := rng.randf_range(-PI * 0.95, -PI * 0.05)
		bits.append({"p": at + Vector2(rng.randf_range(-22, 22), 0), "v": Vector2.from_angle(a) * rng.randf_range(0.35, 1.0) * v, "t": 0.0, "life": rng.randf_range(0.28, 0.62), "s": rng.randf_range(3.0, 6.5),
			"col": (P.FLAME if i % 3 else Color.WHITE) if col.a <= 0.0 else col, "g": 420.0})

var pops: Array = []             # words on the dock {p, t, text, col, size}
func _pop(text: String, at: Vector2, col: Color, size: int) -> void:
	pops.append({"p": at, "t": 0.0, "text": text, "col": col, "size": size})

## money: the sum jumps, what came in flies up from it
func _coin(n: int) -> void:
	var l: Label = hd.shp.gold_lbl
	if l == null or not l.is_visible_in_tree() or not M.ok():
		return
	l.pivot_offset = l.size * 0.5
	l.scale = Vector2.ONE * 1.35
	l.create_tween().tween_property(l, "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	if hd.app != null and hd.app.feel != null:
		var c := l.get_global_rect().get_center()
		hd.app.feel.word(c + Vector2(0, -34), "+%d" % n, P.FLAME)
		hd.app.feel.burst(c, false)
	_sfx("ui_coin", 1.0, -13.0)

## a key that cannot answer: its tile turns red and shakes its head
func refuse(s: String, kind := "") -> void:
	if no.has(s):
		no[s] = 1.0
	if kind == "mana":
		dry = 1.0

## somebody went down. By one's own hand: a stamp in the upper half of the screen, bigger with every one in a row
func downed(k, v) -> void:
	if gm.player == null or hd.bc_watch or not M.ok():
		return
	if k != gm.player:
		if v == gm.player:
			jolt = 1.0
		return
	for c in stamp_box.get_children():
		c.queue_free()
	var n: int = maxi(1, int(k.streak))
	var big: float = minf(0.80 + 0.08 * (n - 1), 1.1)
	var box := Control.new()
	box.position = Vector2(0, 498)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stamp_box.add_child(box)
	var cut := P.brush(box, Rect2(-260, -14, 520, 30), P.FLAME, "under")
	cut.rotation = -0.10
	cut.pivot_offset = Vector2(260, 15)
	var band := P.brush(box, Rect2(-150, -44, 300, 86), Color(plate, 0.96), "band")
	band.rotation = -0.05
	band.pivot_offset = Vector2(150, 43)
	var w := P.text(box, "击倒" if n < 2 else "%d 连击倒" % n, 46, P.FLAME, Vector2(-200, -37), 400, HORIZONTAL_ALIGNMENT_CENTER, true)
	w.size = Vector2(400, 64)
	var sub := P.text(box, str(v.display_name()), 16, OVER, Vector2(-200, 40), 400, HORIZONTAL_ALIGNMENT_CENTER)
	sub.add_theme_constant_override("outline_size", 6)
	sub.add_theme_color_override("font_outline_color", Color(INK, 0.9))
	box.scale = Vector2.ONE * big
	cut.scale.x = 0.0
	cut.create_tween().tween_property(cut, "scale:x", 1.0, 0.16).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	band.scale = Vector2(1.5, 0.0)
	band.create_tween().tween_property(band, "scale", Vector2.ONE, 0.16).set_delay(0.03).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	w.pivot_offset = Vector2(200, 32)
	w.scale = Vector2.ONE * 2.6
	w.modulate.a = 0.0
	var tw := w.create_tween().set_parallel()
	tw.tween_property(w, "modulate:a", 1.0, 0.06).set_delay(0.05)
	tw.tween_property(w, "scale", Vector2.ONE, 0.15).set_delay(0.05).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_IN)
	var at: Vector2 = box.get_global_transform().origin
	stamp_box.get_tree().create_timer(0.20).timeout.connect(func() -> void:
		if is_instance_valid(box) and hd.app != null and hd.app.feel != null:
			hd.app.feel.burst(at, true)
			_sfx("ui_stamp", minf(1.0 + 0.06 * (n - 1), 1.3), -6.0)
			var q := box.create_tween()
			for i in 5:
				q.tween_property(box, "position", Vector2(rng.randf_range(-6, 6), 498 + rng.randf_range(-5, 5)) * Vector2(1.0 - i * 0.18, 1.0), 0.022)
			q.tween_property(box, "position", Vector2(0, 498), 0.03))
	var out := box.create_tween()
	out.tween_interval(1.25)
	out.tween_property(box, "modulate:a", 0.0, 0.18)
	out.parallel().tween_property(box, "scale", Vector2(big * 1.25, big * 0.7), 0.18).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_CUBIC)
	out.tween_callback(box.queue_free)

## slanted stripes that run inside a slanted bar
static func stripes(c: CanvasItem, r: Rect2, col: Color, t: float, step_px := 16.0, lean := 0.35) -> void:
	var o: float = r.size.y * lean
	var x: float = r.position.x - step_px + fposmod(t, step_px)
	while x < r.end.x - o:
		var a: float = maxf(x, r.position.x)
		var b: float = minf(x + step_px * 0.5, r.end.x - o)
		if b > a + 0.5:
			c.draw_colored_polygon(PackedVector2Array([Vector2(a + o, r.position.y), Vector2(b + o, r.position.y), Vector2(b, r.end.y), Vector2(a, r.end.y)]), col)
		x += step_px

## a plate of black metal: lighter above, a hair of light along the upper edge
static func metal(c: CanvasItem, pts: PackedVector2Array, col: Color, y0: float, y1: float) -> void:
	var cs := PackedColorArray()
	for p in pts:
		cs.append(col.lerp(Color(1, 1, 1, col.a), 0.13 * (1.0 - clampf((p.y - y0) / maxf(1.0, y1 - y0), 0.0, 1.0))))
	c.draw_polygon(pts, cs)

static func disc(c: CanvasItem, at: Vector2, r: float, tex: Texture2D, uv0 := Vector2.ZERO, uv1 := Vector2.ONE, col := Color.WHITE) -> void:
	var pts := PackedVector2Array()
	var uvs := PackedVector2Array()
	for i in 48:
		var v := Vector2.from_angle(TAU * i / 48.0)
		pts.append(at + v * r)
		uvs.append(uv0 + (uv1 - uv0) * (v * 0.5 + Vector2(0.5, 0.5)))
	c.draw_colored_polygon(pts, col, uvs, tex)

static func slab(c: CanvasItem, r: Rect2, col: Color, lean := 0.35) -> void:
	var o: float = r.size.y * lean
	if r.size.x < o + 1.0:
		return
	c.draw_colored_polygon(PackedVector2Array([r.position + Vector2(o, 0), r.position + Vector2(r.size.x, 0), r.end - Vector2(o, 0), Vector2(r.position.x, r.end.y)]), col)

func _dock(c: Control) -> void:
	var p = gm.player
	if p == null:
		return
	if face_id != str(p.hid):
		face_id = str(p.hid)
		face = load(Result.face(face_id))
	# portrait
	var sh := Vector2(sin(tt * 71.0), cos(tt * 93.0)) * 7.0 * jolt * jolt
	c.draw_set_transform(sh)
	var at := Vector2(52, 82 + 3.0 * sin(hurt * PI))
	var rc: Color = Tok.role_color(p.role())
	c.draw_circle(at + Vector2(0, 3), 55.0, Color(INK, 0.6))
	c.draw_circle(at, 55.0, plate.lerp(Color.WHITE, 0.6 * hurt))
	c.draw_circle(at, 52.0, rc.darkened(0.05).lerp(Color.WHITE, 0.6 * hurt))
	c.draw_circle(at, 49.0, rc.darkened(0.62))
	c.draw_arc(at, 55.5, -PI * 0.95, -PI * 0.05, 30, Color(1, 1, 1, 0.30), 1.6, true)
	disc(c, at + Vector2(0, 0), 49.0, face, Vector2(0.02, 0.0), Vector2(0.98, 0.96))
	if hurt > 0.0:
		c.draw_circle(at, 49.0, Color(1.0, 0.12, 0.16, 0.55 * hurt))
	c.draw_circle(at + Vector2(-38, 36), 15.0, plate)
	c.draw_circle(at + Vector2(-38, 36), 12.5, rc)
	Art.draw_role(c, at + Vector2(-38, 36), 7.0, p.role(), INK if rc.get_luminance() > 0.4 else Color.WHITE)
	# life and mana
	var k: float = clampf(p.hp / p.max_hp, 0.0, 1.0)
	var bx := 112.0
	var bw := 402.0
	metal(c, PackedVector2Array([Vector2(bx - 4 + 9.8, 8), Vector2(bx + bw + 4, 8), Vector2(bx + bw + 4 - 9.8, 36), Vector2(bx - 4, 36)]), Color(plate, 0.94), 8, 36)
	c.draw_line(Vector2(bx + 6, 8), Vector2(bx + bw + 4, 8), Color(1, 1, 1, 0.28), 1.2, true)
	slab(c, Rect2(bx, 11, bw, 22), well)
	slab(c, Rect2(bx, 11, bw * chip, 22), Color.WHITE)
	var hc: Color = Color("56dc86") if k > 0.35 else Color("f5cf3a") if k > 0.2 else Color("ff4a52").lerp(Color("ff9a9a"), 0.5 + 0.5 * sin(tt * 9.0))
	slab(c, Rect2(bx, 11, bw * k, 22), hc.darkened(0.10))
	slab(c, Rect2(bx + 4.4, 11, maxf(0.0, bw * k - 4.4), 10), hc.lightened(0.20))
	stripes(c, Rect2(bx, 11, bw * k, 22), Color(1, 1, 1, 0.055), tt * 10.0, 26.0)
	if mend > 0.0:
		var mx: float = bw * k * (1.0 - mend)
		slab(c, Rect2(bx + maxf(0.0, mx - 46.0), 11, minf(bw * k, 92.0), 22), Color(1, 1, 1, 0.55 * mend))
	if hurt > 0.0:
		slab(c, Rect2(bx, 11, bw, 22), Color(1, 1, 1, 0.45 * hurt * hurt))
	if p.barrier > 0.0:
		var w: float = minf(bw * 0.6, bw * p.barrier / p.max_hp)
		slab(c, Rect2(bx + minf(bw * k, bw - w), 11, w, 22), Color(0.92, 0.95, 1.0, 0.85))
		stripes(c, Rect2(bx + minf(bw * k, bw - w), 11, w, 22), Color(0.55, 0.66, 0.85, 0.45), tt * 26.0, 12.0)
	var f: Font = Tok.pixel
	c.draw_string_outline(f, Vector2(bx, 28), "%d / %d" % [int(p.hp), int(p.max_hp)], HORIZONTAL_ALIGNMENT_CENTER, bw, 16, 5, Color(INK, 0.9))
	c.draw_string(f, Vector2(bx, 28), "%d / %d" % [int(p.hp), int(p.max_hp)], HORIZONTAL_ALIGNMENT_CENTER, bw, 16, OVER)
	slab(c, Rect2(bx - 8, 37, bw + 4, 11), Color(plate, 0.94))
	slab(c, Rect2(bx - 5, 39, bw - 2, 7), well)
	slab(c, Rect2(bx - 5, 39, (bw - 2) * clampf(p.mana / p.mana_max, 0.0, 1.0), 7), Color("4f8dff"))
	if dry > 0.0:
		var f2: float = 0.5 + 0.5 * sin(tt * 26.0)
		slab(c, Rect2(bx - 8, 37, bw + 4, 11), Color(1.0, 0.25, 0.30, minf(1.0, dry * 1.6) * (0.35 + 0.65 * f2)))
	c.draw_set_transform(Vector2.ZERO)
	# skills: where the old tiles were, so their tooltips still answer
	for s in ["w", "q", "e", "r"]:
		_tile(c, p, s, _tile_rect(s))
	var cc: String = p.cc_word() if not p.dead else ""
	if cc != "":                    # controlled: a band across the tiles says what it is and how long
		var left: float = maxf(p.stun, p.silence)
		for b in ["taunt", "banish"]:
			if p.has_buff(b):
				left = maxf(left, float(p.buffs[b]["t"]))
		slab(c, Rect2(104, 74, 410, 32), Color(0.78, 0.10, 0.20, 0.92))
		stripes(c, Rect2(104, 74, 410, 32), Color(0, 0, 0, 0.16), tt * 40.0, 20.0)
		c.draw_string(Tok.pixel, Vector2(104, 98), "%s · %.1f 秒" % ["在星界" if p.has_buff("banish") and p.stun <= 0.0 and p.silence <= 0.0 else "被" + cc, left], HORIZONTAL_ALIGNMENT_CENTER, 410, 21, Color.WHITE)
	for q in bits:
		var u: float = q["t"] / q["life"]
		var v: Vector2 = (q["v"] as Vector2).normalized() * q["s"] * 1.8
		var nn := v.orthogonal() * 0.28
		var b: Vector2 = q["p"]
		if v.length_squared() > 0.5:
			c.draw_colored_polygon(PackedVector2Array([b - v, b + nn, b + v, b - nn]), Color(q["col"], 1.0 - u * u))
	for q in pops:
		var u: float = q["t"] / 1.2
		preload("res://ui/fine/num.gd").draw(c, q["p"] + Vector2(0, -16.0 * (1.0 - pow(1.0 - u, 3.0))), q["text"], q["size"], q["col"], clampf((1.0 - u) * 3.5, 0.0, 1.0), 1.0 + 0.8 * pow(maxf(0.0, 1.0 - q["t"] / 0.14), 2.0))

func _tile(c: Control, p, s: String, r: Rect2) -> void:
	var on: bool = p.sdef[s]["type"] != "passive"
	var cd: float = float(p.cds.get(s, 0.0)) if on else 0.0
	var cost: float = p.sv(s, "mana") if on else 0.0
	var poor: bool = on and p.mana < cost
	var held: bool = hd.inp.targeting == s
	var g: float = -5.0 * float(press[s]) + 3.0 * sin(float(ready_t[s]) * PI) + (3.0 if held else 0.0)
	r = r.grow(g)
	if s == "r":
		r.position.y -= 6.0
	var nay: float = no[s]
	r.position.x += sin(tt * 62.0) * 5.0 * nay
	r.position.y -= 7.0 * sin(clampf(float(kick[s]) / 0.24, 0.0, 1.0) * PI)
	var tex: Texture2D = gm.TEX[p.def["icons"][s]]
	c.draw_style_box(hd._dsb(Color(plate.lerp(Color.WHITE, 0.20), 0.94), 18), r.grow(4))
	c.draw_style_box(hd._dsb(Color(plate, 0.96), 17), Rect2(r.position - Vector2(4, 2.4), r.size + Vector2(8, 6.4)))
	if held:
		c.draw_style_box(hd._dsb(P.FLAME, 18), r.grow(4))
	if s == "r" and cd <= 0.0 and not poor:                      # the ultimate is ready: it breathes
		var b: float = 0.5 + 0.5 * sin(tt * 3.4)
		for i in 3:
			c.draw_style_box(hd._dsb(Color(P.FLAME, snappedf((0.10 + 0.08 * b) / (i + 1), 0.01)), 20 + i * 5), r.grow(8.0 + i * 5.0 + 3.0 * b))
		c.draw_style_box(hd._dsb(P.FLAME.darkened(0.35), 18), r.grow(5))
		for i in 2:                                               # two sparks of light chase each other round the frame
			_runner(c, r.grow(3.5), fposmod(tt * 0.55 + 0.5 * i, 1.0), P.FLAME)
	var tint := Color.WHITE
	if poor:
		tint = Color(0.42, 0.50, 0.95)
	if p.silence > 0.0 and on:
		tint = Color(0.62, 0.40, 0.85)
	c.draw_texture_rect(tex, r, false, tint)
	if cd > 0.0:
		var fr: float = clampf(cd / maxf(p.skill_cd(s), 0.01), 0.0, 1.0)
		var o := r.get_center()
		var pts := PackedVector2Array([o])
		var n: int = maxi(2, int(40 * fr))
		for i in n + 1:                                          # the clock hand: what is still dark runs back to twelve
			var a: float = -PI / 2 - TAU * fr * (1.0 - float(i) / n)
			var v := Vector2.from_angle(a)
			v *= (r.size.x * 0.5 - 1.0) / maxf(absf(v.x), absf(v.y))
			pts.append(o + v)
		c.draw_colored_polygon(pts, Color(0.05, 0.03, 0.14, 0.74))
		var t: String = str(int(ceil(cd))) if cd >= 1.0 else "%.1f" % cd
		c.draw_string_outline(Tok.pixel, Vector2(r.position.x, o.y + 10), t, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 28, 7, Color(INK, 0.95))
		c.draw_string(Tok.pixel, Vector2(r.position.x, o.y + 10), t, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 28, OVER)
	var sg: float = float(sheen[s]) / 0.45                    # it is back: a band of light runs over it
	if sg < 1.0:
		var sx: float = r.position.x - 24.0 + (r.size.x + 48.0) * sg
		for q in [[20.0, 0.30], [9.0, 0.60]]:
			var x0: float = clampf(sx - q[0], r.position.x + 3.0, r.end.x - 3.0)
			var x1: float = clampf(sx + q[0], r.position.x + 3.0, r.end.x - 3.0)
			if x1 > x0 + 1.0:
				c.draw_rect(Rect2(x0, r.position.y + 3.0, x1 - x0, r.size.y - 6.0), Color(1, 1, 1, q[1]))
	var kt2: float = float(kick[s]) / 0.34                    # it was cast: the frame bursts outwards
	if kt2 < 1.0:
		for e in [[1.0, 3.0], [0.55, 2.0]]:
			var gr: float = (34.0 if s == "r" else 22.0) * (1.0 - pow(1.0 - kt2, 3.0)) * e[0]
			var rr := r.grow(gr + 4.0)
			c.draw_polyline(_round_path(rr, 20.0), Color(P.FLAME, pow(1.0 - kt2, 1.4)), e[1], true)
		if kt2 < 0.35:
			c.draw_style_box(hd._dsb(Color(1, 1, 1, snappedf(0.8 * (1.0 - kt2 / 0.35), 0.05)), 14), r)
	if nay > 0.0:
		c.draw_style_box(hd._dsb(Color(1.0, 0.12, 0.18, snappedf(0.50 * nay, 0.05)), 14), r)
		c.draw_polyline(_round_path(r.grow(3.0), 17.0), Color(1.0, 0.25, 0.30, nay), 3.0, true)
	var rt: float = ready_t[s]
	if rt > 0.0:
		c.draw_style_box(hd._dsb(Color(1, 1, 1, snappedf(0.75 * rt, 0.05)), 14), r)
	# the key on the lower edge
	var kt: String = "被动" if not on else "右键" if s == "w" else s.to_upper()
	var w: float = 40.0 if kt.length() > 1 else 26.0
	var kr := Rect2(r.get_center().x - w / 2, r.end.y - 9, w, 20)
	c.draw_style_box(hd._dsb(P.FLAME if held or (s == "r" and on and cd <= 0.0 and not poor) else ink if on else inks.lerp(plate, 0.25), 10), kr)
	c.draw_string(Tok.pixel, kr.position + Vector2(0, 15), kt, HORIZONTAL_ALIGNMENT_CENTER, w, 14, plate)

static func _round_path(r: Rect2, rad: float) -> PackedVector2Array:
	var o := PackedVector2Array()
	rad = minf(rad, minf(r.size.x, r.size.y) * 0.5)
	for q in [[Vector2(r.end.x - rad, r.position.y + rad), -PI / 2], [r.end - Vector2(rad, rad), 0.0], [Vector2(r.position.x + rad, r.end.y - rad), PI / 2], [r.position + Vector2(rad, rad), PI]]:
		for i in 7:
			o.append((q[0] as Vector2) + Vector2.from_angle(float(q[1]) + PI / 2 * i / 6.0) * rad)
	o.append(o[0])
	return o

## a piece of light that runs along the frame; u = where its head is, 0..1
static func _runner(c: CanvasItem, r: Rect2, u: float, col: Color) -> void:
	var path := _round_path(r, 17.0)
	var len := 0.0
	var acc := PackedFloat32Array([0.0])
	for i in range(1, path.size()):
		len += path[i].distance_to(path[i - 1])
		acc.append(len)
	var at := func(x: float) -> Vector2:
		x = fposmod(x, len)
		for i in range(1, acc.size()):
			if x <= acc[i]:
				return path[i - 1].lerp(path[i], (x - acc[i - 1]) / maxf(0.01, acc[i] - acc[i - 1]))
		return path[0]
	var pts := PackedVector2Array()
	var cs := PackedColorArray()
	for i in 14:
		pts.append(at.call(u * len - len * 0.24 * (1.0 - i / 13.0)))
		cs.append(Color(col.lerp(Color.WHITE, i / 13.0), i / 13.0))
	c.draw_polyline_colors(pts, cs, 4.0, true)

# ============================================================ the score
func top(o: Control) -> void:
	var r = gm.rounds
	var w := 660.0
	var cx: float = w / 2
	var f: Font = P.lean()
	for tm in 2:
		var col: Color = TokW.side(tm, gm.viewer_team())
		var sg: float = -1.0 if tm == 0 else 1.0
		var a := Vector2(cx + sg * 62.0, 4)
		o.draw_polygon(PackedVector2Array([a, a + Vector2(sg * 262, 0), a + Vector2(sg * 238, 40), a + Vector2(sg * 14, 40)]), PackedColorArray([col, Color(col, 0.0), Color(col, 0.0), col.darkened(0.16)]))
		var nm: String = hd._short(gm.team_names[tm])
		var fs := 21
		while fs > 14 and f.get_string_size(nm, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > 150.0:
			fs -= 1
		var nw: float = f.get_string_size(nm, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		var mid: float = cx + sg * maxf(154.0, 132.0 + nw * 0.5)          # a long name grows outwards, never under the score
		o.draw_string_outline(f, Vector2(mid - nw * 0.5, 32), nm, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 6, Color(INK, 0.55))
		o.draw_string(f, Vector2(mid - nw * 0.5, 32), nm, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, OVER)
		if r.obj.scored:
			for i in r.history.size():
				o.draw_string_outline(Tok.pixel, Vector2(cx + sg * (92.0 + i * 34.0) - 15.0, 60), str(int(r.history[i]["points"][tm])), HORIZONTAL_ALIGNMENT_CENTER, 30, 16, 5, INK)
				o.draw_string(Tok.pixel, Vector2(cx + sg * (92.0 + i * 34.0) - 15.0, 60), str(int(r.history[i]["points"][tm])), HORIZONTAL_ALIGNMENT_CENTER, 30, 16, OVER)
		else:
			for i in int(r.to_win):
				var q := Vector2(cx + sg * (112.0 + i * 20.0), 55)
				var won: bool = i < int(r.score[tm])
				for z in [[8.5, Color(INK, 0.9)], [6.0, col.lightened(0.25) if won else Color(1, 1, 1, 0.20)]]:
					o.draw_colored_polygon(PackedVector2Array([q + Vector2(0, -z[0]), q + Vector2(z[0], 0), q + Vector2(0, z[0]), q + Vector2(-z[0], 0)]), z[1])
	metal(o, PackedVector2Array([Vector2(cx - 122, 0), Vector2(cx + 122, 0), Vector2(cx + 94, 56), Vector2(cx - 94, 56)]), Color(plate, 0.96), 0, 70)
	var secs: float = maxf(0.0, r.time_left())
	var close: bool = secs < 10.5 and r.phase == "live"
	if close:                                   # the last ten seconds: the foot of the plate becomes a warning tape that burns down
		var red := Color("ff4a52")
		o.draw_colored_polygon(PackedVector2Array([Vector2(cx - 122, 0), Vector2(cx + 122, 0), Vector2(cx + 94, 56), Vector2(cx - 94, 56)]), Color(red, 0.30 * tick))
		var ww: float = 190.0 * clampf(secs / 10.0, 0.0, 1.0)
		slab(o, Rect2(cx - 95, 56, 190, 7), plate)
		slab(o, Rect2(cx - ww * 0.5, 56, ww, 7), red)
		stripes(o, Rect2(cx - ww * 0.5, 56, ww, 7), Color(plate, 0.9), tt * 30.0, 12.0)
	else:
		o.draw_colored_polygon(PackedVector2Array([Vector2(cx - 94, 56), Vector2(cx + 94, 56), Vector2(cx + 92, 59.5), Vector2(cx - 92, 59.5)]), P.FLAME)
		var gx: float = cx - 110.0 + 220.0 * fposmod(tt * 0.35, 1.0)
		o.draw_line(Vector2(maxf(cx - 92, gx - 14), 57.6), Vector2(minf(cx + 92, gx + 14), 57.6), Color(1, 1, 1, 0.9 if absf(gx - cx) < 92 else 0.0), 2.4)
	for tm in 2:
		var x: float = cx - 112.0 if tm == 0 else cx + 56.0
		var st: float = clampf(1.0 - float(score_t[tm]) / 0.6, 0.0, 1.0)          # a point: the figure jumps, its field flashes
		if st > 0.0:
			var cc: Color = TokW.side(tm, gm.viewer_team())
			o.draw_colored_polygon(PackedVector2Array([Vector2(cx - 122, 0), Vector2(cx - 52, 0), Vector2(cx - 52, 56), Vector2(cx - 94, 56)]) if tm == 0 else PackedVector2Array([Vector2(cx + 52, 0), Vector2(cx + 122, 0), Vector2(cx + 94, 56), Vector2(cx + 52, 56)]), Color(cc.lerp(Color.WHITE, st), 0.85 * st))
			var z: float = 1.0 + 0.9 * st * st
			o.draw_set_transform(Vector2(x + 28, 27) * (1.0 - z), 0.0, Vector2.ONE * z)
		var three: bool = int(r.score[tm]) >= 100          # 移动据点 counts to 150
		o.draw_string(f, Vector2(x - (4.0 if three else 0.0), 37 if three else 41), str(int(r.score[tm])), HORIZONTAL_ALIGNMENT_CENTER, 64 if three else 56, 29 if three else 40, TokW.side(tm, gm.viewer_team()).lightened(0.10) if not bool(P.skin()["light"]) else [Color("1177D6"), Color("DE3F55")][0 if tm == gm.viewer_team() else 1])
		o.draw_set_transform(Vector2.ZERO)
	var left: float = maxf(0.0, r.time_left())
	var hot: bool = left < 10.5 and r.phase == "live"
	o.draw_string(Tok.pixel, Vector2(cx - 60, 30), hd._fmt(left), HORIZONTAL_ALIGNMENT_CENTER, 120, 27 + (int(9.0 * tick) if hot else 0), (Color("ff6a6a") if not bool(P.skin()["light"]) else Color("d9162f")) if hot else ink)
	o.draw_string(Tok.sans, Vector2(cx - 60, 48), "加时" if r.obj.scored and r.obj.overtime else "第 %d %s" % [int(r.round_n), r.obj.unit_word()], HORIZONTAL_ALIGNMENT_CENTER, 120, 13, inks)
	if gm.vw != null and gm.vw.mv != null:
		gm.vw.mv.bar(o, cx, 70.0)
	elif r.phase == "live" and r.obj.is_open() and r.obj.id != "cart":
		for tm in 2:
			var c: Color = TokW.side(tm, gm.viewer_team())
			var k: float = clampf(r.obj.progress(tm), 0.0, 1.0)
			var sg2: float = -1.0 if tm == 0 else 1.0
			var bar := func(len: float, y0: float, h: float, cc: Color) -> void:
				var q := Vector2(cx + sg2 * 5.0, y0)
				o.draw_colored_polygon(PackedVector2Array([q, q + Vector2(sg2 * len, 0), q + Vector2(sg2 * (len - h * 0.5), h), q + Vector2(-sg2 * h * 0.5 * 0.0, h)]), cc)
			bar.call(176.0, 66.0, 14.0, Color(INK, 0.85))
			if k > 0.02:
				bar.call(maxf(10.0, 172.0 * k), 68.0, 10.0, c.lerp(Color.WHITE, 0.35 * (0.5 + 0.5 * sin(tt * 12.0)) if k > 0.7 else 0.0))
				var ln: float = maxf(10.0, 172.0 * k)          # stripes run towards the goal while somebody holds it
				var i0: float = fposmod(tt * 34.0, 14.0)
				while i0 < ln - 12.0:
					var x0: float = cx + sg2 * (5.0 + i0)
					o.draw_colored_polygon(PackedVector2Array([Vector2(x0 + sg2 * 5.0, 68), Vector2(x0 + sg2 * 11.0, 68), Vector2(x0 + sg2 * 6.0, 78), Vector2(x0, 78)]), Color(0, 0, 0, 0.22))
					i0 += 14.0
				var head: float = cx + sg2 * (5.0 + ln)
				o.draw_line(Vector2(head, 66), Vector2(head - sg2 * 5.0, 80), Color(1, 1, 1, 0.9), 3.0, true)
	elif r.phase == "live" and r.obj.id == "cart" and r.obj.is_open():
		hd._draw_cart_bar(o, cx, 68.0)

# ============================================================ words
func announce(text: String, col: Color, dur: float) -> void:
	col = P.Skins.now(TokW.snap_color(col))
	if col == Tok.WARN or col == Tok.AMBER:
		col = P.FLAME
	for old in hd.banner_box.get_children():
		old.queue_free()
	var box := Control.new()
	box.position = Vector2(-300, 26)
	box.size = Vector2(600, 84)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hd.banner_box.add_child(box)
	var w: float = clampf(P.lean().get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 38).x + 130.0, 260.0, 600.0)
	var dark: bool = col.get_luminance() < 0.50
	var tape := P.Paint.new(func(c: Control) -> void:          # two tapes of the theme cross behind it
		var u: float = clampf(c.t / 0.26, 0.0, 1.0)
		u = 1.0 - pow(1.0 - u, 3.0)
		var ww: float = 760.0 * u
		slab(c, Rect2(300 - ww * 0.5, 30, ww, 24), Color(plate, 0.80))
		stripes(c, Rect2(300 - ww * 0.5, 30, ww, 4), Color(P.FLAME, 0.95), c.t * 60.0, 14.0)
		stripes(c, Rect2(300 - ww * 0.5, 50, ww, 4), Color(P.FLAME, 0.95), -c.t * 60.0, 14.0), true)
	tape.size = box.size
	box.add_child(tape)
	var band := P.brush(box, Rect2(300 - w / 2, 6, w, 70), col.darkened(0.12), "band")
	var l := P.text(box, text, 38, P.ON if col == P.FLAME else OVER if dark else INK, Vector2(0, 14), 600, HORIZONTAL_ALIGNMENT_CENTER, true)
	if l.get_theme_color("font_color").get_luminance() > 0.5:
		l.add_theme_constant_override("outline_size", 8)
		l.add_theme_color_override("font_outline_color", Color(col.darkened(0.6), 0.55))
	box.pivot_offset = Vector2(300, 42)
	if M.ok():
		band.pivot_offset = Vector2(0, 35)
		band.scale.x = 0.0
		band.create_tween().tween_property(band, "scale:x", 1.0, 0.22).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		l.pivot_offset = Vector2(300, 27)
		l.scale = Vector2.ONE * 2.1
		l.modulate.a = 0.0
		var t2 := l.create_tween().set_parallel()
		t2.tween_property(l, "modulate:a", 1.0, 0.08).set_delay(0.08)
		t2.tween_property(l, "scale", Vector2.ONE, 0.16).set_delay(0.08).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_IN)
		_sfx("ui_swipe", 0.9, -12.0)
		box.get_tree().create_timer(0.23).timeout.connect(func() -> void:
			if is_instance_valid(box) and hd.app != null and hd.app.feel != null:
				hd.app.feel.burst(box.get_global_transform() * Vector2(300 - w * 0.5 + 24, 42), false, col)
				hd.app.feel.burst(box.get_global_transform() * Vector2(300 + w * 0.5 - 24, 42), false, col))
	var tw := box.create_tween()
	tw.tween_interval(maxf(dur, 1.4))
	tw.tween_property(box, "modulate:a", 0.0, 0.25)
	tw.parallel().tween_property(box, "position:y", 6.0, 0.25).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_CUBIC)
	tw.tween_callback(box.queue_free)

## the end of a map, over the fight: the word on its brush stroke, what comes next under it
var end_box: Control
func ended(win: bool) -> void:
	clear_end()
	(hd.end_dim.get_child(0) as Control).visible = false
	end_box = Control.new()
	end_box.set_anchors_preset(Control.PRESET_CENTER)
	end_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hd.end_dim.add_child(end_box)
	var col: Color = P.skin()["win" if win else "lose"]["band"]
	var band := P.brush(end_box, Rect2(-330, -262, 660, 170), col, "band")
	band.rotation = -0.03
	var l := P.text(end_box, "胜利" if win else "惜败", 128, P.skin()["win" if win else "lose"]["band_on"], Vector2(-330, -268), 660, HORIZONTAL_ALIGNMENT_CENTER, true)
	l.size = Vector2(660, 170)
	if M.ok():
		band.scale.x = 0.0
		band.create_tween().tween_property(band, "scale:x", 1.0, 0.28).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		l.pivot_offset = Vector2(330, 85)
		l.scale = Vector2.ONE * 2.0
		l.modulate.a = 0.0
		var tw := l.create_tween().set_parallel()
		tw.tween_property(l, "modulate:a", 1.0, 0.08).set_delay(0.12)
		tw.tween_property(l, "scale", Vector2.ONE, 0.26).set_delay(0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

## a free match has no result page: everything is on its last card
const Table := preload("res://ui/fine/stats_table.gd")
func numbers() -> void:
	if end_box == null or gm.rounds == null:
		return
	var rows := Table.rows_of(gm)
	var h: float = Table.height(rows.size())
	for c in end_box.get_children():                # the word moves up to make room
		(c as Control).position.y -= 86.0
		(c as Control).scale = (c as Control).scale
	var line := "%s   %s  %d : %d  %s   用时 %s" % ["总分" if gm.rounds.obj.scored else "回合", gm.team_names[0], gm.rounds.score[0], gm.rounds.score[1], gm.team_names[1], hd._fmt(gm.t)]
	P.text(end_box, line, 18, Tok.T1, Vector2(-400, -166), 800, HORIZONTAL_ALIGNMENT_CENTER)
	var pane: Color = P.s("glass")
	pane.a = 0.96
	P.glass(end_box, Rect2(-600, -132, 1200, h + 22), pane)
	Table.build(end_box, Vector2(-Table.W * 0.5, -122), rows, [gm.team_names[0], gm.team_names[1]], [Tok.side(0, gm.viewer_team()), Tok.side(1, gm.viewer_team())], gm.TEX)
	P.text(end_box, "[ R 再来一局    Esc 返回菜单 ]", 16, Tok.T2, Vector2(-400, -132 + h + 34), 800, HORIZONTAL_ALIGNMENT_CENTER)
	M.slide(end_box, 0, Vector2(0, 30), 0.0)

func clear_end() -> void:
	if end_box != null and is_instance_valid(end_box):
		end_box.queue_free()
	end_box = null

# ============================================================ the map in the corner: the painted ground itself
var map_tex: Texture2D
var map_id := ""
func minimap(m: Control, c: Vector2, k: float) -> bool:
	if map_id != str(gm.map_id):
		map_id = str(gm.map_id)
		var p := "res://art/hero3d/floor_%s.webp" % map_id
		map_tex = load(p) if ResourceLoader.exists(p) else null
	if map_tex == null:
		return false
	if gm.terrain != null and gm.terrain.field != Vector2.ZERO:          # a long map: a plate of its shape, the picture shows a metre more on every side
		var F: Vector2 = gm.terrain.field * k
		var pad: float = 100.0 / float(Maps.MAPS[map_id]["field"].x) * F.x
		m.draw_rect(Rect2(c - F, F * 2.0).grow(6.0), Color(INK, 0.6))
		m.draw_rect(Rect2(c - F, F * 2.0).grow(4.0), plate)
		var pic: Vector2 = map_tex.get_size()
		var cut: Vector2 = pic * 0.5 * Vector2(pad / (F.x + pad), pad / (F.y + pad))
		m.draw_texture_rect_region(map_tex, Rect2(c - F, F * 2.0), Rect2(cut, pic - cut * 2.0), Color(0.72, 0.72, 0.74))
		return true
	m.draw_circle(c + Vector2(0, 3), 92.0, Color(INK, 0.6))
	m.draw_circle(c, 92.0, plate)
	m.draw_circle(c, 88.5, INK)
	var rr: float = gm.C.ARENA_R * k
	var u: float = 12.5 / 13.0 * 0.5
	disc(m, c, minf(rr, 88.0), map_tex, Vector2(0.5 - u, 0.5 - u), Vector2(0.5 + u, 0.5 + u), Color(0.72, 0.72, 0.74))
	return true
