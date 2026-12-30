extends "res://ui/apps/app.gd"
## 战队：战队主页。横幅 + 分页：概览（阵容、赛果、地图、教练）、阵容（3D 舞台，ui/fine/team.gd）、基地、对手。点选手进他的资料页。
const Maps = preload("res://game/maps.gd")
const People = preload("res://game/league/people.gd")
const SIZE := Vector2(1080, 652)
const MIN := Vector2(900, 560)
const TABS := [["home", "概览"], ["teams", "阵容"], ["base", "基地"], ["rivals", "对手"]]

func _init() -> void:
	acc = AK.tint(Tok.SUPPORT)

## another season is on the table: nothing chosen before still holds
func fresh() -> void:
	page = "home"

func ground() -> String:
	return {"base": "base", "rivals": "rivals"}.get(page, "teams")

func build(into: Control) -> void:
	acc = AK.tint(Tok.SUPPORT)
	var t := tm(us)
	var st := standing(us)
	var top := AK.strip(into, 64, false, 20, 0.45)
	AK.crest(top, t, 40)
	var v := AK.vb(top, 0)
	v.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	AK.b(v, str(t["name"]), 20)
	AK.t(v, str(World.LEAGUE_NAMES.get(str(t.get("league", "")), "城市赛")), 12, Tok.T3)
	var gp := Control.new()
	gp.custom_minimum_size.x = 12
	top.add_child(gp)
	AK.tabs(top, TABS, page if not page.begins_with("p:") else "home", set_page, acc, 64)
	AK.push(top)
	for q in [] if page == "rivals" else ([["第 %d" % int(st["rank"]), "联赛名次"], ["%d - %d" % [int(st["w"]), int(st["l"])], "战绩"]] if not st.is_empty() else []) + [["%.1f" % Stories.team_rating(s, us), "实力"]]:
		var sv := AK.stat(top, q[0], q[1], null, 20, false)
		sv.alignment = BoxContainer.ALIGNMENT_CENTER
		for l in sv.get_children():
			(l as Label).horizontal_alignment = AK.R
		sv.custom_minimum_size.x = 58
	match page:
		"teams": _stage(into)
		"base": _base(AK.scroll(into, "base", 14, 24, 20))
		"rivals": _rivals(into)
		_:
			if page.begins_with("p:"):
				_player(into, page.substr(2))
			else:
				_home(AK.scroll(into, "home", 14, 24, 18))

func _stage(into: Control) -> void:
	var host := PanelContainer.new()
	host.set_meta("bare", true)
	host.add_theme_stylebox_override("panel", AK.sb(Tok.BG0))
	host.clip_contents = true
	AK.tall(host)
	into.add_child(host)
	var m := AK.vb(host, 0)
	if lg.pg.fine_team == null:
		lg.pg.fine_team = preload("res://ui/fine/team.gd").new()
		lg.pg.fine_team.pg = lg.pg
	lg.pg.fine_team.host = host
	lg.pg.fine_team.build(m)

func _link(v: String) -> void:
	if v.begins_with("t:") and v != "t:" + us:
		lg.apps["web"]._to(v, false)
		lg._open_app("web")
	else:
		set_page("home")

func _player(into: Control, pid: String) -> void:
	var m := AK.scroll(into, "player", 12, 24, 16)
	var h := AK.hb(m, 8)
	AK.btn(h, "返回", set_page.bind("home"), "text", 0, 28, "left")
	AK.push(h)
	AK.btn(h, "训练和符文", func() -> void:
		lg.pg.sel = pid
		set_page("teams"), "", 0, 30)
	lg.apps["web"].lend_player(m, pid, _link, acc)
	var p := pl(pid)
	if my_ids().has(pid):
		AK.sect(m, "合同与状态", "", acc)
		var g := GridContainer.new()
		g.columns = 5
		g.add_theme_constant_override("h_separation", 12)
		var c := AK.card(m, 16, 0)
		c.add_child(g)
		var ct: Dictionary = p["contract"]
		for q in [["%d 年" % int(ct["years"]), "合同剩余"], [AK.money(int(Finance.PAY[str(ct["pay"])])), "周薪"], [AK.money(Market.value(p)), "估值"], [str(int(p.get("fatigue", 0.0))), "疲劳"], [str(int(p.get("sat", 70.0))), "心情"]]:
			AK.stat(g, q[0], q[1], null, 20)

func _home(m: Node) -> void:
	AK.sect(m, "阵容", "点选手看资料", acc)
	lg.apps["web"].roster(m, us, func(pid: String) -> void: set_page("p:" + pid))
	var two := AK.hb(m, 16)
	var a := AK.vb(two, 8)
	a.size_flags_stretch_ratio = 1.25
	AK.sect(a, "最近赛果", "", acc)
	var c := AK.card(a, 6, 2)
	var list := played(us, 6)
	if list.is_empty():
		AK.t(c, "还没有打过比赛。", 14, Tok.T3).custom_minimum_size.y = 36
	for x in list:
		lg.apps["web"].result_row(c, x, us)
	var nx := my_next()
	if not nx.is_empty():
		AK.sect(a, "下一场", match_date(), acc)
		var c2 := AK.card(a, 6, 2)
		match_line(c2, nx, Callable(), 40)
	var b := AK.vb(two, 8)
	AK.sect(b, "主教练", "", acc)
	var cc := AK.card(b, 12, 8)
	var co := Coach.of(w, us)
	if co.is_empty():
		AK.t(cc, "空缺", 16)
		AK.t(cc, "没有主教练：比赛能力 -0.4，训练 ×0.85", 12, Tok.T3, AK.L, 0.0, true)
		AK.btn(cc, "去教练招聘看看", lg._open_app.bind("hire"), "go", 0, 34).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	else:
		var h := AK.hb(cc, 12)
		AK.face(h, co, 52, Tok.T3)
		var v := AK.vb(h, 4)
		v.alignment = BoxContainer.ALIGNMENT_CENTER
		AK.t(v, str(co["name"]), 16)
		var hh := AK.hb(v, 6)
		for sk in Coach.block(co).get("skills", []):
			AK.tag(hh, str(Coach.SKILLS[sk]["name"]), acc, str(Coach.SKILLS[sk]["desc"]))
		var k3 := AK.hb(cc, 8)
		for k in Coach.ATTRS:
			AK.stat(k3, str(int(Coach.block(co).get(k, 10))), str(Coach.ATTR_NAMES[k]), null, 20)
	AK.sect(b, "地图胜率", "", acc)
	var mc := AK.card(b, 12, 6)
	var by := maps_of(us)
	if by.is_empty():
		AK.t(mc, "还没有数据。", 14, Tok.T3)
	for mid in by:
		var n: int = int(by[mid][0]) + int(by[mid][1])
		var h := AK.hb(mc, 10)
		h.custom_minimum_size.y = 24
		AK.t(h, lg._map_name(str(mid)), 14, null, AK.L, 84, false)
		AK.meter(h, float(by[mid][0]) / n, acc, 6)
		AK.t(h, "%d 胜 %d 负" % [int(by[mid][0]), int(by[mid][1])], 12, Tok.T2, AK.R, 68)

func maps_of(tid: String) -> Dictionary:
	var by := {}
	for x in played(tid):
		for i in (x["maps"] as Array).size():
			var r: Dictionary = x["maps"][i]
			var mid := str(r.get("map", ""))
			if mid == "":
				continue
			if not by.has(mid):
				by[mid] = [0, 0]
			by[mid][0 if str(Series.tid(x, int(r["winner"]))) == tid else 1] += 1
	return by

# ------------------------------------------------------------ the base
func _base(m: Node) -> void:
	var money: int = Finance.money(w)
	var h := AK.hb(m, 24)
	AK.stat(h, AK.money(money), "俱乐部资金", null, 24, false)
	AK.stat(h, ("+" if int(Finance.weekly_sheet(s)["net"]) > 0 else "") + AK.money(int(Finance.weekly_sheet(s)["net"])), "每周净收入", Tok.WIN if int(Finance.weekly_sheet(s)["net"]) >= 0 else Tok.LOSE, 24, false)
	AK.push(h)
	AK.t(h, "升级后，网咖里会看得到变化", 12, Tok.T3)
	var g := GridContainer.new()
	g.columns = 4 if wide >= 940.0 else 2
	g.add_theme_constant_override("h_separation", 12)
	g.add_theme_constant_override("v_separation", 12)
	m.add_child(g)
	for r in Growth.BASE_ORDER:
		var lv: int = Growth.level(w, r)
		var c := AK.pane(g, AK.sb(AK.a(Tok.T1, 0.05), 12, 16, AK.a(acc, 0.45) if lv > 0 else AK.a(Tok.T1, 0.09)), 0.0, 10)
		var ic := AK.pic(c, Pages.BASE_ICON % r, 150, 146, 0, false)
		ic.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		ic.modulate = Color.WHITE if lv > 0 else Color(0.62, 0.62, 0.68, 0.9)      # not built yet: greyed, not faded
		var h1 := AK.hb(c, 8)
		AK.b(h1, str(Growth.BASE[r]["name"]), 16, null, AK.L, 0.0, true)
		AK.t(h1, "%d / %d 级" % [lv, Growth.BASE_MAX], 12, Tok.T2)
		var bars := AK.hb(c, 4)
		for i in Growth.BASE_MAX:
			AK.meter(bars, 1.0 if i < lv else 0.0, acc, 6)
		var d := AK.para(c, str(Growth.BASE[r]["desc"]), 14)
		d.custom_minimum_size.y = 52
		AK.kv(c, "每周维护费", AK.money(lv * Growth.BASE_UPKEEP) if lv > 0 else "建成后 %d" % Growth.BASE_UPKEEP, Tok.T2)
		var cost: int = Growth.next_cost(w, r)
		if cost < 0:
			AK.t(c, "已经满级", 14, Tok.T3, AK.C).custom_minimum_size.y = 36
		else:
			var ok: bool = money >= cost
			var b := AK.btn(c, "%s %s" % ["建造" if lv == 0 else "升级", AK.money(cost)], lg.pg._upgrade.bind(r), "", 0, 36)
			AK.grow(b)
			b.disabled = not ok
			b.tooltip_text = "" if ok else "还差 %s" % AK.money(cost - money)

# ------------------------------------------------------------ the others
func _rivals(into: Control) -> void:
	var ids: Array = all_teams().filter(func(x): return x != us)
	var nx := my_next()
	if lg.pg.rival == "" or not ids.has(lg.pg.rival):
		lg.pg.rival = other(nx, us) if not nx.is_empty() and ids.has(other(nx, us)) else str(ids[0])
	var row := AK.hb(into, 0)
	AK.tall(row)
	var l := AK.scroll(AK.side(row, 232, false, 0), "list", 0, 10, 10)
	if not nx.is_empty() and ids.has(other(nx, us)):          # whom we meet next stands on top, wherever he is in the table
		AK.t(l, "下一个对手", 12, Tok.T3).custom_minimum_size.y = 26
		_rival_row(l, other(nx, us))
	for lx in Season.LEAGUES:
		AK.t(l, str(World.LEAGUE_NAMES[lx]), 12, Tok.T3).custom_minimum_size.y = 26
		for tid in ids:
			if str(tm(tid).get("league", "")) != lx:
				continue
			if nx.is_empty() or other(nx, us) != tid:
				_rival_row(l, tid)
	var m := AK.scroll(row, "rival/" + str(lg.pg.rival), 12, 20, 16)
	var id: String = str(lg.pg.rival)
	var t := tm(id)
	var st := standing(id)
	var h := AK.hb(m, 14)
	AK.crest(h, t, 52)
	var v := AK.vb(h, 2)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	AK.b(v, str(t["name"]), 24)
	AK.t(v, "主教练 %s" % World.display_name(w, str(t["coach"])) if str(t.get("coach", "")) != "" else "没有主教练", 12, Tok.T3)
	for q in ([["第 %d" % int(st["rank"]), "名次"], ["%d - %d" % [int(st["w"]), int(st["l"])], "战绩"]] if not st.is_empty() else []) + [["%.1f" % Stories.team_rating(s, id), "实力"]]:
		var sv := AK.stat(h, q[0], q[1], null, 20, false)
		sv.alignment = BoxContainer.ALIGNMENT_CENTER
		sv.custom_minimum_size.x = 58
		for lb in sv.get_children():
			(lb as Label).horizontal_alignment = AK.R
	AK.sect(m, "选手", "最强的两项能力用绿色标出", acc)
	for pid in t["players"]:
		var p := pl(str(pid))
		var c := AK.pane(m, AK.sb(AK.a(Tok.T1, 0.045), 10, 10, AK.a(Tok.T1, 0.09)), 0.0, 12, true)
		AK.click(AK.box_of(c), func() -> void:
			lg.apps["web"].show_player(str(pid))
			lg._open_app("web"))
		AK.face(c, p, 52)
		var v1 := AK.vb(c, 4)
		v1.alignment = BoxContainer.ALIGNMENT_CENTER
		var h1 := AK.hb(v1, 8)
		AK.t(h1, str(p["name"]), 16)
		AK.role(h1, str(p["role"]))
		if str(p.get("tagline", "")) != "":
			AK.t(v1, str(p["tagline"]), 12, Tok.T3, AK.L, 0.0, true)
		var ks: Array = Pages.keys_of(p).slice(0, 2)
		var six := AK.hb(c, 2)
		for k in (Profiles.ATTRS if wide >= 1000.0 else ks):
			var top: bool = ks.has(k)
			var sv := AK.stat(six, str(int(p["attrs"][k])), str(Profiles.ATTR_NAMES[k]), AK.ink(acc, 0.1) if top else Tok.T2, 16, false)
			sv.alignment = BoxContainer.ALIGNMENT_CENTER
			sv.custom_minimum_size.x = 46
			for lb in sv.get_children():
				(lb as Label).horizontal_alignment = AK.C
		var h9 := AK.vb(c, 0)
		h9.size_flags_horizontal = Control.SIZE_SHRINK_END
		h9.alignment = BoxContainer.ALIGNMENT_CENTER
		var h3 := AK.hb(h9, 4)
		for hid in Pages.top_heroes(p, 3):
			var im := AK.hero(h3, Art.hero_path(str(hid)), 34)
			im.mouse_filter = Control.MOUSE_FILTER_PASS
			im.tooltip_text = "%s · %s" % [HeroesDB.HEROES[hid]["name"], Profiles.stage(p, hid)[1]]
		AK.t(h9, "常用英雄", 12, Tok.T3, AK.C)
		var rt := AK.stat(c, "%.1f" % World.rating(p), "能力", null, 20, false)
		rt.alignment = BoxContainer.ALIGNMENT_CENTER
		rt.custom_minimum_size.x = 48
		for lb in rt.get_children():
			(lb as Label).horizontal_alignment = AK.R

func _rival_row(l: Node, tid: String) -> void:
	var x := AK.line(l, _pick.bind(tid), 38, tid == lg.pg.rival, acc, 8, 10)
	AK.crest(x, tm(tid), 24)
	AK.t(x, str(tm(tid)["name"]), 14, null, AK.L, 0.0, true)
	AK.t(x, "%.1f" % Stories.team_rating(s, tid), 12, Tok.T2)

func _pick(tid: String) -> void:
	lg.pg.rival = tid
	redraw()
