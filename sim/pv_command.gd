extends SceneTree
## 队长指挥的平衡实验（docs/design/队长指挥设计.md 第六节）：主角也由 AI 打，另外按固定策略发指令。
## 同一个 --seed / --games 下，各组打的是同一批种子、阵容、地图。
##   none   不指挥（对照）
##   smart  合理指挥：集火血最少的可见对手；我方人多就开打；少两人就撤；核心开了且人数不少就守核心
##   core   只按守核心，到期就续
##   fight  只按开打，到期就续
##   gather / protect  只按集合 / 只按保护自己，到期就续
##   regroup 只在主角附近有对手、又有队友离得远时喊集合（一直按集合会互相等：AI 主角等坦克上前，坦克等主角）
##   random 乱按：每 3 秒随机一个
##   s_focus / s_fight / s_back / s_core  合理指挥里只留这一个指令（某组数字不对时，用来找是哪个指令的问题）
##   godot --headless --path . --script res://sim/pv_command.gd -- --arm smart --games 200 --seed 900
## 一张图几秒钟；200 张超过 10 分钟，可以分段跑（--seed 900 --games 100，再 --seed 1000 --games 100），胜场相加。
const MatchT = preload("res://game/match.gd")
const C = preload("res://game/consts.gd")
const Profiles = preload("res://game/profiles.gd")
const Orders = preload("res://game/orders.gd")
const ARMS := ["none", "smart", "core", "fight", "random", "gather", "protect", "s_focus", "s_fight", "s_back", "s_core", "regroup"]
const EVERY := 15          # steps between two looks of the script (0.25 s)
var opt := {"arm": "none", "games": "40", "seed": "900"}
var sent := {}             # order id -> orders that got through (renewals included)
var rng := RandomNumberGenerator.new()

func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	for i in range(0, a.size() - 1, 2):
		opt[a[i].trim_prefix("--")] = a[i + 1]
	var arm: String = opt["arm"]
	if not arm in ARMS:
		push_error("--arm must be one of " + ", ".join(PackedStringArray(ARMS)))
		quit(1)
		return
	for id in Orders.DEFS:
		sent[id] = 0
	var gm := MatchT.new()
	root.add_child(gm)
	var n := int(opt["games"])
	var wins := 0
	var unfinished := 0
	var secs := 0.0
	for gi in n:
		var sd: int = int(opt["seed"]) + gi
		gm.reseed(sd)
		var ta := ["", "", ""]
		var tb := ["", "", ""]
		gm._fill_random(ta)
		gm._fill_random(tb)
		var ps := []
		for tm in 2:
			var t := []
			for i in 3:
				t.append(Profiles.make("P", 11, {str((ta if tm == 0 else tb)[i]): 60.0}, {}))
			ps.append(t)
		# seat and map depend on the seed only, so a run split in two plays the same games
		gm._start_rounds(ta, tb, 1, sd, {"human": false, "orders_ai": true, "map": ["core_pillars", "core_gate"][sd % 2],
			"profiles": ps, "runes": [{}, {}], "player_slot": sd % 3})
		rng.seed = sd * 7919 + 17
		var steps := 0
		var since := 0.0
		while gm.state == C.S.PLAY and steps < 90000:
			if arm != "none" and steps % EVERY == 0 and gm.rounds.phase == "live":
				match arm:
					"smart", "s_focus", "s_fight", "s_back", "s_core":
						_smart(gm)
					"regroup":
						_regroup(gm)
					"protect":
						if not gm.player.dead:
							_keep(gm, "protect", gm.player)
					"core", "fight", "gather":
						_keep(gm, arm)
					"random":
						since += EVERY * MatchT.DT
						if since >= 3.0:
							since = 0.0
							_random(gm)
			gm.step(MatchT.DT)
			steps += 1
		secs += steps * MatchT.DT
		if gm.state == C.S.PLAY:
			unfinished += 1
		elif gm.winner == 0:
			wins += 1
	var counts := []
	for id in sent:
		counts.append("%s=%d" % [id, sent[id]])
	print("RESULT arm=%s seed=%s games=%d wins=%d win=%.1f%% unfinished=%d avg_secs=%.0f %s" % [arm, opt["seed"], n, wins,
		100.0 * wins / maxf(1.0, n), unfinished, secs / maxf(1.0, n), " ".join(PackedStringArray(counts))])
	quit()

func _give(gm: MatchT, id: String, unit = null) -> void:
	if str(opt["arm"]).begins_with("s_") and str(opt["arm"]) != "s_" + id:
		return             # one part of the sensible captain
	if gm.orders.give(id, unit) == "":
		sent[id] += 1

## give a stance if its line holds something else or is about to run out
func _keep(gm: MatchT, id: String, unit = null) -> void:
	var cur: Dictionary = gm.orders.mark if str(Orders.DEFS[id]["line"]) == "mark" else gm.orders.stance
	if cur.is_empty() or cur["id"] != id or (unit != null and cur.get("unit") != unit) or float(cur["until"]) - gm.t < 0.5:
		_give(gm, id, unit)

func _smart(gm: MatchT) -> void:
	var alive := [0, 0]
	var weakest = null
	for h in gm.heroes:
		if h.dead:
			continue
		alive[h.team] += 1
		if h.team == 1 and gm.visible_to(h, 0) and (weakest == null or h.hp < weakest.hp):
			weakest = h
	if weakest != null:
		# stay on the marked one unless somebody is clearly weaker: a new mark costs the reaction time again
		var cur: Dictionary = gm.orders.mark
		if not cur.is_empty() and not cur["unit"].dead and gm.visible_to(cur["unit"], 0) and float(weakest.hp) > float(cur["unit"].hp) * 0.8:
			weakest = cur["unit"]
		_keep(gm, "focus", weakest)
	if alive[0] > alive[1]:
		_keep(gm, "fight")
	elif alive[1] - alive[0] >= 2:
		_keep(gm, "back")
	elif gm.rounds.obj.is_open() and alive[0] >= alive[1]:
		_keep(gm, "core")

## 集合 as a call for help: someone is on the captain and a team mate is far away
func _regroup(gm: MatchT) -> void:
	var foe = gm.nearest_foe_hero(0, gm.player.position)
	if gm.player.dead or foe == null or foe.position.distance_to(gm.player.position) > 700.0:
		return
	for h in gm.orders.mates():
		if not h.dead and h.position.distance_to(gm.player.position) > 550.0:
			_keep(gm, "gather")
			return

func _random(gm: MatchT) -> void:
	var ids: Array = Orders.DEFS.keys()
	var id: String = ids[rng.randi() % ids.size()]
	var picks := []
	for h in gm.heroes:
		if h.dead:
			continue
		if (id == "focus" and h.team == 1 and gm.visible_to(h, 0)) or (id == "protect" and h.team == 0):
			picks.append(h)
	_give(gm, id, null if picks.is_empty() else picks[rng.randi() % picks.size()])
