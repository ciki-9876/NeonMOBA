extends SceneTree
## 乱战 (game/objectives/throne.gd): the rules, on a real match with the AI switched off.
## godot --headless --script res://sim/test_brawl.gd
const MatchT = preload("res://game/match.gd")
const Throne = preload("res://game/objectives/throne.gd")
const C = preload("res://game/consts.gd")
const DT := MatchT.DT
var fails := 0
var gm
var o
var r

func check(name: String, ok: bool, detail := "") -> void:
	if not ok:
		fails += 1
	print("%s %s%s" % ["ok  " if ok else "FAIL", name, ("  (" + detail + ")") if detail != "" else ""])

func near(a: float, b: float, e := 0.5) -> bool:
	return absf(a - b) <= e

func fresh(mseed := 5) -> void:
	gm._start_rounds(["aegis", "ember", "tide"], ["frost", "rail", "lumen"], 1, mseed, {"human": false, "map": "throne_court"})
	for h in gm.heroes:
		h.ai = null
	r = gm.rounds
	o = r.obj
	while r.phase != "live":
		gm.step(DT)

func run(sec: float) -> void:
	for i in int(round(sec / DT)):
		if gm.state == C.S.PLAY and r.phase == "live":
			gm.step(DT)

func kill(v: int, k: int) -> void:
	gm.heroes[v].invuln = 0.0
	gm._hero_died(gm.heroes[v], gm.heroes[k])

func _initialize() -> void:
	gm = MatchT.new()
	root.add_child(gm)
	fresh()
	check("the map uses the throne", o.id == "throne" and o.scored)
	check("the drop spots are free of walls", not gm.terrain.blocked(Vector2(0, -680), 110.0) and not gm.terrain.blocked(Vector2(0, 680), 110.0))
	# points and coming back
	kill(3, 0)
	check("a knock-out is a point", r.score == [1, 0])
	check("nobody has to press R", not gm.heroes[3].revive_wait and not r.request_revive(gm.heroes[3]))
	run(5.8)
	check("still down after 5.8 s", gm.heroes[3].dead)
	run(0.4)
	check("back at home after 6 s, untouchable for a moment", not gm.heroes[3].dead and gm.heroes[3].position.distance_to(gm.home_pos(1)) < 120.0 and gm.heroes[3].invuln > 0.0)
	run(1.6)
	check("not untouchable for long", gm.heroes[3].invuln <= 0.0)
	for i in 3:
		kill(3 + i, 0)
	check("a whole side down does not end the quarter", r.phase == "live" and r.score == [4, 0])
	run(0.1)
	check("four ahead: the crown is on the best fighter", o.crown == gm.heroes[0])
	kill(0, 4)
	check("knocking out the crown is worth two", r.score == [4, 2])
	check("the crown falls when the lead is gone", o.crown == null)
	# gold, the fountain
	run(7.0)
	var g0: float = gm.heroes[1].gold
	gm.heroes[1].position = Vector2(0, 150)
	run(2.0)
	check("12 gold a second at the throne", near(gm.heroes[1].gold - g0, 24.0, 1.0), "%.1f" % (gm.heroes[1].gold - g0))
	gm.heroes[1].position = Vector2.ZERO
	run(DT * 2.0)
	check("nobody stands inside the throne", gm.heroes[1].position.length() >= o.BODY, "%.0f" % gm.heroes[1].position.length())
	gm.heroes[1].position = gm.home_pos(0)
	gm.heroes[1].hp = 10.0
	run(3.0)
	check("home heals", gm.heroes[1].hp > gm.heroes[1].max_hp * 0.6, "%.0f / %.0f" % [gm.heroes[1].hp, gm.heroes[1].max_hp])
	# the crate
	fresh()
	run(29.5)
	check("no crate before 30 s", o.drop.is_empty())
	run(1.0)
	check("announced at 30 s, up or down", not o.drop.is_empty() and absf((o.drop["pos"] as Vector2).y) > 600.0 and not o.drop_landed())
	var p: Vector2 = o.drop["pos"]
	gm.heroes[0].position = p
	run(2.0)
	check("cannot be opened in the air", not o.drop.is_empty())
	run(3.7)
	gm.heroes[3].position = p + Vector2(60, 0)
	gm.heroes[0].position = p
	gm.heroes[0].god = true
	gm.heroes[3].god = true
	run(2.0)
	check("both sides there: nobody opens it", not o.drop.is_empty() and int(o.drop["by"]) == 2, str(o.drop))
	gm.heroes[3].position = gm.home_pos(1)
	r.score = [0, 5]
	var w0: float = worth(gm.heroes[0])
	check("the side that is behind finds more", o.drop_value(0) == o.DROP_VALUE[0] and o.drop_value(1) == o.DROP_VALUE[2] and o.DROP_VALUE[0] > o.DROP_VALUE[2])
	run(1.2)
	check("alone for a second: open", o.drop.is_empty())
	check("worth what it should", near(worth(gm.heroes[0]) - w0, o.DROP_VALUE[0], 30.0), "%.0f" % (worth(gm.heroes[0]) - w0))
	# quarters, overtime, the end
	run(80.0)
	check("a quarter lasts 70 s", r.phase == "post" and near(float(r.history.back()["live"]), 70.0, 0.1), str(r.history.back()))
	var gold: float = gm.heroes[0].gold
	check("the points of the quarter are kept", int(r.history.back()["points"][1]) == 5)
	while r.phase != "live":
		gm.step(DT)
	check("the score goes on", r.score == [0, 5] and r.round_n == 2, str(r.score))
	r.score = [5, 5]
	run(80.0)
	while r.phase != "live":
		gm.step(DT)
	check("third quarter", r.round_n == 3)
	run(71.0)
	check("level after three quarters: overtime", o.overtime and r.phase == "live")
	kill(4, 0)
	run(0.1)
	check("the next point wins", r.phase == "post" and str(r.history.back()["reason"]) == "加时决胜", str(r.history.back()))
	while gm.state == C.S.PLAY:
		gm.step(DT)
	check("the left side has won", gm.winner == 0)
	fresh()
	r.score = [29, 3]
	kill(4, 0)
	run(0.1)
	check("30 points win at once", r.phase == "post" and r.map_over(), str(r.score))
	for air in [true, false]:
		check("HUD text (%s)" % ("broadcast" if air else "player"), o.hud_line("霓虹", "赤潮", air) != "")
	# with the AI playing: the same seed twice, no errors
	var runs := []
	for i in 2:
		gm._start_rounds(["blade", "ember", "tide"], ["frost", "rail", "lumen"], 1, 9, {"human": false, "map": "throne_court"})
		while gm.state == C.S.PLAY:
			gm.step(DT)
		runs.append([gm.rounds.score.duplicate(), gm.t, gm.heroes[2].hp])
	check("a whole match is reproducible", str(runs[0]) == str(runs[1]), str(runs))
	print("RESULT %s (%d failed)" % ["OK" if fails == 0 else "FAILED", fails])
	quit(1 if fails > 0 else 0)

## gold in hand and the price of what he wears
func worth(h) -> float:
	var v: float = h.gold
	for id in h.inv:
		v += float(gm.item_worth(str(id)))
	return v
