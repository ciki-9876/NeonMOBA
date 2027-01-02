extends RefCounted
## Optional fourth-round controller. Uses the same clocks and profiles as coach_00.
const Academy = preload("res://sim/tactics/academy.gd")
const Meter = preload("res://sim/tactics/meter.gd")

class Captain extends Academy.Coach:
	var duty := {}
	var last_duty := {}
	var period := -1
	var escort_for := -1
	var escort_until := -1.0

	func update(d: float) -> void:
		var due: bool = t <= d and g.rounds.phase == "live"
		super.update(d)
		if not due:
			return
		var start := Time.get_ticks_usec()
		plan(g.rounds.obj)
		micros += Time.get_ticks_usec() - start

	func plan(o) -> void:
		if period != g.rounds.round_n:
			duty.clear()
			escort_for = -1
			escort_until = -1.0
			period = g.rounds.round_n
		last_duty = duty
		duty = {}
		var ready := []
		var missing := false
		for u in g.team_heroes(team):
			if u.dead:
				missing = true
				continue
			if u.is_player or u.ai == null or u.ai._go_home or u.hp < u.max_hp * 0.30:
				continue
			if u.ai.retreating and (intent != "regroup" or u.hp < u.max_hp * 0.55):
				continue
			ready.append(u)
		if ready.is_empty():
			return
		if o.id == "charge":
			convoy(o, ready, missing)
		elif o.id == "rails":
			relieve(o, ready, missing)
		elif missing:
			recover(o, ready)

	func order(u, job: String, p: Vector2, dest: Vector2, r: float) -> void:
		duty[u.uid] = {"job":job, "centre":p, "at":_off_walls(dest), "inner":r}

	func eta(u, p: Vector2, job: String) -> float:
		var cost_s: float = u.position.distance_to(p) / maxf(u.move_speed(), 1.0)
		if last_duty.get(u.uid,{}).get("job","") == job:
			cost_s -= 0.48
		return cost_s + minf(1.2, u.stun) + (0.35 if u.busy() else 0.0)

	func nearest(ready: Array, p: Vector2, job: String):
		var best = null
		var shortest := INF
		for u in ready:
			var delay := eta(u,p,job)
			if delay < shortest:
				shortest = delay
				best = u
		return best

	# Do not volunteer a lone survivor for an outnumbered fight.
	func support_at(p: Vector2, ready: Array) -> bool:
		var own := 0
		for u in ready:
			if u.position.distance_to(p) < 780:
				own += 1
		return crowd(p,680) <= maxi(1,own)

	func convoy(o, ready: Array, missing: bool) -> void:
		var home: Vector2 = o.cannon(team)
		var free := []
		var lead = null
		for u in ready:
			if o.carried(u) == 0:
				free.append(u)
				continue
			if lead == null or o.carried(u)>o.carried(lead) or (o.carried(u)==o.carried(lead) and crowd(u.position,710)>crowd(lead.position,710)):
				lead = u
		if lead == null:
			escort_for = -1
			if missing:
				collect(o,free)
			return
		var at_risk := crowd(lead.position,640)>0
		var continuing: bool = escort_for == lead.uid and g.t < escort_until
		# Retain normal pickup and stealing when the carrier can stack safely.
		if not at_risk and not continuing and not missing and o.carried(lead)<2 and o.power[team]+o.carried(lead)<o.FULL:
			return
		# A runner on top of a second cell should finish the pickup unless
		# the current load can fire or there is a defender on top of them.
		if o.carried(lead)==1 and o.power[team]+1<o.FULL and crowd(lead.position,320)==0:
			for c in o.cells:
				if lead.position.distance_to(c.pos)<185 and c.t>=o.POP:
					return
		order(lead,"deliver",home,home,o.spot_r)
		if at_risk:
			escort_for = lead.uid
			escort_until = g.t + 1.2
		if not free.is_empty() and (at_risk or continuing):
			# Keep the only nearby collector on a loose cell.
			if free.size()==1:
				for c in o.cells:
					if free[0].position.distance_to(c.pos)<300 and lead.position.distance_to(c.pos)>360:
						order(free[0],"pick",c.pos,c.pos,o.PICK_R)
						return
			# Intercept ahead of the runner. Close to home, cover the cannon
			# itself rather than following a moving target from behind.
			var meet: Vector2 = lead.position.move_toward(home,lead.move_speed()*0.9)
			if lead.position.distance_to(home)<o.spot_r+410:
				meet = home.move_toward(lead.position,o.spot_r*0.55)
			var candidates := free.filter(func(u):return u.hp>=u.max_hp*0.40)
			if candidates.is_empty():
				return
			var guard = nearest(candidates,meet,"escort")
			var gap: float = guard.position.distance_to(meet)
			if gap <= 920:
				order(guard,"escort",meet,meet,155)
				duty[guard.uid].carrier = lead.uid
				free.erase(guard)
		if not free.is_empty() and duty.size()>1:
			collect(o,free)
			# Do not have the default planner send a second escort. Leave
			# a midfielder in position for the next spawn or interception.
			for u in free:
				if not duty.has(u.uid) and u.position.length()<640 and (o.power[team]==0 or crowd(home,650)==0) and o.power[1-team]<2 and crowd(Vector2.ZERO,680)<=1:
					order(u,"mid",Vector2.ZERO,Vector2.ZERO,o.radius())

	func collect(o, free: Array) -> void:
		var best := INF
		var picker = null
		var spot := Vector2.ZERO
		for c in o.cells:
			if not support_at(c.pos,free):
				continue
			for u in free:
				var time := eta(u,c.pos,"pick")
				if time < best:
					picker = u
					best = time
					spot = c.pos
		if picker!=null and best < 4.2:
			order(picker,"pick",spot,spot,o.PICK_R)

	func relieve(o,ready: Array,missing: bool) -> void:
		var home: Vector2 = o.cart(team)
		var other: Vector2 = o.cart(1-team)
		var own_safe := support_at(home,ready)
		var contest := support_at(other,ready)
		var keeper = null
		for u in ready:
			if o.inside(u) and u.hp>=u.max_hp*0.42 and not u.ai.retreating:
				keeper = u
				break
		if keeper!=null and not missing and o.state[team]!=0 and intent!="regroup":
			return
		var best := INF
		var push = null
		var stop = null
		# A stopped cart needs the first healthy arrival. Never send
		# the last available pusher across the map to replace a blocker.
		for u in ready:
			var arrival := eta(u,home,"push")
			if u==keeper:
				arrival -= 1.0
			if u.hp < u.max_hp*0.46:
				arrival += 1.4
			for v in ready:
				if v==u and ready.size()>1:
					continue
				var cost_s := arrival
				if v!=u:
					cost_s += eta(v,other,"stop") * (0.48 if o.state[1-team] else 0.15)
				if cost_s<best:
					best = cost_s
					push = u
					stop = v if v!=u else null
		if push==null:
			return
		if own_safe or (keeper!=null and push==keeper):
			var p: Dictionary = o._stand(self,team,team,0.0,"push")
			order(push,"push",home,p.at,p.inner)
		if stop!=null and contest and o.state[1-team]!=0 and stop.hp>=stop.max_hp*0.42:
			var b: Dictionary = o._stand(self,team,1-team,0.0,"stop")
			order(stop,"stop",other,b.at,b.inner)
		elif not own_safe and keeper==null and contest and o.state[1-team]!=0:
			var blocker = nearest(ready,other,"stop")
			var b: Dictionary = o._stand(self,team,1-team,0.0,"stop")
			order(blocker,"stop",other,b.at,b.inner)

	func recover(o,ready: Array) -> void:
		var p := Vector2.ZERO
		var radius := 0.0
		match o.id:
			"zone":
				p = o.pos()
				radius = o.radius()-20
			"towers":
				# Refill a threatened friendly lane. Never redirect a survivor
				# into the enemy tower's range just to follow a wave.
				var risk := INF
				for lane in 2:
					var b = o.ahead_of(1-team,lane)
					if b.dead or o.shielded(b):
						continue
					var health: float = b.hp/b.max_hp
					if health<risk:
						risk = health
						p = b.position
						radius = 420.0
			"crates":
				var best := INF
				for c in o.crates:
					if crowd(c.pos,680)>0:
						continue
					var opener = nearest(ready,c.pos,"recover")
					var time := eta(opener,c.pos,"recover")
					if time<best:
						best = time
						p = c.pos
						radius = o.DROP_R
		if radius<=0 or not support_at(p,ready):
			return
		var hero = nearest(ready,p,"recover")
		if hero.position.distance_to(p) > 1150:
			return
		if o.id=="zone" and o.warned() and o.moves_in()<2.0:
			return
		order(hero,"recover",p,p.move_toward(g.home_pos(team),radius*0.48),radius)

class Player extends Academy.Competitor:
	func assignment(brain) -> Dictionary:
		if brain==null or g.rounds.phase!="live" or _go_home or not _stance.is_empty() or not _mark.is_empty():
			return {}
		var post: Dictionary = brain.duty.get(h.uid,{})
		if post.is_empty():
			return {}
		var o = g.rounds.obj
		if post.job=="deliver" and not o.carried(h):
			return {}
		if post.job=="pick" and (o.carried(h)>0 or not o.cells.any(func(c):return c.pos==post.centre)):
			return {}
		if post.job=="escort":
			for u in g.team_heroes(h.team):
				if u.uid==post.carrier and not u.dead and o.carried(u)>0:
					return post
			return {}
		return post

	func _update_retreat_brawl(hpf: float, near: int, brain) -> void:
		super._update_retreat_brawl(hpf,near,brain)
		if not retreating or hpf<0.55 or brain==null or brain.intent!="regroup":
			return
		var post := assignment(brain)
		if post.is_empty() or post.job=="pick":
			return
		var allies := 1
		for u in g.team_heroes(h.team):
			if u!=h and not u.dead and u.hp>=u.max_hp*0.45 and u.position.distance_to(h.position)<780:
				allies += 1
		if near<=allies or (post.job=="deliver" and h.position.distance_to(post.centre)<580):
			retreating = false

	func _try_pack() -> bool:
		if not retreating and h.hp>h.max_hp*0.48 and not assignment(g.brain(h.team)).is_empty():
			return false
		return super._try_pack()

	func _hold_zone(foes: Array,opponents: Array,brain) -> bool:
		var task := assignment(brain)
		if task.is_empty() or retreating:
			return super._hold_zone(foes,opponents,brain)
		reason = "r4_"+str(task.job)
		aim_position = task.at
		if task.job in ["push","stop","recover","mid"] and h.position.distance_to(task.centre)<=task.inner:
			_hold_area(task.centre,task.at,task.inner,task.inner+285,foes,opponents,brain)
			return true
		_hold_ground = true
		if target!=null and _reachable(target) and _try_skills(target,foes,brain):
			return true
		_guard(task.at,target)
		return true

static func attach(g,side: int) -> void:
	Academy.attach(g,side,{})
	g.brains[side] = Meter.transfer(g.brains[side],Captain.new())
	for u in g.team_heroes(side):
		if not u.is_player:
			u.ai = Meter.transfer(u.ai,Player.new())
