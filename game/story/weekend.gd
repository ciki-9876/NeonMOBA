extends RefCounted
## The weekend (M3-5): on the Sunday of every second week (and before the play-offs) the teammates propose what to do in
## the club chat; the player picks a card, plays the event and the day is spent. Without a pick the club stays at
## home and rests. Two mini-games ride on events: the 商业表演赛 (an instant BO3 against a local club) and the 直播
## (three danmu questions). State: season["cal"]["wk"] = {"state": "none" | "offered" | "done", "cards": [ids], "picked": id};
## world["story"]["wk_seen"] = {event id: season no}, ["wk_pity"] = weekends since the last rare card, ["counters"],
## ["wk_recent"] = [[card ids] of the last RECENT offers] (D38-F3: a card offered recently is not offered again).
## Content: game/story/weekend_db.gd; design: docs/design/周末事件设计.md and 日历系统设计.md.
const DB = preload("res://game/story/weekend_db.gd")
const Rules = preload("res://game/story/rules.gd")
const World = preload("res://game/league/world.gd")
const Series = preload("res://game/league/series.gd")
const Finance = preload("res://game/league/finance.gd")

const RARITY_W := {"common": 70.0, "rare": 25.0, "legend": 5.0}
const PITY := 3                       # after this many weekends without a rare card, one is guaranteed
const STAY_HOME_FATIGUE := -8.0       # on top of the Sunday rest (-12): about -20 as designed
const STREAM_ROUNDS := 3
const RECENT := 2                     # D38-F3: cards of the last 2 offers (≈ 4 weeks) are left out while enough others remain

# ============================================================ when
## the weekend of this stage: every second regular week (weeks 2, 4, 6 ...), and the last regular week (备战周末)
static func due(season: Dictionary) -> bool:
	if str(season.get("human", "")) == "" or str(season["phase"]) != "regular":
		return false
	var Season = load("res://game/league/season.gd")
	var w: int = int(season["week"])
	return w % 2 == 1 or w == Season.n_weeks(season) - 1

static func is_prep(season: Dictionary) -> bool:
	var Season = load("res://game/league/season.gd")
	return str(season["phase"]) == "regular" and int(season["week"]) == Season.n_weeks(season) - 1

static func state(season: Dictionary) -> Dictionary:
	var Calendar = load("res://game/league/calendar.gd")
	var c: Dictionary = Calendar.ensure(season)
	if not c.has("wk"):
		c["wk"] = {"state": "none", "cards": [], "picked": ""}
	return c["wk"]

## a weekend is waiting to be offered (the Sunday has come, nothing was offered yet)
static func waiting(season: Dictionary) -> bool:
	return due(season) and str(state(season)["state"]) == "none"

## true while the human club spends its Sunday on an activity (no extra rest)
static func active(season: Dictionary) -> bool:
	var s := state(season)
	return str(s["state"]) == "done" and str(s["picked"]) != "" and str(s["picked"]) != "rest"

# ============================================================ the cards
static func _rng(season: Dictionary, salt: int) -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.seed = hash([int(season["seed"]), int(season.get("no", 1)), int(season["week"]), 9137, salt])
	return r

static func _seen(season: Dictionary) -> Dictionary:
	var st: Dictionary = season["world"]["story"]
	if not st.has("wk_seen"):
		st["wk_seen"] = {}
	return st["wk_seen"]

## ids of the events that may be offered now
static func candidates(season: Dictionary) -> Array:
	var seen := _seen(season)
	var prep := is_prep(season)
	var out := []
	for id in DB.EVENTS:
		var e: Dictionary = DB.EVENTS[id]
		if bool(e.get("prep", false)) != prep and bool(e.get("prep", false)):
			continue
		if seen.has(id) and (bool(e.get("unique", false)) or int(seen[id]) == int(season.get("no", 1))):
			continue
		if not Rules.all(season, e.get("if", [])):
			continue
		out.append(str(id))
	return out

static func _weight(season: Dictionary, id: String, prep: bool) -> float:
	var e: Dictionary = DB.EVENTS[id]
	var w: float = float(RARITY_W.get(str(e.get("rarity", "common")), 70.0))
	for x in e.get("weight", []):
		if Rules.test(season, x[0]):
			w *= float(x[1])
	if prep and bool(e.get("prep", false)):
		w *= 2.0
	return w

## who proposes a card: a named person, or "" for a teammate chosen at random ("$a")
static func proposer(id: String) -> String:
	var who: String = str(DB.EVENTS[id].get("proposer", ""))
	return "" if who.begins_with("$") else who

## 2–3 cards: the "must" events first, then a weighted draw of different types, with the pity rule for rare cards.
## D38-F3: cards offered in the last RECENT weekends are left out (unless fewer than 3 others remain), and one
## named person proposes at most one card per weekend.
static func draw(season: Dictionary, rng: RandomNumberGenerator) -> Array:
	var prep := is_prep(season)
	var pool := candidates(season)
	var recent := {}
	for ids in season["world"]["story"].get("wk_recent", []):
		for id in ids:
			recent[str(id)] = true
	var fresh := []
	for id in pool:
		if not recent.has(str(id)) or bool(DB.EVENTS[id].get("must", false)):
			fresh.append(id)
	if fresh.size() >= 3:
		pool = fresh
	var cards := []
	var types := {}
	for id in pool.duplicate():
		if bool(DB.EVENTS[id].get("must", false)) and cards.size() < 2:
			cards.append(id)
			types[str(DB.EVENTS[id]["type"])] = true
			pool.erase(id)
	var want: int = 3 if rng.randf() < 0.7 else 2
	var people := {}
	for id in cards:
		if proposer(str(id)) != "":
			people[proposer(str(id))] = true
	var st: Dictionary = season["world"]["story"]
	var need_rare: bool = int(st.get("wk_pity", 0)) >= PITY
	var guard := 0
	while cards.size() < want and not pool.is_empty() and guard < 20:
		guard += 1
		var sub := []
		for id in pool.duplicate():
			if proposer(str(id)) != "" and people.has(proposer(str(id))):
				pool.erase(id)          # the same person does not ask twice in one weekend
				continue
			if not types.has(str(DB.EVENTS[id]["type"])) and (not need_rare or str(DB.EVENTS[id].get("rarity", "common")) != "common" or cards.size() >= want - 1):
				sub.append(id)
		if sub.is_empty():
			sub = pool.duplicate()          # every type is taken: repeat a type rather than offer fewer cards
		if sub.is_empty():
			break
		if need_rare and not _has_rare(cards):
			var rares := []
			for id in sub:
				if str(DB.EVENTS[id].get("rarity", "common")) != "common":
					rares.append(id)
			if not rares.is_empty():
				sub = rares
		var tot := 0.0
		for id in sub:
			tot += _weight(season, str(id), prep)
		var r: float = rng.randf() * tot
		var pick: String = str(sub[0])
		for id in sub:
			r -= _weight(season, str(id), prep)
			if r <= 0.0:
				pick = str(id)
				break
		cards.append(pick)
		types[str(DB.EVENTS[pick]["type"])] = true
		if proposer(pick) != "":
			people[proposer(pick)] = true
		pool.erase(pick)
	st["wk_pity"] = 0 if _has_rare(cards) else int(st.get("wk_pity", 0)) + 1
	var rec: Array = st.get("wk_recent", [])
	rec.append(cards.duplicate())
	while rec.size() > RECENT:
		rec.pop_front()
	st["wk_recent"] = rec
	return cards

static func _has_rare(cards: Array) -> bool:
	for id in cards:
		if str(DB.EVENTS[id].get("rarity", "common")) != "common":
			return true
	return false

## two teammates (never the protagonist) for the "$a" / "$b" of the texts
static func _mates(season: Dictionary, rng: RandomNumberGenerator) -> Array:
	var ids := []
	for pid in Rules._human_ids(season):
		if str(pid) != "hero_pc":
			ids.append(str(pid))
	if ids.is_empty():
		ids = Rules._human_ids(season).duplicate()
	var a: String = str(ids[rng.randi() % ids.size()]) if not ids.is_empty() else "hero_pc"
	ids.erase(a)
	var b: String = str(ids[rng.randi() % ids.size()]) if not ids.is_empty() else a
	return [a, b]

static func type_name(t: String) -> String:
	return {"team": "团队", "role": "角色", "social": "社交", "minigame": "小玩法", "adventure": "奇遇", "prep": "备战"}.get(t, t)

## offer the weekend: a club chat scene with the cards as choices (called by Calendar.step on a due Sunday)
static func offer(season: Dictionary) -> void:
	var Story = load("res://game/story/story.gd")
	var s := state(season)
	if str(s["state"]) != "none":
		return
	var rng := _rng(season, 1)
	var mates := _mates(season, rng)
	var cards := draw(season, rng)
	var ctx := {"$a": mates[0], "$b": mates[1]}
	var beats := [{"s": "", "t": "备战周末：季后赛之前的最后一个周日。战队群里有人在约。" if is_prep(season) else "比赛打完了，战队群里有人在约周日的安排。"}]
	var choices := []
	for id in cards:
		var e: Dictionary = DB.EVENTS[id]
		var who: String = str(e.get("proposer", ""))
		if who == "" or World.person(season["world"], who).is_empty():
			who = "$a"
		var pitch := str(Rules.voice(e.get("pitch", ""), str(ctx.get(who, who))))
		if pitch != "":
			beats.append({"s": who, "t": pitch})
		var mark: String = "★ " if str(e.get("rarity", "common")) != "common" else ""
		choices.append({"label": "【%s】%s%s" % [type_name(str(e["type"])), mark, e["title"]], "effects": [["wk_go", id]]})
	beats.append({"s": "", "t": "去哪儿？（不去的话，就在基地好好休息）"})
	choices.append({"label": "宅着休息", "past": true, "effects": [["wk_rest"]]})
	var scene := {"id": "wk_pick", "title": "星火战队群", "show": "phone", "bg": "", "cast": [], "beats": beats, "choices": choices, "auto": true,
		"burst": true}       # D38-F3: the whole chat at once, the cards right under it (no 「继续」 per line)
	s["state"] = "offered"
	s["cards"] = cards
	Story.offer(season, "wk_pick", ctx, scene)

## a card was picked / the club stays home
static func effect(season: Dictionary, kind: String, a: Array, ctx: Dictionary, rng: RandomNumberGenerator) -> String:
	var Story = load("res://game/story/story.gd")
	var s := state(season)
	var r: RandomNumberGenerator = rng if rng != null else _rng(season, 7)
	match kind:
		"wk_go":
			var id: String = str(a[1])
			s["state"] = "done"
			s["picked"] = id
			_seen(season)[id] = int(season.get("no", 1))
			var c: Dictionary = {"$a": ctx.get("$a", "hero_pc"), "$b": ctx.get("$b", "hero_pc")}
			Story.offer(season, id, c)
		"wk_rest":
			s["state"] = "done"
			s["picked"] = "rest"
			Rules.apply(season, [["t_fatigue", STAY_HOME_FATIGUE]], ctx, r)
			return "周末：全队待在基地休息。"
		"minigame":
			return exhibition(season, str(a[2]) if a.size() > 2 else "serious", ctx, r)
		"stream_next":
			return stream_next(season, ctx, r)
	return ""

# ============================================================ 商业表演赛
## an instant BO3 against a local club (the club plays like an AI club: its draft, its best lineup). Pays 800–1500 and
## fame; the heroes that were played gain proficiency; casual mode = less pay, less fatigue, more fun.
static func exhibition(season: Dictionary, mode: String, ctx: Dictionary, rng: RandomNumberGenerator) -> String:
	var w: Dictionary = season["world"]
	var h: String = str(season["human"])
	var Season = load("res://game/league/season.gd")
	var lg: String = Season.human_league(season)
	var opps := []
	for t in w["teams"]:
		if str(t["id"]) != h and str(t.get("league", "")) == lg and not (t["players"] as Array).is_empty():
			opps.append(str(t["id"]))
	if opps.is_empty():
		return ""
	var opp: String = str(opps[rng.randi() % opps.size()])
	var s := Series.create("wk_exh_%d_%d" % [int(season.get("no", 1)), int(season["week"])], h, opp, "exhibition", int(season["week"]))
	Series.quick_play(s, season, rng)
	var won: bool = str(s["winner"]) == h
	var mine: int = int(s["score"][0]) if str(s["a"]) == h else int(s["score"][1])
	var theirs: int = int(s["score"][1]) if str(s["a"]) == h else int(s["score"][0])
	var serious: bool = mode != "casual"
	var pay: int = rng.randi_range(800, 1500) if serious else rng.randi_range(500, 900)
	if not won:
		pay = int(pay * 0.6)
	Finance.book(season, pay, "商业表演赛")
	var fame: int = 3 if won else 1
	var tf: float = 10.0 if serious else 4.0
	for pid in Rules._human_ids(season):
		var p: Dictionary = w["players"][pid]
		p["fame"] = clampi(int(p.get("fame", 0)) + fame, 0, 100)
		p["fatigue"] = clampf(float(p.get("fatigue", 0.0)) + tf, 0.0, 100.0)
		if not serious:
			p["sat"] = clampf(float(p.get("sat", 70.0)) + 3.0, 0.0, 100.0)
	var gained := {}
	for m in s["maps"]:
		for pid in m["players"]:
			var rec: Dictionary = m["players"][pid]
			if int(rec.get("side", -1)) == (0 if str(s["a"]) == h else 1) and w["players"].has(pid):
				var hid: String = str(rec["hero"])
				var key := "%s|%s" % [pid, hid]
				if not gained.has(key):
					gained[key] = true
					var pp: Dictionary = w["players"][pid]
					pp["prof"][hid] = clampf(float(pp["prof"].get(hid, 0.0)) + (3.0 if not serious else 2.0), 0.0, 100.0)
	var opp_name: String = str(World.team(w, opp)["name"])
	var text: String = "表演赛 %s %d:%d %s。%s 奖金 %d，全队人气 +%d。" % [str(World.team(w, h)["name"]), mine, theirs, opp_name,
		"赢下了比赛！" if won else "输得不算难看。", pay, fame]
	ctx["game"] = text
	return text

# ============================================================ 直播：三轮弹幕
## questions of the danmu: {"q": text, "a": [[answer, score]...]}; 2 = hit, 1 = fine, 0 = a flop
const DANMU := [
	{"q": "「主播第一次直播？紧张吗？」", "a": [["「有点！但上场打游戏的时候就不紧张了。」", 2], ["「还行，你们别吓我。」", 1], ["「关你什么事。」", 0]]},
	{"q": "「这个赛季你们打进季后赛吗？」", "a": [["「不好说，但我们每一场都会拼尽全力。」", 2], ["「当然，我们是最强的！」", 0], ["「我们会尽力。」", 1]]},
	{"q": "「听说你们大熊是送外卖出身的？」", "a": [["「他现在是我们最稳的人。」", 2], ["「别瞎传啊。」", 1], ["「对，还送过你家。」", 0]]},
	{"q": "「网吧老板是不是你们教练？他人呢？」", "a": [["「周叔在后面偷听呢，别回头。」", 2], ["「他在睡觉。」", 1], ["「不关你事。」", 0]]},
	{"q": "「队友里谁最菜？」", "a": [["「每个人都有自己没打好的时候，我也一样。」", 2], ["「哈哈，这个不能说。」", 1], ["「某个辅助。」", 0]]},
	{"q": "「Zero 是不是比你们强很多？」", "a": [["「现在是。但明年见。」", 2], ["「他确实很强。」", 1], ["「他也就那样。」", 0]]},
	{"q": "「求带！能和主播排位吗？」", "a": [["「可以，不过我这边有训练，等下场比赛之后吧。」", 2], ["「今天不行。」", 1], ["「不带，菜。」", 0]]},
	{"q": "「你们队的钱够不够？有没有赞助商？」", "a": [["「靠大家支持，这次直播就是在拉赞助。」", 2], ["「正在谈。」", 1], ["「没钱，别问。」", 0]]},
]

## the next danmu round as a scene (or the end of the stream after the last round)
static func stream_next(season: Dictionary, ctx: Dictionary, rng: RandomNumberGenerator) -> String:
	var Story = load("res://game/story/story.gd")
	var st: Dictionary = season["world"]["story"]
	if not st.has("counters"):
		st["counters"] = {}
	var round_i: int = int(ctx.get("round", 0))
	if round_i == 0:
		st["counters"]["stream_score"] = 0
		var order := range(DANMU.size())
		for i in range(order.size() - 1, 0, -1):
			var j: int = rng.randi() % (i + 1)
			var tmp = order[i]
			order[i] = order[j]
			order[j] = tmp
		ctx["qs"] = order.slice(0, STREAM_ROUNDS)
	if round_i >= STREAM_ROUNDS:
		return stream_end(season, ctx, rng)
	var qd: Dictionary = DANMU[int((ctx["qs"] as Array)[round_i])]
	var choices := []
	for ans in qd["a"]:
		choices.append({"label": str(ans[0]), "effects": [["count", "stream_score", int(ans[1])], ["stream_next"]],
			"reply": []})
	var beats := [{"s": "", "t": "第 %d / %d 轮弹幕" % [round_i + 1, STREAM_ROUNDS]}, {"s": "", "t": str(qd["q"])}]
	var scene := {"id": "wk_stream_round", "title": "直播间", "show": "phone", "bg": "", "cast": [], "beats": beats, "choices": choices, "auto": true}
	var c: Dictionary = {"round": round_i + 1, "qs": ctx["qs"]}
	Story.offer(season, "wk_stream_round", c, scene)
	return ""

## the stream is over: money, fame and a headline from the score (0..6)
static func stream_end(season: Dictionary, ctx: Dictionary, rng: RandomNumberGenerator) -> String:
	var st: Dictionary = season["world"]["story"]
	var sc: int = int(st["counters"].get("stream_score", 0))
	var w: Dictionary = season["world"]
	var tips: int = 0
	var line := ""
	if sc >= 5:
		tips = rng.randi_range(500, 900)
		Rules.apply(season, [["t_fame", 4], ["t_sat", 3]], ctx, rng)
		line = "直播大获成功！弹幕刷屏，打赏 %d，人气 +4。" % tips
	elif sc >= 3:
		tips = rng.randi_range(200, 450)
		Rules.apply(season, [["t_fame", 2]], ctx, rng)
		line = "直播平稳结束，打赏 %d，人气 +2。" % tips
	else:
		Rules.apply(season, [["t_fame", -2], ["news", "星火的直播间里有人截图嘲讽主播的回答，一度冲上论坛热帖。"]], ctx, rng)
		line = "弹幕有点失控，被截图嘲讽了，人气 -2。"
	if tips > 0:
		Finance.book(season, tips, "直播打赏")
	Rules.apply(season, [["t_fatigue", 6]], ctx, rng)
	var Story = load("res://game/story/story.gd")
	var beats := [{"s": "", "t": line}]
	var scene := {"id": "wk_stream_end", "title": "下播", "show": "phone", "bg": "", "cast": [], "beats": beats, "choices": [], "auto": true}
	Story.offer(season, "wk_stream_end", {}, scene)
	return line
