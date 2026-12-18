extends SceneTree
## D38-F3 weekend cards: no card from the last two offers, one card per named person, the pick chat opens on one
## screen ("burst").   godot --headless --script res://sim/test_weekend_f3.gd
const Season = preload("res://game/league/season.gd")
const Weekend = preload("res://game/story/weekend.gd")
const Story = preload("res://game/story/story.gd")
const DB = preload("res://game/story/weekend_db.gd")
var fails := 0

func check(name: String, ok: bool, info := "") -> void:
	print(("PASS " if ok else "FAIL ") + name + ("" if info == "" else "  (" + info + ")"))
	if not ok:
		fails += 1

func _initialize() -> void:
	var offers := 0
	var repeats := 0
	var dup_people := 0
	var sizes := {}
	for seed in range(1, 31):
		var s := Season.create(seed, {})
		var prev := []
		for wk in [1, 3, 5]:
			s["week"] = wk
			var rng := RandomNumberGenerator.new()
			rng.seed = seed * 31 + wk
			var cards: Array = Weekend.draw(s, rng)
			offers += 1
			sizes[cards.size()] = int(sizes.get(cards.size(), 0)) + 1
			for id in cards:
				if prev.has(id) and not bool(DB.EVENTS[id].get("must", false)):
					repeats += 1
			var ppl := {}
			for id in cards:
				var p := Weekend.proposer(str(id))
				if p != "":
					if ppl.has(p):
						dup_people += 1
					ppl[p] = true
			prev = (prev + cards).slice(-6)
	print("  offers %d, card counts %s" % [offers, str(sizes)])
	check("no card repeats from the last two offers", repeats == 0, "%d repeats in %d offers" % [repeats, offers])
	check("one card per named person", dup_people == 0, str(dup_people))
	check("still 2–3 cards per offer", not sizes.has(0) and not sizes.has(1), str(sizes))
	# the offer scene opens on one screen
	var s2 := Season.create(7, {})
	s2["week"] = 1
	Weekend.offer(s2)
	var it: Dictionary = {}
	for p in Story.pending(s2):
		if str(p["event"]) == "wk_pick":
			it = p
	check("the weekend chat is offered", not it.is_empty())
	if not it.is_empty():
		var d: Dictionary = Story.describe(s2, it)
		check("it is a burst chat (all lines at once, cards right away)", bool(d.get("burst", false)) and str(d["show"]) == "phone")
	print("RESULT %s (%d fails)" % ["OK" if fails == 0 else "FAIL", fails])
	quit(1 if fails > 0 else 0)
