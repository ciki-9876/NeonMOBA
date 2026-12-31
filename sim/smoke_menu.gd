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
			check("list of a first game: nothing about a memory yet", ids(mm) == ["continue", "new", "load", "free", "codex", "settings", "quit"], str(ids(mm)))
			check("no save: 读取存档 off", not enabled(mm, "load"))
			check("no save: continue off, new on", not enabled(mm, "continue") and enabled(mm, "new"))
			check("fresh archive: no 记忆空间", not ids(mm).has("memory") and not str(mm.tag.text).contains("前世"))
			check("selection starts on 开始新游戏", mm.sel == 1)
			mm.handle_key(KEY_DOWN)
			check("down skips the disabled 读取存档 to 自由对战", mm.sel == 3, str(mm.sel))
			mm.handle_key(KEY_UP)
			mm.handle_key(KEY_UP)
			check("up skips the disabled 继续游戏 (wraps to 退出游戏)", mm.sel == 6, str(mm.sel))
			check("continue with no save does nothing", not lg.open_continue())
		6:
			# the real keyboard path: 5 = 图鉴
			key(KEY_5)
		8:
			check("key 5 opens 图鉴", main.gm.state == C.S.SELECT and m.codex.visible and not mm.visible)
			for hid in HeroesDB.ORDER:
				m.codex._pick_hero(str(hid))
			check("图鉴: all %d heroes build (data-heroes get generated skill text)" % HeroesDB.ORDER.size(), m.codex.hero_sel == str(HeroesDB.ORDER[-1]))
			for t in ["item", "map", "people", "ending", "hero"]:
				m.codex.show_tab(t)
			check("图鉴: every tab builds", m.codex.tab_id == "hero")
			m.codex.show_tab("people")
			check("图鉴 · 人物 with nobody met: empty note, nobody listed", m.codex._person_btns.is_empty())
			m.codex.show_tab("hero")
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
			check("after a life: 记忆空间 unlocked", enabled(mm, "memory") and ids(mm) == ["continue", "new", "load", "free", "codex", "memory", "settings", "quit"])
			mm._activate(5)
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
			# D44 slots: one saved career in slot 2
			Meta.save_archive(Meta.empty())
			var w3: Dictionary = World.build_fixed(31, "", false)
			var s3: Dictionary = Season.create(31, {"pick": str(World.pick_options(w3)[0]), "prologue": true, "meta": [], "flags": {}, "career_id": "menu3"})
			check("slot 2 written", Save.save_season(s3, "2") and Save.compatible(Save.peek("2")))
			m._show_menu()
			check("a slot alone turns on 读取存档 (continue stays off)", enabled(mm, "load") and not enabled(mm, "continue"))
			mm._activate(2)
			check("读取存档 opens the slot page: autosave + 3 slots", m.slots_page.visible and m.slots_page._list.get_child_count() == 4)
			m.slots_page._on_load("2")
		32:
			check("loading slot 2 opens the career", lg.view == "hub" and not lg.season.is_empty() and str(lg.season["career"]["id"]) == "menu3")
			check("and the autosave now follows it", Save.exists() and int(Save.peek()["seed"]) == 31)
			var arch3 := Meta.load_archive()
			check("D45: the people of the club are recorded as met", (arch3["people"] as Dictionary).has("hero_pc") and (arch3["people"] as Dictionary).has("bear"), str((arch3["people"] as Dictionary).keys()))
			lg._open_save_popup()
			check("in-career 存档到槽位 popup opens", lg._save_popup != null)
			var slots_node = lg._save_popup.find_children("*", "VBoxContainer", true, false).filter(func(n): return n.get_script() == preload("res://ui/save_slots.gd"))
			check("popup lists the 3 slots", slots_node.size() == 1 and slots_node[0].get_child_count() == 3)
			slots_node[0]._save("3")
			check("save into slot 3", Save.exists("3") and int(Save.peek("3")["seed"]) == 31)
			lg._close_save_popup()
			check("popup closes", lg._save_popup == null)
			lg._to_menu()
			m.open_page("codex")
			m.codex.show_tab("people")
			check("图鉴 · 人物 lists the people met, first one selected", m.codex._person_btns.size() >= 3 and m.codex.person_sel != "", str(m.codex._person_btns.size()))
			m._show_menu()
			Save.delete("2")
			Save.delete("3")
			Save.delete()
		34:
			DirAccess.remove_absolute(ProjectSettings.globalize_path(GameSettings.path))
			print("FAILS: %d" % fails)
			quit(1 if fails > 0 else 0)
	return false
