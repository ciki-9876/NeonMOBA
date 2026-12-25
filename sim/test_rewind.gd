extends SceneTree
## 回合重来 (game/rewind.gd). Everybody is an AI here; the first hero stands for the player.
##   exact     played again without changing anything, the round comes out the same, place by place
##   restore   score, gold, bags, revives and cooldowns are those of the buy phase
##   changes   the player buys something else, takes longer and walks another way: the others start as before, and leave
##             their old route sooner or later
##   off       a match without setup["rewind"] has no rewind object
const MatchT = preload("res://game/match.gd")
var fails := 0
var gm

func check(name: String, ok: bool, detail := "") -> void:
	if not ok:
		fails += 1
	print("%s %s%s" % ["ok  " if ok else "FAIL", name, ("  (" + detail + ")") if detail != "" else ""])

func start(sd: int, map := "core_pillars", n := 99, a := ["", "", ""], b := ["", "", ""]) -> void:
	gm.reseed(sd)
	a = a.duplicate()
	b = b.duplicate()
	gm._fill_random(a)
	gm._fill_random(b)
	gm._start_rounds(a, b, 1, sd, {"human": false, "map": map, "rewind": n})

func until(phase: String, rn: int) -> void:
	for i in 60 * 400:
		if gm.rounds.round_n == rn and gm.rounds.phase == phase:
			return
		gm.step(MatchT.DT)

func facts() -> Array:
	var r = gm.rounds
	return [r.score.duplicate(), r.revives_left.duplicate(), r.loss_streak.duplicate(), r.history.size(), snappedf(gm.t, 0.001), gm.team_kills.duplicate(),
		gm.heroes.map(func(h): return [h.inv.duplicate(), h.gold, h.kills, h.deaths, snappedf(float(h.cds["r"]), 0.001), h.refund_tokens])]

func outcome() -> Array:
	var h: Dictionary = gm.rounds.history.back()
	return [h["winner"], h["reason"], h["live"], h["kills"], gm.heroes.map(func(x): return [x.position, x.hp, x.gold])]

func _initialize() -> void:
	gm = MatchT.new()
	root.add_child(gm)
	for q in [[11, "core_pillars", 1], [12, "core_gate", 3], [13, "cart_street", 2], [14, "core_pillars", 4],
			[15, "core_gate", 2, ["aegis", "blade", "lumen"], ["frost", "drift", "tide"]]]:      # the two hand-written kits
		start(q[0], q[1], 99, q[3] if q.size() > 3 else ["", "", ""], q[4] if q.size() > 4 else ["", "", ""])
		until("buy", q[2])
		if q[2] == 1:
			gm.step(MatchT.DT)
		var f0 := facts()
		until("post", q[2])
		var o0 := outcome()
		check("go back (%s, round %d)" % [q[1], q[2]], gm.rewind.use(true))
		check("  restore: the buy phase as it was", str(facts()) == str(f0))
		check("  the round is marked as played again", gm.rewind.again and gm.rounds.phase == "buy" and gm.rounds.round_n == q[2])
		until("post", q[2])
		check("  exact: the same round again", str(outcome()) == str(o0), "" if str(outcome()) == str(o0) else "%s\\n%s" % [o0, outcome()])
		check("  nobody left the memory", gm.rewind.broken.is_empty(), str(gm.rewind.broken))
		until("buy", q[2] + 1)
		gm.step(MatchT.DT)
		check("  the next round is new", not gm.rewind.again and gm.rewind.past.is_empty())
	var us := Time.get_ticks_usec()
	for i in 20:
		gm.rewind._snap()
	print("     one snapshot takes %.2f ms" % ((Time.get_ticks_usec() - us) / 20000.0))
	# a player who does something else
	var held := []
	for sd in range(21, 33):
		start(sd)
		until("post", 1)
		gm.rewind.use(true)
		var p = gm.player
		p.is_player = true
		gm.autopilot = false                    # from here on he is a person: buys other things, waits longer, walks up
		p.gold = 9999.0
		p.inv = []
		gm.buy_for(p, "core1" if gm.ItemsDB.DB.has("core1") else str(gm.ItemsDB.ORDER[0]), false)
		until("live", 1)
		var x0: Dictionary = gm.rewind.past
		var same := true
		for h in gm.rewind.foes():
			if h.position.distance_to(x0["track"][h.uid][0]) > 1.0:
				same = false
		if not same or p.inv.size() != 1:
			check("seed %d: the others start as before, my own purchase stays" % sd, false, str(p.inv))
		while gm.rounds.phase == "live":
			var tt: float = gm.rounds.phase_t
			p.ctl_move = Vector2(0.6, -0.8) if tt < 1.5 else Vector2(1, 0)
			p.ctl_aim = p.position + Vector2(300, 0)
			p.ctl_fire = true
			gm.step(MatchT.DT)
		for h in gm.rewind.foes():
			held.append(float(gm.rewind.broken.get(h.uid, gm.rounds.phase_t)))
	held.sort()
	check("changes: they repeat themselves for a while, then react", held[held.size() / 2] > 5.0 and held[held.size() / 2] < 25.0,
		"median %.1f s, middle half %.1f - %.1f s, %d opponents" % [held[held.size() / 2], held[held.size() / 4], held[held.size() * 3 / 4], held.size()])
	# the question
	start(41, "core_pillars", 1)
	gm.autopilot = false
	gm.player.is_player = true
	until("live", 1)
	gm.rounds.end_round(0, "test")
	check("a round won: no question", not gm.rewind.asking)
	until("live", 2)
	gm.rounds.end_round(1, "test")
	check("a round lost: the question", gm.rewind.asking)
	for i in 300:
		gm.step(MatchT.DT)
	check("the match waits for the answer", gm.rounds.phase == "post" and gm.rewind.asking)
	check("yes", gm.rewind.use() and gm.rewind.left == 0 and gm.rounds.score == [1, 0])
	until("live", 2)
	gm.rounds.end_round(1, "test")
	check("the second result stands", not gm.rewind.asking and gm.rounds.score == [1, 1])
	gm._start_rounds(["frost", "ember", "tide"], ["aegis", "blade", "lumen"], 1, 7, {"human": false})
	check("off: no rewind in other matches", gm.rewind == null)
	print("RESULT %s" % ("OK" if fails == 0 else "FAIL %d" % fails))
	quit(0 if fails == 0 else 1)
