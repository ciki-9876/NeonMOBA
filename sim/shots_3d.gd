extends SceneTree
## 对战画面取图：同一场对局（同种子）快进到指定时刻，截图或录一段。
##   -- --view 3d --seed 11 --times 31.5,40.2 --out /tmp/m3 [--scan 1] [--clip 30,38,30] [--watch 1]
## 队长指挥：--orders core,focus [--order_lead 0.6] 在每个截图时刻之前 0.6 秒（对局时间）发出这些指令。指令：gather fight back core
## focus（离主角最近的可见对手） protect（第一个活着的队友） protect:self。发指令时自动关掉 AI 托管（托管时不能指挥），主角从那一刻起站着不动。
const C = preload("res://game/consts.gd")
const Profiles = preload("res://game/profiles.gd")
var opt := {"view": "3d", "seed": "11", "a": "ember,anchor,seer", "b": "blade,frost,lumen", "times": "", "out": "", "scan": "0", "clip": "", "map": "core_pillars", "watch": "0", "pitch": "52", "fov": "27", "wide": "1.0", "auto": "1", "shop": "0", "hands": "0", "orders": "", "order_lead": "0.6"}
var main: Node
var f := 0
var started := false
var times: Array = []
var cap := 0
var clip: Array = []
var clip_i := 0
var last_scan := -1.0
var best: Array = []
var ordered := false     # the orders for the coming shot are out

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var i := 0
	while i < args.size():
		if i + 1 < args.size():
			opt[args[i].trim_prefix("--")] = args[i + 1]
		i += 2
	if str(opt["out"]) == "":
		opt["out"] = preload("res://toy/stage.gd").out("match")
	for x in str(opt["times"]).split(",", false):
		times.append(float(x))
	for x in str(opt["clip"]).split(",", false):
		clip.append(float(x))
	GameSettings.path = "user://settings_m3.cfg"
	GameSettings.load_all()
	GameSettings.classic_view = str(opt["view"]) != "3d"
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	preload("res://toy/stage.gd").tap(root)

func _prof(n: String, hid: String, v: int) -> Dictionary:
	return Profiles.make(n, v, {hid: 70.0}, {})

func _start() -> void:
	var a: Array = Array(str(opt["a"]).split(","))
	var b: Array = Array(str(opt["b"]).split(","))
	var pa := []
	var pb := []
	var na := ["Ash", "大熊", "小鱼"]
	var nb := ["Prince", "阿酒", "Noon"]
	for i in 3:
		pa.append(_prof(na[i], str(a[i]), 13))
		pb.append(_prof(nb[i], str(b[i]), 13))
	main.mnu.menu_root.visible = false
	var setup := {"human": true, "player_slot": 0, "map": str(opt["map"]), "profiles": [pa, pb], "runes": [{}, {}], "bench": [[], []], "names": ["星火", "钢铁意志"], "league": true}
	if int(opt["watch"]) > 0:
		setup["broadcast"] = {"watch": true, "label": "BO3 · 常规赛", "series_score": [1, 0], "map_no": 2, "map_name": "核心 · 立柱"}
		setup["league_watch"] = true
	if int(opt["hands"]) > 0:
		setup["hands"] = true
	main.gm._start_rounds(a, b, 1, int(opt["seed"]), setup)
	main.gm.set_autopilot(int(opt["auto"]) > 0)

var lead := 1.5
## fast-forward the simulation without presenter and HUD (the match does not depend on them)
func _ff(gm, to: float) -> void:
	var v = gm.vw
	var h = gm.hd
	gm.vw = null
	gm.hd = null
	while gm.t < to and gm.state == C.S.PLAY:
		gm.step(gm.DT)
	gm.vw = v
	gm.hd = h
	for c in h.banner_box.get_children():
		c.queue_free()
	for c in h.toast_box.get_children() if "toast_box" in h else []:
		c.queue_free()
	v._zoom = 0.6
	v.cam.position = gm.player.position
	v.cam.reset_smoothing()
	print("note ff to %.1f wall %.1f" % [gm.t, Time.get_ticks_msec() / 1000.0])

func _next_target() -> float:
	if not clip.is_empty() and clip_i == 0:
		return clip[0]
	return times[0] if not times.is_empty() else 1e9

func _process(_d: float) -> bool:
	f += 1
	if f == 4:
		print("note before start %.1f" % (Time.get_ticks_msec() / 1000.0))
		_start()
		print("note after start %.1f" % (Time.get_ticks_msec() / 1000.0))
		started = true
		return false
	if not started:
		return false
	var gm = main.gm
	if gm.state == C.S.END:
		_done()
		return true
	if int(opt["scan"]) > 0:
		Engine.time_scale = 6.0
		_scan(gm)
		return false
	if not clip.is_empty() and clip_i > 0:
		return _clip(gm)
	if f % 1000 == 0:
		print("note f %d t %.1f wall %.1f" % [f, gm.t, Time.get_ticks_msec() / 1000.0])
	var tg: float = _next_target()
	if tg > 1e8:
		return true
	var order_lead := float(opt["order_lead"])
	var ff_lead := maxf(lead, order_lead + 0.2) if str(opt["orders"]) != "" else lead
	if gm.t < tg - ff_lead - 0.1:
		_ff(gm, tg - ff_lead)
		return false
	if str(opt["orders"]) != "" and not ordered and gm.t >= tg - order_lead:
		ordered = true
		_order(gm)
	Engine.time_scale = 3.0 if gm.t < tg - 0.25 else 1.0
	if gm.t < tg:
		return false
	if not clip.is_empty():
		clip_i = 1
		return false
	# still: hold the moment, let two frames render
	if cap == 0 and int(opt["shop"]) > 0:
		main.shp._open_shop()
		main.shp._shop_hover_set("chip3a")
	if cap == 0:
		Engine.time_scale = 0.001
	cap += 1
	if cap >= 5:
		preload("res://toy/stage.gd").grab(root).save_png("%s_%.1f.png" % [str(opt["out"]), tg])
		print("note shot %.1f at %.2f" % [tg, gm.t])
		times.pop_front()
		cap = 0
		ordered = false
		Engine.time_scale = 1.0
	return false

## give the captain's orders of --orders, as the keys would (game/orders.gd)
func _order(gm) -> void:
	gm.set_autopilot(false)
	for spec in str(opt["orders"]).split(",", false):
		var parts: PackedStringArray = spec.split(":")
		var id := parts[0]
		var unit = null
		if id == "focus":
			var bd := 1e9
			for h in gm.heroes:
				var d: float = h.position.distance_to(gm.player.position)
				if h.team != gm.player.team and not h.dead and gm.visible_to(h, gm.player.team) and d < bd:
					bd = d
					unit = h
		elif id == "protect":
			if parts.size() > 1 and parts[1] == "self":
				unit = gm.player
			else:
				for h in gm.orders.mates():
					if not h.dead:
						unit = h
						break
		var why: String = gm.orders.give(id, unit)
		print("note order %s at %.2f %s" % [spec, gm.t, "ok" if why == "" else why])

func _clip(gm) -> bool:
	# one rendered frame = 1 / fps of match time
	Engine.time_scale = 60.0 / float(clip[2]) if clip.size() > 2 else 2.0
	if clip_i > 1:
		preload("res://toy/stage.gd").grab(root).save_jpg("%s_%04d.jpg" % [str(opt["out"]), clip_i - 1], 0.92)
	clip_i += 1
	return gm.t >= float(clip[1])

func _scan(gm) -> void:
	if gm.t - last_scan < 0.2 or gm.rounds.phase != "live":
		return
	last_scan = gm.t
	var alive := []
	for h in gm.heroes:
		if not h.dead:
			alive.append(h)
	if alive.size() < 5:
		return
	var c := Vector2.ZERO
	for h in alive:
		c += h.position
	c /= alive.size()
	var near := 0
	var act := 0.0
	var pl_near := 0.0
	for h in alive:
		if h.position.distance_to(c) < 520.0:
			near += 1
		if "shots" in h.kit:
			act += 1.6 * h.kit.shots.size()
		if "zones" in h.kit:
			act += 1.3 * h.kit.zones.size()
		if h.casting() or h.charging != "":
			act += 0.6
	act += 0.25 * gm.bolts.size()
	if gm.player != null and gm.player.position.distance_to(c) < 420.0:
		pl_near = 1.5
	best.append([near + act + pl_near, snappedf(gm.t, 0.1), near, snappedf(act, 0.1), gm.rounds.round_n])

func _done() -> void:
	best.sort_custom(func(x, y): return float(x[0]) > float(y[0]))
	for i in mini(8, best.size()):
		print("note seed %s best %s" % [opt["seed"], str(best[i])])
