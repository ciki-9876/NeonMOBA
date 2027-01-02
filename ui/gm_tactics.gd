extends CanvasLayer
## Opened only by GM > 待测. The existing game still owns stepping, controls, HUD,
## shop and camera. This layer observes play and handles only comparison controls.
const Compare = preload("res://sim/tactics/gm_compare.gd")
const C = preload("res://game/consts.gd")
const Save = preload("res://game/save.gd")
const FOCUS := [
	"看换点前谁先走、谁留下。守点更积极也可能增加阵亡。",
	"看谁捡电、谁护送、回程是否让路。",
	"看停推后谁补位。R7 停推后六秒恢复率仍有退步。",
	"看跟兵破盾与回防。R7 换输出适应低于 R6。",
	"看争大箱、残血撤离与队友补位。"
]
var panel
var app
var model := Compare.new()
var current := {}
var held_round
var badge: PanelContainer
var caption: Label
var rows: Label
var recent: Label
var detail := true
var previous_cfg := {}

func _ready() -> void:
	panel = get_parent()
	app = panel.app
	layer = 99
	visible = false
	set_process(false)
	set_process_input(false)
	badge = PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color(Tok.BG0, 0.88)
	style.border_color = Tok.ACC
	style.border_width_left = 3
	style.set_corner_radius_all(5)
	style.set_content_margin_all(8)
	badge.add_theme_stylebox_override("panel", style)
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(badge)
	var col := VBoxContainer.new()
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	badge.add_child(col)
	caption = _line(col, Tok.WARN)
	rows = _line(col, Tok.T1)
	recent = _line(col, Tok.T2)
	badge.position = Vector2(14, 218)

func _line(col, tint: Color) -> Label:
	var l := Kit.label("")
	l.add_theme_font_size_override("font_size", 14)
	l.add_theme_color_override("font_color", tint)
	col.add_child(l)
	return l

func active() -> bool:
	return held_round != null

func allowed() -> bool:
	return active() or (app.gm.state == C.S.MENU and not Save.sandbox and not app.lg.in_match)

func _option(box, title: String, pressed: bool, cb: Callable) -> void:
	panel._add(box, title, cb, "", true, "ButtonTabOn" if pressed else "ButtonTab")

func choose(field: String, value) -> void:
	model.set(field, value)
	panel.refresh()

func _mask() -> void:
	model.new_mask(not model.blind)
	panel.refresh()

func reveal() -> void:
	model.revealed = true
	if active():
		_update(true)
	panel.refresh()

func _details() -> void:
	detail = not detail
	if active():
		_update(true)
	panel.refresh()

func _where() -> String:
	return ["观战 · 右队" if current.right else "观战 · 左队", "实操 · 测队友", "实操 · 测对手"][current.mode]

func configure() -> void:
	panel.state_lbl.text = ""
	var title := Kit.label("R7    /    战术 AI 对照", "LabelBody")
	title.add_theme_color_override("font_color", Tok.WARN)
	panel.body.add_child(title)
	if not allowed():
		panel._section("请从主菜单进入", "先退出当前对局或生涯，再从 GM → 待测 打开。当前进度会保留。")
		return
	var f
	if active():
		f = panel._section("本局   %s    %s    %s    %d" % [Compare.TITLES[current.arena], _where(),
			model.label(current.index), current.seed])
		panel._add(f, "查看结果" if app.gm.state == C.S.END else "继续本局", panel.close)
		panel._add(f, "收起行动" if detail else "展开行动", _details)
		panel._add(f, "退出对照", leave)
	f = panel._section("01    地图与阵容     ·     种子 %d" % model.match_seed())
	for i in Compare.TITLES.size():
		_option(f, Compare.TITLES[i], model.arena == i, choose.bind("arena", i))
	var a := "  ".join(model.heroes(0))
	var b := "  ".join(model.heroes(3))
	f = panel._section("A    "+a+"      /      B    "+b)
	for i in 3:
		_option(f, "第 %d 组"%(i+1), model.sample == i, choose.bind("sample", i))
	f = panel._section("02    比较对象     ·     另一方固定原版")
	for i in 3:
		_option(f, ["观战", "我测队友", "我测对手"][i], model.mode == i, choose.bind("mode", i))
	if model.mode == 0:
		panel._add(f, "换边 · A 在右" if model.flipped else "换边 · A 在左", choose.bind("flipped", not model.flipped))
	else:
		f = panel._section("我操控 A 队    ·    左侧固定，保留手动操作")
		for i in 3:
			_option(f, model.heroes(0)[i], model.slot == i, choose.bind("slot", i))
	f = panel._section("03    选择版本，从开局重放", FOCUS[model.arena])
	for i in 3:
		panel._add(f, model.label(i), launch.bind(i), "", true, "ButtonPrimary")
	if model.blind and not model.revealed:
		panel._add(f, "揭晓", reveal)
	if not active():
		panel._add(f, "取消盲测" if model.blind else "开始盲测", _mask)
	elif not model.blind or model.revealed:
		panel._add(f, "重新盲测" if model.revealed else "盲测新局", _blind_launch)
	if active() and not model.notes.is_empty():
		panel._section("最近事件    ·    "+("我方" if current.mode else "A 队"), "\n".join(model.notes))
	else:
		panel.body.add_child(panel._text("点 GM 切换或退出。甲乙丙各对应一版，揭晓前顺序固定。", "LabelHint"))
	for hint in panel.body.find_children("*", "Label", true, false):
		if hint.theme_type_variation == &"LabelHint":
			hint.add_theme_color_override("font_color", Tok.T2)
			hint.add_theme_font_size_override("font_size", 14)

func _blind_launch() -> void:
	model.new_mask(true)
	launch(0)

func launch(index: int) -> void:
	if not allowed():
		return
	var g = app.gm
	if not active():
		previous_cfg = g.last_cfg
	else:
		_release()
	panel._reset_stage()
	panel.close()
	app.acc = 0.0
	current = model.setup(g, index)
	held_round = g.rounds
	g.world_cleared.connect(_cleared, CONNECT_ONE_SHOT)
	panel.tab = "r7_compare"
	set_process_input(true)
	set_process(true)
	visible = true
	_update(true)

func _release() -> void:
	if app.gm.world_cleared.is_connected(_cleared):
		app.gm.world_cleared.disconnect(_cleared)
	if held_round != null:
		held_round.obj.r = null
		held_round = null

func _cleared() -> void:
	_release()
	app.gm.god = false
	current.clear()
	model = Compare.new()
	app.gm.last_cfg = previous_cfg
	previous_cfg = {}
	visible = false
	set_process_input(false)
	set_process(false)
	panel.tab = "check" if panel.tab == "r7_compare" else panel.tab
	Engine.time_scale = 1.0

func leave() -> void:
	panel.close()
	app.gm.paused = false
	app.mnu._show_menu()

func _input(ev: InputEvent) -> void:
	if not active() or not (ev is InputEventKey and ev.pressed and not ev.echo):
		return
	var key: int = ev.physical_keycode
	if panel.drawer.visible:
		if key != KEY_QUOTELEFT and ev.keycode != KEY_ESCAPE:
			get_viewport().set_input_as_handled()
		return
	if key == KEY_F6:
		# F6 would hand the player to the legacy bot in a mixed team.
		get_viewport().set_input_as_handled()
	elif app.gm.state == C.S.END and key in [KEY_R, KEY_SPACE, KEY_ENTER, KEY_KP_ENTER]:
		get_viewport().set_input_as_handled()
		if app.gm.dead_timer > 0.6:
			if key == KEY_R:
				model.arena = current.arena
				model.sample = current.seed % 1000
				model.mode = current.mode
				model.flipped = current.right
				model.slot = current.slot
				launch(current.index)
			else:
				panel.open("r7_compare")

func _process(_delta: float) -> void:
	visible = not panel.drawer.visible and not app.shp.shop_open and not app.hd.board.visible
	if visible:
		_update(false)

func _update(force: bool) -> void:
	var before := model.stamp
	model.observe(app.gm, current, force)
	if not force and model.stamp == before:
		return
	caption.text = "%s   %s   %s" % [Compare.TITLES[current.arena], model.label(current.index), _where()]
	if current.mode == 2:
		caption.text += "  ·  我方行动"
	rows.visible = detail
	recent.visible = detail
	rows.text = "\n".join(model.actions)
	recent.text = model.notes[0] if not model.notes.is_empty() else "点 GM  切换版本"
