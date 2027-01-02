extends SceneTree
# Isolated policy invariants. All staged test situations are excluded from matches.
const MatchT = preload("res://game/match.gd")
const Meter = preload("res://sim/tactics/meter.gd")
const Lab = preload("res://sim/tactics/experiment.gd")
const Trace = preload("res://sim/tactics/trace.gd")
const Maps = preload("res://game/maps.gd")
var total := 0
var failures := 0

func check(ok: bool,message: String) -> void:
	total += 1
	if not ok:
		failures += 1
		push_error(message)

func _initialize() -> void:
	run.call_deferred()

func job(brain,u) -> String:
	return brain.duty.get(u.uid,{}).get("job","")

func run() -> void:
	for mid in Maps.GM_ORDER:
		for tm in 2:
			var g := MatchT.new()
			root.add_child(g)
			var teams := [["aegis","blade","lumen"],["rail","falcon","tide"]]
			g._start_rounds(teams[tm],teams[1-tm],1,68790721,{"map":mid,"human":false})
			Meter.attach(g)
			var rng = g.rng.state
			var scene := Trace.frame(g)
			var rival = g.brain(1-tm)
			var opponents = g.team_heroes(1-tm)
			var ai: Array = opponents.map(func(u):return u.ai)
			var rngs := g.heroes.map(func(u):return u.ai.rnd.state)
			var human = g.team_heroes(tm)[0]
			var own_before = g.brain(tm)
			var pilot_before = human.ai
			human.is_player = true
			Lab.attach(g,tm,"r7_final")
			check(g.brain(tm)==own_before and human.ai==pilot_before,mid+" leave manual side intact")
			human.is_player = false
			Lab.attach(g,tm,"r7_final")
			check(rng == g.rng.state and scene == Trace.frame(g),mid+" setup")
			check(rngs == g.heroes.map(func(u):return u.ai.rnd.state),mid+" RNG")
			check(g.brain(1-tm)==rival and ai==opponents.map(func(u):return u.ai),mid+" opponent")
			for i in 1000:
				if g.rounds.phase=="live":
					break
				g.step(MatchT.DT)
			check(g.rounds.phase=="live",mid+" start")
			var b = g.brain(tm)
			var o = g.rounds.obj
			var party = g.team_heroes(tm)
			var x = party[0]
			var y = party[1]
			var z = party[2]
			for u in party:
				u.hp = u.max_hp
				u.ai._go_home = false
				u.ai.retreating = false
			b.visible.clear()
			rng = g.rng.state
			b.plan(o)
			check(rng==g.rng.state,mid+" planning RNG")
			for k in b.duty:
				check(party.any(func(u):return u.uid==k),mid+" own team")
			match o.id:
				"zone":
					check(not b.duty.values().any(func(d):return d.job=="advance"),"no early next point")
					x.position = o.pos()
					g.rounds.phase_t = o.MOVE - 2.0
					b.plan(o)
					check(job(b,x)=="stand" and b.duty[x.uid].at.distance_to(o.pos())<o.radius(),"keep old circle")
					var runner = y if job(b,y)=="advance" else z
					check(job(b,runner)=="advance","visible rotation")
					if job(b,runner)=="advance":
						check(b.duty[runner.uid].at.distance_to(o.zone_pos(o.next_id()))<o.zones[o.next_id()][2],"reach new circle")
						g.rounds.phase_t = o.MOVE + 0.25
						check(runner.ai.assignment(b).is_empty(),"expire old rotation")
				"charge":
					var base: Vector2 = o.cannon(tm)
					x.position = base.move_toward(Vector2.ZERO,410)
					y.position = Vector2.ZERO
					z.position = base.move_toward(Vector2.ZERO,260)
					o.bag[x.uid] = 2
					o.power[tm] = 2
					o.cells = [{"pos":Vector2.ZERO,"t":1.0}]
					opponents[0].position = x.position+Vector2(0,130)
					b.visible.append(opponents[0])
					b.plan(o)
					check(job(b,x)=="deliver" and b.duty[x.uid].at.distance_to(base)<o.spot_r,"return loaded")
					check(job(b,y)=="pick" and job(b,z)=="escort","collector and escort separate")
					o.bag.erase(x.uid)
					check(x.ai.assignment(b).is_empty() and z.ai.assignment(b).is_empty(),"release after unloading")
					o.cells.clear()
					check(y.ai.assignment(b).is_empty(),"release spent cell")
				"towers":
					var tower = o.ahead_of(tm,0)
					x.position = tower.position.move_toward(g.home_pos(tm),295.0)
					check(o.shielded(tower),"tower protected without soldiers")
					o._soldier(tm,0,"mob",0,1)
					var minion = g.mobs.back()
					var rear: Vector2 = minion.position
					minion.position = x.position
					b.plan(o)
					check(not o.shielded(tower) and job(b,x)=="siege","advance on open tower")
					minion.position = rear
					check(o.shielded(tower) and x.ai.assignment(b).is_empty(),"release protected tower")
				"crates":
					var drop: Vector2 = o.spots[1]
					x.position = drop
					o.crates = [{"id":1,"spot":1,"pos":drop,"big":true,"t":o.WARN,"hold":[0.0,0.0],"by":-1}]
					b.plan(o)
					check(job(b,x)=="open","claim uncontested drop")
					o.crates.clear()
					check(x.ai.assignment(b).is_empty(),"release spent drop")
				"rails":
					x.position = o.cart(tm)
					z.position = o.cart(1-tm)
					o.state[1-tm] = 1
					b.plan(o)
					var roles: Array = b.duty.values().map(func(p):return p.job)
					check(roles.count("push")==1 and roles.count("stop")==1,"one hero per priority lane")
					check(job(b,x)=="push" and job(b,z)=="stop","no unnecessary lane crossing")
					x.dead = true
					b.plan(o)
					check(not b.duty.has(x.uid),"replace casualty")
					x.dead = false
			for u in party:
				var p: Dictionary = b.duty.get(u.uid,{})
				if p.is_empty():
					continue
				u.ai._mark = {"id":"focus","unit":opponents[0]}
				check(u.ai.assignment(b).is_empty(),mid+" focus precedence")
				u.ai._mark = {}
				u.ai._stance = "back"
				check(u.ai.assignment(b).is_empty(),mid+" retreat precedence")
				u.ai._stance = ""
				u.ai._go_home = true
				check(u.ai.assignment(b).is_empty(),mid+" protect healing")
				u.ai._go_home = false
			for u in party:
				u.ai._go_home = true
			b.plan(o)
			check(b.duty.is_empty(),mid+" no compulsory return when healing")
			g.rounds.obj.r = null
			g._clear_world()
			g.free()
			await process_frame
	print("RESULT ", "OK" if failures==0 else "FAIL", " checks=",total," failures=",failures)
	quit(0 if failures==0 else 1)
