extends RefCounted
## Colour schemes of the interface (新画面 only; today's look keeps the tokens of tok.gd). One scheme = the tokens of every page (Tok)
## + what the new pages need on top: the plates of the fight HUD, the stage behind the figures, the two result pages.
## Shapes, sizes and motion are the same in all of them. The arena keeps its own colours (tok_world.gd).
const UITheme := preload("res://ui/kit/ui_theme.gd")
const BASE := {"BG0": "140F2E", "BG1": "231C4A", "BG2": "332A68", "LINE": "4B4090", "T1": "F6F2FF", "T2": "C3BBE8", "T3": "958CC4", "AMBER": "FF9F43", "CYAN": "62D2FF", "PINK": "FF6FB0", "WIN": "6FE39A",
	"LOSE": "FF6F7E", "WARN": "FFD76A", "TANK": "74AEFF", "CARRY": "FF8F5E", "SUPPORT": "6FE3C0", "MEMORY": "D9B8FF", "SEL": "62D2FE", "PANEL_EDGE": "3B3178", "BTN": "4A3E8E", "BTN_EDGE": "2B2260"}
const ORDER := ["night", "sky", "crimson", "neon", "mint", "forest", "ember"]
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
	"sky": {"name": "浅蓝 · 晴空", "line": "白面板、深蓝字、天蓝强调。整体最轻", "light": true,
		"tok": {"BG0": "E1EEFA", "BG1": "F8FBFF", "BG2": "D6E9FA", "LINE": "A8C9E8", "T1": "12304F", "T2": "3C5E84", "T3": "6684A6", "AMBER": "1284EE", "CYAN": "1177D6", "PINK": "CF4B92", "WIN": "14966A", "LOSE": "DE3F55", "WARN": "8C7200",
			"TANK": "2A78DA", "CARRY": "8455DA", "SUPPORT": "0F9A78", "MEMORY": "8052D0", "SEL": "1284ED", "PANEL_EDGE": "C2DAF0", "BTN": "CFE4F7", "BTN_EDGE": "A0C2E2"},
		"accent": "1284EE", "on": "FFFFFF", "glass": "f8fcffdc", "edge": "ffffff", "plate": "F6FBFF", "ink": "12304F", "inks": "4D6F95", "well": "BCD3E8", "shade": "0C2A4C90",
		"team": {"deep": "4FA3EA", "mid": "BFE4FF", "hot": "FFFFFF", "sign": "4FAEF8", "sign_lo": "1E86E4", "floor": "B4DBF7", "fshade": "6E9FCC", "vig": "EDF7FF", "vig_k": 0.76, "gain": 1.35, "rim": "FFFFFF"},
		"win": {"deep": "0F6CD2", "mid": "49AEFF", "hot": "9AD6FF", "sign": "FFFFFF", "sign_lo": "8CCBFF", "ray": "D8F0FF", "floor": "2F8CE6", "fshade": "4A7FC0", "vig": "07315F", "vig_k": 0.80, "band": "FFFFFF", "band_on": "1284EE", "pale": "FFFFFF", "soft": "D8ECFF", "sun": "FFFFFF", "gain": 1.25, "paper": ["FFFFFF", "9AD6FF", "1284EE", "FFE678"], "rim": "FFFFFF"},
		"lose": {"deep": "5D7690", "mid": "A3B8CB", "hot": "C6D6E4", "sign": "B7C8D8", "sign_lo": "8DA3B8", "floor": "6F889F", "fshade": "5F7690", "vig": "233547", "vig_k": 0.80, "band": "3F5871", "band_on": "FFFFFF", "pale": "FFFFFF", "soft": "DCE6EF", "sun": "FFFFFF"}},
	"crimson": {"name": "红白 · 赤旗", "line": "白面板、墨色字、正红强调。胜利页整面红", "light": true,
		"tok": {"BG0": "F5EAEA", "BG1": "FFFDFC", "BG2": "F6DFDF", "LINE": "DDB9BC", "T1": "2A1519", "T2": "684A50", "T3": "937379", "AMBER": "D9162F", "CYAN": "2368C8", "PINK": "C9407F", "WIN": "1B8A58", "LOSE": "7E2B3A", "WARN": "8C6A00",
			"TANK": "2A68C4", "CARRY": "8247C6", "SUPPORT": "0F8C6C", "MEMORY": "7C4AC0", "SEL": "D9162E", "PANEL_EDGE": "E8CFD1", "BTN": "F1D3D5", "BTN_EDGE": "D9ABAF"},
		"accent": "D9162F", "on": "FFFFFF", "glass": "fffcfbe0", "edge": "ffffff", "plate": "FFFDFC", "ink": "2A1519", "inks": "7A5A60", "well": "DCCBCD", "shade": "2A0A1290",
		"team": {"deep": "D9C6C6", "mid": "FFFFFF", "hot": "F0485C", "glow": "FFE4E4", "sign": "D9162F", "sign_lo": "E8263E", "floor": "EFE2E2", "rim": "FFFFFF", "fshade": "B49A9E", "vig": "FFF8F6", "vig_k": 0.78, "gain": 1.45},
		"win": {"deep": "9E0A20", "mid": "E0213C", "hot": "FF6A78", "sign": "FFFFFF", "sign_lo": "FF9AA4", "ray": "FFE0E0", "floor": "A81228", "fshade": "7A2030", "vig": "3A0610", "vig_k": 0.84, "band": "FFFFFF", "band_on": "D9162F", "pale": "FFFFFF", "soft": "FFDADB", "sun": "FFFFFF", "gain": 1.2, "paper": ["FFFFFF", "FFD5D8", "FFFFFF", "FF8A96"], "rim": "FFE8E8"},
		"lose": {"deep": "4A4044", "mid": "8E8286", "hot": "B4A8AC", "sign": "A3989B", "sign_lo": "7C7175", "floor": "5F5458", "fshade": "5A4E54", "vig": "1E1517", "vig_k": 0.84, "band": "34282C", "band_on": "FFFFFF", "pale": "FFFFFF", "soft": "E6DDDF", "sun": "FFFFFF"}},
	"neon": {"name": "霓虹 · 粉紫", "line": "深紫底、热粉强调、青色点缀。和现在的场地最合，也最贴 NEON 这个名字", "light": false,
		"tok": {"BG0": "130A28", "BG1": "221242", "BG2": "351D60", "LINE": "5C3A98", "T1": "FFF4FC", "T2": "D6BEEC", "T3": "A088C6", "AMBER": "FF4FA6", "CYAN": "55DCFF", "PINK": "FFB0DE", "WIN": "6FE8A8", "LOSE": "FF6470", "WARN": "FFE688",
			"TANK": "6FB4FF", "CARRY": "C78CFF", "SUPPORT": "62E8C4", "MEMORY": "D9B8FF", "SEL": "55DCFE", "PANEL_EDGE": "3C2270", "BTN": "4B2A84", "BTN_EDGE": "281450"},
		"accent": "FF4FA6", "on": "FFFFFF", "glass": "1a0d36b0", "edge": "5a3a7a", "plate": "150B2C", "ink": "FFF4FC", "inks": "CDB4E8", "well": "3A2466", "shade": "10082ad0", "sun": "7FE6FF",
		"team": {"deep": "150938", "mid": "4A2AA8", "hot": "FF4FA6", "glow": "8A46F0", "sign": "FF4FA6", "sign_lo": "A03CF0", "rim": "FF9AD0", "floor": "24104E", "fshade": "6A54B0", "vig": "0A0420"},
		"win": {"deep": "3A128A", "mid": "D8359A", "hot": "FF8AD0", "sign": "FFC0E8", "sign_lo": "8A6CFF", "ray": "7FE6FF", "floor": "3A1478", "fshade": "6A44B0", "vig": "100630", "band": "FF4FA6", "band_on": "FFFFFF", "paper": ["FF4FA6", "55DCFF", "FFFFFF", "B48CFF"], "rim": "8FE8FF"},
		"lose": {"deep": "140C30", "mid": "43367E", "hot": "7C74C8", "sign": "5A4E9C", "sign_lo": "3A3070", "floor": "1C123E", "fshade": "5A4C9A", "vig": "0A0420", "band": "5F55A8", "band_on": "FFFFFF"}},
	"mint": {"name": "奶油 · 薄荷", "line": "米白面板、墨绿字、薄荷强调。最像玩具盒", "light": true,
		"tok": {"BG0": "EFE8D8", "BG1": "FFFBF2", "BG2": "DDF0E6", "LINE": "B7D3C6", "T1": "1C3632", "T2": "486661", "T3": "74908A", "AMBER": "078A72", "CYAN": "1F7FC4", "PINK": "CC5688", "WIN": "2B9455", "LOSE": "D8475A", "WARN": "8A7200",
			"TANK": "2F78C8", "CARRY": "8A5CCC", "SUPPORT": "0D9070", "MEMORY": "8458C0", "SEL": "078A71", "PANEL_EDGE": "DDD6C2", "BTN": "D3E9DE", "BTN_EDGE": "A6C8B9"},
		"accent": "078A72", "on": "FFFFFF", "glass": "fffcf3dc", "edge": "ffffff", "plate": "FFFCF4", "ink": "1C3632", "inks": "56756F", "well": "CBDCD2", "shade": "0A2A2690",
		"team": {"deep": "93D2BF", "mid": "FFF8E6", "hot": "3CCBAE", "sign": "12A98D", "sign_lo": "0B7F6B", "floor": "E2EBD9", "fshade": "94B5A6", "vig": "FFFAEE", "vig_k": 0.76, "gain": 1.4},
		"win": {"deep": "067A68", "mid": "2CC4A6", "hot": "A6F0DC", "sign": "FFF8E6", "sign_lo": "8FE6D0", "ray": "FFF4D8", "floor": "0F8A76", "fshade": "2A7468", "vig": "03332C", "vig_k": 0.82, "band": "FFF8E6", "band_on": "078A72", "pale": "FFFFFF", "soft": "DDF5EC", "sun": "FFF1B0", "gain": 1.2, "paper": ["FFF8E6", "FFD98A", "FFFFFF", "078A72"], "rim": "FFFBEA"},
		"lose": {"deep": "56706A", "mid": "9FB4AC", "hot": "C4D2CB", "sign": "B4C4BC", "sign_lo": "889E96", "floor": "6B847D", "fshade": "5A736C", "vig": "1F302C", "vig_k": 0.80, "band": "3C5650", "band_on": "FFFFFF", "pale": "FFFFFF", "soft": "DEE8E3", "sun": "FFFFFF"}},
	"forest": {"name": "墨绿 · 青柠", "line": "深绿底、青柠强调。偏竞技、偏硬朗", "light": false,
		"tok": {"BG0": "07160F", "BG1": "10271D", "BG2": "1C3D2F", "LINE": "33634E", "T1": "F3FBF0", "T2": "BCD5C5", "T3": "84A493", "AMBER": "C2F03A", "CYAN": "68CEFF", "PINK": "FF86B4", "WIN": "6CE096", "LOSE": "FF6E72", "WARN": "F2EC90",
			"TANK": "74B8FF", "CARRY": "C6A0FF", "SUPPORT": "5CE6C0", "SEL": "C2F03B", "PANEL_EDGE": "1F4434", "BTN": "245140", "BTN_EDGE": "0E2A1E"},
		"accent": "C2F03A", "on": "12210A", "glass": "0b2018b4", "edge": "34543f", "plate": "081911", "ink": "F3FBF0", "inks": "B4CFBE", "well": "24483A", "shade": "04100ad0",
		"team": {"deep": "07180F", "mid": "24674C", "hot": "C2F03A", "glow": "5FB07A", "sign": "B9EA32", "sign_lo": "4E9A2C", "floor": "11281D", "fshade": "4C7A64", "vig": "030B07"},
		"win": {"deep": "0C4630", "mid": "2E9A62", "hot": "C2F03A", "sign": "E4FF9A", "sign_lo": "7CC83A", "ray": "D6FA6A", "floor": "123F2C", "fshade": "4C7A64", "vig": "04140C", "band": "C2F03A", "band_on": "12210A", "paper": ["C2F03A", "FFFFFF", "6CE096", "F2EC90"], "rim": "EAFFB0"},
		"lose": {"deep": "0A1712", "mid": "3A5248", "hot": "7E988C", "sign": "4F685D", "sign_lo": "33483F", "floor": "14231C", "fshade": "546C61", "vig": "030B07", "band": "4F6A5E", "band_on": "F3FBF0"}},
	"ember": {"name": "原版 · 橙紫", "line": "上一轮样片的颜色，只留着做对比", "light": false, "tok": {},
		"accent": "FF7A30", "on": "2A1206", "glass": "0e0b26a8", "edge": "292142", "plate": "0E0A26", "ink": "FFF6EA", "inks": "CFC6EE", "well": "2A2158", "shade": "0e0a26cc", "sun": "FFCF5C", "pale": "FFF6EA", "soft": "CFC6EE", "dim": "9A90C8",
		"team": {"deep": "130F34", "mid": "3B2F92", "hot": "FF7A30", "sign": "FF8032", "sign_lo": "C74018", "floor": "1A163C", "fshade": "5A4FA0", "vig": "02010A"},
		"win": {"deep": "150F38", "mid": "4A35A8", "hot": "FF8A34", "sign": "FF9036", "sign_lo": "C7481C", "ray": "FF7626", "floor": "1C1640", "fshade": "5A4FA0", "vig": "02010A", "band": "FF7A30", "band_on": "FFF6EA", "paper": ["FF7A30", "FFD35C", "FFF6EA", "6A7CFF"], "rim": "FFA76A"},
		"lose": {"deep": "0D0F26", "mid": "28306A", "hot": "5F78D8", "sign": "5F78D8", "sign_lo": "4A3E77", "floor": "14162D", "fshade": "5A4FA0", "vig": "02010A", "band": "6F86D8", "band_on": "FFF6EA"}},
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
		if c is ColorRect and map.has(_hex((c as ColorRect).color)):
			(c as ColorRect).color = Color(map[_hex((c as ColorRect).color)], (c as ColorRect).color.a)
	if n is CanvasItem:
		(n as CanvasItem).queue_redraw()
	for ch in n.get_children(true):
		_paint(ch, map)
