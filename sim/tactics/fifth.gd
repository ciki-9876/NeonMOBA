extends RefCounted
## Optional R5 participant. Reuses the unchanged R3 controller when there is
## no special assignment, and the R4 cart planner before casualty relief.
const Fourth = preload("res://sim/tactics/fourth.gd")
const Academy = preload("res://sim/tactics/academy.gd")
const Meter = preload("res://sim/tactics/meter.gd")

class Captain extends Fourth.Captain:
	var short_team := false

	func plan(o) -> void:
		# R4's plan dispatches convoy / relieve / recover virtually.
		short_team = g.team_heroes(team).any(func(u):return u.dead)
		super.plan(o)

	func available(u) -> bool:
		return u.ai!=null and not u.is_player and not u.ai._go_home and u.ai._stance.is_empty() and u.ai._mark.is_empty()

	func fit(ready: Array, health: float) -> Array:
		return ready.filter(func(u):return available(u) and u.hp>=u.max_hp*health and u.stun<1.1)

	func local_count(p: Vector2, ready: Array, radius: float) -> int:
		var n := 0
		for u in ready:
			if u.position.distance_to(p)<=radius:
				n += 1
		return n

	# Choose a brief, recoverable task before asking the whole team to wait.
	# Safety is local to the destination. Only captain-visible heroes count.
	func safe(u, p: Vector2, ready: Array) -> bool:
		var opposition := crowd(p,660)
		if opposition==0:
			return true
		if u.hp<0.52*u.max_hp:
			return false
		var support := local_count(p,ready,780)
		if u.position.distance_to(p)>780:
			support += 1
		return opposition<=support

	func carrier(o, ready: Array):
		var lead = null
		for u in ready:
			if o.carried(u)>0 and (lead==null or o.carried(u)>o.carried(lead)):
				lead = u
		return lead

	func convoy(o, ready: Array, missing: bool) -> void:
		# Start from the R3 pickup / stealing / cannon priorities. Intervene
		# only for a live pickup, a nearby screen or a vacant midfield post.
		var runners := fit(ready,0.35)
		var lead = carrier(o,runners)
		var free := runners.filter(func(u):return o.carried(u)==0)
		var home: Vector2 = o.cannon(team)
		var saving := false
		if lead!=null:
			saving = o.power[team]+o.carried(lead)>=o.FULL
			if missing or saving or o.carried(lead)>=2:
				order(lead,"deliver",home,home,o.spot_r)
		if free.is_empty():
			return
		# Give an exposed cell to one nearby collector. Do not chase a loose
		# cell on the far side, nor interrupt a second pickup by our runner.
		var best := INF
		var picker = null
		var spot := Vector2.ZERO
		for c in o.cells:
			if lead!=null and not duty.has(lead.uid) and lead.position.distance_to(c.pos)<290:
				continue
			for u in free:
				var cost := eta(u,c.pos,"pick")
				if cost<best and cost<(3.6 if missing else 1.85) and safe(u,c.pos,runners):
					best = cost
					picker = u
					spot = c.pos
		if picker!=null:
			order(picker,"pick",spot,spot,o.PICK_R)
			free.erase(picker)
		if free.is_empty():
			return
		if lead==null:
			if missing and picker==null:
				contest_mid(o,free,runners)
			return
		# Reserve a midfielder first. Leave the existing R3 goalie at a
		# threatened cannon, and leave an active thief at the other end.
		var guards := fit(free,0.44)
		var under_fire: bool = crowd(home,620)>0 and o.power[team]>0
		if picker==null and not guards.is_empty():
			var mid = nearest(guards,Vector2.ZERO,"mid")
			if mid.position.length()<640 and safe(mid,Vector2.ZERO,runners) and not (under_fire and guards.size()==1):
				order(mid,"mid",Vector2.ZERO,Vector2.ZERO,o.radius())
				guards.erase(mid)
		if guards.is_empty() or crowd(lead.position,580)==0:
			return
		var meet: Vector2 = lead.position.move_toward(home,lead.move_speed()*0.60)
		if lead.position.distance_to(home)<o.spot_r+285:
			meet = home.move_toward(lead.position,o.spot_r*0.65)
		var guard = nearest(guards,meet,"escort")
		if guard.position.distance_to(meet)>470 or guard.position.distance_to(o.cannon(1-team))<o.spot_r:
			return
		if guard.position.distance_to(home)>lead.position.distance_to(home)+100 and not saving:
			return
		if not under_fire or meet.distance_to(home)<400:
			order(guard,"escort",meet,meet,150)
			duty[guard.uid].carrier = lead.uid

	func contest_mid(o, free: Array, ready: Array) -> void:
		var goal := Vector2.ZERO
		var actor = nearest(free,goal,"mid")
		for enemy in visible:
			if o.carried(enemy)>0 and enemy.position.length()<680 and actor.position.distance_to(enemy.position)<690:
				goal = enemy.position
				break
		if eta(actor,goal,"mid")<3.8 and safe(actor,goal,ready):
			order(actor,"mid",goal,goal,o.radius())

	func relieve(o,ready: Array,missing: bool) -> void:
		if not missing:
			super.relieve(o,ready,false)
			return
		var team_up := fit(ready,0.40)
		if team_up.is_empty():
			return
		super.relieve(o,team_up,true)
		var home: Vector2 = o.cart(team)
		var other: Vector2 = o.cart(1-team)
		# While understaffed, avoid two long crossovers. Keep one on
		# each cart when both objectives can be covered safely.
		if team_up.size()==2 and o.state[1-team]!=0:
			var best := INF
			var pusher = null
			var blocker = null
			for i in 2:
				var a = team_up[i]
				var b = team_up[1-i]
				if not safe(a,home,[a]) or not safe(b,other,[b]):
					continue
				if o.inside(b) and not o.inside(a) and not b.ai.retreating:
					continue
				var t1 := eta(a,home,"push")
				var t2 := eta(b,other,"stop")
				var cost := maxf(t1,t2)+0.65*t1+0.2*t2
				if cost<best:
					best = cost
					pusher = a
					blocker = b
			if pusher!=null:
				var own_post: Dictionary = o._stand(self,team,team,0.0,"push")
				var other_post: Dictionary = o._stand(self,team,1-team,0.0,"stop")
				order(pusher,"push",home,own_post.at,own_post.inner)
				order(blocker,"stop",other,other_post.at,other_post.inner)
				return
		# Avoid moving the existing pusher away to repair a different gap.
		# If R4 could cover only one lane, use a spare on the open lane.
		var held := false
		var blocked := false
		for post in duty.values():
			held = held or post.job=="push"
			blocked = blocked or post.job=="stop"
		var spares := team_up.filter(func(u):return not duty.has(u.uid))
		if not held and not spares.is_empty():
			var u = nearest(spares,home,"push")
			if safe(u,home,team_up):
				var p: Dictionary = o._stand(self,team,team,0.0,"push")
				order(u,"push",home,p.at,p.inner)
				spares.erase(u)
				held = true
		if held and not blocked and o.state[1-team]!=0 and not spares.is_empty():
			var u = nearest(spares,other,"stop")
			if eta(u,other,"stop")<3.3 and safe(u,other,team_up):
				var p: Dictionary = o._stand(self,team,1-team,0.0,"stop")
				order(u,"stop",other,p.at,p.inner)

	func recover(o,ready: Array) -> void:
		var group := fit(ready,0.43)
		if group.is_empty():
			return
		var dest := Vector2.ZERO
		var radius := 0.0
		var best := INF
		var actor = null
		match o.id:
			"zone":
				dest = o.pos()
				radius = o.radius()-22
				actor = nearest(group,dest,"recover")
				if o.warned() and o.moves_in()<eta(actor,dest,"recover")+1.3:
					return
				if not safe(actor,dest,group):
					return
			"towers":
				for lane in 2:
					var b = o.ahead_of(1-team,lane)
					if b.dead or o.shielded(b):
						continue
					var defender = nearest(group,b.position,"recover")
					var cost: float = eta(defender,b.position,"recover")+float(b.hp)/b.max_hp
					if cost<best and safe(defender,b.position,group):
						best = cost
						actor = defender
						dest = b.position
						radius = 400.0
				# A friendly wave can cover the withdrawal if neither base
				# is open. Stay on our side of it, out of enemy tower range.
				if actor==null:
					for lane in 2:
						var target = o.ahead_of(team,lane)
						for m in o.soldiers(team,lane):
							var p: Vector2 = m.position.move_toward(g.home_pos(team),160)
							if p.distance_to(target.position)<o.RANGE+240:
								continue
							var ally = nearest(group,p,"recover")
							var delay := eta(ally,p,"recover")
							if delay<best and delay<2.5 and safe(ally,p,group):
								best = delay
								actor = ally
								dest = p
								radius = 245.0
			"crates":
				for c in o.crates:
					var opener = nearest(group,c.pos,"recover")
					if not safe(opener,c.pos,group) or crowd(c.pos,580)>0:
						continue
					var cost := maxf(eta(opener,c.pos,"recover"),float(o.WARN)-c.t)-0.6*float(o.value(team,c.big))
					if cost<best:
						best = cost
						actor = opener
						dest = c.pos
						radius = o.DROP_R
		if actor==null or eta(actor,dest,"recover")>4.3:
			return
		order(actor,"recover",dest,dest.move_toward(g.home_pos(team),radius*0.42),radius)

class Player extends Fourth.Player:
	func assignment(brain) -> Dictionary:
		var post := super.assignment(brain)
		if post.is_empty():
			return {}
		var o = g.rounds.obj
		if o.id=="charge" and post.job in ["mid","escort"] and o.carried(h)>0:
			return {}
		if post.job=="recover":
			if not g.team_heroes(h.team).any(func(u):return u.dead):
				return {}
			if o.id=="crates" and not o.crates.any(func(c):return c.pos==post.centre):
				return {}
			if o.id=="zone" and o.pos()!=post.centre:
				return {}
		return post

	func _update_retreat_brawl(hpf: float, near: int, brain) -> void:
		super._update_retreat_brawl(hpf,near,brain)
		if not retreating or _go_home or hpf<0.54 or brain==null or not brain.short_team or brain.intent!="regroup":
			return
		var post := assignment(brain)
		if post.is_empty():
			return
		# Leaving a bad local fight for a clear objective can itself be a
		# retreat. Do not turn toward a pursuer or cancel a healing trip.
		var dest: Vector2 = post.centre
		var presence: int = brain.crowd(dest,620)
		if presence>1 or (presence==1 and (post.job not in ["push","stop"] or hpf<0.70)):
			return
		for foe in brain.visible:
			var offset: Vector2 = foe.position-h.position
			if offset.length()<590 and offset.dot(dest-h.position)>0 and foe.position.distance_to(dest)>420:
				return
		retreating = false

static func attach(g,side: int) -> void:
	Academy.attach(g,side,{})
	g.brains[side] = Meter.transfer(g.brains[side],Captain.new())
	for u in g.team_heroes(side):
		if not u.is_player:
			u.ai = Meter.transfer(u.ai,Player.new())
