extends RefCounted
## Club money (M3 经营 v1). Only the human club keeps books; AI clubs have a transfer budget (game/league/market.gd).
## world["club"] = {"money", "ledger": [{"t": "S1W3", "text", "amt"}], "crisis": weeks in the red, "bankrupt": bool,
##                  "loans": [{"name", "left", "per"}], "staff_pay": {staff id: pay tier}}
## Every stage (a week, a playoff round, the promotion series) is one pay day. Design: docs/design/经营与养成设计.md 第六节.
const World = preload("res://game/league/world.gd")

const START_MONEY := 15000
const PAY := {"low": 300, "mid": 900, "high": 2200, "top": 4500}    # weekly wage of a pay tier
const UPKEEP := 600                                                # rent, power, travel
const SPONSOR := {"sec": 3000, "pro": 7000}                        # weekly sponsor income by league
const FAME_SPONSOR := 20                                           # + per point of the roster's average fame
const SERIES_WIN := {"sec": 1200, "pro": 2500, "promo": 3000, "city": 400}       # prize for winning a series
const PLAYOFF_WIN := {"sec": 1500, "pro": 5000, "city": 800}
const SEASON_PRIZE := {"sec": [8000, 4000], "pro": [30000, 15000]} # champion, runner-up
const PROMOTION_BONUS := 10000
const CRISIS_WEEKS := 4                                            # pay days in the red before bankruptcy
const LEDGER_KEEP := 60

static func club(world: Dictionary) -> Dictionary:
	if not world.has("club") or (world["club"] as Dictionary).is_empty():
		world["club"] = {"money": START_MONEY, "ledger": [], "crisis": 0, "bankrupt": false, "loans": [], "staff_pay": {}}
	return world["club"]

static func money(world: Dictionary) -> int:
	return int(club(world)["money"])

static func _tag(season: Dictionary) -> String:
	var Story = load("res://game/story/story.gd")
	return Story.when_tag(season)

## book an amount (positive = income) with a line for the ledger
static func book(season: Dictionary, amt: int, text: String) -> void:
	var c := club(season["world"])
	c["money"] = int(c["money"]) + amt
	var Cal = load("res://game/league/calendar.gd")
	var wk: int = Cal.week_index(season)
	var dt: Dictionary = Cal.date(season, wk, mini(Cal.day(season), Cal.FREE_DAY))
	c["ledger"].append({"t": _tag(season), "text": text, "amt": amt, "d": "%d月%d日" % [int(dt["m"]), int(dt["d"])], "wk": wk})
	while (c["ledger"] as Array).size() > LEDGER_KEEP:
		c["ledger"].pop_front()

# ============================================================ the weekly books
## {"income": [[text, amt]], "costs": [[text, amt]], "net"} of one pay day for the human club
static func weekly_sheet(season: Dictionary) -> Dictionary:
	var w: Dictionary = season["world"]
	var h: String = str(season.get("human", ""))
	var inc := []
	var cost := []
	if h == "":
		return {"income": inc, "costs": cost, "net": 0}
	var t := World.team(w, h)
	var lg: String = str(t.get("league", "sec"))
	var fame := 0.0
	for pid in t["players"]:
		fame += float(w["players"][pid].get("fame", 0))
	fame /= maxf(1.0, float((t["players"] as Array).size()))
	inc.append(["赞助（%s）" % World.LEAGUE_NAMES.get(lg, lg), int(SPONSOR.get(lg, 1500))])
	if int(fame * FAME_SPONSOR) > 0:
		inc.append(["人气加成", int(fame * FAME_SPONSOR)])
	var Growth = load("res://game/league/growth.gd")
	if Growth.income(w) > 0:
		inc.append(["直播间收入", Growth.income(w)])
	for pid in t["players"]:
		var p: Dictionary = w["players"][pid]
		cost.append(["工资 · %s" % p["name"], int(PAY.get(str(p["contract"].get("pay", "low")), 400))])
	var c := club(w)
	for sid in c["staff_pay"]:
		if str(w["staff"].get(sid, {}).get("team", "")) == h:
			cost.append(["工资 · %s" % World.display_name(w, str(sid)), int(PAY.get(str(c["staff_pay"][sid]), 1200))])
	var Coach = load("res://game/league/coach.gd")
	cost.append(["场地与日常开销", int(UPKEEP * Coach.cost_mult(w, h))])
	if Growth.upkeep(w) > 0:
		cost.append(["基地维护", Growth.upkeep(w)])
	for l in c["loans"]:
		cost.append(["还款 · %s" % l["name"], mini(int(l["per"]), int(l["left"]))])
	var net := 0
	for x in inc:
		net += int(x[1])
	for x in cost:
		net -= int(x[1])
	return {"income": inc, "costs": cost, "net": net}

## a pay day (called by Season.advance at the end of every stage). Returns news lines.
static func pay_day(season: Dictionary) -> Array:
	var w: Dictionary = season["world"]
	var c := club(w)
	if str(season.get("human", "")) == "" or bool(c["bankrupt"]):
		return []
	var sh := weekly_sheet(season)
	var inc := 0
	var wages := 0
	var other := 0
	for x in sh["income"]:
		inc += int(x[1])
	for x in sh["costs"]:
		if str(x[0]).begins_with("工资"):
			wages += int(x[1])
		else:
			other += int(x[1])
	book(season, inc, "赞助收入")
	book(season, -wages, "工资")
	book(season, -other, "开销与还款")
	for l in c["loans"]:
		l["left"] = maxi(0, int(l["left"]) - int(l["per"]))
	c["loans"] = (c["loans"] as Array).filter(func(l): return int(l["left"]) > 0)
	return check_crisis(season)

## in the red: a crisis starts (rescue options arrive as a choice event); too long in the red = bankruptcy
static func check_crisis(season: Dictionary) -> Array:
	var c := club(season["world"])
	if int(c["money"]) >= 0:
		c["crisis"] = 0
		return []
	c["crisis"] = int(c["crisis"]) + 1
	if int(c["crisis"]) == 1:
		var Story = load("res://game/story/story.gd")
		Story.raise(season, "fin_crisis", {"$p": "hero_pc"})
		return ["俱乐部账户已经透支，再撑 %d 周发不出工资就要破产。" % (CRISIS_WEEKS - 1)]
	if int(c["crisis"]) >= CRISIS_WEEKS:
		c["bankrupt"] = true
		return ["星火发不出工资，宣告破产。"]
	return ["账户仍然透支（第 %d 周）。" % int(c["crisis"])]

static func bankrupt(world: Dictionary) -> bool:
	return bool(club(world)["bankrupt"])

# ============================================================ prizes
## a finished series (Season.finish_series): prize money when the human club wins it
static func on_series(season: Dictionary, s: Dictionary) -> void:
	var h: String = str(season.get("human", ""))
	if h == "" or str(s.get("winner", "")) != h:
		return
	var lg: String = str(s.get("league", "sec"))
	var amt: int = int(PLAYOFF_WIN.get(lg, 1500)) if str(s["kind"]) in ["semi", "final"] else int(SERIES_WIN.get(lg, 800))
	book(season, amt, "系列赛奖金")

## the season is over (phase "done"): placing prizes and the promotion bonus
static func on_season_end(season: Dictionary) -> void:
	var h: String = str(season.get("human", ""))
	if h == "":
		return
	for lg in SEASON_PRIZE:
		var L: Dictionary = season["leagues"][lg]
		if str(L.get("champion", "")) == h:
			book(season, int(SEASON_PRIZE[lg][0]), "%s冠军奖金" % World.LEAGUE_NAMES[lg])
		elif str(L.get("runner", "")) == h:
			book(season, int(SEASON_PRIZE[lg][1]), "%s亚军奖金" % World.LEAGUE_NAMES[lg])
	if (season.get("moves", {}).get("up", []) as Array).has(h):
		book(season, PROMOTION_BONUS, "升级奖金")
