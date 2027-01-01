extends Node
## Compare the live mix with the alternative UI kits and original sounds.
const Director = preload("res://view/audio_director.gd")
const KITS := ["精致机械", "潮流电竞", "温暖生活", "卡通电竞", "游戏原声"]
const HEADINGS := ["机械", "电竞", "生活", "卡通", "原声"]
const THEMES := ["再来一局", "星火未眠", "逆转时刻", "游戏原曲"]
const ACTIONS := ["hover", "click", "swipe", "confirm", "stamp", "lock"]
const LABELS := ["悬停", "点击", "切页", "确认", "盖章", "锁定"]
const LETTERS := ["a", "b", "c", "d"]
var director: Director
var banks: Array = []
var songs: Array[AudioStream] = []
var heads: Array[Button] = []
var kit := 0
var sequence: Tween
var status: Label
var song_label: Label
var room_button: Button
var preview_db := -3.0

func build(panel) -> void:
	director = panel.app.vw.audio
	director.begin_preview()
	for i in KITS.size():
		var bank := {}
		for action in ACTIONS:
			if i == LETTERS.size():
				bank[action] = [load("res://sfx/ui_%s.wav" % action)]
			else:
				var path := "res://sfx/m1/%s_%s" % [LETTERS[i], action]
				bank[action] = [load(path + ".wav")]
				if action in ["hover", "click"]:
					bank[action].append(load(path + "2.wav"))
		banks.append(bank)
	songs.append_array(director.themes)
	songs.append(load("res://sfx/music.wav"))

	var bar = panel._section("主题曲  /  循环播放", "可叠加下方音效和网咖环境声。离开本页恢复原音乐。")
	for i in THEMES.size():
		panel._add(bar, THEMES[i], _music.bind(i))
	panel._add(bar, "停音乐", _music.bind(-1))
	song_label = panel._text("未播放", "LabelHint")
	panel.body.add_child(song_label)
	var grid := GridContainer.new()
	grid.columns = KITS.size() + 1
	grid.add_theme_constant_override("h_separation", Tok.SP_4)
	panel.body.add_child(grid)
	grid.add_child(Kit.label("选组", "LabelHint"))
	for i in KITS.size():
		var b := Kit.button(HEADINGS[i], "ButtonTab", _choose.bind(i))
		b.tooltip_text = KITS[i]
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_child(b)
		heads.append(b)
	for j in ACTIONS.size():
		grid.add_child(Kit.label(LABELS[j], "LabelBody"))
		for i in KITS.size():
			var letter := str(LETTERS[i]).to_upper() if i < LETTERS.size() else "原"
			var b := Kit.button(letter, "", _one.bind(i, j))
			b.tooltip_text = KITS[i] + " · " + LABELS[j]
			grid.add_child(b)
	status = panel._text("", "LabelHint")
	panel.body.add_child(status)
	bar = panel._section("模拟操作")
	panel._add(bar, "整组试听", _run.bind(false))
	panel._add(bar, "连点十次", _run.bind(true))
	panel._add(bar, "停音效", _stop)
	room_button = panel._add(bar, "开网咖声", _room)
	_slider(panel.body, "音乐", 80, func(v: float) -> void:
		AudioServer.set_bus_volume_db(AudioServer.get_bus_index("Music"), GameSettings.db(v * GameSettings.music)))
	_slider(panel.body, "界面", 70, func(v: float) -> void: preview_db = GameSettings.db(v))
	_slider(panel.body, "网咖", 35, func(v: float) -> void: director.ambient.volume_db = GameSettings.db(v) - 10.0)
	_choose(LETTERS.find("d"))

func _slider(parent: Control, title: String, value: int, change: Callable) -> void:
	var row := HBoxContainer.new()
	parent.add_child(row)
	row.add_child(Kit.label(title, "LabelHint"))
	var s := HSlider.new()
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.custom_minimum_size.y = 24
	s.focus_mode = Control.FOCUS_NONE
	s.value = value
	row.add_child(s)
	var pct := Kit.label("", "LabelHint")
	pct.custom_minimum_size.x = 54
	row.add_child(pct)
	s.value_changed.connect(func(v: float) -> void:
		pct.text = "%d%%" % int(v)
		change.call(v / 100.0))
	s.value_changed.emit(s.value)

func _music(i: int) -> void:
	director.play_music(songs[i] if i >= 0 else null)
	song_label.text = "正在播放  ·  " + THEMES[i] if i >= 0 else "未播放"

func _room() -> void:
	var p := director.ambient
	if p.playing:
		p.stop()
	else:
		p.stream = Director.looped(load("res://sfx/story/room.wav"))
		p.play()
	room_button.text = "关网咖声" if p.playing else "开网咖声"

func _choose(i: int) -> void:
	_stop()
	kit = i
	for n in heads.size():
		heads[n].theme_type_variation = &"ButtonTabOn" if i == n else &"ButtonTab"
	status.text = "当前组  ·  " + KITS[i]

func _one(i: int, j: int) -> void:
	_choose(i)
	_hit(j)

func _hit(j: int) -> void:
	var action: String = ACTIONS[j]
	director.play_effect("ui_" + action, banks[kit][action], 1.0, preview_db)
	status.text = KITS[kit] + "  ·  " + LABELS[j]

func _run(rapid: bool) -> void:
	_stop()
	sequence = create_tween().set_ignore_time_scale(true)
	for i in (10 if rapid else ACTIONS.size()):
		sequence.tween_callback(_hit.bind(1 if rapid else i))
		sequence.tween_interval(0.13 if rapid else 0.9)

func _stop() -> void:
	if sequence != null:
		sequence.kill()
	director.stop_effects()

func finish() -> void:
	_stop()
	GameSettings.apply_audio()
	director.end_preview()
