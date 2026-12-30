extends "res://ui/apps/app.gd"
## 日历：左边小月历和分类开关，中间周视图（时间轴 + 色块，可以拖到别的日子）或月视图，右边是选中那天的详情，或队员的训练重点和放假。
const Widgets = preload("res://ui/desk/widgets.gd")
const Training = preload("res://game/league/training.gd")
const SIZE := Vector2(1080, 652)
const MIN := Vector2(840, 520)
const H0 := 9.0                    # the first hour of the time axis
const H1 := 22.0
var wk := -999                     # the week on the page
var day := -1                      # the chosen day of it
var mode := "week"                 # week | month
var tab := "day"                   # day | team
var off := {}                      # kinds that are hidden

func _init() -> void:
	acc = Tok.PINK

## another season is on the table: nothing chosen before still holds
func fresh() -> void:
	go("")
	mode = "week"
	tab = "day"

func ground() -> String:
	return "calendar"

func go(_p: String) -> void:
	page = "calendar"
	wk = -999

func build(into: Control) -> void:
	acc = AK.tint(Color("e59cc0"))
	var now: int = Calendar.week_index(s)
	if wk == -999 or (wk < now and day == -1):
		wk = now
		day = mini(Calendar.day(s), Calendar.FREE_DAY)
	if day < 0:
		day = 0
	var row := AK.hb(into, 0)
	AK.tall(row)
	if wide >= 980.0:
		_left(row)
	var mid := AK.vb(row, 0)
	AK.tall(mid)
	_bar(mid)
	if str(s["phase"]) == "done":
		AK.empty(mid, "cal", "休赛期", "现在是转会周：在「转会」里签人，处理完点任务栏的按钮开赛" if s.has("window") else "点任务栏的按钮进入休赛期")
	elif mode == "week":
		_week(mid)
	else:
		_month(mid)
	_right(row)

func _left(row: Node) -> void:
	var v := AK.side(row, 216, false, 14)
	var dt: Dictionary = Calendar.date(s, wk, day)
	AK.b(v, "%d 月" % int(dt["m"]), 16)
	AK.gap(v, 2)
	Widgets.month(v, s, wk, day, Vector2(25, 26), true, _go_day)
	AK.gap(v, 8)
	AK.t(v, "显示哪些安排", 12, Tok.T3)
	for q in [["match", "比赛"], ["train", "训练"], ["scout", "研究对手"], ["rest", "休息"], ["stream", "直播日"], ["bond", "团建"], ["plan", "我加的日程"]]:
		var k := str(q[0])
		var on: bool = not off.has(k)
		var col: Color = Tok.T2 if k == "plan" else Widgets.act_col(k)
		var h := AK.line(v, _flip.bind(k), 26, false, null, 6, 8)
		var box := AK.pane(h, AK.sb(col if on else AK.a(col, 0.0), 4, 0, col, 1), 16, 0)
		AK.box_of(box).custom_minimum_size = Vector2(16, 16)
		AK.box_of(box).size_flags_vertical = Control.SIZE_SHRINK_CENTER
		AK.box_of(box).size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		if on:
			AK.gl(box, "check", 12, Tok.BG0)
		AK.t(h, str(q[1]), 14, Tok.T1 if on else Tok.T3, AK.L, 0.0, true)

func _flip(k: String) -> void:
	if off.has(k):
		off.erase(k)
	else:
		off[k] = true
	redraw()

func _go_day(a: int, b: int) -> void:
	wk = a
	day = b
	tab = "day"
	redraw()

func _bar(mid: Node) -> void:
	var h := AK.strip(mid, 52, true, 14, 0.0)
	h.add_theme_constant_override("separation", 8)
	var live: bool = str(s["phase"]) != "done"
	var nb := AK.btn(h, "新建日程", _new, "", 0, 32, "plus")
	nb.disabled = not live
	AK.btn(h, "今天", func() -> void:
		wk = -999
		redraw(), "text", 0, 32)
	AK.ibtn(h, "left", "上一周" if mode == "week" else "上个月", _step.bind(-1), 30)
	AK.ibtn(h, "right", "下一周" if mode == "week" else "下个月", _step.bind(1), 30)
	var a: Dictionary = Calendar.date(s, wk, 0)
	var b: Dictionary = Calendar.date(s, wk, 6)
	AK.b(h, "%d月%d日 – %d月%d日" % [int(a["m"]), int(a["d"]), int(b["m"]), int(b["d"])] if mode == "week" else "%d 月" % int(Calendar.date(s, wk, day)["m"]), 16)
	AK.push(h)
	for q in [["week", "周"], ["month", "月"]]:
		var x := AK.btn(h, str(q[1]), func() -> void:
			mode = str(q[0])
			redraw(), "text", 40, 30)
		if mode == str(q[0]):
			AK.dress(x, "on", acc)

func _step(k: int) -> void:
	wk = clampi(wk + (k if mode == "week" else 4 * k), -3, 16)
	redraw()

## the first free evening gets the form
func _new() -> void:
	wk = Calendar.week_index(s)
	tab = "day"
	mode = "week"
	for d in range(Calendar.day(s), Calendar.WORK_DAYS):
		if Desk.plan_on(s, d) == "":
			day = d
			break
	redraw()

# ------------------------------------------------------------ the week
func _week(mid: Node) -> void:
	var head := AK.hb(mid, 0)
	head.custom_minimum_size.y = 50
	var g := Control.new()
	g.custom_minimum_size.x = 44
	head.add_child(g)
	for d in 7:
		var q := Widgets.day_info(s, wk, d)
		var c := AK.pane(head, AK.sb(AK.a(acc, 0.13) if d == day else AK.a(Tok.T1, 0.0), 0, 4), 0.0, 0)
		AK.click(AK.box_of(c), _go_day.bind(wk, d))
		c.alignment = BoxContainer.ALIGNMENT_CENTER
		AK.t(c, Calendar.DAY_NAMES[d], 12, AK.ink(acc, 0.3) if q["today"] else Tok.T3, AK.C)
		AK.b(c, str(Calendar.date(s, wk, d)["d"]), 16, AK.ink(acc, 0.3) if q["today"] else (Tok.T3 if q["past"] else Tok.T1), AK.C)
	AK.hair(mid, 0.12)
	var grid := Week.new()
	grid.app = self
	AK.tall(grid)
	mid.add_child(grid)
	grid.fill()

## the time axis with the blocks; blocks of the days to come can be dragged to another day
class Week extends Control:
	var app
	var blocks := []
	func _init() -> void:
		clip_contents = true
		resized.connect(_lay)
	func y_of(h: float) -> float:
		return (h - app.H0) / (app.H1 - app.H0) * (size.y - 8.0) + 4.0
	func col_w() -> float:
		return (size.x - 44.0) / 7.0
	func _draw() -> void:
		var f: Font = Tok.sans if Tok.sans != null else ThemeDB.fallback_font
		var h := 10
		while h <= 20:
			var y := y_of(h)
			draw_line(Vector2(44, y), Vector2(size.x, y), AK.a(Tok.T1, 0.07), 1.0)
			draw_string(f, Vector2(0, y + 4), "%d:00" % h, HORIZONTAL_ALIGNMENT_RIGHT, 36, 12, Tok.T3)
			h += 2
		for d in 8:
			var x := 44.0 + col_w() * d
			draw_line(Vector2(x, 0), Vector2(x, size.y), AK.a(Tok.T1, 0.06), 1.0)
		draw_rect(Rect2(44.0 + col_w() * app.day, 0, col_w(), size.y), AK.a(app.acc, 0.05))
	func fill() -> void:
		for d in 7:
			var c := Control.new()              # the column itself: click = choose, drop = move
			c.mouse_filter = Control.MOUSE_FILTER_STOP
			c.gui_input.connect(func(ev: InputEvent) -> void:
				if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
					app._go_day(app.wk, d))
			c.set_drag_forwarding(Callable(), _can.bind(d), _put.bind(d))
			add_child(c)
			blocks.append([c, d, app.H0, app.H1, 0.0])
			var q: Dictionary = app.Widgets.day_info(app.s, app.wk, d)
			var act := str(q["act"])
			if act != "" and not app.off.has(act):
				var hrs: Array = {"match": [14.0, 18.0], "weekend": [10.0, 18.0], "free": [10.0, 18.0]}.get(act, [10.0, 18.0])
				var note := str(q.get("res", "")) if act == "match" else ""
				if act == "match" and note == "":
					note = "BO%d" % int(app.my_next().get("best_of", 3)) if app.wk == Calendar.week_index(app.s) else ""
				_block(d, hrs[0], hrs[1], str(q["name"]), note, q["col"], q["past"], "act" if app.can_move(q) else "", q)
			if str(q["plan"]) != "" and not app.off.has("plan"):
				_block(d, 19.0, 20.6, str(q["plan"]), "", Tok.T2, q["past"], "plan" if not q["past"] else "", q)
		_lay()
	func _block(d: int, a: float, b: float, name: String, note: String, col: Color, past: bool, drag: String, q: Dictionary) -> void:
		var st := AK.pad(AK.sb(AK.a(col, 0.10 if past else 0.24), 6), 7, 5, 4, 4)
		st.border_width_left = 3              # a straight strip: round corners would bend it
		st.corner_radius_top_left = 0
		st.corner_radius_bottom_left = 0
		st.border_color = AK.a(col, 0.4 if past else 1.0)
		var v := AK.pane(self, st, 10, 1)
		var p := AK.box_of(v)
		p.clip_contents = true
		p.mouse_filter = Control.MOUSE_FILTER_STOP
		AK.t(v, name, 14 if b - a > 2.0 and app.wide >= 1240.0 else 12, Tok.T3 if past else Tok.T1, AK.L, 0.0, true)
		if note != "":
			AK.t(v, note, 12, Tok.T2, AK.L, 0.0, true)
		if past and q["act"] != "match" and b - a > 2.0:
			AK.t(v, "已完成", 12, Tok.T3, AK.L, 0.0, true)
		p.gui_input.connect(func(ev: InputEvent) -> void:
			if ev is InputEventMouseButton and not ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
				app._go_day(app.wk, d))
		if drag != "":
			p.mouse_default_cursor_shape = Control.CURSOR_DRAG
			p.tooltip_text = "拖到别的日子可以换一天"
			p.set_drag_forwarding(func(_at: Vector2):
				var g := PanelContainer.new()
				g.set_meta("bare", true)
				g.add_theme_stylebox_override("panel", AK.sb(AK.a(col, 0.85), 6, 10))
				AK.t(g, name, 14, Tok.BG0)
				p.set_drag_preview(g)
				return {"cal": drag, "from": d}, _can.bind(d), _put.bind(d))
		else:
			p.set_drag_forwarding(Callable(), _can.bind(d), _put.bind(d))
		blocks.append([p, d, a, b, 3.0])
	func _can(_at: Vector2, data, d: int) -> bool:
		return data is Dictionary and data.has("cal") and app.can_drop(data, d)
	func _put(_at: Vector2, data, d: int) -> void:
		app.dropped(data, d)
	func _lay() -> void:
		var cw := col_w()
		for q in blocks:
			var m: float = q[4]
			(q[0] as Control).position = Vector2(44.0 + cw * int(q[1]) + m, y_of(q[2]))
			(q[0] as Control).size = Vector2(cw - m * 2.0, y_of(q[3]) - y_of(q[2]))
		queue_redraw()

func can_move(q: Dictionary) -> bool:
	return wk == Calendar.week_index(s) and int(q["d"]) < Calendar.WORK_DAYS and int(q["d"]) >= Calendar.day(s)

func can_drop(data: Dictionary, d: int) -> bool:
	if wk != Calendar.week_index(s) or d >= Calendar.WORK_DAYS or d < Calendar.day(s) or d == int(data["from"]):
		return false
	return data["cal"] == "act" or Desk.plan_block(s, d, true) == ""

func dropped(data: Dictionary, d: int) -> void:
	var from: int = int(data["from"])
	if data["cal"] == "act":                       # two days change places
		var a := Calendar.activity(s, from)
		Calendar.set_activity(s, from, Calendar.activity(s, d))
		Calendar.set_activity(s, d, a)
	else:
		Desk.move_plan(s, from, d)
	day = d
	_changed()

func _changed() -> void:
	lg._autosave()
	lg.refresh()

# ------------------------------------------------------------ the month
func _month(mid: Node) -> void:
	var g := GridContainer.new()
	g.columns = 7
	g.add_theme_constant_override("h_separation", 0)
	g.add_theme_constant_override("v_separation", 0)
	AK.tall(g)
	mid.add_child(g)
	for d in 7:
		var l := AK.t(g, Calendar.DAY_NAMES[d], 12, Tok.T3, AK.C, 20, true)
		l.custom_minimum_size.y = 28
	var m: int = int(Calendar.date(s, wk, day)["m"])
	var w0: int = wk
	while int(Calendar.date(s, w0, 0)["m"]) == m and int(Calendar.date(s, w0, 0)["d"]) > 1:
		w0 -= 1
	for r in 6:
		if r > 0 and int(Calendar.date(s, w0 + r, 0)["m"]) != m:
			break
		for d in 7:
			var q := Widgets.day_info(s, w0 + r, d)
			var inside: bool = int(q["m"]) == m
			var c := AK.pane(g, AK.sb(AK.a(acc, 0.14) if w0 + r == wk and d == day else AK.a(Tok.T1, 0.0 if inside else 0.05), 0, 6, AK.a(Tok.T1, 0.06)), 20, 4)
			AK.grow(AK.box_of(c))
			AK.tall(AK.box_of(c))
			AK.box_of(c).clip_contents = true
			AK.click(AK.box_of(c), _go_day.bind(w0 + r, d))
			AK.t(c, str(Calendar.date(s, w0 + r, d)["d"]), 14, AK.ink(acc, 0.3) if q["today"] else (Tok.T3 if q["past"] or not inside else Tok.T1))
			if inside or not q["past"]:
				for e in [[str(q["name"]), q["col"], str(q["act"])], [str(q["plan"]), Tok.T2, "plan"]]:
					if e[0] != "" and not off.has(e[2]):
						var t := AK.pane(c, AK.pad(AK.sb(AK.a(e[1], 0.22), 4), 6, 1, 4, 1), 0.0, 0)
						AK.t(t, e[0], 12, Tok.T2 if q["past"] else Tok.T1, AK.L, 0.0, true)

# ------------------------------------------------------------ the right side
func _right(row: Node) -> void:
	var v := AK.side(row, 272, true, 0)
	var th := AK.strip(v, 52, true, 8, 0.0)
	AK.tabs(th, [["day", "这一天"], ["team", "队员"]], tab, func(x: String) -> void:
		tab = x
		redraw(), acc, 52)
	var b := AK.scroll(v, "right/" + tab, 8, 14, 12)
	if str(s["phase"]) == "done":
		AK.t(b, "新赛季开始后再安排。", 12, Tok.T3)
	elif tab == "team":
		_team(b)
	else:
		_day(b)

func _day(b: Node) -> void:
	var q := Widgets.day_info(s, wk, day)
	AK.b(b, "%d月%d日 %s" % [int(q["m"]), int(Calendar.date(s, wk, day)["d"]), Calendar.DAY_NAMES[day]], 16)
	if wk != Calendar.week_index(s):
		if q["act"] == "match":
			_match_info(b, q)
		else:
			AK.para(b, "只能安排本周。比赛的日子会提前标出来。", 12, Tok.T3)
		return
	if day == Calendar.MATCH_DAY:
		if q["act"] == "match":
			_match_info(b, q)
		else:
			AK.para(b, "这周没有我们的比赛。", 14)
		return
	if day == Calendar.FREE_DAY:
		AK.para(b, pg_sunday(), 14)
		return
	var past: bool = q["past"]
	AK.t(b, "白天", 12, Tok.T3)
	if past:
		_option(b, str(q["name"]), str(Calendar.ACTS[str(q["act"])]["desc"]), q["col"], true, Callable())
	else:
		AK.pills(b, Calendar.ACT_ORDER.map(func(k): return [k, str(Calendar.ACTS[k]["name"])]), str(q["act"]), _set_act, q["col"])
		AK.para(b, str(Calendar.ACTS[str(q["act"])]["desc"]) + "。", 12, Tok.T2)
	AK.hair(b)
	var h := AK.hb(b, 6)
	AK.t(h, "晚上 · 我加的日程", 12, Tok.T3, AK.L, 0.0, true)
	AK.t(h, "本周 %d / %d" % [Desk.plans(s).size(), Desk.PLANS_PER_WEEK], 12, Tok.T3)
	var cur := Desk.plan_on(s, day)
	if cur != "":
		var e: Dictionary = Desk.DB.PLANS[cur]
		_option(b, str(e["name"]), str(e["desc"]), Tok.T2, true, Callable())
		if not past:
			AK.btn(b, "取消这件事", func() -> void:
				Desk.drop_plan(s, day)
				_changed(), "", 0, 32).size_flags_horizontal = Control.SIZE_EXPAND_FILL
		return
	var why := Desk.plan_block(s, day)
	if why != "":
		AK.para(b, why + "。", 12, Tok.T3)
		return
	for k in Desk.DB.PLANS:
		var e: Dictionary = Desk.DB.PLANS[k]
		_option(b, str(e["name"]), str(e["desc"]), Tok.T2, false, func() -> void:
			Desk.add_plan(s, day, str(k))
			_changed())

func pg_sunday() -> String:
	return "周日：%s。" % lg.pg._sunday()

func _match_info(b: Node, q: Dictionary) -> void:
	var t := tm(str(q["opp"]))
	var h := AK.hb(b, 12)
	AK.crest(h, t, 48)
	var v := AK.vb(h, 2)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	AK.t(v, "对手", 12, Tok.T3)
	AK.t(v, str(t["name"]), 16, null, AK.L, 0.0, true)
	var st := standing(str(q["opp"]))
	if not st.is_empty():
		AK.kv(b, "战绩", "第 %d 名 · %d 胜 %d 负" % [int(st["rank"]), int(st["w"]), int(st["l"])])
	AK.kv(b, "实力", "%.1f（我们 %.1f）" % [Stories.team_rating(s, str(q["opp"])), Stories.team_rating(s, us)])
	if str(q.get("res", "")) != "":
		AK.kv(b, "结果", str(q["res"]))
	else:
		AK.btn(b, "看对手资料", func() -> void:
			lg.pg.rival = str(q["opp"])
			lg._open_app("team", "rivals"), "", 0, 32).size_flags_horizontal = Control.SIZE_EXPAND_FILL

func _set_act(k: String) -> void:
	Calendar.set_activity(s, day, k)
	_changed()

func _option(b: Node, name: String, desc: String, col: Color, on: bool, cb: Callable) -> void:
	var st := AK.pad(AK.sb(AK.a(col, 0.18) if on else AK.a(Tok.T1, 0.04), 8, 0, AK.a(col, 0.8) if on else AK.a(Tok.T1, 0.0), 1), 10, 8, 10, 8)
	var row := AK.pane(b, st, 0.0, 10, true)
	if cb.is_valid() and not on:
		AK.click(AK.box_of(row), cb)
	var hold := CenterContainer.new()      # as high as the first line: the ring sits level with the name
	hold.custom_minimum_size = Vector2(14, 20)
	hold.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	hold.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(hold)
	hold.add_child(AK.Ring.new(col, on))
	var v := AK.vb(row, 1)
	AK.t(v, name, 14)
	AK.para(v, desc, 12, Tok.T3).add_theme_constant_override("line_spacing", 2)

func _team(b: Node) -> void:
	AK.para(b, "疲劳到 70，比赛能力开始下降。", 12, Tok.T3)
	for pid in my_ids():
		var p := pl(str(pid))
		var c := AK.card(b, 10, 8)
		var h := AK.hb(c, 10)
		AK.face(h, p, 36)
		var v := AK.vb(h, 3)
		v.alignment = BoxContainer.ALIGNMENT_CENTER
		var a := AK.hb(v, 6)
		AK.t(a, str(p["name"]), 14, null, AK.L, 0.0, true)
		var f: float = float(p.get("fatigue", 0.0))
		var fx: float = lg.pg.forecast(str(pid))
		AK.t(a, "疲劳 %d" % int(f), 12, Tok.T3)
		AK.tag(a, "比赛日 %d" % int(fx), Tok.LOSE if fx >= 70.0 else Tok.T2, "按现在的安排，到比赛日会有多累")
		AK.meter(v, fx / 100.0, Tok.WIN if fx < 40.0 else (Tok.WARN if fx < 70.0 else Tok.LOSE), 5)
		var items := [["", "自动（%s）" % Training.plan_text(Growth.auto_plan(p)).replace("训练 ", "").replace("练英雄 ", "")]]
		for o in Training.options(p):
			if str(o[0]) != "rest":
				items.append([str(o[0]), str(o[1])])
		AK.grow(AK.drop(c, items, Training.plan_of(s, str(pid)), func(k: String) -> void:
			Training.set_plan(s, str(pid), k)
			_changed(), 100, 30))
		var dr := AK.hb(c, 4)
		AK.t(dr, "放假", 12, Tok.T3, AK.L, 30)
		for d in Calendar.WORK_DAYS:
			var isoff: bool = Calendar.is_off(s, str(pid), d)
			var x := AK.btn(dr, "休" if isoff else str(Calendar.DAY_NAMES[d]).right(1), lg._toggle_off.bind(str(pid), d), "", 20, 26)
			for sk in ["normal", "hover", "pressed", "disabled"]:
				AK.pad(x.get_theme_stylebox(sk), 2, 2, 2, 2)
			x.add_theme_font_size_override("font_size", 12)
			if isoff:
				(x.get_theme_stylebox("normal") as StyleBoxFlat).bg_color = AK.a(Tok.WIN, 0.35)
			AK.grow(x)
			x.disabled = d < Calendar.day(s)
