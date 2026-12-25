extends SceneTree
## 释放预览 (game/preview.gd) 说的和技能真正打到的是不是同一批人：18 个英雄的每个主动技能，随机站位，先看预览再真的放。
## godot --headless --script res://sim/test_preview.gd [-- --n 6 --v 1]
const MatchT = preload("res://game/match.gd")
const HeroesDB = preload("res://heroes_db.gd")
const Preview = preload("res://game/preview.gd")
const DT := MatchT.DT
var fails := 0
var gm

func check(name: String, ok: bool, detail := "") -> void:
	if not ok:
		fails += 1
	print("%s %s%s" % ["ok  " if ok else "FAIL", name, ("  (" + detail + ")") if detail != "" else ""])

func pierces(effects: Array) -> bool:
	for e in effects:
		if str(e.get("do", "")) == "shot":
			return bool(e.get("pierce", false))
		for k in ["then", "each"]:
			if e.has(k) and not pierces(e[k]):
				return false
	return true

func _initialize() -> void:
	gm = MatchT.new()
	root.add_child(gm)
	var args := OS.get_cmdline_user_args()
	var n := 6
	for i in args.size():
		if args[i] == "--n": n = int(args[i + 1])
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var seen_hits := 0
	for id in HeroesDB.ORDER:
		var bad := []
		for s in ["w", "q", "r"]:
			for k in n:
				gm._start_rounds([str(id), "aegis", "tide"], ["frost", "rail", "lumen"], 1, 5 + k, {"human": false, "map": "core_pillars"})
				while gm.rounds.phase != "live":
					gm.step(DT)
				var h = gm.heroes[0]
				h.position = Vector2(0, 0)
				for u in gm.heroes:
					u.ai = null
					u.inv = []              # the heat of a 灼热器 hits people the skill does not
					u.recalc()
					u.ctl_move = Vector2.ZERO
					u.ctl_fire = false
					u.max_hp = 1.0e6
					u.hp = 1.0e6
				for j in range(1, 6):
					gm.heroes[j].position = Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(110, 700)
					gm.heroes[j].position = gm.clamp_pos(gm.heroes[j].position, gm.heroes[j].radius)
				gm._update_vis()
				var t = gm.heroes[3 + k % 3]
				h.ctl_aim = t.position + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(0, 90)
				h.face = (h.ctl_aim - h.position).angle()
				h.mana = 9999.0
				h.mana_max = 9999.0
				var charged: bool = h.sdef[s].has("charge")
				var pv: Dictionary = Preview.of(h, s, h.ctl_aim, 1.0 if charged else 0.0)
				var want := []
				for u in pv["hit"]:
					if u.team != h.team:
						want.append(u.uid)
				var hidden := []                   # the preview never gives away who stands in the brush
				for u in gm.heroes:
					if u.team != h.team and not gm.visible_to(u, 0):
						hidden.append(u.uid)
				if h.ready_error(s) != "":
					bad.append(s + ":" + h.ready_error(s))
					continue
				if h.cast_error(s, h.soft_target(s)) != "":
					continue                       # nobody near (the blade's R): nothing to compare
				# cast it for real; the foes stand still
				h.kit.cast(s, h.soft_target(s) if h.sdef[s]["type"] == "ally" else null, h.cast_pos_for(s, h.ctl_aim) if h.sdef[s]["type"] != "ally" else h.soft_target(s).position, 1.0 if charged else 0.0)
				var got := {}
				var spots := {}
				for u in gm.heroes:
					spots[u] = u.position
				for f in 150:
					for u in gm.heroes:
						if u != h:
							u.position = spots[u]
							u.pull = Vector2.ZERO
							u.knock = Vector2.ZERO
							u.dash = {}
					gm.step(DT)
					for u in gm.heroes:
						if u.team != h.team and (u.hp < 1.0e6 or u.stun > 0.0 or u.slow > 0.0 or u.silence > 0.0 or u.has_buff("root") or u.has_buff("taunt")):
							got[u.uid] = true
				var g2: Array = got.keys().filter(func(x): return not (x in hidden))
				g2.sort()
				want.sort()
				seen_hits += g2.size()
				var ok: bool = g2 == want
				if not pierces(h.sdef[s].get("effects", [])):
					ok = (g2.is_empty() == want.is_empty()) and g2.all(func(x): return x in want)
				if str(id) == "blade" and s == "r":
					ok = want.all(func(x): return x in g2)      # the dance jumps on from the circle to whoever is near
				if not ok:
					bad.append("%s#%d want %s got %s" % [s, k, want, g2])
		check("%s 的预览和实际一致" % HeroesDB.HEROES[id]["name"], bad.is_empty(), str(bad))
	check("真的打到过人", seen_hits > 40, str(seen_hits))
	print("RESULT %s" % ("OK" if fails == 0 else "FAIL %d" % fails))
	quit(1 if fails > 0 else 0)
