extends RefCounted
## 详细数据: both teams, one line per player: what he did, and where his damage came from (basic attack, each skill, items).
## Used by the result of a map (ui/fine/result.gd), of a series (ui/broadcast.gd) and by the last card of a free match (ui/hud.gd).
##   rows: [{"name", "hid", "side": 0 | 1, "mvp": bool, "k", "d", "a", "dmg", "taken", "heal", "by": {atk, w, q, e, r, item}}]
##   heads: [name of side 0, name of side 1]; cols: [colour, colour]
const P := preload("res://ui/fine/parts.gd")
const M := preload("res://ui/fine/motion.gd")
const SkillCard := preload("res://ui/fine/skill_card.gd")
const HeroesDB = preload("res://heroes_db.gd")
const PARTS := [["atk", "普攻"], ["w", "右键"], ["q", "Q"], ["e", "E"], ["r", "R"], ["item", "装备"]]
const W := 1160.0
const X := {"kda": 172.0, "dmg": 276.0, "taken": 374.0, "heal": 472.0, "parts": 574.0}
const PW := 97.0
const RH := 45.0

static func height(n := 6) -> float:
	return 26.0 + 2.0 * 30.0 + RH * n + 26.0

static func build(parent: Node, pos: Vector2, rows: Array, heads: Array, cols: Array, tex: Dictionary) -> Control:
	var c := Control.new()
	c.position = pos
	c.size = Vector2(W, height(rows.size()))
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(c)
	var top := {"dmg": 1.0, "taken": 1.0, "heal": 1.0}
	for r in rows:
		for k in top:
			top[k] = maxf(top[k], float(r.get(k, 0.0)))
	for q in [["kda", "击倒/阵亡/助攻", 90.0], ["dmg", "伤害", 84.0], ["taken", "承受伤害", 84.0], ["heal", "治疗", 84.0]]:
		P.text(c, q[1], 12, P.MUT, Vector2(X[q[0]] - (12.0 if q[0] == "kda" else 0.0), 2), q[2] + (24.0 if q[0] == "kda" else 0.0), HORIZONTAL_ALIGNMENT_CENTER if q[0] == "kda" else HORIZONTAL_ALIGNMENT_LEFT)
	for i in PARTS.size():
		P.text(c, PARTS[i][1], 12, P.MUT, Vector2(X["parts"] + PW * i + 34.0, 2), 60)
	var y := 24.0
	var n := 0
	var missing := false
	for side in 2:
		P.text(c, str(heads[side]), 16, cols[side], Vector2(2, y + 3))
		var ln := P.Paint.new(func(o: Control) -> void: o.draw_line(Vector2.ZERO, Vector2(W, 0), Color(cols[side], 0.45), 2.0))
		ln.position = Vector2(0, y + 27)
		c.add_child(ln)
		y += 30.0
		for r in rows:
			if int(r["side"]) != side:
				continue
			missing = missing or not r.has("by")
			_row(c, y, r, cols[side], top, tex, n)
			n += 1
			y += RH
	if missing:
		P.text(c, "快进的部分没有技能明细", 12, P.MUT, Vector2(X["parts"], y + 3), W - X["parts"])
	return c

static func _row(c: Control, y: float, r: Dictionary, col: Color, top: Dictionary, tex: Dictionary, n: int) -> void:
	var l := Control.new()
	l.position = Vector2(0, y)
	l.size = Vector2(W, RH)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.add_child(l)
	var hid: String = str(r["hid"])
	var has: bool = HeroesDB.HEROES.has(hid)
	var best: bool = bool(r.get("mvp", false))
	var bg := P.Paint.new(func(o: Control) -> void:
		if n % 2 == 1:
			o.draw_rect(Rect2(0, 1, W, RH - 2), Color(P.TXT, 0.035))
		o.draw_circle(Vector2(20, RH * 0.5), 18.0, Color(col.darkened(0.55), 0.95))
		if best:
			o.draw_arc(Vector2(20, RH * 0.5), 19.0, 0, TAU, 40, P.KEY, 2.0, true))
	l.add_child(bg)
	if has:
		P.pic(l, Art.hero_path(hid), Rect2(4, 4, 32, 34))
	P.text(l, str(r["name"]), 15, P.KEY if best else P.TXT, Vector2(46, 3), 128).clip_text = true
	P.text(l, str(HeroesDB.HEROES[hid]["short"]) if has else "", 12, P.MUT, Vector2(46, 23), 128)
	P.text(l, "%d / %d / %d" % [int(r["k"]), int(r["d"]), int(r["a"])], 16, P.TXT, Vector2(X["kda"], 10), 78, HORIZONTAL_ALIGNMENT_CENTER)
	for q in [["dmg", col], ["taken", Color("8f95a6")], ["heal", Tok.SUPPORT]]:
		var v: float = float(r.get(q[0], 0.0))
		var known: bool = r.has(q[0])
		P.text(l, _n(v) if known and v >= 1.0 else "—", 16, P.TXT if known and v >= 1.0 else P.MUT, Vector2(X[q[0]], 5), 84)
		if known and v >= 1.0:
			P.gauge(l, Rect2(X[q[0]], 30, 82, 5), clampf(v / top[q[0]], 0.02, 1.0), q[1], 0.05 * n)
	if not r.has("by"):
		P.text(l, "—", 16, P.MUT, Vector2(X["parts"] + 34.0, 10))
		return
	var by: Dictionary = r["by"]
	var sum := 0.0
	var most := 1.0
	for p in PARTS:
		sum += float(by.get(p[0], 0.0))
		most = maxf(most, float(by.get(p[0], 0.0)))
	for i in PARTS.size():
		var k: String = PARTS[i][0]
		var v: float = float(by.get(k, 0.0))
		var x: float = X["parts"] + PW * i
		var ic := TextureRect.new()
		ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ic.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		ic.position = Vector2(x, 7)
		ic.size = Vector2(30, 30)
		ic.modulate.a = 1.0 if v >= 1.0 else 0.35
		l.add_child(ic)
		if k in ["w", "q", "e", "r"] and has and not bool(r.get("mixed", false)):
			ic.texture = tex.get(str((HeroesDB.HEROES[hid]["icons"] as Dictionary).get(k, "")))
			SkillCard.on(ic, hid, k)
		else:
			ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
			var g := P.Paint.new(_glyph.bind(k))
			g.position = Vector2(x, 7)
			g.size = Vector2(30, 30)
			g.modulate.a = ic.modulate.a
			l.add_child(g)
		var big: bool = v >= most - 0.5 and v >= 1.0
		P.text(l, _n(v) if v >= 1.0 else "—", 14, (P.TXT if big else P.SUB) if v >= 1.0 else P.MUT, Vector2(x + 34, 4), 62)
		if v >= 1.0:
			P.text(l, "%d%%" % int(round(v / maxf(1.0, sum) * 100.0)), 12, P.MUT, Vector2(x + 34, 23), 40)

## the pictures of 普攻 and 装备: a crossed blade, a box
static func _glyph(o: Control, k: String) -> void:
	o.draw_style_box(P._round(Color(P.TXT, 0.10), 7), Rect2(0, 0, 30, 30))
	if k == "atk":
		for s in [1.0, -1.0]:
			var a := Vector2(15 - 8 * s, 23)
			var b := Vector2(15 + 8 * s, 6)
			o.draw_line(a, b, P.TXT, 3.0, true)
			var d := (b - a).normalized()
			var m := a + d * 6.0
			o.draw_line(m - d.orthogonal() * 4.5, m + d.orthogonal() * 4.5, P.TXT, 2.5, true)
	elif k != "item":              # a series in which he played several heroes: the key instead of one hero's picture
		var t: String = "右键" if k == "w" else k.to_upper()
		o.draw_string(Tok.pixel, Vector2(0, 21), t, HORIZONTAL_ALIGNMENT_CENTER, 30, 13 if k == "w" else 18, P.TXT)
	else:
		o.draw_polyline(PackedVector2Array([Vector2(15, 5), Vector2(24, 10), Vector2(24, 20), Vector2(15, 25), Vector2(6, 20), Vector2(6, 10), Vector2(15, 5)]), P.TXT, 2.5, true)
		o.draw_polyline(PackedVector2Array([Vector2(6, 10), Vector2(15, 15), Vector2(24, 10)]), P.TXT, 2.0, true)
		o.draw_line(Vector2(15, 15), Vector2(15, 25), P.TXT, 2.0, true)

static func _n(v: float) -> String:
	return str(int(round(v))) if v < 100000.0 else "%.1f 万" % (v / 10000.0)

## the rows of a match that has just ended
static func rows_of(gm) -> Array:
	var out := []
	for h in gm.heroes:
		var r: Dictionary = gm.numbers_of(h)
		r["hid"] = str(h.hid)
		r["side"] = int(h.team)
		r["name"] = "你" if h.is_player and not gm.autopilot else str(h.profile.get("name", "AI")).replace("AI", "电脑")
		out.append(r)
	return out
