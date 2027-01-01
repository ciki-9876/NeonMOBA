extends Node
## Main menu, survival hero select, 3V3 setup.
## (split out of the old monolithic main.gd — see docs/架构说明.md)

const C = preload("res://game/consts.gd")
const Rounds = preload("res://game/rounds.gd")
const Maps = preload("res://game/maps.gd")
const Unit = preload("res://unit.gd")
const Hero = preload("res://hero.gd")
const HeroAI = preload("res://hero_ai.gd")
const TeamAI = preload("res://team_ai.gd")
const HeroesDB = preload("res://heroes_db.gd")
const ItemsDB = preload("res://items_db.gd")
const Grid = preload("res://view/grid.gd")
const Ring = preload("res://view/ring.gd")

const MainMenuT = preload("res://ui/main_menu.gd")
const CodexT = preload("res://ui/codex.gd")
const SettingsPageT = preload("res://ui/settings_page.gd")
const SlotsPageT = preload("res://ui/slots_page.gd")
const HelpPageT = preload("res://ui/help_page.gd")
const MatchT = preload("res://game/match.gd")
var gm: MatchT

const PresenterT = preload("res://view/presenter.gd")
var vw: PresenterT
const HudT = preload("res://ui/hud.gd")
var hd: HudT
const ShopUIT = preload("res://ui/shop_ui.gd")
var shp: ShopUIT
const PlayerInputT = preload("res://input/player_input.gd")
var inp: PlayerInputT
## main.gd (composition root)
var app: Node = null

## rules line under the 3V3 setup (text depends on arena / rounds)
var arena_rule: Label
var sel_mode := C.M.ROUNDS
var menu_root: Control
var menu_main: Control
var main_menu: Control
var codex: Control
var settings_page: Control
var help_page: Control
var slots_page: Control
var pages := {}
var menu_arena: Control
var arena_opts: Array = []
var diff_opt: OptionButton
var map_opt: OptionButton        # round mode: which map (game/maps.gd)
var map_lbl: Label
# ============================================================ menus
func _menu_btn(text: String, w: float, h: float, size: int) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(w, h)
	b.add_theme_font_override("font", vw.ui_font)
	b.add_theme_font_size_override("font_size", Tok.snap_size(size))
	b.add_theme_color_override("font_color", Tok.T1)
	b.add_theme_color_override("font_hover_color", Tok.WARN)
	b.add_theme_stylebox_override("normal", hd._block(Tok.BG2, Tok.LINE))
	b.add_theme_stylebox_override("hover", hd._block(Tok.LINE, Tok.WARN))
	b.add_theme_stylebox_override("pressed", hd._block(Tok.BG1, Tok.WARN))
	return b

func _build_menu() -> void:
	menu_root = Control.new()
	menu_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	menu_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hd.ui_root.add_child(menu_root)
	# main: title, list, career card (ui/main_menu.gd); pages open over it
	main_menu = MainMenuT.new()
	main_menu.setup(self, menu_root)
	menu_main = main_menu
	codex = CodexT.new()
	codex.setup(self, "图鉴", menu_root)
	settings_page = SettingsPageT.new()
	settings_page.setup(self, "设置", menu_root)
	help_page = HelpPageT.new()
	help_page.setup(self, "操作说明", menu_root)
	slots_page = SlotsPageT.new()
	slots_page.setup(self, "读取存档", menu_root)
	pages = {"codex": codex, "settings": settings_page, "help": help_page, "slots": slots_page}
	# round mode: 3V3 setup
	menu_arena = Control.new()
	menu_arena.set_anchors_preset(Control.PRESET_FULL_RECT)
	menu_arena.mouse_filter = Control.MOUSE_FILTER_IGNORE
	menu_root.add_child(menu_arena)
	var bg := Art.rect(Art.tex("res://art/m3/cg_city_stage.png"), Vector2.ZERO)
	bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	menu_arena.add_child(bg)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var dim := ColorRect.new()
	dim.color = Tok.a(Tok.BG0, 0.80)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	menu_arena.add_child(dim)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var tl := hd._label(36, Tok.T1, HORIZONTAL_ALIGNMENT_CENTER)
	tl.text = "回合制 3V3"
	hd._place(tl, Control.PRESET_CENTER, -400, -290, 800, 70)
	menu_arena.add_child(tl)
	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", 60)
	hd._place(cols, Control.PRESET_CENTER, -400, -170, 800, 330)
	menu_arena.add_child(cols)
	arena_opts = []
	for tm in 2:
		var col := VBoxContainer.new()
		col.add_theme_constant_override("separation", 10)
		col.custom_minimum_size = Vector2(370, 0)
		cols.add_child(col)
		var head := hd._label(24, Tok.CYAN if tm == 0 else Tok.LOSE, HORIZONTAL_ALIGNMENT_CENTER)
		head.text = "霓虹队（我方）" if tm == 0 else "赤潮队（对方 AI）"
		col.add_child(head)
		for i in C.TEAM_SIZE:
			var row := HBoxContainer.new()
			col.add_child(row)
			var who := hd._label(16, Tok.WARN if (tm == 0 and i == 0) else Tok.T1)
			who.text = "你" if (tm == 0 and i == 0) else ("AI 队友 %d" % i if tm == 0 else "AI 对手 %d" % (i + 1))
			who.custom_minimum_size = Vector2(110, 0)
			row.add_child(who)
			var ob := OptionButton.new()
			ob.focus_mode = Control.FOCUS_NONE
			ob.custom_minimum_size = Vector2(250, 40)
			ob.add_theme_font_override("font", vw.ui_font)
			ob.add_theme_font_size_override("font_size", 16)
			for id in HeroesDB.ORDER:
				ob.add_item("%s  ·  %s" % [HeroesDB.HEROES[id]["name"], HeroesDB.ROLE_NAMES[HeroesDB.HEROES[id]["role"]]])
			ob.add_item("随机（按职业补位）")
			ob.select(HeroesDB.ORDER.find("ember") if (tm == 0 and i == 0) else HeroesDB.ORDER.size())
			row.add_child(ob)
			arena_opts.append(ob)
	var bottom := HBoxContainer.new()
	bottom.add_theme_constant_override("separation", 20)
	hd._place(bottom, Control.PRESET_CENTER_BOTTOM, -440, -150, 880, 50)
	menu_arena.add_child(bottom)
	var dl := hd._label(16, Tok.T1)
	dl.text = "AI 难度"
	bottom.add_child(dl)
	diff_opt = OptionButton.new()
	diff_opt.focus_mode = Control.FOCUS_NONE
	diff_opt.custom_minimum_size = Vector2(120, 40)
	diff_opt.add_theme_font_override("font", vw.ui_font)
	diff_opt.add_theme_font_size_override("font_size", 16)
	for nm in ["简单", "普通", "困难"]:
		diff_opt.add_item(nm)
	diff_opt.select(1)
	bottom.add_child(diff_opt)
	map_lbl = hd._label(16, Tok.T1)
	map_lbl.text = "地图"
	bottom.add_child(map_lbl)
	map_opt = OptionButton.new()
	map_opt.focus_mode = Control.FOCUS_NONE
	map_opt.custom_minimum_size = Vector2(170, 40)
	map_opt.add_theme_font_override("font", vw.ui_font)
	map_opt.add_theme_font_size_override("font_size", 16)
	for mid in Maps.ORDER:
		map_opt.add_item(str(Maps.MAPS[mid]["name"]))
	map_opt.select(0)
	map_opt.item_selected.connect(func(_i: int): _show_rule())
	bottom.add_child(map_opt)
	var go := _menu_btn("开始对战", 200, 48, 22)
	go.pressed.connect(_start_from_menu)
	bottom.add_child(go)
	var back2 := _menu_btn("返回", 120, 48, 18)
	back2.pressed.connect(_show_menu)
	bottom.add_child(back2)
	var exp := _menu_btn("3C 实验场", 140, 48, 16)
	exp.pressed.connect(open_exp3c)
	bottom.add_child(exp)
	var rule := hd._label(14, Tok.T2, HORIZONTAL_ALIGNMENT_CENTER)
	arena_rule = rule
	rule.text = ""
	hd._place(rule, Control.PRESET_CENTER_BOTTOM, -500, -90, 1000, 30)
	menu_arena.add_child(rule)

## stage 2: league season (ui/league_ui.gd)
func open_league() -> void:
	if app != null and "lg" in app:
		app.lg.open()

func _show_menu() -> void:
	Engine.time_scale = 1.0   # the spectator 2x speed never leaks out of a match
	if app != null and "lg" in app and app.lg != null:
		app.lg.hide()
	gm.state = C.S.MENU
	gm._clear_world()
	vw.overlay.queue_redraw()
	vw.floor_layer.queue_redraw()
	hd.hud.visible = false
	menu_root.visible = true
	for p in pages.values():
		p.close()
	menu_arena.visible = false
	shp._close_shop()
	hd.center_lbl.text = ""         # the title is drawn by the main menu
	hd.sub_lbl.text = ""
	menu_main.visible = true
	main_menu.refresh()

## 图鉴 / 设置 / 帮助: a page over the menu. Esc comes back (state SELECT, see input/player_input.gd)
func open_page(id: String) -> void:
	gm.state = C.S.SELECT
	menu_main.visible = false
	hd.center_lbl.text = ""
	hd.sub_lbl.text = ""
	vw.sfx("ui_swipe", 1.0, -8.0)
	(pages[id] as Control).open()

## 3C experiment: standalone scene (exp3c/), Esc there comes back here
func open_exp3c() -> void:
	get_tree().change_scene_to_file("res://exp3c/exp3c.tscn")

func _open_select(m: int) -> void:
	gm.state = C.S.SELECT
	sel_mode = m
	menu_main.visible = false
	menu_arena.visible = true
	hd.center_lbl.text = ""
	_show_rule()
	hd.sub_lbl.text = ""
	vw.sfx("ui_swipe", 1.0, -8.0)

## the line under the title: how the chosen map is won
func _show_rule() -> void:
	var mech: String = str(Maps.MAPS[Maps.ORDER[map_opt.selected]].get("mechanic", "core"))
	var own: String = Rounds.MECHANICS[mech].new().menu_line()
	arena_rule.text = own if own != "" else "先赢 %d 个回合获胜 · 每回合开局购买装备 · %s · 每队每张图能买活 %d 次" % [Rounds.ROUNDS_TO_WIN, Rounds.MECHANICS[mech].new().short_line(), Rounds.REVIVES_PER_MAP]

func _start_from_menu() -> void:
	var a := []
	var b := []
	var n: int = HeroesDB.ORDER.size()
	for i in C.TEAM_SIZE * 2:
		var ob: OptionButton = arena_opts[i]
		var k := ob.selected
		var lst: Array = a if i < C.TEAM_SIZE else b
		var id: String = str(HeroesDB.ORDER[k]) if k < n else ""
		lst.append(id)
	gm._fill_random(a)
	gm._fill_random(b)
	gm._start_rounds(a, b, diff_opt.selected, -1, {"map": str(Maps.ORDER[map_opt.selected])})
