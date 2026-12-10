extends Control
## The game's main menu: title, the menu list (继续游戏 / 开始新游戏 / 自由对战 / 图鉴 / 记忆空间 / 设置 / 退出),
## a card with the running career and a rotating hero card. Keyboard: Up/Down (W/S) move, Enter activates, 1–7 jump, F1 help.
## Built by ui/menus.gd; pages (图鉴, 设置, 帮助) are ui/codex.gd, ui/settings_page.gd, ui/help_page.gd.

const C = preload("res://game/consts.gd")
const Kit = preload("res://ui/kit/kit.gd")
const Save = preload("res://game/save.gd")
const Meta = preload("res://game/league/meta.gd")
const HeroesDB = preload("res://heroes_db.gd")
const Page = preload("res://ui/menu_page.gd")

var mnu: Node = null           # ui/menus.gd
var items: Array = []          # [{id, text, enabled, note}]
var btns: Array = []
var sel := 0
var list: VBoxContainer
var career_card: PanelContainer
var career_box: VBoxContainer
var hero_card: PanelContainer
var hero_box: VBoxContainer
var modal: Control = null
var notice: Label
var _hero_i := 0
var _timer: Timer
var _info := {}
var _have_save := false
var _bad_save := false
var _arch := {}

const MENU_W := 344.0

func setup(m: Node, root: Control) -> void:
	mnu = m
	name = "MainMenu"
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(self)
	# left shade so the title and the list read over the moving grid
	var grad := Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 0.55, 1.0])
	grad.colors = PackedColorArray([Tok.a(Tok.BG0, 0.94), Tok.a(Tok.BG0, 0.82), Tok.a(Tok.BG0, 0.0)])
	var gt := GradientTexture2D.new()
	gt.gradient = grad
	gt.fill_from = Vector2(0, 0)
	gt.fill_to = Vector2(1, 0)
	gt.width = 256
	gt.height = 4
	var shade := TextureRect.new()
	shade.texture = gt
	shade.stretch_mode = TextureRect.STRETCH_SCALE
	shade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	shade.set_anchors_preset(Control.PRESET_LEFT_WIDE)
	shade.offset_right = 780
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(shade)
	_build_left()
	_build_right()
	notice = Kit.label("", "LabelBody", HORIZONTAL_ALIGNMENT_CENTER)
	notice.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	notice.offset_left = -300
	notice.offset_right = 300
	notice.offset_top = -92
	notice.offset_bottom = -60
	notice.add_theme_color_override("font_color", Tok.WARN)
	notice.modulate.a = 0.0
	add_child(notice)
	_timer = Timer.new()
	_timer.wait_time = 6.0
	_timer.timeout.connect(_next_hero)
	add_child(_timer)

# ============================================================ layout
func _build_left() -> void:
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 6)
	col.set_anchors_preset(Control.PRESET_LEFT_WIDE)
	col.offset_left = 88
	col.offset_right = 88 + 420
	col.offset_top = 56
	col.offset_bottom = -28
	add_child(col)
	var title := Kit.label("NEON DRIFT", "LabelBig")
	title.add_theme_font_size_override("font_size", 72)
	title.add_theme_color_override("font_color", Tok.hdr(Tok.CYAN, 1.2))
	col.add_child(title)
	var sub := Kit.label("霓 虹 漂 移", "LabelTitle")
	col.add_child(sub)
	var tag := Kit.label("带着前世的记忆，重新打一遍电竞生涯。", "LabelT2")
	col.add_child(tag)
	col.add_child(Kit.spacer(18))
	list = VBoxContainer.new()
	list.add_theme_constant_override("separation", 6)
	col.add_child(list)
	var fill := Control.new()
	fill.size_flags_vertical = Control.SIZE_EXPAND_FILL
	fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(fill)
	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", Tok.SP_12)
	col.add_child(foot)
	foot.add_child(Kit.button("操作说明  F1", "ButtonText", _open_help))
	var ver := Kit.label(str(ProjectSettings.get_setting("application/config/version", "dev")), "LabelHint")
	ver.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	foot.add_child(ver)

func _build_right() -> void:
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", Tok.SP_16)
	col.set_anchors_preset(Control.PRESET_RIGHT_WIDE)
	col.offset_left = -456
	col.offset_right = -72
	col.offset_top = 72
	col.offset_bottom = -72
	add_child(col)
	career_card = Kit.panel("PanelGlass")
	career_card.custom_minimum_size = Vector2(0, 150)
	col.add_child(career_card)
	career_box = VBoxContainer.new()
	career_box.add_theme_constant_override("separation", Tok.SP_4)
	career_card.add_child(career_box)
	hero_card = Kit.panel("PanelGlass")
	hero_card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(hero_card)
	hero_box = VBoxContainer.new()
	hero_box.add_theme_constant_override("separation", Tok.SP_8)
	hero_card.add_child(hero_box)

# ============================================================ state
## re-read the save and the memory archive; called every time the menu shows
func refresh() -> void:
	_info = Save.peek()
	var lg = mnu.app.lg if mnu.app != null else null
	_have_save = (not _info.is_empty() and Save.compatible(_info)) or (lg != null and not lg.season.is_empty())
	_bad_save = not _info.is_empty() and not Save.compatible(_info) and not _have_save
	_arch = Meta.load_archive()
	var memory_open: bool = not Meta.is_new(_arch)
	items = [
		{"id": "continue", "text": "继续游戏", "enabled": _have_save, "note": "" if _have_save else ("存档版本不符" if _bad_save else "没有存档")},
		{"id": "new", "text": "开始新游戏", "enabled": true, "note": ""},
		{"id": "free", "text": "自由对战", "enabled": true, "note": "3V3 练习"},
		{"id": "codex", "text": "图鉴", "enabled": true, "note": ""},
		{"id": "memory", "text": "记忆空间", "enabled": memory_open, "note": "" if memory_open else "打完一世后开启"},
		{"id": "settings", "text": "设置", "enabled": true, "note": ""},
		{"id": "quit", "text": "退出游戏", "enabled": true, "note": ""},
	]
	_build_list()
	_build_career()
	sel = 0 if _have_save else 1
	_paint()
	_show_hero()
	_timer.start()

func _build_list() -> void:
	Page.clear(list)
	btns.clear()
	for i in items.size():
		var it: Dictionary = items[i]
		var b := Button.new()
		b.text = str(it["text"])
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.focus_mode = Control.FOCUS_NONE
		b.disabled = not bool(it["enabled"])
		b.custom_minimum_size = Vector2(MENU_W, 46)
		b.add_theme_font_size_override("font_size", Tok.TX_20)
		b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if bool(it["enabled"]) else Control.CURSOR_ARROW
		b.pressed.connect(_activate.bind(i))
		b.mouse_entered.connect(_hover.bind(i))
		var key := Kit.label(str(i + 1), "LabelHint", HORIZONTAL_ALIGNMENT_RIGHT)
		key.set_anchors_preset(Control.PRESET_RIGHT_WIDE)
		key.offset_left = -40
		key.offset_right = -14
		key.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		b.add_child(key)
		if str(it["note"]) != "":
			var nl := Kit.label(str(it["note"]), "LabelHint", HORIZONTAL_ALIGNMENT_RIGHT)
			nl.set_anchors_preset(Control.PRESET_RIGHT_WIDE)
			nl.offset_left = -190
			nl.offset_right = -44
			nl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			b.add_child(nl)
		list.add_child(b)
		btns.append(b)

func _style(selected: bool, primary: bool) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Tok.BG2 if selected else Tok.a(Tok.BG1, 0.72)
	sb.border_color = (Tok.AMBER if primary else Tok.CYAN) if selected else Tok.LINE
	sb.border_width_left = 6 if selected else 4
	sb.set_corner_radius_all(Tok.RADIUS)
	sb.content_margin_left = 20
	sb.content_margin_right = 12
	sb.content_margin_top = 4
	sb.content_margin_bottom = 4
	sb.anti_aliasing = false
	return sb

func _paint() -> void:
	for i in btns.size():
		var b: Button = btns[i]
		var on: bool = i == sel and bool(items[i]["enabled"])
		var primary: bool = str(items[i]["id"]) in ["continue", "new"] and i == sel
		var st := _style(on, primary)
		for s in ["normal", "hover", "pressed", "disabled"]:
			b.add_theme_stylebox_override(s, st)
		b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
		var col: Color = Tok.T3 if not bool(items[i]["enabled"]) else (Tok.AMBER if on and primary else Tok.T1)
		for c in ["font_color", "font_hover_color", "font_pressed_color", "font_disabled_color"]:
			b.add_theme_color_override(c, col)

func _hover(i: int) -> void:
	if modal != null or not bool(items[i]["enabled"]):
		return
	if sel != i:
		sel = i
		_paint()

func _build_career() -> void:
	Page.clear(career_box)
	var lg = mnu.app.lg if mnu.app != null else null
	career_box.add_child(Kit.label("当前生涯", "LabelHint"))
	if _have_save:
		var team: String = str(_info.get("team", ""))
		var phase := ""
		if not _info.is_empty() and Save.compatible(_info):
			phase = _phase_line(_info)
		elif lg != null and not lg.season.is_empty():
			team = "星火网咖"
			phase = "进行中"
		career_box.add_child(Kit.label(team if team != "" else "星火网咖", "LabelH"))
		career_box.add_child(Kit.label(phase, "LabelBody"))
		var when := _ago(int(_info.get("saved_at", 0)))
		career_box.add_child(Kit.label(("最近存档：" + when + " · 每次推进都会自动存档") if when != "" else "每次推进都会自动存档", "LabelHint"))
	elif _bad_save:
		career_box.add_child(Kit.label("存档无法读取", "LabelH"))
		career_box.add_child(Page.text("这份存档来自不兼容的版本。开始新游戏后，旧存档会在你选定第四名队员时被覆盖。", "LabelT2"))
	else:
		career_box.add_child(Kit.label("还没有存档", "LabelH"))
		career_box.add_child(Page.text("点「开始新游戏」，回到星火网咖，重新打一遍。", "LabelT2"))
	if int(_arch["lives"]) > 0:
		career_box.add_child(Kit.label("前世记忆 %d 点 · 已走过 %d 世 · 结局 %d / %d" % [int(_arch["memory"]), int(_arch["lives"]), int(Meta.records(_arch)["endings_seen"]), Meta.ENDING_ORDER.size()], "LabelHint"))

func _phase_line(info: Dictionary) -> String:
	var no: int = int(info.get("season_no", 1))
	match str(info.get("phase", "")):
		"city": return "序章 · 城市赛"
		"regular": return "S%d · 常规赛 第 %d 周" % [no, int(info.get("week", 0)) + 1]
		"playoffs": return "S%d · 季后赛" % no
		"promo": return "S%d · 升降级附加赛" % no
		"worlds": return "S%d · 世界赛" % no
		"cup": return "S%d · 杯赛" % no
	return "S%d · 赛季结束" % no

static func _ago(t: int) -> String:
	if t <= 0:
		return ""
	var d: int = int(Time.get_unix_time_from_system()) - t
	if d < 90:
		return "刚刚"
	if d < 3600:
		return "%d 分钟前" % (d / 60)
	if d < 86400:
		return "%d 小时前" % (d / 3600)
	return "%d 天前" % (d / 86400)

# ============================================================ hero card (cycles through the roster)
func _next_hero() -> void:
	_hero_i = (_hero_i + 1) % HeroesDB.ORDER.size()
	var tw := create_tween()
	tw.tween_property(hero_card, "modulate:a", 0.0, 0.2)
	tw.tween_callback(_show_hero)
	tw.tween_property(hero_card, "modulate:a", 1.0, 0.25)

func _show_hero() -> void:
	Page.clear(hero_box)
	if HeroesDB.ORDER.is_empty():
		return
	var hid: String = str(HeroesDB.ORDER[_hero_i % HeroesDB.ORDER.size()])
	var def: Dictionary = HeroesDB.HEROES[hid]
	var role: String = str(def["role"])
	hero_box.add_child(Kit.label("英雄图鉴 · %d / %d" % [_hero_i + 1, HeroesDB.ORDER.size()], "LabelHint"))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", Tok.SP_16)
	hero_box.add_child(row)
	var frame := PanelContainer.new()
	frame.theme_type_variation = "PanelL2"
	frame.add_child(Page.hero_portrait(mnu.gm, hid, 112))
	row.add_child(frame)
	var info := VBoxContainer.new()
	info.add_theme_constant_override("separation", Tok.SP_4)
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(info)
	var nm := Kit.label(str(def["name"]), "LabelH")
	nm.add_theme_color_override("font_color", Tok.role_color(role))
	info.add_child(nm)
	info.add_child(Kit.label(str(def.get("title", "")), "LabelT2"))
	hero_box.add_child(Page.text(str(def.get("blurb", "")), "LabelBody"))
	hero_box.add_child(Kit.spacer(Tok.SP_8))
	var sk := HBoxContainer.new()
	sk.add_theme_constant_override("separation", Tok.SP_16)
	hero_box.add_child(sk)
	var icons: Dictionary = def.get("icons", {})
	for key in ["w", "q", "e", "r"]:
		var cell := VBoxContainer.new()
		cell.add_theme_constant_override("separation", 2)
		cell.custom_minimum_size = Vector2(76, 0)
		sk.add_child(cell)
		var ico := TextureRect.new()
		var tk: String = str(icons.get(key, ""))
		if mnu.gm.TEX.has(tk):
			ico.texture = mnu.gm.TEX[tk]
		ico.custom_minimum_size = Vector2(48, 48)
		ico.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ico.stretch_mode = TextureRect.STRETCH_SCALE
		ico.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		ico.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		cell.add_child(ico)
		cell.add_child(Kit.label(str(def["skills"][key]["name"]), "LabelHint", HORIZONTAL_ALIGNMENT_CENTER))
	var fill := Control.new()
	fill.size_flags_vertical = Control.SIZE_EXPAND_FILL
	fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hero_box.add_child(fill)
	hero_box.add_child(Kit.label("全部英雄、装备、地图和结局，都在「图鉴」里", "LabelHint"))

# ============================================================ actions
func handle_key(k: int) -> bool:
	if modal != null:
		if k in [KEY_ENTER, KEY_KP_ENTER]:
			_modal_ok()
		elif k == KEY_ESCAPE:
			_close_modal()
		return true
	match k:
		KEY_UP, KEY_W: _move(-1)
		KEY_DOWN, KEY_S: _move(1)
		KEY_ENTER, KEY_KP_ENTER, KEY_SPACE: _activate(sel)
		KEY_F1: _open_help()
		_:
			if k >= KEY_1 and k < KEY_1 + items.size():
				_activate(k - KEY_1)
			else:
				return false
	return true

func _move(d: int) -> void:
	for _i in items.size():
		sel = posmod(sel + d, items.size())
		if bool(items[sel]["enabled"]):
			break
	_paint()
	if mnu.vw != null:
		mnu.vw.sfx("select", 1.0, -14.0)

func _activate(i: int) -> void:
	if modal != null or i < 0 or i >= items.size() or not bool(items[i]["enabled"]):
		return
	sel = i
	_paint()
	match str(items[i]["id"]):
		"continue":
			if not mnu.app.lg.open_continue():
				_notice("存档无法读取：可能已损坏，或来自不兼容的版本。")
				refresh()
		"new": _new_game()
		"free": mnu._open_select(C.M.ROUNDS)
		"codex": mnu.open_page("codex")
		"memory": mnu.app.lg.open_memory()
		"settings": mnu.open_page("settings")
		"quit":
			_ask("退出游戏？", "生涯进度每次推进都会自动存档。", "退出", func() -> void: get_tree().quit())

func _open_help() -> void:
	if modal == null:
		mnu.open_page("help")

func _new_game() -> void:
	if not _have_save and not _bad_save:
		mnu.app.lg.open_new()
		return
	var line := ""
	if not _info.is_empty() and Save.compatible(_info):
		line = "现有存档：%s · %s（%s）。\n" % [str(_info.get("team", "")), _phase_line(_info), _ago(int(_info.get("saved_at", 0)))]
	_ask("开始新游戏？", line + "新游戏要等你选定第四名队员之后，才会覆盖现有存档；在那之前随时可以返回，旧存档不受影响。", "开始新游戏",
		func() -> void: mnu.app.lg.open_new())

func _notice(s: String) -> void:
	notice.text = s
	notice.modulate.a = 1.0
	var tw := create_tween()
	tw.tween_interval(2.4)
	tw.tween_property(notice, "modulate:a", 0.0, 0.5)

# ------------------------------------------------------------ confirm dialog
var _modal_cb := Callable()

func _ask(title: String, body_text: String, ok_text: String, cb: Callable) -> void:
	_close_modal()
	_modal_cb = cb
	modal = Control.new()
	modal.set_anchors_preset(Control.PRESET_FULL_RECT)
	modal.mouse_filter = Control.MOUSE_FILTER_STOP
	var dim := ColorRect.new()
	dim.color = Tok.a(Tok.BG0, 0.72)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	modal.add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	modal.add_child(center)
	var pn := Kit.panel("PanelFloat")
	pn.custom_minimum_size = Vector2(520, 0)
	center.add_child(pn)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", Tok.SP_12)
	pn.add_child(v)
	v.add_child(Kit.label(title, "LabelH"))
	v.add_child(Page.text(body_text, "LabelBody", 490))
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_END
	row.add_theme_constant_override("separation", Tok.SP_12)
	v.add_child(row)
	row.add_child(Kit.button("取消  Esc", "", _close_modal))
	row.add_child(Kit.button(ok_text + "  Enter", "ButtonPrimary", _modal_ok))
	add_child(modal)

func _modal_ok() -> void:
	var cb := _modal_cb
	_close_modal()
	if cb.is_valid():
		cb.call()

func _close_modal() -> void:
	if modal != null:
		modal.queue_free()
		modal = null
	_modal_cb = Callable()
