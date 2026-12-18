extends Node
## Stage 2 — league screens: season hub (schedule, standings, teams, stats, news), BO3 series with map veto and
## hero draft, and the hand-off to real matches (play yourself / watch the AI / skip with the instant resolver).
## M3: everything lives in the base room (ui/shell.gd): the PC holds the club apps (赛程 训练 积分榜 战队 数据 转会 财务),
## the phone holds 消息 笔记 论坛 人物; story scenes play in the shell's scene player.
## Logic lives in game/league/*.gd; this file only shows it and turns clicks into calls.
## Design: docs/design/赛事层设计.md, docs/design/界面形态设计.md

const C = preload("res://game/consts.gd")
const HeroesDB = preload("res://heroes_db.gd")
const Maps = preload("res://game/maps.gd")
const Profiles = preload("res://game/profiles.gd")
const Season = preload("res://game/league/season.gd")
const Series = preload("res://game/league/series.gd")
const Draft = preload("res://game/league/draft.gd")
const World = preload("res://game/league/world.gd")
const QuickSim = preload("res://game/league/quick_sim.gd")
const Bridge = preload("res://game/league/match_bridge.gd")
const Stories = preload("res://game/league/stories.gd")
const Training = preload("res://game/league/training.gd")
const Save = preload("res://game/save.gd")
const SaveSlotsT = preload("res://ui/save_slots.gd")
const Kit = preload("res://ui/kit/kit.gd")
const Story = preload("res://game/story/story.gd")
const People = preload("res://game/league/people.gd")
const Cast = preload("res://game/league/cast_db.gd")
const Finance = preload("res://game/league/finance.gd")
const Market = preload("res://game/league/market.gd")
const Scenes = preload("res://game/story/scenes.gd")
const Weekend = preload("res://game/story/weekend.gd")
const ShellT = preload("res://ui/shell.gd")
const BroadcastT = preload("res://ui/broadcast.gd")
const Calendar = preload("res://game/league/calendar.gd")
const TutorialT = preload("res://game/story/tutorial.gd")
const TutorialUIT = preload("res://ui/tutorial_ui.gd")
const Worlds = preload("res://game/league/worlds.gd")
const Cup = preload("res://game/league/cup.gd")
const Career = preload("res://game/league/career.gd")
const Meta = preload("res://game/league/meta.gd")
const Coach = preload("res://game/league/coach.gd")
var shell: ShellT
var bc: BroadcastT            # M4-5: the full-screen broadcast screens of a series (禁选界面, 系列赛结算)

const MatchT = preload("res://game/match.gd")
var gm: MatchT
const PresenterT = preload("res://view/presenter.gd")
var vw: PresenterT
const HudT = preload("res://ui/hud.gd")
var hd: HudT
const ShopUIT = preload("res://ui/shop_ui.gd")
var shp: ShopUIT
const MenusT = preload("res://ui/menus.gd")
var mnu: MenusT
var app: Node = null

const ROLE_COL := {"tank": "#6ab0ff", "carry": "#ff8a6a", "support": "#6aff9a"}

var season: Dictionary = {}
var view := "hub"          # hub | series | pick (4th player of a new career) | meta (记忆空间, M4-2)
var meta_arch: Dictionary = {}       # the archive user://meta.sav while the 记忆空间 is open
var meta_tab := "unlock"             # unlock | hall | settle
var meta_res: Dictionary = {}        # the settlement shown on the 本世结算 page
var meta_new := false                # true = on the way to a new career (the toggles of this life are chosen here)
var meta_nodes: Array = []           # the unlocks switched on for the career being started
var meta_confirm := ""               # the node waiting for a second click
var pick_seed := 0
var pick_world: Dictionary = {}
var my_lineup: Dictionary = {}   # the human lineup being edited before a map ({role: pid})
var tab := "calendar"      # the page on screen: a PC app page or a phone app page
## PC desktop apps: [id, name, [[page, page name]...]] — one app can hold several pages
const PC_APPS := [
	["cal", "日历", [["calendar", "日程"]]],
	["league", "联赛", [["schedule", "赛程"], ["table", "积分榜"], ["stats", "数据"]]],
	["team", "战队", [["teams", "战队"]]],
	["market", "转会", [["market", "转会市场"]]],
	["finance", "财务", [["finance", "财务"]]],
	["web", "电竞网", [["news", "新闻"]]],
	["chat", "飞讯", [["chat", "消息"]]],
	["notes", "记事本", [["notes", "前世笔记"], ["people", "人物"]]],
]
const PHONE_TABS := [["inbox", "消息"], ["notes", "笔记"], ["news", "论坛"], ["people", "人物"]]
const PHONE_ICON := {"inbox": "chat", "notes": "notes", "news": "web", "people": "team"}
var pc_app := ""           # the open desktop app ("" = only the desktop)
var pc_tab := "calendar"
var chat_badge: Label
var phone_badge: Label
var cal_app := ""          # the app a calendar message points to (its toast opens it)
var _last_cal := ""
var _last_pend := -1
var skip_btn: Button
var cal_msg := ""
var phone_tab := "inbox"
var market_msg := ""
var coach_fire_armed := false      # 解雇主教练 needs a second click
var market_league := "sec"
var cur: Dictionary = {}   # the series on screen
var human_side := -1       # side of the human team in `cur` (-1: watching other teams)
var match_swap := false    # series sides flipped in the running match (human team is match team 0)
var in_match := false
var prologue_stage := 0    # 0 = none, 2 = the tutorial story (前世 · 开端 / 回顾) is running (ui/tutorial_ui.gd)
var tut                    # ui/tutorial_ui.gd
var _step_timer: Timer

var root: Control
var title: Label
var status: Label
var tabs_box: HBoxContainer
var body: VBoxContainer
var scroll: ScrollContainer
var actions: HBoxContainer

# ============================================================ build
func build() -> void:
	shell = ShellT.new()
	shell.hd = hd
	shell.shp = shp
	add_child(shell)
	shell.build(hd.ui_root)
	root = shell.root
	shell.device_changed.connect(_on_device)
	shell.close_window.connect(_close_app)
	for a in PC_APPS:
		var badge: Label = shell.add_desktop_app(str(a[1]), "res://art/m3/app_%s.png" % a[0], _open_app.bind(str(a[0])), str(a[0]))
		if str(a[0]) == "chat":
			chat_badge = badge
	for t in PHONE_TABS:
		var pb: Label = shell.add_phone_app(str(t[0]), str(t[1]), "res://art/m3/app_%s.png" % PHONE_ICON[t[0]], _set_tab.bind(t[0]))
		if str(t[0]) == "inbox":
			phone_badge = pb
	shell.start_action.connect(_on_start_action)
	_use(shell.pc)
	bc = BroadcastT.new()
	bc.lg = self
	bc.build(hd.ui_root)
	tut = TutorialUIT.new()
	tut.lg = self
	add_child(tut)
	tut.build(hd.ui_root)
	# watching a league map (nobody controlled by the player): skip it, the rest is decided by the instant resolver
	skip_btn = shp._small_btn("按当前比分快进本局", 200)
	skip_btn.custom_minimum_size.y = 34
	hd._place(skip_btn, Control.PRESET_TOP_RIGHT, -216, 204, 200, 34)
	skip_btn.visible = false
	skip_btn.pressed.connect(_skip_live_map)
	hd.ui_root.add_child(skip_btn)
	_step_timer = Timer.new()
	_step_timer.wait_time = 0.35
	_step_timer.one_shot = true
	_step_timer.timeout.connect(_ai_step)
	add_child(_step_timer)

# ============================================================ entry / exit
## main menu [3]: continue the running season or start a new one
func open() -> void:
	if season.is_empty():
		season = Save.load_season()          # the autosave of the last session, if there is one
	_enter()
	if season.is_empty():
		new_season()           # the first career goes straight to the pick; later ones pass the 记忆空间
		return
	Training.ensure(season)
	view = "hub"
	shell.set_device("room")

## the screen state shared by every way in (继续 / 新游戏 / 记忆空间)
func _enter() -> void:
	gm.state = C.S.SELECT
	gm._clear_world()
	_redraw_world()
	mnu.menu_root.visible = false
	hd.hud.visible = false
	hd.center_lbl.text = ""
	hd.sub_lbl.text = ""
	root.visible = true

## main menu 继续游戏: false when the save cannot be read (nothing changes then)
func open_continue() -> bool:
	if season.is_empty():
		season = Save.load_season()
	if season.is_empty():
		return false
	open()
	return true

## D44 读取存档: continue the career saved in a slot ("auto" = the autosave). The autosave follows it from now on.
func open_slot(slot: String) -> bool:
	var s := Save.load_season(slot)
	if s.is_empty():
		return false
	season = s
	open()
	if slot != "auto":
		_autosave()
	return true

## main menu 开始新游戏: the old save stays on disk until the 4th player is picked (_choose_pick autosaves)
func open_new() -> void:
	season = {}
	_enter()
	new_season()

## main menu 记忆空间: the unlock tree and the hall of fame, outside any career
var meta_from_menu := false
func open_memory() -> void:
	_enter()
	meta_res = {}
	_open_meta(false)
	meta_from_menu = true

## a new career: the story first (前世 · 开端 the first time, 前世 · 回顾 later; both end with 重生 and the 4th-player
## scene), the pick page waits behind it
func _career_intro() -> void:
	_begin_pick()
	tut.begin(Meta.load_archive(), Callable(self, "_after_intro"))

func _after_intro() -> void:
	refresh()

## the 4th player of 星火 (the remembered names or a walk-on)
func _begin_pick() -> void:
	pick_seed = int(Time.get_unix_time_from_system()) % 1000000
	var arch := Meta.load_archive()
	meta_nodes = Meta.usable(arch, arch["enabled"])
	pick_world = World.build_fixed(pick_seed, "", meta_nodes.has("eye"))
	season = {}
	view = "pick"
	refresh()

func refresh_pick() -> void:
	_clear(body)
	_clear(actions)
	title.text = "新生涯 · 星火网咖"
	status.text = "先选好第四名队员，然后重新打一遍城市赛。队里还缺一个人：前世记得的几个名字，现在还没人注意到他们。"
	body.add_child(_rt("[b]选择第四名队员[/b]（替补，每张图 4 选 3 登场，可以在购买阶段换人）", 16))
	for pid in World.pick_options(pick_world):
		var p: Dictionary = pick_world["players"][pid]
		var known: bool = Cast.CANDIDATES.has(pid)
		var attrs := []
		for k in Profiles.ATTRS:
			attrs.append("%s %d" % [Profiles.ATTR_NAMES[k], int(p["attrs"][k])])
		var heroes: Array = (p["prof"] as Dictionary).keys()
		heroes.sort_custom(func(x, y): return float(p["prof"][x]) > float(p["prof"][y]))
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 12)
		var l := _rt("[color=%s]%s[/color] [b]%s[/b]  %s · %d 岁 · %s   能力 %.1f\n[color=#a8a3cc]%s[/color]\n英雄：%s\n%s" % [
			ROLE_COL[p["role"]], HeroesDB.ROLE_NAMES[p["role"]], p["name"], "女" if str(p["gender"]) == "f" else "男", int(p["age"]),
			Cast.NATION_NAMES.get(p["nation"], p["nation"]), World.rating(p), "  ".join(PackedStringArray(attrs)),
			"、".join(PackedStringArray(heroes.slice(0, 3).map(func(h): return _hero_name(h)))),
			("[color=#ffd34f]前世记忆：%s[/color]" % str(p.get("tagline", ""))) if known else "[color=#a8a3cc]路人：不在记忆里的面孔[/color]"], 14)
		if meta_nodes.has("eye"):
			var pr: Array = p.get("pot_range", [0, 0])
			l.text += "\n[color=#5be38c]看人的眼光：潜力 %.1f – %.1f[/color]" % [float(pr[0]), float(pr[1])]
		l.custom_minimum_size = Vector2(760, 86)
		row.add_child(l)
		row.add_child(_btn("选择", _choose_pick.bind(pid), 100))
		body.add_child(row)
	actions.add_child(_btn("返回主菜单", _to_menu, 150))

func _choose_pick(pid: String) -> void:
	var arch := Meta.load_archive()
	season = Season.create(pick_seed, {"pick": pid, "prologue": true, "meta": meta_nodes,
		"flags": TutorialT.flags(TutorialT.record(arch), TutorialT.was_seen(arch)),
		"career_id": "%d-%d" % [pick_seed, int(Time.get_unix_time_from_system())]})
	pick_world = {}
	view = "hub"
	phone_tab = "inbox"
	pc_tab = "schedule"
	shell.set_device("room")       # the rebirth scene starts in the room
	_autosave()
	refresh()

# ============================================================ 记忆空间 (M4-2): 前世记忆, the unlock tree, the hall of fame
## settle the finished career into the archive (once per career id); keeps the result for the 本世结算 page
func _meta_claim() -> void:
	meta_arch = Meta.load_archive()
	var res := Meta.claim(season, meta_arch, int(Time.get_unix_time_from_system()))
	if bool(res["claimed"]):
		Meta.save_archive(meta_arch)
	meta_res = res

## from the 生涯结算 page: settle, then show the settlement
func _open_meta_end() -> void:
	_meta_claim()
	meta_new = false
	meta_tab = "settle"
	meta_confirm = ""
	view = "meta"
	refresh()

## on the way to a new career (new = true): buy nodes, choose which ones this life uses, then 开始新的一世
func _open_meta(new: bool) -> void:
	meta_arch = Meta.load_archive()
	meta_new = new
	meta_tab = "unlock"
	meta_confirm = ""
	if new:
		meta_res = {}
	view = "meta"
	refresh()

func _meta_tab(t: String) -> void:
	meta_tab = t
	meta_confirm = ""
	refresh()

func _meta_buy(id: String) -> void:
	if meta_confirm != id:
		meta_confirm = id
		refresh()
		return
	meta_confirm = ""
	if Meta.buy(meta_arch, id):
		Meta.save_archive(meta_arch)
	refresh()

func _meta_toggle(id: String) -> void:
	var en: Array = meta_arch["enabled"]
	if en.has(id):
		en.erase(id)
	else:
		en.append(id)
	Meta.save_archive(meta_arch)
	refresh()

func _meta_start() -> void:
	Meta.save_archive(meta_arch)
	view = "hub"
	_career_intro()

func _meta_back() -> void:
	if meta_from_menu:
		_to_menu()
		return
	if meta_new:
		_to_menu()
		return
	view = "hub"
	if not season.is_empty() and Season.career_over(season):
		_show_career_end()
	else:
		refresh()

func refresh_meta() -> void:
	_clear(body)
	_clear(actions)
	title.text = "记忆空间"
	status.text = "前世记忆 %d 点 · 已走过 %d 世 · 结局 %d / %d" % [int(meta_arch["memory"]), int(meta_arch["lives"]), int(Meta.records(meta_arch)["endings_seen"]), Meta.ENDING_ORDER.size()]
	if not meta_res.is_empty():
		_btn_tab("settle", "本世结算")
	_btn_tab("unlock", "解锁")
	_btn_tab("hall", "名人堂")
	match meta_tab:
		"settle": _meta_settle_page()
		"hall": _meta_hall_page()
		_: _meta_unlock_page()
	if meta_new:
		actions.add_child(_btn("开始新的一世", _meta_start, 170))
		actions.add_child(_btn("返回主菜单", _to_menu, 150))
	else:
		actions.add_child(_btn("返回", _meta_back, 120))

func _btn_tab(id: String, text: String) -> void:
	var b := _btn(("● " if meta_tab == id else "") + text, _meta_tab.bind(id), 120)
	tabs_box.add_child(b)

func _meta_unlock_page() -> void:
	body.add_child(_rt("[color=#a8a3cc]买下的节点永久有效，不会被收回。每次开新的一世，可以逐项关闭已解锁的节点（想「裸开」就全关）。节点只影响开局，不改比赛规则。[/color]", 14))
	var branch := ""
	for id in Meta.visible_nodes():
		var n: Dictionary = Meta.NODES[id]
		if str(n["branch"]) != branch:
			branch = str(n["branch"])
			body.add_child(_rt("[b][color=#ffd34f]%s[/color][/b]" % branch, 16))
		var st := Meta.node_state(meta_arch, id)
		var tag := ""
		match st:
			"unlocked": tag = "[color=#5be38c]已解锁[/color]"
			"buyable": tag = "[color=#ffd34f]%d 点[/color]" % int(n["cost"])
			"poor": tag = "[color=#a8a3cc]%d 点（还差 %d）[/color]" % [int(n["cost"]), int(n["cost"]) - int(meta_arch["memory"])]
			_: tag = "[color=#a8a3cc]需要先解锁「%s」[/color]" % str(Meta.NODES[str(n["req"])]["name"])
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 12)
		var l := _rt("[b]%s[/b]  %s\n[color=#a8a3cc]%s[/color]" % [n["name"], tag, n["desc"]], 14)
		l.custom_minimum_size = Vector2(640, 60)
		row.add_child(l)
		if st == "buyable":
			row.add_child(_btn("确认购买？" if meta_confirm == id else "购买", _meta_buy.bind(id), 110))
		elif st == "unlocked" and meta_new:
			var on: bool = (meta_arch["enabled"] as Array).has(id)
			row.add_child(_btn("本世：开启" if on else "本世：关闭", _meta_toggle.bind(id), 110))
		body.add_child(row)

func _meta_hall_page() -> void:
	var rc := Meta.records(meta_arch)
	if (meta_arch["hall"] as Array).is_empty():
		body.add_child(_rt("[color=#a8a3cc]名人堂还是空的。打完一世生涯，这里会留下它的结局。[/color]", 14))
		return
	var best: String = str(rc["best_ending"])
	var naked: String = str(rc["naked_best"])
	body.add_child(_rt("[b]纪录[/b]\n最好的结局：%s · 世界赛冠军最多 %d 个 · 一世里改写了 %d 条历史 · 裸开最好的结局：%s\n结局收集：%d / %d" % [
		_ending_title(best), int(rc["worlds_titles"]), int(rc["changed"]), _ending_title(naked) if naked != "" else "—", int(rc["endings_seen"]), Meta.ENDING_ORDER.size()], 15))
	var hall: Array = meta_arch["hall"]
	for i in range(hall.size() - 1, -1, -1):
		var e: Dictionary = hall[i]
		var nodes := []
		for id in e["nodes"]:
			nodes.append(str(Meta.NODES.get(id, {}).get("name", id)))
		body.add_child(_rt("[b]第 %d 世[/b]  [color=#ffd34f]%s[/color]  打到 S%d · 世界赛冠军 %d · 职业联赛冠军 %d · 次级联赛冠军 %d\n第四人：%s · 大熊：%s · 小鱼：%s · 改写历史 %d 条 · 前世记忆 +%d\n开局：%s" % [
			int(e["life"]), e["title"], int(e["seasons"]), int(e["worlds_titles"]), int(e["pro_titles"]), int(e["sec_titles"]),
			str(e["pick"]) if str(e["pick"]) != "" else "—", e["bear"], e["fish"], int(e["changed"]), int(e["points"]),
			"、".join(PackedStringArray(nodes)) if not nodes.is_empty() else "裸开"], 14))

func _ending_title(id: String) -> String:
	for e in Career.ENDINGS:
		if str(e["id"]) == id:
			return str(e["title"])
	return str(Career.BANKRUPT["title"]) if id == "bankrupt" else "—"

func _meta_settle_page() -> void:
	var r := meta_res
	var lines := []
	for l in r["lines"]:
		lines.append("%s    [color=#ffd34f]%s%d[/color]" % [l[0], "+" if int(l[1]) >= 0 else "", int(l[1])])
	body.add_child(_rt("[center][font_size=24]%s[/font_size]\n[color=#ffd34f]前世记忆 +%d[/color][/center]" % [r["ending_title"], int(r["total"])], 18))
	body.add_child(_rt("\n".join(PackedStringArray(lines)), 15))
	if not bool(r.get("claimed", true)):
		body.add_child(_rt("[color=#a8a3cc]这一世已经结算过了，不会重复加点。[/color]", 14))

## the arena drawing (floor, overlay) keeps the last frame until redrawn
func _redraw_world() -> void:
	vw.overlay.queue_redraw()
	vw.floor_layer.queue_redraw()

func hide() -> void:
	if root != null:
		root.visible = false

func _to_menu() -> void:
	meta_from_menu = false
	hide()
	mnu._show_menu()

## the start menu (界面改版 2a): 离开电脑 / 主菜单 / 放弃生涯 (the danger button already asked twice)
func _on_start_action(id: String) -> void:
	match id:
		"room": shell.set_device("room")
		"menu": _to_menu()
		"save": _open_save_popup()
		"abandon": new_season()

func new_season() -> void:
	if not season.is_empty() and Season.career_over(season):
		_meta_claim()            # a finished career is settled even when the page was skipped
	var arch := Meta.load_archive()
	if Meta.is_new(arch):        # the first career: no memory space yet
		_career_intro()
		return
	_open_meta(true)

func _next_season() -> void:
	if not Story.pending(season).is_empty():
		_set_tab("inbox")
		return
	if not season.has("window"):
		# D20 转会周: contracts run out and the rumours start; AI clubs sign only when the window closes
		Season.open_window(season)
		market_msg = ""
		_autosave()
		_open_app("market")
		return
	season = Season.next_season(season)
	view = "hub"
	phone_tab = "news"
	shell.set_device("room")

var save_ok := true

## D44 存档到槽位: a small window over the desktop with the 3 slots
var _save_popup: Control = null
func _open_save_popup() -> void:
	if season.is_empty():
		return
	_autosave()
	if _save_popup != null:
		_save_popup.queue_free()
	var shade := ColorRect.new()
	shade.color = Tok.a(Tok.BG0, 0.7)
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_STOP
	hd.ui_root.add_child(shade)
	_save_popup = shade
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	shade.add_child(center)
	var pn := Kit.panel("PanelFloat")
	pn.custom_minimum_size = Vector2(720, 0)
	center.add_child(pn)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", Tok.SP_12)
	pn.add_child(col)
	col.add_child(Kit.label("存档到槽位", "LabelTitle"))
	var hint := Kit.label("自动存档照常更新。槽位是这一刻的副本，之后可以在主菜单「读取存档」里接着这一刻玩。", "LabelT2")
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(hint)
	var note := Kit.label("", "LabelHint")
	var list := SaveSlotsT.new()
	list.setup("save", season, func(slot: String, ok: bool) -> void:
		note.text = ("已存到槽位 %s。" % slot) if ok else "没存上：写文件失败。")
	col.add_child(list)
	col.add_child(note)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_END
	col.add_child(row)
	row.add_child(Kit.button("关闭", "", _close_save_popup))

func _close_save_popup() -> void:
	if _save_popup != null:
		_save_popup.queue_free()
		_save_popup = null

func _autosave() -> void:
	save_ok = Save.save_season(season)
	# D45: the codex's 人物 page lists the people met in any life (kept in the memory archive, not in the career save)
	if bool(season.get("world", {}).get("fixed", false)):
		var arch := Meta.load_archive()
		if Meta.note_people(arch, season):
			Meta.save_archive(arch)

func _set_tab(t: String) -> void:
	if t == "training":
		t = "calendar"           # M3: training focus lives in the calendar
	tab = t
	view = "hub"
	if _is_phone_tab(t) and (shell.device == "phone" or _app_of(t) == ""):
		phone_tab = t
		shell.phone_show("app")          # (only redraws the lock / home screens while the phone is in hand)
		if shell.device != "phone":
			shell.set_device("phone")    # keeps phone_view = "app"; _on_device refreshes
			return
	else:
		pc_tab = t
		pc_app = _app_of(t)
		if shell.device != "pc":
			shell.set_device("pc")
			return
	refresh()

## the desktop app that holds a page ("" = none)
func _app_of(t: String) -> String:
	for a in PC_APPS:
		for pg in a[2]:
			if str(pg[0]) == t:
				return str(a[0])
	return ""

func _app_def(id: String) -> Array:
	for a in PC_APPS:
		if str(a[0]) == id:
			return a
	return []

func _open_app(id: String) -> void:
	pc_app = id
	view = "hub"
	var a := _app_def(id)
	pc_tab = str(a[2][0][0])
	tab = pc_tab
	if shell.device != "pc":
		shell.set_device("pc")
		return
	refresh()

func _close_app() -> void:
	if view == "series" or view == "pick" or view == "meta":
		return
	pc_app = ""
	refresh()

func _is_phone_tab(t: String) -> bool:
	for x in PHONE_TABS:
		if x[0] == t:
			return true
	return false

## the room's hotspots / a frame's close button
func _on_device(dev: String) -> void:
	if dev == "pc" and (_is_phone_tab(tab) or _app_of(tab) != pc_app):
		tab = pc_tab
		if _app_of(tab) != pc_app:
			pc_app = ""
	elif dev == "phone" and not _is_phone_tab(tab):
		tab = phone_tab
	if dev == "phone" and shell.phone_view == "" and not season.is_empty():
		shell.phone_show("lock" if not Story.pending(season).is_empty() else "home")
	if dev != "pc" and view == "series":
		view = "hub"
	refresh()

## point the page builders at a frame
func _use(f: Dictionary) -> void:
	title = f["title"]
	status = f["status"]
	tabs_box = f["tabs"]
	scroll = f["scroll"]
	body = f["body"]
	actions = f["actions"]

# ============================================================ helpers
func _clear(c: Node) -> void:
	for n in c.get_children():
		c.remove_child(n)
		n.queue_free()

func _rt(text: String, size := 15) -> RichTextLabel:
	var r := shp._rt(size)
	r.text = text
	r.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return r

func _btn(text: String, cb: Callable, w := 120.0) -> Button:
	var b := shp._small_btn(text, w)
	b.custom_minimum_size.y = 34
	b.pressed.connect(cb)
	return b

func _tname(tid: String) -> String:
	return Stories.team_name(season, tid)

func _tcol(tid: String) -> String:
	if tid == str(season["human"]):
		return "#ffd23f"
	return "#c8d8ff"

func _team_bb(tid: String) -> String:
	return "[color=%s]%s[/color]" % [_tcol(tid), _tname(tid)]

func _hero_name(hid: String) -> String:
	return str(HeroesDB.HEROES[hid]["short"]) if HeroesDB.HEROES.has(hid) else hid

func _map_name(mid: String) -> String:
	return str(Maps.MAPS[mid]["name"]) if Maps.MAPS.has(mid) else mid

func _stage_label() -> String:
	var lg: String = World.LEAGUE_NAMES.get(Season.human_league(season), "")
	var pre := "S%d %s · " % [int(season.get("no", 1)), lg]
	match str(season["phase"]):
		"regular": return pre + "常规赛 第 %d / %d 周" % [int(season["week"]) + 1, Season.n_weeks(season)]
		"playoffs": return pre + "季后赛 · %s" % ("半决赛" if (season["leagues"]["pro"]["playoffs"] as Array).size() == 1 else "总决赛")
		"promo": return pre + "升降级附加赛"
		"city": return "序章 · 城市赛 · %s" % ("半决赛" if (season["city"]["rounds"] as Array).size() == 1 else "决赛")
		"worlds": return "S%d 世界赛 · %s" % [int(season.get("no", 1)), Worlds.round_name(season)]
		"cup": return "S%d %s" % [int(season.get("no", 1)), Cup.round_name(season)]
	return pre + "赛季结束"

# ============================================================ refresh
func refresh() -> void:
	if root == null:
		return
	if view != "series" and bc != null:
		bc.hide_all()
	if view == "pick" or view == "series" or view == "meta":
		if shell.device != "pc":
			shell.device = "pc"
			shell.pc["root"].visible = true
			shell.phone["root"].visible = false
		_use(shell.pc)
	if view == "pick" or view == "meta":
		shell.show_window(true)
		shell.set_active_app("")
		_clear(tabs_box)
		_clear(shell.pc["task"])
		shell.pc["clock"].text = ""
		if view == "meta":
			refresh_meta()
		else:
			refresh_pick()
		return
	if season.is_empty():
		return
	_update_room()
	_update_taskbar()
	if Finance.bankrupt(season["world"]):
		if bc != null:
			bc.hide_all()
		_show_bankrupt()
		return
	var me: Dictionary = World.team(season["world"], str(season["human"]))
	if view == "series":
		shell.show_window(true)
		shell.set_active_app("league")
		_clear(tabs_box)
		title.text = "比赛"
		_clear(body)
		_clear(actions)
		_show_series()
		return
	if shell.device == "room":
		_autosave()
		_play_pending_scene()
		return
	var on_phone: bool = shell.device == "phone"
	_use(shell.phone if on_phone else shell.pc)
	if on_phone and not _is_phone_tab(tab):
		tab = phone_tab
	if on_phone and shell.phone_view != "app":
		_update_phone_screens()
		_autosave()
		_play_pending_scene()
		return
	if not on_phone:
		if pc_app == "":
			shell.show_window(false)
			_autosave()
			_play_pending_scene()
			return
		shell.show_window(true)
		if _app_of(tab) != pc_app:
			tab = str(_app_def(pc_app)[2][0][0])
		pc_tab = tab
		shell.set_active_app(pc_app)
		_app_tabs()
	title.text = _tab_name(tab) if on_phone else str(_app_def(pc_app)[1])
	_clear(body)
	_clear(actions)
	status.text = "" if on_phone else _stage_label()
	match tab:
		"schedule": _show_schedule()
		"calendar": _show_calendar()
		"chat": _show_inbox()
		"inbox": _show_inbox()
		"notes": _show_notes()
		"table": _show_table()
		"teams": _show_teams()
		"stats": _show_stats()
		"news": _show_news()
		"market": _show_market()
		"finance": _show_finance()
		"people": _show_people()
	_autosave()
	if tab == "schedule":
		_hub_actions()
	if on_phone:
		_update_phone_screens()
	_play_pending_scene()

func _tab_name(t: String) -> String:
	for x in PHONE_TABS:
		if x[0] == t:
			return str(x[1])
	for a in PC_APPS:
		for pg in a[2]:
			if str(pg[0]) == t:
				return str(pg[1])
	return t

## the page buttons of the open desktop app (only when it has more than one page)
func _app_tabs() -> void:
	_clear(tabs_box)
	var pages: Array = _app_def(pc_app)[2]
	if pages.size() < 2:
		return
	for pg in pages:
		var b := Kit.button(str(pg[1]), "ButtonTabOn" if str(pg[0]) == tab else "ButtonTab", _set_tab.bind(str(pg[0])))
		b.custom_minimum_size = Vector2(84, 32)
		tabs_box.add_child(b)

## the taskbar (界面改版 2a): tray = money, the bell (pending), the date and the one action that moves the story on;
## calendar messages become notifications (toast on the PC, banner elsewhere); new messages too
func _update_taskbar() -> void:
	var task: HBoxContainer = shell.pc["task"]
	_clear(task)
	var w: Dictionary = season["world"]
	var me: Dictionary = World.team(w, str(season["human"]))
	var today: String = Calendar.today_text(season)
	var pend_items: Array = Story.pending(season)
	var pend: int = pend_items.size()
	shell.set_tray(Finance.money(w), int(Finance.weekly_sheet(season)["net"]), pend, today)
	shell.set_start_info(str(me.get("name", "")), _stage_label(), "已自动存档" if save_ok else "存档失败：进度没有保存")
	chat_badge.text = str(pend)
	chat_badge.visible = pend > 0
	phone_badge.text = str(pend)
	phone_badge.visible = pend > 0
	var items := _pending_cards(pend_items)
	shell.set_pending(items)
	var hint := "从任务栏打开应用。"
	if pend > 0:
		hint = "有 %d 条消息等你处理（点右下角的铃铛，或打开飞讯）。" % pend
	elif str(season["phase"]) == "done":
		hint = "转会周：在「转会」里抢签自由身，处理完点任务栏的「结束转会周，开赛」。" if season.has("window") else "赛季结束了，点任务栏右侧的「进入休赛期 · 转会周」。"
	shell.set_desktop_info(today.split(" ")[0], _stage_label(), hint)
	# notifications: a calendar message (once), new pending messages
	if cal_msg != "" and cal_msg != _last_cal:
		shell.notify(cal_app if cal_app != "" else "cal", cal_msg, today, _open_app.bind(cal_app) if cal_app != "" else Callable())
	_last_cal = cal_msg
	if _last_pend >= 0 and pend > _last_pend and not items.is_empty():
		var nw: Dictionary = items[items.size() - 1]
		shell.notify("chat", str(nw["title"]), str(nw["body"]), nw["cb"])
	_last_pend = pend
	if view == "series" or in_match:
		return
	if pend > 0:
		task.add_child(_tray_btn("先回消息（%d）" % pend, _open_app.bind("chat"), true))
	elif Season.career_over(season):
		task.add_child(_tray_btn("生涯结算 ▶", _show_career_end, true))
	elif str(season["phase"]) == "done":
		task.add_child(_tray_btn("结束转会周，开赛 ▶" if season.has("window") else "进入休赛期 · 转会周 ▶", _next_season, true))
	elif Calendar.day(season) == Calendar.MATCH_DAY and not Season.human_series(season).is_empty() and not Series.done(Season.human_series(season)):
		task.add_child(_tray_btn("直接出结果", _quick_my_series, false))
		task.add_child(_tray_btn("比赛日：进入系列赛 ▶", _open_series.bind(Season.human_series(season)), true))
	else:
		var d1 := _tray_btn("下一天", _next_day, false)
		Kit.tip(d1, "只过一天")
		task.add_child(d1)
		var nx := _tray_btn("下一件事 ▶", _advance_cal, true)
		Kit.tip(nx, "一直过到有事需要你处理：比赛日、新的一周、新消息")
		task.add_child(nx)

func _tray_btn(text: String, cb: Callable, primary: bool) -> Button:
	var b := Kit.button(text, "ButtonPrimary" if primary else "ButtonText", cb)
	b.custom_minimum_size = Vector2(0, 36)
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return b

## pending story items as notification cards (飞讯 on the PC, 消息 on the phone): a scene plays, an event opens 消息
func _pending_cards(pend_items: Array) -> Array:
	var out := []
	for it in pend_items:
		var d: Dictionary = Story.describe(season, it)
		var who := ""
		for pid in d.get("cast", []):
			if str(pid) != "hero_pc":
				who = World.display_name(season["world"], str(pid))
				break
		var t: String = str(d.get("title", "")) if bool(d.get("scene", false)) else ("重要" if str(d.get("kind", "")) == "major" else "消息")
		var body: String = who if bool(d.get("scene", false)) else str(d.get("text", "")).split("\n")[0]
		var cb: Callable = _play_scene.bind(it) if bool(d.get("scene", false)) else _open_messages
		out.append({"app": "chat", "title": t, "body": body, "cb": cb})
	return out

func _open_messages() -> void:
	if shell.device == "phone":
		_set_tab("inbox")
	else:
		_open_app("chat")

## the phone's lock screen (pending messages) and home widget (today, the next match)
func _update_phone_screens() -> void:
	var today: String = Calendar.today_text(season)
	shell.set_phone_status(today, clampi(100 - Calendar.day(season) * 12, 5, 100))
	shell.set_phone_lock(_pending_cards(Story.pending(season)))
	var hs: Dictionary = Season.human_series(season)
	var main := _stage_label()
	var sub := "今天没有安排。"
	if not hs.is_empty() and not Series.done(hs):
		var opp: String = str(hs["b"]) if str(hs["a"]) == str(season["human"]) else str(hs["a"])
		sub = "下一场：对 %s（BO%d），%s" % [_tname(opp), int(hs.get("best_of", 3)), str(Calendar.date(season, Calendar.week_index(season), Calendar.MATCH_DAY)["text"])]
	elif str(season["phase"]) == "done":
		sub = "赛季结束了。"
	shell.set_phone_home("星火 · " + today, main, sub)

## the task bar's advance: days pass until something needs the player
func _advance_cal() -> void:
	var r: String = Calendar.advance(season)
	cal_app = {"match": "league", "week": "cal", "messages": "chat"}.get(r, "")
	match r:
		"match": cal_msg = "今天是比赛日。"
		"week": cal_msg = "新的一周开始了，安排一下日程吧。"
		"messages": cal_msg = "周末到了，群里在约安排。" if str(Weekend.state(season)["state"]) == "offered" else "有新消息。"
		"done": cal_msg = "赛季结束了。"
		_: cal_msg = ""
	if r == "week":
		pc_app = "cal" if shell.device == "pc" else pc_app
		tab = "calendar" if shell.device == "pc" else tab
	_autosave()
	refresh()

## one day only
func _next_day() -> void:
	var r: String = Calendar.step(season)
	cal_app = {"match": "league", "week": "cal", "messages": "chat"}.get(r, "")
	cal_msg = {"match": "今天是比赛日。", "week": "新的一周开始了，安排一下日程吧。", "done": "赛季结束了。", "messages": "周末到了，群里在约安排。"}.get(r, "")
	_autosave()
	refresh()

func _quick_my_series() -> void:
	var hs: Dictionary = Season.human_series(season)
	if hs.is_empty() or Series.done(hs):
		return
	Training.commit_human(season)
	var rng := Season.rng_of(season)
	Series.quick_play(hs, season, rng)
	Season.save_rng(season, rng)
	Season.finish_series(season, hs)
	cal_app = "league"
	cal_msg = "比赛结果：%s %d:%d" % [_tname(str(hs["winner"])), maxi(int(hs["score"][0]), int(hs["score"][1])), mini(int(hs["score"][0]), int(hs["score"][1]))]
	_autosave()
	refresh()

func _process(_d: float) -> void:
	if bc != null:
		bc.tick(_d)
	if skip_btn == null:
		return
	skip_btn.visible = in_match and gm.state == C.S.PLAY and gm.autopilot

## a league map the player is only watching: stop it and take the instant result
func _skip_live_map() -> void:
	if not in_match or not gm.autopilot:
		return
	skip_btn.visible = false
	on_match_done(true)

## the room: club, week, money; and what to do next
func _update_room() -> void:
	var w: Dictionary = season["world"]
	var me: Dictionary = World.team(w, str(season["human"]))
	var sh: Dictionary = Finance.weekly_sheet(season)
	var money: int = Finance.money(w)
	var info := "[b][color=#ffd34f]%s[/color][/b]\n%s\n资金 [color=%s]%d[/color]（每周 %+d）\n%s" % [me.get("name", ""), _stage_label(),
		"#6aff8a" if money >= 0 else "#ff6a6a", money, int(sh["net"]), Market.window_text(season)]
	var pend: int = Story.pending(season).size()
	var hint := "点电脑处理俱乐部事务、打比赛；点手机看消息和笔记。"
	if pend > 0:
		hint = "手机上有 %d 条消息等你处理。" % pend
	elif str(season["phase"]) == "done":
		hint = "赛季结束了。打开电脑进入下一赛季。"
	shell.set_room_info(info, hint, pend)

## story scenes with a picture, and the weekend's cards and mini-game rounds (auto), start by themselves; the other
## phone chats wait in 消息
func _play_pending_scene() -> void:
	if shell.playing() or view != "hub" or prologue_stage != 0:
		return
	for it in Story.pending(season):
		var d: Dictionary = Story.describe(season, it)
		if bool(d.get("scene", false)) and (str(d.get("show", "cg")) == "cg" or bool(d.get("auto", false))):
			_play_scene(it)
			return

## the Sunday cell of the calendar: rest day, or the weekend's state
func _sunday_text() -> String:
	var wk: Dictionary = Weekend.state(season)
	if not Weekend.due(season):
		return "[color=#a8a3cc]休息日[/color]"
	match str(wk["state"]):
		"offered": return "[color=#ffd34f][b]周末[/b][/color]\n群里在约，\n等你选"
		"done":
			var pk: String = str(wk["picked"])
			return "[color=#5be38c][b]周末[/b][/color]\n" + ("宅着休息" if pk == "rest" else str(Weekend.DB.EVENTS.get(pk, {}).get("title", "")))
	return "[color=#ffd34f][b]周末[/b][/color]\n比赛后有安排" if not Weekend.is_prep(season) else "[color=#ffd34f][b]备战周末[/b][/color]\n比赛后有安排"

func _play_scene(it: Dictionary) -> void:
	shell.play_scene(Story.describe(season, it), _scene_choice.bind(int(it["uid"])), refresh, shell.device == "pc")

func _scene_choice(ch: int, uid: int) -> Array:
	var rep: Array = Story.resolve(season, uid, ch)
	_autosave()
	return rep

func _show_bankrupt() -> void:
	if shell.device != "pc":
		shell.device = "pc"
		shell.pc["root"].visible = true
		shell.phone["root"].visible = false
	_use(shell.pc)
	shell.show_window(true)
	_clear(tabs_box)
	_clear(body)
	_clear(actions)
	title.text = "星火 · 破产"
	status.text = "连续 %d 周发不出工资，俱乐部宣告破产。这一世的故事到这里结束了。" % Finance.CRISIS_WEEKS
	_career_body()

## 生涯结算 (M4-1): the ending, every season, the totals, the people
func _show_career_end() -> void:
	if not Story.pending(season).is_empty():
		_set_tab("inbox")
		return
	if shell.device != "pc":
		shell.device = "pc"
		shell.pc["root"].visible = true
		shell.phone["root"].visible = false
	_use(shell.pc)
	shell.show_window(true)
	_clear(tabs_box)
	_clear(body)
	_clear(actions)
	title.text = "生涯结算"
	status.text = "S%d 结束。这一世的生涯走到了终点。" % int(season["no"])
	_career_body()

func _career_body() -> void:
	var end: Dictionary = Career.ending(season)
	body.add_child(_rt("[center][color=#ffd34f][font_size=24]%s[/font_size][/color]\n[color=#a8a3cc]%s[/color][/center]" % [end["title"], end["text"]], 16))
	var tt: Dictionary = Career.totals(season)
	body.add_child(_rt("[b]战绩[/b]   世界赛冠军 %d · 世界赛 %d 次 · 职业联赛冠军 %d · 次级联赛冠军 %d · 职业联赛 %d 个赛季" % [
		int(tt["worlds_titles"]), int(tt["worlds_apps"]), int(tt["pro_titles"]), int(tt["sec_titles"]), int(tt["pro_seasons"])], 16))
	var lines := []
	for r in Career.seasons(season):
		lines.append(Career.season_line(r))
	body.add_child(_rt("[b]逐季[/b]\n" + "\n".join(PackedStringArray(lines)), 15))
	body.add_child(_rt("[b]人物志[/b]", 16))
	for pid in Scenes.shown_people(season):
		body.add_child(_rt("\n".join(PackedStringArray(Scenes.person_log(season, str(pid)))), 14))
	# M4-6: where the people of the story ended up (events_db ENDINGS, judged now)
	var ends: Dictionary = Story.endings(season)
	var el := []
	for pid in ends:
		el.append("%s：%s" % [World.display_name(season["world"], str(pid)), str(ends[pid])])
	if not el.is_empty():
		body.add_child(_rt("[b]他们的结局[/b]\n[color=#edebff]" + "　".join(PackedStringArray(el)) + "[/color]", 14))
	actions.add_child(_btn("进入记忆空间", _open_meta_end, 150))
	actions.add_child(_btn("开始新生涯", new_season, 150))
	actions.add_child(_btn("返回主菜单", _to_menu, 150))

## 联赛 · 赛程: what this round looks like; time itself moves on the task bar (日历)
func _hub_actions() -> void:
	if not save_ok:
		status.text += "  · 存档失败"
	if str(season["phase"]) == "done":
		var up: bool = (season["moves"]["up"] as Array).has(str(season["human"]))
		var down: bool = (season["moves"]["down"] as Array).has(str(season["human"]))
		var wp: String = Worlds.human_place(season)
		status.text = "S%d 结束。%s%s 查看新闻里的赛季奖项，然后在任务栏进入休赛期：选手会成长、老将会退役、合同到期的人成为自由身，转会周里可以抢先签人。" % [int(season["no"]),
			"我们升入了职业联赛！" if up else ("我们降入了次级联赛……" if down else ""), ("世界赛：%s。" % wp) if wp != "" else ""]
		if season.has("window"):
			status.text = "S%d 休赛期 · 转会周。打开「转会」看业内传闻、签自由身；处理完在任务栏点「结束转会周，开赛」。" % int(season["no"])
		if Season.career_over(season):
			status.text = "S%d 结束，这一世的生涯走到了终点。在任务栏打开「生涯结算」。" % int(season["no"])
		return
	var hs: Dictionary = Season.human_series(season)
	var match_day: bool = Calendar.day(season) >= Calendar.MATCH_DAY
	var when: String = str(Calendar.date(season, Calendar.week_index(season), Calendar.MATCH_DAY)["text"])
	if not hs.is_empty() and not Series.done(hs):
		var opp: String = str(hs["b"]) if str(hs["a"]) == str(season["human"]) else str(hs["a"])
		var bo := "（BO%d）" % int(hs.get("best_of", 3))
		status.text = ("今天是比赛日，对手：%s" + bo + "。" if match_day else "本周比赛：%s 对 %s" + bo + "。在日历里安排比赛前的日程。") % ([_tname(opp)] if match_day else [when, _tname(opp)])
		if match_day:
			actions.add_child(_btn("进入我的系列赛", _open_series.bind(hs), 170))
	elif Season.stage_done(season):
		status.text = "本轮所有比赛已经结束。"
	elif not hs.is_empty():
		var won: bool = str(hs["winner"]) == str(season["human"])
		status.text = "我方本轮比赛已结束（%s %d:%d）。其他比赛可以逐场观战，也可以直接出结果。" % [
			"胜" if won else "负", maxi(int(hs["score"][0]), int(hs["score"][1])) if won else mini(int(hs["score"][0]), int(hs["score"][1])),
			mini(int(hs["score"][0]), int(hs["score"][1])) if won else maxi(int(hs["score"][0]), int(hs["score"][1]))]
	else:
		status.text = "我方本轮没有比赛（已被淘汰）。比赛日在 %s。" % when
	if match_day and not Season.stage_done(season):
		actions.add_child(_btn("其他比赛直接出结果", _skip_others, 190))
	actions.add_child(_btn("模拟到赛季结束", _sim_to_end, 170))

## 日历 · 日程: this week day by day (team activity, single players' days off), training focus, the coming fixtures
func _show_calendar() -> void:
	var w: Dictionary = season["world"]
	if str(season["phase"]) == "done":
		body.add_child(_rt("[b]休赛期[/b]\n[color=#a8a3cc]赛季已经结束。%s[/color]" % ("现在是转会周：在「转会」里签人，处理完在任务栏点「结束转会周，开赛」。" if season.has("window") else "处理完续约后，在任务栏进入休赛期 · 转会周。"), 16))
		return
	var c: Dictionary = Calendar.ensure(season)
	var today: int = int(c["day"])
	var wk: int = Calendar.week_index(season)
	var ids: Array = World.team(w, str(season["human"]))["players"]
	var hs: Dictionary = Season.human_series(season)
	var opp := ""
	if not hs.is_empty():
		opp = str(hs["b"]) if str(hs["a"]) == str(season["human"]) else str(hs["a"])
	status.text = "%s    今天：%s" % [_stage_label(), Calendar.today_text(season)]
	var grid := GridContainer.new()
	grid.columns = 8
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 6)
	grid.add_child(_cell("", 96))
	for d in 7:
		var dt: Dictionary = Calendar.date(season, wk, d)
		var col := "#ffd23f" if d == today else ("#6a7090" if d < today else "#c8d8ff")
		grid.add_child(_cell("[color=%s][b]%s[/b]\n%d/%d[/color]" % [col, Calendar.DAY_NAMES[d], int(dt["m"]), int(dt["d"])], 104))
	# the team's day
	grid.add_child(_cell("[b]全队[/b]", 96))
	for d in 7:
		if d == Calendar.MATCH_DAY:
			var mt := "[color=#ff8a5b][b]比赛日[/b][/color]\n%s" % ("vs " + _tname(opp) if opp != "" else "无比赛")
			if not hs.is_empty() and Series.done(hs):
				mt += "\n%d:%d" % [int(hs["score"][0]), int(hs["score"][1])]
			grid.add_child(_cell(mt, 104))
		elif d == Calendar.FREE_DAY:
			grid.add_child(_cell(_sunday_text(), 104))
		elif d < today:
			grid.add_child(_cell("[color=#6b6790]%s ✓[/color]" % Calendar.ACTS[Calendar.activity(season, d)]["name"], 104))
		else:
			var ob := OptionButton.new()
			ob.custom_minimum_size = Vector2(104, 34)
			for i in Calendar.ACT_ORDER.size():
				ob.add_item(str(Calendar.ACTS[Calendar.ACT_ORDER[i]]["name"]))
				if Calendar.ACT_ORDER[i] == Calendar.activity(season, d):
					ob.select(i)
			ob.item_selected.connect(_set_day_act.bind(d))
			grid.add_child(ob)
	# single players: a day off instead of the team activity
	for pid in ids:
		var p: Dictionary = w["players"][pid]
		var f: float = float(p.get("fatigue", 0.0))
		grid.add_child(_cell("[color=%s]%s[/color]\n[color=%s]疲劳 %d[/color]" % [ROLE_COL[p["role"]], p["name"], "#6aff8a" if f < 40.0 else ("#ffd23f" if f < 70.0 else "#ff6a6a"), int(f)], 96))
		for d in 7:
			if d >= Calendar.WORK_DAYS:
				grid.add_child(_cell("", 104))
				continue
			var off: bool = Calendar.is_off(season, str(pid), d)
			var lab: String = "休息" if off else "随队"
			if d < today:
				grid.add_child(_cell("[color=#6b6790]%s[/color]" % lab, 104))
			else:
				var b := _btn(lab, _toggle_off.bind(str(pid), d), 104)
				if off:
					b.add_theme_color_override("font_color", Tok.SUPPORT)
				grid.add_child(b)
	body.add_child(grid)
	var legend := "[color=#a8a3cc]"
	for a in Calendar.ACT_ORDER:
		legend += "[b]%s[/b]：%s    " % [Calendar.ACTS[a]["name"], Calendar.ACTS[a]["desc"]]
	body.add_child(_rt(legend + "\n疲劳 ≥ 70 比赛时能力 -1，≥ 90 时 -2；单独给某人放假，他当天休息（疲劳 -12）。[/color]", 12))
	# training focus (applied on every training day)
	body.add_child(_rt("[b]训练重点[/b]  [color=#a8a3cc]训练日里每人按自己的重点练；擅长英雄（★）熟练度成长 ×2[/color]", 16))
	for pid in ids:
		var p: Dictionary = w["players"][pid]
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		var attrs := []
		for k in Profiles.ATTRS:
			attrs.append("%s %d" % [Profiles.ATTR_NAMES[k], int(p["attrs"][k])])
		var l := _rt("[color=%s]%s[/color] [b]%s[/b]  能力 %.1f  [color=#a8a3cc]%s[/color]" % [ROLE_COL[p["role"]], HeroesDB.ROLE_NAMES[p["role"]], p["name"],
			World.rating(p), "  ".join(PackedStringArray(attrs))], 13)
		l.custom_minimum_size = Vector2(600, 0)
		row.add_child(l)
		var ob2 := OptionButton.new()
		ob2.custom_minimum_size = Vector2(260, 32)
		ob2.add_item("自动安排")
		ob2.set_item_metadata(0, "")
		var cur_plan: String = Training.plan_of(season, str(pid))
		var opts: Array = Training.options(p)
		var sel := 0
		var n := 1
		for o in opts:
			if str(o[0]) == "rest":
				continue
			ob2.add_item(str(o[1]))
			ob2.set_item_metadata(n, str(o[0]))
			if str(o[0]) == cur_plan:
				sel = n
			n += 1
		ob2.select(sel)
		ob2.item_selected.connect(_set_focus.bind(str(pid), ob2))
		row.add_child(ob2)
		body.add_child(row)
	# this week so far, and the coming fixtures
	var txt := "\n[b]本周记录[/b]\n"
	for e in c["log"]:
		txt += "[color=#edebff]%s[/color]\n" % str(e["text"])
	if (c["log"] as Array).is_empty():
		txt += "[color=#a8a3cc]（还没有）[/color]\n"
	txt += "\n[b]接下来的比赛[/b]\n"
	var n_up := 0
	for fx in Calendar.fixtures(season):
		if int(fx["week"]) < wk or n_up >= 5:
			continue
		n_up += 1
		txt += "%s  对 %s\n" % [fx["date"], _team_bb(str(fx["opp"]))]
	txt += "[color=#a8a3cc]常规赛之后：季后赛半决赛、总决赛、升降级附加赛，各占一周。[/color]"
	body.add_child(_rt(txt, 14))

func _cell(bb: String, w: float) -> RichTextLabel:
	var r := _rt(bb, 12)
	r.custom_minimum_size = Vector2(w, 34)
	r.size_flags_horizontal = Control.SIZE_FILL
	return r

func _set_day_act(idx: int, d: int) -> void:
	Calendar.set_activity(season, d, str(Calendar.ACT_ORDER[idx]))
	_autosave()
	refresh()

func _toggle_off(pid: String, d: int) -> void:
	Calendar.toggle_off(season, pid, d)
	_autosave()
	refresh()

func _set_focus(idx: int, pid: String, ob: OptionButton) -> void:
	Training.set_plan(season, pid, str(ob.get_item_metadata(idx)))
	_autosave()

# ------------------------------------------------------------ hub tabs
func _series_line(s: Dictionary) -> String:
	var sc := ""
	if Series.done(s) or (s["maps"] as Array).size() > 0:
		sc = "  [b]%d : %d[/b]" % [int(s["score"][0]), int(s["score"][1])]
	var kind: String = str({"regular": "", "semi": "半决赛  ", "final": "总决赛  ", "promo": "升降级附加赛  ", "group": "小组赛 BO1  ", "cup": ""}.get(str(s["kind"]), ""))
	return "%s%s  vs  %s%s" % [kind, _team_bb(str(s["a"])), _team_bb(str(s["b"])), sc]

func _show_schedule() -> void:
	var cur_list: Array = Season.current_series(season)
	body.add_child(_rt("[b]%s[/b]" % _stage_label(), 17))
	var last_lg := ""
	for s in cur_list:
		if str(s.get("league", "")) != last_lg:
			last_lg = str(s.get("league", ""))
			body.add_child(_rt("[color=#6fa8ff]%s[/color]" % {"city": "城市赛", "worlds": "世界赛", "cup": "联赛杯"}.get(last_lg, World.LEAGUE_NAMES.get(last_lg, "升降级附加赛")), 15))
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		var l := _rt(_series_line(s), 16)
		l.custom_minimum_size.x = 520
		l.size_flags_horizontal = Control.SIZE_FILL
		row.add_child(l)
		if not Series.done(s) and Calendar.day(season) < Calendar.MATCH_DAY:
			row.add_child(_rt("[color=#a8a3cc]%s 开赛[/color]" % str(Calendar.date(season, Calendar.week_index(season), Calendar.MATCH_DAY)["text"]), 14))
		elif not Series.done(s):
			var mine: bool = str(s["a"]) == str(season["human"]) or str(s["b"]) == str(season["human"])
			if mine:
				row.add_child(_btn("进入", _open_series.bind(s), 90))
			else:
				row.add_child(_btn("观战", _open_series.bind(s), 90))
				row.add_child(_btn("直接出结果", _skip_one.bind(s), 120))
		else:
			row.add_child(_btn("详情", _open_series.bind(s), 90))
		body.add_child(row)
	# finished weeks (most recent first)
	var txt := "\n[b]已完成的比赛[/b]\n"
	var done: Array = season["done"].duplicate()
	done.reverse()
	if done.is_empty():
		txt += "[color=#a8a3cc]暂无[/color]\n"
	for s in done.slice(0, 24):
		var is_cup: bool = str(s.get("league", "")) == "cup"
		var wk: String = "第 %d 周" % (int(s["week"]) + 1) if str(s["kind"]) == "regular" else ("决赛" if str(s.get("league", "")) == "city" and str(s["kind"]) == "final" else (Cup.ROUND_NAMES[int(s.get("round", 0))] if is_cup else "季后赛"))
		txt += "[color=#a8a3cc]%s %s[/color]   %s\n" % ["城市" if str(s.get("league", "")) == "city" else ("联赛杯" if is_cup else World.LEAGUE_NAMES.get(str(s.get("league", "")), "附加赛").left(2)), wk, _series_line(s)]
	body.add_child(_rt(txt, 14))
	# the rest of the regular season
	if str(season["phase"]) == "regular":
		var t2 := "\n[b]后续赛程（我方）[/b]\n"
		var my_weeks: Array = season["leagues"][Season.human_league(season)]["weeks"]
		for w in range(int(season["week"]) + 1, my_weeks.size()):
			for s in my_weeks[w]:
				if str(s["a"]) == str(season["human"]) or str(s["b"]) == str(season["human"]):
					t2 += "第 %d 周   %s\n" % [w + 1, _series_line(s)]
		body.add_child(_rt(t2, 14))

## 联赛杯 (M4-3): the bracket, round by round
func _show_cup() -> void:
	var C: Dictionary = season["cup"]
	var txt := "[b]S%d 联赛杯[/b]（16 队单败淘汰：第一轮职业联赛对次级联赛；16 强、8 强 BO1，半决赛、决赛 BO3）\n" % int(season["no"])
	for r in (C["rounds"] as Array).size():
		txt += "\n[color=#6fa8ff]%s[/color]\n" % Cup.ROUND_NAMES[r]
		for s in C["rounds"][r]:
			var res := ""
			if str(s.get("winner", "")) != "":
				res = "   [color=#5be38c]%s 晋级[/color]  %d : %d" % [_team_bb(str(s["winner"])), int(s["score"][0]), int(s["score"][1])]
			txt += "%s vs %s%s\n" % [_team_bb(str(s["a"])), _team_bb(str(s["b"])), res]
	if str(C["champion"]) != "":
		txt += "\n[b]冠军：%s[/b]   亚军：%s\n" % [_team_bb(str(C["champion"])), _team_bb(str(C["runner"]))]
	var hp := Cup.human_place(season)
	if hp != "":
		txt += "[color=#ffd34f]星火：%s[/color]\n" % hp
	body.add_child(_rt(txt, 14))

func _show_city_bracket() -> void:
	var cy: Dictionary = season["city"]
	var txt := "[b]城市赛对阵[/b]（单败淘汰，半决赛 + 决赛，都是 BO3）\n"
	var names := ["半决赛", "决赛"]
	for r in (cy["rounds"] as Array).size():
		txt += "\n[color=#6fa8ff]%s[/color]\n" % names[r]
		for s in cy["rounds"][r]:
			var res := ""
			if str(s.get("winner", "")) != "":
				res = "   [color=#5be38c]%s 晋级[/color]  %d : %d" % [_team_bb(str(s["winner"])), int(s["score"][0]), int(s["score"][1])]
			txt += "%s vs %s%s\n" % [_team_bb(str(s["a"])), _team_bb(str(s["b"])), res]
	txt += "\n[color=#a8a3cc]城市赛是重生后的第一个目标：冠军有奖金和名声。无论结果如何，之后都会进入次级联赛。[/color]"
	body.add_child(_rt(txt, 16))

func _show_worlds() -> void:
	var W: Dictionary = season["worlds"]
	var txt := "[b]S%d 世界赛[/b]（8 队：两组单循环 BO1，各组前两名进入 BO3 半决赛和总决赛）\n" % int(season["no"])
	for g in 2:
		txt += "\n[color=#6fa8ff]%s 组[/color]\n[table=4]" % "AB"[g]
		for h in ["战队", "赛区", "胜-负", ""]:
			txt += "[cell][color=#a8a3cc]%s[/color]   [/cell]" % h
		var k := 0
		for r in Worlds.group_table(season, g):
			k += 1
			txt += "[cell]%s   [/cell][cell]%s   [/cell][cell]%d-%d   [/cell][cell]%s[/cell]" % [_wname(str(r["id"])), Worlds.region_of(str(r["id"])), int(r["w"]), int(r["l"]),
				"[color=#5be38c]晋级[/color]" if k <= 2 and Worlds.round_no(season) >= 4 else ""]
		txt += "[/table]\n"
	for r in range(3, (W["rounds"] as Array).size()):
		txt += "\n[color=#6fa8ff]%s[/color]\n" % Worlds.ROUND_NAMES[r]
		for s in W["rounds"][r]:
			var res := ""
			if Series.done(s):
				res = "   [color=#5be38c]%s 胜[/color]  %d : %d" % [_wname(str(s["winner"])), int(s["score"][0]), int(s["score"][1])]
			txt += "%s vs %s%s\n" % [_wname(str(s["a"])), _wname(str(s["b"])), res]
	if str(W["champion"]) != "":
		txt += "\n[b]冠军：%s[/b]   亚军：%s\n" % [_wname(str(W["champion"])), _wname(str(W["runner"]))]
	var hp := Worlds.human_place(season)
	if hp != "":
		txt += "[color=#ffd34f]星火：%s[/color]\n" % hp
	body.add_child(_rt(txt, 14))

func _wname(tid: String) -> String:
	var col := "#ffd23f" if tid == str(season["human"]) else ("#e8e8f0" if not Worlds.INTL.has(tid) else "#c8b8ff")
	return "[color=%s]%s[/color]" % [col, Worlds.name_of(season, tid)]

func _show_table() -> void:
	if str(season["phase"]) == "city":
		_show_city_bracket()
		return
	if str(season["phase"]) == "worlds":
		_show_worlds()
		return
	if str(season["phase"]) == "cup":
		_show_cup()
		return
	for lg in Season.LEAGUES:
		var txt := "[b]%s积分榜[/b]（系列赛胜负 → 小分差；前四名进入季后赛；%s）\n[table=6]" % [World.LEAGUE_NAMES[lg],
			"第 8 名降级、第 7 名打升降级附加赛" if lg == "pro" else "冠军升级、亚军打升降级附加赛"]
		for h in ["排名", "战队", "胜-负", "小分", "近况", "平均能力"]:
			txt += "[cell][color=#a8a3cc]%s[/color]   [/cell]" % h
		var i := 1
		for r in Season.standings(season, lg):
			var form := ""
			for w in (r["form"] as Array).slice(maxi(0, (r["form"] as Array).size() - 5)):
				form += "[color=#5be38c]胜[/color]" if w else "[color=#ff5a6a]负[/color]"
			txt += "[cell]%d%s   [/cell][cell]%s   [/cell][cell]%d-%d   [/cell][cell]%d-%d   [/cell][cell]%s   [/cell][cell]%.1f[/cell]" % [
				i, (" ★" if i <= 4 else ""), _team_bb(str(r["id"])), r["w"], r["l"], r["mw"], r["ml"], form, Stories.team_rating(season, str(r["id"]))]
			i += 1
		txt += "[/table]\n"
		body.add_child(_rt(txt, 14))
	if Cup.has(season):
		_show_cup()
	if season.has("worlds"):
		_show_worlds()
	var hist: Array = season.get("history", [])
	if not hist.is_empty():
		var t2 := "[b]历届冠军[/b]\n"
		for h in hist:
			t2 += "S%d  职业联赛 %s   次级联赛 %s%s\n" % [int(h["no"]), _team_bb(str(h["champions"]["pro"])), _team_bb(str(h["champions"]["sec"])),
				("   世界赛 [color=#ffd34f]%s[/color]" % str(h["worlds"]["names"].get(str(h["worlds"]["champion"]), ""))) if h.has("worlds") else ""]
		body.add_child(_rt(t2, 14))

func _show_teams() -> void:
	var order: Array = [str(season["human"])]
	for lg in [Season.human_league(season), "pro", "sec"]:
		for tid in season["leagues"][lg]["teams"]:
			if not order.has(str(tid)):
				order.append(str(tid))
	for tid in order:
		var t := World.team(season["world"], tid)
		var coach: String = str(t.get("coach", ""))
		var txt := "[b]%s[/b]  [color=#a8a3cc]%s · 平均能力 %.1f%s[/color]\n" % [_team_bb(tid), World.LEAGUE_NAMES.get(str(t["league"]), ""),
			Stories.team_rating(season, tid), ("  · 主教练 " + Coach.line(season["world"], coach)) if coach != "" else "  · 没有主教练"]
		var mine: bool = tid == str(season["human"])
		if mine:
			txt += _coach_card(tid)
		for pid in t["players"]:
			var p: Dictionary = season["world"]["players"][pid]
			var pool := []
			var heroes: Array = (p["prof"] as Dictionary).keys()
			heroes.sort_custom(func(x, y): return float(p["prof"][x]) > float(p["prof"][y]))
			for hid in heroes.slice(0, 4):
				var star := "★" if (p["sig"] as Dictionary).has(hid) else ""
				pool.append("%s%s %s" % [star, _hero_name(hid), Profiles.stage(p, hid)[1]])
			var attrs := []
			for k in Profiles.ATTRS:
				attrs.append("%s %d" % [Profiles.ATTR_NAMES[k], int(p["attrs"][k])])
			var traits := []
			for tr in p.get("traits", []):
				traits.append(World.TRAITS.get(tr, tr))
			var langs := []
			for l in p.get("langs", {}):
				langs.append("%s %d" % [Cast.LANG_NAMES.get(l, l), int(p["langs"][l])])
			var extra := ""
			if mine:
				extra = "      心情 %s   状态 %s   疲劳 %d   来队 %d 周\n" % [_mood(float(p.get("sat", 70.0))), _form_txt(float(p.get("form", 0.0))), int(p.get("fatigue", 0.0)), int(p.get("wt", 0))]
			txt += "  [color=%s]%s[/color] [b]%s[/b]%s %s %d 岁 %s  能力 %.1f   [color=#a8a3cc]%s[/color]\n      英雄池：%s%s   [color=#a8a3cc]语言：%s[/color]\n%s" % [
				ROLE_COL[p["role"]], HeroesDB.ROLE_NAMES[p["role"]], p["name"], ("「%s」" % str(p.get("tagline", ""))) if str(p.get("tagline", "")) != "" else "",
				"♀" if str(p["gender"]) == "f" else "♂", int(p["age"]), Cast.NATION_NAMES.get(p["nation"], p["nation"]), World.rating(p), "  ".join(PackedStringArray(attrs)),
				"、".join(PackedStringArray(pool)), ("    特质：" + "、".join(PackedStringArray(traits))) if not traits.is_empty() else "", "、".join(PackedStringArray(langs)), extra]
		body.add_child(_rt(txt, 14))

func _mood(v: float) -> String:
	return "[color=#5be38c]满意[/color]" if v >= 65.0 else ("[color=#ffd34f]一般[/color]" if v >= 40.0 else "[color=#ff5a6a]不满[/color]")

func _form_txt(v: float) -> String:
	return "[color=#ff8a5b]火热[/color]" if v >= 1.0 else ("[color=#6fa8ff]低迷[/color]" if v <= -1.0 else "正常")

## 消息 (phone): story scenes (chats and pictures), choices waiting for the player, and what happened so far
func _show_inbox() -> void:
	var pend: Array = Story.pending(season)
	if pend.is_empty():
		body.add_child(_rt("[color=#a8a3cc]没有待处理的消息。[/color]", 14))
	for it in pend:
		var d: Dictionary = Story.describe(season, it)
		if bool(d.get("scene", false)):
			var who := ""
			for pid in d.get("cast", []):
				if str(pid) != "hero_pc":
					who = World.display_name(season["world"], str(pid))
					break
			body.add_child(_rt("[color=#ffd34f]%s[/color]  [b]%s[/b]  [color=#a8a3cc]%s[/color]" % ["对话" if str(d["show"]) == "phone" else "剧情", str(d["title"]), who], 15))
			body.add_child(_btn("打开", _play_scene.bind(it), 380))
			continue
		body.add_child(_rt("[color=%s]%s[/color]  %s" % ["#ffd23f" if str(d["kind"]) == "major" else "#8ad8ff", "重要" if str(d["kind"]) == "major" else "消息", str(d["text"])], 15))
		for i in (d["choices"] as Array).size():
			var avail: bool = bool((d.get("avail", []) as Array)[i]) if (d.get("avail", []) as Array).size() > i else true
			if avail:
				body.add_child(_btn(str(d["choices"][i]), _choose_event.bind(int(it["uid"]), i), 380))
	var log: Array = Story.state(season)["log"]
	if not log.is_empty():
		var txt := "\n[b]最近发生的事[/b]\n"
		var rows: Array = log.slice(maxi(0, log.size() - 20))
		rows.reverse()
		for e in rows:
			txt += "[color=#a8a3cc]S%d 第 %d 周[/color]  %s\n" % [int(e["s"]), int(e["w"]), str(e["text"])]
		body.add_child(_rt(txt, 12))

## 人物 (phone): where the people of the story stand, what they remember
func _show_people() -> void:
	body.add_child(_rt("[color=#a8a3cc]他们现在走到了哪一步，又记得哪些事。[/color]", 12))
	for pid in Scenes.shown_people(season):
		var lines: Array = Scenes.person_log(season, str(pid), false)
		var txt := "[b][color=#ffd34f]%s[/color][/b]\n" % str(lines[0])
		for k in range(1, lines.size()):
			txt += "[color=#edebff]%s[/color]\n" % str(lines[k]).strip_edges()
		body.add_child(_rt(txt, 14))

## 财务 (PC): balance, the weekly sheet, loans, the ledger
func _show_finance() -> void:
	var w: Dictionary = season["world"]
	var c: Dictionary = Finance.club(w)
	var sh: Dictionary = Finance.weekly_sheet(season)
	var money: int = Finance.money(w)
	var txt := "[b]账户余额[/b]  [color=%s][b]%d[/b][/color]" % ["#6aff8a" if money >= 0 else "#ff6a6a", money]
	if int(c["crisis"]) > 0:
		txt += "   [color=#ff5a6a]财务危机：已透支 %d 周，%d 周后破产[/color]" % [int(c["crisis"]), Finance.CRISIS_WEEKS - int(c["crisis"])]
	txt += "\n\n[b]每周收支[/b]（每个比赛周结算一次）\n[table=2]"
	for x in sh["income"]:
		txt += "[cell]%s      [/cell][cell][color=#5be38c]+%d[/color][/cell]" % [x[0], int(x[1])]
	for x in sh["costs"]:
		txt += "[cell]%s      [/cell][cell][color=#ff8a5b]-%d[/color][/cell]" % [x[0], int(x[1])]
	txt += "[cell][b]合计[/b][/cell][cell][b]%+d[/b][/cell][/table]" % int(sh["net"])
	txt += "\n[color=#a8a3cc]比赛奖金：次级联赛每赢一个系列赛 +%d，职业联赛 +%d；季后赛和赛季名次另有奖金，升级奖金 %d。[/color]" % [
		int(Finance.SERIES_WIN["sec"]), int(Finance.SERIES_WIN["pro"]), Finance.PROMOTION_BONUS]
	if not (c["loans"] as Array).is_empty():
		txt += "\n\n[b]借款[/b]\n"
		for l in c["loans"]:
			txt += "%s：还欠 %d（每周还 %d）\n" % [l["name"], int(l["left"]), int(l["per"])]
	txt += "\n\n[b]最近的账目[/b]\n"
	var rows: Array = (c["ledger"] as Array).slice(maxi(0, (c["ledger"] as Array).size() - 18))
	rows.reverse()
	for e in rows:
		txt += "[color=#a8a3cc]%s[/color]  %s  [color=%s]%+d[/color]\n" % [e["t"], e["text"], "#6aff8a" if int(e["amt"]) >= 0 else "#ff9a6a", int(e["amt"])]
	body.add_child(_rt(txt, 14))

## 转会 (PC): our roster (sell / release), coaches, free agents, other clubs' players
func _show_market() -> void:
	var w: Dictionary = season["world"]
	var h: String = str(season["human"])
	var open: bool = Market.window_open(season)
	status.text = "%s    资金 %d    阵容 %d / %d" % [Market.window_text(season), Finance.money(w), (World.team(w, h)["players"] as Array).size(), World.ROSTER]
	if market_msg != "":
		body.add_child(_rt("[color=#ffd34f]%s[/color]" % market_msg, 14))
	if season.has("window"):
		_market_window(open)
	body.add_child(_rt("[b]我们的队员[/b]", 16))
	for pid in World.team(w, h)["players"]:
		var p: Dictionary = w["players"][pid]
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		row.add_child(_player_cell(str(pid), "合同 %d 年 · 周薪 %d · %s" % [int(p["contract"]["years"]), int(Finance.PAY[str(p["contract"]["pay"])]), _mood(float(p.get("sat", 70.0)))]))
		if str(pid) != Cast.PROTAGONIST:
			var b: Dictionary = Market.buyer(season, str(pid))
			var sb := _btn("出售（%s %d）" % [World.team(w, str(b["tid"]))["short"], int(b["fee"])] if not b.is_empty() else "无人报价", _market_do.bind("sell", str(pid)), 170)
			sb.disabled = b.is_empty() or not open
			row.add_child(sb)
			row.add_child(_btn("解约（赔 %d）" % Market.release_cost(p), _market_do.bind("release", str(pid)), 150))
		body.add_child(row)
	body.add_child(_rt("\n[b]主教练[/b]  [color=#a8a3cc]随时可以换帅；新教练前 4 周属性效果打折（50%% → 100%%）；解雇要赔 %d 周工资[/color]" % Coach.FIRE_WEEKS, 16))
	var cur := Coach.of(w, h)
	if not cur.is_empty():
		var frow := HBoxContainer.new()
		frow.add_theme_constant_override("separation", 8)
		frow.add_child(_coach_cell(str(cur["id"]), "现任 · 周薪 %d" % Coach.pay_of(cur)))
		frow.add_child(_btn("确认解雇（赔 %d）" % Coach.fire_cost(season) if coach_fire_armed else "解雇（赔 %d）" % Coach.fire_cost(season), _coach_fire, 170))
		body.add_child(frow)
	else:
		body.add_child(_rt("[color=#ff8a5b]现在没有主教练[/color]：禁选容易失误，比赛中全员能力 -0.4，训练成长 ×0.85，队员满意度偏低。", 14))
	var ids: Array = (w["staff"] as Dictionary).keys()
	ids.sort()
	for sid in ids:
		if str(sid) == str(cur.get("id", "")):
			continue
		var av: Dictionary = Market.coach_available(season, str(sid))
		if not bool(av.get("show", false)):
			continue
		var row2 := HBoxContainer.new()
		row2.add_theme_constant_override("separation", 8)
		row2.add_child(_coach_cell(str(sid), str(av["why"])))
		var hb := _btn("聘请" if cur.is_empty() else "换帅（赔 %d）" % Coach.fire_cost(season), _market_do.bind("coach", str(sid)), 150)
		hb.disabled = not bool(av["ok"])
		row2.add_child(hb)
		body.add_child(row2)
	body.add_child(_rt("\n[b]自由球员[/b]  [color=#a8a3cc]签字费 = 身价的 30%；工资按他的要求，合同 2 年[/color]", 16))
	for x in Market.free_agents(season, 14):
		body.add_child(_market_row(x, open))
	var lg_row := HBoxContainer.new()
	lg_row.add_theme_constant_override("separation", 8)
	lg_row.add_child(_rt("\n[b]其他俱乐部的选手[/b]  [color=#a8a3cc]报价 = 对方的要价[/color]", 16))
	for lg in ["sec", "pro"]:
		var lb := _btn(World.LEAGUE_NAMES[lg], _set_market_league.bind(lg), 100)
		lb.disabled = market_league == lg
		lg_row.add_child(lb)
	body.add_child(lg_row)
	for x in Market.targets(season, market_league).slice(0, 20):
		body.add_child(_market_row(x, open))

## D20 转会周: who is about to be taken when the window closes, with a button to sign them first
func _market_window(open: bool) -> void:
	var w: Dictionary = season["world"]
	body.add_child(_rt("[b]转会周[/b]  [color=#a8a3cc]合同到期的人已经成为自由身。点任务栏的「结束转会周，开赛」之后，其他俱乐部才会签人，新赛季开始。[/color]", 16))
	var plan: Array = Season.window_plan(season)
	if plan.is_empty():
		body.add_child(_rt("[color=#a8a3cc]业内暂时没有传闻。[/color]\n", 14))
	else:
		body.add_child(_rt("[b]业内传闻：开赛前会被签走的人[/b]", 16))
	for x in plan:
		var to: String = str(World.team(w, str(x["to"])).get("name", ""))
		var rumour: String = ("业内传闻：%s 在接触" % to) if str(x["src"]) == "story" else ("%s 准备签下" % to)
		if float(x["p"]) < 1.0:
			rumour += "（八九不离十）"
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		if str(x["kind"]) == "coach":
			row.add_child(_coach_cell(str(x["id"]), rumour))
			var av: Dictionary = Market.coach_available(season, str(x["id"]))
			var cur := Coach.of(w, str(season["human"]))
			var hb := _btn(("抢先聘请" if cur.is_empty() else "抢先换帅（赔 %d）" % Coach.fire_cost(season)) if bool(av.get("ok", false)) else str(av.get("why", "暂时请不动")), _market_do.bind("coach", str(x["id"])), 190)
			hb.disabled = not bool(av.get("ok", false))
			row.add_child(hb)
		else:
			var p: Dictionary = w["players"][str(x["id"])]
			var free: bool = str(p.get("team", "")) == ""
			var fee: int = Market.signing_fee(p) if free else Market.asking_price(w, str(x["id"]))
			var wl: float = Market.willingness(season, str(x["id"]), str(season["human"]))
			row.add_child(_player_cell(str(x["id"]), "%s · %s · %s" % [rumour, "自由身" if free else World.team(w, str(p["team"]))["short"], Market.will_label(wl)]))
			var b := _btn(("抢先签下 %d" if free else "抢先报价 %d") % fee, _market_do.bind("offer", str(x["id"])), 170)
			b.disabled = not open
			row.add_child(b)
		body.add_child(row)
	var news: Array = season["window"].get("news", [])
	if not news.is_empty():
		var lines := []
		for line in news.slice(0, 10):
			lines.append("· " + str(line))
		body.add_child(_rt("\n[b]休赛期动态[/b]\n[color=#a8a3cc]%s%s[/color]\n" % ["\n".join(PackedStringArray(lines)), ("\n…… 还有 %d 条，见新闻" % (news.size() - 10)) if news.size() > 10 else ""], 14))

func _coach_cell(sid: String, extra: String) -> RichTextLabel:
	var st: Dictionary = season["world"]["staff"][sid]
	var b: Dictionary = Coach.block(st)
	var skills := []
	for sk in b.get("skills", []):
		skills.append("[color=#ffd34f]%s[/color]" % Coach.SKILLS[sk]["name"])
	var l := _rt("[b]%s[/b] %d 岁 · 战术 %d · 训练 %d · 心态 %d · %s   [color=#a8a3cc]%s · %s[/color]" % [st["name"], int(st.get("age", 0)), int(b.get("t", 0)),
		int(b.get("r", 0)), int(b.get("m", 0)), "、".join(PackedStringArray(skills)), str(st.get("tagline", "")), extra], 14)
	l.custom_minimum_size = Vector2(700, 0)
	return l

func _coach_fire() -> void:
	if not coach_fire_armed:
		coach_fire_armed = true
		market_msg = "再点一次确认解雇。"
		refresh()
		return
	coach_fire_armed = false
	market_msg = str(Coach.fire(season)["why"])
	_autosave()
	refresh()

## the human club's head coach for the 战队 page: attributes, what they do, skills, settling in
func _coach_card(tid: String) -> String:
	var w: Dictionary = season["world"]
	var st := Coach.of(w, tid)
	if st.is_empty():
		return "  [color=#ff8a5b]没有主教练[/color]  [color=#a8a3cc]（电脑 · 转会 里可以聘请。没有教练时禁选容易失误、比赛中全员能力 -0.4、训练成长 ×0.85）[/color]\n"
	var b: Dictionary = Coach.block(st)
	var out := "  [b]主教练 %s[/b]  [color=#a8a3cc]%s · 周薪 %d · 执教 %d 周%s[/color]\n" % [st["name"], str(st.get("tagline", "")), Coach.pay_of(st), int(st.get("wt", 0)),
		("（磨合中，属性效果 %d%%）" % int(round(100.0 * Coach.ramp(st)))) if Coach.ramp(st) < 1.0 else ""]
	for k in Coach.ATTRS:
		out += "      %s %d  [color=#a8a3cc]%s[/color]\n" % [Coach.ATTR_NAMES[k], int(b.get(k, 10)), Coach.ATTR_DESC[k]]
	for sk in b.get("skills", []):
		out += "      [color=#ffd34f]%s[/color]  [color=#a8a3cc]%s[/color]\n" % [Coach.SKILLS[sk]["name"], Coach.SKILLS[sk]["desc"]]
	return out + "\n"

func _set_market_league(lg: String) -> void:
	market_league = lg
	refresh()

func _player_cell(pid: String, extra: String) -> RichTextLabel:
	var p: Dictionary = season["world"]["players"][pid]
	var l := _rt("[color=%s]%s[/color] [b]%s[/b]  %d 岁 · 能力 %.1f · 身价 %d   [color=#a8a3cc]%s[/color]" % [ROLE_COL[p["role"]], HeroesDB.ROLE_NAMES[p["role"]], p["name"],
		int(p["age"]), World.rating(p), Market.value(p), extra], 14)
	l.custom_minimum_size = Vector2(700, 0)
	return l

func _market_row(x: Dictionary, open: bool) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	var col: String = {"很想来": "#6aff8a", "考虑": "#ffd23f", "不愿意": "#ff6a6a"}.get(str(x["label"]), "#ffffff")
	var team_txt: String = ("%s · " % World.team(season["world"], str(x["tid"]))["short"]) if x.has("tid") else ""
	row.add_child(_player_cell(str(x["pid"]), "%s要周薪 %d · [color=%s]%s[/color]" % [team_txt, int(Finance.PAY[str(x["pay"])]), col, x["label"]]))
	var b := _btn("签约 %d" % int(x["fee"]) if not x.has("tid") else "报价 %d" % int(x["fee"]), _market_do.bind("offer", str(x["pid"])), 150)
	b.disabled = not open
	row.add_child(b)
	return row

func _market_do(what: String, id: String) -> void:
	var r: Dictionary = {}
	match what:
		"sell": r = Market.sell(season, id)
		"release": r = Market.release(season, id)
		"coach":
			coach_fire_armed = false
			r = Market.hire_coach(season, id)
		"offer":
			var p: Dictionary = season["world"]["players"][id]
			var fee: int = Market.asking_price(season["world"], id) if str(p["team"]) != "" else Market.signing_fee(p)
			r = Market.offer(season, {"pid": id, "fee": fee, "pay": Market.demand(p), "years": 2})
	market_msg = str(r.get("why", ""))
	_autosave()
	refresh()

func _choose_event(uid: int, choice: int) -> void:
	Story.resolve(season, uid, choice)
	_autosave()
	refresh()

## 前世笔记: what the protagonist remembers, and whether it still holds
func _show_notes() -> void:
	body.add_child(_rt("[b]前世笔记[/b]  [color=#a8a3cc]你记得的原本的历史。你改变得越多，它就越不可靠。[/color]", 16))
	var tag := {"pending": "[color=#edebff]待发生[/color]", "uncertain": "[color=#ffd34f]不确定[/color]", "fulfilled": "[color=#5be38c]已应验[/color]",
		"changed": "[color=#ff8a5b][s]已改变[/s][/color]"}
	var txt := ""
	for n in Story.notes(season):
		var t: String = str(n["text"]) if bool(n["clear"]) else "（模糊）" + str(n["text"])
		if str(n["status"]) == "changed":
			t = "[s]%s[/s]" % t
		txt += "%s  %s\n" % [tag.get(n["status"], ""), t]
	if txt == "":
		txt = "[color=#a8a3cc]暂时什么都想不起来。[/color]"
	body.add_child(_rt(txt, 14))

func _show_stats() -> void:
	var txt := "[b]选手数据[/b]（按影响力排序：和同职业选手平均水平相比）\n[table=9]"
	for h in ["选手", "职业", "战队", "图数", "击倒/阵亡/助攻", "KDA", "场均伤害", "场均治疗", "MVP"]:
		txt += "[cell][color=#a8a3cc]%s[/color]   [/cell]" % h
	for r in Stories.leaderboard(season).slice(0, 16):
		var n := maxf(1.0, float(r["maps"]))
		txt += "[cell]%s   [/cell][cell][color=%s]%s[/color]   [/cell][cell]%s   [/cell][cell]%d   [/cell][cell]%d/%d/%d   [/cell][cell]%.1f   [/cell][cell]%d   [/cell][cell]%d   [/cell][cell]%d[/cell]" % [
			r["name"], ROLE_COL[r["role"]], HeroesDB.ROLE_NAMES[r["role"]], r["team"], r["maps"], r["k"], r["d"], r["a"], r["kda"], int(float(r["dmg"]) / n), int(float(r["heal"]) / n), r["mvp"]]
	txt += "[/table]\n\n[b]英雄数据[/b]\n[table=5]"
	for h in ["英雄", "出场", "胜率", "被禁", "职业"]:
		txt += "[cell][color=#a8a3cc]%s[/color]   [/cell]" % h
	var ids: Array = (season["hstats"] as Dictionary).keys()
	ids.sort_custom(func(x, y): return int(season["hstats"][x]["picks"]) + int(season["hstats"][x]["bans"]) > int(season["hstats"][y]["picks"]) + int(season["hstats"][y]["bans"]))
	for hid in ids:
		var hs: Dictionary = season["hstats"][hid]
		txt += "[cell]%s   [/cell][cell]%d   [/cell][cell]%d%%   [/cell][cell]%d   [/cell][cell]%s[/cell]" % [
			HeroesDB.HEROES[hid]["name"], hs["picks"], int(100.0 * float(hs["wins"]) / maxf(1.0, float(hs["picks"]))), hs["bans"], HeroesDB.ROLE_NAMES[HeroesDB.HEROES[hid]["role"]]]
	txt += "[/table]"
	body.add_child(_rt(txt, 14))

func _show_news() -> void:
	var txt := ""
	var items: Array = season["news"].duplicate()
	items.reverse()
	var col := {"upset": "#ff9a6a", "sweep": "#c8d8ff", "comeback": "#ffd23f", "streak": "#b8a0ff", "star": "#6aff9a",
		"stage": "#8ad8ff", "award": "#ffd23f", "intro": "#c8d8ff", "story": "#ffb0e0"}
	var n_weeks: int = Season.n_weeks(season)
	for n in items:
		var wk: String = ("第 %d 周" % (int(n["week"]) + 1)) if int(n["week"]) < n_weeks else "季后赛"
		txt += "[color=#a8a3cc]%s[/color]  [color=%s]%s[/color]\n" % [wk, col.get(n["kind"], "#ffffff"), n["text"]]
	body.add_child(_rt(txt, 14))

# ------------------------------------------------------------ hub actions
func _skip_one(s: Dictionary) -> void:
	var rng := Season.rng_of(season)
	Series.quick_play(s, season, rng)
	Season.save_rng(season, rng)
	Season.finish_series(season, s)
	refresh()

func _skip_others() -> void:
	Season.quick_rest(season, true)
	refresh()

func _advance() -> void:
	Season.advance(season)
	tab = "schedule"
	refresh()

func _sim_to_end() -> void:
	Season.quick_to_end(season)
	tab = "news"
	refresh()

# ============================================================ series screen
func _open_series(s: Dictionary) -> void:
	cur = s
	human_side = -1
	if str(s["a"]) == str(season["human"]):
		human_side = 0
	elif str(s["b"]) == str(season["human"]):
		human_side = 1
	view = "series"
	if human_side >= 0:
		Training.commit_human(season)   # the team trains, then plays
	refresh()
	_kick_ai()

## the AI makes its next veto / draft step after a short pause, so the draft can be followed
func _kick_ai() -> void:
	if Series.done(cur) or in_match:
		return
	var v: Dictionary = cur["veto"]
	if Draft.veto_action(v) != "done":
		if Draft.veto_side(v) != human_side:
			_step_timer.start()
		return
	if (cur["draft"] as Dictionary).is_empty():
		return
	if not Draft.done(cur["draft"]) and int(Draft.current(cur["draft"])[1]) != human_side:
		_step_timer.start()

func _ai_step() -> void:
	if view != "series" or cur.is_empty():
		return
	var rng := Season.rng_of(season)
	var v: Dictionary = cur["veto"]
	if Draft.veto_action(v) != "done":
		var side: int = Draft.veto_side(v)
		Draft.veto_apply(v, Draft.veto_ai(v, side, Series.map_record(season, Series.tid(cur, side)), rng))
	elif not (cur["draft"] as Dictionary).is_empty() and not Draft.done(cur["draft"]):
		var d: Dictionary = cur["draft"]
		var side2: int = int(Draft.current(d)[1])
		var roles := [Series.roles_of(cur, season["world"], 0), Series.roles_of(cur, season["world"], 1)]
		Draft.apply(d, Draft.ai_choice(d, side2, roles[side2], roles[1 - side2], rng, Draft.noise_for(World.team(season["world"], Series.tid(cur, side2)), season["world"])))
	Season.save_rng(season, rng)
	refresh()
	_kick_ai()

func _human_veto(m: String) -> void:
	Draft.veto_apply(cur["veto"], m)
	refresh()
	_kick_ai()

func _human_draft(hid: String) -> void:
	Draft.apply(cur["draft"], hid)
	refresh()
	_kick_ai()

func _start_map_draft() -> void:
	Series.start_draft(cur, season["world"], human_side, my_lineup)
	my_lineup = {}
	refresh()
	_kick_ai()

func _set_lineup(role: String, pid: String) -> void:
	# swap: whoever had this player moves to the role being replaced
	var old: String = str(my_lineup.get(role, ""))
	for r in my_lineup:
		if str(my_lineup[r]) == pid:
			my_lineup[r] = old
	my_lineup[role] = pid
	refresh()

## 4 选 3: the human picks the three starters of the next map (default: the AI suggestion)
func _show_lineup_picker(parent: Control) -> void:
	var w: Dictionary = season["world"]
	var tid: String = Series.tid(cur, human_side)
	if not Series.valid_lineup(w, tid, my_lineup):
		my_lineup = People.best_lineup(w, tid)
	var mates: Array = [str(my_lineup["tank"]), str(my_lineup["carry"]), str(my_lineup["support"])]
	var info: Dictionary = People.lineup_info(w, mates)
	parent.add_child(_rt("[b]首发（4 选 3）[/b]  [color=#a8a3cc]队内沟通 %.1f / 3 · 比赛中每回合购买阶段都可以换人[/color]" % float(info["comm"]), 16))
	for role in Series.ROLE_ORDER:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		var lab := _rt("[color=%s]%s[/color]" % [ROLE_COL[role], HeroesDB.ROLE_NAMES[role]], 14)
		lab.custom_minimum_size.x = 60
		lab.size_flags_horizontal = Control.SIZE_FILL
		row.add_child(lab)
		for pid in World.team(w, tid)["players"]:
			var p: Dictionary = w["players"][pid]
			var on: bool = str(my_lineup[role]) == str(pid)
			var tw: float = float(info["mods"].get(pid, 0.0)) if mates.has(pid) else 0.0
			var b := _btn("%s%s %.1f%s%s" % ["● " if on else "", p["name"], Draft.role_value(People.match_profile(w, p, mates), role),
				"" if str(p["role"]) == role else "（非本职）", ("  疲劳%d" % int(p.get("fatigue", 0.0))) if float(p.get("fatigue", 0.0)) >= 60.0 else ""], _set_lineup.bind(role, str(pid)), 200)
			if on:
				b.modulate = Tok.MOD_HILITE
			row.add_child(b)
		var mod_txt := "配合修正 %+.1f" % float(info["mods"].get(str(my_lineup[role]), 0.0))
		row.add_child(_rt("[color=#a8a3cc]%s[/color]" % mod_txt, 12))
		parent.add_child(row)

## the kind of a series for the headline: "世界赛小组赛", "常规赛", "联赛杯 · 决赛" ...
func _series_label(s: Dictionary) -> String:
	var kinds := {"regular": "常规赛", "semi": "半决赛", "final": "总决赛", "promo": "升降级附加赛", "group": "小组赛"}
	var k: String = str(s.get("kind", ""))
	var name: String = ("联赛杯 · %s" % Cup.ROUND_NAMES[int(s.get("round", 0))]) if k == "cup" else str(kinds.get(k, ""))
	return "BO%d · %s%s" % [int(s.get("best_of", 3)), "世界赛 " if str(s.get("league", "")) == "worlds" else "", name]

## the status line of the series screens (also what a screen reader / test sees)
func _series_status() -> String:
	if Series.done(cur):
		return "系列赛结束：%s 获胜。" % _tname(str(cur["winner"]))
	var v: Dictionary = cur["veto"]
	if Draft.veto_action(v) != "done":
		var vside: int = Draft.veto_side(v)
		var verb: String = "选择" if Draft.veto_action(v) == "pick" else "禁用"
		if vside == human_side:
			return "轮到你%s地图（%s）。" % [verb, ["第 1 图", "第 2 图", "一张，剩下的一张作为决胜图"][int(v["step"])]]
		return "%s 正在%s地图……" % [_tname(Series.tid(cur, vside)), verb]
	var map_no: int = (cur["maps"] as Array).size() + 1
	var d: Dictionary = cur["draft"]
	if d.is_empty():
		return "第 %d 图：%s。%s准备禁选英雄。" % [map_no, _map_name(Series.next_map(cur)), "先定首发，再" if human_side >= 0 else ""]
	if Draft.done(d):
		return "第 %d 图 %s：禁选完成。" % [map_no, _map_name(Series.next_map(cur))]
	var step: Array = Draft.current(d)
	var verb2: String = "禁用" if str(step[0]) == "ban" else "选择"
	if int(step[1]) != human_side:
		return "第 %d 图 %s：%s 正在%s英雄……" % [map_no, _map_name(Series.next_map(cur)), _tname(Series.tid(cur, int(step[1]))), verb2]
	return "第 %d 图 %s：轮到你%s英雄。%s" % [map_no, _map_name(Series.next_map(cur)), verb2,
		"每个职业选 1 个，由对应职业的选手使用。" if str(step[0]) == "pick" else "禁掉对手最擅长的英雄。"]

## M4-5: the series is shown by the full-screen broadcast screens (ui/broadcast.gd)
func _show_series() -> void:
	status.text = _series_status()
	bc.show_series()

## the countdown of a human step ran out: play what the AI would play for the club
func _auto_human_step() -> void:
	if view != "series" or cur.is_empty() or human_side < 0 or in_match:
		return
	var rng := Season.rng_of(season)
	var v: Dictionary = cur["veto"]
	if Draft.veto_action(v) != "done":
		if Draft.veto_side(v) != human_side:
			return
		var m: String = Draft.veto_ai(v, human_side, Series.map_record(season, Series.tid(cur, human_side)), rng)
		Season.save_rng(season, rng)
		_human_veto(m)
		return
	var d: Dictionary = cur["draft"]
	if d.is_empty() or Draft.done(d) or int(Draft.current(d)[1]) != human_side:
		return
	var roles := [Series.roles_of(cur, season["world"], 0), Series.roles_of(cur, season["world"], 1)]
	var hid: String = Draft.ai_choice(d, human_side, roles[human_side], roles[1 - human_side], rng, 0.2)
	Season.save_rng(season, rng)
	_human_draft(hid)

func _back_to_hub() -> void:
	view = "hub"
	tab = "schedule"
	refresh()

func _skip_series() -> void:
	var rng := Season.rng_of(season)
	Series.quick_play(cur, season, rng)
	Season.save_rng(season, rng)
	Season.finish_series(season, cur)
	refresh()

## instant result of the drafted map
func _quick_map() -> void:
	var rng := Season.rng_of(season)
	var lu := Series.lineups(cur, season["world"])
	var res: Dictionary = QuickSim.play_map(lu[0], lu[1], Series.next_map(cur), rng)
	res["winner_tid"] = Series.tid(cur, int(res["winner"]))
	Season.save_rng(season, rng)
	_record(res)

func _record(res: Dictionary) -> void:
	Series.record_map(cur, res)
	if Series.done(cur):
		Season.finish_series(season, cur)
	_autosave()
	refresh()
	_kick_ai()

# ============================================================ real matches
func _play_map(human_plays: bool) -> void:
	var args: Dictionary = Bridge.match_args(cur, season["world"], str(season["human"]) if human_side >= 0 else "", human_plays)
	match_swap = bool(args["swap"])
	args["setup"]["league"] = true
	args["setup"]["league_watch"] = not human_plays
	var sc: Array = (cur["score"] as Array).duplicate()
	if match_swap:
		sc.reverse()
	args["setup"]["broadcast"] = {"watch": not human_plays, "label": _series_label(cur), "series_score": sc,
		"map_no": (cur["maps"] as Array).size() + 1, "map_name": _map_name(Series.next_map(cur))}
	in_match = true
	root.visible = false
	bc.hide_all()
	var rng := Season.rng_of(season)
	var mseed: int = rng.randi() % 1000000
	Season.save_rng(season, rng)
	hd.center_lbl.text = ""
	hd.sub_lbl.text = ""
	gm._start_rounds(args["a"], args["b"], 1, mseed, args["setup"])

## called by the input module when the finished match screen is closed (or a league match is abandoned)
func on_match_done(abandon := false) -> void:
	Engine.time_scale = 1.0   # the spectator 2x speed never leaks out of a match
	if not in_match:
		return
	in_match = false
	if tut != null and tut.match_active():       # a match of the tutorial story: the result does not count anywhere
		tut.on_match_done(abandon)
		return
	var res: Dictionary
	if abandon or gm.state != C.S.END:
		# leaving early: the rest of the map is decided by the instant resolver, continuing from the live score
		var rng := Season.rng_of(season)
		var lu := Series.lineups(cur, season["world"])
		var live := {}
		if gm.rounds != null and (int(gm.rounds.score[0]) + int(gm.rounds.score[1])) > 0 and gm.state != C.S.END:
			var part: Dictionary = Bridge.result_from(gm, cur, match_swap)
			live = {"score": part["score"], "players": part["players"], "rounds": part["rounds"]}
		res = QuickSim.play_map(lu[0], lu[1], Series.next_map(cur), rng, live)
		res["winner_tid"] = Series.tid(cur, int(res["winner"]))
		Season.save_rng(season, rng)
	else:
		res = Bridge.result_from(gm, cur, match_swap)
	gm.state = C.S.SELECT
	gm._clear_world()
	_redraw_world()
	hd.hud.visible = false
	hd.center_lbl.text = ""
	hd.sub_lbl.text = ""
	shp._close_shop()
	root.visible = true
	_record(res)

func active() -> bool:
	return in_match
