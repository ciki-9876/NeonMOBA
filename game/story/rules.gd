extends RefCounted
## The shared vocabulary of the story (M2): conditions and effects used by timeline entries, generic events and
## choice events (docs/design/角色设计规范.md 第四节第 3 条). Authors only use these words; a missing word is added here.
##
## A condition is an Array: [name, args...]; a list of conditions is true when all are true.
## Arguments starting with "$" are taken from the context (e.g. "$p" = the subject player of a generic event).
## Comparisons: ">=", "<=", ">", "<", "==", "!=".
const World = preload("res://game/league/world.gd")
const Profiles = preload("res://game/profiles.gd")
const People = preload("res://game/league/people.gd")

const CONDITIONS := ["season", "week", "phase", "team_of", "same_team", "free_agent", "human_team", "league_of", "team_rank",
	"made_playoffs", "champion", "streak", "attr_avg", "fame", "fatigue", "form", "satisfaction", "bench_streak", "age",
	"persona", "contract_pay", "rel", "flag", "happened", "failed", "not", "any", "retired", "staff_free", "coach_of", "comm_low", "role", "suspended",
	"stage", "remembers", "team_wins", "mvp_count", "promoted", "money", "counter", "team_fatigue", "team_sat", "wk_seen",
	"vs", "h2h", "knows", "worlds_champ"]
const EFFECTS := ["attr", "prof", "potential", "persona", "trait_add", "trait_remove", "fame", "form", "satisfaction", "respect",
	"fatigue", "rel", "contract_pay", "move", "release", "retire", "coach", "flag", "unflag", "news", "chain", "recall", "money",
	"suspend", "suspend_team", "relegate", "fold", "lang", "stage", "remember", "renew", "leave", "loan", "sell_best",
	"t_sat", "t_rel", "t_fatigue", "t_form", "t_fame", "count", "roll", "minigame", "wk_go", "wk_rest", "stream_next", "unretire", "hire", "rune"]

static func arg(v, ctx: Dictionary):
	if typeof(v) == TYPE_STRING and str(v).begins_with("$"):
		return ctx.get(str(v), v)
	return v

static func cmp(a: float, op: String, b: float) -> bool:
	match op:
		">=": return a >= b
		"<=": return a <= b
		">": return a > b
		"<": return a < b
		"==": return is_equal_approx(a, b)
		"!=": return not is_equal_approx(a, b)
	return false

static func all(season: Dictionary, conds: Array, ctx := {}) -> bool:
	for c in conds:
		if not test(season, c, ctx):
			return false
	return true

static func _p(season: Dictionary, pid) -> Dictionary:
	return season["world"]["players"].get(str(pid), {})

static func test(season: Dictionary, c: Array, ctx := {}) -> bool:
	var w: Dictionary = season["world"]
	var st: Dictionary = w.get("story", {})
	var a := []
	for x in c:
		a.append(arg(x, ctx))
	match str(a[0]):
		"season": return cmp(float(season.get("no", 1)), str(a[1]), float(a[2]))
		"week": return cmp(float(week_no(season)), str(a[1]), float(a[2]))
		"phase": return str(season["phase"]) == str(a[1])
		"team_of": return str(_p(season, a[1]).get("team", "?")) == str(a[2]) and not bool(_p(season, a[1]).get("retired", false))
		"same_team":
			var ta: String = str(_p(season, a[1]).get("team", ""))
			return ta != "" and ta == str(_p(season, a[2]).get("team", "-"))
		"free_agent": return str(_p(season, a[1]).get("team", "?")) == "" and not bool(_p(season, a[1]).get("retired", false))
		"human_team": return str(_p(season, a[1]).get("team", "?")) == str(season["human"])
		"league_of": return str(World.team(w, str(a[1])).get("league", "")) == str(a[2])
		"team_rank": return cmp(float(rank_of(season, str(a[1]))), str(a[2]), float(a[3]))
		"made_playoffs":
			for lg in season["leagues"]:
				var po: Array = season["leagues"][lg]["playoffs"]
				if not po.is_empty():
					for s in po[0]:
						if str(s["a"]) == str(a[1]) or str(s["b"]) == str(a[1]):
							return true
			return false
		"champion": return str(season["leagues"][str(a[1])]["champion"]) == str(a[2])
		"streak":
			var Season = load("res://game/league/season.gd")
			for r in Season.standings(season, Season.league_of(season, str(a[1]))):
				if str(r["id"]) == str(a[1]):
					return cmp(float(r["streak"]), str(a[2]), float(a[3]))
			return false
		"attr_avg": return cmp(World.rating(_p(season, a[1])), str(a[2]), float(a[3]))
		"fame": return cmp(float(_p(season, a[1]).get("fame", 0)), str(a[2]), float(a[3]))
		"fatigue": return cmp(float(_p(season, a[1]).get("fatigue", 0)), str(a[2]), float(a[3]))
		"form": return cmp(float(_p(season, a[1]).get("form", 0)), str(a[2]), float(a[3]))
		"satisfaction": return cmp(float(_p(season, a[1]).get("sat", 70)), str(a[2]), float(a[3]))
		"bench_streak": return cmp(float(_p(season, a[1]).get("bench_streak", 0)), str(a[2]), float(a[3]))
		"age": return cmp(float(_p(season, a[1]).get("age", 20)), str(a[2]), float(a[3]))
		"persona": return cmp(float(_p(season, a[1]).get("persona", {}).get(str(a[2]), 5)), str(a[3]), float(a[4]))
		"contract_pay":
			var pi: int = World.PAY_TIERS.find(str(_p(season, a[1]).get("contract", {}).get("pay", "low")))
			return cmp(float(pi), str(a[2]), float(World.PAY_TIERS.find(str(a[3]))))
		"rel": return cmp(World.rel(w, str(a[1]), str(a[2])), str(a[3]), float(a[4]))
		"flag": return st.get("flags", {}).has(str(a[1]))
		"happened": return st.get("happened", {}).has(str(a[1]))
		"failed": return st.get("failed", {}).has(str(a[1]))
		"not": return not test(season, c[1], ctx)
		"any":
			for sub in c[1]:
				if test(season, sub, ctx):
					return true
			return false
		"retired": return bool(_p(season, a[1]).get("retired", false))
		"staff_free": return str(w["staff"].get(str(a[1]), {}).get("team", "?")) == ""
		"coach_of": return str(World.team(w, str(a[1])).get("coach", "")) == str(a[2])
		"comm_low":
			var p: Dictionary = _p(season, a[1])
			if str(p.get("team", "")) == "":
				return false
			var tot := 0.0
			var n := 0
			for q in World.team(w, str(p["team"]))["players"]:
				if q != p["id"]:
					tot += People.common_lang(p, w["players"][q])
					n += 1
			return n > 0 and tot / n < float(a[2])
		"role": return str(_p(season, a[1]).get("role", "")) == str(a[2])
		"suspended": return int(_p(season, a[1]).get("suspended", 0)) > 0
		"stage":
			var Scenes = load("res://game/story/scenes.gd")
			return Scenes.stage_of(season, str(a[1])) == str(a[2])
		"remembers":
			var Scenes2 = load("res://game/story/scenes.gd")
			return Scenes2.remembers(season, str(a[1]), str(a[2]))
		"team_wins":
			var Season2 = load("res://game/league/season.gd")
			var lg2: String = Season2.league_of(season, str(a[1]))
			if lg2 == "":
				return false
			for r in Season2.standings(season, lg2):
				if str(r["id"]) == str(a[1]):
					return cmp(float(r["w"]), str(a[2]), float(a[3]))
			return false
		"counter": return cmp(float(st.get("counters", {}).get(str(a[1]), 0)), str(a[2]), float(a[3]))
		"team_fatigue": return cmp(_team_avg(season, "fatigue", 0.0), str(a[1]), float(a[2]))
		"team_sat": return cmp(_team_avg(season, "sat", 70.0), str(a[1]), float(a[2]))
		"wk_seen": return st.get("wk_seen", {}).has(str(a[1]))
		"mvp_count": return cmp(float(season.get("pstats", {}).get(str(a[1]), {}).get("mvp", 0)), str(a[2]), float(a[3]))
		"promoted": return (season.get("moves", {}).get("up", []) as Array).has(str(a[1]))
		"money":
			var Finance = load("res://game/league/finance.gd")
			return cmp(float(Finance.money(w)), str(a[1]), float(a[2]))
		# M4-6: the human club's opponent this week (any competition, the 世界赛 included)
		"vs":
			var Season3 = load("res://game/league/season.gd")
			var hs: Dictionary = Season3.human_series(season)
			if hs.is_empty():
				return false
			var h: String = str(season["human"])
			return (str(hs["b"]) if str(hs["a"]) == h else str(hs["a"])) == str(a[1])
		# a finished series of the human club against a club this season: "won" | "lost" | "met"
		"h2h":
			var h2: String = str(season["human"])
			var pool: Array = (season.get("done", []) as Array).duplicate()
			for rd in season.get("worlds", {}).get("rounds", []):      # 世界赛 series are not in "done"
				pool.append_array(rd)
			for s2 in pool:
				if str(s2.get("winner", "")) == "":
					continue
				var opp: String = str(s2["b"]) if str(s2["a"]) == h2 else (str(s2["a"]) if str(s2["b"]) == h2 else "")
				if opp != str(a[1]):
					continue
				if str(a[2]) == "met" or (str(a[2]) == "won") == (str(s2["winner"]) == h2):
					return true
			return false
		# the player has this past-life note (前世笔记)
		"knows": return st.get("known", {}).has(str(a[1]))
		"worlds_champ": return str(season.get("worlds", {}).get("champion", "")) == str(a[1])
	push_warning("story: unknown condition %s" % str(a[0]))
	return false

## 1-based regular-season week; playoffs and later count on after the last week
## the human club's average of a player value
static func _team_avg(season: Dictionary, key: String, dflt: float) -> float:
	var ids: Array = _human_ids(season)
	if ids.is_empty():
		return dflt
	var t := 0.0
	for pid in ids:
		t += float(season["world"]["players"][pid].get(key, dflt))
	return t / float(ids.size())

static func _human_ids(season: Dictionary) -> Array:
	if str(season.get("human", "")) == "":
		return []
	return World.team(season["world"], str(season["human"])).get("players", [])


static func week_no(season: Dictionary) -> int:
	var Season = load("res://game/league/season.gd")
	match str(season["phase"]):
		"regular": return int(season["week"]) + 1
		"cup": return int(season["week"])          # the cup week sits between two regular weeks (M4-3)
		"playoffs": return Season.n_weeks(season) + (season["leagues"]["pro"]["playoffs"] as Array).size()
		"promo": return Season.n_weeks(season) + 3
		"city": return 0
		"worlds": return Season.n_weeks(season) + 3
	return Season.n_weeks(season) + 4

static func rank_of(season: Dictionary, tid: String) -> int:
	var Season = load("res://game/league/season.gd")
	var lg: String = Season.league_of(season, tid)
	if lg == "":
		return 99
	var st: Array = Season.standings(season, lg)
	for i in st.size():
		if str(st[i]["id"]) == tid:
			return i + 1
	return 99

# ============================================================ effects
## apply a list of effects; returns the news lines they produced
static func apply(season: Dictionary, effects: Array, ctx := {}, rng: RandomNumberGenerator = null) -> Array:
	var out := []
	for e in effects:
		var line := apply_one(season, e, ctx, rng)
		if line != "":
			out.append(line)
	return out

static func apply_one(season: Dictionary, e: Array, ctx: Dictionary, rng: RandomNumberGenerator) -> String:
	var w: Dictionary = season["world"]
	var st: Dictionary = w["story"]
	var a := []
	for x in e:
		a.append(arg(x, ctx))
	var p: Dictionary = _p(season, a[1]) if a.size() > 1 else {}
	match str(a[0]):
		"attr":
			if p.is_empty(): return ""
			var keys: Array = Profiles.ATTRS if str(a[2]) == "all" else [str(a[2])]
			for k in keys:
				p["attrs"][k] = clampi(int(p["attrs"][k]) + int(a[3]), 1, 20)
			if World.rating(p) > float(p.get("pot", 20.0)):
				p["pot"] = World.rating(p)
		"prof":
			if p.is_empty(): return ""
			p["prof"][str(a[2])] = clampf(float(p["prof"].get(str(a[2]), 0.0)) + float(a[3]), 0.0, 100.0)
		"potential":
			if p.is_empty(): return ""
			p["pot"] = clampf(float(p.get("pot", 15.0)) + float(a[2]), World.rating(p), 20.0)
		"persona":
			if p.is_empty(): return ""
			p["persona"][str(a[2])] = clampi(int(p["persona"].get(str(a[2]), 5)) + clampi(int(a[3]), -1, 1), 0, 10)
		"trait_add":
			if not p.is_empty() and not (p["traits"] as Array).has(str(a[2])):
				p["traits"].append(str(a[2]))
		"trait_remove":
			if not p.is_empty():
				p["traits"].erase(str(a[2]))
		"fame":
			if not p.is_empty():
				p["fame"] = clampi(int(p.get("fame", 0)) + int(a[2]), 0, 100)
		"form":
			if not p.is_empty():
				p["form"] = clampf(float(p.get("form", 0.0)) + float(a[2]), -3.0, 3.0)
		"satisfaction":
			if not p.is_empty():
				p["sat"] = clampf(float(p.get("sat", 70.0)) + float(a[2]), 0.0, 100.0)
		"respect":
			if not p.is_empty():
				p["respect"] = clampf(float(p.get("respect", 70.0)) + float(a[2]), 0.0, 100.0)
		"fatigue":
			if not p.is_empty():
				p["fatigue"] = clampf(float(p.get("fatigue", 0.0)) + float(a[2]), 0.0, 100.0)
		"rel": World.add_rel(w, str(a[1]), str(a[2]), float(a[3]))
		"contract_pay":
			if not p.is_empty():
				p["contract"]["pay"] = str(a[2])
		"move":
			if p.is_empty(): return ""
			var old: String = str(p["team"])
			World.move_player(w, str(a[1]), str(a[2]))
			_refill(season, old, rng)
		"release":
			if p.is_empty(): return ""
			var old2: String = str(p["team"])
			World.move_player(w, str(a[1]), "")
			_refill(season, old2, rng)
		"retire":
			if p.is_empty(): return ""
			var old3: String = str(p["team"])
			World.retire(w, str(a[1]))
			_refill(season, old3, rng)
		"unretire":
			# M4-6: a retired player comes back as a free agent (大熊 from the breakfast shop)
			if p.is_empty() or not bool(p.get("retired", false)): return ""
			p["retired"] = false
			p["team"] = ""
			if not (w["free"] as Array).has(str(a[1])):
				w["free"].append(str(a[1]))
		"coach":
			var Coach = load("res://game/league/coach.gd")
			Coach.ensure(w)
			Coach.assign(w, str(a[1]), str(a[2]))     # the club's previous coach becomes free (M4-4)
		"hire":
			# like "coach", but as a signing of the human club: the coach is on the payroll
			var Coach2 = load("res://game/league/coach.gd")
			Coach2.ensure(w)
			Coach2.hire(season, str(a[1]))
		"rune":
			load("res://game/league/growth.gd").add_rune(w, str(a[1]))
		"flag": st["flags"][str(a[1])] = true
		"unflag": st["flags"].erase(str(a[1]))
		"news": return fill(season, str(a[1]), ctx)
		"chain":
			var Story = load("res://game/story/story.gd")
			Story.raise(season, str(a[1]), ctx)
		"recall": st["known"][str(a[1])] = true
		"money":
			var Finance = load("res://game/league/finance.gd")
			Finance.book(season, int(a[1]), str(a[2]) if a.size() > 2 else "剧情")
		"stage":
			var Scenes = load("res://game/story/scenes.gd")
			Scenes.set_stage(season, str(a[1]), str(a[2]))
		"remember":
			var Scenes2 = load("res://game/story/scenes.gd")
			Scenes2.remember(season, str(a[1]), str(a[2]), float(a[3]) if a.size() > 3 else 1.0)
		"renew":
			if p.is_empty(): return ""
			var Market = load("res://game/league/market.gd")
			return Market.renew(season, str(a[1]), int(a[2]))
		"leave":
			if not p.is_empty():
				p["leaving"] = true
		"loan":
			# ["loan", name, amount, total to pay back, pay days]
			var Finance2 = load("res://game/league/finance.gd")
			Finance2.book(season, int(a[2]), "借款 · %s" % str(a[1]))
			Finance2.club(w)["loans"].append({"name": str(a[1]), "left": int(a[3]), "per": int(ceil(float(a[3]) / float(a[4])))})
		"sell_best":
			# sell the most valuable player of a club (crisis), the window does not matter
			var Market2 = load("res://game/league/market.gd")
			var best := ""
			var bv := -1
			for q in World.team(w, str(a[1]))["players"]:
				if q != "hero_pc" and Market2.value(w["players"][q]) > bv and not Market2.buyer(season, str(q)).is_empty():
					bv = Market2.value(w["players"][q])
					best = str(q)
			if best == "":
				return "没有俱乐部愿意接手。"
			var b: Dictionary = Market2.buyer(season, best)
			var nm: String = str(w["players"][best]["name"])
			World.move_player(w, best, str(b["tid"]))
			_book(season, int(b["fee"]), "出售 · %s" % nm)
			_refill(season, str(a[1]), rng)
			return "%s 被卖给%s，转会费 %d。" % [nm, World.team(w, str(b["tid"]))["name"], int(b["fee"])]
		"suspend":
			if not p.is_empty():
				p["suspended"] = int(a[2])
		"suspend_team":
			for q in World.team(w, str(a[1])).get("players", []):
				w["players"][q]["suspended"] = int(a[2])
		"relegate": _force_relegate(season, str(a[1]))
		"fold":
			for q in World.team(w, str(a[1])).get("players", []).duplicate():
				World.move_player(w, str(q), "")
			_refill(season, str(a[1]), rng)
		"lang":
			if not p.is_empty():
				p["langs"][str(a[2])] = clampi(int(p["langs"].get(str(a[2]), 0)) + int(a[3]), 0, 3)
		"t_sat":
			for pid in _human_ids(season):
				var q: Dictionary = _p(season, pid)
				q["sat"] = clampf(float(q.get("sat", 70.0)) + float(a[1]), 0.0, 100.0)
		"t_fatigue":
			for pid in _human_ids(season):
				var q2: Dictionary = _p(season, pid)
				q2["fatigue"] = clampf(float(q2.get("fatigue", 0.0)) + float(a[1]), 0.0, 100.0)
		"t_form":
			for pid in _human_ids(season):
				var q3: Dictionary = _p(season, pid)
				q3["form"] = clampf(float(q3.get("form", 0.0)) + float(a[1]), -3.0, 3.0)
		"t_fame":
			for pid in _human_ids(season):
				var q4: Dictionary = _p(season, pid)
				q4["fame"] = clampi(int(q4.get("fame", 0)) + int(a[1]), 0, 100)
		"t_rel":
			var ids: Array = _human_ids(season)
			for i in ids.size():
				for j in range(i + 1, ids.size()):
					World.add_rel(w, str(ids[i]), str(ids[j]), float(a[1]))
		"count":
			if not st.has("counters"):
				st["counters"] = {}
			st["counters"][str(a[1])] = int(st["counters"].get(str(a[1]), 0)) + int(a[2])
		"roll":
			## ["roll", chance, [effects if it happens], [effects if not]]
			var rr: RandomNumberGenerator = rng if rng != null else RandomNumberGenerator.new()
			var branch: Array = a[2] if rr.randf() < float(a[1]) else (a[3] if a.size() > 3 else [])
			return "；".join(PackedStringArray(apply(season, branch, ctx, rr)))
		"minigame", "wk_go", "wk_rest", "stream_next":
			var Weekend = load("res://game/story/weekend.gd")
			return Weekend.effect(season, str(a[0]), a, ctx, rng)
		_:
			push_warning("story: unknown effect %s" % str(a[0]))
	return ""

static func _book(season: Dictionary, amt: int, text: String) -> void:
	var Finance = load("res://game/league/finance.gd")
	Finance.book(season, amt, text)

static func _refill(season: Dictionary, tid: String, rng: RandomNumberGenerator) -> void:
	if tid == "":
		return
	if rng == null:
		rng = RandomNumberGenerator.new()
		rng.seed = int(season["seed"]) * 31 + int(season.get("no", 1)) * 977 + (season["world"]["players"] as Dictionary).size()
	World.fix_roster(season["world"], tid, rng)

## a club is thrown out of the pro league (scandal): recorded on the season, applied by Season.next_season (the best
## sec club that is not promoted anyway goes up instead, so both leagues keep 8 clubs)
static func _force_relegate(season: Dictionary, tid: String) -> void:
	if not season.has("forced_down"):
		season["forced_down"] = []
	if not (season["forced_down"] as Array).has(tid):
		season["forced_down"].append(tid)

## text with {id} placeholders (character / club ids, or $-context keys) replaced by names
## a text may be per-person: {"rin": "...", "*": "..."} (the "*" entry, or "", for everybody else); anything else is returned as is
static func voice(t, pid: String):
	if typeof(t) == TYPE_DICTIONARY:
		return t.get(pid, t.get("*", ""))
	return t

static func fill(season: Dictionary, text: String, ctx := {}) -> String:
	var out := text
	var w: Dictionary = season["world"]
	var guard := 0
	while out.find("{") >= 0 and guard < 20:
		guard += 1
		var i := out.find("{")
		var j := out.find("}", i)
		if j < 0:
			break
		var key := out.substr(i + 1, j - i - 1)
		if key.begins_with("他@"):
			# gendered pronoun: {他@$p} -> 他 / 她 by the gender of the person bound to $p
			var pk := key.substr(2)
			var pid := str(ctx.get(pk, pk))
			var g := "m"
			if w["players"].has(pid):
				g = str(w["players"][pid].get("gender", "m"))
			elif w["staff"].has(pid):
				g = str(w["staff"][pid].get("gender", "m"))
			out = out.substr(0, i) + ("她" if g == "f" else "他") + out.substr(j + 1)
			continue
		var id := str(ctx.get(key, key))
		var nm := id
		if w["players"].has(id) or w["staff"].has(id):
			nm = World.display_name(w, id)
		elif not World.team(w, id).is_empty():
			nm = str(World.team(w, id)["name"])
		out = out.substr(0, i) + nm + out.substr(j + 1)
	return out
