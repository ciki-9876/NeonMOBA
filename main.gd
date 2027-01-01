extends Node2D
## NEON DRIFT / NeonMOBA — composition root.
## Builds the modules, wires them together and drives the fixed-step simulation loop.
##
##   game/match.gd          simulation of one match (units, combat, rules). Runs headless: see sim/sim_cli.gd
##   view/presenter.gd      effects, audio, camera, world drawing (2D)
##   view/view3d.gd         the 3D toy picture on top of it (default; settings can switch back)
##   ui/hud.gd              in-game HUD, scoreboard, end screen
##   ui/shop_ui.gd          shop & inventory UI
##   ui/menus.gd            menus and match setup
##   input/player_input.gd  player control and debug keys
##   ui/league_ui.gd        league season screens (stage 2), logic in game/league/
## Architecture notes: docs/架构说明.md

const C = preload("res://game/consts.gd")
const MatchT = preload("res://game/match.gd")
const Presenter = preload("res://view/presenter.gd")      # the classic 2D picture (also what headless runs use)
const Hud = preload("res://ui/hud.gd")
const ShopUI = preload("res://ui/shop_ui.gd")
const Menus = preload("res://ui/menus.gd")
const PlayerInput = preload("res://input/player_input.gd")
const RewindUI = preload("res://ui/rewind_ui.gd")
const LeagueUI = preload("res://ui/league_ui.gd")
const GmPanel = preload("res://ui/gm_panel.gd")
const Skins = preload("res://ui/kit/skins.gd")

## at most this many simulation steps per rendered frame (prevents a spiral after a hitch)
const MAX_STEPS := 6

var world: Node2D
var gm: MatchT
var vw: Presenter
var hd: Hud
var shp: ShopUI
var mnu: Menus
var inp: PlayerInput
var lg: LeagueUI
var rwu: RewindUI             # ui/rewind_ui.gd (回合重来)
var gmp                        # ui/gm_panel.gd (GM 测试台), null in a released build
var dress                      # ui/fine/dress.gd: patterns, frames and brackets on every box (new look)
var cards                      # ui/fine/skill_card.gd: what a skill does, for every skill icon
var feel                       # ui/fine/feel.gd: how every button and page answers (new look)
var acc := 0.0

func _ready() -> void:
	gm = MatchT.new()
	# headless runs draw nothing, so they keep the light 2D presenter (NEON_VIEW3D=1 forces the 3D one: smoke test)
	if DisplayServer.get_name() == "headless" and OS.get_environment("NEON_VIEW3D") == "":
		vw = Presenter.new()
	else:
		vw = load("res://view/view3d.gd").new()
	hd = Hud.new()
	shp = ShopUI.new()
	mnu = Menus.new()
	inp = PlayerInput.new()
	lg = LeagueUI.new()
	rwu = RewindUI.new()
	gm.vw = vw
	gm.hd = hd
	gm.shp = shp
	for m in [vw, hd, shp, mnu, inp, lg, rwu]:
		m.gm = gm
		for f in ["vw", "hd", "shp", "mnu", "inp", "lg"]:
			if f in m and m.get(f) == null and get(f) != m:
				m.set(f, get(f))
		if "app" in m:
			m.app = self
	# bundled simplified-Chinese font (the project must not depend on system fonts: simplified-only glyphs showed as boxes)
	var sys_font := SystemFont.new()
	sys_font.font_names = PackedStringArray(["PingFang SC", "Hiragino Sans GB", "Microsoft YaHei", "Noto Sans CJK SC", "sans-serif"])
	sys_font.font_weight = 600
	var bundled: Font = load(UITheme.SANS_PATH) as Font
	if bundled != null:
		bundled.fallbacks = [load("res://art/fonts/NotoSansSC-Medium-subset.otf"), sys_font]   # emoji / rare symbols the subset lacks still fall back to the system
		vw.ui_font = bundled
	else:
		vw.ui_font = sys_font
	ThemeDB.fallback_font = vw.ui_font
	# design tokens: body font + display font for the big tiers (titles, numbers)
	Tok.sans = vw.ui_font
	var px: Font = load(UITheme.PIXEL_PATH) as Font
	if px != null:
		px.fallbacks = [bundled if bundled != null else sys_font]
		Tok.pixel = px
	else:
		Tok.pixel = vw.ui_font
	FxPrefs.load_prefs()
	GameSettings.load_all()
	GameSettings.apply()
	Skins.use(Skins.wanted())
	world = Node2D.new()
	add_child(world)
	add_child(vw)
	vw._load_view_assets()
	vw._build_env()
	vw.build_below(world)
	world.add_child(gm)          # match _ready loads textures and creates the unit layers
	vw.build_above(world)
	add_child(inp)
	add_child(hd)
	add_child(shp)
	add_child(rwu)
	add_child(mnu)
	add_child(lg)
	gm.world_cleared.connect(vw._v_world_cleared)
	gm.world_cleared.connect(hd._hud_world_cleared)
	gm.world_cleared.connect(inp._inp_world_cleared)
	gm.match_started.connect(vw._v_match_started)
	gm.match_started.connect(hd._hud_match_started)
	gm.match_started.connect(inp._inp_match_started)
	gm.world_cleared.connect(rwu.off)
	gm.match_started.connect(rwu.on_match)
	gm.match_ended.connect(hd._hud_match_ended)
	gm.match_ended.connect(inp._inp_match_ended)
	gm.round_started.connect(hd._hud_round_started)
	gm.round_live.connect(hd._hud_round_live)
	gm.round_ended.connect(hd._hud_round_ended)
	hd._build_ui()
	mnu._build_menu()
	lg.build()
	vw._build_audio()
	hd._load_best()
	dress = preload("res://ui/fine/dress.gd").new()
	add_child(dress)
	cards = preload("res://ui/fine/skill_card.gd").new()
	cards.gm = gm
	add_child(cards)
	feel = preload("res://ui/fine/feel.gd").new()
	feel.app = self
	add_child(feel)
	if GmPanel.enabled():
		gmp = GmPanel.new()
		gmp.setup(self)
		add_child(gmp)
	mnu._show_menu()

## F11 toggles full screen anywhere (the setting is saved)
func _unhandled_key_input(ev: InputEvent) -> void:
	if ev is InputEventKey and ev.pressed and not ev.echo and ev.keycode == KEY_F11:
		GameSettings.toggle_fullscreen()
		get_viewport().set_input_as_handled()
	elif ev is InputEventKey and ev.pressed and not ev.echo and ev.keycode == KEY_F3:
		_toggle_fps()
		get_viewport().set_input_as_handled()

## F3: frame rate and the slowest frame of the last second, in the lower left corner
var _fps: Label = null
var _worst := 0.0
var _fps_t := 0.0
func _toggle_fps() -> void:
	if _fps == null:
		var cl := CanvasLayer.new()
		cl.layer = 120
		add_child(cl)
		_fps = Label.new()
		_fps.add_theme_font_size_override("font_size", 16)
		_fps.add_theme_color_override("font_outline_color", Color.BLACK)
		_fps.add_theme_constant_override("outline_size", 6)
		cl.add_child(_fps)
		_fps.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
		_fps.position = Vector2(8, 690)
		return
	_fps.visible = not _fps.visible

func _show_fps(delta: float) -> void:
	_worst = maxf(_worst, delta / maxf(Engine.time_scale, 0.01))
	_fps_t += delta / maxf(Engine.time_scale, 0.01)
	if _fps_t >= 1.0:
		_fps.text = "FPS %d · 最慢 %.1f 毫秒" % [int(Engine.get_frames_per_second()), _worst * 1000.0]
		_fps_t = 0.0
		_worst = 0.0

func _process(delta: float) -> void:
	vw.audio.follow_scene(gm.state, lg.root.visible, lg.view == "series",
		mnu.menu_arena.is_visible_in_tree(), lg.root.visible and lg.shell.playing())
	if _fps != null and _fps.visible:
		_show_fps(delta)
	hd._update_fx_ui(delta)
	if gm.state == C.S.MENU or gm.state == C.S.SELECT:
		vw.menu_frame(delta)
		return
	if gm.paused or shp.shop_open:
		vw.overlay.queue_redraw()
		return
	if gm.hitstop > 0.0:
		gm.hitstop -= delta
		return
	if gm.state == C.S.PLAY:
		inp._hold_move(delta)
	acc = minf(acc + delta, MatchT.DT * MAX_STEPS)
	while acc >= MatchT.DT:
		acc -= MatchT.DT
		gm.step(MatchT.DT)
	inp._inp_tick()
	vw.frame(delta)
