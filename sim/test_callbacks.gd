extends SceneTree
## The past-life callbacks (新手流程 §九) reach the story: with the record's flags a career offers them, without it they stay away.
##   godot --headless --script res://sim/test_callbacks.gd
const Season = preload("res://game/league/season.gd")
const Series = preload("res://game/league/series.gd")
const Scenes = preload("res://game/story/scenes.gd")
const Story = preload("res://game/story/story.gd")
const WK = preload("res://game/story/weekend.gd")
const Tut = preload("res://game/story/tutorial.gd")
var fails := 0

func check(name: String, ok: bool, info := "") -> void:
	print(("PASS " if ok else "FAIL ") + name + ("" if info == "" else "  (" + info + ")"))
	if not ok:
		fails += 1

## a whole season; the human club plays its series by simulation; returns the ids of every scene offered
func _run(seed: int, flags: Array, seasons: int) -> Dictionary:
	var season: Dictionary = Season.create(seed, {"prologue": true, "flags": flags})
	var offered := {}
	var wk_cards := {}
	for sno in seasons:
		var guard := 0
		while str(season["phase"]) != "done" and guard < 80:
			guard += 1
			for id in WK.candidates(season):
				wk_cards[id] = true
			for id in Scenes.st(season)["scenes"]:
				offered[id] = true
			Season.quick_rest(season, false)
			Season.advance(season)
		for id in Scenes.st(season)["scenes"]:
			offered[id] = true
		if sno < seasons - 1:
			season = Season.next_season(season)
	return {"scenes": offered, "cards": wk_cards}

func _initialize() -> void:
	var seen_flags: Array = Tut.flags({"x2": "win", "x5": "lose", "ban_falcon": false, "replied": true, "chen": true, "vow": "city"}, true)
	var with_all := 0
	var with_cb := {}
	for seed in [11, 12, 13, 14, 15, 16]:
		var r: Dictionary = _run(seed, seen_flags, 2)
		for id in (r["scenes"] as Dictionary):
			if str(id).begins_with("sc_cb_"):
				with_cb[id] = int(with_cb.get(id, 0)) + 1
		for id in (r["cards"] as Dictionary):
			if str(id).begins_with("wk_cb_"):
				with_cb[id] = int(with_cb.get(id, 0)) + 1
		var r0: Dictionary = _run(seed, [], 2)
		for id in (r0["scenes"] as Dictionary):
			check("no flags: %s not offered (seed %d)" % [id, seed], not str(id).begins_with("sc_cb_gu") and not str(id).begins_with("sc_cb_chen"))
		for id in (r0["cards"] as Dictionary):
			check("no flags: card %s not offered (seed %d)" % [id, seed], not str(id).begins_with("wk_cb_"))
	print("with the record, over 6 careers: ", with_cb)
	check("the senior's ticket request is offered in some careers", int(with_cb.get("sc_cb_gu_tickets", 0)) >= 1)
	check("the roommate's poster card is offered", int(with_cb.get("wk_cb_chen_poster", 0)) >= 1)
	check("the senior's tryout card is offered from season 2", int(with_cb.get("wk_cb_gu_tryout", 0)) >= 1)
	check("the prince meeting is offered", int(with_cb.get("sc_cb_prince_meet", 0)) >= 1)
	print("RESULT %s (%d failed)" % ["OK" if fails == 0 else "FAIL", fails])
	quit()
