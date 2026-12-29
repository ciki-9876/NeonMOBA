extends RefCounted
## 新手剧情第 5 幕的简化禁选（docs/design/新手流程设计.md 第七节）：9 个英雄（每职业 3 个），每队禁 1、选 3，不计时。
## 顾文博的第一手预先锁定磁轨；玩家决定我方的禁用、自己的英雄，并给陈一帆建议一个辅助；金桥照固定倾向选。
## 规则在 game/story/tutorial.gd，台词和克制表在 game/story/tutorial_db.gd。和 ui/broadcast.gd 的正式禁选分开：
## 这一幕发生在赛季创建之前，没有队伍和选手数据，正式禁选界面用不上。
const T = preload("res://game/story/tutorial.gd")
const DB = preload("res://game/story/tutorial_db.gd")
const HeroesDB = preload("res://heroes_db.gd")

const W := 1280.0
const H := 720.0
const STEP_DELAY := 0.9
const ROLE_NAMES := {"tank": "坦克", "carry": "输出", "support": "辅助"}
static var ROLE_COL: Dictionary:          # follows the colour scheme
	get: return {"tank": Tok.TANK, "carry": Tok.CARRY, "support": Tok.SUPPORT}

var lg                       # ui/league_ui.gd (fonts, tree, the HUD helpers)
var hints                    # game/story/hints.gd, shared with ui/tutorial_ui.gd
var root: Control
var content: Control
var d: Dictionary = {}
var sel := ""
var lines: Array = []        # the last spoken lines [{"s", "t"}], newest last (3 kept)
var wait := false            # an automatic step is waiting for its timer
var on_done: Callable        # called with the finished draft state when the player starts the match
var on_step: Callable        # called with a hint id when the player completed that teaching step

func build(parent: Control) -> void:
	root = Control.new()
	root.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	root.visible = false
	parent.add_child(root)
	var bg := ColorRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.color = Tok.BG0
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(bg)
	preload("res://ui/fine/dress.gd").ground(bg, "tutorial", [Tok.CYAN, Tok.LOSE])
	content = Control.new()
	content.set_anchors_preset(Control.PRESET_FULL_RECT)
	content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(content)

func visible() -> bool:
	return root != null and root.visible

func hide_all() -> void:
	if root != null:
		root.visible = false

## begin the draft; the callback gets the finished state
func start(done: Callable) -> void:
	d = T.new_draft()
	sel = ""
	lines = []
	wait = false
	on_done = done
	root.visible = true
	_advance()

# ============================================================ the step machine
func _advance() -> void:
	if T.draft_done(d):
		_refresh()
		return
	var cur := T.draft_current(d)
	var forced := T.forced(d)
	if forced != "":
		wait = true
		_refresh()
		await _pause()
		_do(forced)
		return
	if int(cur[1]) == 1:
		wait = true
		_refresh()
		await _pause()
		var pick := T.ai_choice(d)
		if pick == "":
			return
		_do(pick)
		return
	wait = false
	_refresh()

func _pause() -> void:
	if DisplayServer.get_name() == "headless":
		await lg.get_tree().process_frame
	else:
		await lg.get_tree().create_timer(STEP_DELAY).timeout

## record one move (by anyone) and speak the line that goes with it
func _do(hid: String) -> void:
	var cur := T.draft_current(d)
	var action: String = str(cur[0])
	var side: int = int(cur[1])
	var first_lock: bool = action == "pick" and side == 0 and (d["picks"][0] as Dictionary).is_empty()
	var role_before: String = T.our_pick_role(d)
	T.apply(d, hid)
	sel = ""
	if action == "ban" and side == 0:
		_say((T.ban_line(d) as Array)[0])
		_step("ban")
	elif first_lock:
		_say((DB.DRAFT["lines"]["lock"] as Array)[0])
	elif action == "pick" and side == 0 and role_before == "carry":
		_step("pick")
	elif action == "pick" and side == 0 and role_before == "support":
		var key := "chen_" + hid
		var table: Dictionary = DB.DRAFT["lines"]
		if table.has(key):
			_say((table[key] as Array)[0])
		_step("suggest")
	_advance()

func _say(l: Dictionary) -> void:
	lines.append(l)
	while lines.size() > 3:
		lines.remove_at(0)

func _step(id: String) -> void:
	if hints != null:
		hints.complete(id)
	if on_step.is_valid():
		on_step.call(id)

func _human_turn() -> bool:
	if wait or T.draft_done(d):
		return false
	return int(T.draft_current(d)[1]) == 0

func _choose(hid: String) -> void:
	if not _human_turn():
		return
	var cur := T.draft_current(d)
	if not T.available(d, str(cur[0]), 0).has(hid):
		return
	if sel == hid:
		_lock()
		return
	sel = hid
	_refresh()

func _lock() -> void:
	if sel == "" or not _human_turn():
		return
	var cur := T.draft_current(d)
	if not T.available(d, str(cur[0]), 0).has(sel):
		return
	_do(sel)

func _start_match() -> void:
	hide_all()
	if on_done.is_valid():
		on_done.call(d)

# ============================================================ drawing
func _clear() -> void:
	for c in content.get_children():
		content.remove_child(c)
		c.queue_free()

func _lbl(text: String, size: int, col: Color, x: float, y: float, w: float, align := HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var l: Label = lg.hd._label(size, col, align)
	l.text = text
	l.position = Vector2(x, y)
	l.size = Vector2(w, float(size) * 1.5)
	l.clip_text = true
	content.add_child(l)
	return l

func _wrap(text: String, size: int, col: Color, x: float, y: float, w: float, h: float) -> Label:
	var l := _lbl(text, size, col, x, y, w)
	l.clip_text = false
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.size = Vector2(w, h)
	return l

func _box(x: float, y: float, w: float, h: float, bg: Color, border: Color) -> Panel:
	var p := Panel.new()
	p.add_theme_stylebox_override("panel", lg.hd._panel_style(bg, border))
	p.position = Vector2(x, y)
	p.size = Vector2(w, h)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.add_child(p)
	return p

func _hname(hid: String) -> String:
	return str(HeroesDB.HEROES[hid].get("short", HeroesDB.HEROES[hid]["name"]))

func _status_text() -> String:
	if T.draft_done(d):
		return "禁选完成。看一眼双方的阵容，然后开赛。"
	var cur := T.draft_current(d)
	var action: String = str(cur[0])
	var side: int = int(cur[1])
	if T.forced(d) != "":
		return "顾文博锁定第一手……"
	if side == 1:
		return "金桥学院正在%s……" % ("禁用" if action == "ban" else "选择")
	if action == "ban":
		return "轮到你们禁用一个英雄。顾文博的第一手会锁磁轨。"
	if T.our_pick_role(d) == "carry":
		return "轮到你选自己的英雄（输出位）。看看对面已经选了谁。"
	return "给陈一帆建议一个辅助，他会照做。"

func _refresh() -> void:
	_clear()
	preload("res://ui/fine/dress.gd").page = "tutorial"
	_lbl("校际赛 · 临江理工  vs  金桥学院", Tok.TX_20, Tok.T1, 24, 16, 700)
	_lbl("禁选：9 个英雄，每队禁 1、选 3，不计时", Tok.TX_14, Tok.T2, 24, 46, 700)
	_lbl(_status_text(), Tok.TX_16, Tok.AMBER, 0, 78, W, HORIZONTAL_ALIGNMENT_CENTER)
	_team_panel(0, 24, 120)
	_team_panel(1, 984, 120)
	_grid(330, 118)
	_bottom()

func _team_panel(side: int, x: float, y: float) -> void:
	var col: Color = Tok.CYAN if side == 0 else Tok.LOSE
	_box(x, y, 272, 360, Tok.a(Tok.BG1, 0.95), Tok.a(col, 0.6))
	_lbl("临江理工" if side == 0 else "金桥学院", Tok.TX_16, col, x + 12, y + 8, 248)
	var bans: Array = d["bans"][side]
	_lbl("禁用：" + ("、".join(PackedStringArray(bans.map(func(h): return _hname(str(h))))) if not bans.is_empty() else "—"), Tok.TX_14, Tok.LOSE, x + 12, y + 40, 248)
	var who0 := {"tank": "顾文博", "carry": "江驰（你）", "support": "陈一帆"}
	var who1 := {"tank": "唐骁", "carry": "金桥 · 输出", "support": "金桥 · 辅助"}
	var cy := y + 78.0
	for role in ["tank", "carry", "support"]:
		var picks: Dictionary = d["picks"][side]
		var hid: String = str(picks.get(role, ""))
		_box(x + 10, cy, 252, 72, Tok.a(Tok.BG0, 0.9), Tok.a(ROLE_COL[role], 0.5 if hid != "" else 0.2))
		_lbl("%s · %s" % [ROLE_NAMES[role], (who0 if side == 0 else who1)[role]], Tok.TX_12, Tok.T2, x + 20, cy + 6, 232)
		if hid != "":
			_face(hid, Rect2(x + 180, cy + 5, 72, 62), 1.0)
			_lbl(_hname(hid), Tok.TX_20, ROLE_COL[role], x + 20, cy + 28, 160)
		else:
			_lbl("……", Tok.TX_20, Tok.T3, x + 20, cy + 28, 232)
		cy += 82.0

func _grid(x: float, y: float) -> void:
	var cur := T.draft_current(d)
	var avail: Array = T.available(d, str(cur[0]), 0) if _human_turn() else []
	var ry := y
	for role in ["tank", "carry", "support"]:
		_lbl(ROLE_NAMES[role], Tok.TX_14, ROLE_COL[role], x, ry, 200)
		var cx := x
		for hid in DB.DRAFT["pool"][role]:
			_card(str(hid), role, cx, ry + 24.0, avail)
			cx += 216.0
		ry += 120.0

func _face(hid: String, r: Rect2, a: float) -> void:
	var tex: Texture2D = Art.hero(hid)
	if tex != null:
		preload("res://ui/fine/parts.gd").pic(content, tex.resource_path, r, Color.WHITE if a >= 1.0 else Color(0.5, 0.5, 0.55, a + 0.25))

func _card(hid: String, role: String, x: float, y: float, avail: Array) -> void:
	var banned: bool = (d["bans"][0] as Array).has(hid) or (d["bans"][1] as Array).has(hid)
	var taken: bool = (d["taken"] as Dictionary).has(hid) and not banned
	var ok: bool = avail.has(hid)
	var border: Color = Tok.LINE
	if sel == hid:
		border = Tok.AMBER
	elif ok:
		border = Tok.a(Tok.CYAN, 0.7)
	_box(x, y, 204, 84, Tok.a(Tok.BG1 if (ok or sel == hid) else Tok.BG0, 0.95), border)
	var dim: float = 1.0 if ok else 0.45
	_face(hid, Rect2(x + 126, y + 6, 74, 72), dim if not banned else 0.22)
	_rect(x + 8, y + 8, 6, 68, Tok.a(ROLE_COL[role], dim))
	_lbl(str(HeroesDB.HEROES[hid]["name"]), Tok.TX_16, Tok.a(Tok.T1, dim), x + 22, y + 8, 176)
	var tl: PackedStringArray = str(HeroesDB.HEROES[hid]["title"]).split(" · ")      # the role stands above the row
	_lbl(" · ".join(tl.slice(1)) if tl.size() > 2 else str(HeroesDB.HEROES[hid]["title"]), Tok.TX_12, Tok.a(Tok.T2, dim), x + 22, y + 34, 108)
	if banned:
		_lbl("已禁用", Tok.TX_14, Tok.LOSE, x + 22, y + 56, 176)
	elif taken:
		var mine: bool = (d["picks"][0] as Dictionary).values().has(hid)
		_lbl("临江理工" if mine else "金桥学院", Tok.TX_14, Tok.CYAN if mine else Tok.LOSE, x + 22, y + 56, 176)
	elif ok:
		_lbl("点击预览" if sel != hid else "再点一次确认", Tok.TX_12, Tok.T3, x + 22, y + 58, 176)
	var b := Button.new()
	b.flat = true
	b.focus_mode = Control.FOCUS_NONE
	b.position = Vector2(x, y)
	b.size = Vector2(204, 84)
	b.add_theme_stylebox_override("normal", StyleBoxEmpty.new())
	b.add_theme_stylebox_override("hover", StyleBoxEmpty.new())
	b.add_theme_stylebox_override("pressed", StyleBoxEmpty.new())
	if ok:
		b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		b.pressed.connect(_choose.bind(hid))
	else:
		b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.add_child(b)

func _rect(x: float, y: float, w: float, h: float, col: Color) -> void:
	var r := ColorRect.new()
	r.color = col
	r.position = Vector2(x, y)
	r.size = Vector2(w, h)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.add_child(r)

func _bottom() -> void:
	# the last spoken lines
	_box(24, 500, 620, 170, Tok.a(Tok.BG1, 0.95), Tok.LINE)
	if lines.is_empty():
		_wrap("顾文博：「BP 由队长决定。你们听我的就行。」", Tok.TX_16, Tok.T2, 40, 530, 588, 110)
	else:
		var ly := 510.0
		for l in lines:
			var s: String = str(l.get("s", ""))
			_lbl("%s：" % T.speaker_name(s), Tok.TX_14, Tok.WARN, 40, ly, 120)
			_lbl(str(l.get("t", "")), Tok.TX_16, Tok.T1, 150, ly - 1, 480)
			ly += 50.0
	# hint + counter notes + the lock button
	_box(660, 500, 596, 170, Tok.a(Tok.BG1, 0.95), Tok.a(Tok.CYAN, 0.5))
	var txt := ""
	if hints != null and not hints.finished():
		txt += "提示：" + str(hints.current().get("text", "")) + "\n"
	txt += _notes()
	_wrap(txt, Tok.TX_14, Tok.T1, 676, 512, 564, 110)
	if T.draft_done(d):
		_button("开赛", _start_match, 1056, 624, "ButtonPrimary")
	elif _human_turn():
		var cur := T.draft_current(d)
		var verb := "禁用" if str(cur[0]) == "ban" else ("选择" if T.our_pick_role(d) == "carry" else "建议")
		var b := _button("%s %s" % [verb, _hname(sel)] if sel != "" else "先点一个英雄", _lock, 1056, 624, "ButtonPrimary")
		b.disabled = sel == ""

func _button(text: String, cb: Callable, x: float, y: float, variant: String) -> Button:
	var b := Kit.button(text, variant, cb)
	b.position = Vector2(x, y)
	b.custom_minimum_size = Vector2(180, 36)
	b.size = Vector2(180, 36)
	content.add_child(b)
	return b

## the counter notes of the previewed hero (or, at the end, a one-line summary of how the lineups stand)
func _notes() -> String:
	if T.draft_done(d):
		var ours: Array = []
		for r in ["tank", "carry", "support"]:
			ours.append(str(d["picks"][0].get(r, "")))
		var foes: Array = []
		for r in ["tank", "carry", "support"]:
			foes.append(str(d["picks"][1].get(r, "")))
		var out := ""
		for h in ours:
			var n := T.counter_notes(str(h), foes)
			for w in n["weak"]:
				out += "· %s 对上 %s 容易吃亏：%s\n" % [_hname(str(h)), _hname(str(w[0])), str(w[1])]
		return out if out != "" else "· 这一套阵容没有明显吃亏的对位。\n"
	if sel == "":
		return "点一个英雄看他的特点。"
	var cur := T.draft_current(d)
	var foes: Array = (d["picks"][1] as Dictionary).values()
	var c: Dictionary = DB.COUNTERS.get(sel, {})
	var out := ""
	if str(cur[0]) == "ban":
		out += "%s：%s\n" % [_hname(sel), str(c.get("why", ""))]
		var weak := []
		for w in c.get("weak", []):
			weak.append(_hname(str(w)))
		if not weak.is_empty():
			out += "对上 %s 容易吃亏。\n" % "、".join(PackedStringArray(weak))
		var beats := []
		for k in DB.COUNTERS:
			if ((DB.COUNTERS[k]["weak"]) as Array).has(sel):
				beats.append(_hname(str(k)))
		if not beats.is_empty():
			out += "对上 %s 容易占便宜。" % "、".join(PackedStringArray(beats))
		return out
	var n := T.counter_notes(sel, foes)
	if (n["weak"] as Array).is_empty() and (n["strong"] as Array).is_empty():
		out = "%s：和对面已选的英雄之间，没有明显吃亏或占便宜的对位。\n%s" % [_hname(sel), str(c.get("why", ""))]
	for w in n["weak"]:
		out += "留意：%s 对上 %s 容易吃亏 —— %s\n" % [_hname(sel), _hname(str(w[0])), str(w[1])]
	for s in n["strong"]:
		out += "%s 对上 %s 容易占便宜。\n" % [_hname(sel), _hname(str(s))]
	return out
