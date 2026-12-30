extends "res://ui/apps/app.gd"
## 转会：转会行情站。上面分栏和搜索，一行筛选，正文是行情表；点一行在右边看详情和报价。规则在 game/league/market.gd。
## market_view（pages.gd）沿用老名字：pick 推荐 | free 自由身 | clubs 其他俱乐部 | mine 我们的队员 | rumour 传闻（转会周）
const SIZE := Vector2(1080, 652)
const MIN := Vector2(1000, 540)
var q := ""
var fr := ""                       # role
var fa := ""                       # age: "" | u20 | u24 | o25
var fw := ""                       # "" | yes = would come | pay = we can pay the fee
var fl := ""                       # league (clubs)
var sort := "value"                # value | rating | age | fee
var sel := ""
var armed := ""
var _t: VBoxContainer

func _init() -> void:
	acc = AK.tint(Color("b79bff"))

## another season is on the table: nothing chosen before still holds
func fresh() -> void:
	sel = ""
	q = ""
	armed = ""

func ground() -> String:
	return "market"

func rows() -> Array:
	match str(lg.pg.market_view):
		"pick":
			var best: Array = Market.recommend(s, 6)
			var have := {}
			for x in best:
				have[str(x["pid"])] = true
			var free: Array = Market.free_agents(s, 200)
			free.sort_custom(func(a, b): return int(a["value"]) > int(b["value"]) if (float(a["will"]) >= Market.ACCEPT) == (float(b["will"]) >= Market.ACCEPT) else float(a["will"]) >= Market.ACCEPT)
			for x in free:                                # a short list is filled up with free players, those who would come first
				if best.size() >= 8:
					break
				if not have.has(str(x["pid"])):
					x["more"] = true
					best.append(x)
			return best
		"free": return Market.free_agents(s, 200)
		"mine":
			var out := []
			for pid in my_ids():
				var p := pl(str(pid))
				out.append({"pid": str(pid), "tid": us, "value": Market.value(p), "fee": 0, "label": "", "will": 100.0, "pay": str(p["contract"]["pay"])})
			return out
		"rumour":
			var out := []
			for x in Season.window_plan(s):
				if str(x["kind"]) == "coach":
					continue
				var p := pl(str(x["id"]))
				var tid := str(p.get("team", ""))
				var wl := Market.willingness(s, str(x["id"]), us)
				out.append({"pid": str(x["id"]), "tid": tid, "value": Market.value(p), "fee": Market.signing_fee(p) if tid == "" else Market.asking_price(w, str(x["id"])), "will": wl, "label": Market.will_label(wl), "pay": Market.demand(p), "to": str(x["to"])})
			return out
	return Market.targets(s, fl)

func shown() -> Array:
	var money: int = Finance.money(w)
	var out := rows().filter(func(x):
		var p := pl(str(x["pid"]))
		var age: int = int(p["age"])
		if q.strip_edges() != "" and not (str(p["name"]).to_lower().contains(q.strip_edges().to_lower()) or str(tm(str(x.get("tid", ""))).get("name", "")).to_lower().contains(q.strip_edges().to_lower())):
			return false
		if fr != "" and str(p["role"]) != fr:
			return false
		if (fa == "u20" and age > 20) or (fa == "u24" and (age < 21 or age > 24)) or (fa == "o25" and age < 25):
			return false
		return not ((fw == "yes" and float(x["will"]) < Market.ACCEPT) or (fw == "pay" and int(x["fee"]) > money)))
	if str(lg.pg.market_view) != "pick" or sort != "value":
		out.sort_custom(func(a, b):
			if a.has("more") != b.has("more"):
				return b.has("more")
			match sort:
				"rating": return World.rating(pl(str(a["pid"]))) > World.rating(pl(str(b["pid"])))
				"age": return int(pl(str(a["pid"]))["age"]) < int(pl(str(b["pid"]))["age"])
				"fee": return int(a["fee"]) < int(b["fee"])
			return int(a["value"]) > int(b["value"]))
	return out

func _view(v: String) -> void:
	lg.pg.market_view = v
	sel = ""
	armed = ""
	lg.market_msg = ""
	lg._keep.erase("pc/market/table")
	redraw()

func build(into: Control) -> void:
	acc = AK.tint(Color("b79bff"))
	if lg.pg.market_view == "coach" or (lg.pg.market_view == "rumour" and not s.has("window")):
		lg.pg.market_view = "pick"
	var top := AK.strip(into, 52, true, 16, 0.55)
	var tabs := [["pick", "推荐"], ["free", "自由身"], ["clubs", "其他俱乐部"], ["mine", "我们的队员"]]
	if s.has("window"):
		tabs.push_front(["rumour", "业内传闻"])
	AK.tabs(top, tabs, str(lg.pg.market_view), _view, acc, 52)
	AK.push(top)
	AK.search(top, "搜索选手、战队", q, func(x: String) -> void:
		q = x
		_table(), 220)
	var bar := AK.strip(into, 48, true, 16, 0.18)
	bar.add_theme_constant_override("separation", 8)
	AK.gl(bar, "filter", 16, Tok.T3)
	AK.drop(bar, [["", "全部职业"], ["tank", Pages.role_name("tank")], ["carry", Pages.role_name("carry")], ["support", Pages.role_name("support")]], fr, func(k: String) -> void:
		fr = k
		redraw(), 104, 30)
	AK.drop(bar, [["", "全部年龄"], ["u20", "20 岁以下"], ["u24", "21–24 岁"], ["o25", "25 岁以上"]], fa, func(k: String) -> void:
		fa = k
		redraw(), 112, 30)
	if str(lg.pg.market_view) == "clubs":
		AK.drop(bar, [["", "两个联赛"], ["pro", "职业联赛"], ["sec", "次级联赛"]], fl, func(k: String) -> void:
			fl = k
			redraw(), 108, 30)
	if str(lg.pg.market_view) != "mine":
		AK.drop(bar, [["", "不限意愿"], ["yes", "愿意来的"], ["pay", "签得起的"]], fw, func(k: String) -> void:
			fw = k
			redraw(), 108, 30)
	AK.drop(bar, [["value", "按估值"], ["rating", "按能力"], ["age", "按年龄"], ["fee", "按费用"]], sort, func(k: String) -> void:
		sort = k
		redraw(), 96, 30)
	AK.push(bar)
	var open: bool = Market.window_open(s)
	AK.tag(bar, "窗口开放" if open else "窗口关闭", Tok.WIN if open else Tok.LOSE, Market.window_text(s))
	AK.t(bar, "资金 %s" % AK.money(Finance.money(w)), 14, Tok.T2)
	var row := AK.hb(into, 0)
	AK.tall(row)
	_t = AK.scroll(row, "table", 6, 16, 10)
	var list := shown()
	if sel == "" or not list.any(func(x): return str(x["pid"]) == sel):
		sel = str(list[0]["pid"]) if not list.is_empty() else ""
	_table()
	_detail(row, list)

func _table() -> void:
	AK.clear(_t)
	var v := str(lg.pg.market_view)
	var list := shown()
	if list.is_empty():
		AK.empty(_t, "swap", "没有符合条件的选手", "换个筛选条件再看看" if v != "pick" else "推荐的是请得起、又有一技之长的人")
		return
	var cols := [["选手", 0], ["职业", 56], ["年龄", 40, AK.R], ["能力", 44, AK.R]]
	if v == "rumour":
		cols.append(["正在接触", 96])
	elif v == "clubs" or v == "pick":
		cols.append(["俱乐部", 96])
	else:
		cols.append(["合同", 96])
	cols.append(["估值", 60, AK.R])
	if v == "mine":
		cols.append(["周薪", 64, AK.R])
		cols.append(["心情", 56, AK.R])
	else:
		cols.append([{"free": "签约费", "clubs": "转会费"}.get(v, "费用"), 64, AK.R])
		cols.append(["意愿", 56, AK.R])
	var t := Tab.new(_t, cols, 44)
	var more := false
	for x in list.slice(0, 40):
		if x.has("more") and not more:
			more = true
			AK.gap(_t, 6)
			AK.sect(_t, "再看看自由身", "不用付转会费", acc)
			t = Tab.new(_t, cols, 44)
		var p := pl(str(x["pid"]))
		var tid := str(x.get("tid", ""))
		var third = "" 
		if v == "rumour":
			third = [str(tm(str(x["to"])).get("name", "")), Tok.T2]
		elif v == "clubs" or v == "pick":
			third = func(h: Node) -> void:
				if tid == "":
					AK.t(h, "自由身", 14, Tok.T3)
				else:
					AK.crest(h, tm(tid), 22)
					AK.t(h, str(tm(tid)["name"]), 14, Tok.T2, AK.L, 0.0, true)
		elif v == "mine":
			third = [str(int(p["contract"]["years"])) + " 年", Tok.T2]
		else:
			third = ["自由身", Tok.T3]
		var cells := [func(h: Node) -> void:
			AK.face(h, p, 34)
			AK.t(h, str(p["name"]), 14, null, AK.L, 0.0, true), func(h: Node) -> void: AK.role(h, str(p["role"])), [str(int(p["age"])), Tok.T2], "%.1f" % World.rating(p), third, [AK.money(int(x["value"])), Tok.T2 if str(x["pid"]) == sel else Tok.T3]]
		if v == "mine":
			cells.append(AK.money(int(Finance.PAY[str(x["pay"])])))
			var sat: float = float(p.get("sat", 70.0))
			cells.append(["满意" if sat >= 65.0 else ("一般" if sat >= 40.0 else "不满"), Tok.WIN if sat >= 65.0 else (Tok.T1 if sat >= 40.0 else Tok.LOSE)])
		else:
			cells.append(func(h: Node) -> void: AK.b(h, AK.money(int(x["fee"])), 14, Tok.T1 if int(x["fee"]) <= Finance.money(w) else Tok.LOSE))
			cells.append([str(x["label"]), will_col(str(x["label"]))])
		t.row(cells, _pick.bind(str(x["pid"])), str(x["pid"]) == sel, acc)
	if list.size() > 40:
		AK.t(_t, "只显示前 40 人，用上面的筛选缩小范围", 12, Tok.T3, AK.C)

func will_col(l: String) -> Color:
	return {"很想来": Tok.WIN, "考虑": Tok.T1}.get(l, Tok.LOSE)

func _pick(pid: String) -> void:
	sel = pid
	armed = ""
	lg.market_msg = ""
	redraw()

func _detail(row: Node, list: Array) -> void:
	var side := AK.side(row, 292, true, 0)
	var v := AK.scroll(side, "detail/" + sel, 8, 16, 12)
	if lg.market_msg != "":
		var mc := AK.pane(v, AK.sb(AK.a(acc, 0.18), 8, 10), 0.0, 0)
		AK.para(mc, lg.market_msg, 14, Tok.T1)
	if sel == "":
		AK.empty(v, "user", "选一名选手看详情")
		return
	var x: Dictionary = {}
	for q2 in list:
		if str(q2["pid"]) == sel:
			x = q2
	var p := pl(sel)
	var h := AK.hb(v, 12)
	AK.face(h, p, 64)
	var hv := AK.vb(h, 4)
	hv.alignment = BoxContainer.ALIGNMENT_CENTER
	AK.b(hv, str(p["name"]), 20, null, AK.L, 0.0, true)
	var hh := AK.hb(hv, 6)
	AK.role(hh, str(p["role"]))
	AK.t(hh, "%d 岁" % int(p["age"]), 12, Tok.T3)
	if x.has("why"):
		AK.para(v, str(x["why"]), 12, Tok.T2)
	elif str(p.get("tagline", "")) != "":
		AK.para(v, str(p["tagline"]), 12, Tok.T2)
	var g := GridContainer.new()
	g.columns = 2
	g.add_theme_constant_override("h_separation", 18)
	g.add_theme_constant_override("v_separation", 4)
	v.add_child(g)
	for k in Profiles.ATTRS:
		var a := AK.hb(g, 6)
		AK.grow(a)
		AK.t(a, str(Profiles.ATTR_NAMES[k]), 12, Tok.T3, AK.L, 28)
		AK.meter(a, float(p["attrs"][k]) / 20.0, acc, 5)
		AK.t(a, str(int(p["attrs"][k])), 14, null, AK.R, 18)
	var hr := AK.hb(v, 6)
	for hid in Pages.top_heroes(p, 4):
		var im := AK.hero(hr, Art.hero_path(str(hid)), 34)
		im.mouse_filter = Control.MOUSE_FILTER_PASS
		im.tooltip_text = "%s · %s" % [HeroesDB.HEROES[hid]["name"], Profiles.stage(p, hid)[1]]
	AK.hair(v)
	v = AK.vb(v, 2)
	var mine: bool = str(lg.pg.market_view) == "mine"
	var tid := str(p.get("team", ""))
	AK.kv(v, "所在", str(tm(tid)["name"]) if tid != "" else "自由身")
	if tid != "":
		AK.kv(v, "合同剩余", "%d 年" % int(p["contract"]["years"]))
	AK.kv(v, "估值", AK.money(Market.value(p)), Tok.T2)
	if not mine:
		AK.kv(v, "转会费" if tid != "" else "签约费", AK.money(int(x["fee"])))
	if mine:
		AK.kv(v, "周薪", AK.money(int(Finance.PAY[str(p["contract"]["pay"])])))
	else:
		AK.kv(v, "期望周薪", AK.money(int(Finance.PAY[str(x["pay"])])))
		AK.kv(v, "意愿", str(x["label"]), will_col(str(x["label"])))
		if x.has("to"):
			AK.kv(v, "正在接触", str(tm(str(x["to"])).get("name", "")))
	v = AK.foot(side)
	if mine:
		_mine_actions(v, p)
		return
	var open: bool = Market.window_open(s)
	var fee: int = int(x["fee"])
	var ok: bool = open and Finance.money(w) >= fee
	var why := "" 
	if not open:
		why = Market.window_text(s)
	elif not ok:
		why = "资金不够，还差 %s" % AK.money(fee - Finance.money(w))
	else:
		why = "合同 2 年。阵容已满时，会替下影响最小的一位"
	AK.para(v, why, 12, Tok.T3)
	var b := AK.btn(v, "%s %s" % ["报价" if tid != "" else "签下", AK.money(fee)], lg._market_do.bind("offer", sel), "go", 0, 40)
	AK.grow(b)
	b.disabled = not ok

func _mine_actions(v: Node, p: Dictionary) -> void:
	if sel == "hero_pc":
		AK.t(v, "队长，不能离队", 12, Tok.T3, AK.C)
		return
	var b: Dictionary = Market.buyer(s, sel)
	AK.t(v, "买家 %s" % str(tm(str(b["tid"]))["name"]) if not b.is_empty() else "现在没有战队报价", 12, Tok.T3)
	var sb := AK.btn(v, "出售 %s" % AK.money(int(b["fee"])) if not b.is_empty() else "出售", _twice.bind("sell"), "bad" if armed == "sell" else "", 0, 36)
	sb.disabled = b.is_empty() or not Market.window_open(s)
	if armed == "sell":
		sb.text = "再点一次确认出售"
	AK.grow(sb)
	var rb := AK.btn(v, "解约，赔 %s" % AK.money(Market.release_cost(p)) if armed != "release" else "再点一次确认解约", _twice.bind("release"), "bad" if armed == "release" else "line", 0, 36)
	AK.grow(rb)

func _twice(what: String) -> void:
	if armed != what:
		armed = what
		redraw()
		return
	armed = ""
	lg._market_do(what, sel)
