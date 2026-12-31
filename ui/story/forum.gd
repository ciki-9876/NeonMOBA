extends Control
## 剧情里拿起手机：论坛（标题越来越重、热帖、回帖、没人理的那条、被移出群、对方正在输入），和唐骁的挑衅帖。
## 记下的事写进 play.rec：saw = 看见了「星语的盾是好的」；reply = 回了什么；trash = 回没回唐骁。
const AK := preload("res://ui/apps/ak.gd")
const W := 400.0
const H := 588.0
const BG := Color("14151c")
const CARD := Color("20222d")
const T1 := Color("f2f3f8")
const T2 := Color(1, 1, 1, 0.60)
const RED := Color("f04a5c")
const POSTS := [["18:20", "校际赛就差最后一口气，可惜了", "12"], ["18:41", "不是，输出为什么冲在最前面啊？", "87"], ["19:05", "【动图】临江输出决胜团白送，看完血压上来了", "342"],
	["19:33", "送得也太准了吧。赛前金桥赢的赔率高得离谱，懂的都懂", "916"], ["20:10", "临江输出江驰，疑似打假赛", "2,304"]]
const REPLIES := [["食堂二楼阿姨", "全场就他死得最多，这还不明显？", 812], ["一血必送", "残血一个人往两个人堆里冲，正常人干得出来？", 640], ["金桥第一深情", "第四局打得跟神一样，第五局突然不会玩了？", 598],
	["路过的", "听说他就是网吧出来的，缺钱呗。", 377], ["{told}", "", 451], ["盾哥", "辅助好惨，摊上这种输出。", 720]]
const TOLD := {"yes": ["匿名用户", "他在天穹试训过三个月，最后一天被刷的。心里能没怨气？"], "": ["匿名用户", "天穹青训刷下来的，那会儿就有态度问题吧。"]}
const LONE := ["昵称已注销", "你们有没有人看原视频啊。最后那下，星语的盾是好的。"]
const FLOOD := {"shield": [["一血必送", "输了甩锅给辅助？"], ["盾哥", "辅助人家都没说话，你倒先怪上了"], ["路过的", "绷不住了，盾没来怪盾"], ["金桥第一深情", "笑死，建议查查转账记录"]],
	"clean": [["一血必送", "急了。"], ["路过的", "急了急了。"], ["食堂二楼阿姨", "本人都出来了，锤得更实了"], ["金桥第一深情", "没打假赛你冲什么？"]]}
var done := false
var play
var frame: PanelContainer
var page: VBoxContainer
var clock: Label
var opts := []                       # what the number keys do now
var step_no := 0

func build(p, v: String) -> void:
	play = p
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_STOP
	frame = PanelContainer.new()
	var s := AK.sb(Color("07070b"), 42, 0, Color("3a3c4a"), 2)
	s.shadow_color = Color(0, 0, 0, 0.55)
	s.shadow_size = 26
	frame.add_theme_stylebox_override("panel", AK.pad(s, 9, 9, 9, 9))
	frame.size = Vector2(W, H)
	add_child(frame)
	frame.position = Vector2(play.size.x - W - 120.0, play.size.y + 20.0)
	var w: Tween = play.tw()
	w.tween_property(frame, "position:y", (play.size.y - H) * 0.5, 0.45).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	var glass := PanelContainer.new()
	glass.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
	glass.add_theme_stylebox_override("panel", AK.sb(BG, 34))
	frame.add_child(glass)
	var all := VBoxContainer.new()
	all.add_theme_constant_override("separation", 0)
	glass.add_child(all)
	var bar := MarginContainer.new()
	for q in [["margin_left", 26], ["margin_right", 24], ["margin_top", 9], ["margin_bottom", 3]]:
		bar.add_theme_constant_override(q[0], q[1])
	all.add_child(bar)
	var h := AK.hb(bar, 6)
	clock = play._text(h, "18:20", 14, T1)
	AK.push(h)
	play._text(h, "5G　42%", 12, T2)
	page = VBoxContainer.new()
	page.add_theme_constant_override("separation", 0)
	page.size_flags_vertical = SIZE_EXPAND_FILL
	all.add_child(page)
	if v == "论坛":
		_board()
	else:
		_taunt()

func _head(title: String, sub := "") -> void:
	AK.clear(page)
	var m := MarginContainer.new()
	for q in [["margin_left", 18], ["margin_right", 18], ["margin_top", 7], ["margin_bottom", 9]]:
		m.add_theme_constant_override(q[0], q[1])
	page.add_child(m)
	var v := AK.vb(m, 0)
	head_l = play._text(v, title, 20, T1, play.bold)
	if sub != "":
		play._text(v, sub, 12, T2)
	var r := ColorRect.new()
	r.color = Color(1, 1, 1, 0.09)
	r.custom_minimum_size.y = 1
	page.add_child(r)
var head_l: Label

var sc: ScrollContainer
func _list() -> VBoxContainer:
	sc = ScrollContainer.new()
	sc.size_flags_vertical = SIZE_EXPAND_FILL
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	page.add_child(sc)
	var m := MarginContainer.new()
	m.size_flags_horizontal = SIZE_EXPAND_FILL
	for q in ["margin_left", "margin_right", "margin_top", "margin_bottom"]:
		m.add_theme_constant_override(q, 12)
	sc.add_child(m)
	return AK.vb(m, 9)

func _card(p: Node, first := false) -> VBoxContainer:
	var c := PanelContainer.new()
	c.add_theme_stylebox_override("panel", AK.pad(AK.sb(CARD, 14), 14, 10, 14, 11))
	c.mouse_filter = MOUSE_FILTER_PASS
	p.add_child(c)
	if first:
		p.move_child(c, 0)
	c.modulate.a = 0.0
	play.tw().tween_property(c, "modulate:a", 1.0, 0.25)
	var v := AK.vb(c, 5)
	v.mouse_filter = MOUSE_FILTER_IGNORE
	return v

func _para(p: Node, s: String, px: int, col: Color, f: Font = null) -> Label:
	var l: Label = play._text(p, s, px, col, f)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.text = AK.keep(s)
	l.custom_minimum_size.x = 300
	return l

## buttons at the foot of the phone: [[text, callable], ...]
var foot: Control
func _foot(list: Array) -> void:
	if foot != null and is_instance_valid(foot):
		foot.queue_free()
	opts = []
	foot = PanelContainer.new()
	foot.add_theme_stylebox_override("panel", AK.pad(AK.sb(Color("1a1b24")), 14, 9, 14, 16))
	page.add_child(foot)
	var v := AK.vb(foot, 7)
	for i in list.size():
		var b := PanelContainer.new()
		var s := AK.pad(AK.sb(Color(1, 1, 1, 0.08), 12), 12, 7, 12, 8)
		b.add_theme_stylebox_override("panel", s)
		b.mouse_default_cursor_shape = CURSOR_POINTING_HAND
		v.add_child(b)
		var h := AK.hb(b, 10)
		h.mouse_filter = MOUSE_FILTER_IGNORE
		play.key_cap(h, str(i + 1), 15)
		play._text(h, list[i][0], 17, T1)
		var cb: Callable = list[i][1]
		b.mouse_entered.connect(func() -> void: s.bg_color = Color(1, 1, 1, 0.18))
		b.mouse_exited.connect(func() -> void: s.bg_color = Color(1, 1, 1, 0.08))
		b.gui_input.connect(func(e: InputEvent) -> void:
			if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
				_take(cb))
		opts.append(cb)
	if play.auto:
		_auto_pick()

func _auto_pick() -> void:
	var n := step_no
	await play.wait(2.4)
	if n == step_no and not opts.is_empty():
		_take(opts[mini(int(play.picks.get("forum", 0)), opts.size() - 1)])

func _take(cb: Callable) -> void:
	if opts.is_empty():
		return
	opts = []
	step_no += 1
	play.snd("tap", -8.0)
	cb.call()

func _unhandled_key_input(e: InputEvent) -> void:
	if not e.pressed:
		return
	var i: int = e.keycode - KEY_1
	if not e.echo and i >= 0 and i < opts.size():
		_take(opts[i])
		accept_event()
	elif sc != null and is_instance_valid(sc) and e.keycode in [KEY_DOWN, KEY_S, KEY_UP, KEY_W]:
		sc.scroll_vertical += 60 if e.keycode in [KEY_DOWN, KEY_S] else -60
		accept_event()

# ============================================================ the board: one more post every few seconds, each one worse
func _board() -> void:
	_head("校园论坛", "校际赛专区")
	var l := _list()
	await play.wait(0.7)
	for i in POSTS.size():
		var q: Array = POSTS[i]
		var hot: bool = i == POSTS.size() - 1
		clock.text = q[0]
		play.snd("buzz" if i > 0 else "tap", -9.0)
		var v := _card(l, true)
		var h := AK.hb(v, 6)
		h.mouse_filter = MOUSE_FILTER_IGNORE
		if hot:
			var t := PanelContainer.new()
			t.size_flags_vertical = SIZE_SHRINK_CENTER
			t.add_theme_stylebox_override("panel", AK.pad(AK.sb(RED, 5), 6, 0, 6, 1))
			play._text(t, "热", 13, Color.WHITE, play.bold)
			h.add_child(t)
		var tl := _para(h, q[1], 19 if hot else 17, T1, play.bold if hot else null)
		tl.size_flags_horizontal = SIZE_EXPAND_FILL
		var f := AK.hb(v, 6)
		play._text(f, q[0], 12, T2)
		AK.push(f)
		play._text(f, "%s 回复" % q[2], 12, RED if hot else T2)
		sc.scroll_vertical = 0
		await play.wait(2.6 if i < POSTS.size() - 1 else 1.0)
	_foot([["点开热帖", _thread]])

func _reply(l: Node, who: String, s: String, likes := -1, mine := false) -> VBoxContainer:
	var v := _card(l)
	if mine:
		(v.get_parent() as PanelContainer).add_theme_stylebox_override("panel", AK.pad(AK.sb(Color("26406a"), 14), 14, 9, 14, 10))
	var h := AK.hb(v, 6)
	play._text(h, who, 13, Color("9cc8ff") if mine else T2)
	AK.push(h)
	if likes >= 0:
		play._text(h, "赞 %d" % likes, 12, T2)
	_para(v, s, 17, T1)
	return v

var lone: VBoxContainer
var seen_t := 0.0
var line_box: VBoxContainer
func _thread() -> void:
	_head("【热】临江输出江驰，疑似打假赛", "2,304 条回复　正在变多")
	head_l.add_theme_font_size_override("font_size", 18)
	var l := _list()
	line_box = l
	await play.wait(0.4)
	for q in REPLIES:
		var a: Array = q
		if str(q[0]) == "{told}":
			var k: String = "yes" if str(play.rec.get("told", "")) == "yes" else ""
			a = [TOLD[k][0], TOLD[k][1], q[2]]
		_reply(l, a[0], a[1], a[2])
		play.snd("pop", -14.0)
		await get_tree().process_frame
		await get_tree().process_frame
		if is_instance_valid(sc) and l.get_child_count() > 3:                      # follows what is new
			play.tw().tween_property(sc, "scroll_vertical", int(sc.get_v_scroll_bar().max_value - sc.size.y), 0.25)
		await play.wait(1.5)
	await play.wait(0.5)
	var older: Label = play._text(l, "以下为较早的回复", 12, Color(1, 1, 1, 0.34))
	older.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	AK.gap(l, 120)
	lone = _reply(l, LONE[0], LONE[1], 0)
	_foot([["回：盾没来。", _answer.bind("shield")], ["回：我没打假赛。", _answer.bind("clean")], ["不回了，退出去", _leave.bind("none")]])

func _process(d: float) -> void:
	if lone != null and is_instance_valid(lone) and lone.is_inside_tree() and str(play.rec.get("saw", "")) == "":
		var c: Control = lone.get_parent()
		if c.global_position.y + c.size.y * 0.7 < sc.global_position.y + sc.size.y and c.global_position.y > sc.global_position.y - 10.0:
			seen_t += d * play.rate
			if seen_t > 0.9:
				play.rec["saw"] = "yes"
				play.noted.emit("saw", "yes")

func _answer(k: String) -> void:
	play.rec["reply"] = k
	play.noted.emit("reply", k)
	if foot != null:
		foot.queue_free()
	var l := line_box
	if lone != null:                                         # whoever saw it finds it gone
		var c: Control = lone.get_parent()
		AK.clear(lone)
		play._text(lone, "该回复已被删除", 14, Color(1, 1, 1, 0.35))
		(c as PanelContainer).add_theme_stylebox_override("panel", AK.pad(AK.sb(Color(1, 1, 1, 0.04), 14), 14, 9, 14, 10))
		lone = null
	_reply(l, "你", {"shield": "盾没来。", "clean": "我没打假赛。"}[k], -1, true)
	for q in FLOOD[k]:
		await get_tree().process_frame
		await get_tree().process_frame
		play.tw().tween_property(sc, "scroll_vertical", int(sc.get_v_scroll_bar().max_value - sc.size.y), 0.2)
		await play.wait(0.85)
		play.snd("buzz", -12.0)
		_reply(l, q[0], q[1])
	await get_tree().process_frame
	await get_tree().process_frame
	play.tw().tween_property(sc, "scroll_vertical", int(sc.get_v_scroll_bar().max_value - sc.size.y), 0.2)
	await play.wait(1.4)
	_foot([["退出去", _leave.bind("")]])

func _leave(k: String) -> void:
	if k != "":
		play.rec["reply"] = k
		play.noted.emit("reply", k)
	lone = null
	_group()

# ============================================================ the team chat, the friend
func _msg(l: Node, who: String, s: String, mine := false) -> void:
	var h := AK.hb(l, 0)
	if mine:
		AK.push(h)
	var v := AK.vb(h, 2)
	if who != "" and not mine:
		play._text(v, who, 12, T2)
	var c := PanelContainer.new()
	c.add_theme_stylebox_override("panel", AK.pad(AK.sb(Color("2f6fd0") if mine else CARD, 14), 13, 7, 13, 8))
	v.add_child(c)
	var t: Label = play._text(c, s, 17, T1)
	if t.get_combined_minimum_size().x > 262:
		t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		t.custom_minimum_size.x = 262
	h.modulate.a = 0.0
	play.tw().tween_property(h, "modulate:a", 1.0, 0.2)

func _sys(l: Node, s: String) -> void:
	var t: Label = play._text(l, s, 13, T2)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	t.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY

func _group() -> void:
	clock.text = "20:31"
	_head("临江理工校队", "群聊")
	var l := _list()
	_msg(l, "顾文博", "今天的事，对学校影响很不好。")
	await play.wait(1.6)
	play.snd("pop", -8.0)
	_msg(l, "社员", "队长，要不要等查清楚")
	await play.wait(1.4)
	play.snd("pop", -8.0)
	_msg(l, "顾文博", "不用查了。")
	await play.wait(1.3)
	play.snd("buzz", -4.0)
	_sys(l, "你被「顾文博」移出了群聊")
	await play.hold(2.8)
	_friend()

func _friend() -> void:
	clock.text = "20:34"
	_head("陈一帆")
	var l := _list()
	_sys(l, "昨天 23:12")
	_msg(l, "", "明天拿了冠军，奶茶你请", false)
	_msg(l, "", "行", true)
	await play.wait(1.8)
	for q in [2.6, 1.3, 2.2]:
		head_l.text = "对方正在输入"
		await play.wait(q)
		head_l.text = "陈一帆"
		await play.wait(1.3)
	play.snd("buzz", -6.0)
	_sys(l, "20:36")
	_msg(l, "", "老江，我家里有点事，先回去了。")
	await play.hold(3.4)
	_close()

func _close() -> void:
	play.tw().tween_property(frame, "position:y", play.size.y + 30.0, 0.4).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	await play.wait(0.45)
	done = true

# ============================================================ December: the rival calls
func _taunt() -> void:
	clock.text = "22:47"
	_head("校园论坛", "校际赛专区")
	var l := _list()
	await play.wait(0.5)
	play.snd("buzz", -9.0)
	_reply(l, "金桥学院电竞社", "【校际赛】金桥校队名单公布！赞助商送全套外设和定制队服，欢迎来现场！", 266)
	await play.wait(1.8)
	_reply(l, "唐骁", "临江今年招了个网吧打工仔？哈！期待期待！", 181)
	play.snd("pop", -10.0)
	await play.wait(1.6)
	_reply(l, "路过的", "临江机房那空调，修好了没啊", 94)
	play.snd("pop", -10.0)
	await play.wait(1.0)
	_foot([["回：赛场上见。", _back.bind(l, true)], ["不回", _back.bind(l, false)]])

func _back(l: Node, yes: bool) -> void:
	play.rec["replied"] = "true" if yes else "false"
	play.noted.emit("replied", play.rec["replied"])
	foot.queue_free()
	if yes:
		_reply(l, "你", "赛场上见。", -1, true)
		await play.wait(1.2)
		play.snd("buzz", -8.0)
		_reply(l, "唐骁", "行啊！别迟到，打工仔！")
		await get_tree().process_frame
		await get_tree().process_frame
		play.tw().tween_property(sc, "scroll_vertical", int(sc.get_v_scroll_bar().max_value - sc.size.y), 0.2)
		await play.hold(2.0)
	_close()
