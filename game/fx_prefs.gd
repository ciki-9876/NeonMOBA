class_name FxPrefs
extends RefCounted
## Player comfort settings for match effects (docs/design/对战美术评估与优化方案.md A7).
## Pure presentation: nothing here is read by the simulation, so match results never depend on it.

const PATH := "user://fx_prefs.cfg"

static var shake := true      # camera shake on hits, knock-outs, ultimates
static var hitstop := true    # short freeze frames on skill hits and knock-outs
static var _loaded := false

static func load_prefs() -> void:
	if _loaded:
		return
	_loaded = true
	var cf := ConfigFile.new()
	if cf.load(PATH) != OK:
		return
	shake = bool(cf.get_value("fx", "shake", true))
	hitstop = bool(cf.get_value("fx", "hitstop", true))

static func save_prefs() -> void:
	var cf := ConfigFile.new()
	cf.set_value("fx", "shake", shake)
	cf.set_value("fx", "hitstop", hitstop)
	cf.save(PATH)

static func on_off(v: bool) -> String:
	return "开" if v else "关"
