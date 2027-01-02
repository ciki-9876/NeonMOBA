extends RefCounted
## Sim-only implementation of the continuous proficiency proposal. No resources,
## world statistics, training saves, hero configuration or player inputs are edited.
const Lab = preload("res://sim/tactics/experiment.gd")
const Response = preload("res://sim/tactics/response.gd")
const Meter = preload("res://sim/tactics/meter.gd")

class Coach extends Response.Coordinator:
	var weights := {}
	var has_spare := false

	func rotate(o,free: Array) -> void:
		if weights.is_empty() or not o.warned() or free.size()<2 or o.moves_in()>weights.advance:
			super.rotate(o,free)
			return
		var p: Vector2 = o.pos()
		var next: Vector2 = o.zone_pos(o.next_id())
		var keeper = take(free,p,"anchor")
		var runner = take(free,next,"scout")
		if keeper.hp<0.42*keeper.max_hp and crowd(p,700)>1:
			return
		reserve(keeper,"anchor",p,p.move_toward(g.home_pos(team),65),o.radius()-25)
		reserve(runner,"scout",next,next.move_toward(g.home_pos(team),70),160)

	func screen(o,free: Array) -> void:
		super.screen(o,free)
		if weights.is_empty() or weights.escort<=0:
			return
		var home: Vector2 = o.cannon(team)
		var courier = null
		var idle := []
		for u in free:
			if o.carried(u)>0:
				if courier==null or o.carried(u)>o.carried(courier):
					courier = u
			elif not tasks.has(u.uid):
				idle.append(u)
		if idle.is_empty() or courier==null or crowd(courier.position,720)==0:
			return
		if o.power[team]>0 and crowd(home,700)>0:
			return
		var meet: Vector2 = courier.position.move_toward(home,courier.move_speed()*0.55)
		var candidates := idle.filter(func(u):
			return u.position.distance_to(meet)<weights.escort and not o.cells.any(func(c):
				return c.pos.distance_to(u.position)<310))
		if not candidates.is_empty():
			var guard = take(candidates,meet,"shadow")
			reserve(guard,"shadow",meet,meet,180)

	func travel(u,key: String,p: Vector2,r: float) -> float:
		var eta := super.travel(u,key,p,r)
		if not weights.is_empty() and key=="stop" and u.role()=="carry" and has_spare:
			eta += weights.flex
		return eta

	func split(o,free: Array) -> void:
		has_spare = free.size()>2
		super.split(o,free)
		if weights.is_empty() or weights.flex<1.0:
			return
		var cart: Vector2 = o.cart(team)
		for u in free:
			if u.role()!="carry" or tasks.get(u.uid,{}).get("job","")!="help":
				continue
			var nearest = null
			for foe in visible:
				if foe.position.distance_to(cart)<870 and (nearest==null or \
						foe.position.distance_to(cart)<nearest.position.distance_to(cart)):
					nearest = foe
			if nearest!=null:
				var meet: Vector2 = nearest.position.move_toward(cart,u.atk_range()*0.8)
				reserve(u,"support",meet,meet,180,false)
			elif o.state[team] and o.state[1-team]:
				var mid: Vector2 = cart.move_toward(o.cart(1-team),430)
				reserve(u,"support",mid,mid,200,false)

class Competitor extends Response.Responder:
	var mastery := 0.6
	var temperament := 0.0
	var attacking := false
	var limit_points := 20.0

	func apply_profile(p: Dictionary, swing := {}) -> void:
		mastery = clampf(Profiles.proficiency(p,h.hid)*0.01,0,1)
		temperament = clampf(float(p.get("risk_style",0)),-1,1)
		limit_points = 10.0+10.0*mastery
		var model: Dictionary = p.duplicate(true)
		# Neutralize the legacy stage multiplier. Reuse the existing reaction,
		# mechanics, awareness, judgement, teamwork curves and pressure events.
		model.prof = {h.hid:60}
		for k in Profiles.ATTRS:
			if k!="composure":
				var value := float(p.attrs[k])+float(swing.get(k,0.0))
				model.attrs[k] = clampf(value,1,limit_points)
		super.apply_profile(model)
		profile = p

	func meta(s: String) -> Dictionary:
		var info := super.meta(s)
		if info.is_empty():
			return info
		if info.has("prefer_status") or info.has("setup_status"):
			if _roll(["sequence",s],3)>mastery:
				info = info.duplicate()
				info.erase("prefer_status")
				info.erase("setup_status")
		# Less familiar players sometimes spend a group ultimate on one enemy.
		if s=="r" and attacking and float(info.get("min_heroes",2))>1 \
				and _roll("ult_patience",3)>mastery:
			info = info.duplicate()
			info.min_heroes = 1
		return info

	func _try_skills(t,foes: Array,brain) -> bool:
		attacking = true
		var cast := super._try_skills(t,foes,brain)
		attacking = false
		return cast

	func _ready_skill(s: String,tgt) -> bool:
		if not super._ready_skill(s,tgt):
			return false
		if attacking and "escape" in _roles(s) and h.hp<h.max_hp*0.65 and not _killable():
			for key in ["q","w","e","r"]:
				if s!=key and "escape" in _roles(key) and h.ready_error(key)=="":
					return true
			if _roll("save_escape",2.5)<mastery:
				return false
		return true

	func _lead(u,speed: float) -> Vector2:
		# Only a currently targetable unit whose movement is actually observed.
		var pos := super._lead(u,speed)
		return u.position.lerp(pos,0.55+0.45*mastery)

	func _cast(s: String, tgt, pos: Vector2) -> String:
		var aim := str(meta(s).get("aim","target"))
		if attacking and tgt==null and aim=="target" and target!=null and target.is_hero \
				and h.sdef[s].type in ["point","unit_or_point"] and g.visible_to(target,h.team):
			var speed: float = h.sv(s,"speed")
			var time: float = clampf(h.position.distance_to(target.position)/speed,0,0.8) if speed>0 else 0.3
			pos += target.vel*(time*(0.55+0.45*mastery)-0.3)
		return super._cast(s,tgt,pos)

	func _kite(u,d: float) -> void:
		super._kite(u,d)
		if h.def.melee or not is_instance_valid(u) or u.dead or not g.has_los(h.position,u.position):
			return
		var gap: Vector2 = h.position-u.position
		if gap.length() < h.atk_range()*(0.52+0.34*mastery):
			var step: Vector2 = (h.ctl_move+gap.normalized()*0.9).limit_length(1)
			if g.terrain==null or not g.terrain.no_ground(h.position+step*40,h.radius):
				h.ctl_move = step

	func _retreat_limit(near: int) -> float:
		return super._retreat_limit(near)*(1.0-temperament*0.18)

	func _update_retreat_brawl(hpf: float, near: int, brain) -> void:
		super._update_retreat_brawl(hpf,near,brain)
		if brain==null or brain.weights.is_empty() or _go_home or brain.intent!="regroup" \
				or not _mark.is_empty() or not _stance.is_empty() or near==0:
			return
		var floor_hp: float = brain.weights.health
		if local_post and hpf<floor_hp:
			retreating = true
			local_post = false
		if not retreating or hpf<floor_hp:
			return
		var post: Dictionary = brain.tasks.get(h.uid,{})
		if post.get("job","") not in ["push","stop","anchor","scout","shadow"] \
				or h.position.distance_to(post.centre)>700:
			return
		var own := 1
		for ally in g.team_heroes(h.team):
			if ally!=h and not ally.dead and ally.hp>=ally.max_hp*0.5 and not ally.ai.retreating \
					and h.position.distance_to(ally.position)<700:
				own += 1
		if near<=own:
			local_post = true
			retreating = false

	func _hold_zone(foes: Array,opponents: Array,brain) -> bool:
		if brain==null or brain.weights.is_empty() or not _stance.is_empty() or not _mark.is_empty() \
				or retreating or g.rounds.phase!="live":
			return super._hold_zone(foes,opponents,brain)
		var post: Dictionary = brain.tasks.get(h.uid,{})
		var job: String = post.get("job","")
		var routed: bool = job in ["scout","anchor","shadow"] or (job in ["push","stop"] \
				and brain.weights.flex>=1.0 and h.hp>brain.weights.health*h.max_hp)
		if routed and h.position.distance_to(post.centre)>float(post.inner):
			reason = "move_"+job
			_hold_ground = true
			if target!=null and _reachable(target) and _try_skills(target,foes,brain):
				return true
			_guard(post.at,target)
			return true
		return super._hold_zone(foes,opponents,brain)

static func settings(key: String) -> Dictionary:
	var data = JSON.parse_string(FileAccess.get_file_as_string("res://sim/tactics/weights.json"))
	if not data.has(key):
		push_error("unknown preset "+key)
		return {}
	return data[key]

static func attach(g,side: int,weights: Dictionary={}) -> void:
	Lab.attach(g,side,"follow")
	var b = Meter.transfer(g.brains[side],Coach.new())
	b.weights = weights.duplicate()
	g.brains[side] = b
	for u in g.team_heroes(side):
		if not u.is_player:
			u.ai = Meter.transfer(u.ai,Competitor.new())
			u.ai.apply_profile(u.profile)
