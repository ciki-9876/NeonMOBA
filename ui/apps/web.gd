extends "res://ui/apps/app.gd"
## 电竞网：资讯站。顶栏是栏目和搜索；首页三栏（排名 / 新闻 / 赛程赛果）；排名、选手榜、赛果各一页；点人进选手资料，点队进战队资料。
const SIZE := Vector2(1080, 652)
const KIND := {"upset": "爆冷", "sweep": "横扫", "comeback": "逆转", "streak": "连胜", "slump": "连败", "star": "高光", "stage": "战报", "award": "奖项", "intro": "前瞻", "story": "人物"}
const PIC := {"upset": "cg_city_stage", "sweep": "cg_city_stage", "comeback": "cg_city_stage", "star": "cg_city_stage", "stage": "cg_trophy_tv", "award": "cg_trophy_tv", "story": "cg_cafe_night", "intro": "cg_city_stage", "streak": "cg_city_stage", "slump": "cg_empty_cafe"}
var view := "home"                 # home | rank | top | results | p:<player> | t:<team>
var back: Array = []
var q := ""
var kind := ""                     # the filter of the news list
var _drop: PanelContainer

func _init() -> void:
	acc = AK.tint(Color("8f9bff"))

## another season is on the table: nothing chosen before still holds
func fresh() -> void:
	view = "home"
	back = []
	kind = ""

func ground() -> String:
	return "news"

func go(p: String) -> void:
	page = p
	view = "home"
	back = []

func show_player(pid: String) -> void:
	page = "news"
	_to("p:" + pid, false)

func _to(v: String, draw := true) -> void:
	if v != view:
		back.append(view)
	view = v
	q = ""
	lg._keep.erase("pc/web/main/" + v)
	if draw:
		redraw()

func _back() -> void:
	if not back.is_empty():
		view = back.pop_back()
		redraw()

func kind_col(k: String) -> Color:
	return {"upset": Tok.PINK, "sweep": Tok.CYAN, "comeback": Tok.CARRY, "streak": Tok.WIN, "slump": Tok.LOSE, "star": Tok.SUPPORT, "stage": Tok.TANK, "award": Tok.MEMORY, "story": Tok.PINK}.get(k, Tok.T3)

## a run of defeats is filed under "streak" too
static func kind_of(x: Dictionary) -> String:
	return "slump" if str(x["kind"]) == "streak" and str(x["text"]).contains("连败") else str(x["kind"])

func build(into: Control) -> void:
	acc = AK.tint(Color("8f9bff"))
	var top := AK.strip(into, 52, true, 16, 0.55)
	AK.gl(top, "globe", 20, acc)
	AK.b(top, "电竞网", 16)
	var cur := view if not (view.begins_with("p:") or view.begins_with("t:")) else ""
	AK.tabs(top, [["home", "新闻"], ["rank", "战队排名"], ["top", "选手榜"], ["results", "赛程赛果"]], cur, func(x: String) -> void: _to(x), acc, 52)
	AK.push(top)
	AK.search(top, "搜索选手、战队", q, func(x: String) -> void:
		q = x
		_suggest(), 240)
	var hold := Control.new()
	AK.tall(hold)
	into.add_child(hold)
	var row := AK.hb(hold, 0)
	row.set_anchors_preset(Control.PRESET_FULL_RECT)
	if view == "home":
		_home(row)
	else:
		var m := AK.scroll(row, "main/" + view, 12, 24, 16)
		if not back.is_empty() and (view.begins_with("p:") or view.begins_with("t:")):
			var h := AK.hb(m, 0)
			AK.btn(h, "返回", _back, "text", 0, 28, "left")
		if view.begins_with("p:"):
			_player(m, view.substr(2))
		elif view.begins_with("t:"):
			_team(m, view.substr(2))
		else:
			match view:
				"rank": _rank(m)
				"top": _top(m)
				"results": _results(m)
	_drop = PanelContainer.new()                     # what the search found, over the page
	_drop.set_meta("bare", true)
	var st := AK.sb(Tok.BG2, 10, 8, AK.a(Tok.T1, 0.2))
	st.shadow_color = AK.shade(0.7)
	st.shadow_size = 16
	_drop.add_theme_stylebox_override("panel", st)
	_drop.anchor_left = 1.0
	_drop.anchor_right = 1.0
	_drop.offset_left = -276
	_drop.offset_right = -16
	_drop.offset_top = 4
	_drop.visible = false
	hold.add_child(_drop)
	if q != "":
		_suggest()

func _suggest() -> void:
	AK.clear(_drop)
	_drop.visible = q.strip_edges() != ""
	if not _drop.visible:
		return
	_drop.custom_minimum_size.x = 260
	var v := AK.vb(_drop, 2)
	var r := find(q, 6)
	if (r["players"] as Array).is_empty() and (r["teams"] as Array).is_empty():
		AK.t(v, "没有找到「%s」" % q.strip_edges().left(8), 14, Tok.T3).custom_minimum_size.y = 32
	for tid in (r["teams"] as Array).slice(0, 4):
		var x := AK.line(v, _to.bind("t:" + str(tid)), 38, false, null, 8, 10)
		AK.crest(x, tm(tid), 26)
		AK.t(x, str(tm(tid)["name"]), 14, null, AK.L, 0.0, true)
		AK.t(x, "战队", 12, Tok.T3)
	for pid in r["players"]:
		var x := AK.line(v, _to.bind("p:" + str(pid)), 38, false, null, 8, 10)
		AK.face(x, pl(pid), 26)
		AK.t(x, str(pl(pid)["name"]), 14, null, AK.L, 0.0, true)
		AK.t(x, str(tm(str(pl(pid).get("team", ""))).get("name", "自由身")) if str(pl(pid).get("team", "")) != "" else "自由身", 12, Tok.T3)
	_drop.size = Vector2(260, 0)

# ------------------------------------------------------------ home
func _home(row: Node) -> void:
	if wide >= 940.0:
		var l := AK.side(row, 224, false, 0)
		var lb := AK.scroll(l, "rank", 0, 12, 12)
		AK.sect(lb, "战队排名", "", acc)
		var i := 1
		for tid in all_teams().slice(0, 10):
			var x := AK.line(lb, _to.bind("t:" + str(tid)), 40, str(tid) == us, acc, 6, 8)
			AK.t(x, str(i), 12, Tok.T3, AK.R, 18)
			AK.crest(x, tm(tid), 24)
			AK.t(x, str(tm(tid)["name"]), 14, null, AK.L, 0.0, true)
			AK.t(x, "%.1f" % Stories.team_rating(s, tid), 12, Tok.T2)
			i += 1
		AK.gap(lb, 4)
		AK.btn(lb, "完整排名", _to.bind("rank"), "text", 0, 30).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var m := AK.scroll(row, "main/home", 12, 20, 16)
	news(m, kind, func(x: String) -> void:
		kind = x
		redraw(), false)
	var r := AK.side(row, 252, true, 0)
	var rb := AK.scroll(r, "side", 4, 12, 12)
	AK.sect(rb, "即将开打", match_date() if str(s["phase"]) != "done" else "", acc)
	var todo: Array = Season.current_series(s).filter(func(x): return not Series.done(x))
	by_league(rb, todo, false)
	if todo.is_empty():
		AK.t(rb, "这一轮已经打完了", 12, Tok.T3).custom_minimum_size.y = 28
	AK.gap(rb, 8)
	AK.sect(rb, "最新赛果", "", acc)
	var done := played("", 6)
	for x in done:
		small_match(rb, x, lg._open_series.bind(x))
	if done.is_empty():
		AK.t(rb, "赛季还没开始", 12, Tok.T3).custom_minimum_size.y = 28

## the matches of this round in a narrow column, our league first, each league under its name
func by_league(parent: Node, list: Array, dated := true) -> void:
	var by := {}
	for x in list:
		var k: String = str(World.LEAGUE_NAMES.get(str(x.get("league", "")), week_name(x)))
		if not by.has(k):
			by[k] = []
		by[k].append(x)
	var own := str(World.LEAGUE_NAMES.get(Season.human_league(s), ""))
	var ks: Array = by.keys()
	ks.sort_custom(func(a, b): return str(a) == own and str(b) != own)
	for k in ks:
		var h := AK.hb(parent, 6)
		h.custom_minimum_size.y = 24
		AK.t(h, k, 14 if dated else 12, Tok.T2, AK.L, 0.0, true)
		if dated:
			AK.t(h, match_date(), 12, Tok.T3)
		for x in by[k]:
			small_match(parent, x, Callable())

## a match in a narrow column: two lines, the winner bright, ours on a tint
func small_match(parent: Node, x: Dictionary, cb: Callable, note := "") -> void:
	var ours: bool = str(x["a"]) == us or str(x["b"]) == us
	var row := AK.pane(parent, AK.pad(AK.sb(AK.a(acc, 0.16) if ours and note == "" else AK.a(Tok.T1, 0.035), 6), 10, 6, 10, 6), 0.0, 10, true)
	if cb.is_valid():
		AK.click(AK.box_of(row), cb)
	var v := AK.vb(row, 2)
	for side in 2:
		var tid := Series.tid(x, side)
		var done: bool = Series.done(x)
		var win: bool = done and str(x["winner"]) == tid
		var h := AK.hb(v, 8)
		AK.crest(h, tm(tid), 20)
		AK.t(h, lg._tname(tid), 14, Tok.T1 if win or not done else Tok.T3, AK.L, 0.0, true)
		if done:
			AK.b(h, str(int(x["score"][side])), 14, Tok.T1 if win else Tok.T3)
	if note != "":
		AK.t(row, note, 12, Tok.T3, AK.R, 52)
	elif not Series.done(x):
		AK.t(row, "BO%d" % int(x.get("best_of", 3)), 12, Tok.T3)

## the news column (the phone uses it too)
func news(m: Node, filt: String, on_filt: Callable, narrow: bool) -> void:
	var items: Array = (s["news"] as Array).duplicate()
	items.reverse()
	var kinds := {}
	for x in items:
		kinds[kind_of(x)] = true
	if items.is_empty():
		AK.empty(m, "doc", "还没有新闻", "城市赛打完以后，会有人开始写你们")
		return
	var list := [["", "全部"]]
	for k in KIND:
		if kinds.has(k):
			list.append([k, KIND[k]])
	AK.pills(m, list, filt, on_filt, acc, false, 9)
	if filt != "":
		items = items.filter(func(x): return kind_of(x) == filt)
	var nw: int = Season.n_weeks(s)
	var when := func(x: Dictionary) -> String: return ("第 %d 周" % (int(x["week"]) + 1)) if int(x["week"]) < nw else "季后赛"
	# the headline: ours if there is one, else the newest that is more than a streak
	var head: Dictionary = {}
	if filt == "":
		for x in items.slice(0, 12):
			if str(x["text"]).contains(lg._tname(us)):
				head = x
				break
		if head.is_empty():
			head = items[0]
		var c := AK.pane(m, AK.sb(Tok.BG2.lerp(Tok.BG1, 0.45), 12), 0.0, 0)
		var pic: String = str(PIC.get(kind_of(head), "cg_city_stage"))
		if str(head["text"]).contains(lg._tname(us)) and not kind_of(head) in ["stage", "award", "slump"]:
			pic = "cg_cafe_night"                       # about us: our own cafe
		AK.banner(c, "res://art/m3/%s.png" % pic, 176.0 if not narrow else 130.0, Vector4(12, 12, 0, 0), {"cg_trophy_tv": 0.6, "cg_cafe_night": 0.12}.get(pic, 0.0))
		var tb := AK.pane(c, AK.pad(AK.sb(AK.a(Tok.T1, 0.0)), 16, 12, 16, 14), 0.0, 6)
		var h := AK.hb(tb, 8)
		AK.tag(h, "头条", acc, "", true)
		AK.tag(h, str(KIND.get(kind_of(head), "消息")), kind_col(kind_of(head)))
		AK.t(h, when.call(head), 12, Tok.T3)
		var l := AK.para(tb, str(head["text"]), 20 if not narrow else 16, Tok.T1)
		l.add_theme_font_override("font", Tok.pixel) if Tok.pixel != null else null
	var box := AK.vb(m, 0)
	var last := ""
	for x in items.slice(0, 40):
		if x == head:
			continue
		var wn: String = when.call(x)
		if wn != last:
			last = wn
			AK.t(box, wn, 12, Tok.T3).custom_minimum_size.y = 28
		var ours: bool = str(x["text"]).contains(lg._tname(us))
		var row := AK.line(box, Callable(), 40, false, null, 8, 10)
		if ours:
			(AK.box_of(row).get_theme_stylebox("panel") as StyleBoxFlat).bg_color = AK.a(acc, 0.12)
		var tg := AK.hb(row, 0)
		tg.custom_minimum_size.x = 40
		AK.tag(tg, str(KIND.get(kind_of(x), "消息")), kind_col(kind_of(x)))
		var tl := AK.para(row, str(x["text"]), 14, Tok.T1)
		tl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		if narrow:
			tl.custom_minimum_size.y = 40

# ------------------------------------------------------------ the other pages
func _rank(m: Node) -> void:
	AK.b(m, "战队排名", 24)
	AK.t(m, "按首发三人的平均能力排，职业和次级一起算", 12, Tok.T3)
	var t := Tab.new(m, [["", 28, AK.R], ["战队", 0, AK.L, 150], ["首发", 96], ["联赛", 84], ["联赛名次", 60, AK.R], ["战绩", 60, AK.R], ["近况", 108, AK.C], ["实力*", 52, AK.R]], 42)
	var i := 1
	for tid in all_teams():
		var st := standing(str(tid))
		t.row([[str(i), Tok.T2], func(h: Node) -> void:
			AK.crest(h, tm(tid), 28)
			AK.t(h, str(tm(tid)["name"]), 14, null, AK.L, 0.0, true), func(h: Node) -> void:
			for pid in (tm(tid)["players"] as Array).slice(0, 3):
				AK.face(h, pl(str(pid)), 28).tooltip_text = str(pl(str(pid))["name"]), [str(World.LEAGUE_NAMES.get(str(tm(tid).get("league", "")), "–")), Tok.T2],
			["%d" % int(st["rank"]) if not st.is_empty() else "–", Tok.T2], "%d - %d" % [int(st["w"]), int(st["l"])] if not st.is_empty() else "–",
			func(h: Node) -> void: AK.form(h, st.get("form", [])), func(h: Node) -> void: AK.b(h, "%.1f" % Stories.team_rating(s, tid), 14)], _to.bind("t:" + str(tid)), str(tid) == us, acc)
		i += 1

func _top(m: Node) -> void:
	AK.b(m, "选手榜", 24)
	AK.t(m, "影响力：比同职业的平均水平高多少，看击倒、助攻、伤害、治疗和 MVP", 12, Tok.T3)
	var rows: Array = Stories.leaderboard(s)
	if rows.is_empty():
		AK.empty(m, "chart", "赛季还没开始")
		return
	var t := Tab.new(m, [["", 28, AK.R], ["选手", 0, AK.L, 140], ["影响力*", 60, AK.R], ["职业", 56], ["战队", 84], ["场次", 40, AK.R], ["击倒 / 阵亡 / 助攻", 124, AK.R], ["场均伤害", 72, AK.R], ["MVP", 40, AK.R]], 42)
	var i := 1
	for r in rows.slice(0, 30):
		var p := pl(str(r["pid"]))
		t.row([[str(i), Tok.T1 if i <= 3 else Tok.T3], func(h: Node) -> void:
			AK.face(h, p, 30)
			AK.t(h, str(r["name"]), 14, null, AK.L, 0.0, true), func(h: Node) -> void: AK.b(h, "%+d%%" % int(round(float(r["impact"]) * 100.0)), 14), func(h: Node) -> void: AK.role(h, str(p["role"])), [str(r["team"]), Tok.T2], [str(int(r["maps"])), Tok.T2],
			"%d / %d / %d" % [int(r["k"]), int(r["d"]), int(r["a"])], [AK.money(int(float(r["dmg"]) / maxf(1.0, float(r["maps"])))), Tok.T2], [str(int(r["mvp"])), Tok.T1 if int(r["mvp"]) > 0 else Tok.T3]],
			_to.bind("p:" + str(r["pid"])), str(p.get("team", "")) == us, acc)
		i += 1

func _results(m: Node) -> void:
	AK.b(m, "赛程赛果", 24)
	var cur: Array = Season.current_series(s).filter(func(x): return not Series.done(x))
	if not cur.is_empty():
		AK.sect(m, "即将开打", match_date(), acc)
		match_groups(m, cur, false)
	var by := {}
	for x in played("", 60):
		var k := week_name(x)
		if not by.has(k):
			by[k] = []
		by[k].append(x)
	for k in by:
		AK.sect(m, k, "点一场看详情", acc)
		match_groups(m, by[k], true)
	if by.is_empty() and cur.is_empty():
		AK.empty(m, "cal", "还没有比赛")

# ------------------------------------------------------------ a player's page
## another app shows a player with our page; links go through its own cb
func lend_player(m: Node, pid: String, cb: Callable, col: Color) -> void:
	var own := acc
	acc = col
	_player(m, pid, cb)
	acc = own

func _stats_of(pid: String) -> Dictionary:
	for r in Stories.leaderboard(s):
		if str(r["pid"]) == pid:
			return r
	return {}

func _player(m: Node, pid: String, link := Callable()) -> void:
	if not link.is_valid():
		link = func(v: String) -> void: _to(v)
	var p := pl(pid)
	if p.is_empty():
		return
	var tid := str(p.get("team", ""))
	var head := AK.pane(m, AK.sb(AK.a(Tok.role_color(str(p["role"])), 0.13), 12, 16, AK.a(Tok.role_color(str(p["role"])), 0.3)), 0.0, 20, true)
	AK.face(head, p, 112)
	var v := AK.vb(head, 6)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	AK.b(v, str(p["name"]), 36)
	var h := AK.hb(v, 8)
	AK.role(h, str(p["role"]))
	if tid != "":
		AK.crest(h, tm(tid), 22)
		var tl := AK.t(h, str(tm(tid)["name"]), 14)
		tl.mouse_filter = Control.MOUSE_FILTER_STOP
		AK.click(tl, link.bind("t:" + tid))
	else:
		AK.t(h, "自由身", 14, Tok.T2)
	AK.t(h, "%d 岁" % int(p["age"]), 14, Tok.T2)
	if str(p.get("tagline", "")) != "":
		AK.para(v, str(p["tagline"]), 14, Tok.T2)
	var r := AK.vb(head, 0)
	r.size_flags_horizontal = Control.SIZE_SHRINK_END
	r.alignment = BoxContainer.ALIGNMENT_CENTER
	AK.b(r, "%.1f" % World.rating(p), 36, null, AK.R)
	AK.t(r, "平均能力", 12, Tok.T3, AK.R)
	var two := AK.hb(m, 16)
	var a := AK.vb(two, 8)
	AK.sect(a, "本赛季", "", acc)
	var st := _stats_of(pid)
	var sc := AK.card(a, 16, 12)
	if st.is_empty():
		AK.t(sc, "这个赛季还没有出场。", 14, Tok.T3)
	else:
		var n := maxf(1.0, float(st["maps"]))
		var g := GridContainer.new()
		g.columns = 3
		g.add_theme_constant_override("h_separation", 12)
		g.add_theme_constant_override("v_separation", 12)
		sc.add_child(g)
		for q2 in [["%.1f" % float(st["kda"]), "KDA"], ["%.1f" % (float(st["k"]) / n), "场均击倒"], ["%.1f" % (float(st["d"]) / n), "场均阵亡"], ["%.1f" % (float(st["a"]) / n), "场均助攻"], [AK.money(int(float(st["dmg"]) / n)), "场均伤害"], [str(int(st["mvp"])), "MVP"]]:
			AK.stat(g, q2[0], q2[1])
	AK.sect(a, "常用英雄", "熟练度", acc)
	var hc := AK.card(a, 12, 8)
	for hid in Pages.top_heroes(p, 4):
		var x := AK.hb(hc, 10)
		AK.pic(x, Art.hero_path(str(hid)), 32, 32, 8)
		AK.t(x, str(HeroesDB.HEROES[hid]["short"]), 14, null, AK.L, 56)
		AK.meter(x, float(p["prof"][hid]) / 100.0, acc, 6)
		AK.t(x, str(int(p["prof"][hid])), 14, null, AK.R, 28)
	var b := AK.vb(two, 8)
	AK.sect(b, "能力", "满分 20", acc)
	var ac := AK.card(b, 14, 8)
	for k in Profiles.ATTRS:
		var x := AK.hb(ac, 10)
		AK.t(x, str(Profiles.ATTR_NAMES[k]), 14, Tok.T2, AK.L, 40)
		AK.meter(x, float(p["attrs"][k]) / 20.0, acc, 6)
		AK.b(x, str(int(p["attrs"][k])), 14, null, AK.R, 24)
	AK.sect(b, "最近的比赛", "", acc)
	var list := played(tid, 5) if tid != "" else []
	var rc := AK.card(b, 6, 2)
	if list.is_empty():
		AK.t(rc, "还没有比赛。", 14, Tok.T3).custom_minimum_size.y = 32
	for x in list:
		result_row(rc, x, tid)

## one result from one club's side: win or loss, the score, against whom
func result_row(parent: Node, x: Dictionary, tid: String) -> void:
	var sc := score_for(x, tid)
	var win: bool = str(x["winner"]) == tid
	var row := AK.line(parent, lg._open_series.bind(x), 36, false, null, 8, 10)
	AK.form(row, [win])
	AK.b(row, "%d : %d" % [sc[0], sc[1]], 14, null, AK.C, 40)
	AK.crest(row, tm(other(x, tid)), 22)
	AK.t(row, lg._tname(other(x, tid)), 14, null, AK.L, 0.0, true)
	AK.t(row, week_name(x), 12, Tok.T3)

func _team(m: Node, tid: String) -> void:
	var t := tm(tid)
	var st := standing(tid)
	var col: Color = t["col"] if t.get("col") is Color else acc
	var head := AK.pane(m, AK.sb(AK.a(col, 0.13), 12, 16, AK.a(col, 0.3)), 0.0, 20, true)
	AK.crest(head, t, 88)
	var v := AK.vb(head, 6)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	AK.b(v, str(t["name"]), 36)
	var h := AK.hb(v, 8)
	AK.tag(h, str(World.LEAGUE_NAMES.get(str(t.get("league", "")), "")), acc)
	if str(t.get("coach", "")) != "":
		AK.t(h, "主教练 %s" % World.display_name(w, str(t["coach"])), 14, Tok.T2)
	for q2 in [["%.1f" % Stories.team_rating(s, tid), "实力"]] + ([["第 %d" % int(st["rank"]), "联赛名次"], ["%d - %d" % [int(st["w"]), int(st["l"])], "战绩"]] if not st.is_empty() else []):
		var sv := AK.stat(head, q2[0], q2[1], null, 24, false)
		sv.alignment = BoxContainer.ALIGNMENT_CENTER
		sv.custom_minimum_size.x = 64
		for lb in sv.get_children():
			(lb as Label).horizontal_alignment = AK.R
	AK.sect(m, "阵容", "", acc)
	roster(m, tid, func(pid: String) -> void: _to("p:" + pid))
	AK.sect(m, "赛果", "", acc)
	var list := played(tid, 8)
	var rc := AK.card(m, 6, 2)
	if list.is_empty():
		AK.t(rc, "还没有打过比赛。", 14, Tok.T3).custom_minimum_size.y = 32
	for x in list:
		result_row(rc, x, tid)

## the players of a club side by side
func roster(m: Node, tid: String, cb: Callable) -> void:
	var row := AK.hb(m, 10)
	for pid in tm(tid)["players"]:
		var p := pl(str(pid))
		var c := AK.pane(row, AK.sb(AK.a(Tok.T1, 0.045), 10, 12, AK.a(Tok.T1, 0.09)), 0.0, 8)
		AK.click(AK.box_of(c), cb.bind(str(pid)))
		var cc := CenterContainer.new()
		cc.mouse_filter = Control.MOUSE_FILTER_IGNORE
		c.add_child(cc)
		AK.face(cc, p, 72)
		AK.t(c, str(p["name"]), 16, null, AK.C, 0.0, true)
		var h := AK.hb(c, 8)
		h.alignment = BoxContainer.ALIGNMENT_CENTER
		AK.role(h, str(p["role"]))
		AK.b(h, "%.1f" % World.rating(p), 14)
