extends "res://ui/fine/duel.gd"
## 禁选, new look: one hero in the light, the two teams on either side, the whole pool in one row below.
## The page stays while the draft runs and only plays what changed; the rules, the countdown and the choice live in ui/broadcast.gd (`bc`).
const MID := Vector3(0, 0, 0.35)
const POOL_Y := 560.0
const POOL_H := 96.0
const STEP_W := 67.0
const SKILL_KEYS := [["w", "右键"], ["q", "Q"], ["e", "被动"], ["r", "R"]]

var tiles := {}                  # hero -> {"c": Card, "stars": Control, "note": Label}
var plates := [{}, {}]           # side -> role -> {"c": Card, "box": Control, "hid": what it shows}
var bans := [[], []]
var figs := {}                   # hero -> Fig (built once)
var on_stage := ""               # the hero in the light
var want := ""                   # the one that should stand there
var want_t := 0.0
var melts := {}                  # hero -> [from, to, t, seconds]
var info: Control
var head: Label
var who: Label
var go: Button
var idea: Button
var ask_for: Control
var hint: Control
var over := ""
var was := -1                    # the step the page has shown
var steps: P.Paint
var state := {}
var roles: Array = []
var last_tick := -1

func show(s: Dictionary, d: Dictionary) -> void:
	var k := "%s_%d" % [str(s["id"]), (s["maps"] as Array).size()]
	if not alive() or key != k:
		close()
		_build(s, d)
		key = k
	root.visible = true
	stage.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_update(s, d)

func close() -> void:
	super()
	tiles = {}
	plates = [{}, {}]
	bans = [[], []]
	figs = {}
	on_stage = ""
	want = ""
	melts = {}
	was = -1
	over = ""
	hint = null
	info = null

func _build(s: Dictionary, d: Dictionary) -> void:
	_base()
	roles = [Series.roles_of(s, bc.lg.season["world"], 0), Series.roles_of(s, bc.lg.season["world"], 1)]
	stage.podium(MID, 0.74, 0.10, P.FLAME, Color("202127"))
	stage.spot_to = Vector2(MID.x, MID.z)
	stage.speed = 3.0
	stage.go(Vector3(0, 1.10, 7.9), Vector3(0, 0.66, 0), true)      # the ring stays clear of the names of the three jobs
	if M.ok():
		stage.p0 = Vector3(0, 2.1, 11.0)
	_head(s)
	# the middle: the clock, whose turn it is, the ten steps
	var clock := P.Paint.new(_paint_clock, true)
	clock.position = Vector2(W * 0.5 - 200, 0)
	clock.size = Vector2(400, 116)
	root.add_child(clock)
	head = P.text(root, "", 20, P.PALE, Vector2(W * 0.5 - 260, 62), 520, HORIZONTAL_ALIGNMENT_CENTER, true)
	P.text(root, "%s  ·  第 %d 图  ·  %s" % [bc.lg._series_label(s), (s["maps"] as Array).size() + 1, bc.lg._map_name(Series.next_map(s))], 13, P.SOFT, Vector2(W * 0.5 - 260, 108), 520, HORIZONTAL_ALIGNMENT_CENTER)
	for side in 2:
		_build_side(d, side)
	_build_pool()
	# the foot
	who = P.text(root, "", 14, P.SOFT, Vector2(24, 681), 440)
	go = P.cta(root, "", Rect2(W * 0.5 - 140, 664, 280, 48), bc._lock)
	ask_for = P.Paint.new(func(c: Control) -> void:
		Hud.slab(c, Rect2(0, 0, 280, 44), Color(P.s("plate"), 0.90), 0.3)
		Hud.stripes(c, Rect2(6, 38, 268, 6), P.FLAME, c.t * 46.0, 18.0, 0.55)
		c.draw_string(Tok.sans, Vector2(0, 26), "先点一个要%s的英雄" % ("禁用" if str(state.get("action", "")) == "ban" else "上场"), HORIZONTAL_ALIGNMENT_CENTER, 286, 17, P.PALE), true)
	ask_for.position = Vector2(W * 0.5 - 140, 668)
	ask_for.size = Vector2(280, 44)
	root.add_child(ask_for)
	idea = P.pill(root, "", Rect2(W - 24 - 210, 670, 210, 36), func() -> void:
		if bc.suggest != "":
			bc._choose(bc.suggest))
	snd("ui_swipe", 0.9, -8.0)
	for hid in HeroesDB.ORDER:
		ask(str(hid))

# ============================================================ the pool
func _build_pool() -> void:
	var x := 20.0
	var i := 0
	for role in Series.ROLE_ORDER:
		var first := x
		for hid in HeroesDB.ORDER:
			if str(HeroesDB.HEROES[hid]["role"]) != role:
				continue
			var id := str(hid)
			var c := card(Rect2(x, POOL_Y, STEP_W + 9.0, POOL_H), 13.0, tint_of(id))
			c.image(Art.hero(id), Rect2(-0.26, -0.02, 1.52, 1.0)).put("foot", 0.25)
			var nm := P.text(c, bc._hname(id), 13, P.PALE, Vector2(1, POOL_H - 28), STEP_W, HORIZONTAL_ALIGNMENT_CENTER)
			nm.clip_text = true
			var pips := P.Paint.new(func(q: Control) -> void: _paint_pips(q, id))
			pips.position = Vector2(0, POOL_H - 7)
			pips.size = Vector2(STEP_W, 6)
			c.add_child(pips)
			var tag := P.Paint.new(func(q: Control) -> void: _paint_tag(q, id))
			tag.size = Vector2(STEP_W + 9.0, 20)
			c.add_child(tag)
			tiles[id] = {"c": c, "pips": pips, "tag": tag, "x": x}
			var b := Button.new()
			b.flat = true
			b.focus_mode = Control.FOCUS_NONE
			b.set_meta("feel", true)                      # it answers in its own way
			b.position = Vector2(x + 5.0, POOL_Y - 8.0)
			b.size = Vector2(STEP_W - 1.0, POOL_H + 10.0)
			for st in ["normal", "hover", "pressed", "focus", "disabled"]:
				b.add_theme_stylebox_override(st, StyleBoxEmpty.new())
			b.mouse_entered.connect(_over.bind(id))
			b.mouse_exited.connect(_out.bind(id))
			b.pressed.connect(_click.bind(id))
			root.add_child(b)
			tiles[id]["b"] = b
			if M.ok():
				c.home.y += 150.0
				c.position.y += 150.0
				c.modulate.a = 0.0
				var tw := c.create_tween().set_parallel()
				tw.tween_property(c, "modulate:a", 1.0, 0.16).set_delay(0.25 + 0.022 * i)
				tw.tween_property(c, "home:y", POOL_Y, 0.42).set_delay(0.25 + 0.022 * i).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			x += STEP_W
			i += 1
		var n: float = x - first
		var bar := P.Paint.new(func(q: Control) -> void:
			var rc := Tok.role_color(str(role))
			Art.draw_role(q, Vector2(20, 9), 7.0, str(role), rc)
			q.draw_string(Tok.sans, Vector2(34, 14), str(HeroesDB.ROLE_NAMES[role]), HORIZONTAL_ALIGNMENT_LEFT, -1, 14, rc)
			q.draw_line(Vector2(74, 9), Vector2(n, 9), Color(rc, 0.35), 1.5, true))
		bar.position = Vector2(first, POOL_Y - 26)
		bar.size = Vector2(n, 20)
		root.add_child(bar)
		x += 17.0

## how well the one it concerns plays this hero: when picking one's own player, when banning theirs
func _judge(hid: String) -> Dictionary:
	var hs: int = bc.lg.human_side
	if hs < 0 or state.is_empty():
		return {}
	var role := str(HeroesDB.HEROES[hid]["role"])
	return roles[1 - hs if state["action"] == "ban" else hs].get(role, {})

func _paint_pips(q: Control, hid: String) -> void:
	var p := _judge(hid)
	if p.is_empty() or (state.get("gone", {}) as Dictionary).has(hid):
		return
	var n := mastery(p, hid)
	var col: Color = [Color("6d6f78"), Color("a9abb3"), P.PALE, P.FLAME][n]
	for i in 4:
		Hud.slab(q, Rect2(10.0 + i * 12.5, 0, 11.5, 3.5), col if i <= n else Color(1, 1, 1, 0.12), 0.6)

func _paint_tag(q: Control, hid: String) -> void:
	var gone: Dictionary = state.get("gone", {})
	if gone.has(hid):
		return
	if hid == bc.suggest and bool(state.get("mine", false)):
		Hud.slab(q, Rect2(13, 3, 38, 16), P.FLAME, 0.3)
		q.draw_string(Tok.sans, Vector2(13, 15), "建议", HORIZONTAL_ALIGNMENT_CENTER, 38, 12, P.ON)
	elif (_judge(hid).get("sig", {}) as Dictionary).has(hid):
		_star(q, Vector2(21, 11), 7.0, P.FLAME)

static func _star(c: CanvasItem, at: Vector2, r: float, col: Color) -> void:
	var pts := PackedVector2Array()
	for i in 10:
		pts.append(at + Vector2.from_angle(-PI / 2 + PI * i / 5.0) * (r if i % 2 == 0 else r * 0.45))
	c.draw_colored_polygon(pts, col)

func _over(hid: String) -> void:
	over = hid
	bc.hover = hid
	var t: Dictionary = tiles[hid]
	(t["c"] as Card).to("hov", 1.0, 18.0).lift_to = 13.0
	(t["c"] as Card).z_index = 2
	snd("ui_hover", randf_range(0.95, 1.08), -13.0)
	_look(hid, 0.09)

func _out(hid: String) -> void:
	var t: Dictionary = tiles[hid]
	(t["c"] as Card).to("hov", 0.0, 10.0).lift_to = 6.0 if bc.sel == hid else 0.0
	(t["c"] as Card).z_index = 0
	if over == hid:
		over = ""
		bc.hover = ""
		_look(_rest(), 0.25)

func _click(hid: String) -> void:
	var gone: Dictionary = state.get("gone", {})
	if not bool(state.get("mine", false)) or not (state["ok"] as Array).has(hid):
		(tiles[hid]["c"] as Card).kick = 0.5
		snd("deny", 1.0, -10.0)
		return
	if bc.sel != hid:
		snd("ui_click", 1.0, -6.0)
		(tiles[hid]["c"] as Card).kick = 0.7
		if figs.has(hid) and figs[hid].ap != null:
			figs[hid].say(hid + "_win", 4.0, 1.6)
	bc._choose(hid)

## who stands in the light when nobody is pointed at
func _rest() -> String:
	if bc.sel != "":
		return bc.sel
	if bool(state.get("mine", false)) and bc.suggest != "":
		return bc.suggest
	return want

# ============================================================ the hero in the light
func _look(hid: String, wait := 0.0) -> void:
	if hid == "" or hid == want:
		return
	want = hid
	want_t = wait
	if not M.ok():
		_enter(hid)

func _enter(hid: String) -> void:
	if on_stage != "" and figs.has(on_stage):
		melts[on_stage] = [0.0, 1.0, 0.0, 0.14]
	on_stage = hid
	fetch(hid)
	if not figs.has(hid):
		var f = stage.figure(hid, MID + Vector3(0, 0.10, 0), 0.22, hid + "_pose", str(HeroesDB.HEROES[hid]["role"]), tint_of(hid))
		figs[hid] = f
		for m in f.body:
			(m as MeshInstance3D).set_instance_shader_parameter("side", Color(tint_of(hid), 0.0))
	var g = figs[hid]
	g.n.visible = true
	g.n.rotation.y = 1.1
	g.n.position = g.at - Vector3(0, 0.12, 0)
	if g.ap != null:
		g.ap.play(g.idle)
	melts[hid] = [0.85, 0.0, 0.0, 0.26]
	stage.pulse = 0.0
	stage.floor_m.set_shader_parameter("wave", tint_of(hid).lerp(P.FLAME, 0.35))
	snd("ui_swap", randf_range(0.94, 1.06), -9.0)
	_info(hid)

func _info(hid: String) -> void:
	if info != null and is_instance_valid(info):
		info.queue_free()
	info = Control.new()
	info.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(info)
	var def: Dictionary = HeroesDB.HEROES[hid]
	var role := str(def["role"])
	var L := Control.new()
	L.position = Vector2(306, 168)
	L.mouse_filter = Control.MOUSE_FILTER_IGNORE
	info.add_child(L)
	var back := Panel.new()                                       # the light of the tear must not run through the words
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(P.s("plate"), 0.68)
	sb.set_corner_radius_all(12)
	sb.shadow_color = Color(P.s("plate"), 0.30)
	sb.shadow_size = 16
	back.add_theme_stylebox_override("panel", sb)
	back.position = Vector2(-10, 60)
	back.size = Vector2(216, 224)
	back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	L.add_child(back)
	var bs := P.brush(L, Rect2(-12, 34, 190, 26), Color(P.FLAME, 0.9))
	var nm := str(bc._hname(hid))
	P.text(L, nm, 50 if nm.length() < 4 else 42, P.PALE, Vector2(0, -14 if nm.length() < 4 else -6), 220, HORIZONTAL_ALIGNMENT_LEFT, true)
	P.role(L, Vector2(1, 66), 9, role)
	P.text(L, str(def.get("title", "")), 14, P.SOFT, Vector2(26, 65), 190)
	var bl := P.text(L, "", 14, P.SOFT, Vector2(0, 98), 196)
	bl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART      # no line starts with a comma
	bl.max_lines_visible = 5
	bl.size = Vector2(196, 110)
	bl.text = str(def.get("blurb", ""))
	var y := 214.0
	var hs: int = bc.lg.human_side
	for side in ([hs, 1 - hs] if hs >= 0 else [0, 1]):
		var p: Dictionary = roles[side].get(role, {})
		if p.is_empty():
			continue
		var n := mastery(p, hid)
		var col: Color = bc.scol(side)
		var sig: bool = (p.get("sig", {}) as Dictionary).has(hid)
		var row := P.Paint.new(func(q: Control) -> void:
			Hud.slab(q, Rect2(0, 2, 4, 18), col, 0.3)
			for i in 4:
				Hud.slab(q, Rect2(150.0 + i * 12.0, 9, 11, 5), (P.FLAME if n == 3 else P.PALE) if i <= n else Color(P.PALE, 0.16), 0.5)
			if sig:
				_star(q, Vector2(140, 11), 7.0, P.FLAME))
		row.position = Vector2(0, y)
		row.size = Vector2(200, 22)
		L.add_child(row)
		P.text(row, "%s  %s" % [str(p["name"]), str(Profiles.stage(p, hid)[1])], 15, P.PALE, Vector2(12, 0), 130)
		y += 27.0
	var R := Control.new()
	R.position = Vector2(794, 176)
	R.mouse_filter = Control.MOUSE_FILTER_IGNORE
	info.add_child(R)
	var icons: Dictionary = def.get("icons", {})
	for i in SKILL_KEYS.size():
		var k: String = SKILL_KEYS[i][0]
		var row := Control.new()
		row.position = Vector2(-9.0 * i, 74.0 * i)               # the list leans like everything else
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		R.add_child(row)
		var ik := str(icons.get(k, ""))
		if bc.lg.gm.TEX.has(ik):
			var tr := TextureRect.new()
			tr.texture = bc.lg.gm.TEX[ik]
			tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			tr.size = Vector2(60, 60)
			tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
			row.add_child(tr)
		row.size = Vector2(200, 62)
		preload("res://ui/fine/skill_card.gd").on(row, hid, k)
		var sk: Dictionary = def.get("skills", {}).get(k, {})
		P.text(row, str(sk.get("name", "")), 17, P.PALE, Vector2(72, 7), 130)
		P.text(row, "被动" if str(sk.get("type", "")) == "passive" else ("大招 " if k == "r" else "") + str(SKILL_KEYS[i][1]), 13, P.SUN if k == "r" else P.SOFT, Vector2(72, 32), 130)
		M.slide(row, i, Vector2(24, 0), 0.03)
	M.slide(L, 0, Vector2(-24, 0), 0.02)
	if M.ok():
		bs.scale.x = 0.0
		bs.create_tween().tween_property(bs, "scale:x", 1.0, 0.24).set_delay(0.06).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)

# ============================================================ the two teams
func _build_side(_d: Dictionary, side: int) -> void:
	var right: bool = side == 1
	for i in Series.ROLE_ORDER.size():
		var role: String = Series.ROLE_ORDER[i]
		var x: float = 14.0 - 10.0 * i if not right else W - 10.0 - 268.0 - 10.0 * i
		if not right:
			x += 20.0
		var c := card(Rect2(x, 134.0 + 134.0 * i, 268, 126), 26.0, Tok.role_color(role))
		c.put("side", bc.scol(side))
		c.put("fade", Vector2(0.34, 0.60) if not right else Vector2(0.66, 0.40))
		c.put("pic_on", 0.0)
		var mark := P.Paint.new(func(q: Control) -> void:
			if str((plates[side].get(role, {}) as Dictionary).get("face", "gone")) == "":
				Art.draw_role(q, Vector2(204 if not right else 64, 64), 36.0, role, Color(Tok.role_color(role), 0.055)))
		mark.size = Vector2(268, 126)
		c.add_child(mark)
		plates[side][role] = {"c": c, "hid": "", "box": null, "face": "", "mark": mark}
		if M.ok():
			var to: float = c.home.x
			c.home.x += -320.0 if not right else 320.0
			c.position = c.home
			c.create_tween().tween_property(c, "home:x", to, 0.46).set_delay(0.10 + 0.07 * i).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	for i in 2:
		var bx: float = 304.0 + 58.0 * i if not right else W - 304.0 - 56.0 - 58.0 * i
		var b := card(Rect2(bx, 72, 56, 50), 10.0, Tok.LOSE)
		b.put("pic_on", 0.0)
		bans[side].append({"c": b, "hid": ""})
		M.pop(b, i, 0.35)

func _plate(side: int, role: String, hid: String, idea_only: bool, now: bool) -> void:
	var pl: Dictionary = plates[side][role]
	var c: Card = pl["c"]
	var right: bool = side == 1
	c.to("wait", 1.0 if now and (hid == "" or idea_only) else 0.0, 8.0)
	c.to("sel", 1.0 if now and (hid == "" or idea_only) else 0.0, 8.0)
	c.to("own", 1.0 if hid != "" and not idea_only else 0.35, 8.0)
	c.to("ghost", 1.0 if idea_only else 0.0, 14.0)
	if hid != "":
		c.image(Art.hero(hid, true), Rect2(0.36, -0.12, 0.84, 1.78) if not right else Rect2(-0.20, -0.12, 0.84, 1.78))
		c.m.set_shader_parameter("tint", tint_of(hid))
	else:
		c.put("pic_on", 0.0)
	pl["hid"] = hid if not idea_only else ""
	pl["face"] = hid
	pl["mark"].queue_redraw()
	if pl["box"] != null and is_instance_valid(pl["box"]):
		pl["box"].queue_free()
	var b := Control.new()
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.add_child(b)
	pl["box"] = b
	var p: Dictionary = roles[side][role]
	var me: bool = side == bc.lg.human_side and str(p.get("id", "")) == Cast.PROTAGONIST
	var al := HORIZONTAL_ALIGNMENT_RIGHT if right else HORIZONTAL_ALIGNMENT_LEFT
	var tx := func(y: float) -> float:                      # the text follows the slanted edge
		return (28.0 - 26.0 * y / 126.0 + 12.0) if not right else (268.0 - 26.0 * y / 126.0 - 12.0 - 190.0)
	var rl := P.role(b, Vector2(tx.call(18.0) if not right else tx.call(18.0) + 172.0, 14), 9, role)
	rl.modulate.a = 0.95
	P.text(b, str(p["name"]) + ("  你" if me else ""), 16, P.SUN if me else P.PALE, Vector2(tx.call(18.0) + (26.0 if not right else -26.0), 10), 190, al)
	if hid != "" and not idea_only:
		P.text(b, bc._hname(hid), 30, P.PALE, Vector2(tx.call(60.0), 44), 190, al, true)
		var sig: bool = (p.get("sig", {}) as Dictionary).has(hid)
		P.text(b, str(Profiles.stage(p, hid)[1]) + ("  ★招牌" if sig else ""), 14, P.SUN if sig else P.SOFT, Vector2(tx.call(100.0), 92), 190, al)
	else:
		P.text(b, bc._hname(hid) if idea_only else "正在选择" if now else "等待选择", 24 if now or idea_only else 18, P.SUN if now or idea_only else P.SOFT, Vector2(tx.call(56.0), 38), 190, al, now or idea_only)
		var i := 0
		for sh in p.get("sig", {}):
			var gone: bool = (state.get("gone", {}) as Dictionary).has(str(sh))
			var ix: float = tx.call(100.0) + i * 36.0 if not right else tx.call(100.0) + 190.0 - 32.0 - i * 36.0
			P.pic(b, Art.head(str(sh)).resource_path, Rect2(ix, 80, 32, 32), Color(0.35, 0.35, 0.38, 0.8) if gone else Color(1, 1, 1, 0.95))
			i += 1

# ============================================================ what has changed
func _update(s: Dictionary, d: Dictionary) -> void:
	var over_now: bool = Draft.done(d)
	var cur: Array = Draft.current(d)
	var action := str(cur[0])
	var side: int = int(cur[1])
	var hs: int = bc.lg.human_side
	var mine: bool = side == hs and hs >= 0 and not over_now
	var gone := {}
	for sd in 2:
		for h in d["bans"][sd]:
			gone[str(h)] = [sd, "ban"]
		for r in d["picks"][sd]:
			gone[str(d["picks"][sd][r])] = [sd, "pick"]
	var before: Dictionary = state.get("gone", {}) if was >= 0 else gone
	state = {"action": action, "side": side, "mine": mine, "ok": Draft.available(d, side, action) if not over_now else [], "gone": gone, "step": int(d["step"]), "over": over_now, "first": int(d.get("first", 0))}
	lean_to = 0.0 if over_now else 1.0 if side == 0 else -1.0
	# the pool
	for hid in tiles:
		var c: Card = tiles[hid]["c"]
		var g: Array = gone.get(hid, [])
		c.to("off", 1.0 if not g.is_empty() and g[1] == "ban" else 0.0, 9.0)
		c.put("side", bc.scol(int(g[0])) if not g.is_empty() else Color.TRANSPARENT)
		c.to("own", 1.0 if not g.is_empty() and g[1] == "pick" else 0.0, 9.0)
		c.to("idle", 1.0 if g.is_empty() and mine and not (state["ok"] as Array).has(hid) else 0.45 if not g.is_empty() and g[1] == "pick" else 0.0, 9.0)
		c.to("sel", 1.0 if mine and bc.sel == hid else 0.0, 16.0)
		c.lift_to = 13.0 if over == hid else 6.0 if mine and bc.sel == hid else 0.0
		tiles[hid]["pips"].queue_redraw()
		tiles[hid]["tag"].queue_redraw()
	# the plates and the bans
	for sd in 2:
		for role in Series.ROLE_ORDER:
			var h := str(d["picks"][sd].get(role, ""))
			var think: bool = h == "" and mine and sd == hs and action == "pick" and bc.sel != "" and str(HeroesDB.HEROES[bc.sel]["role"]) == role
			var now: bool = h == "" and action == "pick" and sd == side and (not mine or bc.sel == "" or think)
			_plate(sd, role, h if h != "" else bc.sel if think else "", h == "" and think, now)
		for i in 2:
			var b: Dictionary = bans[sd][i]
			var list: Array = d["bans"][sd]
			var h := str(list[i]) if i < list.size() else ""
			var now: bool = action == "ban" and sd == side and i == list.size()
			var c: Card = b["c"]
			c.to("wait", 1.0 if now else 0.0).to("sel", 1.0 if now else 0.0)
			var show: String = h if h != "" else str(bc.sel) if now and mine else ""
			if show != "":
				c.image(Art.head(show), Rect2(0.02, 0.04, 0.96, 0.92))
			else:
				c.put("pic_on", 0.0)
			c.to("off", 1.0 if h != "" else 0.0, 9.0).to("ghost", 1.0 if h == "" and show != "" else 0.0)
			b["hid"] = h
	# play what was decided since the page was last drawn
	var fresh := false
	for hid in gone:
		if not before.has(hid):
			fresh = true
			_decided(str(hid), int(gone[hid][0]), str(gone[hid][1]), d)
	if was != int(d["step"]):
		was = int(d["step"])
		last_tick = -1
		if mine:
			snd("ui_ready", 1.0, -8.0, 0.35)
	# words
	var who_n: String = bc.lg._tname(Series.tid(s, side)) if side >= 0 else ""
	head.text = "双方就位" if over_now else ("轮到你%s" % ("禁用" if action == "ban" else "选择")) if mine else "%s %s" % [who_n, "正在禁用" if action == "ban" else "正在选择"]
	head.add_theme_color_override("font_color", P.SUN if mine else P.PALE)
	who.text = ("头像下的格子：对手用它有多熟" if action == "ban" else "头像下的格子：我方选手用它有多熟") + "    ★ 招牌" if mine else ""
	var ready: bool = mine and bc.sel != "" and (state["ok"] as Array).has(bc.sel)
	if ready and not go.visible:
		M.pop(go, 0, 0.0)
	go.visible = ready
	go.text = ("锁定 " if action == "pick" else "禁用 ") + bc._hname(bc.sel) if ready else ""
	ask_for.visible = mine and not ready
	idea.visible = mine and bc.suggest != "" and bc.sel != bc.suggest
	idea.text = "用建议：%s" % bc._hname(bc.suggest) if bc.suggest != "" else ""
	if over == "":
		var r := _rest()
		if r == "":
			for role in Series.ROLE_ORDER:                      # nothing to show yet: the best hero of one's own captain
				for sh in roles[maxi(hs, 0)][role].get("sig", {}):
					if r == "":
						r = str(sh)
			if r == "":
				r = "blade"
		_look(r, 0.0 if on_stage == "" else 1.0 if fresh else 0.12)

func _decided(hid: String, side: int, how: String, d: Dictionary) -> void:
	var c: Card = tiles[hid]["c"]
	var at := c.home + c.size * 0.5
	c.strike()
	if on_stage != hid and there(hid):                        # whoever was decided on steps into the light for a moment
		want = hid
		_enter(hid)
	if how == "ban":
		snd("ui_ban", 1.0, -3.0)
		thump(0.55, at, Tok.LOSE, false)
		var n: int = (d["bans"][side] as Array).find(hid)
		if n >= 0 and n < 2:
			(bans[side][n]["c"] as Card).strike()
		_stamp("禁用", hid, Tok.LOSE)
	else:
		snd("ui_lock", 1.0, -2.0)
		var role := str(HeroesDB.HEROES[hid]["role"])
		var pc: Card = plates[side][role]["c"]
		pc.strike()
		thump(1.0, pc.home + pc.size * 0.5, bc.scol(side), true)
		_stamp("锁定", hid, bc.scol(side))
		if M.ok():
			_fly(hid, at, pc.home + pc.size * Vector2(0.66 if side == 0 else 0.34, 0.5))
			var id := root.get_instance_id()
			root.get_tree().create_timer(0.30).timeout.connect(func() -> void:
				if is_instance_id_valid(id) and on_stage == hid and figs.has(hid) and figs[hid].ap != null:
					figs[hid].say(hid + "_win", 4.0, 2.0))

## a word is stamped across the stage and gone
func _stamp(word: String, hid: String, col: Color) -> void:
	if not M.ok():
		return
	var b := Control.new()
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.position = Vector2(W * 0.5, 452)
	b.rotation = -0.05
	root.add_child(b)
	var band := P.Paint.new(func(q: Control) -> void:
		var u: float = 1.0 - pow(1.0 - clampf(q.t / 0.14, 0.0, 1.0), 3.0)
		var v: float = clampf((q.t - 0.72) / 0.18, 0.0, 1.0)
		var w: float = 460.0 * u
		Hud.slab(q, Rect2(-w * 0.5 + 460.0 * v, -34, w * (1.0 - v), 62), Color(P.s("plate"), 0.94))
		Hud.stripes(q, Rect2(-w * 0.5 + 460.0 * v, -40, w * (1.0 - v), 7), col, q.t * 60.0, 18.0, 0.9)
		Hud.stripes(q, Rect2(-w * 0.5 + 460.0 * v, 27, w * (1.0 - v), 7), col, -q.t * 60.0, 18.0, 0.9), true)
	b.add_child(band)
	var l := P.text(b, "%s  %s" % [word, bc._hname(hid)], 38, P.PALE, Vector2(-230, -30), 460, HORIZONTAL_ALIGNMENT_CENTER, true)
	l.pivot_offset = Vector2(230, 26)
	l.scale = Vector2.ONE * 2.2
	l.modulate.a = 0.0
	var tw := l.create_tween()
	tw.tween_property(l, "modulate:a", 1.0, 0.05).set_delay(0.05)
	tw.parallel().tween_property(l, "scale", Vector2.ONE, 0.13).set_delay(0.05).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_IN)
	tw.tween_property(l, "modulate:a", 0.0, 0.10).set_delay(0.48)
	b.get_tree().create_timer(0.95).timeout.connect(b.queue_free)

## the head flies from the pool into its place in the team
func _fly(hid: String, a: Vector2, z: Vector2) -> void:
	var t := P.pic(root, Art.head(hid).resource_path, Rect2(a - Vector2(30, 30), Vector2(60, 60)))
	t.pivot_offset = Vector2(30, 30)
	var mid := (a + z) * 0.5 - Vector2(0, 130)
	var tw := t.create_tween()
	tw.tween_method(func(u: float) -> void:
		t.position = a.lerp(mid, u).lerp(mid.lerp(z, u), u) - Vector2(30, 30)
		t.scale = Vector2.ONE * (1.0 + 0.9 * sin(u * PI))
		t.modulate.a = 1.0 - smoothstep(0.8, 1.0, u), 0.0, 1.0, 0.34).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	tw.tween_callback(t.queue_free)

# ============================================================ the clock
func _paint_clock(c: Control) -> void:
	if state.is_empty():
		return
	var pl := Color(P.s("plate"), 0.95)
	c.draw_colored_polygon(PackedVector2Array([Vector2(66, 0), Vector2(356, 0), Vector2(334, 60), Vector2(44, 60)]), pl)
	var mine: bool = state["mine"]
	var live: bool = bc.t_active and mine
	var left: float = maxf(0.0, bc.t_left)
	var hot: bool = live and left <= 10.0
	var col: Color = Tok.LOSE if hot else P.FLAME if mine else P.DIM
	if live:
		var u: float = clampf(left / maxf(1.0, bc.t_max), 0.0, 1.0)
		Hud.slab(c, Rect2(46, 56, 288, 5), Color(1, 1, 1, 0.12), 0.4)
		Hud.slab(c, Rect2(46, 56, maxf(4.0, 288.0 * u), 5), col, 0.4)
		if hot:
			Hud.stripes(c, Rect2(46, 56, 288.0 * u, 5), P.PALE, c.t * 40.0, 14.0, 0.8)
		var n := int(ceil(left))
		var beat: float = 1.0 - fposmod(left, 1.0) if hot else 1.0
		var sz: int = 44 + (int(14.0 * pow(1.0 - minf(1.0, beat * 2.2), 2.0)) if hot else 0)
		c.draw_string(P.lean(), Vector2(0, 30 + sz * 0.36), "%02d" % n, HORIZONTAL_ALIGNMENT_CENTER, 392, sz, col if hot else P.PALE)
		if hot and n != last_tick:
			last_tick = n
			snd("ui_tick", 1.0 if n > 3 else 1.3, -4.0)
	elif not bool(state["over"]):
		for i in 5:                                                 # the other side thinks: bars that run
			var a: float = 0.25 + 0.75 * pow(0.5 + 0.5 * sin(c.t * 5.0 - i * 0.9), 2.0)
			Hud.slab(c, Rect2(150 + i * 19, 20, 14, 18), Color(bc.scol(int(state["side"])), a), 0.35)
	else:
		c.draw_string(P.lean(), Vector2(0, 46), "VS", HORIZONTAL_ALIGNMENT_CENTER, 392, 46, P.SUN)
	# ten steps: thin = ban, thick = pick
	var x := 60.0
	for i in Draft.ORDER.size():
		var o: Array = Draft.ORDER[i]
		var pick: bool = str(o[0]) == "pick"
		var sd: int = (int(o[1]) + int(state["first"])) % 2
		var w: float = 32.0 if pick else 20.0
		var now: bool = i == int(state["step"])
		var k: Color = bc.scol(sd)
		var fc: Color = P.FLAME.lerp(Color.WHITE, 0.35 + 0.35 * sin(c.t * 6.0)) if now else k if i < int(state["step"]) else Color(k, 0.24)
		Hud.slab(c, Rect2(x, 94.0 if pick else 96.0, w, 9.0 if pick else 5.0), fc, 0.5)
		x += w + (3.0 if i != 3 else 12.0)

# ============================================================ every frame
func step(d: float) -> void:
	if not seen():
		return
	super(d)
	if want != on_stage and want != "":
		want_t -= d
		if want_t <= 0.0 and there(want):
			_enter(want)
	for hid in melts.keys():
		var q: Array = melts[hid]
		q[2] += d
		var u: float = clampf(q[2] / q[3], 0.0, 1.0)
		var v: float = lerpf(q[0], q[1], u)
		if figs.has(hid):
			for m in figs[hid].body + figs[hid].eyes:
				(m as MeshInstance3D).set_instance_shader_parameter("melt", v)
			if u >= 1.0:
				figs[hid].n.visible = q[1] < 0.5
				melts.erase(hid)
		else:
			melts.erase(hid)
	if figs.has(on_stage):                                       # he turns a little towards the mouse
		var mx: float = clampf((root.get_local_mouse_position().x - W * 0.5) / 640.0, -1.0, 1.0)
		figs[on_stage].yaw = 0.10 + 0.30 * mx

## the first-time hint (ui/broadcast.gd _series_hint)
func tell(text: String) -> void:
	if hint != null and is_instance_valid(hint):
		return
	hint = Control.new()
	hint.position = Vector2(W * 0.5 - 250, 131)
	hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(hint)
	P.glass(hint, Rect2(0, 0, 500, 28), Color(P.s("plate"), 0.80), 10.0)
	P.text(hint, text, 14, P.SUN, Vector2(0, 4), 500, HORIZONTAL_ALIGNMENT_CENTER)
	M.slide(hint, 0, Vector2(0, 16), 0.8)
