extends SceneTree
## Deterministic paired replay. Policies cannot read the schedule or trace.
const MatchT = preload("res://game/match.gd")
const C = preload("res://game/consts.gd")
const Meter = preload("res://sim/tactics/meter.gd")
const Trace = preload("res://sim/tactics/trace.gd")
const Lab = preload("res://sim/tactics/experiment.gd")
const New = preload("res://sim/tactics/seventh.gd")

func _initialize() -> void:
	run.call_deferred()

func states(g) -> Array:
	var out := [str(g.rng.state)]
	for u in g.heroes:
		out.append(str(u.ai.rnd.state))
	return out

func replay(spec,policy: String) -> Dictionary:
	var job = spec.job
	var tm := int(job.side)
	var g := MatchT.new()
	root.add_child(g)
	var teams := [job.a,job.b] if tm==0 else [job.b,job.a]
	g._start_rounds(teams[0],teams[1],1,int(job.seed),{"map":job.map,"human":false})
	Meter.attach(g)
	Lab.attach(g,tm,"r6")
	var b = g.brain(tm)
	# Start from the unmodified R6 controller.
	var frames := []
	var state := []
	var switched := false
	var terminal := false
	var decisions := []
	var switch_step := -1
	for step in 60000:
		g.step(MatchT.DT)
		var r = g.rounds
		if g.state!=C.S.PLAY or (switched and r.phase!="live"):
			terminal = true
			break
		if r.phase!="live":
			continue
		var tick := roundi(r.phase_t*60)
		if tick%60!=0:
			continue
		frames.append(Trace.frame(g))
		if not switched and r.round_n==int(spec.q) and tick==int(spec.t)*60:
			state = states(g)
			switch_step = step
			if policy!="r6":
				New.upgrade(g,tm,policy)
				b = g.brain(tm)
				if states(g)!=state or Trace.frame(g)!=frames.back():
					push_error("Switch changed physical state or RNG")
			switched = true
		elif switched:
			decisions.append(b.duty.values().map(func(d): return d.job))
			if step>=switch_step+360:
				break
	var result := {"policy":policy,"switch_step":switch_step,"state":state,"frames":frames,
		"decisions":decisions,"terminal":terminal,"winner":g.winner,"end_state":states(g)}
	g.rounds.obj.r = null
	g._clear_world()
	g.free()
	return result

func run() -> void:
	var args := OS.get_cmdline_user_args()
	var spec = JSON.parse_string(FileAccess.get_file_as_string(args[0]))
	var file := FileAccess.open(args[1],FileAccess.WRITE)
	for policy in spec.policies:
		file.store_line(JSON.stringify(replay(spec,policy)))
		await process_frame
	file.close()
	quit(0)
