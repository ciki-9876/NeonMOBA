extends "res://ui/apps/app.gd"
## 联赛：一本赛事百科。左边是词条和本页目录，中间是正文（赛程、积分榜、淘汰赛、数据），右边是信息框。
## page = schedule | table | stats（别处点进来时跳到哪一节）；art = 正在看的词条。
const Worlds = preload("res://game/league/worlds.gd")
const Cup = preload("res://game/league/cup.gd")
const SIZE := Vector2(1080, 652)
var art := ""                      # pro | sec | cup | worlds | city | hist | t:<team id>
var q := ""
var wk := -1                       # the week shown under 逐周赛程
var _marks := {}                   # section id -> its title control
var _jump := ""
var _hits: VBoxContainer

func _init() -> void:
	acc = AK.tint(Tok.TANK)

## another season is on the table: nothing chosen before still holds
func fresh() -> void:
	art = ""
	q = ""
	wk = -1

func ground() -> String:
	return "schedule"

func go(p: String) -> void:
	page = p
	art = ""
	_jump = p

func home_art() -> String:
	match str(s["phase"]):
		"city": return "city"
		"worlds": return "worlds"
		"cup": return "cup"
	var own := Season.human_league(s)
	return own if own != "" else "pro"

func build(into: Control) -> void:
	acc = AK.tint(Tok.TANK)
	if (art == "city" and not s.has("city")) or (art == "worlds" and not s.has("worlds")) or (art == "cup" and not Cup.has(s)) or (art == "hist" and (s.get("history", []) as Array).is_empty()):
		art = ""
	if art == "":
		art = home_art()
		wk = -1
	_marks = {}
	var row := AK.hb(into, 0)
	AK.tall(row)
	var left := AK.side(row, 204, false, 0)
	var mid := AK.scroll(row, "art/" + art, 10, 24, 18)
	var b := _toc_later(left)
	if art.begins_with("t:"):
		_team_page(mid, art.substr(2))
	else:
		match art:
			"pro", "sec": _league_page(mid, art)
			"cup": _cup_page(mid)
			"worlds": _worlds_page(mid)
			"city": _city_page(mid)
			"hist": _hist_page(mid)
	_toc(b)
	if wide >= 940.0:
		_box(AK.scroll_of(mid).get_parent())
	if _jump != "":
		var j := _jump
		_jump = ""
		_go_mark.call_deferred(j)

func _go_mark(k: String) -> void:
	if not _marks.has(k) or not is_instance_valid(_marks[k]):
		return
	var c: Control = _marks[k]
	if not c.is_inside_tree():
		return
	await c.get_tree().process_frame
	await c.get_tree().process_frame
	if not is_instance_valid(c) or not c.is_inside_tree():
		return
	var sc := AK.scroll_of(c.get_parent())
	if sc != null:
		sc.scroll_vertical = int(maxf(0.0, c.position.y - 2.0)) if k != "schedule" else 0

func _open(a: String) -> void:
	art = a
	q = ""
	lg._keep.erase("pc/league/art/" + a)
	redraw()

# ------------------------------------------------------------ left
func _toc_later(left: Node) -> VBoxContainer:
	var top := AK.strip(left, 52, true, 12, 0.0)
	AK.search(top, "搜索战队", q, func(x: String) -> void:
		q = x
		_find())
	var b := AK.scroll(left, "nav", 2, 8, 8)
	_hits = AK.vb(b, 2)
	_find()
	AK.t(b, "赛事", 12, Tok.T3).custom_minimum_size.y = 24
	var list := [["pro", "职业联赛", "cup"], ["sec", "次级联赛", "medal"]]
	if str(s["phase"]) == "city" or s.has("city"):
		list.append(["city", "城市赛", "pin"])
	if Cup.has(s):
		list.append(["cup", "联赛杯", "shield"])
	if s.has("worlds"):
		list.append(["worlds", "世界赛", "globe"])
	if not (s.get("history", []) as Array).is_empty():
		list.append(["hist", "历届冠军", "star"])
	for x in list:
		AK.nav(b, str(x[2]), str(x[1]), art == str(x[0]), _open.bind(str(x[0])), acc)
	return b

func _toc(b: Node) -> void:
	if _marks.size() < 2:
		return
	AK.gap(b, 6)
	AK.t(b, "本页目录", 12, Tok.T3).custom_minimum_size.y = 24
	var n := 1
	for k in _marks:
		var x := AK.line(b, _go_mark.bind(str(k)), 28, false, null, 10, 8)
		AK.t(x, "%d" % n, 12, Tok.T3, AK.R, 14)
		AK.t(x, str(_marks[k].get_meta("name")), 14, AK.ink(acc, 0.25), AK.L, 0.0, true)
		n += 1

func _find() -> void:
	AK.clear(_hits)
	if q.strip_edges() == "":
		return
	var r: Array = find(q)["teams"]
	if r.is_empty():
		AK.t(_hits, "没有这支战队", 12, Tok.T3).custom_minimum_size.y = 28
	for tid in r.slice(0, 6):
		var x := AK.line(_hits, _open.bind("t:" + str(tid)), 36, false, null, 8, 8)
		AK.crest(x, tm(str(tid)), 22)
		AK.t(x, str(tm(str(tid))["name"]), 14, null, AK.L, 0.0, true)
	AK.hair(_hits)

# ------------------------------------------------------------ the article
func _h1(b: Node, title: String, sub: String) -> void:
	AK.b(b, title, 24)
	AK.t(b, sub, 14, Tok.T2, AK.L, 0.0, true)
	AK.hair(b, 0.16)

func _h2(b: Node, k: String, title: String, note := "") -> HBoxContainer:
	AK.gap(b, 6)
	var h := AK.sect(b, title, note, acc)
	h.set_meta("name", title)
	_marks[k] = h
	return h

func _league_page(b: Node, lx: String) -> void:
	_h1(b, "%s · 第 %d 赛季" % [World.LEAGUE_NAMES[lx], int(s["no"])], lg._stage_label())
	_round(b, lx)
	_h2(b, "table", "积分榜", "前 4 进季后赛 · 第 8 名降级" if lx == "pro" else "前 4 进季后赛 · 冠军升级")
	_standings(b, lx)
	var po: Array = s["leagues"][lx]["playoffs"]
	if not po.is_empty():
		_h2(b, "po", "季后赛")
		_bracket(b, po, ["半决赛", "决赛"])
	_h2(b, "stats", "选手榜", "影响力：比同职业的平均水平高多少")
	_players(b, lx)
	_h2(b, "heroes", "英雄榜", "两个联赛合计")
	_heroes(b)
	_h2(b, "weeks", "逐周赛程")
	_weeks(b, lx)

## this round, with what can be done about it
func _round(b: Node, lx: String) -> void:
	var list: Array = Season.current_series(s).filter(func(x): return str(x.get("league", "")) == lx or (str(x.get("league", "")) in ["", "promo"] and lx == home_art()))
	var match_day: bool = Calendar.day(s) >= Calendar.MATCH_DAY
	_h2(b, "schedule", "本轮赛程", "比赛日 %s" % match_date() if str(s["phase"]) != "done" else "")
	if str(s["phase"]) == "done":
		AK.para(b, _done_text(), 14)
		return
	if list.is_empty():
		AK.t(b, "这一轮没有比赛。", 14, Tok.T3)
		return
	var c := AK.card(b, 6, 2)
	for x in list:
		_match(c, x)
	if match_day and not Season.stage_done(s):
		var h := AK.hb(b, 8)
		AK.push(h)
		AK.btn(h, "其余比赛全部出结果", lg._skip_others, "", 0, 32)

func _done_text() -> String:
	var up: bool = (s["moves"]["up"] as Array).has(us)
	var down: bool = (s["moves"]["down"] as Array).has(us)
	var wp: String = Worlds.human_place(s)
	return "赛季结束。%s%s" % ["我们升入了职业联赛！" if up else ("我们降入了次级联赛。" if down else ""), ("世界赛成绩：%s。" % wp) if wp != "" else ""]

func _match(c: Node, x: Dictionary) -> void:
	var mine: bool = str(x["a"]) == us or str(x["b"]) == us
	if not Series.done(x) and Calendar.day(s) < Calendar.MATCH_DAY:
		match_line(c, x, Callable(), 44, "BO%d" % int(x.get("best_of", 3)))
		return
	var row := match_line(c, x, Callable(), 44)
	if mine:
		(AK.box_of(row).get_theme_stylebox("panel") as StyleBoxFlat).bg_color = AK.a(acc, 0.14)
	var g := Control.new()                     # as wide as the buttons: the score stays in the middle of the card
	g.custom_minimum_size.x = 132
	row.add_child(g)
	row.move_child(g, 0)
	var act := AK.hb(row, 6)
	act.custom_minimum_size.x = 132
	act.alignment = BoxContainer.ALIGNMENT_END
	if Series.done(x):
		AK.btn(act, "详情", lg._open_series.bind(x), "text", 56, 30)
		return
	if not mine:
		AK.btn(act, "出结果", lg._skip_one.bind(x), "", 64, 30)
	AK.btn(act, "进入" if mine else "观战", lg._open_series.bind(x), "go" if mine else "", 60, 30)

func _standings(b: Node, lx: String) -> void:
	var t := Tab.new(b, [["", 24, AK.C], ["战队", 0], ["近况", 108, AK.C], ["胜", 36, AK.R], ["负", 36, AK.R], ["实力", 48, AK.R]], 36)
	var i := 1
	for r in Season.standings(s, lx):
		var id := str(r["id"])
		var edge = Tok.WIN if i <= 4 else (Tok.LOSE if i == 8 and lx == "pro" else AK.a(Tok.T1, 0.0))
		t.row([[str(i), Tok.T2], func(h: Node) -> void:
			AK.crest(h, tm(id), 24)
			AK.t(h, str(tm(id)["name"]), 14, null, AK.L, 0.0, true),
			func(h: Node) -> void: AK.form(h, r["form"]),
			str(int(r["w"])), [str(int(r["l"])), Tok.T2], ["%.1f" % Stories.team_rating(s, id), Tok.T2]], _open.bind("t:" + id), id == us, acc, edge)
		i += 1
	var h := AK.hb(b, 14)
	for q2 in [[Tok.WIN, "进季后赛"]] + ([[Tok.LOSE, "降级"]] if lx == "pro" else []):
		var kb := AK.hb(h, 6)
		var r := ColorRect.new()
		r.color = q2[0]
		r.custom_minimum_size = Vector2(3, 12)
		r.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		kb.add_child(r)
		AK.t(kb, q2[1], 12, Tok.T3)

func _players(b: Node, lx: String) -> void:
	var rows: Array = Stories.leaderboard(s).filter(func(r): return lx == "" or str(tm(str(pl(str(r["pid"])).get("team", ""))).get("league", "")) == lx)
	if rows.is_empty():
		AK.t(b, "赛季还没开始。", 14, Tok.T3)
		return
	var t := Tab.new(b, [["", 24, AK.C], ["选手", 0, AK.L, 150], ["影响力*", 56, AK.R], ["战队", 84], ["击倒 / 阵亡 / 助攻", 116, AK.R], ["场均伤害", 60, AK.R], ["MVP", 36, AK.R]], 38)
	var i := 1
	for r in rows.slice(0, 10):
		var p := pl(str(r["pid"]))
		t.row([[str(i), Tok.T1 if i <= 3 else Tok.T3], func(h: Node) -> void:
			AK.face(h, p, 28)
			AK.t(h, str(r["name"]), 14, null, AK.L, 0.0, true),
			func(h: Node) -> void: AK.b(h, "%+d%%" % int(round(float(r["impact"]) * 100.0)), 14), [str(r["team"]), Tok.T2], "%d / %d / %d" % [int(r["k"]), int(r["d"]), int(r["a"])], [AK.money(int(float(r["dmg"]) / maxf(1.0, float(r["maps"])))), Tok.T2], [str(int(r["mvp"])), Tok.T1 if int(r["mvp"]) > 0 else Tok.T3]],
			_player.bind(str(r["pid"])), str(p.get("team", "")) == us, acc)
		i += 1

func _player(pid: String) -> void:
	lg.apps["web"].show_player(pid)
	lg._open_app("web")

func _heroes(b: Node) -> void:
	var hs: Dictionary = s["hstats"]
	var ids: Array = hs.keys()
	if ids.is_empty():
		AK.t(b, "赛季还没开始。", 14, Tok.T3)
		return
	ids.sort_custom(func(x, y): return int(hs[x]["picks"]) + int(hs[x]["bans"]) > int(hs[y]["picks"]) + int(hs[y]["bans"]))
	var t := Tab.new(b, [["", 24, AK.C], ["英雄", 0], ["出场", 48, AK.R], ["被禁", 48, AK.R], ["胜率", 140, AK.R]], 38)
	var i := 1
	for hid in ids.slice(0, 10):
		var e: Dictionary = hs[hid]
		var wr: float = float(e["wins"]) / maxf(1.0, float(e["picks"]))
		t.row([[str(i), Tok.T3], func(h: Node) -> void:
			AK.pic(h, Art.hero_path(str(hid)), 28, 28, 6)
			AK.t(h, str(HeroesDB.HEROES[hid]["short"]), 14)
			AK.role(h, str(HeroesDB.HEROES[hid]["role"])), str(int(e["picks"])), [str(int(e["bans"])), Tok.T2], func(h: Node) -> void:
			AK.meter(h, wr, Tok.WIN if wr >= 0.5 else Tok.LOSE, 6, 80)
			AK.t(h, "%d%%" % int(wr * 100.0), 14, null, AK.R, 40)])
		i += 1

func _weeks(b: Node, lx: String) -> void:
	var weeks: Array = s["leagues"][lx]["weeks"]
	if wk < 0 or wk >= weeks.size():
		wk = clampi(int(s["week"]), 0, weeks.size() - 1)
	var list := []
	for i in weeks.size():
		list.append([str(i), "第 %d 周" % (i + 1)])
	AK.pills(b, list, str(wk), func(x: String) -> void:
		wk = int(x)
		redraw(), acc)
	var c := AK.card(b, 6, 2)
	for x in weeks[wk]:
		match_line(c, x, lg._open_series.bind(x) if Series.done(x) else Callable(), 38, "BO%d" % int(x.get("best_of", 3)))

## a knock-out table: every round is a column, every match stands in the middle of the two it comes from
func _bracket(b: Node, rounds: Array, names: Array) -> void:
	var t := Bracket.new()
	t.app = self
	t.rounds = rounds
	t.names = names
	b.add_child(t)
	t.fill()

class Bracket extends Control:
	const H := 60.0                    # of a match
	const HEAD := 30.0
	const GAP := 20.0
	var app
	var rounds := []
	var names := []
	var cells := []                    # [control, round, place]
	var step := 74.0
	var first := 1                     # matches in the first round
	func fill() -> void:
		first = maxi(1, 1 << (names.size() - 1))
		step = 74.0 if first > 2 else 84.0
		custom_minimum_size.y = HEAD + step * first + (30.0 if first < 3 else 0.0)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		for r in names.size():
			var l := AK.t(self, str(names[r]), 12, Tok.T3, AK.C)
			cells.append([l, r, -1])
			for k in first >> r:
				var x: Dictionary = rounds[r][k] if r < rounds.size() and k < (rounds[r] as Array).size() else {}
				var c := AK.pane(self, AK.sb(AK.a(Tok.T1, 0.05), 8, 0, AK.a(Tok.T1, 0.10)), 20, 0)
				AK.box_of(c).clip_contents = true
				cells.append([AK.box_of(c), r, k])
				for side in 2:
					_side(c, x, side)
				if r == names.size() - 1 and not x.is_empty() and app.Series.done(x):
					var won := AK.pane(self, AK.sb(AK.a(Tok.WIN, 0.18), 8), 20, 6, true)      # who took it, right under the final
					won.alignment = BoxContainer.ALIGNMENT_CENTER
					AK.gl(won, "cup", 14, AK.ink(Tok.WIN, 0.1))
					AK.t(won, "冠军 " + app._any_name(str(x["winner"])), 12, AK.ink(Tok.WIN, 0.1))
					cells.append([AK.box_of(won), r, -2])
				if not x.is_empty() and app.Series.done(x):
					AK.click(AK.box_of(c), app.lg._open_series.bind(x))
		resized.connect(_lay)
		_lay()
	func _side(c: Node, x: Dictionary, side: int) -> void:
		var h := AK.line(c, Callable(), 29, false, null, 8, 6)
		if x.is_empty():
			AK.t(h, "待定", 12, Tok.T3, AK.L, 0.0, true)
			return
		var tid: String = app.Series.tid(x, side)
		var done: bool = app.Series.done(x)
		var win: bool = done and str(x["winner"]) == tid
		if tid == app.us:
			(AK.box_of(h).get_theme_stylebox("panel") as StyleBoxFlat).bg_color = AK.a(app.acc, 0.16)
		AK.crest(h, app.tm(tid), 20)
		AK.t(h, app._any_name(tid), 14 if names.size() < 4 else 12, Tok.T1 if win or not done else Tok.T3, AK.L, 0.0, true)
		if done:
			AK.b(h, str(int(x["score"][side])), 14, Tok.T1 if win else Tok.T3)
	func _x(r: int) -> float:
		return (size.x + GAP) / names.size() * r
	func _w() -> float:
		return (size.x + GAP) / names.size() - GAP
	func _y(r: int, k: int) -> float:
		var n: float = 1 << r
		return HEAD + step * ((k + 0.5) * n)
	func _lay() -> void:
		for q in cells:
			var c: Control = q[0]
			if q[2] == -2:
				c.position = Vector2(_x(q[1]), _y(q[1], 0) + H * 0.5 + 6.0)
				c.size = Vector2(_w(), 28)
			elif q[2] < 0:
				c.position = Vector2(_x(q[1]), 0)
				c.size = Vector2(_w(), 22)
			else:
				c.position = Vector2(_x(q[1]), _y(q[1], q[2]) - H * 0.5)
				c.size = Vector2(_w(), H)
		queue_redraw()
	func _draw() -> void:
		var col := AK.a(Tok.T1, 0.26)
		for r in range(1, names.size()):
			for k in first >> r:
				var x1 := _x(r)
				var x0 := _x(r - 1) + _w()
				var xm := (x0 + x1) * 0.5
				for j in 2:
					var y := _y(r - 1, k * 2 + j)
					draw_line(Vector2(x0, y), Vector2(xm + 0.5, y), col, 1.0)
				draw_line(Vector2(xm, _y(r - 1, k * 2)), Vector2(xm, _y(r - 1, k * 2 + 1)), col, 1.0)
				draw_line(Vector2(xm, _y(r, k)), Vector2(x1, _y(r, k)), col, 1.0)

func _any_name(tid: String) -> String:
	return Worlds.name_of(s, tid) if s.has("worlds") else lg._tname(tid)

func _cup_page(b: Node) -> void:
	_h1(b, "联赛杯 · 第 %d 赛季" % int(s["no"]), "两个联赛的 16 支战队，单败淘汰")
	if str(s["phase"]) == "cup":
		_round(b, "cup")
	_h2(b, "table", "对阵表")
	_bracket(b, s["cup"]["rounds"], ["16 强", "8 强", "半决赛", "决赛"])

func _city_page(b: Node) -> void:
	_h1(b, "城市赛", "打进次级联赛的第一步")
	if str(s["phase"]) == "city":
		_round(b, "city")
	_h2(b, "table", "对阵表")
	_bracket(b, s["city"]["rounds"], ["半决赛", "决赛"])
	var rs: Array = s["city"]["rounds"]
	if rs.size() > 1 and (rs[1] as Array).size() > 1:
		_h2(b, "third", "三四名")
		match_line(AK.card(b, 6, 2), rs[1][1], lg._open_series.bind(rs[1][1]) if Series.done(rs[1][1]) else Callable(), 40)

func _worlds_page(b: Node) -> void:
	var W: Dictionary = s["worlds"]
	_h1(b, "世界赛 · 第 %d 赛季" % int(s["no"]), "8 支战队，两组单循环，各组前两名进半决赛")
	if str(s["phase"]) == "worlds":
		_round(b, "worlds")
	_h2(b, "table", "小组赛")
	var two := AK.hb(b, 16)
	for g in 2:
		var v := AK.vb(two, 4)
		AK.b(v, "%s 组" % "AB"[g], 14)
		var t := Tab.new(v, [["", 18, AK.C], ["战队", 0], ["胜负", 48, AK.R]], 34)
		var k := 1
		for r in Worlds.group_table(s, g):
			var id := str(r["id"])
			t.row([[str(k), Tok.T3], func(h: Node) -> void:
				AK.crest(h, tm(id), 22)
				AK.t(h, Worlds.name_of(s, id), 14, null, AK.L, 0.0, true)
				AK.t(h, Worlds.region_of(id), 12, Tok.T3), "%d - %d" % [int(r["w"]), int(r["l"])]], Callable(), id == us, acc, Tok.WIN if k <= 2 else AK.a(Tok.T1, 0.0))
			k += 1
	if (W["rounds"] as Array).size() > 3:
		_h2(b, "po", "淘汰赛")
		_bracket(b, (W["rounds"] as Array).slice(3), ["半决赛", "总决赛"])
	if str(W["champion"]) != "":
		_h2(b, "end", "结果")
		AK.kv(b, "冠军", Worlds.name_of(s, str(W["champion"])), null, 60)
		AK.kv(b, "亚军", Worlds.name_of(s, str(W["runner"])), null, 60)
		if Worlds.human_place(s) != "":
			AK.kv(b, "星火", Worlds.human_place(s), null, 60)

func _hist_page(b: Node) -> void:
	_h1(b, "历届冠军", "从第 1 赛季到上个赛季")
	var t := Tab.new(b, [["赛季", 64], ["职业联赛", 0], ["次级联赛", 0], ["世界赛", 0]], 38)
	for x in s["history"]:
		t.row(["第 %d 季" % int(x["no"]), lg._tname(str(x["champions"]["pro"])), lg._tname(str(x["champions"]["sec"])), str(x["worlds"]["names"].get(str(x["worlds"]["champion"]), "")) if x.has("worlds") else "–"])

func _team_page(b: Node, tid: String) -> void:
	var t := tm(tid)
	var st := standing(tid)
	_h1(b, str(t["name"]), "%s · 第 %d 名" % [World.LEAGUE_NAMES.get(str(t.get("league", "")), ""), int(st.get("rank", 0))] if not st.is_empty() else "")
	_h2(b, "table", "阵容")
	var tb := Tab.new(b, [["选手", 0], ["职业", 60], ["年龄", 48, AK.R], ["能力", 48, AK.R]], 40)
	for pid in t["players"]:
		var p := pl(str(pid))
		tb.row([func(h: Node) -> void:
			AK.face(h, p, 30)
			AK.t(h, str(p["name"]), 14, null, AK.L, 0.0, true), func(h: Node) -> void: AK.role(h, str(p["role"])), str(int(p["age"])), "%.1f" % World.rating(p)], _player.bind(str(pid)))
	_h2(b, "schedule2", "本赛季赛果")
	var list := played(tid, 12)
	if list.is_empty():
		AK.t(b, "还没有打过比赛。", 14, Tok.T3)
		return
	var c := AK.card(b, 6, 2)
	for x in list:
		lg.apps["web"].result_row(c, x, tid)

# ------------------------------------------------------------ the info box on the right
func _box(row: Node) -> void:
	var v := AK.side(row, 252, true, 16)
	var tid := art.substr(2) if art.begins_with("t:") else ""
	var c := AK.card(v, 16, 8)
	if tid != "":
		var t := tm(tid)
		var cc := CenterContainer.new()
		c.add_child(cc)
		AK.crest(cc, t, 72)
		AK.b(c, str(t["name"]), 16, null, AK.C)
		AK.hair(c)
		var g1 := AK.vb(c, 2)
		AK.kv(g1, "联赛", str(World.LEAGUE_NAMES.get(str(t.get("league", "")), "–")))
		AK.kv(g1, "主教练", World.display_name(w, str(t["coach"])) if str(t.get("coach", "")) != "" else "空缺")
		AK.kv(g1, "平均能力", "%.1f" % Stories.team_rating(s, tid))
		var st := standing(tid)
		if not st.is_empty():
			AK.kv(g1, "战绩", "%d 胜 %d 负" % [int(st["w"]), int(st["l"])])
	else:
		var cc := CenterContainer.new()
		c.add_child(cc)
		AK.pic(cc, "res://art/m3/app_league.png", 72, 72, 0, false)
		var info: Array = {
			"pro": ["职业联赛", [["级别", "顶级"], ["战队", "8 支"], ["赛制", "单循环 BO3"], ["季后赛", "前 4 名"], ["冠军奖金", AK.money(int(Finance.SEASON_PRIZE["pro"][0]))], ["单场胜利", "+" + AK.money(int(Finance.SERIES_WIN["pro"]))]]],
			"sec": ["次级联赛", [["级别", "第二级"], ["战队", "8 支"], ["赛制", "单循环 BO3"], ["季后赛", "前 4 名"], ["冠军奖金", AK.money(int(Finance.SEASON_PRIZE["sec"][0]))], ["单场胜利", "+" + AK.money(int(Finance.SERIES_WIN["sec"]))], ["冠军", "升入职业联赛"]]],
			"cup": ["联赛杯", [["战队", "16 支"], ["赛制", "单败淘汰"]]], "worlds": ["世界赛", [["战队", "8 支"], ["赛制", "小组赛 + 淘汰赛"]]],
			"city": ["城市赛", [["战队", "4 支"], ["赛制", "单败淘汰"], ["单场胜利", "+" + AK.money(int(Finance.SERIES_WIN["city"]))]]], "hist": ["历届冠军", []]}[art]
		AK.b(c, str(info[0]), 16, null, AK.C)
		AK.hair(c)
		var g2 := AK.vb(c, 2)
		for x in info[1]:
			AK.kv(g2, str(x[0]), str(x[1]))
	# our own next step
	var nx := my_next()
	AK.gap(v, 6)
	var c2 := AK.card(v, 16, 6)
	AK.t(c2, "我们的下一场", 12, Tok.T3)
	if nx.is_empty():
		AK.t(c2, "这一轮已经打完" if str(s["phase"]) != "done" else "赛季结束", 14, Tok.T2)
	else:
		var opp := other(nx, us)
		var h := AK.hb(c2, 10)
		AK.crest(h, tm(opp), 32)
		var hv := AK.vb(h, 0)
		AK.t(hv, _any_name(opp), 16, null, AK.L, 0.0, true)
		AK.t(hv, "%s · BO%d" % [match_date(), int(nx.get("best_of", 3))], 12, Tok.T3, AK.L, 0.0, true)
	AK.push(v)
	if str(s["phase"]) != "done":
		AK.btn(v, "模拟到赛季结束", lg._sim_to_end, "", 0, 32).size_flags_horizontal = Control.SIZE_EXPAND_FILL
