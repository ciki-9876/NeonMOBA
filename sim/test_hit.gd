extends SceneTree
## 受击判定 = 脚底圈：瞄准线（子弹、技能弹道、光束）从圈边稍外经过也算命中，再远就不算；墙后面不算。
## godot --headless --script res://sim/test_hit.gd
const MatchT = preload("res://game/match.gd")
const HeroesDB = preload("res://heroes_db.gd")
const DT := MatchT.DT
var fails := 0
var gm

func check(name: String, ok: bool, detail := "") -> void:
	if not ok:
		fails += 1
	print("%s %s%s" % ["ok  " if ok else "FAIL", name, ("  (" + detail + ")") if detail != "" else ""])

func fresh(a: String, b: String, map := "core_open") -> void:
	gm._start_rounds([a, "aegis", "tide"], [b, "rail", "lumen"], 1, 5, {"human": false, "map": map})
	while gm.rounds.phase != "live":
		gm.step(DT)
	for i in gm.heroes.size():
		var h = gm.heroes[i]
		h.ai = null
		h.ctl_move = Vector2.ZERO
		h.ctl_fire = false
		h.position = Vector2(-900 + 60 * i, 800)
	gm.bolts.clear()

## one basic-attack bolt whose line passes `off` beside the target: did it hit?
func bolt(t, off: float) -> bool:
	var s = gm.heroes[0]
	s.position = Vector2(-300, 0)
	t.position = Vector2(100, 0)
	gm.bolts.clear()
	var before: float = float(t.stats.get("atk_taken", 0.0))
	gm.spawn_bolt(s, Vector2(-270, off), Vector2.RIGHT, 1.0, {"proc": false, "bonus": 0.0, "ls": 0.0})
	for i in 60:
		gm._update_bolts(DT)
	return float(t.stats.get("atk_taken", 0.0)) > before

func _initialize() -> void:
	gm = MatchT.new()
	root.add_child(gm)
	var bad := []
	for id in HeroesDB.ORDER:
		fresh("ember", str(id))
		var t = gm.heroes[3]
		var ring: float = t.hit_r
		if not (bolt(t, 0.0) and bolt(t, ring * 0.7) and bolt(t, -ring) and bolt(t, ring + 6.0)) or bolt(t, ring + 14.0) or bolt(t, -ring - 14.0):
			bad.append(id)
	check("18 个英雄：瞄准线在圈内、圈边、圈外 6 都命中，圈外 14 不命中", bad.is_empty(), str(bad))
	fresh("ember", "anchor")
	var a = gm.heroes[3]
	check("脚底圈比碰撞体积大", a.hit_r > a.radius + 20.0, "%.1f / %.1f" % [a.hit_r, a.radius])
	# skills: circles and beams touch the ring too
	a.position = Vector2(100, 0)
	check("范围技能：圈擦到脚底圈算命中", a in gm.foes_in(0, Vector2(100 + 200 + a.hit_r - 2.0, 0), 200.0) and not (a in gm.foes_in(0, Vector2(100 + 200 + a.hit_r + 2.0, 0), 200.0)))
	check("弹道技能：擦到脚底圈算命中", gm.touches(a, Vector2(100, 30 + a.hit_r - 2.0), 30.0) and not gm.touches(a, Vector2(100, 30 + a.hit_r + 2.0), 30.0))
	# a 60 thick wall between the shot and a hero who hugs it from behind
	fresh("ember", "anchor", "core_pillars")
	a = gm.heroes[3]
	var wall: Rect2 = gm.terrain.rects.filter(func(q): return q.position.y < 0.0 and absf(q.get_center().x) < 10.0)[0]
	a.position = Vector2(0, wall.position.y - a.radius - 1.0)
	var shot := Vector2(0, wall.end.y + 2.0)
	check("隔着墙不会被扩大的判定打到", not gm.touches(a, shot, 60.0) and a.position.distance_to(shot) < 60.0 + a.hit_r)
	print("RESULT %s" % ("OK" if fails == 0 else "FAIL %d" % fails))
	quit(1 if fails > 0 else 0)
