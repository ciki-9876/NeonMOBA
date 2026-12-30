extends Node3D
## 网咖里的一个人：骨骼模型、坐站走、眨眼、照到他身上的光。往哪走由 walk() 给路线，到了以后做 then。
const Rig := preload("res://toy/rig.gd")
const CastL := preload("res://toy/cast.gd")
const FOLK := {"messy": "tm_bangs", "spiky": "tm_slick", "slick": "tm_slick", "bangs": "tm_bangs", "buzz": "tm_crop", "bald": "tm_crop", "bob": "tf_bob", "long": "tf_bob", "ponytail": "tf_pony", "bun": "tf_pony"}
var id := ""
var rig := ""
var model: Node3D
var ap: AnimationPlayer
var eyes: Array = []
var bodies: Array = []
var k := 0.66                         # size of the model
var seat_h := 0.0                     # > 0: sits
var base := "cf_stand"
var path: PackedVector2Array = []
var speed := 1.7
var yaw := 0.0
var then := {}                        # what he does when he arrives
var blink := 2.0
var face := 0.0
var face_t := 0.0
var bob := 0.0
var lit := Color.WHITE
var gone := false                     # leaves the room when his way ends
var hold: Node3D
var spot: MeshInstance3D

## which model a player of the club wears: his own, or one of the club's jackets with his hair and skin
static func rig_of(pid: String, female := false) -> String:
	if Rig.has("p_" + pid):
		return "p_" + pid
	var l: Array = CastL.L.get(pid, [])
	if l.is_empty():
		return (["tf_bob", "tf_pony"] if female else ["tm_slick", "tm_bangs", "tm_crop"])[absi(hash(pid)) % (2 if female else 3)]
	return str(FOLK.get(str(l[2]), "tm_slick"))

func setup(who: String, rig_id: String, colours := []) -> void:
	id = who
	rig = rig_id
	var px := Rig.line_px                                   # a finer line than on the field: here the things around have none
	Rig.line_px = 0.6
	model = Rig.make(rig_id)
	Rig.line_px = px
	add_child(model)
	k = model.scale.x
	ap = model.get_node("ap")
	ap.add_animation_library("cafe", Rig.cafe_library())
	for m in model.find_children("*", "MeshInstance3D", true, false):
		(eyes if str(m.name).begins_with("eyes") else bodies).append(m)
		(m as MeshInstance3D).layers = 1
	if colours.is_empty() and not rig_id.begins_with("p_") and CastL.L.has(who):
		var l: Array = CastL.L[who]
		colours = [str(l[0]), str(l[1]), ""]
	if who.begins_with("guest"):                            # not all of one size
		k *= 0.93 + 0.13 * float(absi(hash(who)) % 100) / 100.0
		model.scale = Vector3.ONE * k
	if not colours.is_empty():
		Rig.recolour(model, rig_id, colours[0], colours[1], colours[2] if colours.size() > 2 else "")
	for m in bodies:
		var mat := (m as MeshInstance3D).material_override as ShaderMaterial
		mat.set_shader_parameter("shine", 0.35)                       # matt like the things around him
		if rig_id.begins_with("p_") or rig_id.begins_with("t"):          # the club's orange is the yellow of the colour scheme, as on the team page
			mat.set_shader_parameter("kit", Color("ffd23f"))
			mat.set_shader_parameter("kit_on", 1.0)
	blink = randf_range(0.6, 4.0)
	spot = MeshInstance3D.new()                                   # where he touches the floor it is darker, as under the baked furniture
	var q := QuadMesh.new()
	q.size = Vector2(0.86, 0.86)
	spot.mesh = q
	spot.rotation.x = -PI / 2.0
	spot.position.y = 0.006
	spot.material_override = _dark()
	spot.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(spot)

static var _dk: ShaderMaterial
static func _dark() -> ShaderMaterial:
	if _dk == null:
		_dk = ShaderMaterial.new()
		_dk.shader = Shader.new()
		_dk.shader.code = "shader_type spatial; render_mode unshaded, shadows_disabled, depth_draw_never; void fragment() { float r = length(UV - 0.5) * 2.0; ALBEDO = vec3(0.05, 0.03, 0.07); ALPHA = 0.46 * pow(max(0.0, 1.0 - r), 1.6); }"
	return _dk

func play(a: String, fade := 0.22) -> void:
	base = a
	var n := "cafe/" + a if ap.has_animation("cafe/" + a) else a
	if ap.current_animation != n:
		ap.play(n, fade)
		if fade > 0.0 and seat_h > 0.0:
			ap.seek(randf() * 2.0, true)

func once(a: String, mood := 4.0, sec := 1.2) -> void:
	var n := "cafe/" + a if ap.has_animation("cafe/" + a) else a
	if ap.has_animation(n):
		ap.play(n, 0.12)
		var b := "cafe/" + base if ap.has_animation("cafe/" + base) else base
		ap.queue(b)
	face = mood
	face_t = sec

func put(p: Vector2, deg: float, floor_h := 0.0, seat := 0.0) -> void:
	seat_h = seat
	path = []
	yaw = deg_to_rad(deg)
	rotation.y = yaw
	position = Vector3(p.x, floor_h + (seat - 0.44 * k if seat > 0.0 else 0.0), p.y)
	if spot != null:
		spot.visible = seat <= 0.0

func walk(way: PackedVector2Array, next := {}) -> void:
	path = way
	then = next
	seat_h = 0.0
	spot.visible = true
	if not way.is_empty():
		play("cf_walk", 0.15)
		ap.speed_scale = speed / (1.95 * k)

func walking() -> bool:
	return not path.is_empty()

## returns true in the moment he arrives
func update(d: float, ground: Callable, light: Callable) -> bool:
	var arrived := false
	if not path.is_empty():
		var here := Vector2(position.x, position.z)
		var step := speed * d
		while step > 0.0 and not path.is_empty():
			var to := path[0] - here
			var l := to.length()
			if l > 0.001:
				yaw = atan2(to.x, to.y)
			if l <= step:
				here = path[0]
				step -= l
				path.remove_at(0)
			else:
				here += to / l * step
				step = 0.0
		position = Vector3(here.x, lerpf(position.y, float(ground.call(here)), 1.0 - exp(-14.0 * d)), here.y)
		if path.is_empty():
			arrived = true
			ap.speed_scale = 1.0
			play("cf_stand", 0.2)
	rotation.y = lerp_angle(rotation.y, yaw, 1.0 - exp(-10.0 * d))
	face_t -= d
	blink -= d
	if blink < -0.12:
		blink = randf_range(1.8, 5.0)
	var c: float = face if face_t > 0.0 else 2.0 if (blink < 0.0 or base in ["cf_sleep", "cf_nap"]) else 0.0
	for e in eyes:
		(e as MeshInstance3D).set_instance_shader_parameter("cell", c)
	var now := _head_now()
	_off = now if _off == Vector3.INF or _off.distance_to(now) > 0.5 else _off.lerp(now, 1.0 - exp(-3.0 * d))
	lit = lit.lerp(light.call(Vector2(position.x, position.z)), 1.0 - exp(-6.0 * d))
	for m in bodies:
		(m as MeshInstance3D).set_instance_shader_parameter("room", lit)
	return arrived

## the middle of his head: where names and bubbles hang. It follows the pose slowly, so that they do not tremble
var _sk: Skeleton3D
var _hb := -1
var _off := Vector3.INF
func head() -> Vector3:
	return position + (_off if _off != Vector3.INF else _head_now())

func _head_now() -> Vector3:
	if _sk == null:
		_sk = model.find_children("*", "Skeleton3D", true, false)[0]
		_hb = _sk.find_bone("head")
	return _sk.global_transform * (_sk.get_bone_global_pose(_hb) * Vector3(0, 0.44, 0)) - global_position

## how big the head is, hair included
func head_r() -> float:
	return 0.52 * k

## the back is turned to the player
func away() -> bool:
	return cos(rotation.y) < -0.35

func top() -> Vector3:
	return head() + Vector3(0, 0.62, -0.79) * head_r()          # the edge of the head as the camera over the room sees it
