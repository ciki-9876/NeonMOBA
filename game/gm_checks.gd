extends RefCounted
## GM 测试台的「待测」清单：每一项都要真人在画面上看过或打过才算数（自动测试和 AI 对打测不出来）。
## 做完一个需要亲手试的功能，就在 LIST 里加一行；用户标过「通过」的项目，关闭对应决策时从这里删掉。
##   id: 结果按它存在 user://gm_checks.cfg；go: ui/gm_panel.gd 的 _go() 里的动作；how: 看什么、怎么判断
const PATH := "user://gm_checks.cfg"

const LIST := [
	{"id": "pace", "new": true, "title": "角色缩小、移动快 15%、英雄不叠在一起", "go": "pace", "how": "已经是默认。打一两回合，再到「对战」页「比例和速度」选「改动前」打一回合对比（角色大小要开着新画面才看得出）。看三件事：混战里认不认得出谁在哪；走位和躲技能是不是更痛快；技能是不是变得太难中。"},
	{"id": "things18", "new": true, "title": "技能特效：18 个英雄各有自己的标志物", "go": "look", "how": "点进去先看疾雨、岸垒、潮歌、烬星、重锚、焰缆，再到「对战」页选别的英雄各打一局。看四件事：不看人，只看特效，认不认得出是谁放的；有没有哪个英雄的东西和人物气质不合；大件（冰山、石拳、灯塔、猫音箱）会不会挡住人；六个人挤在一起时卡不卡。"},
	{"id": "shell18", "new": true, "title": "护盾、控制、近战挥砍和新头像", "go": "look", "how": "到「对战」页选铁壁、霜铠、星语、归灯各打一局。看四件事：谁身上有护盾、是谁给的，一眼看不看得出；被定身、眩晕、沉默时分不分得清；近战挥砍看不看得见、会不会太闹；再去禁选页和图鉴看新头像，小尺寸下认不认得出是谁。"},
	{"id": "heroes5", "new": true, "title": "第五批新英雄：裂岩、疾雨、旗语", "go": "look", "how": "到「对战」页自己各选一次。只看模型和动作：远看认不认得出是谁，右键、Q、大招的动作分不分得清。"},
	{"id": "heroes4", "new": true, "title": "第四批新英雄：岸垒、焰缆、归灯", "go": "look", "how": "到「对战」页自己各选一次。看四件事：远看认不认得出是谁；岸垒关门、砸地、大招三下的力道够不够；焰缆按住右键蓄力、松开甩出火索顺不顺，Q 的火绳 X 看不看得清；归灯大招的两道光束会不会太闹、挡不挡人。"},
	{"id": "heroes3", "new": true, "title": "第三批新英雄：磁轨、漂移者、星语", "go": "look", "how": "到「对战」页自己各选一次（先在「画面」页打开新画面）。看四件事：远看认不认得出是谁；磁轨按住右键蓄力、松开冲出去的力道够不够；漂移者闪烁时看不看得清人去了哪；星语的定身和大招看不看得清罩着谁。"},
	{"id": "heroes2", "new": true, "title": "第二批新英雄：重锚、鹰隼、回响", "go": "look", "how": "到「对战」页自己各选一次（先在「画面」页打开新画面）。看四件事：远看认不认得出是谁；重锚右键把锚甩出去再收回来顺不顺；鹰隼按住右键的瞄准姿势和开枪的后坐力对不对；回响的护盾、静音波、大招看不看得清范围。"},
	{"id": "heroes1", "new": true, "title": "第一批新英雄：霜铠、烬星、潮歌", "go": "look", "how": "到「对战」页自己各选一次（先在「画面」页打开新画面）。看四件事：远看认不认得出是谁；右键、Q、大招光看动作和特效分不分得清；烬星按住右键蓄力时动作对不对；大招会不会挡住人。"},
	{"id": "feel", "new": true, "title": "界面质感和交互反馈", "go": "look", "how": "先在战队页点人、切标签、换几个应用，再打两回合。看四件事：按钮和换页的反馈够不够、会不会太闹；换页动画会不会嫌慢；放技能、大招就绪、击倒、残血时反馈清不清楚；音效合不合适。"},
	{"id": "ground", "new": true, "title": "新地面（深灰）和黑黄界面", "go": "look", "how": "打两三回合，再到「对战」页换「环柱」「闸门」「开阔」各看一眼。看三件事：混战里一眼找不找得到自己和对手；绯刃、鹰隼这种深色英雄会不会融进地面；墙和柱子的边界看不看得清。"},
	{"id": "look", "new": true, "title": "美术样片（新画面）", "go": "look", "how": "先亲手打两三回合，再去「画面」页点「战队页」和「单图结算」。看四件事：团战截一张图，三秒内看不看得懂谁打谁；不看特效，光看动作认不认得出谁在放什么；喜不喜欢这个风格；按 F3 看帧率掉不掉。「画面」页的开关可以在同一个瞬间切回老画面对比。"},
	{"id": "rewind", "new": true, "title": "回合重来（原型）", "go": "rewind", "how": "对手比你强，正常打，输掉一回合后按 T 重来。看三件事：有没有「这一波我见过」的感觉；知道他们怎么来以后，想不想换个打法；重打是不是太容易赢。等不及输，可以在「局内」页点「重来这一回合」。推车图也能用，乱战没有。"},
	{"id": "fx", "new": true, "title": "技能特效（新画面已按轻重分级）", "go": "fx", "how": "54 个技能逐个播放，可以停在一个上反复看。看每个英雄认不认得出、范围画得准不准、挡不挡人、声音合不合适。再去「对战」页点「六人齐放大招」，按 F3 看帧率。"},
	{"id": "orders", "new": true, "title": "队长指挥", "go": "orders", "how": "亲手打，按 1–4 指挥全队，指着对手或队友按 F。看按键顺不顺手、会不会误按、哪个指令从来不用；再去「对战」页把我方能力从 6 换成 18，看队友反应快慢感觉得到吗。推车图上 4 是「推车」。"},
	{"id": "hold", "new": true, "title": "按住预览、松开释放", "go": "charge", "how": "对着木桩按住 Q、R，看范围画得准不准、够不够清楚；松开才放出去。按住时点右键或 Esc 取消。看手感会不会觉得慢。"},
	{"id": "hitbox", "new": true, "title": "受击判定变大", "go": "charge", "how": "让瞄准线从木桩脚底圈的边上擦过去。圈内和圈边稍外一点都该打中。"},
	{"id": "shop", "new": true, "title": "装备分叉升级", "go": "shop", "how": "每个人两万金，商店已经打开。把几种装备升到满级，看两边怎么选说得清不清楚、点错了撤销顺不顺；换另一套推荐打法再打一局，看打法有没有真的不一样。"},
	{"id": "icons", "new": true, "title": "装备和技能图标", "go": "icons", "how": "看技能栏和物品栏里的图标，不看字能不能猜出是干什么的。想一次看全，去主菜单「图鉴」的英雄页和装备页。"},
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
