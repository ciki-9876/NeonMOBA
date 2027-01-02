extends SceneTree
## Paired branches. The strategy sees the normal match, never the trigger, outcomes or trace.
const MatchT = preload("res://game/match.gd")
const C = preload("res://game/consts.gd")
const Meter = preload("res://sim/tactics/meter.gd")
const Trace = preload("res://sim/tactics/trace.gd")
const Lab = preload("res://sim/tactics/experiment.gd")
const Response = preload("res://sim/tactics/response.gd")

func _initialize() -> void:
	run.call_deferred()

func observe(g, side: int) -> Dictionary:
	var b = g.brains[side]
	var out := {}
	for u in g.team_heroes(side):
		var task: Dictionary = b.tasks.get(u.uid,{})
		var fb: Dictionary = task.get("feedback",{})
		var ai = u.ai
		var reason := str(ai.reason) if ai is Response.Responder else ""
		var dest: Vector2 = ai.goal
		if ai.mode=="attack" and is_instance_valid(ai.goal_unit):
			dest = ai.goal_unit.position
		out[u.hid] = {"job":task.get("job",""),"gap":fb.get("left"),"stall":fb.get("stalled"),
			"mode":ai.mode,"goal":[roundi(dest.x),roundi(dest.y)],"back":ai.retreating,
			"reason":reason,"pos":[roundi(u.position.x),roundi(u.position.y)],
			"hp":roundi(100*u.hp/u.max_hp),"dead":u.dead,"busy":u.busy() or u.stun>0,
			"shots":u.stats.get("atk_fired",0)}
	return {"time":g.rounds.phase_t,"team":b.intent,"actors":out}

func replay(spec, version: String) -> Dictionary:
	var g := MatchT.new()
	root.add_child(g)
	var job = spec.job
	var a: Array = job.a.duplicate()
	var tm := int(job.side)
	if job.probe:
		a[1] = job.swap
	var teams := [a,job.b] if tm==0 else [job.b,a]
	g._start_rounds(teams[0],teams[1],1,int(job.seed),{"map":job.map,"human":false})
	Meter.attach(g)
	Lab.attach(g,tm,"candidate")
	var frames := []
	var details := []
	var active := false
	for step in 60000:
		if active:
			for u in g.team_heroes(tm):
				if u.ai is Response.Responder and u.ai.think<=MatchT.DT:
					u.ai.reason = ""
		g.step(MatchT.DT)
		var r = g.rounds
		if g.state!=C.S.PLAY or (active and r.phase!="live"):
			break
		if r.phase!="live":
			continue
		var tick := roundi(r.phase_t*60)
		if tick%60==0:
			frames.append(Trace.frame(g))
			if r.round_n==spec.q and tick==int(spec.t)*60:
				details.append(observe(g,tm))
				if version!="candidate":
					Response.enable(g,tm,version)
				active = true
		if active and tick>int(spec.t)*60 and tick%6==0:
			details.append(observe(g,tm))
		if active and tick>=(int(spec.t)+6)*60:
			break
	g.rounds.obj.r = null
	g._clear_world()
	g.free()
	return {"frames":frames,"decisions":details}

func run() -> void:
	var args := OS.get_cmdline_user_args()
	var spec = JSON.parse_string(FileAccess.get_file_as_string(args[0]))
	var file := FileAccess.open(args[1],FileAccess.WRITE)
	for version in ["candidate",spec.policy]:
		file.store_line(JSON.stringify(replay(spec,version)))
		await process_frame
	file.close()
	quit()
