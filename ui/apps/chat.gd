extends "res://ui/apps/app.gd"
## 飞讯：左边一条窄栏（头像、消息、通讯录），中间会话列表和搜索，右边聊天。
## 会话来自：待处理的剧情和消息（红点）、战队群、俱乐部助手（日程和账目的流水）、每个人的聊天记录。
## 主动聊天的规则在 game/league/desk.gd：每天两次，从三句话里挑一句。
const Story = preload("res://game/story/story.gd")
const Scenes = preload("res://game/story/scenes.gd")
const SIZE := Vector2(1080, 652)
const HELPER := "helper"
var conv := ""
var mode := "chat"                 # chat | book
var q := ""
var _list: VBoxContainer

func _init() -> void:
	acc = Tok.CYAN

## another season is on the table: nothing chosen before still holds
func fresh() -> void:
	conv = ""
	q = ""
	mode = "chat"

func ground() -> String:
	return "chat"

## [{"id", "name", "sub", "last", "when", "n": waiting, "items": [pending]}], the ones that wait first
func convs() -> Array:
	var by := {}
	var order := []
	var add := func(k: String) -> Dictionary:
		if not by.has(k):
			by[k] = {"id": k, "name": conv_name(k), "last": "", "when": "", "n": 0, "items": []}
			order.append(k)
		return by[k]
	for it in Story.pending(s):
		var d: Dictionary = Story.describe(s, it)
		var k: String = Desk.conv_of(d.get("cast", [])) if bool(d.get("scene", false)) else HELPER
		var c: Dictionary = add.call(k)
		c["n"] += 1
		c["items"].append(it)
		c["last"] = _first_line(d)
		c["when"] = "现在"
	add.call("group")
	add.call(HELPER)
	for pid in my_ids():
		if str(pid) != "hero_pc":
			add.call(str(pid))
	var co := Coach.of(w, us)
	if not co.is_empty():
		add.call(str(co["id"]))
	for k in Desk.of(s)["chat"]:
		add.call(str(k))
	for k in order:
		var c: Dictionary = by[k]
		if c["last"] == "":
			var h: Array = lines(k)
			if not h.is_empty():
				c["last"] = str(h[-1]["t"])
				c["when"] = str(h[-1].get("w", "")).split(" ")[0]
	return order.map(func(k): return by[k])

func _first_line(d: Dictionary) -> String:
	if bool(d.get("scene", false)):
		for b in d["beats"]:
			if str(b["s"]) != "":
				return str(b["t"])
		return str(d["title"])
	return str(d["text"]).split("\n")[0]

func conv_name(k: String) -> String:
	if k == "group":
		return "%s战队群" % str(tm(us).get("name", ""))
	if k == HELPER:
		return "俱乐部助手"
	return World.display_name(w, k)

## what a conversation holds: [{"s", "t", "w"}]
func lines(k: String) -> Array:
	var out: Array = Desk.chat(s, k).duplicate()
	if k == HELPER:
		for e in Calendar.ensure(s)["log"]:
			out.append({"s": HELPER, "t": str(e["text"]), "w": "本周"})
		if out.is_empty():
			out.append({"s": HELPER, "t": "每天的训练、账目和收获，我都会记在这里。", "w": ""})
	return out

func go(_p: String) -> void:
	mode = "chat"
	for c in convs():
		if int(c["n"]) > 0:
			conv = str(c["id"])
			return

func open_with(pid: String) -> void:
	mode = "chat"
	conv = pid
	redraw()

func build(into: Control) -> void:
	var row := AK.hb(into, 0)
	AK.tall(row)
	# the narrow rail
	var rail := AK.pane(row, AK.sb(AK.a(Tok.BG0, 0.80), 0, 10), 60, 8)
	AK.face(rail, pl("hero_pc"), 40, Tok.T3)
	AK.gap(rail, 8)
	AK.ibtn(rail, "chat", "消息", func() -> void:
		mode = "chat"
		redraw(), 40, mode == "chat", acc)
	AK.ibtn(rail, "users", "通讯录", func() -> void:
		mode = "book"
		redraw(), 40, mode == "book", acc)
	# the list
	var mid := AK.side(row, 260, false, 0)
	var sr := AK.strip(mid, 56, true, 12, 0.0)
	AK.search(sr, "搜索", q, func(x: String) -> void:
		q = x
		_fill_list())
	_list = AK.scroll(mid, "list", 0, 6, 6)
	var cs := convs()
	if conv == "" or (mode == "chat" and not cs.any(func(c): return c["id"] == conv) and pl(conv).is_empty()):
		conv = str(cs[0]["id"])
	_fill_list()
	# the talk
	var pane := AK.pane(row, AK.sb(AK.a(Tok.BG0, 0.18)), 0.0, 0)
	if mode == "book":
		_card(pane)
	else:
		_talk(pane)

func _fill_list() -> void:
	AK.clear(_list)
	if q.strip_edges() != "":
		_found()
	elif mode == "book":
		_book()
	else:
		for c in convs():
			_conv_row(_list, c)

func _conv_row(parent: Node, c: Dictionary) -> void:
	var k := str(c["id"])
	var row := AK.line(parent, _pick.bind(k), 64, k == conv, null, 10, 10)
	_face(row, k, 42)
	var v := AK.vb(row, 2)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	var a := AK.hb(v, 6)
	AK.t(a, str(c["name"]), 14, Tok.T1, AK.L, 0.0, true)
	AK.t(a, str(c["when"]), 12, Tok.CYAN if int(c["n"]) > 0 else Tok.T3)
	var b := AK.hb(v, 6)
	AK.t(b, str(c["last"]) if str(c["last"]) != "" else "还没有聊过", 12, Tok.T2 if int(c["n"]) > 0 else Tok.T3, AK.L, 0.0, true)
	if int(c["n"]) > 0:
		AK.count(b, int(c["n"]))

func _face(parent: Node, k: String, px: int) -> void:
	if k == "group":
		var g := AK.crest(parent, tm(us), px)
		g.custom_minimum_size = Vector2(px, px)
	elif k == HELPER:
		var p := AK.pane(parent, AK.sb(AK.a(acc, 0.24), int(px * 0.22)), px, 0)
		AK.box_of(p).custom_minimum_size = Vector2(px, px)
		AK.box_of(p).size_flags_vertical = Control.SIZE_SHRINK_CENTER
		AK.box_of(p).size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		p.alignment = BoxContainer.ALIGNMENT_CENTER
		AK.gl(p, "bell", int(px * 0.5), acc)
	else:
		AK.face(parent, pl(k), px)

func _pick(k: String) -> void:
	conv = k
	redraw()

func people() -> Array:
	var mates := my_ids().filter(func(x): return str(x) != "hero_pc")
	var staff := []
	var co := Coach.of(w, us)
	if not co.is_empty():
		staff.append(str(co["id"]))
	var rest := []
	for pid in Scenes.shown_people(s):
		if str(pid) != "hero_pc" and not mates.has(pid) and not staff.has(str(pid)) and not pl(str(pid)).is_empty() and not bool(pl(str(pid)).get("retired", false)):
			rest.append(str(pid))
	return [["队友", mates], ["教练", staff], ["其他认识的人", rest]]

func _book() -> void:
	for g in people():
		if (g[1] as Array).is_empty():
			continue
		var h := AK.t(_list, str(g[0]), 12, Tok.T3)
		h.custom_minimum_size.y = 26
		for pid in g[1]:
			var row := AK.line(_list, _pick.bind(str(pid)), 48, str(pid) == conv, null, 10, 10)
			AK.face(row, pl(str(pid)), 34)
			AK.t(row, World.display_name(w, str(pid)), 14, null, AK.L, 0.0, true)

## one line per person or group: the name if it matches, else the newest line that does, and how many there are
func _found() -> void:
	var x := q.strip_edges().to_lower()
	var who := []
	for g in people():
		for pid in g[1]:
			if World.display_name(w, str(pid)).to_lower().contains(x):
				who.append(str(pid))
	if not who.is_empty():
		AK.t(_list, "联系人", 12, Tok.T3).custom_minimum_size.y = 26
		for pid in who:
			var row := AK.line(_list, _hit.bind(pid), 48, false, null, 10, 10)
			AK.face(row, pl(pid), 34)
			AK.mid(AK.hit(row, World.display_name(w, pid), x, 14, null, acc))
	var logs := []
	for c in convs():
		var hs: Array = lines(str(c["id"])).filter(func(e): return str(e["t"]).to_lower().contains(x))
		if not hs.is_empty():
			logs.append([c, hs])
	if not logs.is_empty():
		AK.gap(_list, 6)
		AK.t(_list, "聊天记录", 12, Tok.T3).custom_minimum_size.y = 26
		for e in logs:
			var id := str(e[0]["id"])
			var row := AK.line(_list, _hit.bind(id), 54, false, null, 10, 10)
			_face(row, id, 34)
			var v := AK.vb(row, 0)
			v.alignment = BoxContainer.ALIGNMENT_CENTER
			AK.t(v, str(e[0]["name"]), 14, null, AK.L, 0.0, true)
			if (e[1] as Array).size() > 1:
				AK.t(v, "%d 条相关记录" % (e[1] as Array).size(), 12, Tok.T3, AK.L, 0.0, true)
			else:
				AK.hit(v, str(e[1][0]["t"]), x, 12, Tok.T3, acc)
	if who.is_empty() and logs.is_empty():
		AK.empty(_list, "search", "没有找到「%s」" % q.strip_edges().left(8), "试试名字，或聊过的话里的词")

func _hit(k: String) -> void:
	q = ""
	mode = "chat"
	_pick(k)

# ------------------------------------------------------------ the right side
func _head(pane: Node, k: String) -> void:
	var h := AK.strip(pane, 56, true, 18, 0.0)
	AK.t(h, conv_name(k), 16)
	var p := pl(k)
	if k == "group":
		AK.t(h, group_note(), 12, Tok.T3)
	elif not p.is_empty():
		if w["players"].has(k):
			AK.role(h, str(p["role"]))
		else:
			AK.tag(h, "教练" if p.has("coach") else "朋友", Tok.WARN)
		AK.push(h)
		AK.gl(h, "heart", 14, Tok.PINK)
		AK.t(h, "关系 %d" % rel_with(k), 12, Tok.T2)

func group_note() -> String:
	return "%d 人" % (my_ids().size() + (0 if Coach.of(w, us).is_empty() else 1))

func _talk(pane: Node) -> void:
	_head(pane, conv)
	var log := AK.scroll(pane, "talk/" + conv, 10, 18, 14)
	AK.scroll_of(log).set_meta("end", true)
	var last := ""
	var ls := lines(conv)
	for e in ls:
		if str(e.get("w", "")) != last and str(e.get("w", "")) != "":
			last = str(e["w"])
			AK.t(log, last, 12, Tok.T3, AK.C)
		bubble(log, str(e["s"]), str(e["t"]))
	var c: Dictionary = {}
	for x in convs():
		if str(x["id"]) == conv:
			c = x
	if ls.is_empty() and (c.is_empty() or int(c["n"]) == 0):
		AK.empty(log, "chat", "还没有聊过", "挑一句话，和%s打个招呼" % conv_name(conv) if not pl(conv).is_empty() else "")
	var foot := AK.pane(pane, AK.pad(AK.sb(AK.a(Tok.BG0, 0.45), 0, 0, AK.a(Tok.T1, 0.07), 0), 18, 12, 18, 14), 0.0, 6)
	if not c.is_empty() and int(c["n"]) > 0:
		_waiting(log, foot, c["items"][0])
	elif not pl(conv).is_empty():
		openers(foot, conv, false)
	else:
		AK.ghost_input(foot, "这里只发通知" if conv == HELPER else "群里现在没有新的话题")

## a story that waits here: open it, or answer the notice
func _waiting(log: Node, foot: Node, it: Dictionary) -> void:
	var d: Dictionary = Story.describe(s, it)
	if bool(d.get("scene", false)):
		AK.t(log, "新消息", 12, Tok.CYAN, AK.C)
		var who := "" 
		for b in d["beats"]:
			if str(b["s"]) != "":
				who = str(b["s"])
				bubble(log, who, str(b["t"]))
				break
		var h := AK.hb(foot, 10)
		AK.t(h, "有新消息等你回复", 14, Tok.T2, AK.L, 0.0, true)
		AK.btn(h, "看消息并回复", lg._play_scene.bind(it), "go", 128, 36)
		return
	AK.t(log, "要你拿主意", 12, Tok.LOSE if str(d["kind"]) == "major" else Tok.CYAN, AK.C)
	bubble(log, HELPER, str(d["text"]))
	answers(foot, it, d)

func answers(foot: Node, it: Dictionary, d: Dictionary) -> void:
	var av: Array = d.get("avail", [])
	for i in (d["choices"] as Array).size():
		if av.size() <= i or bool(av[i]):
			_say_btn(foot, str(d["choices"][i]), "", _answer.bind(it, d, i))

func _answer(it: Dictionary, d: Dictionary, i: int) -> void:
	Desk.say(s, HELPER, HELPER, str(d["text"]))
	Desk.say(s, HELPER, "hero_pc", str(d["choices"][i]))
	lg._choose_event(int(it["uid"]), i)

func _say_btn(foot: Node, text: String, note: String, cb: Callable, ok := true) -> void:
	var row := AK.line(foot, cb if ok else Callable(), 36, false, null, 12, 10)
	var p := AK.box_of(row)
	(p.get_theme_stylebox("panel") as StyleBoxFlat).bg_color = AK.a(Tok.T1, 0.07)
	AK.gl(row, "send", 14, acc if ok else Tok.T3)
	AK.t(row, text, 14, Tok.T1 if ok else Tok.T3, AK.L, 0.0, true)
	if note != "":
		AK.t(row, note, 12, Tok.WIN if ok else Tok.T3, AK.R)

## three things to say, or why not now. narrow = on the phone
func openers(foot: Node, pid: String, narrow: bool) -> void:
	var why := Desk.talk_block(s, pid)
	if why != "":
		AK.ghost_input(foot, why)
		return
	var h := AK.hb(foot, 8)
	h.custom_minimum_size.y = 20
	AK.t(h, "挑一句发过去", 12, Tok.T2, AK.L, 0.0, true)
	AK.t(h, "今天还能聊 %d 次" % Desk.talks_left(s), 12, Tok.T3)
	for o in Desk.openers(s, pid):
		_say_btn(foot, str(o["text"]), str(o["effect"]) if not narrow else "", _send.bind(pid, o))

func _send(pid: String, o: Dictionary) -> void:
	Desk.talk(s, pid, str(o["topic"]), str(o["text"]))
	lg._autosave()
	if lg.hd.app != null and lg.hd.app.feel != null:
		lg.hd.app.feel._sfx("ui_swipe", 1.3, -14.0)
	lg.refresh()

func bubble(parent: Node, who: String, text: String, maxw := 0.0) -> void:
	if who == "":
		AK.t(parent, text, 12, Tok.T3, AK.C).autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		return
	var lim: float = maxw if maxw > 0.0 else clampf(wide - 60 - 260 - 190, 240, 460)
	AK.bubble(parent, null, text, who == "hero_pc", acc, lim, World.display_name(w, who) if conv == "group" and maxw == 0.0 and who != "hero_pc" else "", func(h: Node) -> void: _face(h, who, 36))

## a contact: who he is, and a way to write to him
func _card(pane: Node) -> void:
	var p := pl(conv)
	if p.is_empty():
		AK.empty(pane, "users", "选一个联系人")
		return
	var c := AK.vb(pane, 0)
	AK.tall(c)
	c.alignment = BoxContainer.ALIGNMENT_CENTER
	var cc := CenterContainer.new()
	c.add_child(cc)
	var v := AK.card(cc, 24, 12)
	AK.box_of(v).custom_minimum_size.x = 380
	var h := AK.hb(v, 16)
	AK.face(h, p, 84)
	var t := AK.vb(h, 6)
	t.alignment = BoxContainer.ALIGNMENT_CENTER
	AK.b(t, World.display_name(w, conv), 24)
	var th := AK.hb(t, 6)
	if w["players"].has(conv):
		AK.role(th, str(p["role"]))
	AK.t(th, "%d 岁" % int(p["age"]), 12, Tok.T3)
	AK.hair(v)
	AK.kv(v, "所在", str(tm(str(p.get("team", ""))).get("name", "没有战队")) if str(p.get("team", "")) != "" else "没有战队")
	if str(p.get("tagline", "")) != "":
		AK.kv(v, "签名", str(p["tagline"]), Tok.T2)
	AK.kv(v, "关系", "%d / 100" % rel_with(conv))
	AK.meter(v, rel_with(conv) / 100.0, Tok.PINK)
	AK.gap(v, 4)
	AK.btn(v, "发消息", open_with.bind(conv), "", 0, 36, "chat").size_flags_horizontal = Control.SIZE_EXPAND_FILL
