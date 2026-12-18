extends RefCounted
## D38-F2 这场的关键: after a series of the human club, 2–3 lines that connect the result with what the player decided
## recently — the week's training, scouting and bans, the verified counters (D36), substitutions, fatigue, and how
## strong the two line-ups were on paper. Pure function of the season and the finished series; nothing is written.
## Shown on the series result screen (ui/broadcast.gd). Design: docs/design/比赛日转播设计.md 第七节.

const World = preload("res://game/league/world.gd")
const Series = preload("res://game/league/series.gd")
const Profiles = preload("res://game/profiles.gd")
const HeroesDB = preload("res://heroes_db.gd")
const TutorialDB = preload("res://game/story/tutorial_db.gd")

const MAX_LINES := 3
const GAP := 0.8          # start-line rating difference that counts as "stronger / weaker on paper"

## [String] (at most MAX_LINES), most telling first. [] when the human club did not play this series.
static func for_series(season: Dictionary, s: Dictionary) -> Array:
	var h: String = str(season.get("human", ""))
	var side := 0 if str(s.get("a", "")) == h else (1 if str(s.get("b", "")) == h else -1)
	if side < 0 or (s.get("maps", []) as Array).is_empty():
		return []
	var w: Dictionary = season["world"]
	var opp: String = Series.tid(s, 1 - side)
	var won: bool = str(s.get("winner", "")) == h
	var cand := []            # [priority, category, text]
	_strength(cand, w, s, side, won)
	_training(cand, season, w, s, side)
	_bans(cand, season, w, s, side, opp)
	_counters(cand, s, side)
	_subs(cand, w, s, side)
	_fatigue(cand, w, s, side)
	_objective(cand, s, side)
	cand.sort_custom(func(a, b) -> bool: return int(a[0]) > int(b[0]) or (int(a[0]) == int(b[0]) and str(a[2]) < str(b[2])))
	var out := []
	var used := {}
	for c in cand:
		if used.has(c[1]):
			continue
		used[c[1]] = true
		out.append(str(c[2]))
		if out.size() >= MAX_LINES:
			break
	return out

static func _name(w: Dictionary, pid: String) -> String:
	return World.display_name(w, pid)

static func _hero(hid: String) -> String:
	return str(HeroesDB.HEROES.get(hid, {}).get("name", hid))

static func _lineup(m: Dictionary, side: int) -> Dictionary:
	var l = m.get("lineup", [])
	return (l[side] as Dictionary) if l is Array and (l as Array).size() > side else {}

static func _starters(s: Dictionary, side: int) -> Array:
	var out := []
	for m in s["maps"]:
		for pid in _lineup(m, side).values():
			if not out.has(str(pid)):
				out.append(str(pid))
	return out

static func _avg(w: Dictionary, ids: Array) -> float:
	if ids.is_empty():
		return 0.0
	var t := 0.0
	for pid in ids:
		t += World.rating(World.person(w, str(pid)))
	return t / float(ids.size())

## line-ups on paper (first map's starters)
static func _strength(cand: Array, w: Dictionary, s: Dictionary, side: int, won: bool) -> void:
	var m0: Dictionary = s["maps"][0]
	var mine := _avg(w, _lineup(m0, side).values())
	var theirs := _avg(w, _lineup(m0, 1 - side).values())
	if mine <= 0.0 or theirs <= 0.0:
		return
	var d := mine - theirs
	if won and d <= -GAP:
		cand.append([90, "paper", "以弱胜强：首发平均能力 %.1f 对 %.1f。" % [mine, theirs]])
	elif not won and d >= GAP:
		cand.append([85, "paper", "纸面实力占优（首发平均能力 %.1f 对 %.1f），还是输了。" % [mine, theirs]])
	elif not won and d <= -1.5:
		cand.append([40, "paper", "对面首发平均能力高出 %.1f，这场本来就难打。" % -d])
	elif won and d >= 1.5:
		cand.append([20, "paper", "实力占优（%.1f 对 %.1f），赢得在意料之中。" % [mine, theirs]])

## this week's training: ability points gained by a starter, heroes practised and then played
static func _training(cand: Array, season: Dictionary, w: Dictionary, s: Dictionary, side: int) -> void:
	var st: Dictionary = Series.series_stats(s)
	var lines := []
	for e in season.get("cal", {}).get("log", []):
		lines.append(str(e.get("text", "")))
	for e in season.get("train", {}).get("log", []):
		lines.append(str(e.get("text", "")))
	var best := []
	for pid in _starters(s, side):
		var nm := _name(w, pid)
		for ln in lines:
			for k in Profiles.ATTR_NAMES:
				var tag := "%s %s +" % [nm, Profiles.ATTR_NAMES[k]]
				if ln.contains(tag):
					var e2: Dictionary = st.get(pid, {})
					var score := float(e2.get("score", 0.0))
					if best.is_empty() or score > float(best[0]):
						var kda := "%d / %d / %d" % [int(e2.get("k", 0)), int(e2.get("d", 0)), int(e2.get("a", 0))]
						if str(s.get("winner", "")) == str(season.get("human", "")):
							best = [score, "这周的训练有了回报：%s %s +1，这场 %s。" % [nm, Profiles.ATTR_NAMES[k], kda]]
						else:
							best = [score, "%s 这周练出了 %s +1，这场 %s，可惜没能赢下来。" % [nm, Profiles.ATTR_NAMES[k], kda]]
	if not best.is_empty():
		cand.append([70, "train", best[1]])
		return
	# heroes practised this week that were then played
	var trained: Dictionary = season.get("cal", {}).get("trained", {})
	for i in (s["maps"] as Array).size():
		var m: Dictionary = s["maps"][i]
		for pid in _lineup(m, side).values():
			var hid: String = str(m.get("players", {}).get(str(pid), {}).get("hero", ""))
			if hid != "" and trained.get(str(pid), {}).has(hid):
				var won_map: bool = int(m.get("winner", -1)) == side
				cand.append([55 if won_map else 30, "train", "%s 这周练的%s，第 %d 图就用上了，%s。" % [_name(w, str(pid)), _hero(hid), i + 1, "赢下了这张图" if won_map else "可惜这张图没赢"]])
				return

## bans against the opponent's most played hero this season (this series not counted)
static func _bans(cand: Array, season: Dictionary, w: Dictionary, s: Dictionary, side: int, opp: String) -> void:
	var usage := {}
	for d in season.get("done", []):
		if str(d.get("id", "")) == str(s.get("id", "")):
			continue
		for sd in 2:
			if Series.tid(d, sd) != opp:
				continue
			for m in d["maps"]:
				for hid in m["picks"][sd]:
					usage[str(hid)] = int(usage.get(str(hid), 0)) + 1
	var top: Array = Series.top_heroes(usage, 1)
	if top.is_empty() or int(top[0][1]) < 2:
		return
	var fav: String = str(top[0][0])
	var n: int = int(top[0][1])
	var banned := false
	var played := 0
	var won_with := 0
	for m in s["maps"]:
		if (m["bans"][side] as Array).has(fav):
			banned = true
		if (m["picks"][1 - side] as Array).has(fav):
			played += 1
			if int(m.get("winner", -1)) == 1 - side:
				won_with += 1
	var scouted: bool = bool(season.get("cal", {}).get("scouted", false))
	var oname := _tname(w, opp)
	if banned:
		cand.append([60 if scouted else 50, "bans", "你禁掉了%s本赛季最常用的%s（用了 %d 次）。%s" % [oname, _hero(fav), n, "研究录像的功课没白做。" if scouted else ""]])
	elif played > 0 and won_with > 0:
		cand.append([65, "bans", "%s最常用的%s没有被禁，这场它出场 %d 次、赢了 %d 张图。" % [oname, _hero(fav), played, won_with]])

static func _tname(w: Dictionary, tid: String) -> String:
	return str(World.team(w, tid).get("name", tid))

## the counters verified by experiment (D36): who used one, and how that map went
static func _counters(cand: Array, s: Dictionary, side: int) -> void:
	for i in (s["maps"] as Array).size():
		var m: Dictionary = s["maps"][i]
		var mine: Array = m["picks"][side]
		var theirs: Array = m["picks"][1 - side]
		for weak in TutorialDB.COUNTERS:
			for strong in TutorialDB.COUNTERS[weak]["weak"]:
				var won_map: bool = int(m.get("winner", -1)) == side
				if mine.has(strong) and theirs.has(weak):
					cand.append([58 if won_map else 35, "counter", "第 %d 图你的%s对上了对面的%s——实测成立的克制，%s。" % [i + 1, _hero(strong), _hero(weak), "这张图赢了" if won_map else "可惜这张图没赢"]])
					return
				if theirs.has(strong) and mine.has(weak) and not won_map:
					cand.append([56, "counter", "第 %d 图对面用%s克制了你的%s，这张图输了。" % [i + 1, _hero(strong), _hero(weak)]])
					return

## a starter changed between maps
static func _subs(cand: Array, w: Dictionary, s: Dictionary, side: int) -> void:
	var maps: Array = s["maps"]
	for i in range(1, maps.size()):
		var before: Array = _lineup(maps[i - 1], side).values()
		var now: Dictionary = _lineup(maps[i], side)
		for role in now:
			var pid: String = str(now[role])
			if not before.has(pid):
				var won_map: bool = int(maps[i].get("winner", -1)) == side
				var e: Dictionary = maps[i].get("players", {}).get(pid, {})
				cand.append([52 if won_map else 32, "subs", "第 %d 图换上%s：%d / %d / %d，这张图%s。" % [i + 1, _name(w, pid), int(e.get("k", 0)), int(e.get("d", 0)), int(e.get("a", 0)), "赢了" if won_map else "没赢"]])
				return

## tired starters play below their sheet (game/league/training.gd in_form: ≥70 → −1, ≥90 → −2)
static func _fatigue(cand: Array, w: Dictionary, s: Dictionary, side: int) -> void:
	var worst := ""
	var f := 0.0
	for pid in _starters(s, side):
		var v := float(World.person(w, pid).get("fatigue", 0.0))
		if v > f:
			f = v
			worst = pid
	if worst != "" and f >= 70.0:
		cand.append([45, "fatigue", "%s 疲劳 %d，比赛里能力要低 %d 点。考虑让%s轮换休息。" % [_name(w, worst), int(f), 2 if f >= 90.0 else 1, "他" if str(World.person(w, worst).get("gender", "m")) != "f" else "她"]])

## how the rounds were won: the core (D31) or wipes
static func _objective(cand: Array, s: Dictionary, side: int) -> void:
	var mine := 0
	var cap := 0
	var lost_cap := 0
	for m in s["maps"]:
		for r in m.get("rounds", []):
			var cw: bool = str(r.get("reason", "")).contains("占领")
			if int(r.get("winner", -1)) == side:
				mine += 1
				if cw:
					cap += 1
			elif cw:
				lost_cap += 1
	if cap >= 3 and cap * 2 >= mine:
		cand.append([25, "core", "赢下的 %d 个回合里，有 %d 个是靠占领核心拿下的。" % [mine, cap]])
	elif lost_cap >= 3:
		cand.append([28, "core", "对面有 %d 个回合是占领核心拿下的：核心没守住。" % lost_cap])
