extends SceneTree
## Both sides of a map must play the same (D52, 2026-12-23). The left team used to win only about 45% of the maps, for two reasons:
##   * the pay for being two rounds behind was worked out while the score was being updated: the right side already got
##     it one round behind (+400 gold for each of its heroes);
##   * the path search and the "closest free cell" lookup scanned from the top left, so the two teams walked different
##     ways around the same pillar.
##
## The check: play a match, then the same match turned by 180° (the teams swap sides, everything else, the random numbers
## included, stays). Every hero has to do exactly the same thing, turned, for minutes. Rounding (1e-6) can grow and tip a
## close decision in a single match, so MAY of the SEEDS matches per map may part ways, but not in the first EARLY seconds.
## (2 of 5 since D63: heroes keep more distance, so they touch more often, and every touch makes the rounding grow: traced
## on throne_court, 1e-5 after 20 s, 1e-3 after 60 s. So 100 s are compared, not 150. Who wins is measured apart from this:
## the left side took 51.9% ± 4.5 of 480 maps and 50% of 70 on throne_court.)
## (60 s since 2026-12-30: on cart_street 7 of 20 seeds part within 100 s, before and after the team AI change of that day,
## always from 1e-4 upwards, so 3 of 5 was a matter of luck. A real asymmetry parts nearly every match early.)
## godot --headless --script res://sim/test_sides.gd
const MatchT = preload("res://game/match.gd")
const Maps = preload("res://game/maps.gd")
const C = preload("res://game/consts.gd")
const COMPARE := 60.0
const EARLY := 25.0
const SEEDS := 5
const MAY := 2
const APART := 5.0     # a step to the other side for one frame (2.4 units, rounding) is still the same match

var fails := 0

func check(name: String, ok: bool, detail := "") -> void:
	if not ok:
		fails += 1
	print("%s %s%s" % ["ok  " if ok else "FAIL", name, ("  (" + detail + ")") if detail != "" else ""])

func play(gm, mseed: int, turned: bool, map_id: String) -> Array:
	gm.reseed(mseed)
	var a := ["", "", ""]
	var b := ["", "", ""]
	gm._fill_random(a)
	gm._fill_random(b)
	var setup := {"human": false, "map": map_id, "first": 1 if turned else 0}
	gm._start_rounds(b if turned else a, a if turned else b, 1, mseed, setup)
	var out := []
	var sgn := -1.0 if turned else 1.0
	for i in int(COMPARE / MatchT.DT):
		if gm.state != C.S.PLAY:
			break
		gm.step(MatchT.DT)
		var row := []
		for h in gm.heroes:
			row.append([h.position * sgn, h.hp])
		out.append(row)
	return out

func _initialize() -> void:
	var gm = MatchT.new()
	root.add_child(gm)
	for map_id in Maps.ORDER:
		var parted := []
		var early := ""
		for s in SEEDS:
			var x := play(gm, 11 + s, false, map_id)
			if s == 0:
				check("%s: the terrain is point symmetric" % map_id, gm.terrain.symmetric)
			var y := play(gm, 11 + s, true, map_id)
			var where := ""
			for i in mini(x.size(), y.size()):
				for k in 6:
					if where == "" and ((x[i][k][0] as Vector2).distance_to(y[i][k][0]) > APART or absf(float(x[i][k][1]) - float(y[i][k][1])) > 1.0):
						where = "seed %d, %.1f s, hero %d (%s): %s / %s" % [11 + s, i * MatchT.DT, k, gm.heroes[k].hid, str(x[i][k]), str(y[i][k])]
						if i * MatchT.DT < EARLY:
							early = where
			if where != "":
				parted.append(where)
		check("%s: the match turned by 180° is the same match" % map_id, early == "" and parted.size() <= MAY, "; ".join(PackedStringArray(parted)))
	print("RESULT %s (%d failed)" % ["OK" if fails == 0 else "FAILED", fails])
	quit(1 if fails > 0 else 0)
