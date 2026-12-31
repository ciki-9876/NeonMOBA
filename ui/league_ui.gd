extends Node
## Stage 2 — league screens: season hub (schedule, standings, teams, stats, news), BO3 series with map veto and
## hero draft, and the hand-off to real matches (play yourself / watch the AI / skip with the instant resolver).
## M3: everything lives in the base room (ui/shell.gd): the PC holds the club apps (赛程 训练 积分榜 战队 数据 转会 财务),
## the phone holds 消息 笔记 论坛 人物; story scenes play in the shell's scene player.
## Logic lives in game/league/*.gd; this file only shows it and turns clicks into calls.
## Design: docs/design/赛事层设计.md, docs/design/界面形态设计.md

const AK = preload("res://ui/apps/ak.gd")
const C = preload("res://game/consts.gd")
const HeroesDB = preload("res://heroes_db.gd")
const Dress = preload("res://ui/fine/dress.gd")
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
const Growth = preload("res://game/league/growth.gd")
const Goals = preload("res://game/league/goals.gd")
const PagesT = preload("res://ui/pages.gd")
const Widgets = preload("res://ui/desk/widgets.gd")
const Desk = preload("res://game/league/desk.gd")
var pg: PagesT                # the card pages (战队 / 日程 / 转会 / 笔记 …)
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
	["chat", "飞讯", [["chat", "消息"]]],
	["cal", "日历", [["calendar", "日程"]]],
	["league", "联赛", [["schedule", "赛程"], ["table", "积分榜"], ["stats", "数据"]]],
	["team", "战队", [["teams", "阵容"], ["base", "基地"], ["rivals", "对手"]]],
	["market", "转会", [["market", "转会市场"]]],
	["hire", "教练招聘", [["hire", "教练"]]],
	["finance", "财务", [["finance", "财务"]]],
	["web", "电竞网", [["news", "新闻"]]],
	["notes", "记事本", [["notes", "前世笔记"], ["people", "人物"]]],
	["live", "直播助手", [["live", "直播间"]]],
]
const APP_SCRIPTS := {"chat": "chat", "cal": "cal", "league": "league", "team": "club", "market": "market", "hire": "hire", "finance": "bank", "web": "web", "notes": "notes", "live": "live"}
## [id, name, icon, in the dock]
const PHONE_TABS := [["inbox", "飞讯", "chat", true], ["hot", "热搜", "hot", true], ["album", "相册", "album", true], ["notes", "笔记", "notes", true],
	["news", "论坛", "web", false], ["games", "赛程", "league", false], ["people", "人物", "people", false], ["agenda", "日历", "cal", false]]
var apps := {}             # id -> ui/apps/app.gd
var phone_ui               # ui/apps/phone.gd
var _keep := {}            # where the scrolling columns of a page stood
var pc_app := ""           # the open desktop app ("" = only the desktop)
var pc_tab := "calendar"
var chat_badge: Label
var phone_badge: Label
var cal_app := ""          # the app a calendar message points to (its toast opens it)
var _last_cal := ""
var _last_pend := -1
var skip_btn: Button
var cal_msg := ""
var cal_sub := ""          # its second line ("" = the date)
var phone_tab := "inbox"
var market_msg := ""
var coach_fire_armed := false      # 解雇主教练 needs a second click
var market_league := "sec"
var cur: Dictionary = {}   # the series on screen
var human_side := -1       # side of the human team in `cur` (-1: watching other teams)
var match_swap := false    # series sides flipped in the running match (human team is match team 0)
var in_match := false
var hand_played := false   # the running league map is played by the player, not watched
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
	pg = PagesT.new()
	pg.lg = self
	shell = ShellT.new()
	shell.hd = hd
	shell.shp = shp
	add_child(shell)
	shell.build(hd.ui_root)
	root = shell.root
	shell.device_changed.connect(_on_device)
	shell.cafe.lg = self
	shell.close_app.connect(_close_app)
	shell.win_front.connect(func(x: String) -> void:
		pc_app = x
		if x != "" and apps.has(x):
			tab = str(apps[x].page)
			pc_tab = tab
			_use(shell.pc))
	shell.win_laid.connect(func(x: String) -> void:
		if view == "hub" and not season.is_empty():
			draw_app(x))
	for a in PC_APPS:
		var ap = load("res://ui/apps/%s.gd" % APP_SCRIPTS[a[0]]).new()
		ap.lg = self
		ap.id = str(a[0])
		ap.page = str(a[2][0][0])
		apps[ap.id] = ap
		shell.win_size[ap.id] = ap.SIZE
		if ap.get("MIN") != null:
			shell.win_min[ap.id] = ap.MIN
		var badge: Label = shell.add_desktop_app(str(a[1]), "res://art/m3/app_%s.png" % a[0], _open_app.bind(str(a[0])), str(a[0]))
		if str(a[0]) == "chat":
			chat_badge = badge
	for t in PHONE_TABS:
		var pb: Label = shell.add_phone_app(str(t[2]), str(t[1]), "res://art/m3/app_%s.png" % t[2], _open_phone.bind(str(t[0])), bool(t[3]))
		if str(t[0]) == "inbox":
			phone_badge = pb
	phone_ui = load("res://ui/apps/phone.gd").new()
	phone_ui.lg = self
	phone_ui.id = "phone"
	shell.phone_preview = func(ic: String, into: Control) -> void:
		for x in PHONE_TABS:
			if x[2] == ic:
				phone_ui.preview(str(x[0]), into)
	shell.phone_back.connect(func() -> void:
		if not phone_ui.back():
			shell.phone_show("home"))
	shell.start_action.connect(_on_start_action)
	shell.light_switch.connect(func() -> void: set_light(not GameSettings.light))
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
	Dress.page = "pick"
	Dress.ground(shell.pc["win"], "pick")
	status.text = "队里还缺一个人。前世记得的几个名字，现在还没人注意到他们。" if not first_life() else "城市赛要报四个人，队里还缺一个。周叔打听来几个名字，都还没人要。"
	pg.pick_page(body, pick_world, meta_nodes.has("eye"))
	actions.add_child(_btn("返回主菜单", _to_menu, 150))

## nothing of an earlier life yet: whatever speaks of one stays out of sight
func first_life() -> bool:
	return not TutorialUIT.plain and int(Meta.load_archive().get("lives", 0)) == 0

func _choose_pick(pid: String) -> void:
	var arch := Meta.load_archive()
	season = Season.create(pick_seed, {"pick": pid, "prologue": true, "meta": meta_nodes,
		"flags": TutorialT.flags(TutorialT.record(arch), TutorialT.was_seen(arch)) + (["first_life"] if first_life() else []),
		"name": str(TutorialT.block(arch).get("name", "")),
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
	Dress.page = "meta"
	Dress.ground(shell.pc["win"], "meta")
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
	body.add_child(_rt("[color=#c3bbe8]买下的节点永久有效，不会被收回。每次开新的一世，可以逐项关闭已解锁的节点（想「裸开」就全关）。节点只影响开局，不改比赛规则。[/color]", 14))
	var branch := ""
	for id in Meta.visible_nodes():
		var n: Dictionary = Meta.NODES[id]
		if str(n["branch"]) != branch:
			branch = str(n["branch"])
			body.add_child(_rt("[b][color=#ffd76a]%s[/color][/b]" % branch, 16))
		var st := Meta.node_state(meta_arch, id)
		var tag := ""
		match st:
			"unlocked": tag = "[color=#6fe39a]已解锁[/color]"
			"buyable": tag = "[color=#ffd76a]%d 点[/color]" % int(n["cost"])
			"poor": tag = "[color=#c3bbe8]%d 点（还差 %d）[/color]" % [int(n["cost"]), int(n["cost"]) - int(meta_arch["memory"])]
			_: tag = "[color=#c3bbe8]需要先解锁「%s」[/color]" % str(Meta.NODES[str(n["req"])]["name"])
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 12)
		var l := _rt("[b]%s[/b]  %s\n[color=#c3bbe8]%s[/color]" % [n["name"], tag, n["desc"]], 14)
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
		body.add_child(_rt("[color=#c3bbe8]名人堂还是空的。打完一世生涯，这里会留下它的结局。[/color]", 14))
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
		body.add_child(_rt("[b]第 %d 世[/b]  [color=#ffd76a]%s[/color]  打到 S%d · 世界赛冠军 %d · 职业联赛冠军 %d · 次级联赛冠军 %d\n第四人：%s · 大熊：%s · 小鱼：%s · 改写历史 %d 条 · 前世记忆 +%d\n开局：%s" % [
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
		lines.append("%s    [color=#ffd76a]%s%d[/color]" % [l[0], "+" if int(l[1]) >= 0 else "", int(l[1])])
	body.add_child(_rt("[center][font_size=24]%s[/font_size]\n[color=#ffd76a]前世记忆 +%d[/color][/center]" % [r["ending_title"], int(r["total"])], 18))
	body.add_child(_rt("\n".join(PackedStringArray(lines)), 15))
	if not bool(r.get("claimed", true)):
		body.add_child(_rt("[color=#c3bbe8]这一世已经结算过了，不会重复加点。[/color]", 14))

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
	view = "hub"
	if _is_phone_tab(t) and (shell.device == "phone" or _app_of(t) == ""):
		_open_phone(t)
		return
	_open_app(_app_of(t), t)

func _open_phone(t: String) -> void:
	tab = t
	view = "hub"
	phone_tab = t
	phone_ui.open(t)
	for x in PHONE_TABS:
		if x[0] == t:
			shell.phone_opened(str(x[2]))
	shell.phone_show("app")          # (only redraws the lock / home screens while the phone is in hand)
	if shell.device != "phone":
		shell.set_device("phone")    # keeps phone_view = "app"; _on_device refreshes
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

## open an app (or bring its window up); page = where to go inside it
func _open_app(id: String, page := "") -> void:
	if not apps.has(id):
		return
	_same_life()
	view = "hub"
	pc_app = id
	if page != "":
		apps[id].go(page)
	tab = str(apps[id].page)
	pc_tab = tab
	if shell.device != "pc":
		shell.set_device("pc")
		if season.is_empty():
			return
	if view == "hub":
		shell.show_sys(false)
	shell.open_win(id)
	refresh()

var _life := ""
func _same_life() -> void:
	var k := "%s/%s" % [season.get("seed", 0), season.get("no", 1)]
	if k != _life and not season.is_empty():
		_life = k
		for a in apps.values() + [phone_ui]:
			a.fresh()

func _close_app(id := "") -> void:
	if view == "series" or view == "pick" or view == "meta":
		return
	if id == "":
		for k in shell.wins.keys():
			shell.drop_win(str(k))
	else:
		shell.drop_win(id)
	pc_app = shell.active_app
	refresh()

func _is_phone_tab(t: String) -> bool:
	for x in PHONE_TABS:
		if x[0] == t:
			return true
	return false

## the room's hotspots / a frame's close button
func _on_device(dev: String) -> void:
	if hd.app != null and hd.app.get("gmp") != null:
		hd.app.gmp.home_btn(dev in ["pc", "room"])
	if dev == "pc":
		pc_app = shell.active_app
		if pc_app != "":
			tab = str(apps[pc_app].page)
	elif dev == "phone" and not _is_phone_tab(tab):
		tab = phone_tab
	if dev == "phone" and shell.phone_view == "" and not season.is_empty():
		shell.phone_show("lock" if not Story.pending(season).is_empty() else "home")
	if dev != "pc" and view == "series":
		view = "hub"
	if dev == "room":
		shell.cafe.lg = self
	refresh()

## point the page builders at a frame
func _use(f: Dictionary) -> void:
	title = f["title"]
	status = f["status"]
	body = f["body"] if f.has("body") else f["page"]
	if f.has("tabs"):
		tabs_box = f["tabs"]
		scroll = f["scroll"]
		actions = f["actions"]

# ============================================================ helpers
func _clear(c: Node) -> void:
	for n in c.get_children():
		c.remove_child(n)
		n.queue_free()

func _rt(text: String, size := 15) -> RichTextLabel:
	var r := shp._rt(size)
	r.text = Tok.bb(text)
	r.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return r

func _btn(text: String, cb: Callable, w := 120.0) -> Button:
	var b := shp._small_btn(text, w)
	b.custom_minimum_size.y = 34
	b.pressed.connect(cb)
	return b

func _tname(tid: String) -> String:
	return Stories.team_name(season, tid)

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
			shell.pc["screen"].visible = true
			shell.phone["root"].visible = false
	if view == "pick" or view == "meta":
		for k in shell.wins.keys():
			shell.drop_win(str(k))
		pc_app = ""
		shell.show_sys(true, "", "")
		_use(shell.sys.frame)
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
	_same_life()
	_update_room()
	_update_taskbar()
	if Finance.bankrupt(season["world"]):
		if bc != null:
			bc.hide_all()
		_show_bankrupt()
		return
	if view == "series":
		shell.show_sys(true, "比赛", "league")
		_use(shell.sys.frame)
		_clear(tabs_box)
		_clear(body)
		_clear(actions)
		_show_series()
		return
	shell.show_sys(false)
	if shell.device == "phone":
		_use(shell.phone)
		if shell.phone_view == "app":
			if not _is_phone_tab(tab):
				tab = phone_tab
			_draw(phone_ui, shell.phone["page"], "phone/" + tab)
			title.text = _tab_name(tab)
		_update_phone_screens()
	elif shell.device == "pc":
		Widgets.calendar(shell.desk_widget, self)
		Widgets.goals(shell.desk_notes, self)
		for id in shell.shown_wins():
			draw_app(str(id))
		if shell.active_app != "":
			_use(shell.wins[shell.active_app].frame)
	_autosave()
	_play_pending_scene()

## build the page of one open window again
func draw_app(id: String) -> void:
	if season.is_empty() or not shell.wins.has(id) or not shell.wins[id].visible:
		return
	var f: Dictionary = shell.wins[id].frame
	Dress.page = str(apps[id].ground())
	Dress.ground(shell.wins[id], str(apps[id].ground()))
	(f["status"] as Label).text = ""
	AK.keep_words(season["world"]["teams"].map(func(t): return str(t["name"])))
	apps[id].wide = shell.wins[id].size.x
	_draw(apps[id], f["page"], "pc/" + id)
	if hd.app != null and hd.app.feel != null and id == shell.active_app:
		hd.app.feel.page("pc/" + id + "/" + str(apps[id].page), f["page"], shell.wins[id])

func _draw(ap, into: Control, key: String) -> void:
	for x in into.find_children("*", "ScrollContainer", true, false):
		if x.has_meta("keep"):
			_keep[key + "/" + str(x.get_meta("keep"))] = [x.scroll_vertical, x.scroll_horizontal]
	_clear(into)
	ap.build(into)
	_put_back.call_deferred(into, key)

func _put_back(into: Control, key: String) -> void:
	if not is_instance_valid(into) or not into.is_inside_tree():
		return
	await get_tree().process_frame
	if not is_instance_valid(into):
		return
	for x in into.find_children("*", "ScrollContainer", true, false):
		var k := key + "/" + str(x.get_meta("keep", ""))
		if x.has_meta("end"):
			x.scroll_vertical = 1 << 20
		elif _keep.has(k):
			x.scroll_vertical = int(_keep[k][0])
			x.scroll_horizontal = int(_keep[k][1])

## 三选一: the reward window waits until no scene is playing; the page behind it is refreshed after the choice
var _reward: Control = null
func _maybe_reward() -> void:
	if (_reward != null and is_instance_valid(_reward)) or view != "hub" or in_match or prologue_stage != 0 or shell.playing() or season.is_empty():
		return
	if Growth.pending(season).is_empty() or not root.visible:
		return
	_reward = pg.reward_window(hd.ui_root, func() -> void:
		_reward = null
		_autosave()
		refresh())

func _tab_name(t: String) -> String:
	for x in PHONE_TABS:
		if x[0] == t:
			return str(x[1])
	for a in PC_APPS:
		for pg in a[2]:
			if str(pg[0]) == t:
				return str(pg[1])
	return t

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
	# notifications: a calendar message (once), new pending messages
	if cal_msg != "" and cal_msg != _last_cal:
		shell.notify(cal_app if cal_app != "" else "cal", cal_msg, cal_sub if cal_sub != "" else today, _open_app.bind(cal_app) if cal_app != "" else Callable())
	_last_cal = cal_msg
	cal_sub = ""
	if _last_pend >= 0 and pend > _last_pend and not items.is_empty():
		var nw: Dictionary = items[items.size() - 1]
		shell.notify("chat", str(nw["title"]), str(nw["body"]), nw["cb"])
	_last_pend = pend
	if view == "series" or in_match:
		return
	for x in next_actions(false):
		var b := _tray_btn(str(x[0]) + (" ▶" if x[2] and pend == 0 else ""), x[1], x[2])
		Kit.tip(b, str(x[3]))
		task.add_child(b)

## what moves the story on now: [[text, what it does, the main one?, a word more]]. The taskbar and the card in the cafe show it
func next_actions(in_room: bool) -> Array:
	var pend: int = Story.pending(season).size()
	if pend > 0:
		return [["先回消息（%d）" % pend, _open_messages if not in_room else func() -> void:
			shell.set_device("phone")
			_open_messages(), true, "有人在等你回话"]]
	if Season.career_over(season):
		return [["生涯结算", _show_career_end, true, ""]]
	if str(season["phase"]) == "done":
		return [["结束转会周，开赛" if season.has("window") else "进入休赛期 · 转会周", _next_season, true, ""]]
	var hs: Dictionary = Season.human_series(season)
	if Calendar.day(season) == Calendar.MATCH_DAY and not hs.is_empty() and not Series.done(hs):
		return [["直接出结果" if in_room else "本场直接出结果", _quick_my_series, false, "不看也不打，直接算出比分"], ["去比赛" if in_room else "比赛日：进入系列赛", _open_series.bind(hs), true, ""]]
	return [["下一天", _next_day, false, "只过一天"], ["下一件事", _advance_cal, true, "一直过到有事需要你处理：比赛日、新的一周、新消息"]]

func _tray_btn(text: String, cb: Callable, primary: bool) -> Button:
	var b := Kit.button(text, "ButtonPrimary" if primary else "ButtonText", cb)
	var f := b.get_theme_font("font")
	b.custom_minimum_size = Vector2((f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, b.get_theme_font_size("font_size")).x if f != null else 0.0) + (36.0 if primary else 16.0), 36)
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
		var said := ""
		for b in d.get("beats", []):
			if str(b.get("s", "")) != "":
				said = "%s：%s" % [World.display_name(season["world"], str(b["s"])), b["t"]]
				break
		var body: String = (said if said != "" else who) if bool(d.get("scene", false)) else str(d.get("text", "")).split("\n")[0]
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
	shell.lock_line = _stage_label()
	shell.phone_clock = "13:00" if Calendar.day(season) == Calendar.MATCH_DAY else "10:00"
	shell.set_phone_status(today, clampi(100 - Calendar.day(season) * 12, 5, 100))
	shell.set_phone_lock(_pending_cards(Story.pending(season)))
	phone_ui.home(shell.ph["wid"])
	phone_ui.home_hot(shell.ph["hot"])
	_autosave()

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
	_autosave()
	if r == "week" and shell.device == "pc":
		_open_app("cal")
	else:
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
	var me: int = 0 if str(hs["a"]) == str(season["human"]) else 1
	cal_msg = "%s %d:%d %s %s" % [_tname(str(season["human"])), int(hs["score"][me]), int(hs["score"][1 - me]), "胜" if str(hs["winner"]) == str(season["human"]) else "负", _tname(str(hs["b" if me == 0 else "a"]))]
	cal_sub = _stage_label()
	_autosave()
	refresh()

func _process(_d: float) -> void:
	if bc != null:
		bc.tick(_d)
	if shell != null and shell.cafe != null:
		shell.cafe.watch(root.visible and shell.device != "pc", shell.playing())
		shell.cafe.step(_d)
	if pg != null and pg.fine_team != null:
		pg.fine_team.step(_d)
	if skip_btn == null:
		return
	skip_btn.visible = in_match and gm.state == C.S.PLAY and gm.autopilot

## a league map the player is only watching: stop it and take the instant result
func _skip_live_map() -> void:
	if not in_match or not gm.autopilot:
		return
	skip_btn.visible = false
	on_match_done(true)

## 亮色 / 暗色: every page of the game changes at once, and it is remembered (the switch is on the PC's taskbar and in the settings)
func set_light(on: bool) -> void:
	GameSettings.light = on
	GameSettings.save_all()
	hd._skin()

## the room: who is there today, what it says in its corners
func _update_room() -> void:
	if shell.device != "pc":
		shell.cafe.lg = self
		shell.cafe.refresh()

## story scenes with a picture, and the weekend's cards and mini-game rounds (auto), start by themselves; the other
## phone chats wait in 消息
func _play_pending_scene() -> void:
	_maybe_reward.call_deferred()
	if shell.playing() or view != "hub" or prologue_stage != 0:
		return
	for it in Story.pending(season):
		var d: Dictionary = Story.describe(season, it)
		if bool(d.get("scene", false)) and (str(d.get("show", "cg")) == "cg" or bool(d.get("auto", false))):
			_play_scene(it)
			return

var _opening := false             # a scene is about to start: the refresh of its window must not start it again
func _play_scene(it: Dictionary) -> void:
	if _opening:
		return
	var d: Dictionary = Story.describe(season, it)
	if str(it["event"]).begins_with("wk_stream_"):        # the weekend's stream goes on in 直播助手
		if shell.device == "pc" and pc_app == "live" and shell.shown_wins().has("live"):
			return
		_opening = true
		_open_app("live")
		_opening = false
		return
	var chat: bool = str(d.get("show", "cg")) == "phone"
	var conv: String = Desk.conv_of(d.get("cast", [])) if chat else ""
	shell.chat_name = apps["chat"].conv_name(conv) if chat else ""
	shell.chat_note = apps["chat"].group_note() if conv == "group" else ""
	if chat and shell.device == "pc":
		apps["chat"].mode = "chat"
		apps["chat"].conv = conv
		_opening = true
		_open_app("chat")
		_opening = false
	shell.play_scene(d, _scene_choice.bind(int(it["uid"]), d, conv), refresh, shell.device == "pc")

## the chat keeps what was said
func _scene_choice(ch: int, uid: int, d: Dictionary, conv: String) -> Array:
	var rep: Array = Story.resolve(season, uid, ch)
	if conv != "":
		for b in d["beats"]:
			Desk.say(season, conv, str(b["s"]), str(b["t"]))
		if ch >= 0:
			Desk.say(season, conv, "hero_pc", str(d["choices"][ch]))
		for b in rep:
			Desk.say(season, conv, str(b["s"]), str(b["t"]))
	_autosave()
	return rep

func _show_bankrupt() -> void:
	if shell.device != "pc":
		shell.device = "pc"
		shell.pc["screen"].visible = true
		shell.phone["root"].visible = false
	shell.show_sys(true, "", "")
	_use(shell.sys.frame)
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
		shell.pc["screen"].visible = true
		shell.phone["root"].visible = false
	shell.show_sys(true, "", "")
	_use(shell.sys.frame)
	_clear(tabs_box)
	_clear(body)
	_clear(actions)
	title.text = "生涯结算"
	status.text = "S%d 结束。这一世的生涯走到了终点。" % int(season["no"])
	_career_body()

func _career_body() -> void:
	var end: Dictionary = Career.ending(season)
	body.add_child(_rt("[center][color=#ffd76a][font_size=24]%s[/font_size][/color]\n[color=#c3bbe8]%s[/color][/center]" % [end["title"], end["text"]], 16))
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
		body.add_child(_rt("[b]他们的结局[/b]\n[color=#f6f2ff]" + "　".join(PackedStringArray(el)) + "[/color]", 14))
	actions.add_child(_btn("进入记忆空间", _open_meta_end, 150))
	actions.add_child(_btn("开始新生涯", new_season, 150))
	actions.add_child(_btn("返回主菜单", _to_menu, 150))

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
			_step_timer.start(0.35)
		return
	if (cur["draft"] as Dictionary).is_empty():
		return
	if not Draft.done(cur["draft"]) and int(Draft.current(cur["draft"])[1]) != human_side:
		_step_timer.start(1.15 if GameSettings.fine_art and DisplayServer.get_name() != "headless" else 0.35)      # the new page plays every step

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

## the kind of a series for the headline: "世界赛小组赛", "常规赛", "联赛杯 · 决赛" ...
func _series_label(s: Dictionary) -> String:
	var kinds := {"regular": "常规赛", "semi": "半决赛", "final": "总决赛", "third": "三四名附加赛", "promo": "升降级附加赛", "group": "小组赛"}
	var k: String = str(s.get("kind", ""))
	var name: String = ("联赛杯 · %s" % Cup.ROUND_NAMES[int(s.get("round", 0))]) if k == "cup" else str(kinds.get(k, ""))
	return "BO%d · %s%s" % [int(s.get("best_of", 3)), {"worlds": "世界赛 ", "city": "城市赛 "}.get(str(s.get("league", "")), ""), name.replace("总决赛", "决赛") if str(s.get("league", "")) == "city" else name]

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

## 只打关键图 (D48): a map that cannot decide the series is drafted by the AI for both sides and resolved at once
func _auto_map() -> void:
	Series.start_draft(cur, season["world"], human_side, my_lineup)
	my_lineup = {}
	var rng := Season.rng_of(season)
	Series.ai_draft(cur, season["world"], rng)
	Season.save_rng(season, rng)
	_quick_map()

func _toggle_play_mode() -> void:
	season["play_mode"] = "all" if Goals.play_mode(season) == "key" else "key"
	_autosave()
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
	args["setup"]["hands"] = human_plays          # D35: the captain's abilities shape the player's hands
	var sc: Array = (cur["score"] as Array).duplicate()
	if match_swap:
		sc.reverse()
	args["setup"]["broadcast"] = {"watch": not human_plays, "label": _series_label(cur), "series_score": sc,
		"map_no": (cur["maps"] as Array).size() + 1, "map_name": _map_name(Series.next_map(cur))}
	in_match = true
	hand_played = human_plays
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
	if hand_played:
		res["hand"] = true        # the captain played it himself: more fatigue (People.after_series)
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
