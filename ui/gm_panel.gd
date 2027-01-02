extends CanvasLayer
## GM 测试台: the small「GM」button in the top right corner, everywhere in the game (or the ` key). It opens a drawer with
## everything that has to be tried by hand, reachable in one or two clicks:
##   待测     the list of things waiting for a human check (game/gm_checks.gd), each with 去测 and 通过 / 有问题
##   对战     any map, hero, ability, difficulty, score and gear
##   局内     what a running match can be pushed into (win the round, knock somebody out, no cooldowns, speed ...)
##   剧情     every act of the tutorial story and every story scene
##   生涯     careers fast-forwarded to a point in time, and money / abilities / growth for them
##   赛事     the screens of a series, one by one
##   画面     view, sound, frame rate
##
## The player's own saves are never touched: everything that needs a career runs in the sandbox (Save.sandbox: other files
## for the career and for the memory archive). It ends when the main menu comes back. In a career of the player's own
## the buttons that change something are off until 「复制到测试环境」 is pressed.
##
## Only in the editor and in debug builds; a released build needs the start option --gm.

const C = preload("res://game/consts.gd")
const HeroesDB = preload("res://heroes_db.gd")
const Builds = preload("res://game/builds.gd")
const Maps = preload("res://game/maps.gd")
const Profiles = preload("res://game/profiles.gd")
const Save = preload("res://game/save.gd")
const Meta = preload("res://game/league/meta.gd")
const Season = preload("res://game/league/season.gd")
const Series = preload("res://game/league/series.gd")
const Draft = preload("res://game/league/draft.gd")
const World = preload("res://game/league/world.gd")
const Calendar = preload("res://game/league/calendar.gd")
const Training = preload("res://game/league/training.gd")
const Growth = preload("res://game/league/growth.gd")
const Finance = preload("res://game/league/finance.gd")
const RunesDB = preload("res://game/runes_db.gd")
const Story = preload("res://game/story/story.gd")
const ScenesDB = preload("res://game/story/scenes_db.gd")
const WeekendDB = preload("res://game/story/weekend_db.gd")
const Weekend = preload("res://game/story/weekend.gd")
const TutDB = preload("res://game/story/tutorial_db.gd")
const TutT = preload("res://game/story/tutorial.gd")
const Checks = preload("res://game/gm_checks.gd")
const CafeT = preload("res://game/league/cafe.gd")

const TABS := [["check", "待测"], ["match", "对战"], ["live", "局内"], ["story", "剧情"], ["career", "生涯"], ["series", "赛事"], ["view", "画面"]]
const W := 540.0

## the acts of the tutorial story: [label, index into TutDB.FLOW, prelife answers set before]
const ACTS := [["第 1 幕 · 网咖和木桩", 0, {}], ["三人热手局", 2, {}], ["第 2 幕 · 电竞社和选拔赛", 4, {}], ["第 3 幕 · 战队群和论坛", 7, {}],
	["第 4 幕 · 赛前夜", 9, {}], ["第 5 幕 · 校际赛（简化禁选）", 10, {}], ["校际赛输了之后", 13, {"x5": "lose"}], ["校际赛赢了之后", 13, {"x5": "win"}],
	["第 7 幕 · 立誓", 14, {}], ["前世的后来", 15, {}], ["重生和选第四人", 19, {}]]

## careers fast-forwarded to a moment (see _career): [id, label, tip]
const CAREERS := [["city", "城市赛第一天", "选完第四人，生涯刚开始"], ["s1w1", "S1 第 1 周", "城市赛已经打完"], ["s1w4", "S1 第 4 周", ""],
	["playoffs", "S1 季后赛", "半决赛之前，我方一定在四强里"], ["champion", "夺冠升级", "S1 次级联赛冠军，赛季刚结束"], ["window", "转会周", "S1 结束后的休赛期"],
	["s2", "S2 第 1 周", "已经升入职业联赛"], ["worlds", "世界赛开幕", "S1 直接安排进世界赛，全队能力调到 17"], ["end", "生涯结算", "第 6 季结束，要生成一会儿"], ["broke", "破产", "资金清零并宣告破产"]]

static func enabled() -> bool:
	return OS.is_debug_build() or OS.get_cmdline_args().has("--gm") or OS.get_cmdline_user_args().has("--gm")

var app
var btn: Button
var drawer: PanelContainer
var tabs_box: HBoxContainer
var scroll: ScrollContainer
var body: VBoxContainer
var state_lbl: Label
var tab := "check"
var marks := {}
const SPACE_NEW := preload("res://game/tuning.gd").SPACE
var opts := {}                   # match set-up: option id -> value
var no_cd := false               # 局内: no cooldowns, full mana
var frozen := {}                 # hero -> its ai while 「对手停手」 is on
var _held := false               # the match was paused by opening the drawer
var _meta_real := ""
var _busy: Control
var _scene_group := 0

func setup(a) -> void:
	app = a
	layer = 100
	name = "GmPanel"

## the corner belongs to the windows when the PC is on (their ✕ would lie under us): then the button hangs from the middle of the edge
func home_btn(on_pc: bool) -> void:
	btn.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP if on_pc else Control.PRESET_TOP_RIGHT)
	btn.offset_left = -23 if on_pc else -52
	btn.offset_right = 23 if on_pc else -6
	btn.offset_top = 0 if on_pc else 5
	btn.offset_bottom = 22 if on_pc else 31

func _ready() -> void:
	marks = Checks.load_marks()
	opts = {"map": 0, "hero": HeroesDB.ORDER.find("ember"), "foe": 0, "me": 1, "them": 1, "diff": 1, "mode": 0, "score": 0, "gear": 0, "hands": 0, "rewind": 0, "zone": 0}
	_load_pace()
	btn = Kit.button("GM", "", toggle)
	btn.tooltip_text = "GM 测试台（快捷键 `）"
	btn.custom_minimum_size = Vector2(46, 26)
	btn.add_theme_font_size_override("font_size", 13)
	add_child(btn)
	home_btn(false)
	drawer = Kit.panel("PanelFloat")
	add_child(drawer)
	drawer.set_anchors_and_offsets_preset(Control.PRESET_RIGHT_WIDE)
	drawer.offset_left = -W
	drawer.offset_right = 0
	drawer.visible = false
	drawer.mouse_filter = Control.MOUSE_FILTER_STOP
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", Tok.SP_8)
	drawer.add_child(col)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", Tok.SP_12)
	col.add_child(head)
	head.add_child(Kit.label("GM 测试台", "LabelH"))
	state_lbl = Kit.label("", "LabelHint")
	state_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	state_lbl.clip_text = true
	head.add_child(state_lbl)
	head.add_child(Kit.button("关闭  Esc", "", close))
	tabs_box = HBoxContainer.new()
	tabs_box.add_theme_constant_override("separation", Tok.SP_4)
	col.add_child(tabs_box)
	scroll = ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	col.add_child(scroll)
	body = VBoxContainer.new()
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", Tok.SP_12)
	scroll.add_child(body)

func _input(ev: InputEvent) -> void:
	if not (ev is InputEventKey and ev.pressed and not ev.echo):
		return
	var typing: bool = get_viewport().gui_get_focus_owner() is LineEdit
	if ev.physical_keycode == KEY_QUOTELEFT and not typing:
		toggle()
		get_viewport().set_input_as_handled()
	elif drawer.visible and ev.keycode == KEY_ESCAPE:
		close()
		get_viewport().set_input_as_handled()

func _process(_d: float) -> void:
	if Save.sandbox and app.gm.state == C.S.MENU:
		_leave_sandbox()
	btn.modulate = Tok.WARN if Save.sandbox else Color(1, 1, 1, 0.72)
	if no_cd and _playing() and app.gm.player != null:
		var p = app.gm.player
		for s in p.cds:
			p.cds[s] = 0.0
		p.mana = p.mana_max

# ============================================================ the drawer
func toggle() -> void:
	if drawer.visible:
		close()
	else:
		open()

func open(t := "") -> void:
	if t != "":
		tab = t
	elif _playing():
		tab = "live"
	elif tab == "live":
		tab = "check"
	if _playing() and not app.gm.paused:
		app.gm.paused = true
		_held = true
	drawer.visible = true
	btn.visible = false
	refresh()

func close() -> void:
	drawer.visible = false
	btn.visible = true
	if _held:
		app.gm.paused = false
		_held = false

func refresh() -> void:
	for c in tabs_box.get_children():
		c.queue_free()
	for c in body.get_children():
		body.remove_child(c)
		c.queue_free()
	for t in TABS:
		tabs_box.add_child(Kit.button(str(t[1]), "ButtonTabOn" if str(t[0]) == tab else "ButtonTab", _set_tab.bind(str(t[0]))))
	state_lbl.text = "测试环境，不影响你的存档" if Save.sandbox else ("你自己的生涯" if _own_career() else "")
	match tab:
		"check": _tab_check()
		"match": _tab_match()
		"live": _tab_live()
		"story": _tab_story()
		"career": _tab_career()
		"series": _tab_series()
		"view": _tab_view()

func _set_tab(t: String) -> void:
	tab = t
	scroll.scroll_vertical = 0
	refresh()

func _section(title: String, hint := "") -> HFlowContainer:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", Tok.SP_8)
	body.add_child(v)
	v.add_child(Kit.label(title, "LabelBody"))
	if hint != "":
		v.add_child(_text(hint, "LabelHint"))
	var f := HFlowContainer.new()
	f.add_theme_constant_override("h_separation", Tok.SP_8)
	f.add_theme_constant_override("v_separation", Tok.SP_8)
	v.add_child(f)
	return f

func _text(s: String, variant := "LabelBody") -> Label:
	var l := Kit.label(s, variant)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(W - 60, 0)
	return l

func _add(f: Control, text: String, cb: Callable, tip := "", on := true, variant := "") -> Button:
	var b := Kit.button(text, variant, cb)
	b.tooltip_text = tip
	b.disabled = not on
	f.add_child(b)
	return b

func say(s: String) -> void:
	app.hd.toast(s, Tok.WARN, 2.5)

# ============================================================ state of the game
func _playing() -> bool:
	return app.gm.state == C.S.PLAY and app.gm.rounds != null

## a career of the player's own is in memory: nothing here may change it
func _own_career() -> bool:
	return not Save.sandbox and not app.lg.season.is_empty() and app.gm.state != C.S.MENU

func _enter_sandbox() -> void:
	if Save.sandbox:
		return
	var lg = app.lg
	if not lg.season.is_empty() and lg.view == "hub" and lg.prologue_stage == 0 and not lg.in_match:
		lg._autosave()          # the player's own career: keep its last minutes before the test one takes the screen
	_meta_real = Meta.path
	Meta.path = "user://gm_meta.sav"
	Save.sandbox = true

func _leave_sandbox() -> void:
	Save.sandbox = false
	if _meta_real != "":
		Meta.path = _meta_real
	app.lg.season = {}          # 「继续游戏」 reads the player's own save again
	app.mnu.main_menu.refresh()

## the player's running career goes on as a copy; the save on disk stays as it was
func _copy_career() -> void:
	var s: Dictionary = app.lg.season.duplicate(true)
	_enter_sandbox()
	Meta.save_archive(Meta.empty())
	if app.lg.in_match:                     # the running series is part of the season: keep pointing at the same one
		var i := _series_index(app.lg.season, app.lg.cur)
		app.lg.season = s
		if i[0] >= 0:
			app.lg.cur = Season.current_series(s)[i[0]]
	else:
		app.lg.season = s
		app.lg.view = "hub"
		app.lg.refresh()
	Save.save_season(s)
	say("已经转到测试环境。回到主菜单就结束，你的存档停在刚才的样子。")
	refresh()

func _series_index(s: Dictionary, cur: Dictionary) -> Array:
	var l := Season.current_series(s)
	for i in l.size():
		if str(l[i].get("id", i)) == str(cur.get("id", "")):
			return [i]
	return [-1]

func _own_note() -> bool:
	if not _own_career():
		return false
	var f := _section("这是你自己的生涯", "为了不弄乱存档，会改动进度的功能先关掉。可以复制一份到测试环境里随便试，你的存档停在现在的样子。")
	_add(f, "复制到测试环境", _copy_career, "", true, "ButtonPrimary")
	return true

## whatever is on screen goes away: match, series, scene, tutorial, windows
func _reset_stage() -> void:
	var lg = app.lg
	var gm = app.gm
	if is_instance_valid(parade):
		parade.queue_free()
	_held = false
	no_cd = false
	frozen = {}
	Engine.time_scale = 1.0
	gm.paused = false
	gm.god = false
	lg.in_match = false
	lg._step_timer.stop()
	lg.tut.running = false
	lg.tut.stop_opening()
	lg.tut.queue = []
	lg.tut._match_id = ""
	lg.tut._bar.visible = false
	lg.tut.draft.hide_all()
	lg.prologue_stage = 0
	lg.shell._on_close = Callable()
	lg.shell._on_choice = Callable()
	if lg.shell.playing():
		lg.shell._close()
	lg.shell.close_popups()
	if lg._reward != null and is_instance_valid(lg._reward):
		lg._reward.queue_free()
	lg._reward = null
	lg._close_save_popup()
	lg.bc.hide_all()
	lg.hide()
	app.shp._close_shop()
	app.hd.board.visible = false
	app.hd.stats_panel.visible = false
	app.hd.end_dim.visible = false
	app.mnu.menu_root.visible = false
	gm.state = C.S.SELECT

# ============================================================ 待测
func _tab_check() -> void:
	var done := 0
	for it in Checks.LIST:
		if str(marks.get(it["id"], {}).get("mark", "")) != "":
			done += 1
	var f := _section("等你亲手试的项目  %d / %d" % [done, Checks.LIST.size()], "点「去测」直接跳到那里，试完回来标一下。做完点「复制结果」，粘贴到对话里发给我。")
	_add(f, "复制结果", func() -> void:
		DisplayServer.clipboard_set(Checks.report(marks))
		say("已复制，粘贴到对话里就行。"), "", true, "ButtonPrimary")
	for it in Checks.LIST:
		var id: String = it["id"]
		var pn := Kit.panel("PanelL2")
		body.add_child(pn)
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", Tok.SP_4)
		pn.add_child(v)
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", Tok.SP_8)
		v.add_child(h)
		var t := Kit.label(("新 · " if bool(it.get("new", false)) else "") + str(it["title"]), "LabelBody")
		t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(t)
		var m: String = str(marks.get(id, {}).get("mark", ""))
		_add(h, "去测", _go.bind(str(it["go"])), "", true, "ButtonPrimary")
		_add(h, "通过", _mark.bind(id, "ok"), "", true, "ButtonTabOn" if m == "ok" else "ButtonTab")
		_add(h, "有问题", _mark.bind(id, "bad"), "", true, "ButtonTabOn" if m == "bad" else "ButtonTab")
		v.add_child(Kit.label("发布日期 " + str(it["date"]), "LabelHint"))       # a line of its own: next to the buttons the longest title grows out of the drawer
		var how := _text(str(it["how"]), "LabelHint")
		how.custom_minimum_size.x = W - 90
		v.add_child(how)
		if m == "bad":
			var le := LineEdit.new()
			le.placeholder_text = "哪里不对？写一句就行"
			le.text = str(marks[id].get("note", ""))
			le.text_changed.connect(func(s: String) -> void:
				marks[id]["note"] = s
				Checks.save_marks(marks))
			v.add_child(le)

func _mark(id: String, m: String) -> void:
	var cur: Dictionary = marks.get(id, {"mark": "", "note": ""})
	cur["mark"] = "" if str(cur["mark"]) == m else m
	marks[id] = cur
	Checks.save_marks(marks)
	var y := scroll.scroll_vertical
	refresh()
	(func() -> void: scroll.scroll_vertical = y).call_deferred()

## one jump target (Checks.LIST "go")
func _go(what: String) -> void:
	if what.begins_with("op_"):
		_opening(int(what.substr(3)))
	elif what.begins_with("tut_"):
		_tutorial(int(what.substr(4)))
	elif what.begins_with("career_"):
		_career(what.substr(7))
	else:
		match what:
			"passives": _start_match({"hero": HeroesDB.ORDER.find("frost"), "mode": 0, "map": ALL_MAPS.find("core_open"), "trial_e": true})
			"look": _sample("fight")
			"duel": _sample("draft")
			"cart": _start_match({"map": ALL_MAPS.find("cart_street")})
			"brawl": _start_match({"map": ALL_MAPS.find("throne_court")})
			"zone": _start_match({"map": ALL_MAPS.find("zone_yard")})
			"rails": _start_match({"map": ALL_MAPS.find("twin_rails")})
			"charge_works": _start_match({"map": ALL_MAPS.find("charge_works")})
			"twin_towers": _start_match({"map": ALL_MAPS.find("twin_towers")})
			"crates": _start_match({"map": ALL_MAPS.find("crate_docks")})
			"nolevel": _start_match({"map": 0})
			"space": _start_match({"map": 0, "mode": 0})
			"rewind": _start_match({"map": 0, "mode": 0, "rewind": 2, "them": 2})
			"shop": _start_match({"map": 0, "gear": 2})
			"icons": _start_match({"map": 0, "gear": 1})
			"orders": _start_match({"map": 0, "mode": 0})
			"revive": _start_match({"map": 0})
			"charge": _practice()
			"fx": _parade(false)
			"hands_low": _start_match({"map": 0, "me": 0, "hands": 1})
			"watch": _series_at("watch")
			"veto", "series_result": _series_at(what)
			"reward": _reward()
			"weekend": _weekend("")

# ============================================================ 对战
const ALL_MAPS := Maps.ORDER + Maps.GM_ORDER       # the prototypes too
const SKILL := [6, 11, 15, 18]
const OPTS := [
	["map", "地图", []], ["hero", "我的英雄", []],
	["mode", "怎么打", ["亲手打", "AI 托管（随时按 F6 接手）", "观战画面"]],
	["me", "我方能力", ["6 · 新手", "11 · 普通", "15 · 强队", "18 · 顶尖"]],
	["them", "对手能力", ["6 · 新手", "11 · 普通", "15 · 强队", "18 · 顶尖"]],
	["hands", "能力影响手感", ["不影响（自由对战）", "影响（和生涯里一样）"]],
	["score", "开局比分", ["0 : 0", "3 : 3 决胜回合", "0 : 2 落后", "2 : 0 领先"]],
	["gear", "装备", ["正常起步", "全身成装", "给两万金自己配"]],
	["rewind", "回合重来", ["不开", "每张图 1 次", "不限次数"]],
	["zone", "据点规则", ["圈里有人就得分", "圈里人多才得分（第一版）"]],
]
## 战斗空间 (docs/design/实机反馈_2026-12-29.md point 2): every knob goes into the match as setup["pace"] (game/tuning.gd). The
## first choice of every knob in SPACE_NEW is what every match uses; other values only count for matches started from here.
const KNOBS := [
	["field", "场地大小", [1.0, 1.1, 1.2, 1.3], ["原来", "+10%", "+20%", "+30%"]],
	["reach", "技能距离", [1.0, 1.15, 1.25, 1.4], ["原来", "+15%", "+25%", "+40%"]],
	["area", "技能范围", [1.0, 1.15, 1.25, 1.4], ["原来", "+15%", "+25%", "+40%"]],
	["atk", "普攻射程", [1.0, 1.1, 1.2], ["原来", "+10%", "+20%"]],
	["gap", "身体占位", [1.0, 1.3, 1.5], ["原来", "+30%", "+50%"]],
	["block", "撞上对手", [0.5, 0.85, 1.0], ["互相推开", "走的人让路", "完全推不动"]],
	["ms", "移动速度", [1.0, 1.1, 1.2], ["原来", "+10%", "+20%"]],
	["far", "镜头高度", [1.1, 1.36, 1.5, 1.65], ["原来", "高", "更高", "最高"]],
]
const SPACE_OLD := {"field": 1.0, "reach": 1.0, "area": 1.0, "atk": 1.0, "gap": 1.0, "block": 0.5, "ms": 1.0, "far": 1.1}
const PACE_FILE := "user://gm_space.cfg"
var pace := {}

func _load_pace() -> void:
	pace = SPACE_NEW.duplicate()
	var cf := ConfigFile.new()
	if cf.load(PACE_FILE) == OK:
		for k in KNOBS:
			pace[k[0]] = float(cf.get_value("space", k[0], pace[k[0]]))

func _set_pace(over: Dictionary) -> void:
	pace.merge(over, true)
	var cf := ConfigFile.new()
	for k in pace:
		cf.set_value("space", k, pace[k])
	cf.save(PACE_FILE)
	if over.size() == 1 and over.has("far") and _playing() and "far" in app.vw:      # the camera needs no new match
		app.vw.far = float(pace["far"])

func _knobs(parent: Control) -> void:
	for k in KNOBS:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", Tok.SP_4)
		parent.add_child(row)
		var l := Kit.label(str(k[1]), "LabelBody")
		l.custom_minimum_size = Vector2(120, 0)
		row.add_child(l)
		for i in (k[2] as Array).size():
			var on: bool = is_equal_approx(float(pace[k[0]]), float(k[2][i]))
			_add(row, str(k[3][i]), func() -> void:
				_set_pace({k[0]: k[2][i]})
				var y := scroll.scroll_vertical
				refresh()
				(func() -> void: scroll.scroll_vertical = y).call_deferred(), "", true, "ButtonTabOn" if on else "ButtonTab")
	var pre := HBoxContainer.new()
	pre.add_theme_constant_override("separation", Tok.SP_4)
	parent.add_child(pre)
	_add(pre, "全部用正式值", func() -> void:
		_set_pace(SPACE_NEW)
		refresh())
	_add(pre, "全部用改动前的", func() -> void:
		_set_pace(SPACE_OLD)
		refresh())

func _tab_match() -> void:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", Tok.SP_8)
	body.add_child(v)
	for o in OPTS:
		var id: String = o[0]
		var row := HBoxContainer.new()
		v.add_child(row)
		var l := Kit.label(str(o[1]), "LabelBody")
		l.custom_minimum_size = Vector2(120, 0)
		row.add_child(l)
		var ob := OptionButton.new()
		ob.focus_mode = Control.FOCUS_NONE
		ob.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var names: Array = o[2]
		if id == "map":
			names = ALL_MAPS.map(func(m): return str(Maps.MAPS[m]["name"]))
		elif id == "hero":
			names = HeroesDB.ORDER.map(func(h): return "%s · %s" % [HeroesDB.HEROES[h]["short"], HeroesDB.ROLE_NAMES[HeroesDB.HEROES[h]["role"]]])
		for n in names:
			ob.add_item(str(n))
		ob.select(int(opts[id]))
		ob.item_selected.connect(func(i: int) -> void: opts[id] = i)
		row.add_child(ob)
	_add(v, "开打", _start_match, "", true, "ButtonPrimary")
	var trial := HFlowContainer.new()
	v.add_child(trial)
	_add(trial, "新被动 · 同种子", _start_match.bind({"trial_e": true}))
	_add(trial, "对照 · 关闭新版被动", _start_match.bind({"trial_e": false}))
	v.add_child(_text("两局用相同设置和种子 216。对照仅关闭双方的 16 个新 E，漂移者和绯刃不变。局内页看次数与收益。", "LabelHint"))
	v.add_child(_text("战斗空间（新数值已经是正式值；这里换档只影响从这里开的对局，会记住你的选择）", "LabelHint"))
	_knobs(v)
	var f := _section("常用")
	for m in ALL_MAPS:
		_add(f, str(Maps.MAPS[m]["name"]), _start_match.bind({"map": ALL_MAPS.find(m)}))
	_add(f, "木桩练习", _practice, "站着不动、不会倒的对手")
	_add(f, "特效巡演", _parade.bind(false), "18 个英雄的右键、Q、R 逐个放一遍")
	_add(f, "六人齐放大招", _parade.bind(true), "看团战乱不乱、掉不掉帧")
	_add(f, "3C 实验场", func() -> void:
		_reset_stage()
		if Save.sandbox:
			_leave_sandbox()
		get_tree().change_scene_to_file("res://exp3c/exp3c.tscn"), "独立场景，按 Esc 回来")

func _team(first: String) -> Array:
	var ids := [first, "", ""]
	app.gm._fill_random(ids)
	return ids

func _start_match(over := {}) -> void:
	var o := opts.duplicate()
	o.merge(over, true)
	var gm = app.gm
	var hid: String = str(HeroesDB.ORDER[int(o["hero"])])
	gm.reseed(216 if o.has("trial_e") else -1)
	var a := _team(hid)
	var b := ["", "", ""]
	gm._fill_random(b)
	var prof := []
	for side in 2:
		var l := []
		for i in 3:
			l.append(Profiles.make(["我", "队友甲", "队友乙"][i] if side == 0 else "对手%s" % ["甲", "乙", "丙"][i], SKILL[int(o["me" if side == 0 else "them"])], {str((a if side == 0 else b)[i]): 70.0}, {}))
		prof.append(l)
	var mid: String = str(ALL_MAPS[int(o["map"])])
	var setup := {"map": mid, "profiles": prof, "runes": [{}, {}], "hands": int(o["hands"]) == 1 and int(o["mode"]) == 0}
	if o.has("trial_e"):
		setup["trial_e"] = o["trial_e"]
	setup["pace"] = pace.duplicate()
	setup["zone_rule"] = ["any", "more"][int(o["zone"])]
	setup["rewind"] = [0, 1, 99][int(o["rewind"])] if int(o["mode"]) == 0 else 0
	if int(o["mode"]) == 2:
		setup["league_watch"] = true
		setup["broadcast"] = {"watch": true, "label": "测试", "series_score": [0, 0], "map_no": 1, "map_name": str(Maps.MAPS[mid]["name"])}
	_launch(a, b, setup)
	if int(o["mode"]) > 0:
		gm.set_autopilot(true)
	var sc: Array = [[0, 0], [3, 3], [0, 2], [2, 0]][int(o["score"])]
	gm.rounds.score = sc.duplicate()
	if int(o["gear"]) == 1:
		_full_gear()
	elif int(o["gear"]) == 2:
		for h in gm.heroes:
			h.gold = 20000.0
	close()
	if int(o["gear"]) == 2 and int(o["mode"]) == 0:
		app.shp._open_shop()

func _look(on: bool) -> void:
	GameSettings.fine_art = on
	GameSettings.save_all()
	if app.vw.has_method("apply_look"):
		app.vw.apply_look()
	else:
		app.hd._skin()
	refresh()

## the pieces of the 样片 (docs/design/美术样片.md)
func _sample(what: String) -> void:
	_look(true)
	match what:
		"fight", "watch":
			var prof := []
			var a := ["downpour", "breakwater", "tide"]
			var b := ["ember", "anchor", "cinderline"]           # the six whose skills are drawn with their own thing
			for side in 2:
				var l := []
				for i in 3:
					l.append(Profiles.make([["我", "队友甲", "队友乙"], ["对手甲", "对手乙", "对手丙"]][side][i], 14, {(a if side == 0 else b)[i]: 70.0}, {}))
				prof.append(l)
			_launch(a, b, {"map": "core_pillars", "profiles": prof, "runes": [{}, {}]})
			if what == "watch":
				app.gm.set_autopilot(true)
		"team":
			_build("s1w4")
			app.lg.shell.set_device("pc")
			app.lg._open_app("team")
			app.lg._set_tab("teams")
		"draft", "versus":
			_series_at(what)
		"win", "lose":
			_series_at("map_result")
			preload("res://ui/fine/result.gd").demo(app.lg.cur["maps"][0], app.lg.human_side, what == "win")
			app.lg.bc._clear()
			app.lg.bc._show_map_result(app.lg.cur, 0)
	close()

func _practice() -> void:
	var a := _team("ember")
	_launch(a, ["aegis", "frost", "rail"], {"map": "core_open", "practice": true, "pace": pace.duplicate()})
	close()

var parade: CanvasLayer
func _parade(together: bool) -> void:
	_reset_stage()
	parade = preload("res://ui/gm_fx.gd").new()
	parade.setup(app, together)
	add_child(parade)
	close()

func _launch(a: Array, b: Array, setup: Dictionary) -> void:
	_reset_stage()
	app.gm._start_rounds(a, b, 1, 216 if setup.has("trial_e") else -1, setup)

func _full_gear() -> void:
	for h in app.gm.heroes:
		h.gold += 60000.0
		for i in 24:                     # every step of his plan, then the rest of each item up to level 4
			var id: String = Builds.next(app.gm, h)
			for x in h.inv:
				if id == "" and int(Builds.ItemsDB.DB[x]["lv"]) == 3:
					id = str(Builds.ItemsDB.DB[x]["to"][0])
			if id == "" or app.gm.buy_for(h, id, false) != "":
				break
		h.undo = []
		h.gold = 3000.0
		h.hp = h.max_hp
		h.mana = h.mana_max

# ============================================================ 局内
func _tab_live() -> void:
	if not _playing():
		_section("现在没有对局", "先开一局，再回到这一页。")
		var f0 := _section("快速开一局")
		for m in ALL_MAPS:
			_add(f0, str(Maps.MAPS[m]["name"]), _start_match.bind({"map": ALL_MAPS.find(m)}))
		return
	if app.lg.in_match and not Save.sandbox:
		_own_note()
		return
	var gm = app.gm
	var r = gm.rounds
	body.add_child(_text("打开这个面板时比赛是暂停的，关掉就继续。改动立刻生效。", "LabelHint"))
	_section("被动记录 · 本局累计", "伤害按 E 归因，治疗只计实回，护盾只计新增。")
	for u in gm.heroes:
		if not u.sdef["e"].has("rule"):
			continue
		var status: String = "已关闭" if not u.kit.passive.enabled else "冷却 %.1f 秒" % u.kit.passive.remaining()
		var st: Dictionary = u.stats
		body.add_child(_text("%s %s · %s　%s　触发 %d 次\n伤害 %d　治疗 %d　护盾 %d　回蓝 %d　定身 %d　借潮 %d" % [
			"我方" if u.team == gm.viewer_team() else "对方", u.def["short"], u.sdef["e"]["name"], status, st.get("e_proc", 0),
			st.get("by_e", 0), st.get("e_heal", 0), st.get("e_shield", 0), st.get("e_mana", 0), st.get("e_root", 0), st.get("e_surf", 0)], "LabelHint"))
	var f := _section("我")
	_add(f, "无敌：%s" % _on(gm.god), func() -> void:
		gm.god = not gm.god
		refresh())
	_add(f, "技能无冷却：%s" % _on(no_cd), func() -> void:
		no_cd = not no_cd
		refresh(), "同时法力一直是满的")
	_add(f, "+3000 金", func() -> void:
		gm.player.gold += 3000.0
		say("+3000 金"), "商店只在购买阶段开")
	_add(f, "全员成装", func() -> void:
		var ph: String = r.phase
		r.phase = "buy"
		_full_gear()
		r.phase = ph
		say("双方都换上了成装"))
	_add(f, "AI 托管：%s" % _on(gm.autopilot), func() -> void:
		gm.set_autopilot(not gm.autopilot)
		refresh())
	f = _section("战斗空间", "镜头高度马上变；其他几项在「对战」页选好，再点「用新设置重开」。")
	for i in (KNOBS[-1][2] as Array).size():
		_add(f, "镜头：%s" % KNOBS[-1][3][i], func() -> void:
			_set_pace({"far": KNOBS[-1][2][i]})
			refresh(), "", true, "ButtonTabOn" if "far" in app.vw and is_equal_approx(app.vw.far, KNOBS[-1][2][i]) else "ButtonTab")
	_add(f, "用新设置重开", func() -> void:
		var su: Dictionary = (gm.last_cfg["setup"] as Dictionary).duplicate()
		su["pace"] = pace.duplicate()
		_launch(gm.last_cfg["a"], gm.last_cfg["b"], su)
		close(), "同一张图、同一套阵容，从第 1 回合开始", not app.lg.in_match)
	var live: bool = r.phase == "live" and not r.practice
	f = _section("回合", "现在是%s，第 %d %s，比分 %d : %d。" % [{"buy": "购买阶段", "live": "交战阶段", "post": "回合结算"}.get(r.phase, ""), r.round_n, r.obj.unit_word(), r.score[0], r.score[1]])
	_add(f, "马上开战", func() -> void:
		r.phase_t = maxf(r.phase_t, 2.0)
		r.ready_now = true
		close(), "", r.phase == "buy")
	_add(f, "本%s我方赢" % r.obj.unit_word(), _end_round.bind(0), "", live)
	_add(f, "本%s对手赢" % r.obj.unit_word(), _end_round.bind(1), "", live)
	if gm.rewind != null and not r.obj.scored:
		_add(f, "重来这一回合", func() -> void:
			close()
			gm.rewind.use(true), "回到这一回合的购买阶段，不用等输掉，也不算次数", not gm.rewind.past.is_empty() or r.phase != "buy")
	_add(f, "跳到决战时间", func() -> void:
		r.phase_t = r.OVERTIME_AT - 2.0
		close(), "2 秒后占领和推车加速", live and r.phase_t < r.OVERTIME_AT - 2.0 and not r.obj.scored)
	if r.obj.id == "zone":
		_add(f, "据点规则：%s" % ("有人就得分" if r.obj.rule == "any" else "人多才得分"), func() -> void:
			r.obj.set_rule("more" if r.obj.rule == "any" else "any")
			refresh(), "点一下换成另一种，马上生效，AI 的站法也跟着变")
		_add(f, "马上预告换点", func() -> void:
			r.phase_t = r.obj.MOVE - r.obj.WARN - 0.5
			close(), "10 秒后换到下一个据点", live and r.phase_t < r.obj.MOVE - r.obj.WARN - 0.5)
	if r.obj.has_method("pack_spot"):         # the long maps
		_add(f, "跳到下一节", func() -> void:
			r.phase_t = r.obj.live_max() - 1.0
			close(), "这一节只剩 1 秒", live and not r.obj.last_quarter())
	if r.obj.id == "charge":
		_add(f, "给我 3 节电池", func() -> void:
			r.obj.bag[gm.player.uid] = r.obj.CARRY
			close(), "看背着的样子、变慢多少、倒下怎么掉", live and not gm.player.dead)
		_add(f, "双方大炮各装 3 节", func() -> void:
			r.obj.power = [3, 3]
			close(), "再装一节就开火；也可以去拔对面的", live)
	if r.obj.id == "towers":
		_add(f, "马上来一波，带大兵", func() -> void:
			r.obj.reached = [[true, true], [true, true]]
			r.obj._next = 0.0
			close(), "双方每一路都多一个大兵", live)
		_add(f, "四座塔都只剩两成血", func() -> void:
			for b in r.obj.towers[0] + r.obj.towers[1]:
				b.hp = minf(b.hp, b.max_hp * 0.2)
			close(), "看塔倒下和拆基地", live)
	if r.obj.id == "crates":
		_add(f, "下一波空投马上来", func() -> void:
			r.obj.gm_wave()
			close(), "8 秒后落地", live and not r.obj.next_wave().is_empty())
		for k in [["我方", 0], ["对手", 1]]:
			_add(f, "%s领先 4 分，戴上王冠" % k[0], func() -> void:
				r.score = [6, 2] if int(k[1]) == 0 else [2, 6]
				r.obj.gm_score()
				close(), "看王冠显不显眼、会不会被集火", live)
	if r.obj.id == "throne":
		_add(f, "空投马上来", func() -> void:
			r.phase_t = r.obj.DROP_WARN
			r.obj.drop = {}
			r.obj._dropped = false
			close(), "", live and r.phase_t < 60.0)
	if r.obj.scored:
		_add(f, "这一节只剩 5 秒", func() -> void:
			r.phase_t = r.obj.live_max() - 5.0
			close(), "", live)
	for s in r.obj.gm_scores():
		_add(f, "比分 %d : %d" % s, func() -> void:
			r.score = s.duplicate()
			r.obj.gm_score()
			refresh(), "", not r.practice)
	f = _section("倒下和复活", "用来看买活、能量球、人数劣势补偿。要在交战阶段。")
	var me = gm.player
	_add(f, "我倒下", _down.bind([me]), "", live and not me.dead)
	_add(f, "一名队友倒下", func() -> void: _down(_up(me.team, me).slice(0, 1)), "", live and _up(me.team, me).size() > 0)
	_add(f, "一名对手倒下", func() -> void: _down(_up(1 - me.team, null).slice(0, 1)), "", live and _up(1 - me.team, null).size() > 1)
	_add(f, "对手只剩一人", func() -> void: _down(_up(1 - me.team, null).slice(1)), "", live and _up(1 - me.team, null).size() > 1)
	_add(f, "全部复活", func() -> void:
		for h in gm.heroes:
			if h.dead:
				r._revive(h)
		close(), "", live)
	_add(f, "买活次数补满", func() -> void:
		r.revives_left = [r.REVIVES_PER_MAP, r.REVIVES_PER_MAP]
		say("双方买活次数都是 %d" % r.REVIVES_PER_MAP))
	f = _section("目标", "核心：直接改占领进度。推车：把车挪过去。乱战和移动据点：改总分。双路推车：把车挪过去。充能战：改比分，炮里装 3 节。双路推塔：拆掉一座塔，基地只剩一点血。空投大乱斗：改总分。")
	for k in [["我方快完成", 0, 0.9], ["对手快完成", 1, 0.9], ["回到开头", -1, 0.0]]:
		_add(f, str(k[0]), _set_goal.bind(int(k[1]), float(k[2])), "", live)
	f = _section("对手和速度")
	_add(f, "对手停手：%s" % _on(not frozen.is_empty()), _freeze, "对手站着不动，方便看技能")
	for v in [0.25, 0.5, 1.0, 2.0, 4.0]:
		_add(f, "%s 倍速" % String.num(v, 2), func() -> void:
			Engine.time_scale = v
			refresh(), "", true, "ButtonTabOn" if is_equal_approx(Engine.time_scale, v) else "")
	f = _section("这一局")
	_add(f, "本图我方赢", _end_map.bind(0), "", not r.practice)
	_add(f, "本图对手赢", _end_map.bind(1), "", not r.practice)
	if not app.lg.in_match:
		_add(f, "换一批人重开", _start_match)
		_add(f, "回主菜单", func() -> void:
			close()
			_reset_stage()
			app.mnu._show_menu())

func _on(b: bool) -> String:
	return "开" if b else "关"

func _up(tm: int, except) -> Array:
	return app.gm.heroes.filter(func(h): return h.team == tm and not h.dead and h != except)

func _down(list: Array) -> void:
	for h in list:
		var by = _up(1 - h.team, null)
		app.gm._hero_died(h, by[0] if not by.is_empty() else null)
	close()

func _end_round(w: int) -> void:
	var r = app.gm.rounds
	if r.obj.scored:             # 乱战: this quarter ends with that side one point ahead of the other in it
		r.score[w] = maxi(int(r.score[w]), int(r.obj.q_from[w]) + r.obj.quarter_points(1 - w) + 1)
		r.obj.gm_score()
		r._end_quarter("GM")
	else:
		r.end_round(w, "GM")
	close()

func _end_map(w: int) -> void:
	var r = app.gm.rounds
	if r.obj.scored:
		r.score[w] = maxi(r.obj.GOAL, int(r.score[1 - w]) + 1)
		r.obj.gm_score()
		r._end_quarter("GM")
		close()
		return
	r.score[w] = r.to_win - 1
	r.score[1 - w] = mini(int(r.score[1 - w]), r.to_win - 1)
	if r.phase != "post":
		r.phase = "live"
	r.end_round(w, "GM")
	close()

func _set_goal(tm: int, k: float) -> void:
	var r = app.gm.rounds
	r.phase_t = maxf(r.phase_t, r.obj.unlock_time())
	r.obj.gm_set(tm, k)
	close()

func _freeze() -> void:
	if frozen.is_empty():
		for h in app.gm.heroes:
			if h.team != app.gm.player.team and h.ai != null:
				frozen[h] = h.ai
				h.ai = null
				h.ctl_move = Vector2.ZERO
				h.ctl_fire = false
				h.ctl_hold = false
	else:
		for h in frozen:
			if is_instance_valid(h):
				h.ai = frozen[h]
		frozen = {}
	refresh()

# ============================================================ 剧情
func _tab_story() -> void:
	var f := _section("开篇", "从选中的一段开始往下演。对战先用黑屏字幕顶替。")
	var Op = load("res://ui/story/opening.gd")
	for i in Op.LIST.size():
		_add(f, "%d %s" % [i + 1, Op.LIST[i][1]], _opening.bind(i))
	f = _section("旧版新手流程", "开篇接上真对战以前，教学提示、选拔赛和禁选还在这里。每场对战都能跳过。")
	for i in ACTS.size():
		_add(f, str(ACTS[i][0]), _tutorial.bind(i))
	_add(f, "第二世的「前世 · 回顾」", _tutorial.bind(-1))
	var groups := _scene_groups()
	f = _section("剧情场景", "在一条测试生涯里直接播放，不看触发条件。有些场景会提到还没发生的事。")
	for i in groups.size():
		_add(f, str(groups[i][0]), func() -> void:
			_scene_group = i
			var y := scroll.scroll_vertical
			refresh()
			(func() -> void: scroll.scroll_vertical = y).call_deferred(), "", true, "ButtonTabOn" if i == _scene_group else "ButtonTab")
	f = _section("%s · %d 个" % [groups[_scene_group][0], (groups[_scene_group][1] as Array).size()])
	for id in groups[_scene_group][1]:
		var wk: bool = WeekendDB.EVENTS.has(id)
		var sc: Dictionary = WeekendDB.EVENTS[id] if wk else ScenesDB.SCENES[id]
		_add(f, str(sc.get("title", id)), _weekend.bind(str(id)) if wk else _scene.bind(str(id)), str(id))

func _scene_groups() -> Array:
	var by := {}
	for id in ScenesDB.SCENES:
		var sv = ScenesDB.SCENES[id].get("s", 0)
		var s := int(sv[0]) if sv is Array else int(sv)       # [from, to]: listed under the first season
		var k: String = "S%d" % s if s > 0 else "不限赛季"
		if not by.has(k):
			by[k] = []
		by[k].append(id)
	var out := []
	var keys: Array = by.keys()
	keys.sort()
	for k in keys:
		out.append([k, by[k]])
	out.append(["周末事件", WeekendDB.EVENTS.keys()])
	return out

func _opening(i: int) -> void:
	_reset_stage()
	_enter_sandbox()
	Meta.save_archive(Meta.empty())
	var lg = app.lg
	lg.season = {}
	lg._enter()
	lg._begin_pick()
	lg.tut.begin(Meta.load_archive(), Callable(lg, "_after_intro"), i)
	close()

func _tutorial(i: int) -> void:
	_reset_stage()
	_enter_sandbox()
	var arch := Meta.empty()
	if i < 0:
		TutT.block(arch)["done"] = true
		TutT.block(arch)["seen"] = true
	Meta.save_archive(arch)
	var lg = app.lg
	lg.season = {}
	lg._enter()
	lg._begin_pick()
	var was: bool = lg.tut.plain
	lg.tut.plain = true
	lg.tut.begin(Meta.load_archive(), Callable(lg, "_after_intro"))
	lg.tut.plain = was
	if i >= 0:
		lg.shell._on_close = Callable()
		lg.shell._close()
		var pl: Dictionary = ACTS[i][2]
		for k in pl:
			lg.tut.pl[k] = pl[k]
		lg.tut._run(TutDB.FLOW.slice(int(ACTS[i][1])))
	close()

## a test career on screen, without anything waiting in it (kept when one is already running)
func _need_career() -> Dictionary:
	var lg = app.lg
	if not Save.sandbox or lg.season.is_empty() or str(lg.season["phase"]) == "done":
		_build("s1w1")
	else:
		_show_career(lg.season)
	Story.auto_resolve(lg.season)
	return lg.season

func _scene(id: String) -> void:
	var s := _need_career()
	app.lg.shell.set_device("room")
	Story.offer(s, id)
	app.lg._play_scene(Story.pending(s).back())
	close()

func _weekend(id: String) -> void:
	var s := _need_career()
	var st := Weekend.state(s)
	st["state"] = "none"
	if id == "":
		Weekend.offer(s)
		app.lg.refresh()
	else:
		var rng := RandomNumberGenerator.new()
		var mates := Weekend._mates(s, rng)
		st["state"] = "offered"
		Story.offer(s, id, {"$a": mates[0], "$b": mates[1]})
		app.lg._play_scene(Story.pending(s).back())
	close()

# ============================================================ 生涯
func _tab_career() -> void:
	var own := _own_note()
	var f := _section("跳到某个时刻", "新建一条测试生涯，快进到那里。你的存档不受影响，回主菜单就结束。")
	for c in CAREERS:
		_add(f, str(c[1]), _career.bind(str(c[0])), str(c[2]))
	if own:
		return
	var has: bool = Save.sandbox and not app.lg.season.is_empty()
	var s: Dictionary = app.lg.season
	f = _section("时间", "" if has else "先跳到某个时刻，下面的功能才能用。")
	_add(f, "过一天", _step_time.bind("day"), "", has)
	_add(f, "到比赛日", _step_time.bind("match"), "", has)
	_add(f, "过一周", _step_time.bind("week"), "比赛直接出结果", has)
	_add(f, "到赛季末", _step_time.bind("end"), "比赛直接出结果", has)
	_add(f, "进入下一赛季", _step_time.bind("next"), "", has)
	f = _section("俱乐部")
	for m in [10000, 100000, -5000]:
		_add(f, "资金 %+d" % m, func() -> void:
			Finance.book(s, m, "GM")
			_after("资金 %d" % Finance.money(s["world"])), "", has)
	_add(f, "基地全部满级", func() -> void:
		for k in Growth.BASE:
			Growth.club(s["world"])["base"][k] = Growth.BASE_MAX
		_after("四个房间都满级了"), "", has)
	_add(f, "每种符文各一枚", func() -> void:
		for rid in RunesDB.POOL:
			Growth.add_rune(s["world"], str(rid))
		_after("背包里多了 %d 枚符文" % RunesDB.POOL.size()), "", has)
	_add(f, "三选一奖励", _reward, "", has)
	f = _section("网咖", "先回到网咖里看。小事点了就出现在店里，走过去按 E。")
	for z in Growth.BASE_ORDER:
		_add(f, "%s换一级" % Growth.BASE[z]["name"], func() -> void:
			var b: Dictionary = Growth.club(s["world"])["base"]
			b[z] = (int(b[z]) + 1) % (Growth.BASE_MAX + 1)
			_after("%s %d 级" % [Growth.BASE[z]["name"], int(b[z])]), "0 → 1 → 2 → 3 → 0", has)
	_add(f, "白天 / 晚上", func() -> void:
		CafeT.force_day = {"": "day", "day": "night", "night": ""}[CafeT.force_day]
		_after({"": "按日历来", "day": "一直是白天", "night": "一直是晚上"}[CafeT.force_day]), "", has)
	for id in CafeT.DB.EVENTS:
		_add(f, "小事 · " + CafeT.short(id), func() -> void:
			CafeT.force(s, id)
			_after(CafeT.short(id)), "", has)
	f = _section("我方选手")
	for v in [8, 12, 16, 20]:
		_add(f, "能力全部设为 %d" % v, func() -> void:
			_boost(s, v)
			_after("全队能力 %d" % v), "", has)
	_add(f, "英雄熟练度全满", func() -> void:
		for p in _mine(s):
			for h in p["prof"]:
				p["prof"][h] = 100.0
		_after("所有会的英雄都是大师"), "", has)
	_add(f, "成长方向全部点亮", func() -> void:
		for p in _mine(s):
			Growth.add_points(p, 200.0)
		_after("每人的成长方向都走完了"), "", has)
	_add(f, "疲劳清零、状态全满", func() -> void:
		for p in _mine(s):
			p["fatigue"] = 0.0
			p["sat"] = 100.0
		_after("疲劳 0，满意度 100"), "", has)
	f = _section("记忆空间")
	_add(f, "前世记忆 +300 点", func() -> void:
		_enter_sandbox()
		var arch := Meta.load_archive()
		arch["memory"] = int(arch["memory"]) + 300
		Meta.save_archive(arch)
		say("测试环境里的前世记忆：%d 点" % int(arch["memory"])), "只加在测试环境里", not _own_career())
	_add(f, "打开记忆空间", func() -> void:
		_reset_stage()
		_enter_sandbox()
		app.lg.season = {}
		app.lg.open_memory()
		close(), "", not _own_career())

func _mine(s: Dictionary) -> Array:
	return (World.team(s["world"], str(s["human"]))["players"] as Array).map(func(pid): return s["world"]["players"][str(pid)])

func _boost(s: Dictionary, v: int) -> void:
	for p in _mine(s):
		for k in p["attrs"]:
			p["attrs"][k] = v

## the season was changed by hand: save the test file and redraw
func _after(msg: String) -> void:
	Save.save_season(app.lg.season)
	if app.lg.root.visible and app.lg.view == "hub":
		app.lg.refresh()
	say(msg)
	var y := scroll.scroll_vertical
	refresh()
	(func() -> void: scroll.scroll_vertical = y).call_deferred()

func _step_time(what: String) -> void:
	var s: Dictionary = app.lg.season
	if app.lg.view != "hub":
		app.lg.view = "hub"
	if app.lg.shell.playing():
		app.lg.shell._on_close = Callable()
		app.lg.shell._close()
	Story.auto_resolve(s)
	match what:
		"day":
			if str(s["phase"]) != "done":
				Calendar.step(s)
		"match":
			var g := 0
			while str(s["phase"]) != "done" and Calendar.day(s) < Calendar.MATCH_DAY and g < 10:
				g += 1
				Calendar.run_day(s)
		"week": _week(s)
		"end":
			while str(s["phase"]) != "done":
				_week(s)
		"next":
			while str(s["phase"]) != "done":
				_week(s)
			s = Season.next_season(s)
			app.lg.season = s
	Growth.settle(s)
	_after("现在是 %s" % Story.when_tag(s))

func _week(s: Dictionary) -> void:
	if str(s["phase"]) == "done":
		return
	Story.auto_resolve(s)
	Season.quick_rest(s, false)
	Season.advance(s)

func _career(kind: String) -> void:
	_wait("正在生成测试生涯……")
	if DisplayServer.get_name() != "headless":
		await get_tree().process_frame
		await get_tree().process_frame
	_build(kind)
	_wait("")
	close()

## a line over the screen while a career is being played through
func _wait(t: String) -> void:
	if _busy != null and is_instance_valid(_busy):
		_busy.queue_free()
		_busy = null
	if t == "":
		return
	var cc := CenterContainer.new()
	cc.set_anchors_preset(Control.PRESET_FULL_RECT)
	var pn := Kit.panel("PanelFloat")
	pn.add_child(Kit.label("  %s  " % t, "LabelH"))
	cc.add_child(pn)
	add_child(cc)
	_busy = cc

func _build(kind: String) -> void:
	_reset_stage()
	_enter_sandbox()
	Meta.save_archive(Meta.empty())
	app.gm.reseed(-1)
	var s: Dictionary = Season.create(randi() % 1000000, {"pick": "", "prologue": kind == "city", "career_id": "gm-%d" % Time.get_ticks_msec()})
	if kind != "city":
		Story.auto_resolve(s)
	match kind:
		"s1w4":
			while int(s["week"]) < 3 or str(s["phase"]) != "regular":
				_week(s)
		"playoffs", "champion", "window", "s2":
			_boost(s, 18)
			var want: String = "playoffs" if kind == "playoffs" else "done"
			while str(s["phase"]) != want and str(s["phase"]) != "done":
				_week(s)
			if kind == "s2":
				s = Season.next_season(s)
			elif kind == "window":
				Story.auto_resolve(s)
				Season.open_window(s)
		"worlds":
			_boost(s, 17)
			while str(s["phase"]) != "promo":
				_week(s)
			s["leagues"]["pro"]["champion"] = str(s["human"])      # straight into the draw
			_week(s)
		"end":
			_boost(s, 15)
			for i in Season.LAST_SEASON:
				while str(s["phase"]) != "done":
					_week(s)
				if int(s["no"]) < Season.LAST_SEASON:
					s = Season.next_season(s)
			Story.auto_resolve(s)
		"broke":
			var c := Finance.club(s["world"])
			c["money"] = -9000
			c["crisis"] = Finance.CRISIS_WEEKS
			c["bankrupt"] = true
	if kind not in ["city", "champion", "window"]:
		Story.auto_resolve(s)
	Growth.settle(s)
	Save.save_season(s)
	_show_career(s)
	if kind == "window":
		app.lg._open_app("market")

func _show_career(s: Dictionary) -> void:
	_reset_stage()
	var lg = app.lg
	lg.season = s
	Training.ensure(s)
	lg._enter()
	lg.view = "hub"
	lg.cur = {}
	lg.my_lineup = {}
	lg.shell.set_device("room")
	lg.refresh()

func _reward() -> void:
	var s := _need_career()
	Growth.offer(s, "gm%d" % Time.get_ticks_msec(), "GM 测试 · 赢下一场系列赛")
	close()
	app.lg._maybe_reward()

# ============================================================ 赛事
const STEPS := [["veto", "地图禁选"], ["lineup", "选首发"], ["draft", "英雄禁选"], ["versus", "对阵"], ["play", "亲手打第 1 图"], ["watch", "观战第 1 图"],
	["map_result", "单图结算"], ["series_result", "系列赛结算"]]

func _tab_series() -> void:
	if _own_note():
		return
	var f := _section("系列赛的每一屏", "用测试生涯里的下一场比赛，前面的步骤由 AI 走完。")
	for st in STEPS:
		_add(f, str(st[1]), _series_at.bind(str(st[0])))
	f = _section("别的赛事", "先生成到那个时刻，再从联赛页进入比赛。")
	for k in ["city", "playoffs", "worlds"]:
		for c in CAREERS:
			if str(c[0]) == k:
				_add(f, str(c[1]), _career.bind(k))

func _series_at(step: String) -> void:
	_build("s1w1")
	var lg = app.lg
	var s: Dictionary = lg.season
	var g := 0
	while Season.human_series(s).is_empty() and g < 6:       # a week without a match of ours
		g += 1
		_week(s)
		Story.auto_resolve(s)
	while Calendar.day(s) < Calendar.MATCH_DAY:
		Calendar.run_day(s)
	Story.auto_resolve(s)
	if lg.shell.playing():
		lg.shell._on_close = Callable()
		lg.shell._close()
	lg.shell.set_device("pc")
	lg._open_series(Season.human_series(s))
	var at: int = STEPS.map(func(x): return x[0]).find(step)
	if at >= 1:
		while Draft.veto_action(lg.cur["veto"]) != "done":
			Draft.veto_apply(lg.cur["veto"], str(Draft.veto_left(lg.cur["veto"])[0]))
		lg.refresh()
	if at >= 2:
		lg._start_map_draft()
	if at >= 3:
		var rng := Season.rng_of(s)
		Series.ai_draft(lg.cur, s["world"], rng)
		Season.save_rng(s, rng)
		lg.refresh()
	match step:
		"play": lg._play_map(true)
		"watch": lg._play_map(false)
		"map_result": lg._quick_map()
		"series_result":
			lg._quick_map()
			if not Series.done(lg.cur):
				lg._skip_series()
	close()

# ============================================================ 画面和声音
func _tab_view() -> void:
	var f := _section("画面")
	_add(f, "对战画面：%s" % ("经典像素" if GameSettings.classic_view else "3D 玩具风"), func() -> void:
		GameSettings.classic_view = not GameSettings.classic_view
		GameSettings.save_all()
		if app.vw.has_method("apply_style"):
			app.vw.apply_style()
		refresh())
	_add(f, "新画面：%s" % _on(GameSettings.fine_art), _look.bind(not GameSettings.fine_art), "对局里点也行，同一个瞬间直接对比")
	_add(f, "显示帧率（F3）", app._toggle_fps)
	_add(f, "全屏 / 窗口（F11）", GameSettings.toggle_fullscreen)
	_add(f, "屏幕震动：%s" % _on(FxPrefs.shake), func() -> void:
		FxPrefs.shake = not FxPrefs.shake
		FxPrefs.save_prefs()
		refresh())
	_add(f, "命中顿帧：%s" % _on(FxPrefs.hitstop), func() -> void:
		FxPrefs.hitstop = not FxPrefs.hitstop
		FxPrefs.save_prefs()
		refresh())
	f = _section("新画面", "点进去会自动打开新画面（默认就是开的）。想和旧画面对比，用上面的开关。")
	for q in [["fight", "团战 · 自己打"], ["watch", "团战 · 看 AI 打"], ["draft", "英雄禁选"], ["versus", "对阵"], ["team", "战队页"], ["win", "单图结算 · 赢"], ["lose", "单图结算 · 输"]]:
		_add(f, str(q[1]), _sample.bind(str(q[0])), "", not _own_career() or q[0] in ["fight", "watch"])
	f = _section("声音", "点一下就播。")
	for n in app.vw.SND:
		if str(n) != "music":
			_add(f, str(n), func() -> void:
				app.gm.sfx_origin = Vector2.INF
				app.vw.sfx(str(n), 1.0, 0.0, 0.0), "sfx/%s.wav" % n)
	f = _section("别的页面")
	for p in [["codex", "图鉴"], ["settings", "设置"], ["help", "操作说明"]]:
		_add(f, str(p[1]), func() -> void:
			_reset_stage()
			app.mnu._show_menu()
			app.mnu.open_page(str(p[0]))
			close(), "", not _own_career())
