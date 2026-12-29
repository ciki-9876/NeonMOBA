extends RefCounted
## The card pages of the club apps (养成 v2 / 目标系统, 2026-12-21): goal bar, 战队 (we / base / rivals), 日程, 转会, 前世笔记,
## the 4th-player pick and the 三选一 reward window. ui/league_ui.gd owns the state and the callbacks; this file only
## builds controls from Kit and Tok. Rule: numbers and short words on the page, explanations in tooltips.
const Kit = preload("res://ui/kit/kit.gd")
const HeroesDB = preload("res://heroes_db.gd")
const Profiles = preload("res://game/profiles.gd")
const RunesDB = preload("res://game/runes_db.gd")
const World = preload("res://game/league/world.gd")
const Growth = preload("res://game/league/growth.gd")
const Goals = preload("res://game/league/goals.gd")
const Coach = preload("res://game/league/coach.gd")
const Finance = preload("res://game/league/finance.gd")
const Market = preload("res://game/league/market.gd")
const Training = preload("res://game/league/training.gd")
const Calendar = preload("res://game/league/calendar.gd")
const Season = preload("res://game/league/season.gd")
const Series = preload("res://game/league/series.gd")
const Cast = preload("res://game/league/cast_db.gd")
const People = preload("res://game/league/people.gd")
const Weekend = preload("res://game/story/weekend.gd")
const Stories = preload("res://game/league/stories.gd")

const FACE := "res://art/m3/face_%s.png"
const N_GEN := 12                       # generic faces face_gen_m0.. / f0..
const ACT_ICON := "res://art/toy/act_%s.png"
const RUNE_ICON := "res://art/toy/rune_%s.png"
const BASE_ICON := "res://art/toy/base_%s.png"

var lg                                  # ui/league_ui.gd
var sel := ""                           # the player open on the 战队 page
var market_view := "pick"               # pick | mine | free | clubs | coach

# ============================================================ small parts
static func tex(path: String) -> Texture2D:
	return load(path) as Texture2D if ResourceLoader.exists(path) else null

static func face_path(p: Dictionary, id := "") -> String:
	var pid: String = id if id != "" else str(p.get("id", ""))
	if ResourceLoader.exists(FACE % pid):
		return FACE % pid
	var g := "f" if str(p.get("gender", "m")) == "f" else "m"
	return FACE % ("gen_%s%d" % [g, absi(hash(pid)) % (N_GEN / 2)])

static func pic(path: String, px: int, h := 0) -> TextureRect:
	var t := TextureRect.new()
	t.texture = tex(path)
	t.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.custom_minimum_size = Vector2(px, h if h > 0 else px)
	t.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return t

## a portrait in a coloured round frame
static func avatar(path: String, px: int, ring := Tok.LINE) -> PanelContainer:
	var p := PanelContainer.new()
	var sb := UITheme._box(Tok.a(ring, 0.28), ring, int(px * 0.28), 2, 2)
	p.add_theme_stylebox_override("panel", sb)
	p.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var face := pic(path, px - 4)
	Art.round_off(face, float(int(px * 0.28) - 2) / float(px - 4))      # the inner edge of the frame
	p.add_child(face)
	return p

static func vb(parent: Node, sep := 4) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", sep)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(v)
	return v

static func hb(parent: Node, sep := 8) -> HBoxContainer:
	var v := HBoxContainer.new()
	v.add_theme_constant_override("separation", sep)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(v)
	return v

static func lab(parent: Node, text: String, variant := "", col = null, align := HORIZONTAL_ALIGNMENT_LEFT, size := 0) -> Label:
	var l := Kit.label(text, variant, align)
	if col != null:
		l.add_theme_color_override("font_color", col)
	if size > 0:
		l.add_theme_font_size_override("font_size", size)
		if size >= Tok.PX_24 and Tok.pixel != null:
			l.add_theme_font_override("font", Tok.pixel)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	parent.add_child(l)
	return l

static func wrapl(l: Label, w := 0.0) -> Label:
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if w > 0.0:
		l.custom_minimum_size.x = w
	return l

## a toy block card. accent colours the border; on = selected
static func card(parent: Node, accent = null, on := false, pad := Tok.SP_12, bg := Tok.BG1) -> PanelContainer:
	var p := PanelContainer.new()
	var line: Color = Tok.PANEL_EDGE if accent == null else (accent as Color)
	p.add_theme_stylebox_override("panel", UITheme.block(Tok.BG2 if on else bg, line, 16, pad, Tok.EDGE, 3 if on else 2))
	if parent != null:
		parent.add_child(p)
	return p

## makes any control clickable
static func click(c: Control, cb: Callable) -> Control:
	c.mouse_filter = Control.MOUSE_FILTER_STOP
	c.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	c.gui_input.connect(func(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
			cb.call())
	return c

static func chip(parent: Node, text: String, col: Color, tip := "") -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", UITheme._chipbox(col))
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	p.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	p.mouse_filter = Control.MOUSE_FILTER_PASS if tip != "" else Control.MOUSE_FILTER_IGNORE
	p.tooltip_text = tip
	p.add_child(Kit.label(text, "LabelHint", HORIZONTAL_ALIGNMENT_CENTER))
	(p.get_child(0) as Label).add_theme_color_override("font_color", col.lightened(0.2) if Tok.BG1.get_luminance() < 0.4 else col.darkened(0.2))
	parent.add_child(p)
	return p

static func meter(parent: Node, v: float, col: Color, h := 10, w := 0.0) -> ProgressBar:
	var b := Kit.bar(v * 100.0, 100.0)
	b.custom_minimum_size = Vector2(w, h)
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	b.add_theme_stylebox_override("fill", UITheme._box(col, col, mini(5, h / 2), 0, 0))
	if w <= 0.0:
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(b)
	return b

static func btn(parent: Node, text: String, cb: Callable, variant := "", w := 0.0, h := 36.0) -> Button:
	var b := Kit.button(text, variant, cb)
	b.custom_minimum_size = Vector2(w, h)
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	parent.add_child(b)
	return b

static func grow(c: Control) -> Control:
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return c

static func role_name(r: String) -> String:
	return str(HeroesDB.ROLE_NAMES.get(r, r))

## the two abilities a player shows best (his direction's key abilities first)
static func keys_of(p: Dictionary) -> Array:
	var a: Array = Profiles.ATTRS.duplicate()
	a.sort_custom(func(x, y): return int(p["attrs"][x]) > int(p["attrs"][y]) or (int(p["attrs"][x]) == int(p["attrs"][y]) and Profiles.ATTRS.find(x) < Profiles.ATTRS.find(y)))
	return a

static func attr_col(v: int) -> Color:
	return Tok.AMBER if v >= 16 else (Tok.WARN if v >= 14 else (Tok.CYAN if v >= 11 else Tok.T3))

func _face(pid: String, px: int, ring = null) -> PanelContainer:
	var w: Dictionary = lg.season.get("world", lg.pick_world)
	var p: Dictionary = w["players"].get(pid, w["staff"].get(pid, {}))
	return avatar(face_path(p, pid), px, Tok.role_color(str(p.get("role", ""))) if ring == null else ring)

# ============================================================ the goal bar
## 本周 / 本赛季 / 生涯 (and the note worth changing now) as four toy blocks in a row
func goal_bar(parent: Node, with_note := true, compact := false) -> HBoxContainer:
	var row := hb(parent, 8)
	row.name = "GoalBar"
	var g: Dictionary = Goals.all(lg.season)
	var spec := [["week", "本周", Tok.AMBER], ["season", "本赛季", Tok.CYAN], ["career", "生涯", Tok.PINK]]
	for x in spec:
		var d: Dictionary = g[x[0]]
		_goal_cell(row, str(x[1]), str(d["title"]), str(d["text"]), float(d["p"]), x[2], str(d.get("reward", "")), compact)
	if with_note:
		var n: Dictionary = Goals.note_focus(lg.season)
		if not n.is_empty():
			var c := _goal_cell(row, "前世笔记", str(n["title"]), _step_text(n), float(n["p"]), Tok.WIN, "符文三选一。%s" % str(n["pay"]), compact)
			c.tooltip_text = "%s\n%s\n点击看全部笔记。" % [n["note"], n["how"]]
			click(c, func() -> void: lg._set_tab("notes"))
	return row

static func _step_text(n: Dictionary) -> String:
	for st in n["steps"]:
		if not bool(st[1]):
			return "下一步：" + str(st[0])
	return "已经准备好了"

func _goal_cell(row: Node, kind: String, title: String, text: String, p: float, col: Color, reward: String, compact: bool) -> PanelContainer:
	var c := PanelContainer.new()
	var sb := UITheme.block(Tok.a(Tok.BG1, 0.96), Tok.a(col, 0.75 if not GameSettings.fine_art else 0.30), 14, 6, 3, 2)
	sb.content_margin_left = 12
	sb.content_margin_right = 12
	c.add_theme_stylebox_override("panel", sb)
	grow(c)
	c.custom_minimum_size.x = 120
	c.mouse_filter = Control.MOUSE_FILTER_PASS
	c.tooltip_text = ("奖励：" + reward) if reward != "" else ""
	row.add_child(c)
	var v := vb(c, 1)
	var h := hb(v, 6)
	lab(h, kind, "LabelHint", col)
	var tl := lab(h, title, "LabelBody" if not compact else "")
	grow(tl)
	tl.clip_text = true
	tl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	var h2 := hb(v, 8)
	meter(h2, p, col, 8, 56.0)
	var t := lab(h2, text, "LabelHint", Tok.T2)
	grow(t)
	t.clip_text = true
	t.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	return c

# ============================================================ 战队 · 我们
var fine_team = null            # the page of the new look (ui/fine/team.gd)
func team_page(body: Node) -> void:
	if GameSettings.fine_art:
		if fine_team == null:
			fine_team = preload("res://ui/fine/team.gd").new()
			fine_team.pg = self
		fine_team.build(body)
		return
	var w: Dictionary = lg.season["world"]
	var ids: Array = World.team(w, str(lg.season["human"]))["players"]
	if not ids.has(sel):
		sel = str(ids[0]) if not ids.is_empty() else ""
	var row := hb(body, 10)
	for pid in ids:
		_player_card(row, str(pid), str(pid) == sel)
	_coach_card(row)
	if sel == "":
		return
	var p: Dictionary = w["players"][sel]
	var cols := hb(body, 10)
	_attr_panel(cols, p)
	_dir_panel(cols, p)
	_rune_panel(cols, p)

func _pick(pid: String) -> void:
	sel = pid
	lg.refresh()

func _player_card(row: Node, pid: String, on: bool) -> void:
	var p: Dictionary = lg.season["world"]["players"][pid]
	var col := Tok.role_color(str(p["role"]))
	var c := card(row, col if on else null, on, 10)
	grow(c)
	click(c, _pick.bind(pid))
	var v := vb(c, 6)
	var h := hb(v, 10)
	h.add_child(_face(pid, 72))
	var t := vb(h, 2)
	lab(t, str(p["name"]), "LabelBody")
	var h1 := hb(t, 6)
	chip(h1, role_name(str(p["role"])), col)
	lab(h1, "%.1f" % World.rating(p), "", Tok.T1, HORIZONTAL_ALIGNMENT_LEFT, 24).tooltip_text = "平均能力"
	var ks := keys_of(p)
	var h2 := hb(v, 6)
	for i in 2:
		var a: int = int(p["attrs"][ks[i]])
		chip(h2, "%s %d" % [Profiles.ATTR_NAMES[ks[i]], a], attr_col(a))
	var f: float = float(p.get("fatigue", 0.0))
	var h3 := hb(v, 6)
	lab(h3, "疲劳", "LabelHint")
	meter(h3, f / 100.0, Tok.WIN if f < 40.0 else (Tok.WARN if f < 70.0 else Tok.LOSE), 8)
	var sat: float = float(p.get("sat", 70.0))
	lab(h3, "满意" if sat >= 65.0 else ("一般" if sat >= 40.0 else "不满"), "LabelHint", Tok.WIN if sat >= 65.0 else (Tok.WARN if sat >= 40.0 else Tok.LOSE))

func _coach_card(row: Node) -> void:
	var w: Dictionary = lg.season["world"]
	var st := Coach.of(w, str(lg.season["human"]))
	var c := card(row, null if not st.is_empty() else Tok.LOSE, false, 10)
	c.custom_minimum_size.x = 170
	var v := vb(c, 6)
	if st.is_empty():
		lab(v, "没有主教练", "LabelBody", Tok.LOSE)
		wrapl(lab(v, "比赛能力 -0.4，训练 ×0.85", "LabelHint", Tok.T2))
		btn(v, "去请一位", _go_coach, "ButtonPrimary")
		return
	var h := hb(v, 8)
	h.add_child(avatar(face_path(st, str(st["id"])), 56, Tok.WARN))
	var t := vb(h, 2)
	lab(t, str(st["name"]), "LabelBody")
	lab(t, "主教练", "LabelHint")
	var b: Dictionary = Coach.block(st)
	var h2 := hb(v, 4)
	for k in Coach.ATTRS:
		chip(h2, "%s%d" % [Coach.ATTR_NAMES[k], int(b.get(k, 10))], Tok.CYAN, str(Coach.ATTR_DESC[k]))
	for sk in b.get("skills", []):
		chip(v, str(Coach.SKILLS[sk]["name"]), Tok.WARN, str(Coach.SKILLS[sk]["desc"]))

func _go_coach() -> void:
	market_view = "coach"
	lg._open_app("market")

func _attr_panel(cols: Node, p: Dictionary) -> void:
	var c := card(cols, null, false, 12)
	grow(c)
	var v := vb(c, 6)
	lab(v, "能力", "LabelBody")
	var keys: Array = Growth.DIRS[Growth.dir_of(p)]["keys"]
	for k in Profiles.ATTRS:
		var a: int = int(p["attrs"][k])
		var h := hb(v, 8)
		var key: bool = keys.has(k)
		var nm := lab(h, ("★" if key else "") + str(Profiles.ATTR_NAMES[k]), "", Tok.WARN if key else Tok.T2)
		nm.custom_minimum_size.x = 52
		meter(h, float(a) / 20.0, attr_col(a), 10)
		var need: float = Training.need(a)
		var num := lab(h, str(a), "LabelBody", Tok.T1, HORIZONTAL_ALIGNMENT_RIGHT)
		num.custom_minimum_size.x = 24
		h.mouse_filter = Control.MOUSE_FILTER_PASS
		h.tooltip_text = "%s %d · 下一点 %d%%%s" % [Profiles.ATTR_NAMES[k], a, int(100.0 * float((p["xp"] as Dictionary).get(k, 0.0)) / need),
			"\n关键能力：到 14 / 16 / 18 时，全员能力各加一截" if key else ""]
	var pk: float = Growth.peak(p)
	var h2 := hb(v, 6)
	chip(h2, "专精 +%.2f" % pk, Tok.AMBER if pk > 0.0 else Tok.T3, "两项关键能力（★）每到 14 / 16 / 18，比赛中全部能力 +0.25 / +0.35 / +0.45。练长处，会越来越值钱。")
	_focus_box(h2, p)

func _focus_box(parent: Node, p: Dictionary) -> OptionButton:
	var pid: String = str(p["id"])
	var ob := OptionButton.new()
	grow(ob)
	ob.clip_text = true
	ob.fit_to_longest_item = false
	ob.custom_minimum_size = Vector2(150, 32)
	ob.tooltip_text = "每个训练日练什么。自动：按成长方向，挑收益最高的练。"
	ob.add_item("训练：自动（%s）" % Training.plan_text(Growth.auto_plan(p)).replace("训练 ", "").replace("练英雄 ", ""))
	ob.set_item_metadata(0, "")
	var cur: String = Training.plan_of(lg.season, pid)
	var n := 1
	var s := 0
	for o in Training.options(p):
		if str(o[0]) == "rest":
			continue
		ob.add_item(str(o[1]))
		ob.set_item_metadata(n, str(o[0]))
		if str(o[0]) == cur:
			s = n
		n += 1
	ob.select(s)
	ob.item_selected.connect(lg._set_focus.bind(pid, ob))
	parent.add_child(ob)
	return ob

func _dir_panel(cols: Node, p: Dictionary) -> void:
	var c := card(cols, null, false, 12)
	grow(c)
	c.size_flags_stretch_ratio = 1.25
	var v := vb(c, 6)
	var cur := Growth.dir_of(p)
	var head := hb(v, 6)
	lab(head, "成长方向", "LabelBody")
	for d in Growth.dirs_of(str(p["role"])):
		var on: bool = d == cur
		var b := btn(head, str(Growth.DIRS[d]["name"]), _set_dir.bind(str(p["id"]), d), "ButtonTabOn" if on else "ButtonTab", 56, 30)
		var ks := []
		for k in Growth.DIRS[d]["keys"]:
			ks.append(str(Profiles.ATTR_NAMES[k]))
		b.tooltip_text = "%s\n关键能力：%s%s" % [Growth.DIRS[d]["line"], "、".join(PackedStringArray(ks)), "" if on else "\n换方向：保留一半成长点"]
	lab(v, "%s · %s" % [Growth.DIRS[cur]["name"], Growth.DIRS[cur]["line"]], "LabelHint", Tok.WARN)
	var n := Growth.nodes(p)
	var nd: Array = Growth.DIRS[cur]["nodes"]
	for i in nd.size():
		var got: bool = i < n
		var box := PanelContainer.new()
		box.add_theme_stylebox_override("panel", UITheme._box(Tok.a(Tok.WIN, 0.16) if got else Tok.a(Tok.BG0, 0.5), Tok.WIN if got else (Tok.AMBER if i == n else Tok.a(Tok.LINE, 0.7)), 10, 6, 2))
		v.add_child(box)
		var h := hb(box, 8)
		lab(h, "✓" if got else str(i + 1), "LabelBody", Tok.WIN if got else (Tok.AMBER if i == n else Tok.T3)).custom_minimum_size.x = 18
		var t := vb(h, 0)
		lab(t, str(nd[i][1]), "", Tok.T1 if got or i == n else Tok.T2)
		wrapl(lab(t, str(nd[i][2]), "LabelHint", Tok.T2))
	var h2 := hb(v, 8)
	h2.mouse_filter = Control.MOUSE_FILTER_PASS
	h2.tooltip_text = "训练日 +1，上场打一个系列赛 +2"
	var need: float = float(nd[mini(n, nd.size() - 1)][0])
	lab(h2, "成长点 %d / %d" % [int(p.get("dirxp", 0.0)), int(need)] if n < nd.size() else "全部解锁", "LabelHint", Tok.T2)
	meter(h2, Growth.node_progress(p), Tok.AMBER, 8)

func _set_dir(pid: String, d: String) -> void:
	Growth.set_dir(lg.season["world"]["players"][pid], d)
	lg._autosave()
	lg.refresh()

func _rune_panel(cols: Node, p: Dictionary) -> void:
	var w: Dictionary = lg.season["world"]
	var c := card(cols, null, false, 12)
	grow(c)
	c.size_flags_stretch_ratio = 1.15
	var v := vb(c, 6)
	var pid: String = str(p["id"])
	var head := hb(v, 6)
	grow(lab(head, "符文 %d / %d" % [Growth.worn(p).size(), Growth.slots(p)], "LabelBody"))
	if not Growth.stock(w).is_empty():
		btn(head, "全队自动穿戴", _auto_runes, "ButtonText", 0, 28)
	var slots := hb(v, 8)
	for i in Growth.slots(p):
		var has: bool = i < Growth.worn(p).size()
		var rid: String = str(Growth.worn(p)[i]) if has else ""
		_rune_tile(slots, rid, 0, "卸下" if has else "", _unequip.bind(pid, rid) if has else Callable())
	var st: Dictionary = Growth.stock(w)
	var fit := []
	for rid in RunesDB.POOL:
		if st.has(rid) and Growth.rune_fits(str(rid), p):
			fit.append(rid)
	if fit.is_empty():
		wrapl(lab(v, "赢下系列赛，就能从三枚符文里挑一枚。" if st.is_empty() else "仓库里没有适合他的符文。", "LabelHint", Tok.T2))
	else:
		lab(v, "仓库 · 点一下穿上", "LabelHint")
		var g := HFlowContainer.new()
		g.add_theme_constant_override("h_separation", 6)
		g.add_theme_constant_override("v_separation", 6)
		v.add_child(g)
		for rid in fit:
			_rune_tile(g, str(rid), int(st[rid]), "穿上", _equip.bind(pid, str(rid)))
	# signature heroes: how far from 大师
	for hid in p.get("sig", {}):
		var pr: float = float(p["prof"].get(hid, 0.0))
		var sg := Profiles.signature(p, str(hid))
		if sg == "":
			continue
		var on: bool = pr >= Growth.SIG_PROF
		var h := hb(v, 8)
		h.mouse_filter = Control.MOUSE_FILTER_PASS
		h.tooltip_text = "招牌能力「%s」：%s\n熟练度到 90（大师）后，他用%s时生效。" % [RunesDB.SIGNATURES[sg]["name"], RunesDB.SIGNATURES[sg]["desc"], HeroesDB.HEROES[hid]["name"]]
		h.add_child(avatar(Art.hero_path(hid), 40, Tok.AMBER if on else Tok.LINE))
		var t := vb(h, 1)
		lab(t, "%s ·「%s」" % [HeroesDB.HEROES[hid]["short"], RunesDB.SIGNATURES[sg]["name"]], "", Tok.AMBER if on else Tok.T2)
		var hh := hb(t, 6)
		meter(hh, pr / 90.0, Tok.AMBER if on else Tok.CYAN, 8)
		lab(hh, "已生效" if on else "%d / 90" % int(pr), "LabelHint")

func _rune_tile(parent: Node, rid: String, n: int, act: String, cb: Callable) -> void:
	var c := PanelContainer.new()
	var col: Color = Color(str(RunesDB.RUNES[rid]["col"])) if rid != "" else Tok.LINE
	c.add_theme_stylebox_override("panel", UITheme.block(Tok.a(col, 0.22) if rid != "" else Tok.a(Tok.BG0, 0.5), Tok.a(col, 0.8), 12, 4, 3, 2))
	c.custom_minimum_size = Vector2(84, 56)
	parent.add_child(c)
	var v := vb(c, 0)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	if rid == "":
		lab(v, "空位", "LabelHint", null, HORIZONTAL_ALIGNMENT_CENTER)
		return
	var ic := pic(RUNE_ICON % rid, 32)
	ic.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(ic)
	lab(v, str(RunesDB.RUNES[rid]["name"]) + (" ×%d" % n if n > 1 else ""), "LabelHint", Tok.T1, HORIZONTAL_ALIGNMENT_CENTER)
	c.tooltip_text = "%s：%s\n点击%s" % [RunesDB.RUNES[rid]["name"], RunesDB.RUNES[rid]["desc"], act]
	if cb.is_valid():
		click(c, cb)

func _equip(pid: String, rid: String) -> void:
	Growth.equip(lg.season["world"], pid, rid)
	lg._autosave()
	lg.refresh()

func _unequip(pid: String, rid: String) -> void:
	Growth.unequip(lg.season["world"], pid, rid)
	lg._autosave()
	lg.refresh()

func _auto_runes() -> void:
	Growth.auto_equip(lg.season["world"], str(lg.season["human"]))
	lg._autosave()
	lg.refresh()

# ============================================================ 战队 · 基地
func base_page(body: Node) -> void:
	var w: Dictionary = lg.season["world"]
	var money: int = Finance.money(w)
	var h0 := hb(body, 10)
	lab(h0, "资金 %d" % money, "LabelH", Tok.WARN)
	lab(h0, "每周净收入 %+d" % int(Finance.weekly_sheet(lg.season)["net"]), "LabelT2")
	var row := hb(body, 10)
	for r in Growth.BASE_ORDER:
		var lv: int = Growth.level(w, r)
		var c := card(row, Tok.WIN if lv > 0 else null, false, 12)
		grow(c)
		var v := vb(c, 8)
		var ic := pic(BASE_ICON % r, 132, 96)
		ic.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		ic.modulate = Color.WHITE if lv > 0 else Color(0.6, 0.58, 0.72)
		v.add_child(ic)
		var h := hb(v, 6)
		grow(lab(h, str(Growth.BASE[r]["name"]), "LabelH"))
		for i in Growth.BASE_MAX:
			var dot := PanelContainer.new()
			var dc := Tok.AMBER if i < lv else Tok.BG0
			dot.add_theme_stylebox_override("panel", UITheme._box(dc, Tok.edge(Tok.AMBER) if i < lv else Tok.LINE, 6, 0, 2))
			dot.custom_minimum_size = Vector2(14, 14)
			dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			h.add_child(dot)
		wrapl(lab(v, str(Growth.BASE[r]["desc"]), "LabelT2"))
		var cost: int = Growth.next_cost(w, r)
		if cost < 0:
			chip(v, "满级", Tok.AMBER)
		else:
			var b := btn(v, ("建造 %d" if lv == 0 else "升级 %d") % cost, _upgrade.bind(r), "ButtonPrimary" if money >= cost else "")
			b.disabled = money < cost
	wrapl(lab(body, "每一级每周维护费 %d。升级后，网咖里会看得到变化。" % Growth.BASE_UPKEEP, "LabelHint"))

func _upgrade(room: String) -> void:
	var r: Dictionary = Growth.upgrade(lg.season, room)
	lg.shell.notify("team", str(r["why"]))
	lg._autosave()
	lg.refresh()

# ============================================================ 战队 · 对手
var rival := ""
func rivals_page(body: Node) -> void:
	var s: Dictionary = lg.season
	var ids: Array = []
	var own: String = Season.human_league(s)
	for lgx in ([own, "pro", "sec"] if own != "" else ["pro", "sec"]):
		for tid in s["leagues"][lgx]["teams"]:
			if not ids.has(str(tid)) and str(tid) != str(s["human"]):
				ids.append(str(tid))
	var hs := Season.human_series(s)
	if rival == "" or not ids.has(rival):
		rival = str(ids[0])
		if not hs.is_empty():
			rival = str(hs["b"]) if str(hs["a"]) == str(s["human"]) else str(hs["a"])
	var g := HFlowContainer.new()
	g.add_theme_constant_override("h_separation", 6)
	g.add_theme_constant_override("v_separation", 6)
	body.add_child(g)
	for tid in ids:
		var t := World.team(s["world"], tid)
		var b := btn(g, "%s %.1f" % [t["short"], Stories.team_rating(s, tid)], _pick_rival.bind(tid), "ButtonTabOn" if tid == rival else "", 104, 34)
		b.tooltip_text = "%s · %s" % [t["name"], World.LEAGUE_NAMES.get(str(t["league"]), "")]
	if not World.team(s["world"], rival).has("players"):
		return
	var t2 := World.team(s["world"], rival)
	var h := hb(body, 10)
	lab(h, str(t2["name"]), "LabelTitle")
	chip(h, str(World.LEAGUE_NAMES.get(str(t2["league"]), "")), Tok.CYAN)
	if str(t2.get("coach", "")) != "":
		chip(h, "主教练 %s" % World.display_name(s["world"], str(t2["coach"])), Tok.WARN, Coach.line(s["world"], str(t2["coach"])))
	var row := hb(body, 10)
	for pid in t2["players"]:
		var p: Dictionary = s["world"]["players"][pid]
		var c := card(row, null, false, 10)
		grow(c)
		var v := vb(c, 6)
		var hh := hb(v, 8)
		hh.add_child(_face(str(pid), 64))
		var tt := vb(hh, 2)
		lab(tt, str(p["name"]), "LabelBody")
		var h1 := hb(tt, 6)
		chip(h1, role_name(str(p["role"])), Tok.role_color(str(p["role"])))
		lab(h1, "%.1f" % World.rating(p), "", Tok.T1, HORIZONTAL_ALIGNMENT_LEFT, 24)
		var ks := keys_of(p)
		var h2 := hb(v, 6)
		for i in 2:
			chip(h2, "%s %d" % [Profiles.ATTR_NAMES[ks[i]], int(p["attrs"][ks[i]])], attr_col(int(p["attrs"][ks[i]])))
		var h3 := hb(v, 4)
		for hid in top_heroes(p, 3):
			var av := avatar(Art.hero_path(hid), 44, Tok.AMBER if Growth.sig_ready(p, hid) else Tok.LINE)
			av.mouse_filter = Control.MOUSE_FILTER_PASS
			av.tooltip_text = "%s · %s" % [HeroesDB.HEROES[hid]["name"], Profiles.stage(p, hid)[1]]
			h3.add_child(av)
		if str(p.get("tagline", "")) != "":
			wrapl(lab(v, str(p["tagline"]), "LabelHint", Tok.T2))

static func top_heroes(p: Dictionary, n: int) -> Array:
	var hs: Array = (p["prof"] as Dictionary).keys()
	hs.sort_custom(func(x, y): return float(p["prof"][x]) > float(p["prof"][y]))
	return hs.slice(0, n)

func _pick_rival(tid: String) -> void:
	rival = tid
	lg.refresh()

# ============================================================ 日历 · 日程
static var ACT_COL: Dictionary:          # follows the colour scheme
	get: return {"train": Tok.AMBER, "rest": Tok.WIN, "scout": Tok.CYAN, "stream": Tok.PINK, "bond": Tok.WARN}

func calendar_page(body: Node) -> void:
	var s: Dictionary = lg.season
	var w: Dictionary = s["world"]
	if str(s["phase"]) == "done":
		wrapl(lab(body, "休赛期", "LabelTitle"))
		wrapl(lab(body, "现在是转会周：在「转会」里签人，处理完在任务栏点「结束转会周，开赛」。" if s.has("window") else "处理完续约后，在任务栏进入休赛期 · 转会周。", "LabelBody", Tok.T2))
		return
	var c: Dictionary = Calendar.ensure(s)
	var today: int = int(c["day"])
	var wk: int = Calendar.week_index(s)
	var ids: Array = World.team(w, str(s["human"]))["players"]
	var hs: Dictionary = Season.human_series(s)
	var opp := ""
	if not hs.is_empty():
		opp = lg._tname(str(hs["b"]) if str(hs["a"]) == str(s["human"]) else str(hs["a"]))
	var row := hb(body, 8)
	for d in 7:
		var dt: Dictionary = Calendar.date(s, wk, d)
		var past: bool = d < today
		var match_day: bool = d == Calendar.MATCH_DAY
		var free: bool = d == Calendar.FREE_DAY
		var act: String = "match" if match_day else ("weekend" if free else Calendar.activity(s, d))
		var col: Color = Tok.LOSE if match_day else (Tok.WIN if free else ACT_COL.get(act, Tok.CYAN))
		var cd := card(row, col if d == today else null, d == today, 8)
		grow(cd)
		cd.custom_minimum_size.y = 150
		cd.modulate = Color(0.62, 0.6, 0.75) if past else Color.WHITE
		var v := vb(cd, 4)
		v.alignment = BoxContainer.ALIGNMENT_CENTER
		lab(v, "%s %d/%d" % [Calendar.DAY_NAMES[d], int(dt["m"]), int(dt["d"])], "LabelHint", Tok.T1 if d == today else Tok.T2, HORIZONTAL_ALIGNMENT_CENTER)
		var ic := pic(ACT_ICON % act, 64)
		ic.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		v.add_child(ic)
		if match_day:
			var res := ""
			if not hs.is_empty() and Series.done(hs):
				res = "%d : %d" % [int(hs["score"][0]), int(hs["score"][1])]
			wrapl(lab(v, ("对 %s %s" % [opp, res]) if opp != "" else "没有比赛", "", Tok.T1, HORIZONTAL_ALIGNMENT_CENTER))
		elif free:
			wrapl(lab(v, _sunday(), "", Tok.T2, HORIZONTAL_ALIGNMENT_CENTER))
		elif past:
			lab(v, "%s ✓" % Calendar.ACTS[act]["name"], "", Tok.T2, HORIZONTAL_ALIGNMENT_CENTER)
		else:
			var ob := OptionButton.new()
			ob.fit_to_longest_item = false
			for i in Calendar.ACT_ORDER.size():
				ob.add_item(str(Calendar.ACTS[Calendar.ACT_ORDER[i]]["name"]))
				ob.set_item_tooltip(i, str(Calendar.ACTS[Calendar.ACT_ORDER[i]]["desc"]))
				if Calendar.ACT_ORDER[i] == act:
					ob.select(i)
			ob.tooltip_text = str(Calendar.ACTS[act]["desc"])
			ob.item_selected.connect(lg._set_day_act.bind(d))
			v.add_child(ob)
	# the players: fatigue now and on match day, focus, single days off
	var g := GridContainer.new()
	g.columns = 2
	g.add_theme_constant_override("h_separation", 10)
	g.add_theme_constant_override("v_separation", 10)
	body.add_child(g)
	for pid in ids:
		var p: Dictionary = w["players"][pid]
		var cd2 := card(g, null, false, 8)
		grow(cd2)
		var h := hb(cd2, 10)
		h.add_child(_face(str(pid), 56))
		var v2 := vb(h, 4)
		var h1 := hb(v2, 8)
		lab(h1, str(p["name"]), "LabelBody").custom_minimum_size.x = 64
		var f: float = float(p.get("fatigue", 0.0))
		var fx := forecast(str(pid))
		meter(h1, f / 100.0, Tok.WIN if f < 40.0 else (Tok.WARN if f < 70.0 else Tok.LOSE), 8, 60.0)
		var ft := lab(h1, "疲劳 %d → 比赛日 %d" % [int(f), int(fx)], "LabelHint", Tok.LOSE if fx >= 70.0 else Tok.T2)
		ft.mouse_filter = Control.MOUSE_FILTER_PASS
		ft.tooltip_text = "按现在的安排，比赛日的疲劳。到 70 比赛能力 -1，到 90 -2。"
		var h2 := hb(v2, 6)
		_focus_box(h2, p)
		var days := hb(h2, 3)
		for d in Calendar.WORK_DAYS:
			var off: bool = Calendar.is_off(s, str(pid), d)
			var b := Kit.button("休" if off else str(Calendar.DAY_NAMES[d]).right(1), "ButtonTabOn" if off else "ButtonTab", lg._toggle_off.bind(str(pid), d))
			b.custom_minimum_size = Vector2(28, 28)
			b.disabled = d < today
			b.tooltip_text = "%s单独放一天假（疲劳 -%d）" % ["取消" if off else "给他", int(Calendar.REST)]
			days.add_child(b)
	var h9 := hb(body, 10)
	var c1 := card(h9, null, false, 10)
	grow(c1)
	var v1 := vb(c1, 2)
	lab(v1, "本周记录", "LabelBody")
	var log: Array = c["log"]
	if log.is_empty():
		lab(v1, "还没有。点任务栏的「下一件事」，日子就会往前走。", "LabelHint", Tok.T2)
	for e in log:
		wrapl(lab(v1, str(e["text"]), "LabelHint", Tok.T2))
	var c3 := card(h9, null, false, 10)
	grow(c3)
	var v3 := vb(c3, 2)
	lab(v3, "接下来的比赛", "LabelBody")
	var n_up := 0
	if str(s["phase"]) != "city":
		for x in Calendar.fixtures(s):
			if int(x["week"]) < int(s["week"]) or n_up >= 4 or Series.done(x["series"]):
				continue
			n_up += 1
			lab(v3, "%s  对 %s" % [x["date"], lg._tname(str(x["opp"]))], "LabelHint", Tok.T2)
	if n_up == 0:
		lab(v3, "常规赛之后：季后赛、附加赛，各占一周。", "LabelHint", Tok.T2)

func _sunday() -> String:
	if not Weekend.due(lg.season):
		return "休息日"
	var wk: Dictionary = Weekend.state(lg.season)
	match str(wk["state"]):
		"offered": return "群里在约，等你选"
		"done":
			var pk: String = str(wk["picked"])
			return "宅着休息" if pk == "rest" else str(Weekend.DB.EVENTS.get(pk, {}).get("title", ""))
	return "比赛后有安排"

## fatigue of a player on match day if the plan stays as it is
func forecast(pid: String) -> float:
	var s: Dictionary = lg.season
	var w: Dictionary = s["world"]
	var f: float = float(w["players"][pid].get("fatigue", 0.0))
	var extra: float = Coach.train_fatigue_extra(w, str(s["human"]))
	for d in range(Calendar.day(s), Calendar.WORK_DAYS):
		var act: String = "rest" if Calendar.is_off(s, pid, d) else Calendar.activity(s, d)
		match act:
			"train": f += Calendar.TRAIN_FATIGUE + extra
			"rest": f -= Calendar.REST
			"scout": f += 2.0
			"stream": f += 4.0
			"bond": f -= 6.0
		f = clampf(f - Calendar.DAILY_RECOVER - Growth.recover_extra(w), 0.0, 100.0)
	return f

# ============================================================ 转会
func market_page(body: Node) -> void:
	var s: Dictionary = lg.season
	var w: Dictionary = s["world"]
	var open: bool = Market.window_open(s)
	var head := hb(body, 6)
	for x in [["pick", "推荐"], ["coach", "教练"], ["free", "自由球员"], ["clubs", "其他俱乐部"], ["mine", "我们的队员"]]:
		btn(head, str(x[1]), _market_tab.bind(str(x[0])), "ButtonTabOn" if market_view == x[0] else "ButtonTab", 84, 32)
	if lg.market_msg != "":
		var mc := card(body, Tok.WARN, false, 8)
		wrapl(lab(mc, lg.market_msg, "", Tok.WARN))
	match market_view:
		"coach": _market_coach(body)
		"mine": _market_mine(body, open)
		"free": _market_list(body, Market.free_agents(s, 16), open)
		"clubs":
			var h := hb(body, 6)
			for lx in ["sec", "pro"]:
				btn(h, str(World.LEAGUE_NAMES[lx]), lg._set_market_league.bind(lx), "ButtonTabOn" if lg.market_league == lx else "ButtonTab", 96, 30)
			_market_list(body, Market.targets(s, lg.market_league).slice(0, 16), open)
		_: _market_pick(body, open)

func _market_tab(v: String) -> void:
	market_view = v
	lg.refresh()

func _market_pick(body: Node, open: bool) -> void:
	var s: Dictionary = lg.season
	if s.has("window"):
		_rumours(body, open)
	lab(body, "请得起、又有一技之长的人", "LabelBody")
	var row := hb(body, 10)
	var list: Array = Market.recommend(s, 3)
	if list.is_empty():
		wrapl(lab(body, "眼下没有合适的人。", "LabelT2"))
	for x in list:
		var p: Dictionary = s["world"]["players"][str(x["pid"])]
		var c := card(row, Tok.AMBER, false, 12)
		grow(c)
		var v := vb(c, 6)
		var h := hb(v, 10)
		h.add_child(_face(str(x["pid"]), 80))
		var t := vb(h, 2)
		lab(t, str(p["name"]), "LabelH")
		var h1 := hb(t, 6)
		chip(h1, role_name(str(p["role"])), Tok.role_color(str(p["role"])))
		lab(h1, "%d 岁" % int(p["age"]), "LabelT2")
		var ks := keys_of(p)
		var h2 := hb(v, 6)
		for i in 2:
			chip(h2, "%s %d" % [Profiles.ATTR_NAMES[ks[i]], int(p["attrs"][ks[i]])], attr_col(int(p["attrs"][ks[i]])))
		wrapl(lab(v, str(x["why"]), "", Tok.T1))
		wrapl(lab(v, "周薪 %d · %s" % [int(Finance.PAY[str(x["pay"])]), x["label"]], "LabelHint", Tok.T2))
		var b := btn(v, "签下 %d" % int(x["fee"]), lg._market_do.bind("offer", str(x["pid"])), "ButtonPrimary")
		b.disabled = not open or Finance.money(s["world"]) < int(x["fee"])
		b.tooltip_text = "阵容 4 人已满时，会替下对阵容影响最小的一位。" if open else Market.window_text(s)
	wrapl(lab(body, Market.window_text(s) + "。签字费一次付清，合同 2 年。", "LabelHint"))

func _rumours(body: Node, open: bool) -> void:
	var s: Dictionary = lg.season
	var w: Dictionary = s["world"]
	lab(body, "业内传闻：开赛前会被签走的人", "LabelBody")
	var g := GridContainer.new()
	g.columns = 2
	g.add_theme_constant_override("h_separation", 10)
	g.add_theme_constant_override("v_separation", 8)
	body.add_child(g)
	var plan: Array = Season.window_plan(s)
	if plan.is_empty():
		lab(body, "暂时没有传闻。", "LabelT2")
	for x in plan.slice(0, 10):
		var to: String = str(World.team(w, str(x["to"])).get("name", ""))
		var is_coach: bool = str(x["kind"]) == "coach"
		var q: Dictionary = w["staff"][str(x["id"])] if is_coach else w["players"][str(x["id"])]
		var c := card(g, null, false, 8)
		grow(c)
		var h := hb(c, 8)
		h.add_child(avatar(face_path(q, str(x["id"])), 48, Tok.WARN if is_coach else Tok.role_color(str(q.get("role", "")))))
		var t := vb(h, 1)
		lab(t, str(q["name"]) + ("（教练）" if is_coach else ""), "LabelBody")
		lab(t, "%s 在接触" % to, "LabelHint", Tok.T2)
		if is_coach:
			var av: Dictionary = Market.coach_available(s, str(x["id"]))
			var b := btn(h, "抢先聘请" if bool(av.get("ok", false)) else "请不动", lg._market_do.bind("coach", str(x["id"])), "", 110)
			b.disabled = not bool(av.get("ok", false))
			b.tooltip_text = str(av.get("why", ""))
		else:
			var free: bool = str(q.get("team", "")) == ""
			var fee: int = Market.signing_fee(q) if free else Market.asking_price(w, str(x["id"]))
			var b2 := btn(h, "抢先签下 %d" % fee, lg._market_do.bind("offer", str(x["id"])), "", 130)
			b2.disabled = not open
			b2.tooltip_text = Market.will_label(Market.willingness(s, str(x["id"]), str(s["human"])))
	var news: Array = s["window"].get("news", [])
	if not news.is_empty():
		wrapl(lab(body, "休赛期动态：" + "；".join(PackedStringArray(news.slice(0, 4))) + ("……" if news.size() > 4 else ""), "LabelHint", Tok.T2))

func _market_list(body: Node, list: Array, open: bool) -> void:
	var g := GridContainer.new()
	g.columns = 2
	g.add_theme_constant_override("h_separation", 10)
	g.add_theme_constant_override("v_separation", 8)
	body.add_child(g)
	for x in list:
		var p: Dictionary = lg.season["world"]["players"][str(x["pid"])]
		var c := card(g, null, false, 8)
		grow(c)
		var h := hb(c, 8)
		h.add_child(_face(str(x["pid"]), 52))
		var t := vb(h, 2)
		var h1 := hb(t, 6)
		lab(h1, str(p["name"]), "LabelBody")
		chip(h1, role_name(str(p["role"])), Tok.role_color(str(p["role"])))
		lab(h1, "%.1f" % World.rating(p), "LabelBody", Tok.WARN)
		lab(h1, "%d岁%s" % [int(p["age"]), (" · " + str(World.team(lg.season["world"], str(x["tid"]))["short"])) if x.has("tid") else ""], "LabelHint")
		var ks := keys_of(p)
		var h2 := hb(t, 6)
		for i in 2:
			chip(h2, "%s %d" % [Profiles.ATTR_NAMES[ks[i]], int(p["attrs"][ks[i]])], attr_col(int(p["attrs"][ks[i]])))
		lab(h2, str(x["label"]), "LabelHint", {"很想来": Tok.WIN, "考虑": Tok.WARN}.get(str(x["label"]), Tok.LOSE))
		var b := btn(h, ("报价 %d" if x.has("tid") else "签约 %d") % int(x["fee"]), lg._market_do.bind("offer", str(x["pid"])), "", 116)
		b.disabled = not open
		b.tooltip_text = "周薪 %d，合同 2 年" % int(Finance.PAY[str(x["pay"])])

func _market_mine(body: Node, open: bool) -> void:
	var s: Dictionary = lg.season
	var w: Dictionary = s["world"]
	for pid in World.team(w, str(s["human"]))["players"]:
		var p: Dictionary = w["players"][pid]
		var c := card(body, null, false, 8)
		var h := hb(c, 10)
		h.add_child(_face(str(pid), 52))
		var t := vb(h, 2)
		var h1 := hb(t, 6)
		lab(h1, str(p["name"]), "LabelBody")
		chip(h1, role_name(str(p["role"])), Tok.role_color(str(p["role"])))
		lab(h1, "%.1f" % World.rating(p), "LabelBody", Tok.WARN)
		lab(t, "合同 %d 年 · 周薪 %d · 身价 %d" % [int(p["contract"]["years"]), int(Finance.PAY[str(p["contract"]["pay"])]), Market.value(p)], "LabelHint", Tok.T2)
		if str(pid) == Cast.PROTAGONIST:
			chip(h, "队长", Tok.AMBER)
			continue
		var b: Dictionary = Market.buyer(s, str(pid))
		var sb := btn(h, "出售 %d" % int(b["fee"]) if not b.is_empty() else "无人报价", lg._market_do.bind("sell", str(pid)), "", 130)
		sb.disabled = b.is_empty() or not open
		if not b.is_empty():
			sb.tooltip_text = "买家：%s" % World.team(w, str(b["tid"]))["name"]
		btn(h, "解约（赔 %d）" % Market.release_cost(p), lg._market_do.bind("release", str(pid)), "ButtonDanger", 140)

func _market_coach(body: Node) -> void:
	var s: Dictionary = lg.season
	var w: Dictionary = s["world"]
	var cur := Coach.of(w, str(s["human"]))
	if cur.is_empty():
		wrapl(lab(body, "现在没有主教练：比赛中全员能力 -0.4，训练成长 ×0.85。", "LabelBody", Tok.LOSE))
	else:
		_coach_row(body, str(cur["id"]), "现任 · 周薪 %d" % Coach.pay_of(cur), "确认解雇（赔 %d）" % Coach.fire_cost(s) if lg.coach_fire_armed else "解雇（赔 %d）" % Coach.fire_cost(s), lg._coach_fire, true, Tok.AMBER)
	var ids: Array = (w["staff"] as Dictionary).keys()
	ids.sort_custom(func(a, b):
		var oa: bool = bool(Market.coach_available(s, str(a)).get("ok", false))
		var ob: bool = bool(Market.coach_available(s, str(b)).get("ok", false))
		return oa and not ob or (oa == ob and str(a) < str(b)))
	for sid in ids:
		if str(sid) == str(cur.get("id", "")):
			continue
		var av: Dictionary = Market.coach_available(s, str(sid))
		if bool(av.get("show", false)):
			_coach_row(body, str(sid), str(av["why"]), "聘请" if cur.is_empty() else "换帅（赔 %d）" % Coach.fire_cost(s), lg._market_do.bind("coach", str(sid)), bool(av["ok"]), null)

func _coach_row(body: Node, sid: String, extra: String, act: String, cb: Callable, ok: bool, accent) -> void:
	var st: Dictionary = lg.season["world"]["staff"][sid]
	var b: Dictionary = Coach.block(st)
	var c := card(body, accent, false, 8)
	var h := hb(c, 10)
	h.add_child(avatar(face_path(st, sid), 52, Tok.WARN))
	var t := vb(h, 2)
	var h1 := hb(t, 6)
	lab(h1, str(st["name"]), "LabelBody")
	for k in Coach.ATTRS:
		chip(h1, "%s %d" % [Coach.ATTR_NAMES[k], int(b.get(k, 0))], attr_col(int(b.get(k, 0))), str(Coach.ATTR_DESC[k]))
	for sk in b.get("skills", []):
		chip(h1, str(Coach.SKILLS[sk]["name"]), Tok.WARN, str(Coach.SKILLS[sk]["desc"]))
	lab(t, "%s · %s" % [st.get("tagline", ""), extra], "LabelHint", Tok.T2)
	var bt := btn(h, act, cb, "", 150)
	bt.disabled = not ok

# ============================================================ 前世笔记
func notes_page(body: Node, narrow: bool) -> void:
	wrapl(lab(body, "你记得的原本的历史。每改写一条，换一枚符文，也换一种人生。", "LabelT2"))
	var g := GridContainer.new()
	g.columns = 1 if narrow else 2
	g.add_theme_constant_override("h_separation", 10)
	g.add_theme_constant_override("v_separation", 10)
	body.add_child(g)
	var shown := {}
	for n in Goals.note_goals(lg.season):
		shown[n["id"]] = true
		if not bool(n["now"]) and str(n["status"]) not in ["changed", "fulfilled"]:
			continue
		var st: String = str(n["status"])
		var col: Color = Tok.WIN if bool(n["won"]) else (Tok.T3 if st == "fulfilled" else ((Tok.MEMORY if GameSettings.fine_art else Tok.AMBER) if int(n["by"]) == int(lg.season["no"]) else Tok.LINE))
		var c := card(g, col, false, 12)
		grow(c)
		var v := vb(c, 5)
		var h := hb(v, 8)
		var tl := lab(h, str(n["title"]), "LabelH")
		grow(tl)
		chip(h, "已改写" if bool(n["won"]) else ("已应验" if st == "fulfilled" else ("已改变" if st == "changed" else "S%d 前" % (int(n["by"]) + 1))), Tok.WIN if bool(n["won"]) else (Tok.T3 if st in ["fulfilled", "changed"] else Tok.AMBER))
		wrapl(lab(v, "前世：" + str(n["note"]), "LabelHint", Tok.T2))
		if st in ["pending", "uncertain"]:
			wrapl(lab(v, str(n["how"])))
			for x in n["steps"]:
				lab(v, ("✓ " if bool(x[1]) else "○ ") + str(x[0]), "", Tok.WIN if bool(x[1]) else Tok.T2)
			meter(v, float(n["p"]), Tok.AMBER, 8)
			wrapl(lab(v, "回报：%s，外加一枚符文" % n["pay"], "LabelHint", Tok.WARN))
	var Story = load("res://game/story/story.gd")
	var rest := []
	for n in Story.notes(lg.season):
		if not shown.has(n["id"]) or (int(Goals.NOTES.get(str(n["id"]), {"by": 0})["by"]) > int(lg.season["no"]) + 1 and str(n["status"]) in ["pending", "uncertain"]):
			rest.append(n)
	if not rest.is_empty():
		lab(body, "还记得的其他事", "LabelBody")
	var tag := {"pending": ["待发生", Tok.T2], "uncertain": ["不确定", Tok.WARN], "fulfilled": ["已应验", Tok.T3], "changed": ["已改变", Tok.WIN]}
	for n in rest:
		var h := hb(body, 8)
		var tg: Array = tag[str(n["status"])]
		chip(h, str(tg[0]), tg[1])
		wrapl(lab(h, ("" if bool(n["clear"]) else "（记不太清）") + str(n["text"]), "", Tok.T2 if str(n["status"]) != "changed" else Tok.T3))

# ============================================================ the 4th player
func pick_page(body: Node, world: Dictionary, eye: bool) -> void:
	lab(body, "选择第四名队员", "LabelTitle")
	var g := GridContainer.new()
	g.columns = 3
	g.add_theme_constant_override("h_separation", 10)
	g.add_theme_constant_override("v_separation", 10)
	body.add_child(g)
	for pid in World.pick_options(world):
		var p: Dictionary = world["players"][pid]
		var known: bool = Cast.CANDIDATES.has(pid)
		var c := card(g, Tok.WARN if known else null, false, 12)
		grow(c)
		var v := vb(c, 6)
		var h := hb(v, 10)
		h.add_child(_face(str(pid), 80))
		var t := vb(h, 2)
		lab(t, str(p["name"]), "LabelH")
		var h1 := hb(t, 6)
		chip(h1, role_name(str(p["role"])), Tok.role_color(str(p["role"])))
		lab(h1, "%d 岁" % int(p["age"]), "LabelT2")
		var ks := keys_of(p)
		var h2 := hb(v, 6)
		for i in 2:
			chip(h2, "%s %d" % [Profiles.ATTR_NAMES[ks[i]], int(p["attrs"][ks[i]])], attr_col(int(p["attrs"][ks[i]])))
		chip(h2, "弱 %s %d" % [Profiles.ATTR_NAMES[ks[5]], int(p["attrs"][ks[5]])], Tok.T3)
		var h3 := hb(v, 4)
		for hid in top_heroes(p, 3):
			var av := avatar(Art.hero_path(hid), 40, Tok.LINE)
			av.mouse_filter = Control.MOUSE_FILTER_PASS
			av.tooltip_text = "%s · %s" % [HeroesDB.HEROES[hid]["name"], Profiles.stage(p, hid)[1]]
			h3.add_child(av)
		wrapl(lab(v, ("前世记忆：%s" % str(p.get("tagline", ""))) if known else "不在记忆里的面孔", "LabelHint", Tok.WARN if known else Tok.T2))
		if eye:
			var pr: Array = p.get("pot_range", [0, 0])
			lab(v, "潜力 %.1f – %.1f" % [float(pr[0]), float(pr[1])], "LabelHint", Tok.WIN)
		btn(v, "选他" if str(p["gender"]) != "f" else "选她", lg._choose_pick.bind(pid), "ButtonPrimary")

# ============================================================ 三选一
## the reward window over everything; on_done after the choice
func reward_window(parent: Control, on_done: Callable) -> Control:
	var e := Growth.pending(lg.season)
	if e.is_empty():
		return null
	var shade := ColorRect.new()
	shade.color = Tok.a(Tok.BG0, 0.78)
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_STOP
	parent.add_child(shade)
	preload("res://ui/fine/dress.gd").page = "reward"
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	shade.add_child(center)
	var v := vb(center, 18)
	lab(v, str(e["title"]), "LabelBig", null, HORIZONTAL_ALIGNMENT_CENTER)
	lab(v, "选一个带走", "LabelBody", Tok.T2, HORIZONTAL_ALIGNMENT_CENTER)
	var row := hb(v, 20)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	for i in (e["opts"] as Array).size():
		var o: String = str(e["opts"][i])
		var d: Dictionary = Growth.option_info(lg.season, o)
		var col := Color(str(d["col"]))
		var c := card(row, col, false, 16)
		c.custom_minimum_size = Vector2(250, 300)
		click(c, func() -> void:
			Growth.take(lg.season, i)
			shade.queue_free()
			on_done.call())
		var cv := vb(c, 10)
		cv.alignment = BoxContainer.ALIGNMENT_CENTER
		var path: String = RUNE_ICON % o
		match str(d["kind"]):
			"money": path = "res://art/toy/act_stream.png"
			"base": path = BASE_ICON % o.substr(5)
			"hero": path = Art.hero_path(str(d["hid"]))
		var ic := pic(path, 120)
		ic.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		cv.add_child(ic)
		lab(cv, str(d["name"]), "LabelTitle", null, HORIZONTAL_ALIGNMENT_CENTER)
		if str(d["kind"]) == "rune":
			var hh := hb(cv, 6)
			hh.alignment = BoxContainer.ALIGNMENT_CENTER
			chip(hh, {2: "普通", 3: "精良", 4: "稀有"}[int(d["w"])], {2: Tok.T2, 3: Tok.CYAN, 4: Tok.AMBER}[int(d["w"])])
			chip(hh, role_name(str(d["role"])) if str(d["role"]) != "" else "通用", Tok.role_color(str(d["role"])))
		var tx := wrapl(lab(cv, str(d["desc"]), "LabelBody", Tok.T1, HORIZONTAL_ALIGNMENT_CENTER), 210)
		tx.size_flags_vertical = Control.SIZE_EXPAND_FILL
	return shade

# ============================================================ 联赛 · 赛程 / 积分榜 / 数据
## one series as a row: club : club, score or date, a button
func _series_card(parent: Node, s: Dictionary, small := false) -> void:
	var h: String = str(lg.season["human"])
	var mine: bool = str(s["a"]) == h or str(s["b"]) == h
	var c := card(parent, Tok.AMBER if mine and not small else null, false, 6 if small else 8)
	grow(c)
	var r := hb(c, 8)
	var kind: String = str({"semi": "半决赛", "final": "决赛", "third": "三四名", "promo": "附加赛", "group": "小组赛"}.get(str(s["kind"]), ""))
	if kind != "":
		chip(r, kind, Tok.CYAN)
	var done: bool = Series.done(s)
	for side in 2:
		var tid := Series.tid(s, side)
		var win: bool = done and str(s["winner"]) == tid
		if side == 1:
			var sc: String = "%d : %d" % [int(s["score"][0]), int(s["score"][1])] if done or (s["maps"] as Array).size() > 0 else "vs"
			lab(r, sc, "" if small else "LabelBody", Tok.WARN if done else Tok.T3, HORIZONTAL_ALIGNMENT_CENTER).custom_minimum_size.x = 48
		var l := lab(r, lg._tname(tid), "" if small else "LabelBody", Tok.AMBER if tid == h else (Tok.T1 if win or not done else Tok.T3), HORIZONTAL_ALIGNMENT_RIGHT if side == 0 else HORIZONTAL_ALIGNMENT_LEFT)
		grow(l)
	if small:
		return
	if done:
		btn(r, "详情", lg._open_series.bind(s), "ButtonText", 60, 30)
	elif Calendar.day(lg.season) >= Calendar.MATCH_DAY:
		btn(r, "进入" if mine else "观战", lg._open_series.bind(s), "ButtonPrimary" if mine else "", 64, 30)
		if not mine:
			btn(r, "出结果", lg._skip_one.bind(s), "ButtonText", 60, 30)

func schedule_page(body: Node) -> void:
	var s: Dictionary = lg.season
	var cols := hb(body, 12)
	var l := vb(cols, 8)
	l.size_flags_stretch_ratio = 1.5
	lab(l, "本轮", "LabelBody")
	var last := ""
	for x in Season.current_series(s):
		var lx: String = str(x.get("league", ""))
		if lx != last:
			last = lx
			lab(l, str({"city": "城市赛", "worlds": "世界赛", "cup": "联赛杯"}.get(lx, World.LEAGUE_NAMES.get(lx, "升降级附加赛"))), "LabelHint", Tok.CYAN)
		_series_card(l, x)
	var r := vb(cols, 6)
	if str(s["phase"]) == "regular":
		lab(r, "我们接下来的对手", "LabelBody")
		var n := 0
		for x in Calendar.fixtures(s):
			if int(x["week"]) > int(s["week"]) and n < 4:
				n += 1
				var h := hb(r, 8)
				lab(h, "第 %d 周" % (int(x["week"]) + 1), "LabelHint").custom_minimum_size.x = 52
				grow(lab(h, lg._tname(str(x["opp"]))))
				lab(h, "%.1f" % Stories.team_rating(s, str(x["opp"])), "", Tok.T2)
	lab(r, "打完的比赛", "LabelBody")
	var done: Array = (s["done"] as Array).duplicate()
	done.reverse()
	done.sort_custom(func(a, b): return _mine(a) and not _mine(b))
	if done.is_empty():
		lab(r, "还没有。", "LabelHint")
	for x in done.slice(0, 8):
		_series_card(r, x, true)

func _mine(s: Dictionary) -> bool:
	return str(s["a"]) == str(lg.season["human"]) or str(s["b"]) == str(lg.season["human"])

func table_page(body: Node) -> void:
	var s: Dictionary = lg.season
	if str(s["phase"]) == "city":
		_bracket(body, "城市赛", s["city"]["rounds"], ["半决赛", "决赛"])
		return
	if str(s["phase"]) == "worlds":
		lg._show_worlds()
		return
	if str(s["phase"]) == "cup":
		_bracket(body, "S%d 联赛杯" % int(s["no"]), s["cup"]["rounds"], ["16 强", "8 强", "半决赛", "决赛"])
		return
	var cols := hb(body, 12)
	var own: String = Season.human_league(s)
	for lx in ([own] + Season.LEAGUES.filter(func(q): return q != own) if own != "" else Season.LEAGUES):
		var c := card(cols, null, false, 12)
		grow(c)
		var v := vb(c, 3)
		var h := hb(v, 8)
		lab(h, str(World.LEAGUE_NAMES[lx]), "LabelH")
		lab(h, "前 4 进季后赛 · 第 8 降级" if lx == "pro" else "前 4 进季后赛 · 冠军升级", "LabelHint")
		var i := 1
		for r in Season.standings(s, lx):
			var me: bool = str(r["id"]) == str(s["human"])
			var row := PanelContainer.new()
			row.add_theme_stylebox_override("panel", UITheme._box(Tok.a(Tok.AMBER, 0.2) if me else (Tok.a(Tok.BG0, 0.45) if i % 2 == 1 else Color(0, 0, 0, 0)), Tok.AMBER if me else Color(0, 0, 0, 0), 8, 4, 2 if me else 0))
			v.add_child(row)
			var rh := hb(row, 8)
			lab(rh, str(i), "LabelBody", Tok.WARN if i <= 4 else (Tok.LOSE if i == 8 and lx == "pro" else Tok.T3), HORIZONTAL_ALIGNMENT_CENTER).custom_minimum_size.x = 24
			grow(lab(rh, str(r["name"]), "LabelBody", Tok.AMBER if me else Tok.T1))
			for w in (r["form"] as Array).slice(maxi(0, (r["form"] as Array).size() - 5)):
				var dot := PanelContainer.new()
				dot.add_theme_stylebox_override("panel", UITheme._box(Tok.WIN if w else Tok.LOSE, Tok.edge(Tok.WIN if w else Tok.LOSE), 4, 0, 1))
				dot.custom_minimum_size = Vector2(10, 10)
				dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
				rh.add_child(dot)
			lab(rh, "%d-%d" % [int(r["w"]), int(r["l"])], "LabelBody", null, HORIZONTAL_ALIGNMENT_RIGHT).custom_minimum_size.x = 44
			var rt := lab(rh, "%.1f" % Stories.team_rating(s, str(r["id"])), "LabelHint", Tok.T2, HORIZONTAL_ALIGNMENT_RIGHT)
			rt.custom_minimum_size.x = 32
			i += 1
	if load("res://game/league/cup.gd").has(s):
		_bracket(body, "S%d 联赛杯" % int(s["no"]), s["cup"]["rounds"], ["16 强", "8 强", "半决赛", "决赛"])
	if s.has("worlds"):
		lg._show_worlds()
	var hist: Array = s.get("history", [])
	if not hist.is_empty():
		lab(body, "历届冠军", "LabelBody")
		for x in hist:
			lab(body, "S%d   职业联赛 %s   次级联赛 %s%s" % [int(x["no"]), lg._tname(str(x["champions"]["pro"])), lg._tname(str(x["champions"]["sec"])),
				("   世界赛 " + str(x["worlds"]["names"].get(str(x["worlds"]["champion"]), ""))) if x.has("worlds") else ""], "LabelT2")

## a knock-out bracket: one column per round, the newest on the right
func _bracket(body: Node, title: String, rounds: Array, names: Array) -> void:
	lab(body, title, "LabelH")
	var row := hb(body, 12)
	for r in names.size():
		var v := vb(row, 6)
		v.alignment = BoxContainer.ALIGNMENT_CENTER
		lab(v, str(names[r]), "LabelHint", Tok.CYAN, HORIZONTAL_ALIGNMENT_CENTER)
		if r >= rounds.size():
			var c := card(v, null, false, 8, Tok.BG0)
			lab(c, "待定", "", Tok.T3, HORIZONTAL_ALIGNMENT_CENTER)
			continue
		for s in rounds[r]:
			_series_card(v, s, true)

func stats_page(body: Node) -> void:
	var s: Dictionary = lg.season
	var cols := hb(body, 12)
	var c := card(cols, null, false, 12)
	grow(c)
	c.size_flags_stretch_ratio = 1.7
	var v := vb(c, 3)
	lab(v, "选手榜", "LabelH").tooltip_text = "按影响力排：和同职业选手的平均水平相比"
	var rows: Array = Stories.leaderboard(s)
	if rows.is_empty():
		lab(v, "赛季还没开始。", "LabelT2")
	var i := 1
	for r in rows.slice(0, 12):
		var n := maxf(1.0, float(r["maps"]))
		var h := hb(v, 8)
		lab(h, str(i), "", Tok.WARN if i <= 3 else Tok.T3, HORIZONTAL_ALIGNMENT_CENTER).custom_minimum_size.x = 20
		h.add_child(_face(str(r["pid"]), 34))
		var nm := lab(h, str(r["name"]), "", Tok.AMBER if str(s["world"]["players"][r["pid"]]["team"]) == str(s["human"]) else Tok.T1)
		nm.custom_minimum_size.x = 92
		grow(lab(h, str(r["team"]), "LabelHint", Tok.T2))
		lab(h, "%d / %d / %d" % [int(r["k"]), int(r["d"]), int(r["a"])], "", Tok.T1, HORIZONTAL_ALIGNMENT_RIGHT).custom_minimum_size.x = 92
		lab(h, "场均 %d" % int(float(r["dmg"]) / n), "LabelHint", Tok.T2, HORIZONTAL_ALIGNMENT_RIGHT).custom_minimum_size.x = 76
		lab(h, "MVP %d" % int(r["mvp"]), "LabelHint", Tok.WARN if int(r["mvp"]) > 0 else Tok.T3, HORIZONTAL_ALIGNMENT_RIGHT).custom_minimum_size.x = 50
		i += 1
	var c2 := card(cols, null, false, 12)
	grow(c2)
	var v2 := vb(c2, 3)
	lab(v2, "英雄榜", "LabelH")
	var ids: Array = (s["hstats"] as Dictionary).keys()
	ids.sort_custom(func(x, y): return int(s["hstats"][x]["picks"]) + int(s["hstats"][x]["bans"]) > int(s["hstats"][y]["picks"]) + int(s["hstats"][y]["bans"]))
	for hid in ids.slice(0, 12):
		var hs: Dictionary = s["hstats"][hid]
		var h := hb(v2, 8)
		h.add_child(avatar(Art.hero_path(hid), 34, Tok.role_color(str(HeroesDB.HEROES[hid]["role"]))))
		grow(lab(h, str(HeroesDB.HEROES[hid]["short"])))
		lab(h, "出场 %d · 被禁 %d" % [int(hs["picks"]), int(hs["bans"])], "LabelHint", Tok.T2)
		var wr: float = float(hs["wins"]) / maxf(1.0, float(hs["picks"]))
		lab(h, "%d%%" % int(100.0 * wr), "", Tok.WIN if wr >= 0.5 else Tok.LOSE, HORIZONTAL_ALIGNMENT_RIGHT).custom_minimum_size.x = 40

# ============================================================ 财务
func finance_page(body: Node) -> void:
	var s: Dictionary = lg.season
	var c0: Dictionary = Finance.club(s["world"])
	var sh: Dictionary = Finance.weekly_sheet(s)
	var money: int = Finance.money(s["world"])
	var cols := hb(body, 12)
	var c := card(cols, Tok.WIN if money >= 0 else Tok.LOSE, false, 14)
	grow(c)
	var v := vb(c, 6)
	lab(v, "账户余额", "LabelT2")
	lab(v, str(money), "LabelBig", Tok.WIN if money >= 0 else Tok.LOSE)
	if int(c0["crisis"]) > 0:
		wrapl(lab(v, "已透支 %d 周，再过 %d 周发不出工资就破产。" % [int(c0["crisis"]), Finance.CRISIS_WEEKS - int(c0["crisis"])], "", Tok.LOSE))
	var h := hb(v, 8)
	lab(h, "每周", "LabelT2")
	lab(h, "%+d" % int(sh["net"]), "LabelH", Tok.WIN if int(sh["net"]) >= 0 else Tok.LOSE)
	var top := 1.0
	for x in sh["income"] + sh["costs"]:
		top = maxf(top, float(x[1]))
	for kind in ["income", "costs"]:
		for x in sh[kind]:
			var r := hb(v, 8)
			lab(r, str(x[0]), "LabelHint", Tok.T2).custom_minimum_size.x = 130
			meter(r, float(x[1]) / top, Tok.WIN if kind == "income" else Tok.CARRY, 10)
			lab(r, ("+%d" if kind == "income" else "-%d") % int(x[1]), "", Tok.WIN if kind == "income" else Tok.CARRY, HORIZONTAL_ALIGNMENT_RIGHT).custom_minimum_size.x = 56
	for l in c0["loans"]:
		lab(v, "%s：还欠 %d，每周还 %d" % [l["name"], int(l["left"]), int(l["per"])], "LabelHint", Tok.WARN)
	var c2 := card(cols, null, false, 14)
	grow(c2)
	var v2 := vb(c2, 3)
	lab(v2, "最近的账目", "LabelBody")
	var rows: Array = (c0["ledger"] as Array).slice(maxi(0, (c0["ledger"] as Array).size() - 16))
	rows.reverse()
	if rows.is_empty():
		lab(v2, "还没有。", "LabelHint")
	for e in rows:
		var r := hb(v2, 8)
		lab(r, str(e["t"]), "LabelHint").custom_minimum_size.x = 48
		grow(lab(r, str(e["text"]), "", Tok.T2))
		lab(r, "%+d" % int(e["amt"]), "", Tok.WIN if int(e["amt"]) >= 0 else Tok.CARRY)
	wrapl(lab(v2, "赢一个系列赛：次级 +%d，职业 +%d。升级奖金 %d。" % [int(Finance.SERIES_WIN["sec"]), int(Finance.SERIES_WIN["pro"]), Finance.PROMOTION_BONUS], "LabelHint"))

# ============================================================ 新闻
static var NEWS_KIND: Dictionary:          # follows the colour scheme
	get: return {"upset": ["爆冷", Tok.CARRY], "sweep": ["横扫", Tok.CYAN], "comeback": ["逆转", Tok.WARN], "streak": ["连胜", Tok.PINK], "star": ["高光", Tok.WIN],
	"stage": ["战报", Tok.CYAN], "award": ["奖项", Tok.WARN], "intro": ["前瞻", Tok.T2], "story": ["人物", Tok.PINK]}

func news_page(body: Node, narrow: bool) -> void:
	var items: Array = (lg.season["news"] as Array).duplicate()
	items.reverse()
	if items.is_empty():
		wrapl(lab(body, "城市赛还没打完，没人写星火的新闻。", "LabelT2"))
	var n_weeks: int = Season.n_weeks(lg.season)
	var g := GridContainer.new()
	g.columns = 1 if narrow else 2
	g.add_theme_constant_override("h_separation", 10)
	g.add_theme_constant_override("v_separation", 8)
	body.add_child(g)
	for x in items.slice(0, 30):
		var k: Array = NEWS_KIND.get(str(x["kind"]), ["消息", Tok.T2])
		var c := card(g, null, false, 8)
		grow(c)
		var h := hb(c, 8)
		chip(h, str(k[0]), k[1])
		var v := vb(h, 0)
		wrapl(lab(v, str(x["text"]), "", Tok.AMBER if str(x["text"]).contains(lg._tname(str(lg.season["human"]))) else Tok.T1))
		lab(v, ("第 %d 周" % (int(x["week"]) + 1)) if int(x["week"]) < n_weeks else "季后赛", "LabelHint")

# ============================================================ 人物
func people_page(body: Node, narrow: bool) -> void:
	var Scenes = load("res://game/story/scenes.gd")
	var g := GridContainer.new()
	g.columns = 1 if narrow else 2
	g.add_theme_constant_override("h_separation", 10)
	g.add_theme_constant_override("v_separation", 8)
	body.add_child(g)
	for pid in Scenes.shown_people(lg.season):
		var lines: Array = Scenes.person_log(lg.season, str(pid), false)
		var c := card(g, null, false, 10)
		grow(c)
		var h := hb(c, 10)
		h.add_child(_face(str(pid), 64))
		var v := vb(h, 2)
		wrapl(lab(v, str(lines[0]), "LabelBody", Tok.WARN))
		for k in range(1, mini(lines.size(), 5)):
			wrapl(lab(v, str(lines[k]).strip_edges(), "LabelHint", Tok.T2))
