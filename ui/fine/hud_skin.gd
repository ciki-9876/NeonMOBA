extends RefCounted
## The HUD of the new look (样片): no boxes. A dark breath of air along the lower edge, a round portrait, slanted bars, big skill
## tiles with a clock hand for the cooldown; above, two blades of colour with the score between them; words come with a brush.
## It draws over the old controls (they stay where they are, invisible, so tooltips and clicks work as before).
const P := preload("res://ui/fine/parts.gd")
const M := preload("res://ui/fine/motion.gd")
const Result := preload("res://ui/fine/result.gd")
const TokW := preload("res://ui/kit/tok_world.gd")
const INK := Color(0.055, 0.04, 0.15)          # behind words that lie on the fight itself, in every colour scheme
const OVER := Color("fff8f0")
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
	hd.hero_bar.self_modulate.a = 0.0
	hd.hero_bar.get_child(0).modulate.a = 0.0
	hd.hold_lbl.reparent(hd.hud)
	hd._place(hd.hold_lbl, Control.PRESET_CENTER_BOTTOM, -175, -212, 350, 28)
	hd.silence_icon.modulate.a = 0.0
	hd._place(hd.buff_lbl, Control.PRESET_CENTER_BOTTOM, -262, -182, 524, 26)
	hd.buff_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

func detach() -> void:
	dock.queue_free()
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
	dock.visible = hd.hero_bar.visible
	var k: float = clampf(p.hp / p.max_hp, 0.0, 1.0)
	if chip > k + 0.002:
		if chip - k > 0.01 and hurt <= 0.0:
			hurt = 1.0
		chip = maxf(k, chip - d * (0.15 + (chip - k) * 2.0))
	else:
		chip = k
	hurt = maxf(0.0, hurt - d * 4.0)
	for s in ["w", "q", "e", "r"]:
		var on: bool = p.sdef[s]["type"] != "passive"
		var cd: float = float(p.cds.get(s, 0.0)) if on else 0.0
		if cd <= 0.0 and float(cd_was.get(s, 0.0)) > 0.0:
			ready_t[s] = 1.0
		if cd > float(cd_was.get(s, 0.0)) + 0.5:
			press[s] = 1.0
		cd_was[s] = cd
		ready_t[s] = maxf(0.0, float(ready_t.get(s, 0.0)) - d * 2.2)
		press[s] = maxf(0.0, float(press.get(s, 0.0)) - d * 5.0)
	dock.queue_redraw()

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
	var at := Vector2(52, 82 + 3.0 * sin(hurt * PI))
	var rc: Color = Tok.role_color(p.role())
	c.draw_circle(at + Vector2(0, 3), 55.0, Color(INK, 0.6))
	c.draw_circle(at, 55.0, plate.lerp(Color.WHITE, 0.6 * hurt))
	c.draw_circle(at, 52.0, rc.darkened(0.05).lerp(Color.WHITE, 0.6 * hurt))
	c.draw_circle(at, 49.0, rc.darkened(0.62))
	disc(c, at + Vector2(0, 0), 49.0, face, Vector2(0.02, 0.0), Vector2(0.98, 0.96))
	c.draw_circle(at + Vector2(-38, 36), 15.0, plate)
	c.draw_circle(at + Vector2(-38, 36), 12.5, rc)
	Art.draw_role(c, at + Vector2(-38, 36), 7.0, p.role(), INK if rc.get_luminance() > 0.4 else Color.WHITE)
	# life and mana
	var k: float = clampf(p.hp / p.max_hp, 0.0, 1.0)
	var bx := 112.0
	var bw := 402.0
	slab(c, Rect2(bx - 4, 8, bw + 8, 28), Color(plate, 0.94))
	slab(c, Rect2(bx, 11, bw, 22), well)
	slab(c, Rect2(bx, 11, bw * chip, 22), Color.WHITE)
	var hc: Color = Color("56dc86") if k > 0.35 else Color("f5cf3a") if k > 0.2 else Color("ff5c62")
	slab(c, Rect2(bx, 11, bw * k, 22), hc.darkened(0.10))
	slab(c, Rect2(bx + 4.4, 11, maxf(0.0, bw * k - 4.4), 10), hc.lightened(0.20))
	if p.barrier > 0.0:
		var w: float = minf(bw * 0.6, bw * p.barrier / p.max_hp)
		slab(c, Rect2(bx + minf(bw * k, bw - w), 11, w, 22), Color(0.92, 0.95, 1.0, 0.85))
	var f: Font = Tok.pixel
	c.draw_string_outline(f, Vector2(bx, 28), "%d / %d" % [int(p.hp), int(p.max_hp)], HORIZONTAL_ALIGNMENT_CENTER, bw, 16, 5, Color(INK, 0.9))
	c.draw_string(f, Vector2(bx, 28), "%d / %d" % [int(p.hp), int(p.max_hp)], HORIZONTAL_ALIGNMENT_CENTER, bw, 16, OVER)
	slab(c, Rect2(bx - 8, 37, bw + 4, 11), Color(plate, 0.94))
	slab(c, Rect2(bx - 5, 39, bw - 2, 7), well)
	slab(c, Rect2(bx - 5, 39, (bw - 2) * clampf(p.mana / p.mana_max, 0.0, 1.0), 7), Color("4f8dff"))
	# skills: where the old tiles were, so their tooltips still answer
	for i in 4:
		var s: String = ["w", "q", "e", "r"][i]
		_tile(c, p, s, Rect2(106 + i * 103 + (4 if s != "r" else -2), 56, 66 if s != "r" else 76, 66 if s != "r" else 76))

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
	var tex: Texture2D = gm.TEX[p.def["icons"][s]]
	c.draw_style_box(hd._dsb(Color(plate, 0.94), 18), r.grow(4))
	if s == "r" and cd <= 0.0 and not poor:                      # the ultimate is ready: it breathes
		var b: float = 0.5 + 0.5 * sin(tt * 3.4)
		c.draw_style_box(hd._dsb(Color(P.FLAME, snappedf(0.45 + 0.55 * b, 0.05)), 18), r.grow(5))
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
	var rt: float = ready_t[s]
	if rt > 0.0:
		c.draw_style_box(hd._dsb(Color(1, 1, 1, snappedf(0.75 * rt, 0.05)), 14), r)
	# the key on the lower edge
	var kt: String = "被动" if not on else "右键" if s == "w" else s.to_upper()
	var w: float = 40.0 if kt.length() > 1 else 26.0
	var kr := Rect2(r.get_center().x - w / 2, r.end.y - 9, w, 20)
	c.draw_style_box(hd._dsb(ink if on else inks.lerp(plate, 0.25), 10), kr)
	c.draw_string(Tok.pixel, kr.position + Vector2(0, 15), kt, HORIZONTAL_ALIGNMENT_CENTER, w, 14, plate)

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
		o.draw_string_outline(f, Vector2(cx + sg * 150.0 - 80.0, 32), hd._short(gm.team_names[tm]), HORIZONTAL_ALIGNMENT_CENTER, 160, 21, 6, Color(INK, 0.55))
		o.draw_string(f, Vector2(cx + sg * 150.0 - 80.0, 32), hd._short(gm.team_names[tm]), HORIZONTAL_ALIGNMENT_CENTER, 160, 21, OVER)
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
	o.draw_colored_polygon(PackedVector2Array([Vector2(cx - 122, 0), Vector2(cx + 122, 0), Vector2(cx + 94, 56), Vector2(cx - 94, 56)]), Color(plate, 0.96))
	o.draw_colored_polygon(PackedVector2Array([Vector2(cx - 94, 56), Vector2(cx + 94, 56), Vector2(cx + 92, 59.5), Vector2(cx - 92, 59.5)]), P.FLAME)
	for tm in 2:
		var x: float = cx - 112.0 if tm == 0 else cx + 56.0
		o.draw_string(f, Vector2(x, 41), str(int(r.score[tm])), HORIZONTAL_ALIGNMENT_CENTER, 56, 40, TokW.side(tm, gm.viewer_team()).lightened(0.10) if not bool(P.skin()["light"]) else [Color("1177D6"), Color("DE3F55")][0 if tm == gm.viewer_team() else 1])
	var left: float = maxf(0.0, r.time_left())
	var hot: bool = left < 10.5 and r.phase == "live"
	o.draw_string(Tok.pixel, Vector2(cx - 60, 30), hd._fmt(left), HORIZONTAL_ALIGNMENT_CENTER, 120, 27 + (int(4.0 * (left - floorf(left))) if hot else 0), (Color("ff6a6a") if not bool(P.skin()["light"]) else Color("d9162f")) if hot else ink)
	o.draw_string(Tok.sans, Vector2(cx - 60, 48), "加时" if r.obj.scored and r.obj.overtime else "第 %d %s" % [int(r.round_n), r.obj.unit_word()], HORIZONTAL_ALIGNMENT_CENTER, 120, 13, inks)
	if r.phase == "live" and r.obj.is_open() and r.obj.id != "cart":
		for tm in 2:
			var c: Color = TokW.side(tm, gm.viewer_team())
			var k: float = clampf(r.obj.progress(tm), 0.0, 1.0)
			var sg2: float = -1.0 if tm == 0 else 1.0
			var bar := func(len: float, y0: float, h: float, cc: Color) -> void:
				var q := Vector2(cx + sg2 * 5.0, y0)
				o.draw_colored_polygon(PackedVector2Array([q, q + Vector2(sg2 * len, 0), q + Vector2(sg2 * (len - h * 0.5), h), q + Vector2(-sg2 * h * 0.5 * 0.0, h)]), cc)
			bar.call(176.0, 66.0, 14.0, Color(INK, 0.85))
			if k > 0.02:
				bar.call(maxf(10.0, 172.0 * k), 68.0, 10.0, c)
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
		l.scale = Vector2.ONE * 1.6
		l.modulate.a = 0.0
		var t2 := l.create_tween().set_parallel()
		t2.tween_property(l, "modulate:a", 1.0, 0.08).set_delay(0.08)
		t2.tween_property(l, "scale", Vector2.ONE, 0.22).set_delay(0.08).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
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
	var band := P.brush(end_box, Rect2(-330, -190, 660, 170), col, "band")
	band.rotation = -0.03
	var l := P.text(end_box, "胜利" if win else "惜败", 128, P.skin()["win" if win else "lose"]["band_on"], Vector2(-330, -196), 660, HORIZONTAL_ALIGNMENT_CENTER, true)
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
	m.draw_circle(c + Vector2(0, 3), 92.0, Color(INK, 0.6))
	m.draw_circle(c, 92.0, plate)
	m.draw_circle(c, 88.5, INK)
	var rr: float = 12.5 * 100.0 * k
	var u: float = 12.5 / 13.0 * 0.5
	disc(m, c, minf(rr, 88.0), map_tex, Vector2(0.5 - u, 0.5 - u), Vector2(0.5 + u, 0.5 + u), Color(0.60, 0.58, 0.78))
	return true
