extends SubViewport
## The 3D stage behind the pages of the new look: a wall of light, a polished floor, figures with their own animations and a
## camera that glides. ui/fine/team.gd and ui/fine/result.gd put people on it. Draws only while its picture is on the screen.
const St := preload("res://toy/stage.gd")
const K := preload("res://toy/kit.gd")
const Rig := preload("res://toy/rig.gd")
const Hs := preload("res://toy/heroes.gd")

class Fig extends RefCounted:
	var id := ""
	var n: Node3D
	var ap: AnimationPlayer
	var eyes: Array = []
	var body: Array = []
	var idle := ""
	var at := Vector3.ZERO           # where he wants to stand
	var yaw := 0.0
	var dim := 0.0
	var dim_to := 0.0
	var blink := 2.0
	var face := 0.0
	var face_t := 0.0
	var tall := 1.7
	func say(a: String, mood := 4.0, sec := 1.0) -> void:
		if ap != null and ap.has_animation(a):
			ap.play(a, 0.12)
			ap.queue(idle)
			face = mood
			face_t = sec

var w3: Node3D
var cam: Camera3D
var env: Environment
var wall_m: ShaderMaterial
var floor_m: ShaderMaterial
var figs: Array = []
var tt := 0.0
var cam_p := Vector3(0, 1.6, 9.0)
var cam_t := Vector3(0, 0.9, 0)
var p0 := Vector3.ZERO
var t0 := Vector3.ZERO
var speed := 3.6
var spot_to := Vector2.ZERO
var rng := RandomNumberGenerator.new()
var key: DirectionalLight3D
var rim: DirectionalLight3D

func _init() -> void:
	own_world_3d = true
	size = Vector2i(1280, 720)
	msaa_3d = Viewport.MSAA_4X
	use_hdr_2d = false
	render_target_update_mode = SubViewport.UPDATE_DISABLED
	w3 = Node3D.new()
	add_child(w3)
	env = St.env(w3, Color("130f30"), Color("bdb6f4"), 0.46, {"ssao": false, "glow": 0.45, "curve": 1.0, "sat": 1.10, "con": 1.06})
	key = St.sun(w3, Vector3(-36, 28, 0), Color("fff0da"), 1.25)
	key.directional_shadow_max_distance = 24.0
	rim = St.sun(w3, Vector3(-18, 168, 0), Color("ff9a5a"), 0.75, false)
	St.sun(w3, Vector3(-10, -120, 0), Color("7f8cff"), 0.35, false)
	var wall := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(26, 13)
	wall.mesh = q
	wall.position = Vector3(0, 3.6, -5.2)
	wall_m = ShaderMaterial.new()
	wall_m.shader = preload("res://ui/fine/backdrop.gdshader")
	wall_m.set_shader_parameter("sign_tex", load("res://art/ui/fine_flame.png"))
	wall_m.set_shader_parameter("rays", load("res://art/ui/fine_rays.png"))
	wall.material_override = wall_m
	w3.add_child(wall)
	var fl := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(40, 20)
	fl.mesh = pm
	fl.position.z = 4.8
	floor_m = ShaderMaterial.new()
	floor_m.shader = preload("res://ui/fine/ground.gdshader")
	fl.material_override = floor_m
	w3.add_child(fl)
	cam = St.cam(w3, cam_p, cam_t, 26.0)
	p0 = cam_p
	t0 = cam_t

func tint(hot: Color, mid: Color, deep: Color) -> void:
	for m in [wall_m, floor_m]:
		m.set_shader_parameter("hot", hot)
	wall_m.set_shader_parameter("mid", mid)
	wall_m.set_shader_parameter("deep", deep)
	floor_m.set_shader_parameter("deep", deep.lightened(0.03))
	rim.light_color = hot.lerp(Color.WHITE, 0.25)

## a figure: a rigged one when it exists, the old toy otherwise
func figure(id: String, at: Vector3, yaw := 0.0, idle := "", role := "carry", col := Color.WHITE) -> Fig:
	var f := Fig.new()
	f.id = id
	if Rig.has(id):
		f.n = Rig.make(id)
		f.ap = f.n.get_node("ap")
		f.idle = idle if idle != "" else id + "_pose"
		for m in f.n.find_children("*", "MeshInstance3D", true, false):
			(f.eyes if str(m.name).begins_with("eyes") else f.body).append(m)
		f.ap.play(f.idle)
		f.ap.seek(rng.randf() * 1.5, true)
		f.blink = rng.randf_range(1.0, 4.0)
	else:
		f.n = Hs.make(id, role, col)
		f.n.scale *= 1.05
	f.at = at
	f.yaw = yaw
	f.n.position = at
	f.n.rotation.y = yaw
	w3.add_child(f.n)
	figs.append(f)
	return f

func podium(at: Vector3, r := 0.62, h := 0.16, col := Color("ff8a3c")) -> Node3D:
	var n := K.pivot(w3, at)
	K.part(n, K.lathe([Vector2(r * 0.96, h), Vector2(r, h - 0.02), Vector2(r, 0.05), Vector2(r * 1.05, 0.0)], 56), K.mat(Color("3a3178"), {"line": 0.0, "rim": 0.3}))
	K.part(n, K.torus(r * 0.985, 0.016, 64, 8), K.glow(col, 1.7), Vector3(0, h - 0.012, 0)).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return n

func go(p: Vector3, t: Vector3, now := false) -> void:
	cam_p = p
	cam_t = t
	if now:
		p0 = p
		t0 = t

## where a point of the stage is on a control that shows the whole picture
func at_screen(p: Vector3, on: Vector2) -> Vector2:
	return cam.unproject_position(p) / Vector2(size) * on

func step(d: float) -> void:
	tt += d
	var k := 1.0 - exp(-speed * d)
	p0 = p0.lerp(cam_p, k)
	t0 = t0.lerp(cam_t, k)
	var sway := Vector3(sin(tt * 0.35) * 0.06, sin(tt * 0.27) * 0.03, 0)
	cam.look_at_from_position(p0 + sway, t0, Vector3.UP)
	wall_m.set_shader_parameter("t", tt)
	floor_m.set_shader_parameter("t", tt)
	var sp: Vector2 = floor_m.get_shader_parameter("spot") if floor_m.get_shader_parameter("spot") != null else Vector2.ZERO
	floor_m.set_shader_parameter("spot", sp.lerp(spot_to, k))
	for f: Fig in figs:
		f.n.position = f.n.position.lerp(f.at, 1.0 - exp(-7.0 * d))
		f.n.rotation.y = lerp_angle(f.n.rotation.y, f.yaw, 1.0 - exp(-6.0 * d))
		if absf(f.dim - f.dim_to) > 0.005:
			f.dim = lerpf(f.dim, f.dim_to, 1.0 - exp(-8.0 * d))
			for m in f.body + f.eyes:
				(m as MeshInstance3D).set_instance_shader_parameter("dim", f.dim)
		if f.ap == null:
			f.n.scale.y = f.n.scale.x * (1.0 + 0.012 * sin(tt * 2.2 + f.at.x))
			continue
		f.face_t -= d
		f.blink -= d
		if f.blink < -0.11:
			f.blink = rng.randf_range(1.8, 4.8)
		var c: float = f.face if f.face_t > 0.0 else 2.0 if f.blink < 0.0 else 0.0
		for e in f.eyes:
			(e as MeshInstance3D).set_instance_shader_parameter("cell", c)
