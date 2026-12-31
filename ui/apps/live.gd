extends "res://ui/apps/app.gd"
## 直播助手：左边选画面和看历史场次，中间是推流画面，右边是弹幕；开播后三轮弹幕提问，挑一句回。
## 自己开播的规则在 game/league/desk.gd（每周一次）；周末事件「直播首秀」也在这里播（story 的 wk_stream_* 条目）。
const Story = preload("res://game/story/story.gd")
const SIZE := Vector2(1080, 652)
const MIN := Vector2(900, 540)
const SCENES := [["cafe", "网咖前台", "cg_cafe_night"], ["roof", "天台", "cg_rooftop"], ["bbq", "江边烧烤摊", "cg_bbq"]]
const CHAT := ["来了来了", "前排", "主播今天打不打排位", "这个网咖我去过", "声音有点小", "大熊呢，让大熊说两句", "晚上好", "第一次来，这是哪个队", "昨天那场我看了两遍", "小鱼出来露个脸", "支持星火", "背景里那个是周叔吗"]
var scene := "cafe"
var on := false
var i := 0
var score := 0
var qs: Array = []
var said: Array = []               # [{who, t, mine, hot}]
var last: Dictionary = {}          # the result card of the stream that just ended
var _key := ""

func _init() -> void:
	acc = AK.tint(Color("ff6f91"))

## another season is on the table: nothing chosen before still holds
func fresh() -> void:
	on = false
	said = []
	last = {}

func ground() -> String:
	return "live"

## the weekend's own stream waits to go on here
func weekend() -> Dictionary:
	for it in Story.pending(s):
		if str(it["event"]).begins_with("wk_stream_"):
			return it
	return {}

func start() -> void:
	if Desk.stream_block(s) != "":
		return
	on = true
	i = 0
	score = 0
	last = {}
	qs = Desk.questions(s)
	_key = Desk.when(s)
	said = []
	_chatter(4)
	redraw()

func _me() -> String:
	return str(s["world"]["players"]["hero_pc"]["name"])

func _chatter(n: int) -> void:
	var r := RandomNumberGenerator.new()
	r.seed = hash([int(s["seed"]), said.size(), i, _key])
	for _q in n:
		said.append({"who": "观众%d" % r.randi_range(100, 999), "t": CHAT[r.randi() % CHAT.size()], "mine": false})

func _answer(k: int) -> void:
	var a: Array = qs[i]["a"][k]
	said.append({"who": "弹幕提问", "t": str(qs[i]["q"]), "mine": false, "hot": true})
	said.append({"who": _me(), "t": str(a[0]), "mine": true})
	score += int(a[1])
	_chatter(2)
	i += 1
	if i >= qs.size():
		on = false
		last = Desk.end_stream(s, score)
		lg._autosave()
		lg.refresh()
		return
	redraw()

func _wk_answer(it: Dictionary, k: int) -> void:
	var d: Dictionary = Story.describe(s, it)
	if k >= 0:
		said.append({"who": "弹幕提问", "t": str(d["beats"][1]["t"]), "mine": false, "hot": true})
		said.append({"who": _me(), "t": str(d["choices"][k]), "mine": true})
	else:
		said = []
	Story.resolve(s, int(it["uid"]), k)
	_key = Desk.when(s)
	_chatter(2)
	lg._autosave()
	lg.refresh()

func build(into: Control) -> void:
	acc = AK.tint(Color("ff6f91"))
	if on and _key != Desk.when(s):          # the day went on: that stream is over
		on = false
	var wk := weekend()
	var live: bool = on or (not wk.is_empty() and str(wk["event"]) == "wk_stream_round")
	var row := AK.hb(into, 0)
	AK.tall(row)
	var l := AK.side(row, 184, false, 12)
	AK.t(l, "直播画面", 12, Tok.T3).custom_minimum_size.y = 22
	for q in SCENES:
		AK.nav(l, "image", str(q[1]), scene == str(q[0]), func() -> void:
			scene = str(q[0])
			redraw(), acc)
	AK.gap(l, 8)
	AK.t(l, "最近场次", 12, Tok.T3).custom_minimum_size.y = 22
	var shows: Array = Desk.of(s)["shows"].duplicate()
	shows.reverse()
	if shows.is_empty():
		AK.t(l, "还没有开过播", 12, Tok.T3).custom_minimum_size.y = 24
	for x in shows.slice(0, 6):
		var h := AK.hb(l, 6)
		h.custom_minimum_size.y = 28
		AK.t(h, str(x["w"]).split(" ")[0], 12, Tok.T2, AK.L, 0.0, true)
		AK.t(h, "%s 观众" % AK.money(int(x["viewers"])), 12, Tok.T3)
		AK.t(h, "+%d" % int(x["tips"]), 12, Tok.WIN, AK.R, 40)
	var mid := AK.vb(row, 0)
	AK.tall(mid)
	var stagebox := AK.pane(mid, AK.sb(AK.a(Tok.BG0, 0.5), 0, 16), 0.0, 0)
	AK.tall(AK.box_of(stagebox))
	stagebox.add_theme_constant_override("separation", 12)
	_canvas(stagebox, live)
	var sr := AK.hb(stagebox, 10)
	var all: Array = Desk.of(s)["shows"]
	var sum := 0
	for x in all:
		sum += int(x["tips"])
	var seen := 0
	for x in all:
		seen += int(x["viewers"])
	var first: Array = ["users", AK.money(Desk.viewers(s)), "预计观众"]
	if on:
		first = ["gift", "+" + AK.money(80 + Desk.viewers(s) / 12 + score * 40), "本场打赏"]
	elif not all.is_empty():
		first = ["users", AK.money(seen / all.size()), "场均观众"]
	AK.tall(sr)
	for q in [first, ["money" if ResourceLoader.exists(AK.GL % "money") else "bank", AK.money(sum), "累计打赏"], ["live" if ResourceLoader.exists(AK.GL % "live") else "play", str(all.size()), "开播场次"]]:
		var plate := AK.pane(sr, AK.pad(AK.sb(AK.a(Tok.T1, 0.05), 10), 16, 8, 14, 8), 0.0, 14, true)
		AK.gl(plate, q[0], 26, AK.ink(acc, 0.1))
		AK.stat(plate, q[1], q[2], null, 24).alignment = BoxContainer.ALIGNMENT_CENTER
	var rules := AK.hb(stagebox, 10)            # what a stream costs and brings, one thing per plate
	var left: int = Desk.STREAMS_PER_WEEK if Desk.stream_block(s) == "" and not live else 0
	for q in [["clock", "本周还能播", "%d 次" % left], ["heart", "主播疲劳", "+3" if not live and left > 0 else str(int(pl("hero_pc").get("fatigue", 0.0)))], ["chat", "弹幕提问", "%d 轮" % Desk.STREAM_ROUNDS] if left > 0 else ["star", "主播人气", str(int(pl("hero_pc").get("fame", 0)))]]:
		var k := AK.pane(rules, AK.pad(AK.sb(AK.a(Tok.T1, 0.04), 10), 14, 0, 14, 0), 0.0, 8, true)
		AK.box_of(k).custom_minimum_size.y = 44
		AK.gl(k, q[0], 16, Tok.T3)
		AK.t(k, q[1], 12, Tok.T3, AK.L, 0.0, true)
		AK.t(k, q[2], 14)
	_bar(mid, live, wk)
	var r := AK.side(row, 284, true, 0)
	var rh := AK.strip(r, 44, true, 14, 0.0)
	AK.b(rh, "弹幕互动", 14)
	AK.push(rh)
	if live:
		AK.t(rh, "第 %d / %d 轮" % [i + 1 if on else int(wk["ctx"].get("round", 1)), Desk.STREAM_ROUNDS], 12, Tok.T2)
	var log := AK.scroll(r, "log", 6, 14, 10)
	AK.scroll_of(log).set_meta("end", true)
	if said.is_empty() or (not live and last.is_empty() and wk.is_empty()):
		AK.empty(log, "chat", "开播后，弹幕会出现在这里")
	else:
		for e in said:
			var p := AK.pane(log, AK.pad(AK.sb(AK.a(acc, 0.20) if e["mine"] else AK.a(Tok.T1, 0.09 if e.get("hot", false) else 0.04), 8), 10, 5, 10, 6), 0.0, 1)
			AK.t(p, str(e["who"]), 12, AK.ink(acc, 0.25) if e["mine"] else (Tok.CYAN if e.get("hot", false) else Tok.T3))
			AK.para(p, str(e["t"]), 14, Tok.T1 if e["mine"] or e.get("hot", false) else Tok.T2)
	var foot := AK.pane(r, AK.pad(AK.sb(AK.a(Tok.BG0, 0.55), 0, 0, AK.a(Tok.T1, 0.07), 0), 14, 12, 14, 14), 0.0, 6)
	if on:
		_ask(foot, str(qs[i]["q"]), qs[i]["a"].map(func(a): return str(a[0])), _answer)
	elif live:
		var d: Dictionary = Story.describe(s, wk)
		_ask(foot, str(d["beats"][1]["t"]), d["choices"], func(k: int) -> void: _wk_answer(wk, k))
	elif not wk.is_empty():
		AK.para(foot, str(Story.describe(s, wk)["beats"][0]["t"]), 14, Tok.T1)
		AK.grow(AK.btn(foot, "下播", _wk_answer.bind(wk, -1), "go", 0, 36))
	elif not last.is_empty():
		var n: int = int(last["score"])
		AK.b(foot, "聊得很开心" if n >= 5 else ("平稳下播" if n >= 2 else "有几句没接好"), 16)
		var h := AK.hb(foot, 12)
		AK.stat(h, "+" + AK.money(int(last["tips"])), "打赏收入", Tok.WIN, 20)
		AK.stat(h, "%+d" % int(last["fame"]), "人气", null, 20)
		AK.stat(h, AK.money(int(last["viewers"])), "观众", null, 20)
	else:
		AK.t(foot, "三轮弹幕提问，挑一句回答", 12, Tok.T3)

func _ask(foot: Node, text: String, ans: Array, cb: Callable) -> void:
	AK.t(foot, "弹幕提问", 12, Tok.CYAN)
	AK.para(foot, text, 14, Tok.T1)
	AK.gap(foot, 2)
	for k in ans.size():
		var p := AK.pane(foot, AK.pad(AK.sb(AK.a(Tok.T1, 0.09), 8), 12, 8, 12, 9), 0.0, 0)
		AK.para(p, str(ans[k]), 14, Tok.T1)
		var b := AK.box_of(p)
		var h: StyleBoxFlat = b.get_theme_stylebox("panel").duplicate()
		h.bg_color = AK.a(acc, 0.30)
		var n := b.get_theme_stylebox("panel")
		b.mouse_entered.connect(func() -> void: b.add_theme_stylebox_override("panel", h))
		b.mouse_exited.connect(func() -> void: b.add_theme_stylebox_override("panel", n))
		AK.click(b, cb.bind(k))

func _canvas(box: Node, live: bool) -> void:
	var a := AspectRatioContainer.new()
	a.ratio = 16.0 / 9.0
	a.stretch_mode = AspectRatioContainer.STRETCH_WIDTH_CONTROLS_HEIGHT
	a.alignment_vertical = AspectRatioContainer.ALIGNMENT_BEGIN
	a.resized.connect(func() -> void: a.custom_minimum_size.y = minf(floorf(a.size.x * 9.0 / 16.0), 420.0))
	a.custom_minimum_size.y = 300
	a.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(a)
	var c := Control.new()
	c.clip_contents = true
	a.add_child(c)
	var im := TextureRect.new()
	im.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	im.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	for q in SCENES:
		if q[0] == scene:
			im.texture = load("res://art/m3/%s.png" % q[2])
	im.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	im.set_anchors_preset(Control.PRESET_FULL_RECT)
	im.modulate = Color.WHITE if live else Tok.MOD_DIM2
	AK.rounded(im, Vector4(10, 10, 10, 10))
	c.add_child(im)
	# the camera picture of the host
	var cam := AK.pane(c, AK.sb(AK.a(Tok.BG0, 0.85), 10, 4, AK.a(Tok.T1, 0.5), 1), 0.0, 0)
	var cb := AK.box_of(cam)
	cb.anchor_top = 1.0
	cb.anchor_bottom = 1.0
	cb.offset_left = 14
	cb.offset_right = 118
	cb.offset_top = -118
	cb.offset_bottom = -14
	AK.face(cam, pl("hero_pc"), 94, Tok.T3)
	if live:
		var d := Fly.new()
		d.set_anchors_preset(Control.PRESET_FULL_RECT)
		d.mouse_filter = Control.MOUSE_FILTER_IGNORE
		d.words = CHAT
		c.add_child(d)
	var tg := AK.hb(c, 6)
	tg.position = Vector2(14, 12)
	_plate(tg, "直播中" if live else "未开播", Color("d8405f") if live else AK.DARK)
	if live:
		_plate(tg, "%s 人在看" % AK.money(Desk.viewers(s)), AK.DARK)

## words on a picture stand on their own dark plate, whatever the mode
func _plate(parent: Node, text: String, col: Color) -> void:
	var p := AK.pane(parent, AK.pad(AK.sb(Tok.a(col, 0.88), 5), 7, 2, 7, 2), 0.0, 0)
	AK.t(p, text, 12, AK.WHITE)

func _bar(mid: Node, live: bool, wk: Dictionary) -> void:
	var b := AK.strip(mid, 64, false, 18, 0.55)
	AK.gl(b, "mic", 20, acc if live else Tok.T3)
	var v := AK.vb(b, 0)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	var why := Desk.stream_block(s)
	AK.t(v, "直播中" if live else "%s的直播间" % str(tm(us)["name"]), 14, null, AK.L, 0.0, true)
	AK.t(v, "收入看人气和回答，每周一次" if not live and why == "" else ("回答完三轮就下播" if live else why), 12, Tok.T3, AK.L, 0.0, true)
	if live or not wk.is_empty():
		return
	var x := AK.btn(b, "开始直播", start, "go", 140, 40, "play")
	x.disabled = why != ""

## words that drift over the picture, in lanes: all of them equally fast, and a lane takes the next one only when the last has
## come in with all its letters and some air behind it. So no two can ever touch
class Fly extends Control:
	const LANES := 5
	const LANE := 27.0
	const SPEED := 74.0
	const AIR := 36.0
	var words := []
	var list := []                     # [x, lane, words, width]
	var t := 0.0
	var last := ""
	var r := RandomNumberGenerator.new()
	func _process(d: float) -> void:
		for q in list:
			q[0] -= SPEED * d
		list = list.filter(func(q): return q[0] + q[3] > 0.0)
		t -= d
		if t <= 0.0 and size.x > 10.0:
			t = r.randf_range(0.5, 1.1)
			_send(size.x + 8.0)
		queue_redraw()
	func _send(x: float) -> void:
		var free := range(LANES).filter(func(k): return list.all(func(q): return q[1] != k or q[0] + q[3] + AIR < x))
		if free.is_empty():
			return
		var w := str(words[r.randi() % words.size()])
		if w == last or list.any(func(q): return q[2] == w):
			return
		last = w
		var f: Font = Tok.sans if Tok.sans != null else ThemeDB.fallback_font
		list.append([x, free[r.randi() % free.size()], w, f.get_string_size(w, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x])
	func _draw() -> void:
		var f: Font = Tok.sans if Tok.sans != null else ThemeDB.fallback_font
		for q in list:
			var at := Vector2(q[0], 60.0 + LANE * q[1])
			draw_string_outline(f, at, q[2], HORIZONTAL_ALIGNMENT_LEFT, -1, 16, 4, Tok.a(AK.DARK, 0.8))
			draw_string(f, at, q[2], HORIZONTAL_ALIGNMENT_LEFT, -1, 16, AK.WHITE)
