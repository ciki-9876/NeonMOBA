extends RefCounted
## The fixed world (固定世界): clubs, core characters and the named regular players of season 1.
## Pure data. Format and rules: docs/design/角色设计规范.md; the story behind it: docs/design/角色设定初稿_第一赛季.md.
## Player attrs order: reaction, mechanics, awareness, decision, teamwork, composure (1..20).
## persona order: ambition, loyalty, greed, pride, social (0..10).
## Regular players without explicit numbers get them from game/league/world.gd build_fixed() with the fixed CAST_SEED,
## so they are the same in every run; only the realised potential and the walk-on youth (路人) change per run.

const CAST_SEED := 20261126
const PROTAGONIST := "hero_pc"
const HUMAN_TEAM := "spark"
## the 4th player of 星火: one of these (前世记忆里的名字) or a walk-on, chosen at the start of a career
const CANDIDATES := ["rin", "rock", "mute"]

## league "pro" = 职业联赛 (international), "sec" = 次级联赛. mean = ability mean of generated regular players.
## D18 / D39 (2026-12-18): 天穹的三名首发 Zero / Lux / Tower 能力 +4 / +5 / +4（不超过角色规范的单项 17、平均 16），
## 让不干预时 S1 天穹夺冠约 60%（原 52%），
## 前世笔记「S1 冠军是天穹」大多能应验。
const TEAMS := {
	"sky": {"name": "天穹", "short": "SKY", "league": "pro", "tier": 1, "mean": 13.0, "col": Color(0.5, 0.95, 0.95)},
	"aur": {"name": "极光", "short": "AUR", "league": "pro", "tier": 1, "mean": 13.0, "col": Color(0.6, 1.0, 0.6)},
	"rf": {"name": "赤焰", "short": "RF", "league": "pro", "tier": 2, "mean": 11.0, "col": Color(1.0, 0.45, 0.3)},
	"ds": {"name": "深空", "short": "DS", "league": "pro", "tier": 2, "mean": 11.0, "col": Color(0.55, 0.5, 1.0)},
	"thd": {"name": "雷霆", "short": "THD", "league": "pro", "tier": 2, "mean": 11.0, "col": Color(1.0, 0.85, 0.3)},
	"phm": {"name": "幻影", "short": "PHM", "league": "pro", "tier": 2, "mean": 11.0, "col": Color(0.85, 0.5, 1.0)},
	"owl": {"name": "夜枭", "short": "OWL", "league": "pro", "tier": 3, "mean": 9.6, "col": Color(0.75, 0.55, 0.35)},
	"tdl": {"name": "狂澜", "short": "TDL", "league": "pro", "tier": 3, "mean": 9.6, "col": Color(0.3, 0.6, 0.9)},
	"spark": {"name": "星火", "short": "SPK", "league": "sec", "tier": 3, "mean": 10.0, "col": Color(1.0, 0.6, 0.25)},
	"zp": {"name": "零点", "short": "ZP", "league": "sec", "tier": 3, "mean": 11.8, "col": Color(0.9, 0.9, 0.95)},
	"iw": {"name": "钢铁意志", "short": "IW", "league": "sec", "tier": 3, "mean": 10.3, "col": Color(0.7, 0.75, 0.8)},
	"sr": {"name": "星环", "short": "SR", "league": "sec", "tier": 3, "mean": 9.4, "col": Color(0.4, 0.7, 1.0)},
	"hbr": {"name": "港湾", "short": "HBR", "league": "sec", "tier": 3, "mean": 9.0, "col": Color(0.35, 0.85, 0.75)},
	"ns": {"name": "北极星", "short": "NS", "league": "sec", "tier": 3, "mean": 8.8, "col": Color(0.8, 0.85, 1.0)},
	"rfx": {"name": "赤狐", "short": "RFX", "league": "sec", "tier": 3, "mean": 8.8, "col": Color(1.0, 0.55, 0.45)},
	"blg": {"name": "白鲸", "short": "BLG", "league": "sec", "tier": 3, "mean": 8.5, "col": Color(0.85, 0.95, 1.0)},
}

## core players (核心角色) with full data
const CORE := {
	"hero_pc": {"name": "江驰", "handle": "Ash", "role": "carry", "team": "spark", "slot": "starter", "gender": "m", "nation": "CN",
		"langs": {"zh": 3, "en": 1}, "age": 19, "attrs": [13, 14, 10, 8, 9, 8], "potential": [16, 18], "curve": "standard",
		"focus": ["awareness", "decision"], "prof": {"drift": 85, "blade": 60, "ember": 45, "falcon": 30}, "sig": {"drift": ""},
		"persona": [9, 7, 3, 8, 6], "fame": 3, "contract": [1, "low"], "tagline": "重来一次的人"},
	"bear": {"name": "熊磊", "handle": "大熊", "role": "tank", "team": "spark", "slot": "starter", "gender": "m", "nation": "CN",
		"langs": {"zh": 3}, "age": 21, "attrs": [8, 9, 10, 9, 13, 11], "potential": [13, 15], "curve": "late",
		"focus": ["awareness", "teamwork"], "prof": {"anchor": 82, "aegis": 55, "frost": 40, "rail": 25}, "sig": {"anchor": "anchor_wide_hook"},
		"persona": [3, 9, 6, 4, 8], "fame": 2, "contract": [1, "low"], "tagline": "网吧里最能扛的胖子"},
	"fish": {"name": "余晓", "handle": "小鱼", "role": "support", "team": "spark", "slot": "starter", "gender": "m", "nation": "CN",
		"langs": {"zh": 3, "en": 2}, "age": 18, "attrs": [11, 12, 11, 10, 12, 6], "potential": [15, 17], "curve": "standard",
		"focus": ["awareness", "composure"], "prof": {"seer": 78, "tide": 60, "lumen": 45, "echo": 30}, "sig": {"seer": ""},
		"persona": [5, 7, 4, 6, 6], "fame": 3, "contract": [1, "low"], "tagline": "天赋最好、最怕输的那个"},
	"rin": {"name": "苏凛", "handle": "Rin", "role": "carry", "team": "", "slot": "free", "gender": "f", "nation": "CN",
		"langs": {"zh": 3, "en": 2}, "age": 16, "attrs": [14, 12, 8, 7, 6, 9], "potential": [17, 20], "curve": "early",
		"focus": ["mechanics", "reaction"], "prof": {"falcon": 70, "drift": 55, "ember": 40, "blade": 20}, "sig": {"falcon": ""},
		"persona": [10, 3, 4, 9, 3], "fame": 0, "contract": [0, "low"], "tagline": "冷着脸打出最狠操作的少女"},
	"rock": {"name": "石岩", "handle": "阿岩", "role": "tank", "team": "", "slot": "free", "gender": "m", "nation": "CN",
		"langs": {"zh": 3}, "age": 17, "attrs": [8, 8, 9, 10, 10, 13], "potential": [16, 19], "curve": "late",
		"focus": ["awareness", "decision"], "prof": {"rail": 72, "frost": 50, "aegis": 40, "anchor": 35}, "sig": {"rail": ""},
		"persona": [5, 8, 7, 3, 7], "fame": 0, "contract": [0, "low"], "tagline": "夜班后来网吧练到天亮的人"},
	"mute": {"name": "沈默", "handle": "Mute", "role": "support", "team": "", "slot": "free", "gender": "f", "nation": "CN",
		"langs": {"zh": 3, "en": 2}, "age": 17, "attrs": [12, 11, 14, 12, 4, 8], "potential": [17, 19], "curve": "standard",
		"focus": ["teamwork", "awareness"], "prof": {"echo": 74, "seer": 50, "lumen": 40, "tide": 30}, "sig": {"echo": ""},
		"persona": [6, 6, 2, 5, 1], "fame": 0, "contract": [0, "low"], "tagline": "看得最透、话说得最少的人"},
	"zero": {"name": "凌霄", "handle": "Zero", "role": "carry", "team": "sky", "slot": "starter", "gender": "m", "nation": "CN",
		"langs": {"zh": 3, "en": 2}, "age": 20, "attrs": [17, 17, 16, 16, 14, 16], "potential": [17, 19], "curve": "standard",
		"focus": ["teamwork", "awareness"], "prof": {"ember": 90, "falcon": 85, "drift": 70, "blade": 50}, "sig": {"ember": "ember_twin_blast", "falcon": ""},
		"persona": [10, 5, 5, 10, 4], "fame": 80, "contract": [3, "top"], "tagline": "前世站在顶点的那个人"},
	"king": {"name": "金正勋", "handle": "King", "role": "carry", "team": "aur", "slot": "starter", "gender": "m", "nation": "KR",
		"langs": {"ko": 3, "zh": 2, "en": 1}, "age": 28, "attrs": [11, 13, 16, 16, 14, 15], "potential": [14, 15], "curve": "early",
		"focus": ["awareness", "decision"], "prof": {"blade": 88, "drift": 80, "ember": 55, "falcon": 40}, "sig": {"blade": "", "drift": ""},
		"persona": [6, 8, 4, 7, 9], "fame": 70, "contract": [1, "high"], "tagline": "用脑子打比赛的老将"},
	"rex": {"name": "Rafael Souza", "handle": "Rex", "role": "tank", "team": "rf", "slot": "starter", "gender": "m", "nation": "BR",
		"langs": {"pt": 3, "en": 1}, "age": 22, "attrs": [13, 13, 12, 11, 10, 12], "potential": [14, 16], "curve": "standard",
		"focus": ["mechanics", "reaction"], "prof": {"frost": 88, "aegis": 75, "anchor": 50, "rail": 40}, "sig": {"frost": "frost_cold_aura", "aegis": ""},
		"persona": [6, 2, 10, 7, 4], "fame": 55, "contract": [1, "high"], "tagline": "谁给钱多就为谁拼命"},
	"taro": {"name": "陶然", "handle": "Taro", "role": "support", "team": "ds", "slot": "bench", "gender": "f", "nation": "SG",
		"langs": {"zh": 3, "en": 3}, "age": 19, "attrs": [10, 10, 13, 12, 14, 10], "potential": [15, 17], "curve": "late",
		"focus": ["awareness", "teamwork"], "prof": {"lumen": 80, "tide": 55, "seer": 50, "echo": 35}, "sig": {"lumen": ""},
		"persona": [4, 7, 3, 2, 9], "fame": 8, "contract": [2, "low"], "tagline": "坐在板凳上的未来决赛辅助"},
	"ghost": {"name": "郭奇", "handle": "Ghost", "role": "carry", "team": "owl", "slot": "starter", "gender": "m", "nation": "CN",
		"langs": {"zh": 3}, "age": 24, "attrs": [10, 11, 10, 10, 12, 9], "potential": [11, 12], "curve": "standard",
		"focus": ["teamwork", "decision"], "prof": {"blade": 82, "drift": 60, "ember": 45, "falcon": 35}, "sig": {"blade": ""},
		"persona": [4, 10, 2, 5, 9], "fame": 25, "contract": [2, "mid"], "tagline": "穷队里最讲义气的大哥"},
	# --- M4-6: promoted from the regular cast (numbers = what the cast seed generated for them before, so the balance
	#     does not move) and new core characters of the 次级联赛. Story: docs/design/角色与剧情_S2-S5.md
	"lux": {"name": "陆晓", "handle": "Lux", "role": "support", "team": "sky", "slot": "starter", "gender": "f", "nation": "CN",
		"langs": {"zh": 3}, "age": 22, "attrs": [15, 12, 17, 11, 15, 13], "potential": [13, 15], "curve": "early",
		"focus": ["awareness", "decision"], "prof": {"lumen": 83, "tide": 61, "harborlight": 44, "echo": 53, "seer": 67, "frost": 32, "falcon": 20}, "sig": {"lumen": ""},
		"persona": [5, 8, 3, 6, 6], "fame": 45, "contract": [2, "high"], "tagline": "Zero 身边唯一敢说实话的人"},
	"tower": {"name": "韩大成", "handle": "Tower", "role": "tank", "team": "sky", "slot": "starter", "gender": "m", "nation": "KR",
		"langs": {"ko": 3, "zh": 2}, "age": 25, "attrs": [12, 13, 13, 17, 17, 14], "potential": [13.7, 14.7], "curve": "flash",
		"focus": ["awareness", "reaction"], "prof": {"aegis": 72, "breakwater": 44, "rail": 53, "anchor": 38, "frost": 20, "falcon": 37, "drift": 21}, "sig": {"aegis": ""},
		"persona": [6, 7, 4, 7, 8], "fame": 67, "contract": [3, "high"], "tagline": "天穹的老城墙，中文不好，坦克很好"},
	"polar": {"name": "Astrid Lindqvist", "handle": "Polar", "role": "support", "team": "aur", "slot": "starter", "gender": "f", "nation": "SE",
		"langs": {"sv": 3, "en": 3, "zh": 1}, "age": 21, "attrs": [14, 14, 14, 11, 16, 14], "potential": [13.8, 15.8], "curve": "late",
		"focus": ["composure", "awareness"], "prof": {"echo": 83, "tide": 65, "harborlight": 74, "seer": 54, "lumen": 48, "falcon": 39, "cinderline": 13}, "sig": {"echo": ""},
		"persona": [4, 8, 2, 7, 5], "fame": 63, "contract": [1, "high"], "traits": ["clutch"], "tagline": "冰一样冷静的辅助，小鱼的偶像"},
	"jin": {"name": "朴振宇", "handle": "Jin", "role": "support", "team": "aur", "slot": "bench", "gender": "m", "nation": "KR",
		"langs": {"ko": 3, "zh": 1}, "age": 18, "attrs": [13, 12, 15, 16, 12, 12], "potential": [13.3, 16.3], "curve": "flash",
		"focus": ["mechanics", "teamwork"], "prof": {"tide": 88, "echo": 81, "lumen": 57, "seer": 56, "harborlight": 54, "blade": 14, "cinderline": 37}, "sig": {"tide": "", "echo": ""},
		"persona": [6, 9, 3, 6, 6], "fame": 47, "contract": [3, "high"], "tagline": "King 带出来的孩子"},
	"vex": {"name": "魏骁", "handle": "Vex", "role": "carry", "team": "phm", "slot": "starter", "gender": "m", "nation": "CN",
		"langs": {"zh": 3}, "age": 23, "attrs": [10, 13, 14, 11, 10, 8], "potential": [11, 13], "curve": "late",
		"focus": ["teamwork", "composure"], "prof": {"cinderline": 91, "falcon": 62, "drift": 23, "blade": 48, "ember": 52, "anchor": 13, "seer": 26}, "sig": {"cinderline": ""},
		"persona": [8, 2, 10, 7, 7], "fame": 32, "contract": [3, "mid"], "traits": ["big_stage"], "tagline": "笑得最多、手最脏的人"},
	"yuki": {"name": "白石由纪", "handle": "Yuki", "role": "support", "team": "phm", "slot": "starter", "gender": "f", "nation": "JP",
		"langs": {"ja": 3, "zh": 2, "en": 1}, "age": 20, "attrs": [9, 14, 12, 9, 13, 11], "potential": [11.3, 14.3], "curve": "late",
		"focus": ["reaction", "decision"], "prof": {"harborlight": 81, "lumen": 63, "echo": 28, "seer": 32, "tide": 31, "breakwater": 35, "ember": 42}, "sig": {"harborlight": ""},
		"persona": [6, 7, 3, 7, 5], "fame": 42, "contract": [3, "mid"], "tagline": "幻影唯一干净的人"},
	"match": {"name": "霍晨", "handle": "火柴", "role": "carry", "team": "rf", "slot": "starter", "gender": "m", "nation": "CN",
		"langs": {"zh": 3, "en": 1}, "age": 20, "attrs": [13, 14, 11, 9, 14, 11], "potential": [12, 15], "curve": "flash",
		"focus": ["awareness", "teamwork"], "prof": {"blade": 78, "falcon": 34, "drift": 63, "ember": 43, "cinderline": 67, "aegis": 30, "echo": 41}, "sig": {"blade": ""},
		"persona": [7, 6, 5, 9, 6], "fame": 27, "contract": [3, "mid"], "tagline": "一点就着的赤焰输出"},
	"moss": {"name": "Nguyen Thi Mai", "handle": "Moss", "role": "support", "team": "rf", "slot": "starter", "gender": "f", "nation": "VN",
		"langs": {"vi": 3, "zh": 2}, "age": 24, "attrs": [8, 15, 12, 11, 12, 9], "potential": [11.2, 12.2], "curve": "standard",
		"focus": ["mechanics", "composure"], "prof": {"harborlight": 74, "seer": 59, "tide": 45, "lumen": 49, "echo": 48, "falcon": 44, "anchor": 25}, "sig": {"harborlight": ""},
		"persona": [6, 7, 3, 4, 8], "fame": 27, "contract": [1, "mid"], "tagline": "赤焰真正的大脑"},
	"ox": {"name": "牛振", "handle": "铁牛", "role": "tank", "team": "thd", "slot": "starter", "gender": "m", "nation": "CN",
		"langs": {"zh": 3}, "age": 24, "attrs": [9, 10, 14, 11, 10, 13], "potential": [11.2, 12.2], "curve": "late",
		"focus": ["reaction", "awareness"], "prof": {"rail": 78, "frost": 62, "aegis": 41, "anchor": 47, "breakwater": 45, "echo": 27, "lumen": 40}, "sig": {"rail": ""},
		"persona": [5, 6, 6, 8, 5], "fame": 29, "contract": [2, "mid"], "tagline": "把秦岚赶走的那个人"},
	"nova": {"name": "Nova Reyes", "handle": "Nova", "role": "carry", "team": "tdl", "slot": "starter", "gender": "f", "nation": "US",
		"langs": {"en": 3, "zh": 1}, "age": 20, "attrs": [9, 11, 9, 7, 10, 8], "potential": [9, 12], "curve": "late",
		"focus": ["reaction", "teamwork"], "prof": {"ember": 76, "falcon": 97, "cinderline": 48, "blade": 39, "drift": 47, "lumen": 30, "frost": 16}, "sig": {"ember": "ember_twin_blast", "falcon": ""},
		"persona": [8, 4, 5, 7, 8], "fame": 23, "contract": [2, "low"], "tagline": "离家一万公里的输出"},
	"volt": {"name": "Lukas Weber", "handle": "Volt", "role": "carry", "team": "ds", "slot": "starter", "gender": "m", "nation": "DE",
		"langs": {"de": 3, "en": 3, "zh": 1}, "age": 23, "attrs": [11, 11, 13, 11, 12, 12], "potential": [11.7, 13.7], "curve": "standard",
		"focus": ["mechanics", "teamwork"], "prof": {"falcon": 97, "drift": 75, "ember": 34, "cinderline": 62, "blade": 51, "aegis": 31, "harborlight": 22}, "sig": {"falcon": "", "drift": ""},
		"persona": [3, 8, 6, 2, 8], "fame": 28, "contract": [1, "mid"], "traits": ["big_stage"], "tagline": "深空的德国机器，从不抱怨"},
	"chime": {"name": "林铃", "handle": "风铃", "role": "support", "team": "owl", "slot": "bench", "gender": "f", "nation": "CN",
		"langs": {"zh": 3}, "age": 17, "attrs": [11, 10, 10, 10, 10, 7], "potential": [9.7, 12.7], "curve": "late",
		"focus": ["teamwork", "reaction"], "prof": {"lumen": 85, "echo": 92, "seer": 38, "harborlight": 38, "tide": 53, "rail": 39, "cinderline": 40}, "sig": {"lumen": "", "echo": ""},
		"persona": [6, 7, 2, 4, 7], "fame": 0, "contract": [1, "low"], "tagline": "夜枭最小的孩子，工资一半寄回家"},
	"kite": {"name": "Kyle Mitchell", "handle": "Kite", "role": "carry", "team": "sky", "slot": "bench", "gender": "m", "nation": "US",
		"langs": {"en": 3}, "age": 19, "attrs": [10, 13, 13, 12, 9, 16], "potential": [12.2, 15.2], "curve": "early",
		"focus": ["awareness", "reaction"], "prof": {"blade": 71, "drift": 43, "falcon": 28, "ember": 65, "cinderline": 66, "tide": 18, "aegis": 31}, "sig": {"blade": ""},
		"persona": [7, 5, 6, 6, 4], "fame": 41, "contract": [3, "mid"], "tagline": "Zero 的影子，等了三年的替补"},
	"noon": {"name": "夏知", "handle": "Noon", "role": "carry", "team": "zp", "slot": "starter", "gender": "f", "nation": "CN",
		"langs": {"zh": 3, "en": 1}, "age": 21, "attrs": [14, 15, 12, 12, 12, 13], "potential": [13, 16], "curve": "early",
		"focus": ["mechanics", "composure"], "prof": {"falcon": 84, "cinderline": 70, "drift": 50, "ember": 40}, "sig": {"falcon": ""},
		"persona": [7, 8, 3, 8, 5], "fame": 25, "contract": [2, "mid"], "tagline": "零点的王牌，把每场都当最后一场"},
	"prince": {"name": "唐骁", "handle": "Prince", "role": "tank", "team": "iw", "slot": "starter", "gender": "m", "nation": "CN",
		"langs": {"zh": 3, "en": 2}, "age": 23, "attrs": [10, 11, 9, 8, 7, 9], "potential": [9, 11], "curve": "standard",
		"focus": ["mechanics", "reaction"], "prof": {"aegis": 70, "breakwater": 55, "rail": 40, "frost": 35}, "sig": {"aegis": ""},
		"persona": [9, 3, 9, 10, 3], "fame": 30, "contract": [5, "top"], "tagline": "花钱组队、自己首发的富二代老板"},
}

## named regular players (常规角色): numbers are generated around the club's mean with CAST_SEED
const REGULAR := {
	"bolt": {"handle": "Bolt", "role": "tank", "team": "aur", "slot": "starter", "gender": "m", "nation": "CN", "age": 23},
	"pixel": {"handle": "Pixel", "role": "tank", "team": "rf", "slot": "bench", "gender": "f", "nation": "CN", "age": 18},
	"wall": {"handle": "石墙", "role": "tank", "team": "ds", "slot": "starter", "gender": "m", "nation": "CN", "age": 26},
	"hex": {"handle": "Hex", "role": "support", "team": "ds", "slot": "starter", "gender": "f", "nation": "CN", "age": 25},
	"leo": {"handle": "Leo", "role": "carry", "team": "thd", "slot": "starter", "gender": "m", "nation": "US", "age": 22, "langs": {"en": 3, "zh": 1}},
	"sol": {"handle": "Sol", "role": "support", "team": "thd", "slot": "starter", "gender": "f", "nation": "BR", "age": 21, "langs": {"pt": 3, "en": 2, "zh": 1}},
	"dash": {"handle": "Dash", "role": "carry", "team": "thd", "slot": "bench", "gender": "m", "nation": "CN", "age": 19},
	"jet": {"handle": "Jet", "role": "tank", "team": "phm", "slot": "starter", "gender": "m", "nation": "CN", "age": 22},
	"zed": {"handle": "Zed", "role": "tank", "team": "phm", "slot": "bench", "gender": "m", "nation": "RU", "age": 18, "langs": {"ru": 3, "en": 1}},
	"cat": {"handle": "老猫", "role": "tank", "team": "owl", "slot": "starter", "gender": "m", "nation": "CN", "age": 27},
	"mint": {"handle": "Mint", "role": "support", "team": "owl", "slot": "starter", "gender": "f", "nation": "CN", "age": 19},
	"rocky": {"handle": "磐石", "role": "tank", "team": "tdl", "slot": "starter", "gender": "m", "nation": "CN", "age": 24},
	"kui": {"handle": "小葵", "role": "support", "team": "tdl", "slot": "starter", "gender": "f", "nation": "CN", "age": 18},
	"rook": {"handle": "Rook", "role": "tank", "team": "tdl", "slot": "bench", "gender": "m", "nation": "PH", "age": 19, "langs": {"en": 3, "tl": 3}},
}

## staff and other people: owners, media, and the head coaches (M4-4)
const STAFF := {
	"qin": {"name": "秦岚", "handle": "秦岚", "kind": "coach", "team": "", "gender": "f", "nation": "CN", "age": 29,
		"persona": [8, 6, 4, 6, 7], "tagline": "被老板开除的最好的教练", "story": true,
		"coach": {"t": 17, "r": 15, "m": 12, "skills": ["bp_master"], "pay": "high", "req": ""}},
	"zhou": {"name": "周建国", "handle": "周叔", "kind": "owner", "team": "spark", "gender": "m", "nation": "CN", "age": 52,
		"persona": [3, 9, 3, 4, 8], "tagline": "抠门、嘴硬、心软的网吧老板"},
	"qian": {"name": "钱满", "handle": "钱总", "kind": "owner", "team": "phm", "gender": "m", "nation": "CN", "age": 45,
		"persona": [9, 2, 10, 8, 5], "tagline": "一掷千金的金主，钱来路不明"},
	"ake": {"name": "阿珂", "handle": "阿珂", "kind": "media", "team": "", "gender": "f", "nation": "CN", "age": 26,
		"persona": [6, 5, 5, 6, 9], "tagline": "毒舌但讲理的解说"},
	# --- head coaches (M4-4, docs/design/教练系统设计.md). coach: t 战术 / r 训练 / m 心态 (1–20), skills (Coach.SKILLS),
	#     pay tier, req "pro" = only joins a 职业联赛 club. "story": moves only through the story; "unlock": a 局外成长 node.
	"oldman": {"name": "钟远山", "handle": "钟伯", "kind": "coach", "team": "", "gender": "m", "nation": "CN", "age": 67,
		"persona": [3, 9, 1, 4, 5], "tagline": "网吧角落里的老人，第一代职业选手", "story": true, "unlock": "oldman",
		"coach": {"t": 13, "r": 17, "m": 18, "skills": ["still", "pool"], "pay": "low", "req": ""}},
	"lin": {"name": "林泽", "handle": "林泽", "kind": "coach", "team": "sky", "gender": "m", "nation": "CN", "age": 41,
		"persona": [6, 7, 5, 6, 5], "tagline": "天穹的老帅，求稳", "coach": {"t": 17, "r": 11, "m": 13, "skills": ["calm"], "pay": "high", "req": "pro"}},
	"park": {"name": "朴成浩", "handle": "Park", "kind": "coach", "team": "aur", "gender": "m", "nation": "KR", "age": 38,
		"persona": [8, 6, 6, 7, 4], "tagline": "把 King 捧成王的人", "coach": {"t": 16, "r": 12, "m": 11, "skills": ["star"], "pay": "top", "req": "pro"}},
	"zhao": {"name": "赵铁", "handle": "赵铁", "kind": "coach", "team": "rf", "gender": "m", "nation": "CN", "age": 45,
		"persona": [6, 5, 4, 8, 3], "tagline": "严厉，迷信加练", "coach": {"t": 12, "r": 13, "m": 9, "skills": ["drill"], "pay": "mid", "req": ""}},
	"erik": {"name": "Erik", "handle": "Erik", "kind": "coach", "team": "ds", "gender": "m", "nation": "SE", "age": 35,
		"persona": [6, 6, 5, 5, 6], "tagline": "数据流教练，看录像比看人多", "coach": {"t": 13, "r": 12, "m": 12, "skills": ["pool"], "pay": "mid", "req": "pro"}},
	"ma": {"name": "马冲", "handle": "马冲", "kind": "coach", "team": "thd", "gender": "m", "nation": "CN", "age": 50,
		"persona": [4, 6, 6, 5, 7], "tagline": "雷霆老板的远房亲戚", "coach": {"t": 9, "r": 11, "m": 8, "skills": ["thrift"], "pay": "mid", "req": ""}},
	"roger": {"name": "Roger", "handle": "Roger", "kind": "coach", "team": "phm", "gender": "m", "nation": "US", "age": 33,
		"persona": [8, 3, 8, 7, 6], "tagline": "钱总高薪挖来的美国教练", "coach": {"t": 12, "r": 10, "m": 10, "skills": ["star"], "pay": "top", "req": "pro"}},
	"gu": {"name": "顾长河", "handle": "老顾", "kind": "coach", "team": "owl", "gender": "m", "nation": "CN", "age": 55,
		"persona": [3, 9, 3, 4, 6], "tagline": "带过三代选手的老教练", "coach": {"t": 11, "r": 12, "m": 14, "skills": ["calm"], "pay": "mid", "req": ""}},
	"hemin": {"name": "何敏", "handle": "何敏", "kind": "coach", "team": "tdl", "gender": "f", "nation": "CN", "age": 31,
		"persona": [6, 7, 4, 5, 7], "tagline": "青训出身，擅长带新人", "coach": {"t": 11, "r": 14, "m": 11, "skills": ["youth"], "pay": "mid", "req": ""}},
	"suqing": {"name": "苏晴", "handle": "苏晴", "kind": "coach", "team": "zp", "gender": "f", "nation": "CN", "age": 27,
		"persona": [8, 5, 5, 6, 6], "tagline": "零点的少帅", "coach": {"t": 12, "r": 12, "m": 10, "skills": ["gel"], "pay": "mid", "req": ""}},
	"wangmeng": {"name": "王猛", "handle": "王猛", "kind": "coach", "team": "iw", "gender": "m", "nation": "CN", "age": 40,
		"persona": [5, 8, 4, 6, 4], "tagline": "钢铁意志就是他练出来的", "coach": {"t": 9, "r": 13, "m": 8, "skills": ["drill"], "pay": "low", "req": ""}},
	"chenmo": {"name": "陈默", "handle": "陈默", "kind": "coach", "team": "", "gender": "m", "nation": "CN", "age": 33,
		"persona": [4, 7, 3, 4, 5], "tagline": "次级联赛退下来的助教，话少", "coach": {"t": 9, "r": 11, "m": 10, "skills": ["gel"], "pay": "low", "req": ""}},
	"ali": {"name": "李丽", "handle": "阿丽", "kind": "coach", "team": "", "gender": "f", "nation": "CN", "age": 26,
		"persona": [7, 6, 3, 5, 8], "tagline": "前青训教练，想带一支自己的队", "coach": {"t": 8, "r": 13, "m": 11, "skills": ["youth"], "pay": "low", "req": ""}},
	"laohan": {"name": "韩志远", "handle": "老韩", "kind": "coach", "team": "", "gender": "m", "nation": "CN", "age": 44,
		"persona": [4, 8, 2, 5, 8], "tagline": "在网吧修了八年电脑的前职业选手", "coach": {"t": 11, "r": 10, "m": 9, "skills": ["comeback"], "pay": "low", "req": ""}},
	"hans": {"name": "Hans", "handle": "Hans", "kind": "coach", "team": "", "gender": "m", "nation": "DE", "age": 47,
		"persona": [7, 5, 6, 7, 5], "tagline": "欧洲回流的老教练", "coach": {"t": 13, "r": 9, "m": 11, "skills": ["comeback"], "pay": "mid", "req": "pro"}},
	# --- M4-6 story people
	"bear_mom": {"name": "熊秀兰", "handle": "熊妈", "kind": "family", "team": "", "gender": "f", "nation": "CN", "age": 49,
		"persona": [2, 9, 3, 5, 9], "tagline": "早餐店老板娘，大熊的妈妈"},
	"fish_mom": {"name": "余美华", "handle": "小鱼妈妈", "kind": "family", "team": "", "gender": "f", "nation": "CN", "age": 45,
		"persona": [3, 8, 3, 4, 7], "tagline": "把儿子每张 MVP 截图都存下来的人"},
	# --- 新手流程 (docs/design/新手流程设计.md): the senior and the roommate from 前世 (the tutorial's "gu" is 顾文博: "gu" is already 顾长河)
	"guwb": {"name": "顾文博", "handle": "顾文博", "kind": "friend", "team": "", "gender": "m", "nation": "CN", "age": 22,
		"persona": [7, 7, 4, 6, 5], "tagline": "把电竞当简历上一行字的人"},
	"chen": {"name": "陈一帆", "handle": "陈一帆", "kind": "friend", "team": "", "gender": "m", "nation": "CN", "age": 19,
		"persona": [4, 6, 3, 5, 8], "tagline": "把江驰拖进电竞社的那个人"},
	"sky_owner": {"name": "沈万钧", "handle": "沈总", "kind": "owner", "team": "sky", "gender": "m", "nation": "CN", "age": 51,
		"persona": [10, 4, 7, 8, 4], "tagline": "天穹的老板，只买冠军，也买对手"},
	"sulian": {"name": "孙磊", "handle": "孙经理", "kind": "sponsor", "team": "", "gender": "m", "nation": "CN", "age": 38,
		"persona": [8, 2, 9, 5, 9], "tagline": "速联科技的商务总监，笑容和合同一样漂亮"},
	"yan": {"name": "严正", "handle": "严正", "kind": "league", "team": "", "gender": "m", "nation": "CN", "age": 44,
		"persona": [5, 8, 1, 6, 4], "tagline": "联盟纪律委员会的调查员"},
}


## M4-6 外赛区宿敌: the star of each club of another region (game/league/worlds.gd INTL). They exist in the world only during
## the 世界赛; numbers stay generated (scaled by season), the card adds identity, personality and broadcast lines.
## club / idx = which INTL player they are; quotes = what the commentary quotes after their kills (watched maps).
const RIVALS := {
	"kael": {"club": "x_hwk", "idx": 1, "name": "李在勋", "persona": [10, 6, 3, 9, 2], "tagline": "世界第一输出，话很少",
		"quotes": ["……下一个。", "太慢了。", "这就是世界赛。"]},
	"felix": {"club": "x_vlk", "idx": 1, "name": "Felix Brandt", "persona": [9, 5, 6, 10, 7], "tagline": "嘴最毒的欧洲人",
		"quotes": ["Too slow!", "Café team, café skills.", "Easy."]},
	"haru": {"club": "x_szr", "idx": 1, "name": "春野悠", "persona": [7, 8, 3, 5, 5], "tagline": "看过你所有录像的人",
		"quotes": ["录像里你也是这么走的。", "抱歉。", "和我算的一样。"]},
	"ace": {"club": "x_cdr", "idx": 1, "name": "Marcus Cole", "persona": [8, 4, 8, 9, 9], "tagline": "把比赛当直播的明星",
		"quotes": ["Clip it!", "Chat, did you see that?", "GG go next."]},
	"duda": {"club": "x_jgr", "idx": 1, "name": "Maria Eduarda Lima", "persona": [8, 7, 5, 8, 8], "tagline": "Rex 的老乡，火一样的女人",
		"quotes": ["Vamos!", "Rafael 没教过你们怎么躲吗？", "再来！"]},
	"linh": {"club": "x_nga", "idx": 2, "name": "Tran Linh", "persona": [7, 8, 2, 5, 8], "tagline": "也是从网吧打出来的人",
		"quotes": ["网吧出来的，都不怕。", "这一波，是我们的。", "表姐，我做到了。"]},
}

## relations at the start (both directions). lv 1..3; conflict types are negative.
const LINKS := [
	["hero_pc", "bear", "brother", 3], ["hero_pc", "fish", "brother", 3], ["bear", "fish", "friend", 2],
	["hero_pc", "zero", "rival", 3], ["zero", "lux", "friend", 2], ["zero", "qin", "mentor", 2],
	["rex", "sol", "friend", 2], ["king", "jin", "mentor", 2], ["fish", "polar", "admire", 1],
	["mute", "vex", "rival", 1], ["hero_pc", "zhou", "boss", 2], ["ghost", "cat", "friend", 2],
	["qin", "ox", "rival", 2], ["rex", "match", "rival", 1], ["taro", "hex", "rival", 1],
	["rin", "king", "rival", 1], ["rin", "zero", "admire", 1], ["rock", "bear", "admire", 1], ["mute", "fish", "rival", 1],
	["taro", "polar", "friend", 1], ["ghost", "hero_pc", "friend", 1], ["king", "zero", "rival", 2], ["rex", "tower", "rival", 1], ["rock", "hero_pc", "friend", 1],
	# M4-6
	["tower", "zero", "friend", 1], ["polar", "hex", "rival", 1], ["jin", "rin", "rival", 2], ["vex", "qian", "boss", 2], ["vex", "yuki", "rival", 2],
	["yuki", "moss", "friend", 1], ["match", "moss", "friend", 2], ["ox", "leo", "friend", 1], ["nova", "rook", "friend", 1], ["nova", "rin", "rival", 1],
	["volt", "taro", "friend", 1], ["volt", "hex", "rival", 1], ["chime", "ghost", "mentor", 2], ["chime", "mint", "rival", 1], ["kite", "zero", "admire", 2],
	["kite", "lux", "rival", 1], ["noon", "suqing", "mentor", 2], ["noon", "hero_pc", "rival", 2], ["prince", "wangmeng", "boss", 2], ["prince", "hero_pc", "rival", 1],
	["bear_mom", "bear", "family", 3], ["fish_mom", "fish", "family", 3], ["sky_owner", "zero", "boss", 2], ["sky_owner", "qin", "rival", 1],
	["sulian", "qian", "friend", 2], ["yan", "qian", "rival", 2], ["lux", "ox", "rival", 1], ["tower", "ox", "rival", 1],
	["rex", "duda", "friend", 2], ["moss", "linh", "friend", 3], ["kael", "zero", "rival", 3], ["felix", "volt", "rival", 2], ["haru", "yuki", "friend", 1],
]
const LINK_VALUE := {"family": 30, "brother": 30, "friend": 25, "mentor": 20, "admire": 15, "boss": 15, "rival": -25}

## name pools for the generated players (次级联赛 and walk-ons), by nation
const NAMES_ZH := ["阿星", "小白", "夜鹰", "风行", "冷月", "疾风", "青石", "火羽", "星辰", "白鹭", "阿杰", "小米", "木鱼", "老K", "阿飞",
	"小满", "七七", "阿宁", "南风", "北辰", "糖糖", "阿酒", "橙子", "小林", "阿哲", "石头", "可乐", "一一", "雪球", "黑猫", "阿瑶", "晴天"]
const NAMES_INT := {"KR": ["Han", "Seo", "Doran", "Minji", "Kael"], "US": ["Ace", "Ryder", "Skye", "Max"], "JP": ["Haru", "Mei", "Ren"],
	"BR": ["Tico", "Luna"], "VN": ["Bao", "Linh"], "DE": ["Felix", "Mira"], "TH": ["Nam", "Ploy"], "AU": ["Jett", "Ivy"]}
const NATION_LANG := {"CN": "zh", "KR": "ko", "US": "en", "JP": "ja", "BR": "pt", "VN": "vi", "DE": "de", "SE": "sv", "RU": "ru", "SG": "zh", "PH": "tl", "TH": "th", "AU": "en"}
const NATION_NAMES := {"CN": "中国", "KR": "韩国", "US": "美国", "JP": "日本", "BR": "巴西", "VN": "越南", "DE": "德国", "SE": "瑞典", "RU": "俄罗斯",
	"SG": "新加坡", "PH": "菲律宾", "TH": "泰国", "AU": "澳大利亚"}
const LANG_NAMES := {"zh": "中文", "en": "英语", "ko": "韩语", "ja": "日语", "pt": "葡萄牙语", "vi": "越南语", "de": "德语", "sv": "瑞典语", "ru": "俄语", "tl": "他加禄语", "th": "泰语"}
