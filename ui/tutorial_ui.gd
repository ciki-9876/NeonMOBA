extends Node
## 新手流程「前世 · 开端」的流程推进（docs/design/新手流程设计.md）：第一次开新生涯时按 FLOW 逐幕播放剧情、对局和简化禁选，
## 之后每次开新生涯播「前世 · 回顾」，最后都接「重生 → 选第四人」。规则在 game/story/tutorial.gd，文本在 game/story/tutorial_db.gd。
## 这一段发生在赛季创建之前：选人页（view "pick"）一直垫在剧情后面，流程结束时它就露出来。
const C = preload("res://game/consts.gd")
const T = preload("res://game/story/tutorial.gd")
const DB = preload("res://game/story/tutorial_db.gd")
const HintsT = preload("res://game/story/hints.gd")
const DraftT = preload("res://ui/tutorial_draft.gd")
const Meta = preload("res://game/league/meta.gd")
const HeroesDB = preload("res://heroes_db.gd")
const Builds = preload("res://game/builds.gd")

const Opening = preload("res://ui/story/opening.gd")

const OK_SHOW := 1.2            # seconds a ticked-off step stays on the bar
const DUMMY_DONE_SHOW := 3.0
const COND_STEPS := ["buy_late", "down", "orb"]     # popups that are not part of the ordered list

var lg                          # ui/league_ui.gd
var hints := HintsT.new()
var draft: DraftT
var arch: Dictionary = {}
var pl: Dictionary = {}         # the prelife record being written
var queue: Array = []
var on_finish: Callable
var running := false
## the old story in pictures and text (tests without a screen; GM: its matches wait there until the fights are put into the opening)
static var plain := DisplayServer.get_name() == "headless"
var opening: Opening
var skipped_all := false

var _bar: PanelContainer
var _bar_lbl: Label
var _bar_foot: Label
var _match_id := ""
var _match: Dictionary = {}
var _ours_hero := ""
var _draft_state: Dictionary = {}
var _ok_text := ""
var _ok_t := 0.0
var _moved := 0.0
var _last_pos := Vector2.INF
var _charge_max := 0.0
var _cd_seen := {}
var _hit_base := 0.0
var _done_t := 0.0
var _down_shown := false
var _late_shown := false
var _pop := ""                  # a conditional popup currently on the bar

func build(parent: Control) -> void:
	draft = DraftT.new()
	draft.lg = lg
	draft.hints = hints
	draft.build(parent)
	_bar = PanelContainer.new()
	_bar.add_theme_stylebox_override("panel", lg.hd._block(Tok.a(Tok.BG1, 0.97), Tok.AMBER, 18, 12))
	lg.hd._place(_bar, Control.PRESET_TOP_LEFT, 16, 84, 344, 60)   # a narrow card on the left: the banner under the score and the shop on the right stay free
	_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bar.visible = false
	var v := VBoxContainer.new()
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bar.add_child(v)
	_bar_lbl = lg.hd._label(Tok.TX_16, Tok.T1, HORIZONTAL_ALIGNMENT_LEFT)
	_bar_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(_bar_lbl)
	_bar_foot = lg.hd._label(Tok.TX_12, Tok.T3, HORIZONTAL_ALIGNMENT_LEFT)
	_bar_foot.text = "Esc 暂停 · 暂停时按 Q 可以跳过这一场（按「赢」继续）"
	v.add_child(_bar_foot)
	lg.hd.ui_root.add_child(_bar)

# ============================================================ entry
## `a` = the archive (user://meta.sav); `done` is called when the story has run and the pick page may take over
## from: GM starts the opening at this scene
func begin(a: Dictionary, done: Callable, from := -1) -> void:
	arch = a
	on_finish = done
	running = true
	skipped_all = false
	_ours_hero = ""
	_draft_state = {}
	_match_id = ""
	lg.prologue_stage = 2
	var blk := T.block(arch)
	pl = T.record(arch)
	hints.learnt = (blk["steps"] as Dictionary).duplicate()
	if from >= 0:
		play_opening(from, 99, false)
	elif plain:
		if T.is_done(arch):
			_review_prompt()
		else:
			_first_prompt()
	elif int(arch.get("lives", 0)) > 0:                     # a life is over: he comes back
		_review_prompt()
	else:
		play_opening(int(blk.get("op", 0)) if not T.is_done(arch) else 0)

# ============================================================ 开篇（ui/story/opening.gd）
func play_opening(from: int, to := 99, ask := true) -> void:
	var blk := T.block(arch)
	if opening != null and is_instance_valid(opening):
		opening.queue_free()
	opening = Opening.new()
	lg.hd.ui_root.add_child(opening)
	opening.last = to
	opening.step.connect(func(i: int) -> void:
		if to == 99:
			blk["op"] = i
			blk["op_rec"] = opening.rec.duplicate()
			Meta.save_archive(arch))
	opening.ended.connect(_opening_over)
	opening.left.connect(func() -> void:
		stop_opening()
		running = false
		lg.prologue_stage = 0
		lg._to_menu())
	opening.begin(from, (blk.get("op_rec", {}) as Dictionary).duplicate() if from > 0 else {}, ask)

func stop_opening() -> void:
	if opening != null and is_instance_valid(opening):
		opening.queue_free()
	opening = null

func _opening_over(_whole: bool) -> void:
	var rec: Dictionary = opening.rec
	for k in rec:
		if pl.has(k):
			pl[k] = str(rec[k]) in ["true", "yes"] if typeof(pl[k]) == TYPE_BOOL else str(rec[k])
	pl["x2"] = "win"
	pl["x5"] = "lose"
	pl["ban_falcon"] = true
	var blk := T.block(arch)
	blk["name"] = str(rec.get("name", "Ash"))
	blk.erase("op")
	blk.erase("op_rec")
	stop_opening()
	_finish()

func _say(text: String) -> Array:
	return [{"s": "", "name": "", "t": text}]

var _picked := -1

func _first_prompt() -> void:
	_picked = -1
	var desc := {"title": "前世 · 开端", "bg": "cg_cafe_night", "show": "cg", "avail": [true, true],
		"beats": [{"s": "", "name": "", "t": "在回到五年前之前，先看一段你记得的开头：一个大学生，几个朋友，和一些你本来不该忘的人。"}],
		"choices": ["从头开始（约 25 分钟，每场对战都能跳过）", "跳过新手剧情，直接从重生开始"]}
	lg.shell.play_scene(desc, _first_choice, _first_close, false)

func _first_choice(i: int) -> Array:
	if i < 0:
		return []
	_picked = i
	return _say("好。" if i == 0 else "也好。你已经知道该怎么打了。")

func _first_close() -> void:
	if _picked != 0:          # skipped (or closed without a choice, as the headless tests do)
		skipped_all = true
		var steps := []
		for id in DB.AFTER:
			steps.append(["scene", id])
		_run(steps)
	else:
		_run(DB.FLOW)

func _review_prompt() -> void:
	_picked = -1
	var desc := {"title": "前世 · 回顾", "bg": "cg_empty_cafe", "show": "cg", "avail": [true, true],
		"beats": [{"s": "", "name": "", "t": "你闭上眼。前世的事，一件一件浮上来。"}],
		"choices": ["回想一遍（约 1 分钟）", "不用了，直接重生"]}
	lg.shell.play_scene(desc, _review_choice, _review_close, false)

func _review_choice(i: int) -> Array:
	if i < 0:
		return []
	_picked = i
	return _say("……")

func _review_close() -> void:
	var steps := []
	if _picked == 0:
		for id in DB.REVIEW:
			steps.append(["scene", id])
	for id in DB.AFTER:
		steps.append(["scene", id])
	_run(steps)

# ============================================================ the flow
func _run(steps: Array) -> void:
	queue = steps.duplicate()
	_next()

func _next() -> void:
	if queue.is_empty():
		_finish()
		return
	var st: Array = queue.pop_front()
	match str(st[0]):
		"scene":
			_play_scene(str(st[1]))
		"branch":
			var ids := T.scenes_of(st, pl)
			var pre := []
			for id in ids:
				pre.append(["scene", id])
			queue = pre + queue
			_next()
		"match":
			_play_match(str(st[1]))
		"draft":
			_play_draft()
		_:
			_next()

func _play_scene(id: String) -> void:
	_bar.visible = false
	var sc: Dictionary = DB.SCENES[id]
	lg.root.visible = true
	lg.shell.play_scene(T.describe(sc, pl), _scene_choice.bind(sc), _next, false)

func _scene_choice(i: int, sc: Dictionary) -> Array:
	return T.choose(sc, i, pl) if i >= 0 else []

func _finish() -> void:
	running = false
	_bar.visible = false
	var blk := T.block(arch)
	blk["done"] = true
	if not skipped_all:
		blk["seen"] = true
		blk["prelife"] = pl.duplicate()
		Meta.note_met(arch, ["hero_pc", "chen", "guwb", "prince", "bear", "fish", "zhou"], "前世 · 开端" if plain else "开篇")   # D45
	blk["steps"] = hints.learnt.duplicate()
	Meta.save_archive(arch)
	lg.prologue_stage = 0
	if on_finish.is_valid():
		on_finish.call()

# ============================================================ simplified draft (act 5)
func _play_draft() -> void:
	_bar.visible = false
	lg.root.visible = false
	hints.start("draft", DB.STEPS["draft"], hints.learnt)
	draft.on_done = _draft_done
	draft.start(_draft_done)

func _draft_done(d: Dictionary) -> void:
	_draft_state = d
	pl["ban_falcon"] = T.banned_falcon(d)
	lg.root.visible = true
	_next()

# ============================================================ matches
func _play_match(id: String) -> void:
	_bar.visible = false
	if id == "m2_trial" and _ours_hero == "":
		_choose_hero(id)
		return
	_start_match(id)

func _choose_hero(id: String) -> void:
	var desc := {"title": "校队选拔 · 选英雄", "bg": "cg_campus_club", "show": "cg", "avail": [true, true],
		"beats": [{"s": "chen", "name": "陈一帆", "t": "老江，这把你用什么？烬星是远程炮台，蓄力右键能轰一大片；绯刃是近战刺客，要贴脸，打起来很爽。"},
			{"s": "", "name": "", "t": "（两个都是输出位。选一个你想试试的。）"}],
		"choices": ["烬星 · 远程输出", "绯刃 · 近战刺客"]}
	lg.root.visible = true
	lg.shell.play_scene(desc, _hero_choice, _start_match.bind(id), false)

func _hero_choice(i: int) -> Array:
	if i < 0:
		return []
	_ours_hero = ["ember", "blade"][i]
	return _say("你选了%s。" % ("烬星" if i == 0 else "绯刃"))

func match_active() -> bool:
	return _match_id != ""

func _start_match(id: String) -> void:
	var m: Dictionary = DB.MATCHES[id]
	_match_id = id
	_match = T.build_match(id, _ours_hero, _draft_state)
	var group: String = str(m.get("steps", ""))
	if group != "":
		hints.start(group, _ordered(DB.STEPS[group]), hints.learnt, {"n": int(m.get("to_win", 1))})
	else:
		hints.start("", [], hints.learnt)
	_reset_samples()
	_ok_t = 0.0
	_pop = ""
	lg.cur = {}
	lg.human_side = 0
	lg.match_swap = false
	lg.in_match = true
	lg.root.visible = false
	lg.bc.hide_all()
	lg.hd.center_lbl.text = ""
	lg.hd.sub_lbl.text = ""
	var seed: int = (lg.pick_seed + 17 * (DB.MATCHES.keys().find(id) + 1)) % 1000000
	_match["setup"]["revive_free"] = true
	lg.gm._start_rounds(_match["a"], _match["b"], 1, seed, _match["setup"])
	lg.gm.tut_recommend = []
	if str(m.get("steps", "")) == "rounds" and not (_match["a"] as Array).is_empty():
		lg.gm.tut_recommend = (Builds.plans(str(_match["a"][0]))[0]["list"] as Array).slice(0, 2)
	_bar.visible = true
	_show_bar()

func _ordered(defs: Array) -> Array:
	var out := []
	for d in defs:
		if not COND_STEPS.has(str(d["id"])):
			out.append(d)
	return out

func _reset_samples() -> void:
	_moved = 0.0
	_last_pos = Vector2.INF
	_charge_max = 0.0
	_cd_seen = {}
	_hit_base = -1.0
	_done_t = 0.0
	_down_shown = false
	_late_shown = false

## called by ui/league_ui.gd when the match screen is closed (or abandoned: counts as a win)
func on_match_done(abandon: bool) -> void:
	var id := _match_id
	var gm = lg.gm
	var won: bool = T.won(int(gm.winner) if gm.state == C.S.END else -1, abandon)
	_match_id = ""
	var key: String = str(DB.MATCHES[id].get("result", ""))
	if key != "":
		pl[key] = "win" if won else "lose"
	gm.tut_recommend = []
	gm.state = C.S.SELECT
	gm._clear_world()
	lg._redraw_world()
	lg.hd.hud.visible = false
	lg.hd.center_lbl.text = ""
	lg.hd.sub_lbl.text = ""
	lg.shp._close_shop()
	lg.root.visible = true
	_bar.visible = false
	_next()

# ============================================================ the hint bar
func _process(delta: float) -> void:
	if _match_id == "" or lg == null:
		return
	var gm = lg.gm
	if gm.state != C.S.PLAY or gm.player == null:
		return
	if _ok_t > 0.0:
		_ok_t -= delta
	_sample(delta)
	_show_bar()

func _tick(id: String) -> void:
	var text := ""
	for s in hints.steps:
		if str(s["id"]) == id:
			text = str(s["text"])
	if hints.complete(id):
		_ok_text = text
		_ok_t = OK_SHOW

func _sample(delta: float) -> void:
	var gm = lg.gm
	var p = gm.player
	var r = gm.rounds
	# the dummy practice: the ordered "ops" steps
	match hints.current_id():
		"move":
			if _last_pos != Vector2.INF:
				_moved += p.position.distance_to(_last_pos)
			_last_pos = p.position
			if _moved >= 400.0:
				_tick("move")
		"aim":
			var hits: float = float(p.stats.get("atk_hit", 0.0))
			if _hit_base < 0.0:
				_hit_base = hits
			if hits - _hit_base >= 3.0:
				_tick("aim")
		"rclick":
			if p.charging == "w":
				_charge_max = maxf(_charge_max, float(p.charge))
			elif float(p.cds["w"]) > 0.0 and _charge_max >= 0.9:
				_tick("rclick")
			elif p.charging != "w":
				_charge_max = 0.0
		"cast":
			var need := 0                       # a passive never goes on cooldown: only what can be cast counts
			for s in ["q", "e", "r"]:
				if p.sdef[s]["type"] == "passive":
					continue
				need += 1
				if float(p.cds[s]) > 0.0:
					_cd_seen[s] = true
			if _cd_seen.size() >= need:
				_tick("cast")
		"ops_done":
			_done_t += delta
			if _done_t >= DUMMY_DONE_SHOW:
				on_match_done(false)
				return
		"buy":
			if p.inv.size() > 0:
				_tick("buy")
			elif r != null and r.phase != "buy":
				hints.skip_if_pending("buy")
		"core":
			if float(p.stats.get("core_time", 0.0)) >= 2.0:
				_tick("core")
		"round":
			if r != null and r.history.size() >= 1:
				_tick("round")
	# conditional popups
	_pop = ""
	if r != null and hints.group == "rounds":
		if r.phase == "buy" and not _late_shown and hints.current_id() == "buy" and r.time_left() < 5.0 and p.inv.is_empty():
			_pop = "buy_late"
		if p.dead and p.revive_wait and r.phase == "live":
			_pop = "down"
			_down_shown = true
		elif not r.orb.is_empty() and int(r.orb["team"]) == p.team and r.phase == "live" and not p.dead:
			_pop = "orb"
	if _pop == "" and _down_shown:
		_down_shown = false
		hints.learnt["down"] = true

func _pop_text(id: String) -> String:
	for d in DB.STEPS["rounds"]:
		if str(d["id"]) == id:
			return str(d["text"])
	return ""

func _show_bar() -> void:
	if _match_id == "":
		return
	var txt := ""
	var col: Color = Tok.T1
	if _pop != "":
		txt = "提示 · " + _pop_text(_pop)
		col = Tok.WARN
	elif _ok_t > 0.0:
		txt = "完成 · " + _ok_text
		col = Tok.WIN
	elif not hints.finished():
		txt = "提示 · " + str(hints.current()["text"])
	_bar.visible = txt != ""
	if txt != "":
		_bar_lbl.text = txt
		_bar_lbl.label_settings.font_color = col
