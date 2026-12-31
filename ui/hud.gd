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
const Orders = preload("res://game/orders.gd")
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
var hero_name_lbl: Label
var hold_lbl: Label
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
var attr_rt: RichTextLabel
var stats_panel: PanelContainer
var stats_rt: RichTextLabel
var score_rt: RichTextLabel
var board: PanelContainer
var board_rt: RichTextLabel
var minimap: Control
var respawn_lbl: Label
var sub_box: VBoxContainer      # league 4 选 3: substitutions in the buy phase
var sub_panel: PanelContainer
var _sub_sig := ""
# ---- M4-5 转播 HUD of league maps: scorebug (all league maps); economy panel and commentary (watched maps only)
## panels that belong to one hero's controls (hidden while spectating, A4)
var hero_bar: PanelContainer
var hero_pic: TextureRect
var end_dim: ColorRect
var top_bar: Control
## captain's orders (game/orders.gd): the bar in the lower left corner
var order_strip: Control
var _order_bg: StyleBoxFlat
var _order_hinted := false       # the first-time hint counts once per map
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
	if not Tok.owns(col):
		l.set_meta("arena", true)          # words over the fight: they keep their colour in every scheme
	l.horizontal_alignment = align
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l

func _place(c: Control, preset: int, l: float, tp: float, w: float, h: float) -> void:
	c.set_anchors_preset(preset)
	c.offset_left = l
	c.offset_top = tp
	c.offset_right = l + w
	c.offset_bottom = tp + h

const SkillCard := preload("res://ui/fine/skill_card.gd")
const UITheme := preload("res://ui/kit/ui_theme.gd")
const Skins := preload("res://ui/kit/skins.gd")
## the same toy block as the rest of the UI: rounded, with a thick lower edge
func _block(bg: Color, border: Color, radius := Tok.RADIUS, margin := Tok.SP_8) -> StyleBoxFlat:
	return UITheme.block(bg, border, radius, margin)

var _draw_sbs := {}
## cached rounded boxes for _draw functions
func _dsb(c: Color, r: int) -> StyleBoxFlat:
	var k := "%s/%d" % [c.to_html(), r]
	if not _draw_sbs.has(k):
		if _draw_sbs.size() > 200:
			_draw_sbs.clear()
		var sb := StyleBoxFlat.new()
		sb.bg_color = c
		sb.set_corner_radius_all(r)
		sb.anti_aliasing = true
		_draw_sbs[k] = sb
	return _draw_sbs[k]

func _panel_style(bg: Color, border: Color) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Tok.snap_color(bg)
	sb.border_color = Tok.snap_color(border)
	sb.set_border_width_all(Tok.BORDER)
	sb.set_corner_radius_all(Tok.RADIUS)
	sb.set_content_margin_all(Tok.SP_8)
	sb.anti_aliasing = true
	return sb

# ============================================================ HUD
func _build_ui() -> void:
	ui = CanvasLayer.new()
	ui.layer = 5
	add_child(ui)
	ui_root = Control.new()
	ui_root.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS      # rendered pictures, not pixel art
	ui_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	ui_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(ui_root)
	flash_rect = ColorRect.new()
	flash_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	flash_rect.color = Color(1, 1, 1, 0)
	flash_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# only the edges of the screen flash: a full-screen red at every hit hid the fight (2026-12-22)
	var sh := Shader.new()
	sh.code = "shader_type canvas_item;\nvoid fragment() { COLOR.a *= smoothstep(0.55, 1.25, length((UV - 0.5) * 2.0)) * 1.3; }"
	var fm := ShaderMaterial.new()
	fm.shader = sh
	flash_rect.material = fm
	ui_root.add_child(flash_rect)

	hud = Control.new()
	hud.set_anchors_preset(Control.PRESET_FULL_RECT)
	hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui_root.add_child(hud)

	time_lbl = _label(32, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER)
	_place(time_lbl, Control.PRESET_CENTER_TOP, -200, 8, 400, 40)
	hud.add_child(time_lbl)
	top_bar = Control.new()
	_place(top_bar, Control.PRESET_CENTER_TOP, -330, 0, 660, 104)
	top_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_bar.draw.connect(_draw_top)
	hud.add_child(top_bar)
	score_rt = shp._rt(30)
	score_rt.modulate.a = 0.0          # the text stays for tests; _draw_top draws the score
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
	_place(deny_lbl, Control.PRESET_CENTER_BOTTOM, -300, -176, 600, 30)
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

	# ---- bottom hero panel: portrait + name, health / mana, the four skills
	var bar := PanelContainer.new()
	hero_bar = bar
	_place(bar, Control.PRESET_CENTER_BOTTOM, -262, -138, 524, 128)
	bar.add_theme_stylebox_override("panel", _block(Tok.a(Tok.BG1, 0.95), Tok.LINE, 18, 8))
	hud.add_child(bar)
	var root := Control.new()
	root.custom_minimum_size = Vector2(504, 106)
	root.mouse_filter = Control.MOUSE_FILTER_PASS
	bar.add_child(root)
	var pf := Panel.new()
	pf.position = Vector2(0, 0)
	pf.size = Vector2(88, 104)
	pf.add_theme_stylebox_override("panel", _block(Tok.BG2, Tok.CYAN, 14, 0))
	pf.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(pf)
	hero_pic = Art.rect(null, Vector2(76, 76))
	hero_pic.position = Vector2(6, 3)
	pf.add_child(hero_pic)
	hero_name_lbl = _label(13, Tok.T1, HORIZONTAL_ALIGNMENT_CENTER)
	hero_name_lbl.position = Vector2(0, 80)
	hero_name_lbl.size = Vector2(88, 18)
	pf.add_child(hero_name_lbl)
	var hp_back := _bar_back(root, Vector2(98, 0), Vector2(406, 20))
	hp_fill = _bar_fill(hp_back, Tok.WIN)
	hp_txt = _label(12, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER)
	hp_txt.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	hp_txt.size = Vector2(406, 20)
	hp_back.add_child(hp_txt)
	var mp_back := _bar_back(root, Vector2(98, 23), Vector2(406, 12))
	mp_fill = _bar_fill(mp_back, Color("5f8dff"))
	mp_txt = _label(12, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER)
	mp_txt.visible = false
	mp_back.add_child(mp_txt)
	Kit.tip(mp_back, "法力：放技能要用，自动回复")
	# 3C order on screen: right-click signature skill first, then Q E R (the right-click lives in slot "w")
	var keys := ["w", "q", "e", "r"]
	for i in 4:
		_make_slot(root, keys[i], Vector2(98 + i * 103, 41), 58)
	silence_icon = Art.rect(Art.status("silence"), Vector2(34, 34))
	silence_icon.position = Vector2(470, -40)
	silence_icon.visible = false
	root.add_child(silence_icon)

	# ---- the captain's orders, left of the hero panel and as tall
	order_strip = Control.new()
	_place(order_strip, Control.PRESET_BOTTOM_LEFT, 12, -138, 354, 128)
	order_strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	order_strip.visible = false
	order_strip.draw.connect(_draw_orders)
	_order_bg = _block(Tok.a(Tok.BG1, 0.95), Tok.LINE, 18, 8)
	hud.add_child(order_strip)

	# what letting go of the held key does
	hold_lbl = _label(14, Tok.T1, HORIZONTAL_ALIGNMENT_CENTER)
	hold_lbl.position = Vector2(126, -40)
	hold_lbl.size = Vector2(350, 26)
	hold_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	hold_lbl.add_theme_stylebox_override("normal", _dsb(Tok.a(Tok.BG0, 0.82), 13))
	hold_lbl.visible = false
	root.add_child(hold_lbl)

	# ---- selected unit panel
	sel_panel = PanelContainer.new()
	_place(sel_panel, Control.PRESET_BOTTOM_LEFT, 16, -300, 300, 150)
	sel_panel.add_theme_stylebox_override("panel", _block(Tok.a(Tok.BG1, 0.95), Tok.LOSE, 16))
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
	board.add_theme_stylebox_override("panel", _block(Tok.a(Tok.BG1, 0.98), Tok.LINE, 18, 14))
	board.visible = false
	hud.add_child(board)
	board_rt = shp._rt(15)
	board.add_child(board_rt)
	# on the left, where the shop (it covers the right two thirds) never reaches
	sub_panel = PanelContainer.new()
	_place(sub_panel, Control.PRESET_TOP_LEFT, 16, 232, 312, 0)
	sub_panel.add_theme_stylebox_override("panel", _block(Tok.a(Tok.BG1, 0.97), Tok.LINE, 18, 12))
	sub_panel.visible = false
	hud.add_child(sub_panel)
	sub_box = VBoxContainer.new()
	sub_box.add_theme_constant_override("separation", 4)
	sub_panel.add_child(sub_box)

	# the end of a map: a card behind the texts, so they never lie on top of the heroes
	end_dim = ColorRect.new()
	end_dim.color = Tok.a(Tok.BG0, 0.62)
	end_dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	end_dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	end_dim.visible = false
	ui_root.add_child(end_dim)
	var ec := Panel.new()
	ec.add_theme_stylebox_override("panel", _block(Tok.BG1, Tok.LINE, 28, 0))
	ec.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_place(ec, Control.PRESET_CENTER, -360, -220, 720, 400)
	end_dim.add_child(ec)
	center_lbl = _label(84, Color(0.4, 1.0, 1.0), HORIZONTAL_ALIGNMENT_CENTER)
	center_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_place(center_lbl, Control.PRESET_CENTER, -640, -206, 1280, 110)
	ui_root.add_child(center_lbl)
	sub_lbl = _label(20, Color(0.9, 0.88, 1.0), HORIZONTAL_ALIGNMENT_CENTER)
	_place(sub_lbl, Control.PRESET_CENTER, -340, -80, 680, 250)
	ui_root.add_child(sub_lbl)
	_build_broadcast()

func _bar_back(root: Control, p: Vector2, sz: Vector2) -> Panel:
	var b := Panel.new()
	b.position = p
	b.size = sz
	b.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
	b.add_theme_stylebox_override("panel", _dsb(Tok.BG0, int(sz.y / 2.0)))
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(b)
	return b

## the coloured part of a bar with a lighter strip on top; its owner sets size.x
func _bar_fill(back: Panel, col: Color) -> ColorRect:
	var f := ColorRect.new()
	f.color = col
	f.size = back.size
	f.mouse_filter = Control.MOUSE_FILTER_IGNORE
	back.add_child(f)
	var hi := ColorRect.new()
	hi.color = Tok.a(Color.WHITE, 0.28)
	hi.set_anchors_preset(Control.PRESET_TOP_WIDE)
	hi.offset_top = 2
	hi.offset_bottom = maxf(3.0, back.size.y * 0.32)
	hi.mouse_filter = Control.MOUSE_FILTER_IGNORE
	f.add_child(hi)
	return f

func _make_slot(root: Control, key: String, pos: Vector2, size: float) -> void:
	var box := Control.new()
	box.position = pos
	box.size = Vector2(size + 40, size + 8)
	box.mouse_filter = Control.MOUSE_FILTER_STOP
	root.add_child(box)
	var icon := Art.rect(null, Vector2(size, size))
	box.add_child(icon)
	var cdr := Panel.new()
	cdr.add_theme_stylebox_override("panel", _dsb(Color(0.05, 0.03, 0.14, 0.72), 12))
	cdr.size = Vector2(size, 0)
	cdr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(cdr)
	var cdl := _label(24, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER)
	cdl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	cdl.size = Vector2(size, size)
	box.add_child(cdl)
	# to the right of the tile: the key on a cap, the mana cost
	var cap := Panel.new()
	cap.position = Vector2(size + 4, 7)
	cap.size = Vector2(34 if key == "w" else 24, 24)
	cap.add_theme_stylebox_override("panel", _block(Tok.T1, Tok.T3, 7, 0))
	cap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(cap)
	var kl := _label(13, Tok.BG0, HORIZONTAL_ALIGNMENT_CENTER)
	kl.label_settings.outline_size = 0
	kl.text = "右键" if key == "w" else key.to_upper()
	kl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	kl.size = cap.size - Vector2(0, 3)
	cap.add_child(kl)
	var ml := _label(12, Color("9fbcff"))
	ml.position = Vector2(size + 5, 35)
	ml.size = Vector2(36, 16)
	box.add_child(ml)
	slots[key] = {"box": box, "icon": icon, "cd": cdr, "cdl": cdl, "mana": ml, "size": size, "cap": cap, "key": kl}

## the HUD of the new look (ui/fine/hud_skin.gd), null = today's
var skin = null
func _skin() -> void:
	Skins.use(Skins.wanted(), get_tree())
	if app != null and app.dress != null:
		app.dress.again()
	if app != null and app.get("lg") != null and app.lg != null and app.lg.shell != null:
		app.lg.shell.restyle()
		if app.lg.root != null and app.lg.root.visible:
			app.lg.refresh()
	if skin != null:
		skin.recolor()
	if GameSettings.fine_art and skin == null:
		skin = preload("res://ui/fine/hud_skin.gd").new()
		skin.attach(self)
	elif not GameSettings.fine_art and skin != null:
		skin.clear_end()
		skin.detach()
		skin = null

## re-skin the skill bar for the player's hero
func _setup_hud() -> void:
	_skin()
	hero_pic.texture = Art.hero(str(gm.player.hid))
	hero_name_lbl.text = str(gm.player.display_name())
	var icons: Dictionary = gm.player.def["icons"]
	for key in slots:
		var sl: Dictionary = slots[key]
		if key != "attr":
			(sl["icon"] as TextureRect).texture = gm.TEX[icons[key]]
			SkillCard.live(sl["box"], key)
			# a passive has nothing to press: the cap says so instead of naming a key
			var pas: bool = gm.player.sdef[key]["type"] == "passive"
			var cap: Panel = sl["cap"]
			cap.size = Vector2(34 if pas or key == "w" else 24, 24)
			cap.add_theme_stylebox_override("panel", _block(Color("8f86c9") if pas else Tok.T1, Color("5d5499") if pas else Tok.T3, 7, 0))
			var kl: Label = sl["key"]
			kl.text = "被动" if pas else "右键" if key == "w" else key.to_upper()
			kl.size = cap.size - Vector2(0, 3)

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
	end_dim.visible = true
	Engine.time_scale = 1.0
	shp._close_shop()
	center_lbl.modulate.a = 1.0
	sub_lbl.modulate.a = 1.0
	center_lbl.label_settings.font_size = 72
	respawn_lbl.text = ""
	if bc_watch and gm.rounds != null:
		_broadcast_map_end()
		_end_later(win)
		return
	if win:
		center_lbl.label_settings.font_color = Tok.WARN
		center_lbl.text = "胜 利"
		_flash(Color(1, 1, 1, 0.6))
	else:
		center_lbl.label_settings.font_color = Tok.LOSE
		center_lbl.text = "惜 败"
	if gm.rounds != null:
		var league: bool = bool(gm.last_cfg.get("setup", {}).get("league", false))
		sub_lbl.text = "%s  %s  %d  :  %d  %s     用时 %s\n\n%s：%s   %d / %d / %d\n\n%s" % [
			"总分" if gm.rounds.obj.scored else "回合", gm.team_names[0], gm.rounds.score[0], gm.rounds.score[1], gm.team_names[1], _fmt(gm.t),
			("你" if not gm.autopilot else str(gm.player.profile.get("name", "你"))), gm.player.display_name(), gm.player.kills, gm.player.deaths, gm.player.assists,
			"[ 回车 查看本图结算 ]" if league else "[ R 再来一局    Esc 返回菜单 ]"]

	if skin != null:
		center_lbl.modulate.a = 0.0
	_end_later(win)

## first the heroes celebrate or hang their heads (view/rig_hero.gd finale), then the card comes in
const END_SCENE := 2.7
func _end_later(win: bool) -> void:
	for c in [hero_bar, inv_panel, minimap, order_strip, top_bar]:
		c.visible = false
	event_lbl.text = ""
	if vw.get("toy") != true or DisplayServer.get_name() == "headless":
		if skin != null and not bc_watch:
			skin.ended(win)
		return
	if bc_watch:
		_announce(center_lbl.text, Tok.CYAN if int(gm.winner) == 0 else Tok.LOSE, 2.0)
	else:
		_announce("胜利！" if win else "惜败", Tok.WARN if win else Tok.LOSE, 2.0)
	var keep := [center_lbl.modulate.a, end_dim.modulate.a]
	end_dim.modulate.a = 0.0
	center_lbl.modulate.a = 0.0
	sub_lbl.modulate.a = 0.0
	var match_id: int = gm.get_meta("nr", 0)
	get_tree().create_timer(END_SCENE).timeout.connect(func() -> void:
		if gm.state != C.S.END or int(gm.get_meta("nr", 0)) != match_id:
			return
		feed_box.visible = false
		toast_box.visible = false
		if skin != null and not bc_watch:
			skin.ended(win)
			if not bool(gm.last_cfg.get("setup", {}).get("league", false)):
				skin.numbers()
				sub_lbl.text = ""
		var tw := create_tween().set_parallel()
		tw.tween_property(end_dim, "modulate:a", keep[1], 0.25)
		tw.tween_property(center_lbl, "modulate:a", keep[0], 0.25)
		tw.tween_property(sub_lbl, "modulate:a", 1.0, 0.25))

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
	flash_rect.color = c if skin == null else Color(c, c.a * 0.38)      # on the dark ground of the new look it counts double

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
	if skin != null:
		skin.announce(text, c, dur)
		return
	for old in banner_box.get_children():
		old.queue_free()
	var strip := Panel.new()
	strip.add_theme_stylebox_override("panel", _block(Tok.BG1, c, 16, 0))
	strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	strip.size = Vector2(520, 48)
	strip.position = Vector2(-260, 0)
	banner_box.add_child(strip)
	var l := _label(24, c, HORIZONTAL_ALIGNMENT_CENTER)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.text = text
	l.size = Vector2(520, 43)
	strip.add_child(l)
	strip.modulate.a = 0.0
	var tw := strip.create_tween()
	tw.tween_property(strip, "modulate:a", 1.0, 0.12)
	tw.tween_interval(maxf(dur, 1.6))
	tw.tween_property(strip, "modulate:a", 0.0, 0.4)
	tw.tween_callback(strip.queue_free)

## icon kill feed (A6): killer icon -> victim icon, in side colours, under the minimap
func kill_entry(k, v) -> void:
	if skin != null:
		skin.downed(k, v)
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
		if skin != null:
			var u: float = clampf((6.0 - float(e["t"])) / 0.22, 0.0, 1.0)
			x += (w + 30.0) * pow(1.0 - u, 3.0)
			skin.slab(kf_layer, Rect2(x - 8, y, w + 24, 32), Tok.a(Tok.BG0, 0.86 * a))
			skin.slab(kf_layer, Rect2(x - 12, y, 14, 32), Tok.a(Tok.AMBER if k != null and k.is_player else Tok.side(k.team, vt) if k != null else Tok.T3, a))
			if u >= 1.0 and float(e["t"]) > 5.5:
				skin.slab(kf_layer, Rect2(x - 8, y, w + 24, 32), Color(1, 1, 1, (float(e["t"]) - 5.5) * 0.9))
		else:
			kf_layer.draw_style_box(_dsb(Tok.a(Tok.BG1, snappedf(0.92 * a, 0.1)), 12), Rect2(x, y, w, 32))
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
	var ra: int = int(r.size.x * 0.28)
	c.draw_style_box(_dsb(Tok.a(side, snappedf(a, 0.1)), ra), r)
	c.draw_style_box(_dsb(Tok.a(side.lerp(Tok.BG1, 0.72), snappedf(a, 0.1)), ra - 1), r.grow(-2))
	var tex: Texture2D = Art.head(str(h.hid)) if skin != null else h.portrait()
	if tex != null:
		Art.draw_round(c, tex, r.grow(-2), ra - 2, Tok.a(Color.WHITE, a))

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
			bc_cards.draw_style_box(_dsb(Tok.edge(side), 14), Rect2(x, y + 2, 236, 54))
			bc_cards.draw_style_box(_dsb(Tok.BG1, 13), Rect2(x + 2, y, 232, 53))
			_draw_icon(bc_cards, h, Rect2(x + 9, y + 7, 40, 40), side, a)
			bc_cards.draw_string(f, Vector2(x + 56, y + 19), _pname(h), HORIZONTAL_ALIGNMENT_LEFT, 110, 14, Tok.a(Tok.T1, a))
			bc_cards.draw_string(f, Vector2(x + 168, y + 19), str(h.display_name()), HORIZONTAL_ALIGNMENT_RIGHT, 48, 12, Tok.a(Tok.T2, a))
			bc_cards.draw_style_box(_dsb(Tok.BG0, 4), Rect2(x + 56, y + 25, 160, 9))
			if h.hp > 0.0 and not dead:
				bc_cards.draw_style_box(_dsb(side, 4), Rect2(x + 56, y + 25, maxf(8.0, 160.0 * clampf(h.hp / h.max_hp, 0.0, 1.0)), 9))
			if h.barrier > 0.0:
				bc_cards.draw_rect(Rect2(x + 56, y + 35, 160.0 * clampf(h.barrier / h.max_hp, 0.0, 1.0), 2), Tok.T1)
			# ultimate ready: a filled amber dot; on cooldown: an empty ring
			var ult_ok: bool = float(h.cds.get("r", 1.0)) <= 0.0 and not dead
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
		bc_cards.draw_string(f, Vector2(hx, hy + 12), "%s · 买活 %d" % [_short(gm.team_names[tm]), int(gm.rounds.revives_left[tm])], HORIZONTAL_ALIGNMENT_LEFT if tm == 0 else HORIZONTAL_ALIGNMENT_RIGHT, 160, 12, side)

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
	if p.has_buff("might"): buffs.append("强攻 %ds" % int(ceil(float(p.buffs["might"]["t"]))))
	if p.has_buff("haste"): buffs.append("加速 %ds" % int(ceil(float(p.buffs["haste"]["t"]))))
	if p.has_buff("dr"): buffs.append("减伤 %d%%" % int(p.buff_v("dr") * 100.0))
	buff_lbl.text = "   ".join(PackedStringArray(buffs))
	shp._update_ui_v3(delta)
	if skin != null:
		skin.step(delta)
	hp_fill.size.x = 406.0 * clampf(p.hp / p.max_hp, 0.0, 1.0)
	hp_txt.text = "%d / %d   +%.1f" % [int(p.hp), int(p.max_hp), p.hp_regen()]
	mp_fill.size.x = 406.0 * clampf(p.mana / p.mana_max, 0.0, 1.0)
	mp_txt.text = "%d / %d   +%.1f" % [int(p.mana), int(p.mana_max), p.mp_regen()]
	silence_icon.visible = p.silence > 0.0
	hold_lbl.visible = inp.targeting != ""
	if hold_lbl.visible:
		hold_lbl.text = "松开 %s 释放「%s」    %s取消" % ["右键" if inp.targeting == "w" else inp.targeting.to_upper(), p.sdef[inp.targeting]["name"], "Esc " if inp.targeting == "w" else "右键 "]
	for s in slots:
		var sl: Dictionary = slots[s]
		var size: float = sl["size"]
		var icon := sl["icon"] as TextureRect
		icon.modulate = Color(1, 1, 1)
		var active: bool = s != "attr" and p.sdef[s]["type"] != "passive"
		var cdv := 0.0
		var cdmax := 1.0
		if active:
			cdv = float(p.cds[s])
			cdmax = p.skill_cd(s)
		var frac := clampf(cdv / maxf(cdmax, 0.01), 0.0, 1.0)
		(sl["cd"] as Control).size = Vector2(size, size * frac)
		(sl["cdl"] as Label).text = ("%d" % int(ceil(cdv))) if cdv > 0.0 else ""
		var ml := sl["mana"] as Label
		if active:
			var mc: float = p.sv(s, "mana")
			ml.text = "%d" % int(mc)
			ml.label_settings.font_color = Color(0.5, 0.7, 1.0) if p.mana >= mc else Color(1.0, 0.3, 0.3)
		else:
			ml.text = ""
		if p.silence > 0.0 and active:
			icon.modulate = Color(0.6, 0.3, 0.8)
		if s == inp.targeting:
			icon.modulate = Color(1.8, 1.8, 1.2)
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
			sel_name.text = "%s  %s" % [sel.display_name(), ("（队友）" if sel.team == p.team else "（对方）")]
			sel_hp.text = "生命 %d / %d%s\n物防 %d（减伤 %d%%）   法防 %d（减伤 %d%%）\n%d / %d / %d   攻击力 %d" % [int(sel.hp), int(sel.max_hp), extra, int(arm), int(round((1.0 - gm.def_mult(arm)) * 100.0)), int(sel.mr_val()), int(round((1.0 - gm.def_mult(sel.mr_val())) * 100.0)), sel.kills, sel.deaths, sel.assists, int(sel.atk_dmg())]
			var names := []
			for id in sel.inv:
				names.append(ItemsDB.DB[id]["name"])
			sel_desc.text = "装备：" + ("、".join(PackedStringArray(names)) if not names.is_empty() else "无")
	else:
		sel_panel.visible = false

func _update_board() -> void:
	var txt := ""
	if gm.rounds != null and gm.rounds.obj.scored:
		var qs := []
		for e in gm.rounds.history:
			qs.append("%d : %d" % [int(e["points"][0]), int(e["points"][1])])
		txt = "[center][b][color=#ffd76a]计分板[/color][/b]   [color=#c3bbe8]第 %d 小节 · 总分 %d : %d%s[/color][/center]\n" % [gm.rounds.round_n, gm.rounds.score[0], gm.rounds.score[1],
			(" · 前面几节 " + "，".join(PackedStringArray(qs))) if not qs.is_empty() else ""]
		txt += "[center][font_size=12][color=#c3bbe8]%s。每节结束双方各 +%d 金%s。[/color][/font_size][/center]\n" % [gm.rounds.obj.rule_line(), int(gm.rounds.obj.pay), "，落后的一方多 %d" % int(gm.rounds.obj.pay_help) if gm.rounds.obj.pay_help > 0.0 else ""]
	elif gm.rounds != null:
		txt = "[center][b][color=#ffd76a]计分板[/color][/b]   [color=#c3bbe8]第 %d 回合 · 回合比分 %d : %d · 先赢 %d 回合获胜 · 买活次数 %d / %d[/color][/center]\n" % [gm.rounds.round_n, gm.rounds.score[0], gm.rounds.score[1], gm.rounds.to_win, int(gm.rounds.revives_left[0]), int(gm.rounds.revives_left[1])]
		# the round rules live here instead of two long toasts over the battlefield (A6)
		txt += "[center][font_size=12][color=#c3bbe8]每回合开局有购买时间；%s。阵亡后可以买活：3 秒归队，第一次 %d 金，每次再加 %d，全队共享次数。赢一回合 +%d，输一回合 +%d 起，连败递增，输方可原价卖出一件装备。[/color][/font_size][/center]\n" % [gm.rounds.obj.rule_line(), int(gm.rounds.REVIVE_COST), int(gm.rounds.REVIVE_MORE), int(gm.rounds.WIN_PAY), int(gm.rounds.LOSS_PAY_BASE)]
	for tm in 2:
		var hc := "#62d2ff" if tm == 0 else "#ff6f7e"
		txt += "\n[color=%s][b]%s  %d[/b][/color]\n" % [hc, str(gm.team_names[tm]), gm.team_kills[tm]]
		for h in gm.heroes:
			if h.team != tm: continue
			var names := []
			for id in h.inv:
				names.append(ItemsDB.DB[id]["name"])
			var st := ""
			if h.dead:
				st = ("[color=#6fe39a]复活 %ds[/color]" % int(ceil(h.revive_t))) if h.revive_t >= 0.0 else "[color=#ff6f7e]阵亡[/color]"
			var nb: Dictionary = gm.numbers_of(h)
			var heal_txt := "   伤害 %d   承伤 %d" % [int(nb["dmg"]), int(nb["taken"])] + (("   治疗 %d" % int(nb["heal"])) if float(nb["heal"]) >= 1.0 else "")
			txt += "  %s%s[color=#c3bbe8]（%s）[/color]   %d / %d / %d   金 %d%s   %s %s\n" % [
				("[color=#ffd76a]你·[/color]" if h.is_player else ""), h.display_name(), HeroesDB.ROLE_NAMES[h.role()], h.kills, h.deaths, h.assists, int(h.gold),
				heal_txt, "、".join(PackedStringArray(names)), st]
	board_rt.text = txt

func _hud_world_cleared() -> void:
	end_dim.visible = false
	if skin != null:
		skin.clear_end()
	order_strip.visible = false
	_order_hinted = false
	kf_entries.clear()
	for c in banner_box.get_children():
		c.queue_free()
	for c in feed_box.get_children():
		c.queue_free()
	for c in toast_box.get_children():
		c.queue_free()

func _hud_match_started() -> void:
	gm.set_meta("nr", int(gm.get_meta("nr", 0)) + 1)
	end_dim.modulate.a = 1.0
	center_lbl.modulate.a = 1.0
	sub_lbl.modulate.a = 1.0
	top_bar.visible = true
	toast_box.visible = true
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

## the score plate of a match that is not on air: two team blocks, the round and the clock, round pips, capture bars
func _draw_top() -> void:
	if gm.rounds == null or bc_on or gm.player == null:
		return
	if skin != null:
		skin.top(top_bar)
		return
	var r = gm.rounds
	var o := top_bar
	var W := 660.0
	var f: Font = Tok.pixel
	for tm in 2:
		var c: Color = Tok.side(tm, gm.viewer_team())
		var x: float = 0.0 if tm == 0 else W - 236.0
		o.draw_style_box(_dsb(Tok.edge(c), 14), Rect2(x, 9, 236, 42))
		o.draw_style_box(_dsb(c, 14), Rect2(x, 6, 236, 41))
		var nx: float = x + 14.0
		o.draw_string(f, Vector2(nx, 34), _short(gm.team_names[tm]), HORIZONTAL_ALIGNMENT_LEFT if tm == 0 else HORIZONTAL_ALIGNMENT_RIGHT, 208, 20, Tok.BG0)
		if r.obj.scored:            # 乱战: the points of the quarters so far
			for i in r.history.size():
				var bx: float = x + 236.0 - 46.0 - (r.history.size() - 1 - i) * 30.0 if tm == 0 else x + 14.0 + i * 30.0
				o.draw_style_box(_dsb(Tok.a(Tok.BG0, 0.32), 7), Rect2(bx, 16, 26, 21))
				o.draw_string(f, Vector2(bx, 33), str(int(r.history[i]["points"][tm])), HORIZONTAL_ALIGNMENT_CENTER, 26, 16, Tok.T1)
		for i in (0 if r.obj.scored else int(r.to_win)):
			var px: float = x + 236.0 - 22.0 - i * 17.0 - (12.0 if tm == 0 else 0.0) if tm == 0 else x + 34.0 + i * 17.0
			o.draw_circle(Vector2(px, 27), 6.0, Tok.a(Tok.BG0, 0.35))
			if i < int(r.score[tm]):
				o.draw_circle(Vector2(px, 27), 5.0, Tok.T1)
	o.draw_style_box(_dsb(Tok.LINE, 18), Rect2(W / 2 - 104, 2, 208, 58))
	o.draw_style_box(_dsb(Tok.BG1, 17), Rect2(W / 2 - 102, 2, 204, 53))
	var clock: String = _fmt(maxf(0.0, r.time_left()))
	o.draw_string(f, Vector2(W / 2 - 100, 34), str(int(r.score[0])), HORIZONTAL_ALIGNMENT_CENTER, 52, 32 if int(r.score[0]) < 100 else 23, Tok.side(0, gm.viewer_team()))
	o.draw_string(f, Vector2(W / 2 + 48, 34), str(int(r.score[1])), HORIZONTAL_ALIGNMENT_CENTER, 52, 32 if int(r.score[1]) < 100 else 23, Tok.side(1, gm.viewer_team()))
	o.draw_string(f, Vector2(W / 2 - 52, 28), clock, HORIZONTAL_ALIGNMENT_CENTER, 104, 24, Tok.T1)
	o.draw_string(Tok.sans, Vector2(W / 2 - 60, 46), "加时" if r.obj.scored and r.obj.overtime else "第 %d %s" % [int(r.round_n), r.obj.unit_word()], HORIZONTAL_ALIGNMENT_CENTER, 120, 12, Tok.T2)
	_draw_capture(o, W / 2, 62.0)

## both sides' share of the core, growing from the middle outwards
func _draw_capture(o: Control, cx: float, y: float) -> void:
	var r = gm.rounds
	if r.phase != "live" or not r.obj.is_open():
		return
	if gm.vw != null and gm.vw.mv != null:
		gm.vw.mv.bar(o, cx, y)
		return
	if r.obj.id == "cart":
		_draw_cart_bar(o, cx, y)
		return
	for tm in 2:
		var c: Color = Tok.side(tm, gm.viewer_team())
		var k: float = clampf(r.obj.progress(tm), 0.0, 1.0)
		var x: float = cx - 156.0 if tm == 0 else cx + 6.0
		o.draw_style_box(_dsb(Tok.a(Tok.BG0, 0.9), 6), Rect2(x, y, 150, 12))
		if k > 0.02:
			var w: float = maxf(10.0, 146.0 * k)
			o.draw_style_box(_dsb(c, 5), Rect2(x + 148.0 - w if tm == 0 else x + 2.0, y + 2, w, 8))

## 推车: one track from gate to gate, filled from the middle to where the cart is
func _draw_cart_bar(o: Control, cx: float, y: float) -> void:
	var ob = gm.rounds.obj
	var half := 150.0
	o.draw_style_box(_dsb(Tok.a(Tok.BG0, 0.9), 6), Rect2(cx - half - 6, y, half * 2 + 12, 12))
	var k: float = clampf(ob.s / ob.length, -1.0, 1.0)
	if absf(k) > 0.02:
		var c: Color = Tok.side(0 if k > 0.0 else 1, gm.viewer_team())
		o.draw_style_box(_dsb(c, 4), Rect2(cx + minf(0.0, k) * half, y + 2, absf(k) * half, 8))
	for tm in 2:
		o.draw_style_box(_dsb(Tok.side(tm, gm.viewer_team()), 4), Rect2(cx - half - 12 if tm == 0 else cx + half + 4, y - 3, 8, 18))
	o.draw_rect(Rect2(cx - 1, y + 1, 2, 10), Tok.T3)
	var p := Vector2(cx + k * half, y + 6)
	o.draw_circle(p, 10.0, Tok.BG0)
	o.draw_circle(p, 8.0, Tok.WARN if ob.pushing in [-1, 2] else Tok.side(ob.pushing, gm.viewer_team()))

func _update_rounds_hud(p) -> void:
	var r = gm.rounds
	top_bar.queue_redraw()
	order_strip.visible = gm.orders != null and gm.state == C.S.PLAY and r.phase == "live" and not shp.shop_open and not bc_watch \
		and gm.orders.locked() == ""
	if order_strip.visible:
		order_strip.queue_redraw()
	if attr_panel != null:
		attr_panel.visible = shp.shop_open and not bc_watch
	score_rt.text = "[center][color=#62d2ff]%s  %d[/color]   [color=#c3bbe8]第 %d %s · %s[/color]   [color=#ff6f7e]%d  %s[/color][/center]" % [
		_short(gm.team_names[0]), r.score[0], r.round_n, r.obj.unit_word(), _fmt(maxf(0.0, r.time_left())), r.score[1], _short(gm.team_names[1])]
	var txt := ""
	match r.phase:
		"buy":
			txt = "购买阶段 · %d 秒后开战%s" % [int(ceil(r.time_left())), "" if bc_watch else "（B 商店 · 空格 准备好了）"]
			if p.refund_tokens > 0 and not bc_watch:
				txt += " · 本回合可原价卖出一件装备"
		"live":
			if r.practice:
				txt = "热手练习 · 打木桩，练完自动结束"
			else:
				txt = r.obj.hud_line(_short(gm.team_names[0]), _short(gm.team_names[1]), bc_on)
		"post":
			txt = "" if gm.state == C.S.END else "本节结束" + ("" if r.map_over() else " · 下一节即将开始") if r.obj.scored else "回合结束 · 下一回合即将开始"
	event_lbl.text = txt
	_update_broadcast(r)
	var rv := ""
	if p.dead and gm.state == C.S.PLAY and r.phase == "live":
		if p.revive_t >= 0.0:
			rv = "复活倒计时 %d 秒" % int(ceil(p.revive_t))
		elif p.revive_wait and not gm.autopilot and int(r.revives_left[p.team]) > 0:
			var why: String = r.revive_block(p)
			var cost: int = int(r.revive_cost(p))
			rv = "按 R 买活 · %s · %d 秒后归队（全队还剩 %d 次）   X 放弃" % ["免费" if cost == 0 else "%d 金" % cost, int(r.REVIVE_TIME), int(r.revives_left[p.team])] if why == "" else "已阵亡 · " + why
		else:
			rv = "阵亡 · 等待下一回合"
	respawn_lbl.text = rv
	if board.visible and Engine.get_process_frames() % 15 == 0:
		_update_board()
	_update_subs()

## league matches of the human club: during the buy phase the bench player can come in for any of the three
func _update_subs() -> void:
	var show: bool = gm.can_substitute() and gm.captain != "" and not (gm.bench[0] as Array).is_empty()
	sub_panel.visible = show and not stats_panel.visible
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
	var t := _label(15, Tok.T2)
	t.label_settings.outline_size = 0
	t.text = "换人（只在购买阶段）"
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
	if skin == null and GameSettings.fine_art:        # the first round starts before the match says so: the first banner has the new look too
		_skin()
	_announce("第 %d %s" % [n, gm.rounds.obj.unit_word()], Color(0.6, 1.4, 2.0), 1.2)
	shp._refresh_inv()
	bc_cap_said = [false, false]
	bc_core_said = false
	if bc_watch:
		comment("第 %d %s，双方进入购买阶段。%s" % [n, gm.rounds.obj.unit_word(), Commentary.economy(_short(gm.team_names[0]), _short(gm.team_names[1]), _gold_lead())])

func _hud_round_live(_n: int) -> void:
	_announce("开战！", Color(1.0, 0.85, 0.35), 0.9)
	if shp.shop_open:
		shp._close_shop()
	_order_hint()

func _hud_round_ended(_n: int, w: int, reason: String) -> void:
	var r = gm.rounds
	var col := Color(0.4, 1.6, 2.0) if w == 0 else (Color(2.0, 0.5, 0.5) if w == 1 else Color(1.4, 1.4, 1.4))
	var who: String = str(gm.team_names[w]) if w in [0, 1] else "双方"
	if r.obj.scored:
		var e: Dictionary = r.history.back()
		_announce("第 %d 节  %d : %d   总分 %d : %d" % [r.round_n, int(e["points"][0]), int(e["points"][1]), int(r.score[0]), int(r.score[1])], col, 2.4)
		if bc_watch:
			comment("第 %d 节打完，%s总分 %d 比 %d。" % [r.round_n, (_short(who) + " 拿下这一节，") if w >= 0 else "", int(r.score[0]), int(r.score[1])])
		elif gm.player != null and not r.map_over():
			var trail: bool = r.obj.ahead() == 1 - gm.player.team
			toast("小节收入 +%d 金%s" % [int(r.obj.pay + (r.obj.pay_help if trail else 0.0)), "（落后方多 %d）" % int(r.obj.pay_help) if trail and r.obj.pay_help > 0.0 else ""], Color(1.0, 0.85, 0.3), 4.0)
		return
	_announce("%s 赢下本回合（%s）" % [who, reason] if w >= 0 else "平局（%s）" % reason, col, 2.0)
	if bc_watch:
		comment(Commentary.round_end(_short(gm.team_names[w]) if w in [0, 1] else "", reason, r.score, r.to_win, _cn()))
	if gm.player != null and not bc_watch:
		var streak: int = r.loss_streak[gm.player.team]
		var pay: float = r.WIN_PAY if w == gm.player.team else r.loss_pay(streak)
		toast("回合收入 +%d 金%s" % [int(pay), "（连败 %d，补偿递增；下回合可原价卖出一件装备）" % streak if w != gm.player.team else ""], Color(1.0, 0.85, 0.3), 4.0)

# ============================================================ captain's orders
## told once at the start of the fight, on at most 3 maps, until the player has given an order (kept in the settings)
func _order_hint() -> void:
	if _order_hinted or gm.orders == null or gm.orders.locked() != "" or bc_watch or GameSettings.orders_used or GameSettings.orders_hints >= 3:
		return
	_order_hinted = true
	GameSettings.orders_hints += 1
	GameSettings.save_all()
	toast("你是队长：按 1–4 指挥全队，指着对手或队友按 F", Tok.WARN, 6.0)

## one order block: lit while the order is out, with the time left along its lower edge
func _order_block(r: Rect2, key: String, active: Dictionary) -> Color:
	var lit: bool = not active.is_empty()
	order_strip.draw_style_box(_dsb(Tok.CYAN if lit else Tok.BG2, 10), r)
	var cap := Rect2(r.position + Vector2(5, 5), Vector2(18, 18))
	order_strip.draw_style_box(_dsb(Tok.T1, 5), cap)
	order_strip.draw_string(Tok.pixel if Tok.pixel != null else ThemeDB.fallback_font, cap.position + Vector2(0, 14), key, HORIZONTAL_ALIGNMENT_CENTER, 18, 14, Tok.BG0)
	if lit:
		var k: float = clampf((float(active["until"]) - gm.t) / float(Orders.DEFS[active["id"]]["dur"]), 0.0, 1.0)
		var bar := Rect2(r.position + Vector2(6, r.size.y - 9), Vector2(r.size.x - 12, 5))
		order_strip.draw_style_box(_dsb(Tok.a(Tok.BG0, 0.45), 2), bar)
		order_strip.draw_rect(Rect2(bar.position, Vector2(bar.size.x * k, bar.size.y)), Tok.BG0)
	return Tok.BG0 if lit else Tok.T1

func _draw_orders() -> void:
	var od = gm.orders
	if od == null or gm.player == null:
		return
	var f: Font = Tok.sans if Tok.sans != null else ThemeDB.fallback_font
	var o := order_strip
	o.draw_style_box(_order_bg, Rect2(Vector2.ZERO, o.size))
	var ids := ["gather", "fight", "back", "core"]
	for i in 4:
		var r := Rect2(8 + i * 73, 8, 69, 54)
		var col := _order_block(r, str(i + 1), od.stance if od.stance.get("id", "") == ids[i] else {})
		o.draw_string(f, r.position + Vector2(0, 40), od.title(str(ids[i])), HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 14, col)
	var fr := Rect2(8, 66, 288, 52)
	var fcol := _order_block(fr, "F", od.mark)
	var title: String = str(Orders.DEFS[od.mark["id"]]["name"]) if not od.mark.is_empty() else "集火 / 保护"
	o.draw_string(f, fr.position + Vector2(32, 21), title, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, fcol)
	o.draw_string(f, fr.position + Vector2(32, 39), "指着对手或队友", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, fcol if not od.mark.is_empty() else Tok.T3)
	# the two team mates: a grey ring until he has reacted, then a mint tick
	var mates: Array = od.mates()
	for i in mini(2, mates.size()):
		var h = mates[i]
		var box := Rect2(306, 15 + i * 58, 40, 40)
		_draw_icon(o, h, box, Tok.side(h.team, gm.viewer_team()), 0.35 if h.dead else 1.0)
		var state: String = od.state_of(h)
		if state == "wait":
			o.draw_arc(box.get_center(), 24.0, 0, TAU, 40, Tok.T3, 3.0)
		elif state == "go":
			o.draw_arc(box.get_center(), 24.0, 0, TAU, 40, Tok.SUPPORT, 3.0)
			var c := box.end - Vector2(3, 3)
			o.draw_circle(c, 9.0, Tok.SUPPORT)
			o.draw_polyline(PackedVector2Array([c + Vector2(-4, 0), c + Vector2(-1, 3), c + Vector2(5, -4)]), Tok.BG0, 2.5)

# ============================================================ M4-5 转播 HUD

func _build_broadcast() -> void:
	bc_bug_bg = Panel.new()
	bc_bug_bg.add_theme_stylebox_override("panel", _block(Tok.a(Tok.BG1, 0.96), Tok.LINE, 18))
	bc_bug_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_place(bc_bug_bg, Control.PRESET_CENTER_TOP, -330, 4, 660, 62)
	hud.add_child(bc_bug_bg)
	bc_bug = shp._rt(26)
	bc_bug.autowrap_mode = TextServer.AUTOWRAP_OFF
	_place(bc_bug, Control.PRESET_CENTER_TOP, -322, 6, 644, 56)
	hud.add_child(bc_bug)
	bc_eco_bg = Panel.new()
	bc_eco_bg.add_theme_stylebox_override("panel", _block(Tok.a(Tok.BG1, 0.94), Tok.LINE, 16))
	bc_eco_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_place(bc_eco_bg, Control.PRESET_TOP_LEFT, 12, 8, 300, 82)
	hud.add_child(bc_eco_bg)
	bc_eco = shp._rt(14)
	bc_eco.autowrap_mode = TextServer.AUTOWRAP_OFF
	_place(bc_eco, Control.PRESET_TOP_LEFT, 20, 12, 284, 60)
	hud.add_child(bc_eco)
	bc_lead_back = ColorRect.new()
	bc_lead_back.color = Tok.LOSE
	bc_lead_back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_place(bc_lead_back, Control.PRESET_TOP_LEFT, 22, 70, 276, 6)
	hud.add_child(bc_lead_back)
	bc_lead_a = ColorRect.new()
	bc_lead_a.color = Tok.CYAN
	bc_lead_a.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bc_lead_back.add_child(bc_lead_a)
	bc_cmt_bg = Panel.new()
	bc_cmt_bg.add_theme_stylebox_override("panel", _block(Tok.a(Tok.BG1, 0.94), Tok.LINE, 16))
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
		event_lbl.offset_top = 76.0
		event_lbl.offset_bottom = 100.0
	if gm.vw != null and gm.vw.mv != null:            # the bars of a long map are taller than the one it was made for
		event_lbl.offset_top = 100.0
		event_lbl.offset_bottom = 124.0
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
		out += ("[color=%s]●[/color]" % col) if i < n else "[color=#4b4090]●[/color]"
	return out

func _update_broadcast(r) -> void:
	if not bc_on:
		return
	var to_win: int = r.to_win
	var ss: Array = bc_info.get("series_score", [0, 0])
	var sc: bool = r.obj.scored
	bc_bug.text = "[center][color=#62d2ff]%s[/color]  %s  [b][color=#ffd76a]%d : %d[/color][/b]  %s  [color=#ff6f7e]%s[/color][/center]\n[center][font_size=14][color=#c3bbe8]第 %d 图 · %s · 第 %d %s %s · %s %d : %d[/color][/font_size][/center]" % [
		_short(gm.team_names[0]), "" if sc else _pips(r.score[0], to_win, "#62d2ff"), r.score[0], r.score[1], "" if sc else _pips(r.score[1], to_win, "#ff6f7e"), _short(gm.team_names[1]),
		int(bc_info.get("map_no", 1)), str(bc_info.get("map_name", "")), r.round_n, r.obj.unit_word(), _fmt(maxf(0.0, r.time_left())), str(bc_info.get("label", "")), int(ss[0]), int(ss[1])]
	if not bc_watch:
		return
	var lines := ""
	var w0 := _worth(0)
	var w1 := _worth(1)
	for tm in 2:
		lines += "[color=%s]%s[/color]  经济 %d   击倒 %d\n" % ["#62d2ff" if tm == 0 else "#ff6f7e", _short(gm.team_names[tm]), w0 if tm == 0 else w1, int(gm.team_kills[tm])]
	bc_eco.text = lines
	bc_lead_a.size = Vector2(276.0 * clampf(float(w0) / maxf(1.0, float(w0 + w1)), 0.0, 1.0), 6.0)
	if r.phase == "live":
		if r.obj.is_open() and not bc_core_said:
			bc_core_said = true
			comment(r.obj.say_open())
		for tm in 2:
			if r.obj.progress(tm) >= 0.7 and not bool(bc_cap_said[tm]):
				bc_cap_said[tm] = true
				comment(r.obj.say_close(_short(gm.team_names[tm]), int(r.obj.progress(tm) * 100.0)))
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
	center_lbl.label_settings.font_color = Tok.CYAN if w == 0 else Tok.LOSE
	center_lbl.text = "%s 拿下第 %d 图" % [wn, int(bc_info.get("map_no", 1))]
	sub_lbl.text = ("总分" if gm.rounds.obj.scored else "回合比分") + "  %s  %d : %d  %s     用时 %s\n\n%s\n\n[ 回车 继续 ]" % [gm.team_names[0], gm.rounds.score[0], gm.rounds.score[1], gm.team_names[1], _fmt(gm.t),
		Commentary.map_end(wn, int(gm.rounds.score[0]), int(gm.rounds.score[1]), "总分" if gm.rounds.obj.scored else "回合比分")]
	comment(Commentary.map_end(wn, int(gm.rounds.score[0]), int(gm.rounds.score[1]), "总分" if gm.rounds.obj.scored else "回合比分"))
	_flash(Color(1, 1, 1, 0.25))
