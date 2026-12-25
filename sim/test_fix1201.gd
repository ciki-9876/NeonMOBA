extends SceneTree
## Checks of the fixes after the 2026-12-01 playtest (docs/design/试玩反馈_2026-12-01.md 第五节):
## gendered pronouns, the city-cup loss scene, the S1 title / promotion scenes, "skip map" continuing from the live
## score, and the bundled font.
##   godot --headless --script res://sim/test_fix1201.gd
const Season = preload("res://game/league/season.gd")
const World = preload("res://game/league/world.gd")
const Story = preload("res://game/story/story.gd")
const SDB = preload("res://game/story/scenes_db.gd")
const Rules = preload("res://game/story/rules.gd")
const Scenes = preload("res://game/story/scenes.gd")
const WKDB = preload("res://game/story/weekend_db.gd")
const TutDB = preload("res://game/story/tutorial_db.gd")
const QuickSim = preload("res://game/league/quick_sim.gd")
const Series = preload("res://game/league/series.gd")
var fails := 0

func check(name: String, ok: bool, info := "") -> void:
	print(("PASS " if ok else "FAIL ") + name + ("" if info == "" else "  (" + info + ")"))
	if not ok:
		fails += 1

func _offered(s: Dictionary) -> Array:
	var out := []
	for it in Story.pending(s):
		out.append(str(it["event"]))
	return out

func _clear_pending(t: Dictionary) -> void:
	var n := 0
	while not Story.pending(t).is_empty() and n < 30:
		n += 1
		Story.auto_resolve(t)

func _initialize() -> void:
	# ---------------------------------------------------------------- pronouns
	var s: Dictionary = Season.create(21, {"pick": "mute"})
	var ctx := {"$p": "polar", "$q": "fish"}
	check("{他@$p} is 她 for a woman", Rules.fill(s, "找{他@$p}谈心", ctx) == "找她谈心", Rules.fill(s, "找{他@$p}谈心", ctx))
	check("{他@$p} is 他 for a man", Rules.fill(s, "找{他@$p}谈心", {"$p": "fish"}) == "找他谈心")
	check("names and pronouns can be mixed", Rules.fill(s, "{$p} 的合同到期了。{他@$p}想知道", ctx).begins_with("Polar") and Rules.fill(s, "{$p} 的合同到期了。{他@$p}想知道", ctx).find("她想知道") > 0)
	var bad := []
	for id in ["renew_talk", "gen_transfer_request", "gen_bench_unhappy", "gen_homesick"]:
		var ev: Dictionary = Story.ev_def(id)
		var txt := str(ev.get("text", ""))
		for c in ev.get("choices", []):
			txt += str(c["label"])
		txt = txt.replace("{他@$p}", "")
		if txt.replace("他们", "").find("他") >= 0:
			bad.append(id)
	check("generic events carry no hard-coded 他", bad.is_empty(), str(bad))
	# ---------------------------------------------------------------- city cup loss
	var found_out := false
	var found_win := false
	var found_runner := false
	for seed in range(1, 60):
		var c: Dictionary = Season.create(seed, {"pick": "mute", "prologue": true})
		var g := 0
		while str(c["phase"]) == "city" and g < 6:
			g += 1
			_clear_pending(c)
			Season.quick_rest(c, false)
			Season.advance(c)
		if bool(Story.state(c)["flags"].get("city_out", false)) and not found_out:
			found_out = true
			check("a lost city cup offers the scene sc_city_out", _offered(c).has("sc_city_out"), str(_offered(c)))
			var n_before := _offered(c).size()
			var money0: int = int(c["world"]["club"]["money"]) if c["world"].has("club") else 15000
			Story.auto_resolve(c)
			check("the scene resolves and is not offered twice", not _offered(c).has("sc_city_out") and n_before >= 1)
			var money1: int = int(c["world"]["club"]["money"])
			check("D22: losing the semi costs the club 1500", money0 - money1 == 1500, "%d -> %d" % [money0, money1])
		elif bool(Story.state(c)["flags"].get("city_champ", false)) or bool(Story.state(c)["flags"].get("city_runner", false)):
			found_win = true
			if bool(Story.state(c)["flags"].get("city_runner", false)) and not found_runner:
				found_runner = true
				check("D22: a lost final offers sc_city_runner (not the semi scene)", _offered(c).has("sc_city_runner") and not _offered(c).has("sc_city_out"), str(_offered(c)))
			if not _offered(c).has("sc_city_out"):
				pass
			else:
				check("no loss scene after a good city cup", false, str(seed))
		if found_out and found_win and found_runner:
			break
	check("found a seed where the city cup was lost", found_out)
	check("found a seed where the city final was lost", found_runner)
	# ---------------------------------------------------------------- S1 title and promotion scenes
	for mode in ["title", "up"]:
		var t: Dictionary = Season.create(12, {"pick": "mute"})
		var g2 := 0
		while str(t["phase"]) != "promo" and g2 < 40:
			g2 += 1
			_clear_pending(t)
			Season.quick_rest(t, false)
			Season.advance(t)
		_clear_pending(t)
		Season.quick_rest(t, false)
		if mode == "title":
			t["leagues"]["sec"]["champion"] = "spark"
			t["leagues"]["sec"]["runner"] = "zp"
		else:
			t["leagues"]["sec"]["champion"] = "zp"
			t["leagues"]["sec"]["runner"] = "spark"
		t["moves"]["up"] = [str(t["leagues"]["sec"]["champion"])]
		# the promotion playoff: the 2nd of 次级 (the human club in this variant) beats the 7th of 职业
		var pm: Dictionary = t["promo"][0]
		var human: bool = mode == "up"
		pm["a"] = "sky"
		pm["b"] = "spark" if human else "zp"
		pm["winner"] = "spark" if human else "sky"
		Season.advance(t)
		var off := _offered(t)
		if mode == "title":
			check("S1 title: the celebration scene is offered when the season is done", str(t["phase"]) == "done" and off.has("sc_s1_title"), "%s %s" % [t["phase"], off])
		else:
			check("S1 promotion without the title: the promotion scene is offered", str(t["phase"]) == "done" and off.has("sc_s1_up"), "%s %s" % [t["phase"], off])
		check("%s: the other celebration is not offered" % mode, not off.has("sc_s1_up" if mode == "title" else "sc_s1_title"))
	# ---------------------------------------------------------------- scene data
	for id in ["sc_city_out", "sc_city_runner", "sc_s1_title", "sc_s1_up"]:
		var sc: Dictionary = SDB.SCENES[id]
		var past := 0
		for ch in sc["choices"]:
			if bool(ch.get("past", false)):
				past += 1
		check("%s: one 'past' choice and every speaker in the cast" % id, past == 1)
		var ok_cast := true
		for b in sc["beats"]:
			var sp := str(b.get("s", ""))
			ok_cast = ok_cast and (sp == "" or (sc["cast"] as Array).has(sp))
		check("%s: speakers are in the cast" % id, ok_cast)
		check("%s: the face image exists for every speaker" % id, (sc["cast"] as Array).all(func(p): return ResourceLoader.exists("res://art/m3/face_%s.png" % p)))
		check("%s: the background exists" % id, ResourceLoader.exists("res://art/m3/%s.png" % sc["bg"]))
	# ---------------------------------------------------------------- skip map keeps the live score
	var w: Dictionary = World.build_fixed(5, "mute")
	var rng0 := RandomNumberGenerator.new()
	rng0.seed = 3
	var cur: Dictionary = Series.create("t", "spark", "sky", "regular", 1)
	Series.ai_veto(cur, {"world": w}, rng0)
	Series.start_draft(cur, w)
	Series.ai_draft(cur, w, rng0)
	var lu := Series.lineups(cur, w)
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var live := {"score": [3, 0], "players": {}, "rounds": [{"winner": 0, "reason": "全歼"}, {"winner": 0, "reason": "全歼"}, {"winner": 0, "reason": "全歼"}]}
	var lead_won := 0
	var from0_won := 0
	var n := 60
	for i in n:
		var r1: Dictionary = QuickSim.play_map(lu[0], lu[1], "x", rng, live)
		if int(r1["winner"]) == 0:
			lead_won += 1
		var r0: Dictionary = QuickSim.play_map(lu[0], lu[1], "x", rng)
		if int(r0["winner"]) == 0:
			from0_won += 1
		if i == 0:
			check("continuing keeps the rounds already played and reports mode 'mixed'", (r1["rounds"] as Array).size() >= 4 and str(r1["mode"]) == "mixed" and int(r1["score"][0]) >= 3 and int(r1["score"][1]) <= 3, str(r1["score"]))
	check("a 3:0 lead is kept far more often than a fresh map is won (%d vs %d of %d)" % [lead_won, from0_won, n], lead_won > from0_won + 10 and lead_won >= int(n * 0.55))
	# ---------------------------------------------------------------- font
	var font: Font = load("res://art/fonts/NotoSansSC-Medium-subset.otf") as Font
	check("the bundled font loads", font != null)
	if font != null:
		var f2: FontFile = font as FontFile
		var miss := []
		for ch in "稳远敌杀爆灯点击继续选择确认取消冠军升级联赛：，。！？「」…—·":
			if f2 != null and not f2.has_char(ch.unicode_at(0)):
				miss.append(ch)
		check("the font has the glyphs that showed as boxes (稳 远 敌 杀) and the usual UI text", miss.is_empty(), str(miss))
	# ---------------------------------------------------------------- text pass (2026-12-02, 第五节第 8 项)
	var wc: Dictionary = Season.create(31, {"pick": "mute"})
	var rows: Array = Scenes.beats(wc, WKDB.EVENTS["wk_overnight"]["beats"], "wk_overnight", {"$a": "rin", "$b": "fish"})
	var rin_line := ""
	var other_line := ""
	for r in rows:
		if str(r["s"]) == "rin":
			rin_line = str(r["t"])
	rows = Scenes.beats(wc, WKDB.EVENTS["wk_overnight"]["beats"], "wk_overnight", {"$a": "bear", "$b": "fish"})
	for r in rows:
		if str(r["s"]) == "bear":
			other_line = str(r["t"])
	check("Rin speaks in her own short voice (%s) and others keep theirs (%s)" % [rin_line, other_line], rin_line != "" and rin_line.find("！") < 0 and rin_line.length() <= 14 and other_line != "" and other_line != rin_line)
	var pitch_ok := true
	for id in WKDB.EVENTS:
		var pt = WKDB.EVENTS[id].get("pitch", "")
		if typeof(pt) == TYPE_DICTIONARY:
			pitch_ok = pitch_ok and pt.has("rin") and pt.has("*") and str(pt["rin"]).find("！") < 0
	check("per-person pitches always have a Rin entry and a default", pitch_ok)
	var bench_rin: String = Rules.voice(Story.ev_def("gen_bench_unhappy")["text"], "rin")
	var bench_all: String = Rules.voice(Story.ev_def("gen_bench_unhappy")["text"], "fish")
	check("the generic bench event has a Rin version", bench_rin != bench_all and bench_rin.find("我是不是") < 0)
	var db_text := ""
	for id in SDB.SCENES:
		db_text += JSON.stringify(SDB.SCENES[id])
	var prol := JSON.stringify([TutDB.SCENES, TutDB.NAMES])
	check("one name for the owner: no 老周 left (周叔 everywhere)", db_text.find("老周") < 0 and prol.find("老周") < 0 and str(load("res://game/league/cast_db.gd").STAFF["zhou"]["handle"]) == "周叔")
	check("the prologue says 'protagonist' by his handle, not 主角", prol.find("主角") < 0)
	check("the prologue matches the canon (次级联赛 / 星火网咖当网管), not 三年职业联赛 / 另一座城市", prol.find("三年职业联赛") < 0 and prol.find("另一座城市") < 0 and prol.find("次级联赛") >= 0 and prol.find("星火网咖") >= 0)
	check("Zero's media-day line agrees with the 天穹青训 canon", db_text.find("从来没有面对面说过话") < 0 and db_text.find("天穹青训营") >= 0)
	check("Prince's offer: a title that makes sense, and the offer in plain words", db_text.find("三倍工资（另一份）") < 0 and db_text.find("我出三倍，来我这儿打") >= 0)
	var bg_bad := []
	for id in WKDB.EVENTS:
		var e: Dictionary = WKDB.EVENTS[id]
		if str(e.get("loc", "")) in ["联赛场馆", "酒店包间", "商场中庭"] and str(e.get("bg", "")) != "cg_city_stage":
			bg_bad.append(id)
	check("venue / hotel / mall cards use the stage background, not the café", bg_bad.is_empty(), str(bg_bad))
	print("FAILS: %d" % fails)
	quit(1 if fails > 0 else 0)
