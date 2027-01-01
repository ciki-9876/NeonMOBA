class_name GameSettings
extends RefCounted
## Player settings that are not match rules: volume, full screen. Stored in user://settings.cfg.
## Screen shake and hit-stop live in FxPrefs (fx_prefs.cfg, same toggles as the pause screen); the settings page shows both.
## Pure presentation: nothing here is read by the simulation.

static var path := "user://settings.cfg"       # tests point it elsewhere

static var master := 1.0       # 0..1, the Master bus
static var sfx := 1.0          # 0..1, shared trim for UI, combat and ambience
static var music := 1.0        # 0..1
const CHANNELS := ["UI", "Combat", "Ambient", "Voice", "Announcer"]
static var levels := {"UI": 1.0, "Combat": 1.0, "Ambient": 1.0, "Voice": 1.0, "Announcer": 1.0}
static var fullscreen := false
static var classic_view := false   # the match drawn as 2D pixel art instead of the 3D toy view
static var fine_art := true         # the new look (docs/design/美术样片.md), accepted 2026-12-29; off = the look before it
static var light := false          # 亮色模式: pale pages with dark words (ui/kit/skins.gd "day"); switched on the PC and in the settings
static var bar_mark := 0           # what stands on a health bar (新画面): 0 the hero's head, 1 head and name, 2 the sign of his role
static var reticle := true         # show the aiming circle in career matches (game/hands.gd)
## the captain's orders (game/orders.gd): the first-time hint shows on at most 3 maps, never again after one order
static var orders_used := false
static var orders_hints := 0
static var _loaded := false

const MUSIC_BASE_DB := -11.0

static func load_all() -> void:
	if _loaded:
		return
	_loaded = true
	var cf := ConfigFile.new()
	if cf.load(path) != OK:
		return
	master = clampf(float(cf.get_value("audio", "master", 1.0)), 0.0, 1.0)
	sfx = clampf(float(cf.get_value("audio", "sfx", 1.0)), 0.0, 1.0)
	music = clampf(float(cf.get_value("audio", "music", 1.0)), 0.0, 1.0)
	for channel in CHANNELS:
		levels[channel] = clampf(float(cf.get_value("audio", channel, 1.0)), 0.0, 1.0)
	fullscreen = bool(cf.get_value("display", "fullscreen", false))
	classic_view = bool(cf.get_value("display", "classic_view", false))
	fine_art = bool(cf.get_value("display", "new_look", true))      # the old key "fine_art" held the off of the trial, nobody's choice: not read any more
	light = bool(cf.get_value("display", "light", false))
	bar_mark = clampi(int(cf.get_value("display", "bar_mark", 0)), 0, 2)
	reticle = bool(cf.get_value("display", "reticle", true))
	orders_used = bool(cf.get_value("hints", "orders_used", false))
	orders_hints = int(cf.get_value("hints", "orders_hints", 0))

static func save_all() -> void:
	var cf := ConfigFile.new()
	cf.set_value("audio", "master", master)
	cf.set_value("audio", "sfx", sfx)
	cf.set_value("audio", "music", music)
	for channel in CHANNELS:
		cf.set_value("audio", channel, levels[channel])
	cf.set_value("display", "fullscreen", fullscreen)
	cf.set_value("display", "classic_view", classic_view)
	cf.set_value("display", "new_look", fine_art)
	cf.set_value("display", "light", light)
	cf.set_value("display", "bar_mark", bar_mark)
	cf.set_value("display", "reticle", reticle)
	cf.set_value("hints", "orders_used", orders_used)
	cf.set_value("hints", "orders_hints", orders_hints)
	cf.save(path)

static func reset() -> void:
	master = 1.0
	sfx = 1.0
	music = 1.0
	for channel in CHANNELS:
		levels[channel] = 1.0
	fullscreen = false
	classic_view = false
	fine_art = true
	light = false
	bar_mark = 0
	reticle = true
	FxPrefs.shake = true
	FxPrefs.hitstop = true
	FxPrefs.save_prefs()
	save_all()
	apply()

## 0..1 -> dB (0 is silent)
static func db(v: float) -> float:
	return -80.0 if v <= 0.001 else linear_to_db(v)

static func apply_audio() -> void:
	AudioServer.set_bus_volume_db(0, db(master))
	for channel in ["Music"] + CHANNELS:
		var i := AudioServer.get_bus_index(channel)
		if i < 0:
			continue
		var gain := music if channel == "Music" else float(levels[channel])
		if channel in ["UI", "Combat", "Ambient"]:
			gain *= sfx
		AudioServer.set_bus_volume_db(i, db(gain))
		AudioServer.set_bus_mute(i, gain <= 0.001)

## master volume and window mode (the headless test runs have no window to change)
static func apply() -> void:
	apply_audio()
	if DisplayServer.get_name() == "headless":
		return
	var want := DisplayServer.WINDOW_MODE_FULLSCREEN if fullscreen else DisplayServer.WINDOW_MODE_WINDOWED
	if DisplayServer.window_get_mode() != want:
		DisplayServer.window_set_mode(want)

static func toggle_fullscreen() -> void:
	fullscreen = not fullscreen
	apply()
	save_all()
