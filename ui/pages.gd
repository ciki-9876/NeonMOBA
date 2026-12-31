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
func _pick(pid: String) -> void:
	sel = pid
	lg.refresh()

func _go_coach() -> void:
	market_view = "coach"
	lg._open_app("market")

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

func _set_dir(pid: String, d: String) -> void:
	Growth.set_dir(lg.season["world"]["players"][pid], d)
	lg._autosave()
	lg.refresh()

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
func _upgrade(room: String) -> void:
	var r: Dictionary = Growth.upgrade(lg.season, room)
	lg.shell.notify("team", str(r["why"]))
	lg._autosave()
	lg.refresh()

# ============================================================ 战队 · 对手
var rival := ""
static func top_heroes(p: Dictionary, n: int) -> Array:
	var hs: Array = (p["prof"] as Dictionary).keys()
	hs.sort_custom(func(x, y): return float(p["prof"][x]) > float(p["prof"][y]))
	return hs.slice(0, n)

# ============================================================ 日历 · 日程
static var ACT_COL: Dictionary:          # follows the colour scheme
	get: return {"train": Tok.AMBER, "rest": Tok.WIN, "scout": Tok.CYAN, "stream": Tok.PINK, "bond": Tok.WARN}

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
# ============================================================ 前世笔记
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
		var line: String = "前世记忆：%s" % str(p.get("tagline", "")) if known else "不在记忆里的面孔"
		if lg.first_life():
			line = {"rin": "单排天梯前三十，没人知道她是谁", "rock": "在工地上班，下班来网吧打两把", "mute": "从不开麦，录像被人转了三百次"}.get(str(pid), "周叔的朋友介绍来的") if known else "自己找上门来的"
		wrapl(lab(v, line, "LabelHint", Tok.T2 if lg.first_life() or not known else Tok.WARN))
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

func _mine(s: Dictionary) -> bool:
	return str(s["a"]) == str(lg.season["human"]) or str(s["b"]) == str(lg.season["human"])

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

# ============================================================ 财务
# ============================================================ 新闻
static var NEWS_KIND: Dictionary:          # follows the colour scheme
	get: return {"upset": ["爆冷", Tok.CARRY], "sweep": ["横扫", Tok.CYAN], "comeback": ["逆转", Tok.WARN], "streak": ["连胜", Tok.PINK], "star": ["高光", Tok.WIN],
	"stage": ["战报", Tok.CYAN], "award": ["奖项", Tok.WARN], "intro": ["前瞻", Tok.T2], "story": ["人物", Tok.PINK]}

# ============================================================ 人物
