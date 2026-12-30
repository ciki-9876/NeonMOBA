extends RefCounted
## 网咖里今天有谁、在哪、在做什么，和今天有没有一件小事。只看存档算，不画任何东西；画面在 ui/cafe/。
##   scene(season)      人物表：每人 {id, name, role, rig, col, seat | stand, anim}；座位和站位的名字见 toy/cafe/layout.gd
##   today(season)      今天的小事（一天最多一件，读档后不变）；choose(season, i) 选一项
##   bark(season, x)    搭一句话，不花次数，没有效果
## 存档：season["world"]["desk"]["cafe"] = {"key", "day", "ev", "st": 0 还没理 / 1 办完了, "who", "seen": {事件: 第几天}}
const DB := preload("res://game/league/cafe_db.gd")
const Desk := preload("res://game/league/desk.gd")
const World := preload("res://game/league/world.gd")
const Growth := preload("res://game/league/growth.gd")
const Rules := preload("res://game/story/rules.gd")
const CastL := preload("res://toy/cast.gd")
const CHANCE := 0.62                 # how often a day has something to tell

static func _cal():
	return load("res://game/league/calendar.gd")

static func _rng(season: Dictionary, salt) -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.seed = hash([int(season["seed"]), day_no(season), str(salt)])
	return r

## days since the career began, to measure the gap between two things that happened
static func day_no(season: Dictionary) -> int:
	return int(season.get("no", 1)) * 400 + int(_cal().week_index(season)) * 7 + int(_cal().day(season))

static func levels(season: Dictionary) -> Dictionary:
	var out := {}
	for r in Growth.BASE_ORDER:
		out[r] = Growth.level(season["world"], r)
	return out

## the club trains in the evening after work and school; on weekends and in the holidays the sun is up
static var force_day := ""             # GM: "day" | "night"
static func is_day(season: Dictionary) -> bool:
	if force_day != "":
		return force_day == "day"
	return str(season["phase"]) == "done" or int(_cal().day(season)) >= 5

static func activity(season: Dictionary) -> String:
	if str(season["phase"]) == "done":
		return "rest"
	return str(_cal().activity(season, mini(int(_cal().day(season)), 6)))

static func act_text(season: Dictionary) -> String:
	if str(season["phase"]) == "done":
		return "休赛期，店里很安静"
	return {"train": "今晚训练", "scout": "今晚研究对手", "rest": "今天休息", "stream": "今晚直播", "bond": "今晚团建", "match": "比赛日", "free": "休息，没有安排"}.get(activity(season), "")

static func mates(season: Dictionary) -> Array:
	return (World.team(season["world"], str(season["human"])).get("players", []) as Array).filter(func(x): return str(x) != "hero_pc")

static func coach(season: Dictionary) -> String:
	var c: String = str(World.team(season["world"], str(season["human"])).get("coach", ""))
	return c if season["world"]["staff"].has(c) else ""

static func has_flag(season: Dictionary, f: String) -> bool:
	return (season["world"].get("story", {}).get("flags", {}) as Dictionary).has(f)

static func cat_name(season: Dictionary) -> String:
	for f in DB.CAT_NAMES:
		if has_flag(season, f):
			return DB.CAT_NAMES[f]
	return "橘猫"

## won or lost the last series: "win" | "lose" | ""
static func last_result(season: Dictionary) -> String:
	var h: String = str(season["human"])
	var d: Array = season.get("done", [])
	for i in range(d.size() - 1, -1, -1):
		if str(d[i].get("a", "")) == h or str(d[i].get("b", "")) == h:
			return "win" if str(d[i].get("winner", "")) == h else "lose"
	return ""

# ============================================================ who is here
static func scene(season: Dictionary) -> Dictionary:
	var w: Dictionary = season["world"]
	var lv := levels(season)
	var act := activity(season)
	var d := int(_cal().day(season))
	var day := is_day(season)
	var r := _rng(season, "who")
	var out := []
	var team := mates(season)
	var spots := _spots(act, lv, team.size(), r)
	for i in team.size():
		var pid: String = str(team[i])
		var p: Dictionary = w["players"][pid]
		var s: Array = spots[i % spots.size()]
		var tired: bool = float(p.get("fatigue", 0.0)) > 62.0
		var low: bool = float(p.get("sat", 70.0)) < 40.0
		if act != "match" and d < 5 and _cal().is_off(season, pid, d):      # has the day off and hangs about
			s = _lounge(lv, 2 - i % 3, r)
		var x := {"id": pid, "name": str(p.get("handle", p.get("name", pid))), "role": "mate", "female": str(p.get("gender", "m")) == "f"}
		_place(x, _free(out, s, lv))
		if x.has("seat"):
			if tired:
				x["anim"] = "cf_sleep" if str(x["seat"]).begins_with("gym") or str(x["seat"]).begins_with("desk") else "cf_nap"
			elif low and act in ["rest", "free", "bond"]:
				x["anim"] = "cf_sphone"
		out.append(x)
	var c := coach(season)
	if c != "":
		var st: Dictionary = w["staff"][c]
		var x := {"id": c, "name": str(st.get("handle", st.get("name", c))), "role": "coach", "female": str(st.get("gender", "m")) == "f"}
		_place(x, {"train": ["island", "cf_cross"], "scout": ["plan", "cf_board"], "match": ["board", "cf_talk"], "rest": ["bar", "cf_drink"], "bond": ["bar", "cf_talk"], "stream": ["studio" if int(lv["studio"]) > 0 else "island2", "cf_listen"], "free": ["bar", "cf_phone"]}.get(act, ["island", "cf_cross"]))
		if out.any(func(q): return q.get("stand", "") == x.get("stand", "-")):
			x["stand"] = "island2"
		out.append(x)
	var z := {"id": "zhou", "name": "周叔", "role": "zhou"}
	_place(z, [["counter", "cf_wipe"], ["counter", "cf_lean"], ["counter2", "cf_lean"], ["counter", "cf_phone"], ["counter2", "cf_wipe"]][r.randi() % 5])
	out.append(z)
	if has_flag(season, "met_old_man") and c != "oldman" and not day:
		var o := {"id": "oldman", "name": "钟伯", "role": "guest"}
		_place(o, ["row3", "cf_game"])
		out.append(o)
	# guests: more when the place is nicer, when the club wins and on weekends
	var n: int = 2 + mini(2, int(lv["lounge"])) + (1 if day else 0) + (1 if last_result(season) == "win" else 0)
	var pool := range(DB.GUESTS.size())
	var seats := ["row0", "row2", "row1", "row3", "bar1", "bar2", "bar0"].filter(func(q): return not out.any(func(x): return x.get("seat", "") == q or (q.begins_with("bar") and str(x.get("stand", "")).begins_with("bar"))))
	for i in mini(n, seats.size()):
		var g: int = pool.pop_at(r.randi() % pool.size())
		var row: bool = str(seats[i]).begins_with("row")
		_place_guest(out, g, seats[i], (["cf_game", "cf_sphone", "cf_type", "cf_watch"] if row else ["cf_eat", "cf_sphone", "cf_eat"])[(i + int(season["seed"]) + d) % 4 if row else r.randi() % 3])
	if has_flag(season, "cafe_cat"):
		out.append({"id": "cat", "name": cat_name(season), "role": "cat", "stand": ["cat_bar", "cat_sofa", "cat_mat", "cat_bar"][r.randi() % 4], "anim": "sleep" if r.randf() < 0.6 else "sit"})
	var ev := today(season)
	if not ev.is_empty() and not bool(ev["done"]):
		var who: String = str(ev["who"])
		if not out.any(func(x): return x["id"] == who):                  # someone who is only here because of it
			var x := {"id": who, "name": ev["name"], "role": "guest", "female": who == "girl"}
			match who:
				"cat": x.merge({"role": "cat", "stand": "cat_door", "anim": "sit"}, true)
				"kid": x.merge({"rig": "f_track", "col": ["f2caa8", "2c2628", "3a62b8"], "stand": "hall", "anim": "cf_stand"}, true)
				"girl": x.merge({"rig": "f_girl", "col": ["fadcc6", "3a2a34", "d8c8a0"], "seat": "row3", "anim": "cf_type"}, true)
				"loud": x.merge({"rig": "f_tie", "col": ["d8a67e", "2c2628", "d86a4a"], "seat": "row1", "anim": "cf_game"}, true)
			if x.has("seat"):
				out = out.filter(func(q): return q.get("seat", "") != x["seat"])
			out.append(x)
	return {"day": day, "act": act, "levels": lv, "people": out, "event": ev}

## somebody sits there already: the next place where one can be
static func _free(out: Array, s: Array, lv: Dictionary) -> Array:
	for q in [s] + range(4).map(func(i): return _lounge(lv, i, null)) + [["bar0", "cf_eat"], ["hall", "cf_phone"], ["hall3", "cf_stand"]]:
		if not out.any(func(x): return str(x.get("seat", x.get("stand", ""))) == str(q[0])):
			return q
	return s

static func _place(x: Dictionary, s: Array) -> void:
	var stand: bool = load("res://toy/cafe/layout.gd").STANDS.has(str(s[0])) and not str(s[1]) in SEATED
	x["stand" if stand else "seat"] = str(s[0])
	x["anim"] = str(s[1])
const SEATED := ["cf_type", "cf_game", "cf_watch", "cf_sofa", "cf_sphone", "cf_spread", "cf_stalk", "cf_sleep", "cf_nap", "cf_eat", "cf_stream"]

static func _place_guest(out: Array, g: int, seat: String, anim: String) -> void:
	var q: Array = DB.GUESTS[g]
	out.append({"id": "guest%d" % g, "name": "", "role": "guest", "rig": q[0], "col": [q[1], q[2], q[3]], "seat": seat, "anim": anim, "female": q[0] == "f_girl"})

static func _lounge(lv: Dictionary, i: int, _r: RandomNumberGenerator) -> Array:
	var l := [["sofa0", "cf_sphone"], ["sofa1", "cf_spread"], ["bar0", "cf_eat"], ["hall", "cf_phone"]]
	if int(lv["lounge"]) >= 1:
		l = [["sofa1", "cf_spread"], ["sofa0", "cf_sphone"], ["pouf", "cf_stalk"], ["sofa2", "cf_nap"]]
	if int(lv["lounge"]) >= 2:
		l = [["sofa1", "cf_spread"], ["bean0", "cf_sphone"], ["sofa2", "cf_nap"], ["coffee", "cf_drink"]]
	if int(lv["lounge"]) >= 3:
		l = [["sofa1", "cf_spread"], ["arcade", "cf_arcade"], ["massage", "cf_nap"], ["bean0", "cf_sphone"]]
	return l[i % l.size()]

static func _spots(act: String, lv: Dictionary, n: int, r: RandomNumberGenerator) -> Array:
	match act:
		"train": return [["gym1", "cf_game"], ["gym2", "cf_type"], ["gym3", "cf_game"]]
		"scout":
			if int(lv["data"]) == 0:
				return [["desk0", "cf_watch"], ["desk2", "cf_stalk"], ["plan", "cf_listen"]]
			return [["desk1", "cf_watch"], ["desk2", "cf_type"], ["desk3", "cf_stalk"]]
		"stream":
			if int(lv["studio"]) == 0:
				return [["gym1", "cf_stream"], ["gym2", "cf_watch"], ["sofa0", "cf_sphone"]]
			return [["studio", "cf_stream"], ["gym1", "cf_game"], ["sofa1", "cf_sphone"]]
		"bond": return [["sofa0", "cf_eat"], ["sofa1", "cf_stalk"], [["lounge", "cf_drink"], ["pouf", "cf_stalk"], ["pouf", "cf_stalk"], ["bean0", "cf_stalk"]][int(lv["lounge"])][0], [["lounge", "cf_drink"], ["pouf", "cf_stalk"], ["pouf", "cf_stalk"], ["bean0", "cf_stalk"]][int(lv["lounge"])][1]]
		"match": return [["door", "cf_talk"], ["door2", "cf_listen"], ["hall2", "cf_stand"]]
		"free": return [["tv", "cf_talk"], _lounge(lv, 0, r), ["tv2", "cf_cross"]]
	var out := []
	for i in maxi(n, 3):
		out.append(_lounge(lv, i, r))
	return out

# ============================================================ the small thing of the day
static func of(season: Dictionary) -> Dictionary:
	var d := Desk.of(season)
	if not d.has("cafe"):
		d["cafe"] = {"key": -9, "day": -1, "ev": "", "st": 0, "who": "", "seen": {}}
	return d["cafe"]

static func _who(season: Dictionary, id: String) -> String:
	var e: Dictionary = DB.EVENTS[id]
	match str(e["who"]):
		"$m":
			var l := mates(season)
			return "" if l.is_empty() else str(l[_rng(season, id).randi() % l.size()])
		"coach": return coach(season)
	return str(e["who"])

static func _fits(season: Dictionary, id: String, now: int) -> bool:
	var e: Dictionary = DB.EVENTS[id]
	var seen: Dictionary = of(season)["seen"]
	if seen.has(id):
		return false
	if e.has("after") and (not seen.has(e["after"]) or now - int(seen[e["after"]]) < int(e.get("gap", 1))):
		return false
	if e.has("day") and not is_day(season) or e.has("night") and is_day(season):
		return false
	var who := _who(season, id)
	return who != "" and Rules.all(season, e.get("need", []), {"$m": who})

## {} on a day without one, else {"id", "who", "name", "done", "say", "ask"}
static func today(season: Dictionary) -> Dictionary:
	if str(season["phase"]) == "done" or str(season["phase"]) == "city" or int(_cal().day(season)) == 5:
		return {}                                            # on a match day everybody has something else in mind
	var c := of(season)
	var now := day_no(season)
	if int(c["key"]) != now:
		c["key"] = now
		c["day"] = int(_cal().day(season))
		c["ev"] = ""
		c["st"] = 0
		var r := _rng(season, "event")
		if r.randf() < CHANCE:
			var pool := []
			var sum := 0.0
			for id in DB.EVENTS:
				if _fits(season, id, now):
					var wt: float = float(DB.EVENTS[id].get("w", 1.0))
					pool.append([id, wt])
					sum += wt
			var k := r.randf() * sum
			for q in pool:
				k -= float(q[1])
				if k <= 0.0:
					c["ev"] = str(q[0])
					c["who"] = _who(season, str(q[0]))
					break
	if str(c["ev"]) == "" or not DB.EVENTS.has(str(c["ev"])):
		return {}
	return tell(season, str(c["ev"]), str(c["who"]), int(c["st"]) == 1)

## GM: this one today, whatever its conditions say
static func force(season: Dictionary, id: String) -> void:
	var c := of(season)
	c["key"] = day_no(season)
	c["ev"] = id
	c["st"] = 0
	c["who"] = _who(season, id)
	if str(c["who"]) == "" or DB.EVENTS[id].get("need", []).any(func(q): return str(q[0]) == "human_team") and not mates(season).has(c["who"]):
		c["who"] = str(mates(season)[0])

static func short(id: String) -> String:
	var l: Array = DB.EVENTS[id]["say"]
	var t: String = str(l[0][1])
	return t.left(12) + ("…" if t.length() > 12 else "")

static func who_name(season: Dictionary, id: String) -> String:
	match id:
		"zhou": return "周叔"
		"kid": return "中学生"
		"girl": return "写论文的女生"
		"loud": return "二号机的客人"
		"cat": return cat_name(season)
		"": return ""
	var n: String = World.display_name(season["world"], id)
	var p: Dictionary = World.person(season["world"], id)
	return str(p.get("handle", n)) if not p.is_empty() else n

static func _lines(season: Dictionary, src: Array, who: String) -> Array:
	var out := []
	for l in src:
		var s: String = who if str(l[0]) == "$m" or str(l[0]) == "coach" else str(l[0])
		out.append({"who": s, "name": who_name(season, s), "t": str(l[1]).replace("$cat", cat_name(season)).replace("$m", who_name(season, who))})
	return out

static func tell(season: Dictionary, id: String, who: String, done := false) -> Dictionary:
	var e: Dictionary = DB.EVENTS[id]
	var ask := []
	for i in (e["ask"] as Array).size():
		var a: Dictionary = e["ask"][i]
		if Rules.all(season, a.get("need", []), {"$m": who}):
			ask.append({"i": i, "t": str(a["t"]), "n": str(a["n"])})
	return {"id": id, "who": who, "name": who_name(season, who), "done": done, "say": _lines(season, e["say"], who), "ask": ask}

## -> what they answer
static func choose(season: Dictionary, i: int) -> Array:
	var c := of(season)
	var id: String = str(c["ev"])
	if not DB.EVENTS.has(id) or int(c["st"]) == 1:
		return []
	var a: Dictionary = DB.EVENTS[id]["ask"][i]
	c["st"] = 1
	c["seen"][id] = day_no(season)
	Rules.apply(season, a.get("fx", []), {"$m": str(c["who"])}, _rng(season, id + "fx"))
	return _lines(season, a.get("re", []), str(c["who"]))

# ============================================================ a word in passing
static func bark(season: Dictionary, x: Dictionary, salt := 0) -> String:
	var id: String = str(x["id"])
	var role: String = str(x["role"])
	if str(x.get("anim", "")) in ["cf_sleep", "cf_nap"] and role != "cat":
		return ["（睡着了。还是别叫他了。）", "Zzz……", "（呼吸很轻，手还搭在鼠标上。）" if str(x["anim"]) == "cf_sleep" else "（怀里抱着靠垫，睡得很沉。）"][salt % 3].replace("他", "她" if bool(x.get("female", false)) else "他")
	var b: Dictionary = DB.BARK.get(id, DB.BARK.get(role, DB.BARK["guest"]))
	var act := activity(season)
	var pool: Array = (b.get(act, []) as Array).duplicate()
	var res := last_result(season)
	if res != "":
		pool.append_array(b.get(res, []))
	if pool.is_empty() or salt % 2 == 1:
		pool.append_array(b.get("any", []))
	if pool.is_empty():
		pool = DB.BARK["mate" if role == "mate" else "guest"]["any"]
	return str(pool[(_rng(season, id).randi() + salt) % pool.size()])
