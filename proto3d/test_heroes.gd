extends SceneTree
## 六个英雄的样张：站在选人台上
const H := preload("res://proto3d/heroes.gd")
const S := preload("res://proto3d/stage.gd")
const K := preload("res://proto3d/kit.gd")
var f := 0
func _initialize() -> void:
	root.use_hdr_2d = false
	var w := Node3D.new()
	root.add_child(w)
	root.msaa_3d = Viewport.MSAA_4X
	S.env(w, Color("1c1644"), Color("b0a6f2"), 0.70, {"glow": 0.5, "sat": 1.06, "con": 1.03, "curve": 1.6, "fog": Color("2a2168"), "fog_d": 0.02})
	S.sun(w, Vector3(-46, 30, 0), Color("fff0da"), 1.40)
	S.sun(w, Vector3(-14, -150, 0), Color("7fa8ff"), 0.45, false)
	K.part(w, K.disc(30.0), K.mat(Color("5a4fa0"), {"line": 0.0, "rim": 0.0}), Vector3(0, -0.36, 0))
	var ids := ["ember", "anchor", "seer", "blade", "frost", "lumen"]
	var cols := [Color("ff8a3c"), Color("5a9bff"), Color("6fe39a"), Color("ff8a3c"), Color("5a9bff"), Color("6fe39a")]
	for i in 6:
		var x: float = (i - 2.5) * 1.42
		K.part(w, K.lathe([Vector2(0, 0.0), Vector2(0.60, 0.0), Vector2(0.66, -0.06), Vector2(0.66, -0.34)], 6), K.mat(Color("473d8c"), {"rim": 0.4}), Vector3(x, 0, 0))
		K.part(w, K.torus(0.60, 0.022, 6, 6), K.glow(cols[i], 1.7), Vector3(x, 0.01, 0))
		var h := H.make(ids[i])
		h.position = Vector3(x, 0.0, 0)
		h.rotation_degrees.y = 20 - i * 6.0
		w.add_child(h)
	S.cam(w, Vector3(0, 2.35, 8.6), Vector3(0, 0.66, 0), 33)
func _process(_d: float) -> bool:
	f += 1
	if f == 4:
		S.grab(root).get_region(Rect2i(0, 130, 1280, 460)).save_png(S.out("heroes.png"))
		return true
	return false
