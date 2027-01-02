extends SceneTree
## The old strategy remains the control. A meter must not change an order or RNG stream.
const MatchT = preload("res://game/match.gd")
const Maps = preload("res://game/maps.gd")
const Meter = preload("res://sim/tactics/meter.gd")
const Trace = preload("res://sim/tactics/trace.gd")

func _initialize() -> void:
	var failures := 0
	for mid in Maps.GM_ORDER:
		var reference := sample(mid, false)
		var measured := sample(mid, true)
		if reference != measured or measured.size() != 7:
			print("FAIL meter ",mid)
			failures += 1
	print("RESULT ", "OK" if failures == 0 else "FAIL")
	quit(1 if failures else 0)

func sample(mid: String, measured: bool) -> Array:
	var g := MatchT.new()
	root.add_child(g)
	g._start_rounds(["anchor","drift","tide"],["rail","blade","lumen"],1,38291,{"map":mid,"human":false})
	if measured:
		Meter.attach(g)
	var frames := []
	for i in 3000:
		g.step(MatchT.DT)
		if g.rounds.phase == "live" and roundi(g.rounds.phase_t * 60) % 60 == 0:
			frames.append(Trace.frame(g))
			if frames.size() == 6:
				break
	frames.append(str(g.rng.state))
	if measured and Meter.timings(g).any(func(c): return c[0] == 0 or c[2] == 0):
		frames.clear()
	g.rounds.obj.r = null
	g._clear_world()
	g.free()
	return frames
