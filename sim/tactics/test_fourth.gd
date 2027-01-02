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
		g._start_rounds(["aegis","drift","lumen"],["frost","ember","tide"],1,68399001,{"map":mid,"human":false})
		Meter.attach(g)
		Lab.attach(g,0,"r4")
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
				x.position = home.move_toward(Vector2.ZERO,455)
				y.position = x.position + Vector2(0,80)
				z.position = o.cannon(1)
				o.bag[x.uid] = 1
				b.plan(o)
				check(b.duty.is_empty(),"unopposed pickup")
				rivals[0].position = x.position + Vector2(0,160)
				b.visible.append(rivals[0])
				b.plan(o)
				check(task(b,x)=="deliver" and task(b,y)=="escort","threatened carrier and escort")
				check(b.duty[y.uid].at.distance_to(home)<o.spot_r,"escort covers cannon")
				z.position = Vector2.ZERO
				b.plan(o)
				check(task(b,z)=="mid","reserve the third hero for midfield")
				o.cells = [{"pos":Vector2(0,60),"t":1.0}]
				b.plan(o)
				check(task(b,z)=="pick","collect without recalling the escort")
				o.cells.clear()
				check(z.ai.assignment(b).is_empty(),"release missing pickup")
				rivals[1].position = Vector2.ZERO
				rivals[2].position = Vector2(0,100)
				b.visible.append_array([rivals[1],rivals[2]])
				b.plan(o)
				check(task(b,z)!="mid","avoid isolated midfield against two attackers")
				y.ai._stance = "back"
				check(y.ai.assignment(b).is_empty(),"override by user order")
				y.ai._stance = ""
				b.visible.clear()
				b.plan(o)
				check(task(b,y)=="escort","brief loss of sight")
				o.bag.clear()
				check(y.ai.assignment(b).is_empty() and x.ai.assignment(b).is_empty(),"drop completed jobs immediately")
				b.plan(o)
				check(b.duty.is_empty(),"no lingering guard")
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
				z.dead = false
				b.plan(o)
				check(b.duty.is_empty(),"revert on respawn")
			"towers":
				z.dead = true
				b.plan(o)
				check(b.duty.is_empty(),"ignore shielded towers")
			"crates":
				z.dead = true
				o.crates = [{"pos":Vector2.ZERO}]
				y.position = Vector2.ZERO
				b.plan(o)
				check(task(b,y)=="recover","nearest survivor takes safe crate")
				rivals[0].position = y.position
				b.visible.append(rivals[0])
				b.plan(o)
				check(b.duty.is_empty(),"avoid contested crate")
		g.rounds.obj.r = null
		g._clear_world()
		g.free()
		await process_frame
	print("RESULT checks=",checks," failures=",failed)
	quit(1 if failed else 0)
