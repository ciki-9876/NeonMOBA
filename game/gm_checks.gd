extends RefCounted
## GM 测试台的「待测」清单：每一项都要真人在画面上看过或打过才算数（自动测试和 AI 对打测不出来）。
## 做完一个需要亲手试的功能，就在 LIST 里加一行；用户标过「通过」的项目，关闭对应决策时从这里删掉。
##   id: 结果按它存在 user://gm_checks.cfg；go: ui/gm_panel.gd 的 _go() 里的动作；how: 看什么、怎么判断
const PATH := "user://gm_checks.cfg"

const LIST := [
	{"id": "space", "new": true, "title": "战斗空间（场地、技能距离、镜头）", "go": "space", "how": "默认是新数值：场地 +20%，技能距离和范围 +25%，身体占位 +30%，撞上站着的对手时走的人让路，镜头更高。在「对战」页可以逐项换档，「局内」页能马上换镜头高度、用新设置重开。看四件事：走位空间够不够、技能躲不躲得开、能不能用身体挡人、镜头高度舒不舒服。AI 和平衡还没有重调，胜负不用在意。"},
	{"id": "core_fill", "new": true, "title": "占点进度和放不出技能的提示", "go": "space", "how": "站进核心看整个圆的填色和圈下方的百分比；没蓝、被晕、被沉默、冷却时按技能，看头顶和技能栏的提示够不够明显、会不会太吵。"},
	{"id": "own_hit", "new": true, "title": "普攻音效和飘字大小", "go": "charge", "how": "打木桩听自己的普攻命中声，再打一局团战：别人的普攻声应该退到背景里，和你无关的飘字只有一半大。"},
	{"id": "end_scene", "new": true, "title": "对局结束动画和详细数据", "go": "space", "how": "在「局内」页把比分跳到 3 : 3，再点「本回合我方赢」。看全场英雄的庆祝和沮丧、约 3 秒后的数据表：每个技能的伤害对不对得上感觉。"},
	{"id": "skill_card", "new": true, "title": "技能说明小窗", "go": "duel", "how": "禁选页、主菜单英雄卡、图鉴、对战技能栏、结算数据表，把鼠标放到技能图标上都应该弹出说明。看内容够不够、挡不挡东西。"},
	{"id": "sell", "new": true, "title": "本回合买的装备原价出售", "go": "shop", "how": "买一件再右键卖掉，应该一分不少；上一回合买的退一半；这回合只升了一级的，升级的钱全退、其余退一半。"},
	{"id": "dress", "new": true, "title": "界面暗纹、边框和装饰", "go": "career_s1w4", "how": "打开电脑，把每个应用点一遍，再打一场系列赛看地图禁选、首发和结算。看四件事：每一类页面分不分得清；暗纹会不会抢字；边框装饰太多还是太少；按 F3 看帧率掉不掉。"},
	{"id": "orders", "new": true, "title": "队长指挥", "go": "orders", "how": "亲手打，按 1–4 指挥全队，指着对手或队友按 F。看按键顺不顺手、会不会误按、哪个指令从来不用；再去「对战」页把我方能力从 6 换成 18，看队友反应快慢感觉得到吗。推车图上 4 是「推车」。"},
	{"id": "hold", "new": true, "title": "按住预览、松开释放", "go": "charge", "how": "对着木桩按住 Q、R，看范围画得准不准、够不够清楚；松开才放出去。按住时点右键或 Esc 取消。看手感会不会觉得慢。"},
	{"id": "hitbox", "new": true, "title": "受击判定变大", "go": "charge", "how": "让瞄准线从木桩脚底圈的边上擦过去。圈内和圈边稍外一点都该打中。"},
	{"id": "shop", "new": true, "title": "装备分叉升级", "go": "shop", "how": "每个人两万金，商店已经打开。把几种装备升到满级，看两边怎么选说得清不清楚、点错了撤销顺不顺；换另一套推荐打法再打一局，看打法有没有真的不一样。"},
	{"id": "brawl", "new": true, "title": "乱战 · 王座", "go": "brawl", "how": "亲手打一张图，约 4 分钟。看复活节奏急不急、王座值不值得抢、王冠会不会让人不敢打、空投来不来得及去；落后时觉得追得回来吗。「局内」页可以让空投马上来、把一节跳到最后 5 秒。"},
	{"id": "cart", "new": true, "title": "推车 · 长街", "go": "cart", "how": "亲手推一张图。看车速合不合适、站到车边的感觉、小车挡不挡视线、快输时能不能追回来。"},
	{"id": "nolevel", "new": true, "title": "去掉等级以后", "go": "nolevel", "how": "开局就有全部技能，大招是原来的满级。看大招会不会太强，血条左边的职业标志认不认得出。"},
	{"id": "charge", "title": "右键蓄力", "go": "charge", "how": "对着木桩按住右键再松开。看蓄力条、镜头拉高和松手时机。"},
	{"id": "revive", "title": "读秒复活和能量球", "go": "revive", "how": "开打后回到「局内」页，点「我倒下」「队友倒下」。看 R 复活的提示、能量球认不认得出、捡了有没有感觉。"},
	{"id": "hands", "title": "亲自上场的手感", "go": "hands_low", "how": "用能力 6 的选手打几回合，再去「对战」页把我方能力换成 18 打同一个英雄。看准头和转身的差别明不明显、烦不烦人。"},
	{"id": "watch", "title": "观战联赛", "go": "watch", "how": "看一张图。看导演镜头跟得上吗、选手卡和解说读得过来吗、V 换镜头和 X 加速。"},
	{"id": "bp", "title": "地图和英雄禁选", "go": "veto", "how": "走完禁图、首发、禁选英雄、对阵。看倒计时、自动锁定、AI 建议有没有用。"},
	{"id": "result", "title": "单图和系列赛结算", "go": "series_result", "how": "看数据和「这场的关键」说得对不对、好不好懂。"},
	{"id": "newbie", "title": "新手流程", "go": "tut_0", "how": "从头玩一遍，约 25 分钟。看哪里无聊、哪里看不懂；想跳着看，去「剧情」页选某一幕。"},
	{"id": "s1", "title": "S1 前四周", "go": "career_city", "how": "从城市赛玩到第 4 周左右。看目标清不清楚、训练和成长看不看得懂、节奏拖不拖。"},
	{"id": "reward", "title": "三选一奖励", "go": "reward", "how": "看三个选项好不好选、拿到以后有没有感觉。"},
	{"id": "weekend", "title": "周末事件", "go": "weekend", "how": "选一张周末卡玩完。看选项的后果说得清不清楚。"},
	{"id": "transfer", "title": "转会周", "go": "career_window", "how": "看合同到期、业内传闻、抢签和「结束转会周」这几步顺不顺。"},
	{"id": "promo", "title": "夺冠升级", "go": "career_champion", "how": "看庆祝够不够、升级以后要做什么清不清楚。"},
	{"id": "worlds", "title": "世界赛", "go": "career_worlds", "how": "打小组赛。看外赛区宿敌的台词、小组形势页。"},
	{"id": "ending", "title": "生涯结算和记忆空间", "go": "career_end", "how": "看结局、人物志、前世记忆点数和解锁树。"},
	{"id": "hard", "title": "难度", "go": "career_s1w1", "how": "亲自打前两个赛季。记下哪一段太难或太简单。"},
]

static func load_marks() -> Dictionary:
	var cf := ConfigFile.new()
	var out := {}
	if cf.load(PATH) == OK:
		for id in cf.get_section_keys("mark") if cf.has_section("mark") else []:
			out[id] = {"mark": str(cf.get_value("mark", id, "")), "note": str(cf.get_value("note", id, ""))}
	return out

static func save_marks(m: Dictionary) -> void:
	var cf := ConfigFile.new()
	for id in m:
		cf.set_value("mark", id, str(m[id].get("mark", "")))
		cf.set_value("note", id, str(m[id].get("note", "")))
	cf.save(PATH)

## the results as text, to paste into the chat
static func report(m: Dictionary) -> String:
	var out := ["GM 待测结果（%s）" % str(ProjectSettings.get_setting("application/config/version", "dev"))]
	for it in LIST:
		var r: Dictionary = m.get(it["id"], {})
		var note: String = str(r.get("note", ""))
		out.append("- %s：%s%s" % [it["title"], {"ok": "通过", "bad": "有问题"}.get(str(r.get("mark", "")), "没测"), ("。" + note) if note != "" else ""])
	return "\n".join(PackedStringArray(out))
