extends SceneTree
## Checks of M4-6 角色和剧情: the cast (40–50 core characters), S2–S6 scenes and their data rules, the 外赛区宿敌
## (identities in the 世界赛, rival scenes by opponent, h2h, commentary lines), new vocabulary (vs / h2h / knows /
## worlds_champ / unretire), whole careers without errors.
##   godot --headless --script res://sim/test_m46.gd
const Season = preload("res://game/league/season.gd")
const Series = preload("res://game/league/series.gd")
const Worlds = preload("res://game/league/worlds.gd")
const World = preload("res://game/league/world.gd")
const Cast = preload("res://game/league/cast_db.gd")
const Story = preload("res://game/story/story.gd")
const Scenes = preload("res://game/story/scenes.gd")
const SDB = preload("res://game/story/scenes_db.gd")
const DB = preload("res://game/story/events_db.gd")
const WDB = preload("res://game/story/weekend_db.gd")
const Rules = preload("res://game/story/rules.gd")
const TutorialT = preload("res://game/story/tutorial.gd")
const Commentary = preload("res://game/league/commentary.gd")
var fails := 0

func check(name: String, ok: bool, info := "") -> void:
	print(("PASS " if ok else "FAIL ") + name + ("" if info == "" else "  (" + info + ")"))
	if not ok:
		fails += 1

## every ["flag", x] found in conditions (cond = true) or effects (cond = false) of a data tree
func _flags(v, cond: bool, into: Dictionary, in_cond: bool) -> void:
	if typeof(v) == TYPE_DICTIONARY:
		for k in v:
			var c: bool = in_cond
			if str(k) in ["if", "result", "branches_if"]:
				c = true
			elif str(k) in ["do", "effects", "enter", "ai"]:
				c = false
			_flags(v[k], cond, into, c)
	elif typeof(v) == TYPE_ARRAY:
		var a: Array = v
		if a.size() == 2 and typeof(a[0]) == TYPE_STRING and str(a[0]) == "flag" and typeof(a[1]) == TYPE_STRING:
			if in_cond == cond:
				into[str(a[1])] = true
			return
		for x in a:
			_flags(x, cond, into, in_cond)

func _initialize() -> void:
	# ---------------------------------------------------------------- the cast
	var story_staff := 0
	for sid in Cast.STAFF:
		var st: Dictionary = Cast.STAFF[sid]
		if str(st["kind"]) != "coach" or bool(st.get("story", false)):
			story_staff += 1
	var n_core: int = Cast.CORE.size() + story_staff + Cast.RIVALS.size()
	check("40–50 core characters (players %d + story people %d + rivals %d)" % [Cast.CORE.size(), story_staff, Cast.RIVALS.size()], n_core >= 40 and n_core <= 50, str(n_core))
	var bad_rival := []
	for rid in Cast.RIVALS:
		var r: Dictionary = Cast.RIVALS[rid]
		if not Worlds.INTL.has(str(r["club"])) or int(r["idx"]) >= (Worlds.INTL[r["club"]]["players"] as Array).size() or (r["quotes"] as Array).size() < 2 or Worlds.rival_at(str(r["club"]), int(r["idx"])) != str(rid):
			bad_rival.append(rid)
	check("every 世界赛 club has one rival card pointing at a real player slot", bad_rival.is_empty() and Cast.RIVALS.size() == Worlds.INTL.size(), str(bad_rival))
	var w: Dictionary = World.build_fixed(5, "mute")
	var zp: Array = World.team(w, "zp")["players"]
	var iw: Array = World.team(w, "iw")["players"]
	check("零点 / 钢铁意志 keep 4 players with their core characters", zp.size() == 4 and zp.has("noon") and iw.size() == 4 and iw.has("prince"), "%s %s" % [zp, iw])
	check("promoted regulars keep their numbers (Lux 13.8, Tower 14.3 after D39)", absf(World.rating(w["players"]["lux"]) - 13.83) < 0.05 and absf(World.rating(w["players"]["tower"]) - 14.33) < 0.05)
	check("core traits are carried over (Polar clutch)", (w["players"]["polar"]["traits"] as Array).has("clutch"))
	# ---------------------------------------------------------------- data rules of the scenes
	var set_f := {}
	var test_f := {}
	for src in [DB.TIMELINE, DB.EVENTS, DB.GENERIC, SDB.SCENES, WDB.EVENTS]:
		_flags(src, false, set_f, false)
		_flags(src, true, test_f, false)
	# flags the code sets (not the data): read from the scripts
	for path in ["res://game/story/rules.gd", "res://game/story/story.gd", "res://game/story/weekend.gd", "res://game/league/market.gd", "res://game/league/season.gd", "res://game/league/finance.gd", "res://game/story/weekend_db.gd", "res://game/league/meta.gd"]:
		var f := FileAccess.open(path, FileAccess.READ)
		if f == null:
			continue
		var txt := f.get_as_text()
		var rx := RegEx.new()
		rx.compile("\\[\\s*\"flag\"\\s*,\\s*\"([a-z_0-9]+)\"|flags\"\\]\\[\"([a-z_0-9]+)\"\\]")
		for m in rx.search_all(txt):
			set_f[m.get_string(1) if m.get_string(1) != "" else m.get_string(2)] = true
	# the flags of the past life (新手流程): written by Tutorial.flags from the record, both ways round
	for rec in [{"x2": "win", "x5": "lose", "ban_falcon": false, "replied": false, "chen": false, "vow": "city"}, {"x2": "lose", "x5": "win", "ban_falcon": true, "replied": true, "chen": true, "vow": "pro"}]:
		for fl in TutorialT.flags(rec, true):
			set_f[fl] = true
	var orphan := []
	for fl in test_f:
		if not set_f.has(fl):
			orphan.append(fl)
	check("every flag a condition tests is set somewhere", orphan.is_empty(), str(orphan))
	var bad_who := []
	var bad_past := []
	for id in SDB.SCENES:
		var sc: Dictionary = SDB.SCENES[id]
		var who: String = str(sc.get("who", ""))
		var ok := who == "hero_pc" or (Scenes.seasons_of(sc) == [1] and who in ["bear", "fish"]) or not sc.has("s")    # no "s": a timeline entry starts it and its conditions decide
		for c in sc.get("if", []):
			if str(c[0]) == "team_of" and str(c[1]) == who and str(c[2]) == "spark":
				ok = true
		if not ok:
			bad_who.append(id)
		var ch: Array = sc.get("choices", [])
		var past := 0
		for c in ch:
			if bool(c.get("past", false)):
				past += 1
				if c.has("if"):
					bad_past.append(id + " (past has if)")
		if not ch.is_empty() and past != 1:
			bad_past.append(id)
	check("every scene belongs to someone the player controls (else the AI would decide it)", bad_who.is_empty(), str(bad_who))
	check("every scene with choices has exactly one unconditional past choice", bad_past.is_empty(), str(bad_past))
	var no_epi := []
	for pid in SDB.STAGES:
		for stg in SDB.STAGES[pid]["all"]:
			if str(SDB.EPILOGUES.get(pid, {}).get(stg, "")) == "":
				no_epi.append("%s/%s" % [pid, stg])
	check("every narrative stage has an epilogue line", no_epi.is_empty(), str(no_epi))
	var per_season := {}
	for id in SDB.SCENES:
		for sn in Scenes.seasons_of(SDB.SCENES[id]):
			per_season[sn] = int(per_season.get(sn, 0)) + 1
	check("S2–S5 each have at least 8 written scenes", int(per_season.get(2, 0)) >= 8 and int(per_season.get(3, 0)) >= 8 and int(per_season.get(4, 0)) >= 8 and int(per_season.get(5, 0)) >= 8, str(per_season))
	# ---------------------------------------------------------------- vocabulary
	var s: Dictionary = Season.create(21, {"pick": "mute"})
	var pw: Dictionary = s["world"]["players"]
	World.retire(s["world"], "bear")
	Rules.apply(s, [["unretire", "bear"]], {}, Season.rng_of(s))
	check("unretire: back as a free agent", not bool(pw["bear"].get("retired", false)) and str(pw["bear"]["team"]) == "" and (s["world"]["free"] as Array).has("bear") and Rules.test(s, ["free_agent", "bear"]))
	Story.state(s)["known"]["n_bear"] = true
	check("knows: a past-life note the player has", Rules.test(s, ["knows", "n_bear"]) and not Rules.test(s, ["knows", "n_nope"]))
	# ---------------------------------------------------------------- the 世界赛 with the rivals
	var t: Dictionary = Season.create(12, {"pick": "mute"})
	var g := 0
	while str(t["phase"]) != "promo" and g < 40:
		g += 1
		Season.quick_rest(t, false)
		Season.advance(t)
	Season.quick_rest(t, false)
	t["no"] = 2                          # the rival scenes are written for S2–S6
	t["leagues"]["pro"]["champion"] = "spark"
	t["leagues"]["pro"]["runner"] = "sky"
	Season.advance(t)
	check("the human club is in the 世界赛", str(t["phase"]) == "worlds" and Worlds.human_in(t), str(t["phase"]))
	var tp: Dictionary = t["world"]["players"]
	var ok_r := true
	for rid in Cast.RIVALS:
		ok_r = ok_r and tp.has(rid) and str(tp[rid]["real"]) == str(Cast.RIVALS[rid]["name"]) and int(tp[rid]["persona"]["ambition"]) == int(Cast.RIVALS[rid]["persona"][0])
	check("the six rivals are in the world with their cards", ok_r)
	var hs: Dictionary = Season.human_series(t)
	var opp: String = str(hs["b"]) if str(hs["a"]) == "spark" else str(hs["a"])
	check("vs: the opponent of this week", Rules.test(t, ["vs", opp]) and not Rules.test(t, ["vs", "nobody"]), opp)
	var want := ""
	for id in SDB.SCENES:
		for c in SDB.SCENES[id].get("if", []):
			if str(c[0]) == "vs" and str(c[1]) == opp and not SDB.SCENES[id].get("if", []).has(["flag", "kael_met"]):
				want = str(id)
	var offered := []
	for it in Story.pending(t):
		offered.append(str(it["event"]))
	check("the first 世界赛 week offers the opening scene and the rival scene of the opponent", offered.has("sc_w_first") and (want == "" or offered.has(want)), "%s want %s" % [offered, want])
	var rv: String = Worlds.rival_at(opp, int(Cast.RIVALS.get(want.replace("sc_w_", ""), {}).get("idx", 1)))
	check("commentary has lines for the rival and none for others", rv == "" or not Commentary.rival_quotes(rv).is_empty(), rv)
	check("no lines for a domestic player", Commentary.rival_quotes("zero").is_empty())
	while not Story.pending(t).is_empty():
		Story.auto_resolve(t)
	Season.quick_rest(t, false)
	var won: bool = str(hs["winner"]) == "spark"
	check("h2h sees the finished 世界赛 series", Rules.test(t, ["h2h", opp, "won" if won else "lost"]) and not Rules.test(t, ["h2h", opp, "lost" if won else "won"]) and Rules.test(t, ["h2h", opp, "met"]))
	var g2 := 0
	while str(t["phase"]) == "worlds" and g2 < 10:
		g2 += 1
		while not Story.pending(t).is_empty():
			Story.auto_resolve(t)
		Season.quick_rest(t, false)
		Season.advance(t)
	var gone := true
	for rid in Cast.RIVALS:
		gone = gone and not t["world"]["players"].has(rid)
	check("after the 世界赛 the rivals leave the world again", str(t["phase"]) == "done" and gone)
	check("worlds_champ names the champion", Rules.test(t, ["worlds_champ", str(t["worlds"]["champion"])]))
	# ---------------------------------------------------------------- whole careers, the AI taking the original choices
	for seed in [3, 8]:
		var c: Dictionary = Season.create(seed, {"pick": ["rin", "rock"][seed % 2]})
		var guard := 0
		while guard < 400:
			guard += 1
			while not Story.pending(c).is_empty():
				Story.auto_resolve(c)
			if str(c["phase"]) == "done":
				if Season.career_over(c):
					break
				c = Season.next_season(c)
				continue
			Season.quick_rest(c, false)
			Season.advance(c)
		var cov: Dictionary = Scenes.coverage(c)
		var by := {}
		for id in cov["played"]:
			for sn in Scenes.seasons_of(SDB.SCENES[id]):
				by[sn] = int(by.get(sn, 0)) + 1
		check("career %d reaches its end without getting stuck (S%d %s)" % [seed, int(c["no"]), str(c["phase"])], Season.career_over(c))
		check("career %d: scenes in every season S1–S5 (%s)" % [seed, str(by)], int(by.get(1, 0)) >= 5 and int(by.get(2, 0)) >= 2 and int(by.get(3, 0)) >= 2 and int(by.get(4, 0)) >= 1 and int(by.get(5, 0)) >= 1 or bool(c["world"]["club"]["bankrupt"]))
		var ends: Dictionary = Story.endings(c)
		check("career %d: endings for the core characters (%d)" % [seed, ends.size()], ends.size() >= 25)
	print("fails: %d" % fails)
	quit(1 if fails > 0 else 0)
