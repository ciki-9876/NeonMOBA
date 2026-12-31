extends SceneTree
## Every long map against the standard of the accepted ones (docs/地图制作规范.md).
##   godot --headless --path . --script res://sim/test_maps.gd                          the drawing of all of them (seconds)
##   godot --headless --path . --script res://sim/test_maps.gd -- <map> --play 10       one map, and the AI plays 10 matches of it (minutes)
## FAIL = a rule is broken, it cannot go in. WARN = outside of what the accepted maps have: change it, or write down in the design why.
const MatchT = preload("res://game/match.gd")
const Maps = preload("res://game/maps.gd")
const Rounds = preload("res://game/rounds.gd")
const C = preload("res://game/consts.gd")
const Tune = preload("res://game/tuning.gd")
const Long = preload("res://game/objectives/long.gd")
const DT := MatchT.DT
const SPEED := 250.0              # what the times are worked out with: no enemies, no dashes
const FIELD := Vector2(1500, 950)
const HOME := 1350.0
const SLIT := [25.0, 55.0]        # (sized) a gap like this looks open, lets the small heroes through (body 42) and not the big ones (52)
const CLEAR := 120.0              # (sized) between a track or a lane and the next wall: a cart (62) and somebody beside it
const LANE := 110.0               # (sized) a way counts as one from this width
## [least, most] of the four accepted maps, a little wider
const RANGE := {"hard": [5.0, 9.0], "water": [0.4, 2.5], "brush": [3.0, 6.0], "cut": [20.0, 42.0], "routes": [3, 9], "breaks": [2, 8], "mid": [5.5, 8.0]}
var fails := 0
var warns := 0
var gm

func say(kind: String, name: String, v: String) -> void:
	fails += 1 if kind == "FAIL" else 0
	warns += 1 if kind == "WARN" else 0
	print("%s %s%s" % [kind, name, "：" + v if v != "" else ""])

func rule(name: String, ok: bool, v := "") -> void:
	say("ok  " if ok else "FAIL", name, v)

func within(name: String, key: String, x: float, unit := "") -> void:
	var r: Array = RANGE[key]
	say("ok  " if x >= float(r[0]) and x <= float(r[1]) else "WARN", name, "%s%s（标准 %s–%s）" % [String.num(x, 1), unit, String.num(r[0], 1), String.num(r[1], 1)])

## every piece has its twin turned by 180°
func twins(list: Array) -> bool:
	return list.all(func(a): return list.any(func(b):
		if a is Rect2:
			return (a.position + b.end).length() < 0.6 and (a.end + b.position).length() < 0.6
		if a is Array:
			return (a[0] + b[0]).length() < 0.6 and is_equal_approx(float(a[1]), float(b[1]))
		return (a + b).length() < 0.6))

func dist(a, b) -> float:                 # between the edges of two obstacles, [centre, r] or Rect2
	if a is Rect2 and b is Rect2:
		return Vector2(maxf(0.0, maxf(a.position.x - b.end.x, b.position.x - a.end.x)), maxf(0.0, maxf(a.position.y - b.end.y, b.position.y - a.end.y))).length()
	if a is Rect2:
		return dist(b, a)
	if b is Rect2:
		return maxf(0.0, (a[0] as Vector2).distance_to((a[0] as Vector2).clamp(b.position, b.end)) - float(a[1]))
	return maxf(0.0, (a[0] as Vector2).distance_to(b[0]) - float(a[1]) - float(b[1]))

func drawing(id: String) -> void:
	var raw: Dictionary = Maps.MAPS[id]
	gm._start_rounds(["aegis", "ember", "tide"], ["frost", "rail", "lumen"], 1, 5, {"human": false, "map": id})
	var t = gm.terrain
	var long: bool = raw.has("field")
	rule("长方形场地 1500 × 950", long and (raw["field"] as Vector2).is_equal_approx(FIELD))
	say("ok  " if is_equal_approx(float(raw.get("home", 0.0)), HOME) else "WARN", "出生点离中间 1350", "%d" % int(raw.get("home", 0.0)))
	rule("爆炸会被墙挡住（cover）", bool(raw.get("cover", false)))
	var bad := []
	for k in ["pillars", "walls", "breaks", "water", "brush", "packs"]:
		if not twins(raw.get(k, [])):
			bad.append(k)
	rule("转 180° 完全一样", bad.is_empty() and t.symmetric, "、".join(PackedStringArray(bad)))
	var F: Vector2 = t.field if long else Vector2(t.arena_r, t.arena_r)
	var area: float = 4.0 * F.x * F.y if long else PI * t.arena_r * t.arena_r
	var hard := 0.0
	for rc in t.rects: hard += rc.get_area()
	for c in t.circles: hard += PI * float(c[1]) * float(c[1])
	var wet := 0.0
	for rc in t.water: wet += rc.get_area()
	var green := 0.0
	for c in t.brush: green += PI * float(c[1]) * float(c[1])
	within("硬掩体（墙、立柱、可碎墙）", "hard", 100.0 * hard / area, "%")
	within("水池", "water", 100.0 * wet / area, "%")
	within("草丛", "brush", 100.0 * green / area, "%")
	within("可碎墙", "breaks", t.breaks.size(), " 段")
	# ---- where one can walk
	var cells := {}
	var h: int = t._half
	for y in range(-h, h + 1):
		for x in range(-h, h + 1):
			if not t.astar.is_point_solid(Vector2i(x, y)):
				cells[Vector2i(x, y)] = true
	var from: Vector2i = t._free_cell(gm.home_pos(0))
	var seen := {from: true}
	var todo := [from]
	while not todo.is_empty():
		var c: Vector2i = todo.pop_back()
		for q in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			if cells.has(c + q) and not seen.has(c + q):
				seen[c + q] = true
				todo.append(c + q)
	rule("没有走不到的角落", seen.size() == cells.size(), "%d 格走不到" % (cells.size() - seen.size()) if seen.size() != cells.size() else "")
	# (two pieces that touch are one wall)
	var all: Array = t.rects + t.circles + t.water
	var tight := []
	for i in all.size():
		for j in range(i + 1, all.size()):
			var g: float = dist(all[i], all[j])
			if g > SLIT[0] and g < SLIT[1]:
				var at: Vector2 = (all[i].get_center() if all[i] is Rect2 else all[i][0]) / Tune.field
				tight.append("%d 宽，在 (%d, %d) 旁边" % [g, at.x, at.y])
	say("ok  " if tight.is_empty() else "WARN", "没有小个子能过、大个子过不去的缝（要么贴住，要么留 60 以上，未放大）", "；".join(PackedStringArray(tight)))
	var over := 0
	for b in t.brush:
		for rc in t.rects + t.water:
			over += 1 if dist(b, rc) <= 0.0 and (b[0] as Vector2).distance_to((b[0] as Vector2).clamp(rc.position, rc.end)) < float(b[1]) * 0.80 else 0
	rule("草丛没有长进墙里", over == 0, "%d 处" % over if over > 0 else "")
	var near: int = all.filter(func(q): return dist([gm.home_pos(0), gm.rounds.SPAWN_R], q) < 20.0).size()
	rule("出生点周围是空的", near == 0, "%d 个障碍" % near if near > 0 else "")
	var tall: Array = t.rects.filter(func(rc): return rc.size.y > 300.0)
	say("ok  " if tall.is_empty() or tall.size() <= 2 else "WARN", "竖墙不长（斜视角会挡人，最多两段超过 300）", "%d 段" % tall.size())
	# ---- ways across the middle, at the line x = 0 or as near to it as the drawing is widest open
	var ways := 0
	var run := 0.0
	var y0: float = -F.y
	while y0 <= F.y:
		if t.no_ground(Vector2(0, y0), 0.0) or absf(y0) > F.y - 1.0:
			ways += 1 if run >= LANE else 0
			run = 0.0
		else:
			run += 5.0
		y0 += 5.0
	within("穿过中线的通道", "routes", ways, " 条")
	# ---- cover: how often a shot of 450 is stopped
	var rg := RandomNumberGenerator.new()
	rg.seed = 1
	var keys: Array = cells.keys()
	var cut := 0
	var n := 0
	for i in 6000:
		var a: Vector2 = Vector2(keys[rg.randi() % keys.size()]) * t.CELL
		var b: Vector2 = a + Vector2.from_angle(rg.randf() * TAU) * 540.0
		if t.no_ground(b, 20.0) or (long and (absf(b.x) > F.x or absf(b.y) > F.y)):
			continue
		n += 1
		cut += 1 if not t.has_los(a, b) else 0
	within("远程射程内被挡住的直线", "cut", 100.0 * cut / maxf(1.0, n), "%")
	var way := func(a: Vector2, b: Vector2) -> float:
		var s := 0.0
		for q in t.path(a, b, 26.0):
			s += a.distance_to(q)
			a = q
		return s / SPEED
	within("出生点走到正中间", "mid", way.call(gm.home_pos(0), gm.clamp_pos(Vector2(60, 60), 30.0)), " 秒")
	var packs: Array = raw.get("packs", [])
	if gm.rounds.obj.id != "zone":
		rule("场地道具点：成对，都在空地上", packs.size() >= 4 and packs.size() % 2 == 0 and packs.all(func(p): return not t.no_ground(p * Tune.field, 40.0)), "%d 个" % packs.size())
	# ---- what the teams fight over
	var spots: Array = raw.get("tower", []) + raw.get("base", []) + raw.get("drops", [])
	var rings: Array = raw.get("cannon", []) + raw.get("zones", {}).values().map(func(z): return [z[1], z[2]])
	for q in rings:
		var free := 0
		for i in 400:                      # a sunflower: evenly over the disc
			free += 1 if not t.no_ground(((q[0] as Vector2) + Vector2.from_angle(i * 2.39996) * sqrt((i + 0.5) / 400.0) * float(q[1])) * Tune.field, 24.0) else 0
		rule("圈 (%d, %d) 里站得下人（至少六成地面）" % [q[0].x, q[0].y], free >= 240, "%d%%" % (free / 4))
	spots += raw.get("cannon", []).map(func(c): return c[0])
	if not spots.is_empty():
		var shut: Array = spots.filter(func(p): return t.no_ground(p * Tune.field, 60.0) or t.no_ground(-p * Tune.field, 60.0))
		rule("目标点在空地上（四周 50 内没有墙和水）", shut.is_empty(), str(shut) if not shut.is_empty() else "")
	spots += raw.get("zones", {}).values().map(func(z): return z[1])
	if not spots.is_empty():
		var times: Array = spots.map(func(p): return "%.1f / %.1f" % [way.call(gm.home_pos(0), p * Tune.field), way.call(gm.home_pos(1), p * Tune.field)])
		print("     左队 / 右队走到各目标点的秒数：", ", ".join(PackedStringArray(times)))
	for k in ["track", "lane"]:
		if not raw.has(k):
			continue
		var line: Array = Long.bend(raw[k], 110.0 if k == "track" else 160.0)
		var tight2 := 1e9
		var length := 0.0
		for i in range(1, line.size()):
			length += (line[i] as Vector2).distance_to(line[i - 1])
			for u in 10:
				var p: Vector2 = (line[i - 1] as Vector2).lerp(line[i], u / 10.0) * Tune.field
				for q in all:
					tight2 = minf(tight2, dist([p, 0.0], q))
		rule("%s没有压到墙和水（至少隔 %d）" % ["轨道" if k == "track" else "兵线", int(CLEAR)], tight2 >= CLEAR, "最近 %d，全长 %d" % [int(tight2), int(length * Tune.field)])
	# ---- what belongs to it
	var ground: String = "res://art/hero3d/floor_%s.webp" % id
	rule("地面贴图", FileAccess.file_exists(ground) and FileAccess.file_exists("res://art/hero3d/neon_%s.png" % id), ground)
	rule("名字和一句话说明", str(raw.get("name", "")).contains(" · ") and str(raw.get("desc", "")).length() >= 20)
	rule("GM「对战」页能选到（GM_ORDER）", id in Maps.GM_ORDER or id in Maps.ORDER)

func play(id: String, games: int) -> void:
	var len := []
	var kills := []
	var where := {}
	var close := 0
	var full := 0
	var mates := []
	var fight := 0
	var live := 0
	var ends := {}
	var side := 0
	for g in games:
		gm.reseed(700 + g)
		var a := ["", "", ""]
		var b := ["", "", ""]
		gm._fill_random(a)
		gm._fill_random(b)
		gm._start_rounds(a, b, 1, 700 + g, {"human": false, "map": id})
		var steps := 0
		while gm.state == C.S.PLAY and steps < 60000:
			gm.step(DT)
			steps += 1
			if gm.rounds.phase != "live" or steps % 15 != 0:
				continue
			live += 1
			var up: Array = gm.heroes.filter(func(h): return not h.dead)
			fight += 1 if up.any(func(h): return gm.t - h.last_hurt < 2.0) else 0
			for h in up:
				var c := Vector2i((h.position / 150.0).floor())
				where[c] = int(where.get(c, 0)) + 1
				for q in up:
					if q.team == h.team and q.uid > h.uid:
						mates.append(h.position.distance_to(q.position))
			if up.size() == 6:
				full += 1
				close += 1 if up.any(func(h): return up.filter(func(q): return q.position.distance_to(h.position) < 500.0).size() >= 5) else 0
		len.append(gm.t)
		kills.append(gm.team_kills[0] + gm.team_kills[1])
		side += 1 if gm.winner == 0 else 0
		var why: String = str(gm.rounds.last_reason)
		ends[why] = int(ends.get(why, 0)) + 1
	len.sort()
	kills.sort()
	mates.sort()
	var v: Array = where.values()
	v.sort()
	v.reverse()
	var sum := 0
	for x in v: sum += x
	var acc := 0
	var used := 0
	for x in v:
		if acc >= sum * 0.8: break
		acc += x
		used += 1
	var F: Vector2 = gm.terrain.field
	var area: float = 4.0 * F.x * F.y if F != Vector2.ZERO else PI * gm.terrain.arena_r * gm.terrain.arena_r
	print("---- %d 局 AI 对打（只看结构，不是平衡测试）" % games)
	say("ok  " if len[len.size() / 2] >= 250.0 and len[len.size() / 2] <= 315.0 else "WARN", "一局多长（中位 250–315 秒，和其他长局同一档）", "%d–%d 秒，中位 %d" % [len[0], len[-1], len[len.size() / 2]])
	print("     怎么结束的：", ends, "；左边赢 %d 局" % side)
	var pm: float = 60.0 * kills[kills.size() / 2] / len[len.size() / 2]
	say("ok  " if pm >= 1.5 else "WARN", "每分钟双方共击倒（至少 1.5）", "%.1f" % pm)
	print("     双方共击倒：%d–%d，中位 %d" % [kills[0], kills[-1], kills[kills.size() / 2]])
	print("     有人在挨打的时间：%d%%" % int(100.0 * fight / live))
	say("ok  " if 100.0 * used * 22500.0 / area >= 10.0 else "WARN", "80% 的时间花在多大的场地上（至少 10%）", "%.0f%%" % (100.0 * used * 22500.0 / area))
	say("ok  " if 100.0 * close / maxf(1.0, full) <= 40.0 else "WARN", "六人都活着时，五人以上挤成一团（不超过 40%）", "%.0f%%" % (100.0 * close / maxf(1.0, full)))
	say("ok  " if mates[mates.size() / 2] >= 300.0 else "WARN", "队友之间的距离，中位（至少 300）", "%d" % int(mates[mates.size() / 2]))

## the first minute of a match, every hero, every step; turned = the teams have swapped sides
func minute(id: String, mseed: int, turned: bool) -> Array:
	gm.reseed(mseed)
	var a := ["", "", ""]
	var b := ["", "", ""]
	gm._fill_random(a)
	gm._fill_random(b)
	gm._start_rounds(b if turned else a, a if turned else b, 1, mseed, {"human": false, "map": id, "first": 1 if turned else 0})
	gm.terrain.breaks.clear()             # their order in the list is not turned
	var out := []
	for i in int(60.0 / DT):
		gm.step(DT)
		out.append(gm.heroes.map(func(h): return h.position * (-1.0 if turned else 1.0)))
	return out

func sides(id: String) -> void:
	var apart := []
	for s in 4:
		var a: Array = minute(id, 31 + s, false)
		var b: Array = minute(id, 31 + s, true)
		for i in a.size():
			if range(6).any(func(k): return (a[i][k] as Vector2).distance_to(b[i][k]) > 5.0):
				apart.append(snappedf(i * DT, 0.1))
				break
	rule("左右公平：双方换边再打，头 60 秒走位一样（4 局里最多 2 局分岔，且不早于 20 秒）", apart.size() <= 2 and (apart.is_empty() or float(apart.min()) > 20.0), str(apart))

func _initialize() -> void:
	gm = MatchT.new()
	root.add_child(gm)
	var a := OS.get_cmdline_user_args()
	var ids: Array = Maps.GM_ORDER if a.is_empty() or a[0].begins_with("--") else [a[0]]
	for id in ids:
		if not Maps.MAPS.has(id):
			say("FAIL", "没有这张图", id)
			continue
		print("==== %s  %s" % [id, Maps.MAPS[id]["name"]])
		drawing(id)
		if a.has("--play"):
			sides(id)
			play(id, int(a[a.find("--play") + 1]))
	print("RESULT %s (%d failed, %d warnings)" % ["OK" if fails == 0 else "FAILED", fails, warns])
	quit(1 if fails > 0 else 0)
