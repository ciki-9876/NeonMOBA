class_name Art
extends RefCounted
## Pictures rendered from the 3D models (tools/render_art.sh): heroes, skills, items, runes, status marks.
## Everything the UI shows of a hero goes through here, so one restyle changes every screen.

static var _c := {}

## shown where a picture has not been made yet (a new hero or map), so that the screen still works; sim/test_growth.gd names what is missing
const MISSING := "res://art/ui/missing.png"

static func tex(path: String) -> Texture2D:
	if not _c.has(path):
		_c[path] = load(path) if ResourceLoader.exists(path) else null
	return _c[path]

## the hero's bust (small frames) or whole figure (large ones), from the models of the look that is on (tools/render_faces.gd)
static func hero_path(hid: String, full := false) -> String:
	if GameSettings.fine_art:
		var p := "res://art/ui/%s_%s.png" % ["full" if full else "face", hid]
		if ResourceLoader.exists(p):
			return p
	var t := "res://art/toy/%s_%s.png" % ["full" if full else "hero", hid]
	return t if ResourceLoader.exists(t) else MISSING

## only the head, for small places (a health bar, a list, the feed of knock-outs); where there is none, the portrait
static func head(hid: String) -> Texture2D:
	var p := "res://art/ui/head_%s.png" % hid
	return tex(p) if ResourceLoader.exists(p) else hero(hid)

static func hero(hid: String, full := false) -> Texture2D:
	return tex(hero_path(hid, full))

## the map seen from above, in the look that is on
static func map(mid: String) -> Texture2D:
	var t := tex("res://art/toy/map_fine_%s.png" % mid) if GameSettings.fine_art else null
	if t == null:
		t = tex("res://art/toy/map_%s.png" % mid)
	return t if t != null else tex(MISSING)

static func status(id: String) -> Texture2D:
	return tex("res://art/toy/status_%s.png" % id)

static func skill_path(hid: String, slot: String) -> String:
	var p := "res://art/ui/skill_%s_%s.png" % [hid, slot]
	return p if GameSettings.fine_art and ResourceLoader.exists(p) else "res://art/toy/skill_%s_%s.png" % [hid, slot]

## the match texture table: skill and item icons replaced by the rendered ones (same keys, so no screen has to know)
static func patch(TEX: Dictionary, heroes: Dictionary, items: Array) -> void:
	for hid in heroes:
		var icons: Dictionary = (heroes[hid] as Dictionary).get("icons", {})
		for slot in icons:
			var t := tex(skill_path(hid, slot))
			if t != null:
				TEX[str(icons[slot])] = t
	for id in items:
		var t2 := tex("res://art/toy/item_%s.png" % id)
		if t2 != null:
			TEX["it_" + str(id)] = t2

## role sign on the small round badge of a health bar: tank = shield, carry = blade, support = cross
static func draw_role(ci: CanvasItem, c: Vector2, r: float, role: String, col: Color) -> void:
	match role:
		"tank":
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(-r, -r * 0.8), c + Vector2(r, -r * 0.8), c + Vector2(r, r * 0.15), c + Vector2(0, r * 1.05), c + Vector2(-r, r * 0.15)]), col)
		"support":
			ci.draw_rect(Rect2(c - Vector2(r * 0.33, r), Vector2(r * 0.66, r * 2.0)), col)
			ci.draw_rect(Rect2(c - Vector2(r, r * 0.33), Vector2(r * 2.0, r * 0.66)), col)
		_:
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(0, -r * 1.15), c + Vector2(r * 0.62, 0), c + Vector2(0, r * 1.15), c + Vector2(-r * 0.62, 0)]), col)

static var _rm := {}

## cuts a square picture to rounded corners, to sit inside a frame. share = corner radius / side of the picture
static func round_off(t: CanvasItem, share: float) -> void:
	var k: int = clampi(int(round(share * 100.0)), 1, 50)
	if not _rm.has(k):
		var m := ShaderMaterial.new()
		m.shader = preload("res://ui/kit/round.gdshader")
		m.set_shader_parameter("r", k / 100.0)
		_rm[k] = m
	t.material = _rm[k]

## the same for a picture painted inside a _draw call (rad in pixels; rad >= half the side = a disc)
static func draw_round(ci: CanvasItem, t: Texture2D, r: Rect2, rad: float, col := Color.WHITE) -> void:
	rad = minf(rad, minf(r.size.x, r.size.y) * 0.5)
	var pts := PackedVector2Array()
	var uv := PackedVector2Array()
	for q in 4:
		var c := Vector2(r.end.x - rad if q == 0 or q == 3 else r.position.x + rad, r.end.y - rad if q < 2 else r.position.y + rad)
		for i in 7:
			var p := c + Vector2.from_angle(PI * 0.5 * (q + i / 6.0)) * rad
			pts.append(p)
			uv.append((p - r.position) / r.size)
	ci.draw_polygon(pts, PackedColorArray([col]), uv, t)

## a picture box; the texture keeps its shape
static func rect(t: Texture2D, size: Vector2) -> TextureRect:
	var r := TextureRect.new()
	r.texture = t
	r.custom_minimum_size = size
	r.size = size
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	r.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r
