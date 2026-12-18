extends SceneTree
## D45 图鉴「人物」 data: who counts as met, how a settled life leaves each person's ending, and that nobody from later
## in the story shows up before they were met.   godot --headless --script res://sim/test_people.gd
const Season = preload("res://game/league/season.gd")
const Meta = preload("res://game/league/meta.gd")
var fails := 0

func check(name: String, ok: bool, info := "") -> void:
	print(("PASS " if ok else "FAIL ") + name + ("" if info == "" else "  (" + info + ")"))
	if not ok:
		fails += 1

func _initialize() -> void:
	var ids := Meta.people_ids()
	check("about 40 people in the codex list", ids.size() >= 35 and ids.size() <= 50, str(ids.size()))
	var no_name := []
	for pid in ids:
		var info := Meta.person_info(str(pid))
		if str(info.get("name", "")) == "" and str(info.get("handle", "")) == "":
			no_name.append(pid)
	check("everyone has a name", no_name.is_empty(), str(no_name))
	var s := Season.create(12, {"prologue": true, "meta": [], "career_id": "ppl"})
	var arch := Meta.empty()
	check("a new career meets the club at once", Meta.note_people(arch, s) and arch["people"].has("hero_pc") and arch["people"].has("fish"))
	check("nothing new the second time", not Meta.note_people(arch, s))
	check("the foreign rivals are not met in S1 week 0", not arch["people"].has("kael"))
	var n0: int = (arch["people"] as Dictionary).size()
	Season.quick_to_end(s)
	Meta.note_people(arch, s)
	check("a season of matches meets more people", (arch["people"] as Dictionary).size() > n0, "%d -> %d" % [n0, (arch["people"] as Dictionary).size()])
	var res := Meta.claim(s, arch, 1)
	check("claim settles the life", bool(res["claimed"]) and int(arch["lives"]) == 1)
	var e: Dictionary = arch["people"]["bear"]
	check("a settled life leaves the 人物志 line of a story character", str(e.get("last", "")) != "" and int(e.get("last_life", 0)) == 1, str(e))
	check("life 1 recorded", (e["lives"] as Array) == [1])
	# a second life: the record carries over, the life number goes up
	var s2 := Season.create(13, {"prologue": true, "meta": [], "career_id": "ppl2"})
	Meta.note_people(arch, s2)
	check("second life adds itself to the same record", (arch["people"]["bear"]["lives"] as Array) == [1, 2] and int(arch["people"]["bear"]["first"]) == 1)
	# the archive survives a save / load round trip with the new field
	Meta.path = "user://test_people_meta.sav"
	Meta.save_archive(arch)
	var back := Meta.load_archive()
	check("archive round trip keeps people", (back["people"] as Dictionary).size() == (arch["people"] as Dictionary).size())
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Meta.path))
	# tutorial characters
	var a2 := Meta.empty()
	Meta.note_met(a2, ["guwb", "chen", "nobody"], "前世 · 开端")
	check("tutorial people recorded, unknown ids ignored", a2["people"].has("guwb") and a2["people"].has("chen") and not a2["people"].has("nobody"))
	print("RESULT %s (%d fails)" % ["OK" if fails == 0 else "FAIL", fails])
	quit(1 if fails > 0 else 0)
