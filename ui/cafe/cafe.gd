extends Control
## 俯视的网咖：3D 画面（ui/cafe/stage.gd）+ 浮在上面的字和卡片。离开电脑后的主界面。
##   WASD 或点地面走动，Shift 快走，滚轮拉近；走到人或东西旁边按 E，也可以直接点。
##   人和今天的小事从 game/league/cafe.gd 来；升级、聊天、过一天都用原来的函数，这里不改规则。
const AK := preload("res://ui/apps/ak.gd")
const Stage := preload("res://ui/cafe/stage.gd")
const Cafe := preload("res://game/league/cafe.gd")
const Desk := preload("res://game/league/desk.gd")
const Growth := preload("res://game/league/growth.gd")
const Finance := preload("res://game/league/finance.gd")
const World := preload("res://game/league/world.gd")
const Calendar := preload("res://game/league/calendar.gd")
const Goals := preload("res://game/league/goals.gd")
const Pages := preload("res://ui/pages.gd")
const L := preload("res://toy/cafe/layout.gd")
const ZONE_GL := {"gym": "medal", "lounge": "heart", "data": "chart", "studio": "mic"}
const FACE := {"zhou": "zhou", "kid": "cafe_kid", "girl": "cafe_girl", "loud": "cafe_loud", "oldman": "oldman"}

signal open_pc                       # he sits down: the screen comes on when the camera is there
signal open_phone

var lg                               # ui/league_ui.gd
var stage: Stage
var pic: TextureRect
var over: Control                    # names, marks, bubbles: drawn at places of the room
var hud: Control                     # what stands still
var card: PanelContainer             # talk and buildings, at the bottom
var veil: ColorRect
var on := false                      # the room is what one looks at
var scene := {}
var tags := {}                       # id -> Control over a head
var zone_tags := {}
var chip: PanelContainer             # what E does here
var chip_t: Label
var arrow: Control                   # what the chip is about
var chip_on := ""                    # target of the chip
var bubble: PanelContainer
var bubble_id := ""
var bubble_t := 0.0
var talk := {}                       # the conversation on the card
var barks := {}
var hint: Control
var hint_t := 9.0
var help_seen := false
var top_l: PanelContainer
var top_r: PanelContainer
var btn_phone: Button
var _shown := {}

func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true
	pic = TextureRect.new()
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode = TextureRect.STRETCH_SCALE
	pic.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	pic.set_anchors_preset(Control.PRESET_FULL_RECT)
	pic.mouse_filter = Control.MOUSE_FILTER_STOP
	pic.gui_input.connect(_floor_input)
	add_child(pic)
	over = _layer()
	hud = _layer()
	veil = ColorRect.new()
	veil.color = Color(0, 0, 0, 0)
	veil.set_anchors_preset(Control.PRESET_FULL_RECT)
	veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(veil)
	resized.connect(_fit)

func _layer() -> Control:
	var c := Control.new()
	c.set_anchors_preset(Control.PRESET_FULL_RECT)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(c)
	return c

func _make() -> void:
	if stage != null:
		return
	stage = Stage.new()
	stage.rng.randomize()
	add_child(stage)
	move_child(stage, 0)
	pic.texture = stage.get_texture()
	stage.came.connect(_came)
	stage.risen.connect(func() -> void: _show_hud(true))
	stage.seated.connect(func() -> void: open_pc.emit())
	_fit()

## the picture has as many pixels as the window gives it
func _fit() -> void:
	if stage == null or size.x < 8.0:
		return
	var k: float = 1.0
	if is_inside_tree():
		k = get_viewport().get_final_transform().get_scale().y
	var s := size * clampf(k, 1.0, 2.0)
	if s.y > 1440.0:
		s *= 1440.0 / s.y
	stage.size = Vector2i(maxi(320, int(s.x)), maxi(180, int(s.y)))

# ============================================================ in and out
## the room is looked at (rise = the camera gets up from the desk) or not
func enter(rise: bool) -> void:
	_make()
	on = true
	stage.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	refresh()
	if rise:
		stage.at_desk()
		stage.leave_chair()
		_show_hud(false)
	elif stage.mode != "walk":
		stage.leave_chair(true)
		_show_hud(true)

func leave() -> void:
	on = false
	close_card()
	if stage != null:
		stage.render_target_update_mode = SubViewport.UPDATE_DISABLED
		stage.at_desk()

func dim(yes: bool) -> void:                # a phone or a scene is in front
	var t := create_tween()
	t.tween_property(veil, "color:a", 0.55 if yes else 0.0, 0.18)
	_show_hud(not yes and stage != null and stage.mode == "walk")
	if yes:
		stage.steer = Vector2.ZERO

func _show_hud(yes: bool) -> void:
	hud.visible = yes
	over.visible = yes

func sit() -> void:
	if stage == null or stage.mode != "walk":
		return
	close_card()
	_show_hud(false)
	stage.sit_down()
	stage.take_chair()

func skip() -> void:                        # any key while the camera flies
	if stage.mode == "rise":
		stage.u = maxf(stage.u, 0.9)
	elif stage.mode == "sit":
		stage.u = minf(stage.u, 0.1)

# ============================================================ what the save says
func refresh() -> void:
	if lg == null or lg.season.is_empty() or stage == null:
		return
	scene = Cafe.scene(lg.season)
	stage.show_scene(scene)
	_tags()
	_corner()
	if not talk.is_empty() and talk.get("kind", "") == "zone":
		_zone(str(talk["z"]))

func restyle() -> void:
	if stage != null and on:
		_shown = {}
		for t in tags.values() + zone_tags.values():
			t.queue_free()
		tags = {}
		zone_tags = {}
		for x in [chip, bubble, hint, arrow]:
			if x != null:
				x.queue_free()
		chip = null
		bubble = null
		hint = null
		arrow = null
		refresh()
		if card != null and not talk.is_empty():
			_draw_card()

func _panel(r := 10, l := 12, t := 8) -> StyleBoxFlat:
	var s := AK.pad(AK.sb(Tok.a(Tok.BG1, 0.97), r, 0, AK.rim(0.14)), l, t, l, t)
	if GameSettings.light and stage != null and stage.day < 0.5:           # pure white glares in a room at night
		s.bg_color = Color("e9e6ee")
	s.shadow_color = Color(0, 0, 0, 0.28)
	s.shadow_size = 6
	return s

# ------------------------------------------------------------ names over heads, signs over the buildings
func _tags() -> void:
	for id in tags.keys():
		if not scene["people"].any(func(x): return x["id"] == id):
			tags[id].queue_free()
			tags.erase(id)
	var ev: Dictionary = scene["event"]
	for x in scene["people"]:
		var id: String = str(x["id"])
		var bang: bool = not ev.is_empty() and not bool(ev["done"]) and str(ev["who"]) == id
		var key := "%s/%s" % [x["name"], bang]
		if tags.has(id) and tags[id].get_meta("key") == key:
			continue
		if tags.has(id):
			tags[id].queue_free()
			tags.erase(id)
		if str(x["name"]) == "" and not bang:
			continue
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 3)
		v.alignment = BoxContainer.ALIGNMENT_END
		v.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.set_meta("key", key)
		if bang:
			var b := AK.pane(v, AK.pad(AK.sb(Tok.ACC, 12), 9, 0, 9, 1), 24, 0)
			AK.box_of(b).size_flags_horizontal = Control.SIZE_SHRINK_CENTER
			AK.b(b, "!", 18, Tok.ON, AK.C)
			v.set_meta("bang", AK.box_of(b))
		if str(x["name"]) != "":
			var nm := AK.b(v, str(x["name"]), 14, Color("fffaf0") if x["role"] in ["mate", "coach", "zhou"] else Color("d8d2e0"), AK.C)
			nm.add_theme_color_override("font_outline_color", Color("1a1524"))
			nm.add_theme_constant_override("outline_size", 6)
			nm.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		over.add_child(v)
		tags[id] = v
	var money: int = Finance.money(lg.season["world"])
	for z in Growth.BASE_ORDER:
		var lvl: int = int(scene["levels"][z])
		var cost: int = Growth.next_cost(lg.season["world"], z)
		var key := "%d/%s" % [lvl, cost >= 0 and money >= cost]
		if zone_tags.has(z):
			if zone_tags[z].get_meta("key") == key:
				continue
			zone_tags[z].queue_free()
		var p := PanelContainer.new()
		p.set_meta("bare", true)
		p.set_meta("key", key)
		p.mouse_filter = Control.MOUSE_FILTER_IGNORE
		p.add_theme_stylebox_override("panel", AK.pad(AK.sb(Tok.a(Tok.BG1, 0.86), 9, 0, AK.rim(0.12)), 8, 3, 9, 4))
		var h := AK.hb(p, 6)
		AK.gl(h, ZONE_GL[z], 14, Tok.T2)
		AK.t(h, str(Growth.BASE[z]["name"]), 12)
		pips(h, lvl, 3.0)
		if cost >= 0 and money >= cost:                           # enough money for the next level
			var up := AK.pane(h, AK.pad(AK.sb(Tok.ACC, 8), 3, 0, 3, 0), 0.0, 0)
			AK.box_of(up).size_flags_horizontal = Control.SIZE_SHRINK_CENTER
			AK.box_of(up).size_flags_vertical = Control.SIZE_SHRINK_CENTER
			AK.gl(up, "up", 10, Tok.ON)
		over.add_child(p)
		zone_tags[z] = p

static func pips(parent: Node, lvl: int, r := 4.0) -> void:
	var h := AK.hb(parent, 3)
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	for i in Growth.BASE_MAX:
		var q := Panel.new()
		q.custom_minimum_size = Vector2(r * 2.6, r * 2.0)
		q.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		q.mouse_filter = Control.MOUSE_FILTER_IGNORE
		q.add_theme_stylebox_override("panel", AK.sb(Tok.CYAN if i < lvl else AK.a(Tok.T1, 0.20), int(r)))
		h.add_child(q)

# ------------------------------------------------------------ the corners
func _corner() -> void:
	var s: Dictionary = lg.season
	var w: Dictionary = s["world"]
	for x in [top_l, top_r]:
		if x != null:
			x.queue_free()
	var me: Dictionary = World.team(w, str(s["human"]))
	top_l = PanelContainer.new()
	top_l.set_meta("bare", true)
	top_l.add_theme_stylebox_override("panel", _panel(12, 12, 10))
	top_l.position = Vector2(12, 12)
	hud.add_child(top_l)
	var h := AK.hb(top_l, 10)
	AK.crest(h, me, 40)
	var v1 := AK.vb(h, 1)
	v1.alignment = BoxContainer.ALIGNMENT_CENTER
	var h0 := AK.hb(v1, 8)
	AK.b(h0, str(me.get("name", "")), 16)
	AK.t(h0, str(lg._stage_label()).split(" · ")[-1], 12, Tok.T3)
	var net: int = int(Finance.weekly_sheet(s)["net"])
	var h2 := AK.hb(v1, 6)
	AK.gl(h2, "bank", 14, Tok.T3)
	AK.b(h2, AK.money(Finance.money(w)), 14, Tok.T1 if Finance.money(w) >= 0 else AK.ink(Tok.LOSE))
	AK.t(h2, "%s / 周" % (("+" if net > 0 else "") + AK.money(net)), 12, AK.ink(Tok.WIN) if net >= 0 else AK.ink(Tok.LOSE))
	# today: the date, what the evening is for, and the next step
	top_r = PanelContainer.new()
	top_r.set_meta("bare", true)
	top_r.add_theme_stylebox_override("panel", _panel(12, 12, 10))
	top_r.custom_minimum_size.x = 214
	top_r.anchor_left = 1.0
	top_r.anchor_right = 1.0
	top_r.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	top_r.offset_left = -226
	top_r.offset_right = -12
	top_r.offset_top = 12
	hud.add_child(top_r)
	var r := AK.vb(top_r, 9)
	var h1 := AK.hb(r, 9)
	AK.gl(h1, "sun" if scene["day"] else "moon", 18, Tok.T2)
	var v2 := AK.vb(h1, 1)
	AK.grow(v2)
	AK.b(v2, Calendar.today_text(s), 14)
	AK.t(v2, Cafe.act_text(s), 12, Tok.T3)
	acts = AK.hb(r, 6)
	acts.visible = card == null
	var h3 := acts
	for a in lg.next_actions(true):
		var b := AK.btn(h3, str(a[0]), a[1], "go" if a[2] else "", 0, 34)
		AK.grow(b)
		b.tooltip_text = str(a[3])
		for k in ["normal", "hover", "pressed"]:
			(b.get_theme_stylebox(k) as StyleBoxFlat).content_margin_left = 6
			(b.get_theme_stylebox(k) as StyleBoxFlat).content_margin_right = 6
			if not a[2]:
				_edge(b.get_theme_stylebox(k))
	_bottom()

func _edge(q: StyleBoxFlat) -> void:
	q.bg_color = Tok.BG1.lerp(Tok.T1, 0.0 if GameSettings.light else 0.07)
	q.border_color = AK.rim(0.26)
	q.set_border_width_all(1)

var acts: HBoxContainer                    # the buttons of today: away while somebody talks
var row: HBoxContainer
func _bottom() -> void:
	if row != null:
		row.queue_free()
	row = HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	row.anchor_left = 1.0
	row.anchor_right = 1.0
	row.anchor_top = 1.0
	row.anchor_bottom = 1.0
	row.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	row.grow_vertical = Control.GROW_DIRECTION_BEGIN
	row.offset_right = -12
	row.offset_bottom = -12
	hud.add_child(row)
	row.visible = card == null
	var n: int = load("res://game/story/story.gd").pending(lg.season).size()
	btn_phone = AK.btn(row, "手机 · %d 条新消息" % n if n > 0 else "手机", func() -> void: open_phone.emit(), "solid", 0, 38, "chat")
	btn_phone.tooltip_text = "快捷键 Tab"
	btn_phone.custom_minimum_size.x = 170 if n > 0 else 92
	var b := AK.btn(row, "回电脑", _to_desk, "solid", 108, 38, "pc")
	b.tooltip_text = "走回自己的座位"
	for x in [btn_phone, b]:
		for k in ["normal", "hover", "pressed"]:
			_edge(x.get_theme_stylebox(k))
	if hint == null and not help_seen:
		var p := AK.pane(hud, _panel(10, 14, 8), 0.0, 16, true)
		hint = AK.box_of(p)
		hint.anchor_top = 1.0
		hint.anchor_bottom = 1.0
		hint.grow_vertical = Control.GROW_DIRECTION_BEGIN
		hint.offset_left = 12
		hint.offset_bottom = -12
		for q in [["W A S D", "走动"], ["Shift", "快走"], ["E", "互动"], ["滚轮", "拉近"], ["Tab", "手机"]]:
			var hh := AK.hb(p, 6)
			key(hh, q[0])
			AK.t(hh, q[1], 12, Tok.T2)

static func key(parent: Node, t: String, solid := false, now := false) -> void:       # now = this can be pressed at this moment
	if now:
		solid = true
	var p := AK.pane(parent, AK.pad(AK.sb(Tok.ACC if now else AK.a(Tok.T1, 0.12) if not solid else AK.a(Tok.ON, 0.14), 5, 0, AK.a(Tok.T1 if not solid else Tok.ON, 0.26 if not now else 0.0)), 6, 0, 6, 1), 0.0, 0)
	AK.box_of(p).size_flags_vertical = Control.SIZE_SHRINK_CENTER
	AK.box_of(p).size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	AK.t(p, t, 12, Tok.T1 if not solid else Tok.ON)

func _to_desk() -> void:
	if stage.mode != "walk":
		return
	close_card()
	var s: Array = L.SEATS["me"]
	stage.go_to(Vector2(s[4], s[5]), {"do": "pc"})

# ============================================================ every frame
var covered := false                        # a story scene is on the screen
func watch(seen: bool, scene_on: bool) -> void:
	if stage == null:
		return
	var draw := seen and on and not scene_on
	var m := SubViewport.UPDATE_ALWAYS if draw else SubViewport.UPDATE_DISABLED
	if stage.render_target_update_mode != m:
		stage.render_target_update_mode = m
	covered = not draw

func step(d: float) -> void:
	if not on or stage == null or covered:
		return
	stage.step(d)
	if stage.mode != "walk" or not over.visible:
		return
	_steer()
	_place(d)
	if hint != null and is_instance_valid(hint):
		if stage.steer != Vector2.ZERO or not stage.target.is_empty():
			hint_t -= d * 3.0
		hint_t -= d
		hint.modulate.a = clampf(hint_t, 0.0, 1.0)
		if hint_t <= 0.0:
			hint.queue_free()
			hint = null
			help_seen = true

func _typing() -> bool:
	return get_viewport().gui_get_focus_owner() is LineEdit

func _steer() -> void:
	var v := Vector2.ZERO
	if card == null and not _typing():
		for q in [[KEY_W, Vector2(0, -1)], [KEY_UP, Vector2(0, -1)], [KEY_S, Vector2(0, 1)], [KEY_DOWN, Vector2(0, 1)], [KEY_A, Vector2(-1, 0)], [KEY_LEFT, Vector2(-1, 0)], [KEY_D, Vector2(1, 0)], [KEY_RIGHT, Vector2(1, 0)]]:
			if Input.is_physical_key_pressed(q[0]):
				v += q[1]
	stage.steer = v.limit_length(1.0)
	stage.run = Input.is_physical_key_pressed(KEY_SHIFT)

func _at(p: Vector3) -> Vector2:
	return stage.screen_at(p) * size

func _put(c: Control, at: Vector2, lift := 0.0) -> void:            # centred over a point, whole pixels
	var s := c.get_combined_minimum_size()
	c.size = s
	c.position = (at - Vector2(s.x * 0.5, s.y + lift)).round()

## a tag half under a card or cut by the edge says nothing: it goes
func _clear_of_hud(c: Control) -> bool:
	var r := Rect2(c.position, c.size)
	if r.position.x < 4.0 or r.end.x > size.x - 4.0 or r.position.y < 0.0 or r.end.y > size.y:
		return false
	for q: Control in [top_l, top_r, card, row]:
		if q != null and is_instance_valid(q) and q.is_visible_in_tree() and q.get_global_rect().grow(2.0 if q in [top_l, top_r] else 9.0).intersects(Rect2(over.get_global_transform() * r.position, r.size)):
			return false
	return true

## where a person is in the picture: head and body
func _rect_of(p) -> Rect2:
	var c := _at(p.head())
	var r := absf(_at(p.head() + Vector3(p.head_r(), 0, 0)).x - c.x)
	var foot: float = maxf(_at(p.position).y, c.y + r)
	return Rect2(c.x - r, c.y - r, r * 2.0, foot - c.y + r)

var bodies := {}                           # id -> Rect2 in the picture, of this frame
var chip_way := 0
func _place(d: float) -> void:
	var near := _nearest()
	stage.hot = near.get("id", "")
	bodies = {}
	for id in stage.people:
		if stage.people[id].visible:
			bodies[id] = _rect_of(stage.people[id])
	for id in tags:
		var c: Control = tags[id]
		var on_ := false
		if id == "cat" and stage.cat != null:
			_put(c, _at(stage.cat.position + Vector3(0, 0.62, 0)), 3.0)
			on_ = true
		elif bodies.has(id):
			var r: Rect2 = bodies[id]
			if stage.people[id].away() and not c.has_meta("bang"):       # he turns his back: over his head lies his own screen, so the name stands beside him
				var s := c.get_combined_minimum_size()
				c.size = s
				c.position = Vector2(r.end.x + 3.0, r.position.y + r.size.x * 0.62 - s.y * 0.5).round()
			else:
				_put(c, Vector2(r.get_center().x, r.position.y), 1.0)
			on_ = true
		c.visible = on_ and not (bubble != null and bubble.visible and bubble_id == id)
		if c.visible and c.has_meta("bang"):
			(c.get_meta("bang") as Control).visible = card == null
			(c.get_meta("bang") as Control).pivot_offset = (c.get_meta("bang") as Control).size * 0.5
			(c.get_meta("bang") as Control).scale = Vector2.ONE * (1.0 + 0.07 * sin(stage.tt * 5.0))
	_chip(near)
	var set_ := []                                                    # names of people who stand close: the one behind goes up
	for q in [chip, bubble]:
		if q != null and q.visible:
			set_.append(Rect2(q.position, q.size))
	var ids := tags.keys().filter(func(id): return tags[id].visible)
	ids.sort_custom(func(a, b): return tags[a].position.y > tags[b].position.y)
	for id in ids:
		var c: Control = tags[id]
		for q: Rect2 in set_:
			if q.intersects(Rect2(c.position, c.size).grow(1.0)):
				c.position.y = q.position.y - c.size.y - 3.0
		set_.append(Rect2(c.position, c.size))
		if not _clear_of_hud(c) and not c.has_meta("bang"):
			c.visible = false
	for id in stage.people:                                           # the name of a zone gives way to people
		if bodies.has(id):
			set_.append(bodies[id])
	for z in zone_tags:
		var c: Control = zone_tags[z]
		_put(c, _at(L.tag(z, int(stage.lv[z]))), 0.0)
		if c.position.y > -c.size.y:                                  # not glued to the edge of the picture
			c.position.y = maxf(c.position.y, 12.0)
		var want := 0.0
		if chip != null and chip.visible and Rect2(chip.position, chip.size).grow(6.0).intersects(Rect2(c.position, c.size)):       # it moves over for the key under his feet
			want = chip.position.x + chip.size.x + 10.0 - c.position.x
			if c.position.x + c.size.x * 0.5 < chip.position.x + chip.size.x * 0.5:
				want = chip.position.x - c.size.x - 10.0 - c.position.x
		c.set_meta("dx", lerpf(float(c.get_meta("dx", want)), want, minf(1.0, d * 14.0)))
		c.position.x = roundf(c.position.x + float(c.get_meta("dx")))
		var r := Rect2(c.position, c.size)
		var ok: bool = _clear_of_hud(c) and not set_.any(func(q): return r.intersects(q))
		c.modulate.a = move_toward(c.modulate.a, 1.0 if ok else 0.0, d * 6.0)
		c.visible = c.modulate.a > 0.01
	if bubble != null and bubble.visible:
		bubble_t -= d
		if bubble_t <= 0.0:
			bubble.visible = false
			stage.back_to_work(bubble_id)
		elif stage.people.has(bubble_id):
			_put(bubble, _at(stage.people[bubble_id].top()), 8.0)
		elif bubble_id == "cat" and stage.cat != null:
			_put(bubble, _at(stage.cat.position + Vector3(0, 0.62, 0)), 8.0)

## {"id", "kind": person | cat | zone | pc | tv | fridge | scooter, "at": Vector3, "t": what E does}
func _nearest() -> Dictionary:
	if stage.me == null or card != null:
		return {}
	var here := Vector2(stage.me.position.x, stage.me.position.z)
	var best := {}
	var bs := 1.0
	for x in scene["people"]:
		var id: String = str(x["id"])
		var at: Vector3
		var reach := 0.98
		if id == "cat":
			if stage.cat == null:
				continue
			at = stage.cat.position
		elif stage.people.has(id) and not stage.people[id].walking():
			at = stage.people[id].position
		else:
			continue
		var p := Vector2(at.x, at.z)
		if id == "zhou":
			p.y = -1.42
		if x.get("seat", "").begins_with("bar"):
			reach = 0.85
		var k := here.distance_to(p) / reach
		if _is_event(id):
			k *= 0.72
		if k < bs:
			bs = k
			best = {"id": id, "kind": "cat" if id == "cat" else "person", "x": x}
	for z in L.POINTS:
		var q: Array = L.POINTS[z]
		var k: float = here.distance_to(Vector2(q[0], q[1])) / float(q[3])
		if z == "pc":
			k *= 0.8
		if k < bs * 0.98:
			bs = k
			best = {"id": z, "kind": "zone" if Growth.BASE.has(z) else z}
	return best

func _is_event(id: String) -> bool:
	var ev: Dictionary = scene["event"]
	return not ev.is_empty() and not bool(ev["done"]) and str(ev["who"]) == id

func _word(n: Dictionary) -> String:
	match str(n["kind"]):
		"person":
			if _is_event(str(n["id"])):
				return "看看怎么回事"
			var nm: String = str(n["x"]["name"])
			return "和%s说话" % nm if nm != "" else "搭句话"
		"cat": return "看看怎么回事" if _is_event("cat") else "摸摸%s" % n["x"]["name"]
		"zone": return "%s · %s" % [Growth.BASE[n["id"]]["name"], "建造" if int(scene["levels"][n["id"]]) == 0 else ("升级" if int(scene["levels"][n["id"]]) < Growth.BASE_MAX else "看看")]
		"pc": return "坐下，打开电脑"
		"tv": return "看电视"
		"fridge": return "拿瓶汽水 · 4"
		"scooter": return "外卖车"
	return ""

func _chip(n: Dictionary) -> void:
	if n.is_empty():
		if chip != null:
			chip.visible = false
		if arrow != null:
			arrow.visible = false
		chip_on = ""
		return
	if chip == null:
		chip = PanelContainer.new()
		chip.set_meta("bare", true)
		chip.mouse_filter = Control.MOUSE_FILTER_STOP
		chip.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		var s := AK.pad(AK.sb(Tok.ACC, 9), 8, 4, 12, 5)
		s.shadow_color = Color(0, 0, 0, 0.35)
		s.shadow_size = 5
		chip.add_theme_stylebox_override("panel", s)
		var h := AK.hb(chip, 7)
		key(h, "E", true)
		chip_t = AK.b(h, "", 14, Tok.ON)
		chip.gui_input.connect(func(ev: InputEvent) -> void:
			if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
				act())
		over.add_child(chip)
	var id: String = str(n["id"])
	chip_t.text = _word(n)
	chip.visible = true
	if chip_on != id:
		chip_on = id
		chip.modulate.a = 0.0
		create_tween().tween_property(chip, "modulate:a", 1.0, 0.12)
	_put(chip, _at(stage.me.position), -10.0 - chip.get_combined_minimum_size().y)          # under his feet: no face, no screen behind it
	var mine: Rect2 = bodies.get("me", Rect2(chip.position, Vector2.ZERO))
	var ways := [chip.position, Vector2(mine.position.x - chip.size.x - 8.0, mine.end.y - chip.size.y), Vector2(mine.end.x + 8.0, mine.end.y - chip.size.y), Vector2(mine.get_center().x - chip.size.x * 0.5, mine.position.y - chip.size.y - 6.0)]
	var free := func(at_: Vector2) -> bool:                           # it covers nobody
		var r_ := Rect2(at_, chip.size).grow(3.0)
		for q in bodies:
			if q != "me" and (r_.intersects(bodies[q]) or (tags.has(q) and tags[q].visible and r_.intersects(Rect2(tags[q].position, tags[q].size)))):
				return false
		return r_.position.x > 0.0 and r_.position.y > 0.0 and r_.end.x < size.x and r_.end.y < size.y
	if not free.call(ways[chip_way]):
		for w in ways.size():
			if free.call(ways[w]):
				chip_way = w
				break
	elif chip_way != 0 and free.call(ways[0]):
		chip_way = 0
	chip.position = ways[chip_way].round()
	chip.position = chip.position.clamp(Vector2(8, 8), size - chip.size - Vector2(8, 8))
	if arrow == null:
		arrow = Control.new()
		arrow.mouse_filter = Control.MOUSE_FILTER_IGNORE
		arrow.draw.connect(func() -> void:
			var pts := PackedVector2Array([Vector2(-9, -11), Vector2(9, -11), Vector2(0, 0)])
			arrow.draw_colored_polygon(PackedVector2Array([Vector2(-13, -13.5), Vector2(13, -13.5), Vector2(0, 4.5)]), Tok.a(Color("14131c"), 0.85))
			arrow.draw_colored_polygon(pts, Tok.ACC))
		over.add_child(arrow)
	var at: Vector3
	var lift := 6.0
	if n["kind"] in ["person", "cat"]:
		at = stage.cat.position + Vector3(0, 0.50, 0) if id == "cat" else stage.people[id].top()
		if tags.has(id) and tags[id].visible:
			lift += tags[id].size.y + 4.0
	else:
		at = L.mark(id)
	arrow.visible = true
	arrow.position = (_at(at) - Vector2(0, lift + 3.0 * absf(sin(stage.tt * 3.2)))).round()
	arrow.visible = not Rect2(chip.position, chip.size).grow(4.0).intersects(Rect2(arrow.position - Vector2(12, 14), Vector2(24, 18)))      # right beside him the words are enough

# ============================================================ input
func key_input(ev: InputEvent) -> bool:
	if not on or stage == null or not (ev is InputEventKey) or not ev.pressed or ev.echo or _typing():
		return false
	if stage.mode in ["rise", "sit"]:
		if ev.physical_keycode in [KEY_E, KEY_SPACE, KEY_ENTER, KEY_ESCAPE]:
			skip()
			return true
		return false
	if not hud.visible:
		return false
	if card != null:
		return _card_key(ev.physical_keycode)
	match ev.physical_keycode:
		KEY_E, KEY_SPACE, KEY_ENTER:
			act()
			return true
		KEY_TAB:
			open_phone.emit()
			return true
	return false

func _floor_input(ev: InputEvent) -> void:
	if stage == null or not (ev is InputEventMouseButton) or not ev.pressed:
		return
	if stage.mode != "walk":
		if ev.button_index == MOUSE_BUTTON_LEFT:
			skip()
		return
	match ev.button_index:
		MOUSE_BUTTON_WHEEL_UP: stage.zoom_to = minf(1.0, stage.zoom_to + 0.17)
		MOUSE_BUTTON_WHEEL_DOWN: stage.zoom_to = maxf(0.0, stage.zoom_to - 0.17)
		MOUSE_BUTTON_LEFT:
			if card != null:
				if talk.get("kind", "") == "zone" or (talk.get("ask", []) as Array).is_empty():
					close_card()
				return
			_click(ev.position)

## a click on somebody or something walks there and does it; a click on the floor only walks
func _click(at: Vector2) -> void:
	var best := {}
	var bd := 34.0 / lerpf(1.0, 0.55, stage.zoom)
	for x in scene["people"]:
		var id: String = str(x["id"])
		var p := Vector3.INF
		if id == "cat" and stage.cat != null:
			p = stage.cat.position + Vector3(0, 0.2, 0)
		elif stage.people.has(id):
			p = stage.people[id].head()
		if p != Vector3.INF and _at(p).distance_to(at) < bd:
			bd = _at(p).distance_to(at)
			best = {"id": id, "kind": "cat" if id == "cat" else "person", "x": x}
	for z in L.POINTS:
		var c := _at(L.mark(z))
		if absf(at.x - c.x) < 52.0 and at.y > c.y - 26.0 and at.y < c.y + 4.0 and best.is_empty():
			best = {"id": z, "kind": "zone" if Growth.BASE.has(z) else z}
	var here := Vector2(stage.me.position.x, stage.me.position.z)
	if best.is_empty():
		stage.go_to(stage._push(stage.floor_at(at / size), Stage.R))
	elif best["kind"] == "person":
		stage.go_to(stage.beside(str(best["id"])), best)
	elif best["kind"] == "cat":
		var c := Vector2(stage.cat.position.x, stage.cat.position.z)
		stage.go_to(stage._push(c + (here - c).normalized() * 0.55, Stage.R), best)
	elif best["kind"] == "pc":
		_to_desk()
	else:
		var q: Array = L.POINTS[best["id"]]
		var c := Vector2(q[0], q[1])
		stage.go_to(stage._push(c + (here - c).limit_length(float(q[3]) * 0.55), Stage.R), best)

func _came(x: Dictionary) -> void:
	if x.get("do", "") == "pc":
		sit()
	elif x.has("kind"):
		_do(x)

func act() -> void:
	var n := _nearest()
	if not n.is_empty() and stage.mode == "walk":
		stage.me.path = []
		stage.target = {}
		_do(n)

func _do(n: Dictionary) -> void:
	var id: String = str(n["id"])
	match str(n["kind"]):
		"pc": sit()
		"zone": _zone(id)
		"tv": _tv()
		"fridge": _soda()
		"scooter": say("me", ["后座还留着一股麻辣烫的味道。", "车筐里压着三张好评返现卡，都是大熊舍不得扔的。", "轮胎刚补过，补丁剪成了火苗的形状。"][int(barks.get("scooter", 0)) % 3], "scooter")
		"cat", "person":
			stage.face_me(id)
			if _is_event(id):
				_event()
			elif id == "cat":
				stage.me.once("cf_wave1", 4.0, 1.4)
				say("cat", Cafe.bark(lg.season, n["x"], int(barks.get("cat", 0))), "cat")
			elif n["x"]["role"] in ["mate", "coach"]:
				_mate(n["x"])
			elif n["x"]["role"] == "zhou":
				_zhou(n["x"])
			else:
				say(id, Cafe.bark(lg.season, n["x"], int(barks.get(id, 0))), id)

## a few words over a head
func say(id: String, t: String, count := "") -> void:
	if count != "":
		barks[count] = int(barks.get(count, 0)) + 1
	if bubble != null:
		bubble.queue_free()
	bubble = PanelContainer.new()
	bubble.set_meta("bare", true)
	bubble.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var s := AK.pad(AK.sb(AK.WHITE, 12), 12, 7, 12, 8)
	s.shadow_color = Color(0, 0, 0, 0.35)
	s.shadow_size = 5
	bubble.add_theme_stylebox_override("panel", s)
	var l := AK.t(bubble, t, 14, Color("1d1b28"), AK.C)
	var f: Font = l.get_theme_font("font")
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = minf(ceilf(f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x) + 4.0, 236.0)
	over.add_child(bubble)
	bubble_id = id
	bubble_t = 2.0 + t.length() * 0.09
	if stage.people.has(id) and id != "me" and not str(stage.people[id].base) in ["cf_sleep", "cf_nap"]:
		stage.people[id].face = 4.0
		stage.people[id].face_t = 1.2

func _soda() -> void:
	Finance.book(lg.season, -4, "汽水")
	stage.me.play("cf_drink")
	stage._prop(stage.me, "cf_drink")
	stage.me.yaw = deg_to_rad(120.0)
	say("me", ["冰的。瓶子上全是水珠。", "周叔头也没抬，在账本上画了一道。", "橘子味的卖完了。永远是橘子味先卖完。"][int(barks.get("soda", 0)) % 3], "soda")
	lg._autosave()
	_corner()
	get_tree().create_timer(3.4).timeout.connect(func() -> void:
		if is_instance_valid(stage) and stage.me != null:
			stage._prop(stage.me, "")
			if stage.me.base == "cf_drink":
				stage.me.play("cf_stand"))

# ============================================================ the card: somebody talks, a building, the television
## talk = {"kind", "id" face, "name", "sub", "lines": [{"who","name","t"}], "i", "ask": [{"t", "n", "cb", "off"}], "end": Callable}
func _open(t: Dictionary) -> void:
	talk = t
	if t.get("kind", "") != "zone":                                  # the camera comes to the two of them
		var m: Vector3 = stage.me.position
		var id: String = str(t.get("pid", ""))
		if id == "cat" and stage.cat != null:
			m = (m + stage.cat.position) * 0.5
		elif stage.people.has(id):
			m = (m + stage.people[id].position) * 0.5
		if id != "" and id != "cat":
			stage.meet(id)
			if stage.chat_at != Vector2.INF:
				m = (Vector3(stage.chat_at.x, 0.0, stage.chat_at.y) + stage.people[id].position) * 0.5
		stage.show_place(Vector3(m.x, 0.5, m.z), 0.92, 0.34)
	stage.steer = Vector2.ZERO
	_draw_card()
	card.modulate.a = 0.0
	card.offset_bottom += 14.0
	card.offset_top += 14.0
	var tw := create_tween().set_parallel()
	tw.tween_property(card, "modulate:a", 1.0, 0.14)
	tw.tween_property(card, "offset_bottom", card.offset_bottom - 14.0, 0.18).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tw.tween_property(card, "offset_top", card.offset_top - 14.0, 0.18).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)

func close_card() -> void:
	if card == null:
		return
	card.queue_free()
	card = null
	if acts != null and is_instance_valid(acts):
		acts.visible = true
	row.visible = true
	var id: String = str(talk.get("pid", ""))
	talk = {}
	if stage != null:
		stage.focus_t = 0.0
		stage.chat = ""
		if id != "":
			stage.back_to_work(id)

func _shell(w: float, side := "") -> VBoxContainer:
	if card != null:
		card.queue_free()
	card = PanelContainer.new()
	card.set_meta("bare", true)
	card.mouse_filter = Control.MOUSE_FILTER_STOP
	var bg := _panel(16, 20, 16)
	bg.bg_color.a = 1.0
	card.add_theme_stylebox_override("panel", bg)
	card.anchor_left = 0.5
	card.anchor_right = 0.5
	card.anchor_top = 1.0
	card.anchor_bottom = 1.0
	card.grow_horizontal = Control.GROW_DIRECTION_BOTH
	card.grow_vertical = Control.GROW_DIRECTION_BEGIN
	card.offset_left = -w * 0.5
	card.offset_right = w * 0.5
	card.offset_bottom = -18
	card.offset_top = -18
	if side != "":                                                    # beside what it is about, under the card in that corner
		var x := 1.0 if side == "r" else 0.0
		card.anchor_left = x
		card.anchor_right = x
		card.anchor_top = 0.0
		card.anchor_bottom = 0.0
		card.grow_horizontal = Control.GROW_DIRECTION_BEGIN if side == "r" else Control.GROW_DIRECTION_END
		card.grow_vertical = Control.GROW_DIRECTION_END
		card.offset_left = -12 - w if side == "r" else 12.0
		card.offset_right = -12 if side == "r" else 12.0 + w
		if acts != null:
			acts.visible = false
		row.visible = false
		var over_: PanelContainer = top_r if side == "r" else top_l
		card.offset_top = over_.offset_top + over_.get_combined_minimum_size().y + 8.0
		card.offset_bottom = card.offset_top
	hud.add_child(card)
	return AK.vb(card, 12)

func _face(parent: Node, id: String, px: int) -> void:
	var w: Dictionary = lg.season["world"]
	var p: Dictionary = World.person(w, id)
	if id == "cat":
		var c := AK.pane(parent, AK.sb(AK.a(Tok.WARN, 0.20), 12), px, 0)
		AK.box_of(c).custom_minimum_size = Vector2(px, px)
		AK.box_of(c).size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		AK.pic(c, "res://art/cafe/face_cat.png", px, px, 12)
		return
	if p.is_empty() or FACE.has(id):
		p = {"id": FACE.get(id, "gen_m0"), "role": ""}
	AK.face(parent, p, px).size_flags_vertical = Control.SIZE_SHRINK_BEGIN

func _draw_card() -> void:
	if talk.get("kind", "") == "zone":
		_draw_zone()
		return
	if acts != null:
		acts.visible = false
	row.visible = false
	var v := _shell(700)
	var i: int = int(talk.get("i", 0))
	var lines: Array = talk["lines"]
	var ln: Dictionary = lines[mini(i, lines.size() - 1)]
	var last := i >= lines.size() - 1
	var h := AK.hb(v, 16)
	var who: String = str(ln["who"])
	if who != "":
		_face(h, who, 72)
	var v1 := AK.vb(h, 5)
	AK.grow(v1)
	v1.custom_minimum_size.y = 72 if who != "" else 40
	if who != "":
		var h1 := AK.hb(v1, 8)
		AK.b(h1, str(ln["name"]), 16)
		if str(talk.get("sub", "")) != "" and who == str(talk.get("id", "")):
			AK.t(h1, str(talk["sub"]), 12, Tok.T3)
	var p := AK.para(v1, str(ln["t"]), 16, Tok.T1 if who != "" else Tok.T2)
	p.add_theme_constant_override("line_spacing", 6)
	if who == "":
		v1.alignment = BoxContainer.ALIGNMENT_CENTER
	var ask: Array = talk.get("ask", [])
	if last and not ask.is_empty():
		var o := AK.vb(v, 6)
		for k in ask.size():
			_option(o, k, ask[k])
	else:
		var f := AK.hb(v, 8)
		AK.push(f)
		if lines.size() > 1:
			AK.t(f, "%d / %d" % [mini(i, lines.size() - 1) + 1, lines.size()], 12, Tok.T3)
		var b := AK.btn(f, "继续" if not last or talk.has("then") else "好", _next, "go", 96, 34)
		key(f, "E")
		f.move_child(f.get_child(f.get_child_count() - 1), b.get_index())

func _option(parent: Node, k: int, a: Dictionary) -> void:
	var off: String = str(a.get("off", ""))
	var b := AK.btn(parent, "", func() -> void: _pick(k), "", 0, 42)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.disabled = off != ""
	var h := HBoxContainer.new()
	h.set_anchors_preset(Control.PRESET_FULL_RECT)
	h.offset_left = 12
	h.offset_right = -14
	h.add_theme_constant_override("separation", 12)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(h)
	key(h, str(k + 1), false, off == "")
	AK.t(h, str(a["t"]), 14, Tok.T1 if off == "" else Tok.T3, AK.L, 0.0, true)
	if off != "" or not str(a.get("n", "")).contains(" "):
		AK.t(h, off if off != "" else str(a.get("n", "")), 12, Tok.T3)
		return
	for q in str(a["n"]).split(" · "):
		var good := _good(q)
		var c: Color = Tok.T2 if good == 0 else AK.ink(Tok.WIN) if good > 0 else AK.ink(Tok.LOSE)
		var p := AK.pane(h, AK.pad(AK.sb(AK.a(c, 0.13), 6), 7, 1, 7, 2), 0.0, 0)
		AK.box_of(p).size_flags_horizontal = Control.SIZE_SHRINK_END
		AK.box_of(p).size_flags_vertical = Control.SIZE_SHRINK_CENTER
		AK.t(p, q, 12, c)

## is this a good thing (1), a cost (-1), or neither
static func _good(q: String) -> int:
	if q.begins_with("花 "):
		return -1
	if q.contains("机会"):
		return 0
	var plus := q.contains("+")
	if not plus and not q.contains("-"):
		return 0
	return (-1 if plus else 1) if q.contains("疲劳") else (1 if plus else -1)

func _next() -> void:
	var lines: Array = talk["lines"]
	if int(talk.get("i", 0)) < lines.size() - 1:
		talk["i"] = int(talk.get("i", 0)) + 1
		_draw_card()
	elif talk.has("then"):
		(talk["then"] as Callable).call()
	else:
		close_card()

func _pick(k: int) -> void:
	var a: Dictionary = talk["ask"][k]
	if str(a.get("off", "")) == "":
		(a["cb"] as Callable).call()

func _card_key(k: int) -> bool:
	if k == KEY_ESCAPE:
		close_card()
		return true
	if talk.get("kind", "") == "zone":
		if k in [KEY_E, KEY_SPACE, KEY_ENTER]:
			_build(str(talk["z"]))
			return true
		return k in [KEY_W, KEY_A, KEY_S, KEY_D] and _walk_off()
	var ask: Array = talk.get("ask", [])
	var last: bool = int(talk.get("i", 0)) >= (talk["lines"] as Array).size() - 1
	if last and not ask.is_empty():
		var i: int = k - KEY_1
		if i >= 0 and i < ask.size():
			_pick(i)
			return true
		return false
	if k in [KEY_E, KEY_SPACE, KEY_ENTER]:
		_next()
		return true
	return false

func _walk_off() -> bool:
	close_card()
	return true

# ------------------------------------------------------------ people
func _mate(x: Dictionary) -> void:
	var s: Dictionary = lg.season
	var id: String = str(x["id"])
	var asleep: bool = str(x["anim"]) in ["cf_sleep", "cf_nap"]
	var line := Cafe.bark(s, x, int(barks.get(id, 0)))
	barks[id] = int(barks.get(id, 0)) + 1
	if asleep:
		say(id, line)
		return
	var why: String = Desk.talk_block(s, id)
	var ask := []
	for o in Desk.openers(s, id):
		ask.append({"t": str(o["text"]), "n": str(o["effect"]) if why == "" else "", "off": "" if why == "" else "—", "cb": _said.bind(x, o)})
	if why != "":
		ask = []
	ask.append({"t": "「没事，你忙。」", "n": "", "cb": close_card})
	var sub := _mood(x) if why == "" else why
	_open({"kind": "talk", "pid": id, "id": id, "sub": sub, "lines": [{"who": id, "name": x["name"], "t": line}], "ask": ask})
	if stage.people.has(id) and stage.people[id].seat_h <= 0.0:
		stage.people[id].play("cf_listen")

func _mood(x: Dictionary) -> String:
	if x["role"] == "coach":
		return "主教练"
	var p: Dictionary = lg.season["world"]["players"][str(x["id"])]
	var f: float = float(p.get("fatigue", 0.0))
	return "%s · %s · 疲劳 %d" % [{"tank": "坦克", "carry": "输出", "support": "辅助"}.get(str(p["role"]), ""), ["不太开心", "还行", "心情不错"][0 if float(p.get("sat", 70.0)) < 40.0 else (1 if float(p.get("sat", 70.0)) < 65.0 else 2)], int(f)]

func _said(x: Dictionary, o: Dictionary) -> void:
	var id: String = str(x["id"])
	var ans := Desk.talk(lg.season, id, str(o["topic"]), str(o["text"]), true)
	lg._autosave()
	if stage.people.has(id):
		var p = stage.people[id]
		if p.seat_h <= 0.0:
			p.play("cf_talk")
		p.face = 4.0
		p.face_t = 1.6
	talk["ask"] = []
	talk["i"] = 0
	talk["sub"] = str(o["effect"])
	talk["lines"] = [{"who": id, "name": x["name"], "t": ans}]
	_draw_card()

func _zhou(x: Dictionary) -> void:
	var line := Cafe.bark(lg.season, x, int(barks.get("zhou", 0)))
	barks["zhou"] = int(barks.get("zhou", 0)) + 1
	_open({"kind": "talk", "pid": "zhou", "id": "zhou", "sub": "老板", "lines": [{"who": "zhou", "name": "周叔", "t": line}], "ask": [
		{"t": "「周叔，店里还能怎么弄？」", "n": "四个区域的改造", "cb": _plan}, {"t": "「今天有什么新鲜事？」", "n": "", "cb": _gossip}, {"t": "「没事，路过。」", "n": "", "cb": close_card}]})

func _plan() -> void:
	var w: Dictionary = lg.season["world"]
	var money: int = Finance.money(w)
	var ask := []
	for z in Growth.BASE_ORDER:
		var cost: int = Growth.next_cost(w, z)
		var lvl: int = Growth.level(w, z)
		ask.append({"t": "%s　%s" % [Growth.BASE[z]["name"], "%d 级 → %d 级" % [lvl, lvl + 1] if cost >= 0 else "已经满级"], "n": "%s%s" % [AK.money(cost), "" if money >= cost else " · 还差 %s" % AK.money(cost - money)] if cost >= 0 else "", "off": "" if cost >= 0 else "满级", "cb": _zone.bind(z)})
	talk["ask"] = ask
	talk["lines"] = [{"who": "zhou", "name": "周叔", "t": "钱你们出，活儿我盯着。先弄哪儿？"}]
	talk["i"] = 0
	_draw_card()

func _gossip() -> void:
	var l := _news(1)
	talk["ask"] = []
	talk["i"] = 0
	talk["lines"] = [{"who": "zhou", "name": "周叔", "t": "电视上一直在放：%s。" % l[0] if not l.is_empty() else "没有。没有新鲜事就是好事。"}]
	_draw_card()

func _news(n: int) -> Array:
	return Desk.hot(lg.season, 6).slice(0, n).map(func(x): return (str(x["tag"]) + "，" if str(x["tag"]) != "" else "") + str(x["title"]))

func _tv() -> void:
	var l := _news(3)
	if l.is_empty():
		say("me", "在放广告。", "tv")
		return
	_open({"kind": "talk", "id": "", "lines": l.map(func(t): return {"who": "", "name": "", "t": "电视：" + str(t) + "。"}), "ask": []})

func _event() -> void:
	var ev: Dictionary = scene["event"]
	stage.face_me(str(ev["who"]))
	var ask := []
	for a in ev["ask"]:
		ask.append({"t": a["t"], "n": a["n"], "cb": _choose.bind(int(a["i"]))})
	ask.append({"t": "先不管", "n": "今天之内都可以回来", "cb": close_card})
	_open({"kind": "event", "pid": str(ev["who"]), "id": str(ev["who"]), "lines": ev["say"], "ask": ask})
	if stage.people.has(str(ev["who"])) and stage.people[str(ev["who"])].seat_h <= 0.0 and str(ev["who"]) != "zhou":
		stage.people[str(ev["who"])].play("cf_talk")

func _choose(i: int) -> void:
	var note := ""
	for a in scene["event"]["ask"]:
		if int(a["i"]) == i:
			note = str(a["n"])
	var re := Cafe.choose(lg.season, i)
	lg._autosave()
	talk["ask"] = []
	talk["i"] = 0
	talk["lines"] = re
	talk["then"] = func() -> void:
		close_card()
		if note != "没有变化":
			toast(note)
		refresh()
	_draw_card()

## what it brought, one line that rises and goes
func toast(t: String) -> void:
	var p := AK.pane(hud, _panel(18, 16, 7), 0.0, 0)
	AK.b(p, t, 14, Tok.T1, AK.C)
	var b := AK.box_of(p)
	b.anchor_left = 0.5
	b.anchor_right = 0.5
	b.anchor_top = 1.0
	b.anchor_bottom = 1.0
	b.grow_horizontal = Control.GROW_DIRECTION_BOTH
	b.grow_vertical = Control.GROW_DIRECTION_BEGIN
	b.offset_bottom = -70
	b.modulate.a = 0.0
	var tw := create_tween()
	tw.tween_property(b, "modulate:a", 1.0, 0.15)
	tw.parallel().tween_property(b, "offset_bottom", -92.0, 0.3).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tw.tween_interval(1.9)
	tw.tween_property(b, "modulate:a", 0.0, 0.3)
	tw.tween_callback(b.queue_free)

# ------------------------------------------------------------ buildings
## what stands there from the next level on
const NEW := {"gym": ["四个正规机位、地垫", "队标地毯、大屏、队旗", "比赛台、曲面屏、灯柱"], "lounge": ["新沙发、茶几、落地灯", "咖啡机、懒人沙发、窗边灯串", "鱼缸、按摩椅、街机"],
	"data": ["长桌、白板、书架", "数据墙、机柜、玻璃隔断", "六联屏、战术沙盘"], "studio": ["布帘、环形灯、直播桌", "隔音墙、柔光箱", "霓虹火焰、摄像机"]}
static func gives(z: String, lvl: int) -> String:
	if lvl == 0:
		return "没有加成"
	match z:
		"gym": return "训练成长 +%d%%" % (7 * lvl)
		"lounge": return "每天多恢复 %.1f 疲劳 · 满意度目标 +%d" % [1.5 * lvl, 3 * lvl]
		"data": return "比赛中全员意识、决断 +%.2f" % (0.35 * lvl)
		"studio": return "每周收入 +%d" % (450 * lvl)
	return ""

func _zone(z: String) -> void:
	var fresh: bool = card == null or talk.get("kind", "") != "zone"
	talk = {"kind": "zone", "z": z}
	stage.show_place({"gym": Vector3(2.0, 0, 0.1), "lounge": Vector3(4.85, 0, 1.6), "data": Vector3(-4.85, 0, 1.9), "studio": Vector3(-4.85, 0, -2.4)}[z], 0.45 if z == "gym" else 0.66, 0.0)      # the wall of the house ends where the card begins
	if fresh:
		_open(talk)
	else:
		_draw_card()

func _draw_zone() -> void:
	var z: String = str(talk["z"])
	var w: Dictionary = lg.season["world"]
	var lvl: int = Growth.level(w, z)
	var cost: int = Growth.next_cost(w, z)
	var money: int = Finance.money(w)
	var v := _shell(360, "l" if z in ["data", "studio"] else "r")
	var pc := AK.pic(v, "res://art/cafe/zone_%s%d.png" % [z, mini(lvl + 1, 3)], 320, 193, 10)
	pc.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var cap := AK.pane(pc, AK.pad(AK.sb(Tok.a(Tok.BG1, 0.88), 7), 8, 2, 8, 3), 0.0, 5, true)
	AK.box_of(cap).position = Vector2(8, 8)
	AK.t(cap, "%d 级的样子" % mini(lvl + 1, 3) if cost >= 0 else "现在的样子", 12, Tok.T2)
	var h1 := AK.hb(v, 8)
	AK.b(h1, str(Growth.BASE[z]["name"]), 20)
	AK.t(h1, "%d 级" % lvl if lvl > 0 else "还没建", 12, Tok.T3)
	AK.push(h1)
	pips(h1, lvl, 5.0)
	var v1 := AK.vb(v, 7)
	if cost >= 0:
		AK.kv(v1, "新增", NEW[z][lvl], Tok.T1, 56)
	for q in 2 if cost >= 0 else 1:
		var part: PackedStringArray = gives(z, lvl + q).split(" · ")
		for k in part.size():
			AK.kv(v1, ("现在" if q == 0 else "%d 级" % (lvl + 1)) if k == 0 else "", part[k], Tok.T2 if q == 0 else Tok.WIN, 56)
	if cost >= 0:
		AK.kv(v1, "维护费", "每周 %d → %d" % [lvl * Growth.BASE_UPKEEP, (lvl + 1) * Growth.BASE_UPKEEP], Tok.T2, 56)
	AK.hair(v)
	if cost >= 0 and money < cost:
		AK.t(v, "资金 %s，还差 %s" % [AK.money(money), AK.money(cost - money)], 12, AK.ink(Tok.LOSE))
	var f := AK.hb(v, 8)
	if cost < 0:
		AK.t(f, "已经是最高级", 14, Tok.T3)
	AK.push(f)
	key(f, "Esc")
	var no := AK.btn(f, "关闭", close_card, "", 76, 36)
	for k in ["normal", "hover", "pressed"]:
		_edge(no.get_theme_stylebox(k))
	if cost >= 0:
		var b := AK.btn(f, "%s · %s" % ["建造" if lvl == 0 else "升级", AK.money(cost)], _build.bind(z), "go", 160, 36)
		b.disabled = money < cost
		b.add_theme_color_override("font_disabled_color", Tok.T2)                  # what it costs is the thing to read when it is out of reach

func _build(z: String) -> void:
	var w: Dictionary = lg.season["world"]
	if Growth.next_cost(w, z) < 0 or Finance.money(w) < Growth.next_cost(w, z):
		return
	var r: Dictionary = Growth.upgrade(lg.season, z)
	if not bool(r["ok"]):
		return
	lg._autosave()
	close_card()
	stage.built(z, Growth.level(w, z))
	lg.mnu.vw.sfx("rune", 0.8, -4.0)
	toast("%s %d 级 · %s" % [Growth.BASE[z]["name"], Growth.level(w, z), gives(z, Growth.level(w, z))])
	get_tree().create_timer(0.9).timeout.connect(func() -> void:
		if on:
			lg.refresh())
