extends "res://ui/menu_page.gd"
## 设置: 画面、声音、数据。Everything saves at once.

const Save = preload("res://game/save.gd")
const Meta = preload("res://game/league/meta.gd")

var _pct: Dictionary = {}      # slider key -> value label
var _toggles: Dictionary = {}  # toggle key -> Button

func build() -> void:
	var scroll := ScrollContainer.new()
	scroll.set_anchors_preset(Control.PRESET_FULL_RECT)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	body.add_child(scroll)
	var center := CenterContainer.new()
	center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(center)
	var col := VBoxContainer.new()
	col.custom_minimum_size = Vector2(760, 0)
	col.add_theme_constant_override("separation", Tok.SP_8)
	center.add_child(col)

	_section(col, "画面")
	_toggle(col, "full", "全屏", "F11 随时切换", func() -> bool: return GameSettings.fullscreen, func(v: bool) -> void:
		GameSettings.fullscreen = v
		GameSettings.apply())
	_toggle(col, "classic", "经典像素画面", "对战画面换回 2D 像素风；3D 画面在你的电脑上不流畅时可以打开", func() -> bool: return GameSettings.classic_view, func(v: bool) -> void:
		GameSettings.classic_view = v
		_apply_view())
	_toggle(col, "fine", "新画面", "默认打开。在你的电脑上不流畅时可以关掉，换回简单一些的 3D 画面", func() -> bool: return GameSettings.fine_art, func(v: bool) -> void:
		GameSettings.fine_art = v
		if mnu.vw.has_method("apply_look"):
			mnu.vw.apply_look())
	_toggle(col, "light", "亮色模式", "所有界面换成浅色底、深色字。电脑的任务栏上也有这个开关", func() -> bool: return GameSettings.light, func(v: bool) -> void:
		GameSettings.light = v
		mnu.vw.hd._skin())
	_choice(col, "bar", "血条标记", "新画面里，血条左边显示什么", ["头像", "头像和名字", "职业图标"], func() -> int: return GameSettings.bar_mark, func(v: int) -> void: GameSettings.bar_mark = v)
	_toggle(col, "reticle", "准星圈", "生涯里亲自上场时，显示主角「操作」能力带来的出手偏差；圈越小越准", func() -> bool: return GameSettings.reticle, func(v: bool) -> void: GameSettings.reticle = v)
	_toggle(col, "shake", "屏幕震动", "受击、击倒、大招时镜头抖动；容易头晕可以关掉", func() -> bool: return FxPrefs.shake, func(v: bool) -> void: FxPrefs.shake = v)
	_toggle(col, "hitstop", "命中顿帧", "技能命中和击倒时的短暂停顿；暂停界面里按 S / H 也能切换", func() -> bool: return FxPrefs.hitstop, func(v: bool) -> void: FxPrefs.hitstop = v)

	_section(col, "声音")
	_slider(col, "master", "主音量", func() -> float: return GameSettings.master, func(v: float) -> void:
		GameSettings.master = v
		GameSettings.apply())
	_slider(col, "music", "音乐", func() -> float: return GameSettings.music, func(v: float) -> void:
		GameSettings.music = v
		mnu.vw.apply_audio())
	_slider(col, "sfx", "音效总量", func() -> float: return GameSettings.sfx, func(v: float) -> void:
		GameSettings.sfx = v
		GameSettings.apply_audio())
	var titles := {"UI": "界面音效", "Combat": "战斗音效", "Ambient": "试听环境声"}
	for channel in titles:
		_slider(col, channel, titles[channel], func() -> float: return GameSettings.levels[channel], func(v: float) -> void:
			GameSettings.levels[channel] = v
			GameSettings.apply_audio())

	_section(col, "数据")
	col.add_child(text("存档位置：" + ProjectSettings.globalize_path("user://"), "LabelHint", 740))
	var r1 := HBoxContainer.new()
	r1.add_theme_constant_override("separation", Tok.SP_12)
	col.add_child(r1)
	r1.add_child(Kit.button("打开存档文件夹", "", func() -> void: OS.shell_open(ProjectSettings.globalize_path("user://"))))
	r1.add_child(Kit.button("删除生涯存档", "ButtonDanger", _delete_save))
	r1.add_child(Kit.button("重置记忆空间" if not Meta.is_new(Meta.load_archive()) else "清空全部进度", "ButtonDanger", _reset_meta))
	col.add_child(text("删除生涯存档：只删当前这一世，前世记忆和名人堂保留。重置记忆空间：清空前世记忆、解锁、名人堂和新手流程进度，回到第一次打开游戏的样子（想重走新手流程时用）。危险按钮要点两次。" if not Meta.is_new(Meta.load_archive()) else "删除生涯存档：只删当前的生涯。清空全部进度：连同开篇的进度一起清掉，回到第一次打开游戏的样子（想重看开篇时用）。危险按钮要点两次。", "LabelHint", 740))
	col.add_child(Kit.spacer(Tok.SP_12))
	var r2 := HBoxContainer.new()
	r2.add_theme_constant_override("separation", Tok.SP_12)
	col.add_child(r2)
	r2.add_child(Kit.button("恢复默认设置", "", _defaults))
	r2.add_child(Kit.label("", "LabelT2"))

func _apply_view() -> void:
	if mnu.vw.has_method("apply_style"):
		mnu.vw.apply_style()

func on_open() -> void:
	_sync()

func _section(col: VBoxContainer, title: String) -> void:
	col.add_child(Kit.spacer(Tok.SP_12))
	col.add_child(Kit.label(title, "LabelH"))
	var line := ColorRect.new()
	line.color = Tok.LINE
	line.custom_minimum_size = Vector2(0, 1)
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(line)

func _row(col: VBoxContainer, label: String, hint: String) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", Tok.SP_16)
	row.custom_minimum_size = Vector2(0, 40)
	col.add_child(row)
	var l := Kit.label(label, "LabelBody")
	l.custom_minimum_size = Vector2(150, 0)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(l)
	return row

func _toggle(col: VBoxContainer, key: String, label: String, hint: String, get_v: Callable, set_v: Callable) -> void:
	var row := _row(col, label, hint)
	var b := Switch.new()
	b.pressed.connect(func() -> void:
		set_v.call(not bool(get_v.call()))
		_save()
		_sync())
	row.add_child(b)
	var h := Kit.label(hint, "LabelHint")
	h.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(h)
	b.set_meta("get", get_v)
	_toggles[key] = b

## one of several: a click takes the next
func _choice(col: VBoxContainer, key: String, label: String, hint: String, names: Array, get_v: Callable, set_v: Callable) -> void:
	var row := _row(col, label, hint)
	var b := Kit.button("", "")
	b.custom_minimum_size = Vector2(130, 34)
	b.pressed.connect(func() -> void:
		set_v.call((int(get_v.call()) + 1) % names.size())
		_save()
		_sync())
	row.add_child(b)
	var h := Kit.label(hint, "LabelHint")
	h.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(h)
	b.set_meta("get", get_v)
	b.set_meta("names", names)
	_toggles[key] = b

func _slider(col: VBoxContainer, key: String, label: String, get_v: Callable, set_v: Callable) -> void:
	var row := _row(col, label, "")
	var s := HSlider.new()
	s.min_value = 0
	s.max_value = 100
	s.step = 5
	s.custom_minimum_size = Vector2(300, 28)
	s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	s.focus_mode = Control.FOCUS_NONE
	s.add_theme_stylebox_override("slider", _bar(Tok.BG0, Tok.LINE))
	s.add_theme_stylebox_override("grabber_area", _bar(Tok.CYAN, Tok.CYAN))
	s.add_theme_stylebox_override("grabber_area_highlight", _bar(Tok.CYAN, Tok.CYAN))
	s.value_changed.connect(func(v: float) -> void:
		set_v.call(v / 100.0)
		(_pct[key] as Label).text = "%d%%" % int(v)
		_save())
	# a click on the bar plays a sample so the level can be judged
	s.drag_ended.connect(func(_changed: bool) -> void:
		if key != "music":
			var channel := key if key in GameSettings.CHANNELS else "UI"
			mnu.vw.audio.play_effect("select", [mnu.vw.SND["select"]], 1.0, -5.0, 0.0, channel))
	row.add_child(s)
	var pl := Kit.label("", "LabelBody")
	pl.custom_minimum_size = Vector2(56, 0)
	pl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(pl)
	_pct[key] = pl
	s.set_meta("get", get_v)
	s.name = "slider_" + key

func _bar(bg: Color, border: Color) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(Tok.RADIUS_S)
	sb.content_margin_top = 4
	sb.content_margin_bottom = 4
	sb.anti_aliasing = true
	return sb

## controls show the stored values (without sending them back through the setters)
func _sync() -> void:
	for key in _toggles:
		var b: Button = _toggles[key]
		if b.has_meta("names"):
			b.text = b.get_meta("names")[int((b.get_meta("get") as Callable).call())]
			continue
		var on: bool = bool((b.get_meta("get") as Callable).call())
		b.text = "开" if on else "关"
		(b as Switch).on = on
	for key in _pct:
		var s: HSlider = find_child("slider_" + key, true, false)
		if s == null:
			continue
		var v: float = float((s.get_meta("get") as Callable).call()) * 100.0
		s.set_value_no_signal(v)
		(_pct[key] as Label).text = "%d%%" % int(v)

func _save() -> void:
	GameSettings.save_all()
	FxPrefs.save_prefs()

func _defaults() -> void:
	GameSettings.reset()
	_apply_view()
	mnu.vw.apply_audio()
	_sync()

func _delete_save() -> void:
	Save.delete()
	if mnu.app != null and mnu.app.lg != null:
		mnu.app.lg.season = {}

func _reset_meta() -> void:
	if FileAccess.file_exists(Meta.path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(Meta.path))


## a sliding switch with its word beside it. Blue = on: yellow means "do this now", and nothing here has to be done
class Switch extends Button:
	var k := 0.0
	var on := false:
		set(v):
			on = v
			if is_inside_tree() and DisplayServer.get_name() != "headless":
				create_tween().tween_method(_at, k, 1.0 if v else 0.0, 0.12)
			else:
				_at(1.0 if v else 0.0)
	func _init() -> void:
		focus_mode = Control.FOCUS_NONE
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		custom_minimum_size = Vector2(84, 34)
		size_flags_vertical = Control.SIZE_SHRINK_CENTER
		alignment = HORIZONTAL_ALIGNMENT_RIGHT
		var e := StyleBoxEmpty.new()
		e.content_margin_right = 6
		for q in ["normal", "hover", "pressed", "focus", "disabled"]:
			add_theme_stylebox_override(q, e)
		mouse_entered.connect(queue_redraw)
		mouse_exited.connect(queue_redraw)
	func _at(v: float) -> void:
		k = v
		queue_redraw()
	func _draw() -> void:
		var r := Rect2(0, size.y * 0.5 - 12.0, 46, 24)
		var off := Tok.BG2.lerp(Tok.T3, 0.45 if is_hovered() else 0.30)
		var hot := Tok.CYAN.lightened(0.10) if is_hovered() else Tok.CYAN
		var s := StyleBoxFlat.new()
		s.set_corner_radius_all(12)
		s.bg_color = off.lerp(hot, k)
		draw_style_box(s, r)
		draw_circle(Vector2(r.position.x + lerpf(12.0, 34.0, k), size.y * 0.5), 9.0, Color("FFFFFF"), true, -1.0, true)
