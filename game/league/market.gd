extends RefCounted
## Transfers and contracts (M3 转会与合同 v1): market value, free agents, offers, the player's willingness (性格决定),
## selling and releasing, renewals, transfer windows, hiring a coach, AI clubs filling and improving their rosters.
## Design: docs/design/经营与养成设计.md 第七节.
const World = preload("res://game/league/world.gd")
const Cast = preload("res://game/league/cast_db.gd")
const Finance = preload("res://game/league/finance.gd")

const WINDOW_WEEKS := [1, 3, 4]                 # regular-season weeks (1-based) with an open window; plus the off-season
const AI_BUDGET := {"pro": {1: 60000, 2: 35000, 3: 20000}, "sec": 12000}
const WILL_LABELS := [[65.0, "很想来"], [45.0, "考虑"], [-999.0, "不愿意"]]
const ACCEPT := 45.0                            # willingness needed to accept

# ============================================================ value and demands
## market value (身价): level, age, room to grow, fame
static func value(p: Dictionary) -> int:
	var r: float = World.rating(p)
	var v: float = 1000.0 * pow(1.5, r - 9.0)
	var age: int = int(p.get("age", 22))
	if age <= 22:
		v *= 1.0 + 0.08 * maxf(0.0, float(p.get("pot", r)) - r)
	elif age >= 27:
		v *= maxf(0.4, 1.0 - 0.1 * float(age - 26))
	v *= 1.0 + float(p.get("fame", 0)) / 100.0
	return int(round(v / 100.0) * 100)

## the pay tier a player asks for: his level and fame; greedy players never take less than now
static func demand(p: Dictionary) -> String:
	var want: String = World.pay_for_rating(World.rating(p) + float(p.get("fame", 0)) / 40.0)
	if int(p["persona"].get("greed", 5)) >= 7:
		var cur: String = str(p["contract"].get("pay", "low"))
		if World.PAY_TIERS.find(cur) > World.PAY_TIERS.find(want):
			want = cur
	return want

## what his club wants for him (free agents: nothing)
static func asking_price(world: Dictionary, pid: String) -> int:
	var p: Dictionary = world["players"][pid]
	var tid: String = str(p["team"])
	if tid == "":
		return 0
	var years: int = maxi(1, int(p["contract"].get("years", 1)))
	var mult := 0.8 + 0.25 * float(years)
	var left: Array = World.team(world, tid)["players"].duplicate()
	left.erase(pid)
	if World._roster_strength(world, left) < World._roster_strength(world, World.team(world, tid)["players"]) - 1.5:
		mult *= 1.3                              # a starter they cannot replace
	return int(round(float(value(p)) * mult / 100.0) * 100)

## a free agent's signing bonus
static func signing_fee(p: Dictionary) -> int:
	return int(round(float(value(p)) * 0.3 / 100.0) * 100)

# ============================================================ willingness
## how much a player wants to join club tid at pay tier (0..100). ambition: league and table position; greed: pay;
## loyalty: ties to his current club; social: friends in the new club; pride: being a starter
static func willingness(season: Dictionary, pid: String, tid: String, pay := "") -> float:
	var w: Dictionary = season["world"]
	var p: Dictionary = w["players"][pid]
	var per: Dictionary = p["persona"]
	var t := World.team(w, tid)
	if pay == "":
		pay = demand(p)
	var cur: String = str(p["team"])
	var score := 50.0
	# ambition: a better league and a better club
	var lg_new: int = 1 if str(t["league"]) == "pro" else 0
	var lg_old: int = (1 if str(World.team(w, cur).get("league", "")) == "pro" else 0) if cur != "" else 0
	var amb: float = float(per.get("ambition", 5))
	score += (amb - 3.0) * 4.0 * float(lg_new - lg_old)
	var Rules = load("res://game/story/rules.gd")
	var rk: int = Rules.rank_of(season, tid)
	score += (amb / 10.0) * clampf(5.0 - float(rk), -4.0, 4.0) * 2.0
	# greed: pay compared with what he gets now (free agents compare with what they ask)
	var base: String = str(p["contract"].get("pay", "low")) if cur != "" else demand(p)
	score += float(per.get("greed", 5)) * 2.0 * float(World.PAY_TIERS.find(pay) - World.PAY_TIERS.find(base))
	if World.PAY_TIERS.find(pay) < World.PAY_TIERS.find(demand(p)):
		score -= 25.0
	# loyalty: weeks with the current club and friends there, scaled by how happy he is
	if cur != "":
		var ties := 0.0
		for q in World.team(w, cur)["players"]:
			if q != pid:
				ties += maxf(0.0, World.rel(w, pid, str(q)))
		var stay: float = float(per.get("loyalty", 5)) * (1.0 + float(p.get("wt", 0)) / 10.0 + ties / 60.0)
		score -= stay * clampf(float(p.get("sat", 70.0)) / 70.0, 0.3, 1.4) * 1.5
		score += (60.0 - float(p.get("sat", 70.0))) * 0.4
	# social: people he likes in the new club
	var friends := 0.0
	for q in t["players"]:
		friends += World.rel(w, pid, str(q))
	score += float(per.get("social", 5)) * friends / 60.0
	# pride: would he start? (the best of his role)
	var starter := true
	for q in t["players"]:
		var o: Dictionary = w["players"][q]
		if str(o["role"]) == str(p["role"]) and World.rating(o) > World.rating(p) + 0.3:
			starter = false
	if not starter:
		score -= float(per.get("pride", 5)) * 3.0
	return clampf(score, 0.0, 100.0)

static func will_label(v: float) -> String:
	for x in WILL_LABELS:
		if v >= float(x[0]):
			return str(x[1])
	return ""

# ============================================================ windows
static func window_open(season: Dictionary) -> bool:
	if str(season["phase"]) == "done":
		return true
	return str(season["phase"]) == "regular" and WINDOW_WEEKS.has(int(season["week"]) + 1)

static func window_text(season: Dictionary) -> String:
	if window_open(season):
		return "转会窗口开放中" if str(season["phase"]) == "done" else "转会窗口开放（第 %d 周）" % (int(season["week"]) + 1)
	return "转会窗口关闭（开放时间：休赛期、第 1 周、第 3～4 周）"

# ============================================================ the human club's moves
## make an offer. offer = {"pid", "fee", "pay", "years"}. Returns {"ok": bool, "why": text}
static func offer(season: Dictionary, o: Dictionary) -> Dictionary:
	var w: Dictionary = season["world"]
	var h: String = str(season["human"])
	var pid: String = str(o["pid"])
	var p: Dictionary = w["players"].get(pid, {})
	if p.is_empty() or bool(p.get("retired", false)):
		return {"ok": false, "why": "这名选手已经不在圈内了。"}
	if not window_open(season):
		return {"ok": false, "why": "转会窗口没有开放。"}
	if str(p["team"]) == h:
		return {"ok": false, "why": "他已经是我们的人了。"}
	if (World.team(w, h)["players"] as Array).size() >= World.ROSTER:
		return {"ok": false, "why": "阵容已满（%d 人）。先出售或解约一名选手。" % World.ROSTER}
	var fee: int = int(o.get("fee", 0))
	var ask: int = asking_price(w, pid) if str(p["team"]) != "" else signing_fee(p)
	if fee > Finance.money(w):
		return {"ok": false, "why": "账上的钱不够。"}
	if fee < ask:
		var who: String = World.team(w, str(p["team"]))["name"] if str(p["team"]) != "" else str(p["name"])
		return {"ok": false, "why": "%s 要价 %d，我们只出了 %d。" % [who, ask, fee]}
	var will := willingness(season, pid, h, str(o.get("pay", demand(p))))
	if will < ACCEPT:
		return {"ok": false, "why": "%s 不愿意来（意愿 %d）。" % [p["name"], int(will)]}
	var old: String = str(p["team"])
	World.move_player(w, pid, h)
	p["contract"] = {"years": clampi(int(o.get("years", 2)), 1, 3), "pay": str(o.get("pay", demand(p)))}
	p["sat"] = clampf(maxf(float(p.get("sat", 70.0)), 60.0 + (will - 50.0) * 0.5), 0.0, 100.0)
	if fee > 0:
		Finance.book(season, -fee, ("转会费 · %s" % p["name"]) if old != "" else ("签字费 · %s" % p["name"]))
	if old != "":
		var t := World.team(w, old)
		t["budget"] = budget(w, old) + fee
		_refill(season, old)
	var Stories = load("res://game/league/stories.gd")
	Stories.add(season, "%s 加盟%s。" % [p["name"], World.team(w, h)["name"]], "story")
	return {"ok": true, "why": "%s 签约成功！" % p["name"]}

## sell a player of the human club to the AI club that wants him most and can pay. Returns {"ok", "why"}
static func sell(season: Dictionary, pid: String) -> Dictionary:
	var w: Dictionary = season["world"]
	var p: Dictionary = w["players"][pid]
	if pid == Cast.PROTAGONIST:
		return {"ok": false, "why": "你不能把自己卖掉。"}
	if (World.team(w, str(season["human"]))["players"] as Array).size() <= 3:
		return {"ok": false, "why": "至少要留 3 名选手才能上场。"}
	if not window_open(season):
		return {"ok": false, "why": "转会窗口没有开放。"}
	var best := buyer(season, pid)
	if best.is_empty():
		return {"ok": false, "why": "没有俱乐部愿意出价。"}
	var tid: String = str(best["tid"])
	var fee: int = int(best["fee"])
	World.move_player(w, pid, tid)
	p["contract"] = {"years": 2, "pay": demand(p)}
	World.team(w, tid)["budget"] = budget(w, tid) - fee
	Finance.book(season, fee, "出售 · %s" % p["name"])
	_refill(season, tid)
	var Stories = load("res://game/league/stories.gd")
	Stories.add(season, "%s 以 %d 的转会费加盟%s。" % [p["name"], fee, World.team(w, tid)["name"]], "story")
	return {"ok": true, "why": "%s 以 %d 卖给了%s。" % [p["name"], fee, World.team(w, tid)["name"]]}

## the best AI bid for a player: {"tid", "fee"} or {}
static func buyer(season: Dictionary, pid: String) -> Dictionary:
	var w: Dictionary = season["world"]
	var p: Dictionary = w["players"][pid]
	var fee: int = int(round(float(value(p)) * 0.9 / 100.0) * 100)
	var best := {}
	var best_gain := 0.3
	for t in w["teams"]:
		if bool(t.get("human", false)) or str(t.get("league", "")) == "intl" or budget(w, str(t["id"])) < fee:
			continue
		var ids: Array = t["players"]
		var gain: float = World._roster_strength(w, _with(ids, pid, w)) - World._roster_strength(w, ids)
		if gain > best_gain and willingness(season, pid, str(t["id"])) >= 35.0:
			best_gain = gain
			best = {"tid": str(t["id"]), "fee": fee}
	return best

## the roster a club would have after signing pid (when full, the least useful player goes)
static func _with(ids: Array, pid: String, w: Dictionary) -> Array:
	var out: Array = ids.duplicate()
	if out.size() < World.ROSTER:
		out.append(pid)
		return out
	var best: Array = out
	var bv := -1e9
	for q in ids:
		var t: Array = ids.duplicate()
		t.erase(q)
		t.append(pid)
		var v: float = World._roster_strength(w, t)
		if v > bv:
			bv = v
			best = t
	return best

## release a player (解约): pay what is left of his contract (4 pay days per remaining year)
static func release_cost(p: Dictionary) -> int:
	return int(Finance.PAY.get(str(p["contract"].get("pay", "low")), 400)) * 4 * maxi(1, int(p["contract"].get("years", 1)))

static func release(season: Dictionary, pid: String) -> Dictionary:
	var w: Dictionary = season["world"]
	var p: Dictionary = w["players"][pid]
	if pid == Cast.PROTAGONIST:
		return {"ok": false, "why": "你不能和自己解约。"}
	if (World.team(w, str(season["human"]))["players"] as Array).size() <= 3:
		return {"ok": false, "why": "至少要留 3 名选手才能上场。"}
	var cost := release_cost(p)
	World.move_player(w, pid, "")
	Finance.book(season, -cost, "解约补偿 · %s" % p["name"])
	for q in World.team(w, str(season["human"]))["players"]:
		var o: Dictionary = w["players"][q]
		o["sat"] = clampf(float(o.get("sat", 70.0)) - 0.3 * maxf(0.0, World.rel(w, str(q), pid)), 0.0, 100.0)
	return {"ok": true, "why": "与 %s 解约，支付补偿 %d。" % [p["name"], cost]}

# ============================================================ renewals
## the season is over: every expiring contract of the human club becomes a talk (choice event renew_talk)
static func on_season_done(season: Dictionary) -> void:
	var w: Dictionary = season["world"]
	var h: String = str(season.get("human", ""))
	if h == "":
		return
	var Story = load("res://game/story/story.gd")
	for pid in World.team(w, h)["players"]:
		if pid == Cast.PROTAGONIST:
			continue
		if int(w["players"][pid]["contract"].get("years", 1)) <= 1:
			Story.raise(season, "renew_talk", {"$p": str(pid)})

## effect "renew" [pid, years]: sign again at his demand, unless he is too unhappy
static func renew(season: Dictionary, pid: String, years: int) -> String:
	var w: Dictionary = season["world"]
	var p: Dictionary = w["players"][pid]
	if float(p.get("sat", 70.0)) < 35.0 and int(p["persona"].get("loyalty", 5)) < 8:
		p["leaving"] = true
		return "%s 拒绝了续约，赛季结束后离队。" % p["name"]
	p["contract"]["years"] = int(p["contract"].get("years", 1)) + years
	p["contract"]["pay"] = demand(p)
	p.erase("leaving")
	return "%s 续约 %d 年。" % [p["name"], years]

# ============================================================ coaches (M4-4: game/league/coach.gd)
static func coach_available(season: Dictionary, sid: String) -> Dictionary:
	return load("res://game/league/coach.gd").available(season, sid)

static func hire_coach(season: Dictionary, sid: String) -> Dictionary:
	return load("res://game/league/coach.gd").hire(season, sid)

# ============================================================ AI clubs
static func budget(world: Dictionary, tid: String) -> int:
	var t := World.team(world, tid)
	if not t.has("budget"):
		t["budget"] = int(AI_BUDGET["pro"].get(int(t["tier"]), 20000)) if str(t["league"]) == "pro" else int(AI_BUDGET["sec"])
	return int(t["budget"])

## off-season: AI clubs get their new budget and sign free agents who make them stronger (core characters move only
## through their own story). Returns news lines.
static func ai_offseason(world: Dictionary, rng: RandomNumberGenerator) -> Array:
	var news := []
	for t in world["teams"]:
		if bool(t.get("human", false)):
			continue
		t.erase("budget")
		var tid: String = str(t["id"])
		var best := ""
		var best_gain := 0.8
		for q in world["free"]:
			var fp: Dictionary = world["players"][q]
			if bool(fp.get("retired", false)) or str(fp.get("cast", "")) == "core" or signing_fee(fp) > budget(world, tid):
				continue
			var gain: float = World._roster_strength(world, _with(t["players"], str(q), world)) - World._roster_strength(world, t["players"])
			gain += rng.randf() * 0.2
			if gain > best_gain:
				best_gain = gain
				best = str(q)
		if best != "":
			var fp2: Dictionary = world["players"][best]
			var out: String = World.move_player(world, best, tid)
			fp2["contract"] = {"years": 1 + rng.randi() % 2, "pay": demand(fp2)}
			t["budget"] = budget(world, tid) - signing_fee(fp2)
			var line := "%s 签下自由球员 %s" % [t["name"], fp2["name"]]
			if out != "":
				line += "，%s 离队" % world["players"][out]["name"]
			news.append(line + "。")
	return news

static func _refill(season: Dictionary, tid: String) -> void:
	var r := RandomNumberGenerator.new()
	r.seed = hash([int(season["seed"]), int(season.get("no", 1)), tid, (season["world"]["free"] as Array).size()])
	World.fix_roster(season["world"], tid, r)

# ============================================================ lists for the market page
## free agents worth showing: [{"pid", "value", "fee", "will", "label", "pay"}], best first
static func free_agents(season: Dictionary, limit := 24) -> Array:
	var w: Dictionary = season["world"]
	var h: String = str(season["human"])
	var out := []
	for pid in w["free"]:
		var p: Dictionary = w["players"][pid]
		if bool(p.get("retired", false)):
			continue
		var wl := willingness(season, str(pid), h)
		out.append({"pid": str(pid), "value": value(p), "fee": signing_fee(p), "will": wl, "label": will_label(wl), "pay": demand(p)})
	out.sort_custom(func(a, b): return int(a["value"]) > int(b["value"]))
	return out.slice(0, limit)

## players of other clubs: [{"pid", "tid", "value", "fee" (asking price), "will", "label", "pay"}]
static func targets(season: Dictionary, league := "") -> Array:
	var w: Dictionary = season["world"]
	var h: String = str(season["human"])
	var out := []
	for t in w["teams"]:
		if str(t["id"]) == h or str(t["league"]) == "intl" or (league != "" and str(t["league"]) != league):
			continue
		for pid in t["players"]:
			var p: Dictionary = w["players"][pid]
			var wl := willingness(season, str(pid), h)
			out.append({"pid": str(pid), "tid": str(t["id"]), "value": value(p), "fee": asking_price(w, str(pid)), "will": wl, "label": will_label(wl), "pay": demand(p)})
	out.sort_custom(func(a, b): return int(a["value"]) > int(b["value"]))
	return out

## three people worth a call right now: affordable, willing, and strong in one thing. [{... + "why"}]
static func recommend(season: Dictionary, n := 3) -> Array:
	var Draft = load("res://game/league/draft.gd")
	var Growth = load("res://game/league/growth.gd")
	var w: Dictionary = season["world"]
	var h: String = str(season["human"])
	var cash: int = maxi(3000, Finance.money(w))
	var mine := {}
	for pid in World.team(w, h)["players"]:
		var p: Dictionary = w["players"][pid]
		mine[str(p["role"])] = maxf(float(mine.get(str(p["role"]), 0.0)), Draft.role_value(p, str(p["role"])) + Growth.peak(p))
	var out := []
	for x in free_agents(season, 60) + targets(season):
		if float(x["will"]) < ACCEPT or int(x["fee"]) > cash:
			continue
		var q: Dictionary = w["players"][str(x["pid"])]
		var pk: float = Growth.peak(q)
		if pk <= 0.0:            # somebody with at least one real strength
			continue
		var v: float = Draft.role_value(q, str(q["role"])) + pk
		var gain: float = v - float(mine.get(str(q["role"]), 0.0))
		var ks: Array = []
		for k in Growth.DIRS[Growth.dir_of(q)]["keys"]:
			ks.append("%s %d" % [load("res://game/profiles.gd").ATTR_NAMES[k], int(q["attrs"][k])])
		x["gain"] = gain + (0.6 if bool(q.get("spec", false)) else 0.0) + 0.4 * pk
		x["why"] = "%s。%s，%s" % [str(Growth.DIRS[Growth.dir_of(q)]["line"]), "、".join(PackedStringArray(ks)),
			"现在就比我们的同位置队员强" if gain > 0.15 else ("能马上轮换" if gain > -0.8 else "值得慢慢带")]
		out.append(x)
	out.sort_custom(func(a, b): return float(a["gain"]) > float(b["gain"]))
	# one per role first
	var pick := []
	var roles := {}
	for x in out:
		var r: String = str(w["players"][str(x["pid"])]["role"])
		if not roles.has(r) and pick.size() < n:
			roles[r] = true
			pick.append(x)
	return pick
