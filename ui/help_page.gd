extends "res://ui/menu_page.gd"
const MetaT = preload("res://game/league/meta.gd")
## 操作说明: keys in a match, how the career works, where the saves are. Static text only.

const Rounds = preload("res://game/rounds.gd")
const Core = preload("res://game/objectives/core.gd")

const KEYS := [
	["WASD", "移动"], ["鼠标", "瞄准"], ["左键", "普攻（按住连发）"], ["右键", "特色技能：按住看范围（能蓄力的会蓄力），松开释放"],
	["Q  E  R", "技能：按住看范围，松开释放；按住时点右键或 Esc 取消。标着「被动」的不用按"], ["1  2  3  4", "队长指挥：集合 / 开打 / 撤 / 守核心"], ["F / 中键", "指着对手：集火他；指着队友或自己：保护他"], ["B", "商店（回合开局的购买阶段）"], ["空格", "购买阶段：准备好了，马上开打"], ["C", "属性面板"], ["Tab", "计分板"],
	["Esc", "暂停；暂停时按 Q 退出，S / H 开关震动和顿帧"], ["F6", "AI 托管（想看 AI 怎么打时用）"], ["F11", "全屏 / 窗口"], ["F3", "显示帧率"],
]
var FLOW := [
	["回合制 3V3", "先赢 %d 个回合。每回合开局在购买阶段买装备；中央核心开放后，没有对手在圈里时站满 %s 秒就占领核心，占领核心或全歼对手赢下回合。推车图上没有核心，把小车推进对面的门就赢下回合。乱战图不分回合：打三小节比总分，击倒得分，倒下几秒后自动复活。倒下的人可以花金币买活，%d 秒后归队，越买越贵，每队每张图共 %d 次。" % [Rounds.ROUNDS_TO_WIN, String.num(Core.CAPTURE_TIME, 1).trim_suffix(".0"), int(Rounds.REVIVE_TIME), Rounds.REVIVES_PER_MAP]],
	["落后时", "队友倒下，活着的人会回血、技能冷却减半、伤害更高；自己这一侧还会出现能量球，捡到它，队友当场归队。对手也会来抢。占点图的边缘会不断刷出补血、补蓝和增益道具，走过去就能捡。大招的冷却跨回合保留，想好再放。"],
	["生涯", "你是星火网咖战队的队长兼选手：训练、转会、续约、应付资金，一路从城市赛打到世界赛。%s"],
	["比赛日", "每张图 4 选 3 登场。默认只亲手打关键的那张图，其余直接出结果；想全打，在赛前界面切换。亲自上场时，主角的能力会影响你的手感：操作越高出手越准，反应越快转身越快。配合越高的队友，听你指挥越快。"],
	["自由对战", "不走生涯，直接选英雄和地图打一场 3V3，用来练手感和熟悉英雄。"],
]

func build() -> void:
	var scroll := ScrollContainer.new()
	scroll.set_anchors_preset(Control.PRESET_FULL_RECT)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	body.add_child(scroll)
	var center := CenterContainer.new()
	center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(center)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 48)
	center.add_child(row)
	var left := VBoxContainer.new()
	left.custom_minimum_size = Vector2(520, 0)
	left.add_theme_constant_override("separation", Tok.SP_8)
	row.add_child(left)
	left.add_child(Kit.label("对战操作", "LabelH"))
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", Tok.SP_24)
	grid.add_theme_constant_override("v_separation", Tok.SP_8)
	left.add_child(grid)
	for k in KEYS:
		var kl := Kit.label(str(k[0]), "LabelBody")
		kl.add_theme_color_override("font_color", Tok.AMBER)
		kl.custom_minimum_size = Vector2(90, 0)
		grid.add_child(kl)
		grid.add_child(text(str(k[1]), "LabelT2", 400))
	var right := VBoxContainer.new()
	right.custom_minimum_size = Vector2(520, 0)
	right.add_theme_constant_override("separation", Tok.SP_8)
	row.add_child(right)
	right.add_child(Kit.label("玩法", "LabelH"))
	for f in FLOW:
		right.add_child(Kit.label(str(f[0]), "LabelBody"))
		right.add_child(text(str(f[1]).replace("%s", "重生带来的「前世记忆」是一局之内的信息差，也是局外的成长货币。" if not MetaT.is_new(MetaT.load_archive()) else ""), "LabelT2", 500))
	right.add_child(Kit.spacer(Tok.SP_8))
	right.add_child(text("存档每次推进自动保存。试玩中发现的问题，记下「哪里无聊、哪里看不懂、哪里想跳过」就够了。", "LabelHint", 500))
