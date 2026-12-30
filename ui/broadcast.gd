extends RefCounted
## M4-5 转播包装 / 2026-12-02 赛事流程界面重构: the full-screen screens of a league series — map veto, 4 选 3 lineup,
## hero draft (禁选), the versus card before a map (对阵), the result of each map (单图结算) and the series result
## (系列赛结算). It only shows state and turns clicks into calls on the league UI (`lg`, ui/league_ui.gd); all rules
## stay in game/league/*.gd.
## Human turns work like a real MOBA client: click a card to preview it, click it again (or the lock button) to lock
## it in. When the countdown runs out the preview is locked, or the AI suggestion is played for the human club.
## Design: docs/design/比赛日转播设计.md, docs/design/赛事流程界面重构.md

const AK = preload("res://ui/apps/ak.gd")
const HeroesDB = preload("res://heroes_db.gd")
const Maps = preload("res://game/maps.gd")
const Draft = preload("res://game/league/draft.gd")
const Keys = preload("res://game/league/keys.gd")
const Goals = preload("res://game/league/goals.gd")
const Series = preload("res://game/league/series.gd")
const World = preload("res://game/league/world.gd")
const People = preload("res://game/league/people.gd")
const Profiles = preload("res://game/profiles.gd")
const Stories = preload("res://game/league/stories.gd")
const Cast = preload("res://game/league/cast_db.gd")
const Meta = preload("res://game/league/meta.gd")
const TutorialT = preload("res://game/story/tutorial.gd")
const TutDB = preload("res://game/story/tutorial_db.gd")

const W := 1280.0
const H := 720.0
const HEAD_H := 76.0
const FOOT_Y := 664.0
const ARENA_R := 1250.0
const CORE_R := 230.0
## seconds a human step may take: map veto, hero ban, hero pick
const LIMIT_VETO := 30.0
const LIMIT_BAN := 30.0
const LIMIT_PICK := 40.0
## hero pool grid: 6 a row (one role per row with 18 heroes) inside the 616 px middle column
const POOL_COLS := 6
const POOL_W := 96.0
const WIN_LINES := {"semi": "晋级总决赛", "final": "夺得总冠军", "third": "拿回第三名", "promo": "赢下升降级附加赛", "group": "赢下小组赛"}
const SKILL_KEYS := [["w", "右键"], ["q", "Q"], ["e", "E"], ["r", "R"]]
## 7x7 pixel glyphs of the three roles: shield, sword, cross
const GLYPH := {
	"tank": [".XXXXX.", "XXXXXXX", "XXX.XXX", "XXX.XXX", ".XXXXX.", "..XXX..", "...X..."],
	"carry": ["......X", ".....XX", "....XX.", "X..XX..", ".XXX...", "..XX...", ".X..X.."],
	"support": ["..XXX..", "..XXX..", "XXXXXXX", "XXXXXXX", "XXXXXXX", "..XXX..", "..XXX.."],
}

## a control that draws itself with a callable (map thumbnails, glyphs, slashes)
class Painter extends Control:
	var fn: Callable
	func _draw() -> void:
		if fn.is_valid():
			fn.call(self)

var lg                      # ui/league_ui.gd
var root: Control
var content: Control
var t_left := 0.0
var t_key := ""
var t_active := false
var t_lbl: Label
var t_bar: ColorRect
var t_max := 30.0
var stage := ""             # veto | lineup | draft | map | result ("" = hidden)
var sel := ""               # the previewed map / hero of the current human step
var filt := ""              # role filter of the hero grid ("" = all)
var hover := ""             # hero under the mouse (detail panel)
var suggest := ""           # the AI suggestion for the current human step
var detail: Control         # detail panel, refilled on hover without rebuilding the grid
var seen_maps := {}         # series id -> number of maps whose result screen was shown
var hint_id := ""           # the first-time hint on show ("veto" | "lineup" | "timer"); it is learnt when the screen moves on
var hint_learnt: Dictionary = {}   # step id -> true, read from the archive when the first series opens
var hint_loaded := false
var pulse: Array = []       # controls that pulse (the slot that is choosing)
var _pt := 0.0
var _roles: Array = []
var _tex := {}

const Dress = preload("res://ui/fine/dress.gd")
var ground: ColorRect          # what lies under the page
func _dress(kind: String) -> void:
	Dress.page = kind
	Dress.ground(ground, kind, [scol(0), scol(1)])

func build(parent: Control) -> void:
	root = Control.new()
	root.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	root.visible = false
	parent.add_child(root)
	var bg := ColorRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.color = Tok.BG0
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(bg)
	ground = bg
	bg.set_meta("foot", H - FOOT_Y)
	content = Control.new()
	content.set_anchors_preset(Control.PRESET_FULL_RECT)
	content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(content)

func visible() -> bool:
	return root != null and root.visible

## the pages of the new look that stay up while the state changes: 禁选 and 对阵 (ui/fine/draft.gd, versus.gd)
var pages := {}
var _hold := 0.0               # seconds the draft page stays after the last pick, so that one sees it land
func _page(id: String):
	if not pages.has(id):
		pages[id] = load("res://ui/fine/%s.gd" % id).new()
		pages[id].bc = self
	return pages[id]

func _pages_off(but := "") -> void:
	for id in pages:
		if id != but:
			pages[id].close()

func hide_all() -> void:
	_pages_off()
	if root != null:
		root.visible = false
	_leave_hint()
	stage = ""
	t_active = false
	t_key = ""
	sel = ""

## the countdown and the pulse of the choosing slot (called every frame by the league UI)
func tick(delta: float) -> void:
	if root == null or not root.visible:
		return
	_pt += delta
	if fine != null:
		fine.step(delta)
	for id in pages:
		pages[id].step(delta)
	if _hold > 0.0:
		_hold -= delta
		if _hold <= 0.0 and stage == "draft":
			show_series()
	var a: float = 0.55 + 0.45 * absf(sin(_pt * 3.2))
	for c in pulse:
		if is_instance_valid(c):
			(c as CanvasItem).modulate.a = a
	if not t_active:
		return
	t_left -= delta
	_paint_timer()
	if t_left <= 0.0:
		t_active = false
		if sel != "" and _sel_valid():
			_lock()
		else:
			lg._auto_human_step()

func _paint_timer() -> void:
	if t_lbl == null or not is_instance_valid(t_lbl):
		return
	var s: int = maxi(0, int(ceil(t_left)))
	t_lbl.text = "%02d" % s
	t_lbl.label_settings.font_color = Tok.LOSE if t_left <= 10.0 else Tok.AMBER
	if t_bar != null and is_instance_valid(t_bar):
		t_bar.size.x = 240.0 * clampf(t_left / maxf(1.0, t_max), 0.0, 1.0)
		t_bar.color = Tok.LOSE if t_left <= 10.0 else Tok.AMBER

# ============================================================ builders
func _clear() -> void:
	for n in content.get_children():
		content.remove_child(n)
		n.queue_free()
	t_lbl = null
	t_bar = null
	detail = null
	pulse = []

func _lbl(parent: Control, text: String, size: int, col: Color, x: float, y: float, w: float, align := HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var l: Label = lg.hd._label(size, col, align)
	l.text = text
	l.position = Vector2(x, y)
	l.size = Vector2(w, float(size) * 1.45)
	l.clip_text = true
	parent.add_child(l)
	return l

func _wrap(parent: Control, text: String, size: int, col: Color, x: float, y: float, w: float, h: float) -> Label:
	var l := _lbl(parent, text, size, col, x, y, w)
	l.clip_text = false
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.size = Vector2(w, h)
	return l

func _box(parent: Control, x: float, y: float, w: float, h: float, bg: Color, border: Color, bw := 1) -> Panel:
	var p := Panel.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(bw)
	sb.set_corner_radius_all(int(minf(Tok.RADIUS, minf(w, h) * 0.28)))
	sb.anti_aliasing = true
	if h >= 60.0 and w >= 60.0 and bg.a > 0.5:      # big boxes are toy blocks with a thick lower edge
		sb.border_width_bottom = bw + 3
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

func _paint(parent: Control, x: float, y: float, w: float, h: float, fn: Callable) -> Control:
	var p := Painter.new()
	p.fn = fn
	p.position = Vector2(x, y)
	p.size = Vector2(w, h)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(p)
	return p

func _button(parent: Control, text: String, cb: Callable, x: float, y: float, w: float, variant := "") -> Button:
	var b := Kit.button(text, variant, cb)
	b.position = Vector2(x, y)
	b.custom_minimum_size = Vector2(w, 36)
	b.size = Vector2(w, 36)
	parent.add_child(b)
	return b

## a transparent click area over a card; hover shows an amber frame and (for heroes) fills the detail panel
func _hit(parent: Control, x: float, y: float, w: float, h: float, cb: Callable, hover_id := "") -> Button:
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if cb.is_valid() else Control.CURSOR_ARROW
	var empty := StyleBoxFlat.new()
	empty.bg_color = Tok.a(Tok.BG0, 0.0)
	empty.set_border_width_all(0)
	var hov := StyleBoxFlat.new()
	hov.bg_color = Tok.a(Tok.AMBER, 0.08)
	hov.border_color = Tok.AMBER
	hov.set_border_width_all(2)
	hov.set_corner_radius_all(Tok.RADIUS)
	b.add_theme_stylebox_override("normal", empty)
	b.add_theme_stylebox_override("hover", hov if cb.is_valid() else empty)
	b.add_theme_stylebox_override("pressed", hov if cb.is_valid() else empty)
	b.add_theme_stylebox_override("focus", empty)
	b.position = Vector2(x, y)
	b.size = Vector2(w, h)
	if cb.is_valid():
		b.pressed.connect(cb)
	if hover_id != "":
		b.mouse_entered.connect(_set_hover.bind(hover_id))
		b.mouse_exited.connect(_set_hover.bind(""))
	parent.add_child(b)
	return b

## the 7x7 role glyph; px = size of one glyph pixel
func _glyph(parent: Control, role: String, x: float, y: float, px := 2) -> void:
	var rows: Array = GLYPH.get(role, [])
	var c: Color = Tok.role_color(role)
	_paint(parent, x, y, 7.0 * px, 7.0 * px, func(n: Control) -> void:
		for j in rows.size():
			var line: String = rows[j]
			for i in line.length():
				if line[i] == "X":
					n.draw_rect(Rect2(i * px, j * px, px, px), c))

## a red slash over a banned hero / map
func _slash(parent: Control, x: float, y: float, w: float, h: float) -> void:
	_paint(parent, x, y, w, h, func(n: Control) -> void:
		n.draw_line(Vector2(w - 4.0, 4.0), Vector2(4.0, h - 4.0), Tok.LOSE, 3.0))

## top-down schematic of a map (terrain, brush, core, spawns) — the map card picture
func _map_thumb(parent: Control, mid: String, x: float, y: float, w: float, h: float, dim := false) -> void:
	var def: Dictionary = Maps.MAPS.get(mid, {})
	_paint(parent, x, y, w, h, func(n: Control) -> void:
		var pic: Texture2D = Art.map(mid)
		if pic != null:                  # the 3D arena from above (toy/shot_maps.gd); the drawing below is the fallback
			var q: float = minf(w, h)
			n.draw_texture_rect(pic, Rect2((w - q) * 0.5, (h - q) * 0.5, q, q), false)
			return
		n.draw_rect(Rect2(0, 0, w, h), Tok.BG0)
		var ctr := Vector2(w * 0.5, h * 0.5)
		var k: float = (minf(w, h) * 0.5 - 6.0) / ARENA_R
		for i in range(-4, 5):   # quiet grid every 250 units
			var gx: float = ctr.x + float(i) * 250.0 * k
			var gy: float = ctr.y + float(i) * 250.0 * k
			n.draw_line(Vector2(gx, 0), Vector2(gx, h), Tok.a(Tok.LINE, 0.5), 1.0)
			n.draw_line(Vector2(0, gy), Vector2(w, gy), Tok.a(Tok.LINE, 0.5), 1.0)
		n.draw_circle(ctr, ARENA_R * k, Tok.BG1)
		n.draw_arc(ctr, ARENA_R * k, 0.0, TAU, 64, Tok.LINE, 2.0)
		for b in def.get("brush", []):
			n.draw_circle(ctr + (b[0] as Vector2) * k, float(b[1]) * k, Tok.a(Tok.SUPPORT, 0.3))
		for wr in def.get("walls", []):
			var r: Rect2 = wr
			n.draw_rect(Rect2(ctr + r.position * k, r.size * k), Tok.T2)
		for p in def.get("pillars", []):
			n.draw_circle(ctr + (p[0] as Vector2) * k, maxf(2.0, float(p[1]) * k), Tok.T2)
		n.draw_arc(ctr, CORE_R * k, 0.0, TAU, 32, Tok.AMBER, 2.0)
		n.draw_rect(Rect2(ctr - Vector2(3, 3), Vector2(6, 6)), Tok.AMBER)
		for sx in [-1.0, 1.0]:
			n.draw_rect(Rect2(ctr + Vector2(sx * 1000.0 * k - 4.0, -4.0), Vector2(8, 8)), Tok.T3))
	if dim:
		_rect(parent, x, y, w, h, Tok.a(Tok.BG0, 0.65))

## frame 0 of a hero, cropped to its pixels. row 0 = the viewer's palette, 1 = the other side (new art only)
func _ptex(hid: String, row := 0) -> Texture2D:
	var key := "%s_%d%s" % [hid, row, "f" if GameSettings.fine_art else ""]
	if _tex.has(key):
		return _tex[key]
	var pic: Texture2D = Art.hero(hid, row >= 10)      # rendered picture; the pixel sheet below is the fallback
	if pic != null:
		_tex[key] = pic
		return pic
	row = row % 10
	var def: Dictionary = HeroesDB.HEROES.get(hid, {})
	var base: AtlasTexture = null
	if def.has("art") and ResourceLoader.exists(str(def["art"])):
		var tex: Texture2D = load(str(def["art"]))
		if tex != null:
			var fw: float = tex.get_width() / 4.0
			var fh: float = tex.get_height() / 2.0
			base = AtlasTexture.new()
			base.atlas = tex
			base.region = Rect2(0, fh * float(row), fw, fh)
	elif lg.gm.TEX.has(str(def.get("sprite", "")) + "_0"):
		base = lg.gm.TEX[str(def["sprite"]) + "_0"]
	var out: Texture2D = base
	if base != null and base.atlas != null:
		var img: Image = base.atlas.get_image()
		if img != null:
			if img.is_compressed():
				img.decompress()
			var reg := Rect2i(base.region)
			var used: Rect2i = img.get_region(reg).get_used_rect()
			if used.size.x > 0 and used.size != reg.size:
				var at := AtlasTexture.new()
				at.atlas = base.atlas
				at.region = Rect2(Vector2(reg.position + used.position), Vector2(used.size))
				out = at
	_tex[key] = out
	return out

## a hero picture centred in the box: the bust, or the whole figure from 90 px up
func _portrait(parent: Control, hid: String, x: float, y: float, w: float, h: float, row := 0, tint := Color.WHITE) -> TextureRect:
	var tex := _ptex(hid, row + (10 if minf(w, h) >= 90.0 else 0))
	if tex == null:
		return null
	var tw: float = maxf(1.0, float(tex.get_width()))
	var th: float = maxf(1.0, float(tex.get_height()))
	var k: float = minf(w / tw, h / th)
	var tr := TextureRect.new()
	tr.texture = tex
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_SCALE
	tr.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	tr.size = Vector2(tw * k, th * k)
	tr.position = Vector2(roundf(x + (w - tw * k) * 0.5), roundf(y + (h - th * k) * 0.5))
	tr.modulate = tint
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if minf(w, h) < 90.0:                               # a bust is cut off at the shoulders: follow the corners of its box
		Art.round_off(tr, (minf(Tok.RADIUS, (w + 4.0) * 0.28) - 2.0) / w)
	parent.add_child(tr)
	return tr

## colour of a series side: the human club is always cyan; without one side 0 is cyan
func scol(side: int) -> Color:
	var hs: int = lg.human_side
	if hs >= 0:
		return Tok.side(side, hs)
	return Tok.side(side, 0)

## art palette row of a side (matches scol)
func _row(side: int) -> int:
	var v: int = lg.human_side if lg.human_side >= 0 else 0
	return 0 if side == v else 1

func _hname(hid: String) -> String:
	return lg._hero_name(hid)

func _role_of(hid: String) -> String:
	return str(HeroesDB.HEROES.get(hid, {}).get("role", ""))

# ============================================================ frame: score bar on top, actions at the bottom
func _header(s: Dictionary, sub: String) -> void:
	if GameSettings.fine_art:
		_fine_header(s, sub)
		return
	_rect(content, 0, 0, W, HEAD_H, Tok.BG1)
	_rect(content, 0, HEAD_H - 1, W, 1, Tok.LINE)
	_rect(content, 0, 0, W * 0.5, 3, scol(0))
	_rect(content, W * 0.5, 0, W * 0.5, 3, scol(1))
	var best: int = int(s.get("best_of", 3))
	var need: int = best / 2 + 1
	for side in 2:
		var col: Color = scol(side)
		var right: bool = side == 1
		var tid: String = Series.tid(s, side)
		var tm: Dictionary = World.team(lg.season["world"], tid)
		var x0: float = 16.0 if not right else W - 16.0 - 6.0
		_rect(content, x0, 16, 6, 44, col)
		var tx: float = 32.0 if not right else W - 32.0 - 440.0
		var al := HORIZONTAL_ALIGNMENT_LEFT if not right else HORIZONTAL_ALIGNMENT_RIGHT
		_lbl(content, lg._tname(tid), Tok.PX_24, col, tx, 12, 440, al)
		var info: String = str(tm.get("short", ""))
		_lbl(content, info, Tok.TX_12, Tok.T3, tx, 48, 300 if not right else 440, al)
		for i in need:
			var on: bool = i < int(s["score"][side])
			var px: float = (W * 0.5 - 150.0 - float(i + 1) * 20.0) if not right else (W * 0.5 + 150.0 + float(i) * 20.0 + 6.0)
			_box(content, px, 30, 14, 14, col if on else Tok.BG0, col if on else Tok.LINE, 1)
	_lbl(content, "%d  :  %d" % [int(s["score"][0]), int(s["score"][1])], 44, Tok.AMBER, W * 0.5 - 120, 2, 240, HORIZONTAL_ALIGNMENT_CENTER)
	_lbl(content, "%s  ·  %s" % [lg._series_label(s), sub], Tok.TX_12, Tok.T2, W * 0.5 - 240, 54, 480, HORIZONTAL_ALIGNMENT_CENTER)

## the same plates as on 禁选 and 对阵 (ui/fine/duel.gd), so that the whole match day is one programme
func _fine_header(s: Dictionary, sub: String) -> void:
	var P = preload("res://ui/fine/parts.gd")
	var need: int = int(s.get("best_of", 3)) / 2 + 1
	_paint(content, 0, 0, W, HEAD_H, func(c: Control) -> void:
		for side in 2:
			var col: Color = scol(side)
			var f := func(x: float, y: float) -> Vector2: return Vector2(x if side == 0 else W - x, y)
			var sl: float = 22.0 if side == 0 else -22.0
			c.draw_polygon(PackedVector2Array([f.call(0, 0), f.call(470 + maxf(sl, 0.0), 0), f.call(470 + maxf(-sl, 0.0), 60), f.call(0, 60)]), P.band(col))
			c.draw_line(f.call(0, 60), f.call(470 + maxf(-sl, 0.0), 60), col, 3.0, true)
			for i in 5:                                              # strokes that fade towards the middle
				var x: float = 400.0 - i * 13.0
				c.draw_colored_polygon(PackedVector2Array([f.call(x + maxf(sl, 0.0) * 0.6, 8), f.call(x + 6 + maxf(sl, 0.0) * 0.6, 8), f.call(x + 6 + maxf(-sl, 0.0) * 0.6, 44), f.call(x + maxf(-sl, 0.0) * 0.6, 44)]), Tok.a(col, 0.10 - i * 0.018))
			for i in need:
				var x: float = 31.0 + i * 25.0 + (34.0 if side == 1 else 0.0)
				preload("res://ui/fine/hud_skin.gd").slab(c, Rect2(f.call(x, 45) - Vector2(0 if side == 0 else 20, 0), Vector2(20, 7)), P.FLAME if i < int(s["score"][side]) else Tok.a(P.PALE, 0.16), 0.5))
	for side in 2:
		var right: bool = side == 1
		P.text(content, lg._tname(Series.tid(s, side)), 30, P.PALE, Vector2(W - 62 - 300, 4) if right else Vector2(28, 4), 300, HORIZONTAL_ALIGNMENT_RIGHT if right else HORIZONTAL_ALIGNMENT_LEFT, true)
		P.text(content, str(int(s["score"][side])), 44, P.PALE, Vector2(W - 414 - 60, -4) if right else Vector2(414, -4), 60, HORIZONTAL_ALIGNMENT_CENTER, true)
	var two: PackedStringArray = sub.split(" · ")
	P.text(content, two[two.size() - 1] if two.size() < 3 else "%s · %s" % [two[1], two[2]], 24, P.PALE, Vector2(W * 0.5 - 170, 6), 340, HORIZONTAL_ALIGNMENT_CENTER, true)
	P.text(content, "%s%s" % [lg._series_label(s), "  ·  " + two[0] if two.size() > 1 else ""], 13, P.SOFT, Vector2(W * 0.5 - 170, 42), 340, HORIZONTAL_ALIGNMENT_CENTER)

## the bottom bar: the status line and the action buttons (right-aligned). btn = [text, callable, width, variant, disabled]
func _footer(text: String, btns: Array) -> void:
	_rect(content, 0, FOOT_Y, W, H - FOOT_Y, Tok.BG1)
	_rect(content, 0, FOOT_Y, W, 1, Tok.LINE)
	var lab := _wrap(content, text, Tok.TX_14, Tok.T1, 24, FOOT_Y + 10, 620, 40)
	lab.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var x: float = W - 16.0
	for i in range(btns.size() - 1, -1, -1):
		var bt: Array = btns[i]
		var w: float = float(bt[2])
		x -= w
		var b := _button(content, str(bt[0]), bt[1], x, FOOT_Y + 10, w, str(bt[3]) if bt.size() > 3 else "")
		if bt.size() > 4 and bool(bt[4]):
			b.disabled = true
		x -= 8.0

func _status() -> String:
	return lg.status.text if lg.status != null else ""

## timer in the middle of the phase area (human turn) or "<club> 思考中"
func _timer(cx: float, y: float, human_turn: bool, who: String) -> void:
	if human_turn:
		t_lbl = _lbl(content, "", Tok.PX_36, Tok.AMBER, cx - 100, y, 200, HORIZONTAL_ALIGNMENT_CENTER)
		_rect(content, cx - 120, y + 50, 240, 4, Tok.LINE)
		t_bar = _rect(content, cx - 120, y + 50, 240, 4, Tok.AMBER)
		_paint_timer()
	else:
		var l := _lbl(content, "%s 思考中" % who if who != "" else "", Tok.TX_16, Tok.T2, cx - 200, y + 14, 400, HORIZONTAL_ALIGNMENT_CENTER)
		pulse.append(l)

# ============================================================ entry
## everything of the series on screen: dispatches on the series state
func show_series() -> void:
	var s: Dictionary = lg.cur
	if s.is_empty():
		hide_all()
		return
	root.visible = true
	_clear()
	if not GameSettings.fine_art or (s["draft"] as Dictionary).is_empty() or Series.done(s) or (s["maps"] as Array).size() > int(seen_maps.get(str(s["id"]), 0)):
		_pages_off()
	var n: int = (s["maps"] as Array).size()
	if Series.done(s) or n > int(seen_maps.get(str(s["id"]), 0)):
		_leave_hint()
	if Series.done(s):
		stage = "result"
		seen_maps[str(s["id"])] = n
		t_active = false
		_dress("result")
		_show_result(s)
		return
	if n > int(seen_maps.get(str(s["id"]), 0)):
		stage = "map"
		t_active = false
		_show_map_result(s, n - 1)
		return
	var v: Dictionary = s["veto"]
	if Draft.veto_action(v) != "done":
		stage = "veto"
		_dress("veto")
		_show_veto(s, v)
		_series_hint("veto")
		return
	var d: Dictionary = s["draft"]
	if d.is_empty():
		stage = "lineup"
		_dress("lineup")
		t_active = false
		_show_lineup(s)
		_series_hint("lineup")
		return
	stage = "draft"
	_show_draft(s, d)
	_series_hint("timer")

## the first-time hints of the series flow (新手流程 §六 "series"): one line above the footer, shown until the screen moves on,
## then learnt for good (the archive keeps it; only the human club's series; the tutorial's own matches never get here)
func _series_hint(id: String) -> void:
	if not hint_loaded:
		hint_loaded = true
		hint_learnt = TutorialT.learnt_steps(Meta.load_archive()).duplicate()
	if hint_id != "" and hint_id != id:
		_learn_hint(hint_id)
	hint_id = ""
	if lg.human_side < 0 or hint_learnt.has("series_" + id):
		return
	var text := ""
	for st in TutDB.STEPS["series"]:
		if str(st["id"]) == id:
			text = str(st["text"])
	if text == "":
		return
	hint_id = id
	if GameSettings.fine_art and stage == "draft" and pages.has("draft") and pages["draft"].alive():
		pages["draft"].tell(text)
		return
	var y: float = FOOT_Y - 30.0
	_rect(content, 0, y, W, 28, Tok.BG2)
	_rect(content, 0, y, W, 1, Tok.a(Tok.AMBER, 0.5))
	_rect(content, 0, y, 4, 28, Tok.AMBER)
	var l := _lbl(content, "提示 · " + text, Tok.TX_14, Tok.AMBER, 20, y + 3, W - 40)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE

func _leave_hint() -> void:
	if hint_id != "":
		_learn_hint(hint_id)
		hint_id = ""

func _learn_hint(id: String) -> void:
	if hint_learnt.has("series_" + id):
		return
	hint_learnt["series_" + id] = true
	var a: Dictionary = Meta.load_archive()
	var b: Dictionary = TutorialT.block(a)
	b["steps"]["series_" + id] = true
	Meta.save_archive(a)

## arm the countdown for a human step; the key tells a new step from a redraw of the same one
func _arm(key: String, limit: float, on: bool) -> void:
	if not on:
		t_active = false
		t_key = ""
		sel = ""
		return
	if key != t_key:
		t_key = key
		t_left = limit
		sel = ""
		hover = ""
	t_max = limit
	t_active = true

func _sel_valid() -> bool:
	var s: Dictionary = lg.cur
	if s.is_empty() or sel == "":
		return false
	if stage == "veto":
		return Draft.veto_left(s["veto"]).has(sel) and Draft.veto_side(s["veto"]) == lg.human_side
	if stage == "draft":
		var d: Dictionary = s["draft"]
		if d.is_empty() or Draft.done(d):
			return false
		var cur: Array = Draft.current(d)
		return int(cur[1]) == lg.human_side and Draft.available(d, lg.human_side, str(cur[0])).has(sel)
	return false

## click on a card: the first click previews, a second click on the same card locks it in
func _choose(id: String) -> void:
	if sel == id:
		_lock()
		return
	sel = id
	show_series()

func _lock() -> void:
	if not _sel_valid():
		return
	var id := sel
	sel = ""
	hover = ""
	if stage == "veto":
		lg._human_veto(id)
	else:
		lg._human_draft(id)

func _set_filter(r: String) -> void:
	filt = r
	show_series()

func _set_hover(hid: String) -> void:
	hover = hid
	_fill_detail()

func _ack_map() -> void:
	var s: Dictionary = lg.cur
	if s.is_empty():
		return
	seen_maps[str(s["id"])] = (s["maps"] as Array).size()
	lg.refresh()

# ============================================================ small team blocks
## a strip of a club's players: role glyph, name, overall rating
func _roster_strip(s: Dictionary, side: int, x: float, y: float, w: float) -> void:
	var wd: Dictionary = lg.season["world"]
	var tid: String = Series.tid(s, side)
	var col: Color = scol(side)
	_box(content, x, y, w, 80, Tok.BG1, Tok.LINE)
	_rect(content, x, y, 4, 80, col)
	_lbl(content, lg._tname(tid), Tok.TX_14, col, x + 16, y + 6, 300)
	var players: Array = World.team(wd, tid)["players"]
	var cw: float = (w - 24.0) / maxf(1.0, float(players.size()))
	for i in players.size():
		var p: Dictionary = wd["players"][players[i]]
		var px: float = x + 16.0 + float(i) * cw
		_glyph(content, str(p["role"]), px, y + 40, 2)
		_lbl(content, str(p["name"]), Tok.TX_14, Tok.T1, px + 20, y + 34, cw - 70)
		var nw: float = minf(cw - 70.0, (Tok.sans if Tok.sans != null else ThemeDB.fallback_font).get_string_size(str(p["name"]), HORIZONTAL_ALIGNMENT_LEFT, -1, Tok.TX_14).x)
		_lbl(content, "%.1f" % World.rating(p), Tok.TX_14, Tok.AMBER, px + 20 + nw + 8, y + 34, 44)      # right behind his own name, not in front of the next one
		var fat: float = float(p.get("fatigue", 0.0))
		_lbl(content, "疲劳 %d" % int(fat) if fat >= 60.0 else str(HeroesDB.ROLE_NAMES.get(str(p["role"]), "")), Tok.TX_12, Tok.LOSE if fat >= 60.0 else Tok.T3, px + 20, y + 56, cw - 30)

## 研究对手: the heroes a club played and banned this season, as pictures with counts
func _intel(tid: String, x: float, y: float, w: float) -> void:
	_lbl(content, "本赛季常用", Tok.TX_12, Tok.T2, x, y + 10, 80)
	_hero_counts(Series.top_heroes(Series.hero_usage(lg.season, tid, "picks"), 3), x + 80, y)
	_lbl(content, "本赛季常禁", Tok.TX_12, Tok.T2, x + w * 0.5, y + 10, 80)
	_hero_counts(Series.top_heroes(Series.hero_usage(lg.season, tid, "bans"), 3), x + w * 0.5 + 80, y)

func _hero_counts(list: Array, x: float, y: float) -> void:
	if list.is_empty():
		_lbl(content, "暂无数据", Tok.TX_12, Tok.T3, x, y + 10, 100)
		return
	for i in list.size():
		var hid: String = str(list[i][0])
		var bx: float = x + float(i) * 52.0
		_box(content, bx, y, 36, 36, Tok.BG0, Tok.LINE)
		_portrait(content, hid, bx + 2, y + 2, 32, 32)
		_lbl(content, "×%d" % int(list[i][1]), Tok.TX_12, Tok.T2, bx + 36, y + 18, 20)

## chips of the maps already played in this series
func _maps_strip(s: Dictionary, y: float) -> float:
	var maps: Array = s["maps"]
	if maps.is_empty():
		return 0.0
	var cw := 220.0
	var x0: float = (W - float(maps.size()) * (cw + 8.0) + 8.0) * 0.5
	for i in maps.size():
		var m: Dictionary = maps[i]
		var ws: int = int(m["winner"])
		var x: float = x0 + float(i) * (cw + 8.0)
		_box(content, x, y, cw, 28, Tok.BG1, Tok.LINE)
		_rect(content, x, y, 4, 28, scol(ws))
		_lbl(content, "第 %d 图 %s" % [i + 1, lg._map_name(str(m["map"]))], Tok.TX_12, Tok.T2, x + 12, y + 6, 140)
		_lbl(content, "%d : %d" % [int(m["score"][0]), int(m["score"][1])], Tok.TX_14, scol(ws), x + cw - 60, y + 4, 52, HORIZONTAL_ALIGNMENT_RIGHT)
	return 36.0

# ============================================================ map veto (CS / VALORANT style: big map cards, stamps)
func _show_veto(s: Dictionary, v: Dictionary) -> void:
	_header(s, "地图禁选")
	var hs: int = lg.human_side
	var act: String = Draft.veto_action(v)
	var vside: int = Draft.veto_side(v)
	var verb: String = "选择" if act == "pick" else "禁用"
	var human_turn: bool = vside == hs and hs >= 0
	var step: int = int(v["step"])
	var bo1: bool = int(v.get("bo", 3)) == 1
	var who: String = lg._tname(Series.tid(s, vside)) if vside >= 0 else ""
	_arm("veto%d_%s" % [step, str(s["id"])], LIMIT_VETO, human_turn)
	if not human_turn:
		sel = ""
	# phase: the order on the left, what happens now in the middle, the timer on the right
	var steps: Array = [["选第 1 图", 0], ["选第 2 图", 1], ["禁 1 张", 0], ["决胜图", -1]] if not bo1 else [["选择地图", 0]]
	for i in steps.size():
		var sd: int = int(steps[i][1])
		var c: Color = scol(sd) if sd >= 0 else Tok.AMBER
		var now: bool = i == step
		var x: float = 16.0 + float(i) * 96.0
		_box(content, x, 92, 88, 44, Tok.a(c, 0.25) if now else Tok.BG1, Tok.AMBER if now else (Tok.a(c, 0.6) if i < step else Tok.LINE), 2 if now else 1)
		_lbl(content, "第 %d 步" % (i + 1) if sd >= 0 else "最后", Tok.TX_12, Tok.T3, x + 8, 94, 76)
		_lbl(content, str(steps[i][0]), Tok.TX_14, c if i <= step else Tok.T2, x + 8, 112, 76)
	var head: String = ("轮到你%s地图" % verb) if human_turn else (("%s 正在%s地图" % [who, verb]) if vside >= 0 else "地图已定")
	_lbl(content, head, Tok.TX_20, Tok.AMBER if human_turn else Tok.T1, W * 0.5 - 220, 92, 440, HORIZONTAL_ALIGNMENT_CENTER)
	var sub: String = "只打一张图，由你方选择" if bo1 else ["第 1 图由%s选择" % lg._tname(str(s["a"])), "第 2 图由%s选择" % lg._tname(str(s["b"])), "禁掉一张，剩下的一张作为决胜图"][mini(step, 2)]
	_lbl(content, sub, Tok.TX_12, Tok.T2, W * 0.5 - 220, 122, 440, HORIZONTAL_ALIGNMENT_CENTER)
	_timer(W - 140.0, 86.0, human_turn, who)
	# four map cards
	var pool: Array = v["pool"]
	var left: Array = Draft.veto_left(v)
	var recs := [Series.map_record(lg.season, Series.tid(s, 0)), Series.map_record(lg.season, Series.tid(s, 1))]
	var cw: float = (W - 32.0 - 16.0 * float(pool.size() - 1)) / float(pool.size())
	for i in pool.size():
		var m: String = str(pool[i])
		var cx: float = 16.0 + float(i) * (cw + 16.0)
		var cy := 152.0
		var ch := 404.0
		var picked_at: int = (v["maps"] as Array).find(m)
		var banned: bool = (v["bans"] as Array).has(m)
		var open: bool = left.has(m)
		var chosen: bool = human_turn and sel == m
		var border: Color = Tok.LINE
		var band := ""
		var band_col: Color = Tok.LINE
		if banned:
			band = "已禁用 · %s" % lg._tname(Series.tid(s, 0))
			band_col = Tok.LOSE
		elif picked_at >= 0:
			var decider: bool = picked_at == 2
			var pside: int = [0, 1, -1][mini(picked_at, 2)] if not bo1 else 0
			band_col = scol(pside) if pside >= 0 else Tok.AMBER
			band = "决胜图" if decider else "第 %d 图 · %s 选择" % [picked_at + 1, lg._tname(Series.tid(s, pside))]
			border = band_col
		if chosen:
			border = Tok.CYAN
		_box(content, cx, cy, cw, ch, Tok.BG1, border, 3 if chosen else (2 if picked_at >= 0 else 1))
		_map_thumb(content, m, cx + 12, cy + 12, cw - 24, 196, banned)
		if banned:
			_slash(content, cx + 12, cy + 12, cw - 24, 196)
		if band != "":
			_rect(content, cx + 12, cy + 12, cw - 24, 28, Tok.a(band_col, 0.9))
			_lbl(content, band, Tok.TX_14, Tok.BG0, cx + 20, cy + 16, cw - 40)
		_lbl(content, str(Maps.MAPS[m]["name"]), Tok.TX_20, Tok.T1 if not banned else Tok.T3, cx + 12, cy + 218, cw - 24)
		_wrap(content, str(Maps.MAPS[m]["desc"]), Tok.TX_12, Tok.T2 if not banned else Tok.T3, cx + 12, cy + 250, cw - 24, 64)
		_rect(content, cx + 12, cy + 320, cw - 24, 1, Tok.LINE)
		for side in 2:
			var r: Array = recs[side].get(m, [0, 0])
			var ry: float = cy + 328.0 + float(side) * 22.0
			_rect(content, cx + 12, ry + 4, 4, 12, scol(side))
			_lbl(content, lg._tname(Series.tid(s, side)), Tok.TX_12, Tok.T2, cx + 22, ry, cw - 120)
			var played: int = int(r[0]) + int(r[1])
			_lbl(content, ("本赛季 %d 胜 %d 负" % [int(r[0]), int(r[1])]) if played > 0 else "本赛季未打过", Tok.TX_12, Tok.T1 if played > 0 else Tok.T3, cx + cw - 132, ry, 120, HORIZONTAL_ALIGNMENT_RIGHT)
		if human_turn and open:
			_lbl(content, "再点一次或按下方按钮确认" if chosen else "点击预选", Tok.TX_12, Tok.CYAN if chosen else Tok.T3, cx + 12, cy + ch - 26, cw - 24)
			_hit(content, cx, cy, cw, ch, _choose.bind(m))
	# both rosters
	_roster_strip(s, 0, 16, 568, 616)
	_roster_strip(s, 1, 648, 568, 616)
	var btns: Array = []
	if human_turn:
		var ok: bool = sel != "" and left.has(sel)
		btns.append(["%s %s" % [verb, lg._map_name(sel)] if ok else "先点一张地图", _lock, 220, "ButtonPrimary", not ok])
	if hs < 0:
		btns.append(["整个系列赛直接出结果", lg._skip_series, 210])
	btns.append(["返回赛程", lg._back_to_hub, 120])
	_footer(_status(), btns)

# ============================================================ lineup (4 选 3) before a map's draft
func _show_lineup(s: Dictionary) -> void:
	var hs: int = lg.human_side
	var wd: Dictionary = lg.season["world"]
	var no: int = (s["maps"] as Array).size() + 1
	var mid: String = Series.next_map(s)
	var mname: String = lg._map_name(mid)
	_header(s, "第 %d 图 · %s" % [no, mname])
	filt = ""
	var y0: float = 88.0 + _maps_strip(s, 86.0)
	if hs >= 0:
		var tid: String = Series.tid(s, hs)
		if not Series.valid_lineup(wd, tid, lg.my_lineup):
			lg.my_lineup = People.best_lineup(wd, tid)
		var mates: Array = [str(lg.my_lineup["tank"]), str(lg.my_lineup["carry"]), str(lg.my_lineup["support"])]
		var info: Dictionary = People.lineup_info(wd, mates)
		_lbl(content, "首发阵容", Tok.PX_24, Tok.T1, 16, y0, 200)
		_lbl(content, "4 选 3 · 队内沟通 %.1f / 3 · 比赛中每回合购买阶段都可以换人" % float(info["comm"]), Tok.TX_12, Tok.T2, 136, y0 + 10, 600)
		var roster: Array = World.team(wd, tid)["players"]
		for i in Series.ROLE_ORDER.size():
			var role: String = Series.ROLE_ORDER[i]
			_lineup_slot(wd, role, roster, mates, info, 16.0 + float(i) * 288.0, y0 + 40.0, 276.0, 234.0 + float(roster.size() - 1) * 56.0 + 4.0)
		# the next map and the opponent
		var opp: int = 1 - hs
		var px := 888.0
		var pw := 376.0
		_box(content, px, y0 + 40, pw, 234.0 + float(roster.size() - 1) * 56.0 + 4.0, Tok.BG1, Tok.LINE)
		_lbl(content, "第 %d 图" % no, Tok.TX_12, Tok.T3, px + 12, y0 + 48, 100)
		_lbl(content, mname, Tok.TX_20, Tok.T1, px + 12, y0 + 64, pw - 24)
		_map_thumb(content, mid, px + 12, y0 + 96, pw - 24, 150)
		var oy: float = y0 + 258.0
		_rect(content, px + 12, oy, 4, 20, scol(opp))
		_lbl(content, "对手 %s" % lg._tname(Series.tid(s, opp)), Tok.TX_16, scol(opp), px + 22, oy, pw - 40)
		var otid: String = Series.tid(s, opp)
		var oy2: float = oy + 28.0
		for pid in World.team(wd, otid)["players"]:
			var p: Dictionary = wd["players"][pid]
			_glyph(content, str(p["role"]), px + 14, oy2 + 4, 2)
			_lbl(content, str(p["name"]), Tok.TX_14, Tok.T1, px + 34, oy2, 160)
			_lbl(content, "综合 %.1f" % World.rating(p), Tok.TX_12, Tok.AMBER, px + pw - 112, oy2 + 2, 100, HORIZONTAL_ALIGNMENT_RIGHT)
			oy2 += 24.0
		_intel_col(otid, px + 12, oy2 + 6)
	else:
		_lbl(content, "第 %d 图 · %s" % [no, mname], Tok.PX_24, Tok.T1, W * 0.5 - 300, y0, 600, HORIZONTAL_ALIGNMENT_CENTER)
		_map_thumb(content, mid, W * 0.5 - 110, y0 + 44, 220, 160)
		_lbl(content, "双方准备禁选英雄", Tok.TX_16, Tok.T2, W * 0.5 - 200, y0 + 214, 400, HORIZONTAL_ALIGNMENT_CENTER)
		for side in 2:
			var tx: float = 16.0 if side == 0 else W - 16.0 - 400.0
			_team_panel(s, side, tx, y0 + 40, 400)
	var btns: Array = [["进入禁选", lg._start_map_draft, 150, "ButtonPrimary"]]
	if hs >= 0:
		# 只打关键图: the maps that cannot end the series are resolved with one click, the key maps are played
		var key: bool = Goals.key_map(s)
		var mode: String = Goals.play_mode(lg.season)
		if mode == "key" and not key:
			btns = [["自己打这张", lg._start_map_draft, 120], ["快进这张图 ▶", lg._auto_map, 160, "ButtonPrimary"]]
		btns.push_front(["只打关键图：%s" % ("开" if mode == "key" else "关"), lg._toggle_play_mode, 150])
	if hs < 0:
		btns.append(["整个系列赛直接出结果", lg._skip_series, 210])
	btns.append(["返回赛程", lg._back_to_hub, 120])
	_footer(_status(), btns)

## one role of the 4 选 3: who plays it, how good they are at it, and the bench to swap in
func _lineup_slot(wd: Dictionary, role: String, roster: Array, mates: Array, info: Dictionary, x: float, y: float, w: float, h: float) -> void:
	var rc: Color = Tok.role_color(role)
	var pid: String = str(lg.my_lineup[role])
	var p: Dictionary = wd["players"][pid]
	_box(content, x, y, w, h, Tok.BG1, Tok.LINE)
	_rect(content, x, y, w, 3, rc)
	_glyph(content, role, x + 12, y + 14, 2)
	_lbl(content, str(HeroesDB.ROLE_NAMES[role]), Tok.TX_14, rc, x + 32, y + 10, 80)
	_lbl(content, str(p["name"]), Tok.PX_24, Tok.T1, x + 12, y + 36, w - 24)
	var val: float = Draft.role_value(People.match_profile(wd, p, mates), role)
	_lbl(content, "本位评分", Tok.TX_12, Tok.T3, x + 12, y + 74, 80)
	_lbl(content, "%.1f" % val, Tok.TX_20, Tok.AMBER, x + 12, y + 88, 80)
	var tags := []
	if str(p["role"]) != role:
		tags.append(["非本职", Tok.LOSE])
	var fat: float = float(p.get("fatigue", 0.0))
	if fat >= 60.0:
		tags.append(["疲劳 %d" % int(fat), Tok.WARN])
	var mod: float = float(info["mods"].get(pid, 0.0))
	tags.append(["配合 %+.1f" % mod, Tok.WIN if mod > 0.0 else (Tok.LOSE if mod < 0.0 else Tok.T2)])
	var tx: float = x + 100.0
	for t in tags:
		_box(content, tx, y + 92, 72, 22, Tok.a(t[1], 0.12), Tok.a(t[1], 0.6))
		_lbl(content, str(t[0]), Tok.TX_12, t[1], tx, y + 94, 72, HORIZONTAL_ALIGNMENT_CENTER)
		tx += 78.0
		if tx > x + w - 72.0:
			break
	_lbl(content, "招牌英雄", Tok.TX_12, Tok.T3, x + 12, y + 126, 80)
	var i := 0
	for hid in p.get("sig", {}):
		_box(content, x + 12.0 + float(i) * 50.0, y + 146, 44, 44, Tok.BG0, Tok.LINE)
		_portrait(content, str(hid), x + 14.0 + float(i) * 50.0, y + 148, 40, 40)
		i += 1
	if i == 0:
		_lbl(content, "无", Tok.TX_12, Tok.T3, x + 12, y + 156, 60)
	# the bench: click to swap in
	_rect(content, x + 12, y + 204, w - 24, 1, Tok.LINE)
	_lbl(content, "换人", Tok.TX_12, Tok.T3, x + 12, y + 212, 80)
	var ry: float = y + 234.0
	for q in roster:
		if str(q) == pid:
			continue
		var op: Dictionary = wd["players"][q]
		var swap: Array = mates.duplicate()
		var cur_role := ""
		for r in lg.my_lineup:
			if str(lg.my_lineup[r]) == str(q):
				cur_role = str(r)
		swap[swap.find(pid)] = str(q)
		if cur_role != "":
			swap[mates.find(str(q))] = pid
		var v2: float = Draft.role_value(People.match_profile(wd, op, swap), role)
		_box(content, x + 12, ry, w - 24, 48, Tok.BG2, Tok.LINE)
		_glyph(content, str(op["role"]), x + 22, ry + 10, 2)
		_lbl(content, str(op["name"]), Tok.TX_14, Tok.T1, x + 42, ry + 4, 110)
		var note: String = ("现打%s，对调" % HeroesDB.ROLE_NAMES[cur_role]) if cur_role != "" else "替补"
		if str(op["role"]) != role:
			note += " · 非本职"
		_lbl(content, note, Tok.TX_12, Tok.T3, x + 42, ry + 26, 150)
		var diff: float = v2 - val
		_lbl(content, "%.1f" % v2, Tok.TX_16, Tok.T1, x + w - 92, ry + 4, 66, HORIZONTAL_ALIGNMENT_RIGHT)
		_lbl(content, "%+.1f" % diff, Tok.TX_12, Tok.WIN if diff > 0.05 else (Tok.LOSE if diff < -0.05 else Tok.T3), x + w - 92, ry + 26, 66, HORIZONTAL_ALIGNMENT_RIGHT)
		_hit(content, x + 12, ry, w - 24, 48, lg._set_lineup.bind(role, str(q)))
		ry += 56.0

## opponent intel as a column (lineup screen)
func _intel_col(tid: String, x: float, y: float) -> void:
	_lbl(content, "本赛季常用", Tok.TX_12, Tok.T2, x, y, 100)
	_hero_counts(Series.top_heroes(Series.hero_usage(lg.season, tid, "picks"), 3), x, y + 20)
	_lbl(content, "本赛季常禁", Tok.TX_12, Tok.T2, x + 180, y, 100)
	_hero_counts(Series.top_heroes(Series.hero_usage(lg.season, tid, "bans"), 3), x + 180, y + 20)

## a club with its players and intel (lineup screen without a human side)
func _team_panel(s: Dictionary, side: int, x: float, y: float, w: float) -> void:
	var wd: Dictionary = lg.season["world"]
	var tid: String = Series.tid(s, side)
	var col: Color = scol(side)
	var h: float = FOOT_Y - 12.0 - y
	_box(content, x, y, w, h, Tok.BG1, Tok.LINE)
	_rect(content, x, y, w, 3, col)
	_lbl(content, lg._tname(tid), Tok.TX_20, col, x + 12, y + 10, w - 24)
	var ry: float = y + 48.0
	for pid in World.team(wd, tid)["players"]:
		var p: Dictionary = wd["players"][pid]
		_box(content, x + 12, ry, w - 24, 56, Tok.BG2, Tok.LINE)
		_glyph(content, str(p["role"]), x + 22, ry + 12, 2)
		_lbl(content, str(p["name"]), Tok.TX_16, Tok.T1, x + 42, ry + 6, 160)
		_lbl(content, str(HeroesDB.ROLE_NAMES.get(str(p["role"]), "")), Tok.TX_12, Tok.role_color(str(p["role"])), x + 42, ry + 30, 60)
		_lbl(content, "综合 %.1f" % World.rating(p), Tok.TX_14, Tok.AMBER, x + w - 124, ry + 6, 100, HORIZONTAL_ALIGNMENT_RIGHT)
		var i := 0
		for hid in p.get("sig", {}):
			_portrait(content, str(hid), x + 160.0 + float(i) * 30.0, ry + 26, 24, 24)
			i += 1
		ry += 62.0
	_intel_col(tid, x + 12, ry + 6)

# ============================================================ hero draft (英雄联盟 / 王者荣耀 style 禁选)
func _show_draft(s: Dictionary, d: Dictionary) -> void:
	if Draft.done(d):
		t_active = false
		t_key = ""
		sel = ""
		if GameSettings.fine_art:
			var dp = _page("draft")
			if dp.alive() and int(dp.was) >= 0 and int(dp.was) < Draft.ORDER.size() and DisplayServer.get_name() != "headless":
				suggest = ""
				dp.show(s, d)
				_hold = 1.25
				return
			if _hold > 0.0:
				return
			_pages_off("versus")
			_page("versus").show(s, d)
			return
		_show_versus(s, d)
		return
	var wd: Dictionary = lg.season["world"]
	var no: int = (s["maps"] as Array).size() + 1
	var mname: String = lg._map_name(Series.next_map(s))
	if not GameSettings.fine_art:
		_header(s, "第 %d 图 · %s · 英雄禁选" % [no, mname])
	_roles = [Series.roles_of(s, wd, 0), Series.roles_of(s, wd, 1)]
	var hs: int = lg.human_side
	var cur_step: Array = Draft.current(d)
	var action: String = str(cur_step[0])
	var dside: int = int(cur_step[1])
	var human_turn: bool = dside == hs and hs >= 0
	var step: int = int(d["step"])
	var verb: String = "禁用" if action == "ban" else "选择"
	var who: String = lg._tname(Series.tid(s, dside))
	_arm("draft%d_%d_%s" % [step, no, str(s["id"])], LIMIT_BAN if action == "ban" else LIMIT_PICK, human_turn)
	var ok: Array = Draft.available(d, dside, action)
	if not human_turn:
		sel = ""
		suggest = ""
	else:
		var tmp := RandomNumberGenerator.new()
		tmp.seed = hash("%s_%d_%d" % [str(s["id"]), no, step])
		suggest = Draft.ai_choice(d, hs, _roles[hs], _roles[1 - hs], tmp, 0.0)
	if GameSettings.fine_art:
		_page("draft").show(s, d)
		return
	# phase area: bans at both ends, timer and the ten steps in the middle
	for side in 2:
		_ban_row(d, side, action, dside, human_turn)
	_timer(W * 0.5, 80.0, human_turn, who)
	var phase: String = "禁用阶段" if step < 4 else "选择阶段"
	var head: String = ("%s · 轮到你%s英雄" % [phase, verb]) if human_turn else ("%s · %s 正在%s英雄" % [phase, who, verb])
	_lbl(content, head, Tok.TX_16, Tok.AMBER if human_turn else Tok.T1, W * 0.5 - 260, 134, 520, HORIZONTAL_ALIGNMENT_CENTER)
	for i in Draft.ORDER.size():
		var o: Array = Draft.ORDER[i]
		var sd: int = (int(o[1]) + int(d.get("first", 0))) % 2
		var c: Color = scol(sd)
		var bx: float = W * 0.5 - 188.0 + float(i) * 38.0
		var col: Color = Tok.AMBER if i == step else (c if i < step else Tok.a(c, 0.2))
		_rect(content, bx, 158, 34, 6 if str(o[0]) == "pick" else 3, col)
	# both teams
	for side in 2:
		var x: float = 16.0 if side == 0 else W - 16.0 - 300.0
		for i in Series.ROLE_ORDER.size():
			var role: String = Series.ROLE_ORDER[i]
			_draft_slot(s, d, side, role, x, 172.0 + float(i) * 162.0, 300.0, 152.0, action, dside, human_turn)
	# role filter and the pool
	var tabs := [["", "全部"], ["tank", "坦克"], ["carry", "输出"], ["support", "辅助"]]
	for i in tabs.size():
		var id: String = tabs[i][0]
		var b := Kit.button(str(tabs[i][1]), "ButtonTabOn" if filt == id else "ButtonTab", _set_filter.bind(id))
		b.position = Vector2(332.0 + float(i) * 84.0, 172)
		b.size = Vector2(76, 28)
		content.add_child(b)
	_lbl(content, "单击预选，再次单击锁定" if human_turn else "", Tok.TX_12, Tok.T3, 700, 178, 248, HORIZONTAL_ALIGNMENT_RIGHT)
	var heroes: Array = []
	for hid in HeroesDB.ORDER:
		if filt == "" or _role_of(str(hid)) == filt:
			heroes.append(str(hid))
	for i in heroes.size():
		_pool_card(s, d, str(heroes[i]), 332.0 + float(i % POOL_COLS) * (POOL_W + 8.0), 208.0 + float(i / POOL_COLS) * 120.0, human_turn, action, ok)
	detail = Control.new()
	detail.position = Vector2(332, 572)
	detail.size = Vector2(616, 84)
	detail.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.add_child(detail)
	_fill_detail()
	var btns: Array = []
	if human_turn:
		var ready: bool = sel != "" and ok.has(sel)
		btns.append([("%s %s" % ["锁定" if action == "pick" else "禁用", _hname(sel)]) if ready else ("先点一个英雄"), _lock, 200, "ButtonPrimary", not ready])
		if suggest != "" and sel != suggest:
			btns.append(["预选建议：%s" % _hname(suggest), _choose.bind(suggest), 180])
	_footer(_status(), btns)

## the two ban slots of a side, under the score bar
func _ban_row(d: Dictionary, side: int, action: String, dside: int, human_turn: bool) -> void:
	var banned: Array = d["bans"][side]
	var right: bool = side == 1
	_lbl(content, "禁用", Tok.TX_12, Tok.T3, 16.0 if not right else W - 16.0 - 40.0, 102, 40, HORIZONTAL_ALIGNMENT_LEFT if not right else HORIZONTAL_ALIGNMENT_RIGHT)
	for i in 2:
		var bx: float = (60.0 + float(i) * 58.0) if not right else (W - 60.0 - 50.0 - float(i) * 58.0)
		var by := 86.0
		var now: bool = action == "ban" and dside == side and i == banned.size()
		var b := _box(content, bx, by, 50, 50, Tok.BG0, Tok.AMBER if now else (Tok.a(Tok.LOSE, 0.6) if i < banned.size() else Tok.LINE), 2 if now else 1)
		if now:
			pulse.append(b)
		if i < banned.size():
			_portrait(content, str(banned[i]), bx + 3, by + 3, 44, 44, _row(side), Tok.MOD_DIM2)
			_slash(content, bx, by, 50, 50)
		elif now and human_turn and sel != "":
			_portrait(content, sel, bx + 3, by + 3, 44, 44, 0, Tok.a(Color.WHITE, 0.55))

## one player of a side: role, name, the hero (picked, previewed or still open)
func _draft_slot(s: Dictionary, d: Dictionary, side: int, role: String, x: float, y: float, w: float, h: float, action: String, dside: int, human_turn: bool) -> void:
	var p: Dictionary = _roles[side][role]
	var hid: String = str(d["picks"][side].get(role, ""))
	var col: Color = scol(side)
	var right: bool = side == 1
	var choosing: bool = hid == "" and action == "pick" and dside == side
	var preview: bool = hid == "" and human_turn and side == lg.human_side and action == "pick" and sel != "" and _role_of(sel) == role
	var b := _box(content, x, y, w, h, Tok.BG1, Tok.AMBER if choosing else (Tok.a(col, 0.7) if hid != "" else Tok.LINE), 2 if choosing else 1)
	if choosing:
		pulse.append(b)
	_rect(content, x if not right else x + w - 4.0, y, 4, h, col)
	var al := HORIZONTAL_ALIGNMENT_LEFT if not right else HORIZONTAL_ALIGNMENT_RIGHT
	# header: glyph, role, player
	var gx: float = x + 14.0 if not right else x + w - 14.0 - 14.0
	_glyph(content, role, gx, y + 12, 2)
	var tx: float = x + 34.0 if not right else x + 12.0
	_lbl(content, "%s  %s" % [str(HeroesDB.ROLE_NAMES[role]), str(p["name"])] if not right else "%s  %s" % [str(p["name"]), str(HeroesDB.ROLE_NAMES[role])], Tok.TX_14, Tok.T1, tx, y + 8, w - 48, al)
	# portrait
	var px: float = x + 14.0 if not right else x + w - 14.0 - 100.0
	_box(content, px, y + 38, 100, 100, Tok.BG0, Tok.a(Tok.role_color(role), 0.5))
	var show: String = hid if hid != "" else (sel if preview else "")
	if show != "":
		_portrait(content, show, px + 2, y + 40, 96, 96, _row(side), Color.WHITE if hid != "" else Tok.a(Color.WHITE, 0.5))
	else:
		_lbl(content, "?", Tok.PX_36, Tok.T3, px, y + 64, 100, HORIZONTAL_ALIGNMENT_CENTER)
	# text column
	var cx: float = x + 126.0 if not right else x + 12.0
	var cw: float = w - 140.0
	if hid != "":
		_lbl(content, _hname(hid), Tok.TX_20, Tok.AMBER, cx, y + 40, cw, al)
		var sig: bool = (p.get("sig", {}) as Dictionary).has(hid)
		_lbl(content, str(Profiles.stage(p, hid)[1]) + ("  ★招牌" if sig else ""), Tok.TX_12, Tok.AMBER if sig else Tok.T2, cx, y + 70, cw, al)
	elif preview:
		_lbl(content, _hname(sel), Tok.TX_20, Tok.CYAN, cx, y + 40, cw, al)
		_lbl(content, "预选中", Tok.TX_12, Tok.CYAN, cx, y + 70, cw, al)
	else:
		var l := _lbl(content, "选择中" if choosing else "等待选择", Tok.TX_16, Tok.AMBER if choosing else Tok.T3, cx, y + 44, cw, al)
		if choosing:
			pulse.append(l)
	# signature heroes
	_lbl(content, "招牌", Tok.TX_12, Tok.T3, cx, y + 92, cw, al)
	var i := 0
	for sh in p.get("sig", {}):
		var ix: float = (cx + float(i) * 40.0) if not right else (cx + cw - 36.0 - float(i) * 40.0)
		var gone: bool = d["taken"].has(str(sh))
		_portrait(content, str(sh), ix, y + 110, 36, 36, 0, Tok.MOD_DIM2 if gone else Color.WHITE)
		i += 1

## a hero card of the pool: free / banned / picked; clickable on the human's turn
func _pool_card(s: Dictionary, d: Dictionary, hid: String, x: float, y: float, human_turn: bool, action: String, ok: Array) -> void:
	var role: String = _role_of(hid)
	var rc: Color = Tok.role_color(role)
	var banned_by := -1
	var picked_by := -1
	for side in 2:
		if (d["bans"][side] as Array).has(hid):
			banned_by = side
		if str(d["picks"][side].get(role, "")) == hid:
			picked_by = side
	var avail: bool = human_turn and ok.has(hid)
	var chosen: bool = human_turn and sel == hid
	var border: Color = Tok.LINE
	var tint := Color.WHITE
	if banned_by >= 0:
		tint = Tok.MOD_DIM2
	elif picked_by >= 0:
		border = scol(picked_by)
		tint = Tok.MOD_IDLE
	elif human_turn and not avail:
		tint = Tok.MOD_DIM
	if chosen:
		border = Tok.CYAN
	_box(content, x, y, POOL_W, 112, Tok.BG1 if banned_by < 0 else Tok.BG0, border, 3 if chosen else (2 if picked_by >= 0 else 1))
	_rect(content, x + 1, y + 109, POOL_W - 2.0, 2, Tok.a(rc, 0.8 if banned_by < 0 else 0.25))
	_portrait(content, hid, x + (POOL_W - 64.0) * 0.5, y + 8, 64, 64, _row(picked_by) if picked_by >= 0 else 0, tint)
	_lbl(content, _hname(hid), Tok.TX_14, Tok.T1 if banned_by < 0 else Tok.T3, x + 2, y + 72, POOL_W - 4.0, HORIZONTAL_ALIGNMENT_CENTER)
	if banned_by >= 0:
		_slash(content, x + (POOL_W - 72.0) * 0.5, y + 4, 72, 72)
		_lbl(content, "已禁用", Tok.TX_12, Tok.LOSE, x + 2, y + 92, POOL_W - 4.0, HORIZONTAL_ALIGNMENT_CENTER)
	elif picked_by >= 0:
		_rect(content, x + 1, y + 1, POOL_W - 2.0, 18, Tok.a(scol(picked_by), 0.85))
		_lbl(content, str(World.team(lg.season["world"], Series.tid(s, picked_by)).get("short", "")), Tok.TX_12, Tok.BG0, x + 2, y + 2, POOL_W - 4.0, HORIZONTAL_ALIGNMENT_CENTER)
		_lbl(content, "已选", Tok.TX_12, scol(picked_by), x + 2, y + 92, POOL_W - 4.0, HORIZONTAL_ALIGNMENT_CENTER)
	elif avail:
		# whose hero it is: my player for a pick, their player for a ban
		var hs: int = lg.human_side
		var who: Dictionary = _roles[hs][role] if action == "pick" else _roles[1 - hs][role]
		var sig: bool = (who.get("sig", {}) as Dictionary).has(hid)
		var note: String = str(Profiles.stage(who, hid)[1])
		if action == "ban":
			note = "对手" + note
		_lbl(content, ("★" if sig else "") + note, Tok.TX_12, Tok.AMBER if sig else Tok.T2, x + 2, y + 92, POOL_W - 4.0, HORIZONTAL_ALIGNMENT_CENTER)
	else:
		_lbl(content, str(HeroesDB.ROLE_NAMES.get(role, "")), Tok.TX_12, Tok.T3, x + 2, y + 92, POOL_W - 4.0, HORIZONTAL_ALIGNMENT_CENTER)
	if avail and hid == suggest:
		_box(content, x + 4, y + 4, 36, 18, Tok.a(Tok.AMBER, 0.15), Tok.AMBER)
		_lbl(content, "建议", Tok.TX_12, Tok.AMBER, x + 4, y + 5, 36, HORIZONTAL_ALIGNMENT_CENTER)
	_hit(content, x, y, POOL_W, 112, _choose.bind(hid) if avail else Callable(), hid)

## the detail panel under the pool: hovered hero, else the preview, else the suggestion
func _fill_detail() -> void:
	if detail == null or not is_instance_valid(detail):
		return
	for c in detail.get_children():
		detail.remove_child(c)
		c.queue_free()
	var hid: String = hover if hover != "" else (sel if sel != "" else suggest)
	_box(detail, 0, 0, 616, 84, Tok.BG1, Tok.LINE)
	if hid == "" or not HeroesDB.HEROES.has(hid):
		_lbl(detail, "把鼠标移到英雄上查看技能", Tok.TX_14, Tok.T3, 16, 30, 400)
		return
	var def: Dictionary = HeroesDB.HEROES[hid]
	var role: String = str(def["role"])
	_box(detail, 10, 10, 64, 64, Tok.BG0, Tok.a(Tok.role_color(role), 0.6))
	_portrait(detail, hid, 12, 12, 60, 60)
	_lbl(detail, str(def["name"]), Tok.TX_16, Tok.T1, 86, 8, 200)
	_glyph(detail, role, 86, 36, 2)
	_lbl(detail, str(def.get("title", "")), Tok.TX_12, Tok.T2, 104, 32, 190)
	var note := ""
	if lg.human_side >= 0 and _roles.size() == 2:
		var mine: Dictionary = _roles[lg.human_side].get(role, {})
		var theirs: Dictionary = _roles[1 - lg.human_side].get(role, {})
		if not mine.is_empty():
			note = "%s %s" % [str(mine["name"]), str(Profiles.stage(mine, hid)[1])]
		if not theirs.is_empty():
			note += "  ·  对手 %s %s" % [str(theirs["name"]), str(Profiles.stage(theirs, hid)[1])]
	_lbl(detail, note, Tok.TX_12, Tok.T3, 86, 56, 210)
	var icons: Dictionary = def.get("icons", {})
	for i in SKILL_KEYS.size():
		var k: String = SKILL_KEYS[i][0]
		var sx: float = 300.0 + float(i) * 78.0
		_box(detail, sx + 30, 6, 40, 40, Tok.BG0, Tok.LINE)
		var ik: String = str(icons.get(k, ""))
		if lg.gm.TEX.has(ik):
			var tr := TextureRect.new()
			tr.texture = lg.gm.TEX[ik]
			tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			tr.stretch_mode = TextureRect.STRETCH_SCALE
			tr.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
			tr.position = Vector2(sx + 34, 10)
			tr.size = Vector2(32, 32)
			detail.add_child(tr)
			preload("res://ui/fine/skill_card.gd").on(tr, hid, k)
		var sk: Dictionary = def.get("skills", {}).get(k, {})
		_lbl(detail, "被动" if str(sk.get("type", "")) == "passive" else str(SKILL_KEYS[i][1]), Tok.TX_12, Tok.T3, sx, 16, 26, HORIZONTAL_ALIGNMENT_RIGHT)
		_lbl(detail, str(sk.get("name", "")), Tok.TX_12, Tok.T1, sx + 4, 52, 92, HORIZONTAL_ALIGNMENT_CENTER)
	if hid == suggest and hover == "" and sel == "":
		_box(detail, 250, 10, 40, 20, Tok.a(Tok.AMBER, 0.15), Tok.AMBER)
		_lbl(detail, "建议", Tok.TX_12, Tok.AMBER, 250, 11, 40, HORIZONTAL_ALIGNMENT_CENTER)

# ============================================================ versus card after the draft (对阵 / 加载界面)
func _show_versus(s: Dictionary, d: Dictionary) -> void:
	var wd: Dictionary = lg.season["world"]
	var no: int = (s["maps"] as Array).size() + 1
	var mid: String = Series.next_map(s)
	var mname: String = lg._map_name(mid)
	_header(s, "第 %d 图 · %s · 禁选完成" % [no, mname])
	_roles = [Series.roles_of(s, wd, 0), Series.roles_of(s, wd, 1)]
	var hs: int = lg.human_side
	_lbl(content, "第 %d 图" % no, Tok.TX_12, Tok.T3, W * 0.5 - 100, 88, 200, HORIZONTAL_ALIGNMENT_CENTER)
	_lbl(content, mname, Tok.PX_24, Tok.T1, W * 0.5 - 200, 104, 400, HORIZONTAL_ALIGNMENT_CENTER)
	_map_thumb(content, mid, W * 0.5 - 52, 220, 104, 104)
	_lbl(content, "VS", Tok.PX_36, Tok.AMBER, W * 0.5 - 52, 344, 104, HORIZONTAL_ALIGNMENT_CENTER)
	for side in 2:
		var col: Color = scol(side)
		for i in Series.ROLE_ORDER.size():
			var role: String = Series.ROLE_ORDER[i]
			var x: float = (16.0 + float(i) * 190.0) if side == 0 else (W - 16.0 - 180.0 - float(2 - i) * 190.0)
			_vs_card(s, d, side, role, x, 160, 180, 344, col)
		# bans under the cards
		var bx: float = 16.0 if side == 0 else W - 16.0 - 160.0
		_lbl(content, "禁用", Tok.TX_12, Tok.T3, bx, 538, 40, HORIZONTAL_ALIGNMENT_LEFT)
		var banned: Array = d["bans"][side]
		for j in banned.size():
			var jx: float = bx + 44.0 + float(j) * 52.0
			_box(content, jx, 524, 44, 44, Tok.BG0, Tok.a(Tok.LOSE, 0.6))
			_portrait(content, str(banned[j]), jx + 2, 526, 40, 40, _row(side), Tok.MOD_DIM2)
			_slash(content, jx, 524, 44, 44)
	var btns: Array = []
	if hs >= 0:
		var cap_role := ""
		for r in s["lineup"][hs]:
			if str(s["lineup"][hs][r]) == Cast.PROTAGONIST:
				cap_role = str(r)
		if cap_role != "":
			btns.append(["亲自上场（操控 %s）" % _hname(str(d["picks"][hs][cap_role])), lg._play_map.bind(true), 240, "ButtonPrimary"])
			btns.append(["观战（AI 代打）", lg._play_map.bind(false), 160])
		else:
			btns.append(["观战（队长在替补席）", lg._play_map.bind(false), 200, "ButtonPrimary"])
	else:
		btns.append(["观战本图", lg._play_map.bind(false), 140, "ButtonPrimary"])
	btns.append(["跳过（直接出结果）", lg._quick_map, 180])
	if hs < 0:
		btns.append(["返回赛程", lg._back_to_hub, 120])
	_footer(_status(), btns)

func _vs_card(s: Dictionary, d: Dictionary, side: int, role: String, x: float, y: float, w: float, h: float, col: Color) -> void:
	var p: Dictionary = _roles[side][role]
	var hid: String = str(d["picks"][side].get(role, ""))
	var me: bool = side == lg.human_side and str(p.get("id", "")) == Cast.PROTAGONIST
	_box(content, x, y, w, h, Tok.BG1, Tok.a(col, 0.7), 2 if me else 1)
	_rect(content, x, y, w, 4, col)
	_glyph(content, role, x + 12, y + 16, 2)
	_lbl(content, str(HeroesDB.ROLE_NAMES[role]), Tok.TX_12, Tok.role_color(role), x + 32, y + 12, 60)
	if me:
		_box(content, x + w - 52, y + 12, 40, 20, Tok.a(Tok.CYAN, 0.15), Tok.CYAN)
		_lbl(content, "你", Tok.TX_12, Tok.CYAN, x + w - 52, y + 13, 40, HORIZONTAL_ALIGNMENT_CENTER)
	_box(content, x + 12, y + 44, w - 24, w - 24, Tok.BG0, Tok.LINE)
	_portrait(content, hid, x + 14, y + 46, w - 28, w - 28, _row(side))
	var ty: float = y + w + 32.0
	_lbl(content, _hname(hid), Tok.PX_24, Tok.AMBER, x + 8, ty, w - 16, HORIZONTAL_ALIGNMENT_CENTER)
	_lbl(content, str(p["name"]), Tok.TX_16, Tok.T1, x + 8, ty + 36, w - 16, HORIZONTAL_ALIGNMENT_CENTER)
	var sig: bool = (p.get("sig", {}) as Dictionary).has(hid)
	_lbl(content, str(Profiles.stage(p, hid)[1]) + (" · ★招牌" if sig else ""), Tok.TX_12, Tok.AMBER if sig else Tok.T2, x + 8, ty + 62, w - 16, HORIZONTAL_ALIGNMENT_CENTER)
	var hdef: Dictionary = HeroesDB.HEROES.get(hid, {})
	var tl := _wrap(content, str(hdef.get("title", "")), Tok.TX_12, Tok.T3, x + 8, ty + 84, w - 16, 36)
	tl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

# ============================================================ result of one map (单图结算)
var fine = null                # the page of the new look (ui/fine/result.gd)
func _show_map_result(s: Dictionary, idx: int) -> void:
	if GameSettings.fine_art:
		if fine == null:
			fine = preload("res://ui/fine/result.gd").new()
			fine.bc = self
		fine.show(s, idx)
		return
	var m: Dictionary = s["maps"][idx]
	var ws: int = int(m["winner"])
	var wc: Color = scol(ws)
	_header(s, "第 %d 图结算" % (idx + 1))
	var hs: int = lg.human_side
	var verdict := ""
	if hs >= 0:
		verdict = "胜利" if ws == hs else "失利"
	_lbl(content, "%s 赢下第 %d 图 · %s" % [lg._tname(Series.tid(s, ws)), idx + 1, lg._map_name(str(m["map"]))], Tok.PX_24, wc, 16, 88, W - 32, HORIZONTAL_ALIGNMENT_CENTER)
	var mode: String = {"full": "实机", "mixed": "实机 + 续算"}.get(str(m.get("mode", "")), "直接出结果")
	_lbl(content, ("%s  ·  回合 %d : %d  ·  %s" % [verdict, int(m["score"][0]), int(m["score"][1]), mode]) if verdict != "" else ("回合 %d : %d  ·  %s" % [int(m["score"][0]), int(m["score"][1]), mode]), Tok.TX_14, Tok.T2, 16, 122, W - 32, HORIZONTAL_ALIGNMENT_CENTER)
	# round timeline
	var rounds: Array = m.get("rounds", [])
	var rx: float = W * 0.5 - float(rounds.size()) * 22.0
	for i in rounds.size():
		var r: Dictionary = rounds[i]
		var rw: int = int(r.get("winner", 0))
		var c: Color = scol(rw) if rw >= 0 and rw <= 1 else Tok.T3
		var reason: String = str(r.get("reason", ""))
		var mark: String = "歼" if reason.contains("全歼") else ("占" if reason.contains("占领") else "平")
		_box(content, rx + float(i) * 44.0 + 4.0, 150, 36, 36, Tok.a(c, 0.2), c)
		_lbl(content, mark, Tok.TX_14, c, rx + float(i) * 44.0 + 4.0, 158, 36, HORIZONTAL_ALIGNMENT_CENTER)
		_lbl(content, str(i + 1), Tok.TX_12, Tok.T3, rx + float(i) * 44.0 + 4.0, 188, 36, HORIZONTAL_ALIGNMENT_CENTER)
	if not rounds.is_empty():
		_lbl(content, "歼 = 全歼对手    占 = 占领核心", Tok.TX_12, Tok.T3, W - 16 - 300, 160, 300, HORIZONTAL_ALIGNMENT_RIGHT)
	# both tables
	var players: Dictionary = m.get("players", {})
	var max_dmg := 1.0
	for pid in players:
		max_dmg = maxf(max_dmg, float(players[pid].get("dmg", 0.0)))
	for side in 2:
		var x: float = 16.0 if side == 0 else 648.0
		_score_table(s, m, side, players, max_dmg, x, 216, 616)
	_footer("第 %d 图结束：%s 获胜。" % [idx + 1, lg._tname(Series.tid(s, ws))], [["继续", _ack_map, 150, "ButtonPrimary"]])

func _score_table(s: Dictionary, m: Dictionary, side: int, players: Dictionary, max_dmg: float, x: float, y: float, w: float) -> void:
	var col: Color = scol(side)
	var won: bool = int(m["winner"]) == side
	var n_rows := 0
	for pid in players:
		if int(players[pid].get("side", -1)) == side:
			n_rows += 1
	var h: float = minf(FOOT_Y - 12.0 - y, 78.0 + float(maxi(n_rows, 1)) * 92.0)
	_box(content, x, y, w, h, Tok.BG1, Tok.a(col, 0.6) if won else Tok.LINE)
	_rect(content, x, y, w, 3, col)
	_lbl(content, lg._tname(Series.tid(s, side)), Tok.TX_20, col, x + 12, y + 10, 300)
	_lbl(content, "胜" if won else "负", Tok.TX_16, Tok.WIN if won else Tok.LOSE, x + w - 60, y + 12, 48, HORIZONTAL_ALIGNMENT_RIGHT)
	var heads := [["选手 / 英雄", 84.0], ["击倒 / 阵亡 / 助攻", 270.0], ["伤害", 400.0], ["治疗", 540.0]]
	for hh in heads:
		_lbl(content, str(hh[0]), Tok.TX_12, Tok.T3, x + float(hh[1]), y + 46, 140)
	var rows := []
	for pid in players:
		if int(players[pid].get("side", -1)) == side:
			rows.append(str(pid))
	var order := {"carry": 0, "tank": 1, "support": 2}
	rows.sort_custom(func(a, b) -> bool:
		var ra: int = int(order.get(_role_of(str(players[a].get("hero", ""))), 3))
		var rb: int = int(order.get(_role_of(str(players[b].get("hero", ""))), 3))
		return ra < rb if ra != rb else float(players[a].get("dmg", 0.0)) > float(players[b].get("dmg", 0.0)))
	var ry: float = y + 70.0
	for pid in rows:
		var e: Dictionary = players[pid]
		var hid: String = str(e.get("hero", ""))
		var mvp: bool = str(m.get("mvp", "")) == pid
		_box(content, x + 12, ry, w - 24, 84, Tok.BG2 if mvp else Tok.BG1, Tok.AMBER if mvp else Tok.LINE)
		_box(content, x + 20, ry + 8, 68, 68, Tok.BG0, Tok.LINE)
		_portrait(content, hid, x + 22, ry + 10, 64, 64, _row(side))
		_lbl(content, Stories.player_name(lg.season, pid), Tok.TX_16, Tok.AMBER if mvp else Tok.T1, x + 96, ry + 12, 160)
		_lbl(content, _hname(hid) if hid != "" else "", Tok.TX_12, Tok.T2, x + 96, ry + 40, 160)
		if mvp:
			_box(content, x + 96, ry + 58, 40, 18, Tok.a(Tok.AMBER, 0.15), Tok.AMBER)
			_lbl(content, "MVP", Tok.TX_12, Tok.AMBER, x + 96, ry + 59, 40, HORIZONTAL_ALIGNMENT_CENTER)
		_lbl(content, "%d / %d / %d" % [int(e.get("k", 0)), int(e.get("d", 0)), int(e.get("a", 0))], Tok.TX_20, Tok.T1, x + 270, ry + 26, 120)
		var dmg: float = float(e.get("dmg", 0.0))
		_lbl(content, AK.money(int(dmg)), Tok.TX_14, Tok.T1, x + 400, ry + 20, 120)
		_rect(content, x + 400, ry + 46, 120, 6, Tok.LINE)
		_rect(content, x + 400, ry + 46, 120.0 * clampf(dmg / max_dmg, 0.0, 1.0), 6, col)
		var heal: float = float(e.get("heal", 0.0))
		_lbl(content, str(int(heal)) if heal >= 1.0 else "—", Tok.TX_14, Tok.SUPPORT if heal >= 1.0 else Tok.T3, x + 540, ry + 26, 70)
		ry += 92.0
	if rows.is_empty():
		_lbl(content, "没有选手数据", Tok.TX_14, Tok.T3, x + 12, ry + 12, 300)

# ============================================================ series result (系列赛结算)
func _show_result(s: Dictionary) -> void:
	var hs: int = lg.human_side
	var win_side: int = 0 if str(s["winner"]) == str(s["a"]) else 1
	var wname: String = lg._tname(str(s["winner"]))
	var wc: Color = scol(win_side)
	_header(s, "系列赛结束")
	var line: String = str(WIN_LINES.get(str(s["kind"]), "获胜"))
	if str(s["kind"]) == "cup":
		line = "晋级下一轮" if int(s.get("round", 0)) < 3 else "夺得联赛杯"
	_lbl(content, "%s  %s" % [wname, line], Tok.PX_36, wc, 16, 84, W - 32, HORIZONTAL_ALIGNMENT_CENTER)
	if hs >= 0:
		var win: bool = win_side == hs
		_lbl(content, "赢下系列赛" if win else "输掉系列赛", Tok.PX_24, Tok.AMBER if win else Tok.LOSE, 16, 128, W - 32, HORIZONTAL_ALIGNMENT_CENTER)
	# map strip
	var maps: Array = s["maps"]
	var mw := 404.0
	var mx0: float = (W - float(maps.size()) * (mw + 12.0) + 12.0) * 0.5
	for i in maps.size():
		var m: Dictionary = maps[i]
		var x: float = mx0 + float(i) * (mw + 12.0)
		var y := 168.0
		var mside: int = int(m["winner"])
		_box(content, x, y, mw, 128, Tok.BG1, Tok.a(scol(mside), 0.6))
		_map_thumb(content, str(m["map"]), x + 8, y + 8, 112, 112)
		_lbl(content, "第 %d 图  %s" % [i + 1, lg._map_name(str(m["map"]))], Tok.TX_14, Tok.T1, x + 132, y + 8, 200)
		_lbl(content, {"full": "实机", "mixed": "实机+续算"}.get(str(m.get("mode", "")), "直接出结果"), Tok.TX_12, Tok.T3, x + mw - 100, y + 10, 90, HORIZONTAL_ALIGNMENT_RIGHT)
		_lbl(content, str(int(m["score"][0])), Tok.PX_24, scol(0), x + 132, y + 32, 24, HORIZONTAL_ALIGNMENT_CENTER)      # each number in the colour of its side
		_lbl(content, ":", Tok.PX_24, Tok.T3, x + 156, y + 32, 14, HORIZONTAL_ALIGNMENT_CENTER)
		_lbl(content, str(int(m["score"][1])), Tok.PX_24, scol(1), x + 170, y + 32, 24, HORIZONTAL_ALIGNMENT_CENTER)
		_lbl(content, "%s 获胜" % lg._tname(Series.tid(s, mside)), Tok.TX_12, scol(mside), x + 236, y + 40, 160)
		for side in 2:
			for j in 3:
				var hid: String = str(m["picks"][side][j]) if (m["picks"][side] as Array).size() > j else ""
				var ix: float = x + 132.0 + float(side) * 136.0 + float(j) * 40.0
				_box(content, ix, y + 76, 36, 36, Tok.BG0, Tok.a(scol(side), 0.5))
				_portrait(content, hid, ix + 2, y + 78, 32, 32, _row(side))
	# series MVP (compact) and, for the human club, 这场的关键 (D38-F2) under it
	var mvp: String = Series.series_mvp(s)
	var st: Dictionary = Series.series_stats(s)
	var my := 308.0
	var mh: float = FOOT_Y - 12.0 - my
	var keys: Array = Keys.for_series(lg.season, s) if hs >= 0 else []
	var mvp_h: float = 144.0 if not keys.is_empty() else mh
	_box(content, 16, my, 300, mvp_h, Tok.BG1, Tok.AMBER)
	_lbl(content, "系列赛 MVP", Tok.TX_16, Tok.AMBER, 16, my + 8, 300, HORIZONTAL_ALIGNMENT_CENTER)
	if mvp != "" and st.has(mvp):
		var e: Dictionary = st[mvp]
		var hid := ""
		var best_n := -1
		for h in e["heroes"]:
			if int(e["heroes"][h]) > best_n:
				best_n = int(e["heroes"][h])
				hid = str(h)
		if keys.is_empty():
			_box(content, 106, my + 40, 120, 120, Tok.BG0, scol(int(e["side"])))
			_portrait(content, hid, 108, my + 42, 116, 116, _row(int(e["side"])))
			_lbl(content, Stories.player_name(lg.season, mvp), Tok.PX_24, Tok.T1, 16, my + 170, 300, HORIZONTAL_ALIGNMENT_CENTER)
			_lbl(content, "%s · %s" % [lg._tname(Series.tid(s, int(e["side"]))), _hname(hid)], Tok.TX_12, Tok.T2, 16, my + 204, 300, HORIZONTAL_ALIGNMENT_CENTER)
			_lbl(content, "%d / %d / %d" % [int(e["k"]), int(e["d"]), int(e["a"])], Tok.PX_24, Tok.AMBER, 16, my + 228, 300, HORIZONTAL_ALIGNMENT_CENTER)
			_lbl(content, "伤害 %s%s" % [AK.money(int(e["dmg"])), ("  治疗 " + AK.money(int(e["heal"]))) if float(e["heal"]) >= 1.0 else ""], Tok.TX_12, Tok.T2, 16, my + 266, 300, HORIZONTAL_ALIGNMENT_CENTER)
		else:
			_box(content, 28, my + 36, 100, 100, Tok.BG0, scol(int(e["side"])))
			_portrait(content, hid, 30, my + 38, 96, 96, _row(int(e["side"])))
			_lbl(content, Stories.player_name(lg.season, mvp), Tok.TX_20, Tok.T1, 140, my + 38, 170)
			_lbl(content, "%s · %s" % [lg._tname(Series.tid(s, int(e["side"]))), _hname(hid)], Tok.TX_12, Tok.T2, 140, my + 66, 170)
			_lbl(content, "%d / %d / %d" % [int(e["k"]), int(e["d"]), int(e["a"])], Tok.TX_20, Tok.AMBER, 140, my + 86, 170)
			_lbl(content, "伤害 " + AK.money(int(e["dmg"])), Tok.TX_12, Tok.T2, 140, my + 114, 170)
	else:
		_lbl(content, "没有选手数据", Tok.TX_14, Tok.T3, 16, my + 60, 300, HORIZONTAL_ALIGNMENT_CENTER)
	if not keys.is_empty():
		var ky: float = my + mvp_h + 10.0
		var kh: float = FOOT_Y - 12.0 - ky
		_box(content, 16, ky, 300, kh, Tok.BG1, Tok.CYAN)
		_lbl(content, "这场的关键", Tok.TX_16, Tok.CYAN, 30, ky + 8, 270)
		var line_h: float = (kh - 46.0) / float(keys.size())
		for i in keys.size():
			_rect(content, 31, ky + 43.0 + float(i) * line_h, 5, 5, Tok.CYAN)          # the mark stands alone: the second line starts under the first
			_wrap(content, str(keys[i]), Tok.TX_14, Tok.T1, 44, ky + 33.0 + float(i) * line_h, 258, line_h - 2.0)
	# the stat table
	var tx := 332.0
	var tw: float = W - 16.0 - tx
	var cols := [0.0, 160.0, 330.0, 470.0, 570.0, 670.0, 770.0]
	var heads := ["选手", "英雄", "击倒 / 阵亡 / 助攻", "伤害", "承受伤害", "治疗", "评分"]
	_box(content, tx, my, tw, mh, Tok.BG1, Tok.LINE)
	for i in heads.size():
		_lbl(content, str(heads[i]), Tok.TX_12, Tok.T3, tx + 16.0 + float(cols[i]), my + 10, 140)
	var ry: float = my + 34.0
	var rh: float = 40.0 if st.size() <= 6 else 32.0
	var isz: float = rh - 4.0
	for side in 2:
		_rect(content, tx + 12, ry + 3, 4, 14, scol(side))
		_lbl(content, lg._tname(Series.tid(s, side)), Tok.TX_14, scol(side), tx + 22, ry, 300)
		ry += 24.0
		var rows := []
		for pid in st:
			if int(st[pid]["side"]) == side:
				rows.append(pid)
		rows.sort_custom(func(a, b) -> bool: return float(st[a]["score"]) > float(st[b]["score"]))
		for pid in rows:
			var e2: Dictionary = st[pid]
			var is_mvp: bool = str(pid) == mvp
			var ink: Color = Tok.AMBER if is_mvp else Tok.T1
			if is_mvp:
				_rect(content, tx + 8, ry - 2, tw - 16, rh - 2.0, Tok.a(Tok.AMBER, 0.08))
			_lbl(content, Stories.player_name(lg.season, str(pid)), Tok.TX_14, ink, tx + 16.0 + float(cols[0]), ry + (rh - 24.0) * 0.5, 150)
			var j := 0
			for h in e2["heroes"]:
				_portrait(content, str(h), tx + 16.0 + float(cols[1]) + float(j) * (isz + 4.0), ry - 2.0, isz, isz, _row(side))
				j += 1
			_lbl(content, "%d / %d / %d" % [int(e2["k"]), int(e2["d"]), int(e2["a"])], Tok.TX_14, ink, tx + 16.0 + float(cols[2]), ry + (rh - 24.0) * 0.5, 120)
			_lbl(content, AK.money(int(e2["dmg"])), Tok.TX_14, ink, tx + 16.0 + float(cols[3]), ry + (rh - 24.0) * 0.5, 110)
			_lbl(content, AK.money(int(e2["taken"])) if float(e2.get("taken", 0.0)) >= 1.0 else "—", Tok.TX_14, ink, tx + 16.0 + float(cols[4]), ry + (rh - 24.0) * 0.5, 100)
			_lbl(content, AK.money(int(e2["heal"])) if float(e2["heal"]) >= 1.0 else "—", Tok.TX_14, ink, tx + 16.0 + float(cols[5]), ry + (rh - 24.0) * 0.5, 100)
			_lbl(content, "%.1f" % float(e2["score"]), Tok.TX_14, ink, tx + 16.0 + float(cols[6]), ry + (rh - 24.0) * 0.5, 80)
			ry += rh
		ry += 6.0
	_footer(_status(), [["详细数据", _series_details.bind(s, st, mvp), 120], ["返回赛程", lg._back_to_hub, 150, "ButtonPrimary"]])
	if _detail_of == str(s.get("winner", "")) + str(st.keys()):          # the page was built again under it
		_series_details(s, st, mvp)

## the totals of the series on one page, over the result; a second click puts it away
var _detail_page: Control
var _detail_of := ""
func _series_details(s: Dictionary, st: Dictionary, mvp: String) -> void:
	if _detail_page != null and is_instance_valid(_detail_page) and not _detail_page.is_queued_for_deletion():
		_detail_page.queue_free()
		_detail_page = null
		_detail_of = ""
		return
	_detail_of = str(s.get("winner", "")) + str(st.keys())
	const Table := preload("res://ui/fine/stats_table.gd")
	const Res := preload("res://ui/fine/result.gd")
	var mine: int = maxi(lg.human_side, 0)
	var h: float = Table.height(st.size())
	_detail_page = Control.new()
	_detail_page.size = Vector2(W, FOOT_Y)
	_detail_page.mouse_filter = Control.MOUSE_FILTER_STOP
	content.add_child(_detail_page)
	_rect(_detail_page, 0, 0, W, FOOT_Y, Tok.a(Tok.BG0, 0.75))
	var y: float = maxf(20.0, (FOOT_Y - h) * 0.5)
	_box(_detail_page, 40, y - 18, W - 80, h + 34, Tok.BG1, Tok.LINE)
	Table.build(_detail_page, Vector2((W - Table.W) * 0.5, y), Res.rows_of(s, st, mine, mvp, lg.season),
		[lg._tname(Series.tid(s, mine)), lg._tname(Series.tid(s, 1 - mine))], [scol(mine), scol(1 - mine)], lg.gm.TEX)
