extends SceneTree
## The logic of the cafe (game/league/cafe.gd): people, places, the small things of the day. No picture.
const Cafe := preload("res://game/league/cafe.gd")
const DB := preload("res://game/league/cafe_db.gd")
const Rules := preload("res://game/story/rules.gd")
const Season := preload("res://game/league/season.gd")
const Story := preload("res://game/story/story.gd")
const Calendar := preload("res://game/league/calendar.gd")
const Growth := preload("res://game/league/growth.gd")
const Layout := preload("res://toy/cafe/layout.gd")
const Rig := preload("res://toy/rig.gd")
var bad := 0
func check(name: String, ok: bool, info := "") -> void:
	print("%s  %s %s" % ["ok  " if ok else "FAIL", name, "" if ok else info])
	if not ok:
		bad += 1
func _initialize() -> void:
	# ---- the texts
	var words := []
	var ids := {}
	for id in DB.EVENTS:
		var e: Dictionary = DB.EVENTS[id]
		if e.has("after") and not DB.EVENTS.has(e["after"]):
			words.append(id + " after")
		for c in e.get("need", []):
			if not Rules.CONDITIONS.has(str(c[0])):
				words.append(id + " " + str(c[0]))
		for a in e["ask"]:
			for q in ["t", "n", "fx", "re"]:
				if not a.has(q):
					words.append(id + " lacks " + q)
			for f in a["fx"]:
				if not Rules.EFFECTS.has(str(f[0])):
					words.append(id + " " + str(f[0]))
		ids[id] = true
	check("%d small things, all words known" % ids.size(), words.is_empty() and ids.size() >= 30, str(words))
	# ---- a career lived day by day
	var bases := [0, 1, 2, 3]
	var seen_all := {}
	var gaps := []
	var wrong := []
	var twice := []
	for run in 9:
		var s: Dictionary = Season.create(1000 + run, {"pick": ["rin", "rock", "mute"][run % 3]})
		Story.auto_resolve(s)
		for z in Growth.BASE_ORDER:
			Growth.club(s["world"])["base"][z] = bases[run % 4]
		if run % 2 == 1:
			s["world"]["story"]["flags"]["met_old_man"] = true
		var days := 0
		var had := 0
		for week in 9:
			if str(s["phase"]) == "done":
				break
			for d in [0, 1, 2, 3, 4, 5, 6]:
				Calendar.ensure(s)["day"] = d
				Calendar.ensure(s)["plan"] = [["train", "scout", "rest", "stream", "bond"], ["bond", "rest", "train", "train", "scout"]][week % 2].duplicate()
				var sc := Cafe.scene(s)
				_scene_ok(sc, wrong)
				var ev: Dictionary = sc["event"]
				if str(Cafe.scene(s)) != str(sc):
					twice.append(str(run))
				days += 1
				if not ev.is_empty():
					had += 1
					if days % 5 != 0:                        # some are left alone
						if Cafe.choose(s, int(ev["ask"][days % (ev["ask"] as Array).size()]["i"])).is_empty():
							wrong.append("no answer: " + str(ev["id"]))
						seen_all[ev["id"]] = true
						if not bool(Cafe.today(s).get("done", false)):
							wrong.append("not done: " + str(ev["id"]))
				for x in sc["people"]:
					if Cafe.bark(s, x, days) == "":
						wrong.append("says nothing: " + str(x["id"]))
				if d < 5:
					Calendar.run_day(s)
			Season.quick_rest(s, false)
			Season.advance(s)
			Story.auto_resolve(s)
		gaps.append("%d/%d" % [had, days])
	check("everybody has a place that exists and nobody shares one", wrong.is_empty(), str(wrong.slice(0, 6)))
	check("the same day is the same when it is loaded again", twice.is_empty(), str(twice))
	print("      days with something: ", gaps, "   seen: ", seen_all.size(), " of ", DB.EVENTS.size())
	check("most of them turn up", seen_all.size() >= 24, str(DB.EVENTS.keys().filter(func(k): return not seen_all.has(k))))
	print("cafe: ", "all good" if bad == 0 else "%d failed" % bad)
	quit(1 if bad > 0 else 0)

func _scene_ok(sc: Dictionary, wrong: Array) -> void:
	var seats := Layout.seats(sc["levels"])
	var used := {}
	for x in sc["people"]:
		if x["role"] == "cat":
			continue
		var at: String = str(x.get("seat", x.get("stand", "?")))
		if x.has("seat") and not seats.has(at) or not x.has("seat") and not Layout.STANDS.has(at):
			wrong.append("%s: no place %s at %s" % [x["id"], at, sc["levels"]])
		if used.has(at):
			wrong.append("%s and %s both at %s (%s)" % [x["id"], used[at], at, sc["act"]])
		used[at] = x["id"]
