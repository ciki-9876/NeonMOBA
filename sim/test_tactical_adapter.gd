extends SceneTree
## Injection and information boundary. Behaviour and match results are measured in series.gd.
const MatchT = preload("res://game/match.gd")
const Maps = preload("res://game/maps.gd")
const Meter = preload("res://sim/tactics/meter.gd")
const Lab = preload("res://sim/tactics/experiment.gd")
const Response = preload("res://sim/tactics/response.gd")
const Trace = preload("res://sim/tactics/trace.gd")

var failures := 0

func check(value: bool, label: String) -> void:
	if not value:
		failures += 1
		print("FAIL ", label)

func _initialize() -> void:
	for mid in Maps.GM_ORDER:
		for side in 2:
			for policy in ["candidate","cover","follow","coach_00","coach_08"]:
				probe(mid, side, policy)
	print("RESULT ", "FAIL" if failures else "OK")
	quit(1 if failures else 0)

func probe(mid: String, side: int, policy: String) -> void:
	var g := MatchT.new()
	root.add_child(g)
	g._start_rounds(["anchor","drift","tide"],["rail","blade","lumen"],1,7732,{"map":mid,"human":false})
	Meter.attach(g)
	var other = g.brains[1-side]
	var opponents := g.team_heroes(1-side)
	var controls := opponents.map(func(u):return u.ai)
	var before := Trace.frame(g)
	var rngs := g.heroes.map(func(u):return u.ai.rnd.state)
	var rng = g.rng.state
	Lab.attach(g,side,policy)
	check(g.brains[1-side]==other and controls==opponents.map(func(u):return u.ai),"unchanged control")
	check(before==Trace.frame(g) and g.rng.state==rng,"unmodified world")
	check(rngs==g.heroes.map(func(u):return u.ai.rnd.state),"no setup RNG")
	check(g.team_heroes(side).all(func(u):return u.ai is Lab.Player),"selected side")
	var b = g.brains[side]
	check(b is Lab.Captain,"captain")
	for step in 2400:
		g.step(MatchT.DT)
		if g.rounds.phase=="live" and g.rounds.phase_t>6:
			break
	check(b.calls>0,"actual team decisions")
	for uid in b.tasks:
		check(g.team_heroes(side).any(func(u):return u.uid==uid),"own task only")
	if policy=="cover":
		check(b is Response.Coordinator,"coordinator")
		if g.rounds.obj.id=="rails":
			var jobs: Array = b.tasks.values().map(func(post):return post.job)
			check(jobs.count("push")==1 and jobs.count("stop")==1,"separate lanes")
		var runner = g.team_heroes(side)[0]
		var far: Vector2 = runner.position+Vector2(600,0)
		check(not b.feedback(runner,"test",far,100).stalled,"new post")
		b.progress[runner.uid].at -= 2
		check(b.feedback(runner,"test",far,100).stalled,"no change in distance")
		check(not b.feedback(runner,"test",runner.position,100).stalled,"arrived")
	for foe in opponents:
		g._vis[side][foe.uid] = false
	b.t = 0
	b.update(MatchT.DT)
	check(b.visible.is_empty(),"do not target hidden heroes")
	g.rounds.obj.r = null
	g._clear_world()
	g.free()
