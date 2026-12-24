class_name Art
extends RefCounted
## Pictures rendered from the 3D models (tools/render_art.sh): heroes, skills, items, runes, status marks.
## Everything the UI shows of a hero goes through here, so one restyle changes every screen.

static var _c := {}

static func tex(path: String) -> Texture2D:
	if not _c.has(path):
		_c[path] = load(path) if ResourceLoader.exists(path) else null
	return _c[path]

## the hero's bust (small frames) or whole figure (large ones)
static func hero(hid: String, full := false) -> Texture2D:
	return tex("res://art/toy/%s_%s.png" % ["full" if full else "hero", hid])

static func status(id: String) -> Texture2D:
	return tex("res://art/toy/status_%s.png" % id)

## the match texture table: skill and item icons replaced by the rendered ones (same keys, so no screen has to know)
static func patch(TEX: Dictionary, heroes: Dictionary, items: Array) -> void:
	for hid in heroes:
		var icons: Dictionary = (heroes[hid] as Dictionary).get("icons", {})
		for slot in icons:
			var t := tex("res://art/toy/skill_%s_%s.png" % [hid, slot])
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
