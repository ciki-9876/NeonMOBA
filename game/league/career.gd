extends RefCounted
## M4-1 生涯结算: the career ends after S6 (or with bankruptcy). The ending is decided by the best thing the club did;
## the record lists every season. Pure data; ui/league_ui.gd shows it. Design: docs/design/生涯主干设计.md
const Season = preload("res://game/league/season.gd")
const World = preload("res://game/league/world.gd")

## best first; the first ending whose test passes is the career's ending
const ENDINGS := [
	{"id": "world_champ", "title": "世界之巅", "text": "前世，你在网管室的小电视上看别人捧杯。这一世，捧杯的人是你。"},
	{"id": "world_final", "title": "差一步的世界", "text": "你站上了世界赛总决赛的舞台。奖杯离你只有一步，可那一步，你还是没有迈过去。"},
	{"id": "pro_champ", "title": "国内王者", "text": "职业联赛的冠军奖杯摆在了星火网咖的前台。周叔每天擦一遍，谁都不许碰。"},
	{"id": "world_stage", "title": "走出国门", "text": "星火的队旗出现在世界赛的赛场上。网吧里的那群人，终于被全世界看见了。"},
	{"id": "pro_team", "title": "站稳职业联赛", "text": "星火在职业联赛里站住了脚。没有冠军，但再也没有人叫你们「网吧队」。"},
	{"id": "sec_team", "title": "未完成的梦", "text": "六年过去，星火始终没能走出次级联赛。这一世比前世好一点——至少，你们一直在一起。"},
]
const BANKRUPT := {"id": "bankrupt", "title": "散场", "text": "钱比梦想先耗尽了。星火解散的那天，网咖的招牌又一次熄了灯。"}

## every season of the career, oldest first, as human records (history + the season in progress)
static func seasons(season: Dictionary) -> Array:
	var out := []
	for h in season.get("history", []):
		var r: Dictionary = (h.get("human", {}) as Dictionary).duplicate()
		r["no"] = int(h["no"])
		out.append(r)
	var cur := Season.human_record(season)
	cur["no"] = int(season["no"])
	out.append(cur)
	return out

static func ending(season: Dictionary) -> Dictionary:
	if bool(season["world"].get("club", {}).get("bankrupt", false)):
		return BANKRUPT
	var recs := seasons(season)
	var best := ENDINGS.size() - 1
	for r in recs:
		# a domestic title ranks above a 世界赛 appearance (the champion always qualifies, 难度平衡 2026-11-30)
		var k := ENDINGS.size() - 1
		match str(r.get("worlds", "")):
			"冠军": k = 0
			"亚军": k = 1
			"四强", "小组赛": k = 3
		if str(r.get("league", "")) == "pro" and str(r.get("playoff", "")) == "冠军":
			k = mini(k, 2)
		elif k > 3 and (str(r.get("league", "")) == "pro" or bool(r.get("up", false))):
			k = 4
		best = mini(best, k)
	return ENDINGS[best]

## counts for the result card: {"worlds_titles", "pro_titles", "sec_titles", "worlds_apps", "pro_seasons"}
static func totals(season: Dictionary) -> Dictionary:
	var t := {"worlds_titles": 0, "pro_titles": 0, "sec_titles": 0, "worlds_apps": 0, "pro_seasons": 0}
	for r in seasons(season):
		if str(r.get("worlds", "")) != "":
			t["worlds_apps"] += 1
		if str(r.get("worlds", "")) == "冠军":
			t["worlds_titles"] += 1
		if str(r.get("league", "")) == "pro":
			t["pro_seasons"] += 1
			if str(r.get("playoff", "")) == "冠军":
				t["pro_titles"] += 1
		elif str(r.get("playoff", "")) == "冠军":
			t["sec_titles"] += 1
	return t

## one line per season for the record table
static func season_line(r: Dictionary) -> String:
	var lg: String = str(World.LEAGUE_NAMES.get(str(r.get("league", "")), "—"))
	var parts := ["S%d" % int(r["no"]), "%s 第 %d 名" % [lg, int(r.get("rank", 0))]]
	if str(r.get("playoff", "")) != "":
		parts.append("季后赛%s" % str(r["playoff"]))
	if bool(r.get("up", false)):
		parts.append("升级")
	if bool(r.get("down", false)):
		parts.append("降级")
	if str(r.get("worlds", "")) != "":
		parts.append("世界赛%s" % str(r["worlds"]))
	return "  ·  ".join(PackedStringArray(parts))
