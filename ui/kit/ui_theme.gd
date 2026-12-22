class_name UITheme
extends RefCounted
## Builds the project Theme from Tok. `tools/gen_theme.gd` saves it to ui/kit/neon.tres
## (project setting gui/theme/custom), so every Control inherits it; screens only choose a variant:
##   Button:  (default = secondary) ButtonPrimary / ButtonDanger / ButtonText
##   Panel:   (default = level 1)   PanelL2 / PanelFloat / PanelBar
##   Label:   (default = 14 t1)     LabelH 20 / LabelBody 16 / LabelHint 12 t3 / LabelT2 / LabelTitle display 24 / LabelBig display 36
##   Chip:    ChipOk / ChipBad / ChipWarn / ChipInfo (PanelContainer variants, put a LabelHint inside)
##   Bar:     (default cyan) BarWarn / BarDanger / BarFatigue
##   Shell:   ButtonTab / ButtonTabOn (page tabs) · ButtonTask (taskbar / dock icon) · ButtonWinClose (title-bar ×)
##            PanelGlass (taskbar, start menu, notification centre) · PanelCard (notification / widget card)

const SANS_PATH := "res://art/fonts/RHRounded-Medium-subset.ttf"
const PIXEL_PATH := "res://art/fonts/RHRounded-Heavy-subset.ttf"

## secondary buttons: a lighter purple block
const PANEL_EDGE := Color("#3B3178")
const BTN := Color("#4A3E8E")
const BTN_EDGE := Color("#2B2260")

static func _box(bg: Color, border: Color, radius := Tok.RADIUS, margin := Tok.SP_8, bw := Tok.BORDER) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(bw)
	sb.set_corner_radius_all(radius)
	sb.set_content_margin_all(margin)
	sb.anti_aliasing = true
	sb.corner_detail = 8
	return sb

## a toy block: the box with a thick, darker lower edge (press = the edge sinks)
static func block(bg: Color, border: Color, radius := Tok.RADIUS, margin := Tok.SP_8, edge := Tok.EDGE, bw := Tok.BORDER) -> StyleBoxFlat:
	var sb := _box(bg, border, radius, margin, bw)
	sb.border_width_bottom = bw + edge
	sb.content_margin_bottom = margin + edge - 1
	return sb

static func _btn(th: Theme, type: String, base: String, bg: Color, border: Color, fg: Color, hover_bg: Color, hover_border: Color) -> void:
	var flat: bool = bg.a <= 0.0 and border.a <= 0.0          # text / tab / icon buttons have no body
	var n: StyleBoxFlat = _box(bg, border, Tok.RADIUS, Tok.SP_8, 0) if flat else block(bg, border, Tok.RADIUS, Tok.SP_8)
	var h: StyleBoxFlat = _box(hover_bg, hover_border, Tok.RADIUS, Tok.SP_8, 0) if flat else block(hover_bg, hover_border, Tok.RADIUS, Tok.SP_8)
	var p: StyleBoxFlat = h.duplicate()
	if not flat:                                               # pressed: the block sinks into its edge
		p.border_width_bottom = Tok.BORDER
		p.expand_margin_top = -(Tok.EDGE - 1)
		p.content_margin_top = Tok.SP_8 + Tok.EDGE - 1
		p.content_margin_bottom = Tok.SP_8
	else:
		p.bg_color = Tok.a(Tok.BG0, 0.6)
	th.set_stylebox("normal", type, n)
	th.set_stylebox("hover", type, h)
	th.set_stylebox("pressed", type, p)
	th.set_stylebox("focus", type, _box(Color(0, 0, 0, 0), Tok.CYAN, Tok.RADIUS, Tok.SP_8))
	# flat variants stay flat when disabled (a disabled 最大化 must not grow a box)
	th.set_stylebox("disabled", type, n.duplicate() if flat else _box(Tok.a(Tok.BG0, 0.55), Tok.a(Tok.LINE, 0.6), Tok.RADIUS, Tok.SP_8))
	th.set_color("font_color", type, fg)
	th.set_color("font_hover_color", type, fg)
	th.set_color("font_pressed_color", type, fg)
	th.set_color("font_focus_color", type, fg)
	th.set_color("font_disabled_color", type, Tok.T3)
	th.set_font_size("font_size", type, Tok.TX_14)
	if base != "":
		th.set_type_variation(type, base)

static func _label(th: Theme, type: String, size: int, col: Color, font: Font = null) -> void:
	th.set_type_variation(type, "Label")
	th.set_font_size("font_size", type, size)
	th.set_color("font_color", type, col)
	if font != null:
		th.set_font("font", type, font)

static func _chipbox(col: Color) -> StyleBoxFlat:
	var sb := _box(Tok.a(col, 0.2), Tok.a(col, 0.75), Tok.RADIUS_S, Tok.SP_4, 1)
	sb.content_margin_left = Tok.SP_8
	sb.content_margin_right = Tok.SP_8
	sb.content_margin_top = 1
	sb.content_margin_bottom = 2
	return sb

static func _chip(th: Theme, type: String, col: Color) -> void:
	th.set_type_variation(type, "PanelContainer")
	th.set_stylebox("panel", type, _chipbox(col))

static func _bar(th: Theme, type: String, fill: Color) -> void:
	th.set_type_variation(type, "ProgressBar")
	th.set_stylebox("background", type, _box(Tok.BG0, Tok.a(Tok.LINE, 0.7), 5, 0, 1))
	th.set_stylebox("fill", type, _box(fill, fill, 5, 0, 0))
	th.set_font_size("font_size", type, Tok.TX_12)
	th.set_color("font_color", type, Tok.T1)

static func build(sans: Font = null, pixel: Font = null) -> Theme:
	var th := Theme.new()
	if sans != null:
		th.default_font = sans
	th.default_font_size = Tok.TX_14

	# Labels
	th.set_font_size("font_size", "Label", Tok.TX_14)
	th.set_color("font_color", "Label", Tok.T1)
	_label(th, "LabelH", Tok.TX_20, Tok.T1)
	_label(th, "LabelBody", Tok.TX_16, Tok.T1)
	_label(th, "LabelT2", Tok.TX_14, Tok.T2)
	_label(th, "LabelHint", Tok.TX_12, Tok.T3)
	_label(th, "LabelTitle", Tok.PX_24, Tok.T1, pixel)
	_label(th, "LabelBig", Tok.PX_36, Tok.AMBER, pixel)

	# Buttons: secondary (default) / primary / danger / text
	_btn(th, "Button", "", BTN, BTN_EDGE, Tok.T1, BTN.lightened(0.12), Tok.CYAN)
	_btn(th, "ButtonPrimary", "Button", Tok.AMBER, Tok.edge(Tok.AMBER), Tok.BG0, Tok.AMBER.lightened(0.18), Tok.edge(Tok.AMBER))
	if pixel != null:
		th.set_font("font", "ButtonPrimary", pixel)
	_btn(th, "ButtonDanger", "Button", Tok.a(Tok.LOSE, 0.16), Tok.a(Tok.LOSE, 0.8), Tok.LOSE, Tok.a(Tok.LOSE, 0.3), Tok.LOSE)
	_btn(th, "ButtonText", "Button", Color(0, 0, 0, 0), Color(0, 0, 0, 0), Tok.T2, Tok.BG2, Tok.BG2)

	# Shell (2a): page tabs, taskbar icon buttons, the window's close button
	_btn(th, "ButtonTab", "Button", Color(0, 0, 0, 0), Color(0, 0, 0, 0), Tok.T2, Tok.BG2, Tok.BG2)
	var on := _box(Tok.BG2, Tok.CYAN, Tok.RADIUS, Tok.SP_8, 0)
	on.border_width_bottom = Tok.BORDER
	_btn(th, "ButtonTabOn", "Button", Tok.BG2, Tok.CYAN, Tok.T1, Tok.BG2, Tok.CYAN)
	for st in ["normal", "hover", "pressed", "focus"]:
		th.set_stylebox(st, "ButtonTabOn", on)
	_btn(th, "ButtonTask", "Button", Color(0, 0, 0, 0), Color(0, 0, 0, 0), Tok.T1, Tok.a(Tok.T1, 0.08), Tok.a(Tok.T1, 0.08))
	for st in ["normal", "hover", "pressed"]:
		var sb: StyleBoxFlat = th.get_stylebox(st, "ButtonTask")
		sb.set_content_margin_all(Tok.SP_4)
	_btn(th, "ButtonWinClose", "Button", Color(0, 0, 0, 0), Color(0, 0, 0, 0), Tok.T2, Tok.LOSE, Tok.LOSE)
	th.set_color("font_hover_color", "ButtonWinClose", Tok.T1)

	# Panels: L1 (default) / L2 (flat, no border) / float (accent border + shadow) / bar (taskbar-like strip)
	th.set_stylebox("panel", "PanelContainer", block(Tok.BG1, PANEL_EDGE, 16, Tok.SP_12))
	th.set_stylebox("panel", "Panel", block(Tok.BG1, PANEL_EDGE, 16, Tok.SP_12))
	th.set_type_variation("PanelL2", "PanelContainer")
	th.set_stylebox("panel", "PanelL2", _box(Tok.BG2, Tok.BG2))
	th.set_type_variation("PanelFloat", "PanelContainer")
	var fl := _box(Tok.BG1, Tok.CYAN, Tok.RADIUS, Tok.SP_12)
	fl.shadow_color = Color(0, 0, 0, 0.5)
	fl.shadow_size = 8
	th.set_stylebox("panel", "PanelFloat", fl)
	th.set_type_variation("PanelBar", "PanelContainer")
	var pb := _box(Tok.a(Tok.BG0, 0.94), Tok.LINE, 0, Tok.SP_8, 1)
	pb.content_margin_top = Tok.SP_4
	pb.content_margin_bottom = Tok.SP_4
	pb.border_width_left = 0
	pb.border_width_right = 0
	pb.border_width_bottom = 0
	th.set_stylebox("panel", "PanelBar", pb)

	th.set_type_variation("PanelGlass", "PanelContainer")
	var gl := _box(Tok.a(Tok.BG1, 0.97), Tok.LINE, 18, Tok.SP_12, 2)
	gl.shadow_color = Color(0, 0, 0, 0.45)
	gl.shadow_size = 12
	th.set_stylebox("panel", "PanelGlass", gl)
	th.set_type_variation("PanelCard", "PanelContainer")
	th.set_stylebox("panel", "PanelCard", _box(Tok.a(Tok.BG2, 0.95), Tok.a(Tok.LINE, 0.0), 16, Tok.SP_12, 0))

	# Chips
	_chip(th, "ChipOk", Tok.WIN)
	_chip(th, "ChipBad", Tok.LOSE)
	_chip(th, "ChipWarn", Tok.WARN)
	_chip(th, "ChipInfo", Tok.CYAN)

	# Bars
	th.set_stylebox("background", "ProgressBar", _box(Tok.BG0, Tok.a(Tok.LINE, 0.7), 5, 0, 1))
	th.set_stylebox("fill", "ProgressBar", _box(Tok.CYAN, Tok.CYAN, 5, 0, 0))
	_bar(th, "BarWarn", Tok.WARN)
	_bar(th, "BarDanger", Tok.LOSE)
	_bar(th, "BarFatigue", Tok.AMBER)

	# Tooltips: every rule explanation lives here
	th.set_stylebox("panel", "TooltipPanel", _box(Tok.BG2, Tok.CYAN, Tok.RADIUS, Tok.SP_8, 1))
	th.set_font_size("font_size", "TooltipLabel", Tok.TX_14)
	th.set_color("font_color", "TooltipLabel", Tok.T1)

	# Text input
	th.set_stylebox("normal", "LineEdit", _box(Tok.BG0, Tok.LINE))
	th.set_stylebox("focus", "LineEdit", _box(Tok.BG0, Tok.CYAN))
	th.set_color("font_color", "LineEdit", Tok.T1)

	# drop-downs, popups, scroll bars
	_btn(th, "OptionButton", "", Tok.BG0, Tok.LINE, Tok.T1, Tok.BG2, Tok.CYAN)
	for st in ["normal", "hover", "pressed", "disabled"]:
		var ob: StyleBoxFlat = _box(Tok.BG2 if st == "hover" else Tok.BG0, Tok.CYAN if st == "hover" else Tok.LINE, Tok.RADIUS_S, Tok.SP_8, 2)
		ob.content_margin_top = 4
		ob.content_margin_bottom = 4
		th.set_stylebox(st, "OptionButton", ob)
	var pm := _box(Tok.BG1, Tok.LINE, Tok.RADIUS, Tok.SP_8, 2)
	th.set_stylebox("panel", "PopupMenu", pm)
	th.set_stylebox("hover", "PopupMenu", _box(Tok.BG2, Tok.BG2, Tok.RADIUS_S, Tok.SP_4, 0))
	th.set_color("font_color", "PopupMenu", Tok.T1)
	th.set_font_size("font_size", "PopupMenu", Tok.TX_14)
	for sbt in ["VScrollBar", "HScrollBar"]:
		th.set_stylebox("scroll", sbt, _box(Tok.a(Tok.BG0, 0.6), Color(0, 0, 0, 0), 5, 3, 0))
		th.set_stylebox("grabber", sbt, _box(Tok.LINE, Tok.LINE, 5, 3, 0))
		th.set_stylebox("grabber_highlight", sbt, _box(Tok.T3, Tok.T3, 5, 3, 0))
		th.set_stylebox("grabber_pressed", sbt, _box(Tok.CYAN, Tok.CYAN, 5, 3, 0))
	return th
