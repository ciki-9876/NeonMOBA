extends SceneTree
## UI smoke test of 界面改版 2a (the PC / phone shell). Any SCRIPT ERROR is a bug.
##   godot --headless --fixed-fps 60 --path . --script res://sim/smoke_shell.gd
##   SHOTS=1 with a display (xvfb-run ... --rendering-driver opengl3): screenshots in /tmp/2a_*.png
const Season = preload("res://game/league/season.gd")
const Story = preload("res://game/story/story.gd")
var main: Node
var f := 0
var fails := 0
var t: Dictionary = {}
var pend0 := 0

func _initialize() -> void:
	load("res://game/save.gd").delete()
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

func shot(n: String) -> void:
	if OS.get_environment("SHOTS") != "":
		root.get_texture().get_image().save_png("/tmp/2a_%s.png" % n)

func _texts(n: Node) -> Array:
	var out := []
	for c in n.get_children():
		if c is Button:
			out.append((c as Button).text)
	return out

func _process(_d: float) -> bool:
	f += 1
	var lg = main.lg
	if f > 8 and lg.shell.playing():
		lg.shell._close()          # picture scenes start by themselves; they are not what is tested here
	if f == 5:
		main.mnu.open_league()
	elif f == 8:
		t = Season.create(77, {"pick": "mute"})
		lg.season = t
		lg.prologue_stage = 0
		lg.view = "hub"
		pend0 = Story.pending(t).size()
		lg.shell.set_device("phone")
	elif f == 10:
		var sh = lg.shell
		check("phone opens on the lock screen when messages wait", sh.phone_view == "lock", "pending %d, view %s" % [pend0, sh.phone_view])
		check("lock screen lists the messages", (sh.ph["lk_list"] as Node).get_child_count() >= mini(pend0, 1))
		# the season's opening picture scenes would cover the phone: settle them, then show a lock screen for the shot
		while not Story.pending(t).is_empty():
			Story.auto_resolve(t)
		sh._close()
		sh.phone_show("lock")
		sh.set_phone_lock([{"app": "chat", "title": "小鱼", "body": "今晚训练完去吃烧烤吗？"},
			{"app": "chat", "title": "战队群（4）", "body": "大熊：周六那场谁上？"}, {"app": "web", "title": "论坛 · 热帖", "body": "零点的 Noon 又在嘲讽次级联赛了"}])
	elif f == 20:
		shot("phone_lock")
		lg.shell.phone_show("home")
	elif f == 30:
		var sh = lg.shell
		check("home screen: dock with 4 apps, 4 more in the grid", (sh.ph["dock"] as Node).get_child_count() == 4 and (sh.ph["grid"] as Node).get_child_count() == 4)
		check("home widget filled", (sh.ph["wid"] as Node).get_child_count() >= 2)
		check("inbox badge follows pending", lg.phone_badge.visible == (Story.pending(t).size() > 0))
		shot("phone_home")
		lg._set_tab("notes")
	elif f == 40:
		var sh = lg.shell
		check("dock app opens the app view", sh.phone_view == "app" and (sh.ph["app"] as Control).visible, sh.phone_view)
		check("navigation bar title", lg.title.text == "笔记", lg.title.text)
		shot("phone_app")
		lg.shell.set_device("pc")
	elif f == 50:
		var sh = lg.shell
		check("PC without an app: the widgets, no window", sh.desk_widget.visible and sh.desk_notes.visible and sh.shown_wins().is_empty() and not sh.sys.visible)
		check("every app is on the desktop, nothing on the taskbar", (sh.pc["icons"] as Node).get_child_count() == lg.PC_APPS.size() and (sh.pc["run"] as Node).get_child_count() == 0)
		check("下机 stands at the left end of the taskbar", ((sh.pc["run"] as Node).get_parent().get_child(0) as Button).text == "下机")
		var tray: Array = _texts(sh.pc["task"])
		check("tray holds 下一件事 ▶", tray.has("下一件事 ▶"), str(tray))
		check("no 主菜单 / 关机 on the taskbar", not tray.has("主菜单") and not tray.has("关机"))
		check("date in the tray", str(sh.pc["clock"].text) != "")
		shot("pc_desktop")
		lg._open_app("team")
	elif f == 60:
		var sh = lg.shell
		check("window open with the team app", sh.shown_wins() == ["team"] and sh.active_app == "team")
		check("a taskbar button for 战队 only", sh.app_btns["team"]["bar"] != null and sh.app_btns["cal"]["bar"] == null)
		shot("pc_team")
		lg._open_app("league")
	elif f == 70:
		var sh = lg.shell
		check("two windows, the new one in front", sh.shown_wins() == ["team", "league"] and sh.active_app == "league" and (sh.pc["run"] as Node).get_child_count() == 2)
		var lw = sh.wins["league"]
		lw.toggle_max()
		check("maximised: the whole desktop above the taskbar", lw.maxed and lw.size == sh.layer.size and lw.position == Vector2.ZERO, str(lw.size))
		lw.toggle_max()
		lw.put(Rect2(-9000, -9000, 10, 10))
		check("a window cannot be lost or made too small", lw.position.x + lw.size.x >= 100.0 and lw.position.y >= 0.0 and lw.size.x >= lw.small.x and lw.size.y >= lw.small.y, str(lw.get_rect()))
		sh._run_press("league")
		check("a click on its taskbar button puts it down", sh.shown_wins() == ["team"] and sh.active_app == "team" and sh.wins.has("league"))
		sh._run_press("league")
		check("another click brings it back", sh.active_app == "league" and sh.shown_wins().size() == 2)
		lg._close_app("team")
		check("closed: off the taskbar", not sh.wins.has("team") and (sh.pc["run"] as Node).get_child_count() == 1)
		check("放弃生涯 is no longer on the schedule page", not _texts(lg.actions).has("放弃生涯并重开"), str(_texts(lg.actions)))
		shot("pc_league")
		sh._toggle(sh.start_menu)
	elif f == 80:
		var sh = lg.shell
		check("start menu opens", sh.start_menu.visible and sh.scrim.visible)
		shot("pc_start")
		var ab: Button = null
		for c in sh.start_menu.get_child(0).get_children():
			if c is Button and (c as Button).text == "放弃生涯并重开":
				ab = c
		check("start menu holds 放弃生涯", ab != null)
		if ab != null:
			ab.pressed.emit()
			check("放弃生涯 needs a second click", lg.season == t and ab.text == "再点一次确认", ab.text)
		sh.close_popups()
		sh.notify("finance", "比赛结果：星火 2:0", "3月8日")
		check("toast on the PC", sh.toast_box.get_child_count() == 1)
		sh.notify("finance", "比赛结果：星火 2:0", "3月8日")
		check("the same thing is not said twice", sh.toast_box.get_child_count() == 1)
		sh._toggle(sh.notif_panel)
	elif f == 90:
		var sh = lg.shell
		check("no toast over the open centre", sh.toast_box.get_child_count() == 0)
		check("notification kept in the centre", sh.notif_hist.get_child_count() >= 1)
		shot("pc_notif")
		sh.close_popups()
		lg._advance_cal()
	elif f == 100:
		var sh = lg.shell
		check("calendar advance posts a notification", sh.history.size() >= 2, str(sh.history.size()))
		lg.shell.set_device("room")
		sh.notify("chat", "小鱼", "今晚训练完去吃烧烤吗？")
	elif f == 120:
		check("banner in the room", lg.shell.banner_box.get_child_count() == 1)
		shot("room_banner")
	elif f == 126:
		print("RESULT %s (%d failed)" % ["OK" if fails == 0 else "FAIL", fails])
		quit(1 if fails > 0 else 0)
	return false
