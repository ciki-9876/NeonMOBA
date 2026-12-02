extends SceneTree
## Regenerates ui/kit/neon.tres from ui/kit/tok.gd + ui/kit/ui_theme.gd:
##   godot --headless --path . --script res://tools/gen_theme.gd
## Needs the fonts imported first (godot --headless --import).

func _init() -> void:
	var sans: Font = load(UITheme.SANS_PATH) as Font
	var pixel: Font = load(UITheme.PIXEL_PATH) as Font
	if sans == null or pixel == null:
		push_error("fonts not imported yet: run godot --headless --import first")
		quit(1)
		return
	var th := UITheme.build(sans, pixel)
	var err := ResourceSaver.save(th, "res://ui/kit/neon.tres")
	print("saved neon.tres err=", err)
	quit(0 if err == OK else 1)
