extends Node
## Shop / inventory UI (shop rules live in game/match.gd).
## (split out of the old monolithic main.gd — see docs/架构说明.md)

const C = preload("res://game/consts.gd")
const Unit = preload("res://unit.gd")
const Hero = preload("res://hero.gd")
const HeroAI = preload("res://hero_ai.gd")
const TeamAI = preload("res://team_ai.gd")
const HeroesDB = preload("res://heroes_db.gd")
const ItemsDB = preload("res://items_db.gd")
const Grid = preload("res://view/grid.gd")
const Ring = preload("res://view/ring.gd")

const MatchT = preload("res://game/match.gd")
var gm: MatchT

const PresenterT = preload("res://view/presenter.gd")
var vw: PresenterT
const HudT = preload("res://ui/hud.gd")
var hd: HudT
const MenusT = preload("res://ui/menus.gd")
var mnu: MenusT
const PlayerInputT = preload("res://input/player_input.gd")
var inp: PlayerInputT
## main.gd (composition root)
var app: Node = null

const ItemUI = preload("res://ui/item_ui.gd")
const Builds = preload("res://game/builds.gd")

var shop_open := false
var shop_fam := ""           # the family whose tree is shown
var shop_hover := ""
var shop: PanelContainer
var shop_tree: ItemUI.FamilyTree
var shop_detail: RichTextLabel
var shop_gold: Label
var shop_who: Label
var shop_why: Label
var shop_keep: Label         # does what is left pay for a 买活?
var fam_btns := {}           # family id -> button
var plan_btns: Array = []
var plan_buy: Button
var undo_btn: Button
var gold_lbl: Label
var inv_slots: Array = []
func _buy(id: String) -> void:
	if gm.state != C.S.PLAY or gm.player == null: return
	var err := gm.buy_for(gm.player, id, true)
	if err != "":
		inp._deny(err)
	_refresh_inv()
	_refresh_shop()

func _sell(i: int) -> void:
	if gm.state != C.S.PLAY or gm.player == null or i >= gm.player.inv.size(): return
	var id: String = gm.player.inv[i]
	if gm.rounds != null and gm.rounds.shop_block_reason() != "":
		hd.toast(gm.rounds.shop_block_reason(), Tok.CARRY, 2.0)
		return
	var v := gm.sell_for(gm.player, i)
	vw.sfx("select", 0.8, -6.0)
	hd.toast("出售 %s（+%d 金）" % [ItemsDB.DB[id]["name"], int(v)], Tok.WARN, 2.5)
	_refresh_inv()
	_refresh_shop()

func _on_inv_input(ev: InputEvent, i: int) -> void:
	if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_RIGHT:
		_sell(i)

func _undo() -> void:
	if gm.player == null or not gm.undo_for(gm.player):
		return
	vw.sfx("select", 0.7, -6.0)
	_refresh_inv()
	_refresh_shop()

## one click: the next step of the build plan the player has chosen
func _buy_plan() -> void:
	var id := _plan_next()
	if id == "":
		return
	_show_family(str(ItemsDB.DB[id]["fam"]))
	_shop_hover_set(id)
	_buy(id)

func _plan_next() -> String:
	return Builds.next(gm, gm.player) if gm.player != null else ""

func _set_plan(i: int) -> void:
	if gm.player == null: return
	gm.player.plan = i
	vw.sfx("select", 1.4, -12.0)
	var id := _plan_next()
	if id != "":
		_show_family(str(ItemsDB.DB[id]["fam"]))
		_shop_hover_set(id)
	_refresh_shop()

func _num(v: float) -> String:
	return ItemUI.num(v)

func _item_text(id: String, with_price: bool) -> String:
	var p := gm.player
	if p == null:
		return ItemUI.full(id)
	var have: String = p.item_of(str(ItemsDB.DB[id]["fam"]))
	var price := gm.shop_price_for(p, id) if with_price and have != id and gm.item_open(p, id) else -1
	return ItemUI.full(id, p.def, have if gm.item_open(p, id) else "", price)

func _strip_bb(text: String) -> String:
	var re := RegEx.new()
	re.compile("\\[[^\\]]*\\]")
	return re.sub(text, "", true)

func _rt(size: int) -> RichTextLabel:
	var r := RichTextLabel.new()
	r.bbcode_enabled = true
	r.fit_content = true
	r.scroll_active = false
	r.add_theme_font_override("normal_font", vw.ui_font)
	r.add_theme_font_override("bold_font", Tok.pixel if Tok.pixel != null else vw.ui_font)
	size = Tok.snap_size(size)
	r.add_theme_font_size_override("normal_font_size", size)
	r.add_theme_font_size_override("bold_font_size", size)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r

func _small_btn(text: String, w: float) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(w, 28)
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	return b

func _build_ui_v3() -> void:
	var ap := PanelContainer.new()
	hd._place(ap, Control.PRESET_BOTTOM_LEFT, 16, -168, 306, 158)
	ap.add_theme_stylebox_override("panel", hd._block(Tok.BG1, Tok.LINE, 18, 12))
	ap.visible = false       # only while the shop is open; C shows the full list
	hd.hud.add_child(ap)
	hd.attr_panel = ap
	hd.attr_rt = _rt(15)
	ap.add_child(hd.attr_rt)
	hd.stats_panel = PanelContainer.new()
	hd._place(hd.stats_panel, Control.PRESET_CENTER_LEFT, 16, -302, 360, 420)
	hd.stats_panel.add_theme_stylebox_override("panel", hd._block(Tok.BG1, Tok.LINE, 18, 14))
	hd.stats_panel.visible = false
	hd.hud.add_child(hd.stats_panel)
	hd.stats_rt = _rt(15)
	hd.stats_panel.add_child(hd.stats_rt)
	# the six item slots, the money and the shop button in the lower right corner
	var ip := PanelContainer.new()
	hd._place(ip, Control.PRESET_BOTTOM_RIGHT, -300, -138, 286, 128)
	ip.add_theme_stylebox_override("panel", hd._block(Tok.a(Tok.BG1, 0.95), Tok.LINE, 18, 8))
	hd.hud.add_child(ip)
	hd.inv_panel = ip
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	ip.add_child(row)
	var igrid := GridContainer.new()
	igrid.columns = 3
	igrid.add_theme_constant_override("h_separation", 6)
	igrid.add_theme_constant_override("v_separation", 6)
	row.add_child(igrid)
	for i in 6:
		var b := Button.new()
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = Vector2(50, 48)
		b.expand_icon = true
		b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		b.add_theme_stylebox_override("normal", hd._block(Tok.BG0, Tok.LINE, 11, 3))
		b.add_theme_stylebox_override("hover", hd._block(Tok.BG2, Tok.WARN, 11, 3))
		b.add_theme_stylebox_override("pressed", hd._block(Tok.BG2, Tok.WARN, 11, 3))
		b.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		b.gui_input.connect(_on_inv_input.bind(i))
		b.draw.connect(func() -> void:
			if gm.player != null and i < gm.player.inv.size():
				ItemUI.draw_pips(b, Vector2(b.size.x * 0.5, b.size.y - 5.0), int(ItemsDB.DB[gm.player.inv[i]]["lv"])))
		b.pressed.connect(func() -> void:             # a click on a worn item opens its tree
			if gm.player != null and i < gm.player.inv.size():
				if not shop_open:
					_open_shop()
				_show_family(str(ItemsDB.DB[gm.player.inv[i]]["fam"]))
				_shop_hover_set(gm.player.inv[i]))
		igrid.add_child(b)
		inv_slots.append(b)
	var side := VBoxContainer.new()
	side.add_theme_constant_override("separation", 6)
	side.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	side.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_child(side)
	gold_lbl = hd._label(20, Tok.WARN, HORIZONTAL_ALIGNMENT_CENTER)
	side.add_child(gold_lbl)
	var shop_btn := _small_btn("商店 B", 84)
	shop_btn.theme_type_variation = "ButtonPrimary"
	shop_btn.custom_minimum_size = Vector2(84, 44)
	shop_btn.pressed.connect(func(): _close_shop() if shop_open else _open_shop())
	side.add_child(shop_btn)
	_build_shop()

## The shop: on the left the 13 families, on the right the tree of the chosen one, on top the two build plans of the hero
func _build_shop() -> void:
	shop = PanelContainer.new()
	hd._place(shop, Control.PRESET_BOTTOM_RIGHT, -912, -656, 898, 510)
	shop.add_theme_stylebox_override("panel", hd._block(Tok.BG1, Tok.LINE, 20, 12))
	shop.visible = false
	hd.hud.add_child(shop)
	var sv := VBoxContainer.new()
	sv.add_theme_constant_override("separation", 8)
	shop.add_child(sv)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 8)
	sv.add_child(head)
	var title := hd._label(20, Tok.WARN)
	title.text = "商店"
	head.add_child(title)
	var pl := hd._label(14, Tok.T2)
	pl.text = "  推荐打法"
	head.add_child(pl)
	for i in 2:
		var pb := _small_btn("", 96)
		pb.pressed.connect(_set_plan.bind(i))
		head.add_child(pb)
		plan_btns.append(pb)
	plan_buy = _small_btn("", 210)
	plan_buy.pressed.connect(_buy_plan)
	head.add_child(plan_buy)
	undo_btn = _small_btn("撤销", 60)
	undo_btn.tooltip_text = "退回这个购买阶段的上一次买卖"
	undo_btn.pressed.connect(_undo)
	head.add_child(undo_btn)
	shop_gold = hd._label(20, Tok.WARN, HORIZONTAL_ALIGNMENT_RIGHT)
	shop_gold.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(shop_gold)
	var sub := HBoxContainer.new()
	sub.add_theme_constant_override("separation", 12)
	sv.add_child(sub)
	shop_why = hd._label(12, Tok.T2)
	shop_why.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	shop_why.clip_text = true
	sub.add_child(shop_why)
	shop_keep = hd._label(12, Tok.T2, HORIZONTAL_ALIGNMENT_RIGHT)
	sub.add_child(shop_keep)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	sv.add_child(row)
	var left := VBoxContainer.new()
	left.add_theme_constant_override("separation", 2)
	row.add_child(left)
	for k in ItemsDB.KINDS:
		var kl := hd._label(12, ItemUI.KIND_COL[k])
		kl.text = str(ItemsDB.KINDS[k])
		left.add_child(kl)
		var line := HBoxContainer.new()
		line.add_theme_constant_override("separation", 4)
		left.add_child(line)
		for f in ItemsDB.FAM_ORDER:
			if str(ItemsDB.FAMS[f]["kind"]) == str(k):
				line.add_child(_fam_button(str(f)))
	var right := VBoxContainer.new()
	right.add_theme_constant_override("separation", 6)
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(right)
	shop_who = hd._label(14, Tok.T2)
	right.add_child(shop_who)
	shop_tree = ItemUI.FamilyTree.new()
	shop_tree.setup(gm.TEX, Vector2(141, 50), Vector2(20, 7), _node_state)
	shop_tree.picked.connect(_buy)
	shop_tree.hovered.connect(_shop_hover_set)
	right.add_child(shop_tree)
	shop_detail = _rt(14)
	shop_detail.custom_minimum_size = Vector2(624, 112)
	right.add_child(shop_detail)
	var hint := hd._label(12, Tok.T3)
	hint.text = "商店打开时游戏暂停 · 点一格就买到那一级 · 每种装备只能带一件，选了一边就不能再走另一边 · 右键物品栏出售（这回合花的钱全额退，之前花的退 50%）"
	sv.add_child(hint)

func _fam_button(f: String) -> Button:
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(54, 74)
	b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
	b.expand_icon = true
	b.text = str(ItemsDB.FAMS[f]["name"])
	b.add_theme_font_size_override("font_size", 12)
	b.add_theme_constant_override("icon_max_width", 48)
	b.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.tooltip_text = "适合：" + str(ItemsDB.FAMS[f]["who"])
	b.pressed.connect(func() -> void:
		vw.sfx("select", 1.4, -12.0)
		_show_family(f)
		var h: String = gm.player.item_of(f) if gm.player != null else ""
		_shop_hover_set(h if h != "" else f + "1")
		_refresh_shop())
	b.draw.connect(func() -> void:
		if gm.player != null:
			var h: String = gm.player.item_of(f)
			if h != "":
				ItemUI.draw_pips(b, Vector2(b.size.x * 0.5, 50.0), int(ItemsDB.DB[h]["lv"])))
	fam_btns[f] = b
	return b

func _show_family(f: String) -> void:
	shop_fam = f
	shop_who.text = "%s · 适合：%s" % [ItemsDB.FAMS[f]["name"], ItemsDB.FAMS[f]["who"]]
	shop_tree.show_family(f)
	_refresh_shop()

## every node the shop marks: the goals of the chosen plan (the tutorial: the first two only)
func _marked() -> Array:
	return Builds.plan_of(gm.player)["list"] if gm.tut_recommend.is_empty() else gm.tut_recommend

func _node_state(id: String) -> Dictionary:
	var p := gm.player
	if p == null:
		return {"text": "%d 金" % int(ItemsDB.DB[id]["step"]), "col": Tok.LINE}
	var have: String = p.item_of(str(ItemsDB.DB[id]["fam"]))
	if have != "" and gm._above(have, id):
		return {"text": "现在" if have == id else "已升过", "col": Tok.WARN, "bg": Tok.WARN.lerp(Tok.BG1, 0.72), "on": true}
	if not gm.item_open(p, id):
		return {"text": "另一个方向", "col": Tok.LINE, "bg": Tok.BG0, "font": Tok.T3, "dim": true}
	var price := gm.shop_price_for(p, id)
	var can: bool = p.gold >= float(price) and (have != "" or p.inv.size() < gm.SLOTS)
	var mark := false
	for t in _marked():
		if str(ItemsDB.DB[str(t)]["fam"]) == shop_fam and gm._above(str(t), id):
			mark = true
	return {"text": "%d 金%s" % [price, " · 推荐" if mark else ""], "col": Tok.AMBER if mark else Tok.LINE,
		"bg": Tok.BG2 if can else Tok.BG0, "font": Tok.T1 if can else Tok.T3}

func _shop_hover_set(id: String) -> void:
	shop_hover = id
	shop_detail.text = _item_text(id, true)

func _open_shop() -> void:
	if gm.state != C.S.PLAY: return
	shop_open = true
	shop.visible = true
	inp.targeting = ""
	inp.right_held = false
	var id := _plan_next()
	if id == "":
		id = "blade1"
	_show_family(str(ItemsDB.DB[id]["fam"]))
	_shop_hover_set(id)
	vw.sfx("select", 1.2, -8.0)

func _close_shop() -> void:
	shop_open = false
	if shop:
		shop.visible = false

func _refresh_shop() -> void:
	if not shop_open or gm.player == null: return
	var p := gm.player
	shop_gold.text = "%d 金" % int(p.gold)
	shop_keep.visible = gm.rounds != null and not gm.rounds.obj.scored and not gm.rounds.revive_free
	if shop_keep.visible:
		var cost: float = gm.rounds.revive_cost(p)
		var left: int = int(gm.rounds.revives_left[p.team])
		shop_keep.text = "买活次数用完" if left <= 0 else "买活要 %d 金 · %s" % [int(cost), "剩下的钱够" if p.gold >= cost else "剩下的钱不够"]
		shop_keep.add_theme_color_override("font_color", Tok.WIN if left > 0 and p.gold >= cost else Tok.LOSE)
	var plans: Array = Builds.plans(str(p.hid))
	for i in plan_btns.size():
		var b: Button = plan_btns[i]
		b.visible = i < plans.size()
		if b.visible:
			b.text = str(plans[i]["name"])
			b.tooltip_text = str(plans[i]["why"])
			b.theme_type_variation = "ButtonTabOn" if p.plan == i else "ButtonTab"
	var pd: Dictionary = Builds.plan_of(p)
	var goals := []
	for t in pd["list"]:
		var nm: String = ItemsDB.DB[str(t)]["name"]
		if int(ItemsDB.DB[str(t)]["lv"]) == 4 or not (pd["list"] as Array).has(str(t).replace("3", "4")):
			goals.append(nm)
	shop_why.text = "%s。成装：%s" % [pd["why"], "、".join(PackedStringArray(goals))]
	var nx := _plan_next()
	if nx == "":
		plan_buy.text = "这套已经买齐"
		plan_buy.disabled = true
	else:
		var price := gm.shop_price_for(p, nx)
		plan_buy.text = "买下一件：%s %d 金" % [ItemsDB.DB[nx]["name"], price]
		plan_buy.disabled = p.gold < float(price)
	plan_buy.theme_type_variation = "ButtonPrimary"
	undo_btn.disabled = p.undo.is_empty()
	var next_fam: String = str(ItemsDB.DB[nx]["fam"]) if nx != "" else ""
	for f in fam_btns:
		var b: Button = fam_btns[f]
		var have: String = p.item_of(f)
		var tx = gm.TEX.get("it_" + (have if have != "" else f + "1"))
		if b.icon != tx:
			b.icon = tx
		var on: bool = f == shop_fam
		var in_plan := false
		for t in _marked():
			in_plan = in_plan or str(ItemsDB.DB[str(t)]["fam"]) == f
		var line: Color = Tok.CYAN if on else (Tok.AMBER if f == next_fam or in_plan else Tok.LINE)
		var bg: Color = Tok.BG2 if on or have != "" else Tok.BG0
		b.add_theme_stylebox_override("normal", hd._block(bg, line, 11, 3))
		b.add_theme_stylebox_override("hover", hd._block(Tok.BG2, Tok.WARN, 11, 3))
		b.add_theme_stylebox_override("pressed", hd._block(Tok.BG2, Tok.WARN, 11, 3))
		b.add_theme_color_override("font_color", Tok.T1 if on or have != "" else Tok.T2)
		b.queue_redraw()
	shop_tree.refresh()
	if shop_hover != "":
		shop_detail.text = _item_text(shop_hover, true)

func _refresh_inv() -> void:
	if gm.player == null: return
	for i in 6:
		var b: Button = inv_slots[i]
		if i < gm.player.inv.size():
			var id: String = gm.player.inv[i]
			b.icon = gm.TEX.get("it_" + id)
			var back: float = gm.sell_value(gm.player, id)
			b.tooltip_text = _strip_bb(_item_text(id, false)) + "\n左键看它的升级路线，右键出售（返还 %d 金%s）" % [int(back), "，原价" if back >= gm.item_worth(id) else ""]
		else:
			b.icon = null
			b.tooltip_text = "空栏位"
		b.queue_redraw()

var _ui_t := 0.0
func _update_ui_v3(delta: float) -> void:
	var p := gm.player
	gold_lbl.text = "%d 金" % int(p.gold)
	_ui_t -= delta
	if _ui_t > 0.0: return
	_ui_t = 0.25
	if shop_open:
		_refresh_shop()
	if gm.autopilot:
		_refresh_inv()
	var g := func(k: String) -> float: return float(p.ST.get(k, 0.0))
	var dfp := func(x: float) -> int: return int(round((1.0 - gm.def_mult(x)) * 100.0))
	hd.attr_rt.text = Tok.bb("攻击力 %d [color=#6fe39a]+%d[/color]   每秒攻击 %.1f 次\n物防 %d（减伤 %d%%）  法防 %d（减伤 %d%%）\n技能强度 %d%%   冷却缩减 %d%%\n移速 %d   吸血 %d%%\n[color=#c3bbe8]按 C 查看详细属性[/color]") % [
		int(p.atk_base_display()), int(p.atk_bonus_display()), 1.0 / maxf(p.atk_interval(), 0.01),
		int(p.armor_val()), dfp.call(p.armor_val()), int(p.mr_val()), dfp.call(p.mr_val()),
		int(round(g.call("pow") * 100.0)), int(round(g.call("cdr") * 100.0)),
		int(p.move_speed()), int(round(g.call("ls") * 100.0))]
	if hd.stats_panel.visible:
		var crit: Array = p.sp().get("crit", [0.0, 1.0])
		var upg := []
		if p.shard_owned: upg.append("右键" + str(p.def.get("shard_note", "")))
		if p.has_scepter(): upg.append("大招" + str(p.def.get("scepter_note", "")))
		hd.stats_rt.text = Tok.bb("[b][color=#ffd76a]%s[/color][/b]   [color=#c3bbe8]英雄的面板和技能都是固定的，变强靠装备和符文[/color]\n\n攻击力  %d + [color=#6fe39a]%d[/color]%s\n攻击速度  %d%%（攻击间隔 %.2f 秒，英雄基础 %.2f 秒）\n攻击距离  %d%s    弹道速度  %d    视野  %d\n物理防御  %d（物理减伤 %d%%）\n法术防御  %d（法术减伤 %d%%）\n移动速度  %d\n生命  %d    回复 %.1f / 秒\n法力  %d    回复 %.1f / 秒\n技能强度  %d%%    冷却缩减  %d%%    吸血  %d%%\n暴击  %s\n英雄强化  %s") % [
			p.def["name"],
			int(p.atk_base_display()), int(p.atk_bonus_display()), ("  [color=#ffd76a](双倍伤害神符)[/color]" if p.dd_t > 0.0 else ""),
			int(round(p.atk_rate() * 100.0)), p.atk_interval(), float(p.def["stats"]["interval"]), int(p.atk_range()), ("（近战）" if bool(p.def["melee"]) else ""),
			int(p.proj_speed()), int(g.call("vision")),
			int(p.armor_val()), dfp.call(p.armor_val()), int(p.mr_val()), dfp.call(p.mr_val()), int(p.move_speed()),
			int(p.max_hp), p.hp_regen(), int(p.mana_max), p.mp_regen(),
			int(round(g.call("pow") * 100.0)), int(round(g.call("cdr") * 100.0)), int(round(g.call("ls") * 100.0)),
			("%d%% 几率 ×%s" % [int(crit[0] * 100), _num(crit[1])]) if crit[0] > 0.0 else "无",
			"、".join(PackedStringArray(upg)) if not upg.is_empty() else "无"]
