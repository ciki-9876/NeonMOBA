extends Node
## In-game HUD: labels, bars, skill slots, toasts, feed, scoreboard, end screen.
## (split out of the old monolithic main.gd — see docs/架构说明.md)

const C = preload("res://game/consts.gd")
const Unit = preload("res://unit.gd")
const Hero = preload("res://hero.gd")
const HeroAI = preload("res://hero_ai.gd")
const TeamAI = preload("res://team_ai.gd")
const HeroesDB = preload("res://heroes_db.gd")
const ItemsDB = preload("res://items_db.gd")
const Commentary = preload("res://game/league/commentary.gd")
const Grid = preload("res://view/grid.gd")
const Ring = preload("res://view/ring.gd")

const MatchT = preload("res://game/match.gd")
var gm: MatchT

const PresenterT = preload("res://view/presenter.gd")
var vw: PresenterT
const ShopUIT = preload("res://ui/shop_ui.gd")
var shp: ShopUIT
const MenusT = preload("res://ui/menus.gd")
var mnu: MenusT
const PlayerInputT = preload("res://input/player_input.gd")
var inp: PlayerInputT
## main.gd (composition root)
var app: Node = null

var best := 0.0
# ui
var ui: CanvasLayer
var ui_root: Control
var hud: Control
var time_lbl: Label
var event_lbl: Label
var kills_lbl: Label
var buff_lbl: Label
var center_lbl: Label
var sub_lbl: Label
var deny_lbl: Label
var toast_box: VBoxContainer
var feed_box: VBoxContainer
var lvl_lbl: Label
var xp_fill: ColorRect
var hp_fill: ColorRect
var hp_txt: Label
var mp_fill: ColorRect
var mp_txt: Label
var slots := {}
var sel_panel: PanelContainer
var sel_name: Label
var sel_hp: Label
var sel_desc: Label
var silence_icon: TextureRect
var flash_rect: ColorRect
var points_lbl: Label
var attr_rt: RichTextLabel
var stats_panel: PanelContainer
var stats_rt: RichTextLabel
var score_rt: RichTextLabel
var board: PanelContainer
var board_rt: RichTextLabel
var minimap: Control
var respawn_lbl: Label
var sub_box: VBoxContainer      # league 4 选 3: substitutions in the buy phase
var _sub_sig := ""
# ---- M4-5 转播 HUD of league maps: scorebug (all league maps); economy panel and commentary (watched maps only)
## panels that belong to one hero's controls (hidden while spectating, A4)
var hero_bar: PanelContainer
var attr_panel: PanelContainer
var inv_panel: PanelContainer
## spectator layer (A4/A5/A6): player cards, icon kill feed, banners, camera strip
var bc_cards: Control
var kf_layer: Control
var kf_entries: Array = []
var banner_box: Control
var cam_strip: HBoxContainer
var cam_btns := {}
var cam_follow_lbl: Label

var bc_on := false
var bc_watch := false
var bc_info: Dictionary = {}
var bc_bug_bg: Panel
var bc_bug: RichTextLabel
var bc_eco_bg: Panel
var bc_eco: RichTextLabel
var bc_lead_back: ColorRect
var bc_lead_a: ColorRect
var bc_cmt_bg: Panel
var bc_cmt: Label
var bc_cmt_prev: Label
var bc_cmt_t := 0.0
var bc_cap_said := [false, false]
var bc_core_said := false
func _label(size: int, col := Color.WHITE, align := HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var l := Label.new()
	l.label_settings = vw._ls(size, col)
	l.horizontal_alignment = align
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l

func _place(c: Control, preset: int, l: float, tp: float, w: float, h: float) -> void:
	c.set_anchors_preset(preset)
	c.offset_left = l
	c.offset_top = tp
	c.offset_right = l + w
	c.offset_bottom = tp + h

func _panel_style(bg: Color, border: Color) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Tok.snap_color(bg)
	sb.border_color = Tok.snap_color(border)
	sb.set_border_width_all(Tok.BORDER)
	sb.set_corner_radius_all(Tok.RADIUS)
	sb.set_content_margin_all(Tok.SP_8)
	sb.anti_aliasing = false
	return sb

# ============================================================ HUD
func _build_ui() -> void:
	ui = CanvasLayer.new()
	ui.layer = 5
	add_child(ui)
	ui_root = Control.new()
	ui_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	ui_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(ui_root)
	flash_rect = ColorRect.new()
	flash_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	flash_rect.color = Color(1, 1, 1, 0)
	flash_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui_root.add_child(flash_rect)

	hud = Control.new()
	hud.set_anchors_preset(Control.PRESET_FULL_RECT)
	hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui_root.add_child(hud)

	time_lbl = _label(32, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER)
	_place(time_lbl, Control.PRESET_CENTER_TOP, -200, 8, 400, 40)
	hud.add_child(time_lbl)
	score_rt = shp._rt(30)
	_place(score_rt, Control.PRESET_CENTER_TOP, -380, 6, 760, 44)
	score_rt.autowrap_mode = TextServer.AUTOWRAP_OFF
	hud.add_child(score_rt)
	event_lbl = _label(16, Color(1.0, 0.75, 0.9), HORIZONTAL_ALIGNMENT_CENTER)
	_place(event_lbl, Control.PRESET_CENTER_TOP, -300, 46, 600, 24)
	hud.add_child(event_lbl)
	kills_lbl = _label(20, Color(0.6, 1.0, 1.0))
	_place(kills_lbl, Control.PRESET_TOP_LEFT, 20, 12, 400, 30)
	hud.add_child(kills_lbl)
	buff_lbl = _label(18, Color(1.0, 0.85, 0.4))
	_place(buff_lbl, Control.PRESET_TOP_LEFT, 20, 42, 500, 60)
	hud.add_child(buff_lbl)
	deny_lbl = _label(22, Color(1.0, 0.35, 0.35), HORIZONTAL_ALIGNMENT_CENTER)
	_place(deny_lbl, Control.PRESET_CENTER_BOTTOM, -300, -210, 600, 30)
	hud.add_child(deny_lbl)
	respawn_lbl = _label(30, Color(1.0, 0.5, 0.55), HORIZONTAL_ALIGNMENT_CENTER)
	_place(respawn_lbl, Control.PRESET_CENTER, -300, -150, 600, 50)
	hud.add_child(respawn_lbl)
	toast_box = VBoxContainer.new()
	_place(toast_box, Control.PRESET_TOP_LEFT, 20, 96, 520, 300)
	toast_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(toast_box)
	kf_layer = Control.new()
	kf_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	kf_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	kf_layer.draw.connect(_draw_kf)
	hud.add_child(kf_layer)
	banner_box = Control.new()
	_place(banner_box, Control.PRESET_CENTER_TOP, 0, 100, 0, 40)
	banner_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(banner_box)
	feed_box = VBoxContainer.new()
	_place(feed_box, Control.PRESET_TOP_RIGHT, -380, 214, 364, 220)
	feed_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	feed_box.offset_top = 400.0
	feed_box.offset_bottom = 560.0
	hud.add_child(feed_box)
	minimap = Control.new()
	_place(minimap, Control.PRESET_TOP_RIGHT, -196, 12, 184, 184)
	minimap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	minimap.draw.connect(vw._draw_minimap)
	hud.add_child(minimap)

	# ---- bottom hero panel (DOTA-like)
	var bar := PanelContainer.new()
	hero_bar = bar
	_place(bar, Control.PRESET_CENTER_BOTTOM, -330, -168, 660, 160)
	bar.add_theme_stylebox_override("panel", _panel_style(Color(0.04, 0.03, 0.09, 0.92), Color(0.3, 0.8, 1.0, 0.8)))
	hud.add_child(bar)
	var root := Control.new()
	root.custom_minimum_size = Vector2(644, 144)
	root.mouse_filter = Control.MOUSE_FILTER_PASS
	bar.add_child(root)
	lvl_lbl = _label(30, Color(1.0, 0.9, 0.4), HORIZONTAL_ALIGNMENT_CENTER)
	lvl_lbl.position = Vector2(0, 6)
	lvl_lbl.size = Vector2(80, 60)
	root.add_child(lvl_lbl)
	var lv_cap := _label(13, Color(1, 1, 1, 0.6), HORIZONTAL_ALIGNMENT_CENTER)
	lv_cap.text = "等级"
	lv_cap.size = Vector2(80, 18)
	root.add_child(lv_cap)
	var xp_back := ColorRect.new()
	xp_back.position = Vector2(8, 66)
	xp_back.size = Vector2(64, 6)
	xp_back.color = Color(0.15, 0.12, 0.05)
	root.add_child(xp_back)
	xp_fill = ColorRect.new()
	xp_fill.size = Vector2(0, 6)
	xp_fill.color = Color(1.0, 0.85, 0.3)
	xp_back.add_child(xp_fill)
	points_lbl = _label(13, Color(1.0, 0.9, 0.4), HORIZONTAL_ALIGNMENT_CENTER)
	points_lbl.position = Vector2(0, 74)
	points_lbl.size = Vector2(80, 20)
	root.add_child(points_lbl)
	# 3C order on screen: right-click signature skill first, then Q E R (the right-click lives in slot "w")
	var keys := ["w", "q", "e", "r"]
	for i in 4:
		_make_slot(root, keys[i], Vector2(92 + i * 112, 22), 72)
	var hp_back := ColorRect.new()
	hp_back.position = Vector2(8, 106)
	hp_back.size = Vector2(628, 16)
	hp_back.color = Color(0.1, 0.03, 0.03)
	root.add_child(hp_back)
	hp_fill = ColorRect.new()
	hp_fill.size = Vector2(628, 16)
	hp_fill.color = Color(0.25, 0.8, 0.3)
	hp_back.add_child(hp_fill)
	hp_txt = _label(13, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER)
	hp_txt.position = Vector2(0, -3)
	hp_txt.size = Vector2(628, 18)
	hp_back.add_child(hp_txt)
	var mp_back := ColorRect.new()
	mp_back.position = Vector2(8, 124)
	mp_back.size = Vector2(628, 14)
	mp_back.color = Color(0.03, 0.04, 0.12)
	root.add_child(mp_back)
	mp_fill = ColorRect.new()
	mp_fill.size = Vector2(628, 14)
	mp_fill.color = Color(0.25, 0.45, 1.0)
	mp_back.add_child(mp_fill)
	mp_txt = _label(12, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER)
	mp_txt.position = Vector2(0, -3)
	mp_txt.size = Vector2(628, 16)
	mp_back.add_child(mp_txt)
	silence_icon = TextureRect.new()
	silence_icon.texture = gm.TEX["silence"]
	silence_icon.position = Vector2(600, 0)
	silence_icon.size = Vector2(32, 32)
	silence_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	silence_icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	silence_icon.visible = false
	root.add_child(silence_icon)

	# ---- selected unit panel
	sel_panel = PanelContainer.new()
	_place(sel_panel, Control.PRESET_BOTTOM_LEFT, 16, -330, 300, 150)
	sel_panel.add_theme_stylebox_override("panel", _panel_style(Color(0.04, 0.03, 0.09, 0.88), Color(1.0, 0.4, 0.5, 0.7)))
	hud.add_child(sel_panel)
	var sv := VBoxContainer.new()
	sel_panel.add_child(sv)
	sel_name = _label(20, Color(1.0, 0.6, 0.65))
	sv.add_child(sel_name)
	sel_hp = _label(14, Color(0.9, 0.9, 0.9))
	sv.add_child(sel_hp)
	sel_desc = _label(13, Color(0.85, 0.85, 1.0))
	sel_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sel_desc.custom_minimum_size = Vector2(280, 0)
	sv.add_child(sel_desc)
	sel_panel.visible = false

	shp._build_ui_v3()
	# ---- scoreboard (Tab)
	board = PanelContainer.new()
	_place(board, Control.PRESET_CENTER, -420, -250, 840, 420)
	board.add_theme_stylebox_override("panel", _panel_style(Color(0.03, 0.02, 0.08, 0.95), Color(0.3, 0.8, 1.0, 0.8)))
	board.visible = false
	hud.add_child(board)
	board_rt = shp._rt(15)
	board.add_child(board_rt)
	sub_box = VBoxContainer.new()
	sub_box.add_theme_constant_override("separation", 4)
	_place(sub_box, Control.PRESET_CENTER_RIGHT, -300, -120, 280, 240)
	sub_box.visible = false
	hud.add_child(sub_box)

	center_lbl = _label(84, Color(0.4, 1.0, 1.0), HORIZONTAL_ALIGNMENT_CENTER)
	center_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_place(center_lbl, Control.PRESET_CENTER, -640, -300, 1280, 130)
	ui_root.add_child(center_lbl)
	sub_lbl = _label(20, Color(0.9, 0.88, 1.0), HORIZONTAL_ALIGNMENT_CENTER)
	_place(sub_lbl, Control.PRESET_CENTER, -640, -160, 1280, 360)
	ui_root.add_child(sub_lbl)
	_build_broadcast()

func _make_slot(root: Control, key: String, pos: Vector2, size: float) -> void:
	var box := Control.new()
	box.position = pos
	box.size = Vector2(size, size)
	box.mouse_filter = Control.MOUSE_FILTER_STOP
	root.add_child(box)
	var icon := TextureRect.new()
	icon.texture = gm.TEX["icon_attr"] if key == "attr" else gm.TEX["icon_" + key]
	icon.size = Vector2(size, size)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(icon)
	var cdr := ColorRect.new()
	cdr.color = Color(0, 0, 0, 0.7)
	cdr.size = Vector2(size, 0)
	cdr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(cdr)
	var cdl := _label(22, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER)
	cdl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	cdl.size = Vector2(size, size)
	box.add_child(cdl)
	var kl := _label(14, Color(1, 1, 1, 0.9))
	kl.text = ("右键" if key == "w" else key.to_upper()) if key != "attr" else ""
	kl.position = Vector2(3, 0)
	box.add_child(kl)
	var ml := _label(12, Color(0.5, 0.7, 1.0), HORIZONTAL_ALIGNMENT_RIGHT)
	ml.position = Vector2(0, size - 16)
	ml.size = Vector2(size - 3, 16)
	box.add_child(ml)
	var pips := HBoxContainer.new()
	pips.position = Vector2(0, size + 3)
	pips.add_theme_constant_override("separation", 3)
	pips.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(pips)
	var plus := Button.new()
	plus.text = "+"
	plus.focus_mode = Control.FOCUS_NONE
	plus.position = Vector2(size / 2 - 14, -26)
	plus.size = Vector2(28, 24)
	plus.add_theme_font_size_override("font_size", 18)
	var psb := _panel_style(Color(0.35, 0.25, 0.0, 0.95), Color(1.0, 0.85, 0.3))
	psb.set_content_margin_all(0)
	plus.add_theme_stylebox_override("normal", psb)
	plus.add_theme_stylebox_override("hover", _panel_style(Color(0.6, 0.45, 0.05), Color(1.0, 0.95, 0.5)))
	plus.add_theme_stylebox_override("pressed", psb)
	plus.pressed.connect(inp._learn.bind(key))
	box.add_child(plus)
	slots[key] = {"box": box, "icon": icon, "cd": cdr, "cdl": cdl, "mana": ml, "pips": pips, "plus": plus, "size": size}

## re-skin the skill bar for the player's hero
func _setup_hud() -> void:
	var icons: Dictionary = gm.player.def["icons"]
	for key in slots:
		var sl: Dictionary = slots[key]
		var size: float = sl["size"]
		var n := 10
		if key != "attr":
			(sl["icon"] as TextureRect).texture = gm.TEX[icons[key]]
			n = int(gm.player.sdef[key]["max"])
			(sl["box"] as Control).tooltip_text = str(gm.player.kit.tip(key))
		var pips := sl["pips"] as HBoxContainer
		for c in pips.get_children():
			pips.remove_child(c)
			c.queue_free()
		var pw := (size - 3 * (n - 1)) / n
		for i in n:
			var p := ColorRect.new()
			p.custom_minimum_size = Vector2(pw, 5)
			p.color = Color(0.25, 0.25, 0.3)
			p.mouse_filter = Control.MOUSE_FILTER_IGNORE
			pips.add_child(p)

func _load_best() -> void:
	if FileAccess.file_exists("user://neondrift2.save"):
		var f := FileAccess.open("user://neondrift2.save", FileAccess.READ)
		best = float(f.get_var())

func _save_best() -> void:
	var f := FileAccess.open("user://neondrift2.save", FileAccess.WRITE)
	f.store_var(best)

func _fmt(sec: float) -> String:
	return "%d:%02d" % [int(sec) / 60, int(sec) % 60]

func _hud_match_ended(win: bool) -> void:
	Engine.time_scale = 1.0
	shp._close_shop()
	center_lbl.modulate.a = 1.0
	sub_lbl.modulate.a = 1.0
	center_lbl.label_settings.font_size = 92
	respawn_lbl.text = ""
	if bc_watch and gm.rounds != null:
		_broadcast_map_end()
		return
	if win:
		center_lbl.label_settings.font_color = Color(1.0, 0.9, 0.4)
		center_lbl.text = "VICTORY"
		_flash(Color(1, 1, 1, 0.6))
	else:
		center_lbl.label_settings.font_color = Color(1.0, 0.35, 0.6)
		center_lbl.text = "DEFEAT"
	if gm.rounds != null:
		var league: bool = bool(gm.last_cfg.get("setup", {}).get("league", false))
		sub_lbl.text = "回合  %s  %d  :  %d  %s     用时 %s\n\n%s：%s   %d / %d / %d\n\n%s" % [
			gm.team_names[0], gm.rounds.score[0], gm.rounds.score[1], gm.team_names[1], _fmt(gm.t),
			("你" if not gm.autopilot else str(gm.player.profile.get("name", "你"))), gm.player.display_name(), gm.player.kills, gm.player.deaths, gm.player.assists,
			"[ 回车 查看本图结算 ]" if league else "[ R 再来一局    Esc 返回菜单 ]"]

func _feed(text: String, col: Color) -> void:
	var l := _label(16, col, HORIZONTAL_ALIGNMENT_RIGHT)
	l.text = text
	l.custom_minimum_size = Vector2(360, 0)
	feed_box.add_child(l)
	if feed_box.get_child_count() > 6:
		feed_box.get_child(0).queue_free()
	var tw := l.create_tween()
	tw.tween_interval(6.0)
	tw.tween_property(l, "modulate:a", 0.0, 0.6)
	tw.tween_callback(l.queue_free)

func _flash(c: Color) -> void:
	flash_rect.color = c

func toast(text: String, col := Color.WHITE, dur := 4.0) -> void:
	var l := _label(16, col, HORIZONTAL_ALIGNMENT_LEFT)
	l.text = text
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(500, 0)
	toast_box.add_child(l)
	if toast_box.get_child_count() > 6:
		toast_box.get_child(0).queue_free()
	var tw := l.create_tween()
	tw.tween_interval(dur)
	tw.tween_property(l, "modulate:a", 0.0, 0.6)
	tw.tween_callback(l.queue_free)

## announcements are a banner under the score bar, never text in the middle of the battlefield (A6)
func _announce(text: String, col: Color, dur := 1.6) -> void:
	var m: float = maxf(1.0, maxf(col.r, maxf(col.g, col.b)))
	var c: Color = col / m
	c.a = 1.0
	for old in banner_box.get_children():
		old.queue_free()
	var strip := Panel.new()
	strip.add_theme_stylebox_override("panel", _panel_style(Tok.a(Tok.BG0, 0.9), Tok.a(c, 0.9)))
	strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	strip.size = Vector2(560, 40)
	strip.position = Vector2(-280, 0)
	banner_box.add_child(strip)
	var l := _label(24, c, HORIZONTAL_ALIGNMENT_CENTER)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.text = text
	l.size = Vector2(560, 40)
	strip.add_child(l)
	strip.modulate.a = 0.0
	var tw := strip.create_tween()
	tw.tween_property(strip, "modulate:a", 1.0, 0.12)
	tw.tween_interval(maxf(dur, 1.6))
	tw.tween_property(strip, "modulate:a", 0.0, 0.4)
	tw.tween_callback(strip.queue_free)

## icon kill feed (A6): killer icon -> victim icon, in side colours, under the minimap
func kill_entry(k, v) -> void:
	kf_entries.append({"k": k, "v": v, "t": 6.0})
	if kf_entries.size() > 5:
		kf_entries.pop_front()

func _draw_kf() -> void:
	var f: Font = Tok.sans if Tok.sans != null else ThemeDB.fallback_font
	var vt: int = gm.viewer_team()
	var x1: float = kf_layer.size.x - 16.0
	var y: float = 204.0
	for e in kf_entries:
		var a: float = clampf(float(e["t"]), 0.0, 1.0)
		var v = e["v"]
		var k = e["k"]
		var vn: String = _pname(v)
		var kn: String = _pname(k) if k != null else "环境"
		var vw_: float = f.get_string_size(vn, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
		var kw_: float = f.get_string_size(kn, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
		var w: float = 28.0 + 6.0 + kw_ + 22.0 + 28.0 + 6.0 + vw_ + 16.0
		var x: float = x1 - w
		kf_layer.draw_rect(Rect2(x, y, w, 32), Tok.a(Tok.BG0, 0.85 * a))
		var cx: float = x + 6.0
		if k != null:
			_draw_icon(kf_layer, k, Rect2(cx, y + 2, 28, 28), Tok.side(k.team, vt), a)
		cx += 34.0
		kf_layer.draw_string(f, Vector2(cx, y + 21), kn, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Tok.a(Tok.side(k.team, vt) if k != null else Tok.T2, a))
		cx += kw_ + 6.0
		kf_layer.draw_colored_polygon(PackedVector2Array([Vector2(cx, y + 10), Vector2(cx + 9, y + 16), Vector2(cx, y + 22)]), Tok.a(Tok.T2, a))
		cx += 16.0
		_draw_icon(kf_layer, v, Rect2(cx, y + 2, 28, 28), Tok.side(v.team, vt), a * 0.75)
		kf_layer.draw_line(Vector2(cx + 4, y + 6), Vector2(cx + 24, y + 26), Tok.a(Tok.T1, a), 2.0)
		cx += 34.0
		kf_layer.draw_string(f, Vector2(cx, y + 21), vn, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Tok.a(Tok.T2, a))
		y += 36.0

## a hero's portrait in a frame of its side colour
func _draw_icon(c: Control, h, r: Rect2, side: Color, a := 1.0) -> void:
	c.draw_rect(r, Tok.a(Tok.BG2, a))
	var tex: Texture2D = h.portrait()
	if tex != null:
		c.draw_texture_rect(tex, r.grow(-2), false, Tok.a(Color.WHITE, a))
	c.draw_rect(r, Tok.a(side, a), false, 2.0)

## player name of a hero (falls back to the hero name)
func _pname(h) -> String:
	var pn: String = str(h.profile.get("name", "")) if (h != null and bc_on) else ""   # outside league maps profiles are placeholders
	return pn if pn != "" else str(h.display_name())

## spectator player cards (A4): three per side at the bottom corners, same order and fields for everyone
func _draw_cards() -> void:
	if not bc_watch or gm.rounds == null:
		return
	var f: Font = Tok.sans if Tok.sans != null else ThemeDB.fallback_font
	var vt: int = gm.viewer_team()
	var W: float = bc_cards.size.x
	var H: float = bc_cards.size.y
	for tm in 2:
		var hs: Array = gm.team_heroes(tm)
		var side: Color = Tok.side(tm, vt)
		var x: float = 12.0 if tm == 0 else W - 12.0 - 236.0
		for i in hs.size():
			var h = hs[i]
			var y: float = H - 12.0 - (hs.size() - i) * 58.0 + 4.0
			var dead: bool = h.dead
			var a: float = 0.55 if dead else 1.0
			bc_cards.draw_rect(Rect2(x, y, 236, 54), Tok.a(Tok.BG1, 0.92))
			bc_cards.draw_rect(Rect2(x, y, 3, 54), side)
			_draw_icon(bc_cards, h, Rect2(x + 9, y + 7, 40, 40), side, a)
			bc_cards.draw_string(f, Vector2(x + 56, y + 19), _pname(h), HORIZONTAL_ALIGNMENT_LEFT, 110, 14, Tok.a(Tok.T1, a))
			bc_cards.draw_string(f, Vector2(x + 168, y + 19), str(h.display_name()), HORIZONTAL_ALIGNMENT_RIGHT, 48, 12, Tok.a(Tok.T2, a))
			bc_cards.draw_rect(Rect2(x + 56, y + 26, 160, 6), Tok.a(Tok.BG2, 1.0))
			bc_cards.draw_rect(Rect2(x + 56, y + 26, 160.0 * clampf(h.hp / h.max_hp, 0.0, 1.0), 6), Tok.a(side, a))
			if h.barrier > 0.0:
				bc_cards.draw_rect(Rect2(x + 56, y + 33, 160.0 * clampf(h.barrier / h.max_hp, 0.0, 1.0), 2), Tok.T1)
			# ultimate ready: a filled amber dot; on cooldown: an empty ring
			var ult_ok: bool = int(h.sk.get("r", 0)) > 0 and float(h.cds.get("r", 1.0)) <= 0.0 and not dead
			var uc := Vector2(x + 224, y + 14)
			if ult_ok:
				bc_cards.draw_circle(uc, 5.0, Tok.AMBER)
			else:
				bc_cards.draw_arc(uc, 4.5, 0, TAU, 16, Tok.T3, 1.5)
			bc_cards.draw_string(f, Vector2(x + 56, y + 48), "%d / %d / %d" % [h.kills, h.deaths, h.assists], HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Tok.a(Tok.T2, a))
			if dead:
				var dt: String = ("复活 %d" % int(ceil(h.revive_t))) if h.revive_t >= 0.0 else "阵亡"
				bc_cards.draw_string(f, Vector2(x + 140, y + 48), dt, HORIZONTAL_ALIGNMENT_RIGHT, 76, 12, Tok.LOSE)
		# team header above the cards: revives left
		var hy: float = H - 12.0 - hs.size() * 58.0 - 18.0
		var hx: float = x if tm == 0 else x + 236.0 - 160.0
		bc_cards.draw_string(f, Vector2(hx, hy + 12), "%s · 复活 %d" % [_short(gm.team_names[tm]), int(gm.rounds.revives_left[tm])], HORIZONTAL_ALIGNMENT_LEFT if tm == 0 else HORIZONTAL_ALIGNMENT_RIGHT, 160, 12, side)

## camera strip (A5): director / follow / free and 1x / 2x
func _build_cam_strip() -> void:
	cam_strip = HBoxContainer.new()
	cam_strip.add_theme_constant_override("separation", Tok.SP_4)
	_place(cam_strip, Control.PRESET_CENTER_BOTTOM, -230, -44, 460, 32)
	cam_strip.alignment = BoxContainer.ALIGNMENT_CENTER
	hud.add_child(cam_strip)
	var cap := Kit.label("镜头", "LabelHint")
	cam_strip.add_child(cap)
	for m in [["director", "导演 V"], ["follow", "跟随 F"], ["free", "自由"]]:
		var b := Kit.button(str(m[1]), "ButtonTab", vw.set_cam_mode.bind(str(m[0])))
		cam_btns[m[0]] = b
		cam_strip.add_child(b)
	cam_follow_lbl = Kit.label("", "LabelHint")
	cam_strip.add_child(cam_follow_lbl)
	var sp := Kit.button("1×  X", "ButtonTab", vw.toggle_speed)
	cam_btns["speed"] = sp
	cam_strip.add_child(sp)
	cam_strip.visible = false

func _update_cam_strip() -> void:
	for m in ["director", "follow", "free"]:
		(cam_btns[m] as Button).theme_type_variation = "ButtonTabOn" if vw.cam_mode == m else "ButtonTab"
	(cam_btns["speed"] as Button).text = "%d×  X" % int(round(Engine.time_scale))
	var fh = vw.follow_target()
	cam_follow_lbl.text = str(fh.display_name()) if vw.cam_mode == "follow" and fh != null else ""

# ============================================================ HUD update
func _update_fx_ui(delta: float) -> void:
	gm.shake = maxf(0.0, gm.shake - delta * 40.0)
	if not kf_entries.is_empty():
		for e in kf_entries:
			e["t"] = float(e["t"]) - delta
		while not kf_entries.is_empty() and float(kf_entries[0]["t"]) <= 0.0:
			kf_entries.pop_front()
	kf_layer.queue_redraw()
	if bc_watch:
		bc_cards.queue_redraw()
		_update_cam_strip()
	flash_rect.color.a = maxf(0.0, flash_rect.color.a - delta * 2.0)
	inp.marker_t -= delta
	if (gm.state != C.S.PLAY and gm.state != C.S.END) or gm.player == null:
		return
	var p := gm.player
	_update_rounds_hud(p)
	var buffs := []
	if p.haste_t > 0.0: buffs.append("极速神符 %ds" % int(ceil(p.haste_t)))
	if p.dd_t > 0.0: buffs.append("双倍伤害 %ds" % int(ceil(p.dd_t)))
	if p.slow > 0.0: buffs.append("减速中")
	if p.silence > 0.0: buffs.append("沉默 %.1fs" % p.silence)
	if p.hid == "blade" and int(p.kit.oath_n) > 0: buffs.append("血誓 ×%d" % int(p.kit.oath_n))
	if p.barrier > 0.0: buffs.append("护盾 %d" % int(p.barrier))
	if p.has_buff("root"): buffs.append("被缠绕")
	if p.has_buff("taunt"): buffs.append("被嘲讽")
	if p.has_buff("banish"): buffs.append("星界庇护")
	if p.has_buff("dr"): buffs.append("减伤 %d%%" % int(p.buff_v("dr") * 100.0))
	buff_lbl.text = "   ".join(PackedStringArray(buffs))
	shp._update_ui_v3(delta)
	lvl_lbl.text = str(p.level)
	xp_fill.size.x = 64.0 * (1.0 if p.level >= 25 else clampf(p.xp / p.xp_need(), 0.0, 1.0))
	var learnable := false
	for sk in ["q", "e", "r"]:
		if p.can_learn(sk):
			learnable = true
	points_lbl.text = ("技能点 %d" % p.skill_points) if p.skill_points > 0 and learnable else ""
	hp_fill.size.x = 628.0 * clampf(p.hp / p.max_hp, 0.0, 1.0)
	hp_txt.text = "%d / %d   +%.1f" % [int(p.hp), int(p.max_hp), p.hp_regen()]
	mp_fill.size.x = 628.0 * clampf(p.mana / p.mana_max, 0.0, 1.0)
	mp_txt.text = "%d / %d   +%.1f" % [int(p.mana), int(p.mana_max), p.mp_regen()]
	silence_icon.visible = p.silence > 0.0
	for s in slots:
		var sl: Dictionary = slots[s]
		var size: float = sl["size"]
		var lv: int = int(p.sk[s])
		var icon := sl["icon"] as TextureRect
		icon.modulate = Color(1, 1, 1) if lv > 0 else Color(0.35, 0.35, 0.4)
		var active: bool = s != "attr" and p.sdef[s]["type"] != "passive"
		var cdv := 0.0
		var cdmax := 1.0
		if active and lv > 0:
			cdv = float(p.cds[s])
			cdmax = p.skill_cd(s)
		var frac := clampf(cdv / maxf(cdmax, 0.01), 0.0, 1.0)
		(sl["cd"] as ColorRect).size = Vector2(size, size * frac)
		(sl["cdl"] as Label).text = ("%d" % int(ceil(cdv))) if cdv > 0.0 else ""
		var ml := sl["mana"] as Label
		if active and lv > 0:
			var mc: float = p.sv(s, "mana")
			ml.text = "%d" % int(mc)
			ml.label_settings.font_color = Color(0.5, 0.7, 1.0) if p.mana >= mc else Color(1.0, 0.3, 0.3)
		else:
			ml.text = ""
		if p.silence > 0.0 and active:
			icon.modulate = Color(0.6, 0.3, 0.8)
		if s == inp.targeting:
			icon.modulate = Color(1.8, 1.8, 1.2)
		var pips := sl["pips"] as HBoxContainer
		for i in pips.get_child_count():
			(pips.get_child(i) as ColorRect).color = Color(1.0, 0.85, 0.3) if i < lv else Color(0.25, 0.25, 0.3)
		(sl["plus"] as Button).visible = p.can_learn(s)
	# selection panel
	var sel = inp.selected
	if sel != null and is_instance_valid(sel) and sel != p and not sel.dead:
		sel_panel.visible = true
		var extra := ""
		if sel.charged > 0.0: extra += "  ·  感电"
		if sel.mark > 0.0: extra += "  ·  血印"
		if sel.stun > 0.0: extra += "  ·  晕眩"
		var arm: float = sel.armor_val()
		if sel.is_hero:
			sel_name.text = "%s  Lv.%d  %s" % [sel.display_name(), sel.level, ("（队友）" if sel.team == p.team else "（对方）")]
			sel_hp.text = "生命 %d / %d%s\n物防 %d（减伤 %d%%）   法防 %d（减伤 %d%%）\n%d / %d / %d   攻击力 %d" % [int(sel.hp), int(sel.max_hp), extra, int(arm), int(round((1.0 - gm.def_mult(arm)) * 100.0)), int(sel.mr_val()), int(round((1.0 - gm.def_mult(sel.mr_val())) * 100.0)), sel.kills, sel.deaths, sel.assists, int(sel.atk_dmg())]
			var names := []
			for id in sel.inv:
				names.append(ItemsDB.DB[id]["name"])
			sel_desc.text = "装备：" + ("、".join(PackedStringArray(names)) if not names.is_empty() else "无")
	else:
		sel_panel.visible = false

func _update_board() -> void:
	var txt := ""
	if gm.rounds != null:
		txt = "[center][b][color=#ffd23f]计分板[/color][/b]   [color=#8a92b8]第 %d 回合 · 回合比分 %d : %d · 先赢 %d 回合获胜 · 复活次数 %d / %d[/color][/center]\n" % [gm.rounds.round_n, gm.rounds.score[0], gm.rounds.score[1], gm.rounds.to_win, int(gm.rounds.revives_left[0]), int(gm.rounds.revives_left[1])]
		# the round rules live here instead of two long toasts over the battlefield (A6)
		txt += "[center][font_size=12][color=#a8a3cc]每回合开局有购买时间；第 %d 秒起中央核心开放，站在核心里且没有对手争夺就推进占领，占满或全歼对手赢下回合。回合内阵亡不会自动复活（全队共享复活次数）。赢一回合 +%d，输一回合 +%d 起，连败递增，输方可原价卖出一件装备。[/color][/font_size][/center]\n" % [int(gm.rounds.CORE_UNLOCK), int(gm.rounds.WIN_PAY), int(gm.rounds.LOSS_PAY_BASE)]
	for tm in 2:
		var hc := "#5fe8ff" if tm == 0 else "#ff6a6a"
		txt += "\n[color=%s][b]%s  %d[/b][/color]\n" % [hc, str(gm.team_names[tm]), gm.team_kills[tm]]
		for h in gm.heroes:
			if h.team != tm: continue
			var names := []
			for id in h.inv:
				names.append(ItemsDB.DB[id]["name"])
			var st := ""
			if h.dead:
				st = ("[color=#80ffb0]复活 %ds[/color]" % int(ceil(h.revive_t))) if h.revive_t >= 0.0 else "[color=#ff8080]阵亡[/color]"
			var heal_txt := ("   治疗 %d" % int(h.heal_done)) if h.heal_done >= 1.0 else ""
			txt += "  %s%s[color=#8a92b8]（%s）[/color]  Lv.%d   %d / %d / %d   金 %d%s   %s %s\n" % [
				("[color=#ffff80]你·[/color]" if h.is_player else ""), h.display_name(), HeroesDB.ROLE_NAMES[h.role()], h.level, h.kills, h.deaths, h.assists, int(h.gold),
				heal_txt, "、".join(PackedStringArray(names)), st]
	board_rt.text = txt

func _hud_world_cleared() -> void:
	kf_entries.clear()
	for c in banner_box.get_children():
		c.queue_free()
	for c in feed_box.get_children():
		c.queue_free()
	for c in toast_box.get_children():
		c.queue_free()

func _hud_match_started() -> void:
	mnu.menu_root.visible = false
	hud.visible = true
	board.visible = false
	stats_panel.visible = false
	center_lbl.text = ""
	sub_lbl.text = ""
	respawn_lbl.text = ""
	shp._close_shop()
	_setup_hud()
	shp._refresh_inv()
	minimap.visible = true
	score_rt.visible = true
	time_lbl.visible = false
	kills_lbl.visible = false
	_broadcast_start()

# ============================================================ round mode
## team name without the trailing 队 (霓虹队 -> 霓虹)
func _short(n) -> String:
	var s := str(n)
	return s.trim_suffix("队") if s.length() > 2 else s

func _update_rounds_hud(p) -> void:
	var r = gm.rounds
	score_rt.text = "[center][color=#5fe8ff]%s  %d[/color]   [color=#8a92b8]第 %d 回合 · %s[/color]   [color=#ff6a6a]%d  %s[/color][/center]" % [
		_short(gm.team_names[0]), r.score[0], r.round_n, _fmt(maxf(0.0, r.time_left())), r.score[1], _short(gm.team_names[1])]
	var txt := ""
	match r.phase:
		"buy":
			txt = "购买阶段 · %d 秒后开战%s" % [int(ceil(r.time_left())), "" if bc_watch else "（B 打开商店）"]
			if p.refund_tokens > 0 and not bc_watch:
				txt += " · 本回合可原价卖出一件装备"
		"live":
			if r.practice:
				txt = "热手练习 · 打木桩，练完自动结束"
			elif not r.core_open():
				txt = "核心 %d 秒后开放" % int(ceil(r.CORE_UNLOCK - r.phase_t))
			else:
				txt = "核心开放 · 占领  %s %d%%  /  %s %d%%" % [_short(gm.team_names[0]), int(r.capture[0] * 100.0), _short(gm.team_names[1]), int(r.capture[1] * 100.0)]
				if r.phase_t >= r.OVERTIME_AT:
					txt += " · 决战：占领速度 ×2"
		"post":
			txt = "回合结束 · 下一回合即将开始"
	event_lbl.text = txt
	_update_broadcast(r)
	var rv := ""
	if p.dead and gm.state == C.S.PLAY and r.phase == "live":
		if p.revive_t >= 0.0:
			rv = "复活倒计时 %d 秒" % int(ceil(p.revive_t))
		elif p.revive_wait and not gm.autopilot and int(r.revives_left[p.team]) > 0:
			rv = "已阵亡 · 按 R 读秒复活（%d 秒，全队本局还剩 %d 次）· 按 X 放弃" % [int(r.REVIVE_TIME), int(r.revives_left[p.team])]
		else:
			rv = "阵亡 · 等待下一回合"
	respawn_lbl.text = rv
	if board.visible and Engine.get_process_frames() % 15 == 0:
		_update_board()
	_update_subs()

## league matches of the human club: during the buy phase the bench player can come in for any of the three
func _update_subs() -> void:
	var show: bool = gm.can_substitute() and gm.captain != "" and not (gm.bench[0] as Array).is_empty()
	sub_box.visible = show
	if not show:
		_sub_sig = ""
		return
	var hs: Array = gm.team_heroes(0)
	var sig := ""
	for b in gm.bench[0]:
		sig += str(b.get("id", "")) + ","
	for h in hs:
		sig += str(h.profile.get("id", "")) + ";"
	if sig == _sub_sig:
		return
	_sub_sig = sig
	for c in sub_box.get_children():
		sub_box.remove_child(c)
		c.queue_free()
	var t := _label(15, Color(0.8, 0.9, 1.0))
	t.text = "换人（购买阶段）"
	sub_box.add_child(t)
	for bi in (gm.bench[0] as Array).size():
		var bp: Dictionary = gm.bench[0][bi]
		for si in hs.size():
			var h = hs[si]
			var b := shp._small_btn("%s 换下 %s（%s）" % [str(bp.get("name", "?")), str(h.profile.get("name", "?")), h.display_name()], 270)
			b.pressed.connect(func():
				if gm.substitute(0, si, bi):
					toast("%s 上场" % str(bp.get("name", "?")), Color(0.7, 1.0, 1.0), 2.0)
					_sub_sig = "")
			sub_box.add_child(b)

func _hud_round_started(n: int) -> void:
	_announce("第 %d 回合" % n, Color(0.6, 1.4, 2.0), 1.2)
	shp._refresh_inv()
	bc_cap_said = [false, false]
	bc_core_said = false
	if bc_watch:
		comment("第 %d 回合，双方进入购买阶段。%s" % [n, Commentary.economy(_short(gm.team_names[0]), _short(gm.team_names[1]), _gold_lead())])

func _hud_round_live(_n: int) -> void:
	_announce("开战！", Color(1.0, 0.85, 0.35), 0.9)
	if shp.shop_open:
		shp._close_shop()

func _hud_round_ended(_n: int, w: int, reason: String) -> void:
	var r = gm.rounds
	var col := Color(0.4, 1.6, 2.0) if w == 0 else (Color(2.0, 0.5, 0.5) if w == 1 else Color(1.4, 1.4, 1.4))
	var who: String = str(gm.team_names[w]) if w in [0, 1] else "双方"
	_announce("%s 赢下本回合（%s）" % [who, reason] if w >= 0 else "平局（%s）" % reason, col, 2.0)
	if bc_watch:
		comment(Commentary.round_end(_short(gm.team_names[w]) if w in [0, 1] else "", reason, r.score, r.to_win, _cn()))
	if gm.player != null and not bc_watch:
		var streak: int = r.loss_streak[gm.player.team]
		var pay: float = r.WIN_PAY if w == gm.player.team else r.loss_pay(streak)
		toast("回合收入 +%d 金%s" % [int(pay), "（连败 %d，补偿递增；下回合可原价卖出一件装备）" % streak if w != gm.player.team else ""], Color(1.0, 0.85, 0.3), 4.0)

# ============================================================ M4-5 转播 HUD
const BC_CYAN := Color(0.37, 0.91, 1.0)
const BC_RED := Color(1.0, 0.42, 0.42)

func _build_broadcast() -> void:
	bc_bug_bg = Panel.new()
	bc_bug_bg.add_theme_stylebox_override("panel", _panel_style(Color(0.03, 0.02, 0.09, 0.9), Color(1.0, 0.82, 0.25, 0.8)))
	bc_bug_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_place(bc_bug_bg, Control.PRESET_CENTER_TOP, -330, 4, 660, 62)
	hud.add_child(bc_bug_bg)
	bc_bug = shp._rt(26)
	bc_bug.autowrap_mode = TextServer.AUTOWRAP_OFF
	_place(bc_bug, Control.PRESET_CENTER_TOP, -322, 6, 644, 56)
	hud.add_child(bc_bug)
	bc_eco_bg = Panel.new()
	bc_eco_bg.add_theme_stylebox_override("panel", _panel_style(Color(0.03, 0.02, 0.09, 0.88), Color(0.3, 0.8, 1.0, 0.6)))
	bc_eco_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_place(bc_eco_bg, Control.PRESET_TOP_LEFT, 12, 8, 300, 96)
	hud.add_child(bc_eco_bg)
	bc_eco = shp._rt(14)
	bc_eco.autowrap_mode = TextServer.AUTOWRAP_OFF
	_place(bc_eco, Control.PRESET_TOP_LEFT, 20, 12, 284, 60)
	hud.add_child(bc_eco)
	bc_lead_back = ColorRect.new()
	bc_lead_back.color = BC_RED
	bc_lead_back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_place(bc_lead_back, Control.PRESET_TOP_LEFT, 22, 86, 276, 6)
	hud.add_child(bc_lead_back)
	bc_lead_a = ColorRect.new()
	bc_lead_a.color = BC_CYAN
	bc_lead_a.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bc_lead_back.add_child(bc_lead_a)
	bc_cmt_bg = Panel.new()
	bc_cmt_bg.add_theme_stylebox_override("panel", _panel_style(Color(0.03, 0.02, 0.09, 0.82), Color(1.0, 0.82, 0.25, 0.5)))
	bc_cmt_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_place(bc_cmt_bg, Control.PRESET_CENTER_BOTTOM, -380, -128, 760, 76)
	hud.add_child(bc_cmt_bg)
	bc_cmt_prev = _label(15, Color(0.7, 0.72, 0.85, 0.8), HORIZONTAL_ALIGNMENT_CENTER)
	_place(bc_cmt_prev, Control.PRESET_CENTER_BOTTOM, -372, -124, 744, 24)
	hud.add_child(bc_cmt_prev)
	bc_cmt = _label(21, Color(1.0, 0.95, 0.75), HORIZONTAL_ALIGNMENT_CENTER)
	_place(bc_cmt, Control.PRESET_CENTER_BOTTOM, -372, -96, 744, 36)
	hud.add_child(bc_cmt)
	bc_cards = Control.new()
	bc_cards.set_anchors_preset(Control.PRESET_FULL_RECT)
	bc_cards.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bc_cards.draw.connect(_draw_cards)
	hud.add_child(bc_cards)
	_build_cam_strip()
	_broadcast_visible(false, false)

func _broadcast_visible(on: bool, watch: bool) -> void:
	for c in [bc_bug_bg, bc_bug]:
		c.visible = on
	for c in [bc_eco_bg, bc_eco, bc_lead_back, bc_cmt, bc_cmt_prev, bc_cards, cam_strip]:
		c.visible = watch
	# spectating: nothing that belongs to one hero's controls (skill bar, stats, gold, shop)
	for c in [hero_bar, attr_panel, inv_panel]:
		if c != null:
			c.visible = not watch
	bc_cmt_bg.visible = false

## the match setup's "broadcast" block (made by ui/league_ui.gd) switches the league HUD on
func _broadcast_start() -> void:
	bc_info = (gm.last_cfg.get("setup", {}) as Dictionary).get("broadcast", {})
	bc_on = not bc_info.is_empty()
	bc_watch = bc_on and bool(bc_info.get("watch", false))
	_broadcast_visible(bc_on, bc_watch)
	score_rt.visible = not bc_on
	buff_lbl.visible = not bc_watch
	bc_cmt.text = ""
	bc_cmt_prev.text = ""
	bc_cap_said = [false, false]
	bc_core_said = false
	feed_box.offset_top = 400.0
	feed_box.offset_bottom = feed_box.offset_top + 220.0
	feed_box.visible = not bc_watch   # spectating: revives and substitutions are told by the commentary
	if bc_on:
		event_lbl.offset_top = 70.0
		event_lbl.offset_bottom = 94.0
	else:
		event_lbl.offset_top = 46.0
		event_lbl.offset_bottom = 70.0
	banner_box.offset_top = event_lbl.offset_bottom + 6.0
	banner_box.offset_bottom = banner_box.offset_top + 40.0
	kf_entries.clear()
	if bc_watch:
		comment("%s 对阵 %s，第 %d 图 · %s。" % [_short(gm.team_names[0]), _short(gm.team_names[1]), int(bc_info.get("map_no", 1)), str(bc_info.get("map_name", ""))])

func _cn() -> int:
	return int(gm.team_kills[0]) + int(gm.team_kills[1]) + (gm.rounds.round_n if gm.rounds != null else 0)

## the hero's player name with the hero in brackets ("阿杰（烬线）")
func cname(h) -> String:
	var pn: String = str(h.profile.get("name", ""))
	return ("%s（%s）" % [pn, h.display_name()]) if pn != "" else str(h.display_name())

## net worth of a team: gold in hand and the price of the items
func _worth(tm: int) -> int:
	var v := 0.0
	for h in gm.heroes:
		if h.team != tm:
			continue
		v += float(h.gold)
		for id in h.inv:
			v += float(ItemsDB.DB[id]["cost"])
	return int(v)

func _gold_lead() -> int:
	return _worth(0) - _worth(1)

## one line of commentary (watched league maps only); the previous line stays above it for a while
func comment(text: String) -> void:
	if not bc_watch:
		return
	bc_cmt_prev.text = bc_cmt.text
	bc_cmt.text = text
	bc_cmt_bg.visible = true
	bc_cmt_t = 8.0
	bc_cmt.modulate.a = 1.0

func _pips(n: int, total: int, col: String) -> String:
	var out := ""
	for i in total:
		out += ("[color=%s]●[/color]" % col) if i < n else "[color=#3a3f5c]●[/color]"
	return out

func _update_broadcast(r) -> void:
	if not bc_on:
		return
	var to_win: int = r.to_win
	var ss: Array = bc_info.get("series_score", [0, 0])
	bc_bug.text = "[center][color=#5fe8ff]%s[/color]  %s  [b][color=#ffd23f]%d : %d[/color][/b]  %s  [color=#ff6a6a]%s[/color][/center]\n[center][font_size=14][color=#8a92b8]第 %d 图 · %s · 第 %d 回合 %s · %s %d : %d[/color][/font_size][/center]" % [
		_short(gm.team_names[0]), _pips(r.score[0], to_win, "#5fe8ff"), r.score[0], r.score[1], _pips(r.score[1], to_win, "#ff6a6a"), _short(gm.team_names[1]),
		int(bc_info.get("map_no", 1)), str(bc_info.get("map_name", "")), r.round_n, _fmt(maxf(0.0, r.time_left())), str(bc_info.get("label", "")), int(ss[0]), int(ss[1])]
	if not bc_watch:
		return
	var lines := ""
	var w0 := _worth(0)
	var w1 := _worth(1)
	for tm in 2:
		var lv := 0.0
		var n := 0
		for h in gm.heroes:
			if h.team == tm:
				lv += float(h.level)
				n += 1
		lines += "[color=%s]%s[/color]  经济 %d   击倒 %d   均级 %.1f\n" % ["#5fe8ff" if tm == 0 else "#ff6a6a", _short(gm.team_names[tm]), w0 if tm == 0 else w1, int(gm.team_kills[tm]), lv / maxf(1.0, float(n))]
	bc_eco.text = lines
	bc_lead_a.size = Vector2(276.0 * clampf(float(w0) / maxf(1.0, float(w0 + w1)), 0.0, 1.0), 6.0)
	if r.phase == "live":
		if r.core_open() and not bc_core_said:
			bc_core_said = true
			comment(Commentary.core_open())
		for tm in 2:
			if float(r.capture[tm]) >= 0.7 and not bool(bc_cap_said[tm]):
				bc_cap_said[tm] = true
				comment(Commentary.capture_close(_short(gm.team_names[tm]), int(float(r.capture[tm]) * 100.0)))
	if bc_cmt_t > 0.0:
		bc_cmt_t -= get_process_delta_time()
		if bc_cmt_t < 1.0:
			bc_cmt.modulate.a = clampf(bc_cmt_t, 0.0, 1.0)
			bc_cmt_prev.modulate.a = clampf(bc_cmt_t, 0.0, 1.0)
		if bc_cmt_t <= 0.0:
			bc_cmt.text = ""
			bc_cmt_prev.text = ""
			bc_cmt_bg.visible = false
			bc_cmt_prev.modulate.a = 1.0

## the end of a watched map: the winner and the series standing
func _broadcast_map_end() -> void:
	var w: int = int(gm.winner)
	var wn: String = _short(gm.team_names[w]) if w in [0, 1] else "双方"
	center_lbl.label_settings.font_size = 60
	center_lbl.label_settings.font_color = BC_CYAN if w == 0 else BC_RED
	center_lbl.text = "%s 拿下第 %d 图" % [wn, int(bc_info.get("map_no", 1))]
	sub_lbl.text = "回合比分  %s  %d : %d  %s     用时 %s\n\n%s\n\n[ 回车 继续 ]" % [gm.team_names[0], gm.rounds.score[0], gm.rounds.score[1], gm.team_names[1], _fmt(gm.t),
		Commentary.map_end(wn, int(gm.rounds.score[0]), int(gm.rounds.score[1]))]
	comment(Commentary.map_end(wn, int(gm.rounds.score[0]), int(gm.rounds.score[1])))
	_flash(Color(1, 1, 1, 0.25))
