extends SceneTree
## D38-F2 这场的关键 (game/league/keys.gd): every human series of two quick seasons gets 1–3 lines most of the time, the
## lines are filled in, and the hand-made situations (ban of the opponent's favourite, a verified counter, a tired
## starter, an upset, a substitution) each produce their line.   godot --headless --script res://sim/test_keys.gd
const Season = preload("res://game/league/season.gd")
const Keys = preload("res://game/league/keys.gd")
const World = preload("res://game/league/world.gd")
var fails := 0

func check(name: String, ok: bool, info := "") -> void:
	print(("PASS " if ok else "FAIL ") + name + ("" if info == "" else "  (" + info + ")"))
	if not ok:
		fails += 1

func _initialize() -> void:
	var s := Season.create(41, {})
	var n := 0
	var with := 0
	var bad := []
	var cats := {}
	var sample := []
	for wk in 12:
		Season.quick_rest(s, false)
		Season.advance(s)
		if Season.career_over(s) or str(s["phase"]) == "done":
			break
	for se in s["done"]:
		if str(se["a"]) != str(s["human"]) and str(se["b"]) != str(s["human"]):
			continue
		n += 1
		var ks: Array = Keys.for_series(s, se)
		if not ks.is_empty():
			with += 1
		if ks.size() > 3:
			bad.append("more than 3")
		for k in ks:
			if str(k).contains("%") or str(k).contains("{") or str(k).strip_edges() == "":
				bad.append(str(k))
			if sample.size() < 6:
				sample.append(str(k))
		if n == 1:
			check("deterministic", var_to_str(ks) == var_to_str(Keys.for_series(s, se)))
	print("  sample: " + " | ".join(PackedStringArray(sample)))
	check("human series found", n >= 5, str(n))
	check("most human series get at least one line", with * 10 >= n * 6, "%d / %d" % [with, n])
	check("lines are filled in, at most 3", bad.is_empty(), str(bad))
	var other: Dictionary = {}
	for se in s["done"]:
		if str(se["a"]) != str(s["human"]) and str(se["b"]) != str(s["human"]):
			other = se
			break
	check("no lines for other clubs' series", Keys.for_series(s, other).is_empty())

	# hand-made situations on a copy of one human series
	var base: Dictionary = {}
	for se in s["done"]:
		if str(se["a"]) == str(s["human"]):
			base = se
			break
	var side := 0
	var opp: String = str(base["b"])
	# 1. the opponent's favourite hero: give them a history with ember, then ban it
	var fake := base.duplicate(true)
	var hist := []
	for i in 3:
		var d := base.duplicate(true)
		d["id"] = "fake_%d" % i
		d["a"] = opp
		d["b"] = "x"
		for m in d["maps"]:
			m["picks"][0] = ["ember", "frost", "tide"]
		hist.append(d)
	var s2 := s.duplicate(true)
	s2["done"] = hist + [fake]
	for m in fake["maps"]:
		m["bans"][side] = ["ember", "rail"]
		m["picks"][1 - side] = ["anchor", "blade", "tide"]
	var k1 := []
	Keys._bans(k1, s2, s2["world"], fake, side, opp)
	check("ban of the opponent's favourite is named", not k1.is_empty() and str(k1[0][2]).contains("最常用的"), str(k1))
	# 2. a verified counter: falcon (yours) against echo (theirs), map won
	var c := base.duplicate(true)
	c["maps"] = [c["maps"][0]]
	c["maps"][0]["picks"][side] = ["falcon", "frost", "tide"]
	c["maps"][0]["picks"][1 - side] = ["echo", "anchor", "lumen"]
	c["maps"][0]["winner"] = side
	var s3 := s.duplicate(true)
	s3["done"] = [c]
	var k2 := []
	Keys._counters(k2, c, side)
	# the claim follows the table: named when falcon > echo is listed there, silent when it is not (D47: no pair holds)
	var listed: bool = (load("res://game/story/tutorial_db.gd").COUNTERS["echo"]["weak"] as Array).has("falcon")
	check("a counter is named only when the table lists it", k2.is_empty() != listed, str(k2))
	# 3. a tired starter
	var s4 := s.duplicate(true)
	var t := base.duplicate(true)
	var pid: String = str(t["maps"][0]["lineup"][side].values()[0])
	World.person(s4["world"], pid)["fatigue"] = 92.0
	s4["done"] = [t]
	var k3 := []
	Keys._fatigue(k3, s4["world"], t, side)
	check("a tired starter is named", not k3.is_empty() and str(k3[0][2]).contains("疲劳 92"), str(k3))
	# 4. an upset: the human club's starters made weak on paper, and it won
	var s5 := s.duplicate(true)
	var u := base.duplicate(true)
	u["winner"] = str(s["human"])
	for p2 in u["maps"][0]["lineup"][side].values():
		var pp: Dictionary = World.person(s5["world"], str(p2))
		for k in pp["attrs"]:
			pp["attrs"][k] = 6
	s5["done"] = [u]
	check("an upset leads the list", str(Keys.for_series(s5, u)[0]).begins_with("以弱胜强"), str(Keys.for_series(s5, u)))
	# 5. a substitution on map 2
	if (base["maps"] as Array).size() >= 2:
		var sb := base.duplicate(true)
		var bench: Array = World.team_players(s["world"], str(s["human"]))
		var on: Array = sb["maps"][0]["lineup"][side].values()
		var spare := ""
		for b in bench:
			if not on.has(str(b if b is String else b["id"])):
				spare = str(b if b is String else b["id"])
		if spare != "":
			var role: String = str(sb["maps"][1]["lineup"][side].keys()[0])
			sb["maps"][1]["lineup"][side][role] = spare
			var s6 := s.duplicate(true)
			s6["done"] = [sb]
			var k4 := []
			Keys._subs(k4, s6["world"], sb, side)
			check("a substitution is named", not k4.is_empty() and str(k4[0][2]).contains("换上"), str(k4))
	print("RESULT %s (%d fails)" % ["OK" if fails == 0 else "FAIL", fails])
	quit(1 if fails > 0 else 0)

func _has(lines: Array, needle: String) -> bool:
	for l in lines:
		if str(l).contains(needle):
			return true
	return false
