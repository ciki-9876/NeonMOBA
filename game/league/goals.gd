extends RefCounted
## 目标系统（D49，2026-12-21）: what the player is working towards, always on screen (the goal bar of the room, the desktop
## and every app): 本周 / 本赛季 / 生涯, and the 前世笔记 of the season as goals (how to change it, how far, what it pays).
## Pure read functions on the season dictionary; claim_notes() is the only one that writes (club["noted"], a reward).
## goal = {"title", "text", "p": progress 0..1, "reward": text}
const World = preload("res://game/league/world.gd")
const Series = preload("res://game/league/series.gd")
const Season = preload("res://game/league/season.gd")
const Growth = preload("res://game/league/growth.gd")
const Rules = preload("res://game/story/rules.gd")
const Calendar = preload("res://game/league/calendar.gd")

## the career in six steps; each one is a line of the record
const STEPS := [["city", "城市赛冠军"], ["up", "升入职业联赛"], ["po", "打进职业季后赛"], ["pro", "职业联赛冠军"], ["worlds", "站上世界赛"], ["champ", "世界赛冠军"]]

## 前世笔记 as goals: note id -> how to change it, the steps [text, condition], what it pays. The last step decides.
const NOTES := {
	"n_bear": {"by": 1, "title": "留住大熊", "how": "第 5 周他会接到家里的电话。那天别让他一个人扛；去过他家的早餐店，会多一条路。", "pay": "大熊留队，前排有了定海神针",
		"steps": [["周日早上去早餐店帮过忙", ["flag", "bear_knows_family"], true], ["电话那天留住了他", ["flag", "bear_stayed"]]]},
	"n_fish": {"by": 1, "title": "别让小鱼去天穹坐板凳", "how": "赛季结束时天穹会来挖他。平时多关心他、让他上场，那天就留得住。", "pay": "小鱼留队，继续成长",
		"steps": [["满意度到 60", ["satisfaction", "fish", ">=", 60], true], ["和你的关系到 40", ["rel", "fish", "hero_pc", ">=", 40], true], ["赛季结束后他还在星火", ["same_team", "fish", "hero_pc"]]]},
	"n_rin": {"by": 1, "title": "先一步签下 Rin", "how": "她现在是自由身。第 1、3、4 周和休赛期的转会窗口都可以谈，S2 开赛前极光就会把她签走。", "pay": "天赋最高的输出新人",
		"steps": [["认识她", ["rel", "rin", "hero_pc", ">=", 5], true], ["签下 Rin", ["human_team", "rin"]]]},
	"n_qin": {"by": 1, "title": "让秦岚来带星火", "how": "她常在网吧看比赛，遇到时和她聊聊禁选。升入职业联赛，或者她记得你，她才会考虑。", "pay": "全联盟最会做禁选的教练",
		"steps": [["和她聊过禁选", ["flag", "qin_interest"], true], ["请她做主教练", ["coach_of", "spark", "qin"]]]},
	"n_zp_up": {"by": 1, "title": "抢下零点的冠军", "how": "次级联赛前四进季后赛，赢下半决赛和决赛。", "pay": "直接升级，冠军奖金",
		"steps": [["打进季后赛", ["made_playoffs", "spark"], true], ["次级联赛冠军", ["champion", "sec", "spark"]]]},
	"n_rock": {"by": 2, "title": "把阿岩留在星火", "how": "他在网吧上夜班，S3 之前都是自由身。转会窗口给他一个位置。", "pay": "潜力很高的坦克",
		"steps": [["签下阿岩", ["human_team", "rock"]]]},
	"n_mute": {"by": 2, "title": "别让 Mute 去幻影", "how": "S3 之前她都是自由身。她不爱说话，但愿意和听得懂的人打。", "pay": "操作最好的辅助",
		"steps": [["签下 Mute", ["human_team", "mute"]]]},
	"n_owl": {"by": 2, "title": "夜枭的欠薪", "how": "S2 第 6 周起夜枭会发不出工资。拉他们一把，或者请他们的人过来。", "pay": "一支老队，和一群记得你的人",
		"steps": [["夜枭没有散", ["league_of", "owl", "pro"]]]},
	"n_phm": {"by": 3, "title": "幻影的假赛", "how": "S2 起会有人把证据交到你手上。信不信、报不报，由你决定。", "pay": "干净的联赛，和几个被拖下水的人",
		"steps": [["把证据交给联盟", ["flag", "phm_reported"]]]},
	"n_king": {"by": 2, "title": "King 的最后一年", "how": "S2 他会被换下来。告诉他，有队伍需要他。", "pay": "联赛打了八年的老将",
		"steps": [["给他一个理由留下", ["flag", "king_hope"]]]},
	"n_noon": {"by": 3, "title": "Noon 的手腕", "how": "S3 他会带伤硬撑。那之前劝他停下来。", "pay": "一个对手，和一份人情",
		"steps": [["让他休息", ["flag", "noon_rested"]]]},
}

static func _pct(a: float, b: float) -> float:
	return clampf(a / maxf(0.001, b), 0.0, 1.0)

static func opp_name(season: Dictionary, s: Dictionary) -> String:
	var h: String = str(season["human"])
	var o: String = str(s["b"]) if str(s["a"]) == h else str(s["a"])
	return load("res://game/league/stories.gd").team_name(season, o)

# ============================================================ 本周
static func week(season: Dictionary) -> Dictionary:
	var ph: String = str(season["phase"])
	if ph == "done":
		return {"title": "定下新赛季的阵容", "text": "转会周：续约、签人、请教练。做完就开启下个赛季。", "p": 0.0, "reward": ""}
	var hs := Season.human_series(season)
	var d := Calendar.day(season)
	var left: int = maxi(0, Calendar.MATCH_DAY - d)
	if hs.is_empty():
		return {"title": "这一周没有比赛", "text": "把时间用在训练和恢复上。", "p": _pct(d, 6.0), "reward": ""}
	var opp := opp_name(season, hs)
	var done: bool = Series.done(hs)
	var won: bool = done and str(hs["winner"]) == str(season["human"])
	var when: String = "已经打完" if done else ("今天开打" if left == 0 else "还有 %d 天" % left)
	var title := "击败%s" % opp
	var rew := "符文三选一"
	match str(hs["kind"]):
		"semi": title = ("城市赛半决赛：击败%s" if ph == "city" else "半决赛：击败%s") % opp
		"third":
			title = "附加赛：击败%s，拿回第三名" % opp
			rew = "符文三选一，伙食补贴照发"
		"final":
			title = ("城市赛决赛：击败%s" if ph == "city" else "总决赛：击败%s") % opp
			rew = "冠军奖励三选一" if ph == "city" else "冠军"
		"promo": title = "升降级附加赛：击败%s" % opp
		"cup": title = "联赛杯：击败%s" % opp
	if done:
		title = ("赢了%s" if won else "输给了%s") % opp
	return {"title": title, "text": when, "p": 1.0 if won else (_pct(d, 5.0) * 0.8 if not done else 0.0), "reward": rew if not done else "", "won": won, "done": done}

# ============================================================ 本赛季
static func season_goal(season: Dictionary) -> Dictionary:
	var h: String = str(season["human"])
	if str(season["phase"]) == "city":
		var rd: int = (season["city"]["rounds"] as Array).size()
		var hs := Season.human_series(season)
		if not hs.is_empty() and str(hs["kind"]) == "third":
			return {"title": "带着第三名走出城市赛", "text": "然后是真正的联赛", "p": 0.6, "reward": ""}
		return {"title": "拿下城市赛冠军", "text": "还差 %d 场" % (3 - rd), "p": 0.33 * rd, "reward": "三选一：赞助合同 / 训练室 / 招牌特训"}
	var lg := Season.human_league(season)
	if lg == "":
		return {"title": "", "text": "", "p": 0.0, "reward": ""}
	var ps: Array = season["leagues"][lg]["playoffs"]
	var up: bool = (season["moves"]["up"] as Array).has(h)
	if str(season["phase"]) in ["playoffs", "promo", "worlds", "done"]:
		var champ: bool = str(season["leagues"][lg]["champion"]) == h
		if lg == "sec":
			if up:
				return {"title": "升入职业联赛", "text": "完成！", "p": 1.0, "reward": ""}
			if str(season["phase"]) == "promo" and not Season.human_series(season).is_empty():
				return {"title": "升入职业联赛", "text": "赢下附加赛就升级", "p": 0.85, "reward": "升级奖金 10000"}
			if str(season["phase"]) == "playoffs" and not Season.human_series(season).is_empty():
				return {"title": "升入职业联赛", "text": "再赢 %d 场就是冠军" % (3 - ps.size()), "p": 0.55 + 0.2 * ps.size(), "reward": "冠军直接升级，亚军打附加赛"}
			return {"title": "升入职业联赛", "text": "这个赛季差了一步", "p": 0.4, "reward": ""}
		if champ:
			return {"title": "职业联赛冠军", "text": "完成！", "p": 1.0, "reward": ""}
		return {"title": "职业联赛夺冠", "text": "赛季进入最后阶段", "p": 0.6, "reward": ""}
	var rk: int = Rules.rank_of(season, h)
	var wins := 0
	for r in Season.standings(season, lg):
		if str(r["id"]) == h:
			wins = int(r["w"])
	var wk: int = int(season["week"])
	var spot := "还没开赛" if wk == 0 else "第 %d 名 · %d 胜 · 前四进季后赛" % [rk, wins]
	if lg == "sec":
		return {"title": "升入职业联赛", "text": spot, "p": _pct(wins, 5.0) * 0.6, "reward": "升级奖金 10000，赞助翻倍"}
	if int(season["no"]) <= 2:
		return {"title": "在职业联赛站住脚", "text": spot if wk == 0 else "第 %d 名 · 前六保级" % rk, "p": _pct(wins, 3.0), "reward": "留在职业联赛"}
	return {"title": "打进季后赛，争取世界赛", "text": spot, "p": _pct(wins, 5.0) * 0.6, "reward": "前两名去世界赛"}

# ============================================================ 生涯
static func milestones(season: Dictionary) -> Dictionary:
	var out := {}
	var Career = load("res://game/league/career.gd")
	if str(season.get("city", {}).get("champion", "")) == str(season["human"]):
		out["city"] = true
	for r in Career.seasons(season):
		if str(r.get("city", "")) == "冠军":
			out["city"] = true
		if str(r.get("league", "")) == "pro" or bool(r.get("up", false)):
			out["up"] = true
		if str(r.get("league", "")) == "pro" and str(r.get("playoff", "")) != "":
			out["po"] = true
			if str(r["playoff"]) == "冠军":
				out["pro"] = true
		if str(r.get("worlds", "")) != "":
			out["worlds"] = true
			if str(r["worlds"]) == "冠军":
				out["champ"] = true
	return out

static func career(season: Dictionary) -> Dictionary:
	var m := milestones(season)
	var n := 0
	var next := ""
	for st in STEPS:
		if m.has(st[0]):
			n += 1
	# the next step = the first open one after the furthest that was reached (a lost city cup is not made up for)
	var far := -1
	for i in STEPS.size():
		if m.has(STEPS[i][0]):
			far = i
	for i in range(far + 1, STEPS.size()):
		next = str(STEPS[i][1])
		break
	if far < 0 and str(season["phase"]) != "city":
		next = "升入职业联赛"
	return {"title": "世界赛冠军", "text": ("下一步：%s" % next) if next != "" else "你做到了", "p": float(far + 1) / float(STEPS.size()), "reward": "", "done": m, "left": maxi(0, Season.LAST_SEASON - int(season["no"]) + 1)}

static func all(season: Dictionary) -> Dictionary:
	return {"week": week(season), "season": season_goal(season), "career": career(season)}

# ============================================================ 前世笔记
## [{"id", "title", "how", "pay", "steps": [[text, done]], "p", "status", "by", "note": text}] — what can be changed now first
static func note_goals(season: Dictionary) -> Array:
	var Story = load("res://game/story/story.gd")
	var out := []
	for n in Story.notes(season):
		if not NOTES.has(str(n["id"])):
			continue
		var g: Dictionary = NOTES[str(n["id"])]
		var steps := []
		var done := 0.0
		var closed: bool = str(n["status"]) in ["changed", "fulfilled"]
		for st in g["steps"]:
			var ok: bool = Rules.test(season, st[1]) and str(n["status"]) != "fulfilled"
			steps.append([str(st[0]), ok])
			done += 1.0 if ok else 0.0
		# a condition that only counts at the end of the season is not shown as reached before it is decided
		if not closed and str(n["id"]) == "n_fish":
			done -= 1.0 if bool(steps[-1][1]) else 0.0
			steps[-1][1] = false
		var won: bool = str(n["status"]) == "changed" and bool(steps[-1][1])
		out.append({"id": str(n["id"]), "title": str(g["title"]), "how": str(g["how"]), "pay": str(g["pay"]), "steps": steps, "p": 1.0 if won else done / float(steps.size()),
			"status": str(n["status"]), "by": int(g["by"]), "note": str(n["text"]), "won": won, "now": not closed and int(g["by"]) <= int(season["no"]) + 1})
	out.sort_custom(func(a, b):
		if bool(a["now"]) != bool(b["now"]): return bool(a["now"])
		if int(a["by"]) != int(b["by"]): return int(a["by"]) < int(b["by"])
		return str(a["id"]) < str(b["id"]))
	return out

## the note goal worth showing next to the week's goals: open, for this season, the one furthest along
static func note_focus(season: Dictionary) -> Dictionary:
	var best := {}
	for g in note_goals(season):
		if bool(g["now"]) and int(g["by"]) == int(season["no"]) and (best.is_empty() or float(g["p"]) > float(best["p"])):
			best = g
	return best

## a rewritten note pays a rune choice, once
static func claim_notes(season: Dictionary) -> void:
	if str(season.get("human", "")) == "":
		return
	var c := Growth.club(season["world"])
	if not c.has("noted"):
		c["noted"] = []
	for g in note_goals(season):
		if bool(g["won"]) and not (c["noted"] as Array).has(g["id"]):
			c["noted"].append(g["id"])
			Growth.offer(season, "note_" + str(g["id"]), "历史改写了：%s" % g["title"])

# ============================================================ 关键图
## a map somebody can win the series on (map 2 after a 1:0, the decider); a BO1 is always one
static func key_map(s: Dictionary) -> bool:
	var need: int = int(s["best_of"]) / 2 + 1
	return maxi(int(s["score"][0]), int(s["score"][1])) >= need - 1

## "key": play the key maps yourself, the others are drafted by the AI and resolved at once | "all": play everything
static func play_mode(season: Dictionary) -> String:
	return str(season.get("play_mode", "key"))
