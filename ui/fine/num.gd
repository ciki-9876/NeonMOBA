extends RefCounted
## Numbers and short shouts of the new look: thick outline, a lighter upper half, drawn from the middle at any scale.
static var font: Font
static func face() -> Font:
	if font == null:
		var f := FontVariation.new()
		f.base_font = Tok.pixel
		font = f
	return font

static func draw(o: CanvasItem, at: Vector2, text: String, size: int, col: Color, al := 1.0, sc := 1.0) -> void:
	var f := face()
	var w: float = f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	o.draw_set_transform(at, 0.0, Vector2.ONE * sc)
	var p := Vector2(-w * 0.5, size * 0.35)
	o.draw_string_outline(f, p + Vector2(0, 2), text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, 9, Color(0.07, 0.04, 0.16, 0.95 * al))
	o.draw_string(f, p + Vector2(0, 1.5), text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, Color(col.darkened(0.22), al))
	o.draw_string(f, p, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, Color(col.lightened(0.12), al))
	o.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
