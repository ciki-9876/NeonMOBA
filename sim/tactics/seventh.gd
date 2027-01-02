extends RefCounted
## Simulation-only team tactics. Decisions use public objectives, our own
## party and the existing sight snapshot. The engine keeps control of the
## clocks, skill checks, movement, damage, visibility and player orders.
const Sixth = preload("res://sim/tactics/sixth.gd")
const Meter = preload("res://sim/tactics/meter.gd")

class Captain extends Sixth.Captain:
	func plan(o) -> void:
		if period!=g.rounds.round_n:
			duty.clear()
			escort_for = -1
			escort_until = -1.0
			watched = -1
			period = g.rounds.round_n
		last_duty = duty
		duty = {}
		short_team = false
		var ready := []
		for u in g.team_heroes(team):
			if u.dead:
				short_team = true
			elif available(u) and u.stun<1.1 and u.hp>u.max_hp*0.34 and (not u.ai.retreating or u.hp>=u.max_hp*0.46):
				ready.append(u)
		if ready.is_empty():
			return
		match o.id:
			"zone": occupy(o,ready)
			"crates": secure(o,ready)
			"rails": relieve(o,ready,short_team)
			"towers":
				if short_team:
					super.recover(o,ready)
				breach(o,ready)

	func rim(u, p: Vector2, r: float) -> Vector2:
		var from: Vector2 = (u.position-p).normalized()
		var back: Vector2 = (g.home_pos(team)-p).normalized()
		var best := INF
		var chosen := p
		for dir in [from, back, back.rotated(0.94), back.rotated(-0.94), back.rotated(1.57), back.rotated(-1.57)]:
			var at: Vector2 = _off_walls(p+dir*(r-54))
			if at.distance_to(p) > r-30:
				continue
			var cost: float = at.distance_to(u.position)+at.distance_to(g.home_pos(team))*0.22
			if g.terrain.walk_blocked(u.position,at,u.radius):
				cost += 195
			for foe in visible:
				var d: float = foe.position.distance_to(at)
				cost += clampf(foe.atk_range()+120-d, 0, 320)*0.78 + maxf(0,245-d)
			if cost < best:
				chosen = at
				best = cost
		return chosen

	# Keep the active circle scoring. Send a healthy runner during the
	# warning. Under pressure a lone defender can withdraw to the next ring.
	func occupy(o, ready: Array) -> void:
		if ready.is_empty():
			return
		var p: Vector2 = o.pos()
		var r: float = o.radius()
		var best := INF
		var anchor = null
		for u in ready:
			var cost: float = eta(u,p,"stand") + (1-u.hp/u.max_hp)*(1.9 if o.warned() else 2.2)
			if not o.warned():
				# A healthy tank can take over from an injured backliner.
				if u.role()=="tank" and u.hp>=u.max_hp*0.57:
					cost -= 0.92
				elif u.hp<u.max_hp*0.56 and crowd(p,680)>0:
					cost += 1.05
			if o.inside(u):
				cost -= 1.3
			if last_duty.get(u.uid,{}).get("job","") == "advance":
				cost += 1.8 if o.warned() else -0.8
			if cost < best:
				anchor = u
				best = cost
		ready.erase(anchor)
		var spare = null
		if o.warned():
			var next: Vector2 = o.zone_pos(o.next_id())
			var radius: float = o.zones[o.next_id()][2]
			var remaining: float = o.moves_in()
			var danger := crowd(p,670)
			var under_fire: bool = danger>=2 or (danger==1 and anchor.hp<anchor.max_hp*0.58)
			var fallback: float = maxf(0,anchor.position.distance_to(next)-radius*0.5)/maxf(1,anchor.move_speed())
			var delay: float = clampf(fallback+0.85,2.35,7.5)
			if under_fire or not o.inside(anchor) or last_duty.get(anchor.uid,{}).get("job","")=="advance":
				delay = clampf(fallback+2.8,6.35,o.WARN)
			if ready.is_empty() and remaining<=delay:
				ready.append(anchor)
				anchor = null
			if not ready.is_empty():
				best = INF
				for u in ready:
					var cost: float = eta(u,next,"advance")+1.8*(1-u.hp/u.max_hp)
					if last_duty.get(u.uid,{}).get("job","")=="advance":
						cost -= 0.75
					if cost<best:
						spare = u
						best = cost
				var travel: float = maxf(0.0,spare.position.distance_to(next)-radius*0.5)/maxf(1,spare.move_speed())
				var padding := 3.15
				var lead := clampf(travel+padding,o.LEAVE+1.55,o.WARN)
				if g.terrain.walk_blocked(spare.position,next,spare.radius):
					lead += 0.85
				if danger>1 or short_team:
					lead = maxf(lead,6.2)
				if remaining <= lead or last_duty.get(spare.uid,{}).get("job","") == "advance":
					order(spare,"advance",next,rim(spare,next,radius),radius-22)
					ready.erase(spare)
					if remaining < 3.5 and not ready.is_empty():
						var reserve = nearest(ready,next,"advance")
						order(reserve,"advance",next,next.move_toward(g.home_pos(team),90),radius-22)
						ready.erase(reserve)
		if anchor != null:
			var at := rim(anchor,p,r)
			var pressure := crowd(at,570)
			var outnumbered := pressure > local_count(at,ready,820)+1
			if not (outnumbered and anchor.hp < anchor.max_hp*0.52 and not o.inside(anchor)):
				order(anchor,"stand",p,at,r-22)
		if short_team:
			for u in ready:
				var back: Vector2 = (g.home_pos(team)-p).normalized()
				var post := p + back.rotated(1.12 if u.role()=="support" else -1.14)*(r+30)
				order(u,"wing",p,post,r+130)

	func relieve(o, ready: Array, _missing: bool) -> void:
		var group := fit(ready,0.36)
		if group.is_empty():
			return
		var home: Vector2 = o.cart(team)
		var other: Vector2 = o.cart(1-team)
		if group.size()==1:
			var u = group[0]
			if o.state[1-team] and u.position.distance_to(other)+390<u.position.distance_to(home) and safe(u,other,group):
				order(u,"stop",other,o._stand(self,team,1-team,0.0,"stop").at,o.radius()-18)
			else:
				order(u,"push",home,o._stand(self,team,team,0.0,"push").at,o.radius()-18)
			return
		# Re-evaluate a pair of assignments together so a replacement
		# cannot strand both carts. Keep a combat flex if available.
		var best := INF
		var a = null
		var b = null
		for x in group:
			for y in group:
				if x == y:
					continue
				var left := eta(x,home,"push")
				var right := eta(y,other,"stop")
				var cost := maxf(left,right)+0.95*left+0.42*right
				if x.role()=="tank":
					cost -= 0.55
				if y.role()=="carry":
					cost += 3.4
				if x.hp<x.max_hp*0.53:
					cost += 0.48
				if y.hp<y.max_hp*0.47:
					cost += 0.48
				if x.position.distance_to(home)<=o.radius():
					cost -= 1.5
				if y.position.distance_to(other)<=o.radius():
					cost -= 1.0
				if cost<best:
					best = cost
					a = x
					b = y
		order(a,"push",home,o._stand(self,team,team,0.0,"push").at,o.radius()-18)
		order(b,"stop",other,o._stand(self,team,1-team,0.0,"stop").at,o.radius()-18)
		for u in group:
			if u==a or u==b:
				continue
			var defend: bool = crowd(home,815)>0 or a.hp<0.6*a.max_hp or u.role()=="carry"
			var c := team if defend else 1-team
			# A long walk or a wounded defender often leaves a lane vacant.
			if o.state[team]==0 and a.position.distance_to(home)>o.radius()+140:
				c = team
			elif o.state[1-team]==1 and o.state[team]!=0 and b.hp<b.max_hp*0.53 and a.hp>a.max_hp*0.6:
				c = 1-team
			var aux: Dictionary = o._stand(self,team,c,0.85,"relief")
			var primary = a if c==team else b
			var danger: bool = primary.hp<primary.max_hp*0.57 or primary.position.distance_to(aux.centre)>o.radius()+185
			var dir: Vector2 = o.way(c) if c==team else -o.way(c)
			if danger:
				var side: Vector2 = (u.position-aux.centre).normalized()
				var next: Vector2 = aux.centre+side*o.radius()*0.58
				if g.terrain.walk_blocked(u.position,next,u.radius):
					next = aux.at
				order(u,"backup",aux.centre,next,aux.inner)
			else:
				var site: Vector2 = aux.centre+dir*(180 if u.def.melee else 115)
				order(u,"relief",aux.centre,site,aux.inner+125)

	# Fall back to ordinary lane AI whenever a shield closes. Commit only
	# with a surviving wave and enough support at the structure.
	func breach(o,ready: Array) -> void:
		var best := INF
		var actor = null
		var tower = null
		for tm in [1-team,team]:
			for lane in 2:
				var b = o.ahead_of(tm,lane)
				if b.dead or o.shielded(b):
					continue
				for u in ready:
					var cost := eta(u,b.position,"siege")
					if u.hp<0.46*u.max_hp or cost>5.5:
						continue
					if tm==team:
						var wave := 0
						for m in o.soldiers(team,lane):
							if m.position.distance_to(b.position)<=o.RANGE:
								wave += 1
						if wave==0 or not safe(u,b.position,ready):
							continue
						if u.role()=="tank":
							cost -= 0.4
						cost += 0.68
					if cost<best:
						best = cost
						tower = b
						actor = u
		if actor!=null:
			var extent: float = minf(actor.atk_range()*0.72,350)
			if tower.team==team:
				extent = 160
			var dir: Vector2 = (actor.position-tower.position).normalized()
			order(actor,"siege",tower.position,tower.position+dir*extent,o.RANGE-32)
			duty[actor.uid].tower = tower

	# Kills decide this map. A wounded or crowned player can break away
	# from an outnumbered contest. Keep the order briefly to avoid circling.
	func secure(o,ready: Array) -> void:
		if short_team:
			super.recover(o,ready)
		if o.crates.is_empty():
			return
		var live: Array = g.team_heroes(team).filter(func(u):return not u.dead)
		var refuge = null
		var top := -INF
		var avoid := []
		for c in o.crates:
			var n := local_count(c.pos,live,625)
			var danger := crowd(c.pos,625)
			if n>0 and danger>n:
				avoid.append(c)
				continue
			if danger>n:
				continue
			var u = nearest(ready,c.pos,"open")
			var benefit: float = o.value(team,c.big)*0.001+0.23*n-0.5*danger-0.23*eta(u,c.pos,"open")
			if benefit>top:
				top = benefit
				refuge = c
		for c in avoid:
			var u = nearest(ready,c.pos,"escape")
			if u.position.distance_to(c.pos)>635:
				continue
			var danger := crowd(c.pos,625)
			if u.hp>u.max_hp*0.62 and o.crown!=u:
				continue
			if u.hp>u.max_hp*0.5 and o.crown!=u and c.by==team and c.hold[team]>0.9:
				continue
			var home: Vector2 = g.home_pos(team)
			var away: Vector2 = (u.position-c.pos).normalized()
			var back: Vector2 = (home-c.pos).normalized()
			var at: Vector2 = c.pos+(away*0.35+back).normalized()*790
			if refuge!=null and u.position.distance_to(refuge.pos)>400:
				var path: Vector2 = (refuge.pos-u.position).normalized()
				if path.dot(away)>-0.24:
					at = refuge.pos
			var previous_order: Dictionary = last_duty.get(u.uid,{})
			var timeout: float = previous_order.get("release",g.t+1.15)
			order(u,"escape",c.pos,at,165)
			duty[u.uid].release = timeout
		for u in ready:
			var old: Dictionary = last_duty.get(u.uid,{})
			if old.get("job","")=="escape" and not duty.has(u.uid) and g.t<old.release and u.position.distance_to(old.centre)<720 and crowd(old.centre,680)>0:
				duty[u.uid] = old
		if refuge==null:
			return
		var free := ready.filter(func(u):return duty.get(u.uid,{}).get("job","")!="escape")
		if free.is_empty():
			return
		if o.crates.size()>1 and avoid.is_empty():
			return
		var opener = nearest(free,refuge.pos,"open")
		if opener.hp<opener.max_hp*0.43 or eta(opener,refuge.pos,"open")>4.0:
			return
		order(opener,"open",refuge.pos,refuge.pos,o.DROP_R)

class Player extends Sixth.Player:
	func assignment(brain) -> Dictionary:
		var task := super.assignment(brain)
		if task.is_empty():
			return {}
		var o = g.rounds.obj
		match task.job:
			"stand":
				if task.centre != o.pos():
					return {}
			"advance":
				if not o.warned() or o.zone_pos(o.next_id())!=task.centre:
					return {}
			"open":
				if not o.crates.any(func(c):return c.pos==task.centre):
					return {}
			"siege":
				if not is_instance_valid(task.tower) or task.tower.dead or o.shielded(task.tower):
					return {}
		return task

	func _update_retreat_brawl(hpf: float, near: int, brain) -> void:
		super._update_retreat_brawl(hpf,near,brain)
		if not retreating or _go_home or brain==null or brain.intent!="regroup" or hpf<0.46:
			return
		var post := assignment(brain)
		if post.is_empty():
			return
		var pressure: int = brain.crowd(post.at,530)
		if post.job=="siege":
			if pressure<=(1 if hpf<0.68 else 2) or hpf>=0.76:
				retreating = false
			return
		if post.job not in ["stand","advance","push","stop","backup","relief","open","wing"]:
			return
		if pressure<=(1 if hpf<0.58 else 2) or hpf>=0.74:
			retreating = false
		elif hpf>=0.51 and post.job=="advance" and brain.crowd(post.at,510)<=1:
			retreating = false

	func skirmish(task: Dictionary,foes: Array, opponents: Array, brain) -> bool:
		if h.role()!="carry" or opponents.is_empty() or h.hp<h.max_hp*0.46:
			return false
		var o = g.rounds.obj
		var job: String = task.get("job","")
		if job=="siege":
			return false
		if job=="backup" and h.position.distance_to(task.centre)>task.inner:
			return false
		if job in ["push","stop"] and h.position.distance_to(task.centre)>task.inner+220:
			return false
		var closest = null
		var d := INF
		for u in opponents:
			var distance: float = u.position.distance_to(h.position)
			if distance < d and u.targetable() and g.has_los(u.position,h.position):
				d = distance
				closest = u
		if closest==null or d>minf(880,h.atk_range()+h.move_speed()*3.2):
			return false
		var melee: bool = h.def.melee
		var desired: float = h.atk_range()*(0.76 if melee else 0.83)
		var dest: Vector2 = closest.position.move_toward(h.position,desired)
		if not melee and d < desired:
			dest = closest.position+(h.position-closest.position).normalized()*desired
		if job!="relief" and not task.is_empty() and dest.distance_to(task.centre)>maxf(h.position.distance_to(task.centre)+115,task.inner+220):
			return false
		if melee and brain.crowd(closest.position,520)>1 and h.hp<h.max_hp*0.67:
			return false
		if o.id=="towers":
			for b in o.towers[1-h.team]+[o.bases[1-h.team]]:
				if not b.dead and dest.distance_to(b.position)<o.RANGE+70:
					return false
		if job!="relief" and d<h.atk_range()+15 and (melee or d>desired*0.78):
			return false
		reason = "r7_spacing"
		aim_position = brain._off_walls(dest)
		_hold_ground = true
		target = closest
		if (o.id=="rails" or d<h.atk_range()) and _try_skills(closest,foes,brain):
			return true
		if d <= h.atk_range() and job=="relief":
			_no_wait = true
			_attack(closest,opponents,brain)
		else:
			_guard(aim_position,closest)
		return true

	func _hold_zone(foes: Array, opponents: Array, brain) -> bool:
		if brain==null or g.rounds.phase!="live" or retreating or not _stance.is_empty() or not _mark.is_empty():
			return super._hold_zone(foes,opponents,brain)
		var task := assignment(brain)
		if g.rounds.obj.id in ["rails","towers"] and skirmish(task,foes,opponents,brain):
			return true
		if task.is_empty() or task.job=="recover":
			return super._hold_zone(foes,opponents,brain)
		reason = "r7_"+str(task.job)
		aim_position = task.at
		var inside: bool = h.position.distance_to(task.centre) <= task.inner
		if task.job=="escape":
			_fall_back(opponents,task.at)
			return true
		if task.job=="siege":
			if task.tower.team!=h.team and task.tower in foes:
				target = task.tower
			if inside and task.tower.team==h.team:
				_hold_area(task.centre,task.at,task.inner,task.inner+240,foes,opponents,brain)
				return true
		if inside and task.job=="wing":
			_hold_area(task.centre,task.at,task.inner,task.inner+230,foes,opponents,brain)
			return true
		if inside and task.job in ["stand","push","stop","backup","relief"]:
			_hold_area(task.centre,task.at,task.inner,task.inner+225,foes,opponents,brain)
			return true
		_hold_ground = true
		if not inside:
			var dist: float = h.position.distance_to(task.at)
			if dist>340 and task.job in ["advance","open"]:
				_move(task.at)
				return true
			if dist>330 and task.job in ["push","stop","backup"]:
				_guard(task.at,target)
				return true
		if target!=null and _reachable(target) and _try_skills(target,foes,brain):
			return true
		_guard(task.at,target)
		return true

class ChargeCaptain extends Sixth.Captain:
	func plan(o) -> void:
		if o.id!="charge":
			super.plan(o)
			return
		if period!=g.rounds.round_n:
			watched = -1
			duty.clear()
			period = g.rounds.round_n
		short_team = false
		last_duty = duty
		duty = {}
		var healthy := []
		var loaded := []
		var free := []
		for u in g.team_heroes(team):
			if u.dead:
				short_team = true
				continue
			if u.is_player or u.ai==null or not u.ai._mark.is_empty() or not u.ai._stance.is_empty():
				continue
			if o.carried(u)>0:
				loaded.append(u)
			if not available(u) or u.stun>1.05 or u.hp < u.max_hp*0.32:
				continue
			healthy.append(u)
			if not o.carried(u):
				free.append(u)
		var base: Vector2 = o.cannon(team)
		var rival: Vector2 = o.cannon(1-team)
		var lead = carrier(o,loaded)
		for u in loaded:
			if healthy.has(u):
				order(u,"deliver",base,clear_route(u,base,o.spot_r),o.spot_r)
		if free.is_empty():
			return
		# Assign a single collector. Avoid needless crossovers and let
		# a healthy frontliner take a contested cell when ETAs are close.
		var best := INF
		var actor = null
		var cell := Vector2.ZERO
		for c in o.cells:
			for u in free:
				var d: float = u.position.distance_to(c.pos)
				var travel: float = d/maxf(u.move_speed(),1.0)
				var cost: float = travel + 0.53*(1-u.hp/u.max_hp)
				var old: Dictionary = last_duty.get(u.uid,{})
				if old.get("job","")=="pick" and old.centre==c.pos:
					cost -= 0.26
				if u.role()=="carry" and not u.def.melee:
					cost += 0.72
				if lead!=null and old.get("job","")=="escort" and d>260 and lead.position.distance_to(base)<640:
					cost += 1.1
				if u.role()=="tank":
					cost -= 0.22
				if d>490 and u.hp<0.51*u.max_hp and crowd(c.pos,620)>1:
					continue
				if cost<best:
					best = cost
					actor = u
					cell = c.pos
		if actor!=null:
			order(actor,"pick",cell,cell,o.PICK_R)
			free.erase(actor)
		if free.is_empty():
			return
		# Keep one healthy player between the carrier and the firing lane.
		# Healing runners still merit protection but their movement is theirs.
		if lead!=null:
			var critical: bool = o.carried(lead)>=2 or o.power[team]+o.carried(lead)>=o.FULL
			if crowd(lead.position,690)>0 or crowd(base,550)>0:
				watched = lead.uid
				until = g.t+4.4
			var close_call: bool = (watched==lead.uid and g.t<until) or critical
			if close_call:
				var partner = null
				var cover := Vector2.ZERO
				best = INF
				for u in free:
					if u.hp<u.max_hp*0.37 or u.position.distance_to(rival)<o.spot_r:
						continue
					var offset: float = o.spot_r+minf(215,u.atk_range()*0.48)
					# When a running fight reaches the artillery ring, cover
					# the inside approach rather than circling out in midfield.
					if lead.position.distance_to(base)<630:
						offset = o.spot_r + minf(85,u.atk_range()*0.30)
					var at: Vector2 = base.move_toward(lead.position,offset)
					if lead.position.distance_to(base)>720:
						at = lead.position.move_toward(base,250)
					var path: Vector2 = (lead.position-base).normalized()
					var normal := path.orthogonal()
					var width: float = maxf(lead.radius+u.radius+42,155.0)
					var keep: Dictionary = last_duty.get(u.uid,{})
					var sign_side: float = -1.0 if (u.position-base).dot(normal)<0 else 1.0
					if keep.get("job","")=="escort" and keep.get("carrier",-1)==lead.uid:
						sign_side = -1.0 if (keep.at-base).dot(normal)<0 else 1.0
					var ahead: float = (at-base).length()
					if lead.position.distance_to(base)<=720:
						ahead = maxf(o.spot_r,sqrt(maxf(0,offset*offset-width*width)))
					at = _off_walls(base+path*ahead+normal*(width*sign_side))
					if absf((at-base).dot(normal))<lead.radius+u.radius+18:
						at = _off_walls(base+path*ahead-normal*(width*sign_side))
					var cost := eta(u,at,"escort")
					if u.role()=="support":
						cost -= 0.54
					elif u.role()=="tank" and not critical:
						cost += 0.5
					if cost<best and cost < 4.65:
						best = cost
						partner = u
						cover = at
				if partner!=null:
					order(partner,"escort",cover,cover,135)
					duty[partner.uid].carrier = lead.uid
					free.erase(partner)
		if free.is_empty():
			return
		# Intercept the most reachable exposed battery. A deep pursuit
		# needs spare protection or a high-value threat.
		best = INF
		var runner = null
		var enemy = null
		for foe in visible:
			var n: int = o.carried(foe)
			if n==0:
				continue
			for u in free:
				var cost := eta(u,foe.position,"cut")
				if cost>3.4 or (cost>1.5 and u.hp<=0.5*u.max_hp):
					continue
				if foe.position.distance_to(rival)<360 and free.size()==1 and actor==null:
					continue
				cost -= 0.7*n
				if u.def.melee:
					cost -= 0.2
				if cost<best:
					enemy = foe
					runner = u
					best = cost
		if runner!=null:
			order(runner,"cut",enemy.position,enemy.position.move_toward(rival,102),220)
			duty[runner.uid].foe = enemy
			free.erase(runner)
		if free.is_empty():
			return
		if actor==null:
			var mid = nearest(free,Vector2.ZERO,"mid")
			for u in free:
				if u.role()=="tank" and eta(u,Vector2.ZERO,"mid")<eta(mid,Vector2.ZERO,"mid")+0.82:
					mid = u
			order(mid,"mid",Vector2.ZERO,base.normalized()*45,o.radius())
			free.erase(mid)
		for u in free:
			if crowd(base,575)>0 and o.power[team]>0:
				order(u,"defend",base,base,o.spot_r)
			elif u.position.distance_to(rival)>o.spot_r+95 or o.power[1-team]==0:
				var depth: float = 0.64*u.atk_range()
				var angle: float = 0.47 if u.role()=="support" else -0.47
				var at := base.normalized().rotated(angle)*depth
				order(u,"line",at,at,180)

	# A nearby ally on our line of travel can pin a runner against a
	# friendly body. Use a short lateral waypoint only while obstructed.
	func clear_route(u,base: Vector2,radius: float) -> Vector2:
		var forward: Vector2 = (base-u.position).normalized()
		var normal := forward.orthogonal()
		if u.position.distance_to(base)<radius+52:
			return base
		for mate in g.team_heroes(team):
			if mate==u or mate.dead:
				continue
			var rel: Vector2 = mate.position-u.position
			var span: float = mate.radius+u.radius+24
			var dist := forward.dot(rel)
			var side := normal.dot(rel)
			if dist<5 or dist>span+68 or absf(side)>=span:
				continue
			var dir := -1.0 if side>0 else 1.0
			var goal: Vector2 = u.position+forward*minf(132,dist)+normal*dir*(span+28)
			if not g.terrain.walk_blocked(u.position,goal,u.radius):
				return goal
		return base

class ChargePlayer extends Sixth.Player:
	func assignment(brain) -> Dictionary:
		var post := super.assignment(brain)
		if post.is_empty() or g.rounds.obj.id!="charge":
			return post
		if g.rounds.obj.carried(h)>0 and post.job!="deliver":
			return {}
		if post.job=="cut":
			var foe = post.foe
			if not is_instance_valid(foe) or not foe.targetable() or not g.visible_to(foe,h.team) or not g.rounds.obj.carried(foe):
				return {}
		return post

	func _update_retreat_brawl(hpf: float,near: int,brain) -> void:
		super._update_retreat_brawl(hpf,near,brain)
		if not retreating or _go_home or brain==null or brain.intent!="regroup" or hpf<0.43:
			return
		var task := assignment(brain)
		if task.is_empty():
			return
		var danger: int = brain.crowd(task.at,560)
		if task.job in ["deliver","escort","defend"] or danger<=1 or hpf>=0.72 or (danger<=2 and hpf>0.54):
			retreating = false

	func _do_retreat(foes: Array, dest := Vector2.INF) -> void:
		# A carrier escaping past a clear friendly cannon can drop the
		# load en route to healing. Never turn back or override an order.
		var brain = g.brain(h.team)
		if brain!=null and dest==Vector2.INF and g.rounds.obj.id=="charge" and _stance.is_empty() and _mark.is_empty():
			var o = g.rounds.obj
			var base: Vector2 = o.cannon(h.team)
			var home: Vector2 = g.home_pos(h.team)
			if o.carried(h)>0 and brain.crowd(base,405)==0 and base.distance_to(home)<h.position.distance_to(home):
				if h.position.distance_to(base)+base.distance_to(home) < h.position.distance_to(home)+125:
					dest = base
		super._do_retreat(foes,dest)

	func duel(opp: Array,foes: Array,brain) -> bool:
		if h.role()!="carry" or h.hp<0.43*h.max_hp:
			return false
		var foe = null
		var gap := INF
		for u in opp:
			var d: float = h.position.distance_to(u.position)
			if d<gap and u.targetable() and g.has_los(u.position,h.position):
				foe = u
				gap = d
		if foe==null or gap>845 or (gap>670 and h.position.length()>670):
			return false
		var close: bool = h.def.melee
		var melee: bool = close and gap>h.atk_range()
		if close and gap>520 and h.hp<0.57*h.max_hp:
			return false
		var spacing: float = 0.79*h.atk_range()
		var site: Vector2 = foe.position+(h.position-foe.position).normalized()*spacing
		if site.length()>750 and site.length()>h.position.length():
			return false
		target = foe
		_no_wait = true
		if _try_skills(foe,foes,brain):
			return true
		if melee or (not close and gap<spacing*0.78):
			_guard(brain._off_walls(site),foe)
		else:
			_attack(foe,opp,brain)
		return true

	func _hold_zone(foes: Array,opp: Array,brain) -> bool:
		if brain==null or g.rounds.phase!="live" or retreating or not _stance.is_empty() or not _mark.is_empty():
			return super._hold_zone(foes,opp,brain)
		var post := assignment(brain)
		var name: String = post.get("job","")
		var o = g.rounds.obj
		if not o.carried(h) and name in ["line","mid",""] and duel(opp,foes,brain):
			return true
		if post.is_empty():
			return super._hold_zone(foes,opp,brain)
		reason = "r7_"+name
		aim_position = post.at
		var gap: float = h.position.distance_to(post.at)
		if name=="cut":
			target = post.foe
			if target in opp and h.position.distance_to(target.position)<725 and h.hp>0.5*h.max_hp:
				_no_wait = true
				if _try_skills(target,foes,brain):
					return true
				var intercept: Vector2 = target.position.move_toward(o.cannon(1-h.team),100)
				if h.def.melee or h.position.distance_to(target.position)>h.atk_range()*0.86:
					_guard(brain._off_walls(intercept),target)
				else:
					_attack(target,opp,brain)
				return true
		if name in ["line","mid","defend"] and gap<post.inner+130:
			_hold_area(post.centre,post.at,post.inner,post.inner+350,foes,opp,brain)
			return true
		_hold_ground = true
		if name=="pick" and gap<220:
			_guard(post.at,target)
			return true
		if target!=null and _reachable(target) and _try_skills(target,foes,brain):
			return true
		_guard(post.at,target)
		return true

static func attach(g,side: int,policy: String) -> void:
	if policy!="r7_final" or g.team_heroes(side).any(func(u):return u.is_player):
		return
	Sixth.attach(g,side)
	upgrade(g,side,policy)

# For causal replays only. Transfer the existing timers, orders and RNG state.
static func upgrade(g,side: int,policy: String) -> void:
	if policy!="r7_final" or g.team_heroes(side).any(func(u):return u.is_player):
		return
	var battery: bool = g.rounds.obj.id=="charge"
	var captain = ChargeCaptain.new() if battery else Captain.new()
	g.brains[side] = Meter.transfer(g.brains[side],captain)
	for u in g.team_heroes(side):
		var player = ChargePlayer.new() if battery else Player.new()
		u.ai = Meter.transfer(u.ai,player)
