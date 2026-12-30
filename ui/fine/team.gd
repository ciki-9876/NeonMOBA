extends RefCounted
## 战队页, new look (样片): the four of them stand on a stage; whoever is picked steps forward and the page is about him.
## One thing to look at, one panel to read. Everything the old page could do is still here, behind three tabs.
const S3 := preload("res://ui/fine/stage3.gd")
const P := preload("res://ui/fine/parts.gd")
const M := preload("res://ui/fine/motion.gd")
const World = preload("res://game/league/world.gd")
const Growth = preload("res://game/league/growth.gd")
const Coach = preload("res://game/league/coach.gd")
const Goals = preload("res://game/league/goals.gd")
const Training = preload("res://game/league/training.gd")
const Profiles = preload("res://game/profiles.gd")
const RunesDB = preload("res://game/runes_db.gd")
const HeroesDB = preload("res://heroes_db.gd")
const Rig := preload("res://toy/rig.gd")
const Cast := preload("res://toy/cast.gd")
const POSE := {"hero_pc": "pl_ash", "bear": "pl_cross", "rock": "pl_cross", "fish": "pl_ear", "mute": "pl_shy", "rin": "pl_cool"}
const HELLO := {"hero_pc": "pl_fist", "bear": "pl_nod", "rock": "pl_nod", "fish": "pl_wave", "mute": "pl_wave", "rin": "pl_nod"}
const GAPX := 1.02
const LOOK := 1.36                 # how far the camera looks past the four of them: they stand left of the panel

var pg                          # ui/pages.gd
var lg
var stage: S3
var who: Array = []             # player ids on the stage
var figs := {}
var page: Control
var back: Control
var nums: Control               # this season in numbers, upper left
var card: Control               # the name in the lower left corner
var panel: Control
var tags: Control
var tab := "attr"
var was := ""                   # what is on the screen: "player/tab"
var seen := false
var laid := 0.0                 # the height the page was laid out for
var host: PanelContainer        # what the stage fills (ui/apps/club.gd)

func build(body: Node) -> void:
	lg = pg.lg
	var w: Dictionary = lg.season["world"]
	var ids: Array = World.team(w, str(lg.season["human"]))["players"].duplicate()
	if not ids.has(pg.sel):
		pg.sel = str(ids[1]) if ids.size() > 1 else str(ids[0])
	_stage(ids)
	card = null
	panel = null
	page = Control.new()
	page.custom_minimum_size = Vector2(0, 470.0)
	laid = 0.0
	page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_child(page)
	var win: PanelContainer = host
	back = Control.new()
	back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	win.add_child(back)
	win.move_child(back, 0)
	var ws: StyleBox = win.get_theme_stylebox("panel")
	var pic := TextureRect.new()
	pic.texture = stage.get_texture()
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode = TextureRect.STRETCH_SCALE
	pic.set_anchors_preset(Control.PRESET_FULL_RECT)
	pic.offset_left = -ws.content_margin_left
	pic.offset_top = -ws.content_margin_top
	pic.offset_right = ws.content_margin_right
	pic.offset_bottom = ws.content_margin_bottom
	pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var rm := ShaderMaterial.new()
	var sh := Shader.new()
	sh.code = "shader_type canvas_item; uniform vec2 size = vec2(1200.0, 600.0); uniform vec3 n : source_color = vec3(0.0); uniform float k = 0.8; uniform float top = 0.45; void fragment() { vec4 c = texture(TEXTURE, UV); c.rgb = mix(c.rgb, n, top * smoothstep(0.20, 0.0, UV.y)); c.rgb = mix(c.rgb, n, k * smoothstep(0.60, 0.96, UV.y + 0.10 * (0.5 - UV.x))); COLOR = vec4(c.rgb, 1.0); }"
	rm.shader = sh
	rm.set_shader_parameter("n", P.skin()["team"]["vig"])
	rm.set_shader_parameter("k", P.skin()["team"]["vig_k"])
	rm.set_shader_parameter("top", 0.12 if bool(P.skin()["light"]) else 0.45)
	pic.material = rm
	back.add_child(pic)
	var b := back
	page.tree_exiting.connect(func() -> void:
		stage.render_target_update_mode = SubViewport.UPDATE_DISABLED
		if is_instance_valid(b):
			b.queue_free())
	stage.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	pic.resized.connect(func() -> void:
		rm.set_shader_parameter("size", pic.size)
		var k: float = clampf(1080.0 / maxf(1.0, pic.size.y), 1.0, minf(2.0, pic.get_viewport().get_screen_transform().get_scale().y))
		stage.size = Vector2i((pic.size * k).round())
		# a narrower window: the same four have to fit beside the panel
		var free: float = (pic.size.x - PW) / maxf(1.0, pic.size.x)
		stage.cam.fov = clampf(26.0 * 0.80 / maxf(0.2, free) * clampf(2.05 / (pic.size.x / maxf(1.0, pic.size.y)), 0.9, 1.35), 26.0, 40.0))
	tags = Control.new()
	tags.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tags.set_anchors_preset(Control.PRESET_FULL_RECT)
	page.add_child(tags)

func _fill() -> void:
	if page == null or not is_instance_valid(page) or card != null or page.size.x < 300.0:
		return
	_head()
	_tags()
	_show(not seen)
	seen = true

# ============================================================ the stage
func _stage(ids: Array) -> void:
	if stage == null or not is_instance_valid(stage):
		stage = S3.new()
		lg.root.add_child(stage)
		who = []
	stage.dress(P.skin()["team"])
	if who == ids:
		return
	for f in figs.values():
		(f.n as Node3D).queue_free()
	stage.figs = []
	figs = {}
	who = ids.duplicate()
	var w: Dictionary = lg.season["world"]
	for i in ids.size():
		var pid: String = str(ids[i])
		var rid: String = "p_" + pid
		var f
		if Rig.has(rid):
			f = stage.figure(rid, _spot(i), 0.0, str(POSE.get(pid, "pl_ash")))
		else:                                # everybody without a new figure yet: the toy he has today
			f = S3.Fig.new()
			f.id = pid
			f.n = Cast.make(pid if Cast.L.has(pid) else "gen_m%d" % (absi(hash(pid)) % 6))
			f.n.scale *= 1.25
			f.at = _spot(i)
			f.n.position = f.at
			stage.w3.add_child(f.n)
			stage.figs.append(f)
		f.tall = 1.62 * float(w["players"][pid].get("tall", 1.0))
		figs[pid] = f

func _spot(i: int) -> Vector3:
	var x: float = (i - (who.size() - 1) * 0.5) * GAPX
	return Vector3(x, 0, -0.55 + 0.10 * absf(i - (who.size() - 1) * 0.5))

## the page is exactly as tall as the window lets it be; when that changes, everything on it is laid out again
func _fit() -> void:
	if page == null or not is_instance_valid(page) or not page.is_inside_tree() or not is_instance_valid(host):
		return
	var room: float = floorf(host.size.y)
	if room > 200.0 and absf(page.custom_minimum_size.y - room) > 1.0:
		page.custom_minimum_size.y = room
		laid = 0.0
	if page.size.x > 300.0 and absf(page.size.y - room) < 2.0 and absf(laid - room) > 1.0:
		laid = room
		for c in page.get_children():
			if c != tags:
				c.queue_free()
		for c in tags.get_children():
			tags.remove_child(c)
			c.queue_free()
		card = null
		nums = null
		panel = null
		_fill()

func step(d: float) -> void:
	if lg == null or lg.season.is_empty() or stage == null or not is_instance_valid(stage) or stage.render_target_update_mode == SubViewport.UPDATE_DISABLED:
		return
	_fit()
	stage.step(d)
	if tags != null and is_instance_valid(tags):
		for c in tags.get_children():
			var pid: String = str(c.get_meta("pid", ""))
			if not figs.has(pid):
				continue
			var f = figs[pid]
			var full: Control = back.get_child(0)
			var o: Vector2 = full.global_position - page.global_position
			var s2: Vector2 = full.size
			var foot: Vector2 = o + stage.at_screen(f.n.position, s2)
			var top: Vector2 = o + stage.at_screen(f.n.position + Vector3(0, 1.62, 0), s2)
			var hh: float = foot.y - top.y
			c.position = Vector2(foot.x - hh * 0.32, top.y)
			c.size = Vector2(hh * 0.64, hh + 44.0)
		_spread()

## the names over the heads: level with their owner when there is room, else pushed apart; never closer than 12 px to each other, 16 px to
## the panel on the right
func _spread() -> void:
	var list := []
	for c in tags.get_children():
		var t := c.get_child(0) as Control
		if t.visible:
			list.append([c.position.x + c.size.x * 0.5, t, c])
	list.sort_custom(func(a, b): return a[0] < b[0])
	var lim: float = page.size.x - PW - EDGE - 22.0
	for i in range(list.size() - 1, -1, -1):
		var w: float = (list[i][1] as Control).size.x
		var x: float = minf(list[i][0] - w * 0.5, lim - w)
		lim = x - 24.0
		(list[i][1] as Control).position = Vector2(x - (list[i][2] as Control).position.x, -54.0)

# ============================================================ what is written over it
## what is marked here has the colour of the club's pages. Yellow is kept for the one thing to do (somebody to coach us)
## how far the other three step back: on the pale stage the haze is white, a little of it is enough
static func away() -> float:
	return 0.24 if Tok.BG1.get_luminance() > 0.5 else 0.62

static func hue() -> Color:
	return Tok.SUPPORT

## how the one in front has played this season: three numbers in the free corner
func _season_of(anim: bool) -> void:
	if nums != null and is_instance_valid(nums):
		nums.queue_free()
	nums = Control.new()
	nums.position = Vector2(20, 16)
	nums.mouse_filter = Control.MOUSE_FILTER_IGNORE
	page.add_child(nums)
	var st: Dictionary = lg.apps["web"]._stats_of(str(pg.sel))
	var rows := [["–", "KDA"], ["–", "场均击倒"], ["–", "场均伤害"]]
	if not st.is_empty():
		var n := maxf(1.0, float(st["maps"]))
		rows = [["%.1f" % float(st["kda"]), "KDA"], ["%.1f" % (float(st["k"]) / n), "场均击倒"], [preload("res://ui/apps/ak.gd").money(int(float(st["dmg"]) / n)), "场均伤害"]]
	P.text(nums, "本赛季", 12, P.SOFT, Vector2(0, 0))
	for i in 3:
		P.text(nums, rows[i][0], 20, P.PALE, Vector2(i * 84, 18), 0, HORIZONTAL_ALIGNMENT_LEFT, true)
		P.text(nums, rows[i][1], 12, P.SOFT, Vector2(i * 84, 44))
	if anim:
		M.slide(nums, 0, Vector2(-30, 0))

func _head() -> void:
	var at := Rect2(minf(392.0, page.size.x - PW - 220.0), page.size.y - 46, 188, 34)
	var st := Coach.of(lg.season["world"], str(lg.season["human"]))
	if st.is_empty():
		var c := preload("res://ui/apps/ak.gd").btn(page, "主教练空缺，去请一位", pg._go_coach, "go", at.size.x, 36)
		c.position = at.position
		c.tooltip_text = "没有主教练：比赛能力 -0.4，训练 ×0.85"
	else:
		var b: Dictionary = Coach.block(st)
		var tip := []
		for k in Coach.ATTRS:
			tip.append("%s %d" % [Coach.ATTR_NAMES[k], int(b.get(k, 10))])
		for sk in b.get("skills", []):
			tip.append("%s：%s" % [Coach.SKILLS[sk]["name"], Coach.SKILLS[sk]["desc"]])
		var c2 := P.pill(page, "主教练 %s" % str(st["name"]), at, pg._go_coach, false, P.PALE)
		c2.tooltip_text = "\n".join(PackedStringArray(tip))

func _tags() -> void:
	for pid in who:
		var p: Dictionary = lg.season["world"]["players"][pid]
		var b := Button.new()
		b.flat = true
		b.set_meta("pid", str(pid))
		b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		b.focus_mode = Control.FOCUS_NONE
		for st in ["normal", "hover", "pressed", "focus"]:
			b.add_theme_stylebox_override(st, StyleBoxEmpty.new())
		b.pressed.connect(pick.bind(str(pid)))
		b.mouse_entered.connect(func() -> void: figs[str(pid)].dim_to = 0.0 if str(pid) == pg.sel else 0.18)
		b.mouse_exited.connect(func() -> void: figs[str(pid)].dim_to = 0.0 if str(pid) == pg.sel else away())
		tags.add_child(b)
		var f: Font = Tok.sans if Tok.sans != null else ThemeDB.fallback_font
		var nw: float = f.get_string_size(str(p["name"]), HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
		var t := Control.new()                  # two lines: who, and how good
		t.size = Vector2(maxf(48.0, nw + 26.0), 46)
		t.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(t)
		var pl := Panel.new()                   # one plate for all of them, whatever is behind
		var ps := StyleBoxFlat.new()
		ps.bg_color = Color(P.s("plate"), 0.72)
		ps.set_corner_radius_all(9)
		pl.add_theme_stylebox_override("panel", ps)
		pl.set_meta("bare", true)
		pl.position = Vector2(-7, -3)
		pl.size = t.size + Vector2(14, 5)
		pl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		t.add_child(pl)
		var x0: float = (t.size.x - nw - 24.0) * 0.5
		P.role(t, Vector2(x0, 5), 8.0, str(p["role"]))
		for l in [P.text(t, str(p["name"]), 16, P.PALE, Vector2(x0 + 22.0, 1)), P.text(t, "%.1f" % World.rating(p), 16, hue(), Vector2(0, 22), t.size.x, HORIZONTAL_ALIGNMENT_CENTER)]:
			l.add_theme_constant_override("outline_size", 7)          # they pass in front of the big sign
			l.add_theme_color_override("font_outline_color", Color(P.s("plate"), 0.92))

func pick(pid: String) -> void:
	if pid == pg.sel:
		return
	pg.sel = pid
	if lg.gm != null and lg.gm.vw != null:
		lg.gm.vw.sfx("ui_confirm", 1.12, -8.0)
	_show(true)
	stage.hit(0.55)
	_cut()

## a stroke of the accent shoots across behind the glass when somebody is picked
func _cut() -> void:
	if not M.ok():
		return
	var i: int = who.find(pg.sel)
	var full: Control = back.get_child(0)
	for q in 2:
		var b := P.brush(back, Rect2(-200, full.size.y * (0.30 + 0.20 * q), full.size.x * 0.86, 90 - 40 * q), Color(hue() if q == 0 else Color.WHITE, 0.85 - 0.25 * q), "band" if q == 0 else "under")
		b.rotation = -0.22
		b.pivot_offset = Vector2(0, 45)
		b.scale = Vector2(0.0, 1.0)
		var tw := b.create_tween()
		tw.tween_property(b, "scale:x", 1.0, 0.13).set_delay(0.03 * q).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
		tw.tween_property(b, "scale:y", 0.0, 0.17).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
		tw.parallel().tween_property(b, "position", b.position + Vector2(120, 0), 0.17)
		tw.tween_callback(b.queue_free)
	if i >= 0 and lg.hd.app != null and lg.hd.app.feel != null:
		lg.hd.app.feel.burst(full.get_global_rect().position + stage.at_screen(figs[pg.sel].at + Vector3(0, 0.9, 0), full.size), true)

func _tab(t: String) -> void:
	tab = t
	_panel(true, true)

func _show(anim: bool) -> void:
	var i: int = who.find(pg.sel)
	for j in who.size():
		var f = figs[who[j]]
		var on: bool = j == i
		f.dim_to = 0.0 if on else away()
		f.at = _spot(j) + (Vector3(0, 0, 1.15) if on else Vector3(-0.10 if j < i else 0.10, 0, 0))
		f.yaw = 0.0 if on else (0.22 if j < i else -0.22)
	var me = figs[pg.sel]
	if anim:
		me.say(str(HELLO.get(pg.sel, "pl_wave")), 4.0, 1.1)
	var x: float = _spot(i).x
	stage.spot_to = Vector2(x, 0.60)
	# the figures stand in the left two thirds of the picture: the camera looks past them to the right
	stage.go(Vector3(x * 0.42 + LOOK, 1.25, 7.9), Vector3(x * 0.42 + LOOK, 0.72, 0), not seen)
	if not seen:
		stage.p0 = Vector3(x * 0.42 + LOOK, 2.1, 10.5)
	for c in tags.get_children():
		(c.get_child(0) as Control).visible = str(c.get_meta("pid")) != pg.sel
	_name(anim)
	_season_of(anim)
	_panel(anim)

func _name(anim: bool) -> void:
	if card != null and is_instance_valid(card):
		card.queue_free()
	var p: Dictionary = lg.season["world"]["players"][pg.sel]
	card = Control.new()
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.position = Vector2(18, page.size.y - 142)
	page.add_child(card)
	var br := P.brush(card, Rect2(-6, 74, 300, 26), hue())
	P.role(card, Vector2(0, 0), 11.0, str(p["role"]))
	var real: String = str(p.get("real", ""))
	P.text(card, "%s%s · %d 岁" % [pg.role_name(str(p["role"])), (" · " + real) if real != "" and real != str(p["name"]) else "", int(p.get("age", 20))], 16, P.SOFT, Vector2(30, 0))
	P.text(card, str(p["name"]), 64, P.PALE, Vector2(0, 14), 0, HORIZONTAL_ALIGNMENT_LEFT, true)
	P.text(card, str(p.get("tagline", "")), 16, P.PALE, Vector2(2, 108))
	if anim and M.ok():
		M.slide(card, 0, Vector2(-46, 0))
		br.scale.x = 0.0
		br.create_tween().tween_property(br, "scale:x", 1.0, 0.34).set_delay(0.12).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)

const PW := 392.0
const EDGE := 14.0                 # the panel floats: clear of the frame of the window
func _panel(anim: bool, only_tab := false) -> void:
	if panel != null and is_instance_valid(panel):
		panel.queue_free()
	var p: Dictionary = lg.season["world"]["players"][pg.sel]
	panel = Control.new()
	panel.position = Vector2(page.size.x - PW - EDGE, EDGE)
	panel.size = Vector2(PW, page.size.y - EDGE * 2.0)
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	page.add_child(panel)
	P.glass(panel, Rect2(Vector2.ZERO, panel.size), P.s("glass"), 18.0, 0.0, hue())
	# the number that sums him up
	var num := P.text(panel, "", 58, P.TXT, Vector2(24, 4), 150, HORIZONTAL_ALIGNMENT_LEFT, true)
	M.roll(num, World.rating(p), func(v: float) -> String: return "%.1f" % v, 0.05, 0.55, World.rating(p) * 0.4 if anim and not only_tab else World.rating(p))
	P.text(panel, "综合", 14, P.MUT, Vector2(26, 78))
	var f: float = float(p.get("fatigue", 0.0))
	var sat: float = float(p.get("sat", 70.0))
	var gx := 176.0
	P.text(panel, "疲劳", 14, P.SUB, Vector2(gx, 24))
	P.gauge(panel, Rect2(gx + 40, 31, 110, 7), clampf(f / 100.0, 0.03, 1.0), Tok.WIN if f < 40.0 else (Tok.WARN if f < 70.0 else Tok.LOSE), 0.1)
	P.text(panel, str(int(f)), 14, P.TXT, Vector2(gx + 160, 24), 40, HORIZONTAL_ALIGNMENT_RIGHT)
	P.text(panel, "心情", 14, P.SUB, Vector2(gx, 52))
	P.gauge(panel, Rect2(gx + 40, 59, 110, 7), sat / 100.0, Tok.WIN if sat >= 65.0 else (Tok.WARN if sat >= 40.0 else Tok.LOSE), 0.15)
	P.text(panel, "满意" if sat >= 65.0 else ("一般" if sat >= 40.0 else "不满"), 14, P.TXT, Vector2(gx + 160, 52), 40, HORIZONTAL_ALIGNMENT_RIGHT)
	# tabs: words, a brush stroke under the one that is open
	var defs := [["attr", "能力"], ["grow", "成长"], ["rune", "符文"]]
	for i in 3:
		var b := Button.new()
		b.text = str(defs[i][1])
		b.flat = true
		b.position = Vector2(20 + i * 92, 106)
		b.size = Vector2(84, 40)
		b.add_theme_font_override("font", Tok.pixel)
		b.add_theme_font_size_override("font_size", 20)
		for k in ["font_color", "font_focus_color"]:
			b.add_theme_color_override(k, P.TXT if tab == defs[i][0] else P.MUT)
		b.add_theme_color_override("font_hover_color", P.TXT)
		for st in ["normal", "hover", "pressed", "focus"]:
			b.add_theme_stylebox_override(st, StyleBoxEmpty.new())
		b.pressed.connect(_tab.bind(str(defs[i][0])))
		panel.add_child(b)
		M.press(b)
		if tab == defs[i][0]:
			P.brush(panel, Rect2(24 + i * 92, 140, 76, 9), hue())
	var inner := Control.new()
	inner.position = Vector2(24, 158)
	inner.size = Vector2(PW - 48, panel.size.y - 170)
	inner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(inner)
	match tab:
		"grow": _grow(inner, p, anim)
		"rune": _rune(inner, p, anim)
		_: _attr(inner, p, anim)
	if anim and only_tab:                 # the pane stays, only what is on it changes
		M.slide(inner, 0, Vector2(34, 0))
	elif anim:
		M.slide(panel, 1, Vector2(40, 0))

# ------------------------------------------------------------ 能力: a wheel of six
func _attr(box: Control, p: Dictionary, anim: bool) -> void:
	var keys: Array = Growth.DIRS[Growth.dir_of(p)]["keys"]
	var st := {"k": 1.0 if not (anim and M.ok()) else 0.0}
	var h: float = box.size.y - 46.0
	var c0 := Vector2(box.size.x * 0.5, h * 0.5 + 2.0)
	var r: float = minf(h * 0.5 - 40.0, 108.0)
	var wheel := P.Paint.new(func(c: Control) -> void:
		for g in [1.0, 0.75, 0.5, 0.25]:
			var ring := PackedVector2Array()
			for i in 6:
				ring.append(c0 + Vector2.from_angle(-PI / 2 + TAU * i / 6.0) * r * g)
			if g == 1.0:
				c.draw_colored_polygon(ring, Color(P.TXT, 0.05))
			ring.append(ring[0])
			c.draw_polyline(ring, Color(P.TXT, 0.13 if g < 1.0 else 0.28), 1.2, true)
		var pts := PackedVector2Array()
		for i in 6:
			var a: int = int(p["attrs"][Profiles.ATTRS[i]])
			pts.append(c0 + Vector2.from_angle(-PI / 2 + TAU * i / 6.0) * r * maxf(0.08, a / 20.0) * float(st["k"]))
			c.draw_line(c0, c0 + Vector2.from_angle(-PI / 2 + TAU * i / 6.0) * r, Color(P.TXT, 0.10), 1.0, true)
		c.draw_colored_polygon(pts, Color(hue(), 0.42))
		pts.append(pts[0])
		c.draw_polyline(pts, hue(), 3.0, true)
		for i in 6:
			c.draw_circle(pts[i], 4.5, P.TXT if keys.has(Profiles.ATTRS[i]) else hue()))
	wheel.size = box.size
	box.add_child(wheel)
	if anim and M.ok():
		wheel.create_tween().tween_method(func(v: float) -> void:
			st["k"] = v
			wheel.queue_redraw(), 0.0, 1.0, 0.55).set_delay(0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	for i in 6:
		var k: String = Profiles.ATTRS[i]
		var a: int = int(p["attrs"][k])
		var key: bool = keys.has(k)
		var at := c0 + Vector2.from_angle(-PI / 2 + TAU * i / 6.0) * (r + (22.0 if i in [0, 3] else 40.0))
		var t := Control.new()
		t.position = at - Vector2(44, 15)
		t.size = Vector2(88, 30)
		t.mouse_filter = Control.MOUSE_FILTER_STOP
		t.tooltip_text = "%s %d · 下一点 %d%%%s" % [Profiles.ATTR_NAMES[k], a, int(100.0 * float((p["xp"] as Dictionary).get(k, 0.0)) / Training.need(a)), "\n关键能力：到 14 / 16 / 18 时，全员能力各加一截" if key else ""]
		box.add_child(t)
		P.text(t, str(Profiles.ATTR_NAMES[k]), 14, hue() if key else P.SUB, Vector2(8, 6))
		P.text(t, str(a), 24, hue() if key else P.TXT, Vector2(44, -2))
	var row := HBoxContainer.new()
	row.position = Vector2(0, box.size.y - 38)
	row.size = Vector2(box.size.x, 34)
	row.add_theme_constant_override("separation", 8)
	box.add_child(row)
	var pk: float = Growth.peak(p)
	pg.chip(row, "专精 +%.2f" % pk, hue() if pk > 0.0 else Tok.T3, "两项关键能力（亮色）每到 14 / 16 / 18，比赛中全部能力 +0.25 / +0.35 / +0.45。练长处，会越来越值钱。")
	pg._focus_box(row, p)

# ------------------------------------------------------------ 成长: a road with three stops
func _grow(box: Control, p: Dictionary, anim: bool) -> void:
	var cur := Growth.dir_of(p)
	var ds: Array = Growth.dirs_of(str(p["role"]))
	for i in ds.size():
		var on: bool = ds[i] == cur
		var ks := []
		for k in Growth.DIRS[ds[i]]["keys"]:
			ks.append(str(Profiles.ATTR_NAMES[k]))
		var b := P.pill(box, str(Growth.DIRS[ds[i]]["name"]), Rect2(i * 88, 0, 80, 32), pg._set_dir.bind(str(p["id"]), ds[i]) if not on else func() -> void: pass, on)
		b.tooltip_text = "%s\n关键能力：%s%s" % [Growth.DIRS[ds[i]]["line"], "、".join(PackedStringArray(ks)), "" if on else "\n换方向：保留一半成长点"]
	P.text(box, str(Growth.DIRS[cur]["line"]), 14, P.SUB, Vector2(2, 40))
	var n := Growth.nodes(p)
	var nd: Array = Growth.DIRS[cur]["nodes"]
	var y0 := 82.0
	var dy: float = minf(74.0, (box.size.y - y0 - 40.0) / nd.size())
	var road := P.Paint.new(func(c: Control) -> void:
		for i in nd.size():
			var at := Vector2(18, y0 + dy * i + 10)
			if i < nd.size() - 1:
				c.draw_line(at, at + Vector2(0, dy), Color(P.TXT, 0.16), 4.0)
				var k: float = 1.0 if i + 1 < n else (Growth.node_progress(p) if i + 1 == n else 0.0)
				if k > 0.0:
					c.draw_line(at, at + Vector2(0, dy * k), hue(), 4.0)
			c.draw_circle(at, 15.0, hue() if i < n else P.s("well") if i > n else P.s("well").lerp(hue(), 0.45))
			c.draw_circle(at, 11.5, hue().lightened(0.12) if i < n else Tok.BG0))
	road.size = box.size
	box.add_child(road)
	for i in nd.size():
		var got: bool = i < n
		var row := Control.new()
		row.position = Vector2(0, y0 + dy * i - 6)
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.add_child(row)
		P.text(row, "✓" if got else str(i + 1), 16, P.ON if got else P.SUB, Vector2(4, 5), 28, HORIZONTAL_ALIGNMENT_CENTER)
		P.text(row, str(nd[i][1]), 20, P.TXT if got else (hue() if i == n else P.MUT), Vector2(48, -4))
		var d := P.text(row, str(nd[i][2]), 14, P.SUB if got or i == n else P.MUT, Vector2(48, 24))
		d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		d.size = Vector2(box.size.x - 52, 40)
		if anim:
			M.slide(row, i + 2, Vector2(24, 0))
	var need: float = float(nd[mini(n, nd.size() - 1)][0])
	P.text(box, "成长点 %d / %d" % [int(p.get("dirxp", 0.0)), int(need)] if n < nd.size() else "全部解锁", 14, P.SUB, Vector2(0, box.size.y - 34)).tooltip_text = "训练日 +1，上场打一个系列赛 +2"
	P.gauge(box, Rect2(130, box.size.y - 27, box.size.x - 130, 8), Growth.node_progress(p), hue(), 0.2)

# ------------------------------------------------------------ 符文: what he wears, what lies in the box, his hero
func _gem(parent: Node, at: Vector2, px: float, rid: String, n: int, tip: String, cb: Callable) -> void:
	var col: Color = Color(str(RunesDB.RUNES[rid]["col"])) if rid != "" else P.MUT
	var b := Button.new()
	b.flat = true
	b.position = at
	b.size = Vector2(px, px)
	for st in ["normal", "hover", "pressed", "focus"]:
		b.add_theme_stylebox_override(st, StyleBoxEmpty.new())
	parent.add_child(b)
	var g := P.Paint.new(func(c: Control) -> void:
		var o := Vector2(px, px) * 0.5
		var pts := PackedVector2Array()
		for i in 6:
			pts.append(o + Vector2.from_angle(TAU * i / 6.0 + PI / 6) * px * 0.48)
		c.draw_colored_polygon(pts, Color(col.darkened(0.45), 0.92 if rid != "" else 0.35))
		var up := PackedVector2Array()
		for i in 6:
			up.append(o + Vector2.from_angle(TAU * i / 6.0 + PI / 6) * px * 0.42 + Vector2(0, -px * 0.02))
		if rid != "":
			c.draw_colored_polygon(up, col.darkened(0.12))
		pts.append(pts[0])
		c.draw_polyline(pts, Color(col.lightened(0.3), 0.9 if rid != "" else 0.5), 2.0, true))
	g.size = Vector2(px, px)
	b.add_child(g)
	if rid != "":
		P.pic(b, pg.RUNE_ICON % rid, Rect2(px * 0.2, px * 0.17, px * 0.6, px * 0.6))
		if n > 1:
			P.text(b, "×%d" % n, 14, P.TXT, Vector2(px * 0.62, px * 0.66))
		b.tooltip_text = "%s：%s\n点击%s" % [RunesDB.RUNES[rid]["name"], RunesDB.RUNES[rid]["desc"], tip]
	if cb.is_valid():
		b.pressed.connect(cb)
		b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	M.press(b)

func _rune(box: Control, p: Dictionary, anim: bool) -> void:
	var w: Dictionary = lg.season["world"]
	var pid: String = str(p["id"])
	var worn: Array = Growth.worn(p)
	for i in Growth.slots(p):
		var rid: String = str(worn[i]) if i < worn.size() else ""
		var row := Control.new()
		row.position = Vector2(0, i * 72)
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.add_child(row)
		_gem(row, Vector2(0, 0), 64.0, rid, 0, "卸下", pg._unequip.bind(pid, rid) if rid != "" else Callable())
		P.text(row, str(RunesDB.RUNES[rid]["name"]) if rid != "" else "空位", 20, P.TXT if rid != "" else P.MUT, Vector2(78, 4))
		var d := P.text(row, str(RunesDB.RUNES[rid]["desc"]) if rid != "" else "赢下系列赛，就能从三枚符文里挑一枚", 14, P.SUB, Vector2(78, 31))
		d.clip_text = true
		d.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		d.size = Vector2(box.size.x - 80, 22)
		if anim:
			M.slide(row, i + 2, Vector2(24, 0))
	var y: float = Growth.slots(p) * 72.0 + 8.0
	var stk: Dictionary = Growth.stock(w)
	var fit := []
	for rid in RunesDB.POOL:
		if stk.has(rid) and Growth.rune_fits(str(rid), p):
			fit.append(rid)
	P.text(box, "仓库 · 点一下穿上" if not fit.is_empty() else "仓库里没有适合他的符文", 14, P.MUT, Vector2(0, y))
	if not stk.is_empty():
		P.pill(box, "全队自动穿戴", Rect2(box.size.x - 116, y - 6, 116, 28), pg._auto_runes)
	for i in mini(fit.size(), 6):
		_gem(box, Vector2(i * 58, y + 26), 52.0, str(fit[i]), int(stk[fit[i]]), "穿上", pg._equip.bind(pid, str(fit[i])))
	for hid in p.get("sig", {}):
		var sg := Profiles.signature(p, str(hid))
		if sg == "":
			continue
		var pr: float = float(p["prof"].get(hid, 0.0))
		var on: bool = pr >= Growth.SIG_PROF
		var h := Control.new()
		h.position = Vector2(0, box.size.y - 56)
		h.size = Vector2(box.size.x, 52)
		h.tooltip_text = "招牌能力「%s」：%s\n熟练度到 90（大师）后，他用%s时生效。" % [RunesDB.SIGNATURES[sg]["name"], RunesDB.SIGNATURES[sg]["desc"], HeroesDB.HEROES[hid]["name"]]
		box.add_child(h)
		Art.round_off(P.pic(h, Art.hero_path(hid), Rect2(0, 0, 52, 52)), 0.24)
		P.text(h, "%s「%s」" % [HeroesDB.HEROES[hid]["short"], RunesDB.SIGNATURES[sg]["name"]], 16, hue() if on else P.SUB, Vector2(64, 2))
		P.gauge(h, Rect2(64, 34, box.size.x - 130, 8), pr / 90.0, hue() if on else Tok.CYAN, 0.2)
		P.text(h, "已生效" if on else "%d / 90" % int(pr), 14, P.TXT, Vector2(box.size.x - 60, 27), 60, HORIZONTAL_ALIGNMENT_RIGHT)
		break
