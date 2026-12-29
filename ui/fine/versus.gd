extends "res://ui/fine/duel.gd"
## 对阵, new look: both teams run in and stop at the tear in the wall, then the word lands. Under every hero who plays him and how well.
const SPOT := [Vector3(-1.40, 0, 0.75), Vector3(-2.55, 0, 0.10), Vector3(-3.72, 0, -0.35)]     # the left side; the right one is its mirror
const TAG_W := 164.0
const TAG_X := [412.0, 250.0, 88.0]     # the middle of the tags on the left

var figs: Array = []

func show(s: Dictionary, d: Dictionary) -> void:
	var k := "%s_%d" % [str(s["id"]), (s["maps"] as Array).size()]
	if alive() and key == k:
		root.visible = true
		stage.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		return
	close()
	key = k
	_base()
	var roles := [Series.roles_of(s, bc.lg.season["world"], 0), Series.roles_of(s, bc.lg.season["world"], 1)]
	stage.wall_m.set_shader_parameter("open", 0.0)
	stage.spot_to = Vector2(0, 0.4)
	stage.speed = 2.6
	stage.go(Vector3(0, 1.38, 10.3), Vector3(0, 0.62, 0), true)
	if M.ok():
		stage.p0 = Vector3(0, 0.8, 6.6)
		stage.t0 = Vector3(0, 1.0, 0)
	_head(s)
	# the map
	var mid: String = Series.next_map(s)
	var top := Control.new()
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(top)
	P.text(top, "%s  ·  第 %d 图" % [bc.lg._series_label(s), (s["maps"] as Array).size() + 1], 14, P.SOFT, Vector2(W * 0.5 - 200, 8), 400, HORIZONTAL_ALIGNMENT_CENTER)
	P.text(top, bc.lg._map_name(mid), 32, P.PALE, Vector2(W * 0.5 - 200, 22), 400, HORIZONTAL_ALIGNMENT_CENTER, true)
	M.slide(top, 0, Vector2(0, -40), 0.2)
	figs = []
	for side in 2:
		var f: float = 1.0 if side == 0 else -1.0
		# the captain stands in front, then the tank: who opens the fight is closest to the tear
		var order: Array = ["tank", "carry", "support"]
		for i in 3:
			var role: String = order[i]
			var hid := str(d["picks"][side].get(role, ""))
			if hid == "":
				continue
			var at: Vector3 = SPOT[i] * Vector3(f, 1, 1)
			var fig = stage.figure(hid, at, 0.62 * f, hid + "_run" if M.ok() else hid + "_pose", role, tint_of(hid))
			fig.n.rotation.y = 1.45 * f
			for m in fig.body:
				(m as MeshInstance3D).set_instance_shader_parameter("side", Color(bc.scol(side), 0.55))
			figs.append({"f": fig, "hid": hid, "side": side, "at": at, "i": i})
			if M.ok():
				fig.n.position = at + Vector3(-5.2 * f - 0.9 * f * i, 0, 0.4)
				fig.at = fig.n.position
				_arrive(fig, hid, at, 0.16 + 0.10 * i)
			_tag(side, role, hid, roles[side][role], i)
		# what was taken out
		var banned: Array = d["bans"][side]
		for j in banned.size():
			var b := card(Rect2(24.0 + 50.0 * j if side == 0 else W - 24.0 - 48.0 - 50.0 * j, 76, 48, 42), 9.0, Tok.LOSE)
			b.image(Art.head(str(banned[j])), Rect2(0.02, 0.02, 0.96, 0.94)).put("off", 1.0)
			M.pop(b, j, 1.0)
	_word()
	_buttons(s, d)
	if M.ok():
		snd("ui_slam", 1.0, -1.0, 0.22)
		snd("ui_ready", 0.8, -9.0, 1.05)

## he runs in, stops, and shows himself
func _arrive(fig, hid: String, at: Vector3, after: float) -> void:
	var id := root.get_instance_id()
	var tr := root.get_tree()
	tr.create_timer(after).timeout.connect(func() -> void:
		if is_instance_id_valid(id) and is_instance_valid(fig.n):
			fig.at = at)
	tr.create_timer(after + 0.46).timeout.connect(func() -> void:
		if is_instance_id_valid(id) and is_instance_valid(fig.n) and fig.ap != null:
			fig.idle = hid + "_pose"
			fig.ap.play(fig.idle, 0.16))

func _word() -> void:
	var b := Control.new()
	b.position = Vector2(W * 0.5, 262)
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(b)
	var disc := P.Paint.new(func(c: Control) -> void:
		var u: float = clampf((c.t - 0.46) / 0.16, 0.0, 1.0) if M.ok() else 1.0
		if u <= 0.0:
			return
		var w: float = 236.0 * (1.0 + 0.5 * (1.0 - u))
		Hud.slab(c, Rect2(-w * 0.5, -44, w, 88), Color(P.s("plate"), 0.92 * u), 0.42)
		Hud.stripes(c, Rect2(-w * 0.5 + 10, -56, w - 4, 8), P.FLAME, c.t * 34.0, 20.0, 0.9)
		Hud.stripes(c, Rect2(-w * 0.5 - 6, 48, w - 4, 8), P.FLAME, -c.t * 34.0, 20.0, 0.9), true)
	b.add_child(disc)
	var l := P.text(b, "VS", 96, P.FLAME, Vector2(-120, -74), 240, HORIZONTAL_ALIGNMENT_CENTER, true)
	l.size = Vector2(240, 140)
	if not M.ok():
		stage.wall_m.set_shader_parameter("open", 1.0)
		return
	l.pivot_offset = Vector2(120, 74)
	l.scale = Vector2.ONE * 4.0
	l.modulate.a = 0.0
	var tw := l.create_tween()
	tw.tween_property(l, "modulate:a", 1.0, 0.06).set_delay(0.40)
	tw.parallel().tween_property(l, "scale", Vector2.ONE, 0.17).set_delay(0.40).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_IN)
	tw.tween_callback(func() -> void:
		thump(1.0, Vector2(W * 0.5 - 60, 262), P.FLAME)
		thump(1.0, Vector2(W * 0.5 + 60, 262), Color.WHITE)
		stage.wall_m.set_shader_parameter("open", 1.0))

## the plate under a hero: name, who plays him, how well
func _tag(side: int, role: String, hid: String, p: Dictionary, i: int) -> void:
	var col: Color = bc.scol(side)
	var me: bool = side == bc.lg.human_side and str(p.get("id", "")) == Cast.PROTAGONIST
	var c := card(Rect2(0, 0, TAG_W, 84), 18.0, tint_of(hid))
	c.put("pic_on", 0.0).put("side", col).put("own", 1.0).put("sel", 1.0 if me else 0.0)
	P.role(c, Vector2(24, 12), 8, role)
	P.text(c, bc._hname(hid), 24, P.PALE, Vector2(46, 2), 112, HORIZONTAL_ALIGNMENT_LEFT, true)
	P.text(c, str(p["name"]) + ("  你" if me else ""), 15, P.FLAME if me else P.PALE, Vector2(18, 35), 130)
	var n := mastery(p, hid)
	var sig: bool = (p.get("sig", {}) as Dictionary).has(hid)
	P.text(c, str(Profiles.stage(p, hid)[1]) + ("  ★招牌" if sig else ""), 13, P.FLAME if sig or n == 3 else P.SOFT, Vector2(14, 57), 130)
	c.home = Vector2((TAG_X[i] if side == 0 else W - TAG_X[i]) - TAG_W * 0.5, 540)
	c.position = c.home
	if M.ok():
		c.modulate.a = 0.0
		c.create_tween().tween_property(c, "modulate:a", 1.0, 0.18).set_delay(0.62 + 0.08 * i)
		c.lift = -46.0
		c.lift_to = -46.0
		var id := c.get_instance_id()
		root.get_tree().create_timer(0.62 + 0.08 * i).timeout.connect(func() -> void:
			if is_instance_id_valid(id):
				c.lift_to = 0.0
				c.kick = 0.35)

func _buttons(s: Dictionary, d: Dictionary) -> void:
	var lg = bc.lg
	var hs: int = lg.human_side
	var foot := Control.new()
	foot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(foot)
	var cap := ""
	if hs >= 0:
		for r in s["lineup"][hs]:
			if str(s["lineup"][hs][r]) == Cast.PROTAGONIST:
				cap = str(r)
	var y := 652.0
	if cap != "":
		var g := P.cta(foot, "亲自上场 · %s" % bc._hname(str(d["picks"][hs][cap])), Rect2(W * 0.5 - 150, y, 300, 52), lg._play_map.bind(true))
		M.pop(g, 0, 0.95)
		P.pill(foot, "观战（AI 代打）", Rect2(W * 0.5 + 174, y + 8, 150, 36), lg._play_map.bind(false))
	else:
		var g := P.cta(foot, "观战本图" if hs < 0 else "观战（队长在替补席）", Rect2(W * 0.5 - 150, y, 300, 52), lg._play_map.bind(false))
		M.pop(g, 0, 0.95)
	P.pill(foot, "跳过，直接出结果", Rect2(W * 0.5 + 336, y + 8, 160, 36), lg._quick_map)
	if hs < 0:
		P.pill(foot, "返回赛程", Rect2(W * 0.5 - 300, y + 8, 120, 36), lg._back_to_hub)
