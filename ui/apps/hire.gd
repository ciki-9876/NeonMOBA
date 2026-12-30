extends "res://ui/apps/app.gd"
## 教练招聘：招聘软件。上面是搜索和筛选，左边一列人选，右边是简历和「聘请」。规则在 game/league/coach.gd。
const SIZE := Vector2(1080, 652)
const MIN := Vector2(880, 500)
var q := ""
var want := ""                     # the ability that matters most
var only_ok := false
var sel := ""
var armed := false                 # letting the present coach go asks twice
var _l: VBoxContainer

func _init() -> void:
	acc = AK.tint(Color("4fd0c4"))

## another season is on the table: nothing chosen before still holds
func fresh() -> void:
	sel = ""
	q = ""
	armed = false

func ground() -> String:
	return "hire"

func rows() -> Array:
	var cur := str(Coach.of(w, us).get("id", ""))
	var out := []
	for sid in w["staff"]:
		var av: Dictionary = Market.coach_available(s, str(sid))
		if str(sid) == cur or not bool(av.get("show", false)):
			continue
		if q.strip_edges() != "" and not str(w["staff"][sid]["name"]).to_lower().contains(q.strip_edges().to_lower()):
			continue
		if only_ok and not bool(av["ok"]):
			continue
		out.append({"id": str(sid), "ok": bool(av["ok"]), "why": str(av["why"])})
	out.sort_custom(func(a, b):
		if a["ok"] != b["ok"]:
			return a["ok"]
		if want != "":
			var x: int = int(Coach.block(w["staff"][a["id"]]).get(want, 0))
			var y: int = int(Coach.block(w["staff"][b["id"]]).get(want, 0))
			if x != y:
				return x > y
		return str(a["id"]) < str(b["id"]))
	return out

func build(into: Control) -> void:
	acc = AK.tint(Color("4fd0c4"))
	var top := AK.strip(into, 56, true, 16, 0.5)
	AK.search(top, "搜索教练", q, func(x: String) -> void:
		q = x
		_list(), 220)
	var items := [["", "不限专长"]]
	for k in Coach.ATTRS:
		items.append([k, "%s优先" % Coach.ATTR_NAMES[k]])
	AK.drop(top, items, want, func(k: String) -> void:
		want = k
		redraw(), 124)
	var x := AK.btn(top, "只看请得到的", func() -> void:
		only_ok = not only_ok
		redraw(), "", 0, 32, "check" if only_ok else "filter")
	if only_ok:
		AK.dress(x, "on", acc)
	AK.push(top)
	var cur := Coach.of(w, us)
	AK.t(top, "现任主教练", 12, Tok.T3)
	if cur.is_empty():
		AK.t(top, "空缺", 14, Tok.LOSE)
	else:
		AK.face(top, cur, 30, Tok.T3)
		AK.t(top, str(cur["name"]), 14)
	var row := AK.hb(into, 0)
	AK.tall(row)
	_l = AK.scroll(AK.side(row, 340, false, 0), "list", 8, 12, 12)
	var rs := rows()
	if sel == "" or not w["staff"].has(sel) or not (sel == str(cur.get("id", "")) or rs.any(func(e): return e["id"] == sel)):
		sel = str(rs[0]["id"]) if not rs.is_empty() else str(cur.get("id", ""))
	_list()
	var right := AK.vb(row, 0)
	AK.tall(right)
	var m := AK.scroll(right, "cv/" + sel, 14, 28, 22)
	if lg.market_msg != "":
		var mc := AK.pane(m, AK.sb(AK.a(acc, 0.16), 8, 10), 0.0, 0)
		AK.para(mc, lg.market_msg, 14, Tok.T1)
	if sel == "":
		AK.empty(m, "case", "没有符合条件的教练", "换个筛选条件再看看")
	else:
		_cv(m, sel, right)

func _list() -> void:
	AK.clear(_l)
	var cur := Coach.of(w, us)
	if not cur.is_empty() and q == "":
		_card({"id": str(cur["id"]), "ok": true, "why": "现任"}, true)
	var rs := rows()
	for e in rs:
		_card(e, false)
	if rs.is_empty():
		AK.empty(_l, "case", "没有符合条件的教练")

func _pay(sid: String) -> String:
	return "%s / 周" % AK.money(Coach.pay_of(w["staff"][sid]))

func _card(e: Dictionary, mine: bool) -> void:
	var sid: String = e["id"]
	var st: Dictionary = w["staff"][sid]
	var on: bool = sid == sel
	var c := AK.pane(_l, AK.sb(AK.a(acc, 0.15) if on else AK.a(Tok.T1, 0.045), 10, 12, acc if on else AK.a(Tok.T1, 0.08)), 0.0, 8)
	AK.click(AK.box_of(c), func() -> void:
		sel = sid
		armed = false
		lg.market_msg = ""
		redraw())
	var h := AK.hb(c, 10)
	AK.face(h, st, 44, Tok.T3)
	var v := AK.vb(h, 2)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	var a := AK.hb(v, 6)
	AK.t(a, str(st["name"]), 16, null, AK.L, 0.0, true)
	AK.b(a, _pay(sid), 14, AK.ink(acc, 0.2))
	AK.t(v, "现任主教练" if mine else ("可以聘请" if e["ok"] else str(e["why"])), 12, Tok.T1 if mine else (Tok.WIN if e["ok"] else Tok.T3), AK.L, 0.0, true)
	var t := AK.hb(c, 6)
	for sk in Coach.block(st).get("skills", []):
		AK.tag(t, str(Coach.SKILLS[sk]["name"]), acc)
	for k in Coach.ATTRS:
		if int(Coach.block(st).get(k, 0)) >= 12:
			AK.tag(t, "%s强" % Coach.ATTR_NAMES[k], Tok.T2)

## what an ability is worth on our team, as numbers one can compare
func _does(k: String, v: int) -> String:
	match k:
		"t": return "全员比赛能力 %+.1f，禁选%s" % [Coach.MATCH_PER_T * (v - 10), "更稳" if v >= 10 else "容易失误"]
		"r": return "训练成长 %+d%%" % int(round((0.7 + 0.03 * v - 1.0) * 100.0))
	return "比赛心态 %+.1f，队员心情 %+d" % [Coach.MIND_PER_M * (v - 10), int(round(Coach.SAT_PER_M * (v - 10)))]

func _cv(m: Node, sid: String, right: Node) -> void:
	var st: Dictionary = w["staff"][sid]
	var bl: Dictionary = Coach.block(st)
	var cur := Coach.of(w, us)
	var mine: bool = str(cur.get("id", "")) == sid
	var h := AK.hb(m, 18)
	AK.face(h, st, 88, Tok.T3)
	var v := AK.vb(h, 6)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	var a := AK.hb(v, 12)
	AK.b(a, str(st["name"]), 24)
	AK.t(a, "%d 岁" % int(st["age"]), 14, Tok.T3)
	if str(st.get("tagline", "")) != "":
		AK.para(v, str(st["tagline"]), 14)
	AK.hair(m)
	var k3 := AK.hb(m, 12)
	var tn := str(st.get("team", ""))
	for q2 in [[_pay(sid), "期望周薪"], [str(tm(tn).get("name", "")) if tn != "" else "待业", "目前"], [AK.money(Coach.fire_cost(s)) if not cur.is_empty() else "0", "解约现任要赔"]]:
		AK.stat(AK.card(k3, 14, 0), q2[0], q2[1], null, 20)
	AK.sect(m, "执教能力", "满分 20，联赛平均是 10", acc)
	for k in Coach.ATTRS:
		var r := AK.hb(m, 12)
		AK.t(r, str(Coach.ATTR_NAMES[k]), 14, null, AK.L, 44)
		AK.meter(r, float(bl.get(k, 0)) / 20.0, acc, 8, 160)
		AK.b(r, str(int(bl.get(k, 0))), 14, null, AK.R, 24)
		AK.t(r, _does(str(k), int(bl.get(k, 0))), 14, Tok.T2, AK.L, 0.0, true)
	var sk: Array = bl.get("skills", [])
	if not sk.is_empty():
		AK.sect(m, "擅长", "", acc)
		for x in sk:
			var r := AK.hb(m, 12)
			AK.tag(r, str(Coach.SKILLS[x]["name"]), acc)
			AK.para(r, str(Coach.SKILLS[x]["desc"]), 14)
	var f := AK.hb(AK.foot(right, 28), 12)
	if mine:
		AK.t(f, "现任主教练 · 解约要赔 %s" % AK.money(Coach.fire_cost(s)), 12, Tok.T3, AK.L, 0.0, true)
		AK.btn(f, "再点一次确认解约" if armed else "解约", func() -> void:
			if not armed:
				armed = true
				redraw()
				return
			armed = false
			lg.coach_fire_armed = true
			lg._coach_fire(), "bad", 160, 40)
		return
	var av: Dictionary = Market.coach_available(s, sid)
	AK.t(f, str(av["why"]) if not bool(av["ok"]) else ("签约后立刻上任" if cur.is_empty() else "换帅：先赔现任 %s" % AK.money(Coach.fire_cost(s))), 12, Tok.T3, AK.L, 0.0, true)
	var b := AK.btn(f, "聘请" if cur.is_empty() else "换帅", lg._market_do.bind("coach", sid), "go", 160, 40)
	b.disabled = not bool(av["ok"])
