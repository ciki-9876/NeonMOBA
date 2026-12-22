extends RefCounted
## Hero runes (英雄符文, owned by the team, per hero) and player signature abilities (选手专属能力).
## Both are "mods" applied to a hero when the match starts (hero.gd apply_mods):
##   {"type": "stat", "key": "hp"|"atk"|"def"|"res"|"as"|"ms"|"mana"|"hpr"|"mpr"|"pow"|"cdr", "v": number}   (secondary stats, see hero.gd STAT_KEYS)
##   {"type": "skill", "skill": "q", "key": "width"|"cd"|..., "add": n | "mul": n}          top-level skill field
##   {"type": "skill", "skill": "q", "op": "slow", "key": "dur", "add": n | "mul": n}       every effect block {"do": op}
##   {"type": "append", "skill": "w", "effect": {...effect block...}}                       extra effect (data heroes)
## Numbers may be per-level arrays where the skill field is one; "add"/"mul" are applied element-wise.

## Two kinds of runes:
##   * team pages (AI clubs, the 手感 memories): stat runes "r_*", stackable, per hero (rune_mods below)
##   * worn runes (养成 v2, game/league/growth.gd): "w" set, one each, worn by a player whatever hero he plays.
##     w = worth in the quick resolver (rune-stack units) and rarity (4 = 稀有); role "" = everybody.
##     {"type": "sp", ...} = an item-like special (the highest value of a kind counts, items included)
const RUNES := {
	# calibrated: a full page of all three (15 stacks) vs none should be a clear but not decisive edge
	"r_vital": {"name": "坚韧符文", "slot": "stat", "hero": "", "max": 5, "desc": "最大生命 +12/层",
		"mods": [{"type": "stat", "key": "hp", "v": 12.0}]},
	"r_edge": {"name": "锋锐符文", "slot": "stat", "hero": "", "max": 5, "desc": "攻击力 +1/层",
		"mods": [{"type": "stat", "key": "atk", "v": 1.0}]},
	"r_guard": {"name": "守御符文", "slot": "stat", "hero": "", "max": 5, "desc": "物理防御 +2/层",
		"mods": [{"type": "stat", "key": "def", "v": 2.0}]},
	# ---- worn runes: everybody
	"iron": {"name": "铁骨", "w": 2, "role": "", "col": "6fe39a", "desc": "生命 +70", "mods": [{"type": "stat", "key": "hp", "v": 70.0}]},
	"swift": {"name": "疾风", "w": 2, "role": "", "col": "62d2ff", "desc": "移速 +14", "mods": [{"type": "stat", "key": "ms", "v": 14.0}]},
	"poise": {"name": "沉着", "w": 2, "role": "", "col": "b9b0e0", "desc": "受到的控制时间 -15%", "mods": [{"type": "sp", "key": "tenacity", "v": 0.15}]},
	"flow": {"name": "流转", "w": 2, "role": "", "col": "7f8cff", "desc": "技能冷却 -6%", "mods": [{"type": "stat", "key": "cdr", "v": 6.0}]},
	"spring": {"name": "泉涌", "w": 2, "role": "", "col": "4fb4ff", "desc": "法力 +120，法力回复 +1.5", "mods": [{"type": "stat", "key": "mana", "v": 120.0}, {"type": "stat", "key": "mpr", "v": 1.5}]},
	"ward": {"name": "先声", "w": 3, "role": "", "col": "ffd76a", "desc": "每回合第一次受到技能伤害时获得 120 点护盾", "mods": [{"type": "sp", "key": "spell_shield", "v": 120.0}]},
	"drain": {"name": "汲取", "w": 3, "role": "", "col": "ff7a86", "desc": "普攻吸血 +6%，技能伤害的 6% 转为生命", "mods": [{"type": "stat", "key": "ls", "v": 6.0}, {"type": "sp", "key": "spell_vamp", "v": 0.06}]},
	# ---- tanks
	"chill": {"name": "寒域", "w": 3, "role": "tank", "col": "9fe8ff", "desc": "500 范围内对手的攻击变慢 10%", "mods": [{"type": "sp", "key": "as_aura", "v": [0.10, 500.0]}]},
	"ember_heart": {"name": "心火", "w": 3, "role": "tank", "col": "ff9a3c", "desc": "每秒回复 0.6% 最大生命", "mods": [{"type": "sp", "key": "heart", "v": 0.6}]},
	"breach": {"name": "破阵", "w": 4, "role": "tank", "col": "ff7a3c", "desc": "普攻让对手物防 -15，持续 3 秒；攻击力 +8", "mods": [{"type": "sp", "key": "armor_break", "v": [15.0, 3.0]}, {"type": "stat", "key": "atk", "v": 8.0}]},
	# ---- carries
	"edge": {"name": "锋芒", "w": 2, "role": "carry", "col": "ff7a86", "desc": "攻击力 +8", "mods": [{"type": "stat", "key": "atk", "v": 8.0}]},
	"tempo": {"name": "连打", "w": 2, "role": "carry", "col": "ffd76a", "desc": "攻速 +13%", "mods": [{"type": "stat", "key": "as", "v": 13.0}]},
	"longshot": {"name": "远射", "w": 3, "role": "carry", "col": "ffb13c", "desc": "攻击距离 +25，远距离命中伤害 +10%", "mods": [{"type": "stat", "key": "range", "v": 25.0}, {"type": "sp", "key": "far_bonus", "v": 0.10}]},
	"fatal": {"name": "致命", "w": 4, "role": "carry", "col": "ff5a6e", "desc": "普攻有 20% 几率造成 150% 伤害", "mods": [{"type": "sp", "key": "crit", "v": [0.20, 1.5]}]},
	"spark": {"name": "电弧", "w": 4, "role": "carry", "col": "8f7bff", "desc": "每第 5 次普攻释放连锁电弧，弹跳 3 次，每次 45 伤害", "mods": [{"type": "sp", "key": "arc", "v": [5, 3, 45.0]}]},
	# ---- supports
	"mercy": {"name": "仁心", "w": 3, "role": "support", "col": "6fe3c0", "desc": "你施加的治疗和护盾 +12%", "mods": [{"type": "sp", "key": "heal_amp", "v": 0.12}]},
	"hex": {"name": "封印", "w": 3, "role": "support", "col": "c77bff", "desc": "技能命中后，对手受到的治疗和护盾 -30%，持续 3 秒", "mods": [{"type": "sp", "key": "grievous", "v": [0.30, 3.0]}]},
	"focus": {"name": "专注", "w": 4, "role": "support", "col": "7fb0ff", "desc": "技能强度 +11%，蓄力时间 -10%", "mods": [{"type": "stat", "key": "pow", "v": 11.0}, {"type": "sp", "key": "charge_fast", "v": 0.10}]},
}
## the worn runes, in shop order
const POOL := ["iron", "swift", "poise", "flow", "spring", "ward", "drain", "chill", "ember_heart", "breach", "edge", "tempo", "longshot", "fatal", "spark", "mercy", "hex", "focus"]

## per hero, 2–3 possible signature abilities; each player who has the hero as a signature owns one of them
const SIGNATURES := {
	"anchor_wide_hook": {"hero": "anchor", "name": "巨锚", "desc": "锚钩的判定宽度 +20",
		"mods": [{"type": "skill", "skill": "w", "op": "shot", "key": "w", "add": 20.0}]},
	"anchor_quick_hook": {"hero": "anchor", "name": "快钩", "desc": "锚钩出手更快（前摇 -0.12 秒）",
		"mods": [{"type": "skill", "skill": "w", "key": "cast_point", "add": -0.12}]},
	"ember_twin_blast": {"hero": "ember", "name": "余火", "desc": "炎爆术落地后在原地留下 1.5 秒的灼烧",
		"mods": [{"type": "append", "skill": "q", "effect": {"do": "zone", "dur": 1.5, "tick": 0.5, "r": 180.0, "at": "pos",
			"each": [{"do": "damage", "on": "enemies", "at": "pos", "r": 180.0, "amt": [10, 15, 20, 25]}]}}]},
	"frost_cold_aura": {"hero": "frost", "name": "寒潮", "desc": "霜之壁垒的减速范围 +80",
		"mods": [{"type": "skill", "skill": "q", "op": "slow", "key": "r", "add": 80.0}]},
	"drift_aftershock": {"hero": "drift", "name": "余震", "desc": "相位闪烁落点的电击范围 +50",
		"mods": [{"type": "skill", "skill": "q", "key": "radius", "add": 50.0}]},
	"blade_long_step": {"hero": "blade", "name": "长驱", "desc": "瞬影斩的冲刺距离 +120",
		"mods": [{"type": "skill", "skill": "w", "key": "dist", "add": 120}]},
	"aegis_mountain": {"hero": "aegis", "name": "铁山", "desc": "盾冲的晕眩时间 +0.25 秒",
		"mods": [{"type": "skill", "skill": "w", "op": "stun", "key": "dur", "add": 0.25}]},
	"lumen_afterglow": {"hero": "lumen", "name": "余晖", "desc": "治愈之光之后，目标 4 秒内每秒多回复 12 生命",
		"mods": [{"type": "append", "skill": "w", "effect": {"do": "buff", "on": "target", "id": "regen", "v": 12.0, "dur": 4.0}}]},
	"seer_far_star": {"hero": "seer", "name": "远星", "desc": "星缚的距离 +160",
		"mods": [{"type": "skill", "skill": "w", "op": "shot", "key": "len", "add": 160.0}]},
	"tide_undertow": {"hero": "tide", "name": "暗涌", "desc": "漩涡多持续 1 秒",
		"mods": [{"type": "skill", "skill": "q", "op": "zone", "key": "dur", "add": 1.0}]},
	"rail_grip": {"hero": "rail", "name": "磁锁", "desc": "电磁牵引拉到的对手被定身 0.4 秒",
		"mods": [{"type": "append", "skill": "q", "effect": {"do": "root", "on": "enemies", "at": "self", "r": 320.0, "dur": 0.4}}]},
	"falcon_pin": {"hero": "falcon", "name": "钉住", "desc": "蓄力狙击的减速多持续 0.8 秒",
		"mods": [{"type": "skill", "skill": "w", "op": "slow", "key": "dur", "add": 0.8}]},
	"echo_resonance": {"hero": "echo", "name": "共鸣", "desc": "谐振链接的护盾 +45",
		"mods": [{"type": "skill", "skill": "w", "op": "barrier", "key": "amt", "add": 45.0}]},
	"breakwater_high_dam": {"hero": "breakwater", "name": "高堤", "desc": "堤门的护盾 +35",
		"mods": [{"type": "skill", "skill": "w", "op": "barrier", "key": "amt", "add": 35.0}]},
	"cinderline_long_fuse": {"hero": "cinderline", "name": "长索", "desc": "灼痕火索的距离 +180",
		"mods": [{"type": "skill", "skill": "w", "op": "shot", "key": "len", "add": 180.0}]},
	"harborlight_beacon": {"hero": "harborlight", "name": "长明", "desc": "归航灯的冷却 -1.5 秒",
		"mods": [{"type": "skill", "skill": "w", "key": "cd", "add": -1.5}]},
	"bedrock_rift": {"hero": "bedrock", "name": "裂谷", "desc": "地裂的距离 +160",
		"mods": [{"type": "skill", "skill": "w", "op": "shot", "key": "len", "add": 160.0}]},
	"downpour_swallow": {"hero": "downpour", "name": "雨燕", "desc": "翻滚射击的攻速加成多持续 1.2 秒",
		"mods": [{"type": "skill", "skill": "w", "op": "buff", "key": "dur", "add": 1.2}]},
	"banner_signal": {"hero": "banner", "name": "旗语", "desc": "战旗多停留 1.2 秒",
		"mods": [{"type": "skill", "skill": "w", "op": "zone", "key": "dur", "add": 1.2}]},
}


## mods for a team rune page {rune_id: stacks} on one hero
static func rune_mods(page: Dictionary, hero_id: String) -> Array:
	var out := []
	for rid in page:
		if not RUNES.has(rid):
			continue
		var r: Dictionary = RUNES[rid]
		if not r.has("max") or (str(r["hero"]) != "" and str(r["hero"]) != hero_id):
			continue
		var n: int = clampi(int(page[rid]), 0, int(r["max"]))
		for i in n:
			out.append_array(r["mods"])
	return out

static func signature_mods(sig_id: String, hero_id: String) -> Array:
	if not SIGNATURES.has(sig_id) or str(SIGNATURES[sig_id]["hero"]) != hero_id:
		return []
	return SIGNATURES[sig_id]["mods"]

## the ability of a signature hero whose player has none written down (the first one of the hero)
static func default_signature(hero_id: String) -> String:
	for k in SIGNATURES:
		if str(SIGNATURES[k]["hero"]) == hero_id:
			return k
	return ""
