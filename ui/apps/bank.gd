extends "res://ui/apps/app.gd"
## 财务：对公网银。左边是栏目，正文是账户卡、收支图、账单（按月筛选、按收支筛选）。
const SIZE := Vector2(1080, 652)
const MIN := Vector2(820, 480)
var month := ""                    # "" = all, else the S1W3-like prefix of a four-week block
var way := ""                      # "" | in | out

func _init() -> void:
	acc = Tok.WIN

## another season is on the table: nothing chosen before still holds
func fresh() -> void:
	month = ""
	way = ""

func ground() -> String:
	return "finance"

func _init_page() -> void:
	if not page in ["home", "bill", "loan", "sheet"]:
		page = "home"

func build(into: Control) -> void:
	acc = AK.tint(Color("57c98a"))
	_init_page()
	var row := AK.hb(into, 0)
	AK.tall(row)
	var l := AK.side(row, 196, false, 12)
	var h := AK.hb(l, 10)
	h.custom_minimum_size.y = 48
	AK.gl(h, "bank", 24, acc)
	var hv := AK.vb(h, 0)
	hv.alignment = BoxContainer.ALIGNMENT_CENTER
	AK.b(hv, "江城银行", 16)
	AK.t(hv, "企业网银", 12, Tok.T3)
	AK.gap(l, 6)
	for q in [["home", "账户总览", "home"], ["bill", "交易明细", "receipt"], ["sheet", "每周收支", "chart"], ["loan", "贷款", "card"]]:
		AK.nav(l, str(q[2]), str(q[1]), page == str(q[0]), set_page.bind(str(q[0])), acc)
	var m := AK.scroll(row, "main/" + page, 14, 24, 20)
	match page:
		"bill": _bill(m, 60)
		"sheet": _sheet(m)
		"loan": _loan(m)
		_: _home(m)

func club() -> Dictionary:
	return Finance.club(w)

func _home(m: Node) -> void:
	var c0 := club()
	var sh: Dictionary = Finance.weekly_sheet(s)
	var money: int = Finance.money(w)
	var top := AK.hb(m, 16)
	var card := AK.pane(top, AK.sb(AK.a(acc, 0.20), 14, 20, AK.a(acc, 0.5)), 0.0, 4)
	AK.box_of(card).size_flags_stretch_ratio = 1.3
	var a := AK.hb(card, 8)
	AK.t(a, "%s电子竞技俱乐部" % str(tm(us)["name"]), 14, Tok.T2, AK.L, 0.0, true)
	AK.t(a, "对公账户", 12, Tok.T2)
	AK.gap(card, 8)
	AK.t(card, "可用余额", 12, Tok.T2)
	AK.b(card, AK.money(money), 36, Tok.T1 if money >= 0 else Tok.LOSE)
	if int(c0["crisis"]) > 0:
		AK.t(card, "已透支 %d 周，再过 %d 周发不出工资就破产" % [int(c0["crisis"]), Finance.CRISIS_WEEKS - int(c0["crisis"])], 12, Tok.LOSE, AK.L, 0.0, true)
	var inc := 0
	var out := 0
	for x in sh["income"]: inc += int(x[1])
	for x in sh["costs"]: out += int(x[1])
	var rt := AK.vb(top, 10)
	for q in [["每周收入", inc, Tok.WIN, "plus"], ["每周支出", -out, Tok.T1, "minus"], ["每周结余", int(sh["net"]), Tok.WIN if int(sh["net"]) >= 0 else Tok.LOSE, "line"]]:
		var r := AK.pane(rt, AK.pad(AK.sb(AK.a(Tok.T1, 0.05), 10), 14, 10, 14, 10), 0.0, 10, true)
		AK.tall(AK.box_of(r))
		AK.gl(r, str(q[3]), 16, Tok.T3)
		AK.t(r, str(q[0]), 14, Tok.T2, AK.L, 0.0, true)
		AK.b(r, ("+" if int(q[1]) > 0 else "") + AK.money(int(q[1])), 16, q[2], AK.R)
	AK.sect(m, "近几周的收支", "按周一的日期", acc)
	var weeks := by_week()
	if weeks.is_empty():
		AK.t(m, "还没有账目。", 14, Tok.T3)
	else:
		var ch := Bars.new()
		ch.rows = weeks.slice(maxi(0, weeks.size() - 8))
		ch.acc = acc
		ch.custom_minimum_size.y = 170
		AK.card(m, 14, 0).add_child(ch)
	var h := AK.sect(m, "最近交易", "", acc)
	AK.btn(h, "全部明细", set_page.bind("bill"), "text", 0, 26)
	_rows(m, _ledger().slice(0, 6))

## newest first, each with what was left on the account after it
func _ledger() -> Array:
	var rows: Array = (club()["ledger"] as Array).duplicate()
	rows.reverse()
	var left: int = Finance.money(w)
	var out := []
	for e in rows:
		var o: Dictionary = e.duplicate()
		o["bal"] = left
		left -= int(e["amt"])
		out.append(o)
	return out

func _when(e: Dictionary) -> String:
	return str(e["d"]) if e.has("d") else week_text(str(e["t"]))

## [[label, income, cost]...], old to new: one pair per calendar week, named by its first day
func by_week() -> Array:
	var o := {}
	var ord := []
	for e in club()["ledger"]:
		var k: String = "%s/%d" % [str(e["t"]).left(2), int(e["wk"])] if e.has("wk") else str(e["t"])
		if not o.has(k):
			var nm := week_text(str(e["t"]))
			if e.has("wk"):
				var dt: Dictionary = Calendar.date(s, int(e["wk"]), 0)
				nm = "%d/%d" % [int(dt["m"]), int(dt["d"])]
			o[k] = [nm, 0, 0]
			ord.append(k)
		o[k][1 if int(e["amt"]) >= 0 else 2] += absi(int(e["amt"]))
	return ord.map(func(k): return o[k])

func week_text(t: String) -> String:
	var r := RegEx.create_from_string("S(\\d+)W(\\d+)").search(t)
	return "第 %s 周" % r.get_string(2) if r != null else t

func month_of(e: Dictionary) -> String:
	var r := RegEx.create_from_string("S(\\d+)W(\\d+)").search(str(e["t"]))
	if r == null:
		return "第 %d 赛季 其他" % int(s["no"])
	var m: String = str(e["d"]).split("月")[0] if e.has("d") else str(int(Calendar.date(s, int(r.get_string(2)) - 1, 0)["m"]))
	return "第 %s 赛季 · %s 月" % [r.get_string(1), m]

func _rows(m: Node, rows: Array) -> void:
	if rows.is_empty():
		AK.empty(m, "receipt", "没有符合条件的交易")
		return
	var t := Tab.new(m, [["日期", 72], ["摘要", 0, AK.L, 260], ["收入", 90, AK.R], ["支出", 90, AK.R], ["余额", 96, AK.R]], 36)
	for e in rows:
		var n: int = int(e["amt"])
		t.row([[_when(e), Tok.T3], str(e["text"]), ["+" + AK.money(n), Tok.WIN] if n >= 0 else "", ["", Tok.T1] if n >= 0 else [AK.money(n), Tok.T1], [AK.money(int(e["bal"])), Tok.T2]])

func _bill(m: Node, n: int) -> void:
	AK.b(m, "交易明细", 24)
	var months := {}
	for e in _ledger():
		months[month_of(e)] = true
	if month != "" and not months.has(month):
		month = ""
	var h := AK.hb(m, 10)
	AK.drop(h, [["", "全部月份"]] + months.keys().map(func(k): return [k, k]), month, func(k: String) -> void:
		month = k
		redraw(), 156)
	AK.pills(h, [["", "全部"], ["in", "收入"], ["out", "支出"]], way, func(k: String) -> void:
		way = k
		redraw(), acc, true)
	AK.push(h)
	var rows := _ledger().filter(func(e): return (month == "" or month_of(e) == month) and (way == "" or (way == "in") == (int(e["amt"]) >= 0)))
	var a := 0
	var b := 0
	for e in rows:
		if int(e["amt"]) >= 0:
			a += int(e["amt"])
		else:
			b -= int(e["amt"])
	AK.t(h, "收入", 12, Tok.T3)
	AK.b(h, "+" + AK.money(a), 14, Tok.WIN)
	AK.t(h, "支出", 12, Tok.T3)
	AK.b(h, AK.money(-b), 14)
	h.add_theme_constant_override("separation", 8)
	h.add_child(Control.new())            # 8 px: level with the numbers of the last column
	_rows(m, rows.slice(0, n))

func _sheet(m: Node) -> void:
	var sh: Dictionary = Finance.weekly_sheet(s)
	AK.b(m, "每周收支", 24)
	AK.t(m, "每周结束时自动入账和扣款", 12, Tok.T3)
	var top := 1.0
	for x in sh["income"] + sh["costs"]:
		top = maxf(top, float(x[1]))
	for q in [["income", "收入", acc, 1], ["costs", "支出", Tok.T2, -1]]:
		var sum := 0
		for x in sh[q[0]]:
			sum += int(x[1])
		AK.sect(m, str(q[1]), "合计 %s" % AK.money(sum), acc)
		var c := AK.card(m, 14, 6)
		for x in sh[q[0]]:
			var r := AK.hb(c, 12)
			r.custom_minimum_size.y = 26
			AK.t(r, str(x[0]), 14, null, AK.L, 150)
			AK.meter(r, float(x[1]) / top, q[2], 8)
			AK.b(r, ("+" if int(q[3]) > 0 else "-") + AK.money(int(x[1])), 14, Tok.WIN if int(q[3]) > 0 else Tok.T1, AK.R, 76)
	AK.sect(m, "比赛奖金", "", acc)
	var g := AK.hb(m, 12)
	for q in [["赢一个次级系列赛", Finance.SERIES_WIN["sec"]], ["赢一个职业系列赛", Finance.SERIES_WIN["pro"]], ["升入职业联赛", Finance.PROMOTION_BONUS]]:
		AK.stat(AK.card(g, 14, 0), "+" + AK.money(int(q[1])), str(q[0]), null, 20)

func _loan(m: Node) -> void:
	AK.b(m, "贷款", 24)
	var ls: Array = club()["loans"]
	if ls.is_empty():
		AK.empty(m, "card", "没有未还清的贷款")
		return
	for l in ls:
		var c := AK.card(m, 16, 10)
		AK.t(c, str(l["name"]), 16)
		var h := AK.hb(c, 24)
		AK.stat(h, AK.money(int(l["left"])), "剩余本金")
		AK.stat(h, AK.money(int(l["per"])), "每周还款")
		AK.stat(h, "%d 周" % int(ceil(float(l["left"]) / maxf(1.0, float(l["per"])))), "还清还要")

## income and costs of the last weeks as pairs of bars
class Bars extends Control:
	var rows := []
	var acc := Tok.WIN
	func _draw() -> void:
		var f: Font = Tok.sans if Tok.sans != null else ThemeDB.fallback_font
		var top := 1000.0
		for r in rows:
			top = maxf(top, maxf(float(r[1]), float(r[2])))
		var step: float = [1000.0, 2000.0, 5000.0, 10000.0, 20000.0, 50000.0].filter(func(x): return top / x <= 4.0 or x == 50000.0)[0]
		top = ceilf(top / step) * step
		var x0 := 56.0
		var h := size.y - 46.0
		var y0 := 22.0
		var v := 0.0
		while v <= top + 1.0:
			var y := y0 + h - h * v / top
			draw_line(Vector2(x0, y), Vector2(size.x, y), AK.a(Tok.T1, 0.08), 1.0)
			draw_string(f, Vector2(0, y + 4), AK.money(int(v)), HORIZONTAL_ALIGNMENT_RIGHT, x0 - 10.0, 12, Tok.T3)
			v += step
		var cw: float = (size.x - x0) / maxf(4.0, rows.size())
		for i in rows.size():
			var cx := x0 + cw * (i + 0.5)
			for k in 2:
				var bh: float = h * float(rows[i][1 + k]) / top
				var bx := cx - 17.0 + 18.0 * k
				draw_style_box(AK.sb(acc if k == 0 else AK.a(Tok.T1, 0.62 if AK.day() else 0.40), 3), Rect2(bx, y0 + h - bh, 15, maxf(1.0, bh)))
			draw_string(f, Vector2(cx - cw * 0.5, size.y - 6), str(rows[i][0]), HORIZONTAL_ALIGNMENT_CENTER, cw, 12, Tok.T3)
		var lx := size.x - 104.0
		for q in [["收入", acc], ["支出", AK.a(Tok.T1, 0.62 if AK.day() else 0.40)]]:
			draw_style_box(AK.sb(q[1], 2), Rect2(lx, 2, 10, 10))
			draw_string(f, Vector2(lx + 14, 12), q[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Tok.T3)
			lx += 54.0
