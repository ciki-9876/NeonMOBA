extends RefCounted
## R6 only changes charge and zone. Branches start as R5 and use the same
## decision clocks, visibility and health gates when switched mid-match.
const Fifth = preload("res://sim/tactics/fifth.gd")
const Meter = preload("res://sim/tactics/meter.gd")

class Captain extends Fifth.Captain:
	var policy6 := "adaptive"
	var watched := -1
	var until := -1.0
	var watch_round := -1

	func convoy(o,ready: Array,missing: bool) -> void:
		super.convoy(o,ready,missing)
		if policy6=="r5":
			return
		if watch_round!=g.rounds.round_n:
			watched = -1
			watch_round = g.rounds.round_n
		var active := fit(ready,0.35)
		var lead = carrier(o,active)
		if lead==null:
			watched = -1
			return
		var home: Vector2 = o.cannon(team)
		var threatened := crowd(lead.position,620)>0
		if threatened:
			watched = lead.uid
			until = g.t+1.25
		if not threatened and (watched!=lead.uid or g.t>until):
			return
		var urgent: bool = o.power[team]+o.carried(lead)>=o.FULL or o.carried(lead)>1 or crowd(home,570)>0
		# Let the existing midfield fight resolve before committing a
		# partner to the final approach. Earlier help is for high value loads.
		if policy6!="screen" and not urgent and lead.position.distance_to(home)>o.spot_r+510:
			return
		# Preserve the chosen runner and existing pickup. Only use a second
		# free hero when R5 has reserved a collector or a midfielder.
		var retained := false
		var guard = null
		var best := INF
		var meet: Vector2 = lead.position.move_toward(home,lead.move_speed()*0.75)
		if lead.position.distance_to(home)<o.spot_r+380:
			meet = home.move_toward(lead.position,o.spot_r*0.55)
		for u in active:
			var job: String = duty.get(u.uid,{}).get("job","")
			if job in ["mid","pick"]:
				retained = true
				if policy6!="screen":
					continue
			if o.carried(u)>0 or u.hp<u.max_hp*0.45 or u.position.distance_to(o.cannon(1-team))<=o.spot_r:
				continue
			if u.position.distance_to(meet)>(740 if urgent else 595):
				continue
			if u.position.distance_to(home)>lead.position.distance_to(home)+190 and not urgent:
				continue
			if u.position.distance_to(home)<320 and crowd(home,580)>0 and meet.distance_to(home)>510:
				continue
			var cost := eta(u,meet,"escort")
			if cost<best:
				best = cost
				guard = u
		if guard==null or (not retained and policy6!="screen"):
			return
		if not duty.has(lead.uid) and o.cells.any(func(c):return c.pos.distance_to(lead.position)<290):
			return
		if lead.position.distance_to(home)<o.spot_r+290 or (urgent and lead.position.distance_to(home)<o.spot_r+440):
			order(lead,"deliver",home,home,o.spot_r)
		order(guard,"escort",meet,meet,145)
		duty[guard.uid].carrier = lead.uid

	func recover(o,ready: Array) -> void:
		if o.id!="zone" or policy6=="r5":
			super.recover(o,ready)
			return
		var group := fit(ready,0.43)
		if group.is_empty():
			return
		var p: Vector2 = o.pos()
		var r: float = o.radius()
		var back: Vector2 = (g.home_pos(team)-p).normalized()
		var anchor = null
		var slot := p
		var best := INF
		var pressure := 0
		var time_to_edge := INF
		# Approach the nearer scoring edge on our half. Sample several
		# points for terrain clearance and visible enemy attack coverage.
		for turn in [0.0,-0.68,0.68,-1.24,1.24]:
			var at: Vector2 = _off_walls(p+back.rotated(turn)*maxf(0,r-60))
			if at.distance_to(p)>r-30:
				continue
			var danger := 0
			for foe in visible:
				var gap: float = foe.position.distance_to(at)
				if gap<foe.atk_range()+70:
					danger += 1
				if gap<200:
					danger += 1
			for u in group:
				var travel := eta(u,at,"edge")
				var cost: float = travel+danger*0.66+(1.0-u.hp/u.max_hp)*2.2
				if o.inside(u):
					cost -= 1.25
				if cost<best:
					best = cost
					anchor = u
					slot = at
					pressure = danger
					time_to_edge = travel
		if anchor==null or (o.warned() and o.moves_in()<maxf(1.8,time_to_edge+1.0)):
			return
		var foes := crowd(p,680)
		var hp: float = anchor.hp/anchor.max_hp
		var post := policy6
		if post=="adaptive":
			var supported := local_count(slot,group,820)>=2
			var exposed: bool = foes>group.size() and not o.inside(anchor)
			var can_take: bool = hp>=0.52 and time_to_edge<3.5 and (pressure<2 or (hp>=0.72 and pressure<=3 and supported))
			if exposed and not supported and (hp<0.78 or pressure>0 or time_to_edge>1.35):
				can_take = false
			if o.rule!="any" and foes>group.size():
				can_take = false
			if foes==0 or can_take or (o.inside(anchor) and hp>=0.56):
				post = "edge"
			elif group.size()>1 and hp>=0.5:
				post = "rally"
			else:
				post = "withdraw"
		if post=="edge":
			order(anchor,"edge",p,slot,r-20)
			duty[anchor.uid].safe_step = pressure<=1 or hp>=0.72
			for u in group:
				if u!=anchor and foes>group.size() and u.position.distance_to(slot)<820:
					var near: Vector2 = slot+back*235
					if crowd(near,360)==0:
						order(u,"rally",p,near,120)
		else:
			var stage: Vector2 = slot+back*(280 if post=="rally" else 570)
			if crowd(stage,390)>0:
				stage += back*245
			for u in group:
				if u.position.distance_to(p)<r+890:
					order(u,post,p,stage,140)

class Player extends Fifth.Player:
	func assignment(brain) -> Dictionary:
		var post := super.assignment(brain)
		if post.is_empty() or post.job not in ["edge","rally","withdraw"]:
			return post
		if g.rounds.obj.pos()!=post.centre or not g.team_heroes(h.team).any(func(u):return u.dead):
			return {}
		return post

	func _update_retreat_brawl(hpf: float, near: int, brain) -> void:
		super._update_retreat_brawl(hpf,near,brain)
		if brain==null or brain.intent!="regroup" or not retreating or _go_home:
			return
		var post := assignment(brain)
		if not post.is_empty() and post.job=="edge" and post.safe_step and hpf>=0.57:
			retreating = false

	func _do_retreat(foes: Array,dest := Vector2.INF) -> void:
		var post := assignment(g.brain(h.team))
		if dest==Vector2.INF and not post.is_empty() and post.job in ["rally","withdraw"]:
			dest = post.at
		super._do_retreat(foes,dest)

	func _hold_zone(foes: Array,opponents: Array,brain) -> bool:
		var post := assignment(brain)
		if not post.is_empty() and post.job=="withdraw":
			_fall_back(opponents,post.at)
			return true
		return super._hold_zone(foes,opponents,brain)

static func attach(g,side: int) -> void:
	Fifth.attach(g,side)
	if g.rounds.obj.id not in ["charge","zone"]:
		return
	g.brains[side] = Meter.transfer(g.brains[side],Captain.new())
	for u in g.team_heroes(side):
		if not u.is_player:
			u.ai = Meter.transfer(u.ai,Player.new())
