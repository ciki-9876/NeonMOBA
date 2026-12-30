extends "res://ui/apps/app.gd"
## 记事本：左边是页面树和搜索，右边是一页文档。前世笔记是一个数据库：看板或清单，按状态筛选；人物是一叠卡片，点开是一页。
const Story = preload("res://game/story/story.gd")
const Scenes = preload("res://game/story/scenes.gd")
const SIZE := Vector2(1080, 652)
const ST := {"pending": "还没发生", "uncertain": "说不准", "ready": "条件已齐", "changed": "已改写", "fulfilled": "已应验"}
var q := ""
var filt := ""
var mode := "board"                # board | list
var open := ""                     # the note or the person on its own page
var _r: Control

func _init() -> void:
	acc = AK.tint(Tok.MEMORY)

## another season is on the table: nothing chosen before still holds
func fresh() -> void:
	open = ""
	q = ""

func ground() -> String:
	return "people" if page == "people" else "notes"

func go(p: String) -> void:
	page = p
	open = ""

func st_col(k: String) -> Color:
	return {"pending": Tok.T2, "uncertain": Tok.CYAN, "ready": Tok.WIN, "changed": Tok.PINK, "fulfilled": Tok.T3}.get(k, Tok.T3)

## the word on the tag of one note: everything prepared but not yet come about is a state of its own
func st_name(n: Dictionary) -> String:
	return str(ST[key(n)])

## the one state a note is in, for the board, the list, the filter and the phone
func key(n: Dictionary) -> String:
	return "ready" if _ready_now(n) else str(n["status"])

func st_of(n: Dictionary) -> Color:
	return Tok.WIN if _ready_now(n) else st_col(str(n["status"]))

func _ready_now(n: Dictionary) -> bool:
	return str(n["status"]) in ["pending", "uncertain"] and not (n["steps"] as Array).is_empty() and float(n["p"]) >= 0.999

## every remembered thing: the ones with a plan first
func all_notes() -> Array:
	var out := []
	var seen := {}
	for n in Goals.note_goals(s):
		seen[n["id"]] = true
		out.append(n)
	for n in Story.notes(s):
		if not seen.has(n["id"]):
			out.append({"id": str(n["id"]), "title": str(n["text"]), "note": str(n["text"]), "status": str(n["status"]), "steps": [], "p": 0.0, "how": "", "pay": "", "by": 0, "won": false, "now": false, "vague": not bool(n["clear"])})
	return out

func build(into: Control) -> void:
	acc = AK.tint(Tok.MEMORY)
	var row := AK.hb(into, 0)
	AK.tall(row)
	var l := AK.side(row, 236, false, 0)
	var top := AK.strip(l, 52, true, 12, 0.0)
	AK.search(top, "搜索", q, func(x: String) -> void:
		q = x
		_right())
	var b := AK.scroll(l, "tree", 2, 8, 8)
	AK.nav(b, "bookmark", "前世笔记", page == "notes" and open == "", _go_to.bind("notes", ""), acc)
	for n in all_notes():
		if bool(n["now"]):
			_leaf(b, str(n["title"]), page == "notes" and open == str(n["id"]), _go_to.bind("notes", str(n["id"])))
	var rest: int = all_notes().filter(func(n): return not bool(n["now"])).size()
	if rest > 0:
		var x := AK.line(b, func() -> void:
			mode = "list"
			filt = ""
			_go_to("notes", ""), 28, false, null, 42, 8)
		AK.t(x, "查看全部 %d 条" % all_notes().size(), 12, AK.ink(acc, 0.1), AK.L, 0.0, true)
	AK.gap(b, 6)
	AK.nav(b, "users", "人物", page == "people" and open == "", _go_to.bind("people", ""), acc)
	for pid in Scenes.shown_people(s):
		_leaf(b, World.display_name(w, str(pid)), page == "people" and open == str(pid), _go_to.bind("people", str(pid)))
	_r = AK.vb(row, 0)
	AK.tall(_r)
	_right()

func _leaf(b: Node, text: String, on: bool, cb: Callable) -> void:
	var x := AK.line(b, cb, 28, on, acc, 24, 8)
	AK.gl(x, "right", 10, Tok.T3)
	AK.t(x, text, 14, Tok.T1 if on else Tok.T2, AK.L, 0.0, true)

func _go_to(p: String, o: String) -> void:
	page = p
	open = o
	q = ""
	redraw()

func _right() -> void:
	AK.clear(_r)
	var crumb := AK.strip(_r, 40, false, 20, 0.0)
	AK.t(crumb, "前世笔记" if page == "notes" else "人物", 12, Tok.T3)
	if open != "" and q == "":
		AK.gl(crumb, "right", 10, Tok.T3)
		AK.t(crumb, World.display_name(w, open) if page == "people" else _title(open), 12, Tok.T2, AK.L, 0.0, true)
	var m := AK.scroll(_r, "main/%s/%s" % [page, open], 12, 40, 8)
	if q.strip_edges() != "":
		_found(m)
	elif page == "people":
		if open == "":
			_people(m)
		else:
			_person(m, open)
	elif open == "":
		_notes(m)
	else:
		_note(m, open)

func _title(id: String) -> String:
	for n in all_notes():
		if str(n["id"]) == id:
			return str(n["title"])
	return ""

func _h1(m: Node, glyph: String, text: String, sub := "") -> void:
	var tile := AK.pane(m, AK.sb(AK.a(acc, 0.18), 10), 44, 0)       # the icon of the page, flush with its title
	AK.box_of(tile).custom_minimum_size.y = 44
	AK.box_of(tile).size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	tile.alignment = BoxContainer.ALIGNMENT_CENTER
	AK.gl(tile, glyph, 24, AK.ink(acc, 0.1))
	AK.para(m, text, 24, Tok.T1).add_theme_font_override("font", Tok.pixel) if Tok.pixel != null else AK.para(m, text, 24, Tok.T1)
	if sub != "":
		AK.para(m, sub, 14, Tok.T2)

func _notes(m: Node) -> void:
	_h1(m, "bookmark", "前世笔记", "你记得的原本的历史。每改写一条，换一枚符文，也换一种人生。")
	var h := AK.hb(m, 8)
	for x in [["board", "看板", "board"], ["list", "清单", "list"]]:
		var b := AK.btn(h, str(x[1]), func() -> void:
			mode = str(x[0])
			redraw(), "text", 0, 30, str(x[2]))
		if mode == str(x[0]):
			AK.dress(b, "on", acc)
	AK.push(h)
	AK.t(h, "状态", 12, Tok.T3)
	AK.drop(h, [["", "全部"]] + ST.keys().map(func(k): return [k, ST[k]]), filt, func(k: String) -> void:
		filt = k
		redraw(), 112, 30)
	AK.hair(m)
	var list := all_notes().filter(func(n): return filt == "" or key(n) == filt)
	if list.is_empty():
		AK.empty(m, "bookmark", "没有这种状态的笔记")
		return
	if mode == "list":
		var t := Tab.new(m, [["内容", 0, AK.L, 420], ["状态", 84], ["期限", 84], ["进度", 120, AK.R]], 38)
		for n in list:
			t.row([str(n["title"]), func(c: Node) -> void: AK.tag(c, st_name(n), st_of(n)), ["第 %d 季" % int(n["by"]) if int(n["by"]) > 0 else "–", Tok.T3],
				func(c: Node) -> void:
				if (n["steps"] as Array).is_empty():
					AK.t(c, "–", 14, Tok.T3)
				else:
					AK.meter(c, float(n["p"]), Tok.WIN if _ready_now(n) else acc, 6, 72)
					AK.t(c, "%d%%" % int(float(n["p"]) * 100.0), 12, Tok.T2, AK.R, 32)], _go_to.bind("notes", str(n["id"])))
		return
	var row := AK.hb(m, 12)
	for k in ST:
		if filt != "" and filt != k:
			continue
		var c := AK.vb(row, 8)
		var mine := list.filter(func(n): return key(n) == k)
		var hh := AK.hb(c, 6)
		AK.tag(hh, ST[k], st_col(k))
		AK.t(hh, str(mine.size()), 12, Tok.T3)
		if mine.is_empty():
			AK.t(AK.card(c, 12, 0), {"changed": "还没有", "fulfilled": "还没有"}.get(k, "现在没有"), 12, Tok.T3, AK.L, 0.0, true)
		for n in mine:
			var cd := AK.card(c, 12, 6)
			AK.click(AK.box_of(cd), _go_to.bind("notes", str(n["id"])))
			AK.para(cd, str(n["title"]), 14, Tok.T1 if k in ["pending", "uncertain", "ready"] else Tok.T2)
			if not (n["steps"] as Array).is_empty() and k in ["pending", "uncertain", "ready"]:
				progress(cd, n)

## when it has to be done, how far it is
func progress(cd: Node, n: Dictionary) -> void:
	var h := AK.hb(cd, 6)
	AK.t(h, "等它发生" if _ready_now(n) else "第 %d 季结束前" % int(n["by"]), 12, AK.ink(Tok.WIN, 0.1) if _ready_now(n) else Tok.T3, AK.L, 0.0, true)
	AK.t(h, "%d%%" % int(float(n["p"]) * 100.0), 12, Tok.T2)
	AK.meter(cd, float(n["p"]), Tok.WIN if _ready_now(n) else Tok.MEMORY, 5)

func _note(m: Node, id: String) -> void:
	var n: Dictionary = {}
	for x in all_notes():
		if str(x["id"]) == id:
			n = x
	if n.is_empty():
		open = ""
		_notes(m)
		return
	_h1(m, "bookmark", str(n["title"]))
	for q2 in [["状态", st_name(n), st_of(n)]] + ([["期限", "第 %d 季结束前" % int(n["by"]), Tok.T1], ["回报", "%s，外加一枚符文" % n["pay"], Tok.T1]] if str(n["pay"]) != "" else []):
		var h := AK.hb(m, 12)
		AK.t(h, str(q2[0]), 14, Tok.T3, AK.L, 72)
		if str(q2[0]) == "状态":
			AK.tag(h, str(q2[1]), q2[2])
		else:
			AK.para(h, str(q2[1]), 14, q2[2])
	AK.hair(m)
	AK.sect(m, "前世发生的事", "", acc)
	var qt := AK.pane(m, _quote(), 0.0, 0)
	AK.para(qt, ("记不太清：" if bool(n.get("vague", false)) else "") + str(n["note"]), 14, Tok.T1)
	if str(n["how"]) != "":
		var got: int = (n["steps"] as Array).filter(func(x): return bool(x[1])).size()
		AK.sect(m, "怎么改写", "完成 %d / %d" % [got, (n["steps"] as Array).size()] if not (n["steps"] as Array).is_empty() else "", acc)
		AK.para(m, str(n["how"]), 14)
		for x in n["steps"]:
			var h := AK.hb(m, 10)
			h.custom_minimum_size.y = 26
			var ok: bool = bool(x[1])
			var box := AK.pane(h, AK.sb(acc if ok else AK.a(acc, 0.0), 4, 0, acc if ok else Tok.T3, 1), 18, 0)
			AK.box_of(box).custom_minimum_size = Vector2(18, 18)
			AK.box_of(box).size_flags_vertical = Control.SIZE_SHRINK_CENTER
			AK.box_of(box).size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
			if ok:
				AK.gl(box, "check", 14, Tok.BG0)
			AK.t(h, str(x[0]), 14, Tok.T3 if ok else Tok.T1, AK.L, 0.0, true)

func _quote() -> StyleBoxFlat:
	var x := AK.pad(AK.sb(AK.a(Tok.T1, 0.04), 4), 16, 12, 16, 12)
	x.border_width_left = 3
	x.border_color = acc
	x.corner_radius_top_left = 0            # the strip stays straight
	x.corner_radius_bottom_left = 0
	return x

func _people(m: Node) -> void:
	_h1(m, "users", "人物", "这一世认识的人，和他们记得的事。")
	AK.hair(m)
	var g := GridContainer.new()
	g.columns = 3 if wide >= 900.0 else 2
	g.add_theme_constant_override("h_separation", 12)
	g.add_theme_constant_override("v_separation", 12)
	m.add_child(g)
	for pid in Scenes.shown_people(s):
		var c := AK.pane(g, AK.sb(AK.a(Tok.T1, 0.045), 10, 12, AK.a(Tok.T1, 0.09)), 0.0, 12, true)
		AK.click(AK.box_of(c), _go_to.bind("people", str(pid)))
		AK.face(c, pl(str(pid)), 52)
		var v := AK.vb(c, 4)
		v.alignment = BoxContainer.ALIGNMENT_CENTER
		AK.t(v, World.display_name(w, str(pid)), 16, null, AK.L, 0.0, true)
		AK.t(v, Scenes.stage_of(s, str(pid)), 12, Tok.T3, AK.L, 0.0, true)

func _person(m: Node, pid: String, narrow := false) -> void:
	var p := pl(pid)
	var h := AK.hb(m, 20)
	AK.face(h, p, 84 if narrow else 104).size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	var v := AK.vb(h, 2)
	AK.b(v, World.display_name(w, pid), 24)
	var player: bool = w["players"].has(pid)
	var rows := [["身份", Pages.role_name(str(p["role"])) if player else ("教练" if p.has("coach") else "朋友")], ["年龄", "%d 岁" % int(p["age"])],
		["战队", str(tm(str(p["team"])).get("name", "")) if str(p.get("team", "")) != "" else "没有战队"]]
	for q2 in rows:
		var r := AK.hb(v, 12)
		r.custom_minimum_size.y = 24
		AK.t(r, q2[0], 14, Tok.T3, AK.L, 40)
		AK.t(r, q2[1], 14, null, AK.L, 0.0, true)
	if pid != "hero_pc":
		var r := AK.hb(v, 12)
		r.custom_minimum_size.y = 24
		AK.t(r, "关系", 14, Tok.T3, AK.L, 40)
		AK.meter(r, rel_with(pid) / 100.0, Tok.PINK, 6, 60 if narrow else 120)
		AK.t(r, "%d / 100" % rel_with(pid), 14)
	if str(p.get("tagline", "")) != "":
		AK.para(m, str(p["tagline"]), 14, Tok.T3)
	AK.hair(m)
	AK.sect(m, "现在", "", acc)
	AK.t(m, Scenes.stage_of(s, pid), 14)
	var log := []
	for e in Scenes.st(s)["stage_log"]:
		if str(e["p"]) == pid:
			log.append(e)
	if not log.is_empty():
		AK.sect(m, "一路走来", "", acc)
		for e in log:
			var r := AK.hb(m, 12)
			r.custom_minimum_size.y = 24
			AK.t(r, str(e["t"]), 12, Tok.T3, AK.L, 88)
			AK.t(r, str(e["stage"]), 14, null, AK.L, 0.0, true)
	var ks := Scenes.memories(s, pid, false)
	AK.sect(m, "记得的事", "", acc)
	if ks.is_empty():
		AK.t(m, "还没有。", 14, Tok.T3)
	for k in ks:
		var qt := AK.pane(m, _quote(), 0.0, 0)
		AK.para(qt, str(Scenes.DB.CALLBACKS.get(k, k)), 14, Tok.T1)
	if pid != "hero_pc":
		AK.gap(m, 4)
		AK.btn(m, "发消息", func() -> void:
			lg.apps["chat"].conv = pid
			lg.apps["chat"].mode = "chat"
			lg._open_app("chat"), "", 0, 32, "chat").size_flags_horizontal = Control.SIZE_SHRINK_BEGIN

func _found(m: Node) -> void:
	var x := q.strip_edges().to_lower()
	AK.b(m, "搜索「%s」" % q.strip_edges().left(12), 20)
	var n := 0
	for e in all_notes():
		if str(e["title"]).to_lower().contains(x) or str(e["note"]).to_lower().contains(x):
			n += 1
			var r := AK.line(m, _go_to.bind("notes", str(e["id"])), 44, false, null, 10, 12)
			AK.gl(r, "bookmark", 16, acc)
			AK.t(r, str(e["title"]), 14, null, AK.L, 0.0, true)
			AK.tag(r, st_name(e), st_of(e))
	for pid in Scenes.shown_people(s):
		if World.display_name(w, str(pid)).to_lower().contains(x):
			n += 1
			var r := AK.line(m, _go_to.bind("people", str(pid)), 44, false, null, 10, 12)
			AK.face(r, pl(str(pid)), 28)
			AK.t(r, World.display_name(w, str(pid)), 14, null, AK.L, 0.0, true)
	if n == 0:
		AK.empty(m, "search", "没有找到", "换个词试试")
