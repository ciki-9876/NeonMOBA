extends VBoxContainer
## D44 存档槽位: the list of save slots, used by the main menu's 读取存档 page (mode "load": 自动存档 + 3 slots) and by
## the in-career 存档 popup (mode "save": the 3 slots). The autosave keeps going as before; a slot is a copy of the career
## at the moment it was saved. Loading a slot continues that career, and the autosave follows it from then on.
## Design: docs/design/主菜单设计.md 第五节.

const Kit = preload("res://ui/kit/kit.gd")
const Save = preload("res://game/save.gd")

var mode := "load"
var season: Dictionary = {}       # mode "save": the career to write
var on_load := Callable()         # mode "load": on_load.call(slot)
var on_saved := Callable()        # mode "save": on_saved.call(slot, ok)
var _confirm := {}                # slot -> time of the first click on 删除 / 覆盖 (danger buttons ask twice)
const CONFIRM_S := 2.5

func setup(m: String, s := {}, cb := Callable()) -> void:
	mode = m
	season = s
	if m == "load":
		on_load = cb
	else:
		on_saved = cb
	add_theme_constant_override("separation", Tok.SP_8)
	rebuild()

func slots() -> Array:
	return (["auto"] if mode == "load" else []) + Save.SLOTS

func rebuild() -> void:
	for c in get_children():
		remove_child(c)
		c.queue_free()
	for slot in slots():
		add_child(_row(str(slot)))

func _row(slot: String) -> Control:
	var info := Save.peek(slot)
	var ok: bool = not info.is_empty() and Save.compatible(info)
	var pn := Kit.panel("PanelGlass")
	if info.is_empty():
		pn.modulate = Color(1, 1, 1, 0.72)        # an empty slot: same layout, dimmer
	pn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", Tok.SP_16)
	pn.add_child(h)
	var name_l := Kit.label(slot_title(slot), "LabelH")
	name_l.custom_minimum_size.x = 120
	h.add_child(name_l)
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 2)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	h.add_child(v)
	if info.is_empty():
		v.add_child(Kit.label("空", "LabelHint"))
	elif not ok:
		v.add_child(Kit.label("来自不兼容的版本，无法读取", "LabelT2"))
	else:
		v.add_child(Kit.label("%s · %s" % [str(info.get("team", "")), phase_line(info)], "LabelBody"))
		v.add_child(Kit.label(ago(int(info.get("saved_at", 0))), "LabelHint"))
	if mode == "load":
		var b := Kit.button("读取", "ButtonPrimary", _load.bind(slot))
		b.disabled = not ok
		h.add_child(b)
		if slot != "auto" and not info.is_empty():
			h.add_child(_danger("删除", _delete.bind(slot)))
	else:
		if info.is_empty():
			h.add_child(Kit.button("存到这里", "ButtonPrimary", _save.bind(slot)))
		else:
			h.add_child(_danger("覆盖", _save.bind(slot)))
	return pn

## a danger button: the first click arms it for CONFIRM_S seconds ("再点一次确认"), the second one acts
func _danger(text: String, cb: Callable) -> Button:
	var b := Kit.button(text, "ButtonDanger")
	b.pressed.connect(func() -> void:
		var now := Time.get_ticks_msec() / 1000.0
		var key := str(b.get_instance_id())
		if _confirm.has(key) and now - float(_confirm[key]) <= CONFIRM_S:
			_confirm.erase(key)
			cb.call()
		else:
			_confirm[key] = now
			b.text = "再点一次确认"
			get_tree().create_timer(CONFIRM_S).timeout.connect(func() -> void:
				if is_instance_valid(b):
					b.text = text))
	return b

func _load(slot: String) -> void:
	if on_load.is_valid():
		on_load.call(slot)

func _delete(slot: String) -> void:
	Save.delete(slot)
	rebuild()

func _save(slot: String) -> void:
	var ok := Save.save_season(season, slot)
	rebuild()
	if on_saved.is_valid():
		on_saved.call(slot, ok)

static func slot_title(slot: String) -> String:
	return "自动存档" if slot == "auto" else "槽位 %s" % slot

## "S1 · 常规赛 第 3 周" from a peek() header
static func phase_line(info: Dictionary) -> String:
	var no: int = int(info.get("season_no", 1))
	match str(info.get("phase", "")):
		"city": return "序章 · 城市赛"
		"regular": return "S%d · 常规赛 第 %d 周" % [no, int(info.get("week", 0)) + 1]
		"playoffs": return "S%d · 季后赛" % no
		"promo": return "S%d · 升降级附加赛" % no
		"worlds": return "S%d · 世界赛" % no
		"cup": return "S%d · 杯赛" % no
	return "S%d · 赛季结束" % no

static func ago(t: int) -> String:
	if t <= 0:
		return ""
	var d: int = int(Time.get_unix_time_from_system()) - t
	if d < 90:
		return "刚刚"
	if d < 3600:
		return "%d 分钟前" % (d / 60)
	if d < 86400:
		return "%d 小时前" % (d / 3600)
	return "%d 天前" % (d / 86400)
