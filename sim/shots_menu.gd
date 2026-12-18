extends SceneTree
## Screenshots of the main menu and its pages: /tmp/menu_<name>.png
##   xvfb-run -a -s "-screen 0 1280x720x24" godot --rendering-driver opengl3 --path . --script res://sim/shots_menu.gd
const Meta = preload("res://game/league/meta.gd")
const Season = preload("res://game/league/season.gd")
const World = preload("res://game/league/world.gd")
const Save = preload("res://game/save.gd")
var main: Node
var f := 0

func _initialize() -> void:
	GameSettings.path = "user://settings_shots.cfg"
	Meta.path = "user://meta_mshots.sav"
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Meta.path))
	load("res://game/save.gd").delete()
	main = load("res://main.tscn").instantiate()
	root.add_child(main)

func snap(n: String) -> void:
	root.get_texture().get_image().save_png("/tmp/menu_%s.png" % n)
	print("shot ", n)

func _process(_d: float) -> bool:
	f += 1
	var m = main.mnu
	match f:
		8: snap("main_nosave")
		10: m.open_page("codex"); m.codex._pick_hero("drift")
		14: snap("codex_hero")
		16: m.codex.show_tab("item")
		20: snap("codex_item")
		22: m.codex.show_tab("map")
		26: snap("codex_map")
		28: m.codex.show_tab("ending")
		32: snap("codex_ending")
		34: m._show_menu(); m.open_page("settings")
		38: snap("settings")
		40: m._show_menu(); m.open_page("help")
		44: snap("help")
		46: m._show_menu()
		50: m.main_menu._new_game()
		54: snap("main_new")
		56:
			# D44 / D45: a career on disk (autosave + slot 2), people met, then the new pages
			var w: Dictionary = World.build_fixed(31, "", false)
			var sn: Dictionary = Season.create(31, {"pick": str(World.pick_options(w)[0]), "prologue": false, "meta": [], "career_id": "shots"})
			for i in 3:
				Season.quick_rest(sn, false)
				Season.advance(sn)
			Save.save_season(sn)
			Save.save_season(sn, "2")
			var arch := Meta.empty()
			Meta.note_people(arch, sn)
			Meta.save_archive(arch)
			m._show_menu()
		60: snap("main_save")
		62: m.open_page("slots")
		66: snap("slots")
		68: m._show_menu(); m.open_page("codex"); m.codex.show_tab("people")
		72: snap("codex_people")
		74: m._show_menu(); m.slots_page._on_load("2")
		80: main.lg._open_save_popup()
		84: snap("save_popup")
		86:
			Save.delete("2")
			Save.delete()
			return true
	return false
