extends RefCounted
## Story scenes (M3, 剧情场景系统): hand-written, multi-beat scenes with variants and callbacks to what the characters
## remember. The simulation decides what happens (game/story/story.gd); scenes stage it. Design and rules:
## docs/design/剧情文本方案评估.md (方案 D), docs/design/角色设计规范.md.
##
## SCENES[id] = {   ("who" must be someone the player controls — a 星火 player or hero_pc — or the scene is decided by the AI
##   with its "past" choice: game/story/story.gd raise)
##   "who": main character (pacing / director), "cast": [ids shown], "show": "cg" (story picture + dialogue) | "phone" (chat),
##   "bg": cg background (art/m3/<bg>.png), "title": short title,
##   "s": season, "from"/"to": week window (1-based, inclusive) — or started by a TIMELINE entry ("scene": id),
##   "if": [conditions], "stage": {pid: required stage}, "prio": higher first, "filler": true = only when the director
##   asks for one (the character has had no scene for a while),
##   "beats": [{"s": speaker id ("" = narration), "t": text or [variants], "cb": "best:<pid>" | memory key, "alt": text
##              used when no callback exists, "if": [conditions]}],      text may contain {cb} and {id} placeholders
##   "choices": [{"label", "if" (hidden when false; never on the "past" choice), "effects", "past": the original history's
##                choice (exactly one when there are choices), "reply": [beats shown after the choice]}],
##   "enter": effects applied when the scene is played, before the choice's effects }
## Effects can use ["stage", pid, stage] and ["remember", pid, memory key, weight] (game/story/rules.gd).

## narrative stages (叙事阶段) of the core characters: the few story positions the scenes move them between
const STAGES := {
	"hero_pc": {"start": "重生", "all": ["重生", "带队的人", "被看见的人", "世界的门口", "改写过的人"]},
	"bear": {"start": "憨厚的兄弟", "all": ["憨厚的兄弟", "家里的压力", "定海神针", "要走的人", "回家的人", "老大哥", "回来的人"]},
	"fish": {"start": "怕输的天才", "all": ["怕输的天才", "站起来的辅助", "崩溃边缘", "被天穹看上", "留下来的兄弟", "天穹的替补", "回家的鱼", "顶级辅助"]},
	# M4-6: S2–S5 (docs/design/角色与剧情_S2-S5.md)
	"zero": {"start": "高处的人", "all": ["高处的人", "注意到你的人", "会累的人", "对手", "朋友"]},
	"qin": {"start": "被开除的教练", "all": ["被开除的教练", "天穹的教练", "星火的教练"]},
	"rin": {"start": "冷脸新人", "all": ["冷脸新人", "星火的刀", "别人的天才"]},
	"rock": {"start": "夜班少年", "all": ["夜班少年", "星火的城墙"]},
	"mute": {"start": "不说话的人", "all": ["不说话的人", "开口的人", "被拖下水的人"]},
	"king": {"start": "老将", "all": ["老将", "最后一年", "星火的老将"]},
	"noon": {"start": "零点的王牌", "all": ["零点的王牌", "被按住的手"]},
	"yuki": {"start": "沉默的证人", "all": ["沉默的证人", "说出来的人"]},
	"lux": {"start": "Zero 身边的人", "all": ["Zero 身边的人", "说了实话的人"]},
}

## how a remembered experience is mentioned in a callback (one line each, written once, reused everywhere)
const CALLBACKS := {
	"first_win": "第一次赢下正式比赛的那晚，江边那顿烧烤",
	"fish_first_mvp": "第一次拿 MVP 那天，截图说要给妈妈裱起来",
	"ash_stayed_up": "那个凌晨两点，一起把输掉的那张图看了十遍",
	"ash_backs_him": "第一场比赛前那句「失误了我来背」",
	"ash_helped_shop": "那个周日早上，在早餐店帮忙到中午",
	"chose_to_stay": "决定留下来的那天",
	"promise_zhou": "跟周叔夸下的那句「今年打进职业联赛」",
	"met_at_cafe": "网吧角落里那次关于禁选的争论",
	"polar_tapes": "那些一起熬夜看的 Polar 录像",
	"ash_was_harsh": "那句「是你的问题，明天加练」",
	"replied_zero": "在论坛上回 Zero 的那句「明年见」",
	"s1_roof": "第一个赛季结束那晚，天台上的风",
	"s1_champion": "拿下次级联赛冠军的那一夜，周叔举起的那杯酒",
	"city_loss": "城市赛半决赛倒在第三张图的那晚",
	"city_final": "城市赛决赛差了半秒的那波团战",
	# M4-6
	"noon_answer": "那句「你打得像一个已经知道答案的人」",
	"ash_prophecy": "媒体日上那句「明年就不一定了」",
	"rin_called": "凌晨四点，她第一次在语音里喊「跟我上」",
	"rock_quit_job": "辞掉夜班工作的那天",
	"mute_trusted": "把那张截图交出去的那个晚上",
	"mom_visit": "熊妈拎着一兜包子来基地的那天",
	"came_back": "早餐店电视里那场比赛，和那条发出去的消息",
	"fish_home": "从天穹回来的那天",
	"polar_met": "第一次和 Polar 说上话的那天",
	"king_hope": "那句「星火需要」",
	"ash_rested_her": "被按着去医院的那两周",
	"yuki_brave": "把录音交给联盟的那天",
	"ash_believed": "禁赛那天晚上，那句「我信」",
	"alley_talk": "后巷里那罐没喝完的可乐",
	"midnight_bbq": "凌晨三点江边的那顿夜宵",
	"lux_truth": "那句「别把他逼得太紧」",
	"polar_pass": "Polar 说「下个赛季最好的辅助就是你」的那天",
	"five_years": "第五年的江边烧烤",
	"worlds_eve": "第一次站上世界赛舞台的那晚",
	"worlds_meet": "世界赛舞台上的那次握手",
	"the_night": "前世睡着的那一晚，这一世醒着度过的那一晚",
	"ash_truth": "天台上那句「我是从五年后回来的」",
}

const SCENES := {
	# ------------------------------------------------------------------ 开季
	"sc_rebirth": {"who": "hero_pc", "cast": ["hero_pc", "zhou"], "show": "cg", "bg": "cg_cafe_night", "title": "五年前的凌晨", "title1": "星火的第一天",
		"s": 1, "from": 0, "to": 1, "prio": 100,
		# the dawn, the date and the 4th-player scene come before this (game/story/tutorial_db.gd: rebirth, pick4); this is the end of that night
		"beats": [
			{"s": "zhou", "t": "行了，人齐了。"},
			{"s": "zhou", "t": "城市赛的报名表我放桌上了，天亮自己去交。一场一场打，别给我丢人。"},
		],
		"choices": [
			{"label": "「放心吧周叔，今年我们打进职业联赛。」", "effects": [["rel", "zhou", "hero_pc", 10], ["remember", "hero_pc", "promise_zhou", 2], ["flag", "goal_bold"]],
				"reply": [{"s": "zhou", "t": "……口气倒不小。行，打不进去，下个月开始网费你们自己交。"}]},
			{"label": "「先把基本功练扎实，一场一场来。」", "past": true, "effects": [["rel", "zhou", "hero_pc", 5]],
				"reply": [{"s": "zhou", "t": "嗯，这话像个人话。比你去年强。"}]},
		],
		"enter": [["stage", "hero_pc", "带队的人"]]},

	# D48（2026-12-21）：教练入口——第一周就由周叔介绍三位，不再是一行红字
	"sc_coach_intro": {"who": "hero_pc", "cast": ["zhou", "hero_pc"], "show": "cg", "bg": "cg_empty_cafe", "title": "周叔的三张名片",
		"s": 1, "from": 0, "to": 0, "prio": 90, "if": [["coach_of", "spark", ""]],
		"beats": [
			{"s": "zhou", "t": "报名表上还有一栏空着：主教练。你们四个，谁也别想自己填自己。"},
			{"s": "", "t": "周叔把三张名片摊在吧台上，一张一张推过来。每一张的角上都用圆珠笔写着同一个数：周薪 300。"},
			{"s": "zhou", "t": "陈默，次级联赛退下来的助教，人闷，但带过的队散不了，新人两三周就能打到一块去。"},
			{"s": "zhou", "t": "阿丽，以前带青训的。你们几个毛孩子归她管，长得最快。"},
			{"s": "zhou", "t": "老韩，在我这儿修了八年电脑，修之前是打比赛的。落后的时候，他那张嘴最管用。"},
			{"s": "hero_pc", "t": "（前世，我们一个教练都没请，省下来的钱全买了泡面。）"},
		],
		"choices": [
			{"label": "请陈默：新队员磨合快一倍", "effects": [["hire", "chenmo"]],
				"reply": [{"s": "zhou", "t": "行，我给他打电话。他接电话只会「嗯」，你别介意。"}]},
			{"label": "请阿丽：20 岁以下的队员训练成长 +30%", "effects": [["hire", "ali"]],
				"reply": [{"s": "zhou", "t": "她一早就想来。昨天还问我，后面那间仓库能不能腾出来当训练室。"}]},
			{"label": "请老韩：比分落后时全员能力 +1", "effects": [["hire", "laohan"]],
				"reply": [{"s": "zhou", "t": "那以后电脑坏了谁修？……算了，也是他修。"}]},
			{"label": "「先不请，省点钱。」", "past": true, "effects": [],
				"reply": [{"s": "zhou", "t": "名片我压在键盘底下。想通了，去「转会」里找他们。"}]},
		]},

	"sc_city_third": {"who": "hero_pc", "cast": ["hero_pc", "zhou"], "show": "cg", "bg": "cg_empty_cafe", "title": "第三名",
		"s": 1, "from": 1, "to": 2, "prio": 200, "if": [["flag", "city_third"]],
		"beats": [
			{"s": "", "t": "半决赛输了，但第二天你们还是坐回了赛场，把第三名抢了回来。奖状是打印的，边角有点卷。"},
			{"s": "zhou", "t": ["输了一场，第二天还坐得住，这个比名次值钱。", "第三就第三。知道输完第二天该干嘛，这比奖状值钱。"]},
			{"s": "zhou", "t": "伙食补贴照发。鸡腿，每人一个。"},
			{"s": "hero_pc", "t": "（前世，那场输了以后，我们连附加赛都没去打。）"},
		],
		"choices": [
			{"label": "「半决赛第三张图是我的指挥。下一次，不会再输在那里。」", "effects": [["flag", "city_revenge"], ["t_form", 0.4], ["remember", "hero_pc", "city_loss", 2]],
				"reply": [{"s": "zhou", "t": "……别光说。后面的联赛，一场一场打给我看。"}]},
			{"label": "把奖状贴在吧台后面", "past": true, "effects": [["t_sat", 3], ["rel", "zhou", "hero_pc", 5]],
				"reply": [{"s": "zhou", "t": "贴歪了。……算了，歪着吧。"}]},
		],
		"enter": [["t_sat", 1]]},

	"sc_group_chat": {"who": "fish", "cast": ["fish", "bear", "hero_pc"], "show": "phone", "title": "星火战队群",
		"s": 1, "from": 1, "to": 1, "prio": 60,
		"beats": [
			{"s": "fish", "t": "那个……明天第一场正式比赛，我有点睡不着……"},
			{"s": "bear", "t": "没事，我扛着。你就站我后面奶。"},
			{"s": "fish", "t": ["……要是我又失误怎么办……", "我昨晚做梦，梦到我们 0:2……"]},
		],
		"choices": [
			{"label": "「失误了就我来背。你只管放技能。」", "effects": [["rel", "fish", "hero_pc", 8], ["satisfaction", "fish", 5], ["remember", "fish", "ash_backs_him", 2]],
				"reply": [{"s": "fish", "t": "……嗯！"}]},
			{"label": "「睡不着就起来看两把 Polar 的录像。」", "effects": [["form", "fish", 0.5], ["remember", "fish", "polar_tapes", 1]],
				"reply": [{"s": "fish", "t": "好……我现在就去看。"}]},
			{"label": "「别想了，赶紧睡。」", "past": true, "effects": [],
				"reply": [{"s": "bear", "t": "听队长的。晚安！"}]},
		]},

	# ------------------------------------------------------------------ 赛季中
	"sc_first_win": {"who": "bear", "cast": ["bear", "fish", "hero_pc"], "show": "cg", "bg": "cg_bbq", "title": "江边烧烤",
		"s": 1, "from": 2, "to": 7, "prio": 80, "if": [["team_wins", "spark", ">=", 1], ["team_of", "bear", "spark"], ["team_of", "fish", "spark"]],
		"beats": [
			{"s": "", "t": "第一场正式比赛赢下来的那天晚上，三个人在江边烧烤摊坐到了收摊。"},
			{"s": "bear", "t": ["老板，再来二十串！今天我请！", "今天谁都别跟我抢，我请！"]},
			{"s": "fish", "t": "我……我那波大招放早了，你们没怪我吧？"},
			{"s": "hero_pc", "t": ["赢了就是赢了。以后还会有很多场，比今天难打得多。", "怪你干什么。下一场放准点就行。"]},
			{"s": "bear", "t": "那也一起打。"},
		],
		"enter": [["remember", "bear", "first_win", 3], ["remember", "fish", "first_win", 3], ["remember", "hero_pc", "first_win", 3],
			["rel", "bear", "fish", 5], ["rel", "bear", "hero_pc", 5], ["rel", "fish", "hero_pc", 5]]},

	"sc_fish_mvp": {"who": "fish", "cast": ["fish", "bear"], "show": "phone", "title": "MVP",
		"s": 1, "from": 2, "to": 9, "prio": 70, "if": [["mvp_count", "fish", ">=", 1], ["team_of", "fish", "spark"]],
		"beats": [
			{"s": "fish", "t": "刚才解说说……说我是本场 MVP？"},
			{"s": "fish", "t": ["是不是念错名字了……", "我截图了。我妈说要给我裱起来。"]},
			{"s": "bear", "t": "哈哈哈哈裱！我也要裱！"},
		],
		"choices": [
			{"label": "「没念错。这才刚开始。」", "past": true, "effects": [["form", "fish", 1], ["remember", "fish", "fish_first_mvp", 3], ["stage", "fish", "站起来的辅助"]],
				"reply": [{"s": "fish", "t": "……嗯。我会继续加油的。"}]},
			{"label": "「别飘，下一场才是硬仗。」", "effects": [["satisfaction", "fish", -3], ["remember", "fish", "fish_first_mvp", 2]],
				"reply": [{"s": "fish", "t": "……嗯，我知道。"}]},
		]},

	"sc_fish_slump": {"who": "fish", "cast": ["fish", "hero_pc"], "show": "cg", "bg": "cg_cafe_night", "title": "凌晨两点",
		"s": 1, "from": 2, "to": 7, "prio": 75, "stage": {"fish": "怕输的天才"},
		"if": [["team_of", "fish", "spark"], ["any", [["form", "fish", "<=", -0.8], ["streak", "spark", "<=", -2]]]],
		"beats": [
			{"s": "", "t": "凌晨两点，网吧只剩一台机器还亮着。小鱼戴着耳机，一遍遍回放那张输掉的图。"},
			{"s": "fish", "t": ["是我的问题……那个缠绕我放空了三次。", "如果换别人来打辅助，是不是我们就赢了？"]},
			{"s": "hero_pc", "t": "（前世，他就是从这样的夜晚开始，一点点不敢再放技能。）"},
		],
		"choices": [
			{"label": "坐下来，陪他一起看录像", "effects": [["rel", "fish", "hero_pc", 12], ["form", "fish", 1], ["fatigue", "hero_pc", 10],
				["remember", "fish", "ash_stayed_up", 3], ["stage", "fish", "站起来的辅助"]],
				"reply": [{"s": "fish", "t": "……你看这里，其实我该往左走一步。"}, {"s": "fish", "t": "谢谢你，哥。"}]},
			{"label": "「输一场而已，回去睡觉。」", "past": true, "effects": [["satisfaction", "fish", -5], ["stage", "fish", "崩溃边缘"]],
				"reply": [{"s": "fish", "t": "……好。"}]},
			{"label": "「是你的问题。明天加练缠绕。」", "effects": [["respect", "fish", -10], ["form", "fish", 0.5], ["rel", "fish", "hero_pc", -8],
				["remember", "fish", "ash_was_harsh", 2]],
				"reply": [{"s": "fish", "t": "……我知道了。"}]},
		]},

	"sc_bear_breakfast": {"who": "bear", "cast": ["bear"], "show": "cg", "bg": "cg_breakfast", "title": "周日早上六点",
		"s": 1, "from": 2, "to": 4, "prio": 50, "if": [["same_team", "bear", "hero_pc"]],
		"beats": [
			{"s": "", "t": "周日早上六点，大熊家的早餐店已经排起了队。"},
			{"s": "bear", "t": "阿驰？你怎么来了……我妈让我周末回来帮忙，就几个小时。"},
			{"s": "", "t": "他妈妈端着蒸笼走过，咳嗽了两声。大熊下意识地看了她一眼。"},
		],
		"choices": [
			{"label": "卷起袖子，帮忙到中午", "effects": [["flag", "bear_knows_family"], ["rel", "bear", "hero_pc", 12], ["fatigue", "hero_pc", 10],
				["remember", "bear", "ash_helped_shop", 3]],
				"reply": [{"s": "bear", "t": "……你这人。下次别来了，怪不好意思的。"}, {"s": "", "t": "临走时，大熊妈妈往你手里塞了一袋包子，什么也没说。"}]},
			{"label": "买两个包子就走", "past": true, "effects": [],
				"reply": [{"s": "bear", "t": "慢走啊，记得给小鱼带一个！"}]},
		]},

	"sc_zero_taunt": {"who": "hero_pc", "cast": ["zero", "ake"], "show": "phone", "title": "论坛热帖",
		"s": 1, "from": 3, "to": 4, "prio": 55,
		"beats": [
			{"s": "", "t": "论坛热帖：《Zero 赛后采访：网吧队进联赛？陪跑也是一种经历》"},
			{"s": "zero", "t": "听说今年次级联赛来了一支网吧队？挺好的。陪跑也是一种经历，你们会学到很多。"},
			{"s": "ake", "t": ["我不是针对星火，我是说在座的新军都是陪跑。", "星火？下一个。"]},
		],
		"choices": [
			{"label": "转发，只回三个字：「明年见。」", "effects": [["fame", "hero_pc", 5], ["rel", "zero", "hero_pc", -10], ["remember", "hero_pc", "replied_zero", 2],
				["flag", "rivalry_public"]],
				"reply": [{"s": "", "t": "这条转发一夜之间被顶到了热帖第一。评论区一半在笑，一半在等着看。"}]},
			{"label": "关掉论坛，继续训练", "past": true, "effects": [],
				"reply": [{"s": "", "t": "前世你在评论区和人吵了一整晚。这一次，你只是关掉了网页。"}]},
		]},

	"sc_qin_sighting": {"who": "hero_pc", "cast": ["qin", "hero_pc"], "show": "cg", "bg": "cg_cafe_night", "title": "角落里的人",
		"s": 1, "from": 3, "to": 6, "prio": 65, "if": [["staff_free", "qin"]],
		"beats": [
			{"s": "", "t": "深夜，网吧角落那台机器前坐着一个短发女人。屏幕上是一场职业比赛的复盘，暂停在禁选界面。"},
			{"s": "hero_pc", "t": "（秦岚……前世她这时候刚被雷霆开除。再过几个月，她会把天穹带成王朝。）"},
			{"s": "qin", "t": ["……这一手禁法，他们是在送。", "第三手还在禁版本英雄，教练该下课了。"]},
		],
		"choices": [
			{"label": "上前：「如果是你，第一手禁什么？」", "effects": [["flag", "qin_interest"], ["rel", "qin", "hero_pc", 15], ["remember", "qin", "met_at_cafe", 3],
				["recall", "n_qin"]],
				"reply": [{"s": "qin", "t": "禁对面最舒服的那个辅助。辅助一难受，整个节奏就乱了。"}, {"s": "qin", "t": "……你是这家网吧的？有意思。"}]},
			{"label": "不打扰，回到自己的机器", "past": true, "effects": [],
				"reply": [{"s": "", "t": "她看完复盘就走了。前台的登记簿上只留下一个名字：秦。"}]},
		]},

	"sc_bear_stays": {"who": "bear", "cast": ["bear", "hero_pc"], "show": "cg", "bg": "cg_bbq", "title": "说好了",
		"s": 1, "from": 6, "to": 9, "prio": 70, "if": [["flag", "bear_stayed"], ["team_of", "bear", "spark"]],
		"beats": [
			{"s": "bear", "t": "我跟家里说好了。打到年底，要是进不了职业联赛……再说。"},
			{"s": "bear", "t": ["没事，我扛着。这句话我以后还要说很多年。", "反正你们俩这么菜，前排没我不行。"]},
			{"s": "hero_pc", "t": "还记得{cb}吗？那时候我就知道，你不会走的。", "cb": "best:bear", "alt": "……那就说定了。"},
		],
		"enter": [["stage", "bear", "定海神针"], ["remember", "bear", "chose_to_stay", 3], ["satisfaction", "bear", 5]]},

	# ------------------------------------------------------------------ 由原本轨迹触发（TIMELINE 的 "scene"）
	"bear_family_call": {"who": "bear", "cast": ["bear", "hero_pc"], "show": "cg", "bg": "cg_cafe_night", "title": "妈妈的电话",
		"beats": [
			{"s": "bear", "t": "阿驰……我妈又打电话了。我爸的腰不行了，店里忙不过来。"},
			{"s": "bear", "t": ["她说，打游戏又不能当饭吃……让我别打了，回去帮忙。", "她没骂我。她就是……在电话那头叹气。"]},
			{"s": "", "t": "你想起那个周日早上，蒸笼的热气，和大熊妈妈压着的咳嗽。", "if": [["flag", "bear_knows_family"]]},
			{"s": "hero_pc", "t": "（前世，就是这通电话之后，他再也没回来。）"},
		],
		"choices": [
			{"label": "「从这个月起，你的工资涨一档。钱的事我来想办法。」", "effects": [["contract_pay", "bear", "mid"], ["persona", "bear", "loyalty", 1],
				["satisfaction", "bear", 15], ["flag", "bear_stayed"]],
				"reply": [{"s": "bear", "t": "……你哪来的钱？算了，我不问。谢了，兄弟。"}]},
			{"label": "「我跟阿姨聊过了。她其实想让你打下去，只是怕你吃苦。」", "if": [["flag", "bear_knows_family"]],
				"effects": [["flag", "bear_stayed"], ["rel", "bear", "hero_pc", 15], ["satisfaction", "bear", 15], ["persona", "bear", "loyalty", 1]],
				"reply": [{"s": "bear", "t": "……她真这么说？"}, {"s": "", "t": "大熊低着头，很久没说话。再抬头时，他笑了。"}]},
			{"label": "「这周末，我陪你回家，一起跟叔叔阿姨谈。」", "effects": [["rel", "bear", "hero_pc", 15], ["fatigue", "hero_pc", 15],
				["satisfaction", "bear", 10], ["flag", "bear_stayed"]],
				"reply": [{"s": "bear", "t": "……好。你可别在我妈面前乱说话啊。"}]},
			{"label": "「……我尊重你的决定。打完这个赛季再说。」", "past": true, "effects": [["flag", "bear_leaving"], ["form", "fish", -1],
				["rel", "fish", "hero_pc", -10], ["stage", "bear", "要走的人"]],
				"reply": [{"s": "bear", "t": "……嗯。这个赛季，我会好好打完的。"}]},
		],
		"enter": [["stage", "bear", "家里的压力"]]},

	"fish_sky_offer": {"who": "fish", "cast": ["fish", "hero_pc"], "show": "cg", "bg": "cg_rooftop", "title": "三倍工资",
		"beats": [
			{"s": "fish", "t": "哥……天穹的人找我了。三倍工资，还说能跟 Polar 那样的人一起训练。"},
			{"s": "fish", "t": ["我……我不知道该不该去。", "我妈说这么好的机会，别傻。"]},
			{"s": "hero_pc", "t": "你还记得{cb}吗？", "cb": "best:fish", "alt": "（前世，他在天穹的替补席上坐了三年，再也没上过场。）"},
		],
		"choices": [
			{"label": "「留下来。我们一起打上去。」", "effects": [["persona", "fish", "loyalty", 1], ["satisfaction", "fish", 10], ["stage", "fish", "留下来的兄弟"],
				["remember", "fish", "chose_to_stay", 3], ["news", "{fish} 婉拒天穹的报价，留在{spark}。"]],
				"reply": [{"s": "fish", "t": "……嗯。那说好了，你别嫌我菜。"}]},
			{"label": "收下转会费，放他去天穹", "past": true, "effects": [["move", "fish", "sky"], ["money", 3000, "转会费（天穹）"], ["form", "bear", -2],
				["stage", "fish", "天穹的替补"], ["news", "{fish} 加盟天穹。"]],
				"reply": [{"s": "fish", "t": "……谢谢你，哥。我会常回来的。"}]},
			{"label": "「你自己决定。不管怎么选，你都是星火的人。」", "effects": [["chain", "fish_decides"]],
				"reply": [{"s": "fish", "t": "……让我想一晚上。"}]},
		],
		"enter": [["stage", "fish", "被天穹看上"]]},

	# ------------------------------------------------------------------ 赛季末
	"sc_s1_roof": {"who": "hero_pc", "cast": ["hero_pc", "bear", "fish"], "show": "cg", "bg": "cg_rooftop", "title": "天台",
		"s": 1, "from": 11, "to": 12, "prio": 90, "if": [["phase", "done"]],
		"beats": [
			{"s": "", "t": "赛季结束的那晚，三个人爬上了网吧的天台。", "if": [["team_of", "bear", "spark"], ["team_of", "fish", "spark"]]},
			{"s": "", "t": "赛季结束的那晚，你一个人爬上了网吧的天台。", "if": [["not", ["team_of", "bear", "spark"]], ["not", ["team_of", "fish", "spark"]]]},
			{"s": "", "t": "天台上只有两个人。大熊的位置空着，楼下早餐店的卷帘门早就拉下了。", "if": [["not", ["team_of", "bear", "spark"]], ["team_of", "fish", "spark"]]},
			{"s": "", "t": "小鱼的微信头像换成了天穹的队徽。他发来一句：「哥，我会看你们的比赛。」", "if": [["team_of", "fish", "sky"]]},
			{"s": "hero_pc", "t": "明年，职业联赛。", "if": [["promoted", "spark"]]},
			{"s": "hero_pc", "t": "还差一点。明年再来。", "if": [["not", ["promoted", "spark"]]]},
			{"s": "bear", "t": "还记得{cb}吗？", "cb": "best:bear", "alt": "没事，我扛着。", "if": [["team_of", "bear", "spark"]]},
			{"s": "fish", "t": ["哥，明年……我想当那个站出来的人。", "我不怕了。……好吧，还是有一点怕。"], "if": [["team_of", "fish", "spark"]]},
			{"s": "", "t": "城市的灯一盏一盏熄灭。前世的这一晚，你一个人坐在这里，什么都没有。"},
		],
		"enter": [["remember", "hero_pc", "s1_roof", 1]]},

	# ------------------------------------------------------------------ M3-7: outside the club
	"sc_dm_scout": {"who": "hero_pc", "cast": ["hero_pc"], "show": "phone", "title": "陌生人的私信",
		"s": 1, "from": 4, "to": 8, "prio": 45, "filler": true,
		"beats": [
			{"s": "", "t": "论坛私信：一个没有头像的账号发来了消息。"},
			{"s": "", "t": ["陌生人：你好，我是做电竞商务的。有个饮料品牌想找选手拍条短视频，不用露脸，酬劳不低。", "陌生人：你们最近的比赛我看了。有个品牌想找你们代言——先私下聊聊？"]},
			{"s": "", "t": "陌生人：考虑好了回我一句。不急。"},
		],
		"choices": [
			{"label": "回复：「可以聊聊，先发合同给我看。」", "effects": [["money", 800, "短视频酬劳"], ["fame", "hero_pc", 2], ["flag", "did_ad"]],
				"reply": [{"s": "", "t": "陌生人：好说。合同今晚发你邮箱，别忘了仔细看。"}]},
			{"label": "已读，不回", "past": true, "effects": [],
				"reply": [{"s": "", "t": "你把私信划掉，继续看复盘录像。屏幕上的光标，一直停在同一个位置。"}]},
		]},

	"sc_holiday_s1": {"who": "hero_pc", "cast": ["hero_pc", "bear", "fish"], "show": "cg", "bg": "cg_breakfast", "title": "休赛期 · 假期",
		"s": 1, "from": 11, "to": 12, "prio": 40, "if": [["phase", "done"]],
		"beats": [
			{"s": "", "t": "赛季结束了。群里沉默了两天，终于有人问：「休赛期，大家打算干嘛？」"},
			{"s": "bear", "t": ["我想回家看看早餐店。", "我妈让我回去帮她蒸几天包子。"], "if": [["team_of", "bear", "spark"]]},
			{"s": "fish", "t": ["我……我还没想好。", "我想去海边。从来没去过。"], "if": [["team_of", "fish", "spark"]]},
		],
		"choices": [
			{"label": "全队去海边住几天（-800）", "effects": [["money", -800, "休赛期旅行"], ["t_sat", 8], ["t_rel", 6], ["t_fatigue", -20]],
				"reply": [{"s": "", "t": "几天后，大家顶着晒黑的脸、带着一袋子贝壳回到基地。那几天，没有人提起比赛。"}]},
			{"label": "各自回家，下个赛季再见", "past": true, "effects": [["t_fatigue", -12], ["t_sat", 2]],
				"reply": [{"s": "", "t": "你一个人在空荡荡的基地里待了一晚，第二天，又有人拖着行李箱回来了。"}]},
		]},

	# ================================================================== M4-6 · S1 additions (新的核心角色)
	"sc_prince_offer": {"who": "hero_pc", "cast": ["prince"], "show": "phone", "title": "钢铁意志的挖角",
		"s": 1, "from": 2, "to": 5, "prio": 42, "if": [["team_of", "prince", "iw"]],
		"beats": [
			{"s": "prince", "t": "江驰是吧？我是钢铁意志的老板，也是首发坦克。"},
			{"s": "prince", "t": "你现在拿多少？我出三倍，来我这儿打。"},
			{"s": "prince", "t": ["别跟我说什么兄弟情。兄弟情多少钱一斤？", "我爸说过，能用钱解决的事，都不叫事。"]},
			{"s": "", "t": "（前世，钢铁意志打完第二个赛季就被卖掉了。老板说「没意思」。）"},
		],
		"choices": [
			{"label": "「不卖。」", "past": true, "effects": [["rel", "prince", "hero_pc", -5]],
				"reply": [{"s": "prince", "t": "行，有骨气。场上见。"}]},
			{"label": "「三倍？你先把你们的坦克练好再说。」", "effects": [["rel", "prince", "hero_pc", -15], ["fame", "hero_pc", 2], ["flag", "prince_mocked"]],
				"reply": [{"s": "prince", "t": "……你给我等着。"}, {"s": "", "t": "半小时后，论坛上多了一个帖子：《钢铁意志老板被网吧选手当面嘲讽》。"}]},
		]},

	"sc_noon_meet": {"who": "hero_pc", "cast": ["noon", "hero_pc"], "show": "cg", "bg": "cg_city_stage", "title": "零点的 Noon",
		"s": 1, "from": 2, "to": 7, "prio": 50, "if": [["team_of", "noon", "zp"], ["league_of", "spark", "sec"], ["league_of", "zp", "sec"]],
		"beats": [
			{"s": "", "t": "次级联赛的后台只有一条走廊。零点的人从对面走过来，领头的女生停在你面前。"},
			{"s": "noon", "t": "你就是江驰？城市赛那个。"},
			{"s": "noon", "t": ["我看了你们的录像。你打得像一个已经知道答案的人。", "你每一波都比别人早半步。像是提前看过剧本。"]},
			{"s": "", "t": "（前世，她 22 岁就退役了。手腕的伤，没人注意到。）"},
		],
		"choices": [
			{"label": "「也许我真的知道。」", "effects": [["rel", "noon", "hero_pc", 10], ["remember", "noon", "noon_answer", 2]],
				"reply": [{"s": "noon", "t": "……那我倒想看看，答案里有没有零点。"}]},
			{"label": "「运气好而已。」", "past": true, "effects": [["rel", "noon", "hero_pc", -5]],
				"reply": [{"s": "noon", "t": "骗人。算了，场上见。"}]},
		]},

	# ------------------------------------------------------------------ S1 结果（试玩反馈 2026-12-01：输了城市赛没有交代，夺冠升级没有庆祝）
	"sc_city_out": {"who": "hero_pc", "cast": ["hero_pc", "zhou"], "show": "cg", "bg": "cg_empty_cafe", "title": "半决赛之后",
		"s": 1, "from": 1, "to": 2, "prio": 200, "if": [["flag", "city_out"]],
		"beats": [
			{"s": "", "t": "城市赛的半决赛，我们倒在了第三张图。回到网吧的时候，天已经亮了，周叔正在擦门口那块写着赛程的小黑板。"},
			{"s": "zhou", "t": ["名额的事不用愁。次级联赛是按报名排的，城市赛只管两样：奖金，和别人记不记得住你们的名字。", "联赛的位子是我交押金买下来的，跟城市赛没关系。丢的是奖金，还有面子。"]},
			{"s": "zhou", "t": ["奖金没了，这个月的伙食补贴我先停了。泡面管够，鸡腿没有。", "奖金没了，账上要紧一紧：伙食补贴先停一个月。"]},
			{"s": "", "t": "手机震了一下。本地电竞论坛的城市赛帖子里，星火的名字在第三行，后面跟着一句：「网吧队，意料之中。」"},
			{"s": "", "t": "（这是重生之后的第一场败仗。比你记得的任何一场都疼。）"},
		],
		"choices": [
			{"label": "「第三张图是我的指挥。下一次，不会再输在那里。」", "effects": [["flag", "city_revenge"], ["t_form", 0.4], ["remember", "hero_pc", "city_loss", 2]],
				"reply": [{"s": "zhou", "t": "……别光说。后面的联赛，一场一场打给我看。"}]},
			{"label": "「输一场，换一个教训。」", "past": true, "effects": [["t_sat", 2]],
				"reply": [{"s": "zhou", "t": "嗯。教训要记在脑子里，别记在心里。去睡会儿。"}]},
		],
		"enter": [["t_sat", -4], ["t_fame", -2], ["money", -1500, "城市赛失利：伙食补贴停发一个月"]]},

	# D22（2026-12-18）：决赛输了也要有交代，比半决赛出局轻
	"sc_city_runner": {"who": "hero_pc", "cast": ["hero_pc", "zhou", "bear"], "show": "cg", "bg": "cg_city_stage", "title": "决赛之后",
		"s": 1, "from": 1, "to": 2, "prio": 200, "if": [["flag", "city_runner"]],
		"beats": [
			{"s": "", "t": "城市赛决赛，最后一波团战差了半秒。主持人念冠军名字的时候，大熊还盯着屏幕上那块没占满的核心。"},
			{"s": "bear", "t": ["就差一点……就差那么一点点。", "核心就差一格。一格！"]},
			{"s": "zhou", "t": ["亚军也有奖金，够把门口那块灯牌修好了。", "第二名的奖金，够交这个月的电费。你们自己挣的。"]},
			{"s": "zhou", "t": "不过记住：进了次级联赛，没人管你们城市赛拿了第几。"},
			{"s": "", "t": "（前世，你们连决赛都没进。可这一次，你清楚地知道那一波原本能赢。）"},
		],
		"choices": [
			{"label": "「最后那波是我开早了。下次等他们先交技能。」", "effects": [["flag", "city_final_lesson"], ["t_form", 0.3], ["remember", "hero_pc", "city_final", 2]],
				"reply": [{"s": "zhou", "t": "知道错在哪就好。最怕的是输了，还不知道输在哪。"}]},
			{"label": "「亚军，也是我们的第一块奖牌。」", "past": true, "effects": [["t_sat", 2], ["rel", "bear", "hero_pc", 3]],
				"reply": [{"s": "bear", "t": "对！我要把奖牌挂在收银台上面，让每个来上网的人都看见！"}]},
		],
		"enter": [["t_sat", -1]]},

	"sc_s1_title": {"who": "hero_pc", "cast": ["hero_pc", "zhou", "bear", "fish"], "show": "cg", "bg": "cg_trophy_tv", "title": "冠军夜",
		"beats": [
			{"s": "", "t": "总决赛的最后一波团战结束，屏幕上的水晶炸成一片白光。过了好几秒，训练室里才有人喊出声。"},
			{"s": "bear", "t": ["赢……赢了？是赢了吧？谁来掐我一下！", "我先去洗把脸……不是，我先哭一会儿。"]},
			{"s": "fish", "t": "我们是……次级联赛冠军。冠军。我、我要给我妈打电话。"},
			{"s": "zhou", "t": "你们当初说「{cb}」。我那会儿当你们吹牛。", "cb": "hero_pc:promise_zhou", "alt": "我开这家店的时候，就想着有一天能看到这种场面。"},
			{"s": "", "t": "周叔把柜台下压了一年的那瓶酒拿出来，倒了小半杯，对着屏幕上的奖杯敬了一下。手机亮了：「星火网咖 · 次级联赛冠军 · 升入职业联赛」。"},
			{"s": "", "t": "你盯着那行字看了很久。这一次，不是梦了。"},
		],
		"choices": [
			{"label": "「这只是第一步。职业联赛，才是开始。」", "effects": [["rel", "zhou", "hero_pc", 4], ["flag", "s1_eyes_up"]],
				"reply": [{"s": "zhou", "t": "……行，我就知道你小子不会满足。明早照常九点训练啊。"}]},
			{"label": "「谢谢你们。今晚，什么都别想。」", "past": true, "effects": [["rel", "bear", "hero_pc", 4], ["rel", "fish", "hero_pc", 4]],
				"reply": [{"s": "bear", "t": "好！今晚我请客！……周叔，包子能赊账吗？"}]},
		],
		"enter": [["t_sat", 8], ["t_form", 0.5], ["remember", "hero_pc", "s1_champion", 3]]},

	"sc_s1_up": {"who": "hero_pc", "cast": ["hero_pc", "zhou", "bear", "fish"], "show": "cg", "bg": "cg_trophy_tv", "title": "最后一张车票",
		"beats": [
			{"s": "", "t": "升级赛的最后一张图，对面的水晶在你们眼前碎掉。耳机里是一片安静，然后是大熊的破音。"},
			{"s": "bear", "t": "我们……进了？是进职业联赛了吗？！"},
			{"s": "fish", "t": "没有冠军也没关系。我们上去了。我们真的上去了。"},
			{"s": "zhou", "t": "你们当初说「{cb}」。我那会儿当你们吹牛。", "cb": "hero_pc:promise_zhou", "alt": "我开这家店的时候，就想着有一天能看到这种场面。"},
			{"s": "", "t": "手机亮了：「星火网咖 · 升入职业联赛」。你把这行字截了图，设成了屏保。"},
		],
		"choices": [
			{"label": "「下一年，把没拿到的那座也拿回来。」", "effects": [["rel", "zhou", "hero_pc", 3], ["flag", "s1_eyes_up"]],
				"reply": [{"s": "zhou", "t": "……行。先去睡，明早九点训练。"}]},
			{"label": "「今晚什么都别想，庆祝一下。」", "past": true, "effects": [["rel", "bear", "hero_pc", 3], ["rel", "fish", "hero_pc", 3]],
				"reply": [{"s": "bear", "t": "好！今晚我请客！……周叔，包子能赊账吗？"}]},
		],
		"enter": [["t_sat", 6], ["t_form", 0.3]]},

	# ================================================================== M4-6 · S2
	"sc_s2_open": {"who": "hero_pc", "cast": ["hero_pc", "zhou"], "show": "cg", "bg": "cg_city_stage", "title": "第二年",
		"s": 2, "from": 1, "to": 2, "prio": 100,
		"beats": [
			{"s": "", "t": "职业联赛的揭幕战海报上，星火的队标印在最角落，小得几乎看不见。", "if": [["league_of", "spark", "pro"]]},
			{"s": "", "t": "又一年次级联赛。周叔把去年的赛程表从墙上撕下来，贴上新的，用透明胶一圈一圈缠紧。", "if": [["league_of", "spark", "sec"]]},
			{"s": "", "t": "（前世的这个时候，星火已经不在了。这一年，你记得的每一件事，都还没有发生。）"},
			{"s": "zhou", "t": ["网费我给你们免了。别的，自己挣。", "我把你们的赛程设成了手机屏保。别多想，就是字大好看。"]},
		],
		"choices": [
			{"label": "「今年，我们冲冠军。」", "effects": [["flag", "goal_title"], ["rel", "zhou", "hero_pc", 5]],
				"reply": [{"s": "zhou", "t": "……去年你说进职业联赛，我当你吹牛。今年我不说话了。"}]},
			{"label": "「先站稳。」", "past": true, "effects": [],
				"reply": [{"s": "zhou", "t": "嗯。站稳了，才走得久。"}]},
		],
		"enter": [["stage", "hero_pc", "被看见的人"]]},

	"sc_zero_handshake": {"who": "hero_pc", "cast": ["zero", "hero_pc"], "show": "cg", "bg": "cg_city_stage", "title": "媒体日",
		"s": 2, "from": 1, "to": 7, "prio": 80, "stage": {"zero": "高处的人"}, "if": [["league_of", "spark", "pro"], ["team_of", "zero", "sky"]],
		"beats": [
			{"s": "", "t": "媒体日。闪光灯在天穹那一排连成一片，到星火这边就稀稀拉拉的。Zero 穿过人群，朝你走过来。"},
			{"s": "zero", "t": "论坛上那个说「明年见」的，是你吧。", "if": [["remembers", "hero_pc", "replied_zero"]]},
			{"s": "zero", "t": "你就是星火的江驰？听说你们去年连工资都快发不出来了。", "if": [["not", ["remembers", "hero_pc", "replied_zero"]]]},
			{"s": "zero", "t": "职业联赛不是网吧。别第一周就哭着回去。"},
			{"s": "", "t": "（十六岁那年的天穹青训营，你们在同一间训练室待过两个月。他留下了，你被刷掉。之后的事，你只在屏幕上看。）"},
		],
		"choices": [
			{"label": "握手：「职业联赛见。」", "past": true, "effects": [["rel", "zero", "hero_pc", 5]],
				"reply": [{"s": "zero", "t": "……手倒是挺稳。"}]},
			{"label": "「我知道你今年会赢。明年就不一定了。」", "effects": [["rel", "zero", "hero_pc", -10], ["fame", "hero_pc", 3], ["remember", "zero", "ash_prophecy", 2]],
				"reply": [{"s": "zero", "t": "（他愣了一下，然后笑了。）你很奇怪。我记住你了。"}]},
			{"label": "不握手，从他身边走过去", "effects": [["rel", "zero", "hero_pc", -15], ["fame", "hero_pc", 2]],
				"reply": [{"s": "", "t": "身后的快门声响成一片。第二天，这张照片上了热搜。"}]},
		],
		"enter": [["stage", "zero", "注意到你的人"]]},

	"sc_qin_sky_msg": {"who": "hero_pc", "cast": ["qin"], "show": "phone", "title": "秦岚的消息",
		"s": 2, "from": 1, "to": 4, "prio": 70, "if": [["coach_of", "sky", "qin"], ["flag", "qin_interest"]],
		"beats": [
			{"s": "qin", "t": "我还是去了天穹。他们给的，是我这辈子拿过最好的合同。"},
			{"s": "qin", "t": "{cb}，我一直记着。", "cb": "qin:met_at_cafe", "alt": "那天在网吧，你说的话，我一直记着。"},
			{"s": "qin", "t": "所以这条消息，就当是我欠你的一句解释。"},
		],
		"choices": [
			{"label": "「祝你好运。场上见。」", "past": true, "effects": [["rel", "qin", "hero_pc", 5]],
				"reply": [{"s": "qin", "t": "场上见。我不会手下留情。"}]},
			{"label": "「你会后悔的。不是因为我，是因为沈总。」", "effects": [["rel", "qin", "hero_pc", -5], ["flag", "qin_warned"]],
				"reply": [{"s": "qin", "t": "……你知道些什么？算了，不用说。"}]},
		],
		"enter": [["stage", "qin", "天穹的教练"]]},

	"sc_qin_first_day": {"who": "hero_pc", "cast": ["qin", "hero_pc", "bear", "fish"], "show": "cg", "bg": "cg_cafe_night", "title": "第一次战术会",
		"s": 2, "from": 1, "to": 4, "prio": 85, "if": [["coach_of", "spark", "qin"]],
		"beats": [
			{"s": "", "t": "白板是周叔从楼下打印店借来的，一角还贴着「复印五毛」。秦岚把它擦干净，写下三个字：禁选表。"},
			{"s": "qin", "t": "我不管你们去年怎么打的。从今天起，禁选听我的，比赛听队长的。"},
			{"s": "bear", "t": "那……吃饭听谁的？", "if": [["team_of", "bear", "spark"]]},
			{"s": "qin", "t": "听周叔的。他付钱。"},
		],
		"choices": [
			{"label": "「就按你说的来。」", "past": true, "effects": [["rel", "qin", "hero_pc", 5]],
				"reply": [{"s": "qin", "t": "好。明天早上九点，迟到的人请全队喝奶茶。"}]},
			{"label": "「禁选我们一起定。你说理由，我们说手感。」", "effects": [["rel", "qin", "hero_pc", 10], ["t_sat", 4]],
				"reply": [{"s": "qin", "t": "……行。被老板开除以后，还是第一次有人问我的理由。"}]},
		],
		"enter": [["stage", "qin", "星火的教练"]]},

	"sc_rin_rookie": {"who": "hero_pc", "cast": ["rin", "ake"], "show": "phone", "title": "论坛热帖：16 岁",
		"s": 2, "from": 3, "to": 7, "prio": 50, "stage": {"rin": "冷脸新人"}, "if": [["team_of", "rin", "aur"]],
		"beats": [
			{"s": "ake", "t": "【热帖】极光 16 岁新人连续三周首发，老将 King 第一次坐上替补席。这一刀，极光切得够狠。"},
			{"s": "", "t": "楼下吵成一团。有人说极光忘恩负义，有人说时代变了。"},
			{"s": "", "t": "（前世，她这一年拿了新人王。你本来有机会先签下她。）"},
		],
		"choices": [
			{"label": "转发：「后生可畏。」", "effects": [["fame", "hero_pc", 1], ["rel", "rin", "hero_pc", 5]],
				"reply": [{"s": "", "t": "过了一会儿，Rin 给你的转发点了个赞。只有赞，没有评论。"}]},
			{"label": "划走", "past": true, "effects": []},
		],
		"enter": [["stage", "rin", "别人的天才"]]},

	"sc_rin_cold": {"who": "rin", "cast": ["rin", "hero_pc"], "show": "cg", "bg": "cg_cafe_night", "title": "凌晨四点",
		"s": 2, "from": 2, "to": 7, "prio": 60, "stage": {"rin": "冷脸新人"}, "if": [["team_of", "rin", "spark"]],
		"beats": [
			{"s": "", "t": "凌晨四点，训练室只亮着一台屏幕。Rin 在打自定义，同一个连招，一遍又一遍。"},
			{"s": "rin", "t": "你们打得太慢了。"},
			{"s": "rin", "t": ["第三回合那一波，我早就能上。你们都在等。", "我能切进去。每次都能。是你们跟不上。"]},
		],
		"choices": [
			{"label": "「那下一场，你来喊。」", "effects": [["rel", "rin", "hero_pc", 10], ["stage", "rin", "星火的刀"], ["remember", "rin", "rin_called", 2]],
				"reply": [{"s": "rin", "t": "……你认真的？"}, {"s": "", "t": "第二天的比赛，语音里第一次响起一个冷冷的声音：「跟我上。」"}]},
			{"label": "「慢，但是不会散。等你学会等，你就会比谁都快。」", "effects": [["rel", "rin", "hero_pc", 3], ["persona", "rin", "social", 1], ["stage", "rin", "星火的刀"]],
				"reply": [{"s": "rin", "t": "……啰嗦。"}, {"s": "", "t": "她没再说话，但那天晚上，她第一次和大家一起点了外卖。"}]},
			{"label": "「去睡觉。」", "past": true, "effects": [],
				"reply": [{"s": "rin", "t": "嗯。"}]},
		],
		"enter": [["flag", "zero_s2_seen"]]},

	"sc_rock_night": {"who": "rock", "cast": ["rock", "hero_pc"], "show": "cg", "bg": "cg_cafe_night", "title": "夜班之后",
		"s": 2, "from": 2, "to": 7, "prio": 60, "stage": {"rock": "夜班少年"}, "if": [["team_of", "rock", "spark"]],
		"beats": [
			{"s": "", "t": "早上七点，阿岩推门进来，工装上还沾着机油。他把饭盒放在键盘边上，打开电脑。"},
			{"s": "rock", "t": "厂里不给请假了。主管说，要么好好上班，要么别来了。"},
			{"s": "rock", "t": "我能撑。白天打比赛，晚上上夜班。我以前就这么过来的。"},
		],
		"choices": [
			{"label": "「辞职吧。工资我给你涨，够你寄回家。」", "effects": [["contract_pay", "rock", "mid"], ["satisfaction", "rock", 15], ["stage", "rock", "星火的城墙"], ["remember", "rock", "rock_quit_job", 3]],
				"reply": [{"s": "rock", "t": "……我妈会问我，打游戏能当饭吃吗。"}, {"s": "rock", "t": "我就说，能。"}]},
			{"label": "「两边先都撑着，等赛季打完再说。」", "past": true, "effects": [["fatigue", "rock", 20]],
				"reply": [{"s": "rock", "t": "嗯。我能行。"}]},
		]},

	"sc_mute_vex": {"who": "mute", "cast": ["mute", "hero_pc"], "show": "phone", "title": "一条私信",
		"s": 2, "from": 3, "to": 8, "prio": 65, "stage": {"mute": "不说话的人"}, "if": [["team_of", "mute", "spark"], ["team_of", "vex", "phm"]],
		"beats": [
			{"s": "mute", "t": "（转发了一张截图）"},
			{"s": "", "t": "截图上是幻影 Vex 的私信：「下周打保守一点，五万。你不说，我不说。」"},
			{"s": "mute", "t": "……他找我。"},
			{"s": "", "t": "（前世，她就是这样被拖下水的。只是那一次，没有人可以转发。）"},
		],
		"choices": [
			{"label": "「截图别删。我们一起交给联盟。」", "effects": [["flag", "phm_reported"], ["rel", "mute", "hero_pc", 15], ["stage", "mute", "开口的人"], ["remember", "mute", "mute_trusted", 3]],
				"reply": [{"s": "mute", "t": "……嗯。"}, {"s": "yan", "t": "联盟纪律委员会，严正。材料收到了。这件事，我们会查到底。"}]},
			{"label": "「拉黑他，别理。」", "past": true, "effects": [["rel", "mute", "hero_pc", 3]],
				"reply": [{"s": "mute", "t": "嗯。"}]},
		]},

	"sc_king_bench": {"who": "hero_pc", "cast": ["king", "hero_pc"], "show": "cg", "bg": "cg_cafe_night", "title": "再打一年",
		"s": 2, "from": 5, "to": 9, "prio": 60, "stage": {"king": "老将"}, "if": [["flag", "king_benched"], ["team_of", "king", "aur"]],
		"beats": [
			{"s": "", "t": "凌晨的网吧角落，一个戴帽子的人在打排位。你认出了那双手——前世的录像里，你看过它们无数次。"},
			{"s": "king", "t": "……被认出来了。我坐替补以后，晚上睡不着，就来这里。"},
			{"s": "king", "t": "我只是想再打一年。可是没有人需要一个快三十岁的输出。"},
		],
		"choices": [
			{"label": "「星火需要。合同到期了，来找我。」", "effects": [["flag", "king_hope"], ["rel", "king", "hero_pc", 15], ["stage", "king", "最后一年"], ["remember", "king", "king_hope", 3]],
				"reply": [{"s": "king", "t": "（他看了你很久。）……你们的输出，是你吧。两个输出，怎么打？"}, {"s": "hero_pc", "t": "你来了，就知道了。"}]},
			{"label": "「你已经很了不起了。」", "past": true, "effects": [["rel", "king", "hero_pc", 5]],
				"reply": [{"s": "king", "t": "谢谢。……可是了不起，不能当饭吃。"}]},
		]},

	"sc_rex_dm": {"who": "hero_pc", "cast": ["rex"], "show": "phone", "title": "Money talks",
		"s": 2, "from": 4, "to": 8, "prio": 55, "if": [["flag", "rex_unhappy"], ["team_of", "rex", "rf"], ["league_of", "spark", "pro"]],
		"beats": [
			{"s": "rex", "t": "Hey. 听说你们缺坦克。"},
			{"s": "rex", "t": "赤焰的老板说我贪心。OK，我是贪心。Money talks, amigo."},
			{"s": "", "t": "（前世，Rex 休赛期去了天穹，成了王朝的第一块拼图。）"},
		],
		"choices": [
			{"label": "「星火出得起。赛季结束，我们谈。」", "effects": [["flag", "rex_courted"], ["rel", "rex", "hero_pc", 10]],
				"reply": [{"s": "rex", "t": "Bom. 我等你的报价。别让我失望。"}]},
			{"label": "「我们只要愿意留下来的人。」", "past": true, "effects": [["rel", "rex", "hero_pc", -5]],
				"reply": [{"s": "rex", "t": "Romantic. 那祝你们好运。"}]},
		]},

	"sc_ghost_unpaid": {"who": "hero_pc", "cast": ["ghost", "hero_pc"], "show": "cg", "bg": "cg_bbq", "title": "三个月",
		"s": 2, "from": 6, "to": 9, "prio": 60, "if": [["flag", "owl_broke"], ["team_of", "ghost", "owl"]],
		"beats": [
			{"s": "", "t": "江边的烧烤摊，Ghost 一个人点了二十串，一口没动。"},
			{"s": "ghost", "t": "三个月没发工资了。我还好，风铃那孩子，每个月一半工资寄回家。"},
			{"s": "ghost", "t": "老板说下个月一定发。他上个月也是这么说的。"},
		],
		"choices": [
			{"label": "「借你们五千，先撑过这个赛季。」（-5000）", "effects": [["money", -5000, "借给夜枭"], ["flag", "owl_saved"], ["rel", "ghost", "hero_pc", 20]],
				"reply": [{"s": "ghost", "t": "（他把烤串推过来。）……这顿我请。以后的每一顿，都我请。"}]},
			{"label": "「夜枭要是撑不住，你和风铃来星火。」", "effects": [["flag", "owl_invite"], ["rel", "ghost", "hero_pc", 10], ["rel", "chime", "hero_pc", 10]],
				"reply": [{"s": "ghost", "t": "……行。我先替她谢谢你。"}]},
			{"label": "陪他坐到收摊", "past": true, "effects": [["rel", "ghost", "hero_pc", 3]]},
		]},

	"sc_bear_mom": {"who": "bear", "cast": ["bear_mom", "bear", "hero_pc"], "show": "cg", "bg": "cg_breakfast", "title": "一兜包子",
		"s": 2, "from": 2, "to": 8, "prio": 65, "stage": {"bear": "定海神针"}, "if": [["team_of", "bear", "spark"]],
		"beats": [
			{"s": "", "t": "周三上午，基地门口站着一个拎着保温袋的阿姨。大熊从椅子上弹了起来。"},
			{"s": "bear_mom", "t": "别紧张，我就来送包子。韭菜鸡蛋的，还热着。"},
			{"s": "bear_mom", "t": "这孩子从小就犟。他说要打比赛，我就让他打。你们……要好好的。"},
			{"s": "bear", "t": "妈……", "if": [["remembers", "bear", "chose_to_stay"]]},
		],
		"choices": [
			{"label": "「阿姨，他是我们队最重要的人。」", "past": true, "effects": [["satisfaction", "bear", 10], ["remember", "bear", "mom_visit", 2]],
				"reply": [{"s": "bear_mom", "t": "（她笑得眼睛都眯起来了。）那就好，那就好。"}]},
			{"label": "「下一场比赛，请阿姨来现场看。」（-300）", "effects": [["money", -300, "熊妈的门票和车费"], ["satisfaction", "bear", 15], ["t_sat", 3], ["remember", "bear", "mom_visit", 3]],
				"reply": [{"s": "", "t": "那场比赛，观众席第一排有一块手写的牌子：「熊磊加油」。大熊整场都没敢往那边看。"}]},
		],
		"enter": [["stage", "bear", "老大哥"]]},

	"sc_bear_tv": {"who": "hero_pc", "cast": ["bear", "bear_mom"], "show": "cg", "bg": "cg_breakfast", "title": "早餐店的电视",
		"s": 2, "from": 3, "to": 9, "prio": 65, "if": [["retired", "bear"]],
		"beats": [
			{"s": "", "t": "早上六点，早餐店的蒸笼冒着白气。墙角那台旧电视里，在放星火的比赛。"},
			{"s": "bear", "t": "……那一波，换我在，能扛住。"},
			{"s": "bear_mom", "t": "想回去，就回去吧。店我一个人也开得了，你在这儿，天天对着电视叹气。"},
			{"s": "bear", "t": "我都胖了十斤了。"},
		],
		"choices": [
			{"label": "（发消息给大熊）「坦克位置，一直给你留着。」", "effects": [["unretire", "bear"], ["flag", "bear_back"], ["rel", "bear", "hero_pc", 15], ["stage", "bear", "回来的人"], ["remember", "bear", "came_back", 3]],
				"reply": [{"s": "bear", "t": "……我去跑两天步。下周一，训练室见。"}, {"s": "", "t": "（大熊现在是自由身。去转会页把他签回来。）"}]},
			{"label": "（消息打好了，没有发出去）", "past": true, "effects": []},
		]},

	"sc_fish_bench": {"who": "hero_pc", "cast": ["fish"], "show": "phone", "title": "又没上场",
		"s": 2, "from": 3, "to": 8, "prio": 70, "stage": {"fish": "天穹的替补"}, "if": [["team_of", "fish", "sky"]],
		"beats": [
			{"s": "fish", "t": "今天又没上场。"},
			{"s": "fish", "t": "教练说我还要再练练。可是训练赛他们也不叫我。我好像……只是被买来放着的。"},
			{"s": "fish", "t": "我有时候会想起{cb}。", "cb": "best:fish", "alt": "我有时候会想起网吧里那几台破电脑。"},
		],
		"choices": [
			{"label": "「回来吧。我去跟天穹谈。」（赛季结束时付 4000 转会费）", "effects": [["flag", "fish_buyback"], ["rel", "fish", "hero_pc", 10]],
				"reply": [{"s": "fish", "t": "……真的可以吗？"}, {"s": "fish", "t": "那我这个赛季，好好练。等你。"}]},
			{"label": "「再坚持一下，机会会来的。」", "past": true, "effects": [["satisfaction", "fish", -5]],
				"reply": [{"s": "fish", "t": "嗯……我知道了。"}]},
		]},

	"sc_fish_polar": {"who": "fish", "cast": ["polar", "fish", "hero_pc"], "show": "cg", "bg": "cg_city_stage", "title": "偶像",
		"s": 2, "from": 2, "to": 9, "prio": 55, "if": [["team_of", "fish", "spark"], ["team_of", "polar", "aur"], ["league_of", "spark", "pro"]],
		"beats": [
			{"s": "", "t": "赛后的通道里，极光的人和你们擦肩而过。最后一个停了下来。"},
			{"s": "polar", "t": "你是星火的辅助？第三回合那个大招，你留到最后才放。留得很好。"},
			{"s": "fish", "t": "我、我……我看过你所有的比赛录像……", "if": [["remembers", "fish", "polar_tapes"]]},
			{"s": "fish", "t": "谢、谢谢……", "if": [["not", ["remembers", "fish", "polar_tapes"]]]},
		],
		"choices": [
			{"label": "（推小鱼一把）「问啊，你不是有一堆问题吗？」", "effects": [["attr", "fish", "awareness", 1], ["rel", "fish", "polar", 15], ["remember", "fish", "polar_met", 2]],
				"reply": [{"s": "polar", "t": "（她看了看表。）十分钟。问吧。"}, {"s": "", "t": "那十分钟，小鱼后来在笔记本上写满了三页。"}]},
			{"label": "（不打扰他们）", "past": true, "effects": [["rel", "fish", "polar", 5]]},
		]},

	"sc_s2_end": {"who": "hero_pc", "cast": ["hero_pc"], "show": "cg", "bg": "cg_rooftop", "title": "第二年的天台",
		"s": 2, "from": 11, "to": 13, "prio": 90, "if": [["phase", "done"]],
		"beats": [
			{"s": "", "t": "天台的风还是那么大。"},
			{"s": "", "t": "星火拿下了职业联赛冠军。前世的这一年，冠军属于极光。", "if": [["champion", "pro", "spark"]]},
			{"s": "", "t": "第一年职业联赛，星火站稳了。前世的这一年，星火根本不存在。", "if": [["league_of", "spark", "pro"], ["not", ["champion", "pro", "spark"]]]},
			{"s": "", "t": "又是一年次级联赛。前世的这一年，你在这家网吧的柜台后面收网费。", "if": [["league_of", "spark", "sec"]]},
			{"s": "", "t": "（下个赛季，天穹的王朝就要开始了。Zero、Rex、秦岚——如果他们还在一起的话。）"},
		],
		"choices": [
			{"label": "「明年，世界赛。」", "effects": [["flag", "goal_worlds"], ["t_sat", 3]],
				"reply": [{"s": "", "t": "你说得很轻，但身后有人听见了。第二天，训练室的白板上多了三个字。"}]},
			{"label": "下楼，回去复盘", "past": true, "effects": []},
		]},

	# ================================================================== M4-6 · S3
	"sc_s3_open": {"who": "hero_pc", "cast": ["hero_pc"], "show": "cg", "bg": "cg_city_stage", "title": "王朝元年",
		"s": 3, "from": 1, "to": 2, "prio": 100,
		"beats": [
			{"s": "", "t": "第三个赛季。前世，天穹的王朝就是从今年开始的。"},
			{"s": "", "t": "揭幕战的海报上，Zero、Rex 和秦岚站在一起。和你记得的一模一样。", "if": [["coach_of", "sky", "qin"], ["team_of", "rex", "sky"]]},
			{"s": "", "t": "揭幕战海报上的天穹，和你记得的不一样了。少了的那个人，是你拿走的。", "if": [["not", ["coach_of", "sky", "qin"]], ["not", ["team_of", "rex", "sky"]]]},
			{"s": "", "t": "海报上的天穹，和你记得的只差一点点。可就是这一点点，你不知道会改变什么。", "if": [["any", [["coach_of", "sky", "qin"], ["team_of", "rex", "sky"]]], ["any", [["not", ["coach_of", "sky", "qin"]], ["not", ["team_of", "rex", "sky"]]]]]},
		],
		"choices": [
			{"label": "「这一年，不能让他们开始。」", "effects": [["flag", "goal_stop_sky"], ["t_form", 0.5]]},
			{"label": "「一场一场打。」", "past": true, "effects": []},
		]},

	"sc_sulian_offer": {"who": "hero_pc", "cast": ["sulian"], "show": "phone", "title": "速联科技",
		"s": 3, "from": 1, "to": 3, "prio": 60, "if": [["league_of", "spark", "pro"]],
		"beats": [
			{"s": "sulian", "t": "江队您好！我是速联科技的孙磊。我们非常看好星火，想成为你们的主赞助商。"},
			{"s": "sulian", "t": "首付三千，签约当天到账。之后每周还有一笔。合同我已经发您邮箱了，条件绝对是业内最好的。"},
			{"s": "", "t": "（速联……前世，就是今年暴雷的那家。）", "if": [["knows", "n_sulian"]]},
		],
		"choices": [
			{"label": "「签。」（+3000）", "effects": [["money", 3000, "速联科技首付"], ["flag", "sulian_deal"]],
				"reply": [{"s": "sulian", "t": "爽快！合作愉快，江队！"}]},
			{"label": "「再考虑考虑。」", "past": true, "effects": [],
				"reply": [{"s": "sulian", "t": "没问题，随时联系我。机会不等人哦。"}]},
		]},

	"sc_sulian_crash": {"who": "hero_pc", "cast": ["sulian"], "show": "phone", "title": "清算通知",
		"s": 3, "from": 4, "to": 8, "prio": 85, "if": [["flag", "sulian_deal"], ["flag", "sulian_crash"]],
		"beats": [
			{"s": "", "t": "【速联科技清算组】贵俱乐部与我司签订的赞助合同已终止。根据合同第十四条，请于两周内退还预付款并支付违约金，合计 6000。"},
			{"s": "", "t": "你给孙经理打电话。空号。"},
			{"s": "zhou", "t": "合同第十四条？你签的时候没看？……算了，钱的事我来想办法。"},
		],
		"choices": [
			{"label": "照付（-6000）", "past": true, "effects": [["money", -6000, "速联科技清算追款"]]},
			{"label": "找律师拖着（-2500，名声受损）", "effects": [["money", -2500, "律师费"], ["fame", "hero_pc", -3], ["t_sat", -3]],
				"reply": [{"s": "", "t": "官司拖了三个月，最后不了了之。论坛上有人说，星火是「赖账的网吧队」。"}]},
		]},

	"sc_sulian_dodged": {"who": "hero_pc", "cast": ["zhou"], "show": "phone", "title": "还好",
		"s": 3, "from": 4, "to": 8, "prio": 40, "if": [["flag", "sulian_crash"], ["not", ["flag", "sulian_deal"]], ["league_of", "spark", "pro"]],
		"beats": [
			{"s": "zhou", "t": "看新闻没？速联科技倒了，好几支队的赞助费都打了水漂。"},
			{"s": "zhou", "t": "你当时怎么知道不能签的？……算了，别跟我说什么直觉。"},
		]},

	"sc_yuki_tip": {"who": "hero_pc", "cast": ["yuki", "hero_pc"], "show": "phone", "title": "陌生的号码",
		"s": 3, "from": 2, "to": 7, "prio": 75, "stage": {"yuki": "沉默的证人"},
		"if": [["team_of", "yuki", "phm"], ["team_of", "vex", "phm"], ["league_of", "phm", "pro"], ["not", ["flag", "phm_reported"]], ["league_of", "spark", "pro"]],
		"beats": [
			{"s": "yuki", "t": "对不起，突然联系您。我是幻影的 Yuki。"},
			{"s": "yuki", "t": "我有一段录音。Vex 和别人说……让我们故意输。我没有答应。可是我不知道，应该交给谁。"},
			{"s": "yuki", "t": "您上次在采访里说，「比赛就应该干干净净的」。所以我想，也许可以问您。"},
			{"s": "", "t": "（前世，幻影的假赛在今年季后赛曝光。所有人都被禁赛，包括她。）"},
		],
		"choices": [
			{"label": "「交给联盟的严正。我陪你去。」", "effects": [["flag", "phm_reported"], ["rel", "yuki", "hero_pc", 20], ["stage", "yuki", "说出来的人"], ["remember", "yuki", "yuki_brave", 3]],
				"reply": [{"s": "yan", "t": "录音我收下了。白石选手，谢谢你。接下来的事，交给联盟。"}, {"s": "yuki", "t": "……我好像，一直在等有人说这句话。"}]},
			{"label": "「这件事你别掺和，保护好自己。」", "past": true, "effects": [["rel", "yuki", "hero_pc", 3]],
				"reply": [{"s": "yuki", "t": "……好的。打扰了。"}]},
		]},

	"sc_mute_ban": {"who": "hero_pc", "cast": ["mute", "hero_pc"], "show": "cg", "bg": "cg_empty_cafe", "title": "没人信",
		"s": 3, "from": 8, "to": 13, "prio": 80, "if": [["flag", "phm_scandal"], ["team_of", "mute", "phm"]],
		"beats": [
			{"s": "", "t": "空荡荡的网吧，最后一排。Mute 戴着耳机，屏幕是黑的。"},
			{"s": "mute", "t": "我没拿钱。"},
			{"s": "mute", "t": "……可是没人信。"},
		],
		"choices": [
			{"label": "「我信。禁赛结束，来星火。」", "effects": [["flag", "mute_invite"], ["rel", "mute", "hero_pc", 20], ["remember", "mute", "ash_believed", 3]],
				"reply": [{"s": "mute", "t": "（她摘下一边耳机。）……再说一遍。"}, {"s": "hero_pc", "t": "我信。"}]},
			{"label": "在她旁边坐了一会儿", "past": true, "effects": [["rel", "mute", "hero_pc", 5]]},
		],
		"enter": [["stage", "mute", "被拖下水的人"]]},

	"sc_noon_wrist": {"who": "noon", "cast": ["noon", "hero_pc"], "show": "cg", "bg": "cg_cafe_night", "title": "手腕",
		"s": 3, "from": 1, "to": 4, "prio": 70, "stage": {"noon": "零点的王牌"}, "if": [["team_of", "noon", "spark"]],
		"beats": [
			{"s": "", "t": "训练结束，Noon 在洗手间用冷水冲手腕，冲了很久。"},
			{"s": "noon", "t": "没事。老毛病了，打完这个赛季再说。"},
			{"s": "", "t": "（前世，她就是这么说的。第二年，她再也握不住鼠标了。）", "if": [["knows", "n_noon"]]},
		],
		"choices": [
			{"label": "「停两周，去医院。这是命令。」", "effects": [["fatigue", "noon", -40], ["satisfaction", "noon", -10], ["flag", "noon_rested"], ["remember", "noon", "ash_rested_her", 3]],
				"reply": [{"s": "noon", "t": "你知道两周意味着什么吗？……行。听你的。"}, {"s": "", "t": "医生说：再晚一个月，就不是休息两周的事了。"}]},
			{"label": "「你自己的手，你自己决定。」", "past": true, "effects": [],
				"reply": [{"s": "noon", "t": "那我决定继续打。"}]},
		],
		"enter": [["stage", "noon", "被按住的手"]]},

	"sc_zero_alley": {"who": "hero_pc", "cast": ["zero", "hero_pc"], "show": "cg", "bg": "cg_bbq", "title": "后巷",
		"s": 3, "from": 2, "to": 9, "prio": 70, "stage": {"zero": "注意到你的人"}, "if": [["league_of", "spark", "pro"], ["team_of", "zero", "sky"]],
		"beats": [
			{"s": "", "t": "赛后，场馆后巷。Zero 一个人蹲在台阶上，手里的可乐已经不冒气了。"},
			{"s": "zero", "t": "你知道我为什么一直赢吗？"},
			{"s": "zero", "t": "因为我输不起。我妈把我的海报贴满了整面墙。我输一次，她就会一张一张撕下来。"},
			{"s": "zero", "t": "你那句「明年就不一定了」，我想了一整年。", "if": [["remembers", "zero", "ash_prophecy"]]},
		],
		"choices": [
			{"label": "「输一次也没什么。我输过很多次。」", "effects": [["rel", "zero", "hero_pc", 15], ["stage", "zero", "会累的人"], ["remember", "zero", "alley_talk", 2]],
				"reply": [{"s": "zero", "t": "（他笑了一下，很短。）……你这种人，最讨厌了。"}]},
			{"label": "「那你最好一直赢下去。」", "past": true, "effects": [["rel", "zero", "hero_pc", -5], ["stage", "zero", "对手"]],
				"reply": [{"s": "zero", "t": "我会的。"}]},
		],
		"enter": [["flag", "zero_s3_seen"]]},

	"sc_tower_free": {"who": "hero_pc", "cast": ["tower", "hero_pc"], "show": "cg", "bg": "cg_cafe_night", "title": "老城墙",
		"s": 3, "from": 1, "to": 5, "prio": 55, "if": [["free_agent", "tower"], ["league_of", "spark", "pro"]],
		"beats": [
			{"s": "", "t": "一个高大的韩国人站在网吧门口，看着门上的星火队标，看了很久。"},
			{"s": "tower", "t": "天穹，不要我了。（笑）Rex，比我年轻，比我贵。"},
			{"s": "tower", "t": "我的中文，不好。坦克，还可以。"},
		],
		"choices": [
			{"label": "「进来坐。明天来试训。」", "effects": [["rel", "tower", "hero_pc", 20]],
				"reply": [{"s": "tower", "t": "（他鞠了一躬。）谢谢。我会，早到。"}, {"s": "", "t": "（Tower 是自由身。去转会页报价。）"}]},
			{"label": "「祝你找到好去处。」", "past": true, "effects": []},
		]},

	"sc_chime_free": {"who": "hero_pc", "cast": ["ghost", "chime"], "show": "phone", "title": "帮个忙",
		"s": 3, "from": 1, "to": 5, "prio": 50, "if": [["free_agent", "chime"]],
		"beats": [
			{"s": "ghost", "t": "兄弟，帮个忙。风铃还没找到队。"},
			{"s": "ghost", "t": "17 岁，我带出来的。手比我当年快，就是胆子小。你考虑一下？"},
		],
		"choices": [
			{"label": "「让她来试训。」", "effects": [["rel", "chime", "hero_pc", 20], ["rel", "ghost", "hero_pc", 5]],
				"reply": [{"s": "chime", "t": "江、江队好！我明天就到！我自己带键盘！"}, {"s": "", "t": "（风铃是自由身。去转会页签下她。）"}]},
			{"label": "「我这边位置满了。」", "past": true, "effects": [],
				"reply": [{"s": "ghost", "t": "理解。我再问问别家。"}]},
		]},

	"sc_nova_home": {"who": "hero_pc", "cast": ["nova"], "show": "phone", "title": "Thinking about going home",
		"s": 3, "from": 6, "to": 9, "prio": 50, "if": [["flag", "nova_leaving"], ["team_of", "nova", "tdl"], ["league_of", "spark", "pro"]],
		"beats": [
			{"s": "", "t": "Nova 发了一条动态：一张外卖盒的照片，配文「Thinking about going home.」"},
			{"s": "nova", "t": "（私信）Sorry，发错了。……其实没发错。我想家了。这里没有人陪我说英语。"},
		],
		"choices": [
			{"label": "「走之前，来星火看看？我们队有人陪你练中文。」", "effects": [["rel", "nova", "hero_pc", 15]],
				"reply": [{"s": "nova", "t": "……You guys are weird. OK, maybe."}]},
			{"label": "「回家，什么时候都不算错。」", "past": true, "effects": [["rel", "nova", "hero_pc", 5]]},
		]},

	"sc_s3_end": {"who": "hero_pc", "cast": ["hero_pc"], "show": "cg", "bg": "cg_rooftop", "title": "第三年的天台",
		"s": 3, "from": 11, "to": 13, "prio": 90, "if": [["phase", "done"]],
		"beats": [
			{"s": "", "t": "冠军奖杯上刻着星火的名字。前世，这一座属于天穹。", "if": [["champion", "pro", "spark"]]},
			{"s": "", "t": "天穹还是拿到了冠军。王朝开始了，和你记得的一样。", "if": [["champion", "pro", "sky"]]},
			{"s": "", "t": "今年的冠军既不是你，也不是天穹。你不知道这是不是你造成的。", "if": [["not", ["champion", "pro", "spark"]], ["not", ["champion", "pro", "sky"]]]},
			{"s": "", "t": "（笔记本上，被划掉的那几行越来越多了。）"},
		],
		"choices": [
			{"label": "「改得越多，记得的就越没用。那就靠现在。」", "effects": [["flag", "trust_now"], ["t_sat", 2]]},
			{"label": "把前世笔记再翻一遍", "past": true, "effects": []},
		]},

	# ================================================================== M4-6 · S4
	"sc_s4_open": {"who": "hero_pc", "cast": ["hero_pc"], "show": "cg", "bg": "cg_cafe_night", "title": "对不上的笔记",
		"s": 4, "from": 1, "to": 2, "prio": 100,
		"beats": [
			{"s": "", "t": "第四个赛季。你翻开前世笔记，第一页就对不上了。"},
			{"s": "", "t": "笔记上写着「天穹卫冕」。可是现在的天穹，已经不是你记得的那个天穹。", "if": [["not", ["happened", "sky_s3_title"]]]},
			{"s": "", "t": "笔记上写着「天穹卫冕」。王朝还在，可你身边的人，已经和前世完全不一样了。", "if": [["happened", "sky_s3_title"]]},
			{"s": "hero_pc", "t": "（记忆是地图。可地图上的路，一条一条被我自己改掉了。）"},
		],
		"choices": [
			{"label": "「那就不靠记忆了。靠他们。」", "effects": [["flag", "trust_team"], ["t_sat", 3], ["t_rel", 3]]},
			{"label": "把还对得上的那几页，抄在新本子上", "past": true, "effects": []},
		]},

	"sc_lux_talk": {"who": "hero_pc", "cast": ["lux", "hero_pc"], "show": "cg", "bg": "cg_cafe_night", "title": "十二年",
		"s": 4, "from": 2, "to": 8, "prio": 60, "stage": {"lux": "Zero 身边的人"}, "if": [["team_of", "lux", "sky"], ["team_of", "zero", "sky"], ["league_of", "spark", "pro"]],
		"beats": [
			{"s": "", "t": "Lux 约你在星火网咖见面。她点了一杯最便宜的柠檬水，没喝。"},
			{"s": "lux", "t": "我认识凌霄十二年了。他小时候输一局游戏都会哭。"},
			{"s": "lux", "t": "现在他不哭了。他睡不着。……你们能不能，别把他逼得太紧？"},
		],
		"choices": [
			{"label": "「我不会让着他。但我会让他知道，输了也没关系。」", "effects": [["rel", "lux", "hero_pc", 10], ["rel", "zero", "hero_pc", 5], ["stage", "lux", "说了实话的人"], ["remember", "lux", "lux_truth", 2]],
				"reply": [{"s": "lux", "t": "……这句话，我说了十二年他都没听进去。也许你说，他会听。"}]},
			{"label": "「比赛就是比赛。」", "past": true, "effects": [["rel", "lux", "hero_pc", -5]],
				"reply": [{"s": "lux", "t": "嗯。我就知道。你们这种人，都一样。"}]},
		]},

	"sc_zero_3am": {"who": "hero_pc", "cast": ["zero"], "show": "phone", "title": "凌晨三点",
		"s": 4, "from": 5, "to": 9, "prio": 80, "if": [["flag", "zero_tired"], ["team_of", "zero", "sky"], ["rel", "zero", "hero_pc", ">=", 0], ["not", ["stage", "zero", "高处的人"]]],
		"beats": [
			{"s": "zero", "t": "睡不着。"},
			{"s": "zero", "t": "我不知道为什么要发给你。可能因为你是唯一一个，不想从我这里要什么的人。"},
			{"s": "zero", "t": "……别告诉别人。"},
		],
		"choices": [
			{"label": "「出来吃夜宵？江边那家，开到四点。」", "effects": [["rel", "zero", "hero_pc", 20], ["form", "zero", 1.0], ["stage", "zero", "朋友"], ["remember", "zero", "midnight_bbq", 3]],
				"reply": [{"s": "", "t": "凌晨三点半，江边。天穹的王牌和星火的队长，各自啃着一串烤玉米，谁都没提比赛。"}, {"s": "zero", "t": "下周，我还是会赢你。"}, {"s": "hero_pc", "t": "试试看。"}]},
			{"label": "（已读，不回）", "past": true, "effects": [["stage", "zero", "对手"]],
				"reply": [{"s": "", "t": "五分钟后，那条消息被撤回了。"}]},
		],
		"enter": [["flag", "zero_s4_seen"]]},

	"sc_polar_pass": {"who": "fish", "cast": ["polar", "fish"], "show": "cg", "bg": "cg_city_stage", "title": "最后一个赛季",
		"s": 4, "from": 5, "to": 10, "prio": 65, "if": [["team_of", "fish", "spark"], ["team_of", "polar", "aur"], ["attr_avg", "fish", ">=", 12.5]],
		"beats": [
			{"s": "polar", "t": "这是我最后一个赛季了。我要回斯德哥尔摩读书。"},
			{"s": "polar", "t": "下个赛季，这个联赛最好的辅助，就是你了。"},
			{"s": "fish", "t": "{cb}，我一直记得。", "cb": "fish:polar_met", "alt": "我……我还差很多。"},
		],
		"choices": [
			{"label": "（小鱼）「我会的。」", "effects": [["attr", "fish", "composure", 1], ["stage", "fish", "顶级辅助"], ["remember", "fish", "polar_pass", 3]],
				"reply": [{"s": "polar", "t": "好。那我就不担心了。"}]},
			{"label": "（小鱼）「……谢谢你。」", "past": true, "effects": [["rel", "fish", "polar", 5]]},
		]},

	"sc_rin_offer": {"who": "rin", "cast": ["rin", "hero_pc"], "show": "cg", "bg": "cg_rooftop", "title": "五倍",
		"s": 4, "from": 9, "to": 13, "prio": 75, "stage": {"rin": "星火的刀"}, "if": [["team_of", "rin", "spark"], ["attr_avg", "rin", ">=", 13.5]],
		"beats": [
			{"s": "rin", "t": "天穹找我了。五倍。"},
			{"s": "rin", "t": "沈总说，星火是个不错的跳板，但只是跳板。"},
			{"s": "rin", "t": "{cb}。我没忘。", "cb": "rin:rin_called", "alt": "我在等你说点什么。"},
		],
		"choices": [
			{"label": "「我给你涨到顶薪。剩下的，你自己选。」", "effects": [["contract_pay", "rin", "top"], ["satisfaction", "rin", 20], ["rel", "rin", "hero_pc", 10]],
				"reply": [{"s": "rin", "t": "……跳板也好。我想看看，从这块板子能跳多高。"}]},
			{"label": "「你自己决定。」", "past": true, "effects": [["chain", "rin_decides"]]},
		]},

	"sc_king_last": {"who": "king", "cast": ["king", "hero_pc"], "show": "cg", "bg": "cg_bbq", "title": "老将",
		"s": [3, 4, 5], "from": 3, "to": 9, "prio": 55, "if": [["team_of", "king", "spark"]],
		"beats": [
			{"s": "king", "t": "我在极光的时候，觉得冠军是理所当然的。"},
			{"s": "king", "t": "在这里，我第一次觉得，赢一场比赛，可以这么开心。"},
			{"s": "king", "t": "{cb}。我每天都在想这句话。", "cb": "king:king_hope", "alt": "谢谢你们，让我再打一年。"},
		],
		"choices": [
			{"label": "「那就打到你不想打为止。」", "effects": [["satisfaction", "king", 15], ["stage", "king", "星火的老将"]],
				"reply": [{"s": "king", "t": "（他笑了。）你们中国人说……老骥伏枥？"}]},
			{"label": "「教教他们。」（King 带一带队友）", "past": true, "effects": [["t_rel", 3], ["stage", "king", "星火的老将"]],
				"reply": [{"s": "", "t": "那以后，训练室多了一个规矩：每周五晚上，King 讲录像。"}]},
		]},

	"sc_s4_end": {"who": "hero_pc", "cast": ["hero_pc"], "show": "cg", "bg": "cg_rooftop", "title": "第四年的天台",
		"s": 4, "from": 11, "to": 13, "prio": 90, "if": [["phase", "done"]],
		"beats": [
			{"s": "", "t": "明年，是你记得的最后一年。"},
			{"s": "", "t": "前世的第五年冬天，你在网吧的柜台后面，看着 Zero 捧起世界赛的奖杯，然后睡着了。"},
			{"s": "", "t": "（再醒来的时候，你回到了五年前。如果这一次，那一晚过去了，会发生什么？）"},
		],
		"choices": [
			{"label": "「明年的世界赛，我们要在场。」", "effects": [["flag", "goal_final"], ["t_form", 0.5]]},
			{"label": "下楼，睡觉", "past": true, "effects": []},
		]},

	# ================================================================== M4-6 · S5 / S6
	"sc_s5_open": {"who": "hero_pc", "cast": ["hero_pc", "zhou"], "show": "cg", "bg": "cg_cafe_night", "title": "最后一年",
		"s": 5, "from": 1, "to": 2, "prio": 100,
		"beats": [
			{"s": "", "t": "第五个赛季。前世笔记只剩最后几页了。"},
			{"s": "zhou", "t": "柜台后面那把椅子，我一直没扔。你那时候天天坐那儿，盯着电视看别人打比赛。", "if": [["remembers", "hero_pc", "promise_zhou"]]},
			{"s": "zhou", "t": "又一年了。你小子，比我想的能折腾。", "if": [["not", ["remembers", "hero_pc", "promise_zhou"]]]},
			{"s": "hero_pc", "t": "（那把椅子。前世，我就是在那儿睡着的。）"},
		],
		"choices": [
			{"label": "「这一次，我要站在那个舞台上。」", "effects": [["flag", "goal_final"], ["rel", "zhou", "hero_pc", 5]],
				"reply": [{"s": "zhou", "t": "那我把椅子搬到观众席去。"}]},
			{"label": "「先打好眼前这一场。」", "past": true, "effects": []},
		],
		"enter": [["stage", "hero_pc", "世界的门口"]]},

	"sc_five_years": {"who": "bear", "cast": ["bear", "fish", "hero_pc"], "show": "cg", "bg": "cg_bbq", "title": "第五年的烧烤",
		"s": 5, "from": 3, "to": 9, "prio": 70, "if": [["team_of", "bear", "spark"], ["team_of", "fish", "spark"]],
		"beats": [
			{"s": "", "t": "江边的烧烤摊换了老板，招牌还是那块。"},
			{"s": "bear", "t": "五年了。{cb}，你们还记得吗？", "cb": "bear:first_win", "alt": "五年了。"},
			{"s": "fish", "t": "我那时候，连语音都不敢开。"},
			{"s": "bear", "t": "现在你在语音里骂我。"},
		],
		"choices": [
			{"label": "举杯：「敬网吧。」", "past": true, "effects": [["t_rel", 5], ["remember", "bear", "five_years", 3], ["remember", "fish", "five_years", 3]],
				"reply": [{"s": "", "t": "三个塑料杯碰在一起。没有人说下一句。不需要。"}]},
			{"label": "举杯：「敬还没打完的比赛。」", "effects": [["t_form", 0.5], ["t_rel", 3], ["remember", "bear", "five_years", 2], ["remember", "fish", "five_years", 2]],
				"reply": [{"s": "fish", "t": "……你是不是想说世界赛？"}, {"s": "bear", "t": "他就是想说世界赛。"}]},
		]},

	"sc_s5_night": {"who": "hero_pc", "cast": ["hero_pc"], "show": "cg", "bg": "cg_city_stage", "title": "那一晚",
		"s": 5, "from": 10, "to": 10, "prio": 96, "if": [["phase", "worlds"]],
		"beats": [
			{"s": "", "t": "世界赛的灯光比你想象的还要亮。"},
			{"s": "", "t": "前世的今晚，你在一块 21 寸的屏幕前，看着这片光，睡着了。"},
			{"s": "", "t": "这一次，你站在光里。{cb}，你都记得。", "cb": "best:hero_pc", "alt": "这一次，你站在光里。"},
		],
		"choices": [
			{"label": "「这一晚，我醒着过。」", "past": true, "effects": [["remember", "hero_pc", "the_night", 3], ["t_form", 0.5]]},
		]},

	# ------------------------------------------------------------------ D38-F4（2026-12-18）：每季必有的宿敌时刻和「那一晚」的兜底
	# 原本只有星火进了职业联赛才见得到 Zero；还在次级联赛（或这一季没碰上）时，他从远处出现：热搜、采访、体育版。
	"sc_zero_far2": {"who": "hero_pc", "cast": ["hero_pc"], "show": "phone", "title": "热搜",
		"s": 2, "from": 8, "to": 12, "prio": 60, "if": [["team_of", "zero", "sky"], ["not", ["flag", "zero_s2_seen"]]],
		"beats": [
			{"s": "", "t": "手机推送：「天穹 Zero 刷新职业联赛单季击倒纪录」。配图里他捧着 MVP 奖杯，没有笑。"},
			{"s": "", "t": ["评论区第一条：「次级联赛那几支网吧队，这辈子都见不到这种场面吧。」两万个赞。", "热评第一：「这才叫职业选手。其他人都是来凑数的。」"]},
			{"s": "", "t": "（前世，你就是在这样的评论区里一条一条往下翻，翻到天亮。）"},
		],
		"choices": [
			{"label": "「两万个赞而已。明年，我们自己上热搜。」", "effects": [["flag", "zero_far_vow"], ["t_form", 0.2]],
				"reply": [{"s": "", "t": "你把手机扣在桌上。训练室里，大家的键盘声一下也没停。"}]},
			{"label": "……继续往下翻", "past": true, "effects": [["t_fatigue", 4]],
				"reply": [{"s": "", "t": "等你抬起头，窗外已经有点亮了。"}]},
		],
		"enter": [["flag", "zero_s2_seen"]]},

	"sc_zero_far3": {"who": "hero_pc", "cast": ["hero_pc", "zero"], "show": "phone", "title": "采访视频",
		"s": 3, "from": 10, "to": 12, "prio": 60, "if": [["team_of", "zero", "sky"], ["not", ["flag", "zero_s3_seen"]]],
		"beats": [
			{"s": "", "t": "有人把天穹的赛后采访转进了战队群。主持人问 Zero：联赛里，还有谁值得你认真对待？"},
			{"s": "zero", "t": ["……没有。", "（他想了很久。）……暂时没有。"]},
			{"s": "", "t": "视频停在他起身离开的那一帧。他走得很快，像是在躲什么。"},
			{"s": "", "t": "（前世再过一年，他就打不动了。没人知道为什么。你现在开始有点明白了。）"},
		],
		"choices": [
			{"label": "「总有一天，他会认真看我们一眼。」", "effects": [["flag", "zero_noticed_far"], ["t_form", 0.2]]},
			{"label": "关掉视频", "past": true, "effects": []},
		],
		"enter": [["flag", "zero_s3_seen"]]},

	"sc_zero_far4": {"who": "hero_pc", "cast": ["hero_pc"], "show": "phone", "title": "体育版",
		"s": 4, "from": 10, "to": 12, "prio": 60, "if": [["team_of", "zero", "sky"], ["not", ["flag", "zero_s4_seen"]]],
		"beats": [
			{"s": "", "t": "体育版的小标题：「Zero 连续三场评分垫底，天穹考虑轮换」。"},
			{"s": "", "t": "配图是一张模糊的侧脸，帽檐压得很低。你认得那个坐姿：前世的你，在网吧柜台后面也是这么坐的。"},
			{"s": "", "t": "（前世的这一年，他在季后赛前宣布休息，之后再也没回到首发。）"},
		],
		"choices": [
			{"label": "给他发一条消息", "effects": [["rel", "zero", "hero_pc", 3], ["flag", "zero_msg_s4"]],
				"reply": [{"s": "", "t": "消息显示已读。过了很久，对面回了一个字：「嗯。」"}]},
			{"label": "「这是他自己的路。」", "past": true, "effects": []},
		],
		"enter": [["flag", "zero_s4_seen"]]},

	# 「那一晚」的另一种：星火没进 S5 世界赛时，在网吧的大屏幕前醒着看完总决赛
	"sc_s5_night_home": {"who": "hero_pc", "cast": ["hero_pc", "zhou"], "show": "cg", "bg": "cg_trophy_tv", "title": "那一晚",
		"s": 5, "from": 11, "to": 13, "prio": 96, "if": [["phase", "done"], ["not", ["remembers", "hero_pc", "the_night"]]],
		"beats": [
			{"s": "", "t": "世界赛总决赛的那一晚，星火网咖的大屏幕开着，声音调到了最大。"},
			{"s": "", "t": "前世的今晚，你就坐在这块屏幕前，看着看着睡着了。醒来的时候奖杯已经有了主人，你连最后一波团战都没看到。"},
			{"s": "zhou", "t": ["又发呆？这场你得好好看。明年说不定就轮到你们了。", "看清楚了：站在上面的人，也是一场一场打上去的。"]},
			{"s": "", "t": "这一次，你从第一张图看到了最后一波团战。屏幕上的光很亮，你一秒都没有闭眼。"},
		],
		"choices": [
			{"label": "「这一晚，我醒着过。」", "past": true, "effects": [["remember", "hero_pc", "the_night", 2], ["t_form", 0.3]]},
			{"label": "「明年，我要站在那片光里。」", "effects": [["remember", "hero_pc", "the_night", 2], ["flag", "s6_vow"], ["t_sat", 2]],
				"reply": [{"s": "zhou", "t": "……行。那明年的电费，我先替你们攒着。"}]},
		]},

	"sc_s5_end": {"who": "hero_pc", "cast": ["hero_pc"], "show": "cg", "bg": "cg_rooftop", "title": "记忆的尽头",
		"s": 5, "from": 11, "to": 13, "prio": 95, "if": [["phase", "done"]],
		"beats": [
			{"s": "", "t": "……这一次，捧起世界赛奖杯的人，是你。", "if": [["worlds_champ", "spark"]]},
			{"s": "", "t": "Zero 还是捧起了奖杯。可这一次，你站在同一片灯光下，而不是网吧的柜台后面。", "if": [["worlds_champ", "sky"], ["remembers", "hero_pc", "the_night"]]},
			{"s": "", "t": "这一年结束了。和前世不一样的结束。", "if": [["not", ["worlds_champ", "spark"]]]},
			{"s": "", "t": "前世的记忆，到这里就结束了。笔记的最后一页，写着那天的日期，后面全是空白。"},
		],
		"choices": [
			{"label": "「明年会怎样，我也不知道了。」", "past": true, "effects": []},
			{"label": "把笔记本合上，放进抽屉", "effects": [["flag", "notes_closed"], ["t_sat", 3]]},
		],
		"enter": [["stage", "hero_pc", "改写过的人"]]},

	"sc_s6_open": {"who": "hero_pc", "cast": ["hero_pc"], "show": "cg", "bg": "cg_cafe_night", "title": "空白页",
		"s": 6, "from": 1, "to": 2, "prio": 100,
		"beats": [
			{"s": "", "t": "第六个赛季。你第一次在不知道结局的情况下，走进训练室。"},
			{"s": "", "t": "原来，所有人都是这样过来的。"},
		],
		"choices": [
			{"label": "「开始吧。」", "past": true, "effects": [["t_sat", 3]]},
		]},

	# ================================================================== M4-6 · 世界赛 · 外赛区宿敌 (any season the human club plays it)
	"sc_w_first": {"who": "hero_pc", "cast": ["hero_pc", "bear", "fish"], "show": "cg", "bg": "cg_city_stage", "title": "世界赛",
		"s": [2, 3, 4, 5, 6], "from": 10, "to": 10, "prio": 97, "if": [["phase", "worlds"]],
		"beats": [
			{"s": "", "t": "八支战队的队旗挂在穹顶下面。星火的那一面，是周叔托人连夜赶出来的，边上还有一根线头。"},
			{"s": "bear", "t": "……我腿有点软。", "if": [["team_of", "bear", "spark"]]},
			{"s": "fish", "t": "我也是。", "if": [["team_of", "fish", "spark"]]},
			{"s": "hero_pc", "t": "（前世，我连这里的门票都没有买过。）"},
		],
		"choices": [
			{"label": "「在网吧打了那么多年，今天换个大点的网吧。」", "past": true, "effects": [["t_sat", 3], ["remember", "hero_pc", "worlds_eve", 3]],
				"reply": [{"s": "", "t": "有人笑出了声。腿好像没那么软了。"}]},
			{"label": "「看看台下。都是来看我们输的。那就让他们失望。」", "effects": [["t_form", 0.5], ["remember", "hero_pc", "worlds_eve", 2]]},
		]},

	"sc_w_kael": {"who": "hero_pc", "cast": ["kael", "hero_pc"], "show": "cg", "bg": "cg_city_stage", "title": "苍鹰的 Kael",
		"s": [2, 3, 4, 5, 6], "from": 10, "to": 10, "prio": 90, "if": [["phase", "worlds"], ["vs", "x_hwk"]],
		"beats": [
			{"s": "", "t": "赛前发布会。苍鹰的 Kael 坐在你旁边，全程只看着自己的手机。记者问他怎么看星火。"},
			{"s": "kael", "t": "……星火？没听过。"},
			{"s": "kael", "t": "（翻译补了一句）他说，他只记得赢过他的人的名字。"},
			{"s": "", "t": "（前世，他和 Zero 打了三次世界赛决赛。Zero 赢了两次。）"},
		],
		"choices": [
			{"label": "「打完，你就记住了。」", "effects": [["fame", "hero_pc", 3], ["flag", "kael_met"], ["rel", "kael", "hero_pc", -10]],
				"reply": [{"s": "kael", "t": "（他第一次抬起头，看了你一眼。）……OK."}]},
			{"label": "（笑笑，不说话）", "past": true, "effects": [["flag", "kael_met"]]},
		]},

	"sc_w_kael_won": {"who": "hero_pc", "cast": ["kael"], "show": "phone", "title": "一条英文私信",
		"s": [2, 3, 4, 5, 6], "from": 10, "to": 10, "prio": 88, "if": [["phase", "worlds"], ["h2h", "x_hwk", "won"]],
		"beats": [
			{"s": "kael", "t": "Starfire. 江驰。"},
			{"s": "kael", "t": "我记住了。下次，不会再输。"},
		]},

	"sc_w_kael_lost": {"who": "hero_pc", "cast": ["kael"], "show": "phone", "title": "还不够",
		"s": [2, 3, 4, 5, 6], "from": 10, "to": 10, "prio": 86, "if": [["phase", "worlds"], ["h2h", "x_hwk", "lost"], ["not", ["h2h", "x_hwk", "won"]]],
		"beats": [
			{"s": "", "t": "Kael 的赛后采访只有一句话，在论坛上被转了几万次。"},
			{"s": "kael", "t": "星火，还不够。明年再来。"},
		],
		"choices": [
			{"label": "回复：「明年见。」", "effects": [["flag", "kael_rematch"], ["t_form", 0.3]]},
			{"label": "不回", "past": true, "effects": []},
		]},

	"sc_w_kael_again": {"who": "hero_pc", "cast": ["kael", "hero_pc"], "show": "cg", "bg": "cg_city_stage", "title": "又见面了",
		"s": [3, 4, 5, 6], "from": 10, "to": 10, "prio": 91, "if": [["phase", "worlds"], ["vs", "x_hwk"], ["flag", "kael_met"]],
		"beats": [
			{"s": "kael", "t": "又是你。"},
			{"s": "kael", "t": "这次，我看了你的录像。全部。"},
		],
		"choices": [
			{"label": "「我也是。」", "past": true, "effects": [["t_form", 0.3]]},
		]},

	"sc_w_felix": {"who": "hero_pc", "cast": ["felix"], "show": "phone", "title": "Café team",
		"s": [2, 3, 4, 5, 6], "from": 10, "to": 10, "prio": 85, "if": [["phase", "worlds"], ["vs", "x_vlk"]],
		"beats": [
			{"s": "", "t": "维京的 Felix 发了一条动态，配图是一杯拿铁。"},
			{"s": "felix", "t": "Café team vs Vikings. Should be quick. 喝完这杯就打完了。"},
			{"s": "", "t": "评论区有人翻出了星火网咖的大众点评：「网费便宜，就是椅子有点硬。」"},
		],
		"choices": [
			{"label": "回复：「慢慢喝。这杯我们请。」", "effects": [["fame", "hero_pc", 2], ["rel", "felix", "hero_pc", -10], ["t_form", 0.3]],
				"reply": [{"s": "felix", "t": "Ha. I like you. 场上见。"}]},
			{"label": "不理他", "past": true, "effects": []},
		]},

	"sc_w_felix_won": {"who": "hero_pc", "cast": ["felix"], "show": "phone", "title": "You're real",
		"s": [2, 3, 4, 5, 6], "from": 10, "to": 10, "prio": 84, "if": [["phase", "worlds"], ["h2h", "x_vlk", "won"]],
		"beats": [
			{"s": "felix", "t": "OK, OK. You're real."},
			{"s": "felix", "t": "那杯拿铁，我欠你们的。下次我请。"},
		]},

	"sc_w_haru": {"who": "hero_pc", "cast": ["haru", "hero_pc"], "show": "cg", "bg": "cg_city_stage", "title": "研究",
		"s": [2, 3, 4, 5, 6], "from": 10, "to": 10, "prio": 85, "if": [["phase", "worlds"], ["vs", "x_szr"]],
		"beats": [
			{"s": "", "t": "旋风的 Haru 在走廊里拦住你，深深鞠了一躬。"},
			{"s": "haru", "t": "江驰先生。我看了你们所有的比赛录像，一共一百一十七场。"},
			{"s": "haru", "t": "你的习惯是，第三回合从左边进场。今天，我会在左边等你。"},
		],
		"choices": [
			{"label": "「那今天，我从右边。」", "effects": [["t_form", 0.5], ["rel", "haru", "hero_pc", 5]],
				"reply": [{"s": "haru", "t": "（他又鞠了一躬。）那我也会在右边等。"}]},
			{"label": "「谢谢你的研究。」", "past": true, "effects": [["rel", "haru", "hero_pc", 10]]},
		]},

	"sc_w_ace": {"who": "hero_pc", "cast": ["ace"], "show": "phone", "title": "直播间",
		"s": [2, 3, 4, 5, 6], "from": 10, "to": 10, "prio": 85, "if": [["phase", "worlds"], ["vs", "x_cdr"]],
		"beats": [
			{"s": "", "t": "秃鹫的 Ace 在开赛前开了直播，三十万人在线。"},
			{"s": "ace", "t": "Chat, who even is Starfire? 我等会儿一个人收掉他们输出的时候，记得 clip。"},
			{"s": "", "t": "弹幕里刷过一行：「星火是谁？」「网吧队」「哈哈哈哈」"},
		],
		"choices": [
			{"label": "（在他的直播间发一条弹幕）「clip 好了。」", "effects": [["fame", "hero_pc", 3], ["rel", "ace", "hero_pc", -5]],
				"reply": [{"s": "ace", "t": "Wait, is that… 是他本人？Chat, he's HERE! 哈哈，有意思！"}]},
			{"label": "关掉直播", "past": true, "effects": []},
		]},

	"sc_w_duda": {"who": "hero_pc", "cast": ["duda", "hero_pc"], "show": "cg", "bg": "cg_city_stage", "title": "Rex 的老乡",
		"s": [2, 3, 4, 5, 6], "from": 10, "to": 10, "prio": 85, "if": [["phase", "worlds"], ["vs", "x_jgr"]],
		"beats": [
			{"s": "duda", "t": "你就是星火的队长？Rafael 跟我说过你们。"},
			{"s": "duda", "t": "他说你们给的钱不多，但是饭很好吃。还有个胖子，抢他的鸡腿。", "if": [["team_of", "rex", "spark"]]},
			{"s": "duda", "t": "他说你们是一群疯子，网吧出来的疯子。", "if": [["not", ["team_of", "rex", "spark"]]]},
			{"s": "duda", "t": "我喜欢疯子。所以今天，我会很认真。"},
		],
		"choices": [
			{"label": "「替我们跟 Rex 问好。」", "past": true, "effects": [["rel", "duda", "hero_pc", 5]]},
			{"label": "「那就来一场疯子的比赛。」", "effects": [["t_form", 0.3], ["rel", "duda", "hero_pc", 10]],
				"reply": [{"s": "duda", "t": "Vamos!"}]},
		]},

	"sc_w_linh": {"who": "hero_pc", "cast": ["linh", "hero_pc"], "show": "cg", "bg": "cg_city_stage", "title": "另一家网吧",
		"s": [2, 3, 4, 5, 6], "from": 10, "to": 10, "prio": 85, "if": [["phase", "worlds"], ["vs", "x_nga"]],
		"beats": [
			{"s": "linh", "t": "我们也是从网吧打出来的。在河内，一个比你们那里还小的网吧，只有十二台电脑。"},
			{"s": "linh", "t": "我表姐 Moss 说，星火的人很好。", "if": [["team_of", "moss", "spark"]]},
			{"s": "linh", "t": "我表姐在赤焰。她说，你们这种队，最难打。", "if": [["not", ["team_of", "moss", "spark"]]]},
			{"s": "linh", "t": "所以，今天是两家网吧的比赛。"},
		],
		"choices": [
			{"label": "「输了的请赢了的吃夜宵。」", "effects": [["rel", "linh", "hero_pc", 15], ["t_sat", 2]],
				"reply": [{"s": "linh", "t": "（她笑了。）河粉，还是烧烤？"}]},
			{"label": "握手", "past": true, "effects": [["rel", "linh", "hero_pc", 5]]},
		]},

	"sc_w_zero": {"who": "hero_pc", "cast": ["zero", "hero_pc"], "show": "cg", "bg": "cg_city_stage", "title": "在世界赛碰上",
		"s": [2, 3, 4, 5, 6], "from": 10, "to": 10, "prio": 92, "if": [["phase", "worlds"], ["vs", "sky"], ["team_of", "zero", "sky"]],
		"beats": [
			{"s": "zero", "t": "在家门口打了这么多年，最后在这里碰上。"},
			{"s": "zero", "t": "{cb}。今天不会有了。", "cb": "zero:midnight_bbq", "alt": "今天，我不会输。"},
			{"s": "zero", "t": "……但是打完以后，可以有。", "if": [["stage", "zero", "朋友"]]},
		],
		"choices": [
			{"label": "握手：「全力。」", "past": true, "effects": [["rel", "zero", "hero_pc", 5], ["remember", "zero", "worlds_meet", 3]]},
			{"label": "「这一次，我不会在电视前看你捧杯。」", "effects": [["t_form", 0.5], ["remember", "zero", "worlds_meet", 2]],
				"reply": [{"s": "zero", "t": "……电视前？你在说什么？"}, {"s": "hero_pc", "t": "没什么。开始吧。"}]},
		]},

	# ================================================================== M4-6 · more S4 / S5
	"sc_sky_owner": {"who": "hero_pc", "cast": ["sky_owner"], "show": "phone", "title": "沈总的电话",
		"s": 4, "from": 1, "to": 6, "prio": 70, "if": [["league_of", "spark", "pro"]],
		"beats": [
			{"s": "sky_owner", "t": "江队长，我是天穹的沈万钧。我就直说了：你们队里最好的那个人，天穹想要。"},
			{"s": "sky_owner", "t": "价钱你开。天穹买冠军，也买对手。买走了对手，冠军就便宜了。"},
			{"s": "", "t": "（前世，天穹就是这样把小鱼签走的。不是为了用他，是为了不让别人用。）"},
		],
		"choices": [
			{"label": "「不卖。」", "past": true, "effects": [["rel", "sky_owner", "hero_pc", -10]],
				"reply": [{"s": "sky_owner", "t": "年轻人。好，我记住你了。"}]},
			{"label": "「卖。」（卖掉身价最高的队员）", "effects": [["sell_best", "spark"], ["t_sat", -8]],
				"reply": [{"s": "", "t": "转会费当天到账。训练室里，那张椅子空了。没有人说话。"}]},
		]},

	"sc_mute_voice": {"who": "mute", "cast": ["mute", "hero_pc"], "show": "cg", "bg": "cg_cafe_night", "title": "一整句话",
		"s": [4, 5], "from": 2, "to": 9, "prio": 55, "stage": {"mute": "开口的人"}, "if": [["team_of", "mute", "spark"]],
		"beats": [
			{"s": "", "t": "复盘的时候，Mute 举起了手。整个训练室安静下来。"},
			{"s": "mute", "t": "第二回合，我们的视野放错了。对面辅助每次都从下面那片草丛绕，我看了十一场，都是这样。下次我先去那里等她。"},
			{"s": "", "t": "这是她来星火以后，说过的最长的一句话。"},
		],
		"choices": [
			{"label": "「就按你说的。下一场的视野，你来排。」", "effects": [["rel", "mute", "hero_pc", 10], ["attr", "mute", "awareness", 1], ["remember", "mute", "mute_trusted", 1]],
				"reply": [{"s": "mute", "t": "……嗯。"}]},
			{"label": "带头鼓掌", "past": true, "effects": [["t_rel", 3]],
				"reply": [{"s": "", "t": "Mute 的耳朵红了。她低下头，假装在看录像。"}]},
		]},

	"sc_fish_mom": {"who": "fish", "cast": ["fish_mom", "fish"], "show": "cg", "bg": "cg_trophy_tv", "title": "裱起来的截图",
		"s": [4, 5], "from": 2, "to": 9, "prio": 50, "if": [["team_of", "fish", "spark"], ["league_of", "spark", "pro"]],
		"beats": [
			{"s": "", "t": "小鱼妈妈第一次来基地，手里捧着一个相框。"},
			{"s": "fish_mom", "t": "他第一次拿 MVP 那天，截图发给我。我就拿去照相馆，让人裱起来了。", "if": [["remembers", "fish", "fish_first_mvp"]]},
			{"s": "fish_mom", "t": "他小时候什么都怕，怕黑，怕考试，怕跟人说话。", "if": [["not", ["remembers", "fish", "fish_first_mvp"]]]},
			{"s": "fish_mom", "t": "现在他在电视上，跟几万人面前说话。我看着都想哭。"},
			{"s": "fish", "t": "妈！……别说了。"},
		],
		"choices": [
			{"label": "「阿姨，他是联赛里最好的辅助。」", "past": true, "effects": [["satisfaction", "fish", 10], ["rel", "fish", "hero_pc", 5]]},
			{"label": "「把相框挂训练室吧。」", "effects": [["satisfaction", "fish", 5], ["t_sat", 3], ["t_rel", 2]],
				"reply": [{"s": "", "t": "相框挂在了白板旁边。小鱼每次经过，都会伸手把它扶正一点。"}]},
		]},

	"sc_qin_last": {"who": "hero_pc", "cast": ["qin", "hero_pc"], "show": "cg", "bg": "cg_rooftop", "title": "你知道些什么",
		"s": 5, "from": 3, "to": 9, "prio": 75, "if": [["coach_of", "spark", "qin"]],
		"beats": [
			{"s": "qin", "t": "我一直想问你一件事。"},
			{"s": "qin", "t": "四年前，你在网吧角落里跟我争禁选。你说的那几套阵容，三年以后才流行起来。"},
			{"s": "qin", "t": "你到底是谁？"},
		],
		"choices": [
			{"label": "「如果我说，我是从五年后回来的呢？」", "effects": [["rel", "qin", "hero_pc", 10], ["remember", "qin", "ash_truth", 3]],
				"reply": [{"s": "qin", "t": "（她看了你很久，然后笑了。）……那五年后的我，在干什么？"}, {"s": "hero_pc", "t": "在天穹。赢了三次冠军。"}, {"s": "qin", "t": "那这一次的我，比较喜欢现在。"}]},
			{"label": "「一个看录像看得比较多的人。」", "past": true, "effects": [["rel", "qin", "hero_pc", 3]],
				"reply": [{"s": "qin", "t": "……好吧。不想说就不说。"}]},
		]},
	# ================================================================== 新手流程回调（前世的记忆）：台词的源头是 tutorial_db.CALLBACKS（test_tutorial_db 校验两边一致）
	"sc_cb_prince_meet": {"who": "hero_pc", "cast": ["prince", "hero_pc"], "show": "cg", "bg": "cg_city_stage", "title": "老相识", "s": 1, "from": 2, "to": 12, "prio": 62, "if": [["vs", "iw"]],
		"beats": [
			{"s": "prince", "t": "临江理工那个？居然真打进次级联赛了。"},
			{"s": "prince", "t": "那天我说什么来着——下次记得禁鹰隼。", "if": [["flag", "pl_x5_lose"]]},
			{"s": "prince", "t": "校赛赢一次，就以为自己能打职业了？", "if": [["flag", "pl_x5_win"]]},
			{"s": "prince", "t": "论坛上那句「赛场上见」，是你吧。今天就见。", "if": [["flag", "pl_replied"]]},
			{"s": "hero_pc", "t": "（他还不知道，自己明年就会把这支队卖掉。）"},
		],
		"choices": [
			{"label": "「今天记得禁鹰隼。免费教你的。」", "effects": [["rel", "prince", "hero_pc", -3], ["flag", "prince_tipped"]], "reply": [{"s": "prince", "t": "……你说什么？"}]},
			{"label": "不理他，戴上耳机", "effects": [], "past": true, "reply": [{"s": "", "t": "你戴上耳机。外面的声音一下子远了。"}]},
		]},
	"sc_cb_gu_forum": {"who": "hero_pc", "cast": ["hero_pc", "guwb"], "show": "phone", "title": "论坛 · 城市赛", "s": 1, "from": 1, "to": 3, "prio": 150, "if": [["flag", "city_champ"], ["flag", "pl_seen"]],
		"beats": [
			{"s": "", "t": "城市赛冠军是一支网吧队？星火什么来头？", "name": "路人"},
			{"s": "guwb", "t": "星火的输出是我们临江理工电竞社出去的。当年在校队，体系意识还是我带出来的。"},
			{"s": "", "t": "那他怎么不在你们校队了？", "name": "路人"},
			{"s": "", "t": "顾文博没有再回复。"},
		],
		"choices": [
			{"label": "回帖：「是吗。」", "effects": [["fame", "hero_pc", 1], ["flag", "gu_replied"]], "reply": [{"s": "", "t": "哈哈哈哈本人来了", "name": "路人"}]},
			{"label": "不回", "effects": [], "past": true, "reply": [{"s": "", "t": "你划走了。前世你在意过这种话，这一次没有。"}]},
		]},
	"sc_cb_gu_tickets": {"who": "hero_pc", "cast": ["hero_pc", "guwb", "chen"], "show": "phone", "title": "顾文博", "s": 1, "from": 11, "to": 12, "prio": 45, "if": [["phase", "done"], ["flag", "pl_seen"]],
		"beats": [
			{"s": "guwb", "t": "江驰，好久不见。恭喜。"},
			{"s": "guwb", "t": "社里的学弟学妹都想去现场学习一下。能不能帮忙留四张票？"},
			{"s": "guwb", "t": "毕竟大家都是临江理工出来的。"},
		],
		"choices": [
			{"label": "「票给陈一帆，让他带人来。」", "effects": [["rel", "chen", "hero_pc", 4], ["flag", "gu_tickets_chen"]], "reply": [{"s": "guwb", "t": "……也行。"}]},
			{"label": "「好。四张。」", "effects": [["rel", "guwb", "hero_pc", 3], ["flag", "gu_tickets_given"]], "reply": [{"s": "guwb", "t": "谢了。比赛加油，记得体系。"}]},
			{"label": "已读不回", "effects": [], "past": true, "reply": [{"s": "", "t": "你把对话框划到了最下面。"}]},
		]},
}

## 人物志 (epilogue): one line per final stage, then the strongest memories as callbacks
const EPILOGUES := {
	"hero_pc": {"带队的人": "江驰带着一支网吧队打完了第一个正式赛季。前世这一年他输掉了一切；这一年，他至少还有一群愿意跟他走下去的人。",
		"重生": "江驰回到了五年前，却还没有想好要怎么改写。",
		"被看见的人": "江驰的名字开始出现在别人的赛前采访里。被看见，原来是这种感觉。",
		"世界的门口": "江驰站在了前世只在电视里见过的门口。门后面是什么，他第一次不知道。",
		"改写过的人": "前世的那一晚过去了。江驰醒着，身边的人也都还在。剩下的路，没有笔记，只有他们。"},
	"bear": {"定海神针": "大熊留了下来。他还是那句「没事，我扛着」，只是现在大家都知道，这句话他是认真的。",
		"家里的压力": "大熊还在犹豫。家里的电话越来越频繁，他接起来的时候，总会先走到门外。",
		"要走的人": "大熊打完了这个赛季。他把队服叠得整整齐齐，放进了早餐店后屋的柜子里。",
		"回家的人": "大熊回了家。早餐店的蒸笼每天早上六点准时冒气，他偶尔还会在群里问一句：「今天赢了没？」",
		"憨厚的兄弟": "大熊还是那个大熊：话不多，挡在最前面。",
		"老大哥": "大熊成了星火的老大哥。新来的队员第一天都会收到一兜包子，韭菜鸡蛋的，熊妈包的。",
		"回来的人": "大熊从早餐店回来了。胖了十斤，跑了两周步，又瘦回去五斤。剩下的五斤，他说是用来扛伤害的。"},
	"fish": {"留下来的兄弟": "小鱼拒绝了天穹。他说不清为什么，只记得那天晚上，天台的风很大。",
		"天穹的替补": "小鱼去了天穹。新队服很合身，替补席的椅子也很软。前世，他在那把椅子上坐了三年。",
		"站起来的辅助": "小鱼不再在赛前睡不着了。他开始在语音里报点，声音不大，但所有人都听得见。",
		"崩溃边缘": "小鱼越来越少说话。训练赛里，他的技能总是慢半拍放出去。",
		"被天穹看上": "天穹的报价还压在小鱼的手机里，他一直没有回复。",
		"怕输的天才": "小鱼还是那个怕输的天才。没人知道他会变成什么样，包括他自己。",
		"回家的鱼": "小鱼从天穹回来了。他在天穹一共上场了零次，回来的第一场，就拿了 MVP。",
		"顶级辅助": "小鱼成了联赛最好的辅助。他的手机里还存着第一张 MVP 截图，妈妈裱起来的那张，挂在家里客厅。"},
	"zero": {"高处的人": "Zero 还站在高处，看不见下面的人。",
		"注意到你的人": "Zero 开始在赛前翻星火的录像。他没跟任何人说过。",
		"会累的人": "Zero 第一次承认自己会累。说出来以后，好像也没有那么累了。",
		"对手": "Zero 和江驰，是彼此最想赢的人。也只是这样。",
		"朋友": "Zero 和江驰还是会在场上拼个你死我活。只是赛后，江边多了一张固定的桌子。"},
	"qin": {"被开除的教练": "秦岚还在等一支愿意听她说话的队。",
		"天穹的教练": "秦岚去了天穹，和前世一样。天穹的禁选表，从此再也没有出过错。",
		"星火的教练": "秦岚留在了星火。白板上的「禁选表」三个字，一直没有擦掉过。"},
	"rin": {"冷脸新人": "Rin 还是很少笑。不过，她现在会等大家一起吃饭了。",
		"星火的刀": "Rin 成了星火最快的那把刀。她在语音里喊「跟我上」的时候，没有人再犹豫。",
		"别人的天才": "Rin 去了别的队，拿了很多奖。偶尔在场上遇见，她会冲星火的方向点一下头。"},
	"rock": {"夜班少年": "阿岩还在两头跑：白天训练，晚上上夜班。他说他能行。",
		"星火的城墙": "阿岩辞掉了夜班。他妈妈问打游戏能不能当饭吃，他寄回家的钱回答了这个问题。"},
	"mute": {"不说话的人": "Mute 还是不怎么说话。",
		"开口的人": "Mute 交出了那张截图。从那以后，她在语音里说的话，比过去一年加起来还多。",
		"被拖下水的人": "Mute 被假赛案拖累，禁赛了一段时间。她没拿过一分钱，有人信了，有人没信。"},
	"king": {"老将": "King 还在极光，替补席上，等一个上场的机会。",
		"最后一年": "King 说他只想再打一年。没有人知道，这一年会有多长。",
		"星火的老将": "King 在星火打完了职业生涯的最后几年。每周五晚上的录像课，是他留下来的规矩。"},
	"noon": {"零点的王牌": "Noon 还在零点，把每一场都当最后一场打。",
		"被按住的手": "Noon 被按着去了医院。她嘴上说耽误了两周，手腕却一直好好的。"},
	"yuki": {"沉默的证人": "Yuki 把录音锁在了抽屉里。她不知道，有一天会不会后悔。",
		"说出来的人": "Yuki 把录音交给了联盟。幻影的风暴过去以后，她是唯一一个，还能抬头走进赛场的人。"},
	"lux": {"Zero 身边的人": "Lux 还在 Zero 身边，替他把话说完。",
		"说了实话的人": "Lux 说出了那句十二年都没说出口的话。说给江驰听，其实是说给凌霄听。"},
}
const EPILOGUE_CB := "他会记得{cb1}，也会记得{cb2}。"
const EPILOGUE_CB1 := "他会记得{cb1}。"
