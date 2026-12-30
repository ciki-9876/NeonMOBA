extends RefCounted
## Colour schemes of the interface (新画面 only; today's look keeps the tokens of tok.gd). One scheme = the tokens of every page (Tok)
## + what the new pages need on top: the plates of the fight HUD, the stage behind the figures, the two result pages.
## Shapes, sizes and motion are the same in all of them. The arena keeps its own colours (tok_world.gd).
const UITheme := preload("res://ui/kit/ui_theme.gd")
const BASE := {"BG0": "140F2E", "BG1": "231C4A", "BG2": "332A68", "LINE": "4B4090", "T1": "F6F2FF", "T2": "C3BBE8", "T3": "958CC4", "AMBER": "FF9F43", "CYAN": "62D2FF", "PINK": "FF6FB0", "WIN": "6FE39A",
	"LOSE": "FF6F7E", "WARN": "FFD76A", "TANK": "74AEFF", "CARRY": "FF8F5E", "SUPPORT": "6FE3C0", "MEMORY": "D9B8FF", "SEL": "62D2FE", "PANEL_EDGE": "3B3178", "BTN": "4A3E8E", "BTN_EDGE": "2B2260"}
const ORDER := ["night", "day"]   # dark and light mode (GameSettings.light); 黑黄 was picked from six on 2026-12-27 (docs/design/美术样片.md); add another here to try one
## accent / on: the brush strokes and the one big button, and the words on them
## txt sub mut key: words on a panel; pale soft dim sun: words on the stage; glass: the pane; edge: the hair of light on its rim
## plate ink inks: the plates of the fight HUD and the words on them; shade: the breath of colour along the lower edge
## team / win / lose: the stage. deep mid hot = the wall, sign / sign_lo = the big flame, ray = the rays, floor + fshade = the ground,
##   vig = what the lower edge fades to, band / band_on = the title stroke, pale soft sun = words, gain = how bright the wall is
const ALL := {
	"night": {"name": "黑黄 · 夜行", "line": "黑底，只有一个亮黄。胜利页整面反转成黄底黑字", "light": false,
		"tok": {"BG0": "0C0D10", "BG1": "17181D", "BG2": "272930", "LINE": "41444E", "T1": "F8F7F1", "T2": "C6C6C0", "T3": "90918D", "AMBER": "FFD400", "CYAN": "6CC6FF", "PINK": "FF7FB4", "WIN": "7FDF93", "LOSE": "FF626A", "WARN": "FFE678",
			"TANK": "74B4FF", "CARRY": "C49BFF", "SUPPORT": "66E0B8", "SEL": "FFD401", "PANEL_EDGE": "2D2F37", "BTN": "343740", "BTN_EDGE": "1B1D22"},
		"accent": "FFD400", "on": "17140A", "glass": "121317b8", "edge": "3a3b3e", "plate": "0C0D10", "ink": "F8F7F1", "inks": "B9B9B2", "well": "2A2C33", "shade": "08080Ad0",
		"team": {"deep": "08080A", "mid": "3A3B42", "hot": "FFD400", "glow": "8E8C82", "rim": "FFF0B0", "sign": "FFD400", "sign_lo": "B88A00", "floor": "17181C", "fshade": "5A5B66", "vig": "050506"},
		"win": {"deep": "EFAE00", "mid": "FFC400", "hot": "FFE46A", "glow": "FFD84A", "fglow": "A89A66", "cta": "FFD400", "cta_on": "17140A", "sign": "FFE98A", "sign_lo": "FFCB1A", "ray": "FFE98A", "floor": "17171A", "fshade": "5A5B66", "vig": "0A0A0C", "vig_k": 0.86, "band": "17140A", "band_on": "FFD400", "score": "17140A", "score_s": "4A3C08", "gain": 1.5, "paper": ["17140A", "FFFFFF", "FFF3A0", "3A3B42"], "rim": "FFFFFF"},
		"lose": {"deep": "0B0B0E", "mid": "3C3E48", "hot": "8A8C96", "sign": "55575F", "sign_lo": "33343A", "floor": "17181C", "fshade": "5A5B66", "vig": "050506", "band": "5B5E69", "band_on": "F8F7F1"}},
	"day": {"name": "黑黄 · 白昼", "line": "亮色模式：浅灰底、近黑的字，主按钮仍是亮黄。胜利页和暗色一样整面黄", "light": true,
		"tok": {"BG0": "E6E8ED", "BG1": "F9F9FB", "BG2": "DCDFE7", "LINE": "B7BBC8", "T1": "1A1B20", "T2": "484B56", "T3": "5B5F6B", "AMBER": "876500", "CYAN": "146DBA", "PINK": "BC3A7F", "WIN": "147A3C", "LOSE": "C92F40", "WARN": "77600F",
			"TANK": "2A68C8", "CARRY": "784BCB", "SUPPORT": "0B7D63", "MEMORY": "7F4AB8", "SEL": "876501", "PANEL_EDGE": "D0D3DC", "BTN": "DFE2EA", "BTN_EDGE": "BDC1CD"},
		"accent": "FFD400", "on": "17140A", "glass": "fafafce0", "edge": "ffffff", "plate": "F9F9FB", "ink": "1A1B20", "inks": "535764", "well": "CBCFDA", "shade": "1A1B2060", "key": "876500",
		"team": {"deep": "C6CAD5", "mid": "F6F6F9", "hot": "FFD400", "glow": "FFFFFF", "sign": "FFD400", "sign_lo": "F2B800", "floor": "DADDE6", "rim": "FFFFFF", "fshade": "9699A6", "vig": "F9F9FB", "vig_k": 0.78, "gain": 1.35, "sun": "876500"},
		"win": {"deep": "EFAE00", "mid": "FFC400", "hot": "FFE46A", "glow": "FFD84A", "fglow": "A89A66", "cta": "FFD400", "cta_on": "17140A", "sign": "FFE98A", "sign_lo": "FFCB1A", "ray": "FFE98A", "floor": "17171A", "fshade": "5A5B66", "vig": "0A0A0C", "vig_k": 0.86, "band": "17140A", "band_on": "FFD400", "pale": "FFFFFF", "soft": "C6C6C0", "sun": "FFD400", "score": "17140A", "score_s": "4A3C08", "gain": 1.5, "paper": ["17140A", "FFFFFF", "FFF3A0", "3A3B42"], "rim": "FFFFFF"},
		"lose": {"deep": "5D616C", "mid": "A6A9B4", "hot": "C8CAD3", "sign": "B4B7C2", "sign_lo": "8E919E", "floor": "6F7380", "fshade": "5F6370", "vig": "23252C", "vig_k": 0.80, "band": "34363F", "band_on": "FFFFFF", "pale": "FFFFFF", "soft": "E2E4EA", "sun": "FFFFFF"}},
}

static var id := ""              # "" = today's look
static var f := {}               # the scheme in use, colours as Color
static var _full := {}

static func _cols(d: Dictionary) -> Dictionary:
	var o := {}
	for k in d:
		var v = d[k]
		o[k] = _cols(v) if v is Dictionary else Color(v) if v is String and not k in ["name", "line"] else (v as Array).map(func(x): return Color(x)) if v is Array else v
	return o

## a scheme with everything filled in that it leaves out
static func get_skin(sid: String) -> Dictionary:
	if not ALL.has(sid):
		sid = ORDER[0]
	if _full.has(sid):
		return _full[sid]
	var d := _cols(ALL[sid])
	var tk := _cols(BASE)
	tk.merge(d["tok"], true)
	d["tok"] = tk
	for q in [["pale", "T1"], ["soft", "T2"], ["dim", "T3"], ["sun", "AMBER"], ["txt", "T1"], ["sub", "T2"], ["mut", "T3"]]:
		if not d.has(q[0]):
			d[q[0]] = tk[q[1]]
	d["key"] = d.get("key", d["sun"])
	for pg in ["team", "win", "lose"]:
		var p: Dictionary = d[pg]
		var deflt := {"pale": Color("FFFFFF") if pg != "team" else d["pale"], "soft": d["soft"], "sun": d["sun"], "band": d["accent"], "band_on": d["on"], "ray": p["hot"], "vig_k": 0.80, "gain": 1.0, "glow": p["hot"], "rim": (p["hot"] as Color).lerp(Color.WHITE, 0.25), "paper": [d["accent"], Color.WHITE, d["sun"], tk["CYAN"]]}
		for k in deflt:
			if not p.has(k):
				p[k] = deflt[k]
		p["score"] = p.get("score", p["pale"])
		p["score_s"] = p.get("score_s", p["soft"])
		p["cta"] = p.get("cta", p["band"])
		p["cta_on"] = p.get("cta_on", p["band_on"])
		p["fglow"] = p.get("fglow", p["glow"])
		p["light"] = (p["mid"] as Color).get_luminance() > 0.45
		p["lit_floor"] = p["light"] and (p["floor"] as Color).get_luminance() > 0.2
	_full[sid] = d
	return d

## the scheme the settings ask for
static func wanted() -> String:
	return "" if not GameSettings.fine_art else ("day" if GameSettings.light else "night")

static func light() -> bool:
	return id != "" and bool(f.get("light", false))

static func _hex(c: Color) -> String:
	return Color(c, 1.0).to_html(false)

## a colour of the arena palette as the page has it now (what the match hands to the HUD)
static func now(c: Color) -> Color:
	if id == "":
		return c
	var h := _hex(c)
	for k in BASE:
		if str(BASE[k]).to_lower() == h:
			return Color((f["tok"] as Dictionary)[k], c.a)
	return c

## switch to a scheme ("" = today's look). Pages that are already built are repainted: every colour that was a token becomes the new one
static func use(sid: String, tree: SceneTree = null) -> void:
	if sid == id:
		return
	var was := Tok.table()
	id = sid if sid == "" or ALL.has(sid) else ORDER[0]
	f = get_skin(id) if id != "" else {}
	Tok.use(f["tok"] if id != "" else _cols(BASE))
	Tok.ACC = f["accent"] if id != "" else Tok.AMBER
	Tok.ON = f["on"] if id != "" else Tok.BG0
	var th: Theme = ThemeDB.get_project_theme()
	if th != null:
		th.merge_with(UITheme.build(Tok.sans, Tok.pixel))
	if tree == null:
		return
	var to := Tok.table()
	var map := {}
	for k in was:
		map[_hex(was[k])] = to[k]
		map[_hex(Tok.edge(was[k]))] = Tok.edge(to[k])
	_paint(tree.root, map)
	for w in tree.get_nodes_in_group("skin_wall"):      # the wallpaper of the PC keeps its own colours: hardly visible in a scheme
		(w as ColorRect).color.a = 0.55 if id == "" else 0.88

const FC := ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_disabled_color", "font_outline_color", "default_color"]
const SB := ["panel", "normal", "hover", "pressed", "focus", "disabled", "background", "fill"]
static func _paint(n: Node, map: Dictionary) -> void:
	if n is Control:
		var c := n as Control
		for k in FC:
			if c.has_theme_color_override(k):
				var v: Color = c.get_theme_color(k)
				if map.has(_hex(v)):
					c.add_theme_color_override(k, Color(map[_hex(v)], v.a))
		for k in SB:
			if c.has_theme_stylebox_override(k):
				var s := c.get_theme_stylebox(k) as StyleBoxFlat
				if s != null and (map.has(_hex(s.bg_color)) or map.has(_hex(s.border_color))):
					s = s.duplicate()
					if map.has(_hex(s.bg_color)): s.bg_color = Color(map[_hex(s.bg_color)], s.bg_color.a)
					if map.has(_hex(s.border_color)): s.border_color = Color(map[_hex(s.border_color)], s.border_color.a)
					c.add_theme_stylebox_override(k, s)
		if c is Label and (c as Label).label_settings != null and not c.has_meta("arena"):
			var ls := (c as Label).label_settings
			if map.has(_hex(ls.font_color)):
				ls.font_color = Color(map[_hex(ls.font_color)], ls.font_color.a)
				ls.outline_color = Tok.outline(ls.font_color)
		if c is TextureRect and c.has_meta("gl") and map.has(_hex(c.modulate)):
			c.modulate = Color(map[_hex(c.modulate)], c.modulate.a)
		if c is ColorRect and map.has(_hex((c as ColorRect).color)):
			(c as ColorRect).color = Color(map[_hex((c as ColorRect).color)], (c as ColorRect).color.a)
	if n is CanvasItem:
		(n as CanvasItem).queue_redraw()
	for ch in n.get_children(true):
		_paint(ch, map)
