extends Node2D
const Tune = preload("res://game/tuning.gd")
const TokW := preload("res://ui/kit/tok_world.gd")
## World presentation: effects, audio, camera, world drawing. Optional: the match runs without it.
## (split out of the old monolithic main.gd — see docs/架构说明.md)

const C = preload("res://game/consts.gd")
const Unit = preload("res://unit.gd")
const Hero = preload("res://hero.gd")
const HeroAI = preload("res://hero_ai.gd")
const TeamAI = preload("res://team_ai.gd")
const HeroesDB = preload("res://heroes_db.gd")
const ItemsDB = preload("res://items_db.gd")
const Grid = preload("res://view/grid.gd")
const Ring = preload("res://view/ring.gd")

const MatchT = preload("res://game/match.gd")
var gm: MatchT

const HudT = preload("res://ui/hud.gd")
var hd: HudT
const ShopUIT = preload("res://ui/shop_ui.gd")
var shp: ShopUIT
const MenusT = preload("res://ui/menus.gd")
var mnu: MenusT
const PlayerInputT = preload("res://input/player_input.gd")
var inp: PlayerInputT
## main.gd (composition root)
var app: Node = null

var SND := {}
var ui_samples := {}
const KIT_ACTIONS := ["hover", "click", "swipe", "confirm", "stamp", "lock"]
## cosmetic randomness only (never the match RNG, so watching a match cannot change its result)
var rng := RandomNumberGenerator.new()
var fade_grad: Gradient
var ui_font: Font
var label_set: LabelSettings
var label_skill: LabelSettings
var label_big: LabelSettings
var grid: Grid
var floor_layer: Node2D
## per-frame ground layer between the floor and the units: core, ground markings, hero bases
var under: Node2D
var fx: Node2D
var overlay: Node2D
var cam: Camera2D
const MODES := {"rails": preload("res://view/modes/rails_view.gd"), "charge": preload("res://view/modes/charge_view.gd"),
	"towers": preload("res://view/modes/towers_view.gd"), "crates": preload("res://view/modes/crates_view.gd")}
var mv = null                # view/modes/: the picture of a long map's rules; null = drawn here and in view3d.gd
var popups := 0
var _heal_label: LabelSettings
var audio := preload("res://view/audio_director.gd").new()
func _load_view_assets() -> void:
	for n in ["shoot", "hit", "explode", "boom", "pickup", "levelup", "hurt", "dash", "zap", "warning",
			"attack", "ahit", "ahit_own", "ahit_crit", "lance", "blink", "nova", "chain", "singularity", "collapse", "learn", "slam",
			"whistle", "silence", "mend", "fuse", "rune", "boss",
			"aegis_w", "aegis_q", "aegis_r", "anchor_w", "anchor_w2", "anchor_q", "anchor_r1", "anchor_r", "frost_w", "frost_q", "frost_r", "rail_w", "rail_q", "rail_r",
			"breakwater_w", "breakwater_q", "breakwater_r", "bedrock_w", "bedrock_q", "bedrock_r", "ember_w", "ember_q", "ember_r1", "ember_r", "cinderline_w", "cinderline_q", "cinderline_r",
			"falcon_w", "falcon_q", "falcon_r", "downpour_w", "downpour_q", "downpour_r", "drift_w", "drift_q", "drift_r1", "drift_r", "blade_w", "blade_q", "blade_r", "blade_r2", "blade_e",
			"lumen_w", "lumen_q", "lumen_r", "seer_w", "seer_q", "seer_r", "tide_w", "tide_q", "tide_r", "echo_w", "echo_q", "echo_r", "harborlight_w", "harborlight_q", "harborlight_r",
			"banner_w", "banner_q", "banner_r", "hit_fire", "hit_ice", "hit_stone", "hit_bullet", "hit_star", "hit_sound", "hit_horn", "shield_up", "shield_break", "swing"]:
		SND[n] = load("res://sfx/%s.wav" % n)
	for action in KIT_ACTIONS:
		var path := "res://sfx/m1/d_" + str(action)
		var clips := [load(path + ".wav")]
		if action in ["hover", "click"]:
			clips.append(load(path + "2.wav"))
		ui_samples["ui_" + str(action)] = clips
	for action in ["ready", "ult", "coin", "tick", "hurt", "ban", "swap", "slam", "deny"]:
		var key := "deny" if action == "deny" else "ui_" + str(action)
		ui_samples[key] = [load("res://sfx/live/ui_%s.wav" % action)]
	for key in ui_samples:
		SND[key] = ui_samples[key][0]
	SND["select"] = SND["ui_click"]
	fade_grad = Gradient.new()
	fade_grad.set_color(0, Color(1, 1, 1, 1))
	fade_grad.set_color(1, Color(1, 1, 1, 0))
	label_set = _ls(16, TokW.T1)
	label_skill = _ls(24, Color(0.6, 1.0, 1.0))
	label_big = _ls(32, Color(1.0, 0.9, 0.35))

func _ls(size: int, col: Color) -> LabelSettings:
	# design tokens: font size snaps to the 6 tiers, colour to the 12-token palette (HDR glow colours pass through)
	size = Tok.snap_size(size)
	if not Tok.owns(col):
		col = TokW.snap_color(col)
	var ls := LabelSettings.new()
	ls.font = Tok.font_for(size) if Tok.sans != null else ui_font
	ls.font_size = size
	ls.font_color = col
	ls.outline_size = maxi(4, size / 5)
	ls.outline_color = Tok.outline(col)
	return ls

func _build_env() -> void:
	var we := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_CANVAS
	env.glow_enabled = true
	env.glow_intensity = 0.35
	env.glow_strength = 1.0
	env.glow_bloom = 0.05
	env.glow_hdr_threshold = 1.1
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_ADDITIVE
	for i in range(1, 6):
		env.set_glow_level(i, 1.0)
	we.environment = env
	add_child(we)
	RenderingServer.set_default_clear_color(Color(0.02, 0.015, 0.05))

func _build_audio() -> void:
	add_child(audio)

## the settings page changes the music level while it plays
func apply_audio() -> void:
	GameSettings.apply_audio()

func sfx(n: String, pitch := 1.0, vol := 0.0, min_gap := 0.0) -> void:
	if audio.previewing or not audio.is_node_ready():
		return
	if n == "select":
		n = "ui_click"
		pitch = clampf(pitch, 0.95, 1.05)
	if ui_samples.has(n):
		if n == "ui_swipe":
			pitch = minf(1.0, pitch)
			min_gap = maxf(min_gap, 0.12)
		elif n in ["ui_click", "ui_confirm"]:
			min_gap = maxf(min_gap, 0.04)
		audio.play_effect(n, ui_samples[n], pitch, vol, min_gap, "UI")
		return
	if gm.sfx_origin != Vector2.INF:
		var dist := gm.sfx_origin.distance_to(cam.get_screen_center_position())
		if dist > 1000.0 * Tune.field:
			return
		vol -= dist / (120.0 * Tune.field)
	audio.play_effect(n, [SND[n]], pitch, vol, min_gap)

## damage numbers, three tiers (A7): attacks small white, skills medium in the caster's role colour, crits large amber
var _role_labels := {}
func _role_ls(role: String) -> LabelSettings:
	if not _role_labels.has(role):
		_role_labels[role] = _ls(20, {"tank": TokW.TANK, "carry": TokW.CARRY, "support": TokW.SUPPORT}.get(role, TokW.CYAN))
	return _role_labels[role]

## freeze frame: skill hits 0.05 s (at most every 0.2 s of real time, only on screen), knock-outs 0.12 s.
## main.gd simply stops stepping the fixed-step simulation while gm.hitstop runs, so results are unchanged.
var _hs_last := -10.0
func hit_stop(v: float, at: Vector2, strong: bool) -> void:
	if not FxPrefs.hitstop or gm.state != C.S.PLAY:
		return
	if at.distance_to(cam.get_screen_center_position()) > 760.0 / cam.zoom.x:
		return
	var now := Time.get_ticks_msec() * 0.001
	if not strong and now - _hs_last < 0.2:
		return
	_hs_last = now
	gm.hitstop = maxf(gm.hitstop, v)

func add_shake(v: float, src) -> void:
	if src != null and is_instance_valid(src) and not src.is_player:
		if src.position.distance_to(cam.get_screen_center_position()) > 700.0:
			return
		v *= 0.5
	gm.shake = maxf(gm.shake, v)

## what a skill looks like: only the 3D picture has something of its own (view/fx/)
func skill_fx(_h, _s: String, _ev: String, _p: Vector2, _r: float, _o: Dictionary) -> bool:
	return false

## 3C melee: the swing sweeps the whole arc in front of the hero
func swing_fx(h, dir: Vector2, strong: bool) -> void:
	var col: Color = Color(2.6, 0.5, 0.6) if strong else Color(h.def["col"])
	var reach: float = h.melee_reach()
	var arc: float = h.melee_arc()
	var base: float = dir.angle()
	for ring in 2:
		var l := Line2D.new()
		l.width = 6.0 if ring == 0 else 3.0
		l.default_color = Tok.fx(Color(col.r, col.g, col.b, 0.9 if ring == 0 else 0.5))
		var r: float = reach * (1.0 if ring == 0 else 0.7)
		for i in 13:
			var a := base - arc / 2.0 + arc * i / 12.0
			l.add_point(h.position + Vector2.from_angle(a) * r)
		fx.add_child(l)
		var tw := l.create_tween()
		tw.tween_property(l, "modulate:a", 0.0, 0.2)
		tw.tween_callback(l.queue_free)
	sfx("ahit", rng.randf_range(0.6, 0.75), -17.0, 0.04)

func _draw_bolts(o: Node2D) -> void:
	for b in gm.bolts:
		var ow = b["owner"]
		var col: Color = Tok.hdr(TokW.side(int(b["team"]), _viewer()))
		if ow != null and is_instance_valid(ow) and ow.is_player:
			col = Color(0.6, 2.6, 2.8)
		var p: Vector2 = b["pos"]
		var tail: Vector2 = p - (b["dir"] as Vector2) * 26.0
		o.draw_line(tail, p, Tok.fx(col, 1.0), 5.0)
		o.draw_circle(p, 4.0, Tok.fx(Color(3, 3, 3), 1.0))

## the player's aim: crosshair line toward the cursor up to the basic attack's reach; charge line for charge skills
func _draw_aim(o: Node2D, h) -> void:
	var dir := Vector2.from_angle(h.face)
	var pv: Dictionary = inp.preview() if not hd.bc_watch else {}
	if not pv.is_empty():
		_draw_preview(o, h, pv)
		return
	if h.charging != "":
		var cfg: Dictionary = h.charge_cfg()
		var lc := Color(3.0, 2.4, 0.6, 0.9) if h.charge >= 1.0 else Color(2.6, 0.6, 0.5, 0.3 + 0.5 * h.charge)
		o.draw_line(h.position + dir * (h.radius + 10.0), h.position + dir * float(h.kit.ai_meta(h.charging).get("reach", 800.0)) * lerpf(0.8, 1.4, h.charge) / 1.4, lc, 1.0 + 2.0 * h.charge)
		return
	if bool(h.def["melee"]):
		var ma: float = h.melee_arc()
		o.draw_arc(h.position, h.melee_reach(), h.face - ma / 2.0, h.face + ma / 2.0, 20, Color(1, 1, 1, 0.12), 1.5)
	else:
		var r: float = h.bolt_reach()
		o.draw_line(h.position + dir * (h.radius + 10.0), h.position + dir * r, Color(0.6, 2.0, 2.4, 0.18), 1.5)
		o.draw_arc(h.position, h.atk_range(), h.face - 0.25, h.face + 0.25, 8, Color(0.6, 2.0, 2.4, 0.35), 2.0)

## what the held skill would cover (game/preview.gd), and a mark around everybody it would touch
func _draw_preview(o: Node2D, h, pv: Dictionary) -> void:
	var col: Color = Color(0.45, 0.9, 0.6) if bool(pv["friend"]) else Color(0.4, 0.85, 1.0)
	if h.charging != "" and h.charge >= 1.0:
		col = Color(1.0, 0.84, 0.42)
	var a: Vector2 = pv["a"]
	var b: Vector2 = pv["b"]
	if float(pv["range"]) > 0.0 and float(pv["range"]) < 2000.0:
		o.draw_arc(a, float(pv["range"]), 0, TAU, 72, Color(1, 1, 1, 0.35), 2.0)
	var kind: String = str(pv["kind"])
	if (kind == "line" or kind == "dash") and a.distance_to(b) > 4.0:
		var n: Vector2 = (b - a).normalized()
		var s: Vector2 = n.orthogonal() * float(pv["w"]) * 0.5
		var from: Vector2 = a + n * minf(60.0, a.distance_to(b) * 0.5)
		o.draw_colored_polygon(PackedVector2Array([from + s, b + s, b - s, from - s]), Color(col, 0.18))
		o.draw_polyline(PackedVector2Array([from + s, b + s, b - s, from - s]), Color(col, 0.9), 2.5)
	elif kind == "ally" and pv["unit"] != null and pv["unit"] != h:
		o.draw_line(a, b, Color(col, 0.6), 3.0)
	if float(pv["r"]) > 0.0:
		o.draw_circle(pv["c"], float(pv["r"]), Color(col, 0.14))
		o.draw_arc(pv["c"], float(pv["r"]), 0, TAU, 64, Color(col, 0.9), 2.5)
	for u in pv["hit"]:
		o.draw_arc(u.position, u.hit_r + 14.0, 0, TAU, 32, Color(0.45, 0.9, 0.6) if u.team == h.team else Color(1.0, 0.55, 0.36), 3.5)

## where the mouse points in the arena (the 3D view projects it onto its floor)
func aim_point() -> Vector2:
	return cam.get_global_mouse_position()

## camera: centred on the player with a look-ahead toward the cursor; its height follows the hero's vision
## (more vision = higher camera, capped) and charge skills pull it back further while charging
var _zoom := 1.0
## the zoom tier the camera rests on (sprites size themselves to whole screen pixels for it)
var cam_tier := 0.6
func _update_camera(delta: float) -> void:
	var h = gm.player
	if h == null:
		return
	if gm.state == C.S.END:
		_finale_camera(delta)
		return
	if hd.bc_watch and gm.mode == C.M.ROUNDS:
		_spectator_camera(delta)
		return
	var target_z := 1.0
	var look := Vector2.ZERO
	if gm.mode == C.M.ROUNDS:
		target_z = clampf(360.0 / (h.vision() * 0.6), 0.55, 1.0)
		if h.charging != "":
			var cz: float = float(h.charge_cfg().get("zoom", 1.0))
			target_z = maxf(0.45, target_z * lerpf(1.0, cz, h.charge))
		if not h.dead:
			look = ((aim_point() - h.position) * 0.18).limit_length(160.0 * Tune.field)
	# rest only on zoom levels where an art pixel (Hero.SPRITE_SCALE world units) is a whole number of screen pixels
	var step: float = 1.0 / Hero.SPRITE_SCALE
	if Tune.field > 1.0:            # 战斗空间: every hero sees about as much; the 3D picture needs no whole pixels
		var wide: float = target_z / maxf(0.45, clampf(360.0 / (h.vision() * 0.6), 0.55, 1.0))      # < 1 while a skill charges
		target_z = clampf(600.0 * Tune.field / h.vision(), 0.57, 0.62) * minf(1.0, wide)
		step = 0.001
	target_z = clampf(roundf(target_z / step) * step, 0.4, 1.0)
	cam_tier = target_z
	var rate := 8.0 if target_z < _zoom else 4.0
	_zoom = lerpf(_zoom, target_z, 1.0 - exp(-rate * delta))
	if absf(_zoom - target_z) < 0.002:
		_zoom = target_z
	cam.zoom = Vector2(_zoom, _zoom)
	if not h.dead:
		var tp: Vector2 = h.position + look + (Vector2(0, 70) if gm.mode != C.M.ROUNDS else Vector2.ZERO)
		cam.position = cam.position.lerp(tp, 1.0 - exp(-10.0 * delta)) if gm.mode == C.M.ROUNDS else tp

# ============================================================ spectator camera (A5)
## director: frames the fight that is happening (recently hurt heroes and everyone near them), cuts to a
## knock-out for a second, shows both spawns in the buy phase. follow: one hero. free: WASD / arrow keys.
var cam_mode := "director"
var follow_i := 0
var _ko_pos := Vector2.ZERO
var _ko_t := 0.0
var _tier := 0.6
var _tier_want := 0.6
var _tier_hold := 0.0

## the map is over: one's own team (watching: the winners) and whoever stands near them
func _finale_camera(delta: float) -> void:
	var tm: int = int(gm.winner) if hd.bc_watch or gm.autopilot else gm.player.team
	var from: Vector2 = gm.player.position
	if gm.player.team != tm:
		for h in gm.team_heroes(tm):
			from = h.position
	var box := Rect2(from, Vector2.ZERO)
	for h in gm.heroes:
		if h.position.distance_to(from) < 620.0:
			box = box.expand(h.position)
	var z: float = clampf(minf(1280.0 / (box.size.x + 700.0), 720.0 / (box.size.y + 460.0)), 0.55, 1.05)
	_zoom = lerpf(_zoom, z, 1.0 - exp(-2.6 * delta))
	cam_tier = _zoom
	cam.zoom = Vector2(_zoom, _zoom)
	cam.position = cam.position.lerp(box.get_center() + Vector2(0, 40), 1.0 - exp(-3.0 * delta))

func set_cam_mode(m: String) -> void:
	if m == "follow" and cam_mode == "follow":
		follow_i += 1   # pressing follow again moves to the next hero
	cam_mode = m

func toggle_speed() -> void:
	Engine.time_scale = 1.0 if Engine.time_scale > 1.5 else 2.0

func follow_target():
	var live: Array = []
	for h in gm.heroes:
		if not h.dead:
			live.append(h)
	if live.is_empty():
		return null
	return live[follow_i % live.size()]

func on_knockout(p: Vector2) -> void:
	_ko_pos = p
	_ko_t = 1.0

## the biggest zoom tier that still shows a box of this size (tiers: multiples of 1 / SPRITE_SCALE)
func _fit_tier(size: Vector2) -> float:
	var z: float = minf(1280.0 / maxf(size.x, 1.0), 720.0 / maxf(size.y, 1.0))
	var step: float = 1.0 / Hero.SPRITE_SCALE
	return clampf(floorf(z / step) * step, 2.0 * step, 4.0 * step)

func _spectator_camera(delta: float) -> void:
	var rdelta: float = delta / maxf(Engine.time_scale, 0.01)   # real time: the camera keeps its pace at 2x
	var center: Vector2 = cam.position
	var want: float = _tier
	var rate := 3.0
	match cam_mode:
		"follow":
			var fh = follow_target()
			if fh != null:
				center = fh.position
			want = 0.6
			rate = 6.0
		"free":
			var mv := Vector2(
				float(Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT)) - float(Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT)),
				float(Input.is_physical_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_DOWN)) - float(Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_UP)))
			cam.position += mv * 900.0 * rdelta / maxf(_zoom, 0.1)
			center = cam.position
			rate = 0.0
		_:
			var shot: Array = _director_shot(rdelta)
			center = shot[0]
			want = shot[1]
	# change zoom tier only when the wanted one has held for a moment (no pumping in and out)
	if absf(want - _tier_want) > 0.01:
		_tier_want = want
		_tier_hold = 0.0
	else:
		_tier_hold += rdelta
	if _tier_hold > 0.6 or _ko_t > 0.0:
		_tier = _tier_want
	cam_tier = _tier
	_zoom = lerpf(_zoom, _tier, 1.0 - exp(-2.5 * rdelta))
	if absf(_zoom - _tier) < 0.002:
		_zoom = _tier
	cam.zoom = Vector2(_zoom, _zoom)
	if rate > 0.0:
		cam.position = cam.position.lerp(center, 1.0 - exp(-rate * rdelta))

func _director_shot(rdelta: float) -> Array:
	if _ko_t > 0.0:
		_ko_t -= rdelta
		return [_ko_pos, 0.6]
	var r = gm.rounds
	if r != null and r.phase in ["buy", "post"]:
		var a: Vector2 = gm.home_pos(0)
		var b: Vector2 = gm.home_pos(1)
		return [(a + b) * 0.5, _fit_tier((a - b).abs() + Vector2(500, 500))]
	var live: Array = []
	var hot = null
	for h in gm.heroes:
		if h.dead:
			continue
		live.append(h)
		if gm.t - float(h.last_hurt) < 3.0 and (hot == null or float(h.last_hurt) > float(hot.last_hurt)):
			hot = h
	if live.is_empty():
		return [cam.position, _tier]
	var group: Array = []
	if hot == null:
		group = live
	else:
		for h in live:
			if h.position.distance_to(hot.position) < 750.0:
				group.append(h)
	var box := Rect2(group[0].position, Vector2.ZERO)
	for h in group:
		box = box.expand(h.position)
	if r != null and r.obj.is_open() and hot == null:
		box = box.expand(r.obj.pos())
	return [box.get_center(), _fit_tier(box.size + Vector2(420, 360))]

func slash_fx(h, tgt, strong: bool) -> void:
	var col: Color = Color(2.6, 0.5, 0.6) if strong else Color(2.2, 1.6, 1.8)
	var l := Line2D.new()
	l.width = 5.0 if strong else 3.0
	l.default_color = Tok.fx(col)
	var base: float = (tgt.position - h.position).angle()
	var r: float = h.radius + 26.0
	for i in 9:
		var a := base - 0.9 + 1.8 * i / 8.0
		l.add_point(h.position + Vector2.from_angle(a) * r)
	fx.add_child(l)
	var tw := l.create_tween()
	tw.tween_property(l, "modulate:a", 0.0, 0.18)
	tw.tween_callback(l.queue_free)
	sfx("ahit", rng.randf_range(0.6, 0.75), -6.0, 0.04)

func x_slash_fx(p: Vector2, col: Color) -> void:
	for k in 2:
		var l := Line2D.new()
		l.width = 6.0
		l.default_color = col
		var d := Vector2(26, -26) if k == 0 else Vector2(26, 26)
		l.add_point(p - d)
		l.add_point(p + d)
		fx.add_child(l)
		var tw := l.create_tween()
		tw.tween_property(l, "width", 0.0, 0.3)
		tw.tween_callback(l.queue_free)

func beam_fx(a: Vector2, b: Vector2, col: Color, scl := 1.0) -> void:
	for k in 3:
		var l := Line2D.new()
		l.width = [44.0, 22.0, 8.0][k] * scl
		l.default_color = Tok.fx([Color(col.r * 0.5, col.g * 0.5, col.b * 0.6, 0.35), Color(col.r, col.g, col.b, 0.8), Color(3, 3, 3, 1)][k])
		l.add_point(a)
		l.add_point(b)
		l.begin_cap_mode = Line2D.LINE_CAP_ROUND
		l.end_cap_mode = Line2D.LINE_CAP_ROUND
		fx.add_child(l)
		var tw := l.create_tween()
		tw.tween_property(l, "width", 0.0, 0.32)
		tw.tween_callback(l.queue_free)
	for i in 8:
		_burst(a.lerp(b, i / 7.0), col, 6, 220.0, 0.35, 2.5)

func ghost(h, p: Vector2, col: Color) -> void:
	var gs := Sprite2D.new()
	if h.spr != null and h.spr.vframes == 2:
		# side-view art: the current frame, flipped and scaled like the hero
		gs.texture = h.spr.texture
		gs.hframes = h.spr.hframes
		gs.vframes = h.spr.vframes
		gs.frame = h.spr.frame
		gs.flip_h = h.spr.flip_h
		gs.scale = h.spr.scale
	else:
		gs.texture = gm.TEX[str(h.def["sprite"]) + "_0"]
		gs.scale = Vector2(C.PIX, C.PIX)
		gs.rotation = h.face
	gs.position = p
	gs.modulate = Tok.fx(col)
	fx.add_child(gs)
	var tw := gs.create_tween()
	tw.tween_property(gs, "modulate:a", 0.0, 0.4)
	tw.tween_callback(gs.queue_free)

var _crit_label: LabelSettings
func _crit_ls() -> LabelSettings:
	if _crit_label == null:
		_crit_label = _ls(24, TokW.AMBER)
	return _crit_label

var _gold_label: LabelSettings
func _gold_ls() -> LabelSettings:
	if _gold_label == null:
		_gold_label = _ls(16, Color(1.0, 0.82, 0.2))
	return _gold_label

var _chain_label: LabelSettings
func _chain_ls() -> LabelSettings:
	if _chain_label == null:
		_chain_label = _ls(20, Color(1.0, 0.95, 0.4))
	return _chain_label

# ============================================================ captain's orders (game/orders.gd): bubbles and marks
const SAY_TIME := 0.9
var says := {}           # hero -> {"text", "at": match time}
var _say_boxes := {}

func order_say(h, text: String) -> void:
	says[h] = {"text": text, "at": gm.t}

## the round starts over (回合重来): nothing of the fight that did not happen stays on the screen
func forget() -> void:
	says = {}

## an opponent stops doing what he did the first time
func memory_broke(h) -> void:
	_ring(h.position, 20, 200, 0.5, TokW.MEMORY, 6)
	_popup(h.position + Vector2(0, -40), "变了", "memory", true)

## where the opponents went the first time, the next 2.6 s: [[points], hero]
const AHEAD := 2.6
const GHOST_AT := 1.3
func memory_paths() -> Array:
	var rw = gm.rewind
	if rw == null or not rw.again or gm.rounds.phase != "live" or gm.player == null:
		return []
	var out := []
	for h in rw.foes():
		if h.dead or not rw.holds(h):
			continue
		var pts := PackedVector2Array()
		for i in int(AHEAD / 0.05) + 1:
			var p: Vector2 = rw.place(h.uid, gm.rounds.phase_t + i * 0.05)
			if p == Vector2.INF or gm.rounds.phase_t + i * 0.05 > float(rw.past["len"]):
				break
			pts.append(p)
		out.append([pts, h])
	return out

## the classic picture: the way ahead, a ring where he will be, and the skills that are coming
func _draw_memory(o: Node2D) -> void:
	for m in memory_paths():
		var pts: PackedVector2Array = m[0]
		if pts.size() > 1:
			o.draw_polyline(pts, Color(TokW.MEMORY, 0.6), 8.0)
			o.draw_arc(pts[mini(int(GHOST_AT / 0.05), pts.size() - 1)], m[1].radius, 0, TAU, 32, TokW.MEMORY, 5.0)
	if gm.rewind != null and gm.rewind.again and gm.rounds.phase == "live":
		for e in gm.rewind.casts_soon(CAST_AHEAD):
			if str(e.get("kind", "")) in ["line", "dash"]:
				o.draw_line(e["a"], e["b"], Color(TokW.MEMORY, 0.35), maxf(6.0, float(e["w"])))
			elif float(e.get("r", 0.0)) > 0.0:
				o.draw_arc(e["c"], float(e["r"]), 0, TAU, 48, TokW.MEMORY, 5.0)
const CAST_AHEAD := 2.0

## the bubble over this hero's head right now ("" = none)
func say_of(h) -> String:
	var s = says.get(h)
	return "" if s == null or gm.t - float(s["at"]) > SAY_TIME else str(s["text"])

## [the opponent being focused or null, the team mate being protected or null]
func marked() -> Array:
	if gm.orders == null or gm.orders.mark.is_empty():
		return [null, null]
	var u = gm.orders.mark["unit"]
	if not is_instance_valid(u) or u.dead:
		return [null, null]
	return [u, null] if gm.orders.mark["id"] == "focus" else [null, u]

## a speech bubble whose tail tip is at `at`: a light block, mint for 收到, yellow for 残了
func draw_bubble(o: CanvasItem, at: Vector2, text: String) -> void:
	var bg: Color = TokW.SUPPORT if text == "收到" else (TokW.WARN if text == "残了" else TokW.T1)
	if not _say_boxes.has(bg):
		_say_boxes[bg] = UITheme.block(bg, Tok.edge(bg), 9, 0, 2)
	var w: float = bubble_width(text)
	o.draw_colored_polygon(PackedVector2Array([at + Vector2(-5, -7), at + Vector2(5, -7), at]), Tok.edge(bg))
	o.draw_style_box(_say_boxes[bg], Rect2(at + Vector2(-w / 2.0, -33), Vector2(w, 28)))
	o.draw_string(ui_font, at + Vector2(-w / 2.0, -14), text, HORIZONTAL_ALIGNMENT_CENTER, w, 16, TokW.BG0)

func bubble_width(text: String) -> float:
	return ui_font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x + 18.0

## how far a bubble box has to move up so that it lies on no health bar, name or earlier bubble (`taken`);
## 0 when that would take it further than `limit` from its head
func lift_clear(box: Rect2, taken: Array, limit: float) -> float:
	var up := 0.0
	for i in 6:
		var moved := false
		for t in taken:
			if Rect2(box.position - Vector2(0, up), box.size).intersects(t):
				up = box.end.y - (t as Rect2).position.y + 1.0
				moved = true
		if not moved:
			return up
		if up > limit:
			break
	return 0.0

## the red downward corner over a focused opponent; its tip is at `at`
func draw_focus_mark(o: CanvasItem, at: Vector2) -> void:
	var pts := PackedVector2Array([at + Vector2(-11, -14), at + Vector2(11, -14), at])
	o.draw_polyline(PackedVector2Array([pts[0], pts[1], pts[2], pts[0]]), TokW.BG0, 5.0)
	o.draw_colored_polygon(pts, TokW.LOSE)

## the classic picture: marks and bubbles above the bars, at a constant size on screen
func _draw_order_marks(o: Node2D, view: Rect2) -> void:
	if says.is_empty() and marked()[0] == null:
		return
	var focus = marked()[0]
	var s: float = 1.0 / maxf(cam.zoom.x, 0.1)
	var shown: Array = []
	var taken: Array = []     # bars with names and levels, in world units
	for h in gm.heroes:
		if h.dead or not view.has_point(h.position) or not _seen(h):
			continue
		var head: float = 16.0 * h.spr.scale.y if h.spr.vframes == 2 else 0.0
		var top: float = -maxf(_foot(h), head) - 16.0
		var named: bool = hd.bc_watch or h.team != _viewer()
		taken.append(Rect2(h.position + Vector2(-56, top - (16.0 if named else 2.0)), Vector2(96, 28.0 if named else 14.0)))
		shown.append([h, h.position + Vector2(0, top - (18.0 if named else 4.0))])
	for e in shown:
		if e[0] == focus:
			taken.append(Rect2(e[1] + Vector2(-13, -16) * s, Vector2(26, 16) * s))
	for e in shown:
		var h = e[0]
		var at: Vector2 = e[1]
		var text := say_of(h)
		if h == focus:
			o.draw_set_transform(at, 0.0, Vector2(s, s))
			draw_focus_mark(o, Vector2.ZERO)
			at.y -= 18.0 * s
		if text != "":
			var box := Rect2(at + Vector2(-bubble_width(text) / 2.0, -33) * s, Vector2(bubble_width(text), 33) * s)
			var up := lift_clear(box, taken, 70.0 * s)
			taken.append(Rect2(box.position - Vector2(0, up), box.size))
			o.draw_set_transform(at - Vector2(0, up), 0.0, Vector2(s, s))
			draw_bubble(o, Vector2.ZERO, text)
		o.draw_set_transform(Vector2.ZERO)

# ============================================================ drawing
func _draw_floor() -> void:
	if gm.state == C.S.MENU or gm.state == C.S.SELECT:
		return
	_draw_rounds_floor()

func _draw_minimap() -> void:
	if gm.state == C.S.MENU:
		return
	var m := hd.minimap
	var c := Vector2(92, 92)
	var k := 86.0 / C.ARENA_R
	var painted: bool = hd.skin != null and hd.skin.minimap(m, c, k)
	var F: Vector2 = gm.terrain.field * k if gm.terrain != null else Vector2.ZERO           # a long map
	if not painted and F != Vector2.ZERO:
		m.draw_rect(Rect2(c - F, F * 2.0).grow(5.0), TokW.LINE)
		m.draw_rect(Rect2(c - F, F * 2.0).grow(2.0), TokW.BG1)
	elif not painted:
		m.draw_circle(c + Vector2(0, 3), 92.0, TokW.LINE)
		m.draw_circle(c, 91.0, TokW.LINE)
		m.draw_circle(c, 88.0, Color(TokW.BG1, 0.96))
	for tm in (0 if painted else 2):
		m.draw_circle(c + gm.home_pos(tm) * k, 170.0 * k, Color(TokW.side(tm, _viewer()), 0.35))
	if gm.rounds != null:
		if gm.rounds.obj.id == "cart":
			var tp := PackedVector2Array()
			for q in gm.rounds.obj.pts:
				tp.append(c + q * k)
			m.draw_polyline(tp, Color(TokW.WARN, 0.8), 2.0)
			for tm in 2:
				m.draw_circle(tp[0] if tm == 0 else tp[tp.size() - 1], 3.5, TokW.side(tm, _viewer()))
			m.draw_circle(c + gm.rounds.obj.pos() * k, 4.0, TokW.WARN)
		if gm.rounds.obj.id == "throne":
			m.draw_circle(c, 5.0, TokW.WARN)
			var dp: Dictionary = gm.rounds.obj.drop
			if not dp.is_empty():
				var at: Vector2 = c + dp["pos"] * k
				var beat: float = 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.008)
				m.draw_arc(at, 9.0 + 3.0 * beat, 0, TAU, 20, Color(TokW.WARN, 1.0 - 0.5 * beat), 2.0)
				m.draw_rect(Rect2(at - Vector2(4, 4), Vector2(8, 8)), TokW.WARN)
		if gm.rounds.obj.id == "zone":
			var oz = gm.rounds.obj
			for z in oz.zones:
				m.draw_arc(c + oz.zone_pos(z) * k, float(oz.zones[z][2]) * k, 0, TAU, 24, Tok.a(TokW.T1, 0.28), 1.5)
			var zc: Color = TokW.WARN if oz.who in [-1, 2] else TokW.side(oz.who, _viewer())
			m.draw_circle(c + oz.pos() * k, oz.radius() * k, Tok.a(zc, 0.65))
			if oz.warned() and fmod(oz.moves_in(), 1.0) > 0.4:
				m.draw_arc(c + oz.zone_pos(oz.next_id()) * k, oz.radius() * k + 1.0, 0, TAU, 24, TokW.WARN, 3.0)
		if gm.rounds.obj.id == "core":
			for tm in ([0, 1] if gm.rounds.obj.progress(0) >= gm.rounds.obj.progress(1) else [1, 0]):
				var sh: float = gm.rounds.obj.progress(tm)
				if sh > 0.01:
					m.draw_circle(c, sqrt(sh) * gm.rounds.obj.radius() * k, Tok.a(TokW.side(tm, _viewer()), 0.85))
		if mv == null:
			m.draw_arc(c + gm.rounds.obj.pos() * k, gm.rounds.obj.radius() * k, 0, TAU, 24, Color(1.8, 1.8, 1.8, 0.9) if gm.rounds.obj.is_open() else Color(0.6, 0.6, 0.8, 0.6), 2.0)
	if gm.terrain != null:
		for b in gm.terrain.brush:
			m.draw_circle(c + b[0] * k, float(b[1]) * k, Color(BRUSH_FILL, 0.5))
		for pl in gm.terrain.circles:
			m.draw_circle(c + pl[0] * k, maxf(2.0, float(pl[1]) * k), Color(0.78, 0.78, 0.74, 0.9) if painted else Color(0.7, 0.75, 1.0, 0.9))
		for rc in gm.terrain.rects:
			m.draw_rect(Rect2(c + rc.position * k, rc.size * k), BREAKS if gm.terrain.breaks.has(rc) else Color(0.78, 0.78, 0.74, 0.9) if painted else Color(0.7, 0.75, 1.0, 0.9))
		for rc in gm.terrain.water:
			m.draw_rect(Rect2(c + rc.position * k, rc.size * k), WATER)
	if gm.rounds != null:
		if mv != null:
			mv.mini(m, c, k)
		for p in gm.rounds.packs:                # 场地道具
			var pp: Vector2 = c + (p["pos"] as Vector2) * k
			m.draw_circle(pp, 5.5, Tok.a(Tok.BG0, 0.9))
			m.draw_circle(pp, 4.0, MatchT.PACK_COL[p["kind"]])
	# opponents out of sight: where they were last seen, fading (longer with the captain's 意识)
	if not hd.bc_watch and gm.player != null:
		var mem: float = float(gm.hands.memory) if gm.hands != null else 4.0
		for h in gm.heroes:
			if h.dead or h.team == _viewer() or _seen(h) or not gm.last_seen.has(h.uid):
				continue
			var ls: Array = gm.last_seen[h.uid]
			var a: float = 1.0 - (gm.t - float(ls[1])) / maxf(mem, 0.1)
			if a <= 0.0:
				continue
			var lp: Vector2 = c + (ls[0] as Vector2) * k
			if gm.hands != null and gm.hands.brush_hint and gm.terrain != null and gm.terrain.brush_at(ls[0]) >= 0:
				m.draw_circle(lp, 9.0, Color(TokW.LOSE, 0.35))
			m.draw_arc(lp, 4.0, 0, TAU, 14, Color(TokW.LOSE, 0.25 + 0.6 * a), 2.0)
	for e in memory_paths():                 # 回合重来: the way they are about to take
		var mp := PackedVector2Array()
		for q in e[0]:
			mp.append(c + q * k)
		if mp.size() > 1:
			m.draw_polyline(mp, TokW.MEMORY, 2.5)
		if not mp.is_empty():
			m.draw_arc(mp[mini(int(GHOST_AT / 0.05), mp.size() - 1)], 5.0, 0, TAU, 14, TokW.MEMORY, 2.0)
	for h in gm.heroes:
		if h.dead or not _seen(h): continue
		var col: Color = h.team_color()
		m.draw_circle(c + h.position * k, 5.0 if h.is_player else 3.5, col)
		if h.is_player:
			m.draw_arc(c + h.position * k, 7.0, 0, TAU, 16, Color.WHITE, 1.5)
	var mk := marked()
	if mk[0] != null and _seen(mk[0]):
		var fp: Vector2 = c + mk[0].position * k
		m.draw_colored_polygon(PackedVector2Array([fp + Vector2(-6, -13), fp + Vector2(6, -13), fp + Vector2(0, -4)]), TokW.LOSE)
	if mk[1] != null:
		var wp: Vector2 = c + mk[1].position * k
		for i in 4:
			m.draw_arc(wp, 9.5, TAU * i / 4.0, TAU * i / 4.0 + 0.9, 6, TokW.SUPPORT, 2.0)
	var vr := Rect2(c + (cam.get_screen_center_position() - Vector2(640, 360) / cam.zoom.x) * k, Vector2(1280, 720) / cam.zoom.x * k).intersection(Rect2(c - Vector2(84, 84), Vector2(168, 168)))
	m.draw_rect(vr, Color(1, 1, 1, 0.35), false, 1.0)

func _draw_overlay() -> void:
	if gm.state == C.S.MENU or gm.state == C.S.SELECT: return
	var o := overlay
	var tick := Time.get_ticks_msec() * 0.001
	if gm.terrain != null:
		_draw_terrain(o, tick)
	for h in gm.heroes:
		if _seen(h):
			h.kit.draw(o)
	var half_view: Vector2 = Vector2(700, 420) / cam.zoom.x
	var view := Rect2(cam.get_screen_center_position() - half_view, half_view * 2.0)
	_draw_bolts(o)
	# heroes: team rings, windup / backswing / cast feedback, bars
	for h in gm.heroes:
		if h.dead or not view.has_point(h.position) or not _seen(h): continue
		_draw_hero(o, h, tick)
	_draw_order_marks(o, view)
	if inp.selected != null and is_instance_valid(inp.selected) and inp.selected != gm.player and not inp.selected.dead:
		o.draw_arc(inp.selected.position, inp.selected.radius + 10.0, 0, TAU, 32, Color(1.0, 0.85, 0.3, 0.9), 2.5)
	if gm.player != null and not gm.player.dead and gm.mode == C.M.ROUNDS:
		_draw_aim(o, gm.player)
	if inp.marker_t > 0.0:
		var mk := inp.marker_t / 0.45
		o.draw_arc(inp.marker_pos, 18.0 * mk + 4.0, 0, TAU, 24, Color(inp.marker_col.r, inp.marker_col.g, inp.marker_col.b, mk), 2.5)

## ground layer, redrawn every frame below the units
func _draw_under() -> void:
	if gm.state == C.S.MENU or gm.state == C.S.SELECT: return
	var o := under
	var tick := Time.get_ticks_msec() * 0.001
	if gm.rounds != null:
		_draw_rounds_overlay(o, tick)
	for h in gm.heroes:
		if _seen(h):
			h.kit.draw_ground(o)
	for h in gm.heroes:
		if not h.dead and _seen(h):
			_draw_base(o, h)
	_draw_memory(o)
	var ward = marked()[1]
	if ward != null and _seen(ward):          # 保护: a dashed mint ring round the feet
		for i in 10:
			var a0: float = TAU * i / 10.0 + tick * 0.8
			o.draw_arc(ward.position, _foot(ward) + 16.0, a0, a0 + TAU / 17.0, 6, TokW.SUPPORT, 5.0)

## hero base: removed 2026-12-03 (the side is read from the health bar). Kept as a hook for the ground layer.
func _draw_base(_o: Node2D, _h) -> void:
	pass

## radius of the ground footprint: never smaller than the sprite, so the base ring shows around it
func _foot(h) -> float:
	return maxf(h.radius + 8.0, 9.0 * Hero.SPRITE_SCALE - 1.0)

## role badge, drawn above the sprite at its lower right corner
func _draw_badge(o: Node2D, h) -> void:
	var pos: Vector2 = h.position
	var r: float = _foot(h)
	var bc: Vector2 = pos + Vector2(r * 0.74, r * 0.74)
	o.draw_rect(Rect2(bc - Vector2(7, 7), Vector2(14, 14)), TokW.BG0)
	match h.role():
		"tank":
			o.draw_colored_polygon(PackedVector2Array([bc + Vector2(-5, -5), bc + Vector2(5, -5), bc + Vector2(5, 1), bc + Vector2(0, 6), bc + Vector2(-5, 1)]), TokW.TANK)
		"support":
			o.draw_rect(Rect2(bc - Vector2(5, 1.5), Vector2(10, 3)), TokW.SUPPORT)
			o.draw_rect(Rect2(bc - Vector2(1.5, 5), Vector2(3, 10)), TokW.SUPPORT)
		_:
			o.draw_line(bc + Vector2(-5, 5), bc + Vector2(5, -5), TokW.CARRY, 3.0)
			o.draw_line(bc + Vector2(-5, 1), bc + Vector2(-1, 5), TokW.CARRY, 2.0)

func _draw_status(o: Node2D, u, top: Vector2, w: float, tick: float) -> void:
	var x := w + 3.0
	if u.charged > 0.0:
		o.draw_texture_rect(gm.TEX["charge"], Rect2(top + Vector2(x, -4), Vector2(14, 14)), false, Color(1.6, 2.2, 2.4))
		x += 16.0
	if u.mark > 0.0:
		o.draw_texture_rect(gm.TEX["mark"], Rect2(top + Vector2(x, -5), Vector2(16, 16)), false, Tok.fx(Color(2.4, 0.6, 0.7), 1.0))
		x += 18.0
	if u.silence > 0.0:
		o.draw_texture_rect(gm.TEX["silence"], Rect2(top + Vector2(x, -6), Vector2(16, 16)), false)
	if u.has_buff("root"):
		o.draw_arc(u.position, u.radius + 6.0, tick * 3.0, tick * 3.0 + TAU * 0.8, 20, Color(1.2, 0.9, 2.4, 0.9), 3.0)
		o.draw_arc(u.position, u.radius + 10.0, -tick * 3.0, -tick * 3.0 + TAU * 0.6, 20, Color(1.0, 0.7, 2.0, 0.7), 2.0)
	if u.has_buff("taunt"):
		o.draw_string(ui_font, u.position + Vector2(-6, -u.radius - 40.0), "!", HORIZONTAL_ALIGNMENT_LEFT, -1, 26, Color(2.6, 0.6, 0.3))
	if u.has_buff("banish"):
		o.draw_circle(u.position, u.radius + 14.0, Color(1.2, 0.9, 2.4, 0.25))
		o.draw_arc(u.position, u.radius + 14.0, tick * 2.0, tick * 2.0 + TAU, 32, Tok.fx(Color(2.0, 1.6, 2.8, 0.9)), 2.0)
	# shields show as the white part of the health bar (no ring round the feet any more); damage reduction stays a faint arc
	if u.has_buff("dr"):
		o.draw_arc(u.position, u.radius + 16.0, 0, TAU, 32, Color(TokW.WARN, 0.3), 1.5)
	if u.stun > 0.0:
		for i in 3:
			var a: float = tick * 6.0 + i * TAU / 3.0
			o.draw_texture_rect(gm.TEX["stun"], Rect2(u.position + Vector2(cos(a) * 16.0 - 9.0, -u.radius - 34.0 + sin(a) * 5.0), Vector2(18, 18)), false)

func _draw_hero(o: Node2D, h, tick: float) -> void:
	var tc: Color = h.team_color()
	var pos: Vector2 = h.position
	var alpha := 1.0 if h.is_player else 0.6
	var fdir := Vector2.from_angle(h.face)
	var nose: Vector2 = pos + fdir * (h.radius + 8.0)
	if h.atk_phase == 1:
		var k: float = clampf(1.0 - h.atk_t / maxf(h.atk_total, 0.01), 0.0, 1.0)
		var wc := Color(tc, 0.95 * alpha)
		o.draw_arc(pos, h.radius + 18.0, -PI / 2.0, -PI / 2.0 + TAU * k, 40, wc, 3.5)
		o.draw_circle(nose, 2.0 + 7.0 * k, Color(wc.r, wc.g, wc.b, (0.35 + 0.6 * k) * alpha))
		if bool(h.def["melee"]):
			var ma: float = h.melee_arc()
			o.draw_arc(pos, h.melee_reach() * (0.6 + 0.4 * k), h.face - ma / 2.0, h.face + ma / 2.0, 24, Color(wc.r, wc.g, wc.b, (0.15 + 0.4 * k) * alpha), 2.0)
	elif h.atk_phase == 2:
		var k2: float = clampf(h.atk_t / maxf(h.atk_bs_total, 0.01), 0.0, 1.0)
		o.draw_arc(pos, h.radius + 18.0, -PI / 2.0, -PI / 2.0 + TAU * k2, 40, Color(0.75, 0.75, 0.85, 0.5 * alpha), 2.0)
	if h.charging != "":
		var chc: Color = Tok.fx(Color(3.0, 2.4, 0.6) if h.charge >= 1.0 else Color(h.def["col"]), 1.0)
		o.draw_arc(pos, h.radius + 22.0, -PI / 2.0, -PI / 2.0 + TAU * h.charge, 40, chc, 4.0)
	if h.casting() and h.cast_t > 0.0:
		var kc: float = clampf(1.0 - h.cast_t / maxf(h.cast_point_total(), 0.01), 0.0, 1.0)
		var cc: Color = Tok.fx(h.def["col"], 1.0)
		o.draw_arc(pos, h.radius + 22.0, -PI / 2.0, -PI / 2.0 + TAU * kc, 40, cc, 4.0)
		o.draw_circle(nose, 3.0 + 9.0 * kc, Color(cc.r, cc.g, cc.b, 0.5 + 0.5 * kc))
		if not h.is_player:
			o.draw_string(ui_font, pos + Vector2(-40, h.radius + 40.0), str(h.sdef[h.cast_skill]["name"]), HORIZONTAL_ALIGNMENT_CENTER, 80, 13, Color(cc.r, cc.g, cc.b, 0.9))
	var rad: Array = h.sp().get("radiance", [])
	if not rad.is_empty():
		o.draw_arc(pos, float(rad[1]), 0, TAU, 96, Color(TokW.AMBER, 0.18), 2.0)
	# bars
	var w := 70.0
	_draw_badge(o, h)
	# above the sprite: legacy art fits the footprint, the taller side-view art (B1) reaches higher
	var head: float = 16.0 * h.spr.scale.y if h.spr.vframes == 2 else 0.0
	var top: Vector2 = pos + Vector2(-w / 2.0, -maxf(_foot(h), head) - 16.0)
	o.draw_rect(Rect2(top - Vector2(1, 1), Vector2(w + 2, 11)), Color(0, 0, 0, 0.8))
	var hc: Color = TokW.hp_side(h.team, _viewer())
	if h.is_player:
		o.draw_rect(Rect2(top - Vector2(2, 2), Vector2(w + 4, 13)), TokW.T1, false, 1.0)
	var hpw: float = w * clampf(h.hp / h.max_hp, 0.0, 1.0)
	o.draw_rect(Rect2(top, Vector2(hpw, 6)), hc)
	if h.barrier > 0.0:
		o.draw_rect(Rect2(top + Vector2(hpw, 0), Vector2(minf(w - hpw + 8.0, w * h.barrier / h.max_hp), 6)), TokW.T1)
	o.draw_rect(Rect2(top + Vector2(0, 7), Vector2(w * clampf(h.mana / h.mana_max, 0.0, 1.0), 2)), Color(0.3, 0.5, 1.2))
	Art.draw_role(o, top + Vector2(-9, 5), 5.0, h.role(), Tok.role_color(h.role()))
	if hd.bc_watch or h.team != _viewer():
		o.draw_string(ui_font, top + Vector2(0, -4), h.display_name(), HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(hc.r, hc.g, hc.b, 0.9))
	_draw_status(o, h, top, w, tick)

# ============================================================ fx helpers
func _burst(pos: Vector2, col: Color, amount := 14, spd := 300.0, life := 0.5, scl := 3.0) -> void:
	var p := CPUParticles2D.new()
	p.one_shot = true
	p.emitting = false
	p.amount = amount
	p.lifetime = life
	p.explosiveness = 1.0
	p.spread = 180.0
	p.gravity = Vector2.ZERO
	p.initial_velocity_min = spd * 0.35
	p.initial_velocity_max = spd
	p.damping_min = spd * 0.9
	p.damping_max = spd * 1.4
	p.scale_amount_min = scl * 1.2
	p.scale_amount_max = scl * 2.4
	p.color = Tok.fx(col)
	p.color_ramp = fade_grad
	p.position = pos
	fx.add_child(p)
	p.emitting = true
	get_tree().create_timer(life + 0.3).timeout.connect(p.queue_free)

func _ring(pos: Vector2, r0: float, r1: float, life: float, col: Color, width: float) -> void:
	var r := Ring.new()
	r.position = pos
	r.r0 = r0
	r.r1 = r1
	r.life = life
	r.col = Tok.fx(col)
	r.width = width * 0.6
	fx.add_child(r)

func _bolt(a: Vector2, b: Vector2, col := Color(2.4, 2.2, 0.8)) -> void:
	var l := Line2D.new()
	l.width = 4.0
	l.default_color = Tok.fx(col)
	var n := 7
	for i in n + 1:
		var p := a.lerp(b, float(i) / n)
		if i > 0 and i < n:
			p += (b - a).orthogonal().normalized() * rng.randf_range(-14, 14)
		l.add_point(p)
	fx.add_child(l)
	var tw := l.create_tween()
	tw.tween_property(l, "modulate:a", 0.0, 0.22)
	tw.tween_callback(l.queue_free)

var _hurt_label: LabelSettings
func _hurt_ls() -> LabelSettings:
	if _hurt_label == null:
		_hurt_label = _ls(20, TokW.LOSE)
	return _hurt_label

func _popup(pos: Vector2, text: String, style := "set", always := true, jitter := 0.0) -> void:
	if popups >= 50:
		return
	if not always and cam.get_screen_center_position().distance_to(pos) > 700.0:
		return
	var ls: LabelSettings = label_set
	match style:
		"big": ls = label_big
		"skill": ls = label_skill
		"skill_tank", "skill_carry", "skill_support": ls = _role_ls(style.substr(6))
		"crit": ls = _crit_ls()
		"hurt": ls = _hurt_ls()
		"chain": ls = _chain_ls()
		"gold": ls = _gold_ls()
		"heal":
			if _heal_label == null:
				_heal_label = _ls(20, Color(0.5, 1.0, 0.5))
			ls = _heal_label
	if jitter > 0.0:
		pos.x += rng.randf_range(-jitter, jitter)
	var l := Label.new()
	l.text = text
	l.label_settings = ls
	l.position = pos - Vector2(20, 10)
	fx.add_child(l)
	popups += 1
	var tw := l.create_tween()
	tw.set_parallel(true)
	tw.tween_property(l, "position:y", pos.y - 50.0, 0.6).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tw.tween_property(l, "modulate:a", 0.0, 0.5).set_delay(0.25)
	tw.chain().tween_callback(_popup_done.bind(l))

func _popup_done(l: Label) -> void:
	popups -= 1
	l.queue_free()

# ============================================================ lifecycle handlers (split from match code)
func _v_world_cleared() -> void:
	says.clear()
	for c in fx.get_children():
		c.queue_free()
	popups = 0

func _v_match_started() -> void:
	popups = 0
	mv = null
	if gm.rounds != null and MODES.has(gm.rounds.obj.id):
		mv = MODES[gm.rounds.obj.id].new()
		mv.setup(self)
	Engine.time_scale = 1.0
	cam_mode = "director"
	follow_i = 0
	_ko_t = 0.0
	cam.position = gm.player.position
	cam.reset_smoothing()
	floor_layer.queue_redraw()

func grid_pulse(v: float) -> void:
	grid.pulse = v

# ============================================================ world nodes & per-frame presentation
## nodes drawn below the match units (grid, arena floor)
func build_below(world: Node2D) -> void:
	rng.randomize()
	grid = Grid.new()
	world.add_child(grid)
	floor_layer = Node2D.new()
	world.add_child(floor_layer)
	floor_layer.draw.connect(_draw_floor)
	under = Node2D.new()
	world.add_child(under)
	under.draw.connect(_draw_under)

## nodes drawn above the match units (effects, overlay, camera)
func build_above(world: Node2D) -> void:
	fx = Node2D.new()
	world.add_child(fx)
	overlay = Node2D.new()
	world.add_child(overlay)
	overlay.draw.connect(_draw_overlay)
	cam = Camera2D.new()
	cam.position_smoothing_enabled = true
	cam.position_smoothing_speed = 6.0
	world.add_child(cam)
	cam.make_current()

## background animation while a menu is open
func menu_frame(delta: float) -> void:
	grid.cam_pos += Vector2(40, 20) * delta
	cam.position = grid.cam_pos
	grid.pulse = 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.002)
	grid.queue_redraw()

## camera, shake and redraws after the simulation stepped
## which team the screen shows the world for (the player's; team 0 when spectating)
func _viewer() -> int:
	return gm.player.team if gm.player != null else 0

## brush: enemies the viewer's team can't see are not drawn at all
func _seen(h) -> bool:
	return gm.visible_to(h, _viewer())

func frame(delta: float) -> void:
	if gm.terrain != null:
		var vt := _viewer()
		for h in gm.heroes:
			var vis: bool = gm.visible_to(h, vt)
			h.visible = vis and not h.dead
			# own heroes hiding in brush are drawn translucent
			h.modulate.a = 0.55 if (h.team == vt and not h.dead and gm.terrain.brush_at(h.position) >= 0) else 1.0
	_update_camera(delta)
	for h in gm.heroes:
		h.fit_pixels(cam_tier)
	cam.offset = Vector2(rng.randf_range(-1, 1), rng.randf_range(-1, 1)) * (gm.shake if FxPrefs.shake else 0.0)
	grid.cam_pos = cam.get_screen_center_position()
	grid.half = Vector2(1000, 640) / cam.zoom.x
	grid.pulse = maxf(0.0, grid.pulse - delta * 1.5)
	grid.queue_redraw()
	overlay.queue_redraw()
	under.queue_redraw()
	hd.minimap.queue_redraw()

# ============================================================ round mode drawing
# brush is a dark, unlit green: it must never compete with healing (mint) or the side colours
const BREAKS := Color("#ff9a3c")         # a wall an ultimate can smash
const WATER := Color("#3f8fb0")
const BRUSH_FILL := Color("#1F4A36")
const BRUSH_EDGE := Color("#3F7F5C")

func _draw_rounds_floor() -> void:
	var o := floor_layer
	if gm.terrain != null and gm.terrain.field != Vector2.ZERO:
		var box := Rect2(-gm.terrain.field, gm.terrain.field * 2.0)
		o.draw_rect(box, Tok.a(TokW.BG0, 0.7))
		o.draw_rect(box, TokW.LINE, false, 6.0)
		for rc in gm.terrain.water:
			o.draw_rect(rc, WATER.darkened(0.5))
			o.draw_rect(rc, WATER, false, 3.0)
	else:
		o.draw_circle(Vector2.ZERO, C.ARENA_R, Tok.a(TokW.BG0, 0.7))
		o.draw_arc(Vector2.ZERO, C.ARENA_R, 0, TAU, 160, TokW.LINE, 6.0)
		o.draw_arc(Vector2.ZERO, C.ARENA_R + 14.0, 0, TAU, 160, Tok.a(TokW.LINE, 0.5), 2.0)
	if gm.terrain != null:
		# shadows of the obstacles on the floor (the solid blocks are drawn in the overlay)
		for pl in gm.terrain.circles:
			o.draw_circle(pl[0] + Vector2(10, 14), float(pl[1]), Color(0, 0, 0, 0.45))
		for rc in gm.terrain.rects:
			o.draw_rect(Rect2(rc.position + Vector2(10, 14), rc.size), Color(0, 0, 0, 0.45))
	for tm in 2:
		var hp := gm.home_pos(tm)
		var c: Color = TokW.side(tm, _viewer())
		o.draw_circle(hp, 170.0, Color(c, 0.10))
		o.draw_arc(hp, 170.0, 0, TAU, 64, Color(c, 0.35), 2.0)
		o.draw_arc(hp, 40.0, 0, TAU, 32, Color(c, 0.8), 3.0)

## the core: locked (grey) / open (pulsing) with each team's capture arc; spawn walls during the buy phase
func _draw_terrain(o: Node2D, tick: float) -> void:
	var t = gm.terrain
	# brush: soft green patches with swaying blade strokes (drawn over units, so hiding reads clearly)
	for i in t.brush.size():
		var bc: Vector2 = t.brush[i][0]
		var br: float = t.brush[i][1]
		o.draw_circle(bc, br, Color(BRUSH_FILL, 0.45))
		o.draw_arc(bc, br, 0, TAU, 48, Color(BRUSH_EDGE, 0.6), 2.0)
		var n := int(br / 9.0)
		for k in n:
			var a := TAU * k / float(n) + float(i) * 0.7
			var rr: float = br * (0.25 + 0.7 * fmod(k * 0.618, 1.0))
			var base := bc + Vector2.from_angle(a) * rr
			var sway := sin(tick * 1.8 + k * 1.3) * 3.0
			o.draw_line(base, base + Vector2(sway, -14.0), Color(BRUSH_EDGE, 0.5), 2.0)
	# pillars and walls: solid blocks with a neon rim
	for pl in t.circles:
		o.draw_circle(pl[0], float(pl[1]), TokW.BG1)
		o.draw_circle(pl[0], float(pl[1]) * 0.6, TokW.BG2)
		o.draw_arc(pl[0], float(pl[1]), 0, TAU, 48, TokW.T3, 3.0)
	for rc in t.rects:
		o.draw_rect(rc, TokW.BG1)
		o.draw_rect((rc as Rect2).grow(-10.0), TokW.BG2)
		o.draw_rect(rc, BREAKS if t.breaks.has(rc) else TokW.T3, false, 3.0)

## 推车: the track, the gates and the cart (classic view)
func _draw_cart2(o: Node2D, ob) -> void:
	o.draw_polyline(PackedVector2Array(ob.pts), Color(TokW.T3, 0.7), 10.0)
	for tm in 2:
		var e: float = -ob.length if tm == 0 else ob.length
		var n: Vector2 = (ob.point(e) - ob.point(e * 0.98)).normalized().orthogonal()
		o.draw_line(ob.point(e) - n * 90.0, ob.point(e) + n * 90.0, TokW.side(tm, _viewer()), 8.0)
	var c: Color = TokW.WARN if ob.pushing in [-1, 2] else TokW.side(ob.pushing, _viewer())
	o.draw_set_transform(ob.pos(), ob.heading().angle())
	o.draw_rect(Rect2(-70, -42, 140, 84), TokW.BG1)
	o.draw_rect(Rect2(-60, -34, 120, 68), c)
	o.draw_rect(Rect2(-70, -42, 140, 84), TokW.T1, false, 3.0)
	o.draw_set_transform(Vector2.ZERO)

## 乱战: the throne, the crown and the crate (classic view)
func _draw_throne2(o: Node2D, ob, tick: float) -> void:
	o.draw_rect(Rect2(-46, -46, 92, 92), TokW.BG1)
	o.draw_rect(Rect2(-30, -40, 60, 50), TokW.CARRY)
	o.draw_rect(Rect2(-40, -6, 80, 40), TokW.WARN)
	o.draw_rect(Rect2(-46, -46, 92, 92), TokW.WARN, false, 4.0)
	if ob.crown != null and not ob.crown.dead and _seen(ob.crown):
		var q: Vector2 = ob.crown.position + Vector2(0, -78 + sin(tick * 3.0) * 3.0)
		o.draw_colored_polygon(PackedVector2Array([q + Vector2(-22, 10), q + Vector2(-24, -12), q + Vector2(-10, -2), q + Vector2(0, -18), q + Vector2(10, -2), q + Vector2(24, -12), q + Vector2(22, 10)]), TokW.WARN)
	if not ob.drop.is_empty():
		var p: Vector2 = ob.drop["pos"]
		var k: float = clampf(float(ob.drop["t"]) / ob.DROP_FALL, 0.0, 1.0)
		o.draw_circle(p, ob.DROP_R, Color(TokW.WARN, 0.12))
		o.draw_arc(p, ob.DROP_R, -PI / 2, -PI / 2 + TAU * k, 48, TokW.WARN, 4.0)
		if ob.drop_landed():
			o.draw_rect(Rect2(p - Vector2(24, 24), Vector2(48, 48)), TokW.WARN)
			o.draw_rect(Rect2(p - Vector2(24, 24), Vector2(48, 48)), TokW.BG0, false, 4.0)

func _draw_rounds_overlay(o: Node2D, tick: float) -> void:
	for p in gm.rounds.packs:
		o.draw_circle(p["pos"], 26.0, Tok.a(MatchT.PACK_COL[p["kind"]], 0.9))
		o.draw_arc(p["pos"], gm.rounds.PACK_R, 0, TAU, 40, MatchT.PACK_COL[p["kind"]], 3.0)
	var r = gm.rounds
	if not r.orb.is_empty():
		var ok: float = clampf(float(r.orb["t"]) / r.ORB_WARN, 0.0, 1.0)
		var oc: Color = TokW.side(int(r.orb["team"]), _viewer())
		o.draw_circle(r.orb["pos"], r.ORB_R, Color(oc, 0.15))
		o.draw_arc(r.orb["pos"], r.ORB_R, -PI / 2, -PI / 2 + TAU * ok, 40, oc, 4.0)
		o.draw_circle(r.orb["pos"], 20.0 * (0.4 + 0.6 * ok) + 2.0 * sin(tick * 6.0), TokW.WARN)
	if r.phase == "buy":
		for tm in 2:
			o.draw_arc(gm.home_pos(tm), r.SPAWN_R, 0, TAU, 64, Color(TokW.side(tm, _viewer()), 0.8), 3.0)
	if mv != null:
		mv.flat(o, tick)
		return
	var p: Vector2 = r.obj.pos()
	var rad: float = r.obj.radius()
	if r.obj.id == "cart":
		_draw_cart2(o, r.obj)
	if r.obj.id == "throne":
		_draw_throne2(o, r.obj, tick)
	if r.obj.id == "zone":
		for z in r.obj.zones:
			o.draw_arc(r.obj.zone_pos(z), float(r.obj.zones[z][2]), 0, TAU, 64, Tok.a(TokW.T3, 0.5), 2.0)
		if r.obj.who in [0, 1]:
			o.draw_circle(p, rad, Tok.a(TokW.side(r.obj.who, _viewer()), 0.16))
		if r.obj.warned():
			o.draw_arc(r.obj.zone_pos(r.obj.next_id()), rad, -PI / 2, -PI / 2 + TAU * (1.0 - r.obj.moves_in() / r.obj.WARN), 64, TokW.WARN, 6.0)
	if r.obj.is_open():
		var pulse := 0.5 + 0.5 * sin(tick * 4.0)
		o.draw_circle(p, rad, Color(TokW.T1, 0.06 + 0.04 * pulse))
		o.draw_arc(p, rad, 0, TAU, 96, Color(TokW.T1, 0.7 + 0.3 * pulse), 3.0)
	else:
		o.draw_circle(p, rad, Color(0.3, 0.3, 0.45, 0.08))
		for i in 24:
			var a0 := TAU * i / 24.0
			o.draw_arc(p, rad, a0, a0 + TAU / 48.0, 4, Color(0.6, 0.6, 0.9, 0.6), 2.0)
		if r.phase == "live":
			var k: float = clampf(r.phase_t / r.obj.unlock_time(), 0.0, 1.0)
			o.draw_arc(p, rad * 0.35, -PI / 2, -PI / 2 + TAU * k, 48, Color(1.6, 1.6, 2.2, 0.8), 4.0)
	for tm in 2:
		var cap: float = r.obj.progress(tm)
		if cap > 0.0:
			var col: Color = TokW.side(tm, _viewer())
			o.draw_arc(p, rad + 10.0 + tm * 9.0, -PI / 2, -PI / 2 + TAU * cap, 96, col, 6.0)

