extends SceneTree
## M1: run with --headless --fixed-fps 60 --script res://sim/test_audio.gd
const Director = preload("res://view/audio_director.gd")
var fails := 0

func check(ok: bool, title: String) -> void:
	if not ok:
		fails += 1
		print("FAIL ", title)
	else:
		print("ok ", title)

func _initialize() -> void:
	call_deferred("_test")

func _test() -> void:
	GameSettings.path = "user://audio_test_%d.cfg" % OS.get_process_id()
	var old := ConfigFile.new()
	old.set_value("audio", "sfx", 0.75)
	old.save(GameSettings.path)
	var main = load("res://main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	var a: Director = main.vw.audio
	var panel = main.gmp
	var original: AudioStream = a.themes[0]
	check(a.song == original and a.decks[a.current].playing, "menu theme A starts")
	check(a.decks[a.current].stream.loop and not original.loop, "private native loop")
	var menu_deck := a.current
	main.mnu.open_page("settings")
	await process_frame
	check(a.song == original and menu_deck == a.current, "menu pages do not restart music")
	main.mnu._show_menu()
	main.lg._enter()
	await process_frame
	check(a.song == a.themes[1], "career plays B")
	main.lg.view = "series"
	await process_frame
	check(a.song == a.themes[2], "series plays C")
	var stage_deck := a.current
	a.follow_scene(main.C.S.PLAY, false, false, false, false)
	a.follow_scene(main.C.S.END, false, false, false, false)
	check(a.song == a.themes[2] and a.current == stage_deck, "draft to match to result stays on C")
	a.follow_scene(main.C.S.SELECT, true, false, false, true)
	check(a.song == null, "story keeps its own sound")
	main.mnu._show_menu()
	main.mnu._open_select(main.C.M.ROUNDS)
	await process_frame
	check(a.song == a.themes[2], "free arena plays C")
	main.mnu._show_menu()
	await process_frame
	check(a.song == original, "title returns to A")
	for key in ["hover", "click", "swipe", "confirm", "stamp", "lock", "coin", "ready", "tick", "ult", "hurt", "swap", "ban", "slam"]:
		a.stop_effects()
		main.vw.sfx("ui_" + key, 1.3)
		var sample: String = a.pool[0].stream.resource_path
		check(a.pool[0].bus == &"UI" and (sample.begins_with("res://sfx/m1/d_") or sample.begins_with("res://sfx/live/ui_")), "live UI " + key)
		if key == "swipe":
			check(a.pool[0].pitch_scale <= 1.0, "no pitched-up page sound")
	a.stop_effects()
	main.vw.sfx("select")
	main.vw.sfx("ui_click")
	check(a.pool[0].stream.resource_path.contains("d_click") and not a.pool[1].playing, "selection and button do not double up")
	a.stop_effects()
	main.vw.sfx("hit")
	check(a.pool[0].bus == &"Combat" and a.pool[0].stream == main.vw.SND.hit, "combat unchanged")
	check(a.pool.size() == a.CAPACITY, "bounded player pool")
	var ui := AudioServer.get_bus_index("UI")
	check(GameSettings.levels.UI == 1.0 and is_equal_approx(AudioServer.get_bus_volume_db(ui), linear_to_db(0.75)), "legacy settings")
	for channel in ["Music"] + GameSettings.CHANNELS:
		check(AudioServer.get_bus_index(channel) > 0, channel + " bus")
	GameSettings.levels.UI = 0.25
	GameSettings.levels.Combat = 0.0
	GameSettings.save_all()
	GameSettings.levels.UI = 0.0
	GameSettings._loaded = false
	GameSettings.load_all()
	GameSettings.apply_audio()
	check(is_equal_approx(AudioServer.get_bus_volume_db(ui), linear_to_db(0.1875)) and AudioServer.is_bus_mute(AudioServer.get_bus_index("Combat")), "independent gains survive reload")
	GameSettings.levels.Combat = 1.0
	GameSettings.apply_audio()
	a.stop_effects()
	check(a.play_effect("ui_lock", [original], 1, 0, 2.0) and not a.play_effect("ui_lock", [original]), "minimum gap")
	for i in a.CAPACITY - 1:
		a.play_effect("warning", [original])
	check(not a.play_effect("ui_hover", [original]), "low priority cannot steal protected slots")
	a.stop_effects()
	panel._go("audio")
	var lab = panel.audio_lab
	check(a.previewing and lab.banks.size() == 5 and lab.kit == 3, "GM opens on cartoon kit D")
	check(lab.songs.size() == 4 and lab.songs.back().resource_path == "res://sfx/music.wav" and lab.banks.back().click[0].resource_path == "res://sfx/ui_click.wav", "reference samples stay available")
	check(panel.body.get_combined_minimum_size().x <= panel.W - 24.0, "all kit columns fit in GM drawer")
	var count := 0
	for bank in lab.banks:
		for action in bank:
			for clip in bank[action]:
				if clip is AudioStreamWAV and clip.get_length() > 0:
					count += 1
	check(count == 38, "32 new samples and 6 originals")
	for i in lab.ACTIONS.size():
		lab._one(3, i)
		check(a.pool[0].stream.resource_path.begins_with("res://sfx/m1/d_" + lab.ACTIONS[i]), "D " + lab.ACTIONS[i])
	var last: AudioStream
	var changes := 0
	for i in 8:
		lab._one(3, 1)
		if a.pool[0].stream != last:
			changes += 1
		last = a.pool[0].stream
	check(changes == 8 and a.pool[0].bus == &"UI", "click variations and routing")
	for i in [0, 1, 2, 1, 0, 2]:
		lab._music(i)
		await process_frame
	for i in 36:
		await process_frame
	check(a.song == lab.songs[2] and a.decks[a.current].stream.loop and not a.decks[1 - a.current].playing, "rapid crossfades leave one deck")
	var active := a.current
	lab._music(2)
	check(a.current == active, "same song stays on its deck")
	lab._room()
	check(a.ambient.playing and a.ambient.bus == &"Ambient", "audition ambience")
	lab._run(true)
	for i in 10:
		await process_frame
	panel.close()
	for i in 30:
		await process_frame
	check(not a.previewing and a.song == original and not a.ambient.playing, "close restores mix and cancels previews")
	panel.open("audio")
	panel._set_tab("view")
	check(not a.previewing and a.song == original, "leaving tab restores music")
	panel.close()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(GameSettings.path))
	main.queue_free()
	await process_frame
	# Fixed-FPS tests can exit before the audio thread drains its last buffers.
	for i in 6:
		OS.delay_msec(20)
		await process_frame
	print("RESULT ", "OK" if fails == 0 else "FAIL")
	quit(0 if fails == 0 else 1)
