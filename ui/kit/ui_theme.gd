class_name UITheme
extends RefCounted
## Builds the project Theme from Tok. `tools/gen_theme.gd` saves it to ui/kit/neon.tres
## (project setting gui/theme/custom), so every Control inherits it; screens only choose a variant:
##   Button:  (default = secondary) ButtonPrimary / ButtonDanger / ButtonText
##   Panel:   (default = level 1)   PanelL2 / PanelFloat / PanelBar
##   Label:   (default = 14 t1)     LabelH 20 / LabelBody 16 / LabelHint 12 t3 / LabelT2 / LabelTitle pixel 24 / LabelBig pixel 36
##   Chip:    ChipOk / ChipBad / ChipWarn / ChipInfo (PanelContainer variants, put a LabelHint inside)
##   Bar:     (default cyan) BarWarn / BarDanger / BarFatigue
##   Shell:   ButtonTab / ButtonTabOn (page tabs) · ButtonTask (taskbar / dock icon) · ButtonWinClose (title-bar ×)
##            PanelGlass (taskbar, start menu, notification centre) · PanelCard (notification / widget card)

const SANS_PATH := "res://art/fonts/NotoSansSC-Medium-subset.otf"
const PIXEL_PATH := "res://art/fonts/FusionPixel-12-sc-subset.otf"

static func _box(bg: Color, border: Color, radius := Tok.RADIUS, margin := Tok.SP_8, bw := Tok.BORDER) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(bw)
	sb.set_corner_radius_all(radius)
	sb.set_content_margin_all(margin)
	sb.anti_aliasing = false   # keeps pixel edges crisp
	return sb

static func _btn(th: Theme, type: String, base: String, bg: Color, border: Color, fg: Color, hover_bg: Color, hover_border: Color) -> void:
	th.set_stylebox("normal", type, _box(bg, border, Tok.RADIUS, Tok.SP_8))
	th.set_stylebox("hover", type, _box(hover_bg, hover_border, Tok.RADIUS, Tok.SP_8))
	th.set_stylebox("pressed", type, _box(Tok.BG0, hover_border, Tok.RADIUS, Tok.SP_8))
	th.set_stylebox("focus", type, _box(Color(0, 0, 0, 0), Tok.CYAN, Tok.RADIUS, Tok.SP_8))
	# flat variants stay flat when disabled (a disabled 最大化 must not grow a box)
	th.set_stylebox("disabled", type, _box(Tok.BG1, Tok.LINE, Tok.RADIUS, Tok.SP_8) if bg.a > 0.0 else _box(bg, border, Tok.RADIUS, Tok.SP_8))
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

static func _chip(th: Theme, type: String, col: Color) -> void:
	th.set_type_variation(type, "PanelContainer")
	th.set_stylebox("panel", type, _box(Tok.a(col, 0.18), col, 2, Tok.SP_4, 1))

static func _bar(th: Theme, type: String, fill: Color) -> void:
	th.set_type_variation(type, "ProgressBar")
	th.set_stylebox("background", type, _box(Tok.BG0, Tok.LINE, 2, 0, 1))
	th.set_stylebox("fill", type, _box(fill, fill, 2, 0, 0))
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
	_btn(th, "Button", "", Tok.BG1, Tok.LINE, Tok.T1, Tok.BG2, Tok.CYAN)
	_btn(th, "ButtonPrimary", "Button", Tok.AMBER, Tok.AMBER, Tok.BG0, Tok.WARN, Tok.WARN)
	_btn(th, "ButtonDanger", "Button", Color(0, 0, 0, 0), Tok.LOSE, Tok.LOSE, Tok.a(Tok.LOSE, 0.2), Tok.LOSE)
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
	th.set_stylebox("panel", "PanelContainer", _box(Tok.BG1, Tok.LINE))
	th.set_stylebox("panel", "Panel", _box(Tok.BG1, Tok.LINE))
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
	var gl := _box(Tok.a(Tok.BG1, 0.96), Tok.LINE, Tok.RADIUS * 2, Tok.SP_12, 1)
	gl.shadow_color = Color(0, 0, 0, 0.45)
	gl.shadow_size = 12
	th.set_stylebox("panel", "PanelGlass", gl)
	th.set_type_variation("PanelCard", "PanelContainer")
	th.set_stylebox("panel", "PanelCard", _box(Tok.a(Tok.BG2, 0.92), Tok.a(Tok.LINE, 0.0), Tok.RADIUS * 2, Tok.SP_12, 0))

	# Chips
	_chip(th, "ChipOk", Tok.WIN)
	_chip(th, "ChipBad", Tok.LOSE)
	_chip(th, "ChipWarn", Tok.WARN)
	_chip(th, "ChipInfo", Tok.CYAN)

	# Bars
	th.set_stylebox("background", "ProgressBar", _box(Tok.BG0, Tok.LINE, 2, 0, 1))
	th.set_stylebox("fill", "ProgressBar", _box(Tok.CYAN, Tok.CYAN, 2, 0, 0))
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
	return th
