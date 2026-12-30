extends RefCounted
## 桌面组件：右下四分之一的日历（今天、整月、接下来的安排），右上的目标便签。点一下进对应的软件。
const AK := preload("res://ui/apps/ak.gd")
const World = preload("res://game/league/world.gd")
const Season = preload("res://game/league/season.gd")
const Series = preload("res://game/league/series.gd")
const Calendar = preload("res://game/league/calendar.gd")
const Weekend = preload("res://game/story/weekend.gd")
const Desk = preload("res://game/league/desk.gd")
const Goals = preload("res://game/league/goals.gd")
const WD := ["一", "二", "三", "四", "五", "六", "日"]

static func act_col(a: String) -> Color:
	return {"train": Tok.CYAN, "scout": Tok.CARRY, "rest": Tok.WIN, "stream": Tok.PINK, "bond": Tok.SUPPORT, "match": Tok.LOSE, "weekend": Tok.T2, "free": Tok.WIN}.get(a, Tok.T3)

## one day of the season: {"date": {y,m,d}, "week", "d", "act", "name", "col", "opp", "past", "plan"}. off = days from today
static func day_info(s: Dictionary, wk: int, d: int) -> Dictionary:
	var now: int = Calendar.week_index(s)
	var today: int = Calendar.day(s)
	var o := {"week": wk, "d": d, "act": "", "name": "", "col": Tok.T3, "past": wk < now or (wk == now and d < today), "today": wk == now and d == mini(today, Calendar.FREE_DAY), "plan": "", "opp": ""}
	o.merge(Calendar.date(s, wk, d))
	if d == Calendar.MATCH_DAY:
		var x := match_on(s, wk)
		if not x.is_empty():
			o["act"] = "match"
			o["name"] = "对 %s" % x["name"]
			o["opp"] = x["opp"]
			o["res"] = x["res"]
	elif wk == now:
		if d == Calendar.FREE_DAY:
			o["act"] = "weekend" if Weekend.due(s) else "free"
			o["name"] = "周末安排" if Weekend.due(s) else "休息日"
		else:
			o["act"] = Calendar.activity(s, d)
			o["name"] = str(Calendar.ACTS[o["act"]]["name"])
			var pn := Desk.plan_on(s, d)
			if pn != "":
				o["plan"] = str(Desk.DB.PLANS[pn]["name"])
	o["col"] = act_col(str(o["act"]))
	return o

static func match_on(s: Dictionary, wk: int) -> Dictionary:
	var us := str(s["human"])
	if wk == Calendar.week_index(s):
		var hs: Dictionary = Season.human_series(s)
		if hs.is_empty():
			return {}
		return _m(s, hs, us)
	if str(s["phase"]) == "city":
		return {}
	var cw: int = load("res://game/league/cup.gd").stages(s)
	for x in Calendar.fixtures(s):
		if int(x["week"]) + (cw if int(x["week"]) >= int(s["week"]) else 0) == wk:
			return _m(s, x["series"], us)
	return {}

static func _m(s: Dictionary, x: Dictionary, us: String) -> Dictionary:
	var opp: String = str(x["b"]) if str(x["a"]) == us else str(x["a"])
	var nm: String = load("res://game/league/stories.gd").team_name(s, opp)
	var res := ""
	if Series.done(x):
		var a: int = int(x["score"][0 if str(x["a"]) == us else 1])
		var b: int = int(x["score"][1 if str(x["a"]) == us else 0])
		res = "%d:%d" % [a, b]
	return {"opp": opp, "name": nm, "res": res, "series": x}

## the month grid: month of (wk, d); cb(week, day) or an invalid Callable. cell = size of a cell
static func month(parent: Node, s: Dictionary, wk: int, d: int, cell: Vector2, dots := true, cb: Callable = Callable()) -> void:
	var here: Dictionary = Calendar.date(s, wk, d)
	var m: int = int(here["m"])
	var g := GridContainer.new()
	g.columns = 7
	g.add_theme_constant_override("h_separation", 2)
	g.add_theme_constant_override("v_separation", 2)
	g.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(g)
	for i in 7:
		var l := AK.t(g, WD[i], 12, Tok.T3 if i < 5 else Tok.T2, AK.C, cell.x)
		l.custom_minimum_size.y = 18
	# the first Monday row that holds the 1st
	var w0: int = wk
	while int(Calendar.date(s, w0, 0)["m"]) == m and int(Calendar.date(s, w0, 0)["d"]) > 1:
		w0 -= 1
	for r in 6:
		if r > 0 and int(Calendar.date(s, w0 + r, 0)["m"]) != m:
			break
		for k in 7:
			var q := day_info(s, w0 + r, k)
			var inside: bool = int(q["m"]) == m
			var p := PanelContainer.new()
			p.set_meta("bare", true)
			var now: bool = bool(q["today"])
			var st := AK.sb(AK.a(Tok.T1, 0.92) if now else AK.a(Tok.T1, 0.0), 8)
			if cb.is_valid() and not now and w0 + r == wk and k == d:          # the day the page is about
				st.set_border_width_all(1)
				st.border_color = AK.rim(0.62)
			p.add_theme_stylebox_override("panel", st)
			p.custom_minimum_size = cell
			p.mouse_filter = Control.MOUSE_FILTER_IGNORE
			g.add_child(p)
			var v := AK.vb(p, 0)
			v.alignment = BoxContainer.ALIGNMENT_CENTER
			var nl := AK.t(v, str(int(Calendar.date(s, w0 + r, k)["d"])), 14, Tok.BG0 if now else (Tok.T3 if q["past"] or not inside else Tok.T1), AK.C)
			nl.custom_minimum_size.y = 16
			if dots:
				var row := AK.hb(v, 3)
				row.alignment = BoxContainer.ALIGNMENT_CENTER
				row.custom_minimum_size.y = 8              # the dot hangs under the number, clear of the lower edge
				if inside or not q["past"]:          # what lies ahead is marked, whatever month it falls in
					for c in ([q["col"]] if str(q["act"]) != "" else []) + ([Tok.T1] if str(q["plan"]) != "" else []):
						var dot := Panel.new()
						dot.set_meta("bare", true)
						dot.add_theme_stylebox_override("panel", AK.sb((AK.WHITE if AK.day() else (c as Color).darkened(0.35)) if now else AK.a(c, 0.62 if q["past"] else 1.0), 3))
						dot.custom_minimum_size = Vector2(6, 6)
						dot.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
						dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
						row.add_child(dot)
			if cb.is_valid():
				p.mouse_filter = Control.MOUSE_FILTER_STOP
				AK.click(p, cb.bind(int(q["week"]), k))

## what comes next: rows of {col, when, name, note}
static func agenda(s: Dictionary, n: int) -> Array:
	var out := []
	if str(s["phase"]) == "done":
		return out
	var wk: int = Calendar.week_index(s)
	for d in range(mini(Calendar.day(s), Calendar.FREE_DAY), 7):
		var q := day_info(s, wk, d)
		if str(q["act"]) == "":
			continue
		var note := ""
		if q["act"] == "match":
			note = "比赛日" if str(q.get("res", "")) == "" else "已结束 " + str(q["res"])
		elif q["plan"] != "":
			note = "晚上 · " + str(q["plan"])
		out.append({"col": q["col"], "when": "今天" if q["today"] else Calendar.DAY_NAMES[d], "name": q["name"], "note": note, "today": q["today"]})
	var k := wk + 1
	while out.size() < n and k < wk + 5:
		var q2 := day_info(s, k, Calendar.MATCH_DAY)
		if str(q2["act"]) == "match":
			out.append({"col": q2["col"], "when": "%d/%d" % [int(q2["m"]), int(Calendar.date(s, k, Calendar.MATCH_DAY)["d"])], "name": q2["name"], "note": "", "today": false})
		k += 1
	return out.slice(0, n)

static func agenda_rows(parent: Node, list: Array, h := 34.0) -> void:
	for q in list:
		var row := AK.line(parent, Callable(), h, bool(q["today"]), null, 8, 8)
		var r := ColorRect.new()
		r.color = q["col"]
		r.custom_minimum_size = Vector2(3, 16)
		r.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		r.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(r)
		AK.t(row, str(q["when"]), 12, Tok.T1 if q["today"] else Tok.T3, AK.L, 34)
		AK.t(row, str(q["name"]), 14, Tok.T1, AK.L, 0.0, true)
		if str(q["note"]) != "":
			AK.t(row, str(q["note"]), 12, Tok.T3, AK.R)

# ============================================================ the two widgets
static func calendar(p: PanelContainer, lg) -> void:
	AK.clear(p)
	var s: Dictionary = lg.season
	p.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	if not p.has_meta("wired"):
		p.set_meta("wired", true)
		AK.click(p, func() -> void: lg._open_app("cal"))
	var m := MarginContainer.new()
	m.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for k in ["left", "right"]:
		m.add_theme_constant_override("margin_" + k, 18)
	for k in ["top", "bottom"]:
		m.add_theme_constant_override("margin_" + k, 14)
	p.add_child(m)
	var h := AK.hb(m, 18)
	var done: bool = str(s["phase"]) == "done"
	var wk: int = Calendar.week_index(s)
	var d: int = mini(Calendar.day(s), Calendar.FREE_DAY)
	var dt: Dictionary = Calendar.date(s, wk, d)
	var left := AK.vb(h, 6)
	left.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	left.custom_minimum_size.x = 266
	var top := AK.hb(left, 10)
	AK.b(top, str(dt["d"]), 36)
	var tv := AK.vb(top, 0)
	tv.alignment = BoxContainer.ALIGNMENT_CENTER
	AK.t(tv, "%d 月 · %s" % [int(dt["m"]), Calendar.DAY_NAMES[d]] if not done else "%d 月 · 休赛期" % int(dt["m"]), 14)
	AK.t(tv, lg._stage_label(), 12, Tok.T3, AK.L, 0.0, true)
	month(left, s, wk, d, Vector2(36, 30))
	AK.hair(h, 0.10)
	var right := AK.vb(h, 2)
	AK.sect(right, "接下来")
	var list := agenda(s, 7)
	if list.is_empty():
		AK.empty(right, "cal", "赛季结束了", "转会周：去「转会」抢签自由身" if s.has("window") else "点任务栏的按钮进入休赛期")
	else:
		agenda_rows(right, list, 33.0)
		AK.push(right)

static func goals(p: PanelContainer, lg) -> void:
	AK.clear(p)
	var s: Dictionary = lg.season
	var m := MarginContainer.new()
	m.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for k in ["left", "right"]:
		m.add_theme_constant_override("margin_" + k, 18)
	for k in ["top", "bottom"]:
		m.add_theme_constant_override("margin_" + k, 14)
	p.add_child(m)
	var v := AK.vb(m, 4)
	AK.sect(v, "目标")
	var g: Dictionary = Goals.all(s)
	for x in [["week", "本周", Tok.SUPPORT], ["season", "本赛季", Tok.CYAN], ["career", "生涯", Tok.PINK]]:
		var q: Dictionary = g[x[0]]
		_goal(v, str(x[1]), str(q["title"]), str(q["text"]), float(q["p"]), x[2], str(q.get("reward", "")), Callable())
	var n: Dictionary = Goals.note_focus(s)
	if not n.is_empty():
		var step := "已经准备好了"
		for st in n["steps"]:
			if not bool(st[1]):
				step = "下一步：" + str(st[0])
				break
		_goal(v, "前世笔记", str(n["title"]), step, float(n["p"]), Tok.MEMORY, "符文三选一", lg._open_app.bind("notes", "notes"))
	AK.push(v)

static func _goal(parent: Node, kind: String, title: String, text: String, k: float, col: Color, reward: String, cb: Callable) -> void:
	var row := AK.line(parent, cb, 58, false, null, 10, 14)
	(AK.box_of(row).get_theme_stylebox("panel") as StyleBoxFlat).bg_color = AK.a(Tok.T1, 0.035)
	if reward != "":
		AK.box_of(row).tooltip_text = "奖励：" + reward
	AK.b(row, kind, 14, col, AK.L, 64)
	var mv := AK.vb(row, 2)
	mv.alignment = BoxContainer.ALIGNMENT_CENTER
	AK.t(mv, title, 16, null, AK.L, 0.0, true)
	AK.t(mv, text, 12, Tok.T3, AK.L, 0.0, true)
	var r := AK.vb(row, 4)
	r.size_flags_horizontal = Control.SIZE_SHRINK_END
	r.alignment = BoxContainer.ALIGNMENT_CENTER
	r.custom_minimum_size.x = 96
	AK.t(r, "%d%%" % int(k * 100.0), 12, Tok.T2, AK.R)
	AK.meter(r, k, col, 6, 96)
