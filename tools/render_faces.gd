extends SceneTree
## Portraits of the new figures (tools/hero3d) for the pages and the HUD: art/ui/face_<id>.png, transparent, 384 px.
## and the whole figures, art/ui/full_<id>.png, 630 x 720; and `head`: only the head, art/ui/head_<id>.png, 192 px, filling the picture,
## with a heavy line, made for 20 to 40 px. ui/art.gd picks them while the new look is on.
##   xvfb-run -a godot --rendering-driver vulkan --audio-driver Dummy --path . --script res://tools/render_faces.gd [-- face,full aegis,blade,...]
const Rig = preload("res://toy/rig.gd")
const S = preload("res://toy/stage.gd")
const LIST := [["aegis", "aegis_pose", 24.0, 1.18, 0.0], ["blade", "blade_pose", 18.0, 1.06, 3.0], ["lumen", "lumen_pose", 16.0, 1.10, 0.0],
	["frost", "frost_idle", 20.0, 1.24, 0.0], ["ember", "ember_pose", 16.0, 1.20, 0.0], ["tide", "tide_pose", 16.0, 1.08, 0.0],
	["anchor", "anchor_pose", 14.0, 1.18, 0.0], ["falcon", "falcon_pose", 16.0, 1.12, 0.0], ["echo", "echo_pose", 16.0, 1.10, 0.0],
	["rail", "rail_pose", 16.0, 1.20, 0.0], ["drift", "drift_pose", 18.0, 1.14, 0.0], ["seer", "seer_pose", 16.0, 1.16, 0.0],
	["breakwater", "breakwater_pose", 16.0, 1.18, 0.0], ["cinderline", "cinderline_pose", 18.0, 1.14, 0.0], ["harborlight", "harborlight_pose", 16.0, 1.20, 0.0],
	["bedrock", "bedrock_pose", 16.0, 1.22, 0.0], ["downpour", "downpour_pose", 16.0, 1.12, 0.0], ["banner", "banner_pose", 16.0, 1.16, 0.0],
	["p_hero_pc", "pl_ash", 16.0, 1.12, 0.0], ["p_bear", "pl_cross", 14.0, 1.10, 0.0], ["p_fish", "pl_shy", 16.0, 1.04, 0.0], ["p_rin", "pl_cool", 30.0, 1.06, 0.0], ["p_rock", "pl_cross", 14.0, 1.10, 0.0], ["p_mute", "pl_shy", 20.0, 1.04, 0.0]]
var i := -1
var full := false
var kind := ""
var kinds := ["face", "full", "head"]
## head: [turn, how far down the hair may hang (metres of the skeleton), what stands higher than this is pressed down, to this share]
const HEAD := {"aegis": [20.0, 1.16, 2.25, 0.62], "tide": [14.0, 1.12, 9.0, 1.0], "echo": [14.0, 1.12, 9.0, 1.0], "banner": [14.0, 1.12, 2.12, 0.42], "seer": [16.0, 1.10, 1.95, 0.52],
	"harborlight": [16.0, 1.10, 2.02, 0.58], "lumen": [16.0, 1.10, 9.0, 1.0], "ember": [16.0, 1.10, 2.2, 0.7], "frost": [16.0, 1.10, 2.2, 0.75], "bedrock": [16.0, 1.10, 2.15, 0.6], "rail": [16.0, 1.10, 2.1, 0.7]}
var only: Array = []
var todo: Array = []
func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	if a.size() > 0:
		kinds = Array(a[0].split(","))
	if a.size() > 1:
		only = Array(a[1].split(","))
	for k in kinds:
		for q in LIST:
			if (only.is_empty() or q[0] in only) and not (k != "face" and str(q[0]).begins_with("p_")):
				todo.append([k, q])
var f := 0
var sv: SubViewport
func _process(_d: float) -> bool:
	f += 1
	if f % 20 != 1:
		return false
	if i >= 0:
		var im := sv.get_texture().get_image()
		if full:
			im.resize(630, 720, Image.INTERPOLATE_LANCZOS)
		elif kind == "head":                       # cut to what there is, square, a little air
			var u := im.get_used_rect()
			var s: int = int(maxi(u.size.x, u.size.y) * 1.04)
			var sq := Image.create(s, s, false, im.get_format())
			sq.blit_rect(im, u, (Vector2i(s, s) - u.size) / 2)
			im = sq
			im.resize(192, 192, Image.INTERPOLATE_LANCZOS)
		else:
			im.resize(384, 384, Image.INTERPOLATE_LANCZOS)
		im.save_png("res://art/ui/%s_%s.png" % [todo[i][0], str(todo[i][1][0])])
		sv.queue_free()
	i += 1
	if i >= todo.size():
		return true
	var q: Array = todo[i][1]
	kind = todo[i][0]
	full = kind == "full"
	sv = SubViewport.new()
	sv.size = Vector2i(1260, 1440) if full else Vector2i(1024, 1024)
	sv.own_world_3d = true
	sv.transparent_bg = true
	sv.msaa_3d = Viewport.MSAA_4X
	sv.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(sv)
	var g := Node3D.new()
	sv.add_child(g)
	var e := S.env(g, Color(0, 0, 0, 0), Color("c9c6f6"), 0.50, {"ssao": false, "glow": 0.0, "curve": 1.0, "sat": 1.08})
	e.background_mode = Environment.BG_CLEAR_COLOR
	S.sun(g, Vector3(-40, 34, 0) if kind != "head" else Vector3(-26, 24, 0), Color("fff1da"), 1.25, kind != "head")
	S.sun(g, Vector3(-18, 165, 0), Color("ffb070"), 0.8, false)
	Rig.line_px = 9.0 if kind == "head" else 1.7
	var n := Rig.make(str(q[0]))
	g.add_child(n)
	n.rotation_degrees.y = q[2]
	if kind == "head":
		_only_head(n, HEAD.get(q[0], [16.0, 1.10, 9.0, 1.0]))
		n.rotation_degrees.y = float((HEAD.get(q[0], [16.0]) as Array)[0])
	var ap: AnimationPlayer = n.get_node("ap")
	ap.play(q[1])
	ap.advance(0.1)
	for m in n.find_children("eyes*", "MeshInstance3D", true, false):
		(m as MeshInstance3D).set_instance_shader_parameter("cell", q[4])
	if kind == "head":
		S.cam(g, Vector3(0, 1.62, 7.0), Vector3(0, 1.36, 0), 19.0)
	elif full:
		S.cam(g, Vector3(0, 1.27, 7.4), Vector3(0, 0.90, 0), 16.9)
	else:
		S.cam(g, Vector3(0, q[3] + 0.18, 5.4), Vector3(0, q[3], 0), 14.5)
	return false

## leaves of the figure what hangs on the head bone and its children
func _only_head(n: Node3D, how: Array) -> void:
	var low: float = how[1]
	var sk: Skeleton3D = n.find_children("*", "Skeleton3D", true, false)[0]
	var hb := sk.find_bone("head")
	for mi: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
		if str(mi.name).begins_with("eyes"):
			continue
		var ok := {}
		for i in mi.skin.get_bind_count():
			var b := sk.find_bone(mi.skin.get_bind_name(i)) if mi.skin.get_bind_name(i) != &"" else mi.skin.get_bind_bone(i)
			while b >= 0 and b != hb:
				b = sk.get_bone_parent(b)
			ok[i] = b == hb
		var a := mi.mesh.surface_get_arrays(0)
		var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var bn = a[Mesh.ARRAY_BONES]
		var bw = a[Mesh.ARRAY_WEIGHTS]
		var per: int = bn.size() / v.size()
		var keep := PackedByteArray()
		keep.resize(v.size())
		for i in v.size():
			var w := 0.0
			for k in per:
				if ok.get(int(bn[i * per + k]), false):
					w += bw[i * per + k]
			keep[i] = 1 if w > 0.5 and v[i].y > low else 0
		for i in v.size():
			if v[i].y > float(how[2]):
				v[i].y = float(how[2]) + (v[i].y - float(how[2])) * float(how[3])
		a[Mesh.ARRAY_VERTEX] = v
		var idx := PackedInt32Array()
		var src: PackedInt32Array = a[Mesh.ARRAY_INDEX]
		for t in range(0, src.size(), 3):
			if keep[src[t]] + keep[src[t + 1]] + keep[src[t + 2]] == 3:
				idx.append_array([src[t], src[t + 1], src[t + 2]])
		a[Mesh.ARRAY_INDEX] = idx
		var m := ArrayMesh.new()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS if per == 8 else 0)
		mi.mesh = m
