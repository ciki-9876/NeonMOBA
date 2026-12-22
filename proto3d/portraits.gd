extends SceneTree
## 头像样张：同一个模型换表情，逐张截图。-- --set faces|tv
const P := preload("res://proto3d/people.gd")
const S := preload("res://proto3d/stage.gd")
const K := preload("res://proto3d/kit.gd")
const Cafe := preload("res://proto3d/cafe.gd")
var f := 0
var i := -1
var jobs := []
var w: Node3D
var tv := false

func _initialize() -> void:
	root.use_hdr_2d = false
	var a := OS.get_cmdline_user_args()
	tv = "tv" in a
	root.msaa_3d = Viewport.MSAA_4X
	if tv:
		jobs = [["zero", "calm", Color("1f5fc4"), Color("9fd8ff")]]
	else:
		for e in ["calm", "grin", "angry", "sad"]:
			jobs.append(["ash", e, Color("e2703a"), Color("ffc48a")])
		for e in ["calm", "smile", "worry", "shock"]:
			jobs.append(["fish", e, Color("4a9ad8"), Color("bfe6ff")])
		for e in ["grin", "calm", "angry", "tired"]:
			jobs.append(["bear", e, Color("b88a3a"), Color("ffe2a0")])
		for e in ["calm", "smile", "angry", "sad"]:
			jobs.append(["rin", e, Color("6a5ac8"), Color("cfc4ff")])

func _build(j: Array) -> void:
	if w != null:
		w.free()
	w = Node3D.new()
	root.add_child(w)
	S.env(w, j[2], Color("c0b6f0"), 0.72, {"glow": 0.25, "ssao": false, "sat": 1.04, "con": 1.02, "curve": 1.4})
	S.sun(w, Vector3(-32, 32, 0), Color("fff0da"), 1.30)
	S.sun(w, Vector3(-14, -145, 0), j[3], 0.55, false)
	# backdrop: two tone plates
	K.part(w, K.rbox(Vector3(4, 4, 0.05), 0.01, 1), K.glow((j[2] as Color).darkened(0.12), 1.0), Vector3(0, 1, -1.2))
	var st := K.part(w, K.plate(K.star_poly(4, 1.35, 0.42), 0.04, 0.01), K.glow((j[2] as Color).lerp(j[3], 0.35), 1.0), Vector3(0.1, 1.0, -1.1), Vector3(0, 0, 12))
	st.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var o := {"head_rot": {"sad": Vector3(9, 14, 4), "angry": Vector3(4, 10, -3), "grin": Vector3(-6, 14, 5), "shock": Vector3(-4, 12, 0), "worry": Vector3(5, 16, 5), "tired": Vector3(9, 12, 6), "smile": Vector3(-2, 14, 4)}.get(j[1], Vector3(0, 14, 0))}
	var n: Node3D
	match str(j[0]):
		"ash": n = P.ash(j[1], o)
		"fish": n = P.fish(j[1], o)
		"bear": n = P.bear(j[1], o)
		"rin": n = P.rin(j[1], o)
		"zero": n = P.zero(j[1], o)
	n.rotation_degrees.y = 8
	w.add_child(n)
	if tv:
		n.position.x = -0.42
		Cafe.text(w, "ZERO", 0.42, K.glow(Color("ffffff"), 1.0), Vector3(0.52, 1.05, -0.6))
		Cafe.text(w, "天穹", 0.17, K.glow(Color("bfe4ff"), 1.0), Vector3(0.36, 0.76, -0.6))
		S.cam(w, Vector3(0.10, 1.02, 3.1), Vector3(0.10, 0.92, 0), 24)
	else:
		var hy: float = {"fish": 0.95, "bear": 1.07, "rin": 1.0, "ash": 1.08}.get(j[0], 1.02)
		S.cam(w, Vector3(0, hy + 0.05, 3.1), Vector3(0, hy - 0.03, 0), {"bear": 21.0, "ash": 21.0}.get(j[0], 19.5))

func _process(_d: float) -> bool:
	f += 1
	if f % 4 == 1:
		i += 1
		if i >= jobs.size():
			return true
		_build(jobs[i])
	elif f % 4 == 0:
		var im: Image = preload("res://proto3d/stage.gd").grab(root)
		if tv:
			im.save_png(S.out("tv_zero.png"))
		else:
			im.get_region(Rect2i(280, 0, 720, 720)).save_png(S.out("face_%s_%s.png" % [jobs[i][0], jobs[i][1]]))
		print("note ", jobs[i][0], " ", jobs[i][1])
	return false
