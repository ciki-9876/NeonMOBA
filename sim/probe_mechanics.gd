extends SceneTree
## godot --headless --script res://sim/probe_mechanics.gd
## Three short slices, no policy changes, no fabricated procs. Stop at the first phase boundary.
const Registry = preload("res://game/mechanics.gd")
const MatchT = preload("res://game/match.gd")
const CASES := [
	["core_open", ["aegis", "drift", "tide"], ["anchor", "blade", "seer"]],
	["core_pillars", ["frost", "ember", "lumen"], ["rail", "falcon", "harborlight"]],
	["twin_rails", ["breakwater", "cinderline", "echo"], ["bedrock", "downpour", "banner"]],
]
const KEYS := ["e_proc", "by_e", "e_mana", "e_heal", "e_shield", "e_root", "e_surf"]

func _initialize() -> void:
	var g := MatchT.new()
	root.add_child(g)
	var book := Registry.build()
	var seen := {}
	for i in CASES.size():
		var sample: Array = CASES[i]
		g._start_rounds(sample[1], sample[2], 1, 216 + i, {"human":false, "map":sample[0]})
		for f in 1800:
			if g.rounds.phase == "live":
				break
			g.step(g.DT)
		var start := {}
		for h in g.heroes:
			start[h.uid] = h.stats.duplicate()
		var steps := 0
		while steps < 1200 and g.rounds.phase == "live":
			g.step(g.DT)
			steps += 1
		if g.map_id != sample[0] or steps == 0:
			print("FAIL sample ", sample[0], " ", steps)
			quit(1)
			return
		for h in g.heroes:
			var delta := {}
			for key in KEYS:
				delta[key] = float(h.stats.get(key, 0)) - float(start[h.uid].get(key, 0))
			var result := Registry.observe(delta, steps * g.DT)
			result["hero"] = h.hid
			result["seed"] = 216 + i
			result["map"] = g.map_id
			result["team"] = h.team
			if not book.records["hero/" + h.hid + "/e"].has("rule"):
				# Hand-written kits have no comparable E trigger counter.
				for k in ["triggers", "per_min", "per_trigger"]:
					result.erase(k)
			seen[h.hid] = true
			print("SAMPLE ", JSON.stringify(result))
	var ok: bool = seen.size() == book.heroes.size()
	print("RESULT ", "OK" if ok else "FAIL", " heroes=", seen.size())
	g.free()
	quit(0 if ok else 1)
