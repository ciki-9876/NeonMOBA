extends SceneTree
## Controlled live-state fixtures. These are controller actions, never match wins.
const MatchT = preload("res://game/match.gd")
const Meter = preload("res://sim/tactics/meter.gd")
const Lab = preload("res://sim/tactics/experiment.gd")
const Academy = preload("res://sim/tactics/academy.gd")
const Profiles = preload("res://game/profiles.gd")
const DT = MatchT.DT
var config: Dictionary
var file: FileAccess
var failed := false

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var args := OS.get_cmdline_user_args()
	config = JSON.parse_string(FileAccess.get_file_as_string(args[0]))
	file = FileAccess.open(args[1],FileAccess.WRITE)
	for spec in config.rows:
		for label in config.levels:
			var common := ""
			for value in config.levels[label]:
				var obs := measure(spec,label,value)
				var signature := str(obs.lock)
				if common!="" and common!=signature:
					push_error("world diverged "+str(spec.seed)+" "+label)
					failed = true
				common = signature
				file.store_line(JSON.stringify(obs))
				await process_frame
		file.flush()
		if failed:
			break
	file.close()
	print("RESULT ", "FAIL" if failed else "OK")
	quit(1 if failed else 0)

func clear_spot(g,h,d: float) -> Vector2:
	for y in [0,360,-360,720,-720]:
		for x in [-260,160,-660,540,-1100,940]:
			var p := Vector2(x,y)
			var ok: bool = not g.terrain.no_ground(p,h.radius)
			for offset in [Vector2(d,0),Vector2(d,90)]:
				if g.terrain.no_ground(p+offset,48) or g.terrain.brush_at(p+offset)>=0 or not g.has_los(p,p+offset):
					ok = false
			if ok:
				return p
	push_error("no visible lane")
	failed = true
	return Vector2.ZERO

func measure(spec,label: String,value) -> Dictionary:
	var g := MatchT.new()
	root.add_child(g)
	var idx := int(spec.slot)
	var hid: String = spec.a[idx]
	var prof := Profiles.make("tester",18 if label=="ceiling" else 11,{hid:100})
	if label in Profiles.ATTRS:
		prof.attrs[label] = int(value)
	if label=="order":
		prof.attrs.teamwork = int(value)
	if label=="calm":
		prof.attrs.composure = int(value)
	if label in ["mastery","ceiling","ult","escape","combo","band"]:
		prof.prof[hid] = float(value)
	if label=="style":
		prof.risk_style = value
	var allies := [Profiles.from_difficulty(1),Profiles.from_difficulty(1),Profiles.from_difficulty(1)]
	allies[idx] = prof
	var setup := {"map":spec.map,"human":false,"orders_ai":true,"player_slot":(idx+1)%3,
		"profiles":[allies,[]],"plans":[[0,1,0],[0,1,0]]}
	g._start_rounds(spec.a,spec.b,1,int(spec.seed),setup)
	Meter.attach(g)
	if config.policy=="follow":
		Lab.attach(g,0,"follow")
	else:
		Academy.attach(g,0,config.weights)
	# Freeze purchases. Only the accepted-order probes advance the entire world.
	var h = g.team_heroes(0)[idx]
	var ai = h.ai
	var b = g.brains[0]
	var u = g.team_heroes(1)[0]
	var other = g.team_heroes(1)[1]
	g.rounds.phase = "live"
	b.intent = "fight"
	b.engage_ok = true
	for unit in g.heroes:
		unit.ai.shop_t = 100.0
	var d := 115.0
	if label in ["mastery","band"]:
		d = h.atk_range()*(0.56+0.032*(int(spec.repeat)%10)) if label=="band" else h.atk_range()*0.74
	if label=="escape":
		d = h.atk_range()+135.0
	h.position = clear_spot(g,h,d)
	u.position = h.position+Vector2(d,0)
	other.position = h.position+Vector2(d,90)
	g._update_vis()
	if not g.visible_to(u,0) or not g.visible_to(other,0):
		failed = true
		push_error("fixture must see opponents")
	var locked := []
	for actor in g.heroes:
		locked.append([actor.hid,actor.inv,actor.plan,actor.mods_stats,actor.mods_sp,actor.ST,
			actor.max_hp,actor.atk_dmg(),actor.move_speed(),actor.atk_range(),str(actor.position)])
	var r := {"seed":int(spec.seed),"map":g.map_id,"hero":hid,"role":h.role(),"probe":label,
		"value":value,"result":null,"lock":JSON.stringify(locked).sha256_text(),"info":{}}
	if ai is Academy.Competitor:
		r.info.cap = ai.limit_points
	match label:
		"reaction","ceiling":
			# A visible enemy changes direction. Count actual aim update ticks to reacquire.
			ai._engage(u)
			ai._aim_pt = u.position+Vector2(0,210)
			for step in range(1,121):
				ai._drive(DT)
				if h.ctl_aim.distance_to(u.position)<=25:
					r.result = step
					break
		"mechanics","composure","calm":
			g.rounds.obj.overtime = label=="composure"
			ai._check_pressure()
			r.info.pressure = ai._pressure
			ai._engage(u)
			ai._aim_pt = u.position
			h.atk_phase = 1
			ai._drive(DT)
			r.info.trigger = h.ctl_fire
			r.result = h.ctl_aim.distance_to(u.position)
		"awareness","teamwork":
			# A lower-health, slightly farther opponent competes with a healthy focus.
			other.hp = other.max_hp*(0.63+0.02*(int(spec.repeat)%8))
			if label=="teamwork":
				b.focus = u
			var chosen = ai._pick_target([u,other],b)
			r.result = int(chosen==(u if label=="teamwork" else other))
			r.info.target = chosen.hid if chosen else ""
		"decision","style":
			var hurt: bool = int(spec.repeat)%2==0
			var hp := (0.17 if hurt else 0.39) if label=="decision" else 0.29
			h.hp = hp*h.max_hp
			ai._update_retreat(hp,[u,other],b)
			r.info.hurt = hurt
			r.info.back = ai.retreating
			if ai.retreating:
				ai._do_retreat([u,other])
			else:
				ai._attack(u,[u,other],b)
			r.info.command = ai.mode
			r.result = int(ai.retreating==hurt) if label=="decision" else int(ai.retreating)
		"order","advice":
			# The existing orders interface models a suggestion the captain accepted.
			var accepted: bool = label=="order" or int(value)==1
			if accepted and g.orders.give("back")!="":
				push_error("order blocked")
				failed = true
			for step in range(1,181):
				g.step(DT)
				if ai._stance=="back" and ai.retreating:
					r.info.at = step
					r.info.command = ai.mode
					break
			r.result = int(r.info.get("at",181)) if label=="order" else int(r.info.has("at"))
		"mastery":
			if not h.def.melee and h.proj_speed()>0:
				u.vel = Vector2(0,180 if int(spec.repeat)%2==0 else -180)
				var expected: Vector2 = u.position+u.vel*(d/h.proj_speed())
				ai._engage(u)
				ai._aim_pt = u.position
				for step in 30:
					ai._drive(DT)
				r.info.trigger = h.ctl_fire
				r.result = h.ctl_aim.distance_to(expected)
		"band":
			if not h.def.melee:
				ai._engage(u)
				ai._drive(DT)
				r.info.move = h.ctl_move.x
				r.info.gap = d/h.atk_range()
				r.result = int(h.ctl_move.x < -0.05)
		"ult","escape","combo":
			var keys := []
			for s in ["q","w","e","r"]:
				var m: Dictionary = h.kit.ai_meta(s)
				var roles: Array = m.get("roles",[])
				if label=="ult" and s=="r" and ("ult" in roles or m.get("ult",false)) and float(m.get("min_heroes",2))>1 and not "team_heal" in roles:
					keys.append(s)
				if label=="escape" and "escape" in roles and "gap_close" in roles:
					keys.append(s)
				if label=="combo" and (m.has("prefer_status") or m.has("setup_status")):
					keys.append(s)
			if not keys.is_empty():
				if label=="combo":
					var available := false
					for s in keys:
						var m: Dictionary = ai.meta(s)
						available = available or m.has("prefer_status") or m.has("setup_status")
					r.info.read = available
				else:
					for s in h.cds:
						if s not in keys:
							h.cds[s] = 25
				if label=="escape":
					h.hp = h.max_hp*0.54
				ai.target = u
				ai._eng_t = 20
				var fired: bool = ai._try_skills(u,[u],b)
				r.info.keys = keys
				r.info.cast = ai.last_cast if fired else ""
				r.result = int(fired and ai.last_cast in keys)
	g.rounds.obj.r = null
	g._clear_world()
	g.free()
	return r
