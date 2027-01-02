extends SceneTree
const MatchT = preload("res://game/match.gd")
const Meter = preload("res://sim/tactics/meter.gd")
const Lab = preload("res://sim/tactics/experiment.gd")

var checks := 0
var failed := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failed += 1
		push_error("FAIL "+label)

func task(b,u) -> String:
	return b.duty.get(u.uid,{}).get("job","")

func run() -> void:
	for mid in ["charge_works","twin_rails","zone_yard","twin_towers","crate_docks"]:
		var g := MatchT.new()
		root.add_child(g)
		g._start_rounds(["aegis","drift","lumen"],["frost","ember","tide"],1,68599001,{"map":mid,"human":false})
		Meter.attach(g)
		Lab.attach(g,0,"r5")
		for i in 900:
			if g.rounds.phase=="live":
				break
			g.step(MatchT.DT)
		check(g.rounds.phase=="live",mid+" started")
		var o = g.rounds.obj
		var b = g.brain(0)
		var allies = g.team_heroes(0)
		var rivals = g.team_heroes(1)
		var x = allies[0]
		var y = allies[1]
		var z = allies[2]
		b.visible.clear()
		for u in allies:
			u.hp = u.max_hp
			u.ai.retreating = false
			u.ai._go_home = false
		match o.id:
			"charge":
				var home: Vector2 = o.cannon(0)
				x.position = home.move_toward(Vector2.ZERO,350)
				y.position = home.move_toward(Vector2.ZERO,265)
				z.position = Vector2.ZERO
				b.plan(o)
				check(b.duty.is_empty(),"R3 opening")
				o.bag[x.uid] = 1
				rivals[0].position = x.position + Vector2(0,140)
				b.visible.append(rivals[0])
				b.plan(o)
				check(task(b,z)=="mid","keep midfield")
				check(task(b,y)=="escort","nearby escort on route")
				check(b.duty[y.uid].at.distance_to(home)<o.spot_r,"escort screens at cannon")
				o.cells = [{"pos":Vector2(0,45),"t":1.0}]
				b.plan(o)
				check(task(b,z)=="pick","nearby cell before escort")
				o.cells.clear()
				check(z.ai.assignment(b).is_empty(),"stale cell released")
				y.ai._stance = "back"
				b.plan(o)
				check(task(b,y)=="","respect player recall")
				y.ai._stance = ""
				y.position = o.cannon(1)
				b.plan(o)
				check(task(b,y)=="","do not recall a thief")
				y.dead = true
				b.plan(o)
				check(task(b,x)=="deliver" and task(b,z)=="mid","keep midfield after losing guard")
				o.bag[z.uid] = 1
				check(z.ai.assignment(b).is_empty(),"new pickup ends midfield duty")
				o.bag.clear()
				b.visible.clear()
				rivals[0].position = z.position+Vector2(60,0)
				b.visible.append(rivals[0])
				o.bag[rivals[0].uid] = 1
				b.plan(o)
				check(task(b,z)=="mid" and b.duty[z.uid].centre==rivals[0].position,"visible carrier interception")
				b.visible.clear()
				b.plan(o)
				check(b.duty[z.uid].centre==Vector2.ZERO,"do not track hidden carrier")
				o.bag.clear()
				o.bag[x.uid] = 2
				b.plan(o)
				check(task(b,x)=="deliver","return heavy load")
			"rails":
				var own: Vector2 = o.cart(0)
				x.position = own + Vector2(0,220)
				y.position = o.cart(1)
				z.position = own + Vector2(0,490)
				o.state = [0,1]
				b.intent = "regroup"
				x.ai.retreating = true
				b.plan(o)
				check(task(b,x)=="push" and task(b,y)=="stop","separate stalled push and block")
				x.ai._update_retreat_brawl(0.98,0,b)
				check(not x.ai.retreating,"healthy pusher resumes")
				x.dead = true
				b.plan(o)
				check(task(b,z)=="push" and task(b,x)=="","loss replacement")
				check(task(b,y)=="stop","keep a separate blocker when the pusher dies")
				b.front = own - Vector2(0,600)
				rivals[0].position = z.position + Vector2(0,300)
				rivals[1].position = z.position + Vector2(20,340)
				b.visible.append_array([rivals[0],rivals[1]])
				z.ai._update_retreat_brawl(1.0,2,b)
				check(not z.ai.retreating,"pull away from superior numbers toward the open cart")
				rivals[0].position = own
				rivals[1].position = own
				z.ai._update_retreat_brawl(1.0,2,b)
				check(z.ai.retreating,"do not reverse retreat into two opponents")
				b.visible.clear()
				z.ai.retreating = false
				y.ai._go_home = true
				b.plan(o)
				check(task(b,z)=="push" and task(b,y)=="","no blocker at cost of sole pusher")
				z.hp = z.max_hp*0.22
				b.plan(o)
				check(b.duty.is_empty(),"do not recall critically hurt hero")
			"zone":
				x.position = o.pos()
				b.plan(o)
				check(b.duty.is_empty(),"full unit follows normal plan")
				z.dead = true
				b.plan(o)
				check(task(b,x)=="recover","refill zone after loss")
				x.ai._go_home = true
				y.position = o.pos()+Vector2(120,0)
				b.plan(o)
				check(task(b,y)=="recover" and task(b,x)=="","handoff when anchor must heal")
				rivals[0].position = o.pos()
				rivals[1].position = o.pos()
				b.visible.append_array([rivals[0],rivals[1]])
				b.plan(o)
				check(b.duty.is_empty(),"do not send one into two")
				b.visible.clear()
				x.ai._go_home = false
				b.plan(o)
				z.dead = false
				check(x.ai.assignment(b).is_empty() and y.ai.assignment(b).is_empty(),"release on respawn")
				b.plan(o)
				check(b.duty.is_empty(),"revert on respawn")
			"towers":
				z.dead = true
				b.plan(o)
				check(b.duty.values().all(func(v):return v.at.distance_to(o.ahead_of(0,0).position)>o.RANGE),"stay away from hostile towers")
			"crates":
				z.dead = true
				o.crates = [{"pos":Vector2.ZERO,"big":true,"t":4.0}]
				y.position = Vector2.ZERO
				b.plan(o)
				check(task(b,y)=="recover","nearest survivor takes safe crate")
				rivals[0].position = y.position
				b.visible.append(rivals[0])
				b.plan(o)
				check(b.duty.is_empty(),"avoid contested crate")
				b.visible.clear()
				b.plan(o)
				o.crates.clear()
				check(y.ai.assignment(b).is_empty(),"release empty crate")
		g.rounds.obj.r = null
		g._clear_world()
		g.free()
		await process_frame
	print("RESULT checks=",checks," failures=",failed)
	quit(1 if failed else 0)
