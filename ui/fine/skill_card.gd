extends CanvasLayer
## What a skill does, for every skill icon in the game: the mouse rests on it and a card opens next to it.
## An icon takes part with one line:  SkillCard.on(control, hid, key)   (menus, draft, codex: the numbers of the bare hero)
##                               or:  SkillCard.live(control, key)      (the dock of a match: his numbers right now)
## The text is the kit's own (kit_*.gd tip), so it can never disagree with the rules.
const WAIT := 0.10
const W := 372.0
const KEYS := {"w": "右键", "q": "Q", "e": "E", "r": "R"}
var gm
var box: PanelContainer
var col: VBoxContainer
var icon: TextureRect
var name_l: Label
var tag_l: Label
var key_l: Label
var body_l: RichTextLabel
var stat_l: RichTextLabel
var plus_l: Label
var at: Control = null           # the icon the mouse rests on
var rest := 0.0
var shown := ""
static var _tips := {}

static func on(c: Control, hid: String, key: String) -> void:
	c.set_meta("skill", [hid, key])
	c.tooltip_text = ""
	if c.mouse_filter == Control.MOUSE_FILTER_IGNORE:
		c.mouse_filter = Control.MOUSE_FILTER_PASS

static func live(c: Control, key: String) -> void:
	on(c, "", key)

func _ready() -> void:
	layer = 95
	box = PanelContainer.new()
	box.visible = false
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.custom_minimum_size = Vector2(W, 0)
	box.set_meta("bare", true)
	add_child(box)
	col = VBoxContainer.new()
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_theme_constant_override("separation", 8)
	box.add_child(col)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 12)
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(head)
	icon = Art.rect(null, Vector2(52, 52))
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	head.add_child(icon)
	var t := VBoxContainer.new()
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	t.add_theme_constant_override("separation", 0)
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	head.add_child(t)
	name_l = _label(20)
	t.add_child(name_l)
	tag_l = _label(13)
	t.add_child(tag_l)
	key_l = _label(16)
	key_l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(key_l)
	stat_l = _rich(14)
	col.add_child(stat_l)
	body_l = _rich(14)
	col.add_child(body_l)
	plus_l = _label(12)
	plus_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	plus_l.custom_minimum_size = Vector2(W - 32, 0)
	col.add_child(plus_l)

func _label(size: int) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", size)
	if size >= 16 and Tok.pixel != null:
		l.add_theme_font_override("font", Tok.pixel)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l

func _rich(size: int) -> RichTextLabel:
	var r := RichTextLabel.new()
	r.bbcode_enabled = true
	r.fit_content = true
	r.scroll_active = false
	r.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	r.custom_minimum_size = Vector2(W - 32, 0)
	r.add_theme_font_size_override("normal_font_size", size)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r

## the icon under the mouse, null = none
func _find() -> Control:
	var c := get_viewport().gui_get_hovered_control()
	for _i in 3:
		if c == null:
			return null
		if c.has_meta("skill"):
			return c
		c = c.get_parent() as Control
	return null

func _process(d: float) -> void:
	var c := _find()
	if c != at:
		rest = WAIT * 0.6 if box.visible and c != null else 0.0       # from one icon to the next it goes on at once
		at = c
	if at == null or not is_instance_valid(at) or not at.is_visible_in_tree():
		box.visible = false
		shown = ""
		return
	rest += d
	if rest < WAIT:
		return
	var m: Array = at.get_meta("skill")
	var hid: String = str(m[0])
	var h = null
	if hid == "":
		h = gm.player if gm != null else null
		if h == null:
			box.visible = false
			return
		hid = str(h.hid)
	var text: String = str(h.kit.tip(str(m[1]))) if h != null else tip_of(gm, hid, str(m[1]))
	var sig := "%s/%s/%s" % [hid, m[1], text]
	if sig != shown:
		shown = sig
		_fill(hid, str(m[1]), text)
	box.visible = true
	box.reset_size()
	_place()

## next to the icon, above it if there is room, never over the edge of the screen
func _place() -> void:
	var r := at.get_global_rect()
	var s: Vector2 = get_viewport().get_visible_rect().size
	var p := Vector2(r.get_center().x - box.size.x * 0.5, r.position.y - box.size.y - 12.0)
	if p.y < 8.0:
		p.y = r.end.y + 12.0
		if p.y + box.size.y > s.y - 8.0:                     # no room above or below: at its side
			p = Vector2(r.position.x - box.size.x - 14.0, r.get_center().y - box.size.y * 0.5)
			if p.x < 8.0:
				p.x = r.end.x + 14.0
	box.position = Vector2(clampf(p.x, 8.0, maxf(8.0, s.x - box.size.x - 8.0)), clampf(p.y, 8.0, maxf(8.0, s.y - box.size.y - 8.0)))

func _fill(hid: String, key: String, text: String) -> void:
	var HeroesDB = load("res://heroes_db.gd")
	var def: Dictionary = HeroesDB.HEROES[hid]
	var sk: Dictionary = def["skills"][key]
	var p := parts(text)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Tok.a(Tok.BG1, 0.98)
	sb.border_color = Tok.LINE
	sb.set_border_width_all(2)
	sb.border_width_left = 6
	sb.set_corner_radius_all(10)
	sb.set_content_margin_all(14)
	sb.shadow_color = Tok.a(Color.BLACK, 0.45)
	sb.shadow_size = 14
	sb.border_color = Tok.role_color(str(def["role"]))
	box.add_theme_stylebox_override("panel", sb)
	icon.texture = gm.TEX.get(str((def.get("icons", {}) as Dictionary).get(key, ""))) if gm != null else null
	name_l.text = str(sk["name"])
	name_l.add_theme_color_override("font_color", Tok.T1)
	var passive: bool = str(sk.get("type", "")) == "passive"
	tag_l.text = str(p["tag"]) if p["tag"] != "" else ("被动" if passive else "主动")
	tag_l.add_theme_color_override("font_color", Tok.T3)
	key_l.text = "被动" if passive else str(KEYS[key])
	key_l.add_theme_color_override("font_color", Tok.BG0)
	var ks := StyleBoxFlat.new()
	ks.bg_color = Tok.T2 if passive else Tok.T1
	ks.set_corner_radius_all(7)
	ks.content_margin_left = 9
	ks.content_margin_right = 9
	ks.content_margin_top = 2
	ks.content_margin_bottom = 3
	key_l.add_theme_stylebox_override("normal", ks)
	stat_l.visible = p["stats"] != ""
	stat_l.add_theme_color_override("default_color", Tok.T3)
	stat_l.text = _strong(str(p["stats"]))
	body_l.add_theme_color_override("default_color", Tok.T2)
	body_l.text = _strong(str(p["body"]))
	var note: String = str(def.get("shard_note" if key == "w" else "scepter_note", "")) if key in ["w", "r"] else ""
	plus_l.visible = note != ""
	plus_l.text = "英雄芯片%s" % note
	plus_l.add_theme_color_override("font_color", Tok.T3)

## the numbers stand out
static func _strong(t: String) -> String:
	var re := RegEx.new()
	re.compile("[+\\-]?\\d+(?:\\.\\d+)?%?")
	return re.sub(t, "[color=#%s]$0[/color]" % Tok.T1.to_html(false), true)

## a kit text taken apart: first line "右键 名字（大招 · 主动·地点）", last line "魔法 60  冷却 8  施法距离 700", the rest in between
static func parts(text: String) -> Dictionary:
	var ls := text.split("\n", false)
	var out := {"tag": "", "stats": "", "body": ""}
	if ls.size() > 0:
		var a := ls[0].find("（")
		if a >= 0:
			out["tag"] = ls[0].substr(a + 1).trim_suffix("）")
		ls.remove_at(0)
	if ls.size() > 0 and ls[ls.size() - 1].begins_with("魔法"):
		out["stats"] = ls[ls.size() - 1].replace("魔法", "耗蓝").replace("  ", "    ")
		ls.remove_at(ls.size() - 1)
	out["body"] = "\n".join(ls)
	return out

## the text of a hero nobody plays right now: a throwaway hero asks his kit
static func tip_of(game, hid: String, key: String) -> String:
	var ck := hid + "_" + key
	if not _tips.has(ck):
		var h = load("res://hero.gd").new()
		h.setup(game, hid, 0, false)
		_tips[ck] = str(h.kit.tip(key)) if h.kit != null and h.kit.has_method("tip") else ""
		h.free()
	return _tips[ck]
