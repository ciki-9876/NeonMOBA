extends Node
## M3 UI shell (界面形态): the base room (星火网咖, pixel art), the simulated PC and phone that hold the league apps,
## and the story-scene player (picture + dialogue, or a phone chat). ui/league_ui.gd fills the frames; this file only
## builds and switches them. Design: docs/design/界面形态设计.md.
##
## A frame = {"root": Control, "title": Label, "status": Label, "tabs": HBoxContainer, "scroll", "body", "actions"}.
## 界面改版 2a: the PC is a Windows-11-like desktop (taskbar with start / pinned apps / tray, one maximised window,
## start menu, notification centre, toasts; extra keys "win", "icons", "clock", "task"); the phone is iOS-like
## (status bar, lock screen, home with widget + dock, app with a navigation bar). docs/design/外壳设计_2a.md

const Skins := preload("res://ui/kit/skins.gd")
const BASE := "res://art/m3/base_spark.png"
## hotspots of the base room as fractions of the 320x180 picture: [x0, y0, x1, y1, label]
const BASE_HOT := {"pc": [0.288, 0.462, 0.558, 0.752, "电脑"], "phone": [0.642, 0.662, 0.702, 0.842, "手机"]}
const FACE_DIR := "res://art/m3/face_%s.png"
const CG_DIR := "res://art/m3/%s.png"

var hd: Node
var shp: Node

var root: Control                 # everything of the league screens
var room: Control                 # the base room (16:9 picture + hotspots)
var room_info: RichTextLabel      # club / week / money over the room
var room_goals: VBoxContainer     # the goal bar over the room (filled by ui/pages.gd)
var room_hint: Label              # what to do next, under the room picture
var room_tags: Array = []
var badge: Label                  # unread messages on the phone hotspot
var pc := {}
var phone := {}
var device := "room"              # room | pc | phone

# story-scene player
var cg: Control
var cg_bg: TextureRect
var cg_title: Label
var cg_box: PanelContainer        # picture scenes: the dialogue box
var cg_face: TextureRect
var cg_name: Label
var cg_text: RichTextLabel
var cg_btns: VBoxContainer
var chat_box: PanelContainer      # phone scenes: the chat window
var chat_list: VBoxContainer
var chat_scroll: ScrollContainer
var chat_btns: VBoxContainer
var chat_head: HBoxContainer
var chat_glass: Panel               # the screen of that phone, or the bare pane
var chat_bar := {}                  # its status bar, hole and keys
var chat_note := ""                # small beside the name: how many are in the group
var chat_name := ""                # whose chat it is (set by the league UI before play_scene)
var _beats: Array = []
var _bi := 0
var _desc: Dictionary = {}
var _on_choice: Callable
var _on_close: Callable
var _phase := ""                  # beats | choices | reply

signal device_changed(dev: String)
signal close_app(id: String)

# ============================================================ build
func build(parent: Control) -> void:
	root = Control.new()
	root.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.visible = false
	parent.add_child(root)
	var dark := ColorRect.new()
	dark.color = Tok.BG0
	dark.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(dark)
	# the room: a 16:9 picture with hotspots placed by fractions
	var arc := AspectRatioContainer.new()
	arc.ratio = 16.0 / 9.0
	arc.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(arc)
	room = Control.new()
	arc.add_child(room)
	var pic := TextureRect.new()
	pic.texture = load(BASE)
	pic.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode = TextureRect.STRETCH_SCALE
	pic.set_anchors_preset(Control.PRESET_FULL_RECT)
	room.add_child(pic)
	for k in BASE_HOT:
		var h: Array = BASE_HOT[k]
		var b := Button.new()
		b.flat = true
		b.focus_mode = Control.FOCUS_NONE
		b.tooltip_text = str(h[4])
		b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		var hover := StyleBoxFlat.new()
		hover.bg_color = Tok.a(Tok.T1, 0.08)
		hover.border_color = Tok.WARN
		hover.set_border_width_all(2)
		b.add_theme_stylebox_override("hover", hover)
		b.add_theme_stylebox_override("normal", StyleBoxEmpty.new())
		b.add_theme_stylebox_override("pressed", hover)
		_frac(b, h[0], h[1], h[2], h[3])
		b.pressed.connect(set_device.bind(k))
		room.add_child(b)
		var tag: Label = hd._label(14, AK.WHITE, HORIZONTAL_ALIGNMENT_CENTER)
		tag.text = "[ %s ]" % h[4]
		tag.set_meta("arena", true)
		_frac(tag, h[0] - 0.05, h[1] - 0.05, h[2] + 0.05, h[1])
		room.add_child(tag)
		room_tags.append(tag)
	badge = hd._label(14, Tok.LOSE, HORIZONTAL_ALIGNMENT_CENTER)
	_frac(badge, 0.60, 0.575, 0.745, 0.62)
	room.add_child(badge)
	room_info = shp._rt(16)
	room_info.fit_content = true
	_frac(room_info, 0.012, 0.115, 0.34, 0.2)
	room_info.add_theme_stylebox_override("normal", AK.sb(Tok.a(Tok.BG1, 0.88), 10, 10))
	room.add_child(room_info)
	room_goals = VBoxContainer.new()
	room_goals.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_frac(room_goals, 0.01, 0.012, 0.955, 0.1)
	room.add_child(room_goals)
	room_hint = hd._label(16, Tok.T1, HORIZONTAL_ALIGNMENT_CENTER)
	room_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_frac(room_hint, 0.25, 0.925, 0.75, 0.98)
	room_hint.add_theme_stylebox_override("normal", AK.sb(Tok.a(Tok.BG1, 0.88), 10, 8))
	room.add_child(room_hint)
	pc = _make_desktop()
	phone = _make_phone()
	phone_show("home")
	_build_cg()
	# banners (room and phone): new messages slide in at the top of the screen, above everything but story scenes
	banner_box = VBoxContainer.new()
	banner_box.add_theme_constant_override("separation", Tok.SP_8)
	banner_box.anchor_left = 0.5
	banner_box.anchor_right = 0.5
	banner_box.offset_left = -180
	banner_box.offset_right = 180
	banner_box.offset_top = Tok.SP_12
	banner_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(banner_box)
	restyle()
	set_device("room")

func _frac(c: Control, x0: float, y0: float, x1: float, y1: float) -> void:
	c.anchor_left = x0
	c.anchor_top = y0
	c.anchor_right = x1
	c.anchor_bottom = y1
	c.offset_left = 0
	c.offset_top = 0
	c.offset_right = 0
	c.offset_bottom = 0

# ============================================================ PC（对标 Windows 桌面，2026-12-29）
## 桌面：左侧一列应用图标，右下四分之一是日历组件，右上是目标便签；任务栏最左是「下机」，中间只有开着的窗口。
## 每个应用一个真窗口（ui/desk/win.gd）：拖动、拉大小、最小化、最大化、同时开几个。内容由 ui/apps/*.gd 排。
## 系列赛、选人、记忆空间、生涯结算是整页，放在一个没有按钮的系统窗口里（sys）。
const TASKBAR_H := 48
const ICON := "res://art/m3/app_%s.png"
const ICON_START := "res://art/m3/ui_start.png"
const ICON_BELL := "res://art/m3/ui_bell.png"
const WinT := preload("res://ui/desk/win.gd")
const AK := preload("res://ui/apps/ak.gd")
const WIN_AT := Rect2(192, 12, 1040, 652)       # where the first window opens: the icons stay in sight

signal start_action(id: String)      # room | menu | abandon | save
signal win_front(id: String)         # another window is in front (no page has to be built again)
signal win_laid(id: String)          # a window has a new size

var app_btns := {}                    # app id -> {"btn": desktop icon, "bar": mark under its taskbar button, "name", "badge"}
var active_app := ""
var wins := {}                        # app id -> WinT, the open ones (minimised too)
var sys: WinT                         # whole pages
var layer: Control                    # the ground the windows stand on: the desktop without the taskbar
var _rects := {}                      # where a closed window was
var win_size := {}                    # app id -> Vector2, asked for by the league UI
var win_min := {}                     # app id -> Vector2
var start_menu: PanelContainer
var start_club: Label
var start_sub: Label
var start_save: Label
var notif_panel: PanelContainer
var notif_pend: VBoxContainer
var notif_hist: VBoxContainer
var bell_badge: Label
var toast_box: VBoxContainer
var banner_box: VBoxContainer
var scrim: Control
var desk_widget: PanelContainer       # the calendar, lower right quarter (filled by ui/desk/widgets.gd)
var desk_notes: PanelContainer        # the goals, upper right
var tray_money: Label
var mode_btn: Button                  # 亮色 / 暗色
signal light_switch
var history: Array = []               # [{app, title, body, when}] newest last
var today := ""                       # set by the league UI, stamps notifications

func _tex(path: String) -> Texture2D:
	return load(path) as Texture2D if ResourceLoader.exists(path) else null

func _pix(path: String, px: int) -> TextureRect:
	var t := TextureRect.new()
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.texture = _tex(path)
	t.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	t.custom_minimum_size = Vector2(px, px)
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return t

func _fill(c: Control) -> Control:
	c.set_anchors_preset(Control.PRESET_FULL_RECT)
	return c

func _hsep() -> ColorRect:
	var r := ColorRect.new()
	r.color = AK.a(Tok.T1, 0.10)
	r.custom_minimum_size = Vector2(0, 1)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r

func _make_desktop() -> Dictionary:
	var screen := Control.new()
	screen.clip_contents = true
	screen.mouse_filter = Control.MOUSE_FILTER_STOP
	root.add_child(_fill(screen))
	var wall := _pix("res://art/m3/wallpaper.png", 0)
	wall.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	screen.add_child(_fill(wall))
	var dim := ColorRect.new()
	dim.color = AK.a(Tok.BG0, 0.55 if Skins.id == "" else 0.80)
	dim.add_to_group("skin_wall")          # the wallpaper is decoration: pressed back so windows read first
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	screen.add_child(_fill(dim))
	preload("res://ui/fine/dress.gd").ground(dim, "desk")
	var fade := TextureRect.new()                    # the side where the icons stand is calmer
	var gt := GradientTexture2D.new()
	gt.gradient = Gradient.new()
	gt.gradient.colors = PackedColorArray([Tok.a(Tok.BG0, 0.85), Tok.a(Tok.BG0, 0.0)])
	fade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	fade.texture = gt
	fade.anchor_bottom = 1.0
	fade.offset_right = 420
	fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	screen.add_child(fade)
	# the icons: top to bottom, then the next column, as Windows does it
	var icons := VFlowContainer.new()
	icons.add_theme_constant_override("h_separation", 4)
	icons.add_theme_constant_override("v_separation", 4)
	icons.anchor_bottom = 1.0
	icons.offset_left = 12
	icons.offset_top = 14
	icons.offset_right = 196
	icons.offset_bottom = -(TASKBAR_H + 8)
	icons.mouse_filter = Control.MOUSE_FILTER_IGNORE
	screen.add_child(icons)
	desk_notes = _glass(screen, Rect2(0.5, 0.0, 0.5, 0.5), 8)
	desk_widget = _glass(screen, Rect2(0.5, 0.5, 0.5, 0.5), 8)
	# windows
	layer = Control.new()
	layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.clip_contents = true
	_fill(layer)
	layer.offset_bottom = -TASKBAR_H
	screen.add_child(layer)
	layer.resized.connect(func() -> void:
		for w in wins.values() + ([sys] if sys != null else []):
			w.fit())
	sys = WinT.new()
	layer.add_child(sys)
	sys.setup("", "", _tex(ICON_START), false)
	sys.old_body()
	sys.maxed = true
	sys.set_on(true)
	sys.visible = false
	# popups close when the player clicks anywhere else
	scrim = Control.new()
	scrim.visible = false
	scrim.mouse_filter = Control.MOUSE_FILTER_STOP
	scrim.gui_input.connect(func(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and ev.pressed:
			close_popups())
	screen.add_child(_fill(scrim))
	# taskbar
	var tb := PanelContainer.new()
	tb.set_meta("bare", true)
	var ts := AK.pad(AK.sb(AK.a(Tok.BG0, 0.96), 0, 0, AK.a(Tok.T1, 0.12), 0), 6, 0, 10, 0)
	ts.border_width_top = 1
	tb.add_theme_stylebox_override("panel", ts)
	tb.anchor_right = 1.0
	tb.anchor_top = 1.0
	tb.anchor_bottom = 1.0
	tb.offset_top = -TASKBAR_H
	screen.add_child(tb)
	var th := AK.hb(tb, 6)
	var off := AK.btn(th, "下机", set_device.bind("room"), "", 84, 36, "power")
	off.tooltip_text = "离开电脑，回到网咖"
	off.set_meta("off", true)
	var st := _icon_btn(ICON_START, 28, "开始", func() -> void: _toggle(start_menu))
	th.add_child(AK.mid(st))
	var sepr := Control.new()
	sepr.custom_minimum_size.x = 2
	th.add_child(sepr)
	var run := AK.hb(th, 4)                          # the open windows, and only those
	run.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	run.clip_contents = true
	var mb := AK.hb(th, 6)
	AK.gl(mb, "bank", 16, Tok.T3)
	tray_money = AK.b(mb, "", 14)
	tray_money.mouse_filter = Control.MOUSE_FILTER_PASS
	var sp2 := Control.new()
	sp2.custom_minimum_size.x = 4
	th.add_child(sp2)
	var task := AK.hb(th, 6)                         # 下一天 · 下一件事 ▶ and the like
	var sp3 := Control.new()
	sp3.custom_minimum_size.x = 2
	th.add_child(sp3)
	mode_btn = AK.ibtn(th, "moon", "", func() -> void: light_switch.emit(), 34)
	var bell := AK.ibtn(th, "bell", "通知中心", func() -> void: _toggle(notif_panel), 34)
	bell_badge = _badge()
	hd._place(bell_badge, Control.PRESET_TOP_RIGHT, -16, 0, 18, 16)
	bell.add_child(bell_badge)
	var clock := AK.t(th, "", 12, Tok.T1, AK.R)
	clock.custom_minimum_size = Vector2(64, 0)
	_build_start_menu(screen)
	_build_notif_center(screen)
	toast_box = VBoxContainer.new()
	toast_box.add_theme_constant_override("separation", Tok.SP_8)
	toast_box.anchor_left = 1.0
	toast_box.anchor_right = 1.0
	toast_box.anchor_top = 1.0
	toast_box.anchor_bottom = 1.0
	toast_box.offset_left = -(360 + Tok.SP_12)
	toast_box.offset_right = -Tok.SP_12
	toast_box.offset_bottom = -(TASKBAR_H + Tok.SP_12)
	toast_box.offset_top = toast_box.offset_bottom
	toast_box.grow_vertical = Control.GROW_DIRECTION_BEGIN
	toast_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	screen.add_child(toast_box)
	var d := {"screen": screen, "icons": icons, "clock": clock, "task": task, "run": run, "bar": tb}
	d.merge(sys.frame)
	d["root"] = screen
	return d

## a pane of glass on the desktop; r = the part of the desktop it takes
func _glass(screen: Control, r: Rect2, m: float) -> PanelContainer:
	var p := PanelContainer.new()
	p.set_meta("bare", true)
	p.add_theme_stylebox_override("panel", AK.sb(Tok.BG1, 14, 0, AK.rim()))
	p.anchor_left = r.position.x
	p.anchor_top = r.position.y
	p.anchor_right = r.end.x
	p.anchor_bottom = r.end.y
	var bar: float = float(TASKBAR_H)
	p.offset_left = m
	p.offset_right = -m * 2.0
	p.offset_top = m * 2.0 - bar * r.position.y if r.position.y == 0.0 else m * 0.5 - bar * 0.5
	p.offset_bottom = -m * 0.5 - bar * 0.5 if r.position.y == 0.0 else -m * 2.0 - bar
	screen.add_child(p)
	return p

## the mode was switched (Skins has repainted what it could): the parts that stay get their own colours again
func restyle() -> void:
	mode_btn.icon = load(AK.GL % ("sun" if not Skins.light() else "moon"))
	mode_btn.tooltip_text = "切换到亮色模式" if not Skins.light() else "切换到暗色模式"
	AK.redress(root)
	for b in start_menu.find_children("*", "Button", true, false):
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		_red(b)
	for w in wins.values() + [sys]:
		w.look()
	start_menu.add_theme_stylebox_override("panel", _solid())
	notif_panel.add_theme_stylebox_override("panel", _solid())
	_draw_history()
	_draw_run()

func _solid() -> StyleBoxFlat:
	var x := AK.sb(Tok.BG1, 14, 14, AK.rim(0.22))
	x.shadow_color = AK.shade(0.8)
	x.shadow_size = 24
	return x

func _icon_btn(icon: String, px: int, tip: String, cb: Callable) -> Button:
	var b := Kit.button("", "ButtonTask", cb)
	b.tooltip_text = tip
	b.custom_minimum_size = Vector2(px + 10, px + 10)
	var t := _pix(icon, px)
	hd._place(t, Control.PRESET_CENTER, -px / 2.0, -px / 2.0, px, px)
	b.add_child(t)
	return b

## the red unread pill (hide it by setting visible = false; text is the count)
func _badge() -> Label:
	var l := Kit.label("", "LabelHint", HORIZONTAL_ALIGNMENT_CENTER)
	l.add_theme_color_override("font_color", AK.WHITE)
	var sb := StyleBoxFlat.new()
	sb.bg_color = AK.RED
	sb.set_corner_radius_all(8)
	sb.content_margin_left = Tok.SP_4
	sb.content_margin_right = Tok.SP_4
	l.add_theme_stylebox_override("normal", sb)
	l.visible = false
	return l

# ------------------------------------------------------------ windows
func open_win(id: String) -> WinT:
	if wins.has(id):
		var w: WinT = wins[id]
		if not w.visible:
			w.visible = true
			_grow_in(w)
		front(id)
		return w
	var w2 := WinT.new()
	w2.visible = true
	layer.add_child(w2)
	w2.setup(id, str(app_btns[id]["name"]), _tex(_app_icon(id)))
	w2.small = win_min.get(id, w2.small)
	w2.to_front.connect(front)
	w2.hid.connect(minimise)
	w2.closed.connect(func(x: String) -> void: close_app.emit(x))
	w2.laid.connect(func(x: String) -> void: win_laid.emit(x))
	wins[id] = w2
	var r: Rect2 = _rects.get(id, Rect2())
	if r.size == Vector2.ZERO:
		var k: int = (wins.size() - 1) % 5
		r = Rect2(WIN_AT.position + Vector2(-26, 0) * k, win_size.get(id, WIN_AT.size))
		if k % 2 == 1:                       # the next one stands to the left and a title bar lower: both titles stay in sight
			r.position.y += 40.0
			r.size.y -= 40.0
		r.position.x = minf(r.position.x, maxf(12.0, layer.size.x - r.size.x - 12.0))
		r.position.y = minf(r.position.y, maxf(8.0, layer.size.y - r.size.y - 8.0))
	w2.put(r)
	_grow_in(w2)
	front(id)
	return w2

func _grow_in(w: Control) -> void:
	if DisplayServer.get_name() == "headless":
		return
	w.pivot_offset = w.size * 0.5
	w.scale = Vector2(0.97, 0.97)
	w.modulate.a = 0.0
	var tw := w.create_tween().set_parallel()
	tw.tween_property(w, "scale", Vector2.ONE, 0.14).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tw.tween_property(w, "modulate:a", 1.0, 0.10)

func front(id: String) -> void:
	if not wins.has(id):
		return
	var w: WinT = wins[id]
	layer.move_child(w, -1)
	var was := active_app
	active_app = id
	for k in wins:
		(wins[k] as WinT).set_on(k == id)
	pc.merge(w.frame, true)
	pc["root"] = pc["screen"]
	_draw_run()
	if was != id:
		win_front.emit(id)

## the window that is in front after one went away
func _next_front() -> void:
	active_app = ""
	for i in range(layer.get_child_count() - 1, -1, -1):
		var w = layer.get_child(i)
		if w != sys and w.visible and wins.get(w.id) == w:
			front(w.id)
			return
	pc.merge(sys.frame, true)
	pc["root"] = pc["screen"]
	_draw_run()
	win_front.emit("")

func minimise(id: String) -> void:
	if wins.has(id):
		(wins[id] as WinT).visible = false
		_next_front()

func drop_win(id: String) -> void:
	if not wins.has(id):
		return
	var w: WinT = wins[id]
	_rects[id] = w.rest if w.maxed else Rect2(w.position, w.size)
	wins.erase(id)
	layer.remove_child(w)
	w.queue_free()
	if active_app == id or active_app == "":
		_next_front()
	else:
		_draw_run()

func shown_wins() -> Array:
	var out := []
	for w in layer.get_children():
		if w != sys and w.visible:
			out.append(w.id)
	return out

## a whole page over everything: series, 选人, 记忆空间
func show_sys(on: bool, title := "", icon := "") -> void:
	sys.visible = on
	desk_widget.visible = not on
	desk_notes.visible = not on
	for k in wins:
		(wins[k] as WinT).modulate.a = 0.0 if on else 1.0
	if on:
		layer.move_child(sys, -1)
		var whole: bool = icon == ""                 # 选人、记忆空间、生涯结算: no taskbar either
		pc["bar"].visible = not whole
		layer.offset_bottom = 0.0 if whole else -float(TASKBAR_H)
		sys.fit()
		(sys.frame["title"] as Label).text = title
		(sys.frame["icon"] as TextureRect).texture = _tex(_app_icon(icon))
		pc.merge(sys.frame, true)
		pc["root"] = pc["screen"]
	else:
		pc["bar"].visible = true
		layer.offset_bottom = -float(TASKBAR_H)
	if not on and active_app != "" and wins.has(active_app):
		pc.merge((wins[active_app] as WinT).frame, true)
		pc["root"] = pc["screen"]

func _draw_run() -> void:
	var run: HBoxContainer = pc["run"] if pc.has("run") else null
	if run == null:
		return
	AK.clear(run)
	for id in app_btns:
		app_btns[id]["bar"] = null
	var wide: bool = wins.size() <= 4
	for id in wins:
		var on: bool = id == active_app and (wins[id] as WinT).visible
		var b := AK.btn(run, "", _run_press.bind(id), "on" if on else "text", 116 if wide else 42, 40)
		b.tooltip_text = str(app_btns[id]["name"])
		var row := AK.hb(b, 8)
		row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		row.offset_left = 9
		row.offset_right = -8
		row.add_child(_pix(_app_icon(id), 24))
		if wide:
			AK.t(row, str(app_btns[id]["name"]), 14, Tok.T1 if on else Tok.T2, AK.L, 0.0, true)
		var bar := ColorRect.new()
		bar.color = Tok.T1 if on else AK.a(Tok.T1, 0.35)
		bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var w: float = 24.0 if on else 8.0
		hd._place(bar, Control.PRESET_CENTER_BOTTOM, -w * 0.5, -3, w, 2)
		b.add_child(bar)
		app_btns[id]["bar"] = bar

## a click on a taskbar button: bring it up; the one in front goes down
func _run_press(id: String) -> void:
	if id == active_app and (wins[id] as WinT).visible:
		minimise(id)
	else:
		var was: bool = (wins[id] as WinT).visible
		open_win(id)
		if not was:
			win_laid.emit(id)

func _build_start_menu(screen: Control) -> void:
	start_menu = Kit.panel("PanelGlass")
	start_menu.add_theme_stylebox_override("panel", _solid())
	start_menu.anchor_top = 1.0
	start_menu.anchor_bottom = 1.0
	start_menu.offset_left = Tok.SP_12
	start_menu.offset_right = Tok.SP_12 + 300
	start_menu.offset_bottom = -(TASKBAR_H + Tok.SP_8)
	start_menu.offset_top = start_menu.offset_bottom
	start_menu.grow_vertical = Control.GROW_DIRECTION_BEGIN
	start_menu.visible = false
	screen.add_child(start_menu)
	var v := AK.vb(start_menu, 4)
	var head := AK.hb(v, 12)
	head.add_child(AK.mid(_pix(ICON_START, 44)))
	var hv := AK.vb(head, 1)
	hv.alignment = BoxContainer.ALIGNMENT_CENTER
	start_club = AK.b(hv, "", 16, null, AK.L, 0.0, true)
	start_sub = AK.t(hv, "", 12, Tok.T3, AK.L, 0.0, true)
	start_save = AK.t(hv, "", 12, Tok.T3, AK.L, 0.0, true)
	AK.gap(v, 4)
	v.add_child(_hsep())
	AK.gap(v, 4)
	for it in [["存档到槽位", "save", "save"], ["返回主菜单", "menu", "home"]]:
		_menu_row(v, Kit.button(str(it[0]), "ButtonText", _start_pick.bind(str(it[1]))), str(it[2]))
	AK.gap(v, 4)
	v.add_child(_hsep())
	AK.gap(v, 4)
	var ab := Kit.button("放弃生涯并重开", "ButtonDanger", _start_pick.bind("abandon"))
	ab.tooltip_text = "这一世的进度会被放弃，回到选人。要在 2.5 秒内再点一次才会执行。"
	_menu_row(v, ab, "restore", true)

## one line of the start menu: a glyph and words from the left; bad = its words are red
func _menu_row(v: Node, b: Button, glyph: String, bad := false) -> void:
	b.add_theme_font_size_override("font_size", 14)
	AK.dress(b, "text")
	if bad:
		b.set_meta("bad", true)
	b.icon = load(AK.GL % glyph)
	b.add_theme_constant_override("icon_max_width", 16)
	b.add_theme_constant_override("h_separation", 12)
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.custom_minimum_size.y = 38
	_red(b)
	v.add_child(b)

func _red(b: Button) -> void:
	if b.has_meta("bad"):
		for k in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "icon_normal_color", "icon_hover_color", "icon_pressed_color"]:
			b.add_theme_color_override(k, AK.ink(Tok.LOSE, 0.1))

func _start_pick(id: String) -> void:
	close_popups()
	start_action.emit(id)

func _build_notif_center(screen: Control) -> void:
	notif_panel = Kit.panel("PanelGlass")
	notif_panel.add_theme_stylebox_override("panel", _solid())
	notif_panel.anchor_left = 1.0
	notif_panel.anchor_right = 1.0
	notif_panel.anchor_bottom = 1.0
	notif_panel.offset_left = -(380 + Tok.SP_12)
	notif_panel.offset_right = -Tok.SP_12
	notif_panel.offset_top = Tok.SP_12
	notif_panel.offset_bottom = -(TASKBAR_H + Tok.SP_8)
	notif_panel.visible = false
	screen.add_child(notif_panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", Tok.SP_8)
	notif_panel.add_child(v)
	var head := HBoxContainer.new()
	v.add_child(head)
	var t := Kit.label("通知", "LabelH")
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(t)
	head.add_child(Kit.button("全部清除", "ButtonText", func() -> void:
		history.clear()
		_draw_history()))
	v.add_child(Kit.label("待处理", "LabelHint"))
	notif_pend = VBoxContainer.new()
	notif_pend.add_theme_constant_override("separation", Tok.SP_8)
	v.add_child(notif_pend)
	v.add_child(_hsep())
	v.add_child(Kit.label("最近", "LabelHint"))
	var sc := ScrollContainer.new()
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(sc)
	notif_hist = VBoxContainer.new()
	notif_hist.add_theme_constant_override("separation", Tok.SP_8)
	notif_hist.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(notif_hist)

func _toggle(p: Control) -> void:
	var on := not p.visible
	close_popups()
	p.visible = on
	scrim.visible = on
	if on:                                # what just popped up stands in the list too: never both, one over the other
		AK.clear(toast_box)

func close_popups() -> void:
	if start_menu == null:
		return
	start_menu.visible = false
	notif_panel.visible = false
	scrim.visible = false

## a notification card: app icon · title · one line (used by toasts, the notification centre, banners, the lock screen)
func note_card(app: String, title: String, body: String, cb: Callable = Callable(), when := "") -> PanelContainer:
	var p := Kit.panel("PanelCard")
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", Tok.SP_12)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(h)
	h.add_child(_pix(_app_icon(app), 32))
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 0)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(v)
	var top := HBoxContainer.new()
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(top)
	var tl := Kit.label(title, "LabelBody")
	tl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	tl.clip_text = true
	top.add_child(tl)
	if when != "":
		top.add_child(Kit.label(when, "LabelHint"))
	if body != "":
		var bl := Kit.label(body, "LabelT2")
		bl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		bl.clip_text = true
		v.add_child(bl)
	if cb.is_valid():
		p.mouse_filter = Control.MOUSE_FILTER_STOP
		p.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		p.gui_input.connect(func(ev: InputEvent) -> void:
			if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
				close_popups()
				cb.call())
	else:
		p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return p

func _app_icon(app: String) -> String:
	if app == "" or app == "system":
		return ICON_START
	return ICON % app

## a desktop icon; returns its unread badge (set text and visible)
func add_desktop_app(label: String, _icon: String, cb: Callable, id := "") -> Label:
	var key := id if id != "" else label
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(88, 84)
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.add_theme_stylebox_override("normal", AK.sb(AK.a(Tok.T1, 0.0), 10))
	b.add_theme_stylebox_override("hover", AK.sb(AK.a(Tok.T1, 0.10), 10, 0, AK.a(Tok.T1, 0.16)))
	b.add_theme_stylebox_override("pressed", AK.sb(AK.a(Tok.T1, 0.16), 10, 0, AK.a(Tok.T1, 0.22)))
	b.pressed.connect(cb)
	var t := _pix(ICON % key if id != "" else _icon, 48)
	hd._place(t, Control.PRESET_CENTER_TOP, -24, 6, 48, 48)
	b.add_child(t)
	var l := AK.t(b, label, 14, Tok.T1, AK.C)
	l.add_theme_color_override("font_outline_color", AK.a(Tok.BG0, 0.9))
	l.add_theme_constant_override("outline_size", 5)
	l.anchor_right = 1.0
	l.offset_top = 56
	l.offset_bottom = 78
	var badge := _badge()
	hd._place(badge, Control.PRESET_CENTER_TOP, 14, 2, 20, 16)
	b.add_child(badge)
	pc["icons"].add_child(b)
	app_btns[key] = {"btn": b, "bar": null, "name": label, "badge": badge}
	return badge

## tray: money (with the weekly net in the tooltip), pending count on the bell, the date
func set_tray(money: int, net: int, pending: int, date: String) -> void:
	tray_money.text = _thousands(money)
	if hd.app != null and hd.app.feel != null:
		hd.app.feel.cash(money, tray_money)
	tray_money.add_theme_color_override("font_color", Tok.T1 if money >= 0 else Tok.LOSE)
	tray_money.tooltip_text = "俱乐部资金。每周净收入 %+d" % net
	bell_badge.text = str(pending)
	bell_badge.visible = pending > 0
	pc["clock"].text = date.replace(" ", "\n")
	today = date

func set_start_info(club: String, sub: String, save_line: String) -> void:
	start_club.text = club
	start_sub.text = sub
	start_save.text = save_line

## the notification centre's 待处理 list: [{app, title, body, cb}]
func set_pending(items: Array) -> void:
	for n in notif_pend.get_children():
		n.queue_free()
	if items.is_empty():
		notif_pend.add_child(Kit.label("没有要处理的事。", "LabelT2"))
	for it in items:
		notif_pend.add_child(note_card(str(it.get("app", "")), str(it.get("title", "")), str(it.get("body", "")), it.get("cb", Callable())))

func _draw_history() -> void:
	for n in notif_hist.get_children():
		n.queue_free()
	var rows: Array = history.duplicate()
	rows.reverse()
	for e in rows:
		notif_hist.add_child(note_card(str(e["app"]), str(e["title"]), str(e["body"]), Callable(), str(e["when"])))

## a notification: kept in the centre; shown as a toast on the PC, as a banner elsewhere (room, phone)
func notify(app: String, title: String, body := "", cb: Callable = Callable()) -> void:
	var e := {"app": app, "title": title, "body": body, "when": today.split(" ")[0] if today != "" else ""}
	if history.slice(maxi(0, history.size() - 6)).has(e):      # said already
		return
	history.append(e)
	if history.size() > 30:
		history.pop_front()
	_draw_history()
	if root == null or not root.visible:
		return
	if device == "pc":
		if app != "" and app == active_app and shown_wins().has(app):      # he is looking at it already
			return
		if notif_panel.visible:
			return
		_pop(toast_box, note_card(app, title, body, cb), 3)
	else:
		var held: bool = device == "phone" and not ph.is_empty()
		if held and phone_view == "lock":            # the lock screen lists it itself
			return
		var half := 170.0 if held else 180.0
		banner_box.offset_left = -half
		banner_box.offset_right = half
		banner_box.offset_top = (ph["screen"] as Control).global_position.y - root.global_position.y + 36.0 if held else float(Tok.SP_12)
		_pop(banner_box, note_card(app, title, body, cb), 1 if held else 2, half * 2.0)

func _pop(box: VBoxContainer, card: Control, keep: int, w := 360.0) -> void:
	card.custom_minimum_size = Vector2(w, 0)
	var st := _solid()                    # nothing shines through
	st.set_content_margin_all(12)
	st.shadow_size = 12
	card.add_theme_stylebox_override("panel", st)
	card.modulate.a = 0.0
	box.add_child(card)
	while box.get_child_count() > keep:
		var old := box.get_child(0)
		box.remove_child(old)
		old.queue_free()
	var tw := card.create_tween()
	tw.tween_property(card, "modulate:a", 1.0, 0.15)
	tw.tween_interval(4.0)
	tw.tween_property(card, "modulate:a", 0.0, 0.4)
	tw.tween_callback(card.queue_free)

static func _thousands(n: int) -> String:
	var s := str(absi(n))
	var out := ""
	while s.length() > 3:
		out = "," + s.substr(s.length() - 3) + out
		s = s.substr(0, s.length() - 3)
	return ("-" if n < 0 else "") + s + out

# ============================================================ phone（对标安卓手机，2026-12-29）
## 状态栏 · 锁屏通知 · 主屏（小组件 + 应用格子 + 底部常用栏）· 应用 · 最近任务 · 三个导航键。屏幕按圆角裁切，什么都不会伸到机身外面。
## 主屏上按返回 = 放下手机；机身右边另有「放下手机」。应用内容由 ui/apps/phone.gd 排进 page。
var phone_clock := "10:00"           # the hour of the day that is about to be lived (set by the league UI)
var lock_line := ""                   # under the date on the lock screen: where the season stands
var phone_view := ""                  # "" (just picked up: the league UI decides) | lock | home | app | recent
var ph := {}                          # the phone's parts
var phone_apps := {}                  # id -> {"name", "badge", "cb"}
var recent: Array = []                # app ids, newest first
signal phone_back                     # the back key inside an app: the page goes one step back, or the app closes

const PHONE := Vector2(388, 696)

## the date, signal and battery along the top of a phone
func _status_bar(v: Node) -> Dictionary:
	var sbar := AK.pane(v, AK.pad(AK.sb(AK.a(Tok.BG0, 0.0)), 22, 0, 20, 0), 0.0, 6, true)
	AK.box_of(sbar).custom_minimum_size.y = 30
	var sdate := AK.t(sbar, "", 12, Tok.T1, AK.L, 0.0, true)
	var sig := AK.hb(sbar, 2)
	for i in 4:
		var r := ColorRect.new()
		r.color = Tok.T1
		r.custom_minimum_size = Vector2(3, 3 + i * 3)
		r.size_flags_vertical = Control.SIZE_SHRINK_END
		r.mouse_filter = Control.MOUSE_FILTER_IGNORE
		sig.add_child(r)
	sig.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return {"row": AK.box_of(sbar), "date": sdate, "batt": AK.meter(sbar, 1.0, Tok.T1, 10, 22), "bpct": AK.t(sbar, "", 12, Tok.T1)}

func _hole(screen: Control) -> Control:
	var hole := Panel.new()
	hole.set_meta("bare", true)
	hole.add_theme_stylebox_override("panel", AK.sb(AK.DARK, 6))
	hd._place(hole, Control.PRESET_CENTER_TOP, -6, 9, 12, 12)
	hole.mouse_filter = Control.MOUSE_FILTER_IGNORE
	screen.add_child(hole)
	return hole

## back, home, recent. cbs empty = they do nothing now (a chat scene has to be finished)
func _nav_keys(v: Node, cbs: Array) -> Control:
	var keys := AK.pane(v, AK.pad(AK.sb(AK.a(Tok.BG0, 0.35)), 30, 0, 30, 0), 0.0, 0, true)
	AK.box_of(keys).custom_minimum_size.y = 46
	var i := 0
	for q in [["tri", "返回"], ["ring", "主屏"], ["square", "最近任务"]]:
		var kb := AK.ibtn(keys, q[0], q[1] if not cbs.is_empty() else "先把这段话聊完", cbs[i] if not cbs.is_empty() else Callable(), 40)
		kb.disabled = cbs.is_empty()
		AK.grow(kb)
		i += 1
	return AK.box_of(keys)

func _phone_frame() -> StyleBoxFlat:
	var sb := AK.sb(AK.DARK, 44, 10, Tok.LINE, 2)
	sb.shadow_color = AK.shade(0.8)
	sb.shadow_size = 26
	return sb

func _make_phone() -> Dictionary:
	var all := Control.new()
	all.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_fill(all))
	var f := PanelContainer.new()
	f.set_meta("bare", true)
	f.add_theme_stylebox_override("panel", _phone_frame())
	hd._place(f, Control.PRESET_CENTER, -PHONE.x * 0.5, -PHONE.y * 0.5, PHONE.x, PHONE.y)
	all.add_child(f)
	var out := AK.btn(all, "放下手机", set_device.bind("room"), "solid", 116, 40, "exit")
	out.set_meta("off", true)
	hd._place(out, Control.PRESET_CENTER, PHONE.x * 0.5 + 20, PHONE.y * 0.5 - 52, 116, 40)
	var screen := Panel.new()
	screen.set_meta("bare", true)
	screen.add_theme_stylebox_override("panel", AK.sb(Tok.BG0, 34))
	screen.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
	f.add_child(screen)
	var wall := _pix("res://art/m3/wallpaper_phone.png", 0)
	wall.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	screen.add_child(_fill(wall))
	var dim := ColorRect.new()
	dim.color = AK.a(Tok.BG0, 0.86)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	screen.add_child(_fill(dim))
	var app_bg := ColorRect.new()                    # apps sit on a plain ground, not on the wallpaper
	app_bg.color = Tok.BG1
	app_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	screen.add_child(_fill(app_bg))
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 0)
	screen.add_child(_fill(v))
	var bar := _status_bar(v)
	_hole(screen)
	var stack := Control.new()
	stack.size_flags_vertical = Control.SIZE_EXPAND_FILL
	stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(stack)
	# lock screen
	var lock := MarginContainer.new()
	lock.mouse_filter = Control.MOUSE_FILTER_STOP
	for k in ["left", "right"]:
		lock.add_theme_constant_override("margin_" + k, 14)
	lock.gui_input.connect(func(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
			phone_show("home"))
	stack.add_child(_fill(lock))
	var lv := AK.vb(lock, 8)
	AK.gap(lv, 34)
	var lk_week := AK.t(lv, "", 36, Tok.T1, AK.C)
	var lk_date := AK.t(lv, "", 16, Tok.T1, AK.C)
	var lk_line := AK.t(lv, "", 12, Tok.T2, AK.C)
	AK.gap(lv, 20)
	var lk_list := AK.vb(lv, 8)
	AK.push(lv)
	var tip := AK.pane(lv, AK.pad(AK.sb(Tok.a(Tok.BG0, 0.92), 16), 16, 0, 16, 0), 20, 6, true)     # on a plate of its own: the wallpaper has bright windows here
	AK.box_of(tip).size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	AK.box_of(tip).custom_minimum_size.y = 32
	AK.box_of(tip).mouse_filter = Control.MOUSE_FILTER_IGNORE
	AK.gl(tip, "up", 14, Tok.T2)
	AK.t(tip, "点空白处解锁", 14, Tok.T1)
	AK.gap(lv, 14)
	# home: widgets, the grid, the dock
	var home := MarginContainer.new()
	home.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for k in ["left", "right"]:
		home.add_theme_constant_override("margin_" + k, 14)
	stack.add_child(_fill(home))
	var hv := AK.vb(home, 12)
	AK.gap(hv, 2)
	var wid := AK.pane(hv, AK.sb(Tok.BG1, 20, 16, AK.rim(0.12)), 0.0, 10)
	AK.gap(hv, 0)
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 0)
	grid.add_theme_constant_override("v_separation", 10)
	hv.add_child(grid)
	AK.gap(hv, 0)
	var hotw := AK.pane(hv, AK.sb(Tok.BG1, 20, 14, AK.rim(0.12)), 0.0, 4)
	AK.push(hv)
	var dock := AK.pane(hv, AK.pad(AK.sb(Tok.BG1, 26, 0, AK.rim(0.12)), 6, 8, 6, 8), 0.0, 0, true)
	AK.gap(hv, 2)
	# an app: the page builds everything itself
	var page := VBoxContainer.new()
	page.add_theme_constant_override("separation", 0)
	stack.add_child(_fill(page))
	# recent apps
	var rec := MarginContainer.new()
	rec.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for k in ["top", "bottom"]:             # the cards run out over both sides of the screen
		rec.add_theme_constant_override("margin_" + k, 18)
	stack.add_child(_fill(rec))
	var rv := AK.vb(rec, 10)
	_nav_keys(v, [_key_back, phone_show.bind("home"), func() -> void: phone_show("home" if phone_view == "recent" else "recent")])
	ph = {"wall": wall, "dim": dim, "app_bg": app_bg, "date": bar["date"], "batt": bar["batt"], "bpct": bar["bpct"], "hot": hotw, "lock": lock, "lk_week": lk_week, "lk_date": lk_date, "lk_line": lk_line, "lk_list": lk_list,
		"home": home, "wid": wid, "grid": grid, "dock": dock, "app": page, "recent": rec, "rec_list": rv, "screen": screen, "frame": f, "out": out}
	var title := Label.new()                         # the name of the open app, for whoever asks
	title.visible = false
	all.add_child(title)
	return {"root": all, "title": title, "status": title, "page": page, "win": screen, "ground": app_bg}

func _key_back() -> void:
	match phone_view:
		"app": phone_back.emit()
		"recent": phone_show("home")
		_: set_device("room")

func phone_show(view: String) -> void:
	phone_view = view
	if ph.is_empty():
		return
	for k in ["lock", "home", "app", "recent"]:
		(ph[k] as Control).visible = view == k
	(ph["app_bg"] as Control).visible = view == "app"
	if view == "recent":
		_draw_recent()
	if view != "app" and device == "phone":
		device_changed.emit("phone")      # lets the league UI fill the lock / home screen

func phone_opened(id: String) -> void:
	recent.erase(id)
	recent.push_front(id)
	recent = recent.slice(0, 5)

## the open apps as cards side by side, each with its page in small; the newest first
const SHEET := Vector2(368, 600)
const CARD_K := 0.62
var phone_preview: Callable               # (app id, a Control to build the page into), set by the league UI
func _draw_recent() -> void:
	var v: Node = ph["rec_list"]
	AK.clear(v)
	if recent.is_empty():
		AK.empty(v, "square", "没有打开过的应用")
		return
	AK.push(v)
	var sc := ScrollContainer.new()
	sc.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	sc.custom_minimum_size.y = SHEET.y * CARD_K + 52.0
	v.add_child(sc)
	var row := AK.hb(sc, 14)
	var g0 := Control.new()                  # the first card starts where every page starts
	g0.custom_minimum_size.x = 18 - 14
	row.add_child(g0)
	for id in recent:
		var c := AK.vb(row, 8)
		c.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		c.custom_minimum_size.x = SHEET.x * CARD_K
		var h := AK.hb(c, 8)
		h.custom_minimum_size.y = 36
		h.add_child(AK.mid(_pix(_app_icon(id), 28)))
		AK.t(h, str(phone_apps[id]["name"]), 14, null, AK.L, 0.0, true)
		AK.ibtn(h, "x", "关闭 " + str(phone_apps[id]["name"]), func() -> void:
			recent.erase(id)
			if recent.is_empty():
				phone_show("home")
			else:
				_draw_recent.call_deferred(), 30)
		var box := Panel.new()
		box.set_meta("bare", true)
		box.add_theme_stylebox_override("panel", AK.sb(Tok.BG1, 4, 0, AK.a(Tok.T1, 0.30), 1))
		box.custom_minimum_size = SHEET * CARD_K
		box.clip_contents = true
		c.add_child(box)
		var page := VBoxContainer.new()
		page.add_theme_constant_override("separation", 0)
		page.position = Vector2(1, 1)
		page.size = SHEET - Vector2(4, 4)
		page.scale = Vector2(CARD_K, CARD_K)
		box.add_child(page)
		if phone_preview.is_valid():
			phone_preview.call(id, page)
		var over := Control.new()              # the page in small is a picture: one click opens the app
		over.mouse_filter = Control.MOUSE_FILTER_STOP
		over.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		box.add_child(_fill(over))
		AK.click(over, phone_apps[id]["cb"])
	row.add_child(g0.duplicate())
	AK.push(v)
	var x := AK.btn(v, "全部清除", func() -> void:
		recent.clear()
		phone_show("home"), "", 120, 36)
	x.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	AK.push(v)

## an app on the phone: in the dock (4 places) or in the grid; returns its badge
func add_phone_app(id: String, label: String, icon: String, cb: Callable, in_dock := false) -> Label:
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(80, 64 if in_dock else 84)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.add_theme_stylebox_override("normal", AK.sb(AK.a(Tok.T1, 0.0), 16))
	b.add_theme_stylebox_override("hover", AK.sb(AK.a(Tok.T1, 0.08), 16))
	b.add_theme_stylebox_override("pressed", AK.sb(AK.a(Tok.T1, 0.14), 16))
	b.tooltip_text = label if in_dock else ""
	b.pressed.connect(cb)
	hd._place(_into(b, _pix(icon, 54)), Control.PRESET_CENTER_TOP, -27, 5, 54, 54)
	if not in_dock:
		var l := AK.t(b, label, 12, Tok.T1, AK.C)
		l.add_theme_color_override("font_outline_color", AK.a(Tok.BG0, 0.9))
		l.add_theme_constant_override("outline_size", 4)
		l.anchor_right = 1.0
		l.offset_top = 62
		l.offset_bottom = 80
	var badge := _badge()
	hd._place(badge, Control.PRESET_CENTER_TOP, 14, 2, 20, 16)
	b.add_child(badge)
	b.set_meta("app", id)
	(ph["dock"] if in_dock else ph["grid"]).add_child(b)
	phone_apps[id] = {"name": label, "badge": badge, "cb": cb}
	return badge

func _into(parent: Node, c: Control) -> Control:
	parent.add_child(c)
	return c

func set_phone_status(date: String, battery: int) -> void:
	for q in [ph, chat_bar]:
		(q["date"] as Label).text = phone_clock
		(q["batt"] as ProgressBar).value = battery / 100.0
		(q["bpct"] as Label).text = "%d%%" % battery
	(ph["lk_week"] as Label).text = phone_clock
	(ph["lk_date"] as Label).text = date
	(ph["lk_line"] as Label).text = lock_line

## lock-screen notifications: [{app, title, body, cb}]
func set_phone_lock(items: Array) -> void:
	var l: VBoxContainer = ph["lk_list"]
	AK.clear(l)
	for it in items.slice(0, 4):
		l.add_child(note_card(str(it.get("app", "")), str(it.get("title", "")), str(it.get("body", "")), it.get("cb", Callable()), "现在"))
	if items.size() > 4:
		AK.t(l, "还有 %d 条通知" % (items.size() - 4), 12, Tok.T2, AK.C)

func set_device(dev: String) -> void:
	device = dev
	if pc.is_empty():
		return
	close_popups()
	AK.clear(banner_box)                  # what popped up over the room does not belong over the phone
	if dev != "phone":
		phone_view = ""
	pc["screen"].visible = dev == "pc"
	phone["root"].visible = dev == "phone"
	room.modulate = Color.WHITE if dev == "room" else Tok.MOD_DIM
	for c in [room_info, room_goals, room_hint, badge] + room_tags:      # its words belong to the room, not behind a phone
		c.visible = dev == "room"
	device_changed.emit(dev)

## base upgrades show in the room: a picture layer per room and level (art/m3/base_<room><level>.png), when it exists
var base_layers := {}
func set_base_levels(lv: Dictionary) -> void:
	for r in lv:
		var path := "res://art/m3/base_%s%d.png" % [r, int(lv[r])]
		var t: Texture2D = _tex(path) if int(lv[r]) > 0 else null
		if not base_layers.has(r):
			var tr := TextureRect.new()
			tr.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
			tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			tr.stretch_mode = TextureRect.STRETCH_SCALE
			tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
			tr.set_anchors_preset(Control.PRESET_FULL_RECT)
			room.add_child(tr)
			room.move_child(tr, 1)
			base_layers[r] = tr
		(base_layers[r] as TextureRect).texture = t
		(base_layers[r] as TextureRect).visible = t != null

func set_room_info(info_bb: String, hint: String, unread: int) -> void:
	room_info.text = Tok.bb(info_bb)
	room_hint.text = hint
	badge.text = "（%d 条未读）" % unread if unread > 0 else ""

# ============================================================ story scenes
func _build_cg() -> void:
	cg = Control.new()
	cg.set_anchors_preset(Control.PRESET_FULL_RECT)
	cg.visible = false
	cg.mouse_filter = Control.MOUSE_FILTER_STOP
	cg.gui_input.connect(_cg_input)
	root.add_child(cg)
	var dark := ColorRect.new()
	dark.color = Color.BLACK
	dark.set_anchors_preset(Control.PRESET_FULL_RECT)
	dark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cg.add_child(dark)
	var arc := AspectRatioContainer.new()
	arc.ratio = 16.0 / 9.0
	arc.set_anchors_preset(Control.PRESET_FULL_RECT)
	arc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cg.add_child(arc)
	cg_bg = TextureRect.new()
	cg_bg.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	cg_bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	cg_bg.stretch_mode = TextureRect.STRETCH_SCALE
	cg_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	arc.add_child(cg_bg)
	cg_title = hd._label(20, Tok.WARN)
	cg_title.label_settings.outline_size = 10
	cg_title.label_settings.outline_color = Tok.BG1
	hd._place(cg_title, Control.PRESET_TOP_LEFT, 24, 16, 600, 30)
	cg.add_child(cg_title)
	# picture scenes: dialogue box at the bottom with a portrait
	cg_box = PanelContainer.new()
	cg_box.add_theme_stylebox_override("panel", hd._block(Tok.a(Tok.BG1, 0.96), Tok.LINE, 22, 16))
	cg_box.anchor_left = 0.0
	cg_box.anchor_right = 1.0
	cg_box.anchor_top = 1.0
	cg_box.anchor_bottom = 1.0
	cg_box.offset_left = 40
	cg_box.offset_right = -40
	cg_box.offset_top = -230
	cg_box.offset_bottom = -20
	cg_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cg.add_child(cg_box)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 16)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cg_box.add_child(h)
	cg_face = TextureRect.new()
	cg_face.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	cg_face.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	cg_face.custom_minimum_size = Vector2(168, 168)
	cg_face.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	Art.round_off(cg_face, 0.12)
	h.add_child(cg_face)
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 6)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(v)
	cg_name = hd._label(20, Tok.WARN)
	v.add_child(cg_name)
	cg_text = shp._rt(19)
	v.add_child(cg_text)
	cg_btns = VBoxContainer.new()
	cg_btns.add_theme_constant_override("separation", 6)
	v.add_child(cg_btns)
	# chats: the talk pane of 飞讯 on the PC, a whole phone elsewhere (_style_chat)
	chat_box = PanelContainer.new()
	chat_box.set_meta("bare", true)
	chat_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cg.add_child(chat_box)
	chat_glass = Panel.new()
	chat_glass.set_meta("bare", true)
	chat_box.add_child(chat_glass)
	var cv := VBoxContainer.new()
	cv.add_theme_constant_override("separation", 0)
	chat_glass.add_child(_fill(cv))
	chat_bar = _status_bar(cv)
	chat_bar["hole"] = _hole(chat_glass)
	chat_head = AK.strip(cv, 56, true, 18, 0.0)
	chat_scroll = ScrollContainer.new()
	chat_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	chat_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	chat_scroll.mouse_filter = Control.MOUSE_FILTER_PASS
	cv.add_child(chat_scroll)
	var cm := MarginContainer.new()
	cm.mouse_filter = Control.MOUSE_FILTER_PASS
	cm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for q in [["left", 18], ["right", 18], ["top", 14], ["bottom", 14]]:      # as in the 飞讯 window: nothing jumps when a scene starts
		cm.add_theme_constant_override("margin_" + q[0], q[1])
	chat_scroll.add_child(cm)
	chat_list = AK.vb(cm, 10)
	var st := AK.pad(AK.sb(AK.a(Tok.BG0, 0.45), 0, 0, AK.a(Tok.T1, 0.07), 0), 16, 12, 16, 14)
	st.border_width_top = 1
	chat_btns = AK.pane(cv, st, 0.0, 6) as VBoxContainer
	chat_bar["keys"] = _nav_keys(cv, [])

## play a scene (Story.describe of a scene). on_choice(choice) resolves it and returns the reply beats; on_close()
## is called when the player has read everything.
func play_scene(desc: Dictionary, on_choice: Callable, on_close: Callable, on_pc := false) -> void:
	_style_chat(on_pc)
	_desc = desc
	_on_choice = on_choice
	_on_close = on_close
	_beats = (desc["beats"] as Array).duplicate()
	_bi = 0
	_phase = "beats"
	var is_chat: bool = str(desc.get("show", "cg")) == "phone"
	var bg: String = str(desc.get("bg", ""))
	var tex_path: String = CG_DIR % bg if bg != "" else BASE
	cg_bg.texture = load(tex_path) if ResourceLoader.exists(tex_path) else load(BASE)
	cg_title.text = "" if is_chat else str(desc.get("title", ""))
	(cg.get_child(0) as ColorRect).color = Tok.a(Tok.BG0, 0.0 if is_chat and on_pc else (0.78 if is_chat else 1.0))
	cg_bg.visible = not is_chat
	AK.clear(chat_head)
	AK.t(chat_head, chat_name if chat_name != "" else str(desc.get("title", "")), 16)
	if chat_note != "":
		AK.t(chat_head, chat_note, 12, Tok.T3)
	AK.push(chat_head)
	if chat_name != "" and not chat_name.contains(str(desc.get("title", ""))):
		AK.t(chat_head, str(desc.get("title", "")), 12, Tok.T3)
	var held: bool = is_chat and not (on_pc and wins.has("chat"))      # one phone at a time
	if held and not ph.is_empty():
		(ph["frame"] as Control).visible = false
		(ph["out"] as Control).visible = false
	cg_box.visible = not is_chat
	chat_box.visible = is_chat
	for n in chat_list.get_children():
		n.queue_free()
	cg.visible = true
	_show_beat()

## on the PC the chat fills the talk pane of the 飞讯 window; elsewhere it is a phone held up
func _style_chat(on_pc: bool) -> void:
	chat_box.set_anchors_preset(Control.PRESET_TOP_LEFT)
	var pcw: bool = on_pc and wins.has("chat")
	chat_box.add_theme_stylebox_override("panel", AK.sb(Tok.BG1) if pcw else _phone_frame())
	chat_glass.add_theme_stylebox_override("panel", AK.sb(Tok.BG1, 0 if pcw else 34))
	chat_glass.clip_children = CanvasItem.CLIP_CHILDREN_DISABLED if pcw else CanvasItem.CLIP_CHILDREN_AND_DRAW
	for k in ["row", "hole", "keys"]:
		(chat_bar[k] as Control).visible = not pcw
	if pcw:
		var w: WinT = wins["chat"]
		var r := Rect2(layer.global_position + w.position + Vector2(321, 41), w.size - Vector2(322, 42 + WinT.FOOT))
		chat_box.position = r.position - cg.global_position
		chat_box.size = r.size
	else:
		var full: Vector2 = cg.size if cg.size.x > 1.0 else Vector2(1280, 720)
		chat_box.position = (full - PHONE) * 0.5
		chat_box.size = PHONE

func playing() -> bool:
	return cg != null and cg.visible

func _is_chat() -> bool:
	return str(_desc.get("show", "cg")) == "phone"

func _cg_input(ev: InputEvent) -> void:
	if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
		_next()

func _unhandled_input(ev: InputEvent) -> void:
	if playing() and ev is InputEventKey and ev.pressed and not ev.echo and (ev.keycode == KEY_SPACE or ev.keycode == KEY_ENTER):
		_next()
		get_viewport().set_input_as_handled()

func _next() -> void:
	if _phase == "choices":
		return
	_bi += 1
	_show_beat()

func _show_beat() -> void:
	_clear(cg_btns)
	_clear(chat_btns)
	# D38-F3: a "burst" chat (the weekend's 战队群) shows every line at once and goes straight to the choices
	if _phase == "beats" and _is_chat() and bool(_desc.get("burst", false)):
		while _bi < _beats.size():
			_chat_line(_beats[_bi])
			_bi += 1
	if _bi < _beats.size():
		var b: Dictionary = _beats[_bi]
		if _is_chat():
			_chat_line(b)
			_add_btn("继续", _next)
		else:
			_say(b)
			cg_btns.add_child(_hint("点击或按空格继续"))
		return
	if _phase == "beats" and not (_desc.get("choices", []) as Array).is_empty():
		_phase = "choices"
		_choices_at = Time.get_ticks_msec()
		for i in (_desc["choices"] as Array).size():
			if not bool(_desc["avail"][i]):
				continue
			var cb := _add_btn(str(_desc["choices"][i]), _choose.bind(i))
			# the first option appears right where the 「继续」 button was: lock them briefly so a click that was
			# meant to advance the previous line cannot pick an answer (playtest 2026-12-01)
			cb.disabled = true
			cb.modulate.a = 0.45
			_unlock_later(cb)
		return
	if _phase == "beats":
		_phase = "reply"
		_on_choice.call(-1)
	_add_btn("结束", _close)

const CHOICE_LOCK_MS := 600
## the lock only makes sense for a human (the headless smoke tests answer at once)
var choice_lock_ms: int = 0 if DisplayServer.get_name() == "headless" else CHOICE_LOCK_MS
var _choices_at := 0

func _unlock_later(b: Button) -> void:
	if choice_lock_ms <= 0:
		b.disabled = false
		b.modulate.a = 1.0
		return
	await get_tree().create_timer(choice_lock_ms / 1000.0).timeout
	if is_instance_valid(b):
		b.disabled = false
		b.modulate.a = 1.0

func _choose(i: int) -> void:
	if _phase != "choices" or Time.get_ticks_msec() - _choices_at < choice_lock_ms:
		return
	_phase = "reply"
	if _is_chat():
		_chat_line({"s": "hero_pc", "name": "", "t": str(_desc["choices"][i])})
	var reply: Array = _on_choice.call(i)
	_beats = reply
	_bi = 0
	_show_beat()

func _close() -> void:
	cg.visible = false
	_phase = ""
	if not ph.is_empty():
		(ph["frame"] as Control).visible = true
		(ph["out"] as Control).visible = true
	if _on_close.is_valid():
		_on_close.call()

func _say(b: Dictionary) -> void:
	var spk: String = str(b.get("s", ""))
	cg_name.text = str(b.get("name", ""))
	var fp: String = FACE_DIR % spk
	cg_face.texture = load(fp) if spk != "" and ResourceLoader.exists(fp) else null
	cg_face.visible = cg_face.texture != null
	cg_text.text = Tok.bb("[color=#c3bbe8][i]%s[/i][/color]" % b["t"]) if spk == "" else str(b["t"])

func _chat_line(b: Dictionary) -> void:
	var spk: String = str(b.get("s", ""))
	var lim: float = clampf(chat_box.size.x - 170.0, 180.0, 440.0)
	if spk == "":
		var l := AK.para(chat_list, str(b["t"]), 12, Tok.T3)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	else:
		var fp: String = FACE_DIR % spk
		AK.bubble(chat_list, _tex(fp), str(b["t"]), spk == "hero_pc", Tok.CYAN, lim, str(b.get("name", "")) if spk != "hero_pc" else "")
	await get_tree().process_frame
	await get_tree().process_frame
	if is_instance_valid(chat_scroll):
		chat_scroll.scroll_vertical = 1 << 20

func _add_btn(text: String, cb: Callable) -> Button:
	if not _is_chat():
		var b: Button = shp._small_btn(text, 520.0)
		b.custom_minimum_size.y = 36
		b.pressed.connect(cb)
		cg_btns.add_child(b)
		return b
	var x := AK.btn(chat_btns, text, cb, "go" if text in ["继续", "结束"] else "", 0, 38)
	x.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if not text in ["继续", "结束"]:
		x.alignment = HORIZONTAL_ALIGNMENT_LEFT
		x.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return x

func _hint(text: String) -> Label:
	var l: Label = hd._label(12, Tok.T2)
	l.text = text
	return l

func _clear(c: Node) -> void:
	for n in c.get_children():
		c.remove_child(n)
		n.queue_free()
