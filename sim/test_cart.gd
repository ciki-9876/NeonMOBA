extends SceneTree
## 推车 (game/objectives/cart.gd): the rules of the cart, on a real match with the AI switched off.
## godot --headless --script res://sim/test_cart.gd
const MatchT = preload("res://game/match.gd")
const C = preload("res://game/consts.gd")
const DT := MatchT.DT

var fails := 0
var gm
var o

func check(name: String, ok: bool, detail := "") -> void:
	if not ok:
		fails += 1
	print("%s %s%s" % ["ok  " if ok else "FAIL", name, ("  (" + detail + ")") if detail != "" else ""])

func near(a: float, b: float, e := 0.5) -> bool:
	return absf(a - b) <= e

## a fresh live round; every hero stands at home and does nothing
func fresh() -> void:
	gm._start_rounds(["aegis", "ember", "tide"], ["frost", "rail", "lumen"], 1, 5, {"human": false, "map": "cart_street"})
	for h in gm.heroes:
		h.ai = null
		h.god = true
	o = gm.rounds.obj
	while gm.rounds.phase != "live":
		gm.step(DT)

func run(sec: float) -> void:
	for i in int(round(sec / DT)):
		if gm.rounds.phase == "live":
			gm.step(DT)

func put(k: int, off := Vector2(0, 150)) -> void:
	gm.heroes[k].position = o.pos() + off

func _initialize() -> void:
	gm = MatchT.new()
	root.add_child(gm)
	fresh()
	check("the map uses the cart", o.id == "cart")
	check("the track is 450 each way", near(o.length, 450.0, 2.0), "%.1f" % o.length)
	check("the track is the same turned by 180°", o.point(200.0).distance_to(-o.point(-200.0)) < 0.01)
	check("nobody can stand in the way: the track is free of walls", not range(-44, 45).any(func(i): return gm.terrain.blocked(o.point(i * 10.0), 60.0)))
	put(0)
	run(4.5)
	check("locked for the first 5 seconds", near(o.s, 0.0, 0.01) and not o.is_open(), "%.1f" % o.s)
	run(0.6)
	var s0: float = o.s
	run(1.0)
	check("one hero of the left team: +100 per second to the right", near(o.s - s0, 100.0, 3.0), "%.1f" % (o.s - s0))
	put(1, Vector2(60, 150))
	put(2, Vector2(-60, 150))
	s0 = o.s
	run(0.5)
	check("three heroes: 130 per second", near(o.s - s0, 65.0, 3.0), "%.1f" % (o.s - s0))
	put(3, Vector2(0, -150))
	s0 = o.s
	run(0.5)
	check("both sides there: it stops", near(o.s, s0, 0.01) and o.pushing == 2)
	check("the left side is ahead", o.ahead() == 0 and o.progress(0) > 0.2 and o.progress(1) == 0.0)
	for h in gm.heroes:
		h.position = gm.home_pos(h.team)
	run(0.5)
	check("nobody there: it stays", near(o.s, s0, 0.01) and o.pushing == -1)
	put(3)
	s0 = o.s
	run(0.5)
	check("the right team pushes it back", o.s < s0 - 45.0)
	gm.heroes[0].position = o.pos()
	run(DT * 2.0)
	check("heroes do not stand inside the cart", gm.heroes[0].position.distance_to(o.pos()) >= o.BODY, "%.0f" % gm.heroes[0].position.distance_to(o.pos()))
	# to the gate
	fresh()
	run(5.0)
	var t := 0.0
	while gm.rounds.phase == "live" and t < 12.0:
		put(4)
		gm.step(DT)
		t += DT
	var last: Dictionary = gm.rounds.history.back()
	check("at the gate the round is won", int(last["winner"]) == 1 and str(last["reason"]) == "推到终点", str(last))
	check("4.5 seconds from the middle to the gate, alone", near(t, 4.5, 0.2), "%.2f" % t)
	# time up
	fresh()
	run(6.0)
	o.s = -40.0
	run(80.0)
	last = gm.rounds.history.back()
	check("time up: the side in whose half it stands loses", int(last["winner"]) == 1 and str(last["reason"]) == "时间到", str(last))
	for air in [true, false]:
		check("HUD text (%s)" % ("broadcast" if air else "player"), o.hud_line("霓虹", "赤潮", air) != "")
	# the next round starts from the middle
	while gm.rounds.phase != "buy":
		gm.step(DT)
	check("a new round starts from the middle", o.s == 0.0)
	print("RESULT %s (%d failed)" % ["OK" if fails == 0 else "FAILED", fails])
	quit(1 if fails > 0 else 0)
