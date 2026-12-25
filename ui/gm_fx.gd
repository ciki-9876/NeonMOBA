extends CanvasLayer
## GM 测试台的「特效巡演」：18 个英雄的右键、Q、R 逐个放给你看；「六人齐放」每 3.5 秒让场上六个人同时放大招，用来看乱不乱、掉不掉帧。
## 用的是木桩练习那种对局（没有核心和时间限制），全员不死、不动，不碰存档。
const DB := preload("res://heroes_db.gd")
const Kit := preload("res://ui/kit/kit.gd")
const SK := ["w", "q", "r"]
const KEY_NAME := {"w": "右键", "q": "Q", "r": "R"}
const HOLD := 3.2            # seconds a skill gets
const SPOTS := [Vector2(-170, 60), Vector2(-300, -120), Vector2(-90, 210), Vector2(150, -10), Vector2(280, -110), Vector2(300, 100)]

var app
var all_at_once := false
var i := 0                    # 0 .. 53
var t := 0.0
var auto := true
var loaded := -1              # which six heroes are on the stage
var lbl: Label
var auto_btn: Button
var stat: Label               # 六人齐放: what the last round of ultimates cost
var frames: Array = []        # seconds of every frame since the last throw

func setup(a, together: bool) -> void:
	app = a
	all_at_once = together
	layer = 60

func _ready() -> void:
	var p := Kit.panel("PanelFloat")
	add_child(p)
	p.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	p.offset_top = 92
	p.grow_horizontal = Control.GROW_DIRECTION_BOTH
	var col := VBoxContainer.new()
	p.add_child(col)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", Tok.SP_8)
	col.add_child(row)
	lbl = Kit.label("", "LabelH")
	lbl.custom_minimum_size = Vector2(270, 0)
	row.add_child(lbl)
	if not all_at_once:
		row.add_child(Kit.button("上一个", "", _go.bind(-1)))
		row.add_child(Kit.button("再放一次", "", _go.bind(0)))
		row.add_child(Kit.button("下一个", "", _go.bind(1)))
		row.add_child(Kit.button("换英雄", "", func() -> void: _go(3 - i % 3)))
		auto_btn = Kit.button("停在这个", "", func() -> void:
			auto = not auto
			auto_btn.text = "停在这个" if auto else "自动播放")
		row.add_child(auto_btn)
	else:
		row.add_child(Kit.button("换一组英雄", "", func() -> void:
			frames.clear()
			_go(18)))
		var hide_btn := Kit.button("隐藏特效")
		hide_btn.pressed.connect(func() -> void:
			var fx: Node3D = app.vw.fxl
			fx.visible = not fx.visible
			hide_btn.text = "隐藏特效" if fx.visible else "显示特效")
		row.add_child(hide_btn)
		stat = Kit.label("正在量第一轮…", "LabelHint")
		col.add_child(stat)
	row.add_child(Kit.button("结束", "", stop))
	_go(0)

func stop() -> void:
	queue_free()
	app.vw.fxl.visible = true
	app.gm.god = false
	app.mnu._show_menu()

func _go(d: int) -> void:
	i = posmod(i + d, DB.ORDER.size() * 3)
	t = 0.0

func _stage() -> void:
	var gm = app.gm
	var k: int = i / 3 / 6
	if loaded != k or gm.rounds == null:
		loaded = k
		var ids := []
		for q in 6:
			ids.append(DB.ORDER[(k + q * 3) % DB.ORDER.size()] if all_at_once else DB.ORDER[k * 6 + q])
		gm._start_rounds(ids.slice(0, 3), ids.slice(3, 6), 1, 7, {"map": "core_open", "practice": true})
		gm.god = true
	var me: int = i / 3 % 6
	for q in 6:
		var h = gm.heroes[q]
		h.ai = null
		h.god = true
		h.ctl_move = Vector2.ZERO
		h.ctl_fire = false
		h.interrupt()
		h.dash = {}
		h.buffs = {}
		h.barrier = 0.0
		h.hp = h.max_hp
		h.mana = h.mana_max
		for x in ["stun", "slow", "silence", "mark", "charged"]:
			h.set(x, 0.0)
		for x in h.cds:
			h.cds[x] = 0.0
		h.kit.round_reset()
		# the caster stands left, his opponents right of the middle, whichever team he plays for
		var slot: int = q
		if not all_at_once:
			var mine: bool = q / 3 == me / 3
			slot = (posmod(q % 3 - me % 3, 3)) if mine else 3 + q % 3
		h.position = SPOTS[slot]
		h.face = 0.0 if slot < 3 else PI
		h.ctl_aim = h.position + Vector2.from_angle(h.face) * 300.0

func _cast(h, s: String) -> void:
	var st: Dictionary = h.sdef[s]
	var aim := Vector2(200, 0) if h.position.x < 0.0 else Vector2(-180, 30)
	if str(st["type"]) == "ally":
		for u in app.gm.heroes:
			if u.team == h.team and u != h and absf(u.position.y) > 50.0:
				aim = u.position
	h.face = (aim - h.position).angle()
	h.ctl_aim = aim
	h._finish_cast(s, h.soft_target(s), aim, 1.0)

## the cost of one round: average, the slow end, and how sharp the 3D picture is drawn at the moment (view3d.gd _adapt)
func _report() -> void:
	if frames.size() < 10:
		return
	var sum := 0.0
	for x in frames:
		sum += x
	var a: Array = frames.duplicate()
	a.sort()
	var sharp: float = app.vw.sv.scaling_3d_scale
	stat.text = "上一轮：平均 %.1f 毫秒 · 最慢的 1/20 在 %.1f 毫秒以上 · 最慢一帧 %.1f · 清晰度 %d%%%s" % [
		sum / a.size() * 1000.0, a[int(a.size() * 0.95)] * 1000.0, a[-1] * 1000.0, roundi(sharp * 100.0), "" if app.vw.fxl.visible else " · 特效已隐藏"]
	print("六人齐放 第 %d 组 " % (i / 18 + 1), stat.text)
	frames.clear()

func _process(d: float) -> void:
	var gm = app.gm
	if all_at_once and t > 0.45:
		frames.append(d / maxf(Engine.time_scale, 0.01))
	if t == 0.0:
		if all_at_once:
			_report()
		_stage()
		if all_at_once:
			lbl.text = "六人齐放大招（按 F3 看帧率）"
		else:
			var hd: Dictionary = DB.HEROES[DB.ORDER[i / 3]]
			var s: String = SK[i % 3]
			lbl.text = "%s · %s %s" % [hd["short"], KEY_NAME[s], hd["skills"][s]["name"]]
	var t1: float = t + d
	if t < 0.45 and t1 >= 0.45 and gm.heroes.size() == 6:
		if all_at_once:
			for h in gm.heroes:
				_cast(h, "r")
		else:
			_cast(gm.heroes[i / 3 % 6], SK[i % 3])
	t = t1
	app.vw.cam.position = Vector2(40, 20)
	if t > (HOLD + (1.2 if SK[i % 3] == "r" else 0.0)) and (auto or all_at_once):
		_go(0 if all_at_once else 1)
