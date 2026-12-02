extends RefCounted
## M4-5 转播包装: the full-screen broadcast screens of a league series — map veto, 4 选 3 lineup, hero draft (禁选
## 界面) and the series result (系列赛结算). It only shows state and turns clicks into calls on the league UI (`lg`,
## ui/league_ui.gd); all rules stay in game/league/*.gd. Human turns have a countdown: when it runs out the AI
## suggestion is played for the human club (lg._auto_human_step).
## Design: docs/design/比赛日转播设计.md

const HeroesDB = preload("res://heroes_db.gd")
const Maps = preload("res://game/maps.gd")
const Draft = preload("res://game/league/draft.gd")
const Series = preload("res://game/league/series.gd")
const World = preload("res://game/league/world.gd")
const Profiles = preload("res://game/profiles.gd")
const Stories = preload("res://game/league/stories.gd")
const Cast = preload("res://game/league/cast_db.gd")

const W := 1280.0
const H := 720.0
const CYAN := Color(0.37, 0.91, 1.0)
const RED := Color(1.0, 0.42, 0.42)
const GOLD := Color(1.0, 0.82, 0.25)
const DIM := Color(0.54, 0.57, 0.72)
const INK := Color(0.9, 0.92, 1.0)
const ROLE_COL := {"tank": Color(0.42, 0.69, 1.0), "carry": Color(1.0, 0.54, 0.42), "support": Color(0.42, 1.0, 0.6)}
## seconds a human step may take: map veto, hero ban, hero pick
const LIMIT_VETO := 30.0
const LIMIT_BAN := 30.0
const LIMIT_PICK := 40.0
const WIN_LINES := {"semi": "晋级总决赛", "final": "夺得总冠军", "promo": "赢下升降级附加赛", "group": "赢下小组赛"}

var lg                      # ui/league_ui.gd
var root: Control
var content: Control
var t_left := 0.0
var t_key := ""
var t_active := false
var t_lbl: Label
var t_bar: ColorRect
var t_max := 30.0
var stage := ""             # veto | lineup | draft | result ("" = hidden)

func build(parent: Control) -> void:
	root = Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	root.visible = false
	parent.add_child(root)
	var bg := ColorRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.02, 0.015, 0.06, 1.0)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(bg)
	content = Control.new()
	content.set_anchors_preset(Control.PRESET_FULL_RECT)
	content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(content)

func visible() -> bool:
	return root != null and root.visible

func hide_all() -> void:
	if root != null:
		root.visible = false
	stage = ""
	t_active = false
	t_key = ""

## the countdown (called every frame by the league UI)
func tick(delta: float) -> void:
	if root == null or not root.visible or not t_active:
		return
	t_left -= delta
	_paint_timer()
	if t_left <= 0.0:
		t_active = false
		lg._auto_human_step()

func _paint_timer() -> void:
	if t_lbl == null or not is_instance_valid(t_lbl):
		return
	var s: int = maxi(0, int(ceil(t_left)))
	t_lbl.text = "%02d" % s
	t_lbl.label_settings.font_color = RED if t_left <= 10.0 else GOLD
	if t_bar != null and is_instance_valid(t_bar):
		t_bar.size.x = 464.0 * clampf(t_left / maxf(1.0, t_max), 0.0, 1.0)
		t_bar.color = RED if t_left <= 10.0 else GOLD

# ============================================================ builders
func _clear() -> void:
	for n in content.get_children():
		content.remove_child(n)
		n.queue_free()
	t_lbl = null
	t_bar = null

func _lbl(parent: Control, text: String, size: int, col: Color, x: float, y: float, w: float, align := HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var l: Label = lg.hd._label(size, col, align)
	l.text = text
	l.position = Vector2(x, y)
	l.size = Vector2(w, float(size) * 1.45)
	l.clip_text = true
	parent.add_child(l)
	return l

func _rich(parent: Control, text: String, size: int, x: float, y: float, w: float) -> RichTextLabel:
	var r: RichTextLabel = lg.shp._rt(size)
	r.text = text
	r.position = Vector2(x, y)
	r.size = Vector2(w, 20)
	parent.add_child(r)
	return r

func _box(parent: Control, x: float, y: float, w: float, h: float, bg: Color, border: Color, bw := 2) -> Panel:
	var p := Panel.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(bw)
	sb.set_corner_radius_all(6)
	p.add_theme_stylebox_override("panel", sb)
	p.position = Vector2(x, y)
	p.size = Vector2(w, h)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(p)
	return p

func _rect(parent: Control, x: float, y: float, w: float, h: float, col: Color) -> ColorRect:
	var r := ColorRect.new()
	r.color = col
	r.position = Vector2(x, y)
	r.size = Vector2(w, h)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(r)
	return r

func _sprite(parent: Control, hid: String, x: float, y: float, sz: float, tint := Color.WHITE) -> void:
	if not HeroesDB.HEROES.has(hid):
		return
	var key: String = str(HeroesDB.HEROES[hid]["sprite"]) + "_0"
	if not lg.gm.TEX.has(key):
		return
	var tr := TextureRect.new()
	tr.texture = lg.gm.TEX[key]
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	tr.position = Vector2(x, y)
	tr.size = Vector2(sz, sz)
	tr.modulate = tint
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(tr)

func _button(parent: Control, text: String, cb: Callable, x: float, y: float, w: float) -> Button:
	var b: Button = lg._btn(text, cb, w)
	b.position = Vector2(x, y)
	b.size = Vector2(w, 38)
	parent.add_child(b)
	return b

## a transparent click area over a card; hover shows a gold frame
func _hit(parent: Control, x: float, y: float, w: float, h: float, cb: Callable) -> void:
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.flat = false
	var empty := StyleBoxFlat.new()
	empty.bg_color = Color(0, 0, 0, 0)
	empty.set_border_width_all(0)
	var hov := StyleBoxFlat.new()
	hov.bg_color = Color(1.0, 0.85, 0.3, 0.12)
	hov.border_color = GOLD
	hov.set_border_width_all(3)
	hov.set_corner_radius_all(6)
	b.add_theme_stylebox_override("normal", empty)
	b.add_theme_stylebox_override("hover", hov)
	b.add_theme_stylebox_override("pressed", hov)
	b.add_theme_stylebox_override("focus", empty)
	b.position = Vector2(x, y)
	b.size = Vector2(w, h)
	b.pressed.connect(cb)
	parent.add_child(b)

## colour of a series side: the human club is always cyan; without one side 0 is cyan
func scol(side: int) -> Color:
	var hs: int = lg.human_side
	if hs >= 0:
		return CYAN if side == hs else RED
	return CYAN if side == 0 else RED

func _hname(hid: String) -> String:
	return lg._hero_name(hid)

func _backdrop(s: Dictionary) -> void:
	var a: Color = scol(0)
	var b: Color = scol(1)
	_rect(content, 0, 0, W * 0.5, H, Color(a.r, a.g, a.b, 0.05))
	_rect(content, W * 0.5, 0, W * 0.5, H, Color(b.r, b.g, b.b, 0.05))
	_rect(content, 0, 0, W, 4, Color(a.r, a.g, a.b, 0.9))
	_rect(content, W * 0.5, 0, W * 0.5, 4, Color(b.r, b.g, b.b, 0.9))

## the top banner: both teams, the series score, what is being played
func _header(s: Dictionary, sub: String) -> void:
	_rect(content, 0, 4, W, 92, Color(0.04, 0.03, 0.1, 0.96))
	_rect(content, 0, 96, W, 2, Color(1, 1, 1, 0.12))
	var ta: String = lg._tname(str(s["a"]))
	var tb: String = lg._tname(str(s["b"]))
	_lbl(content, ta, 32, scol(0), 24, 22, 410)
	_lbl(content, tb, 32, scol(1), W - 24 - 410, 22, 410, HORIZONTAL_ALIGNMENT_RIGHT)
	_lbl(content, "%d  :  %d" % [int(s["score"][0]), int(s["score"][1])], 44, GOLD, W * 0.5 - 120, 16, 240, HORIZONTAL_ALIGNMENT_CENTER)
	_lbl(content, lg._series_label(s), 15, DIM, W * 0.5 - 220, 68, 440, HORIZONTAL_ALIGNMENT_CENTER)
	_lbl(content, sub, 14, DIM, 24, 68, 400)
	var best: int = int(s.get("best_of", 3))
	var need: int = best / 2 + 1
	for side in 2:
		for i in need:
			var on: bool = i < int(s["score"][side])
			var px: float = (24.0 + float(i) * 22.0) if side == 0 else (W - 24.0 - 14.0 - float(i) * 22.0)
			_box(content, px, 4.0 + 0.0, 14, 5, scol(side) if on else Color(1, 1, 1, 0.12), Color(0, 0, 0, 0), 0)

## the bottom bar: the status line and the action buttons (right-aligned)
func _footer(text: String, btns: Array) -> void:
	_rect(content, 0, H - 84, W, 84, Color(0.04, 0.03, 0.1, 0.96))
	_rect(content, 0, H - 84, W, 2, Color(1, 1, 1, 0.12))
	var lab: Label = _lbl(content, text, 17, INK, 24, H - 62, 560)
	lab.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lab.clip_text = false
	lab.size.y = 54
	var x: float = W - 24.0
	for i in range(btns.size() - 1, -1, -1):
		var bt: Array = btns[i]
		var w: float = float(bt[2])
		x -= w
		_button(content, str(bt[0]), bt[1], x, H - 58, w)
		x -= 10.0

# ============================================================ entry
## everything of the series on screen: dispatches on the series state
func show_series() -> void:
	var s: Dictionary = lg.cur
	if s.is_empty():
		hide_all()
		return
	root.visible = true
	_clear()
	_backdrop(s)
	if Series.done(s):
		stage = "result"
		t_active = false
		_show_result(s)
		return
	var v: Dictionary = s["veto"]
	if Draft.veto_action(v) != "done":
		stage = "veto"
		_show_veto(s, v)
		return
	var d: Dictionary = s["draft"]
	if d.is_empty():
		stage = "lineup"
		t_active = false
		_show_lineup(s)
		return
	stage = "draft"
	_show_draft(s, d)

## arm the countdown for a human step; the key tells a new step from a redraw of the same one
func _arm(key: String, limit: float, on: bool) -> void:
	if not on:
		t_active = false
		t_key = ""
		return
	if key != t_key:
		t_key = key
		t_left = limit
	t_max = limit
	t_active = true

func _timer_block(y: float, human_turn: bool, who: String) -> void:
	if human_turn:
		t_lbl = _lbl(content, "", 40, GOLD, 408, y, 464, HORIZONTAL_ALIGNMENT_CENTER)
		_rect(content, 408, y + 58, 464, 8, Color(1, 1, 1, 0.1))
		t_bar = _rect(content, 408, y + 58, 464, 8, GOLD)
		_paint_timer()
	else:
		_lbl(content, "%s 思考中……" % who, 20, DIM, 408, y + 12, 464, HORIZONTAL_ALIGNMENT_CENTER)

# ============================================================ roster / team columns
## the club's players (veto and lineup stages): name, own role, overall rating, fatigue
func _roster_col(s: Dictionary, side: int, x: float) -> void:
	var w: Dictionary = lg.season["world"]
	var tid: String = Series.tid(s, side)
	var col: Color = scol(side)
	_box(content, x, 112, 380, 36, Color(col.r, col.g, col.b, 0.18), col)
	_lbl(content, lg._tname(tid), 20, col, x + 12, 117, 250)
	var y := 156.0
	for pid in World.team(w, tid)["players"]:
		var p: Dictionary = w["players"][pid]
		var role: String = str(p["role"])
		_box(content, x, y, 380, 70, Color(0.05, 0.04, 0.12, 0.9), Color(col.r, col.g, col.b, 0.35))
		_rect(content, x + 1, y + 1, 5, 68, ROLE_COL.get(role, DIM))
		_lbl(content, str(p["name"]), 20, INK, x + 18, y + 6, 200)
		_lbl(content, str(HeroesDB.ROLE_NAMES.get(role, role)), 14, ROLE_COL.get(role, DIM), x + 18, y + 38, 80)
		_lbl(content, "综合 %.1f" % World.rating(p), 15, GOLD, x + 250, y + 8, 120, HORIZONTAL_ALIGNMENT_RIGHT)
		var fat: float = float(p.get("fatigue", 0.0))
		if fat >= 60.0:
			_lbl(content, "疲劳 %d" % int(fat), 14, RED, x + 250, y + 38, 120, HORIZONTAL_ALIGNMENT_RIGHT)
		var sig := []
		for sh in p.get("sig", {}):
			sig.append(_hname(str(sh)))
		_lbl(content, "招牌 " + "、".join(PackedStringArray(sig)), 13, DIM, x + 100, y + 40, 150)
		y += 76.0
	_intel(tid, x, y + 4.0, col)

## 研究对手: the heroes a club played and banned this season
func _intel(tid: String, x: float, y: float, col: Color) -> void:
	var used: Array = Series.top_heroes(Series.hero_usage(lg.season, tid, "picks"), 3)
	var banned: Array = Series.top_heroes(Series.hero_usage(lg.season, tid, "bans"), 3)
	var a := []
	for u in used:
		a.append("%s×%d" % [_hname(str(u[0])), int(u[1])])
	var b := []
	for u in banned:
		b.append("%s×%d" % [_hname(str(u[0])), int(u[1])])
	_box(content, x, y, 380, 66, Color(0.04, 0.03, 0.1, 0.7), Color(col.r, col.g, col.b, 0.25), 1)
	_lbl(content, "本赛季常用  " + ("、".join(PackedStringArray(a)) if not a.is_empty() else "暂无数据"), 14, INK, x + 10, y + 6, 360)
	_lbl(content, "本赛季常禁  " + ("、".join(PackedStringArray(b)) if not b.is_empty() else "暂无数据"), 14, DIM, x + 10, y + 34, 360)

## the draft column of a side: three players with their picks, then the bans
func _team_col(s: Dictionary, d: Dictionary, side: int, x: float, roles: Dictionary) -> void:
	var tid: String = Series.tid(s, side)
	var col: Color = scol(side)
	var turn: bool = not Draft.done(d) and int(Draft.current(d)[1]) == side
	_box(content, x, 112, 380, 36, Color(col.r, col.g, col.b, 0.3 if turn else 0.14), col if turn else Color(col.r, col.g, col.b, 0.4))
	_lbl(content, lg._tname(tid) + ("  先手" if int(d.get("first", 0)) == side else ""), 20, col, x + 12, 117, 260)
	if turn:
		_lbl(content, "行动中", 15, GOLD, x + 270, 120, 100, HORIZONTAL_ALIGNMENT_RIGHT)
	var y := 156.0
	for role in Series.ROLE_ORDER:
		var p: Dictionary = roles[role]
		var hid: String = str(d["picks"][side].get(role, ""))
		var rc: Color = ROLE_COL.get(role, DIM)
		_box(content, x, y, 380, 96, Color(0.05, 0.04, 0.12, 0.92), Color(col.r, col.g, col.b, 0.8 if hid != "" else 0.3))
		_rect(content, x + 1, y + 1, 5, 94, rc)
		_box(content, x + 14, y + 14, 68, 68, Color(0.02, 0.02, 0.06, 1), Color(rc.r, rc.g, rc.b, 0.8 if hid != "" else 0.25))
		if hid != "":
			_sprite(content, hid, x + 16, y + 16, 64)
		else:
			_lbl(content, "?", 34, Color(1, 1, 1, 0.2), x + 14, y + 22, 68, HORIZONTAL_ALIGNMENT_CENTER)
		_lbl(content, str(p["name"]), 19, INK, x + 92, y + 6, 190)
		_lbl(content, str(HeroesDB.ROLE_NAMES.get(role, role)), 13, rc, x + 296, y + 9, 76, HORIZONTAL_ALIGNMENT_RIGHT)
		if hid != "":
			_lbl(content, _hname(hid), 22, GOLD, x + 92, y + 32, 120)
			_lbl(content, str(Profiles.stage(p, hid)[1]), 14, DIM, x + 214, y + 38, 160)
		else:
			_lbl(content, "等待选择", 16, Color(1, 1, 1, 0.3), x + 92, y + 36, 200)
		var sig := []
		for sh in p["sig"]:
			sig.append(_hname(str(sh)))
		_lbl(content, "招牌 " + "、".join(PackedStringArray(sig)), 13, DIM, x + 92, y + 66, 280)
		y += 102.0
	# bans
	_lbl(content, "禁用", 15, RED, x, y + 8, 56)
	for i in 2:
		var bx: float = x + 60.0 + float(i) * 64.0
		var banned: Array = d["bans"][side]
		_box(content, bx, y, 56, 56, Color(0.08, 0.02, 0.04, 0.9), Color(RED.r, RED.g, RED.b, 0.7 if i < banned.size() else 0.2))
		if i < banned.size():
			_sprite(content, str(banned[i]), bx + 4, y + 4, 48, Color(0.5, 0.35, 0.4))
			_lbl(content, "禁", 18, RED, bx + 36, y + 2, 20, HORIZONTAL_ALIGNMENT_CENTER)
	_intel(tid, x, y + 62.0, col)

# ============================================================ map veto
func _show_veto(s: Dictionary, v: Dictionary) -> void:
	_header(s, "地图禁选")
	var hs: int = lg.human_side
	for side in 2:
		_roster_col(s, side, 16.0 if side == 0 else W - 16.0 - 380.0)
	var act: String = Draft.veto_action(v)
	var vside: int = Draft.veto_side(v)
	var verb: String = "选择" if act == "pick" else "禁用"
	var human_turn: bool = vside == hs and hs >= 0
	var step: int = int(v["step"])
	# step track
	var steps: Array = [["选", 0], ["选", 1], ["禁", 0]] if int(v.get("bo", 3)) != 1 else [["选", 0]]
	var px: float = 408.0 + (464.0 - float(steps.size()) * 76.0) * 0.5
	for i in steps.size():
		var side2: int = int(steps[i][1])
		var c: Color = scol(side2)
		var cur_step: bool = i == step
		_box(content, px + float(i) * 76.0, 108, 68, 30, Color(c.r, c.g, c.b, 0.55 if cur_step else (0.3 if i < step else 0.1)), GOLD if cur_step else Color(c.r, c.g, c.b, 0.5))
		_lbl(content, "%s图" % steps[i][0], 15, INK, px + float(i) * 76.0, 112, 68, HORIZONTAL_ALIGNMENT_CENTER)
	var who: String = lg._tname(Series.tid(s, vside)) if vside >= 0 else ""
	var head := "轮到你%s地图" % verb if human_turn else ("%s %s地图" % [who, verb] if vside >= 0 else "地图已定")
	_lbl(content, head, 26, GOLD if human_turn else INK, 408, 150, 464, HORIZONTAL_ALIGNMENT_CENTER)
	var sub: String = ["第 1 图", "第 2 图", "禁掉一张，剩下的一张作为决胜图"][mini(step, 2)] if int(v.get("bo", 3)) != 1 else "世界赛小组赛只打一张图"
	_lbl(content, sub, 15, DIM, 408, 186, 464, HORIZONTAL_ALIGNMENT_CENTER)
	_arm("veto%d_%s" % [step, str(s["id"])], LIMIT_VETO, human_turn)
	_timer_block(212.0, human_turn, who)
	# map cards 2 x 2
	var pool: Array = v["pool"]
	var rec: Dictionary = Series.map_record(lg.season, str(lg.season["human"]))
	for i in pool.size():
		var m: String = str(pool[i])
		var cx: float = 408.0 + float(i % 2) * 238.0
		var cy: float = 298.0 + float(i / 2) * 156.0
		var picked_at: int = (v["maps"] as Array).find(m)
		var banned: bool = (v["bans"] as Array).has(m)
		var open: bool = Draft.veto_left(v).has(m)
		var border: Color = Color(1, 1, 1, 0.25)
		var tag := ""
		if banned:
			border = Color(RED.r, RED.g, RED.b, 0.6)
			tag = "已禁用"
		elif picked_at >= 0:
			var pside: int = [0, 1, 0][mini(picked_at, 2)] if int(v.get("bo", 3)) != 1 else 0
			var decider: bool = picked_at == 2
			border = scol(pside) if not decider else GOLD
			tag = ("决胜图" if decider else "第 %d 图" % (picked_at + 1))
		_box(content, cx, cy, 226, 146, Color(0.05, 0.04, 0.12, 0.92) if not banned else Color(0.08, 0.02, 0.04, 0.9), border)
		_lbl(content, str(Maps.MAPS[m]["name"]), 19, INK if not banned else DIM, cx + 12, cy + 8, 202)
		var desc: Label = _lbl(content, str(Maps.MAPS[m]["desc"]), 12, DIM, cx + 12, cy + 38, 202)
		desc.clip_text = false
		desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		desc.size = Vector2(202, 62)
		var r: Array = rec.get(m, [0, 0])
		_lbl(content, "我方本赛季 %d 胜 %d 负" % [int(r[0]), int(r[1])], 12, DIM, cx + 12, cy + 106, 202)
		if tag != "":
			_lbl(content, tag, 15, border, cx + 12, cy + 122, 202)
		elif human_turn and open:
			_lbl(content, "点击%s" % verb, 15, GOLD, cx + 12, cy + 122, 202)
		if human_turn and open:
			_hit(content, cx, cy, 226, 146, lg._human_veto.bind(m))
	var btns: Array = []
	if hs < 0:
		btns.append(["整个系列赛直接出结果", lg._skip_series, 210])
	btns.append(["返回赛程", lg._back_to_hub, 120])
	_footer(lg.status.text if lg.status != null else "", btns)

# ============================================================ lineup (4 选 3) before a map's draft
func _show_lineup(s: Dictionary) -> void:
	var hs: int = lg.human_side
	var no: int = (s["maps"] as Array).size() + 1
	var mname: String = lg._map_name(Series.next_map(s))
	_header(s, "第 %d 图 · %s" % [no, mname])
	_rich(content, "[center][b]第 %d 图  %s[/b][/center]" % [no, mname], 26, 24, 112, W - 48)
	if hs >= 0:
		var holder := VBoxContainer.new()
		holder.add_theme_constant_override("separation", 10)
		holder.position = Vector2(24, 160)
		holder.size = Vector2(W - 48, 300)
		content.add_child(holder)
		lg._show_lineup_picker(holder)
		var opp: int = 1 - hs
		var ow: Dictionary = lg.season["world"]
		var otid: String = Series.tid(s, opp)
		_lbl(content, "对手：%s" % lg._tname(otid), 18, scol(opp), 24, 392, 400)
		var ox := 24.0
		for pid in World.team(ow, otid)["players"]:
			var p: Dictionary = ow["players"][pid]
			var orole: String = str(p["role"])
			_box(content, ox, 424, 250, 64, Color(0.05, 0.04, 0.12, 0.9), Color(scol(opp).r, scol(opp).g, scol(opp).b, 0.4))
			_rect(content, ox + 1, 425, 5, 62, ROLE_COL.get(orole, DIM))
			_lbl(content, str(p["name"]), 18, INK, ox + 16, 428, 140)
			_lbl(content, str(HeroesDB.ROLE_NAMES.get(orole, orole)), 13, ROLE_COL.get(orole, DIM), ox + 16, 460, 70)
			_lbl(content, "综合 %.1f" % World.rating(p), 14, GOLD, ox + 130, 430, 110, HORIZONTAL_ALIGNMENT_RIGHT)
			ox += 258.0
		_intel(otid, 24.0, 500.0, scol(opp))
	else:
		for side in 2:
			_roster_col(s, side, 16.0 if side == 0 else W - 16.0 - 380.0)
		_lbl(content, "双方准备禁选英雄", 22, INK, 408, 300, 464, HORIZONTAL_ALIGNMENT_CENTER)
	var btns: Array = [["开始禁选", lg._start_map_draft, 150]]
	if hs < 0:
		btns.append(["整个系列赛直接出结果", lg._skip_series, 210])
	btns.append(["返回赛程", lg._back_to_hub, 120])
	_footer(lg.status.text if lg.status != null else "", btns)

# ============================================================ hero draft (禁选界面)
func _show_draft(s: Dictionary, d: Dictionary) -> void:
	var w: Dictionary = lg.season["world"]
	var no: int = (s["maps"] as Array).size() + 1
	var mname: String = lg._map_name(Series.next_map(s))
	_header(s, "第 %d 图 · %s" % [no, mname])
	var roles := [Series.roles_of(s, w, 0), Series.roles_of(s, w, 1)]
	for side in 2:
		_team_col(s, d, side, 16.0 if side == 0 else W - 16.0 - 380.0, roles[side])
	var hs: int = lg.human_side
	var finished: bool = Draft.done(d)
	var cur_step: Array = Draft.current(d)
	var action: String = str(cur_step[0])
	var dside: int = int(cur_step[1])
	var human_turn: bool = not finished and dside == hs and hs >= 0
	# the ten steps
	var step: int = int(d["step"])
	for i in Draft.ORDER.size():
		var o: Array = Draft.ORDER[i]
		var sd: int = (int(o[1]) + int(d.get("first", 0))) % 2
		var c: Color = scol(sd)
		var now: bool = i == step
		var px: float = 408.0 + float(i) * 47.0
		_box(content, px, 108, 42, 28, Color(c.r, c.g, c.b, 0.6 if now else (0.32 if i < step else 0.1)), GOLD if now else Color(c.r, c.g, c.b, 0.5))
		_lbl(content, "禁" if str(o[0]) == "ban" else "选", 14, INK, px, 111, 42, HORIZONTAL_ALIGNMENT_CENTER)
	var verb: String = "禁用" if action == "ban" else "选择"
	var who: String = lg._tname(Series.tid(s, dside)) if dside >= 0 else ""
	if finished:
		_lbl(content, "禁选完成", 28, GOLD, 408, 148, 464, HORIZONTAL_ALIGNMENT_CENTER)
		_lbl(content, "第 %d 图 · %s" % [no, mname], 16, DIM, 408, 186, 464, HORIZONTAL_ALIGNMENT_CENTER)
		t_active = false
		t_key = ""
	else:
		_lbl(content, ("轮到你%s英雄" % verb) if human_turn else ("%s 正在%s英雄" % [who, verb]), 26, GOLD if human_turn else INK, 408, 148, 464, HORIZONTAL_ALIGNMENT_CENTER)
		_lbl(content, "第 %d / %d 步 · %s" % [step + 1, Draft.ORDER.size(), ("每个职业选 1 个，由对应职业的选手使用" if action == "pick" else "禁掉对手最擅长的英雄") if human_turn else "对手回合"], 15, DIM, 408, 184, 464, HORIZONTAL_ALIGNMENT_CENTER)
		_arm("draft%d_%d_%s" % [step, no, str(s["id"])], LIMIT_BAN if action == "ban" else LIMIT_PICK, human_turn)
		_timer_block(206.0, human_turn, who)
	_pool_grid(s, d, roles, human_turn, action, dside)
	var btns: Array = []
	if finished:
		if hs >= 0:
			var cap_role := ""
			for r in s["lineup"][hs]:
				if str(s["lineup"][hs][r]) == Cast.PROTAGONIST:
					cap_role = str(r)
			if cap_role != "":
				btns.append(["亲自上场（操控 %s）" % _hname(str(d["picks"][hs][cap_role])), lg._play_map.bind(true), 250])
				btns.append(["观战（AI 代打）", lg._play_map.bind(false), 170])
			else:
				btns.append(["观战（队长在替补席）", lg._play_map.bind(false), 210])
		else:
			btns.append(["观战本图", lg._play_map.bind(false), 140])
		btns.append(["跳过（直接出结果）", lg._quick_map, 190])
		if hs < 0:
			btns.append(["返回赛程", lg._back_to_hub, 120])
	_footer(lg.status.text if lg.status != null else "", btns)

## the hero pool: every hero with its state (free / banned / picked); clickable on the human's turn
func _pool_grid(s: Dictionary, d: Dictionary, roles: Array, human_turn: bool, action: String, dside: int) -> void:
	var ok: Array = Draft.available(d, dside, action) if dside >= 0 and not Draft.done(d) else []
	var heroes: Array = HeroesDB.ORDER
	for i in heroes.size():
		var hid: String = str(heroes[i])
		var role: String = str(HeroesDB.HEROES[hid]["role"])
		var cx: float = 408.0 + float(i % 5) * 95.0
		var cy: float = 276.0 + float(i / 5) * 112.0
		var banned_by := -1
		var picked_by := -1
		for side in 2:
			if (d["bans"][side] as Array).has(hid):
				banned_by = side
			if str(d["picks"][side].get(role, "")) == hid:
				picked_by = side
		var rc: Color = ROLE_COL.get(role, DIM)
		var border: Color = Color(1, 1, 1, 0.18)
		var tint := Color.WHITE
		var tag := ""
		var tag_col: Color = DIM
		if banned_by >= 0:
			border = Color(RED.r, RED.g, RED.b, 0.5)
			tint = Color(0.45, 0.3, 0.35)
			tag = "禁"
			tag_col = RED
		elif picked_by >= 0:
			border = scol(picked_by)
			tag = "选"
			tag_col = scol(picked_by)
		elif human_turn and ok.has(hid):
			border = Color(rc.r, rc.g, rc.b, 0.7)
		elif human_turn:
			tint = Color(0.6, 0.6, 0.65)
		_box(content, cx, cy, 89, 106, Color(0.05, 0.04, 0.12, 0.92), border)
		_sprite(content, hid, cx + 20, cy + 6, 48, tint)
		_lbl(content, _hname(hid), 14, INK if banned_by < 0 else DIM, cx + 2, cy + 56, 85, HORIZONTAL_ALIGNMENT_CENTER)
		_lbl(content, str(HeroesDB.ROLE_NAMES.get(role, role)), 11, rc, cx + 2, cy + 74, 85, HORIZONTAL_ALIGNMENT_CENTER)
		if tag != "":
			_lbl(content, tag, 16, tag_col, cx + 62, cy + 2, 24, HORIZONTAL_ALIGNMENT_CENTER)
		elif human_turn and ok.has(hid):
			var who: Dictionary = (roles[dside] as Dictionary)[role] if action == "pick" else (roles[1 - dside] as Dictionary)[role]
			var note: String = ("★" if (who["sig"] as Dictionary).has(hid) else "") + str(Profiles.stage(who, hid)[1])
			_lbl(content, note, 11, GOLD if (who["sig"] as Dictionary).has(hid) else DIM, cx + 2, cy + 89, 85, HORIZONTAL_ALIGNMENT_CENTER)
		if human_turn and ok.has(hid):
			_hit(content, cx, cy, 89, 106, lg._human_draft.bind(hid))

# ============================================================ series result (系列赛结算)
func _show_result(s: Dictionary) -> void:
	var hs: int = lg.human_side
	var win_side: int = 0 if str(s["winner"]) == str(s["a"]) else 1
	var wname: String = lg._tname(str(s["winner"]))
	_header(s, "系列赛结束")
	var line: String = str(WIN_LINES.get(str(s["kind"]), "获胜"))
	if str(s["kind"]) == "cup":
		line = "晋级下一轮" if int(s.get("round", 0)) < 3 else "夺得联赛杯"
	var ban := ""
	if hs >= 0:
		ban = "VICTORY" if win_side == hs else "DEFEAT"
	var wc: Color = scol(win_side)
	_lbl(content, "%s  %s" % [wname, line], 30, wc, 24, 108, W - 48, HORIZONTAL_ALIGNMENT_CENTER)
	if ban != "":
		_lbl(content, ban, 22, GOLD if win_side == hs else RED, 24, 148, W - 48, HORIZONTAL_ALIGNMENT_CENTER)
	# map strip
	var maps: Array = s["maps"]
	var mw: float = 392.0
	var mx0: float = (W - float(maps.size()) * (mw + 12.0) + 12.0) * 0.5
	for i in maps.size():
		var m: Dictionary = maps[i]
		var x: float = mx0 + float(i) * (mw + 12.0)
		var y := 182.0
		var mside: int = int(m["winner"])
		_box(content, x, y, mw, 130, Color(0.05, 0.04, 0.12, 0.92), Color(scol(mside).r, scol(mside).g, scol(mside).b, 0.7))
		_lbl(content, "第 %d 图  %s" % [i + 1, lg._map_name(str(m["map"]))], 16, INK, x + 12, y + 6, 250)
		_lbl(content, {"full": "实机", "mixed": "实机+续算"}.get(str(m.get("mode", "")), "直接出结果"), 12, DIM, x + 270, y + 9, 110, HORIZONTAL_ALIGNMENT_RIGHT)
		_lbl(content, "%d : %d" % [int(m["score"][0]), int(m["score"][1])], 34, GOLD, x + 12, y + 30, 120)
		_lbl(content, "%s 获胜" % lg._tname(Series.tid(s, mside)), 14, scol(mside), x + 130, y + 42, 250)
		for side in 2:
			for j in 3:
				_sprite(content, str(m["picks"][side][j]), x + 12.0 + float(side) * 196.0 + float(j) * 40.0, y + 76, 36)
		_lbl(content, "MVP %s" % Stories.player_name(lg.season, str(m["mvp"])), 12, DIM, x + 12, y + 112, 370)
	# series MVP
	var mvp: String = Series.series_mvp(s)
	var st: Dictionary = Series.series_stats(s)
	var my: float = 330.0
	_box(content, 24, my, 300, 280, Color(0.06, 0.05, 0.12, 0.95), GOLD)
	_lbl(content, "系列赛 MVP", 16, GOLD, 24, my + 8, 300, HORIZONTAL_ALIGNMENT_CENTER)
	if mvp != "" and st.has(mvp):
		var e: Dictionary = st[mvp]
		var hid := ""
		var best_n := -1
		for h in e["heroes"]:
			if int(e["heroes"][h]) > best_n:
				best_n = int(e["heroes"][h])
				hid = str(h)
		_box(content, 24 + 100, my + 40, 100, 100, Color(0.02, 0.02, 0.06, 1), scol(int(e["side"])))
		_sprite(content, hid, 24 + 104, my + 44, 92)
		_lbl(content, Stories.player_name(lg.season, mvp), 24, INK, 24, my + 150, 300, HORIZONTAL_ALIGNMENT_CENTER)
		_lbl(content, "%s · %s" % [lg._tname(Series.tid(s, int(e["side"]))), _hname(hid)], 14, DIM, 24, my + 184, 300, HORIZONTAL_ALIGNMENT_CENTER)
		_lbl(content, "%d / %d / %d" % [int(e["k"]), int(e["d"]), int(e["a"])], 26, GOLD, 24, my + 208, 300, HORIZONTAL_ALIGNMENT_CENTER)
		_lbl(content, "伤害 %d%s" % [int(e["dmg"]), ("  治疗 %d" % int(e["heal"])) if float(e["heal"]) >= 1.0 else ""], 13, DIM, 24, my + 244, 300, HORIZONTAL_ALIGNMENT_CENTER)
	# the stat table
	var tx := 344.0
	var cols := [0.0, 150.0, 290.0, 400.0, 520.0, 640.0]
	var heads := ["选手", "英雄", "击倒/阵亡/助攻", "伤害", "治疗", "评分"]
	_box(content, tx, my, 912, 280, Color(0.05, 0.04, 0.12, 0.92), Color(1, 1, 1, 0.2))
	for i in heads.size():
		_lbl(content, str(heads[i]), 13, DIM, tx + 12.0 + float(cols[i]), my + 6, 140)
	var ry: float = my + 30.0
	for side in 2:
		_lbl(content, lg._tname(Series.tid(s, side)), 14, scol(side), tx + 12, ry, 300)
		ry += 22.0
		var rows := []
		for pid in st:
			if int(st[pid]["side"]) == side:
				rows.append(pid)
		rows.sort_custom(func(a, b): return float(st[a]["score"]) > float(st[b]["score"]))
		for pid in rows:
			var e2: Dictionary = st[pid]
			var hnames := []
			for h in e2["heroes"]:
				hnames.append(_hname(str(h)))
			var is_mvp: bool = str(pid) == mvp
			var ink: Color = GOLD if is_mvp else INK
			_lbl(content, Stories.player_name(lg.season, str(pid)), 15, ink, tx + 12.0 + float(cols[0]), ry, 140)
			_lbl(content, "、".join(PackedStringArray(hnames)), 14, DIM, tx + 12.0 + float(cols[1]), ry, 140)
			_lbl(content, "%d / %d / %d" % [int(e2["k"]), int(e2["d"]), int(e2["a"])], 15, ink, tx + 12.0 + float(cols[2]), ry, 110)
			_lbl(content, str(int(e2["dmg"])), 15, ink, tx + 12.0 + float(cols[3]), ry, 110)
			_lbl(content, str(int(e2["heal"])) if float(e2["heal"]) >= 1.0 else "—", 15, ink, tx + 12.0 + float(cols[4]), ry, 110)
			_lbl(content, "%.1f" % float(e2["score"]), 15, ink, tx + 12.0 + float(cols[5]), ry, 110)
			ry += 24.0
		ry += 8.0
	_footer(lg.status.text if lg.status != null else "", [["返回赛程", lg._back_to_hub, 150]])
