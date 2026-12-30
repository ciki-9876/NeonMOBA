extends RefCounted
## 一个软件：自己记住开着哪一页、搜了什么；lg.draw_app(id) 时把整个窗口内容重排一遍（滚动位置由 lg 保管）。
const AK := preload("res://ui/apps/ak.gd")
const Tab := preload("res://ui/apps/tab.gd")
const World = preload("res://game/league/world.gd")
const Season = preload("res://game/league/season.gd")
const Series = preload("res://game/league/series.gd")
const Stories = preload("res://game/league/stories.gd")
const Calendar = preload("res://game/league/calendar.gd")
const Desk = preload("res://game/league/desk.gd")
const Finance = preload("res://game/league/finance.gd")
const Market = preload("res://game/league/market.gd")
const Coach = preload("res://game/league/coach.gd")
const Growth = preload("res://game/league/growth.gd")
const Goals = preload("res://game/league/goals.gd")
const Profiles = preload("res://game/profiles.gd")
const HeroesDB = preload("res://heroes_db.gd")
const Pages = preload("res://ui/pages.gd")
var lg                            # ui/league_ui.gd
var id := ""
var page := ""
var acc := Tok.CYAN
var wide := 1000.0                # the width of the window's page now

var s: Dictionary:
	get: return lg.season
var w: Dictionary:
	get: return lg.season["world"]
var us: String:
	get: return str(lg.season["human"])

func build(_into: Control) -> void:
	pass

func go(p: String) -> void:
	page = p

func fresh() -> void:
	pass

func redraw() -> void:
	lg.draw_app(id)

func set_page(p: String) -> void:
	page = p
	redraw()

# ------------------------------------------------------------ data every app asks for
func pl(pid: String) -> Dictionary:
	return w["players"].get(pid, w["staff"].get(pid, {}))

func tm(tid: String) -> Dictionary:
	var t := World.team(w, tid)
	if t.is_empty() and s.has("worlds"):
		return {"id": tid, "name": str(s["worlds"]["names"].get(tid, tid)), "players": []}
	return t

func my_ids() -> Array:
	return World.team(w, us)["players"]

func all_teams() -> Array:
	var out := []
	for lx in Season.LEAGUES:
		for tid in s["leagues"][lx]["teams"]:
			out.append(str(tid))
	if not out.has(us):
		out.append(us)
	out.sort_custom(func(a, b): return Stories.team_rating(s, a) > Stories.team_rating(s, b))
	return out

func standing(tid: String) -> Dictionary:
	for lx in Season.LEAGUES:
		var i := 1
		for r in Season.standings(s, lx):
			if str(r["id"]) == tid:
				var o: Dictionary = r.duplicate()
				o["rank"] = i
				o["league"] = lx
				return o
			i += 1
	return {}

## every series of a team that has been played, newest first
func played(tid := "", n := 99) -> Array:
	var out := []
	var d: Array = s["done"]
	for i in range(d.size() - 1, -1, -1):
		if tid == "" or str(d[i]["a"]) == tid or str(d[i]["b"]) == tid:
			out.append(d[i])
			if out.size() >= n:
				break
	return out

func other(x: Dictionary, tid: String) -> String:
	return str(x["b"]) if str(x["a"]) == tid else str(x["a"])

## the score seen from one side: [mine, theirs]
func score_for(x: Dictionary, tid: String) -> Array:
	var a: bool = str(x["a"]) == tid
	return [int(x["score"][0 if a else 1]), int(x["score"][1 if a else 0])]

func week_name(x: Dictionary) -> String:
	var k: String = str({"semi": "半决赛", "final": "决赛", "third": "三四名", "promo": "附加赛", "group": "小组赛"}.get(str(x["kind"]), ""))
	if str(x.get("league", "")) == "cup" or str(x["kind"]) == "cup":
		return "联赛杯"
	return k if k != "" else "第 %d 周" % (int(x["week"]) + 1)

func my_next() -> Dictionary:
	var hs: Dictionary = Season.human_series(s)
	return hs if not hs.is_empty() and not Series.done(hs) else {}

func match_date() -> String:
	return str(Calendar.date(s, Calendar.week_index(s), Calendar.MATCH_DAY)["text"])

func rel_with(pid: String) -> int:
	return int(World.rel(w, "hero_pc", pid))

## a match between two clubs on one line: name crest  2 : 0  crest name, and what is small on the right (a round, BO3)
func match_line(parent: Node, x: Dictionary, cb: Callable = Callable(), h := 40.0, note := "") -> HBoxContainer:
	var row := AK.line(parent, cb, h, false, null, 8, 8)
	if note != "" and (str(x["a"]) == us or str(x["b"]) == us):
		(AK.box_of(row).get_theme_stylebox("panel") as StyleBoxFlat).bg_color = AK.a(acc, 0.14)
	if note != "":
		var g := Control.new()             # as wide as the words on the right: the score stays in the middle
		g.custom_minimum_size.x = 44
		row.add_child(g)
	var done: bool = Series.done(x)
	for side in 2:
		var tid := Series.tid(x, side)
		var win: bool = done and str(x["winner"]) == tid
		var col = Tok.T1 if win or not done else Tok.T3
		if side == 0:
			AK.t(row, lg._tname(tid), 14, col, AK.R, 0.0, true)
			AK.crest(row, tm(tid), 24)
			var mid := "%d : %d" % [int(x["score"][0]), int(x["score"][1])] if done or not (x["maps"] as Array).is_empty() else "vs"
			AK.b(row, mid, 14, Tok.T1 if done else Tok.T3, AK.C, 44)
		else:
			AK.crest(row, tm(tid), 24)
			AK.t(row, lg._tname(tid), 14, col, AK.L, 0.0, true)
	if note != "":
		AK.t(row, note, 12, Tok.T2 if str(x["a"]) == us or str(x["b"]) == us else Tok.T3, AK.R, 44)
	return row

## matches side by side, one card per league (cups: one card)
func match_groups(m: Node, list: Array, cb: bool, h := 38.0) -> void:
	var by := {}
	for x in list:
		var k: String = str(World.LEAGUE_NAMES.get(str(x.get("league", "")), week_name(x)))
		if not by.has(k):
			by[k] = []
		by[k].append(x)
	var row: Node = AK.hb(m, 14) if by.size() > 1 and wide >= 860.0 else AK.vb(m, 10)
	var ks: Array = by.keys()
	ks.sort_custom(func(a, b): return str(a) == str(World.LEAGUE_NAMES["pro"]) and str(b) != str(a))
	for k in ks:
		var c := AK.card(row, 8, 2)
		AK.box_of(c).size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		var hd := AK.hb(c, 8)
		hd.custom_minimum_size.y = 26
		AK.gl(hd, "cup", 14, AK.ink(acc, 0.2))
		AK.t(hd, k, 14, Tok.T2, AK.L, 0.0, true)
		for x in by[k]:
			match_line(c, x, lg._open_series.bind(x) if cb and Series.done(x) else Callable(), h, "BO%d" % int(x.get("best_of", 3)))

## players and clubs whose name holds the words
func find(q: String, n := 8) -> Dictionary:
	var out := {"players": [], "teams": []}
	var x := q.strip_edges().to_lower()
	if x == "":
		return out
	for tid in all_teams():
		if str(tm(tid)["name"]).to_lower().contains(x) or str(tm(tid).get("short", "")).to_lower().contains(x):
			out["teams"].append(tid)
	for pid in w["players"]:
		var p: Dictionary = w["players"][pid]
		if not bool(p.get("retired", false)) and (str(p["name"]).to_lower().contains(x) or str(p.get("real", "")).to_lower().contains(x)):
			out["players"].append(str(pid))
	out["players"].sort_custom(func(a, b): return World.rating(w["players"][a]) > World.rating(w["players"][b]))
	out["players"] = out["players"].slice(0, n)
	return out
