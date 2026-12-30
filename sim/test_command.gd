extends SceneTree
## 队长指挥（game/orders.gd，docs/design/队长指挥设计.md 第六节）：指令规则、队友的执行、什么时候能用、按键接线。
## 每个「比对照组……」的检查都用同一批种子另跑一遍不发指令的对照组，在同样的时刻量同样的东西。
##   godot --headless --fixed-fps 60 --script res://sim/test_command.gd
## （「没有指令时和改动前逐字节相同」另外用 sim_cli 的输出比 md5，这里只比「有指挥模块」和「没有指挥模块」。）
const MatchT = preload("res://game/match.gd")
const C = preload("res://game/consts.gd")
const Orders = preload("res://game/orders.gd")
const Profiles = preload("res://game/profiles.gd")
const Hands = preload("res://game/hands.gd")
const HeroAI = preload("res://hero_ai.gd")
const Core = preload("res://game/objectives/core.gd")
const Tutorial = preload("res://game/story/tutorial.gd")
const TDB = preload("res://game/story/tutorial_db.gd")
const DT := 1.0 / 60.0
const A := ["ember", "anchor", "seer"]      # player slot 0 = 输出，队友 = 坦克、辅助
const B := ["blade", "frost", "lumen"]
const SEEDS := [3, 5, 8, 11, 13, 21, 34, 55]

var gm: MatchT
var main: Node
var fails := 0
var frame := 0

func check(name: String, ok: bool, info := "") -> void:
	print(("PASS " if ok else "FAIL ") + name + ("" if info == "" else "  (" + info + ")"))
	if not ok:
		fails += 1

func _initialize() -> void:
	GameSettings.path = "user://settings_command_test.cfg"
	DirAccess.remove_absolute(ProjectSettings.globalize_path(GameSettings.path))
	main = load("res://main.tscn").instantiate()     # for the key wiring checks
	root.add_child(main)

func _process(_d: float) -> bool:
	frame += 1
	if frame < 3:
		return false
	gm = MatchT.new()
	root.add_child(gm)
	_unchanged()
	_deterministic()
	_gather()
	_back()
	_core()
	_fight_no_retreat()
	_fight_backline()
	_fight_hurt()
	_focus()
	_protect()
	_protect_target()
	_protect_support()
	_teamwork()
	_lines()
	_when()
	_lead()
	_input()
	print("RESULT %s" % ("OK" if fails == 0 else "FAIL %d" % fails))
	quit(0 if fails == 0 else 1)
	return true

# ------------------------------------------------------------ helpers
func _start(seed_: int, extra := {}, a: Array = A, b: Array = B) -> void:
	var setup := {"human": true, "map": "core_pillars"}
	setup.merge(extra, true)
	gm._start_rounds(a, b, 1, seed_, setup)

func _steps(secs: float) -> void:
	for i in int(round(secs / DT)):
		gm.step(DT)

## step until the fight of the first round is on, then `after` seconds more
func _live(after := 0.0) -> void:
	var n := 0
	while gm.rounds.phase != "live" and n < 3000:
		gm.step(DT)
		n += 1
	_steps(after)

func _mates() -> Array:
	return gm.orders.mates() if gm.orders != null else [gm.heroes[1], gm.heroes[2]]

func _alive_mates() -> Array:
	return _mates().filter(func(h): return not h.dead)

func _trace() -> String:
	var s := "%.3f|%d:%d" % [gm.t, gm.team_kills[0], gm.team_kills[1]]
	for h in gm.heroes:
		s += "|%.3f,%.3f,%.2f" % [h.position.x, h.position.y, h.hp]
	return s

func _mean(a: Array) -> float:
	var s := 0.0
	for v in a:
		s += float(v)
	return s / maxf(1.0, float(a.size()))

func _foe(pred := Callable()):
	for h in gm.heroes:
		if h.team == 1 and not h.dead and gm.visible_to(h, 0) and (not pred.is_valid() or pred.call(h)):
			return h
	return null

# ------------------------------------------------------------ no order, no change
func _play(seed_: int, setup: Dictionary, secs: float, script := {}) -> Array:
	_start(seed_, setup)
	var trace := []
	var sent := 0
	for i in int(secs / DT):
		if script.has(i):
			var id: String = script[i]
			var unit = null
			if id == "focus":
				unit = _foe()
			elif id == "protect":
				unit = gm.player
			if gm.orders.give(id, unit) == "":
				sent += 1
		gm.step(DT)
		if i % 30 == 0:
			trace.append(_trace())
	return [trace, sent]

func _unchanged() -> void:
	for human in [false, true]:
		var with_: Array = _play(41, {"human": human}, 60.0)[0]
		var without: Array = _play(41, {"human": human, "orders": false}, 60.0)[0]
		check("no order given: same match with and without the order module (human=%s)" % human, with_ == without and with_.size() > 100)

func _deterministic() -> void:
	var script := {900: "core", 1020: "focus", 1500: "back", 1800: "protect", 2100: "fight", 2500: "gather"}
	var r1: Array = _play(44, {}, 60.0, script)
	var r2: Array = _play(44, {}, 60.0, script)
	var plain: Array = _play(44, {}, 60.0)
	check("same seed, same orders at the same steps: identical", r1[0] == r2[0], "%d orders got through" % r1[1])
	check("... and the orders did change the match", r1[1] >= 4 and r1[0] != plain[0])

# ------------------------------------------------------------ 集合
func _gather() -> void:
	var d_on := []
	var d_off := []
	var worst := 0.0
	var rows := []
	for sd in SEEDS:
		var res := []
		for on in [true, false]:
			_start(sd)
			_live(2.0)
			if on:
				gm.orders.give("gather")
			_steps(4.0)
			var ds := []
			for h in _alive_mates():
				ds.append(h.position.distance_to(gm.player.position))
			res.append(ds)
		for v in res[0]:
			worst = maxf(worst, v)
		d_on.append_array(res[0])
		d_off.append_array(res[1])
		rows.append("seed %d: %s / %s" % [sd, str(res[0].map(func(v): return int(v))), str(res[1].map(func(v): return int(v)))])
	print("   gather, distance to the captain after 4 s (ordered / control): " + "; ".join(PackedStringArray(rows)))
	check("集合: after 4 s the living team mates are within 350 (one straggler in 16 is fine: he may be held or slowed)", d_on.size() >= 8 and d_on.filter(func(v): return v > 350.0).size() <= 1 and worst <= 600.0, "worst %d, mean %d" % [int(worst), int(_mean(d_on))])
	check("集合: the control group is farther", _mean(d_off) > _mean(d_on) + 200.0, "control mean %d" % int(_mean(d_off)))

# ------------------------------------------------------------ 撤
func _back() -> void:
	var d_on := []
	var d_off := []
	var better := 0
	var n := 0
	for sd in SEEDS:
		var res := []
		for on in [true, false]:
			_start(sd)
			_live(8.0)
			if on:
				gm.orders.give("back")
			_steps(3.0)
			var ds := []
			for h in _alive_mates():
				ds.append(h.position.distance_to(gm.brain(0).order_slot(h, "back")))
			res.append(ds)
		if not (res[0] as Array).is_empty() and not (res[1] as Array).is_empty():
			n += 1
			if _mean(res[0]) < _mean(res[1]):
				better += 1
		d_on.append_array(res[0])
		d_off.append_array(res[1])
	check("撤: after 3 s the team mates are nearer the retreat spot than the control group",
		n >= 6 and _mean(d_on) < _mean(d_off) - 100.0 and better >= n - 1, "mean %d vs %d, nearer on %d of %d seeds" % [int(_mean(d_on)), int(_mean(d_off)), better, n])

# ------------------------------------------------------------ 守核心
func _core() -> void:
	# standing still inside the circle under fire loses maps (2026-12-24: 42% → 17%), so "holding" means: the fight
	# stays around the core, and with no opponent near everyone stands in the circle
	var inside := [0, 0]
	var near := [0, 0]
	var total := [0, 0]
	var zone: float = Core.R + HeroAI.CORE_ZONE
	for sd in SEEDS:
		var window := []      # per team mate: [first step counted]; from the ordered run, reused by the control run
		for on in [true, false]:
			var k := 0 if on else 1
			_start(sd)
			_live(6.0)        # the core opens at 5 s
			var sent: bool = gm.orders.give("core") == ""
			if not on:
				gm.orders.clear()
			var t0: float = gm.t
			if on:
				for h in _mates():
					# his reaction time plus the walk to the circle
					var walk: float = maxf(0.0, h.position.distance_to(gm.rounds.obj.pos()) - Core.R * 0.85) / h.move_speed()
					window.append(gm.orders.delay_of(h) + walk)
			for i in int(8.0 / DT):
				gm.step(DT)
				if gm.rounds.phase != "live" or not sent:
					break
				var ms := [gm.heroes[1], gm.heroes[2]]
				for j in 2:
					if not ms[j].dead and gm.t - t0 > float(window[j]):
						total[k] += 1
						if ms[j].position.distance_to(gm.rounds.obj.pos()) <= zone:
							near[k] += 1
						if gm.rounds.obj.inside(ms[j]):
							inside[k] += 1
	var r_on: float = float(inside[0]) / maxf(1.0, float(total[0]))
	var r_off: float = float(inside[1]) / maxf(1.0, float(total[1]))
	var n_on: float = float(near[0]) / maxf(1.0, float(total[0]))
	check("守核心: around the core >= 90% of the time (reaction and walk not counted)", total[0] > 600 and n_on >= 0.9,
		"%.1f%% of %d steps; control %.1f%%" % [100.0 * n_on, total[0], 100.0 * near[1] / maxf(1.0, float(total[1]))])
	check("守核心: more time in the circle than the control group", r_on > r_off, "%.1f%% vs %.1f%%" % [100.0 * r_on, 100.0 * r_off])
	# nobody to fight: everyone stands in the circle
	_start(SEEDS[0])
	_live(5.5)
	for h in gm.heroes:
		if h.team == 1:
			h.ai = null
			h.ctl_move = Vector2.ZERO
			h.ctl_fire = false
			h.position = gm.home_pos(1)
	gm.orders.give("core")
	for i in 240:
		gm.step(DT)
	var free := [0, 0]
	for i in 120:
		gm.step(DT)
		for h in _mates():
			free[0] += int(gm.rounds.obj.inside(h))
			free[1] += 1
	check("守核心: with no opponent near, in the circle", free[1] > 0 and free[0] == free[1], "%d of %d steps" % free)

# ------------------------------------------------------------ 开打
## against a team 20 × as tough the team brain reads "retreat"
func _fight_no_retreat() -> void:
	var back := [0, 0]
	var told := [0, 0]     # steps in which the team brain said retreat: the check means nothing without them
	for sd in SEEDS:
		for on in [true, false]:
			var k := 0 if on else 1
			_start(sd, {"foe_hp": 20.0})
			_live()
			var n := 0
			while gm.rounds.phase == "live" and gm.brain(0).intent != "retreat" and n < 2400:
				gm.step(DT)
				n += 1
			if gm.rounds.phase != "live":
				continue
			var t0: float = gm.t
			var free := {}      # uid -> how long he has been able to act (banished or stunned, the flag is stale)
			for i in int(6.0 / DT):
				if on and i % 120 == 0:
					gm.orders.give("fight")
				gm.step(DT)
				if gm.rounds.phase != "live":
					break
				if gm.brain(0).intent == "retreat":
					told[k] += 1
				for h in _alive_mates():
					free[h.uid] = 0.0 if h.busy() or h.stun > 0.0 else float(free.get(h.uid, 0.0)) + DT
					# after he reacted and thought once; "hurt enough to leave on his own" is not the team's intent
					if gm.t - t0 > gm.orders.delay_of(h) + 0.5 and float(free[h.uid]) > 0.5 and h.ai.retreating and h.hp / h.max_hp >= 0.3:
						back[k] += 1
	check("开打: nobody falls back because the team wants to retreat", told[0] > 120 and back[0] <= told[0] / 50,      # a few steps on the edge of being hurt are fine
		"%d steps of retreating while ordered in (brain said retreat for %d)" % [back[0], told[0]])
	check("开打: the control group does fall back", back[1] > 120, "%d steps (brain said retreat for %d)" % [back[1], told[1]])

## the captain is the tank and never moves: the backline waits for him unless ordered in
func _fight_backline() -> void:
	var t_on := []
	var t_off := []
	var earlier := 0
	for sd in SEEDS:
		var res := []
		for on in [true, false]:
			_start(sd, {}, ["anchor", "ember", "seer"])
			_live(1.0)
			var t0: float = gm.t
			var first := 30.0
			for i in int(30.0 / DT):
				if on and i % 180 == 0:
					gm.orders.give("fight")
				gm.step(DT)
				var fired := false
				for h in [gm.heroes[1], gm.heroes[2]]:
					fired = fired or float(h.stats.get("atk_fired", 0.0)) > 0.0
				if fired:
					first = gm.t - t0
					break
				if gm.rounds.phase != "live":
					break
			res.append(first)
		t_on.append(res[0])
		t_off.append(res[1])
		if res[0] < res[1]:
			earlier += 1
	check("开打: the backline starts attacking earlier than in the control group", _mean(t_on) < _mean(t_off) and earlier > SEEDS.size() / 2,
		"first attack %.2f s vs %.2f s, earlier on %d of %d seeds; %s / %s" % [_mean(t_on), _mean(t_off), earlier, SEEDS.size(), str(t_on.map(func(v): return snappedf(v, 0.1))), str(t_off.map(func(v): return snappedf(v, 0.1)))])

## instinct first: below the line he still leaves, and it shows as 残了
func _fight_hurt() -> void:
	var ran := 0
	var fit_ok := true
	for sd in SEEDS:
		_start(sd)
		_live(4.0)
		var hurt = gm.heroes[2]
		var fit = gm.heroes[1]
		hurt.hp = hurt.max_hp * 0.05
		for s in hurt.cds:
			hurt.cds[s] = 999.0      # no self-save: the point is where he goes
		gm.orders.give("fight")
		var ok := false
		for i in 16:                 # at 5% he may be dead before the 1.6 s are over: what he did while alive counts
			_steps(0.1)
			if hurt.dead:
				break
			ok = hurt.ai.retreating and gm.orders.stance["low"].has(hurt.uid)
		ran += 1 if ok else 0
		if float(fit.hp) / float(fit.max_hp) > 0.5 and (fit.ai.retreating or gm.orders.stance["low"].has(fit.uid)):
			fit_ok = false
	check("开打: below 12% health he still runs, and says so (残了)", ran == SEEDS.size(), "%d of %d seeds" % [ran, SEEDS.size()])
	check("开打: a healthy team mate is not marked 残了", fit_ok)

# ------------------------------------------------------------ 集火
func _focus() -> void:
	var hit := [0, 0]
	var total := [0, 0]
	for sd in SEEDS:
		var plan := []        # [seed's order time reached, target index]
		for on in [true, false]:
			var k := 0 if on else 1
			_start(sd)
			_live(6.0)
			var n := 0
			while _foe() == null and n < 600:
				gm.step(DT)
				n += 1
			if _foe() == null:
				break
			if on:
				# the visible foe farthest down the list: not the one everybody would pick anyway
				var u = null
				for h in gm.heroes:
					if h.team == 1 and not h.dead and gm.visible_to(h, 0):
						u = h
				plan = [gm.heroes.find(u)]
			var target = gm.heroes[int(plan[0])]
			var t0: float = gm.t
			for i in int(6.0 / DT):
				if on and i == 0:
					gm.orders.give("focus", target)
				gm.step(DT)
				if gm.rounds.phase != "live" or target.dead:
					break
				for h in [gm.heroes[1], gm.heroes[2]]:
					# from one think after his reaction
					var wait: float = Orders.REACT * (1.0 - h.ai.team01) + 0.5
					if h.dead or gm.t - t0 < wait or h.position.distance_to(target.position) > 1300.0 or not gm.visible_to(target, 0) \
							or not target.targetable():      # nobody can select an untouchable one
						continue
					if h.ai.retreating:
						continue         # staying alive comes before orders (design, part 3); he picks no target then
					total[k] += 1
					if h.ai.target == target:
						hit[k] += 1
	var r_on: float = float(hit[0]) / maxf(1.0, float(total[0]))
	var r_off: float = float(hit[1]) / maxf(1.0, float(total[1]))
	check("集火: team mates who can see him within 1300 have him selected >= 90% of the time", total[0] > 600 and r_on >= 0.9,
		"%.1f%% of %d steps; control %.1f%%" % [100.0 * r_on, total[0], 100.0 * r_off])

# ------------------------------------------------------------ 保护
func _protect() -> void:
	var hit := [0, 0]
	var total := [0, 0]
	for sd in SEEDS:
		for on in [true, false]:
			var k := 0 if on else 1
			_start(sd, {"human": false, "orders_ai": true})      # the captain moves (AI) so that someone comes at him
			_live(5.0)
			var t0: float = gm.t
			var ward = gm.player
			for i in int(10.0 / DT):
				if on and i % 300 == 0:
					gm.orders.give("protect", ward)
				gm.step(DT)
				if gm.rounds.phase != "live" or ward.dead:
					break
				var near = null
				var bd := 600.0
				for f in gm.heroes:
					var d: float = f.position.distance_to(ward.position)
					if f.team == 1 and not f.dead and gm.visible_to(f, 0) and d < bd:
						bd = d
						near = f
				if near == null:
					continue
				for h in [gm.heroes[1], gm.heroes[2]]:
					if h.dead or gm.t - t0 < Orders.REACT * (1.0 - h.ai.team01) + 0.5:
						continue
					total[k] += 1
					if h.ai.target == near:
						hit[k] += 1
	var r_on: float = float(hit[0]) / maxf(1.0, float(total[0]))
	var r_off: float = float(hit[1]) / maxf(1.0, float(total[1]))
	check("保护: tank and support pick the foe nearest the protected one more often than the control group",
		total[0] > 600 and r_on > r_off + 0.03, "%.1f%% of %d steps vs %.1f%% of %d" % [100.0 * r_on, total[0], 100.0 * r_off, total[1]])

## two equal opponents at equal distance, one of them next to the protected one: tank and support pick him
func _protect_target() -> void:
	var got := {}
	for sd in SEEDS:
		for pick in 2:
			for slot in [1, 2]:          # tank, support
				_start(sd)
				_live(1.0)
				var me = gm.heroes[slot]
				me.position = Vector2(0, -600)
				var two := [gm.heroes[3], gm.heroes[4]]
				for i in 2:
					two[i].position = me.position + Vector2(-450.0 if i == 0 else 450.0, 0)
					two[i].max_hp = 1000.0
					two[i].hp = 1000.0
				var ward = gm.heroes[0]
				ward.position = two[pick].position + Vector2(0, -300.0)
				me.ai.target = null
				me.ai.aware_noise = 0.0
				me.ai._mark = {"id": "protect", "unit": ward}
				if me.ai._pick_target(two, null) == two[pick]:
					got[slot] = int(got.get(slot, 0)) + 1
	var all := SEEDS.size() * 2
	check("保护: between two equal opponents, tank and support pick the one next to the protected one",
		int(got.get(1, 0)) == all and int(got.get(2, 0)) == all, "%d and %d of %d" % [int(got.get(1, 0)), int(got.get(2, 0)), all])

## the support's heals and shields count × 1.35 for the protected one
func _protect_support() -> void:
	# two team mates, both hurt the same amount: whoever is protected gets the support's skill
	var got := [0, 0]
	for sd in SEEDS:
		for pick in 2:
			_start(sd, {}, ["ember", "anchor", "seer"])
			_live(1.0)
			var sup = gm.heroes[2]
			var two := [gm.heroes[0], gm.heroes[1]]
			for i in 2:
				two[i].position = sup.position + Vector2(0, -120.0 if i == 0 else 120.0)
				two[i].hp = two[i].max_hp * 0.3
				two[i].last_hurt = gm.t
			for s in ["q", "e"]:
				sup.cds[s] = 0.0
			sup.ai._stance = ""
			sup.ai._mark = {"id": "protect", "unit": two[pick]}
			sup.ai._try_support([], gm.brain(0))
			if sup.ai._cast_unit == two[pick]:
				got[pick] += 1
	check("保护: the protected one gets the heal or shield first (either of two equally hurt)", got[0] >= 6 and got[1] >= 6,
		"captain protected: %d of %d; tank protected: %d of %d" % [got[0], SEEDS.size(), got[1], SEEDS.size()])

# ------------------------------------------------------------ 配合
func _delay_with(teamwork: int) -> Array:
	var cap := Profiles.make("cap", 11, {"ember": 60.0}, {})
	var mate := Profiles.make("m", 11, {}, {})
	mate["attrs"]["teamwork"] = teamwork
	_start(7, {"hands": true, "profiles": [[cap, mate, mate], []]})
	_live(1.0)
	var h = gm.heroes[1]
	var e: float = float(Profiles.effective(mate, str(h.hid))["teamwork"])
	var formula: float = 1.6 * (1.0 - clampf(0.5263 + (e - 0.5263) * 2.0, 0.0, 1.0)) * Hands.curve(Hands.FOLLOW, 11.0)
	var said: float = gm.orders.delay_of(h)
	gm.orders.give("core")
	var t0: float = gm.t
	var measured := -1.0
	for i in 240:
		gm.step(DT)
		if not gm.orders.stance_for(h).is_empty():
			measured = gm.t - t0
			break
	return [said, formula, measured]

func _teamwork() -> void:
	var lo := _delay_with(5)
	var mid := _delay_with(11)
	var hi := _delay_with(18)
	var rows := "配合 5 / 11 / 18: %.3f / %.3f / %.3f s; measured %.3f / %.3f / %.3f" % [lo[0], mid[0], hi[0], lo[2], mid[2], hi[2]]
	check("配合: 5 and 18 react at least 0.4 s apart", lo[0] - hi[0] >= 0.4 and lo[2] - hi[2] >= 0.4, rows)
	var ok := true
	for r in [lo, mid, hi]:
		ok = ok and absf(r[0] - r[1]) < 0.001 and r[2] >= r[0] - 0.001 and r[2] <= r[0] + DT + 0.001
	check("配合: reaction time = 1.6 × (1 − 配合) × 决断, and it is what happens", ok, rows)
	check("配合: about 1.1 / 0.8 / 0.4 s as in the design", absf(lo[0] - 1.1) < 0.1 and absf(mid[0] - 0.8) < 0.1 and absf(hi[0] - 0.4) < 0.1, rows)

# ------------------------------------------------------------ two lines, renew, replace, expire, target gone
func _lines() -> void:
	_start(9)
	_live(3.0)
	var od = gm.orders
	var foe = _foe()
	if foe == null:
		foe = gm.heroes[3]
		foe.position = gm.heroes[1].position + Vector2(200, 0)
		gm._update_vis()
	od.give("core")
	od.give("focus", foe)
	check("two lines: stance and mark live side by side", od.stance["id"] == "core" and od.mark["id"] == "focus")
	_steps(1.5)
	var h = gm.heroes[1]
	var t0: float = od.stance["t0"]
	var until: float = od.stance["until"]
	check("both team mates follow", not od.stance_for(h).is_empty() and od.state_of(h) == "go")
	od.give("core")
	check("the same order again: more time, no new reaction", float(od.stance["until"]) > until + 1.0 and od.stance["t0"] == t0 and not od.stance_for(h).is_empty())
	od.give("back")
	check("another order replaces the one on its line at once", od.stance["id"] == "back" and od.stance_for(h).is_empty() and od.state_of(h) == "wait")
	check("... and leaves the other line alone", not od.mark.is_empty() and od.mark["id"] == "focus")
	check("the captain himself takes no order", od.stance_for(gm.player).is_empty())
	check("an opponent takes no order", od.stance_for(gm.heroes[3]).is_empty() and od.mark_for(gm.heroes[3]).is_empty())
	_steps(float(Orders.DEFS["back"]["dur"]) - 0.1)
	check("an order is still on just before its time", not od.stance.is_empty())
	_steps(0.2)
	check("an order runs out on its own", od.stance.is_empty())

	_start(9)
	_live(3.0)
	od = gm.orders
	foe = gm.heroes[3]
	foe.position = gm.player.position + Vector2(200, 0)
	gm._update_vis()
	od.give("focus", foe)
	# out of sight: into the far brush, with nobody near
	foe.position = Vector2(0, 800)
	for u in gm.heroes:
		if u.team == 0:
			u.position = gm.home_pos(0)
	foe.revealed_t = -99.0
	gm._update_vis()
	var gone: bool = not gm.visible_to(foe, 0)
	for i in int(1.4 / DT):
		od.tick()
	var kept: bool = not od.mark.is_empty()
	for i in int(0.2 / DT):
		od.tick()
	check("集火: dropped after 1.5 s out of sight, not before", gone and kept and od.mark.is_empty())

	_start(9)
	_live(3.0)
	od = gm.orders
	foe = gm.heroes[3]
	foe.position = gm.player.position + Vector2(200, 0)
	gm._update_vis()
	od.give("focus", foe)
	gm.damage(gm.heroes[1], foe, 99999.0, "skill", "pure")
	gm.step(DT)
	check("集火: ends when the target falls", foe.dead and od.mark.is_empty())
	od.give("protect", gm.heroes[1])
	gm.damage(gm.heroes[4], gm.heroes[1], 99999.0, "skill", "pure")
	gm.step(DT)
	check("保护: ends when the protected one falls", gm.heroes[1].dead and od.mark.is_empty())
	od.give("protect", gm.heroes[2])
	_steps(1.6)
	check("保护: the protected one has nothing to carry out", not od.mark.is_empty() and od.mark_for(gm.heroes[2]).is_empty())

# ------------------------------------------------------------ 什么时候能用
func _when() -> void:
	_start(9)
	_live(1.0)
	check("in the fight: every order works", gm.orders.give("core") == "" and gm.orders.give("protect", gm.player) == "" and gm.orders.give("back") == "")
	var bad := []
	for wrong in [["focus", gm.heroes[1]], ["focus", null], ["protect", gm.heroes[3]], ["protect", null]]:
		bad.append(gm.orders.give(wrong[0], wrong[1]))
	check("F on the wrong kind of target: refused with a reason", bad.all(func(s): return s != ""), str(bad))

	# 前世教学
	var tut_ok := true
	var seen := []
	for id in TDB.MATCHES:
		var m: Dictionary = Tutorial.build_match(id, "", Tutorial.new_draft())
		tut_ok = tut_ok and m["setup"].get("orders", true) == false
		if id != "m5_final":
			gm._start_rounds(m["a"], m["b"], 1, 3, m["setup"])
			tut_ok = tut_ok and gm.orders == null
		seen.append(id)
	check("前世教学: no orders at all", tut_ok and seen.size() >= 4, str(seen))
	_start(9, {"practice": true}, ["ember"], ["anchor"])
	check("木桩练习: no orders", gm.orders == null)
	gm.step(DT)

	# 购买阶段、回合结束
	_start(9)
	var why: String = gm.orders.give("core")
	check("buy phase: refused (开战后才能指挥)", why == "开战后才能指挥", why)
	_live(2.0)
	gm.orders.give("core")
	gm.orders.give("protect", gm.player)
	gm.rounds.end_round(0, "test")
	gm.step(DT)
	check("round end: every order is cleared", gm.orders.stance.is_empty() and gm.orders.mark.is_empty())
	why = gm.orders.give("core")
	check("after the round: refused with a reason", why != "", why)

	# 换图
	_start(9)
	_live(1.0)
	gm.orders.give("core")
	var old = gm.orders
	_start(10)
	check("a new map starts with no order", gm.orders != old and gm.orders.stance.is_empty())

	# 自己阵亡
	_start(9)
	_live(2.0)
	gm.orders.give("gather")
	gm.damage(gm.heroes[3], gm.player, 99999.0, "skill", "pure")
	gm.step(DT)
	check("captain down: a 集合 in progress is dropped", gm.player.dead and gm.orders.stance.is_empty())
	why = gm.orders.give("gather")
	check("captain down: 集合 refused with a reason", why == "你倒下了，没法集合到你身边", why)
	check("captain down: the other orders still work", gm.orders.give("core") == "" and gm.orders.give("protect", gm.heroes[1]) == "")

	# F6 托管
	_start(9)
	_live(1.0)
	gm.orders.give("core")
	gm.orders.give("protect", gm.player)
	gm.set_autopilot(true)
	check("switching the autopilot on clears the orders", gm.orders.stance.is_empty() and gm.orders.mark.is_empty())
	why = gm.orders.give("core")
	check("autopilot: refused with a reason", why != "", why)
	gm.set_autopilot(false)
	check("autopilot off again: orders work", gm.orders.give("core") == "")

	# 观战
	_start(9, {"human": false, "league_watch": true})
	_live(1.0)
	why = gm.orders.give("core")
	check("spectating: refused with a reason", why == "观战中，不能指挥", why)

	# 主角在替补席
	var sub := Profiles.make("sub", 11, {"ember": 60.0}, {})
	sub["id"] = "somebody_else"
	_start(9, {"captain": "hero_pc", "profiles": [[sub, Profiles.make("b", 11), Profiles.make("c", 11)], []]})
	_live(1.0)
	why = gm.orders.give("core")
	check("captain on the bench: refused with a reason", why == "队长在替补席上，不能指挥", why)

	# 队友都阵亡
	_start(9)
	_live(2.0)
	for i in [1, 2]:
		gm.damage(gm.heroes[3], gm.heroes[i], 99999.0, "skill", "pure")
	why = gm.orders.give("core")
	check("both team mates down: refused with a reason", why == "没有队友可以指挥", why)

# ------------------------------------------------------------ 决断 survives a pressure change (design 五.4)
func _lead() -> void:
	var cap := Profiles.make("cap", 11, {"ember": 60.0}, {})
	cap["attrs"]["decision"] = 18
	var mate := Profiles.make("m", 11, {}, {})
	mate["attrs"]["composure"] = 3
	_start(9, {"hands": true, "profiles": [[cap, mate, mate], []]})
	var follow: float = gm.hands.follow
	var h = gm.heroes[1]
	var ai = h.ai
	var want := func(): return lerpf(1.2, 0.0, ai.team01) * follow
	var at_start: bool = absf(ai.engage_delay - want.call()) < 0.0001
	var tw0: float = ai.team01
	gm.rounds.score = [gm.rounds.to_win - 1, 0]      # match point
	ai._check_pressure()
	var changed: bool = ai._pressure and absf(ai.team01 - tw0) > 0.001
	check("决断 still counts after the pressure changes", follow < 0.9 and at_start and changed and absf(ai.engage_delay - want.call()) < 0.0001,
		"follow ×%.2f, 配合 %.3f -> %.3f, engage_delay %.3f" % [follow, tw0, ai.team01, ai.engage_delay])
	check("... and the order reaction uses it too", absf(gm.orders.delay_of(h) - 1.6 * (1.0 - ai.team01) * follow) < 0.0001)

# ------------------------------------------------------------ keys, hint, settings (through the real scene)
func _key(code: int) -> void:
	var ev := InputEventKey.new()
	ev.physical_keycode = code
	ev.keycode = code
	ev.pressed = true
	main.inp._unhandled_input(ev)

func _input() -> void:
	var g: MatchT = main.gm
	main.mnu.menu_root.visible = false
	var hints_seen := 0
	for i in 4:
		g._start_rounds(A, B, 1, 9 + i, {"human": true})
		var n := 0
		while g.rounds.phase != "live" and n < 3000:
			g.step(DT)
			n += 1
		if main.hd._order_hinted:
			hints_seen += 1
	check("first-time hint: on 3 maps, then no more", hints_seen == 3 and GameSettings.orders_hints == 3, "%d maps" % hints_seen)
	main.hd._update_fx_ui(DT)
	check("the order bar shows in the fight", main.hd.order_strip.visible)
	var got := []
	for k in [KEY_1, KEY_2, KEY_3, KEY_4]:
		_key(k)
		got.append(g.orders.stance.get("id", ""))
	check("keys 1–4 = 集合 开打 撤 守核心", got == ["gather", "fight", "back", "core"], str(got))
	check("one order given: remembered in the settings", GameSettings.orders_used)
	var cf := ConfigFile.new()
	cf.load(GameSettings.path)
	check("... on disk, not in the save", bool(cf.get_value("hints", "orders_used", false)) and int(cf.get_value("hints", "orders_hints", 0)) == 3)
	GameSettings.orders_hints = 0
	g._start_rounds(A, B, 1, 20, {"human": true})
	_key(KEY_1)
	check("pressed in the buy phase: no order, the reason shows", g.orders.stance.is_empty() and main.hd.deny_lbl.text == "开战后才能指挥", main.hd.deny_lbl.text)
	var n2 := 0
	while g.rounds.phase != "live" and n2 < 3000:
		g.step(DT)
		n2 += 1
	check("after one order the hint never comes back", not main.hd._order_hinted and GameSettings.orders_hints == 0)
	# F: who the mouse means
	var me = g.player
	var foe = g.heroes[3]
	me.position = Vector2(-600, 0)
	g.heroes[1].position = Vector2(-600, 300)
	g.heroes[2].position = Vector2(-600, -300)
	foe.position = Vector2(-200, 0)
	g.heroes[4].position = Vector2(900, 500)
	g.heroes[5].position = Vector2(900, -500)
	g._update_vis()
	var inp = main.inp
	check("F on an opponent means him", inp._order_target(foe.position + Vector2(40, 0)) == foe)
	check("F on a team mate or oneself means him", inp._order_target(g.heroes[1].position) == g.heroes[1] and inp._order_target(me.position) == me)
	check("F near an opponent (within 260) still means him", inp._order_target(foe.position + Vector2(0, -250)) == foe)
	check("F at nothing means nobody", inp._order_target(Vector2(0, 700)) == null and inp._order_target(g.heroes[1].position + Vector2(0, 200)) == null)
	_key(KEY_F)
	check("F gives a mark or says why not", not g.orders.mark.is_empty() or main.hd.deny_lbl.text != "")
	g.orders.clear()
	main.hd.deny_lbl.text = ""
	var mb := InputEventMouseButton.new()
	mb.button_index = MOUSE_BUTTON_MIDDLE
	mb.pressed = true
	main.inp._unhandled_input(mb)
	check("the middle button does the same as F", not g.orders.mark.is_empty() or main.hd.deny_lbl.text != "")
	main.hd._update_fx_ui(DT)
	g.set_autopilot(true)
	main.hd._update_fx_ui(DT)
	check("the order bar hides on autopilot", not main.hd.order_strip.visible)
	g.set_autopilot(false)
	var m: Dictionary = Tutorial.build_match("m1_bots")
	g._start_rounds(m["a"], m["b"], 1, 3, m["setup"])
	var n3 := 0
	while g.rounds.phase != "live" and n3 < 3000:
		g.step(DT)
		n3 += 1
	main.hd._update_fx_ui(DT)
	_key(KEY_1)
	_key(KEY_F)
	check("前世教学: no bar, no hint, the keys do nothing", g.orders == null and not main.hd.order_strip.visible and not main.hd._order_hinted)
