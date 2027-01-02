extends SceneTree
## Dedicated GM lab. No changes to the shipped main scene or GM panel.
const C = preload("res://game/consts.gd")
const Maps = preload("res://game/maps.gd")
const Trace = preload("res://sim/tactics/trace.gd")
const Meter = preload("res://sim/tactics/meter.gd")
const Lab = preload("res://sim/tactics/experiment.gd")
const Response = preload("res://sim/tactics/response.gd")

# Match.step advances the live clock before calling the team controller.
# The first update after the requested snapshot makes exactly one handover.
class Pivot extends Lab.Captain:
	var after_tick := -1
	var quarter := 1
	var replacement := ""
	func update(d: float) -> void:
		if after_tick>=0 and g.rounds.phase=="live" and g.rounds.round_n==quarter \
				and roundi(g.rounds.phase_t*60)>after_tick:
			after_tick = -1
			Response.enable(g,team,replacement)
			if g.brains[team]!=self:
				g.brains[team].update(d)
				return
		super.update(d)
var main
var cfg: Dictionary
var folder: String
var panel: PanelContainer
var status: Label
var log_label: Label
var actions_label: Label
var bar: HBoxContainer
var controls := {}
var game_index := 0
var clip := 0
var side := 0
var reveal := false
var history := []
var last := {}
var frames := 0
var log_file: FileAccess
var bench_time := 0.0
var samples := []
var last_usec := 0
var preview_seconds := -1
var started := false
var failed := false

func _initialize() -> void:
	var path := OS.get_cmdline_user_args()[-1]
	folder = path.get_base_dir()
	cfg = JSON.parse_string(FileAccess.get_file_as_string(path))
	GameSettings.path = "user://gm_tactics.cfg"
	main = load("res://main.tscn").instantiate()
	root.add_child(main)

func button(title: String, fn: Callable) -> void:
	var b := Button.new()
	b.text = title
	b.pressed.connect(fn)
	b.focus_mode = Control.FOCUS_NONE
	bar.add_child(b)
	controls[title] = b

func toolbar() -> void:
	var canvas := CanvasLayer.new()
	canvas.layer = 99
	main.add_child(canvas)
	panel = PanelContainer.new()
	canvas.add_child(panel)
	panel.position = Vector2(16, 86)
	var stack := VBoxContainer.new()
	panel.add_child(stack)
	bar = HBoxContainer.new()
	stack.add_child(bar)
	for i in cfg.maps.size():
		var name := str(Maps.MAPS[cfg.maps[i]].name).split(" ")[0]
		button(name, select_map.bind(i))
	button("①", launch.bind(0))
	button("②", launch.bind(1))
	button("换边", flip)
	button("下一种子", advance)
	button("揭晓", answer)
	button("时间线", toggle_log)
	button("行动", toggle_actions)
	status = Label.new()
	stack.add_child(status)
	log_label = Label.new()
	stack.add_child(log_label)
	actions_label = Label.new()
	actions_label.visible = cfg.get("capture",false)
	stack.add_child(actions_label)

func select_map(i: int) -> void:
	var per_map := int(cfg.jobs.size()/cfg.maps.size())
	game_index = i * per_map + (0 if cfg.smoke or cfg.bench else game_index % per_map)
	reveal = false
	side = int(cfg.right)
	launch(0)

func flip() -> void:
	side = 1-side
	launch(clip)

func advance() -> void:
	var n := int(cfg.jobs.size()/cfg.maps.size())
	game_index = game_index - (game_index%n) + (game_index+1)%n
	reveal = false
	launch(0)

func toggle_log() -> void:
	log_label.visible = not log_label.visible

func toggle_actions() -> void:
	actions_label.visible = not actions_label.visible

func commands() -> void:
	var g = main.gm
	var verbs := {"idle":"待机","move":"移动","attack":"进攻","guard":"守位","amove":"前压"}
	var names := {"push":"推车","stop":"拦车","help":"补位","support":"保护","anchor":"留守",
		"rotate":"转点","scout":"转点","shadow":"护送","intercept":"截击","disengage":"脱离"}
	var lines := PackedStringArray()
	for u in g.team_heroes(side):
		var ai = u.ai
		var pos: Vector2 = ai.goal
		var state := str(verbs.get(ai.mode,ai.mode))
		if u.dead:
			state = "已阵亡"
		elif ai.mode=="attack" and is_instance_valid(ai.goal_unit):
			pos = ai.goal_unit.position
		if not u.dead and ai.mode!="idle":
			state += " (%d, %d)" % [roundi(pos.x),roundi(pos.y)]
		if not u.dead and ai.retreating:
			state += "  撤退中"
		# Before revealing, both clips show exactly the same public fields.
		if reveal and not u.dead and g.brains[side] is Lab.Captain:
			var job: String = g.brains[side].tasks.get(u.uid,{}).get("job","")
			if not job.is_empty():
				state += "  分派 "+str(names.get(job,job))
		lines.append(str(u.def.name)+"  "+state)
	actions_label.text = "\n".join(lines)

func answer() -> void:
	reveal = true
	caption()

func policy() -> String:
	return str(cfg.policy) if clip == int(cfg.masks[game_index]) else str(cfg.against)

func caption() -> void:
	var job = cfg.jobs[game_index]
	status.text = "GM 观战   %s   种子 %d   测试队在%s   片段 %d   %s" % [
		Maps.MAPS[job.map].name, job.seed, "左" if side == 0 else "右", clip+1,
		policy() if reveal or cfg.policy == cfg.against else "盲验中"]
	if cfg.swap:
		status.text += "  换输出"
	if cfg.fork>=0:
		status.text += "  分叉 第%d节%d秒后" % [cfg.quarter,cfg.fork]

func launch(n: int) -> void:
	clip = n
	var job = cfg.jobs[game_index]
	var g = main.gm
	main.gmp._reset_stage()
	if g.rounds:
		g.rounds.obj.r = null
	main.gmp.close()
	var teams := [job.a,job.b] if not side else [job.b,job.a]
	var setup := {"human":false, "map":job.map, "league_watch":true,
		"broadcast":{"watch":true, "label":"测试", "series_score":[0,0], "map_no":1,
			"map_name":str(Maps.MAPS[job.map].name)}}
	g._start_rounds(teams[0],teams[1],1,int(job.seed),setup)
	Meter.attach(g)
	if cfg.fork>=0 and policy()==cfg.policy:
		Lab.attach(g,side,"candidate")
		var pivot = Meter.transfer(g.brains[side],Pivot.new())
		pivot.after_tick = int(cfg.fork)*60
		pivot.quarter = int(cfg.quarter)
		pivot.replacement = policy()
		g.brains[side] = pivot
	elif policy() != "old":
		Lab.attach(g,side,policy())
	caption()
	if log_file:
		log_file.close()
	log_file = FileAccess.open(folder.path_join("%d-%d-%d-%d.jsonl" % [job.seed,side,clip,Time.get_ticks_usec()]), FileAccess.WRITE)
	history.clear()
	last.clear()
	log_label.text = "等待战局事件"
	actions_label.text = ""
	bench_time = 0
	last_usec = 0
	preview_seconds = -1
	samples.clear()

func event(key: String, value, detail: String) -> void:
	if last.get(key) == value:
		return
	var r = main.gm.rounds
	var at := "第%d节 %05.1fs" % [r.round_n, r.phase_t]
	history.append(at+"   "+detail)
	if history.size() > 4:
		history.pop_front()
	log_label.text = "\n".join(history)
	log_file.store_line(JSON.stringify([main.gm._tick, r.round_n, r.phase, r.phase_t, key, value, detail]))
	log_file.flush()
	last[key] = value

func observe() -> void:
	var g = main.gm
	if g.state not in [C.S.PLAY, C.S.END] or not g.rounds:
		return
	var r = g.rounds
	var o = r.obj
	event("score", r.score.duplicate(), "比分  %d ∶ %d" % r.score)
	if r.phase != "live":
		return
	var whole: int = r.round_n*1000+floori(r.phase_t)
	if whole != preview_seconds:
		preview_seconds = whole
		commands()
		var actions := []
		for h in g.heroes:
			var ai = h.ai
			var p: Vector2 = ai.goal
			if ai.mode == "attack" and is_instance_valid(ai.goal_unit):
				p = ai.goal_unit.position
			actions.append([h.team,h.hid,h.dead,h.position.x,h.position.y,ai.mode,p.x,p.y])
		log_file.store_line(JSON.stringify([g._tick,r.round_n,r.phase,r.phase_t,"commands",actions]))
	for h in g.heroes:
		if h.deaths > 0:
			event("death%d"%h.uid,h.deaths,"%s  阵亡累计 %d" % [h.def.name,h.deaths])
		if o.id == "charge":
			var load_n: int = o.carried(h)
			if load_n or last.get("load%d"%h.uid,0):
				event("load%d"%h.uid,load_n,"%s  携电 %d" % [h.def.name,load_n])
		if o.id == "crates" and h.stats.get("drops",0) > 0:
			event("opened%d"%h.uid,h.stats.drops,"%s  累计开箱 %d" % [h.def.name,h.stats.drops])
	match o.id:
		"zone":
			event("zone",o.zone_id(),"当前据点  "+o.zone_name(o.zone_id()))
			if o.warned():
				event("next",r.round_n,"预告  "+o.zone_name(o.next_id()))
		"rails":
			event("carts",o.state.duplicate(),"车速  左%s  右%s" % [["停止","全速","减速"][o.state[0]],["停止","全速","减速"][o.state[1]]])
		"towers":
			for b in o.towers[0]+o.towers[1]+o.bases:
				var cond := "倒塌" if b.dead else ("有盾" if o.shielded(b) else "破盾")
				event("building%d"%b.uid,cond,"%s方 %s  %s" % ["左" if b.team==0 else "右",
					"基地" if b.kind=="base" else "上塔" if b.position.y<0 else "下塔",cond])
		"crates":
			for c in o.crates:
				event("crate%d_%d"%[r.round_n,c.id], c.t>=o.WARN,
					"%s #%d  %s" % ["大箱" if c.big else "小箱",c.id,"落地" if c.t>=o.WARN else "预告"])
		"charge":
			event("power",o.power.duplicate(),"炮台充能  %d ∶ %d" % o.power)

func check(ok: bool, description: String) -> void:
	if not ok:
		printerr("FAIL "+description)
		failed = true

func smoke() -> void:
	for i in cfg.maps.size():
		var id = cfg.maps[i]
		if cfg.verify_fork:
			if cfg.jobs[game_index].map!=id:
				continue
		else:
			controls[str(Maps.MAPS[id].name).split(" ")[0]].pressed.emit()
		for k in 2:
			controls[["①","②"][k]].pressed.emit()
			var g = main.gm
			var job = cfg.jobs[game_index]
			check(g.map_id == id and g.seed_used == int(job.seed) and g.autopilot, "launch "+id)
			check(g.team_heroes(side).map(func(h):return h.hid)==job.a,"team")
			var observed := 0
			var ref: Array = cfg.expected.get(policy(),{}).get(id,[])
			var limit := ref.size() if not ref.is_empty() else 7
			for tick in 60000:
				g.step(g.DT)
				if g.state!=C.S.PLAY:
					break
				if g.rounds.phase == "live" and roundi(g.rounds.phase_t*60) % 60 == 0:
					observe()
					if not ref.is_empty():
						var actual = JSON.parse_string(JSON.stringify(Trace.frame(g)))
						check(actual==ref[observed],"trace %s %s #%d"%[id,policy(),observed])
					observed += 1
					if observed == limit:
						break
			check(observed == limit, "complete trace")
			check(not history.is_empty(), "timeline")
			controls["行动"].pressed.emit()
			check(actions_label.visible and actions_label.text.count("\n")==2 and "分派" not in actions_label.text,"actions")
			controls["行动"].pressed.emit()
		controls["揭晓"].pressed.emit()
		check(policy() in status.text, "answer")
		controls["换边"].pressed.emit()
		check(main.gm.team_heroes(1-int(cfg.right))[0].hid == cfg.jobs[game_index].a[0], "side")
		if not cfg.verify_fork:
			controls["下一种子"].pressed.emit()
		print("GM ",id," OK" if not failed else " FAILED")
		await process_frame
	await release_stage()
	print("RESULT ", "FAIL" if failed else "OK")
	quit(1 if failed else 0)

func release_stage() -> void:
	started = false
	if log_file:
		log_file.close()
		log_file = null
	main.gm.state = C.S.SELECT
	if main.gm.rounds:
		main.gm.rounds.obj.r = null
	main.gm._clear_world()
	for stream in main.find_children("*","AudioStreamPlayer",true,false):
		stream.stop()
	# Allow the scene's queued deletions to finish before unloading the GM scene.
	await process_frame
	# Fixed-FPS smoke frames can finish before the dummy audio thread mixes
	# even one buffer. Let it retire stopped playbacks after the measurement.
	if cfg.smoke:
		OS.delay_msec(180)
	main.queue_free()
	await process_frame
	await process_frame

func benchmark() -> void:
	if main.gm.rounds.phase != "live":
		last_usec = 0
		return
	var now := Time.get_ticks_usec()
	if not last_usec:
		last_usec = now
		return
	var d := (now - last_usec)/1000000.0
	last_usec = now
	bench_time += d
	if bench_time > 2:
		samples.append(d*1000)
	if bench_time < 2 + cfg.bench:
		return
	samples.sort()
	var info := {"map":main.gm.map_id,"policy":policy(),"fps":1000.0*samples.size()/samples.reduce(
		func(a,b):return a+b,0.0),"frames":samples.size(),"p95_ms":samples[int(samples.size()*.95)],
		"latency":Meter.timings(main.gm),"gpu":RenderingServer.get_video_adapter_name(),
		"size":str(root.size),"seconds":bench_time,"seed":main.gm.seed_used,
		"frame_over_16ms":samples.filter(func(x):return x>1000.0/60).size(),
		"clip":clip,"renderer":RenderingServer.get_current_rendering_method()}
	print("BENCH ",JSON.stringify(info))
	if cfg.get("capture",false):
		var file := folder.path_join("%d-%d.png" % [info.seed,clip])
		var err := root.get_texture().get_image().save_png(file)
		if err!=OK:
			push_error("could not save viewport "+str(err))
	if clip==0:
		launch(1)
	else:
		var i: int = cfg.maps.find(main.gm.map_id)
		if i+1 == cfg.maps.size():
			await release_stage()
			quit()
		else:
			select_map(i+1)

func _process(_delta: float) -> bool:
	frames += 1
	if frames == 5:
		if not main.gmp:
			quit(2)
			return true
		toolbar()
		side = int(cfg.right)
		for i in cfg.jobs.size():
			if cfg.jobs[i].seed == cfg.seed:
				game_index = i
		if cfg.smoke:
			smoke()
			return false
		launch(0)
		started = true
	elif started:
		observe()
		if cfg.bench:
			benchmark()
	return false
