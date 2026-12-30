extends RefCounted
## 单图结算, new look (样片): the winners stand in the light, the word comes in with a brush, then the numbers count up.
## Shown by ui/broadcast.gd in place of the old table page; the same data, the same button.
const Table := preload("res://ui/fine/stats_table.gd")
const Hud := preload("res://ui/fine/hud_skin.gd")
const S3 := preload("res://ui/fine/stage3.gd")
const P := preload("res://ui/fine/parts.gd")
const M := preload("res://ui/fine/motion.gd")
const Series = preload("res://game/league/series.gd")
const Stories = preload("res://game/league/stories.gd")
const HeroesDB = preload("res://heroes_db.gd")
const W := 1280.0
const H := 720.0

var bc                         # ui/broadcast.gd
var stage: S3
var root: Control
var paper: GPUParticles3D
var look := {}                 # the colours of this page (ui/kit/skins.gd: win / lose)
var last := []

## the colour scheme was changed while the page is open
func again() -> void:
	if root != null and is_instance_valid(root) and not last.is_empty():
		root.queue_free()
		show(last[0], last[1])

static func face(hid: String) -> String:
	return Art.hero_path(hid)

func close() -> void:
	if stage != null and is_instance_valid(stage):
		stage.queue_free()
	stage = null
	root = null

func step(d: float) -> void:
	if stage == null or root == null or not is_instance_valid(root) or not root.is_visible_in_tree():
		return
	stage.step(d)

func show(s: Dictionary, idx: int) -> void:
	close()
	last = [s, idx]
	var m: Dictionary = s["maps"][idx]
	var lg = bc.lg
	var ws: int = int(m["winner"])
	var hs: int = lg.human_side
	var mine: int = hs if hs >= 0 else ws          # the three on the stage: one's own team; the winners when one only watches
	var won: bool = mine == ws
	root = Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bc.content.add_child(root)
	root.tree_exiting.connect(func() -> void:
		if stage != null and is_instance_valid(stage):
			stage.render_target_update_mode = SubViewport.UPDATE_DISABLED)
	look = P.skin()["win" if won else "lose"]
	_scene(m, mine, won)
	var pic := TextureRect.new()
	pic.texture = stage.get_texture()
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode = TextureRect.STRETCH_SCALE
	pic.set_anchors_preset(Control.PRESET_FULL_RECT)
	pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(pic)
	var sm := ShaderMaterial.new()
	var sh := Shader.new()
	sh.code = "shader_type canvas_item; uniform vec3 n : source_color = vec3(0.0); uniform float k = 0.74; uniform float k2 = 0.80; void fragment() { vec3 c = texture(TEXTURE, UV).rgb; c = mix(c, n, k * smoothstep(0.62, 1.0, UV.y + 0.12 * (0.4 - UV.x))); c = mix(c, n, k2 * smoothstep(0.36, 0.0, UV.x) * smoothstep(0.80, 0.10, UV.y)); COLOR = vec4(c, 1.0); }"
	sm.shader = sh
	sm.set_shader_parameter("n", look["vig"])
	sm.set_shader_parameter("k", look["vig_k"])
	sm.set_shader_parameter("k2", 0.0 if bool(look["light"]) else 0.28 if (look["mid"] as Color).get_luminance() > 0.12 else 0.80)
	pic.material = sm
	var hot: Color = look["band"]
	_title(s, idx, m, mine, won, hot)
	_mvp(s, m, hot)
	_table(s, m, mine)
	var go := P.cta(root, "继续", Rect2(W - 236, H - 84, 196, 56), bc._ack_map, look["cta"], look["cta_on"])
	M.pop(go, 0, 1.45)
	var more := P.cta(root, "详细数据", Rect2(W - 440, H - 84, 188, 56), _details.bind(s, m, mine), look["cta_on"], look["cta"])
	M.pop(more, 1, 1.45)
	_sound(0.40, "ui_stamp", 1.0 if won else 0.8, -3.0)
	_sound(0.86, "ui_ready", 0.8, -10.0)
	if M.ok():
		_impact(won)
	if won:
		_sound(0.52, "levelup", 1.0, -6.0)

## every number of the map on one page, over the stage; a second click puts it away
var detail: Control
func _details(s: Dictionary, m: Dictionary, mine: int) -> void:
	if detail != null and is_instance_valid(detail):
		detail.queue_free()
		detail = null
		return
	detail = Control.new()
	detail.set_anchors_preset(Control.PRESET_FULL_RECT)
	detail.mouse_filter = Control.MOUSE_FILTER_STOP
	detail.offset_bottom = -96
	root.add_child(detail)
	var h: float = Table.height(m["players"].size())
	var y: float = (H - 96.0 - h) * 0.5 - 14.0
	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.02, 0.03, 0.55)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	detail.add_child(dim)
	var pane: Color = P.s("glass")
	pane.a = 0.97
	P.glass(detail, Rect2(40, y - 18, W - 80, h + 40), pane)
	Table.build(detail, Vector2((W - Table.W) * 0.5, y), rows_of(s, m["players"], mine, str(m.get("mvp", "")), bc.lg.season),
		[bc.lg._tname(Series.tid(s, mine)), bc.lg._tname(Series.tid(s, 1 - mine))], [Tok.CYAN, Tok.LOSE], bc.lg.gm.TEX)
	M.slide(detail, 0, Vector2(0, 30), 0.0)

## the lines of the table from the record of a map or the totals of a series; mine = the side that comes first
static func rows_of(_s: Dictionary, players: Dictionary, mine: int, mvp: String, season: Dictionary) -> Array:
	var out := []
	for pid in players:
		var r: Dictionary = (players[pid] as Dictionary).duplicate()
		var hid: String = str(r.get("hero", ""))
		if hid == "" and r.has("heroes"):              # a series: the hero he played most
			var most := 0
			for h in r["heroes"]:
				if int(r["heroes"][h]) > most:
					most = int(r["heroes"][h])
					hid = str(h)
			if (r["heroes"] as Dictionary).size() > 1:
				r["mixed"] = true
		r["hid"] = hid
		r["name"] = Stories.player_name(season, str(pid))
		r["mvp"] = str(pid) == mvp
		r["side"] = 0 if int(r.get("side", 0)) == mine else 1
		out.append(r)
	var order := {"tank": 0, "carry": 1, "support": 2}
	var role := func(r) -> int: return int(order.get(str(HeroesDB.HEROES[r["hid"]]["role"]) if HeroesDB.HEROES.has(r["hid"]) else "", 3))
	out.sort_custom(func(a, b) -> bool: return role.call(a) < role.call(b) if role.call(a) != role.call(b) else str(a["name"]) < str(b["name"]))
	return out

## the title lands: the stage shakes, light runs over the floor, sparks and a tape of the theme behind the word
func _impact(won: bool) -> void:
	var tape := P.Paint.new(func(c: Control) -> void:
		var u: float = clampf((c.t - 0.05) / 0.32, 0.0, 1.0)
		u = 1.0 - pow(1.0 - u, 3.0)
		for q in [[14.0, 9.0, 1.0], [182.0, 9.0, -1.0]]:
			Hud.slab(c, Rect2(0, q[0], 760.0 * u, q[1]), Color(P.s("plate"), 0.92))
			Hud.stripes(c, Rect2(0, q[0], 760.0 * u, q[1]), look["band_on"] if won else look["score_s"], c.t * 46.0 * q[2], 20.0, 0.9), true)
	tape.position = Vector2(-30, 40)
	tape.size = Vector2(800, 200)
	tape.rotation = -0.045
	tape.modulate.a = 0.85
	root.add_child(tape)
	root.move_child(tape, 1)
	var id := root.get_instance_id()
	root.get_tree().create_timer(0.44).timeout.connect(func() -> void:
		if root == null or not is_instance_id_valid(id) or stage == null or not is_instance_valid(stage):
			return
		stage.hit(1.0 if won else 0.5)
		if bc.lg.hd.app != null and bc.lg.hd.app.feel != null:
			bc.lg.hd.app.feel.burst(Vector2(120, 110), true, look["band_on"])
			bc.lg.hd.app.feel.burst(Vector2(330, 90), won, look["band_on"]))

func _sound(at: float, n: String, pitch: float, vol: float) -> void:
	var id := root.get_instance_id()
	root.get_tree().create_timer(at).timeout.connect(func() -> void:
		if root != null and is_instance_id_valid(id) and bc.lg.gm != null and bc.lg.gm.vw != null:
			bc.lg.gm.vw.sfx(n, pitch, vol))

# ============================================================ the stage
func _scene(m: Dictionary, side: int, won: bool) -> void:
	stage = S3.new()
	bc.root.add_child(stage)
	stage.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	var k: float = clampf(bc.root.get_viewport().get_screen_transform().get_scale().y, 1.0, 1.5)
	stage.size = Vector2i(int(W * k), int(H * k))
	stage.dress(look)
	stage.wall_m.set_shader_parameter("ray_on", 1.0 if won else 0.0)
	stage.wall_m.set_shader_parameter("sign_on", 0.0 if not won else 0.35)
	stage.wall_m.set_shader_parameter("focus", Vector2(0.462, 0.60))
	stage.wall_m.set_shader_parameter("power", 1.25 if won else 0.55)
	stage.floor_m.set_shader_parameter("power", 1.2 if won else 0.6)
	# who stands there: the best of this side in the middle
	var ids := []
	for pid in m.get("players", {}):
		if int(m["players"][pid].get("side", -1)) == side:
			ids.append(str(pid))
	var best: String = str(m.get("mvp", ""))
	ids.sort_custom(func(a, b) -> bool:
		if (a == best) != (b == best):
			return a == best
		return float(m["players"][a].get("dmg", 0.0)) > float(m["players"][b].get("dmg", 0.0)))
	if ids.size() == 3 and m["players"][ids[1]].get("hero", "") == "aegis":      # the wide one stands on the free side
		ids = [ids[0], ids[2], ids[1]]
	var spots := [Vector3(-0.62, 0.16, 0.45), Vector3(-2.02, 0.0, -0.95), Vector3(0.80, 0.0, -0.80)]
	stage.podium(Vector3(-0.62, 0, 0.45), 0.66, 0.16, look["sun"] if not bool(look["lit_floor"]) else look["band"], (look["floor"] as Color).lightened(0.12) if not bool(look["lit_floor"]) else (look["mid"] as Color).lightened(0.2))
	for i in mini(3, ids.size()):
		var hid: String = str(m["players"][ids[i]].get("hero", ""))
		if not HeroesDB.HEROES.has(hid):
			continue
		var def: Dictionary = HeroesDB.HEROES[hid]
		var c: Color = def.get("col", Color.WHITE)
		var f = stage.figure(hid, spots[i], [0.12, 0.34, -0.26][i], (hid + "_pose") if won else "sad", str(def["role"]), c / maxf(1.0, maxf(c.r, maxf(c.g, c.b))))
		f.dim_to = [0.0, 0.10, 0.10][i]
		if won and f.ap != null:
			var fig = f
			f.ap.play("idle")
			root.get_tree().create_timer(0.18 + 0.14 * i).timeout.connect(func() -> void:
				if stage != null and is_instance_valid(fig.n):
					fig.say(hid + "_win", 4.0, 2.4))
		elif not won:
			f.face = 1.0
			f.face_t = 9999.0
	stage.spot_to = Vector2(-0.62, 0.6)
	stage.speed = 1.9
	stage.go(Vector3(0.34, 1.30, 7.6), Vector3(0.34, 0.98, 0), true)
	if M.ok():
		stage.p0 = Vector3(-1.6, 0.75, 4.6)
		stage.t0 = Vector3(-0.62, 1.05, 0)
	if won:
		_paper()

## paper rain in the colours of the club
func _paper() -> void:
	paper = GPUParticles3D.new()
	paper.amount = 150
	paper.lifetime = 5.0
	paper.explosiveness = 0.0
	paper.preprocess = 0.6
	paper.position = Vector3(0, 4.6, 0.2)
	paper.visibility_aabb = AABB(Vector3(-8, -8, -6), Vector3(16, 12, 12))
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(5.0, 0.6, 2.6)
	pm.direction = Vector3(0, -1, 0)
	pm.spread = 30.0
	pm.initial_velocity_min = 0.4
	pm.initial_velocity_max = 1.3
	pm.gravity = Vector3(0, -0.75, 0)
	pm.damping_min = 0.3
	pm.damping_max = 0.6
	pm.angular_velocity_min = -260.0
	pm.angular_velocity_max = 260.0
	pm.angle_max = 360.0
	pm.particle_flag_rotate_y = true
	pm.scale_min = 0.6
	pm.scale_max = 1.3
	pm.turbulence_enabled = true
	pm.turbulence_noise_strength = 0.9
	var gr := Gradient.new()
	gr.offsets = PackedFloat32Array([0.0, 0.28, 0.30, 0.55, 0.57, 0.80, 0.82, 1.0])
	var pc: Array = look["paper"]
	gr.colors = PackedColorArray([pc[0], pc[0], pc[1], pc[1], pc[2], pc[2], pc[3], pc[3]])
	var gt := GradientTexture1D.new()
	gt.gradient = gr
	pm.color_initial_ramp = gt
	paper.process_material = pm
	var q := QuadMesh.new()
	q.size = Vector2(0.050, 0.085)
	paper.draw_pass_1 = q
	var mm := StandardMaterial3D.new()
	mm.vertex_color_use_as_albedo = true
	mm.vertex_color_is_srgb = true
	mm.cull_mode = BaseMaterial3D.CULL_DISABLED
	mm.roughness = 1.0
	mm.emission_enabled = true
	mm.emission = Color(0.12, 0.10, 0.12)
	paper.material_override = mm
	paper.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	stage.w3.add_child(paper)

# ============================================================ the word, the score
func _title(s: Dictionary, idx: int, m: Dictionary, side: int, won: bool, hot: Color) -> void:
	var box := Control.new()
	box.position = Vector2(44, 30)
	box.size = Vector2(440, 150)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(box)
	var band := P.brush(box, Rect2(-26, 14, 400, 118), hot, "band")
	band.rotation = -0.045
	var word := P.text(box, "胜利" if won else "惜败", 108, look["band_on"], Vector2(22, -10), 330, HORIZONTAL_ALIGNMENT_LEFT, true)
	word.size = Vector2(330, 150)
	var sub := Control.new()
	sub.position = Vector2(50, 172)
	sub.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(sub)
	P.text(sub, "第 %d 图 · %s" % [idx + 1, bc.lg._map_name(str(m["map"]))], 16, look["score_s"], Vector2(2, 0))
	var a: int = int(m["score"][side])
	var b: int = int(m["score"][1 - side])
	var sc := P.text(sub, "", 68, look["score"], Vector2(396, -136), 240, HORIZONTAL_ALIGNMENT_LEFT, true)
	M.roll(sc, float(a), func(v: float) -> String: return "%d : %d" % [int(round(v)), int(round(b * v / maxf(1.0, a)))], 0.55, 0.5)
	# the rounds, one pip each
	var rounds: Array = m.get("rounds", [])
	for i in rounds.size():
		var r: Dictionary = rounds[i]
		var rw: int = int(r.get("winner", 0))
		var col: Color = look["score"] if rw == side else Color(look["score"], 0.25)
		var how: String = str(r.get("reason", ""))
		var pip := P.Paint.new(func(c: Control) -> void:
			c.draw_circle(Vector2(8, 8), 8.0, col)
			if how.contains("全歼") and rw == side:
				c.draw_circle(Vector2(8, 8), 3.5, look["band"]))
		pip.position = Vector2(402 + i * 24, -38)
		pip.size = Vector2(16, 16)
		pip.mouse_filter = Control.MOUSE_FILTER_STOP
		pip.tooltip_text = "第 %d 回合：%s（%s）" % [i + 1, bc.lg._tname(Series.tid(s, rw)) if rw in [0, 1] else "平", how]
		sub.add_child(pip)
		M.pop(pip, i, 0.75, 0.0)
	if M.ok():
		band.scale.x = 0.0
		band.create_tween().tween_property(band, "scale:x", 1.0, 0.30).set_delay(0.10).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		word.pivot_offset = Vector2(110, 80)
		word.scale = Vector2.ONE * 2.8
		word.modulate.a = 0.0
		var tw := word.create_tween().set_parallel()
		tw.tween_property(word, "modulate:a", 1.0, 0.08).set_delay(0.24)
		tw.tween_property(word, "scale", Vector2.ONE, 0.20).set_delay(0.24).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_IN)
	M.slide(sub, 0, Vector2(-30, 0), 0.48)

func _mvp(s: Dictionary, m: Dictionary, hot: Color) -> void:
	var pid: String = str(m.get("mvp", ""))
	if pid == "" or not m["players"].has(pid):
		return
	var e: Dictionary = m["players"][pid]
	var c := Control.new()
	c.position = Vector2(50, H - 158)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(c)
	P.brush(c, Rect2(-10, -6, 112, 40), hot, "band")
	P.text(c, "MVP", 24, look["band_on"], Vector2(18, -2), 0, HORIZONTAL_ALIGNMENT_LEFT, true)
	P.text(c, Stories.player_name(bc.lg.season, pid), 52, look["pale"], Vector2(0, 32), 0, HORIZONTAL_ALIGNMENT_LEFT, true)
	P.text(c, "%s · %s" % [bc._hname(str(e.get("hero", ""))), bc.lg._tname(Series.tid(s, int(e.get("side", 0))))], 16, look["soft"], Vector2(2, 102))
	var x := 250.0
	for q in [["击倒", float(e.get("k", 0))], ["助攻", float(e.get("a", 0))], ["伤害", float(e.get("dmg", 0.0))]] + ([["治疗", float(e.get("heal", 0.0))]] if float(e.get("heal", 0.0)) >= 100.0 else []):
		var l := P.text(c, "", 34, look["sun"], Vector2(x, 48), 130, HORIZONTAL_ALIGNMENT_LEFT, true)
		M.roll(l, q[1], func(v: float) -> String: return str(int(v)), 0.95, 0.7)
		P.text(c, str(q[0]), 14, look["soft"], Vector2(x + 2, 100))
		x += 74.0 if q[1] < 100.0 else 126.0
	M.slide(c, 0, Vector2(-46, 0), 0.80)

# ============================================================ both teams
func _table(s: Dictionary, m: Dictionary, mine: int) -> void:
	var x := 848.0
	var y := 44.0
	var pane: Color = P.s("glass")
	if bool(look["light"]) and not bool(P.skin()["light"]):       # a dark pane in front of a bright wall: keep it dark
		pane.a = 0.965
	var g := P.glass(root, Rect2(x - 20, y - 14, W - x - 12, 560), pane)
	M.slide(g, 0, Vector2(50, 0), 0.62)
	var top := 1.0
	for pid in m.get("players", {}):
		top = maxf(top, float(m["players"][pid].get("dmg", 0.0)))
	var n := 0
	for side in [mine, 1 - mine]:
		var col: Color = Tok.CYAN if side == mine else Tok.LOSE
		var hd := Control.new()
		hd.position = Vector2(x, y)
		hd.mouse_filter = Control.MOUSE_FILTER_IGNORE
		root.add_child(hd)
		P.text(hd, bc.lg._tname(Series.tid(s, side)), 24, col, Vector2(0, 0))
		P.text(hd, str(int(m["score"][side])), 28, P.TXT, Vector2(330, -4), 60, HORIZONTAL_ALIGNMENT_RIGHT, true)
		M.slide(hd, n, Vector2(40, 0), 0.70)
		y += 42.0
		var rows := []
		for pid in m.get("players", {}):
			if int(m["players"][pid].get("side", -1)) == side:
				rows.append(str(pid))
		var order := {"tank": 0, "carry": 1, "support": 2}
		rows.sort_custom(func(a, b) -> bool: return int(order.get(bc._role_of(str(m["players"][a].get("hero", ""))), 3)) < int(order.get(bc._role_of(str(m["players"][b].get("hero", ""))), 3)))
		for pid in rows:
			n += 1
			var e: Dictionary = m["players"][pid]
			var hid: String = str(e.get("hero", ""))
			var best: bool = str(m.get("mvp", "")) == pid
			var r := Control.new()
			r.position = Vector2(x, y)
			r.mouse_filter = Control.MOUSE_FILTER_IGNORE
			root.add_child(r)
			var disc := P.Paint.new(func(c: Control) -> void:
				c.draw_circle(Vector2(27, 27), 27.0, Color(col.darkened(0.55), 0.9) if not bool(P.skin()["light"]) else Color(col.lightened(0.55), 0.9))
				if best:
					c.draw_arc(Vector2(27, 27), 28.0, 0, TAU, 48, P.KEY, 2.5, true))
			disc.size = Vector2(54, 54)
			r.add_child(disc)
			if hid != "":
				P.pic(r, face(hid), Rect2(2, -2, 50, 54))
			P.text(r, Stories.player_name(bc.lg.season, pid), 18, P.KEY if best else P.TXT, Vector2(68, 1))
			P.text(r, bc._hname(hid) if hid != "" else "", 14, P.MUT, Vector2(68, 29))
			var kda := P.text(r, "", 20, P.TXT, Vector2(172, 2), 100, HORIZONTAL_ALIGNMENT_CENTER)
			var kk: int = int(e.get("k", 0))
			var dd: int = int(e.get("d", 0))
			var aa: int = int(e.get("a", 0))
			M.roll(kda, 1.0, func(v: float) -> String: return "%d / %d / %d" % [int(round(kk * v)), int(round(dd * v)), int(round(aa * v))], 0.9 + 0.05 * n, 0.5)
			var dmg: float = float(e.get("dmg", 0.0))
			var dl := P.text(r, "", 16, P.TXT, Vector2(286, 4), 104, HORIZONTAL_ALIGNMENT_RIGHT)
			M.roll(dl, dmg, func(v: float) -> String: return str(int(v)), 0.9 + 0.05 * n, 0.6)
			P.gauge(r, Rect2(286, 36, 104, 7), clampf(dmg / top, 0.02, 1.0), col, 0.9 + 0.05 * n)
			var sub := []
			if e.has("taken"):
				sub.append("承伤 %d" % int(e["taken"]))
			if float(e.get("heal", 0.0)) >= 100.0:
				sub.append("治疗 %d" % int(e["heal"]))
			P.text(r, "  ".join(PackedStringArray(sub)), 12, Tok.SUPPORT if float(e.get("heal", 0.0)) >= 100.0 else P.MUT, Vector2(130, 32), 150, HORIZONTAL_ALIGNMENT_CENTER)
			M.slide(r, n, Vector2(40, 0), 0.72)
			y += 68.0
		y += 18.0

## GM and screenshots only: turns the record of a map into one that shows the three new heroes, won or lost
static func demo(m: Dictionary, side: int, won: bool) -> void:
	var hero := {"tank": "aegis", "carry": "blade", "support": "lumen"}
	var a: int = maxi(int(m["score"][0]), int(m["score"][1]))
	var b: int = mini(int(m["score"][0]), int(m["score"][1]))
	if (int(m["winner"]) == side) != won:
		for r in m.get("rounds", []):
			if int(r.get("winner", -1)) in [0, 1]:
				r["winner"] = 1 - int(r["winner"])
		for pid in m["players"]:
			m["players"][pid]["side"] = int(m["players"][pid]["side"])
	m["winner"] = side if won else 1 - side
	m["score"][int(m["winner"])] = a
	m["score"][1 - int(m["winner"])] = b
	var top := ""
	for pid in m["players"]:
		var e: Dictionary = m["players"][pid]
		var r: String = str(HeroesDB.HEROES[str(e["hero"])]["role"]) if HeroesDB.HEROES.has(str(e["hero"])) else "carry"
		e["hero"] = hero[r]
		if int(e["side"]) == int(m["winner"]) and (top == "" or float(e.get("dmg", 0)) > float(m["players"][top].get("dmg", 0))):
			top = str(pid)
	m["mvp"] = top
