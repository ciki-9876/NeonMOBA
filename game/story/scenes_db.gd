extends RefCounted
## Story scenes (M3, 剧情场景系统): hand-written, multi-beat scenes with variants and callbacks to what the characters
## remember. The simulation decides what happens (game/story/story.gd); scenes stage it. Design and rules:
## docs/design/剧情文本方案评估.md (方案 D), docs/design/角色设计规范.md.
##
## SCENES[id] = {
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
	"hero_pc": {"start": "重生", "all": ["重生", "带队的人"]},
	"bear": {"start": "憨厚的兄弟", "all": ["憨厚的兄弟", "家里的压力", "定海神针", "要走的人", "回家的人"]},
	"fish": {"start": "怕输的天才", "all": ["怕输的天才", "站起来的辅助", "崩溃边缘", "被天穹看上", "留下来的兄弟", "天穹的替补"]},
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
}

const SCENES := {
	# ------------------------------------------------------------------ 开季
	"sc_rebirth": {"who": "hero_pc", "cast": ["hero_pc", "zhou"], "show": "cg", "bg": "cg_cafe_night", "title": "五年前的凌晨",
		"s": 1, "from": 0, "to": 1, "prio": 100,
		"beats": [
			{"s": "", "t": "凌晨四点，星火网咖。屏幕上还亮着那一局的结算画面，像一张来不及撕掉的旧日历。"},
			{"s": "", "t": "你盯着手机上的日期看了很久——这是五年前。Zero 还没捧起第一座奖杯，大熊还没去送外卖，小鱼还没在天穹的替补席上坐满三年。"},
			{"s": "hero_pc", "t": ["……这次，不会再那样了。", "……这一次，换我来改写。"]},
			{"s": "zhou", "t": ["小兔崽子，又通宵？电费你们交啊？", "又在我这儿过夜？我这是网吧，不是旅馆。"]},
			{"s": "zhou", "t": "城市赛的报名表我替你们交了，一场一场打。别给我丢人。"},
		],
		"choices": [
			{"label": "「放心吧周叔，今年我们打进职业联赛。」", "effects": [["rel", "zhou", "hero_pc", 10], ["remember", "hero_pc", "promise_zhou", 2], ["flag", "goal_bold"]],
				"reply": [{"s": "zhou", "t": "……口气倒不小。行，打不进去，下个月开始网费你们自己交。"}]},
			{"label": "「先把基本功练扎实，一场一场来。」", "past": true, "effects": [["rel", "zhou", "hero_pc", 5]],
				"reply": [{"s": "zhou", "t": "嗯，这话像个人话。比你去年强。"}]},
		],
		"enter": [["stage", "hero_pc", "带队的人"]]},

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
				"reply": [{"s": "", "t": "潮水退下去又涨上来。那几天，没有人提起比赛。"}]},
			{"label": "各自回家，下个赛季再见", "past": true, "effects": [["t_fatigue", -12], ["t_sat", 2]],
				"reply": [{"s": "", "t": "你一个人在空荡荡的基地里待了一晚，第二天，又有人拖着行李箱回来了。"}]},
		]},
}

## S1 人物志 (epilogue) of the vertical slice: one line per final stage, then the strongest memories as callbacks
const EPILOGUES := {
	"hero_pc": {"带队的人": "江驰带着一支网吧队打完了第一个正式赛季。前世这一年他输掉了一切；这一年，他至少还有一群愿意跟他走下去的人。",
		"重生": "江驰回到了五年前，却还没有想好要怎么改写。"},
	"bear": {"定海神针": "大熊留了下来。他还是那句「没事，我扛着」，只是现在大家都知道，这句话他是认真的。",
		"家里的压力": "大熊还在犹豫。家里的电话越来越频繁，他接起来的时候，总会先走到门外。",
		"要走的人": "大熊打完了这个赛季。他把队服叠得整整齐齐，放进了早餐店后屋的柜子里。",
		"回家的人": "大熊回了家。早餐店的蒸笼每天早上六点准时冒气，他偶尔还会在群里问一句：「今天赢了没？」",
		"憨厚的兄弟": "大熊还是那个大熊：话不多，挡在最前面。"},
	"fish": {"留下来的兄弟": "小鱼拒绝了天穹。他说不清为什么，只记得那天晚上，天台的风很大。",
		"天穹的替补": "小鱼去了天穹。新队服很合身，替补席的椅子也很软。前世，他在那把椅子上坐了三年。",
		"站起来的辅助": "小鱼不再在赛前睡不着了。他开始在语音里报点，声音不大，但所有人都听得见。",
		"崩溃边缘": "小鱼越来越少说话。训练赛里，他的技能总是慢半拍放出去。",
		"被天穹看上": "天穹的报价还压在小鱼的手机里，他一直没有回复。",
		"怕输的天才": "小鱼还是那个怕输的天才。没人知道他会变成什么样，包括他自己。"},
}
const EPILOGUE_CB := "他会记得{cb1}，也会记得{cb2}。"
const EPILOGUE_CB1 := "他会记得{cb1}。"
