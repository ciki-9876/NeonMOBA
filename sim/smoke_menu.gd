extends SceneTree
## UI smoke test of the main menu: the list with and without a save, a broken save, 开始新游戏 keeping the old save until the pick,
## 记忆空间 in and out, the pages (图鉴 with all 18 heroes, 设置, 帮助) and the settings file.
## Any SCRIPT ERROR is a bug.  godot --headless --fixed-fps 60 --script res://sim/smoke_menu.gd
const C = preload("res://game/consts.gd")
const Save = preload("res://game/save.gd")
const Season = preload("res://game/league/season.gd")
const World = preload("res://game/league/world.gd")
const Meta = preload("res://game/league/meta.gd")
const HeroesDB = preload("res://heroes_db.gd")
var main: Node
var f := 0
var fails := 0
var seed_pick := ""

func _initialize() -> void:
	GameSettings.path = "user://settings_smoke.cfg"
	DirAccess.remove_absolute(ProjectSettings.globalize_path(GameSettings.path))
	Meta.path = "user://meta_menu_smoke.sav"
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Meta.path))
	Save.delete()
	main = load("res://main.tscn").instantiate()
	root.add_child(main)

func check(name: String, ok: bool, info := "") -> void:
	print(("PASS " if ok else "FAIL ") + name + ("" if info == "" else "  (" + info + ")"))
	if not ok:
		fails += 1

func key(k: Key) -> void:
	for pressed in [true, false]:
		var ev := InputEventKey.new()
		ev.keycode = k
		ev.physical_keycode = k
		ev.pressed = pressed
		Input.parse_input_event(ev)

func ids(mm) -> Array:
	return mm.items.map(func(i): return str(i["id"]))

func enabled(mm, id: String) -> bool:
	for i in mm.items:
		if str(i["id"]) == id:
			return bool(i["enabled"])
	return false

func _process(_d: float) -> bool:
	f += 1
	var m = main.mnu
	var mm = m.main_menu
	var lg = main.lg
	if f > 4 and lg.shell.playing():
		lg.shell._close()      # story scenes are not what is tested here
	match f:
		5:
			check("menu shows at start", main.gm.state == C.S.MENU and mm.visible)
			check("list: continue new free codex memory settings quit", ids(mm) == ["continue", "new", "free", "codex", "memory", "settings", "quit"], str(ids(mm)))
			check("no save: continue off, new on", not enabled(mm, "continue") and enabled(mm, "new"))
			check("fresh archive: 记忆空间 locked", not enabled(mm, "memory"))
			check("selection starts on 开始新游戏", mm.sel == 1)
			mm.handle_key(KEY_DOWN)
			check("down moves to 自由对战", mm.sel == 2)
			mm.handle_key(KEY_UP)
			mm.handle_key(KEY_UP)
			check("up skips the disabled 继续游戏 (wraps to 退出游戏)", mm.sel == 6, str(mm.sel))
			check("continue with no save does nothing", not lg.open_continue())
		6:
			# the real keyboard path: 4 = 图鉴
			key(KEY_4)
		8:
			check("key 4 opens 图鉴", main.gm.state == C.S.SELECT and m.codex.visible and not mm.visible)
			for hid in HeroesDB.ORDER:
				m.codex._pick_hero(str(hid))
			check("图鉴: all %d heroes build (data-heroes get generated skill text)" % HeroesDB.ORDER.size(), m.codex.hero_sel == str(HeroesDB.ORDER[-1]))
			for t in ["item", "map", "ending", "hero"]:
				m.codex.show_tab(t)
			check("图鉴: every tab builds", m.codex.tab_id == "hero")
			key(KEY_ESCAPE)
		10:
			check("Esc goes back to the menu", main.gm.state == C.S.MENU and mm.visible and not m.codex.visible)
			m.open_page("settings")
			GameSettings.master = 0.5
			GameSettings.music = 0.25
			GameSettings.sfx = 0.75
			m.settings_page._save()
			GameSettings._loaded = false
			GameSettings.master = 1.0
			GameSettings.load_all()
			check("settings round trip", is_equal_approx(GameSettings.master, 0.5) and is_equal_approx(GameSettings.music, 0.25) and is_equal_approx(GameSettings.sfx, 0.75))
			check("volume to dB: full = 0, off = silent", is_equal_approx(GameSettings.db(1.0), 0.0) and GameSettings.db(0.0) <= -80.0)
			m.settings_page._defaults()
			check("defaults restore the volumes", GameSettings.master == 1.0 and GameSettings.music == 1.0 and FxPrefs.shake)
			m._show_menu()
			m.open_page("help")
			check("help page opens", m.help_page.visible)
			m._show_menu()
		14:
			# a save on disk
			var w: Dictionary = World.build_fixed(777, "", false)
			seed_pick = str(World.pick_options(w)[0])
			var s: Dictionary = Season.create(777, {"pick": seed_pick, "prologue": true, "meta": [], "flags": {}, "career_id": "menu1"})
			check("save written", Save.save_season(s))
			m._show_menu()
			check("save: continue on and selected", enabled(mm, "continue") and mm.sel == 0)
			check("peek reports the team and the version", str(Save.peek()["team"]) != "" and Save.compatible(Save.peek()))
			check("career card shows the team", mm.career_box.get_child_count() >= 3)
		15:
			check("继续游戏 opens the hub", lg.open_continue() and lg.view == "hub" and main.gm.state == C.S.SELECT, lg.view)
		18:
			lg._to_menu()
			check("back at the menu", main.gm.state == C.S.MENU and mm.visible and enabled(mm, "continue"))
			# 开始新游戏 with a save asks first
			mm._activate(1)
			check("new game with a save asks for confirmation", mm.modal != null and not lg.root.visible)
			mm.handle_key(KEY_ESCAPE)
			check("Esc cancels the dialog", mm.modal == null and mm.visible)
			mm._activate(1)
			mm.handle_key(KEY_ENTER)
			check("Enter confirms: pick page, old save untouched", lg.view == "pick" and Save.exists() and int(Save.peek().get("season_no", 0)) == 1, lg.view)
		22:
			lg._to_menu()
			check("leaving the pick keeps the save", Save.exists() and enabled(mm, "continue"))
			# a save this build cannot read
			var fh := FileAccess.open(Save.path("auto"), FileAccess.WRITE)
			fh.store_var({"magic": "NEONDRIFT-SAVE", "version": 99, "saved_at": 1, "info": {}})
			fh.store_var({})
			fh.close()
			lg.season = {}
			m._show_menu()
			check("newer-version save: continue off", not enabled(mm, "continue"))
			check("and opening it does nothing", not lg.open_continue() and main.gm.state == C.S.MENU)
			Save.delete()
		24:
			# 记忆空间
			var arch := Meta.empty()
			arch["lives"] = 1
			arch["memory"] = 30
			arch["endings_seen"] = ["pro_champ"]
			Meta.save_archive(arch)
			m._show_menu()
			check("after a life: 记忆空间 unlocked", enabled(mm, "memory"))
			mm._activate(4)
			check("记忆空间 opens the unlock page", lg.view == "meta" and lg.meta_from_menu and not lg.meta_new, lg.view)
		26:
			var labels := []
			for b in lg.actions.get_children():
				labels.append(str((b as Button).text))
			check("memory page from the menu: only 返回 (no 开始新的一世)", labels.size() == 1 and "返回" in labels[0], str(labels))
			lg._meta_back()
			check("返回 goes to the main menu", main.gm.state == C.S.MENU and mm.visible and not lg.meta_from_menu)
			m.open_page("codex")
			m.codex.show_tab("ending")
			check("图鉴 · 结局 builds with a collected ending", m.codex.tab_id == "ending")
			m._show_menu()
		28:
			# settings page: delete buttons
			var arch2 := Meta.load_archive()
			check("archive exists", int(arch2["lives"]) == 1)
			m.settings_page._reset_meta()
			check("重置记忆空间 clears the archive", Meta.is_new(Meta.load_archive()) and not FileAccess.file_exists(Meta.path))
			var w2: Dictionary = World.build_fixed(5, "", false)
			Save.save_season(Season.create(5, {"pick": str(World.pick_options(w2)[0]), "prologue": true, "meta": [], "flags": {}, "career_id": "menu2"}))
			m.settings_page._delete_save()
			check("删除生涯存档 removes the save", not Save.exists() and lg.season.is_empty())
		30:
			DirAccess.remove_absolute(ProjectSettings.globalize_path(GameSettings.path))
			print("FAILS: %d" % fails)
			quit(1 if fails > 0 else 0)
	return false
