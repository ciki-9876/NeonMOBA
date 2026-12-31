extends RefCounted
## GM 测试台的「待测」清单：每一项都要真人在画面上看过或打过才算数（自动测试和 AI 对打测不出来）。
## 做完一个需要亲手试的功能，就在 LIST 里加一行；用户标过「通过」的项目，关闭对应决策时从这里删掉。
##   id: 结果按它存在 user://gm_checks.cfg；go: ui/gm_panel.gd 的 _go() 里的动作；how: 看什么、怎么判断
##   date: 发布日期 = 哪天能在这里测到（新加的写当天，放最上面；大改以后要重测的，改成重测那天）
const PATH := "user://gm_checks.cfg"

const LIST := [
	{"id": "twin_towers", "date": "2026-12-31", "new": true, "title": "双路推塔 · 城墙", "go": "twin_towers", "how": "跟着小兵推倒对手的塔，再拆基地。附近没有自己的小兵时，塔只受一成伤害。打一整局，看六件事：小兵值不值得清、一个大招清光一波会不会没意思；塔打人疼不疼；知不知道什么时候能推；想不想跑去另一路帮忙；小兵加技能乱不乱；按 F3 看掉不掉帧。「局内」页可以马上来一波大兵、把四座塔打到两成血。"},
	{"id": "charge_works", "date": "2026-12-31", "new": true, "title": "充能战 · 工厂", "go": "charge_works", "how": "抢中间出来的电池，送回自己的大炮，每 4 节自动开一炮得 1 分，先到 7 分赢。每人最多带 3 节，越多越慢，倒下全掉。打一整局，看五件事：你会不会犹豫拿 1 节就走还是攒 3 节；背着几节看不看得清；开炮有没有得分的感觉；去对面拔电池值不值；带着电池用位移技能会不会太好跑。「局内」页可以直接给自己 3 节、把双方大炮装到 3 节。"},
	{"id": "rails", "date": "2026-12-31", "new": true, "title": "双路推车 · 铁道", "go": "rails", "how": "每队一辆车，你的车走上路，对手的走下路。站在自己车旁它就前进，站到对手车旁它慢一半，先到终点赢。打一整局，看五件事：你会不会想过去拦对手的车，还是各推各的；两边来回跑远不远；车速合不合适；车挡不挡路；顶上两条进度条看不看得懂。AI 分工故意做得简单。「局内」页可以把车挪到快到终点。"},
	{"id": "zone_any", "date": "2026-12-30", "new": true, "title": "移动据点：换规则、AI 分工", "go": "zone", "how": "规则改成「圈里有自己人就每秒得 1 分，双方各算各的，站几个人都一样」，先到 180 分赢。AI 改成一人占圈、一人守对手来的路口、一人在侧面。打一整局，看五件事：还挤不挤；你愿不愿意离开圈去守路口；双方一起涨分时，把对手赶出圈的感觉够不够；队友散开后，帮不帮得上你；一局约 5 分钟长不长。「局内」页可以随时换回第一版规则对比，AI 会跟着换。"},
	{"id": "cafe", "date": "2026-12-30", "new": true, "title": "可走动的网咖", "go": "career_s1w4", "how": "在网咖里走一圈：WASD、Shift 快走、点地面、滚轮拉近。试着往墙和桌子上撞；坐下开电脑，再点「下机」看镜头。看走路顺不顺、会不会卡住、镜头晃不晃眼。"},
	{"id": "cafe_talk", "date": "2026-12-30", "new": true, "title": "和人说话、日常小事", "go": "career_s1w4", "how": "头上有黄色感叹号的人今天有事找你。再去「生涯」页「网咖」一栏点几件小事看看。看台词像不像本人、选项想不想选、会不会变成每天的作业。"},
	{"id": "cafe_build", "date": "2026-12-30", "new": true, "title": "设施的四个样子", "go": "career_s1w4", "how": "「生涯」页加 100000 资金，把四个区域从 0 级一级一级建到 3 级。看每一级认不认得出变化、哪一级不值这个钱。再切一次白天和晚上。"},
	{"id": "packs", "date": "2026-12-29", "new": true, "title": "场地道具（占点图）", "go": "space", "how": "开打 8 秒后，场地外圈会轮流刷出补血包、补蓝瓶和强攻 / 疾行 / 坚守，场上最多三个。看认不认得出是什么、值不值得跑过去抢、会不会让人不管核心。"},
	{"id": "buyback", "date": "2026-12-29", "new": true, "title": "买活：3 秒，要花金币", "go": "revive", "how": "倒下后按 R 买活：第一次 500 金，以后每次多 250，全队每图 5 次，3 秒回到出生点。看价钱贵不贵、3 秒是不是太快、商店里那句「买活的钱够不够」有没有用。"},
	{"id": "windows", "date": "2026-12-29", "new": true, "title": "电脑桌面和窗口", "go": "career_s1w4", "how": "打开电脑，同时开三四个软件：拖标题栏、拉边和右下角、双击标题栏、拖到顶边、最小化再点任务栏。看跟不跟手、会不会拖丢；再点左下角「下机」。"},
	{"id": "apps", "date": "2026-12-29", "new": true, "title": "十个软件", "go": "career_s1w4", "how": "每个软件都点一遍，和它参考的真软件比：找东西顺不顺、有没有看不懂的字、哪一页还是太空或太挤。搜索、筛选、排序都试一下。"},
	{"id": "phone2", "date": "2026-12-29", "new": true, "title": "安卓手机", "go": "career_s1w4", "how": "拿起手机：解锁、主屏、每个应用、返回键、最近任务、放下手机。看有没有东西伸出机身、返回键的走法合不合习惯。"},
	{"id": "desktalk", "date": "2026-12-29", "new": true, "title": "主动聊天、自己加日程、开直播", "go": "career_s1w4", "how": "在飞讯里找队友聊两次，在日历里给晚上加两件事（试试拖到别的日子），在直播助手里播一场。看会不会变成每天必点的任务，回话像不像本人。"},
	{"id": "light", "date": "2026-12-29", "new": true, "title": "亮色模式", "go": "career_s1w4", "how": "任务栏右边的太阳图标切换。把软件、手机、主菜单、地图和英雄禁选、一局对战的面板各看一眼，找看不清的字和没跟着变的地方。"},
	{"id": "dress", "date": "2026-12-29", "new": true, "title": "界面暗纹、边框和装饰", "go": "career_s1w4", "how": "打开电脑，把每个应用点一遍，再打一场系列赛看地图禁选、首发和结算。看四件事：每一类页面分不分得清；暗纹会不会抢字；边框装饰太多还是太少；按 F3 看帧率掉不掉。"},
	{"id": "shop", "date": "2026-12-25", "new": true, "title": "装备分叉升级", "go": "shop", "how": "每个人两万金，商店已经打开。把几种装备升到满级，看两边怎么选说得清不清楚、点错了撤销顺不顺；换另一套推荐打法再打一局，看打法有没有真的不一样。"},
	{"id": "orders", "date": "2026-12-24", "new": true, "title": "队长指挥", "go": "orders", "how": "亲手打，按 1–4 指挥全队，指着对手或队友按 F。看按键顺不顺手、会不会误按、哪个指令从来不用；再去「对战」页把我方能力从 6 换成 18，看队友反应快慢感觉得到吗。推车图上 4 是「推车」。"},
	{"id": "hold", "date": "2026-12-24", "new": true, "title": "按住预览、松开释放", "go": "charge", "how": "对着木桩按住 Q、R，看范围画得准不准、够不够清楚；松开才放出去。按住时点右键或 Esc 取消。看手感会不会觉得慢。"},
	{"id": "hitbox", "date": "2026-12-24", "new": true, "title": "受击判定变大", "go": "charge", "how": "让瞄准线从木桩脚底圈的边上擦过去。圈内和圈边稍外一点都该打中。"},
	{"id": "brawl", "date": "2026-12-24", "new": true, "title": "乱战 · 王座", "go": "brawl", "how": "亲手打一张图，约 4 分钟。看复活节奏急不急、王座值不值得抢、王冠会不会让人不敢打、空投来不来得及去；落后时觉得追得回来吗。「局内」页可以让空投马上来、把一节跳到最后 5 秒。"},
	{"id": "cart", "date": "2026-12-24", "new": true, "title": "推车 · 长街", "go": "cart", "how": "亲手推一张图。看车速合不合适、站到车边的感觉、小车挡不挡视线、快输时能不能追回来。"},
	{"id": "nolevel", "date": "2026-12-24", "new": true, "title": "去掉等级以后", "go": "nolevel", "how": "开局就有全部技能，大招是原来的满级。看大招会不会太强，血条左边的职业标志认不认得出。"},
	{"id": "charge", "date": "2026-12-24", "title": "右键蓄力", "go": "charge", "how": "对着木桩按住右键再松开。看蓄力条、镜头拉高和松手时机。"},
	{"id": "revive", "date": "2026-12-24", "title": "救援能量球", "go": "revive", "how": "开打后回到「局内」页，点「我倒下」「队友倒下」。看能量球认不认得出、捡了有没有感觉。"},
	{"id": "hands", "date": "2026-12-24", "title": "亲自上场的手感", "go": "hands_low", "how": "用能力 6 的选手打几回合，再去「对战」页把我方能力换成 18 打同一个英雄。看准头和转身的差别明不明显、烦不烦人。"},
	{"id": "watch", "date": "2026-12-24", "title": "观战联赛", "go": "watch", "how": "看一张图。看导演镜头跟得上吗、选手卡和解说读得过来吗、V 换镜头和 X 加速。"},
	{"id": "bp", "date": "2026-12-24", "title": "地图和英雄禁选", "go": "veto", "how": "走完禁图、首发、禁选英雄、对阵。看倒计时、自动锁定、AI 建议有没有用。"},
	{"id": "result", "date": "2026-12-24", "title": "单图和系列赛结算", "go": "series_result", "how": "看数据和「这场的关键」说得对不对、好不好懂。"},
	{"id": "newbie", "date": "2026-12-24", "title": "新手流程", "go": "tut_0", "how": "从头玩一遍，约 25 分钟。看哪里无聊、哪里看不懂；想跳着看，去「剧情」页选某一幕。"},
	{"id": "s1", "date": "2026-12-24", "title": "S1 前四周", "go": "career_city", "how": "从城市赛玩到第 4 周左右。看目标清不清楚、训练和成长看不看得懂、节奏拖不拖。"},
	{"id": "reward", "date": "2026-12-24", "title": "三选一奖励", "go": "reward", "how": "看三个选项好不好选、拿到以后有没有感觉。"},
	{"id": "weekend", "date": "2026-12-24", "title": "周末事件", "go": "weekend", "how": "选一张周末卡玩完。看选项的后果说得清不清楚。"},
	{"id": "transfer", "date": "2026-12-24", "title": "转会周", "go": "career_window", "how": "看合同到期、业内传闻、抢签和「结束转会周」这几步顺不顺。"},
	{"id": "promo", "date": "2026-12-24", "title": "夺冠升级", "go": "career_champion", "how": "看庆祝够不够、升级以后要做什么清不清楚。"},
	{"id": "worlds", "date": "2026-12-24", "title": "世界赛", "go": "career_worlds", "how": "打小组赛。看外赛区宿敌的台词、小组形势页。"},
	{"id": "ending", "date": "2026-12-24", "title": "生涯结算和记忆空间", "go": "career_end", "how": "看结局、人物志、前世记忆点数和解锁树。"},
	{"id": "hard", "date": "2026-12-24", "title": "难度", "go": "career_s1w1", "how": "亲自打前两个赛季。记下哪一段太难或太简单。"},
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
		out.append("- %s（%s）：%s%s" % [it["title"], it["date"], {"ok": "通过", "bad": "有问题"}.get(str(r.get("mark", "")), "没测"), ("。" + note) if note != "" else ""])
	return "\n".join(PackedStringArray(out))
