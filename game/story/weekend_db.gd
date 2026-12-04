extends RefCounted
## Weekend events (M3-5): what the club can do on a Sunday. Pure data in the scene format of game/story/scenes_db.gd
## (beats, choices with effects, replies) plus the fields the weekend picker reads. Rules: docs/design/周末事件设计.md.
##   "type"    team | role | social | minigame | adventure | prep       (a weekend offers cards of different types)
##   "rarity"  common | rare | legend                                    (70 / 25 / 5, with a pity rule)
##   "unique"  true = once a career, otherwise once a season
##   "if"      conditions to be offered; "weight": [[condition, factor]...] multiplies the chance when true
##   "must"    true = always one of the cards when its conditions hold (a character's own event)
##   "prep"    true = only the weekend before the play-offs; "pitch" = the line a teammate writes in the group chat
##   "proposer" = who writes it (a person id; empty = a random teammate). In texts "$a" and "$b" are two teammates
##   (never the protagonist) picked when the weekend is offered.
## Mini-games are started by the effect ["minigame", "exhibition"] and the stream chain ["stream_next"]
## (game/story/weekend.gd). More cards (集市, 网吧擂台, the old man at the cafe, 假期节点) come with M3-7.

const EVENTS := {
	"wk_bbq": {"type": "team", "loc": "烧烤摊", "rarity": "common", "title": "江边烧烤", "show": "cg", "bg": "cg_bbq",
		"cast": ["hero_pc"], "weight": [[["team_sat", "<", 60], 2.0]], "proposer": "",
		"pitch": {"rin": "江边 撸串 去不去", "*": "周末去江边撸串吧！老地方，我请客——AA 的那种。"},
		"beats": [
			{"s": "", "t": "周日晚上，江边的老地方。炭火噼啪响，啤酒泡沫往外冒。"},
			{"s": "$a", "t": {"rin": "先来十串", "*": ["老板！先来三十串！", "今天谁都别跟我抢单！"]}},
			{"s": "$b", "t": {"rin": "你少吃点", "*": ["……你是饿了几天？", "你少吃点，先给我留两串。"]}},
		],
		"choices": [
			{"label": "放开点，全队都敞开吃（-300）", "effects": [["money", -300, "团队聚餐"], ["t_rel", 6], ["t_sat", 6], ["t_fatigue", 3]],
				"reply": [{"s": "$a", "t": {"rin": "谢了", "*": "队长大气！"}}, {"s": "", "t": "一桌人吃到老板开始收摊，才勾肩搭背地往回走。"}]},
			{"label": "随便点几串，吃完早点回去（-120）", "past": true, "effects": [["money", -120, "团队聚餐"], ["t_rel", 3], ["t_sat", 3], ["t_fatigue", -3]],
				"reply": [{"s": "$b", "t": {"rin": "行 明天早起", "*": "也行，明天还要早起。"}}]},
		]},

	"wk_overnight": {"type": "team", "loc": "网咖", "rarity": "common", "title": "通宵开黑", "show": "cg", "bg": "cg_cafe_night",
		"cast": ["zhou"], "if": [["team_fatigue", "<", 65]], "proposer": "",
		"pitch": {"rin": "通宵 开黑", "*": "今晚通宵开黑吧！不打排位，打娱乐，随便玩！"},
		"beats": [
			{"s": "", "t": "凌晨两点的星火网咖，只剩你们几个人和泡面的味道。"},
			{"s": "$a", "t": {"rin": "这把我辅助 别抢", "*": ["这把我玩辅助，你们谁敢抢我人头！", "来来来，换个英雄，谁用平时不练的谁请客。"]}},
			{"s": "zhou", "t": ["小兔崽子们，电费谁交？你们周叔我不是慈善家。", "吵死了！要通宵就小声点，别吵到我睡觉。"]},
		],
		"choices": [
			{"label": "开到天亮", "effects": [["t_form", 1.0], ["t_fatigue", 15], ["t_rel", 5], ["roll", 0.3, [["rel", "zhou", "hero_pc", -3]], []]],
				"reply": [{"s": "", "t": "天亮的时候，所有人瘫在椅子上笑成一团。"}, {"s": "zhou", "t": "明天谁敢迟到，我把你们网费翻倍。"}]},
			{"label": "打到两点就收工", "past": true, "effects": [["t_form", 0.5], ["t_fatigue", 6], ["t_rel", 3]],
				"reply": [{"s": "$b", "t": {"rin": "该睡了", "*": "行，再玩下去明天起不来了。"}}]},
		]},

	"wk_rain": {"type": "team", "loc": "网咖", "rarity": "common", "title": "雨天，窝在网咖", "show": "cg", "bg": "cg_cafe_night",
		"cast": [], "proposer": "",
		"pitch": {"rin": "窝网咖 过录像", "*": "这天气出门干嘛，窝网咖吧，顺便把上周的录像过一遍。"},
		"beats": [
			{"s": "", "t": "窗外下着大雨。玻璃上的水痕把霓虹灯拉成了一条条彩线。"},
			{"s": "$a", "t": {"rin": "有暖气 够了", "*": ["早知道带伞了……不过窝在这里也不错。", "有热的泡面，有暖气，还有什么好抱怨的。"]}},
		],
		"choices": [
			{"label": "把上周的录像一起过一遍", "effects": [["t_fatigue", -8], ["t_rel", 3], ["t_form", 0.3]],
				"reply": [{"s": "$b", "t": {"rin": "我那波走位 确实离谱", "*": "原来我那波走位这么离谱……"}}]},
			{"label": "什么都不做，发发呆", "past": true, "effects": [["t_fatigue", -15], ["t_rel", 2]],
				"reply": [{"s": "", "t": "雨声很催眠。有人趴在桌上睡着了，谁也没有叫醒他。"}]},
		]},

	"wk_park": {"type": "team", "loc": "江边公园", "rarity": "common", "title": "江边晨跑", "show": "cg", "bg": "",
		"cast": [], "proposer": "",
		"pitch": {"rin": "周日早上 江边跑步", "*": "我们天天坐着，腰都要废了。周日早上去江边跑两圈吧？"},
		"beats": [
			{"s": "", "t": "清晨的江边公园，空气里有一点潮湿的青草味。"},
			{"s": "$a", "t": {"rin": "不行了 歇会", "*": ["我、我不行了……让我歇会……", "这才跑了一圈！你们等等我！"]}},
			{"s": "$b", "t": {"rin": "前面有早餐摊", "*": "再坚持一下，前面有早餐摊。"}},
		],
		"choices": [
			{"label": "跑完去吃早餐摊（-60）", "past": true, "effects": [["money", -60, "早餐"], ["t_fatigue", -10], ["t_sat", 4], ["t_rel", 2]],
				"reply": [{"s": "", "t": "热豆浆配油条，是这个赛季吃得最踏实的一顿。"}]},
			{"label": "一个人慢慢走走，想想战术", "effects": [["t_fatigue", -6], ["form", "hero_pc", 0.3]],
				"reply": [{"s": "", "t": "江风很大，你把脑子里乱成一团的东西一件一件理顺。"}]},
		]},

	"wk_fish_polar": {"type": "role", "loc": "联赛场馆", "rarity": "common", "title": "陪小鱼看 Polar 的比赛", "show": "cg", "bg": "cg_city_stage",
		"cast": ["fish", "hero_pc"], "must": true, "proposer": "fish",
		"if": [["team_of", "fish", "spark"], ["week", ">=", 2], ["any", [["stage", "fish", "怕输的天才"], ["stage", "fish", "站起来的辅助"]]]],
		"pitch": "极光这周末有比赛……Polar 会上。你……想不想一起去看？",
		"beats": [
			{"s": "", "t": "联赛场馆的观众席，灯光暗下去，选手入场。"},
			{"s": "fish", "t": "是 Polar。她的站位……每一步都像提前算好的。"},
			{"s": "fish", "t": ["我要是也能……不，不可能的。", "我连开团的时候都会手抖。"]},
		],
		"choices": [
			{"label": "赛后带他去选手通道，试着打个招呼", "effects": [["rel", "fish", "hero_pc", 8], ["remember", "fish", "polar_tapes", 2],
				["roll", 0.5, [["form", "fish", 0.6], ["satisfaction", "fish", 6]], [["rel", "fish", "hero_pc", 2]]]],
				"reply": [{"s": "fish", "t": "她、她居然对我点了点头……我可以三天不洗手了！"}]},
			{"label": "坐在座位上，陪他把比赛看完再聊", "past": true, "effects": [["rel", "fish", "hero_pc", 5], ["form", "fish", 0.5], ["remember", "fish", "polar_tapes", 1]],
				"reply": [{"s": "fish", "t": "谢谢……有你在，我觉得没那么怕了。"}]},
		]},

	"wk_dream": {"type": "role", "loc": "宿舍", "rarity": "common", "title": "前世的梦", "show": "cg", "bg": "",
		"cast": ["hero_pc"], "proposer": "", "must": true, "if": [["form", "hero_pc", "<=", -0.4]],
		"pitch": "",
		"beats": [
			{"s": "", "t": "你又梦到了那个赛季。灯光、尖叫、被人群淹没的一次次落败。"},
			{"s": "hero_pc", "t": "（……那个时候，我是怎么走到这一步的？）"},
		],
		"choices": [
			{"label": "再睡一会儿，看看梦后面是什么", "effects": [["form", "hero_pc", 0.5], ["recall", "n_sulian"], ["t_fatigue", -4]],
				"reply": [{"s": "", "t": "梦的尽头，是一份拖欠赞助费的公告。你在半夜醒来，把它写进了笔记。"}]},
			{"label": "爬起来，打两把排位压压惊", "past": true, "effects": [["form", "hero_pc", 0.3], ["fatigue", "hero_pc", 5]],
				"reply": [{"s": "", "t": "屏幕上的血条不断跳动，很快，梦就不那么真实了。"}]},
		]},

	"wk_king_bbq": {"type": "social", "loc": "烧烤摊", "rarity": "rare", "unique": true, "title": "隔壁桌的 King", "show": "cg", "bg": "cg_bbq",
		"cast": ["king"], "proposer": "", "pitch": "那家烧烤摊今天挺热闹的，去不去？",
		"if": [["season", ">=", 2], ["flag", "king_benched"], ["team_of", "king", "aur"]],
		"beats": [
			{"s": "", "t": "隔壁桌坐着一个熟悉的身影。他面前摆着没动过的烤串，手机里放着极光的比赛回放。"},
			{"s": "king", "t": ["……看什么看。想笑就笑。", "坐板凳的滋味，你们这种年轻队伍不会懂的。"]},
		],
		"choices": [
			{"label": "拎着啤酒坐过去，陪他喝两杯", "effects": [["rel", "king", "hero_pc", 12], ["recall", "n_king"], ["remember", "king", "bbq_night", 1]],
				"reply": [{"s": "king", "t": "……你这人有点意思。我这把年纪，总算有人愿意听我说两句。"}]},
			{"label": "点点头，当没看见", "past": true, "effects": [],
				"reply": [{"s": "", "t": "你们谁也没说话。他那桌的烤串，直到收摊也没有人动。"}]},
		]},

	"wk_rex_meet": {"type": "social", "loc": "烧烤摊", "rarity": "rare", "unique": true, "title": "偶遇 Rex", "show": "cg", "bg": "cg_bbq",
		"cast": ["rex"], "proposer": "", "pitch": "今天去江边走走？听说那边有家巴西烤肉……",
		"if": [["season", ">=", 2], ["week", ">=", 3], ["flag", "rex_unhappy"], ["team_of", "rex", "rf"]],
		"beats": [
			{"s": "", "t": "江边烧烤摊旁边，一个高大的巴西人正对着手机说着葡萄牙语，语气越来越冲。"},
			{"s": "rex", "t": ["Eles não me ouvem… 他们根本不听我说话！", "赤焰把我当成什么了？一个坦克机器吗？"]},
		],
		"choices": [
			{"label": "请他吃一顿家乡口味的烤肉（-200）", "effects": [["money", -200, "请 Rex 吃饭"], ["rel", "rex", "hero_pc", 12], ["satisfaction", "rex", 5], ["flag", "rex_warm"]],
				"reply": [{"s": "rex", "t": "你是第一个问我想吃什么的人。Obrigado."}]},
			{"label": "在旁边听他把话说完", "past": true, "effects": [["rel", "rex", "hero_pc", 5]],
				"reply": [{"s": "rex", "t": "……谢谢你听我说。至少今晚我不那么生气了。"}]},
		]},

	"wk_exhibition": {"type": "minigame", "loc": "商场中庭", "rarity": "rare", "title": "商业表演赛", "show": "cg", "bg": "cg_city_stage",
		"cast": ["zhou"], "proposer": "zhou", "weight": [[["money", "<", 4000], 2.0]], "if": [["week", ">=", 3]],
		"pitch": "商场搞活动，请咱们去打一场表演赛。场地费他们出，赢了还有奖金。去不去？",
		"beats": [
			{"s": "", "t": "商场中庭搭起了一个小舞台，大屏幕上滚动着赞助商的标志。"},
			{"s": "zhou", "t": ["对面是本地的几个战队，观众都是路过的。别打太狠，也别输得太难看。", "热身，拿钱，涨点名气。听懂没有？"]},
		],
		"choices": [
			{"label": "认真打，拿个好看的比分", "effects": [["minigame", "exhibition", "serious"]],
				"reply": [{"s": "", "t": "{game}"}]},
			{"label": "当作娱乐，换几个平时不练的英雄", "effects": [["minigame", "exhibition", "casual"]],
				"reply": [{"s": "", "t": "{game}"}]},
			{"label": "不去，在基地休息", "past": true, "effects": [["t_fatigue", -8]],
				"reply": [{"s": "zhou", "t": "钱都不要？……随你。"}]},
		]},

	"wk_stream": {"type": "minigame", "loc": "直播基地", "rarity": "rare", "title": "直播首秀", "show": "cg", "bg": "cg_cafe_night",
		"cast": [], "proposer": "", "if": [["week", ">=", 2]],
		"pitch": {"rin": "直播 周末专场 去不去", "*": "有个直播平台想让我们开一场周末专场！可以边打边回答弹幕。"},
		"beats": [
			{"s": "", "t": "直播间的提示灯亮起来，右上角的在线人数跳到了几百。"},
			{"s": "$a", "t": {"rin": "开场你来", "*": ["弹幕刷得好快……我怎么觉得有点紧张。", "队长，你来开场吧，我负责在后面撑场面。"]}},
		],
		"choices": [
			{"label": "开播！回答观众的问题", "effects": [["stream_next"]], "reply": []},
			{"label": "算了，今天不播", "past": true, "effects": [],
				"reply": [{"s": "$b", "t": {"rin": "下次", "*": "也行，下次再说。"}}]},
		]},

	"wk_prep_tapes": {"type": "prep", "loc": "训练室", "rarity": "common", "title": "封闭复盘", "show": "cg", "bg": "cg_cafe_night",
		"cast": [], "prep": true, "proposer": "",
		"pitch": {"rin": "看对手录像 周末", "*": "季后赛之前最后一个周末，我想把对手这个赛季的录像再过一遍。"},
		"beats": [
			{"s": "", "t": "训练室的灯一直亮到很晚。屏幕上的画面一遍遍倒回去，暂停，又继续。"},
			{"s": "$a", "t": {"rin": "他每次先手都是同一个技能", "*": ["这个人每次先手都是用同一个技能……", "他们的第二个核心，永远打在我们的右侧。"]}},
		],
		"choices": [
			{"label": "把每一个对手都看一遍", "effects": [["t_form", 0.8], ["t_fatigue", 8]],
				"reply": [{"s": "$b", "t": {"rin": "下一步 我能猜到", "*": "我感觉自己已经能预测他们下一步了。"}}]},
			{"label": "只看最强的那一支", "past": true, "effects": [["t_form", 0.5], ["t_fatigue", 3]],
				"reply": [{"s": "$a", "t": {"rin": "看清楚 剩下临场", "*": "重点看清楚，剩下的交给临场。"}}]},
		]},

	"wk_prep_chill": {"type": "prep", "loc": "江边公园", "rarity": "common", "title": "放空一天", "show": "cg", "bg": "",
		"cast": [], "prep": true, "proposer": "",
		"pitch": {"rin": "周末 什么都不想", "*": "接下来的比赛只会越来越难。这个周末，咱们什么都不想，好不好？"},
		"beats": [
			{"s": "", "t": "没有训练，没有录像，没有战术板。只有一个下午的阳光。"},
			{"s": "$a", "t": {"rin": "拍张照 等拿冠军再看", "*": ["我都快忘了上次什么都不想是什么时候了。", "来，拍张照。等拿了冠军再翻出来看。"]}},
		],
		"choices": [
			{"label": "出去走走，聊点别的", "past": true, "effects": [["t_fatigue", -12], ["t_sat", 5], ["t_rel", 4]],
				"reply": [{"s": "$b", "t": {"rin": "轻松", "*": "好久没这么轻松了。"}}]},
		]},

	"wk_notes_found": {"type": "adventure", "loc": "联赛场馆", "rarity": "rare", "title": "捡到的战术笔记", "show": "cg", "bg": "cg_city_stage",
		"cast": [], "proposer": "", "pitch": {"rin": "去场馆 看别队打", "*": "联赛场馆那边有个活动，顺便去看看别的队怎么打？"},
		"if": [["week", ">=", 2]],
		"beats": [
			{"s": "", "t": "散场后的观众席。有人把一本战术笔记落在了座位上，封面上写着一支强队的名字。"},
			{"s": "$a", "t": {"rin": "这是下场的安排", "*": "……队长，这是不是他们下场比赛的安排？"}},
		],
		"choices": [
			{"label": "原封不动送回战队休息室", "past": true, "effects": [["t_fame", 1], ["news", "有人在联赛场馆捡到战术本，原封不动还给了对方，这家战队被传为美谈。"]],
				"reply": [{"s": "", "t": "对方教练接过笔记，沉默了一下，说了句「谢谢」。"}]},
			{"label": "偷偷翻一翻（有风险）", "effects": [["t_form", 0.8], ["roll", 0.2, [["t_fame", -3], ["news", "论坛上有人说星火偷看对手战术笔记，帖子被顶上了热榜。"]], []]],
				"reply": [{"s": "$b", "t": {"rin": "没看到 你们也没", "*": "我什么都没看到。你们也什么都没看到。"}}]},
		]},

	# ------------------------------------------------------------------ M3-7: more cards
	"wk_market": {"type": "adventure", "loc": "城西夜市", "rarity": "common", "title": "夜市淘旧货", "show": "cg", "bg": "cg_bbq",
		"cast": [], "proposer": "", "weight": [[["money", ">=", 3000], 1.5]],
		"pitch": {"rin": "夜市 淘键鼠", "*": "城西夜市今晚开张，听说有人摆旧键鼠的摊，去淘淘？"},
		"beats": [
			{"s": "", "t": "夜市的灯一串串亮起来。塑料布上堆满了旧键盘、旧鼠标和说不清来历的耳机。"},
			{"s": "$a", "t": {"rin": "轴体不错", "*": ["这个轴体手感绝了！……老板，能便宜点吗？", "哇，这个鼠标垫比我们基地的还大。"]}},
			{"s": "$b", "t": {"rin": "能用的不超过三个", "*": ["别被忽悠了，这堆里能用的不超过三个。", "你先问问是不是真货。"]}},
		],
		"choices": [
			{"label": "认真挑几件，试试手感（-200）", "effects": [["money", -200, "夜市淘货"], ["roll", 0.35, [["t_form", 0.8], ["news", "星火的选手在夜市淘到一块神仙鼠标垫，据说手感很好。"]], [["t_form", 0.2]]], ["t_rel", 3]],
				"reply": [{"s": "$a", "t": {"rin": "这块还行", "*": "这块……好像还真行？"}}, {"s": "", "t": "回基地的路上，每个人手里都多了一包不知道有没有用的小东西。"}]},
			{"label": "只逛不买，吃点小吃", "past": true, "effects": [["t_fatigue", -8], ["t_sat", 3]],
				"reply": [{"s": "$b", "t": {"rin": "面筋比键盘值", "*": "这一串烤面筋，比什么键盘都值。"}}]},
		]},

	"wk_arena": {"type": "team", "loc": "网咖", "rarity": "common", "title": "网吧擂台", "show": "cg", "bg": "cg_cafe_night",
		"cast": ["zhou"], "if": [["week", ">=", 2], ["team_fatigue", "<", 75]], "proposer": "",
		"pitch": {"rin": "隔壁来下战书 周叔这儿摆擂台", "*": "隔壁几家网吧的人来下战书了，说要在周叔这儿摆擂台，输的请客！"},
		"beats": [
			{"s": "", "t": "星火网咖里坐满了陌生面孔。墙上用马克笔写着赌注：输的一方请全场泡面。"},
			{"s": "zhou", "t": ["丢人的话，你们以后别说是我这儿出去的。", "赢了泡面我请，输了你们自己掏钱。"]},
			{"s": "$a", "t": {"rin": "来", "*": ["这帮人看着就不好惹……", "不就是打架嘛，来！"]}},
		],
		"choices": [
			{"label": "全员上阵，认真打（有赢有输）", "effects": [["roll", 0.65, [["t_fame", 2], ["money", 300, "擂台奖金"], ["t_rel", 4]], [["t_fatigue", 6], ["t_rel", 2], ["money", -150, "请全场泡面"]]]],
				"reply": [{"s": "", "t": "擂台打到半夜，围观的人比网吧的座位还多。"}, {"s": "zhou", "t": "……还行。下次别在我面前丢人。"}]},
			{"label": "当陪练，让他们过过瘾", "past": true, "effects": [["t_rel", 3], ["t_fatigue", 2]],
				"reply": [{"s": "$b", "t": {"rin": "输赢无所谓", "*": "输赢无所谓，大家玩得开心就行。"}}]},
		]},

	"wk_old_man": {"type": "adventure", "loc": "网咖", "rarity": "legend", "unique": true, "title": "网吧角落里的老人", "show": "cg", "bg": "cg_cafe_night",
		"cast": ["stranger"], "if": [["week", ">=", 3], ["staff_free", "oldman"]], "proposer": "",
		"pitch": {"rin": "周叔说角落有个老头 只打一个英雄 去看看", "*": "周叔说这几天网吧角落里总坐着个老头，天天只打一个英雄，要不要去看看？"},
		"beats": [
			{"s": "", "t": "靠窗的角落，一个戴老花镜的老人坐在最旧的那台机子前，面前放着一杯没喝完的浓茶。"},
			{"s": "", "t": "他的屏幕上只有一个英雄，操作却干净得像教科书。每一次位移都恰好踩在对手技能的前一帧。"},
			{"s": "stranger", "t": ["……年轻人，看了这么久，想问什么就问。", "站着看，不如坐下来打一把。"]},
		],
		"choices": [
			{"label": "坐下来，请教一局", "effects": [["t_form", 1.2], ["t_fatigue", 5], ["flag", "met_old_man"], ["news", "有人说星火基地里藏着一位扫地僧，真假不明。"]],
				"reply": [{"s": "stranger", "t": "手速不是问题。你们缺的是——知道什么时候不动。"}, {"s": "", "t": "一局下来，你的手心全是汗。老人什么也没说，只是把茶杯推了过来。"}]},
			{"label": "在一旁安静地看完", "past": true, "effects": [["t_form", 0.4]],
				"reply": [{"s": "", "t": "老人收拾东西离开的时候，朝你点了点头。第二天，那台机子再也没人坐过。"}]},
		]},

	"wk_sponsor_dinner": {"type": "social", "loc": "酒店包间", "rarity": "rare", "title": "赞助商饭局", "show": "cg", "bg": "cg_city_stage",
		"cast": ["zhou"], "if": [["week", ">=", 4]], "weight": [[["money", "<", 5000], 2.0]], "proposer": "zhou",
		"pitch": {"rin": "赞助商请吃饭 去露脸", "*": "有个赞助商想请你们吃顿饭。去露个脸，说不定能多谈点钱。"},
		"beats": [
			{"s": "", "t": "酒店的包间灯光很亮，圆桌上摆着转盘，每一道菜都比星火一周的伙食费贵。"},
			{"s": "zhou", "t": ["一会儿别乱说话，别乱喝酒，笑就行。", "人家愿意花钱，我们就得让人家觉得值。"]},
			{"s": "$a", "t": {"rin": "这鱼 能打包吗", "*": ["……这个鱼，能打包吗？", "我坐着就好，我不会说话。"]}},
		],
		"choices": [
			{"label": "全程陪着，敬酒、合影、签名（累）", "effects": [["money", 1500, "赞助商追加"], ["t_fatigue", 10], ["t_sat", -3], ["t_fame", 1]],
				"reply": [{"s": "zhou", "t": "……不错。这个季度的赞助，应该能续了。"}]},
			{"label": "露个脸，吃完就走", "effects": [["money", 600, "赞助商追加"], ["t_fatigue", 4]],
				"reply": [{"s": "", "t": "对方没有挽留，只是客气地加了一句：下个月我们再联系。"}]},
			{"label": "不去，在基地训练", "past": true, "effects": [["t_form", 0.3]],
				"reply": [{"s": "zhou", "t": "……钱的事，以后别跟我哭穷。"}]},
		]},

	"wk_caught": {"type": "adventure", "loc": "街头", "rarity": "rare", "title": "被拍到了", "show": "cg", "bg": "",
		"cast": [], "if": [["week", ">=", 4]], "proposer": "",
		"pitch": {"rin": "论坛在传偷拍照", "*": "群里有人发了张偷拍照，说是论坛上已经有人在传了……"},
		"beats": [
			{"s": "", "t": "论坛首页，一张抓拍：$a 和 $b 在街角的夜宵摊，对着手机笑得前仰后合。标题写着《某战队选手赛前夜宵不断？》"},
			{"s": "$a", "t": {"rin": "就是吃个饭", "*": ["……这不就是普通吃个饭吗！", "我那天明明只吃了一碗面。"]}},
			{"s": "$b", "t": {"rin": "评论区在分析我们体重", "*": ["评论区已经开始分析我们的体重了……", "队长，要不要发个声明？"]}},
		],
		"choices": [
			{"label": "借势营销，发条自嘲的微博（有风险）", "effects": [["roll", 0.5, [["t_fame", 3], ["news", "星火战队的夜宵照被官方自嘲转发，网友评论：这才是电竞少年。"]], [["t_fame", -2], ["news", "星火战队夜宵照风波发酵，有人质疑赛前不专业。"]]]],
				"reply": [{"s": "$a", "t": {"rin": "那条微博 不看评论", "*": "……队长你这条微博，我不敢看评论。"}}]},
			{"label": "一笑置之，不回应", "past": true, "effects": [],
				"reply": [{"s": "", "t": "热度只持续了一晚。第二天，论坛上已经有别的话题顶了上来。"}]},
		]},

	# ---- 新手流程回调（前世的记忆）；台词源头 tutorial_db.CALLBACKS
	"wk_cb_gu_tryout": {"type": "role", "loc": "星火网咖", "rarity": "rare", "title": "试训", "show": "cg", "bg": "cg_cafe_night", "cast": ["guwb", "hero_pc"], "unique": true, "if": [["season", ">=", 2], ["flag", "pl_seen"]], "proposer": "guwb", "pitch": "江驰，周末有空吗？我想当面跟你说件事。", "must": true,
		"beats": [
			{"s": "", "t": "顾文博站在星火网咖门口，西装外套搭在手上。他瘦了一点，眼镜换了。"},
			{"s": "guwb", "t": "我毕业了。大厂的工作……不太适合我。"},
			{"s": "guwb", "t": "我知道我当年说过什么。我想来星火试训。坦克，或者别的什么都行。"},
			{"s": "hero_pc", "t": "（前世，他在朋友圈转发冠军新闻，配文是「当年我们校队……」。原来他也没放下。）"},
		],
		"choices": [
			{"label": "「当替补可以。体系我们说了算。」", "effects": [["rel", "guwb", "hero_pc", 5], ["flag", "gu_bench"]], "reply": [{"s": "guwb", "t": "……好。我听指挥。"}]},
			{"label": "「你看录像比打得好。来当数据分析吧。」", "effects": [["rel", "guwb", "hero_pc", 6], ["flag", "gu_analyst"]], "reply": [{"s": "guwb", "t": "数据分析……也行。我会做得比谁都细。"}]},
			{"label": "「不了。祝你顺利。」", "effects": [], "past": true, "reply": [{"s": "guwb", "t": "……嗯。也祝你。"}]},
		]},
	"wk_cb_chen_poster": {"type": "social", "loc": "手机", "rarity": "common", "title": "陈一帆", "show": "phone", "cast": ["chen"], "unique": true, "if": [["season", "<=", 1], ["week", ">=", 3], ["flag", "pl_seen"]], "proposer": "chen", "pitch": "老江！给你看个东西！",
		"beats": [
			{"s": "chen", "t": "老江！电竞社现在把你的照片贴墙上了，就在天穹海报旁边！"},
			{"s": "chen", "t": "学长让撕，我没撕。"},
			{"s": "chen", "t": "上次说好的，周末我真来星火了啊，奶茶带了。", "if": [["flag", "pl_chen"]]},
		],
		"choices": [
			{"label": "「下周比赛，来现场看。」", "effects": [["rel", "chen", "hero_pc", 6], ["flag", "chen_invited"]], "reply": [{"s": "chen", "t": "来！我带社里的人一起来，给你举牌子！"}]},
			{"label": "「好好读书。」", "effects": [], "past": true, "reply": [{"s": "chen", "t": "……你这话说得像我爸。"}]},
		]},
}
