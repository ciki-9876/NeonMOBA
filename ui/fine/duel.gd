extends RefCounted
## What the two pages of a duel share (ui/fine/draft.gd 禁选, ui/fine/versus.gd 对阵): the stage with the torn wall, the plates of both clubs
## at the top, and the card of slanted metal all their pictures sit in. This is the sample for the finish of the interface (docs/design/界面质感样例.md):
##   material   every card is one shader (tile.gdshader): grain, light from above, a polish that follows the mouse, a rim
##   motion     a card never jumps: its numbers run to where they should be (Card.to); what is decided hits hard and settles (Card.strike)
##   answer     under the mouse it lifts, chosen it carries running light, decided it flashes, the stage shakes, the seam in the wall flares up
const S3 := preload("res://ui/fine/stage3.gd")
const P := preload("res://ui/fine/parts.gd")
const M := preload("res://ui/fine/motion.gd")
const Hud := preload("res://ui/fine/hud_skin.gd")
const DUEL := preload("res://ui/fine/duel.gdshader")
const TILE := preload("res://ui/fine/tile.gdshader")
const Rig := preload("res://toy/rig.gd")
const Series = preload("res://game/league/series.gd")
const World = preload("res://game/league/world.gd")
const Draft = preload("res://game/league/draft.gd")
const Profiles = preload("res://game/profiles.gd")
const Cast = preload("res://game/league/cast_db.gd")
const HeroesDB = preload("res://heroes_db.gd")
const W := 1280.0
const H := 720.0

class Card extends ColorRect:
	var m := ShaderMaterial.new()
	var now := {}
	var goal := {}                 # what still moves: name -> [target, speed]
	var lift := 0.0                # pixels it stands up
	var lift_to := 0.0
	var home := Vector2.ZERO
	var kick := 0.0                # 1 -> 0: it was struck
	func _init(r: Rect2, slant := 12.0, tint := Color("9a9ca8")) -> void:
		m.shader = TILE
		material = m
		position = r.position
		home = r.position
		size = r.size
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		m.set_shader_parameter("size", r.size)
		m.set_shader_parameter("slant", slant)
		m.set_shader_parameter("tint", tint)
		m.set_shader_parameter("accent", P.FLAME)
		m.set_shader_parameter("base", Color(P.s("plate").lightened(0.02), 0.97))
		pivot_offset = r.size * 0.5
	func put(k: String, v) -> Card:
		goal.erase(k)
		if v is float or v is int:
			now[k] = float(v)
		m.set_shader_parameter(k, v)
		return self
	func to(k: String, v: float, speed := 14.0) -> Card:
		if not M.ok():
			return put(k, v)
		goal[k] = [v, speed]
		return self
	func strike() -> void:
		put("hit", 1.0)
		to("hit", 0.0, 5.0)
		kick = 1.0
	func image(t: Texture2D, r: Rect2) -> Card:
		m.set_shader_parameter("tex", t)
		m.set_shader_parameter("pic", Vector4(r.position.x, r.position.y, r.size.x, r.size.y))
		return put("pic_on", 1.0 if t != null else 0.0)
	func step(d: float, t: float) -> void:
		for k in goal.keys():
			var g: Array = goal[k]
			var v: float = lerpf(float(now.get(k, 0.0)), g[0], 1.0 - exp(-float(g[1]) * d))
			if absf(v - float(g[0])) < 0.004:
				v = g[0]
				goal.erase(k)
			now[k] = v
			m.set_shader_parameter(k, v)
		lift = lerpf(lift, lift_to, 1.0 - exp(-16.0 * d))
		kick = maxf(0.0, kick - d * 3.2)
		position = home - Vector2(0, lift)
		scale = Vector2.ONE * (1.0 + 0.16 * kick * kick * cos(kick * 9.0))
		m.set_shader_parameter("t", t)
		m.set_shader_parameter("mouse", get_local_mouse_position())

var bc                           # ui/broadcast.gd
var root: Control
var stage: S3
var cards: Array = []
var tt := 0.0
var blaze := 0.0
var lean := 0.0
var lean_to := 0.0
var key := ""                    # series and map this page was built for
var asked := {}                  # models that are being read in the background

func alive() -> bool:
	return root != null and is_instance_valid(root)

func close() -> void:
	if alive():
		root.visible = false
		root.queue_free()
	root = null
	if stage != null and is_instance_valid(stage):
		stage.queue_free()
	stage = null
	cards = []
	key = ""

func hide() -> void:
	if alive():
		root.visible = false
		stage.render_target_update_mode = SubViewport.UPDATE_DISABLED

func seen() -> bool:
	return alive() and root.is_visible_in_tree()

func _base() -> void:
	root = Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	bc.root.add_child(root)
	bc.root.move_child(root, 1)
	stage = S3.new()
	bc.root.add_child(stage)
	var k: float = clampf(bc.root.get_viewport().get_screen_transform().get_scale().y, 1.0, 1.5) if bc.root.is_inside_tree() else 1.0
	stage.size = Vector2i(int(W * k), int(H * k))
	stage.dress(P.skin()["team"])
	stage.wall_m.shader = DUEL
	stage.wall_m.set_shader_parameter("deep", Color("060608"))
	stage.wall_m.set_shader_parameter("mid", Color("34353d"))
	stage.wall_m.set_shader_parameter("col_a", bc.scol(0))
	stage.wall_m.set_shader_parameter("col_b", bc.scol(1))
	stage.wall_m.set_shader_parameter("hot", P.FLAME)
	stage.wall_m.set_shader_parameter("day", 1.0 if bool(P.skin()["light"]) else 0.0)
	stage.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	var pic := TextureRect.new()
	pic.texture = stage.get_texture()
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode = TextureRect.STRETCH_SCALE
	pic.set_anchors_preset(Control.PRESET_FULL_RECT)
	pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(pic)
	var vm := ShaderMaterial.new()                     # the edges fall into the dark, so that words can stand there
	vm.shader = Shader.new()
	vm.shader.code = "shader_type canvas_item; uniform vec3 n : source_color = vec3(0.02); void fragment() { vec3 c = texture(TEXTURE, UV).rgb; float k = smoothstep(0.66, 0.98, UV.y) * 0.88; k = max(k, smoothstep(0.20, 0.0, UV.y) * 0.75); COLOR = vec4(mix(c, n, k), 1.0); }"
	vm.set_shader_parameter("n", P.skin()["team"]["vig"])
	pic.material = vm

func card(r: Rect2, slant := 12.0, tint := Color("9a9ca8"), parent: Node = root) -> Card:
	var c := Card.new(r, slant, tint)
	parent.add_child(c)
	cards.append(c)
	return c

func step(d: float) -> void:
	if not seen():
		return
	tt += d
	stage.step(d)
	blaze = maxf(0.0, blaze - d * 1.7)
	lean = lerpf(lean, lean_to, 1.0 - exp(-3.2 * d))
	stage.wall_m.set_shader_parameter("blaze", blaze * blaze)
	stage.wall_m.set_shader_parameter("lean", lean)
	for c in cards:
		if is_instance_valid(c):
			c.step(d, tt)

## something was decided: how hard, where on the screen the sparks fly
func thump(v: float, at := Vector2.INF, col := Color.TRANSPARENT, big := true) -> void:
	blaze = maxf(blaze, v)
	if stage != null and M.ok():
		stage.hit(v)
	var feel = bc.lg.hd.app.feel if bc.lg.hd.app != null else null
	if feel != null and at != Vector2.INF:
		feel.burst(at, big, col)

func snd(n: String, pitch := 1.0, vol := 0.0, after := 0.0) -> void:
	if not M.ok() or bc.lg.gm == null or bc.lg.gm.vw == null:
		return
	if after > 0.0:
		var id := root.get_instance_id()
		root.get_tree().create_timer(after).timeout.connect(func() -> void:
			if is_instance_id_valid(id):
				snd(n, pitch, vol))
		return
	bc.lg.gm.sfx_origin = Vector2.INF
	bc.lg.gm.vw.sfx(n, pitch, vol, 0.03)

static func tint_of(hid: String) -> Color:
	var c: Color = HeroesDB.HEROES.get(hid, {}).get("col", Color("9a9ca8"))
	return c / maxf(1.0, maxf(c.r, maxf(c.g, c.b))) * Color(1, 1, 1, 1)

## how well somebody plays a hero: 0 .. 3 (Profiles.STAGES)
static func mastery(p: Dictionary, hid: String) -> int:
	if p.is_empty():
		return 0
	return Profiles.STAGES.find(Profiles.stage(p, hid))

# ============================================================ the plates of both clubs
var hd: P.Paint
func _head(s: Dictionary) -> void:
	hd = P.Paint.new(func(c: Control) -> void: _paint_head(c, s), true)
	hd.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(hd)
	for side in 2:
		var right: bool = side == 1
		var tid: String = Series.tid(s, side)
		var box := Control.new()
		box.mouse_filter = Control.MOUSE_FILTER_IGNORE
		root.add_child(box)
		var al := HORIZONTAL_ALIGNMENT_RIGHT if right else HORIZONTAL_ALIGNMENT_LEFT
		P.text(box, bc.lg._tname(tid), 30, P.PALE, Vector2(W - 62 - 230, 4) if right else Vector2(28, 4), 230, al, true)
		P.text(box, str(int(s["score"][side])), 44, P.PALE, Vector2(W - 338 - 60, -4) if right else Vector2(338, -4), 60, HORIZONTAL_ALIGNMENT_CENTER, true)
		M.slide(box, 0, Vector2(80 if right else -80, 0))

func _paint_head(c: Control, s: Dictionary) -> void:
	var need: int = int(s.get("best_of", 3)) / 2 + 1
	for side in 2:
		var col: Color = bc.scol(side)
		var f := func(x: float, y: float) -> Vector2: return Vector2(x if side == 0 else W - x, y)
		var u: float = 1.0 - pow(1.0 - clampf(hd.t / 0.4, 0.0, 1.0), 3.0) if M.ok() else 1.0
		var x1: float = 420.0 * u
		var sl: float = 22.0 * (1.0 if side == 0 else -1.0)            # everything slants the same way: /
		var pts := PackedVector2Array([f.call(0, 0), f.call(x1 + maxf(sl, 0.0), 0), f.call(x1 + maxf(-sl, 0.0), 60), f.call(0, 60)])
		c.draw_polygon(pts, P.band(col))
		c.draw_line(f.call(0, 60), f.call(x1 + maxf(-sl, 0.0), 60), col, 3.0, true)
		c.draw_line(f.call(0, 1), f.call(x1 + maxf(sl, 0.0), 1), Color(1, 1, 1, 0.16), 1.5, true)
		for i in need:
			var x: float = 31.0 + i * 25.0 + (34.0 if side == 1 else 0.0)
			var on: bool = i < int(s["score"][side])
			var a: Vector2 = f.call(x, 45)
			var q := Rect2(a - Vector2(0 if side == 0 else 20, 0), Vector2(20, 7))
			Hud.slab(c, q, P.FLAME if on else Color(1, 1, 1, 0.16), 0.5)

## models are read while the page is already on: nobody waits for them
func ask(hid: String) -> void:
	if asked.has(hid) or not Rig.has(hid) or not M.ok():
		return
	var l: Array = []
	for f in [".glb", "_col.png", "_mask.png", "_eyes.png"]:
		l.append(Rig.DIR + hid + f)
		ResourceLoader.load_threaded_request(l[-1])
	asked[hid] = l

func there(hid: String) -> bool:
	if not asked.has(hid):
		return true
	for p in asked[hid]:
		if not p is String:
			return true
		if ResourceLoader.load_threaded_get_status(p) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			return false
	return true

func fetch(hid: String) -> void:
	if asked.has(hid) and (asked[hid] as Array).size() > 0 and asked[hid][0] is String:
		asked[hid] = (asked[hid] as Array).map(func(p): return ResourceLoader.load_threaded_get(p) if ResourceLoader.load_threaded_get_status(p) == ResourceLoader.THREAD_LOAD_LOADED else load(p))
