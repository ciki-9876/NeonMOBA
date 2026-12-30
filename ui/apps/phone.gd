extends "res://ui/apps/app.gd"
## 手机里的应用：飞讯、热搜、论坛、相册、笔记、人物、日历。每个应用一条顶栏（标题 / 返回），下面整页滚动。
## app = 正在用的应用（PHONE_TABS 的 id）；sub = 它里面的第二层（某个会话、某条热搜、某张照片……）。
const Widgets = preload("res://ui/desk/widgets.gd")
const Story = preload("res://game/story/story.gd")
const Scenes = preload("res://game/story/scenes.gd")
var app := "inbox"
var sub := ""
var kind := ""

func _init() -> void:
	acc = Tok.CYAN

## another season is on the table: nothing chosen before still holds
func fresh() -> void:
	sub = ""
	kind = ""

func redraw() -> void:
	lg.refresh()

func open(a: String) -> void:
	if app != a:
		sub = ""
	app = a

## the back key: one step up, false = the app is at its first page
func back() -> bool:
	if sub == "":
		return false
	sub = ""
	redraw()
	return true

func _in(x: String) -> void:
	sub = x
	lg._keep.erase("phone/%s/%s/%s" % [app, app, x])
	redraw()

func _top(into: Control, title: String, right := "") -> HBoxContainer:
	var h := AK.strip(into, 50, true, 18, 0.30)
	if sub != "":
		(AK.box_of(h).get_theme_stylebox("panel") as StyleBoxFlat).content_margin_left = 8
	if sub != "":
		AK.ibtn(h, "left", "返回", back, 36)
	AK.b(h, title, 20 if sub == "" else 16, null, AK.L, 0.0, true)
	if right != "":
		AK.t(h, right, 12, Tok.T3)
	return h

func build(into: Control) -> void:
	wide = 368.0
	match app:
		"hot": _hot(into)
		"news": _forum(into)
		"games": _games(into)
		"album": _album(into)
		"notes": _notes(into)
		"people": _people(into)
		"agenda": _agenda(into)
		_: _chat(into)

func _scroll(into: Control, sep := 8, px := 18, py := 12) -> VBoxContainer:
	return AK.scroll(into, app + "/" + sub, sep, px, py)

# ------------------------------------------------------------ home widget
func home(wid: Node) -> void:
	AK.clear(wid)
	var done: bool = str(s["phase"]) == "done"
	var d: int = mini(Calendar.day(s), Calendar.FREE_DAY)
	var dt: Dictionary = Calendar.date(s, Calendar.week_index(s), d)
	var h := AK.hb(wid, 12)
	AK.b(h, str(int(dt["d"])), 36)
	var v := AK.vb(h, 0)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	AK.t(v, "%d 月 · %s" % [int(dt["m"]), "休赛期" if done else Calendar.DAY_NAMES[d]], 14)
	AK.t(v, lg._stage_label(), 12, Tok.T3, AK.L, 0.0, true)
	AK.hair(wid)
	var nx := my_next()
	if nx.is_empty():
		AK.t(wid, "赛季结束了，在电脑上进入休赛期" if done else "这一轮已经打完了", 14, Tok.T2, AK.L, 0.0, true)
		return
	var r := AK.hb(wid, 10)
	var opp := other(nx, us)
	AK.crest(r, tm(us), 32)
	AK.t(r, "对", 12, Tok.T3)
	AK.crest(r, tm(opp), 32)
	var rv := AK.vb(r, 0)
	rv.alignment = BoxContainer.ALIGNMENT_CENTER
	AK.t(rv, lg._tname(opp), 16, null, AK.L, 0.0, true)
	AK.t(rv, "%s · BO%d" % [match_date(), int(nx.get("best_of", 3))], 12, Tok.T3, AK.L, 0.0, true)

## the second widget: what the net talks about right now
func home_hot(wid: Node) -> void:
	AK.clear(wid)
	var h := AK.hb(wid, 8)
	AK.gl(h, "fire", 16, AK.ink(Tok.LOSE, 0.1))
	AK.t(h, "热搜", 14, null, AK.L, 0.0, true)
	AK.t(h, "电竞榜", 12, Tok.T3)
	var i := 1
	for x in Desk.hot(s, 3):
		var r := AK.line(wid, func() -> void:
			lg._open_phone("hot"), 30, false, null, 0, 8)
		AK.b(r, str(i), 14, AK.ink(Tok.LOSE, 0.1), AK.C, 16)
		AK.t(r, str(x["title"]), 14, null, AK.L, 0.0, true)
		AK.t(r, _heat(int(x["heat"])), 12, Tok.T3)
		i += 1
	if i == 1:
		AK.t(wid, "今天很安静，等联赛开打", 14, Tok.T3)

# ------------------------------------------------------------ 飞讯
func _chat(into: Control) -> void:
	var c = lg.apps["chat"]
	if sub == "":
		var cs: Array = c.convs()
		_top(into, "飞讯", "今天还能聊 %d 次" % Desk.talks_left(s))
		var b := _scroll(into, 0, 6, 6)
		var was: String = c.conv
		c.conv = ""
		for x in cs:
			var row := AK.line(b, _in.bind(str(x["id"])), 66, false, null, 12, 12)
			c._face(row, str(x["id"]), 46)
			var v := AK.vb(row, 3)
			v.alignment = BoxContainer.ALIGNMENT_CENTER
			var a := AK.hb(v, 6)
			AK.t(a, str(x["name"]), 16, null, AK.L, 0.0, true)
			AK.t(a, str(x["when"]), 12, Tok.CYAN if int(x["n"]) > 0 else Tok.T3)
			var l := AK.hb(v, 6)
			AK.t(l, str(x["last"]) if str(x["last"]) != "" else "还没有聊过", 12, Tok.T2 if int(x["n"]) > 0 else Tok.T3, AK.L, 0.0, true)
			if int(x["n"]) > 0:
				AK.count(l, int(x["n"]))
		c.conv = was
		return
	_top(into, c.conv_name(sub), "" if pl(sub).is_empty() else "关系 %d" % rel_with(sub))
	var log := _scroll(into, 10)
	AK.scroll_of(log).set_meta("end", true)
	var last := ""
	var ls: Array = c.lines(sub)
	for e in ls:
		if str(e.get("w", "")) != last and str(e.get("w", "")) != "":
			last = str(e["w"])
			AK.t(log, last, 12, Tok.T3, AK.C)
		c.bubble(log, str(e["s"]), str(e["t"]), 224.0)
	var foot := AK.pane(into, AK.pad(AK.sb(AK.a(Tok.BG0, 0.45), 0, 0, AK.a(Tok.T1, 0.07), 0), 12, 10, 12, 10), 0.0, 6)
	for x in c.convs():
		if str(x["id"]) == sub and int(x["n"]) > 0:
			_waiting(log, foot, c, x["items"][0])
			return
	if ls.is_empty():
		AK.empty(log, "chat", "还没有聊过")
	if not pl(sub).is_empty():
		c.openers(foot, sub, true)
	else:
		AK.ghost_input(foot, "这里只发通知" if sub == c.HELPER else "群里现在没有新的话题")

func _waiting(log: Node, foot: Node, c, it: Dictionary) -> void:
	var d: Dictionary = Story.describe(s, it)
	if bool(d.get("scene", false)):
		for b in d["beats"]:
			if str(b["s"]) != "":
				c.bubble(log, str(b["s"]), str(b["t"]), 224.0)
				break
		AK.grow(AK.btn(foot, "看消息并回复", lg._play_scene.bind(it), "go", 0, 38))
		return
	c.bubble(log, c.HELPER, str(d["text"]), 224.0)
	c.answers(foot, it, d)

# ------------------------------------------------------------ 热搜
func _heat(n: int) -> String:
	return "%.1f 万" % (n / 10000.0)

func _hot(into: Control) -> void:
	var list := Desk.hot(s)
	if sub == "":
		_top(into, "热搜", "电竞榜")
		var b := _scroll(into, 0, 8, 8)
		if list.is_empty():
			AK.empty(b, "fire", "今天很安静", "等联赛开打")
			return
		var i := 1
		for x in list:
			var row := AK.line(b, _in.bind(str(i)), 54, false, null, 10, 12)
			AK.b(row, str(i), 16, Tok.LOSE if i <= 3 else Tok.T3, AK.C, 24)
			var v := AK.vb(row, 2)
			v.alignment = BoxContainer.ALIGNMENT_CENTER
			AK.t(v, str(x["title"]), 14, Tok.T1, AK.L, 0.0, true)
			AK.t(v, "%s · %s" % [x["tag"] if str(x["tag"]) != "" else "第 %d 周" % (int(x["week"]) + 1), _heat(int(x["heat"]))], 12, Tok.T3, AK.L, 0.0, true)
			if i <= 3:
				AK.tag(row, "热", Tok.LOSE)
			elif bool(x["new"]):
				AK.tag(row, "新", Tok.CYAN)
			i += 1
		return
	var k := int(sub) - 1
	if k < 0 or k >= list.size():
		sub = ""
		_hot(into)
		return
	var x: Dictionary = list[k]
	_top(into, "话题")
	var b := _scroll(into, 12, 18, 14)
	AK.para(b, str(x["text"]), 16, Tok.T1)
	var h := AK.hb(b, 8)
	AK.tag(h, "第 %d 名" % (k + 1), Tok.LOSE)
	AK.t(h, "热度 %s" % _heat(int(x["heat"])), 12, Tok.T3)
	AK.hair(b)
	AK.t(b, "大家在说", 12, Tok.T3)
	for e in Desk.comments(str(x["text"])):
		_said(b, str(e["name"]), str(e["text"]), int(e["like"]))

## somebody on the net: a letter on a colour, the name, how many liked it, the words
func _avatar(parent: Node, name: String, px := 34) -> void:
	var av := AK.pane(parent, AK.sb(AK.a(Color.from_hsv(float(absi(hash(name)) % 100) / 100.0, 0.5, 0.8), 0.45), px / 2), px, 0)
	var bx := AK.box_of(av)
	bx.custom_minimum_size = Vector2(px, px)
	bx.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	bx.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	av.alignment = BoxContainer.ALIGNMENT_CENTER
	AK.t(av, name.left(1), 14, Tok.T1, AK.C)

func _said(parent: Node, name: String, text: String, like: int, floor_ := "") -> void:
	var c := AK.hb(parent, 10)
	_avatar(c, name)
	var v := AK.vb(c, 2)
	var hh := AK.hb(v, 4)
	AK.t(hh, name + ("  " + floor_ if floor_ != "" else ""), 12, Tok.T3, AK.L, 0.0, true)
	AK.gl(hh, "heart", 12, Tok.T3)
	AK.t(hh, str(like), 12, Tok.T3, AK.R, 26)
	AK.para(v, text, 14, Tok.T1)

# ------------------------------------------------------------ 论坛
func _forum(into: Control) -> void:
	var all := Desk.forum(s)
	if sub == "":
		_top(into, "论坛", "电竞区 · %d 帖" % all.size())
		var b := _scroll(into, 0, 8, 8)
		if all.is_empty():
			AK.empty(b, "chat", "还没有人发帖", "等联赛开打")
			return
		var pm := MarginContainer.new()
		pm.add_theme_constant_override("margin_left", 10)
		pm.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(pm)
		var pills := AK.hb(pm, 0)
		AK.pills(pills, [["", "热帖"], ["us", "聊我们的"], ["match", "赛后"], ["talk", "闲聊"]], kind, func(k: String) -> void:
			kind = k
			redraw(), acc, true)
		AK.gap(b, 8)
		if kind == "":                                   # the report of the league stands on top
			var pn := MarginContainer.new()
			pn.add_theme_constant_override("margin_left", 10)
			pn.add_theme_constant_override("margin_right", 10)
			pn.mouse_filter = Control.MOUSE_FILTER_IGNORE
			b.add_child(pn)
			var x := AK.line(pn, _in.bind("report"), 40, false, null, 10, 8)
			(AK.box_of(x).get_theme_stylebox("panel") as StyleBoxFlat).bg_color = AK.a(acc, 0.10)
			AK.tag(x, "置顶", acc, "", true)
			AK.t(x, "官方赛报 · 第 %d 周" % maxi(1, int(s["week"])), 14, null, AK.L, 0.0, true)
		var list := all.filter(func(p): return kind == "" or (kind == "us" and p["ours"]) or (kind == "match" and str(p["kind"]) in ["upset", "sweep", "comeback", "stage"]) or (kind == "talk" and not str(p["kind"]) in ["upset", "sweep", "comeback", "stage"]))
		if list.is_empty():
			AK.empty(b, "chat", "还没有人聊你们" if kind == "us" else "这里还没有帖子")
		for p in list:
			var row := AK.line(b, _in.bind(str(p["id"])), 70, false, null, 10, 12)
			_avatar(row, str(p["who"]), 38)
			(row.get_child(0) as Control).size_flags_vertical = Control.SIZE_SHRINK_CENTER
			var v := AK.vb(row, 3)
			v.alignment = BoxContainer.ALIGNMENT_CENTER
			AK.t(v, str(p["title"]), 14, Tok.T1, AK.L, 0.0, true)
			var f := AK.hb(v, 4)
			AK.t(f, "%s · %s" % [p["who"], p["when"]], 12, Tok.T3, AK.L, 0.0, true)
			AK.gl(f, "chat", 12, Tok.T3)
			AK.t(f, str(int(p["re"])), 12, Tok.T3, AK.L, 26)
			AK.gl(f, "heart", 12, Tok.T3)
			AK.t(f, str(int(p["like"])), 12, Tok.T3, AK.L, 26)
			AK.hair(b, 0.05)
		return
	if sub == "report":
		_report(into)
		return
	var post: Dictionary = {}
	for p in all:
		if str(p["id"]) == sub:
			post = p
	if post.is_empty():
		sub = ""
		_forum(into)
		return
	_top(into, "帖子", "%d 条回复" % int(post["re"]))
	var b := _scroll(into, 12, 18, 14)
	AK.para(b, str(post["title"]), 16, Tok.T1)
	_said(b, str(post["who"]), str(post["text"]), int(post["like"]), "楼主")
	AK.hair(b)
	AK.t(b, "最热的回复", 12, Tok.T3)
	var i := 2
	for e in Desk.comments(str(post["title"]), 8):
		if e["name"] == post["who"]:
			continue
		_said(b, str(e["name"]), str(e["text"]), int(e["like"]), "%d 楼" % i)
		i += 1 + absi(hash(e["text"])) % 4

## the pinned thread: what the league itself writes about the last week
func _report(into: Control) -> void:
	_top(into, "帖子", "官方")
	var b := _scroll(into, 12, 18, 14)
	AK.para(b, "官方赛报 · 第 %d 周" % maxi(1, int(s["week"])), 16, Tok.T1)
	var h := AK.hb(b, 10)
	_avatar(h, "赛")
	var v := AK.vb(h, 1)
	AK.t(v, "赛事组", 14)
	AK.t(v, "电竞区管理员", 12, Tok.T3)
	AK.hair(b)
	var n := 0
	for i in range((s["news"] as Array).size() - 1, -1, -1):
		var x: Dictionary = s["news"][i]
		if not str(x["kind"]) in ["stage", "award", "intro"]:
			continue
		var r := AK.hb(b, 10)
		var dot := AK.pane(r, AK.sb(acc, 3), 6, 0)
		AK.box_of(dot).custom_minimum_size = Vector2(6, 6)
		AK.box_of(dot).size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		var dm := AK.box_of(dot)
		dm.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		(dm.get_theme_stylebox("panel") as StyleBoxFlat).expand_margin_top = -7
		(dm.get_theme_stylebox("panel") as StyleBoxFlat).expand_margin_bottom = 7
		AK.para(r, str(x["text"]), 14, Tok.T1)
		n += 1
		if n >= 6:
			break

# ------------------------------------------------------------ 赛程
func _games(into: Control) -> void:
	_top(into, "赛程", lg._stage_label())
	var b := _scroll(into, 8, 18, 12)
	var web = lg.apps["web"]
	AK.pills(b, [["", "本轮"], ["done", "赛果"], ["table", "积分榜"]], kind if kind in ["done", "table"] else "", func(k: String) -> void:
		kind = k
		redraw(), acc)
	match kind:
		"table":
			var lx: String = Season.human_league(s) if Season.human_league(s) != "" else "sec"
			AK.t(b, str(World.LEAGUE_NAMES[lx]), 14, Tok.T2)
			var hd := AK.line(b, Callable(), 22, false, null, 8, 8)
			for q in [["", 20, AK.C], ["战队", 0, AK.L], ["近况", 60, AK.C], ["战绩", 40, AK.R]]:
				AK.t(hd, q[0], 12, Tok.T3, q[2], q[1], q[1] == 0)
			var i := 1
			for r in Season.standings(s, lx):
				var id := str(r["id"])
				var row := AK.line(b, Callable(), 38, id == us, acc, 8, 8)
				AK.t(row, str(i), 14, Tok.T2, AK.C, 20)
				AK.crest(row, tm(id), 24)
				AK.t(row, str(tm(id)["name"]), 14, null, AK.L, 0.0, true)
				AK.form(row, r["form"], 3).custom_minimum_size.x = 60
				AK.t(row, "%d - %d" % [int(r["w"]), int(r["l"])], 14, null, AK.R, 40)
				if i == 4:                       # above the line: the playoffs
					var cut := AK.hb(b, 8)
					AK.t(cut, "前 4 名进季后赛", 12, AK.ink(Tok.WIN, 0.1))
					var ln := ColorRect.new()
					ln.color = AK.a(Tok.WIN, 0.5)
					ln.custom_minimum_size.y = 1
					ln.size_flags_vertical = Control.SIZE_SHRINK_CENTER
					AK.grow(ln)
					cut.add_child(ln)
				i += 1
		_:
			var list: Array = played(us, 12) if kind == "done" else Season.current_series(s)
			if list.is_empty():
				AK.empty(b, "cal", "还没有比赛")
			if kind == "done":
				for x in list:
					web.small_match(b, x, Callable(), week_name(x))
			else:
				web.by_league(b, list)

# ------------------------------------------------------------ 相册
func _album(into: Control) -> void:
	var list := Desk.album(s)
	if sub == "":
		_top(into, "相册", "%d 张" % list.size())
		var b := _scroll(into, 10)
		if list.is_empty():
			AK.empty(b, "image", "还没有照片", "经历过的重要时刻会留在这里")
			return
		var by := {}
		for i in list.size():
			var p := str(list[i]["place"])
			if not by.has(p):
				by[p] = []
			by[p].append(i)
		for p in by:
			var h := AK.hb(b, 6)
			AK.t(h, p, 14, null, AK.L, 0.0, true)
			AK.t(h, str((by[p] as Array).size()), 12, Tok.T3)
			var g := GridContainer.new()
			g.columns = 2
			g.add_theme_constant_override("h_separation", 8)
			g.add_theme_constant_override("v_separation", 8)
			b.add_child(g)
			for i in by[p]:
				var c := AK.vb(g, 4)
				c.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
				c.custom_minimum_size.x = 162
				var im := _photo(c, list[i], 90, true)
				im.mouse_filter = Control.MOUSE_FILTER_STOP
				AK.click(im, _in.bind(str(i)))
				AK.t(c, str(list[i]["title"]) if str(list[i]["title"]) != p else _date(str(list[i]["t"])), 12, Tok.T2, AK.L, 0.0, true)
			AK.gap(b, 4)
		return
	var i := clampi(int(sub), 0, maxi(0, list.size() - 1))
	if list.is_empty():
		sub = ""
		_album(into)
		return
	var x: Dictionary = list[i]
	_top(into, "%d / %d" % [i + 1, list.size()])
	var b := AK.vb(into, 12)
	AK.tall(b)
	b.alignment = BoxContainer.ALIGNMENT_CENTER
	var im := _photo(b, x, 207, false)
	for q in [[-1, "left", "上一张", Control.PRESET_CENTER_LEFT, 10], [1, "right", "下一张", Control.PRESET_CENTER_RIGHT, -46]]:
		if list.size() < 2:
			break
		var k := AK.btn(im, "", _in.bind(str(posmod(i + int(q[0]), list.size()))), "", 36, 36, "")
		for st in ["normal", "hover", "pressed"]:
			k.add_theme_stylebox_override(st, AK.sb(Tok.a(AK.DARK, 0.62 if st == "normal" else 0.85), 18))
		k.tooltip_text = q[2]
		k.icon = load(AK.GL % q[1])
		k.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		k.add_theme_constant_override("icon_max_width", 18)
		for c in ["icon_normal_color", "icon_hover_color", "icon_pressed_color"]:
			k.add_theme_color_override(c, AK.WHITE)
		k.set_anchors_preset(q[3])
		k.offset_left = q[4]
		k.offset_right = q[4] + 36
		k.offset_top = -18
		k.offset_bottom = 18
	var m := AK.pane(b, AK.pad(AK.sb(AK.a(Tok.BG0, 0.0)), 18, 0, 18, 0), 0.0, 4)
	AK.b(m, str(x["title"]), 20, null, AK.L, 0.0, true)
	AK.t(m, "%s · %s" % [x["place"], _date(str(x["t"]))] if str(x["place"]) != str(x["title"]) else _date(str(x["t"])), 12, Tok.T3, AK.L, 0.0, true)

## "S1W3" is how the notebook of the game counts
func _date(t: String) -> String:
	var r := RegEx.create_from_string("S(\\d+)W(\\d+)").search(t)
	if r == null:
		return t
	return "第 %s 赛季 · %s" % [r.get_string(1), "城市赛" if r.get_string(2) == "0" else "第 %s 周" % r.get_string(2)]

## pictures taken at the same place show another part of it each
func _photo(parent: Node, x: Dictionary, ph: float, small: bool) -> TextureRect:
	var k: int = absi(hash(x["id"]))
	var near: bool = small and k % 3 != 0
	return AK.banner(parent, "res://art/m3/%s.png" % x["bg"], ph, Vector4(10, 10, 10, 10) if small else Vector4.ZERO, [0.2, 0.75][k % 2] if near else 0.0, 1.45 if near else 1.0, [0.05, 0.5, 0.95][(k / 7) % 3])

# ------------------------------------------------------------ 笔记、人物、日历
func _notes(into: Control) -> void:
	var n = lg.apps["notes"]
	if sub == "":
		var list: Array = n.all_notes()
		_top(into, "笔记", "%d 条" % list.size())
		var b := _scroll(into, 8)
		for k in n.ST:
			var mine := list.filter(func(e): return n.key(e) == k)
			if mine.is_empty():
				continue
			var hh := AK.hb(b, 6)
			hh.custom_minimum_size.y = 26
			AK.tag(hh, n.ST[k], n.st_col(k))
			AK.t(hh, str(mine.size()), 12, Tok.T3)
			for e in mine:
				var c := AK.card(b, 12, 6)
				AK.click(AK.box_of(c), _in.bind(str(e["id"])))
				AK.para(c, str(e["title"]), 14, Tok.T1)
				if not (e["steps"] as Array).is_empty() and k in ["pending", "uncertain", "ready"]:
					n.progress(c, e)
		return
	_top(into, "前世笔记")
	n.acc = Tok.MEMORY
	n._note(_scroll(into, 10, 18, 14), sub)

func _people(into: Control) -> void:
	var n = lg.apps["notes"]
	if sub == "":
		var list: Array = Scenes.shown_people(s)
		_top(into, "人物", "%d 人" % list.size())
		var b := _scroll(into, 0, 6, 6)
		for pid in list:
			var row := AK.line(b, _in.bind(str(pid)), 62, false, null, 12, 12)
			AK.face(row, pl(str(pid)), 44)
			var v := AK.vb(row, 2)
			v.alignment = BoxContainer.ALIGNMENT_CENTER
			AK.t(v, World.display_name(w, str(pid)), 16, null, AK.L, 0.0, true)
			AK.t(v, Scenes.stage_of(s, str(pid)), 12, Tok.T3, AK.L, 0.0, true)
			AK.gl(row, "right", 12, Tok.T3)
		return
	_top(into, World.display_name(w, sub))
	n.acc = Tok.MEMORY
	n._person(_scroll(into, 10, 18, 14), sub, true)

func _agenda(into: Control) -> void:
	_top(into, "日历", lg._stage_label())
	var b := _scroll(into, 8, 18, 12)
	if str(s["phase"]) == "done":
		AK.empty(b, "cal", "赛季结束了")
		return
	var wk: int = Calendar.week_index(s)
	Widgets.month(b, s, wk, mini(Calendar.day(s), Calendar.FREE_DAY), Vector2(44, 36))
	AK.hair(b)
	AK.t(b, "接下来", 12, Tok.T3)
	Widgets.agenda_rows(b, Widgets.agenda(s, 8), 38.0)
	AK.t(b, "安排训练和日程要用电脑", 12, Tok.T3, AK.C)

## a small live picture of an app for 最近任务: the page itself, built once more and scaled down by the shell
func preview(id: String, into: Control) -> void:
	var was := [app, sub, kind]
	if id != app:
		app = id
		sub = ""
		kind = ""
	build(into)
	app = was[0]
	sub = was[1]
	kind = was[2]
