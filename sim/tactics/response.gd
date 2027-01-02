extends RefCounted
## Second experiment, kept outside production. Tasks are refreshed by the normal
## team decision clock. No match seed, recorder, case id or future objective is an input.
const Lab = preload("res://sim/tactics/experiment.gd")
const Meter = preload("res://sim/tactics/meter.gd")
## Frozen development-only selection, reproducible with shortlist.py.
const SELECTED := {"zone": "candidate", "charge": "candidate", "rails": "relay", "towers": "spacing", "crates": "candidate"}

class Coordinator extends Lab.Captain:
	var variant := ""
	var progress := {}
	var section := 0

	func uses_jobs() -> bool:
		return variant in ["handoff","joint","cover","relay","guard"]

	func uses_range() -> bool:
		return variant in ["spacing","joint","cover","relay","guard"]

	# Feedback comes from actual positions on the next captain updates, never from a
	# scheduled arrival. A short period of fighting or turning does not lose a post.
	func feedback(u, key: String, p: Vector2, r: float) -> Dictionary:
		if section != g.rounds.round_n:
			progress.clear()
			section = g.rounds.round_n
		var record: Dictionary = progress.get(u.uid,{})
		var left: float = maxf(0, u.position.distance_to(p)-r)
		if key != record.get("job","") or left <= 0 or left+60 < float(record.get("best",INF)):
			record = {"job":key,"best":left,"at":g.t}
			progress[u.uid] = record
		return {"left":left, "stalled":left>0 and g.t-record.at>1.5}

	func travel(u, key: String, p: Vector2, r: float) -> float:
		var left: float = maxf(0, u.position.distance_to(p)-r)
		var seconds := left/maxf(1.0,u.move_speed())
		var record: Dictionary = progress.get(u.uid,{})
		if record.get("job","")==key and left>0 and g.t-record.at>1.5:
			seconds += 1.6
		elif previous.get(u.uid,{}).get("job","")==key:
			seconds -= 0.65
		if left==0:
			seconds -= 1.0
		return seconds + minf(1.5,u.stun)

	func reserve(u, name: String, p: Vector2, at: Vector2, r: float, urgent := true) -> void:
		hold(u,name,p,at,r,urgent)
		tasks[u.uid].feedback = feedback(u,name,p,r)

	func rotate(o,free: Array) -> void:
		if not uses_jobs() or variant in ["relay","guard"] or not o.warned():
			super.rotate(o,free)
			return
		if variant=="cover" and o.inside_n[team]==0:
			super.rotate(o,free)
			return
		var next: Vector2 = o.zone_pos(o.next_id())
		var anchor = take(free,o.pos(),"keep")
		if free.is_empty():
			return
		var scout = take(free,next,"rotate")
		var eta: float = scout.position.distance_to(next)/maxf(1,scout.move_speed())
		if o.moves_in()>clampf(eta+2.0,4.0,8.5):
			return
		# Explicitly retain the current circle when a second hero is available.
		reserve(anchor,"keep",o.pos(),o.pos().move_toward(g.home_pos(team),70),o.radius()-20)
		reserve(scout,"rotate",next,next.move_toward(g.home_pos(team),100),160)
		for u in free:
			var p: Vector2 = next if o.moves_in()<3 else o.pos()
			reserve(u,"cover",p,p.move_toward(g.home_pos(team),240),360,false)

	func split(o,free: Array) -> void:
		if not uses_jobs():
			super.split(o,free)
			return
		var a: Vector2 = o.cart(team)
		var b: Vector2 = o.cart(1-team)
		var best := INF
		var push = free[0]
		var stop = null
		for u in free:
			for v in free:
				if u==v:
					continue
				var t1 := travel(u,"push",a,o.radius())
				var t2 := travel(v,"stop",b,o.radius())
				var cost_now := maxf(t1,t2)+0.6*(t1+t2)
				if u.role()=="tank":
					cost_now -= 0.6
				if free.size()==3 and v.role()=="carry":
					cost_now += 2.4 if variant in ["cover","guard"] else 0.8
				if cost_now < best:
					best = cost_now
					push = u
					stop = v
		for u in free:
			var primary: bool = u==push or u==stop
			var lane: int = team if u==push else 1-team
			if not primary:
				var exposed: bool = crowd(a,820)>0 or push.hp<push.max_hp*0.5
				lane = team if exposed else 1-team
				if variant in ["cover","guard"] and u.role()=="carry":
					# Meet visible attackers on our half of the lane. The other two
					# heroes still push and block. Avoid leaving an empty cart.
					var threat = null
					var nearest := INF
					for foe in visible:
						var gap: float = foe.position.distance_to(a)
						if gap<nearest and gap<b.distance_to(a)*0.7:
							threat = foe
							nearest = gap
					if threat!=null:
						var screen_at: Vector2 = threat.position.move_toward(a,u.atk_range()*0.74)
						reserve(u,"screen",screen_at,screen_at,220,false)
						continue
					if o.state[team]>0 and o.state[1-team]>0:
						var ahead: Vector2 = a.move_toward(b,560)
						reserve(u,"screen",ahead,ahead,220,false)
						continue
			var key := "push" if u==push else "stop" if u==stop else "help"
			var post: Dictionary = o._stand(self,team,lane,0.0 if primary else 1.0,key)
			reserve(u,key,post.centre,post.at,post.inner,primary)
			tasks[u.uid].lane = lane

	func screen(o,free: Array) -> void:
		if not uses_jobs():
			super.screen(o,free)
			return
		var home: Vector2 = o.cannon(team)
		if variant=="guard":
			super.screen(o,free)
			if not o.cells.is_empty() or (o.power[team]>0 and crowd(home,740)>0):
				return
			# Keep resource collection and base defense. Divert one nearby
			# idle ally only on an exposed trip, leaving someone in midfield.
			var empty := free.filter(func(u):return o.carried(u)==0)
			if empty.size()<2 or visible.any(func(v):return o.carried(v)>0):
				return
			for carrier in free:
				if not o.carried(carrier) or crowd(carrier.position,680)==0:
					continue
				var meet: Vector2 = carrier.position.move_toward(home,carrier.move_speed()*0.7)
				var helper = take(empty,meet,"escort")
				if helper.position.distance_to(meet)<660:
					reserve(helper,"escort",meet,meet,150)
					tasks[helper.uid].carrier = carrier.uid
				return
			return
		var lead = null
		for u in free.duplicate():
			if not o.carried(u):
				continue
			var threatened := crowd(u.position,760)>0
			var collect_more: bool = not threatened and u.hp>u.max_hp*0.66 and o.carried(u)==1 \
				and o.power[team]<3 and o.cells.any(func(c):return c.pos.distance_to(u.position)<230)
			if collect_more:
				continue
			free.erase(u)
			reserve(u,"deliver",home,home,o.spot_r)
			if lead==null or o.carried(u)>o.carried(lead):
				lead = u
		if lead==null:
			if variant=="cover":
				for enemy in visible:
					if o.carried(enemy)==0 or enemy.position.distance_to(o.cannon(1-team))<o.spot_r:
						continue
					var near := free.filter(func(u):return o.carried(u)==0 and u.position.distance_to(enemy.position)<670)
					if near.is_empty():
						continue
					var blocker = take(near,enemy.position,"intercept")
					reserve(blocker,"intercept",enemy.position,enemy.position.move_toward(o.cannon(1-team),110),300)
					return
			super.screen(o,free)
			return
		# A guard already on the return route should not turn back as soon as
		# pursuit falls behind. Drop the reservation once the load is gone.
		var continuing: bool = variant=="relay" and free.any(func(v):
			return previous.get(v.uid,{}).get("carrier",-1)==lead.uid)
		if not free.is_empty() and (crowd(lead.position,760)>0 or continuing):
			var guard = take(free,lead.position,"escort")
			var pos: Vector2 = lead.position
			if variant=="relay":
				var meet := pos.move_toward(home,lead.move_speed()*0.7)
				reserve(guard,"escort",meet,meet,150)
				tasks[guard.uid].carrier = lead.uid
			else:
				reserve(guard,"escort",pos,pos.move_toward(Vector2.ZERO,120),270)
		if not free.is_empty() and not o.cells.is_empty():
			var closest := INF
			var pt := Vector2.ZERO
			for c in o.cells:
				for u in free:
					var gap := cost(u,c.pos,"pick")
					if gap<closest:
						closest = gap
						pt = c.pos
			var picker = take(free,pt,"pick")
			reserve(picker,"pick",pt,pt,o.PICK_R)
		for enemy in visible:
			if not free.is_empty() and o.carried(enemy)>0:
				var blocker = take(free,enemy.position,"intercept")
				reserve(blocker,"intercept",enemy.position,enemy.position.move_toward(o.cannon(1-team),160),300)
		for u in free:
			reserve(u,"screen",Vector2.ZERO,home.normalized()*170,300,false)

class Responder extends Lab.Player:
	var reason := ""
	var aim_position := Vector2.ZERO
	var local_post := false

	# Regrouping in a split arena can pull both lanes back despite local parity.
	# Keep the original low-health trip home and all explicit player orders.
	func _update_retreat_brawl(hpf: float, near: int, brain) -> void:
		super._update_retreat_brawl(hpf,near,brain)
		local_post = false
		if not retreating or _go_home or brain==null or brain.variant not in ["relay","guard"] or hpf<0.62 \
				or brain.intent!="regroup" or g.rounds.obj.id!="rails" or not _mark.is_empty():
			return
		var own := 1
		for mate in g.team_heroes(h.team):
			if mate!=h and not mate.dead and (mate.ai == null or not mate.ai.retreating) and mate.hp>0.45*mate.max_hp \
					and mate.position.distance_to(h.position)<720:
				own += 1
		var closest: float = minf(h.position.distance_to(g.rounds.obj.cart(0)),h.position.distance_to(g.rounds.obj.cart(1)))
		if near<=own and closest<740:
			retreating = false
			local_post = true

	func _try_pack() -> bool:
		var brain = g.brain(h.team)
		if brain.variant in ["cover","guard"] and not retreating and h.hp>=h.max_hp*0.4:
			var post: Dictionary = brain.tasks.get(h.uid,{})
			if post.get("job","") in ["deliver","push","rotate"] and post.get("feedback",{}).get("left",0)>0:
				return false
		return super._try_pack()

	func _hold_zone(foes: Array, opponents: Array, brain) -> bool:
		reason = "inherited"
		if g.rounds.phase!="live" or brain==null or not _mark.is_empty() or not _stance.is_empty():
			return super._hold_zone(foes,opponents,brain)
		var task: Dictionary = brain.tasks.get(h.uid,{})
		var job: String = task.get("job","")
		if local_post and job in ["push","stop"]:
			reason = "local_"+job
			_hold_area(task.centre,task.at,task.inner,task.inner+300,foes,opponents,brain)
			return true
		var escort: bool = brain.variant in ["relay","guard"] and job=="escort" and task.has("carrier")
		if brain.uses_jobs() and (job in ["deliver","pick"] or escort):
			reason = job
			aim_position = task.at
			_hold_ground = true
			if target!=null and _reachable(target) and _try_skills(target,foes,brain):
				return true
			_guard(task.at,target)
			return true
		if brain.uses_range() and (brain.variant not in ["relay","guard"] or g.rounds.obj.id in ["charge","rails"]) \
				and h.role()=="carry" and not opponents.is_empty() \
				and not job in ["push","stop","keep","rotate","escort"] and g.rounds.obj.id in ["rails","charge","towers"]:
			if spacing(opponents,foes,brain):
				return true
		# A mid-match handover can inherit a post from the preceding captain tick.
		if task.has("feedback") and job in ["push","stop","rotate","keep","escort","intercept"] and not retreating:
			var fb: Dictionary = task.feedback
			var vacant: bool = brain.variant in ["cover","guard"] and job in ["push","stop","keep","rotate"] and h.hp>0.5*h.max_hp
			if fb.left>0 and (fb.stalled or vacant or (target==null and opponents.is_empty())):
				reason = "return_"+job
				aim_position = task.at
				if vacant and target!=null and _reachable(target) and _try_skills(target,foes,brain):
					return true
				_guard(task.at,target)
				return true
		return super._hold_zone(foes,opponents,brain)

	func spacing(opponents: Array,foes: Array,brain) -> bool:
		var o = g.rounds.obj
		if o.id=="charge" and o.carried(h)>0:
			return false
		if o.id=="charge" and brain.variant=="guard" and (not o.cells.is_empty() \
				or (o.power[h.team]>0 and brain.crowd(o.cannon(h.team),740)>0)):
			return false
		if o.id=="towers" and target!=null and not target.is_hero and target.is_structure():
			return false
		var enemy = null
		var gap := INF
		for u in opponents:
			var d: float = h.position.distance_to(u.position)
			if d<gap and u.targetable() and g.has_los(h.position,u.position):
				enemy = u
				gap = d
		if enemy==null or gap>900:
			return false
		var allies := 0
		for ally in g.team_heroes(h.team):
			if not ally.dead and (ally.ai == null or not ally.ai.retreating) and ally.position.distance_to(h.position)<850:
				allies += 1
		var guarding: bool = brain.variant=="cover" and o.id=="rails" and h.position.distance_to(o.cart(h.team))<840
		if h.hp<h.max_hp*0.45 or (not guarding and allies<brain.crowd(h.position,850)):
			return false
		var melee: bool = h.def.melee
		if not melee and gap>=h.atk_range()*0.7 and gap<=h.atk_range():
			return false
		var distance: float = h.atk_range()*(0.8 if melee else 0.88)
		var at: Vector2 = enemy.position+(h.position-enemy.position).normalized()*distance
		if o.id=="towers":
			for b in o.towers[1-h.team]+[o.bases[1-h.team]]:
				if not b.dead and at.distance_to(b.position)<o.RANGE+80:
					return false
		target = enemy
		aim_position = brain._off_walls(at)
		reason = "close" if melee else "range"
		if _try_skills(enemy,foes,brain):
			return true
		_no_wait = true
		if melee:
			_attack(enemy,opponents,brain)
		else:
			_guard(aim_position,enemy)
		return true

static func enable(g, side: int, variant: String) -> void:
	if variant=="follow":
		variant = SELECTED.get(g.rounds.obj.id,"candidate")
		if variant=="candidate":
			return
	var captain = Meter.transfer(g.brains[side],Coordinator.new())
	captain.variant = variant
	g.brains[side] = captain
	for unit in g.team_heroes(side):
		if not unit.is_player:
			unit.ai = Meter.transfer(unit.ai,Responder.new())
