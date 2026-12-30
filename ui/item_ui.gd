extends RefCounted
## 装备的文字和图：商店、图鉴、物品栏都用这里的，写法只有一份。规则在 game/match.gd，数据在 items_db.gd
const ItemsDB = preload("res://items_db.gd")
const Tune = preload("res://game/tuning.gd")

const STAT_NAMES := {"atk": "攻击力", "as": "% 攻速", "def": "物理防御", "res": "法术防御", "ms": "移动速度",
	"hp": "生命值", "mana": "法力值", "hpr": "生命回复", "mpr": "法力回复", "ls": "% 吸血", "pow": "% 技能强度",
	"cdr": "% 冷却缩减", "range": "攻击距离", "pspd": "弹道速度", "vision": "视野"}
const LV_NAMES := ["", "1 级", "2 级", "3 级", "满级"]
## the colour of a level: the frame of the icon (toy/art_items.gd) and the dots under it use the same four
const LV_COL := [Color("8f8ab8"), Color("8f8ab8"), Color("62d2ff"), Color("b98aff"), Color("ffc83a")]
static var KIND_COL: Dictionary:          # follows the colour scheme
	get: return {"dmg": Tok.CARRY, "pow": Color("b98aff") if Tok.CARRY == Color("FF8F5E") else Tok.PINK, "def": Tok.TANK, "mob": Tok.SUPPORT}

static func num(v: float) -> String:
	return str(int(roundf(v))) if absf(v - roundf(v)) < 0.01 else ("%.2f" % v).rstrip("0")

static func shown(k: String, v: float) -> float:
	return v * (Tune.ATTACK_DAMAGE_MULT if k == "atk" else (Tune.ATTACK_SPEED_MULT if k == "as" else 1.0))

## "+19 攻击力   +36% 攻速"; with `have` (the node worn now) every number also says how much more it is
static func stats(id: String, melee := false, have := "", rich := false) -> String:
	var parts := []
	var st: Dictionary = ItemsDB.DB[id]["stats"]
	var old: Dictionary = ItemsDB.DB[have]["stats"] if have != "" and have != id else {}
	for k in st:
		var nm: String = STAT_NAMES.get(k, k)
		var v := shown(k, float(st[k]))
		var t := ("+%s%s" if nm.begins_with("%") else "+%s %s") % [num(v), nm]
		if k == "range" and melee:
			t += "（近战减半）"
		if not old.is_empty():
			var d := v - shown(k, float(old.get(k, 0.0)))
			if absf(d) > 0.01:
				var ds := "（%s%s）" % ["多 " if d > 0.0 else "少 ", num(absf(d))]
				t += ("[color=#%s]%s[/color]" % [Tok.hexs(Tok.WIN if d > 0.0 else Tok.LOSE), ds]) if rich else ds
		parts.append(t)
	return "   ".join(PackedStringArray(parts))

## what the item does; 英雄芯片 says what it changes for this hero
static func note(id: String, hero_def: Dictionary = {}) -> String:
	var it: Dictionary = ItemsDB.DB[id]
	var n: String = it["note"]
	if not hero_def.is_empty():
		if (it["special"] as Dictionary).has("shard"):
			n = n.replace("强化英雄的右键", "右键" + str(hero_def.get("shard_note", "")))
		if (it["special"] as Dictionary).has("scepter"):
			n = n.replace("强化英雄的大招", "大招" + str(hero_def.get("scepter_note", "")))
	return n

## the whole text of one node (rich text). price: what the hero would pay now, -1 = say the list price
static func full(id: String, hero_def: Dictionary = {}, have := "", price := -1) -> String:
	var it: Dictionary = ItemsDB.DB[id]
	var fam: Dictionary = ItemsDB.FAMS[it["fam"]]
	var out := "[b][color=#ffd76a]%s[/color][/b]  [color=#c3bbe8]%s · %s[/color]   " % [it["name"], fam["name"], LV_NAMES[int(it["lv"])]]
	if price >= 0:
		out += "[color=#ffd76a]%d 金[/color]" % price
		if price > int(it["step"]):
			out += " [color=#c3bbe8]（连同前面没升的几级）[/color]"
	else:
		out += "[color=#ffd76a]这一级 %d 金，累计 %d 金[/color]" % [int(it["step"]), int(it["cost"])]
	out += "\n[color=#f6f2ff]%s[/color]\n" % stats(id, bool(hero_def.get("melee", false)), have, true)
	var n := note(id, hero_def)
	if n != "":
		out += "[color=#6fe3c0]%s[/color]\n" % n
	var to: Array = it["to"]
	if to.size() == 2:
		out += "[color=#c3bbe8]下一级二选一：%s ／ %s[/color]" % [ItemsDB.DB[to[0]]["name"], ItemsDB.DB[to[1]]["name"]]
	elif to.size() == 1:
		out += "[color=#c3bbe8]下一级：%s[/color]" % ItemsDB.DB[to[0]]["name"]
	return Tok.bb(out)

## how many of the four levels are bought, as dots: draws on any control
static func draw_pips(ci: CanvasItem, at: Vector2, lv: int, r := 2.6, gap := 7.5) -> void:
	for i in 4:
		var c := at + Vector2((i - 1.5) * gap, 0)
		ci.draw_circle(c, r + 1.3, Color(0.05, 0.03, 0.12, 0.85))
		ci.draw_circle(c, r, LV_COL[lv] if i < lv else Color(0.32, 0.28, 0.5))

## One family as a tree: level 1 on the left, both choices, their four, and what those become. The shop and the codex draw
## the same tree; what a box looks like comes from `state` (id -> {"text", "col", "dim", "mark"})
class FamilyTree extends Control:
	signal picked(id: String)
	signal hovered(id: String)
	const DBx = preload("res://items_db.gd")
	const COLS := [["1"], ["2a", "2b"], ["3a", "3b", "3c", "3d"], ["4a", "4b", "4c", "4d"]]
	var tex := {}
	var fam := ""
	var box := Vector2(140, 52)
	var gap := Vector2(20, 8)
	var btn := {}
	var state: Callable

	func setup(tex_: Dictionary, box_: Vector2, gap_: Vector2, state_: Callable) -> void:
		tex = tex_
		box = box_
		gap = gap_
		state = state_
		custom_minimum_size = Vector2(box.x * 4 + gap.x * 3, box.y * 4 + gap.y * 3)
		mouse_filter = Control.MOUSE_FILTER_PASS

	func place(sfx: String) -> Vector2:
		for c in 4:
			var i: int = COLS[c].find(sfx)
			if i >= 0:
				var span: float = 4.0 / COLS[c].size()
				return Vector2(c * (box.x + gap.x), ((i + 0.5) * span - 0.5) * (box.y + gap.y))
		return Vector2.ZERO

	func show_family(f: String) -> void:
		fam = f
		for k in btn:
			btn[k].queue_free()
		btn = {}
		for sfx in DBx.NODES:
			var id: String = f + str(sfx)
			var b := Button.new()
			b.focus_mode = Control.FOCUS_NONE
			b.position = place(str(sfx))
			b.custom_minimum_size = box
			b.size = box
			b.icon = tex.get("it_" + id)
			b.expand_icon = true
			b.alignment = HORIZONTAL_ALIGNMENT_LEFT
			b.clip_text = true
			b.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
			b.add_theme_constant_override("icon_max_width", int(box.y) - 6)
			b.add_theme_constant_override("h_separation", 5)
			b.add_theme_font_size_override("font_size", 12)
			b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
			b.pressed.connect(func() -> void: picked.emit(id))
			b.mouse_entered.connect(func() -> void: hovered.emit(id))
			add_child(b)
			btn[id] = b
		refresh()

	func refresh() -> void:
		for id in btn:
			var b: Button = btn[id]
			var s: Dictionary = state.call(id)
			b.text = "%s\n%s" % [DBx.DB[id]["name"], s["text"]]
			var bg: Color = s.get("bg", Tok.BG2)
			b.add_theme_stylebox_override("normal", UITheme.block(bg, s["col"], 11, 4))
			b.add_theme_stylebox_override("hover", UITheme.block(bg.lightened(0.10), Tok.WARN, 11, 4))
			b.add_theme_stylebox_override("pressed", UITheme.block(bg.lightened(0.10), Tok.WARN, 11, 4))
			for n in ["font_color", "font_hover_color", "font_pressed_color"]:
				b.add_theme_color_override(n, s.get("font", Tok.T1))
			b.modulate = Tok.MOD_DISABLED if bool(s.get("dim", false)) else Color.WHITE
		queue_redraw()

	func _draw() -> void:
		if fam == "":
			return
		for id in btn:
			var from: String = DBx.DB[id]["from"]
			if from == "":
				continue
			var a: Vector2 = place(from.trim_prefix(fam)) + Vector2(box.x, box.y * 0.5)
			var b: Vector2 = place(str(id).trim_prefix(fam)) + Vector2(0, box.y * 0.5)
			var s: Dictionary = state.call(id)
			var on: bool = bool(s.get("on", false))
			var c: Color = Tok.WARN if on else (Tok.LINE if not bool(s.get("dim", false)) else Color(Tok.LINE, 0.45))
			var mx := (a.x + b.x) * 0.5
			draw_polyline(PackedVector2Array([a, Vector2(mx, a.y), Vector2(mx, b.y), b]), c, 3.0 if on else 2.0, true)
