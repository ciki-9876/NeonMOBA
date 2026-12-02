extends RefCounted
## Story content (M2): the original history (原本轨迹), choice events, generic events, past-life notes (前世笔记) and
## endings. Pure data in the vocabulary of game/story/rules.gd. Rules: docs/design/角色机制设计.md 第四节,
## docs/design/角色设计规范.md; the story: docs/design/角色设定初稿_第一赛季.md.
##
## TIMELINE entry: {"id", "owner" (character id or "world"), "s": season, "at": "pre" | "w<N>" (start of week N) | "po"
##   (playoffs start) | "end" / "off" (the season is over: both run when the season reaches "done", "end" first; the
##   off-season catches any left), "if": [conditions], "p": chance, "do": [effects] | "event": choice event or scene id (offered to the player when the human club is involved, otherwise the
##   choice marked "past" is taken), "result": [conditions] judged after the choice (did the original outcome happen),
##   "check": true = only observes (e.g. who wins), "news": text when it happens,
##   "alt": true = (M4-6) not the original history but what the player's intervention leads to (Rex becoming free
##   because you courted him): left out of the replay test's reproduction rate}
## Conditions are states, not "event X happened", so the world keeps working when history diverges.

const TIMELINE := [
	# ---------------- S1
	{"id": "bear_family", "owner": "bear", "s": 1, "at": "w5", "if": [["team_of", "bear", "spark"], ["contract_pay", "bear", "<=", "low"]],
		"p": 1.0, "event": "bear_family_call"},
	{"id": "bear_quit", "owner": "bear", "s": 1, "at": "off", "p": 0.9,
		"if": [["team_of", "bear", "spark"], ["not", ["flag", "bear_stayed"]], ["any", [["flag", "bear_leaving"], ["team_rank", "spark", ">=", 5]]]],
		"do": [["retire", "bear"], ["stage", "bear", "回家的人"]], "news": "{bear} 退役，回家帮忙打理早餐店。"},
	{"id": "fish_offer", "owner": "fish", "s": 1, "at": "off", "if": [["team_of", "fish", "spark"]], "p": 1.0, "event": "fish_sky_offer",
		"result": [["team_of", "fish", "sky"]]},
	{"id": "sky_s1_title", "owner": "world", "s": 1, "at": "end", "check": true, "if": [["champion", "pro", "sky"]]},
	{"id": "zp_s1_up", "owner": "world", "s": 1, "at": "end", "check": true, "if": [["champion", "sec", "zp"]]},
	# S1 result for the player's club: the celebration scenes (offered once; the "end" entries only run when the season is done)
	{"id": "spark_s1_title", "owner": "hero_pc", "s": 1, "at": "end", "if": [["champion", "sec", "spark"]], "p": 1.0, "event": "sc_s1_title"},
	{"id": "spark_s1_up", "owner": "hero_pc", "s": 1, "at": "end", "if": [["promoted", "spark"], ["not", ["champion", "sec", "spark"]]], "p": 1.0, "event": "sc_s1_up"},
	# ---------------- S2
	{"id": "qin_to_sky", "owner": "qin", "s": 2, "at": "pre", "if": [["staff_free", "qin"]], "p": 1.0,
		"do": [["coach", "qin", "sky"]], "news": "天穹宣布前雷霆主教练{qin}出任主教练。"},
	{"id": "rin_to_aur", "owner": "rin", "s": 2, "at": "pre", "if": [["free_agent", "rin"]], "p": 0.95,
		"do": [["move", "rin", "aur"]], "news": "极光签下 16 岁的天才少女{rin}。"},
	{"id": "king_benched", "owner": "king", "s": 2, "at": "w4", "if": [["team_of", "king", "aur"], ["team_of", "rin", "aur"]], "p": 1.0,
		"do": [["satisfaction", "king", -30], ["respect", "king", -20], ["flag", "king_benched"]], "news": "极光开始让新人{rin}首发，老将{king}的位置岌岌可危。"},
	{"id": "rex_fallout", "owner": "rex", "s": 2, "at": "w4", "if": [["team_of", "rex", "rf"]], "p": 0.9,
		"do": [["satisfaction", "rex", -35], ["flag", "rex_unhappy"]], "news": "{rex} 与赤焰续约谈判破裂，双方公开互相指责。"},
	{"id": "owl_unpaid", "owner": "world", "s": 2, "at": "w6", "if": [["league_of", "owl", "pro"]], "p": 0.9,
		"do": [["flag", "owl_broke"]], "news": "夜枭被曝拖欠选手工资已经三个月。"},
	{"id": "king_retire", "owner": "king", "s": 2, "at": "off", "if": [["team_of", "king", "aur"], ["flag", "king_benched"], ["not", ["flag", "king_hope"]]], "p": 0.85,
		"do": [["retire", "king"]], "news": "{king} 宣布退役：「我只是想再打一年。」"},
	{"id": "rex_to_sky", "owner": "rex", "s": 2, "at": "off", "if": [["team_of", "rex", "rf"], ["flag", "rex_unhappy"], ["not", ["flag", "rex_courted"]]], "p": 0.9,
		"do": [["move", "rex", "sky"]], "news": "{rex} 加盟天穹，天穹为他配了专职翻译。"},
	{"id": "owl_fold", "owner": "world", "s": 2, "at": "off", "if": [["flag", "owl_broke"], ["not", ["human_team", "ghost"]], ["not", ["flag", "owl_saved"]]], "p": 1.0,
		"do": [["fold", "owl"]], "news": "夜枭被转卖，全队解散重组。"},
	{"id": "ghost_streamer", "owner": "ghost", "s": 2, "at": "off", "if": [["happened", "owl_fold"], ["free_agent", "ghost"], ["not", ["flag", "owl_invite"]]], "p": 1.0,
		"do": [["retire", "ghost"]], "news": "夜枭的老队长{ghost}转行做了主播。"},
	# M4-6: S2 (docs/design/角色与剧情_S2-S5.md)
	{"id": "king_free", "alt": true, "owner": "king", "s": 2, "at": "off", "if": [["team_of", "king", "aur"], ["flag", "king_hope"]], "p": 1.0,
		"do": [["release", "king"]], "news": "{king} 离开极光：「我还想再打一年。」"},
	{"id": "rex_free", "alt": true, "owner": "rex", "s": 2, "at": "off", "if": [["team_of", "rex", "rf"], ["flag", "rex_courted"]], "p": 1.0,
		"do": [["release", "rex"]], "news": "{rex} 与赤焰分手，成为自由球员。"},
	{"id": "fish_back", "alt": true, "owner": "fish", "s": 2, "at": "off", "if": [["team_of", "fish", "sky"], ["flag", "fish_buyback"]], "p": 1.0,
		"do": [["move", "fish", "spark"], ["money", -4000, "从天穹买回小鱼"], ["stage", "fish", "回家的鱼"], ["remember", "fish", "fish_home", 3]],
		"news": "天穹以 4000 的转会费把{fish}卖回了星火。"},
	{"id": "zp_s2_down", "owner": "world", "s": 2, "at": "end", "check": true, "if": [["league_of", "zp", "pro"], ["team_rank", "zp", ">=", 7]]},
	{"id": "iw_sold", "owner": "prince", "s": 2, "at": "off", "if": [["team_of", "prince", "iw"], ["league_of", "iw", "sec"]], "p": 0.85,
		"do": [["fold", "iw"], ["retire", "prince"]], "news": "钢铁意志的老板兼首发{prince}宣布出售战队：「没意思。」"},
	{"id": "phm_exposed_s2", "alt": true, "owner": "vex", "s": 2, "at": "off", "if": [["flag", "phm_reported"], ["team_of", "vex", "phm"]], "p": 1.0,
		"do": [["retire", "vex"], ["flag", "phm_clean"]], "news": "联盟纪律委员会调查员{yan}公布结果：{vex}操纵比赛，终身禁赛。幻影其余选手不知情。"},
	# ---------------- S3
	{"id": "rock_to_ds", "owner": "rock", "s": 3, "at": "pre", "if": [["free_agent", "rock"]], "p": 0.95,
		"do": [["move", "rock", "ds"]], "news": "深空签下一名在工厂打工的年轻坦克{rock}。"},
	{"id": "mute_to_phm", "owner": "mute", "s": 3, "at": "pre", "if": [["free_agent", "mute"]], "p": 0.95,
		"do": [["move", "mute", "phm"]], "news": "幻影签下神秘的网络辅助{mute}。"},
	{"id": "taro_breakout", "owner": "taro", "s": 3, "at": "pre", "if": [["team_of", "taro", "ds"]], "p": 0.9,
		"do": [["attr", "taro", "all", 1], ["potential", "taro", 1], ["fame", "taro", 15]], "news": "深空的{taro}在休赛期突飞猛进，拿下首发位置。"},
	{"id": "sulian_crash", "owner": "world", "s": 3, "at": "w4", "if": [], "p": 1.0,
		"do": [["flag", "sulian_crash"]], "news": "赞助商「速联科技」资金链断裂，拖欠多支战队的赞助费。"},
	{"id": "phm_exposed", "alt": true, "owner": "vex", "s": 3, "at": "w7", "if": [["flag", "phm_reported"], ["team_of", "vex", "phm"]], "p": 1.0,
		"do": [["retire", "vex"], ["flag", "phm_clean"]], "news": "联盟纪律委员会调查员{yan}公布结果：{vex}操纵比赛，终身禁赛。幻影其余选手不知情。"},
	{"id": "phm_scandal", "owner": "world", "s": 3, "at": "po", "if": [["league_of", "phm", "pro"], ["not", ["flag", "phm_reported"]]], "p": 0.9,
		"do": [["retire", "vex"], ["suspend_team", "phm", 8], ["relegate", "phm"], ["flag", "phm_scandal"]],
		"news": "幻影假赛丑闻曝光：{vex} 终身禁赛，全队停赛调查，战队被逐出职业联赛。钱总下落不明。"},
	{"id": "sky_s3_title", "owner": "world", "s": 3, "at": "end", "check": true, "if": [["champion", "pro", "sky"]]},
	# M4-6: S3
	{"id": "tower_out", "owner": "tower", "s": 3, "at": "pre", "if": [["team_of", "rex", "sky"], ["any", [["team_of", "tower", "sky"], ["free_agent", "tower"]]]], "p": 0.9,
		"do": [["release", "tower"]], "news": "天穹与老坦克{tower}解约，{rex}接过首发位置。"},
	{"id": "chime_to_tdl", "owner": "chime", "s": 3, "at": "pre", "if": [["free_agent", "chime"]], "p": 0.9,
		"do": [["move", "chime", "tdl"]], "news": "狂澜签下夜枭解散后无队可去的 17 岁辅助{chime}。"},
	{"id": "jin_rise", "owner": "jin", "s": 3, "at": "pre", "if": [["retired", "king"], ["not", ["retired", "jin"]], ["not", ["human_team", "jin"]]], "p": 0.9,
		"do": [["move", "jin", "aur"], ["attr", "jin", "all", 1], ["fame", "jin", 15]], "news": "King 退役后，极光把指挥交给了 19 岁的{jin}。"},
	{"id": "match_captain", "owner": "match", "s": 3, "at": "pre", "if": [["team_of", "match", "rf"], ["not", ["team_of", "rex", "rf"]]], "p": 0.9,
		"do": [["attr", "match", "decision", 1], ["fame", "match", 10]], "news": "{rex} 走后，{match}成为赤焰的新队长。"},
	{"id": "noon_wrist", "owner": "noon", "s": 3, "at": "w5", "if": [["not", ["retired", "noon"]], ["not", ["flag", "noon_rested"]]], "p": 0.8,
		"do": [["attr", "noon", "reaction", -2], ["attr", "noon", "mechanics", -2], ["flag", "noon_hurt"]], "news": "{noon} 手腕伤势加重，带伤坚持比赛。"},
	{"id": "noon_retire", "owner": "noon", "s": 3, "at": "off", "if": [["flag", "noon_hurt"], ["not", ["human_team", "noon"]]], "p": 0.85,
		"do": [["retire", "noon"]], "news": "22 岁的{noon}宣布退役：手腕伤病没能好转。"},
	{"id": "nova_homesick", "owner": "nova", "s": 3, "at": "w6", "if": [["team_of", "nova", "tdl"]], "p": 0.8,
		"do": [["satisfaction", "nova", -20], ["flag", "nova_leaving"]], "news": "狂澜的{nova}在社交媒体上说自己想家了。"},
	{"id": "nova_home", "owner": "nova", "s": 3, "at": "off", "if": [["team_of", "nova", "tdl"], ["flag", "nova_leaving"]], "p": 1.0,
		"do": [["release", "nova"]], "news": "{nova} 与狂澜解约，回了美国。"},
	{"id": "yuki_quit", "owner": "yuki", "s": 3, "at": "off", "if": [["flag", "phm_scandal"], ["any", [["team_of", "yuki", "phm"], ["free_agent", "yuki"]]]], "p": 0.8,
		"do": [["retire", "yuki"]], "news": "幻影的{yuki}宣布退役，回到日本。"},
	{"id": "mute_join", "alt": true, "owner": "mute", "s": 3, "at": "off", "if": [["flag", "mute_invite"], ["not", ["human_team", "mute"]], ["not", ["retired", "mute"]]], "p": 1.0,
		"do": [["move", "mute", "spark"], ["stage", "mute", "开口的人"]], "news": "{mute} 禁赛结束后加盟星火。"},
	{"id": "ds_s3_final", "owner": "world", "s": 3, "at": "end", "check": true, "if": [["made_playoffs", "ds"]]},
	# ---------------- S4 / S5
	{"id": "rock_rise", "owner": "rock", "s": 4, "at": "pre", "if": [["team_of", "rock", "ds"]], "p": 0.85,
		"do": [["attr", "rock", "all", 1], ["fame", "rock", 20]], "news": "深空的{rock}被评为最被看好的坦克。"},
	{"id": "sky_s4_title", "owner": "world", "s": 4, "at": "end", "check": true, "if": [["champion", "pro", "sky"]]},
	# M4-6: S4 / S5
	{"id": "zero_burnout", "owner": "zero", "s": 4, "at": "w5", "if": [["team_of", "zero", "sky"]], "p": 0.85,
		"do": [["form", "zero", -1.5], ["satisfaction", "zero", -15], ["flag", "zero_tired"]], "news": "天穹的{zero}连续两周状态低迷，替补{kite}首发出场。"},
	{"id": "lux_leave", "owner": "lux", "s": 4, "at": "off", "if": [["flag", "zero_tired"], ["team_of", "lux", "sky"], ["not", ["stage", "lux", "说了实话的人"]]], "p": 0.7,
		"do": [["release", "lux"]], "news": "{lux} 离开天穹：「我陪他走到这里了。」"},
	{"id": "polar_retire", "owner": "polar", "s": 4, "at": "off", "if": [["team_of", "polar", "aur"]], "p": 0.8,
		"do": [["retire", "polar"]], "news": "{polar} 宣布退役，回斯德哥尔摩读书。"},
	{"id": "sky_s5_worlds", "owner": "world", "s": 5, "at": "end", "check": true, "if": [["worlds_champ", "sky"]]},
	{"id": "sky_s5_title", "owner": "world", "s": 5, "at": "end", "check": true, "if": [["champion", "pro", "sky"]]},
]

## choice events. "past": the choice the original history took (used when the AI decides, and by the replay test)
const EVENTS := {
	# bear_family_call and fish_sky_offer are scenes (game/story/scenes_db.gd): a timeline "event" may name a scene
	"fish_decides": {"kind": "minor", "show": "phone_chat", "who": "fish", "auto": true,
		"text": "{fish} 想了一整晚。",
		"branches": [
			{"if": [["satisfaction", "fish", ">=", 60], ["rel", "fish", "hero_pc", ">=", 40]], "effects": [["news", "{fish}：我不走了。这里才是我的队。"],
				["persona", "fish", "loyalty", 1], ["stage", "fish", "留下来的兄弟"], ["remember", "fish", "chose_to_stay", 3]]},
			{"if": [], "effects": [["move", "fish", "sky"], ["money", 3000, "转会费（天穹）"], ["stage", "fish", "天穹的替补"], ["news", "{fish} 还是选择了天穹。"]]},
		]},
	# M4-6: Rin answers 天穹's offer herself (sc_rin_offer, "你自己决定")
	"rin_decides": {"kind": "minor", "show": "phone_chat", "who": "rin", "auto": true,
		"text": "{rin} 想了一整晚。",
		"branches": [
			{"if": [["rel", "rin", "hero_pc", ">=", 45]], "effects": [["news", "{rin}：跳板？那我就从这块板子跳到世界赛。"], ["persona", "rin", "loyalty", 1]]},
			{"if": [], "effects": [["move", "rin", "sky"], ["money", 6000, "转会费（天穹）"], ["stage", "rin", "别人的天才"], ["news", "{rin} 以创纪录的转会费加盟天穹。"]]},
		]},
	# ---------------- club business (M3): money trouble and contracts. $p = the person concerned
	"fin_crisis": {"kind": "major", "show": "phone_chat", "who": "$p",
		"text": "财务提醒：俱乐部账户已经透支。连续 4 周发不出工资，星火就会破产。",
		"choices": [
			{"label": "求周叔把网吧抵押出去（+8000）", "if": [["not", ["flag", "zhou_mortgage"]]],
				"effects": [["money", 8000, "周叔抵押网吧"], ["flag", "zhou_mortgage"], ["rel", "zhou", "hero_pc", -5],
					["news", "周叔把星火网咖抵押给了银行。他什么也没说，只是那天多抽了半包烟。"]]},
			{"label": "向钱总借钱（+12000，分 10 周还 15000）", "past": true,
				"effects": [["loan", "钱总", 12000, 15000, 10], ["flag", "qian_loan"], ["news", "钱总很爽快地打了款：「年轻人，我看好你们。」"]]},
			{"label": "卖掉身价最高的队员", "effects": [["sell_best", "spark"]]},
			{"label": "再撑一撑", "effects": []},
		]},
	"renew_talk": {"kind": "minor", "show": "phone_chat", "who": "$p",
		"text": "{$p} 的合同到期了。{他@$p}想知道俱乐部的打算。",
		"choices": [
			{"label": "按{他@$p}的要求续约两年", "past": true, "effects": [["renew", "$p", 2]]},
			{"label": "只续一年", "effects": [["renew", "$p", 1], ["satisfaction", "$p", -5]]},
			{"label": "不续约，让{他@$p}合同到期后离开", "effects": [["leave", "$p"], ["news", "{$p} 将在合同到期后离队。"]]},
		]},
	# ---------------- generic (state-driven) events offered to the player; $p / $q = the people involved
	"gen_transfer_request": {"kind": "major", "show": "phone_chat", "who": "$p",
		"text": {"rin": "{$p}：想换个环境。有队要的话 放我走", "*": "{$p}：我想换个环境。如果有队要我，希望你放我走。"},
		"choices": [
			{"label": "同意，把{他@$p}挂牌（解约成为自由身）", "past": true, "effects": [["release", "$p"], ["news", "{$p} 与战队解约。"]]},
			{"label": "找{他@$p}谈心，承诺更多机会", "effects": [["satisfaction", "$p", 20], ["respect", "$p", 10]]},
			{"label": "不理会", "effects": [["satisfaction", "$p", -10], ["form", "$p", -1]]},
		]},
	"gen_bench_unhappy": {"kind": "minor", "show": "phone_chat", "who": "$p",
		"text": {"rin": "{$p}：好几周没上场了。理由", "*": "{$p}：已经好几周没上场了……我是不是哪里做得不好？"},
		"choices": [
			{"label": "安抚{他@$p}：下场给你机会", "effects": [["satisfaction", "$p", 8], ["respect", "$p", 5]]},
			{"label": "让{他@$p}继续等", "past": true, "effects": [["satisfaction", "$p", -5]]},
		]},
	"gen_homesick": {"kind": "minor", "show": "phone_chat", "who": "$p",
		"text": "{$p} 最近总是一个人发呆，翻看家乡的照片。",
		"choices": [
			{"label": "带{他@$p}去吃家乡菜", "effects": [["satisfaction", "$p", 10], ["lang", "$p", "zh", 1]]},
			{"label": "放两天假", "past": true, "effects": [["fatigue", "$p", -20], ["satisfaction", "$p", 5]]},
		]},
	"gen_quarrel": {"kind": "major", "show": "phone_chat", "who": "$p",
		"text": "训练室里，{$p} 和 {$q} 吵起来了，差点动手。",
		"choices": [
			{"label": "各打五十大板", "past": true, "effects": [["rel", "$p", "$q", 10], ["respect", "$p", -5], ["respect", "$q", -5]]},
			{"label": "站在 {$p} 这边", "effects": [["rel", "$p", "$q", -5], ["satisfaction", "$p", 8], ["satisfaction", "$q", -12]]},
			{"label": "让他们自己解决", "effects": [["rel", "$p", "$q", 2]]},
		]},
	"gen_tired": {"kind": "minor", "show": "phone_chat", "who": "$p",
		"text": "{$p} 的黑眼圈越来越重，训练时一直在打哈欠。",
		"choices": [
			{"label": "强制休息", "effects": [["fatigue", "$p", -25]]},
			{"label": "坚持一下", "past": true, "effects": [["fatigue", "$p", 5], ["form", "$p", 0.5]]},
		]},
}

## generic events: checked every week for every player (pair = for every two teammates). The human club gets the
## choice event; AI clubs take "ai" effects. cool = weeks before the same person can get it again.
const GENERIC := [
	{"id": "gen_transfer_request", "who": "player", "if": [["satisfaction", "$p", "<", 30], ["persona", "$p", "ambition", ">=", 6]], "p": 0.5, "cool": 6,
		"ai": [["release", "$p"], ["news", "{$p} 因不满出场时间与{$t}解约。"]]},
	{"id": "gen_bench_unhappy", "who": "player", "if": [["bench_streak", "$p", ">=", 3], ["persona", "$p", "ambition", ">=", 7]], "p": 0.6, "cool": 4,
		"ai": [["satisfaction", "$p", -5]]},
	{"id": "gen_homesick", "who": "player", "if": [["comm_low", "$p", 2], ["satisfaction", "$p", "<", 65]], "p": 0.25, "cool": 8,
		"ai": [["satisfaction", "$p", 5]]},
	{"id": "gen_quarrel", "who": "pair", "if": [["rel", "$p", "$q", "<", -30]], "p": 0.3, "cool": 6, "ai": [["rel", "$p", "$q", 5]]},
	{"id": "gen_tired", "who": "player", "if": [["fatigue", "$p", ">=", 80]], "p": 0.7, "cool": 3, "ai": [["fatigue", "$p", -15]]},
]

## past-life notes. bind = timeline entry; when = "start" | "season:N" | "week:N" (S1 week N) | "meet:<id>" (the human
## club plays the person's club, or the person joins it) | "recall" (only by an effect)
const NOTES := [
	{"id": "n_sky_s1", "bind": "sky_s1_title", "when": "start", "clear": true, "text": "S1 职业联赛冠军是天穹，Zero 拿了决赛 MVP。"},
	{"id": "n_zp_up", "bind": "zp_s1_up", "when": "start", "clear": true, "text": "S1 次级联赛冠军是零点，他们那年升级了。"},
	{"id": "n_bear", "bind": "bear_quit", "when": "start", "clear": true, "text": "大熊 S1 之后就退役了，因为家里缺钱。"},
	{"id": "n_fish", "bind": "fish_offer", "when": "start", "clear": true, "text": "天穹签小鱼只是为了不让别人签，他在那边三年没上过场。"},
	{"id": "n_rin", "bind": "rin_to_aur", "when": "start", "clear": true, "text": "极光 S2 签了一个 16 岁的女孩 Rin，当年就拿了新人王。"},
	{"id": "n_qin", "bind": "qin_to_sky", "when": "week:3", "clear": true, "text": "秦岚这时候明明是自由身……S2 她去了天穹，天穹的王朝就是她带出来的。"},
	{"id": "n_owl", "bind": "owl_fold", "when": "start", "clear": true, "text": "夜枭 S2 撑不下去了，欠了选手好几个月工资，赛季结束就散了。"},
	{"id": "n_phm", "bind": "phm_scandal", "when": "start", "clear": true, "text": "幻影 S3 出事，假赛，钱总跑路了。离他们远点。"},
	{"id": "n_rex", "bind": "rex_to_sky", "when": "season:2", "clear": true, "text": "Rex S2 中期和赤焰闹翻，休赛期去了天穹。"},
	{"id": "n_king", "bind": "king_retire", "when": "meet:king", "clear": false, "text": "King S2 被极光换下来后，好像赛季末就退役了。"},
	{"id": "n_rock", "bind": "rock_to_ds", "when": "meet:rock", "clear": false, "text": "深空 S3 签的那个坦克阿岩……好像以前就在我们网吧玩过？"},
	{"id": "n_mute", "bind": "mute_to_phm", "when": "meet:mute", "clear": false, "text": "幻影那个被禁赛的辅助 Mute，听说是被 Vex 拉下水的，她其实很干净。"},
	{"id": "n_taro", "bind": "taro_breakout", "when": "meet:taro", "clear": false, "text": "深空 S3 那个辅助 Taro，之前一直坐板凳。"},
	{"id": "n_sky_dyn", "bind": "sky_s3_title", "when": "season:2", "clear": true, "text": "天穹从 S3 开始三连冠。"},
	{"id": "n_sulian", "bind": "sulian_crash", "when": "season:2", "clear": false, "text": "速联科技……好像 S3 出过事，拖欠了很多队的钱。"},
	# M4-6
	{"id": "n_noon", "bind": "noon_retire", "when": "meet:noon", "clear": true, "text": "零点的 Noon，S3 伤了手腕，硬撑着打完，第二年就退役了。才 22 岁。"},
	{"id": "n_prince", "bind": "iw_sold", "when": "start", "clear": true, "text": "钢铁意志的富二代老板，S2 打完就把队卖了，说「没意思」。"},
	{"id": "n_tower", "bind": "tower_out", "when": "season:2", "clear": true, "text": "Rex 去了天穹以后，老坦克 Tower 就被解约了。"},
	{"id": "n_jin", "bind": "jin_rise", "when": "meet:jin", "clear": false, "text": "King 退役后，极光把指挥交给了那个韩国小孩 Jin。"},
	{"id": "n_chime", "bind": "chime_to_tdl", "when": "season:2", "clear": false, "text": "夜枭散了以后，最小的那个辅助风铃去了狂澜，后来打得很好。"},
	{"id": "n_nova", "bind": "nova_home", "when": "meet:nova", "clear": false, "text": "狂澜的 Nova S3 打完就回美国了，说是想家。"},
	{"id": "n_yuki", "bind": "yuki_quit", "when": "meet:yuki", "clear": false, "text": "幻影出事以后，Yuki 也退了。她好像是唯一一个没拿钱的。"},
	{"id": "n_zero_tired", "bind": "zero_burnout", "when": "season:4", "clear": false, "text": "S4 有那么几周，Zero 状态差得吓人……天穹最后还是赢了。"},
	{"id": "n_lux", "bind": "lux_leave", "when": "meet:lux", "clear": false, "text": "Lux 是 S4 结束离开天穹的。她说，她陪 Zero 走到这里了。"},
	{"id": "n_polar", "bind": "polar_retire", "when": "meet:polar", "clear": true, "text": "Polar 打完 S4 就退役了，回瑞典读书。"},
	{"id": "n_s5_worlds", "bind": "sky_s5_worlds", "when": "start", "clear": true, "text": "S5 世界赛冠军是天穹，Zero 决赛 MVP。那天晚上之后的事，我一点也不记得了。"},
]

## endings of the core characters: the first that matches, judged at the end of a career
const ENDINGS := {
	"bear": [{"text": "星火的定海神针", "if": [["team_of", "bear", "spark"], ["season", ">=", 3]]},
		{"text": "退役回家，经营早餐店", "if": [["retired", "bear"]]}, {"text": "另谋出路", "if": []}],
	"fish": [{"text": "顶级辅助", "if": [["attr_avg", "fish", ">=", 14]]},
		{"text": "重蹈覆辙，在天穹坐了几年板凳", "if": [["team_of", "fish", "sky"]]}, {"text": "平凡的职业生涯", "if": []}],
	"zero": [{"text": "成了你的朋友，也还是你最想赢的人", "if": [["stage", "zero", "朋友"]]}, {"text": "依旧站在顶点", "if": [["fame", "zero", ">=", 85]]}, {"text": "王座易主", "if": []}],
	"rin": [{"text": "星火的双核之一", "if": [["team_of", "rin", "spark"]]}, {"text": "联赛顶级输出", "if": [["attr_avg", "rin", ">=", 14]]},
		{"text": "天才陨落", "if": []}],
	"rex": [{"text": "天穹王朝的一块拼图", "if": [["team_of", "rex", "sky"]]}, {"text": "为星火而战", "if": [["team_of", "rex", "spark"]]},
		{"text": "辗转各队的雇佣兵", "if": []}],
	"king": [{"text": "在星火打完了最后几年", "if": [["team_of", "king", "spark"]]}, {"text": "老将的最后一舞", "if": [["not", ["retired", "king"]]]}, {"text": "退役做了解说", "if": []}],
	"mute": [{"text": "走出房间的天才", "if": [["team_of", "mute", "spark"]]}, {"text": "被假赛案毁掉", "if": [["flag", "phm_scandal"], ["suspended", "mute"]]},
		{"text": "无人知晓的天才", "if": []}],
	# M4-6
	"rock": [{"text": "星火的城墙", "if": [["team_of", "rock", "spark"]]}, {"text": "联盟最好的坦克", "if": [["attr_avg", "rock", ">=", 14]]}, {"text": "平凡的职业生涯", "if": []}],
	"taro": [{"text": "星火的辅助", "if": [["team_of", "taro", "spark"]]}, {"text": "深空的决赛辅助", "if": [["team_of", "taro", "ds"]]}, {"text": "另谋出路", "if": []}],
	"ghost": [{"text": "为星火守住最后一道门", "if": [["team_of", "ghost", "spark"]]}, {"text": "转行做了主播", "if": [["retired", "ghost"]]}, {"text": "夜枭的老队长", "if": []}],
	"lux": [{"text": "星火的辅助", "if": [["team_of", "lux", "spark"]]}, {"text": "一直站在 Zero 身边", "if": [["team_of", "lux", "sky"]]}, {"text": "离开天穹，去做自己的事", "if": []}],
	"tower": [{"text": "为星火筑墙", "if": [["team_of", "tower", "spark"]]}, {"text": "天穹的老城墙", "if": [["team_of", "tower", "sky"]]}, {"text": "漂泊的老坦克", "if": []}],
	"polar": [{"text": "星火的辅助", "if": [["team_of", "polar", "spark"]]}, {"text": "回瑞典读书", "if": [["retired", "polar"]]}, {"text": "极光的冰山", "if": []}],
	"jin": [{"text": "极光的新指挥", "if": [["team_of", "jin", "aur"], ["attr_avg", "jin", ">=", 14]]}, {"text": "King 的接班人", "if": [["team_of", "jin", "aur"]]}, {"text": "离开了极光", "if": []}],
	"vex": [{"text": "终身禁赛", "if": [["retired", "vex"]]}, {"text": "侥幸逃脱", "if": []}],
	"yuki": [{"text": "说出真相的人", "if": [["stage", "yuki", "说出来的人"]]}, {"text": "带着清白回到日本", "if": [["retired", "yuki"]]}, {"text": "幻影的辅助", "if": []}],
	"match": [{"text": "为星火燃烧", "if": [["team_of", "match", "spark"]]}, {"text": "赤焰的队长", "if": [["team_of", "match", "rf"]]}, {"text": "四处点火", "if": []}],
	"moss": [{"text": "星火的大脑", "if": [["team_of", "moss", "spark"]]}, {"text": "赤焰真正的大脑", "if": [["team_of", "moss", "rf"]]}, {"text": "回到越南", "if": []}],
	"ox": [{"text": "星火的坦克", "if": [["team_of", "ox", "spark"]]}, {"text": "雷霆的铁牛", "if": [["team_of", "ox", "thd"]]}, {"text": "另谋出路", "if": []}],
	"nova": [{"text": "在星火找到了家", "if": [["team_of", "nova", "spark"]]}, {"text": "回家了", "if": [["free_agent", "nova"]]}, {"text": "留在了异乡", "if": []}],
	"volt": [{"text": "星火的德国机器", "if": [["team_of", "volt", "spark"]]}, {"text": "深空的基石", "if": [["team_of", "volt", "ds"]]}, {"text": "另谋出路", "if": []}],
	"chime": [{"text": "星火的辅助", "if": [["team_of", "chime", "spark"]]}, {"text": "长成了首发", "if": [["attr_avg", "chime", ">=", 12]]}, {"text": "还在等机会", "if": []}],
	"kite": [{"text": "星火的输出", "if": [["team_of", "kite", "spark"]]}, {"text": "走出了 Zero 的影子", "if": [["fame", "kite", ">=", 55]]}, {"text": "替补席上的影子", "if": []}],
	"noon": [{"text": "星火的王牌", "if": [["team_of", "noon", "spark"]]}, {"text": "22 岁退役", "if": [["retired", "noon"]]}, {"text": "零点的王牌", "if": []}],
	"prince": [{"text": "卖掉战队，去做生意", "if": [["retired", "prince"]]}, {"text": "钢铁意志的老板兼首发", "if": []}],
	"qin": [{"text": "星火的教练", "if": [["coach_of", "spark", "qin"]]}, {"text": "天穹王朝的缔造者", "if": [["coach_of", "sky", "qin"]]}, {"text": "还在找一支愿意听她的队", "if": []}],
	"oldman": [{"text": "在星火找回了比赛", "if": [["coach_of", "spark", "oldman"]]}, {"text": "网吧角落里的老人", "if": []}],
}
