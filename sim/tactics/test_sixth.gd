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
	for mid in ["charge_works","zone_yard"]:
		var g := MatchT.new()
		root.add_child(g)
		g._start_rounds(["aegis","drift","lumen"],["frost","ember","tide"],1,68699001,{"map":mid,"human":false})
		Meter.attach(g)
		Lab.attach(g,0,"r6")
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
				x.position = home.move_toward(Vector2.ZERO,380)
				y.position = x.position + Vector2(0,115)
				z.position = Vector2.ZERO
				o.bag[x.uid] = 1
				b.plan(o)
				check(task(b,x)=="","R5 delivery without danger")
				rivals[0].position = x.position + Vector2(0,115)
				b.visible.append(rivals[0])
				b.plan(o)
				check(task(b,x)=="deliver","carrier heads to cannon under attack")
				check(task(b,z)=="mid" and task(b,y)=="escort","split guard and midfield")
				check(b.duty[y.uid].at.distance_to(home)<o.spot_r,"cannon coverage")
				b.visible.clear()
				b.plan(o)
				check(task(b,y)=="escort","brief loss of sight")
				g.t += 1.5
				b.plan(o)
				check(task(b,y)!="escort","release guard after danger passes")
				b.visible.append(rivals[0])
				o.cells = [{"pos":Vector2.ZERO,"t":1.0}]
				b.plan(o)
				check(task(b,z)=="pick" and task(b,y)=="escort","never displace a picker")
				y.ai._go_home = true
				b.plan(o)
				check(task(b,y)=="" and task(b,z)=="pick","healing protected")
				y.ai._go_home = false
				o.cells.clear()
				y.dead = true
				b.plan(o)
				check(task(b,z)=="mid","no stealing the last midfielder")
				y.dead = false
				b.plan(o)
				y.ai._stance = "back"
				check(y.ai.assignment(b).is_empty(),"respect manual control")
				y.ai._stance = ""
				o.bag.clear()
				check(y.ai.assignment(b).is_empty() and x.ai.assignment(b).is_empty(),"release on delivery")
			"zone":
				var p: Vector2 = o.pos()
				var home: Vector2 = g.home_pos(0)
				x.position = p.move_toward(home,o.radius()+50)
				y.position = p.move_toward(home,o.radius()+235)
				b.plan(o)
				check(b.duty.is_empty(),"leave full-strength play alone")
				z.dead = true
				b.plan(o)
				check(task(b,x)=="edge","one healthy anchor")
				check(b.duty[x.uid].at.distance_to(p)<o.radius(),"inside scoring radius")
				check(b.duty[x.uid].at.distance_to(home)<p.distance_to(home),"short approach from home side")
				var before: int = g.rng.state
				for mode in ["edge","rally","withdraw"]:
					b.policy6 = mode
					b.plan(o)
					check(task(b,x)==mode,"policy "+mode)
				check(before==g.rng.state,"branch choice keeps RNG state")
				b.policy6 = "adaptive"
				y.ai._go_home = true
				x.hp = x.max_hp*0.49
				for foe in rivals:
					foe.position = p
					b.visible.append(foe)
				b.plan(o)
				check(task(b,x)=="withdraw" and task(b,y)=="","outnumbered and hurt")
				b.visible.clear()
				y.ai._go_home = false
				x.hp = x.max_hp
				b.plan(o)
				z.dead = false
				check(x.ai.assignment(b).is_empty(),"release on revival")
				b.plan(o)
				check(b.duty.is_empty(),"no lingering order")
		g.rounds.obj.r = null
		g._clear_world()
		g.free()
		await process_frame
	print("RESULT checks=",checks," failures=",failed)
	quit(1 if failed else 0)
