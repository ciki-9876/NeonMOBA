extends "res://ui/menu_page.gd"
## 图鉴: 英雄 (all 18, skills and combo), 装备, 地图, 人物 (people met in any life, D45), 结局 (collected across lives,
## from the memory archive).
## Reads game data only (heroes_db, items_db, maps, career, meta); nothing here changes a save.

const HeroesDB = preload("res://heroes_db.gd")
const ItemsDB = preload("res://items_db.gd")
const Maps = preload("res://game/maps.gd")
const Career = preload("res://game/league/career.gd")
const Meta = preload("res://game/league/meta.gd")
const ShopUIT = preload("res://ui/shop_ui.gd")
const Rounds = preload("res://game/rounds.gd")
const Tune = preload("res://game/tuning.gd")

const ARENA_R := 1250.0
const CORE_R := 230.0
const SKILL_KEYS := [["w", "右键"], ["q", "Q"], ["e", "E"], ["r", "R"]]

var hero_sel := ""
var item_cat := "all"
var map_sel := ""
var person_sel := ""
var _person_btns := {}
const FACE := "res://art/m3/face_%s.png"
const ROLE_ZH := {"tank": "坦克", "carry": "输出", "support": "辅助"}
var _hero_btns := {}
var _detail: VBoxContainer
var _pane: Control

func build() -> void:
	set_tabs([["hero", "英雄"], ["item", "装备"], ["map", "地图"], ["people", "人物"], ["ending", "结局"]])
	tab_id = "hero"
	_pane = Control.new()
	_pane.set_anchors_preset(Control.PRESET_FULL_RECT)
	body.add_child(_pane)

func on_open() -> void:
	show_tab(tab_id if tab_id != "" else "hero")

func on_tab(id: String) -> void:
	clear(_pane)
	match id:
		"item": _items()
		"map": _maps()
		"people": _people()
		"ending": _endings()
		_: _heroes()

# ============================================================ 英雄
func _heroes() -> void:
	var row := HBoxContainer.new()
	row.set_anchors_preset(Control.PRESET_FULL_RECT)
	row.add_theme_constant_override("separation", Tok.SP_24)
	_pane.add_child(row)
	# the roster: one row per role
	var left := VBoxContainer.new()
	left.custom_minimum_size = Vector2(6.0 * 100.0 + 5.0 * 8.0, 0)
	left.add_theme_constant_override("separation", Tok.SP_8)
	row.add_child(left)
	_hero_btns.clear()
	for role in ["tank", "carry", "support"]:
		var rl := Kit.label(str(HeroesDB.ROLE_NAMES[role]), "LabelT2")
		rl.add_theme_color_override("font_color", Tok.role_color(role))
		left.add_child(rl)
		var grid := HBoxContainer.new()
		grid.add_theme_constant_override("separation", 8)
		left.add_child(grid)
		for hid in HeroesDB.ORDER:
			if str(HeroesDB.HEROES[hid]["role"]) != role:
				continue
			var b := Button.new()
			b.custom_minimum_size = Vector2(100, 116)
			b.focus_mode = Control.FOCUS_NONE
			b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
			b.pressed.connect(_pick_hero.bind(str(hid)))
			var v := VBoxContainer.new()
			v.set_anchors_preset(Control.PRESET_FULL_RECT)
			v.mouse_filter = Control.MOUSE_FILTER_IGNORE
			v.alignment = BoxContainer.ALIGNMENT_CENTER
			v.add_theme_constant_override("separation", 2)
			v.add_child(hero_portrait(mnu.gm, str(hid), 72))
			var nm := Kit.label(str(HeroesDB.HEROES[hid]["short"]), "", HORIZONTAL_ALIGNMENT_CENTER)
			v.add_child(nm)
			b.add_child(v)
			grid.add_child(b)
			_hero_btns[str(hid)] = b
	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	row.add_child(scroll)
	_detail = VBoxContainer.new()
	_detail.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_detail.add_theme_constant_override("separation", Tok.SP_8)
	scroll.add_child(_detail)
	_pick_hero(hero_sel if HeroesDB.HEROES.has(hero_sel) else str(HeroesDB.ORDER[0]))

func _pick_hero(hid: String) -> void:
	hero_sel = hid
	for k in _hero_btns:
		(_hero_btns[k] as Button).theme_type_variation = "ButtonTabOn" if str(k) == hid else ""
	clear(_detail)
	var def: Dictionary = HeroesDB.HEROES[hid]
	var role: String = str(def["role"])
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", Tok.SP_16)
	_detail.add_child(head)
	var frame := PanelContainer.new()
	frame.theme_type_variation = "PanelL2"
	frame.add_child(hero_portrait(mnu.gm, hid, 112))
	head.add_child(frame)
	var info := VBoxContainer.new()
	info.add_theme_constant_override("separation", Tok.SP_4)
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(info)
	var nm := Kit.label(str(def["name"]), "LabelTitle")
	nm.add_theme_color_override("font_color", Tok.role_color(role))
	info.add_child(nm)
	info.add_child(Kit.label("%s · %s" % [HeroesDB.ROLE_NAMES[role], str(def.get("title", ""))], "LabelBody"))
	var melee: bool = bool(def.get("melee", false))
	info.add_child(Kit.label("%s · 攻击距离 %d · 视野 %d" % ["近战" if melee else "远程", int(float(def.get("range", 0))), int(float(def.get("vision", 0)))], "LabelHint"))
	_detail.add_child(text(str(def.get("blurb", "")), "LabelBody"))
	var combo: String = str(def.get("combo", ""))
	if combo != "":
		var cp := Kit.panel("PanelL2")
		cp.add_child(text("连招  " + combo, "LabelT2"))
		_detail.add_child(cp)
	var icons: Dictionary = def.get("icons", {})
	for sk in SKILL_KEYS:
		var key: String = sk[0]
		var skill: Dictionary = def.get("skills", {}).get(key, {})
		var line := HBoxContainer.new()
		line.add_theme_constant_override("separation", Tok.SP_12)
		_detail.add_child(line)
		var ico := TextureRect.new()
		var tk: String = str(icons.get(key, ""))
		if mnu.gm.TEX.has(tk):
			ico.texture = mnu.gm.TEX[tk]
		ico.custom_minimum_size = Vector2(48, 48)
		ico.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ico.stretch_mode = TextureRect.STRETCH_SCALE
		ico.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		ico.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		line.add_child(ico)
		var t: String = _kit_tip(hid, key, str(skill.get("name", "")))
		line.add_child(text(t, "LabelT2"))
	var build_ids: Array = def.get("build", [])
	if not build_ids.is_empty():
		var names := []
		for id in build_ids:
			names.append(str(ItemsDB.DB[id]["name"]) if ItemsDB.DB.has(id) else str(id))
		_detail.add_child(text("AI 的出装思路：" + " → ".join(PackedStringArray(names)), "LabelHint"))

## the kit writes the text from the skill data, so a throwaway hero asks for it
var _tip_cache := {}

func _kit_tip(hid: String, key: String, fallback: String) -> String:
	var ck := hid + "_" + key
	if _tip_cache.has(ck):
		return _tip_cache[ck]
	var out := fallback
	var h = load("res://hero.gd").new()
	h.setup(mnu.gm, hid, 0, false)
	if h.kit != null and h.kit.has_method("tip"):
		out = str(h.kit.tip(key))
	h.free()
	_tip_cache[ck] = out
	return out

# ============================================================ 装备
func _items() -> void:
	var col := VBoxContainer.new()
	col.set_anchors_preset(Control.PRESET_FULL_RECT)
	col.add_theme_constant_override("separation", Tok.SP_12)
	_pane.add_child(col)
	var chips := HBoxContainer.new()
	chips.add_theme_constant_override("separation", Tok.SP_4)
	col.add_child(chips)
	for c in [["all", "全部"], ["basic", "基础"], ["advanced", "进阶"], ["ultimate", "终极"], ["upgrade", "英雄强化"]]:
		chips.add_child(Kit.button(str(c[1]), "ButtonTabOn" if item_cat == str(c[0]) else "ButtonTab", _set_item_cat.bind(str(c[0]))))
	chips.add_child(Kit.label("  回合开局的购买阶段按 B 打开商店；进阶和终极装备由低一级的装备合成", "LabelHint"))
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	col.add_child(scroll)
	var grid := GridContainer.new()
	grid.columns = 3
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", Tok.SP_12)
	grid.add_theme_constant_override("v_separation", Tok.SP_12)
	scroll.add_child(grid)
	for id in ItemsDB.ORDER:
		var it: Dictionary = ItemsDB.DB[id]
		if item_cat != "all" and str(it["cat"]) != item_cat:
			continue
		grid.add_child(_item_card(str(id), it))

func _set_item_cat(c: String) -> void:
	item_cat = c
	on_tab("item")

func _item_card(id: String, it: Dictionary) -> Control:
	var pn := Kit.panel()
	pn.custom_minimum_size = Vector2(360, 0)
	pn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", Tok.SP_12)
	pn.add_child(h)
	var ico := TextureRect.new()
	if mnu.gm.TEX.has("it_" + id):
		ico.texture = mnu.gm.TEX["it_" + id]
	ico.custom_minimum_size = Vector2(48, 48)
	ico.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ico.stretch_mode = TextureRect.STRETCH_SCALE
	ico.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	ico.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	h.add_child(ico)
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 2)
	h.add_child(v)
	var top := HBoxContainer.new()
	v.add_child(top)
	var nm := Kit.label(str(it["name"]), "LabelBody")
	nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(nm)
	var cost := Kit.label("%d 金" % int(it["cost"]), "LabelBody", HORIZONTAL_ALIGNMENT_RIGHT)
	cost.add_theme_color_override("font_color", Tok.WARN)
	top.add_child(cost)
	v.add_child(Kit.label("%s · %s" % [ShopUIT.CAT_NAMES.get(it["cat"], ""), ItemsDB.KINDS.get(it["kind"], "")], "LabelHint"))
	var st := _stat_text(it)
	if st != "":
		v.add_child(text(st, "LabelT2"))
	if str(it["note"]) != "":
		var nl := text("被动：" + str(it["note"]), "LabelT2")
		nl.add_theme_color_override("font_color", Tok.SUPPORT)
		v.add_child(nl)
	var comps: Array = it["comps"]
	if not comps.is_empty():
		var names := []
		for c in comps:
			names.append(str(ItemsDB.DB[c]["name"]))
		v.add_child(text("合成：%s（另付 %d 金）" % [" + ".join(PackedStringArray(names)), int(it["recipe"])], "LabelHint"))
	return pn

static func _num(v: float) -> String:
	return str(int(v)) if absf(v - roundf(v)) < 0.01 else ("%.2f" % v).rstrip("0")

static func _stat_text(it: Dictionary) -> String:
	var parts := []
	var stv: Dictionary = it["stats"]
	for k in stv:
		var nm: String = ShopUIT.STAT_NAMES.get(k, k)
		var amount := float(stv[k])
		if k == "atk":
			amount *= Tune.ATTACK_DAMAGE_MULT
		elif k == "as":
			amount *= Tune.ATTACK_SPEED_MULT
		parts.append(("+%s%s" if nm.begins_with("%") else "+%s %s") % [_num(amount), nm])
	return "   ".join(PackedStringArray(parts))

# ============================================================ 地图
func _maps() -> void:
	if map_sel == "" or not Maps.MAPS.has(map_sel):
		map_sel = str(Maps.ORDER[0])
	var row := HBoxContainer.new()
	row.set_anchors_preset(Control.PRESET_FULL_RECT)
	row.add_theme_constant_override("separation", Tok.SP_24)
	_pane.add_child(row)
	var list := VBoxContainer.new()
	list.custom_minimum_size = Vector2(260, 0)
	list.add_theme_constant_override("separation", Tok.SP_8)
	row.add_child(list)
	for mid in Maps.ORDER:
		var b := Kit.button(str(Maps.MAPS[mid]["name"]), "ButtonTabOn" if str(mid) == map_sel else "", _pick_map.bind(str(mid)))
		b.custom_minimum_size = Vector2(260, 44)
		list.add_child(b)
	var mid: String = map_sel
	var def: Dictionary = Maps.MAPS[mid]
	var th := MapThumb.new()
	th.def = def
	th.mid = map_sel
	th.custom_minimum_size = Vector2(400, 400)
	row.add_child(th)
	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.add_theme_constant_override("separation", Tok.SP_8)
	row.add_child(info)
	info.add_child(Kit.label(str(def["name"]), "LabelTitle"))
	info.add_child(text(str(def["desc"]), "LabelBody"))
	info.add_child(Kit.spacer(Tok.SP_8))
	var ob = Rounds.MECHANICS[str(def.get("mechanic", "core"))].new()
	info.add_child(text("胜利条件：" + ("分三小节，每节 %d 秒，总分高的一方赢下这张图，先到 %d 分直接获胜。%s。" % [int(ob.QUARTER), ob.GOAL, ob.rule_line()] if ob.scored
		else "%s；先赢够 %d 个回合的一方赢下这张图。" % [ob.rule_line(), Rounds.ROUNDS_TO_WIN]), "LabelT2"))
	info.add_child(Kit.spacer(Tok.SP_8))
	var legend := HBoxContainer.new()
	legend.add_theme_constant_override("separation", Tok.SP_16)
	info.add_child(legend)
	for lg in [[{"cart": "小车", "throne": "王座"}.get(str(def.get("mechanic", "core")), "核心"), Tok.AMBER], ["立柱 / 墙", Tok.T2], ["草丛（可以躲进去）", Tok.SUPPORT], ["出生点", Tok.T3]]:
		var c := Kit.label("■ " + str(lg[0]), "LabelHint")
		c.add_theme_color_override("font_color", lg[1])
		legend.add_child(c)

func _pick_map(mid: String) -> void:
	map_sel = mid
	on_tab("map")

## top-down thumbnail of a map's terrain (the same drawing as the draft screen's map cards)
class MapThumb extends Control:
	var def: Dictionary = {}
	var mid := ""

	func _draw() -> void:
		var w: float = size.x
		var h: float = size.y
		var pic: Texture2D = Art.tex("res://art/toy/map_%s.png" % mid)
		if pic != null:
			var q: float = minf(w, h)
			texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
			draw_texture_rect(pic, Rect2((w - q) * 0.5, (h - q) * 0.5, q, q), false)
			return
		draw_rect(Rect2(0, 0, w, h), Tok.BG0)
		var ctr := Vector2(w * 0.5, h * 0.5)
		var k: float = (minf(w, h) * 0.5 - 8.0) / ARENA_R
		for i in range(-4, 5):
			var g: float = float(i) * 250.0 * k
			draw_line(Vector2(ctr.x + g, 0), Vector2(ctr.x + g, h), Tok.a(Tok.LINE, 0.5), 1.0)
			draw_line(Vector2(0, ctr.y + g), Vector2(w, ctr.y + g), Tok.a(Tok.LINE, 0.5), 1.0)
		draw_circle(ctr, ARENA_R * k, Tok.BG1)
		draw_arc(ctr, ARENA_R * k, 0.0, TAU, 64, Tok.LINE, 2.0)
		for b in def.get("brush", []):
			draw_circle(ctr + (b[0] as Vector2) * k, float(b[1]) * k, Tok.a(Tok.SUPPORT, 0.3))
		for wr in def.get("walls", []):
			var r: Rect2 = wr
			draw_rect(Rect2(ctr + r.position * k, r.size * k), Tok.T2)
		for p in def.get("pillars", []):
			draw_circle(ctr + (p[0] as Vector2) * k, maxf(2.0, float(p[1]) * k), Tok.T2)
		draw_arc(ctr, CORE_R * k, 0.0, TAU, 32, Tok.AMBER, 2.0)
		draw_rect(Rect2(ctr - Vector2(3, 3), Vector2(6, 6)), Tok.AMBER)
		for sx in [-1.0, 1.0]:
			draw_rect(Rect2(ctr + Vector2(sx * 1000.0 * k - 5.0, -5.0), Vector2(10, 10)), Tok.T3)

# ============================================================ 结局
# ============================================================ 人物 (D45)
func _people() -> void:
	var arch := Meta.load_archive()
	var met: Dictionary = arch.get("people", {})
	var all: Array = Meta.people_ids()
	var shown := []
	for pid in all:
		if met.has(pid):
			shown.append(pid)
	var row := HBoxContainer.new()
	row.set_anchors_preset(Control.PRESET_FULL_RECT)
	row.add_theme_constant_override("separation", Tok.SP_24)
	_pane.add_child(row)
	var left := VBoxContainer.new()
	left.custom_minimum_size = Vector2(6.0 * 96.0 + 5.0 * 8.0, 0)
	left.add_theme_constant_override("separation", Tok.SP_8)
	row.add_child(left)
	left.add_child(Kit.label("已遇见 %d / %d · 只收录你在某一世里见过的人" % [shown.size(), all.size()], "LabelT2"))
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	left.add_child(scroll)
	var grid := GridContainer.new()
	grid.columns = 6
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	scroll.add_child(grid)
	_person_btns.clear()
	for pid in shown:
		var info: Dictionary = Meta.person_info(pid)
		var b := Button.new()
		b.custom_minimum_size = Vector2(96, 112)
		b.focus_mode = Control.FOCUS_NONE
		b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		b.pressed.connect(_pick_person.bind(pid))
		var v := VBoxContainer.new()
		v.set_anchors_preset(Control.PRESET_FULL_RECT)
		v.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.alignment = BoxContainer.ALIGNMENT_CENTER
		v.add_theme_constant_override("separation", 2)
		v.add_child(_face(pid, 72))
		var nm := Kit.label(_short_name(pid, info), "", HORIZONTAL_ALIGNMENT_CENTER)
		nm.clip_text = true
		nm.custom_minimum_size.x = 90
		v.add_child(nm)
		b.add_child(v)
		grid.add_child(b)
		_person_btns[pid] = b
	var dscroll := ScrollContainer.new()
	dscroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	dscroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	row.add_child(dscroll)
	_detail = VBoxContainer.new()
	_detail.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_detail.add_theme_constant_override("separation", Tok.SP_8)
	dscroll.add_child(_detail)
	if shown.is_empty():
		_detail.add_child(Kit.label("还没有遇见任何人", "LabelH"))
		_detail.add_child(text("开始一段生涯：你在剧情里、队里、赛场上见过的人，都会记在这里，下一世也还在。", "LabelT2"))
		return
	_pick_person(person_sel if shown.has(person_sel) else str(shown[0]))

static func _short_name(pid: String, info: Dictionary) -> String:
	var h: String = str(info.get("handle", ""))
	return h if h != "" else str(info.get("name", pid))

func _face(pid: String, box: float) -> Control:
	var holder := Control.new()
	holder.custom_minimum_size = Vector2(box, box)
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var path := FACE % pid
	if not ResourceLoader.exists(path):
		var ph := Kit.label("?", "LabelTitle", HORIZONTAL_ALIGNMENT_CENTER)
		ph.set_anchors_preset(Control.PRESET_FULL_RECT)
		ph.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		holder.add_child(ph)
		return holder
	var tr := TextureRect.new()
	tr.texture = load(path)
	tr.set_anchors_preset(Control.PRESET_FULL_RECT)
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tr.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.add_child(tr)
	return holder

func _pick_person(pid: String) -> void:
	person_sel = pid
	for k in _person_btns:
		(_person_btns[k] as Button).theme_type_variation = "ButtonTabOn" if str(k) == pid else ""
	clear(_detail)
	var info: Dictionary = Meta.person_info(pid)
	var e: Dictionary = Meta.load_archive().get("people", {}).get(pid, {})
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", Tok.SP_16)
	_detail.add_child(head)
	var frame := PanelContainer.new()
	frame.theme_type_variation = "PanelL2"
	frame.add_child(_face(pid, 112))
	head.add_child(frame)
	var iv := VBoxContainer.new()
	iv.add_theme_constant_override("separation", Tok.SP_4)
	iv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(iv)
	var handle: String = str(info.get("handle", ""))
	var real: String = str(info.get("name", ""))
	if pid == "hero_pc":
		handle = "你"
	iv.add_child(Kit.label(handle if handle != "" else real, "LabelTitle"))
	var sub := []
	if real != "" and real != handle:
		sub.append(real)
	sub.append(str(info.get("kind", "")))
	var role: String = str(info.get("role", ""))
	if ROLE_ZH.has(role):
		sub.append(ROLE_ZH[role])
	iv.add_child(Kit.label(" · ".join(PackedStringArray(sub)), "LabelBody"))
	var tagline: String = str(info.get("tagline", ""))
	if tagline != "":
		iv.add_child(Kit.label("「%s」" % tagline, "LabelT2"))
	var lives: Array = e.get("lives", [])
	var first := "第 %d 世 · %s" % [int(e.get("first", 1)), str(e.get("when", ""))]
	_detail.add_child(text("初遇：" + first + ("　·　在 %d 世里见过" % lives.size() if lives.size() > 1 else ""), "LabelHint"))
	var last: String = str(e.get("last", ""))
	var pn := Kit.panel("PanelL2")
	pn.add_child(text(("上一世（第 %d 世）的结局：\n" % int(e.get("last_life", 0)) + last) if last != "" else "打完一世之后，这里会留下他们那一世的结局。", "LabelT2" if last != "" else "LabelHint"))
	_detail.add_child(pn)

func _endings() -> void:
	var arch := Meta.load_archive()
	var seen: Array = arch["endings_seen"]
	var col := VBoxContainer.new()
	col.set_anchors_preset(Control.PRESET_FULL_RECT)
	col.add_theme_constant_override("separation", Tok.SP_12)
	_pane.add_child(col)
	col.add_child(Kit.label("已收集 %d / %d · 每打完一世，就会在这里留下它的结局" % [seen.size(), Meta.ENDING_ORDER.size()], "LabelT2"))
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	col.add_child(scroll)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", Tok.SP_8)
	scroll.add_child(list)
	var defs := []
	defs.append_array(Career.ENDINGS)
	defs.append(Career.BANKRUPT)
	for e in defs:
		var got: bool = seen.has(str(e["id"]))
		var pn := Kit.panel("" if got else "PanelL2")
		pn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", Tok.SP_4)
		pn.add_child(v)
		var top := HBoxContainer.new()
		v.add_child(top)
		var t := Kit.label(str(e["title"]) if got else "？？？", "LabelH")
		t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if got:
			t.add_theme_color_override("font_color", Tok.WARN)
		top.add_child(t)
		top.add_child(Kit.label("前世记忆 +%d" % int(Meta.ENDING_POINTS.get(str(e["id"]), 0)), "LabelHint", HORIZONTAL_ALIGNMENT_RIGHT))
		v.add_child(text(str(e["text"]) if got else "还没有走到这个结局。", "LabelT2" if got else "LabelHint"))
		list.add_child(pn)
