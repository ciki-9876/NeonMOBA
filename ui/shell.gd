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
var _beats: Array = []
var _bi := 0
var _desc: Dictionary = {}
var _on_choice: Callable
var _on_close: Callable
var _phase := ""                  # beats | choices | reply

signal device_changed(dev: String)
signal close_window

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
		var tag: Label = hd._label(14, Tok.T1, HORIZONTAL_ALIGNMENT_CENTER)
		tag.text = "[ %s ]" % h[4]
		_frac(tag, h[0] - 0.05, h[1] - 0.05, h[2] + 0.05, h[1])
		room.add_child(tag)
	badge = hd._label(14, Tok.LOSE, HORIZONTAL_ALIGNMENT_CENTER)
	_frac(badge, 0.60, 0.575, 0.745, 0.62)
	room.add_child(badge)
	room_info = shp._rt(16)
	room_info.fit_content = true
	_frac(room_info, 0.015, 0.115, 0.5, 0.25)
	room.add_child(room_info)
	room_goals = VBoxContainer.new()
	room_goals.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_frac(room_goals, 0.01, 0.012, 0.99, 0.1)
	room.add_child(room_goals)
	room_hint = hd._label(16, Tok.T1, HORIZONTAL_ALIGNMENT_CENTER)
	room_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_frac(room_hint, 0.1, 0.9, 0.9, 0.99)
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

# ============================================================ PC (界面改版 2a: Windows 11 structure)
## Taskbar (start · pinned apps · tray), one maximised app window, start menu, notification centre, toasts.
## See docs/design/界面对标方案.md 第二节 and docs/design/外壳设计_2a.md.
const TASKBAR_H := 48
const ICON := "res://art/m3/app_%s.png"
const ICON_START := "res://art/m3/ui_start.png"
const ICON_BELL := "res://art/m3/ui_bell.png"

signal start_action(id: String)      # room | menu | abandon

var app_btns := {}                    # app id -> {"btn": Button, "bar": ColorRect}
var active_app := ""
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
var desk_widget: PanelContainer
var desk_date: Label
var desk_stage: Label
var desk_hint: Label
var win_icon: TextureRect
var tray_money: Label
var history: Array = []               # [{app, title, body, when}] newest last
var today := ""                       # set by the league UI, stamps notifications

func _tex(path: String) -> Texture2D:
	return load(path) as Texture2D if ResourceLoader.exists(path) else null

## a pixel picture at an integer scale (nearest filter, never stretched)
func _pix(path: String, px: int) -> TextureRect:
	var t := TextureRect.new()
	t.texture = _tex(path)
	t.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.custom_minimum_size = Vector2(px, px)
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return t

func _fill(c: Control) -> Control:
	c.set_anchors_preset(Control.PRESET_FULL_RECT)
	return c

func _hsep() -> ColorRect:
	var r := ColorRect.new()
	r.color = Tok.LINE
	r.custom_minimum_size = Vector2(0, 1)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r

func _make_desktop() -> Dictionary:
	var bezel := PanelContainer.new()
	var sb: StyleBoxFlat = hd._panel_style(Tok.BG0, Tok.BG2)
	sb.set_border_width_all(8)
	sb.set_corner_radius_all(Tok.RADIUS * 2)
	sb.set_content_margin_all(0)
	sb.shadow_color = Tok.a(Tok.TANK, 0.25)
	sb.shadow_size = 18
	bezel.add_theme_stylebox_override("panel", sb)
	bezel.set_anchors_preset(Control.PRESET_FULL_RECT)
	bezel.offset_left = 16
	bezel.offset_top = 10
	bezel.offset_right = -16
	bezel.offset_bottom = -10
	root.add_child(bezel)
	var screen := Control.new()
	screen.clip_contents = true
	bezel.add_child(screen)
	var wall := _pix("res://art/m3/wallpaper.png", 0)
	wall.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	screen.add_child(_fill(wall))
	var dim := ColorRect.new()
	dim.color = Tok.a(Tok.BG0, 0.55 if Skins.id == "" else 0.88)
	dim.add_to_group("skin_wall")          # the wallpaper is decoration: pressed back so windows read first
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	screen.add_child(_fill(dim))
	preload("res://ui/fine/dress.gd").ground(dim, "desk")
	# desktop widget (like Windows 11 widgets): today, where the season stands, what comes next
	desk_widget = Kit.panel("PanelGlass")
	hd._place(desk_widget, Control.PRESET_TOP_LEFT, 24, 24, 380, 0)
	screen.add_child(desk_widget)
	var dv := VBoxContainer.new()
	dv.add_theme_constant_override("separation", Tok.SP_4)
	desk_widget.add_child(dv)
	desk_date = Kit.label("", "LabelBig")
	dv.add_child(desk_date)
	desk_stage = Kit.label("", "LabelBody")
	dv.add_child(desk_stage)
	desk_hint = Kit.label("", "LabelT2")
	desk_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	dv.add_child(desk_hint)
	# the app window: always maximised above the taskbar; the taskbar switches apps
	var win := PanelContainer.new()
	var ws: StyleBoxFlat = hd._panel_style(Tok.BG1, Tok.LINE)
	ws.set_corner_radius_all(Tok.RADIUS * 2)
	ws.set_content_margin_all(Tok.SP_12)
	ws.content_margin_top = Tok.SP_4
	win.add_theme_stylebox_override("panel", ws)
	win.set_anchors_preset(Control.PRESET_FULL_RECT)
	win.offset_left = Tok.SP_12
	win.offset_top = Tok.SP_12
	win.offset_right = -Tok.SP_12
	win.offset_bottom = -(TASKBAR_H + Tok.SP_12)
	win.visible = false
	screen.add_child(win)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", Tok.SP_8)
	win.add_child(v)
	var bar := HBoxContainer.new()                   # title bar: icon · name ········ — □ ✕
	bar.add_theme_constant_override("separation", Tok.SP_8)
	v.add_child(bar)
	win_icon = _pix(ICON % "cal", 32)
	bar.add_child(win_icon)
	var title := Kit.label("", "LabelH")
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	bar.add_child(title)
	var status := Kit.label("", "LabelT2")           # the stage (or what the page wants to say) next to the title
	status.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	status.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	status.clip_text = true
	status.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	bar.add_child(status)
	var mn := Kit.button("—", "ButtonText", func() -> void: close_window.emit())
	mn.tooltip_text = "最小化"
	mn.custom_minimum_size = Vector2(44, 32)
	bar.add_child(mn)
	var mx := Kit.button("□", "ButtonText")
	mx.disabled = true
	mx.tooltip_text = "已最大化"
	mx.custom_minimum_size = Vector2(44, 32)
	bar.add_child(mx)
	var x := Kit.button("✕", "ButtonWinClose", func() -> void: close_window.emit())
	x.tooltip_text = "关闭"
	x.custom_minimum_size = Vector2(44, 32)
	bar.add_child(x)
	var tabs := HBoxContainer.new()                  # the app's pages, as tabs under the title bar
	tabs.add_theme_constant_override("separation", Tok.SP_4)
	v.add_child(tabs)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(scroll)
	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 10)
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(body)
	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", Tok.SP_8)
	actions.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_child(actions)
	# popups close when the player clicks anywhere else
	scrim = Control.new()
	scrim.visible = false
	scrim.mouse_filter = Control.MOUSE_FILTER_STOP
	scrim.gui_input.connect(func(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and ev.pressed:
			close_popups())
	screen.add_child(_fill(scrim))
	# taskbar
	var tb := Kit.panel("PanelBar")
	tb.anchor_left = 0.0
	tb.anchor_right = 1.0
	tb.anchor_top = 1.0
	tb.anchor_bottom = 1.0
	tb.offset_top = -TASKBAR_H
	screen.add_child(tb)
	var th := HBoxContainer.new()
	th.add_theme_constant_override("separation", Tok.SP_4)
	tb.add_child(th)
	var st := _icon_btn(ICON_START, 32, "开始", func() -> void: _toggle(start_menu))
	th.add_child(st)
	var apps := HBoxContainer.new()                  # pinned apps (taskbar aligned left, a Windows 11 option)
	apps.add_theme_constant_override("separation", Tok.SP_4)
	th.add_child(apps)
	var gap := Control.new()
	gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	th.add_child(gap)
	tray_money = Kit.label("", "LabelBody")
	tray_money.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	tray_money.mouse_filter = Control.MOUSE_FILTER_PASS
	th.add_child(tray_money)
	var task := HBoxContainer.new()                  # the tray's actions: 下一件事 ▶ and the like
	task.add_theme_constant_override("separation", Tok.SP_4)
	th.add_child(task)
	var bell := _icon_btn(ICON_BELL, 32, "通知中心", func() -> void: _toggle(notif_panel))
	bell_badge = _badge()
	hd._place(bell_badge, Control.PRESET_TOP_RIGHT, -20, 0, 20, 16)
	bell.add_child(bell_badge)
	th.add_child(bell)
	var clock := Kit.label("", "LabelHint", HORIZONTAL_ALIGNMENT_RIGHT)
	clock.add_theme_color_override("font_color", Tok.T1)
	clock.custom_minimum_size = Vector2(72, 0)
	clock.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	th.add_child(clock)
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
	return {"root": bezel, "title": title, "status": status, "tabs": tabs, "scroll": scroll, "body": body, "actions": actions,
		"win": win, "icons": apps, "clock": clock, "task": task}

func _icon_btn(icon: String, px: int, tip: String, cb: Callable) -> Button:
	var b := Kit.button("", "ButtonTask", cb)
	b.tooltip_text = tip
	b.custom_minimum_size = Vector2(px + 8, px + 8)
	var t := _pix(icon, px)
	hd._place(t, Control.PRESET_CENTER, -px / 2.0, -px / 2.0, px, px)
	b.add_child(t)
	return b

## the red unread pill (hide it by setting visible = false; text is the count)
func _badge() -> Label:
	var l := Kit.label("", "LabelHint", HORIZONTAL_ALIGNMENT_CENTER)
	l.add_theme_color_override("font_color", Tok.T1)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Tok.LOSE
	sb.set_corner_radius_all(8)
	sb.content_margin_left = Tok.SP_4
	sb.content_margin_right = Tok.SP_4
	l.add_theme_stylebox_override("normal", sb)
	l.visible = false
	return l

func _build_start_menu(screen: Control) -> void:
	start_menu = Kit.panel("PanelGlass")
	start_menu.anchor_top = 1.0
	start_menu.anchor_bottom = 1.0
	start_menu.offset_left = Tok.SP_12
	start_menu.offset_right = Tok.SP_12 + 320
	start_menu.offset_bottom = -(TASKBAR_H + Tok.SP_8)
	start_menu.offset_top = start_menu.offset_bottom
	start_menu.grow_vertical = Control.GROW_DIRECTION_BEGIN
	start_menu.visible = false
	screen.add_child(start_menu)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", Tok.SP_8)
	start_menu.add_child(v)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", Tok.SP_12)
	v.add_child(head)
	head.add_child(_pix(ICON_START, 48))
	var hv := VBoxContainer.new()
	head.add_child(hv)
	start_club = Kit.label("", "LabelTitle")
	hv.add_child(start_club)
	start_sub = Kit.label("", "LabelHint")
	hv.add_child(start_sub)
	v.add_child(_hsep())
	for it in [["离开电脑，回到网咖", "room"], ["存档到槽位…", "save"], ["返回主菜单", "menu"]]:
		var b := Kit.button(str(it[0]), "ButtonText", _start_pick.bind(str(it[1])))
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		v.add_child(b)
	start_save = Kit.label("", "LabelHint")
	v.add_child(start_save)
	v.add_child(_hsep())
	var ab := Kit.button("放弃生涯并重开", "ButtonDanger", _start_pick.bind("abandon"))
	Kit.tip(ab, "这一世的进度会被放弃，回到选人。要在 2.5 秒内再点一次才会执行。")
	v.add_child(ab)

func _start_pick(id: String) -> void:
	close_popups()
	start_action.emit(id)

func _build_notif_center(screen: Control) -> void:
	notif_panel = Kit.panel("PanelGlass")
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

## pinned app on the taskbar; returns its unread badge (set text and visible)
func add_desktop_app(label: String, _icon: String, cb: Callable, id := "") -> Label:
	var key := id if id != "" else label
	var b := _icon_btn(ICON % key if id != "" else _icon, 32, label, cb)
	var bar := ColorRect.new()                       # running indicator under the icon
	bar.color = Tok.AMBER
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.visible = false
	hd._place(bar, Control.PRESET_CENTER_BOTTOM, -8, -2, 16, 2)
	b.add_child(bar)
	var badge := _badge()
	hd._place(badge, Control.PRESET_TOP_RIGHT, -20, 0, 20, 16)
	b.add_child(badge)
	pc["icons"].add_child(b)
	app_btns[key] = {"btn": b, "bar": bar}
	return badge

## which app the window shows ("" = no app: desktop, or a system page such as 选人 / 记忆空间)
func set_active_app(id: String) -> void:
	active_app = id
	for k in app_btns:
		(app_btns[k]["bar"] as ColorRect).visible = k == id and pc["win"].visible
	win_icon.texture = _tex(_app_icon(id))

func show_window(on: bool) -> void:
	pc["win"].visible = on
	desk_widget.visible = not on
	if not on:
		set_active_app("")

func set_desktop_info(date: String, stage: String, hint: String) -> void:
	desk_date.text = date
	desk_stage.text = stage
	desk_hint.text = hint

## tray: money (with the weekly net in the tooltip), pending count on the bell, the date
func set_tray(money: int, net: int, pending: int, date: String) -> void:
	tray_money.text = "资金 %s" % _thousands(money)
	if hd.app != null and hd.app.feel != null:
		hd.app.feel.cash(money, tray_money)
	tray_money.add_theme_color_override("font_color", Tok.T1 if money >= 0 else Tok.LOSE)
	tray_money.tooltip_text = "每周净收入 %+d" % net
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
	history.append({"app": app, "title": title, "body": body, "when": today.split(" ")[0] if today != "" else ""})
	if history.size() > 30:
		history.pop_front()
	_draw_history()
	if root == null or not root.visible:
		return
	if device == "pc":
		_pop(toast_box, note_card(app, title, body, cb), 3)
	else:
		_pop(banner_box, note_card(app, title, body, cb), 2)

func _pop(box: VBoxContainer, card: Control, keep: int) -> void:
	card.custom_minimum_size = Vector2(360, 0)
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

# ============================================================ phone (界面改版 2a: iOS structure)
## status bar · lock screen with notifications · home (widget + dock) · app (navigation bar + content) · home indicator
var phone_view := ""                  # "" (just picked up: the league UI decides) | lock | home | app
var ph := {}                          # the phone's parts

func _make_phone() -> Dictionary:
	var f := PanelContainer.new()
	var sb: StyleBoxFlat = hd._panel_style(Tok.BG0, Tok.LINE)
	sb.set_border_width_all(10)
	sb.set_corner_radius_all(36)
	sb.set_content_margin_all(10)
	sb.shadow_color = Tok.a(Tok.CYAN, 0.2)
	sb.shadow_size = 18
	f.add_theme_stylebox_override("panel", sb)
	f.anchor_left = 0.5
	f.anchor_right = 0.5
	f.anchor_top = 0.0
	f.anchor_bottom = 1.0
	f.offset_left = -210
	f.offset_right = 210
	f.offset_top = 12
	f.offset_bottom = -12
	root.add_child(f)
	var screen := Control.new()
	screen.clip_contents = true
	f.add_child(screen)
	var wall := _pix("res://art/m3/wallpaper.png", 0)
	wall.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	screen.add_child(_fill(wall))
	var dim := ColorRect.new()
	dim.color = Tok.a(Tok.BG0, 0.6)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	screen.add_child(_fill(dim))
	var app_bg := ColorRect.new()                    # apps sit on a plain background, not the wallpaper
	app_bg.color = Tok.BG0
	app_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	screen.add_child(_fill(app_bg))
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", Tok.SP_4)
	_fill(v)
	v.offset_left = Tok.SP_12
	v.offset_right = -Tok.SP_12
	v.offset_top = Tok.SP_4
	screen.add_child(v)
	# status bar: date on the left, signal and battery on the right
	var sbar := HBoxContainer.new()
	sbar.add_theme_constant_override("separation", Tok.SP_8)
	sbar.custom_minimum_size = Vector2(0, 24)
	v.add_child(sbar)
	var sdate := Kit.label("", "LabelHint")
	sdate.add_theme_color_override("font_color", Tok.T1)
	sdate.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sbar.add_child(sdate)
	var sig := HBoxContainer.new()
	sig.add_theme_constant_override("separation", 2)
	sig.alignment = BoxContainer.ALIGNMENT_END
	for i in 4:
		var r := ColorRect.new()
		r.color = Tok.T1
		r.custom_minimum_size = Vector2(3, 4 + i * 3)
		r.size_flags_vertical = Control.SIZE_SHRINK_END
		r.mouse_filter = Control.MOUSE_FILTER_IGNORE
		sig.add_child(r)
	sbar.add_child(sig)
	var batt := Kit.bar(100.0, 100.0)
	batt.custom_minimum_size = Vector2(26, 12)
	batt.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	sbar.add_child(batt)
	var bpct := Kit.label("", "LabelHint")
	bpct.add_theme_color_override("font_color", Tok.T1)
	sbar.add_child(bpct)
	var stack := Control.new()
	stack.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(stack)
	# lock screen
	var lock := VBoxContainer.new()
	lock.add_theme_constant_override("separation", Tok.SP_8)
	lock.mouse_filter = Control.MOUSE_FILTER_STOP
	lock.gui_input.connect(func(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
			phone_show("home"))
	stack.add_child(_fill(lock))
	lock.add_child(Kit.spacer(Tok.SP_32))
	var lk_week := Kit.label("", "LabelBig", HORIZONTAL_ALIGNMENT_CENTER)
	lk_week.add_theme_color_override("font_color", Tok.T1)
	lock.add_child(lk_week)
	var lk_date := Kit.label("", "LabelBody", HORIZONTAL_ALIGNMENT_CENTER)
	lock.add_child(lk_date)
	lock.add_child(Kit.spacer(Tok.SP_24))
	var lk_list := VBoxContainer.new()
	lk_list.add_theme_constant_override("separation", Tok.SP_8)
	lock.add_child(lk_list)
	var lk_gap := Control.new()
	lk_gap.size_flags_vertical = Control.SIZE_EXPAND_FILL
	lk_gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lock.add_child(lk_gap)
	lock.add_child(Kit.label("轻点空白处解锁", "LabelHint", HORIZONTAL_ALIGNMENT_CENTER))
	# home: a widget, then the dock
	var home := VBoxContainer.new()
	home.add_theme_constant_override("separation", Tok.SP_12)
	home.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stack.add_child(_fill(home))
	home.add_child(Kit.spacer(Tok.SP_8))
	var wid := Kit.panel("PanelCard")
	home.add_child(wid)
	var wv := VBoxContainer.new()
	wv.add_theme_constant_override("separation", Tok.SP_4)
	wid.add_child(wv)
	var hm_head := Kit.label("", "LabelHint")
	wv.add_child(hm_head)
	var hm_main := Kit.label("", "LabelH")
	hm_main.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	wv.add_child(hm_main)
	var hm_sub := Kit.label("", "LabelT2")
	hm_sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	wv.add_child(hm_sub)
	var hm_gap := Control.new()
	hm_gap.size_flags_vertical = Control.SIZE_EXPAND_FILL
	hm_gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	home.add_child(hm_gap)
	var dock := Kit.panel("PanelGlass")
	home.add_child(dock)
	var dock_row := HBoxContainer.new()
	dock_row.alignment = BoxContainer.ALIGNMENT_CENTER
	dock_row.add_theme_constant_override("separation", Tok.SP_8)
	dock.add_child(dock_row)
	# app: navigation bar (‹ 主屏 · title), content
	var app := VBoxContainer.new()
	app.add_theme_constant_override("separation", Tok.SP_8)
	stack.add_child(_fill(app))
	var nav := HBoxContainer.new()
	app.add_child(nav)
	var back := Kit.button("‹ 主屏", "ButtonText", phone_show.bind("home"))
	back.custom_minimum_size = Vector2(76, 32)
	nav.add_child(back)
	var title := Kit.label("", "LabelH", HORIZONTAL_ALIGNMENT_CENTER)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	nav.add_child(title)
	var nav_pad := Control.new()
	nav_pad.custom_minimum_size = Vector2(76, 0)
	nav.add_child(nav_pad)
	app.add_child(_hsep())
	var status := Kit.label("", "LabelT2")
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	app.add_child(status)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	app.add_child(scroll)
	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 6)
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(body)
	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", Tok.SP_8)
	actions.alignment = BoxContainer.ALIGNMENT_CENTER
	app.add_child(actions)
	var tabs := HBoxContainer.new()                  # kept for the page builders; a phone app has one page
	tabs.visible = false
	app.add_child(tabs)
	# home indicator: back to the home screen from an app; put the phone down from home / lock
	var ind := Kit.button("", "ButtonText", func() -> void:
		if phone_view == "app":
			phone_show("home")
		else:
			set_device("room"))
	ind.custom_minimum_size = Vector2(0, 22)
	ind.tooltip_text = "回主屏 / 放下手机"
	var pill := ColorRect.new()
	pill.color = Tok.a(Tok.T1, 0.7)
	pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hd._place(pill, Control.PRESET_CENTER, -60, -2, 120, 5)
	ind.add_child(pill)
	v.add_child(ind)
	ph = {"wall": wall, "dim": dim, "app_bg": app_bg, "date": sdate, "batt": batt, "bpct": bpct, "lock": lock, "lk_week": lk_week,
		"lk_date": lk_date, "lk_list": lk_list, "home": home, "hm_head": hm_head, "hm_main": hm_main, "hm_sub": hm_sub,
		"dock": dock_row, "app": app}
	return {"root": f, "title": title, "status": status, "tabs": tabs, "scroll": scroll, "body": body, "actions": actions, "ground": app_bg}

func phone_show(view: String) -> void:
	phone_view = view
	if ph.is_empty():
		return
	(ph["lock"] as Control).visible = view == "lock"
	(ph["home"] as Control).visible = view == "home"
	(ph["app"] as Control).visible = view == "app"
	(ph["app_bg"] as Control).visible = view == "app"
	if view != "app" and device == "phone":
		device_changed.emit("phone")      # lets the league UI fill the lock / home screen

## an app on the phone's dock (64 px = the 32 px icon at x2); returns its badge
func add_phone_app(id: String, label: String, icon: String, cb: Callable) -> Label:
	var b := Kit.button("", "ButtonTask", cb)
	b.custom_minimum_size = Vector2(80, 92)
	var v := VBoxContainer.new()
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(_fill(v))
	var t := _pix(icon, 64)
	t.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(t)
	v.add_child(Kit.label(label, "LabelHint", HORIZONTAL_ALIGNMENT_CENTER))
	var badge := _badge()
	hd._place(badge, Control.PRESET_TOP_RIGHT, -24, 2, 20, 16)
	b.add_child(badge)
	b.set_meta("app", id)
	(ph["dock"] as HBoxContainer).add_child(b)
	return badge

func set_phone_status(date: String, battery: int) -> void:
	(ph["date"] as Label).text = date
	(ph["batt"] as ProgressBar).value = battery
	(ph["batt"] as ProgressBar).theme_type_variation = "BarDanger" if battery <= 20 else ""
	(ph["bpct"] as Label).text = "%d%%" % battery
	var parts := date.split(" ")
	(ph["lk_week"] as Label).text = parts[parts.size() - 1] if parts.size() > 0 else ""
	(ph["lk_date"] as Label).text = parts[0] if parts.size() > 0 else ""

## lock-screen notifications: [{app, title, body, cb}]
func set_phone_lock(items: Array) -> void:
	var l: VBoxContainer = ph["lk_list"]
	for n in l.get_children():
		n.queue_free()
	for it in items.slice(0, 5):
		l.add_child(note_card(str(it.get("app", "")), str(it.get("title", "")), str(it.get("body", "")), it.get("cb", Callable()), "现在"))
	if items.size() > 5:
		l.add_child(Kit.label("还有 %d 条通知" % (items.size() - 5), "LabelHint", HORIZONTAL_ALIGNMENT_CENTER))

func set_phone_home(head: String, main: String, sub: String) -> void:
	(ph["hm_head"] as Label).text = head
	(ph["hm_main"] as Label).text = main
	(ph["hm_sub"] as Label).text = sub

func add_app(frame: Dictionary, label: String, cb: Callable, w := 80.0) -> Button:
	var b: Button = shp._small_btn(label, w)
	b.pressed.connect(cb)
	frame["tabs"].add_child(b)
	return b

func set_device(dev: String) -> void:
	device = dev
	if pc.is_empty():
		return
	close_popups()
	if dev != "phone":
		phone_view = ""
	pc["root"].visible = dev == "pc"
	phone["root"].visible = dev == "phone"
	room.modulate = Color.WHITE if dev == "room" else Tok.MOD_DIM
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
	room_info.text = info_bb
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
	# phone scenes: a chat window in the middle
	chat_box = PanelContainer.new()
	var sb: StyleBoxFlat = hd._panel_style(Tok.a(Tok.BG0, 0.98), Tok.LINE)
	sb.set_border_width_all(12)
	sb.set_corner_radius_all(28)
	sb.set_content_margin_all(16)
	chat_box.add_theme_stylebox_override("panel", sb)
	chat_box.anchor_left = 0.5
	chat_box.anchor_right = 0.5
	chat_box.anchor_top = 0.0
	chat_box.anchor_bottom = 1.0
	chat_box.offset_left = -230
	chat_box.offset_right = 230
	chat_box.offset_top = 14
	chat_box.offset_bottom = -14
	chat_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cg.add_child(chat_box)
	var cv := VBoxContainer.new()
	cv.add_theme_constant_override("separation", 8)
	cv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	chat_box.add_child(cv)
	chat_scroll = ScrollContainer.new()
	chat_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	chat_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	cv.add_child(chat_scroll)
	chat_list = VBoxContainer.new()
	chat_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	chat_list.add_theme_constant_override("separation", 8)
	chat_scroll.add_child(chat_list)
	chat_btns = VBoxContainer.new()
	chat_btns.add_theme_constant_override("separation", 6)
	cv.add_child(chat_btns)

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
	if is_chat and on_pc:
		cg_bg.texture = load("res://art/m3/wallpaper.png")
	cg_bg.modulate = Tok.MOD_DIM2 if is_chat else Color.WHITE
	cg_title.text = (("飞讯 · " if on_pc else "手机 · ") if is_chat else "") + str(desc.get("title", ""))
	cg_box.visible = not is_chat
	chat_box.visible = is_chat
	for n in chat_list.get_children():
		n.queue_free()
	cg.visible = true
	_show_beat()

## phone chats in a phone; on the PC the same chat opens in the desktop chat app's window
func _style_chat(on_pc: bool) -> void:
	var sb: StyleBoxFlat = hd._panel_style(Tok.a(Tok.BG0, 0.98), Tok.LINE if not on_pc else Tok.CYAN)
	sb.set_border_width_all(12 if not on_pc else 3)
	sb.set_corner_radius_all(28 if not on_pc else 18)
	sb.set_content_margin_all(16)
	chat_box.add_theme_stylebox_override("panel", sb)
	var half: float = 230.0 if not on_pc else 400.0
	chat_box.offset_left = -half
	chat_box.offset_right = half
	chat_box.offset_top = 14 if not on_pc else 60
	chat_box.offset_bottom = -14 if not on_pc else -60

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
	if _on_close.is_valid():
		_on_close.call()

func _say(b: Dictionary) -> void:
	var spk: String = str(b.get("s", ""))
	cg_name.text = str(b.get("name", ""))
	var fp: String = FACE_DIR % spk
	cg_face.texture = load(fp) if spk != "" and ResourceLoader.exists(fp) else null
	cg_face.visible = cg_face.texture != null
	cg_text.text = ("[color=#c3bbe8][i]%s[/i][/color]" % b["t"]) if spk == "" else str(b["t"])

func _chat_line(b: Dictionary) -> void:
	var spk: String = str(b.get("s", ""))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	var mine := spk == "hero_pc"
	var txt: RichTextLabel = shp._rt(16)
	txt.custom_minimum_size = Vector2(300, 0)
	txt.size_flags_horizontal = Control.SIZE_SHRINK_END if mine else Control.SIZE_SHRINK_BEGIN
	if spk == "":
		txt.text = "[center][color=#c3bbe8]%s[/color][/center]" % b["t"]
		txt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(txt)
	else:
		var bubble := PanelContainer.new()
		bubble.set_meta("bare", true)              # a bubble is not equipment: no frame (ui/fine/dress.gd)
		bubble.add_theme_stylebox_override("panel", hd._panel_style(Tok.a(Tok.LINE, 0.95) if mine else Tok.a(Tok.BG2, 0.95), Tok.a(Tok.BG0, 0)))
		var bv := VBoxContainer.new()
		if not mine and str(b.get("name", "")) != "":
			var nm: Label = hd._label(12, Tok.WARN)
			nm.text = str(b["name"])
			bv.add_child(nm)
		bv.add_child(txt)
		txt.text = str(b["t"])
		bubble.add_child(bv)
		var face := TextureRect.new()
		var fp: String = FACE_DIR % spk
		if ResourceLoader.exists(fp):
			face.texture = load(fp)
		face.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		face.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		face.custom_minimum_size = Vector2(40, 40)
		face.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		Art.round_off(face, 0.28)
		if mine:
			var pad := Control.new()
			pad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			row.add_child(pad)
			row.add_child(bubble)
			row.add_child(face)
		else:
			row.add_child(face)
			row.add_child(bubble)
	chat_list.add_child(row)
	await get_tree().process_frame
	chat_scroll.scroll_vertical = int(chat_scroll.get_v_scroll_bar().max_value)

func _add_btn(text: String, cb: Callable) -> Button:
	var b: Button = shp._small_btn(text, (chat_box.offset_right * 2.0 - 80.0) if _is_chat() else 520.0)
	b.custom_minimum_size.y = 36
	b.pressed.connect(cb)
	(chat_btns if _is_chat() else cg_btns).add_child(b)
	return b

func _hint(text: String) -> Label:
	var l: Label = hd._label(12, Tok.T2)
	l.text = text
	return l

func _clear(c: Node) -> void:
	for n in c.get_children():
		c.remove_child(n)
		n.queue_free()
