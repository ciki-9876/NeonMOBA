extends SceneTree
const MatchT = preload("res://game/match.gd")
const C = preload("res://game/consts.gd")
const Meter = preload("res://sim/tactics/meter.gd")
const Trace = preload("res://sim/tactics/trace.gd")

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var args := OS.get_cmdline_user_args()
	var jobs = JSON.parse_string(FileAccess.get_file_as_string(args[0]))
	var file := FileAccess.open(args[1],FileAccess.WRITE)
	for job in jobs:
		var g := MatchT.new()
		root.add_child(g)
		var side := int(job.side)
		var a: Array = job.a.duplicate()
		if job.probe:
			a[1] = job.swap
		var teams := [a,job.b] if side == 0 else [job.b,a]
		g._start_rounds(teams[0],teams[1],1,int(job.seed),{"map":job.map, "human":false})
		if g.map_id != job.map or g.heroes.size() != 6 or g.rounds.obj.id not in ["zone","charge","rails","towers","crates"]:
			quit(2)
			return
		if job.policy != "plain":
			Meter.attach(g)
		if job.policy not in ["old","plain"]:
			var adapter = load("res://sim/tactics/experiment.gd")
			adapter.attach(g, side, job.policy)
		var started := Time.get_ticks_usec()
		var frames := []
		var steps := 0
		var live := 0
		while g.state == C.S.PLAY and steps < 60000:
			g.step(MatchT.DT)
			steps += 1
			if g.rounds.phase != "live":
				continue
			live += 1
			var tick := roundi(g.rounds.phase_t * 60)
			if tick % 60 == 0:
				frames.append(Trace.frame(g))
				if job.probe and tick >= 32*60:
					break
		if (not job.probe and (g.state != C.S.END or g.winner < 0)) or (job.probe and frames.size() != 33):
			quit(3)
			return
		var result := {"job":job, "mode":g.rounds.obj.id, "live":live, "steps":steps,
			"time_us":Time.get_ticks_usec()-started, "winner":g.winner, "kills":g.team_kills,
			"score":g.rounds.score, "total":Trace.totals(g), "frames":frames,
			"cost":[] if job.policy == "plain" else Meter.timings(g),
			"rng":str(g.rng.state), "engine":Engine.get_version_info().string}
		file.store_line(JSON.stringify(result))
		file.flush()
		g.rounds.obj.r = null
		g._clear_world()
		g.free()
		await process_frame
	file.close()
	quit(0)
