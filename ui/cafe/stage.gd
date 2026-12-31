extends SubViewport
## 网咖的 3D 画面：房间、人、镜头、走路和寻路。不知道存档，只认 game/league/cafe.gd 的 scene() 给的人物表；按键和界面在 ui/cafe/cafe.gd。
const C3 := preload("res://toy/cafe/cafe3.gd")
const L := preload("res://toy/cafe/layout.gd")
const Person := preload("res://toy/cafe/person.gd")
const St := preload("res://toy/stage.gd")
const K := preload("res://toy/kit.gd")
const Rig := preload("res://toy/rig.gd")
const CastL := preload("res://toy/cast.gd")
const CELL := 0.10
const R := 0.22                       # half a person's width
const FOV := 23.5
const OVER := Vector3(0, 19.8, 17.4)  # the camera over the room, from its aim
const AIM := Vector3(0, 0, -0.22)         # the street gives its place to the wall and the cards at the top
const EYE := [Vector3(-0.86, 1.42, 2.42), Vector3(-0.78, 1.10, -2.0), 50.0]      # from the player's own chair
const SCR := [Vector3(-0.86, 0.975, 0.86), Vector3(-0.858, 0.935, 0.2), 32.0]    # nose at the screen

static var SUN_N := Basis.from_euler(Vector3(deg_to_rad(-58.0), deg_to_rad(26.0), 0.0)).get_rotation_quaternion()
static var SUN_D := Basis.looking_at(Vector3(-0.59, -0.73, 0.34)).get_rotation_quaternion()     # as in tools/cafe3d/build.py: the baked sun of the day

signal came(x: Dictionary)            # the player reached what he was sent to
signal seated
signal risen

var w3: Node3D
var room: C3
var cam: Camera3D
var sun: DirectionalLight3D
var sun2: DirectionalLight3D
var env: Environment
var people := {}                      # id -> Person
var info := {}                        # id -> the entry of the scene
var me: Person
var grid := AStarGrid2D.new()
var walls := []
var seats := {}
var stands := {}                      # places of a scene of the story, besides those of the plan
var lv := {}
var day := 0.0
var day_to := 0.0
var probe := [null, null]
var tt := 0.0
var rng := RandomNumberGenerator.new()
var cat: Node3D
# camera
var mode := "seat"                    # seat (nobody looks) | rise | walk | sit
var u := 0.0                          # way of the camera flight, 0 screen .. 1 over the room
var zoom := 0.0                       # 0 whole room .. 1 close
var zoom_to := 0.0
var look := Vector2.ZERO              # what the camera follows
var focus := Vector3.ZERO              # a place shown for a moment
var focus_t := 0.0
var focus_z := 0.5                    # how close
var focus_k := 0.0
var low := 0.0                        # the card at the bottom hides this much of the picture: what matters moves up
var shake := 0.0
var steer := Vector2.ZERO             # from the keys
var run := false
var idle := 0.0
var target := {}                      # what the player walks to
var hot := ""                         # the person or thing in reach
var strolls := 6.0
var passer := 4.0

## chunks: another place than the cafe (ui/story/set3.gd); rig: what the player looks like
func _init(chunks := [], rig := "p_hero_pc") -> void:
	own_world_3d = true
	size = Vector2i(1280, 720)
	msaa_3d = Viewport.MSAA_4X
	screen_space_aa = Viewport.SCREEN_SPACE_AA_SMAA
	RenderingServer.directional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_SOFT_HIGH)      # the soft shadows of people show no grain
	mesh_lod_threshold = 0.0
	use_hdr_2d = false
	render_target_update_mode = SubViewport.UPDATE_DISABLED
	positional_shadow_atlas_size = 0
	w3 = Node3D.new()
	add_child(w3)
	var cafe: bool = chunks.is_empty()
	room = C3.new() if cafe else C3.new(chunks)
	w3.add_child(room)
	env = St.env(w3, Color("0a0914"), Color("c9c4ea"), 0.46, {"ssao": false, "glow": 0.30, "curve": 1.0, "sat": 1.06, "con": 1.05})
	env.glow_hdr_threshold = 1.0
	# two suns in one: this one lights the room and takes only the shadows of people; the other lights the people, who throw none on each other
	sun = St.sun(w3, Vector3(-58, 26, 0), Color("fff0dc"), 0.92)
	sun.directional_shadow_max_distance = 40.0
	sun.shadow_blur = 1.6
	sun.light_cull_mask = 2
	sun.shadow_caster_mask = 1
	sun2 = St.sun(w3, Vector3(-58, 26, 0), Color("fff0dc"), 0.92, false)
	sun2.light_cull_mask = 1
	var rim := St.sun(w3, Vector3(-22, 196, 0), Color("a9b6ff"), 0.16, false)
	rim.light_cull_mask = 1
	cam = St.cam(w3, SCR[0], SCR[1], SCR[2])
	lv = {"gym": 0, "lounge": 0, "data": 0, "studio": 0}
	if cafe:
		_ceiling()
		seats = L.seats(lv)
	hire_me(rig)
	for i in 2 if cafe else 0:
		var p: String = C3.DIR + "probe_%s.png" % ["n", "d"][i]
		if ResourceLoader.exists(p):
			probe[i] = (load(p) as Texture2D).get_image()
			if (probe[i] as Image).is_compressed():
				(probe[i] as Image).decompress()

func hire_me(rig := "p_hero_pc") -> void:
	me = Person.new()
	w3.add_child(me)
	me.setup("me", rig)
	people["me"] = me
	sit_down(true)

## only seen from the chair: panels that look down; from above the room is open
func _ceiling() -> void:
	var q := QuadMesh.new()
	q.size = Vector2(14, 9)
	var m := ShaderMaterial.new()
	m.shader = preload("res://toy/cafe/ceiling.gdshader")
	var mi := K.part(w3, q, m, Vector3(0, 2.70, 0), Vector3(90, 0, 0))
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

# ============================================================ who and what
func show_scene(s: Dictionary) -> void:
	var moved := false
	for z in C3.ZONES:
		if int(lv.get(z, -1)) != int(s["levels"][z]):
			moved = true
		room.set_level(z, int(s["levels"][z]))
	lv = (s["levels"] as Dictionary).duplicate()
	day_to = 1.0 if s["day"] else 0.0
	C3.on_air(s["people"].any(func(x): return str(x.get("seat", "")) == "studio"))
	if mode == "seat":
		day = day_to
	seats = L.seats(lv)
	if moved or walls.is_empty():
		_map()
	var keep := {}
	for x in s["people"]:
		keep[x["id"]] = true
		if x["role"] == "cat":
			_cat(x)
			info["cat"] = x
			continue
		_person(x)
	for id in people.keys():
		if not keep.has(id) and id != "me" and not (people[id] as Person).gone:
			_leave(id)
	if not keep.has("cat") and cat != null:
		cat.queue_free()
		cat = null
		info.erase("cat")
	if mode == "seat":
		sit_down(true)

func _rig_for(x: Dictionary) -> Array:
	var id: String = str(x["id"])
	match str(x["role"]):
		"mate": return [Person.rig_of(id, bool(x.get("female", false))), []]
		"zhou": return ["p_zhou", []]
		"coach":
			if Rig.has("p_" + id):
				return ["p_" + id, []]
			var l: Array = CastL.L.get(id, CastL.L["lin"])
			return ["p_qin" if bool(x.get("female", false)) else "p_coach", [str(l[0]), str(l[1]), str(l[4])]]
	if x.has("rig"):
		return [str(x["rig"]), x.get("col", [])]
	return ["p_" + id if Rig.has("p_" + id) else "f_hood", []]

func _person(x: Dictionary) -> void:
	var id: String = str(x["id"])
	var old: Dictionary = info.get(id, {})
	info[id] = x
	var p: Person = people.get(id)
	var fresh := p == null
	if fresh:
		p = Person.new()
		w3.add_child(p)
		var r := _rig_for(x)
		p.setup(id, r[0], r[1])
		people[id] = p
	elif p.gone:
		p.gone = false
	if fresh and mode != "walk":
		_settle(p, x)
	elif fresh:                                               # comes in from the street while we look
		p.put(Vector2(rng.randf_range(-0.5, 0.5), 6.0), 180.0, -0.05)
		_send(p, x)
	elif old.get("seat", "") != x.get("seat", "") or old.get("stand", "") != x.get("stand", ""):
		if mode == "walk":
			_send(p, x)
		else:
			_settle(p, x)
	elif not p.walking():
		if p.base != str(x["anim"]):
			p.play(str(x["anim"]))
	_prop(p, str(x["anim"]))

func spot(x: Dictionary) -> Array:            # [x, z, turn, seat height, out x, out z]
	if x.has("seat") and seats.has(x["seat"]):
		return seats[x["seat"]]
	var s: Array = stands.get(str(x.get("stand", "hall")), L.STANDS.get(str(x.get("stand", "hall")), L.STANDS["hall"]))
	return [s[0], s[1], s[2], 0.0, s[0], s[1]]

func _settle(p: Person, x: Dictionary) -> void:
	var s := spot(x)
	var at := Vector2(s[0], s[1])
	p.put(at, s[2], ground(at), float(s[3]))
	p.lit = light(at)
	p.play(str(x["anim"]), 0.0)
	p.ap.seek(rng.randf() * 2.0, true)
	p.ap.speed_scale = 1.0

func _send(p: Person, x: Dictionary) -> void:
	var s := spot(x)
	if p.seat_h > 0.0:                                       # gets up first
		var o := _out_of(p)
		p.put(o, rad_to_deg(p.yaw), ground(o))
	var way := route(Vector2(p.position.x, p.position.z), Vector2(s[4], s[5]))
	p.speed = 1.75
	_prop(p, "")
	p.walk(way, {"settle": true})
	if way.is_empty():
		_settle(p, x)

func _out_of(p: Person) -> Vector2:
	var at := Vector2(p.position.x, p.position.z)
	for k in seats:
		if Vector2(seats[k][0], seats[k][1]).distance_to(at) < 0.25:
			return Vector2(seats[k][4], seats[k][5])
	return at

func _leave(id: String) -> void:
	var p: Person = people[id]
	info.erase(id)
	if mode != "walk":
		p.queue_free()
		people.erase(id)
		return
	if p.seat_h > 0.0:
		var o := _out_of(p)
		p.put(o, rad_to_deg(p.yaw), ground(o))
	p.gone = true
	_prop(p, "")
	p.walk(route(Vector2(p.position.x, p.position.z), Vector2(rng.randf_range(-0.6, 0.6), 6.05)))

const CAT_AT := {"cat_door": [Vector3(0.62, -0.05, 4.95), 200.0], "cat_bar": [Vector3(5.62, 0.675, -2.12), 20.0], "cat_sofa": [Vector3(5.36, 0.34, 0.42), 0.0], "cat_mat": [Vector3(0.70, 0.02, 3.72), 30.0]}
func _cat(x: Dictionary) -> void:
	var at: String = str(x["stand"])
	if at == "cat_sofa":                                     # not where somebody sits
		for q in info.values():
			if q.get("seat", "") == "sofa1":
				at = "cat_mat"
	x["at"] = at
	var kind: String = "cat_sit" if str(x["anim"]) == "sit" else "cat_nap"
	if cat == null or str(cat.get_meta("kind")) != kind:
		if cat != null:
			cat.queue_free()
		cat = (load("res://art/hero3d/%s.glb" % kind) as PackedScene).instantiate()
		cat.set_meta("kind", kind)
		for mi in cat.find_children("*", "MeshInstance3D", true, false):
			(mi as MeshInstance3D).material_override = Rig.thing(kind)
			(mi as MeshInstance3D).layers = 1
		w3.add_child(cat)
	cat.position = CAT_AT[at][0]
	cat.rotation.y = deg_to_rad(CAT_AT[at][1])
	var c := light(Vector2(cat.position.x, cat.position.z))
	for mi in cat.find_children("*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).set_instance_shader_parameter("room", c)

## what he holds: a phone, a cup, a cloth
func _prop(p: Person, anim: String) -> void:
	var want: String = {"cf_phone": "phone", "cf_sphone": "phone", "cf_steps": "phone", "cf_film": "phone", "cf_seatfilm": "phone", "cf_mic": "mic", "cf_give1": "cup", "band": "band", "cf_drink": "cup", "cf_eat": "noodles", "cf_wipe": "cloth"}.get(anim, "")
	if p.hold != null:
		if str(p.hold.get_meta("kind")) == want:
			return
		p.hold.queue_free()
		p.hold = null
	if want == "":
		return
	var sk: Skeleton3D = p.model.find_children("*", "Skeleton3D", true, false)[0]
	var at := BoneAttachment3D.new()
	sk.add_child(at)
	at.bone_name = "handslot.l" if want == "noodles" else "handslot.r"
	var n := K.pivot(at)
	var dark := K.mat(Color("23223a"), {"rim": 0.3, "line": 0.6})
	match want:
		"phone":
			K.part(n, K.rbox(Vector3(0.115, 0.215, 0.022), 0.02), dark, Vector3(0, 0.06, 0.02), Vector3(-20, 0, 0))
			K.part(n, K.rbox(Vector3(0.098, 0.190, 0.004), 0.002, 1), K.glow(Color("9fd8ff"), 1.3), Vector3(0, 0.064, 0.006), Vector3(-20, 0, 0))
		"cup":
			K.part(n, K.lathe([Vector2(0, 0.16), Vector2(0.060, 0.16), Vector2(0.044, 0.0), Vector2(0, 0)], 14), K.mat(Color("f4ecd8"), {"line": 0.6}), Vector3(0, -0.04, 0))
			K.part(n, K.lathe([Vector2(0.058, 0.12), Vector2(0.050, 0.05)], 14), K.mat(Color("2f9c98"), {"line": 0.0}), Vector3(0, -0.04, 0))
		"noodles":
			K.part(n, K.lathe([Vector2(0, 0.15), Vector2(0.098, 0.15), Vector2(0.066, 0.0), Vector2(0, 0)], 16), K.mat(Color("d8362c"), {"line": 0.6}), Vector3(0, -0.02, 0))
			K.part(n, K.lathe([Vector2(0, 0.152), Vector2(0.088, 0.152)], 16), K.mat(Color("f0c060"), {"line": 0.0}), Vector3(0, -0.018, 0))
		"band":
			K.part(n, K.lathe([Vector2(0.046, 0.0), Vector2(0.058, 0.0), Vector2(0.058, 0.07), Vector2(0.046, 0.07)], 16), K.mat(Color("d8402c"), {"line": 0.6}), Vector3(0, 0.02, 0.02), Vector3(0, 0, 80))
		"mic":
			K.part(n, K.lathe([Vector2(0, 0.24), Vector2(0.036, 0.22), Vector2(0.040, 0.18), Vector2(0.020, 0.14), Vector2(0.016, -0.04), Vector2(0, -0.05)], 12), dark, Vector3(0, 0, 0))
		"cloth":
			K.part(n, K.rbox(Vector3(0.24, 0.03, 0.17), 0.014), K.mat(Color("e8e2d0"), {"line": 0.6}), Vector3(0, 0.0, 0.02))
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).layers = 1
		(mi as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	at.set_meta("kind", want)
	p.hold = at

# ============================================================ the floor
func _map() -> void:
	walls = L.solids(lv)
	grid.region = Rect2i(-70, -45, 141, 109)
	grid.cell_size = Vector2(CELL, CELL)
	grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	grid.update()
	var r := R * 0.92
	for x in range(grid.region.position.x, grid.region.end.x):           # outside the room and the pavement
		for y in range(grid.region.position.y, grid.region.end.y):
			var p := Vector2(x, y) * CELL
			if _inside(p, r).distance_to(p) > 0.004:
				grid.set_point_solid(Vector2i(x, y))
	for w in walls:                                                       # what stands in it, only the cells near it
		var a := Vector2(w[0], w[1]) - Vector2.ONE * (r + (float(w[2]) if w.size() == 3 else 0.0))
		var b := (Vector2(w[0], w[1]) if w.size() == 3 else Vector2(w[2], w[3])) + Vector2.ONE * (r + (float(w[2]) if w.size() == 3 else 0.0))
		for x in range(int(floor(a.x / CELL)), int(ceil(b.x / CELL)) + 1):
			for y in range(int(floor(a.y / CELL)), int(ceil(b.y / CELL)) + 1):
				if grid.region.has_point(Vector2i(x, y)):
					var p := Vector2(x, y) * CELL
					var c := Vector2(w[0], w[1]) if w.size() == 3 else Vector2(clampf(p.x, w[0], w[2]), clampf(p.y, w[1], w[3]))
					if p.distance_to(c) < r + (float(w[2]) if w.size() == 3 else 0.0) - 0.004:
						grid.set_point_solid(Vector2i(x, y))

func _inside(p: Vector2, r: float) -> Vector2:
	var inner := L.INNER.grow(-r)
	if p.y < 4.5 and not (absf(p.x) < 1.0 and p.y > 4.15):
		return p.clamp(inner.position, inner.end)
	return Vector2(clampf(p.x, -6.2, 6.2) if p.y > 4.95 else clampf(p.x, -1.0, 1.0), minf(p.y, 6.28))

func open_at(p: Vector2, r: float) -> bool:
	return _push(p, r).distance_to(p) < 0.004

## keeps a circle out of walls and furniture
func _push(p: Vector2, r: float) -> Vector2:
	for _i in 3:
		for w in walls:
			var c: Vector2
			var rr := r
			if w.size() == 3:
				c = Vector2(w[0], w[1])
				rr += float(w[2])
			else:
				c = Vector2(clampf(p.x, w[0], w[2]), clampf(p.y, w[1], w[3]))
			var d := p - c
			var l := d.length()
			if l < rr:
				if l > 0.0001:
					p = c + d / l * rr
				elif w.size() == 4:                              # right inside a box: out on the nearest side
					var o := [p.x - w[0], w[2] - p.x, p.y - w[1], w[3] - p.y]
					var k: int = o.find(o.min())
					p += [Vector2(-o[0] - rr, 0), Vector2(o[1] + rr, 0), Vector2(0, -o[2] - rr), Vector2(0, o[3] + rr)][k]
				else:
					p.y += rr
		p = _inside(p, r)
	return p

func _cell(p: Vector2) -> Vector2i:
	var c := Vector2i((p / CELL).round()).clamp(grid.region.position, grid.region.end - Vector2i.ONE)
	if not grid.is_point_solid(c):
		return c
	for r in range(1, 13):
		var best := c
		var bd := 1e9
		for x in range(-r, r + 1):
			for y in range(-r, r + 1):
				var q := c + Vector2i(x, y)
				if grid.region.has_point(q) and not grid.is_point_solid(q) and (Vector2(q) * CELL).distance_to(p) < bd:
					bd = (Vector2(q) * CELL).distance_to(p)
					best = q
		if bd < 1e9:
			return best
	return c

func route(a: Vector2, b: Vector2) -> PackedVector2Array:
	var pts := grid.get_point_path(_cell(a), _cell(b))
	if pts.is_empty():
		return pts
	var out := PackedVector2Array([a])                       # pull the string: straight where nothing is in between
	var i := 0
	while i < pts.size() - 1:
		var j := pts.size() - 1
		while j > i + 1 and not _clear(out[out.size() - 1], pts[j]):
			j -= 1
		out.append(pts[j])
		i = j
	out.remove_at(0)
	if open_at(b, R * 0.9) and not out.is_empty():
		out[out.size() - 1] = b
	return out

func _clear(a: Vector2, b: Vector2) -> bool:
	var n := int(a.distance_to(b) / 0.10) + 1
	for i in range(1, n + 1):
		if grid.is_point_solid(Vector2i((a.lerp(b, float(i) / n) / CELL).round())):
			return false
	return true

func ground(p: Vector2) -> float:
	return L.ground(lv, p)

## the light that falls on somebody here, from the baked plane at breast height
func light(p: Vector2) -> Color:
	if probe[0] == null:
		return Color.WHITE
	var q := Vector2((p.x + 8.0) / 16.0, (p.y + 5.0) / 12.0)
	var get := func(im: Image) -> Vector3:
		var s := Vector2(q.x * im.get_width(), q.y * im.get_height()) - Vector2(0.5, 0.5)
		var i := Vector2i(s.floor())
		var f := s - Vector2(i)
		var at := func(x: int, y: int) -> Vector3:
			var c := im.get_pixel(clampi(x, 0, im.get_width() - 1), clampi(y, 0, im.get_height() - 1))
			return Vector3(c.r * c.r, c.g * c.g, c.b * c.b) * 4.0
		return (at.call(i.x, i.y) as Vector3).lerp(at.call(i.x + 1, i.y), f.x).lerp((at.call(i.x, i.y + 1) as Vector3).lerp(at.call(i.x + 1, i.y + 1), f.x), f.y)
	var c: Vector3 = get.call(probe[0])
	if day > 0.001 and probe[1] != null:
		c = c.lerp(get.call(probe[1]) * 0.62, day)
	c = c * 1.9
	var m := (c.x + c.y + c.z) / 3.0                          # people stay readable: neither black nor burnt out
	var to := clampf(0.44 + 0.46 * m, 0.52, 0.98)
	c = c.lerp(Vector3(m, m, m), 0.58) * (to / maxf(m, 0.001))
	return Color(c.x, c.y, c.z, 1.0)

# ============================================================ the player
func sit_down(now := false) -> void:
	var s: Array = seats.get("me", L.SEATS["me"])
	me.put(Vector2(s[0], s[1]), s[2], ground(Vector2(s[0], s[1])), s[3])
	me.play("cf_type", 0.0 if now else 0.2)
	me.lit = light(Vector2(s[0], s[1]))
	steer = Vector2.ZERO
	target = {}

func stand_up() -> void:
	if me.seat_h > 0.0:
		var s: Array = L.SEATS["me"]
		for k in seats:
			if Vector2(seats[k][0], seats[k][1]).distance_to(Vector2(me.position.x, me.position.z)) < 0.2:
				s = seats[k]
		var at := Vector2(s[4], s[5])
		me.put(at, 34.0 if s[4] > s[0] else -34.0, ground(at))
		me.play("cf_stand", 0.15)
		look = at

func go_to(p: Vector2, x := {}) -> void:
	if mode != "walk":
		return
	stand_up()
	target = x
	me.speed = 2.9
	me.walk(route(Vector2(me.position.x, me.position.z), p))
	if me.path.is_empty():
		_reached()

func _reached() -> void:
	var x := target
	target = {}
	if not x.is_empty():
		came.emit(x)

## where one stands to talk to somebody
func beside(id: String) -> Vector2:
	var p: Person = people[id]
	var at := Vector2(p.position.x, p.position.z)
	if id == "zhou":
		return Vector2(clampf(at.x, 3.9, 6.6), -1.36)
	var x: Dictionary = info.get(id, {})
	if x.has("seat"):
		var s := spot(x)
		return Vector2(s[4], s[5])
	var best := at
	var bd := 1e9
	for i in 12:
		var q := at + Vector2.from_angle(TAU * i / 12.0) * 0.78
		var d := q.distance_to(Vector2(me.position.x, me.position.z)) + (0.0 if open_at(q, R) else 50.0)
		if d < bd:
			bd = d
			best = q
	return best

func show_place(p: Vector3, near: float, hidden: float, sec := 3600.0) -> void:
	focus = p
	focus_z = near
	low = hidden
	focus_t = sec

func face_me(id: String) -> void:
	var p: Person = people.get(id)
	if p == null:
		return
	var d := Vector2(p.position.x - me.position.x, p.position.z - me.position.z)
	if d.length() > 0.05:
		me.yaw = atan2(d.x, d.y)
		if p.seat_h <= 0.0 and id != "zhou":
			p.yaw = atan2(-d.x, -d.y)

## a talk: the player steps to a place where both can be seen, side by side and half turned to us
var chat := ""
var chat_at := Vector2.INF
func meet(id: String) -> void:
	var p: Person = people.get(id)
	if p == null or me == null:
		return
	chat = id
	chat_at = Vector2.INF
	me.path = []
	target = {}
	if p.seat_h > 0.0 or id == "zhou" or p.walking():
		return
	var here := Vector2(me.position.x, me.position.z)
	var bd := 9.0
	for s in [-1.0, 1.0]:
		for dz in [0.0, 0.18, -0.18]:
			var q := Vector2(p.position.x + s * 0.88, p.position.z + dz)
			var c := q.distance_to(here) + absf(dz)
			if open_at(q, R) and c < bd and absf(ground(q) - ground(here)) < 0.05:
				bd = c
				chat_at = q

func _chat(d: float) -> void:
	if chat == "" or not people.has(chat):
		return
	var p: Person = people[chat]
	var here := Vector2(me.position.x, me.position.z)
	if chat_at != Vector2.INF and here.distance_to(chat_at) > 0.02:
		here = here.move_toward(chat_at, 2.4 * d)
		me.position = Vector3(here.x, ground(here), here.y)
	var to := Vector2(p.position.x, p.position.z) - here
	if to.length() > 0.05:
		me.yaw = _to_us(atan2(to.x, to.y))
		if p.seat_h <= 0.0 and chat != "zhou" and not p.walking():
			p.yaw = _to_us(atan2(-to.x, -to.y))

func _to_us(y: float) -> float:                               # turned to the other one, but never the back to the player
	return signf(y) * minf(absf(y) * 0.66, 1.75)

func back_to_work(id: String) -> void:
	chat = ""
	var p: Person = people.get(id)
	if p != null and info.has(id) and not p.walking():
		p.play(str(info[id]["anim"]))
		p.yaw = deg_to_rad(float(spot(info[id])[2]))

# ============================================================ the camera
func leave_chair(now := false) -> void:
	mode = "walk" if now else "rise"
	u = 1.0 if now else 0.0
	zoom = 0.0
	zoom_to = 0.0
	look = Vector2(-1.5, 1.9) * 0.0
	if now:
		stand_up()
		_aim(0.0)

func take_chair() -> void:
	mode = "sit"
	u = 1.0
	target = {}

func at_desk() -> void:                  # the PC is on: nobody sees the room
	mode = "seat"
	u = 0.0
	if me != null:
		sit_down(true)

func _over() -> Array:
	var z := zoom * zoom * (3.0 - 2.0 * zoom)
	var a := AIM + Vector3(clampf(look.x, -5.5, 5.5), 0, clampf(look.y, -3.4, 4.6)) * lerpf(0.055, 1.0, z) * Vector3(1, 1, 0.9)
	if z > 0.0:
		a.z = lerpf(a.z, clampf(look.y, -2.6, 3.7) - 0.75, z)
	var far := lerpf(1.0, 0.47, z)
	if focus_k > 0.001:
		var fk := focus_k * focus_k * (3.0 - 2.0 * focus_k)
		var ff := lerpf(1.0, 0.47, focus_z)
		var to := focus + Vector3(0, 0, low * 13.6 * ff * 0.5)
		if low > 0.0:                                        # two people talking: the room around them, not the dark street behind the wall
			var wide := maxf(0.0, 7.9 - 9.25 * ff) + 0.95
			to.x = clampf(to.x, -wide, wide)
		a = a.lerp(to, fk)
		far = lerpf(far, ff, fk)
	else:                                                    # near the outer walls the picture stays inside the house
		var side := maxf(0.0, 7.9 - 9.25 * far)
		a.x = clampf(a.x, -side, side)
	return [a + OVER * far, a, FOV]

func _aim(_d: float) -> void:
	var o := _over()
	var p: Vector3 = o[0]
	var t: Vector3 = o[1]
	var f: float = o[2]
	if u < 1.0:
		var a := smoothstep(0.0, 0.34, u)                     # from the screen back to the chair ...
		var b := smoothstep(0.24, 1.0, u)                     # ... and up, in one curve
		p = (SCR[0] as Vector3).lerp(EYE[0], a)
		t = (SCR[1] as Vector3).lerp(EYE[1], a)
		f = lerpf(SCR[2], EYE[2], a)
		var mid := Vector3(-0.7, 6.2, 9.8)
		p = p.lerp(mid, b).lerp(mid.lerp(o[0], b), b)
		t = t.lerp(o[1], smoothstep(0.0, 0.82, b))
		f = lerpf(f, FOV, smoothstep(0.15, 1.0, b))
	var j := Vector3(sin(tt * 71.0), cos(tt * 83.0), 0) * 0.05 * shake * shake
	cam.fov = f
	cam.look_at_from_position(p + j, t + j, Vector3.UP)
	me.visible = u > 0.40

func screen_at(p: Vector3) -> Vector2:                      # 0..1 of the picture
	return cam.unproject_position(p) / Vector2(size)

func floor_at(uv: Vector2) -> Vector2:
	var s := uv * Vector2(size)
	var o := cam.project_ray_origin(s)
	var d := cam.project_ray_normal(s)
	var q := o - d * (o.y / d.y)
	return Vector2(q.x, q.z)

# ============================================================ time
func step(d: float) -> void:
	tt += d
	d = minf(d, 0.05)
	day = move_toward(day, day_to, d * 0.7)
	C3.day(day)
	env.background_color = Color("0a0914").lerp(Color("5b6480"), day)
	sun.basis = Basis(SUN_N.slerp(SUN_D, day))
	sun.light_energy = lerpf(0.92, 1.12, day)
	sun.light_color = Color("ffe9cf").lerp(Color("fff6ea"), day)
	sun2.basis = sun.basis
	sun2.light_energy = sun.light_energy
	sun2.light_color = sun.light_color
	env.ambient_light_energy = lerpf(0.46, 0.62, day)
	shake = maxf(0.0, shake - d * 2.4)
	match mode:
		"rise":
			u = minf(1.0, u + d / 2.3)
			if u >= 1.0:
				mode = "walk"
				stand_up()
				risen.emit()
		"sit":
			u = maxf(0.0, u - d / 1.7)
			if u <= 0.0:
				mode = "seat"
				seated.emit()
	_player(d)
	_chat(d)
	for id in people.keys():
		var p: Person = people[id]
		if p.update(d, ground, light):
			if p == me:
				_reached()
			elif p.gone:
				p.queue_free()
				people.erase(id)
			elif info.has(id) and p.then.has("settle"):
				p.then = {}
				_settle(p, info[id])
				p.play(str(info[id]["anim"]), 0.25)
				_prop(p, str(info[id]["anim"]))
	if cat != null:
		cat.scale = Vector3.ONE * 0.46 * Vector3(1, 1.0 + 0.018 * sin(tt * 1.7), 1)
	_life(d)
	zoom = lerpf(zoom, zoom_to, 1.0 - exp(-7.0 * d))
	focus_t -= d
	focus_k = move_toward(focus_k, 1.0 if focus_t > 0.0 else 0.0, d * 2.4)
	look = look.lerp(Vector2(me.position.x, me.position.z), 1.0 - exp(-4.5 * d))
	_aim(d)

func _player(d: float) -> void:
	if mode != "walk":
		return
	if steer.length() > 0.1:
		if me.seat_h > 0.0:
			stand_up()
		target = {}
		me.path = []
		var v := (4.3 if run else 2.75) * steer.limit_length(1.0)
		var at := Vector2(me.position.x, me.position.z)
		var to := _push(at + v * d, R)
		for id in people:                                       # people are soft: one slides along them
			var p: Person = people[id]
			if p != me and p.visible and p.seat_h <= 0.0:
				var q := to - Vector2(p.position.x, p.position.z)
				if q.length() < 0.42 and q.length() > 0.001:
					to = _push(to + q / q.length() * (0.42 - q.length()), R)
		me.yaw = lerp_angle(me.yaw, atan2(steer.x, steer.y), 1.0 - exp(-14.0 * d))
		me.position = Vector3(to.x, lerpf(me.position.y, ground(to), 1.0 - exp(-14.0 * d)), to.y)
		me.play("run" if run else "cf_walk", 0.14)
		me.ap.speed_scale = maxf(0.35, at.distance_to(to) / maxf(d, 0.001) / 2.75) * 1.42 if not run else 1.0
		idle = 0.0
	elif not me.walking() and me.seat_h <= 0.0:
		if me.base in ["cf_walk", "run"]:
			me.ap.speed_scale = 1.0
			me.play("cf_stand", 0.18)
		idle += d
		if idle > 0.9 and focus_t <= 0.0 and me.base == "cf_stand":        # left alone he turns half to us
			var y := wrapf(me.yaw, -PI, PI)
			me.yaw = lerp_angle(me.yaw, clampf(y, -0.62, 0.62), 1.0 - exp(-3.0 * d))

## somebody fetches a drink now and then; people pass by outside
func _life(d: float) -> void:
	if mode != "walk":
		return
	strolls -= d
	if strolls <= 0.0:
		strolls = rng.randf_range(9.0, 18.0)
		var can := people.keys().filter(func(id): return id != "me" and info.has(id) and info[id]["role"] in ["mate", "guest"] and not (people[id] as Person).walking() and id != hot and not str(info[id]["anim"]) in ["cf_sleep", "cf_nap", "cf_stream", "cf_board"])
		if not can.is_empty():
			var id: String = can[rng.randi() % can.size()]
			var p: Person = people[id]
			var to: String = ["fridge", "wash", "sweep", "hall3"][rng.randi() % 4]
			if p.seat_h > 0.0 and rng.randf() < 0.45:
				p.once("cf_stretch1", 4.0, 2.0)
			elif not info.values().any(func(x): return x.get("stand", "") == to):
				if p.seat_h > 0.0:
					var o := _out_of(p)
					p.put(o, rad_to_deg(p.yaw), ground(o))
				_prop(p, "")
				var s: Array = L.STANDS[to]
				p.speed = 1.6
				p.walk(route(Vector2(p.position.x, p.position.z), Vector2(s[0], s[1])))
				p.set_meta("home", tt + rng.randf_range(5.0, 9.0))
	for id in people.keys():
		var p: Person = people[id]
		if p.has_meta("home") and not p.walking():
			if tt > float(p.get_meta("home")) + 3.0:
				p.remove_meta("home")
				if info.has(id):
					_send(p, info[id])
			elif p.base == "cf_stand":
				p.play("cf_phone")
				_prop(p, "cf_phone")
	passer -= d
	if passer <= 0.0:
		passer = rng.randf_range(10.0, 22.0)
		var id := "passer"
		if not people.has(id):
			var DB = load("res://game/league/cafe_db.gd")
			var g: Array = DB.GUESTS[rng.randi() % DB.GUESTS.size()]
			var p := Person.new()
			w3.add_child(p)
			p.setup(id, g[0], [g[1], g[2], g[3]])
			people[id] = p
			var s: float = -1.0 if rng.randf() < 0.5 else 1.0
			p.put(Vector2(-10.5 * s, 6.15), 90.0 * s, -0.05)
			p.gone = true
			p.speed = 1.5
			p.walk(PackedVector2Array([Vector2(10.5 * s, 6.15)]))

# ============================================================ building
var dust: GPUParticles3D
func built(z: String, to: int) -> void:
	lv[z] = to
	room.set_level(z, to)
	seats = L.seats(lv)
	_map()
	var c: Array = {"gym": [0.0, -0.2, 5.0, 4.0], "lounge": [5.35, 2.0, 3.2, 4.6], "data": [-5.4, 2.1, 3.0, 4.4], "studio": [-5.4, -2.9, 3.0, 3.0]}[z]
	show_place(Vector3(c[0], 0, c[1]), 0.45, 0.0, 2.2)
	shake = 1.0
	room.pop(z)
	if dust == null:
		dust = GPUParticles3D.new()
		dust.amount = 90
		dust.lifetime = 1.3
		dust.one_shot = true
		dust.explosiveness = 0.92
		var pm := ParticleProcessMaterial.new()
		pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
		pm.direction = Vector3(0, 1, 0)
		pm.spread = 70.0
		pm.initial_velocity_min = 0.6
		pm.initial_velocity_max = 2.0
		pm.gravity = Vector3(0, -0.5, 0)
		pm.damping_min = 1.2
		pm.damping_max = 2.4
		pm.scale_min = 0.5
		pm.scale_max = 1.5
		var cv := Curve.new()
		cv.add_point(Vector2(0, 0.35))
		cv.add_point(Vector2(0.25, 1.0))
		cv.add_point(Vector2(1, 0.0))
		var ct := CurveTexture.new()
		ct.curve = cv
		pm.scale_curve = ct
		dust.process_material = pm
		var s := K.ell(Vector3(0.15, 0.13, 0.15), 10, 7)
		dust.draw_pass_1 = s
		dust.material_override = K.mat(Color("f2e4c4"), {"line": 0.0, "rim": 0.2})
		dust.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		w3.add_child(dust)
	(dust.process_material as ParticleProcessMaterial).emission_box_extents = Vector3(c[2] * 0.5, 0.15, c[3] * 0.5)
	dust.position = Vector3(c[0], 0.2, c[1])
	dust.restart()
	for id in people:
		if id != "me" and info.has(id) and info[id]["role"] in ["mate", "coach"]:
			var p: Person = people[id]
			if not p.walking():
				p.once("cf_yes1" if p.seat_h > 0.0 else "cf_cheer1", 4.0, 1.4)
