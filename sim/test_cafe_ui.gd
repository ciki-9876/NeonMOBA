extends SceneTree
## The cafe one walks in (ui/cafe): every place can be reached at every building level, the player stays out of the furniture, E and the
## mouse do what the yellow chip says, talking, building and the small thing of the day go through the real rules. No picture needed.
const Season := preload("res://game/league/season.gd")
const Story := preload("res://game/story/story.gd")
const Growth := preload("res://game/league/growth.gd")
const Calendar := preload("res://game/league/calendar.gd")
const Finance := preload("res://game/league/finance.gd")
const Cafe := preload("res://game/league/cafe.gd")
const Desk := preload("res://game/league/desk.gd")
const L := preload("res://toy/cafe/layout.gd")
var main
var lg
var bad := 0
func check(name: String, ok: bool, info := "") -> void:
	print("%s  %s %s" % ["ok  " if ok else "FAIL", name, "" if ok else info])
	if not ok:
		bad += 1
func _initialize() -> void:
	load("res://game/save.gd").delete()
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	_run.call_deferred()
func _frames(n: int) -> void:
	for i in n:
		await process_frame
func _walk(st, sec: float) -> void:
	for i in int(sec * 30):
		st.step(1.0 / 30.0)
func _run() -> void:
	await _frames(4)
	lg = main.lg
	var s: Dictionary = Season.create(5, {"pick": "rin"})
	Story.auto_resolve(s)
	for _k in 2:
		Season.quick_rest(s, false)
		Season.advance(s)
	Story.auto_resolve(s)
	Growth.settle(s)
	Growth.club(s["world"])["rewards"] = []
	s["world"]["club"]["money"] = 90000
	lg._enter()
	lg.season = s
	lg.view = "hub"
	lg.shell.set_device("room")
	await _frames(3)
	var cafe = lg.shell.cafe
	var st = cafe.stage
	check("the room is there and the captain stands in it", st != null and st.mode == "walk" and st.me.visible and st.people.size() >= 6, str(st.people.keys() if st != null else ""))
	cafe.set_process(false)
	st.rng.seed = 24                  # the screen seeds the room at random; a test has to see the same room every time
	st.strolls = 1.0e9                # and nobody gets up for a drink while we walk over to talk to him (seed 24 used to fail that way)
	# ---- ways
	var from := Vector2(-1.5, 1.95)
	var lost := []
	for lvl in 4:
		st.lv = {"gym": lvl, "lounge": lvl, "data": lvl, "studio": lvl}
		st.seats = L.seats(st.lv)
		st._map()
		for k in st.seats:
			if k == "me":
				continue
			var q: Array = st.seats[k]
			var way: PackedVector2Array = st.route(from, Vector2(q[4], q[5]))
			if way.is_empty() or way[way.size() - 1].distance_to(Vector2(q[4], q[5])) > 0.40:
				lost.append("%s level %d (%.2f)" % [k, lvl, -1.0 if way.is_empty() else way[way.size() - 1].distance_to(Vector2(q[4], q[5]))])
		for k in L.STANDS:
			if k in ["counter", "counter2", "shelf", "far", "plan", "studio", "island", "arcade", "coffee"] and (k in ["counter", "counter2", "shelf", "far"] or lvl == 0):
				continue
			var q: Array = L.STANDS[k]
			var way: PackedVector2Array = st.route(from, Vector2(q[0], q[1]))
			if way.is_empty() or way[way.size() - 1].distance_to(Vector2(q[0], q[1])) > 0.45:
				lost.append("%s level %d (%.2f)" % [k, lvl, -1.0 if way.is_empty() else way[way.size() - 1].distance_to(Vector2(q[0], q[1]))])
		for k in L.POINTS:
			var q: Array = L.POINTS[k]
			var to: Vector2 = st._push(Vector2(q[0], q[1]), 0.22)
			var way: PackedVector2Array = st.route(from, to)
			if way.is_empty() or way[way.size() - 1].distance_to(Vector2(q[0], q[1])) > float(q[3]):
				lost.append("%s level %d, out of reach" % [k, lvl])
	check("every chair, place and building can be walked to at level 0 to 3", lost.is_empty(), str(lost))
	# ---- pushed about at random the player never ends inside something
	var r := RandomNumberGenerator.new()
	r.seed = 3
	var inside := 0
	for i in 700:
		if i % 25 == 0:
			st.steer = Vector2.from_angle(r.randf() * TAU)
			st.run = r.randf() < 0.5
		st.step(1.0 / 30.0)
		var p := Vector2(st.me.position.x, st.me.position.z)
		if st._push(p, 0.20).distance_to(p) > 0.03:
			inside += 1
	st.steer = Vector2.ZERO
	check("he never ends up in a wall or a table", inside == 0, str(inside))
	cafe.refresh()
	# ---- E beside somebody
	var cf := Cafe.of(s)
	cf["key"] = Cafe.day_no(s)
	cf["ev"] = ""
	cafe.refresh()
	st.me.path = PackedVector2Array()
	for id in ["fish", "zhou"]:
		st.go_to(st.beside(id), {})
		_walk(st, 9.0)
		var n: Dictionary = cafe._nearest()
		check("standing beside %s, E is for him" % id, n.get("id", "") == id, str(n.get("id", "")))
		cafe.act()
		check("the card opens (%s)" % id, cafe.card != null and cafe.talk["ask"].size() >= 2)
		if id == "fish":
			var left: int = Desk.talks_left(s)
			cafe._pick(0)
			check("a word with him counts as today's talk, the phone keeps no record", Desk.talks_left(s) == left - 1 and Desk.chat(s, "fish").is_empty() and cafe.talk["lines"][0]["t"] != "")
		cafe.close_card()
	# ---- a building
	var m: int = Finance.money(s["world"])
	var cost: int = Growth.next_cost(s["world"], "lounge")
	cafe._zone("lounge")
	check("the card of a building", cafe.card != null and cafe.talk["kind"] == "zone")
	cafe._build("lounge")
	check("built: paid, and it stands there", Growth.level(s["world"], "lounge") == 1 and Finance.money(s["world"]) == m - cost and int(st.lv["lounge"]) == 1 and st.room.level["lounge"] == 1)
	# ---- the small thing of the day
	cf["ev"] = "cat_door"
	cf["who"] = "cat"
	cf["st"] = 0
	cafe.refresh()
	check("the cat sits at the door with a mark over it", st.cat != null and cafe.tags.has("cat") and cafe.tags["cat"].has_meta("bang"))
	cafe._event()
	cafe._next()
	check("two answers and 先不管", cafe.talk["ask"].size() == 3)
	m = Finance.money(s["world"])
	cafe._pick(0)
	check("answered: 3 paid, remembered", Finance.money(s["world"]) == m - 3 and int(Cafe.of(s)["st"]) == 1 and Cafe.has_flag(s, "cafe_cat_fed"))
	while cafe.card != null:
		cafe._next()
	check("and it is over for today", not cafe._is_event("cat"))
	# ---- to the desk and back
	cafe._to_desk()
	for i in 600:
		if lg.shell.device == "pc":
			break
		st.step(1.0 / 30.0)
	check("walks to his chair, sits down, the PC is on", lg.shell.device == "pc" and not cafe.on)
	lg.shell.set_device("room")
	check("下机: the camera rises from the desk", st.mode == "rise")
	_walk(st, 3.0)
	check("and he stands beside his chair", st.mode == "walk" and st.me.seat_h <= 0.0 and cafe.hud.visible)
	# ---- a new day moves people
	var before := str(cafe.scene["people"].map(func(x): return [x["id"], x.get("seat", x.get("stand", ""))]))
	Calendar.ensure(s)["plan"] = ["rest", "rest", "bond", "scout", "train"]
	cafe.refresh()
	check("another plan, other places", str(cafe.scene["people"].map(func(x): return [x["id"], x.get("seat", x.get("stand", ""))])) != before)
	_walk(st, 14.0)
	var off := []
	for x in cafe.scene["people"]:
		if x["role"] != "cat" and st.people.has(x["id"]) and not st.people[x["id"]].has_meta("home") and not st.people[x["id"]].walking():
			var q: Array = st.spot(x)
			if Vector2(st.people[x["id"]].position.x, st.people[x["id"]].position.z).distance_to(Vector2(q[0], q[1])) > 0.3:
				off.append([x["id"], x.get("seat", x.get("stand", "")), st.people[x["id"]].position, st.people[x["id"]].path.size(), st.people[x["id"]].then, st.people[x["id"]].base])
	check("they have walked there", off.is_empty(), str(off))
	lg.set_light(true)
	await _frames(3)
	check("light mode draws it again", cafe.top_l != null and cafe.zone_tags.size() == 4)
	lg.set_light(false)
	print("cafe ui: ", "all good" if bad == 0 else "%d failed" % bad)
	quit(1 if bad > 0 else 0)
