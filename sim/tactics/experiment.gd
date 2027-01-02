extends RefCounted
## Experimental adapter for sim only. Does not import trace data, alter the world,
## issue player orders, change vision or consume an additional gameplay RNG.
const Meter = preload("res://sim/tactics/meter.gd")
## Frozen after the independent development cohort. See choose.py.
const SELECTED := {"zone":"trial4", "charge":"trial2", "rails":"trial4", "towers":"trial4", "crates":"trial4"}

class Captain extends Meter.TeamMeter:
	var tasks := {}
	var previous := {}
	var revision := ""
	var visible := []

	func update(d: float) -> void:
		var due: bool = t <= d and g.rounds.phase == "live"
		super.update(d)
		if not due:
			return
		var start := Time.get_ticks_usec()
		previous = tasks
		tasks = {}
		var o = g.rounds.obj
		var free := []
		visible = []
		for u in g.heroes:
			if u.dead:
				continue
			if u.team == team:
				if not u.ai.retreating and u.hp >= u.max_hp*0.25:
					free.append(u)
			elif u.targetable() and g.visible_to(u,team):
				visible.append(u)
		if not free.is_empty():
			if revision == "trial3":
				coordinate(o,free)
				micros += Time.get_ticks_usec()-start
				return
			match o.id:
				"zone": rotate(o,free)
				"charge":
					if revision=="trial1":
						deliver(o,free)
					else:
						screen(o,free)
				"rails": split(o,free)
				"crates": avoid(o,free)
		micros += Time.get_ticks_usec()-start

	func coordinate(o,free: Array) -> void:
		match o.id:
			"zone":
				# Only move a reserve if nobody is earning points. Keep a runner on the warning.
				var p: Vector2 = o.pos()
				var holder = take(free,p,"anchor")
				if holder.position.distance_to(p)>o.radius()-40:
					hold(holder,"anchor",p,p.move_toward(g.home_pos(team),65),o.radius()-25)
				if o.warned() and o.moves_in() < 7.5 and not free.is_empty():
					var next: Vector2 = o.zone_pos(o.next_id())
					var runner = take(free,next,"rotate")
					hold(runner,"rotate",next,next,180)
			"rails":
				split(o,free)
			"charge":
				screen(o,free)
				# Protect a loaded ally with a nearby free shield, not a cross-map chase.
				var loads := free.filter(func(u):return o.carried(u)>0)
				if loads.is_empty():
					return
				var courier = loads[0]
				if crowd(courier.position,620)==0:
					return
				var rests := free.filter(func(u):return o.carried(u)==0 and u.position.distance_to(courier.position)<630)
				if not rests.is_empty():
					var mate = take(rests,courier.position,"escort")
					hold(mate,"escort",courier.position,courier.position.move_toward(Vector2.ZERO,125),280,false)
			"crates":
				# Two openers with a travelling reserve. Abandon an isolated route before a 1v2.
				if o.crates.is_empty():
					return
				var safest = null
				var best := -INF
				for c in o.crates:
					var own := free.filter(func(u):return u.position.distance_to(c.pos)<790).size()
					var value: float = o.value(team,c.big) + 300*own-480*crowd(c.pos,790)
					if value>best:
						best = value
						safest = c
				for u in free:
					if u.hp>0.55*u.max_hp:
						continue
					if crowd(u.position,700)>=2 and u.position.distance_to(safest.pos)>800:
						tasks[u.uid] = {"job":"disengage","go":safest.pos,"urgent":true}

	func cost(u, p: Vector2, key: String) -> float:
		var c: float = u.position.distance_to(p)
		if previous.get(u.uid,{}).get("job","") == key:
			c -= 160.0
		return c

	func take(free: Array, p: Vector2, key: String):
		var pick = free[0]
		for u in free:
			if cost(u,p,key) < cost(pick,p,key):
				pick = u
		free.erase(pick)
		return pick

	func hold(u, key: String, p: Vector2, slot: Vector2, r: float, urgent := true) -> void:
		tasks[u.uid] = {"job":key,"centre":p,"at":_off_walls(slot),"inner":r,"urgent":urgent}

	func crowd(p: Vector2, radius: float) -> int:
		var n := 0
		for u in visible:
			if u.position.distance_to(p) < radius:
				n += 1
		return n

	func rotate(o,free: Array) -> void:
		if revision == "trial4":
			# Preserve the tank's old post. The spare goes only when one ally is already scoring.
			if o.warned() and o.moves_in()<8.0 and o.inside_n[team]>0:
				var spare := free.filter(func(u):return u.role()!="tank" and u.position.distance_to(o.pos())>o.radius())
				if not spare.is_empty():
					var dest: Vector2 = o.zone_pos(o.next_id())
					var scout = take(spare,dest,"rotate")
					hold(scout,"rotate",dest,dest,180)
			return
		var p: Vector2 = o.pos()
		var radius: float = o.radius()
		var keeper = take(free,p,"anchor")
		var home: Vector2 = g.home_pos(team)
		hold(keeper,"anchor",p,p+(home-p).normalized()*radius*0.32,radius-18)
		if o.warned() and o.moves_in() <= 8.0 and not free.is_empty():
			var next: Vector2 = o.zone_pos(o.next_id())
			var scout = take(free,next,"rotate")
			hold(scout,"rotate",next,next+(home-next).normalized()*80,150)
		for u in free:
			if revision != "trial1":
				var angle := 0.85 if u.role()=="support" else -0.85
				var near_side: Vector2 = (home-p).normalized().rotated(angle)
				hold(u,"cover",p,p+near_side*radius*0.88,radius+160,false)
				continue
			var dir: Vector2 = (home-p).normalized()
			var offset: Vector2 = dir.rotated(1.1)*radius*0.76 if u.role()=="support" else -dir*radius*0.8
			hold(u,"cover",p,p+offset,radius+100,false)

	func split(o,free: Array) -> void:
		var a: Vector2 = o.cart(team)
		var b: Vector2 = o.cart(1-team)
		var pair := []
		var best := INF
		for u in free:
			for v in free:
				if u == v:
					continue
				var c := cost(u,a,"push")+cost(v,b,"stop")
				if u.role()=="tank":
					c -= 135
				if c < best:
					best = c
					pair = [u,v]
		if pair.is_empty():
			pair.append(free[0])
		for i in pair.size():
			var u = pair[i]
			free.erase(u)
			var key := "push" if i==0 else "stop"
			var c := team if i==0 else 1-team
			tasks[u.uid] = o._stand(self,team,c,0.0,key)
			tasks[u.uid].urgent = true
		for u in free:
			var danger := crowd(a,700)
			var lane := team if danger >= 2 or (danger == 1 and pair[0].hp < pair[0].max_hp*0.55) else 1-team
			if revision != "trial1" and danger > 0:
				lane = team
			tasks[u.uid] = o._stand(self,team,lane,1.0,"help")
			tasks[u.uid].urgent = false

	func deliver(o,free: Array) -> void:
		var home: Vector2 = o.cannon(team)
		var lead = null
		for u in free.duplicate():
			if o.carried(u) == 0:
				continue
			free.erase(u)
			tasks[u.uid] = {"job":"bring","go":home,"urgent":true}
			if lead == null or o.carried(u) > o.carried(lead):
				lead = u
		if lead != null and not free.is_empty() and crowd(lead.position,760)>0:
			var escort = take(free,lead.position,"escort")
			hold(escort,"escort",lead.position,lead.position+(lead.position-home).normalized()*125,260)
		if not o.cells.is_empty() and not free.is_empty():
			var cell = o.cells[0]
			var best := INF
			for c in o.cells:
				for u in free:
					var v := cost(u,c.pos,"pick")
					if v < best:
						best = v
						cell = c
			var picker = take(free,cell.pos,"pick")
			tasks[picker.uid] = {"job":"pick","go":cell.pos,"urgent":true}
		for v in visible:
			if o.carried(v) and not free.is_empty():
				var stop = take(free,v.position,"intercept")
				var p: Vector2 = v.position.move_toward(o.cannon(1-team),130)
				hold(stop,"intercept",v.position,p,260)
		for u in free:
			var p: Vector2 = home if o.power[team] > 0 and crowd(home,620)>0 else Vector2.ZERO
			hold(u,"field",p,p+(u.position-p).normalized()*100,220,false)

	func screen(o,free: Array) -> void:
		# Keep the old pickup/delivery/guard priority. Use only idle midfielders for interception.
		if not o.cells.is_empty() or free.any(func(u):return o.carried(u)>0):
			return
		if o.power[team]>0 and crowd(o.cannon(team),740)>0:
			return
		for v in visible:
			if not free.is_empty() and o.carried(v)>0:
				var u = take(free,v.position,"intercept")
				if u.position.distance_to(v.position)<740:
					hold(u,"intercept",v.position,v.position.move_toward(o.cannon(1-team),100),290,false)

	func avoid(o,free: Array) -> void:
		for c in o.crates:
			var n := crowd(c.pos,600)
			if n < 2:
				continue
			var near := free.filter(func(u):return u.position.distance_to(c.pos)<600)
			if near.size() != 1:
				continue
			var u = near[0]
			var to: Vector2 = g.home_pos(team)
			for other in o.crates:
				if other.id != c.id and crowd(other.pos,600)==0:
					to = other.pos
			if revision != "trial1" and (to==g.home_pos(team) or u.hp>u.max_hp*0.6):
				continue
			tasks[u.uid] = {"job":"disengage","go":to,"urgent":true}

class Player extends Meter.HeroMeter:
	func _do_retreat(foe_heroes: Array, dest := Vector2.INF) -> void:
		super._do_retreat(foe_heroes,dest)
		# Cover an actual withdrawal, preserving the same retreat endpoint and skill priority.
		if g.brain(h.team).revision!="trial4" or mode!="move" or h.casting() or not h.charging.is_empty():
			return
		for u in foe_heroes:
			if h.position.distance_to(u.position) < h.atk_range()+u.radius and g.has_los(h.position,u.position):
				_guard(goal,u)
				break

	func _pick_target(foes: Array,brain):
		var wanted = super._pick_target(foes,brain)
		if brain==null or brain.revision!="trial4" or not _mark.is_empty() or wanted==null:
			return wanted
		if h.position.distance_to(wanted.position) <= h.atk_range()+wanted.radius:
			return wanted
		# A visible enemy already in range gets priority over chasing a distant focus.
		var low := INF
		for u in foes:
			if u.is_hero and u.targetable() and u.hp<low and g.has_los(h.position,u.position):
				if h.position.distance_to(u.position) <= h.atk_range()+u.radius:
					wanted = u
					low = u.hp
		return wanted

	func _update_retreat_brawl(hpf: float, near: int, brain) -> void:
		super._update_retreat_brawl(hpf,near,brain)
		if brain == null or brain.revision!="trial3" or retreating or near<1 or hpf>0.52:
			return
		var allies := 0
		for friend in g.team_heroes(h.team):
			if friend!=h and not friend.dead and friend.position.distance_to(h.position)<650:
				allies += 1
		if allies==0 and near>=2 and not _killable():
			_go_home = true
			retreating = true

	func _hold_zone(foes: Array, foe_heroes: Array, brain) -> bool:
		if g.rounds.phase != "live" or brain == null or not _mark.is_empty() or not _stance.is_empty():
			return super._hold_zone(foes,foe_heroes,brain)
		if g.rounds.obj.id == "towers":
			# A vulnerable building already in reach is a real siege window.
			for unit in foes:
				if not unit.is_hero and unit.is_structure() and unit.targetable() and not g.rounds.obj.shielded(unit):
					if unit.position.distance_to(h.position) < h.atk_range()+unit.radius and h.hp > h.max_hp*0.4:
						target = unit
						if brain.revision=="trial3":
							_guard(h.position,unit)
							return true
						break
			return super._hold_zone(foes,foe_heroes,brain)
		var task: Dictionary = brain.tasks.get(h.uid,{})
		if brain.revision!="trial1" and not task.is_empty():
			if brain.intent in ["regroup","retreat"] and not foe_heroes.is_empty():
				return super._hold_zone(foes,foe_heroes,brain)
			if task.has("go"):
				_fall_back(foe_heroes,task.go)
			else:
				_hold_area(task.centre,task.at,task.inner,task.inner+300,foes,foe_heroes,brain)
			return true
		if task.is_empty() or (brain.intent in ["regroup","retreat"] and not task.urgent):
			return super._hold_zone(foes,foe_heroes,brain)
		if task.has("go"):
			_hold_ground = true
			_guard(task.go, target)
			return true
		var radius := float(task.inner)
		if task.urgent and h.position.distance_to(task.centre) > radius:
			_guard(task.at,target)
		else:
			_hold_area(task.centre,task.at,radius,radius+285.0,foes,foe_heroes,brain)
		return true

static func attach(g,side: int,version: String) -> void:
	if version=="r7_final":
		load("res://sim/tactics/seventh.gd").attach(g,side,version)
		return
	if version=="r6":
		load("res://sim/tactics/sixth.gd").attach(g,side)
		return
	if version=="r5":
		load("res://sim/tactics/fifth.gd").attach(g,side)
		return
	if version=="r4":
		load("res://sim/tactics/fourth.gd").attach(g,side)
		return
	if version.begins_with("coach_"):
		var module = load("res://sim/tactics/academy.gd")
		module.attach(g,side,module.settings(version))
		return
	if version in ["handoff","spacing","joint","cover","relay","guard","follow"]:
		attach(g,side,"candidate")
		load("res://sim/tactics/response.gd").enable(g,side,version)
		return
	if version == "candidate":
		version = SELECTED.get(g.rounds.obj.id, "")
	if version not in ["trial1","trial2","trial3","trial4"]:
		push_error("Unknown trial "+version)
		return
	var b = Meter.transfer(g.brains[side], Captain.new())
	b.revision = version
	g.brains[side] = b
	for u in g.team_heroes(side):
		u.ai = Meter.transfer(u.ai,Player.new())
