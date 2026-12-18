extends "res://ui/menu_page.gd"
## D44 读取存档: the autosave and the 3 manual slots. 读取 continues that career (the autosave follows it from then on);
## 删除 asks twice. Saving into a slot happens inside the career (开始菜单 → 存档到槽位).

const SaveSlotsT = preload("res://ui/save_slots.gd")

var _list: Control
var _note: Label

func build() -> void:
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	body.add_child(center)
	var col := VBoxContainer.new()
	col.custom_minimum_size = Vector2(760, 0)
	col.add_theme_constant_override("separation", Tok.SP_12)
	center.add_child(col)
	col.add_child(text("自动存档在每次推进时更新。想同时留着几条生涯，在生涯里打开开始菜单，选「存档到槽位」。", "LabelT2"))
	_list = SaveSlotsT.new()
	_list.setup("load", {}, _on_load)
	col.add_child(_list)
	_note = Kit.label("", "LabelHint")
	col.add_child(_note)

func on_open() -> void:
	_note.text = ""
	_list.rebuild()

func _on_load(slot: String) -> void:
	if not mnu.app.lg.open_slot(slot):
		_note.text = "这份存档无法读取：可能已损坏，或来自不兼容的版本。"
		_list.rebuild()
		return
	close()
