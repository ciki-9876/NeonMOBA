extends SceneTree
## 玩家视角评估：以新玩家的顺序走完整流程，记录每一步的类型、文字量、点击、时长，并在关键处截图。
##   PV_OUT=/tmp/pv/j1 PV_WEEKS=3 [PV_SHOTS=1] godot [--headless] --fixed-fps 60 --path . --script res://sim/pv_journey.gd
const C = preload("res://game/consts.gd")
const Meta = preload("res://game/league/meta.gd")
const T = preload("res://game/story/tutorial.gd")
const World = preload("res://game/league/world.gd")
const Season = preload("res://game/league/season.gd")
const Series = preload("res://game/league/series.gd")
const Draft = preload("res://game/league/draft.gd")
const Calendar = preload("res://game/league/calendar.gd")
const Story = preload("res://game/story/story.gd")
const Finance = preload("res://game/league/finance.gd")
const Career = preload("res://game/league/career.gd")

var main: Node
var f := 0
var wait := 0
var out := ""
var shots := false
var n_shot := 0
var log_f: FileAccess
var scene_key := ""
var scene_row: Dictionary = {}
var last_text := ""
var m: Dictionary = {}
var real_maps := 0
var max_real_maps := 2          # league maps played as real matches; the rest take the instant result (time = the average)
var max_weeks := 3
var weeks_done := 0
var speed := 5.0
var pol := 0                    # which choice to take
var stage_seen := {}
var shot_seen := {}
var stop_at := ""
var last_stage := ""

func _initialize() -> void:
	out = OS.get_environment("PV_OUT")
	shots = OS.get_environment("PV_SHOTS") != ""
	if OS.get_environment("PV_WEEKS") != "":
		max_weeks = int(OS.get_environment("PV_WEEKS"))
	if OS.get_environment("PV_REAL") != "":
		max_real_maps = int(OS.get_environment("PV_REAL"))
	DirAccess.make_dir_recursive_absolute(out)
	log_f = FileAccess.open(out + "/log.jsonl", FileAccess.WRITE)
	load("res://game/save.gd").delete()
	Meta.path = "user://meta_pv.sav"
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Meta.path))
	GameSettings.path = "user://settings_pv.cfg"
	main = load("res://main.tscn").instantiate()
	root.add_child(main)

func row(d: Dictionary) -> void:
	log_f.store_line(JSON.stringify(d))
	log_f.flush()

var pend := ""
var begun := false
var pend_n := 0
## true when the picture of this tag exists; otherwise asks for it (rendering is switched on for 3 frames) and returns false
func ok(tag: String) -> bool:
	if not shots or shot_seen.has(tag):
		return true
	if pend == "":
		pend = tag
		pend_n = 4
		Engine.time_scale = 0.02 if main.lg.in_match else 1.0
		RenderingServer.render_loop_enabled = true
	return false

func _capture() -> void:
	pend_n -= 1
	if pend_n > 0:
		return
	shot_seen[pend] = true
	n_shot += 1
	var im: Image = root.get_texture().get_image()
	if root.use_hdr_2d and im.get_format() == Image.FORMAT_RGBAH:   # an HDR 2D root gives linear values: encode them, or the picture is far too dark
		im.convert(Image.FORMAT_RGBA8)
		im.linear_to_srgb()
	im.save_png("%s/%03d_%s.png" % [out, n_shot, pend.replace("/", "_").replace(" ", "")])
	pend = ""
	RenderingServer.render_loop_enabled = false
	Engine.time_scale = 1.0

func on_screen_chars(c: Node) -> int:
	# text the player sees on this screen (visible labels and rich text and buttons)
	var n := 0
	if c is CanvasItem and not (c as CanvasItem).visible:
		return 0
	if c is Label:
		n += (c as Label).text.length()
	elif c is RichTextLabel:
		n += (c as RichTextLabel).get_parsed_text().length()
	elif c is OptionButton:
		n += (c as OptionButton).text.length()
	elif c is Button:
		n += (c as Button).text.length()
	for k in c.get_children():
		n += on_screen_chars(k)
	return n

func n_buttons(c: Node) -> int:
	var n := 0
	if c is CanvasItem and not (c as CanvasItem).visible:
		return 0
	if c is BaseButton and not (c as BaseButton).disabled:
		n += 1
	for k in c.get_children():
		n += n_buttons(k)
	return n

func _process(_d: float) -> bool:
	f += 1
	if shots and f == 3:
		RenderingServer.render_loop_enabled = false
	if pend != "":
		_capture()
		return false
	if wait > 0:
		wait -= 1
		return false
	var lg = main.lg
	if not begun:
		if f < 8 or not ok("主菜单"):
			return false
		begun = true
		row({"k": "screen", "id": "main_menu", "chars": on_screen_chars(main.mnu.menu_root), "buttons": n_buttons(main.mnu.menu_root)})
		main.mnu.main_menu._new_game() if main.mnu.main_menu.has_method("_new_game") else main.mnu.open_league()
		wait = 6
		return false
	if lg.shell.playing():
		_scene(lg)
		return false
	if scene_key != "":
		row(scene_row)
		scene_key = ""
	if lg.tut.draft != null and lg.tut.draft.visible():
		_tdraft(lg)
		return false
	if lg.in_match:
		_match(lg)
		return false
	if not m.is_empty():
		m["score"] = str(m.get("score", ""))
		row(m)
		m = {}
		Engine.time_scale = 1.0
	if lg.view == "pick" and not lg.tut.running:
		if not ok("选第四人"):
			return false
		row({"k": "screen", "id": "pick4", "chars": on_screen_chars(lg.root), "buttons": n_buttons(lg.root)})
		var opts: Array = World.pick_options(lg.pick_world)
		lg._choose_pick("mute" if opts.has("mute") else str(opts[0]))
		wait = 4
		return false
	if lg.season.is_empty():
		return false
	if lg.view == "series":
		_series(lg)
		return false
	return _hub(lg)

# ---------------------------------------------------------------- story
func _scene(lg) -> void:
	var sh = lg.shell
	var key: String = str(sh._desc.get("title", "")) + "|" + str(sh._desc.get("show", "cg"))
	if key != scene_key:
		if scene_key != "":
			row(scene_row)
		scene_key = key
		scene_row = {"k": "scene", "title": str(sh._desc.get("title", "")), "show": str(sh._desc.get("show", "cg")), "beats": 0, "chars": 0,
			"choices": 0, "choice_chars": 0, "clicks": 0, "bg": str(sh._desc.get("bg", "")), "week": _wk(lg)}
		last_text = ""
		wait = 3
		return
	if sh._phase == "choices":
		var ch: Array = sh._desc["choices"]
		scene_row["choices"] = int(scene_row["choices"]) + 1
		for x in ch:
			scene_row["choice_chars"] = int(scene_row["choice_chars"]) + str(x).length()
		if Time.get_ticks_msec() - sh._choices_at < sh.choice_lock_ms + 30:
			scene_row["choices"] = int(scene_row["choices"]) - 1
			for x in ch:
				scene_row["choice_chars"] = int(scene_row["choice_chars"]) - str(x).length()
			return
		if not ok("剧情选项_" + str(sh._desc.get("title", ""))):
			scene_row["choices"] = int(scene_row["choices"]) - 1
			for x in ch:
				scene_row["choice_chars"] = int(scene_row["choice_chars"]) - str(x).length()
			return
		var pick := -1
		for i in ch.size():
			if bool(sh._desc["avail"][i]):
				pick = i
				break
		scene_row["clicks"] = int(scene_row["clicks"]) + 1
		sh._choose(pick)
		wait = 2
		return
	if sh._bi < sh._beats.size():
		var b: Dictionary = sh._beats[sh._bi]
		if int(scene_row["beats"]) == 1 and not ok("剧情_" + str(sh._desc.get("title", ""))):
			return
		scene_row["beats"] = int(scene_row["beats"]) + 1
		scene_row["chars"] = int(scene_row["chars"]) + str(b.get("t", "")).length()
	elif bool(sh._desc.get("burst", false)) and int(scene_row["beats"]) == 0:
		for b in sh._beats:
			scene_row["chars"] = int(scene_row["chars"]) + str(b.get("t", "")).length()
			scene_row["beats"] = int(scene_row["beats"]) + 1
	scene_row["clicks"] = int(scene_row["clicks"]) + 1
	if sh._bi >= sh._beats.size() and sh._phase == "reply":
		sh._close()
	else:
		sh._next()
	wait = 1

func _wk(lg) -> String:
	if lg.season.is_empty():
		return "序章"
	return lg._stage_label()

# ---------------------------------------------------------------- tutorial draft
func _tdraft(lg) -> void:
	var dr = lg.tut.draft
	if not ok("教学禁选"):
		return
	if T.draft_done(dr.d):
		row({"k": "draft", "id": "tutorial", "human_steps": int(m.get("hs", 0)), "week": "序章"})
		dr._start_match()
		wait = 3
		return
	if dr._human_turn():
		var cur: Array = T.draft_current(dr.d)
		var opts: Array = T.available(dr.d, str(cur[0]), 0)
		var pick: String = "falcon" if str(cur[0]) == "ban" and opts.has("falcon") else str(opts[0])
		row({"k": "decide", "id": "tutorial_" + str(cur[0]), "options": opts.size()})
		dr._choose(pick)
		dr._choose(pick)
		wait = 4

# ---------------------------------------------------------------- matches
func _match(lg) -> void:
	var gm = main.gm
	var cur_id: String = str(lg.tut._match_id) if str(lg.tut._match_id) != "" else "league"
	if not m.is_empty() and str(m["id"]) != cur_id:
		row(m)
		m = {}
	if m.is_empty():
		var tid: String = str(lg.tut._match_id)
		m = {"k": "match", "id": tid if tid != "" else "league", "buy": 0.0, "live": 0.0, "over": 0.0, "rounds": 0, "kills": 0, "week": _wk(lg), "f0": f}
		if tid == "m1_dummy":
			m["dummy"] = 0
		Engine.time_scale = 1.0
	if str(m["id"]) == "m1_dummy":
		_dummy(lg)
		return
	if not gm.autopilot:
		gm.set_autopilot(true)
	if gm.rounds == null:
		return
	var st: String = str(gm.rounds.phase) if "phase" in gm.rounds else ""
	m["st"] = st
	m["score"] = str(gm.rounds.score)
	m["t"] = float(gm.t)
	if gm.state == C.S.END:
		if not m.has("end_wait"):
			m["end_wait"] = 1
			Engine.time_scale = 1.0
			wait = 30
			return
		if not ok("对局结束_" + str(m["id"]) + str(real_maps)):
			return
		lg.on_match_done()
		wait = 3
		return
	# mostly fast, normal speed for the pictures
	var t: float = float(gm.t)
	var k: int = int(t / 6.0)
	Engine.time_scale = speed
	if shots and int(m.get("shot_k", -1)) != k and int(m.get("shots", 0)) < 26:
		m["shot_k"] = k
		m["shots"] = int(m.get("shots", 0)) + 1
		ok("对局_%s%d_%ds" % [str(m["id"]), real_maps, int(t)])

func _dummy(lg) -> void:
	var gm = main.gm
	var p = gm.player
	m["dummy"] = int(m["dummy"]) + 1
	m["t"] = float(m["dummy"]) / 60.0
	if int(m["dummy"]) >= 40 and not ok("木桩教学"):
		return
	var h = lg.tut.hints
	if int(m["dummy"]) % 600 == 0:
		print("dummy ", m["dummy"], " step ", h.current_id(), " moved ", lg.tut._moved, " state ", gm.state, " paused ", gm.paused, " t ", gm.t)
	match h.current_id():
		"move":
			p.position += Vector2(8, 0) * (1.0 if (int(m["dummy"]) / 20) % 2 == 0 else -1.0)
		"aim":
			p.stats["atk_hit"] = float(p.stats.get("atk_hit", 0.0)) + 0.1
		"rclick":
			lg.tut._charge_max = 1.0
			p.cds["w"] = 5.0
		"cast":
			for s in ["q", "e", "r"]:
				p.cds[s] = 5.0

# ---------------------------------------------------------------- series
var sdec := 0
func _series(lg) -> void:
	var bc = lg.bc
	var st: String = bc.stage
	var tagw: String = _wk(lg)
	match st:
		"veto":
			var v: Dictionary = lg.cur["veto"]
			if Draft.veto_action(v) != "done" and Draft.veto_side(v) == lg.human_side:
				if not ok("转播_地图禁选"): return
				row({"k": "decide", "id": "veto", "options": Draft.veto_left(v).size(), "week": tagw, "chars": on_screen_chars(bc.root)})
				lg._human_veto(str(Draft.veto_left(v)[0]))
				wait = 2
			else:
				wait = 6
		"lineup":
			if not ok("转播_首发"): return
			row({"k": "decide", "id": "lineup", "options": 12, "week": tagw, "chars": on_screen_chars(bc.root)})
			lg._start_map_draft()
			wait = 3
		"draft":
			var d: Dictionary = lg.cur["draft"]
			if Draft.done(d):
				if not ok("转播_对阵"): return
				row({"k": "versus", "week": tagw, "chars": on_screen_chars(bc.root)})
				if real_maps < max_real_maps:
					real_maps += 1
					lg._play_map(real_maps % 2 == 1)
				else:
					row({"k": "match", "id": "league_avg", "week": tagw, "t": -1.0})
					lg._quick_map()
				wait = 3
			elif int(Draft.current(d)[1]) == lg.human_side:
				var cur: Array = Draft.current(d)
				if not ok("转播_禁选_" + str(cur[0])): return
				var av: Array = Draft.available(d, lg.human_side, str(cur[0]))
				row({"k": "decide", "id": "hero_" + str(cur[0]), "options": av.size(), "week": tagw, "chars": on_screen_chars(bc.root)})
				lg._auto_human_step()
				wait = 2
			else:
				wait = 6
		"map":
			if not ok("转播_单图结算"): return
			row({"k": "result", "id": "map", "week": tagw, "chars": on_screen_chars(bc.root)})
			bc._ack_map()
			wait = 3
		"result":
			if not ok("转播_系列赛结算"): return
			row({"k": "result", "id": "series", "week": tagw, "score": str(lg.cur["score"]), "won": str(lg.cur["winner"]) == str(lg.season["human"]), "chars": on_screen_chars(bc.root)})
			lg._back_to_hub()
			wait = 3
		_:
			wait = 3

# ---------------------------------------------------------------- hub
var hub_tour := false
func _hub(lg) -> bool:
	var s: Dictionary = lg.season
	if not hub_tour:
		if not ok("基地房间"): return false
		hub_tour = true
		row({"k": "screen", "id": "room", "chars": on_screen_chars(lg.shell.root), "buttons": n_buttons(lg.shell.root)})
		lg.shell.set_device("pc")
		wait = 4
		tour = ["", "cal", "league", "team", "market", "finance", "web", "chat", "notes"]
		return false
	if not tour.is_empty():
		_tour(lg)
		return false
	var stg: String = lg._stage_label()
	if stg != last_stage:
		if last_stage != "":
			weeks_done += 1
		last_stage = stg
		row({"k": "week", "week": stg, "money": Finance.money(s["world"]), "date": Calendar.today_text(s)})
		if weeks_done >= max_weeks:
			row({"k": "end"})
			return true
	if not Story.pending(s).is_empty():
		# phone / PC messages that wait for the player
		var it: Dictionary = Story.pending(s)[0]
		var d: Dictionary = Story.describe(s, it)
		if bool(d.get("scene", false)):
			lg._play_scene(it)
			wait = 2
			return false
		var ch: Array = d.get("choices", [])
		row({"k": "message", "title": str(d.get("title", "")), "chars": str(d.get("text", "")).length(), "choices": ch.size(), "week": stg})
		lg._choose_event(int(it["uid"]), 0)
		wait = 2
		return false
	if str(s["phase"]) == "done":
		if not ok("赛季结束桌面"): return false
		row({"k": "season_end", "week": stg, "champ": str(s.get("champion", ""))})
		row({"k": "end"})
		return true
	var hs: Dictionary = Season.human_series(s)
	if Calendar.day(s) == Calendar.MATCH_DAY and not hs.is_empty() and not Series.done(hs):
		if not ok("比赛日桌面"): return false
		lg._open_series(hs)
		row({"k": "click", "id": "enter_series", "week": stg})
		wait = 3
		return false
	lg._advance_cal()
	row({"k": "click", "id": "advance", "week": stg, "to": Calendar.today_text(s)})
	wait = 2
	return false

var tour: Array = []
var tour_shown := ""
func _tour(lg) -> void:
	var a: String = str(tour[0])
	if a == "":
		if not ok("电脑桌面"): return
		row({"k": "screen", "id": "desktop", "chars": on_screen_chars(lg.shell.root), "buttons": n_buttons(lg.shell.root)})
		tour.pop_front()
		return
	if tour_shown != a:
		tour_shown = a
		lg._open_app(a)
		wait = 4
		return
	if not ok("应用_" + a):
		return
	var pages: Array = lg._app_def(a)[2]
	for pg in pages:
		lg._set_tab(str(pg[0]))
		row({"k": "screen", "id": a + "/" + str(pg[0]), "chars": on_screen_chars(lg.shell.root), "buttons": n_buttons(lg.shell.root)})
	lg._set_tab(str(pages[0][0]))
	tour.pop_front()
	if tour.is_empty():
		lg._close_app()
	wait = 3
