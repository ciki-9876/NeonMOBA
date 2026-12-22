extends SceneTree
## 星火网咖样张：同一套场景取三个镜头。-- wide | close | night
const P := preload("res://proto3d/people.gd")
const S := preload("res://proto3d/stage.gd")
const K := preload("res://proto3d/kit.gd")
const Cafe := preload("res://proto3d/cafe.gd")
var f := 0
var shot := "wide"
func _initialize() -> void:
	root.use_hdr_2d = false
	var a := OS.get_cmdline_user_args()
	if not a.is_empty():
		shot = a[0]
	root.msaa_3d = Viewport.MSAA_4X
	var w := Node3D.new()
	root.add_child(w)
	var night: bool = shot == "night"
	var tex := Cafe.img(ProjectSettings.globalize_path("res://proto3d/img/screen.jpg"))
	var tv := Cafe.img(ProjectSettings.globalize_path("res://proto3d/img/tv_zero.jpg"))
	Cafe.room(w, {"night": night, "shots": tex, "tv": tv})
	var sit := {"leg_path": Cafe.legs_sit(0.0)}
	if night:
		S.env(w, Color("0a0a24"), Color("5a62c0"), 0.42, {"glow": 0.7, "sat": 1.05, "con": 1.06})
		S.sun(w, Vector3(-24, 100, 0), Color("7a90ff"), 0.55)
		var ml := S.omni(w, Vector3(-0.20, 1.18, -1.35), Color("7fc4ff"), 3.6, 3.4, true)
		ml.omni_attenuation = 0.9
		Cafe.chair(w, Vector3(-0.20, 0, -0.60), 158, Color("e2572e"))
		var h := P.ash("shock", {"arms": [[Vector3(0.07, -0.13, 0.06), Vector3(0.02, -0.18, 0.22)], [Vector3(-0.07, -0.13, 0.06), Vector3(-0.02, -0.18, 0.22)]], "head_rot": Vector3(-2, -14, -3)}.merged(sit, true))
		h.position = Vector3(-0.20, -0.02, -0.58)
		h.rotation_degrees.y = 158
		w.add_child(h)
		S.omni(w, Vector3(-2.7, 1.9, -0.4), Color("6a7aff"), 1.6, 2.6)
		S.cam(w, Vector3(1.62, 1.26, -0.98), Vector3(-0.42, 0.97, -0.66), 34)
		return
	S.env(w, Color("1a1440"), Color("a79af0"), 0.66, {"glow": 0.55, "sat": 1.08, "con": 1.04})
	S.sun(w, Vector3(-40, 24, 0), Color("ffe2c4"), 0.95)
	S.omni(w, Vector3(-0.78, 2.05, -1.55), Color("ff8a4a"), 2.4, 3.6)
	S.omni(w, Vector3(2.55, 1.95, 0.35), Color("ffc070"), 1.9, 3.0)
	for i in 4:
		S.omni(w, Vector3(-2.50 + i * 1.15, 1.15, -1.45), Color("6fb8ff"), 1.5, 1.7)
	S.omni(w, Vector3(3.0, 1.2, -1.1), Color("a8e4ff"), 1.3, 2.0)
	# the three of them
	Cafe.chair(w, Vector3(-0.58, 0, -0.36), 24, Color("e2572e"))
	var ash := P.ash("smile", {"arms": [[Vector3(0.09, -0.14, 0.02), Vector3(0.09, -0.17, 0.18)], [Vector3(-0.09, -0.13, 0.04), Vector3(-0.03, -0.03, 0.20)]], "head_rot": Vector3(-3, -20, 5), "lean": Vector3(-5, 0, 0)}.merged(sit, true))
	ash.position = Vector3(-0.56, -0.02, -0.32)
	ash.rotation_degrees.y = 24
	w.add_child(ash)
	Cafe.chair(w, Vector3(-1.86, 0, -0.30), 42, Color("4aa8e0"), 0.32)
	var fish := P.fish("worry", {"arms": [[Vector3(0.07, -0.13, 0.05), Vector3(-0.05, -0.12, 0.19)], [Vector3(-0.07, -0.13, 0.05), Vector3(0.05, -0.12, 0.19)]], "head_rot": Vector3(2, 6, -5)}.merged(sit, true))
	fish.position = Vector3(-1.84, -0.02, -0.26)
	fish.rotation_degrees.y = 40
	w.add_child(fish)
	var bear := P.bear("grin", {"arms": [[Vector3(0.12, -0.12, 0.05), Vector3(0.02, -0.02, 0.24)], [Vector3(-0.15, -0.08, 0.02), Vector3(-0.30, -0.02, 0.10)]], "head_rot": Vector3(-5, 12, -4)})
	bear.position = Vector3(0.52, 0, -0.62)
	bear.rotation_degrees.y = 6
	w.add_child(bear)
	var zhou := P.zhou("calm", {"arms": [[Vector3(0.10, -0.12, 0.06), Vector3(0.05, -0.16, 0.23)], [Vector3(-0.12, -0.10, 0.06), Vector3(-0.12, 0.05, 0.21)]], "head_rot": Vector3(3, -20, -3)})
	zhou.position = Vector3(2.50, 0.30, -0.50)
	zhou.rotation_degrees.y = -14
	w.add_child(zhou)
	if shot == "close":
		S.cam(w, Vector3(0.62, 1.22, 2.0), Vector3(-1.06, 0.92, -0.42), 27)
	else:
		S.cam(w, Vector3(0.62, 1.86, 5.35), Vector3(0.30, 1.02, -0.70), 33)
func _process(_d: float) -> bool:
	f += 1
	if f == 4:
		preload("res://proto3d/stage.gd").grab(root).save_png(S.out("cafe_%s.png" % shot))
		print("note saved ", shot)
		return true
	return false
