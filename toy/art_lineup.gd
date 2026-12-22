extends RefCounted
## all 18 heroes in rows, to look at them together (not shipped)
const K := preload("res://toy/kit.gd")
const S := preload("res://toy/stage.gd")
const H := preload("res://toy/heroes.gd")
const IDS := ["aegis", "anchor", "frost", "rail", "breakwater", "bedrock", "drift", "blade", "ember", "falcon", "cinderline", "downpour", "lumen", "seer", "tide", "echo", "harborlight", "banner"]
func jobs() -> Array:
	return [{"name": "lineup", "w": 1600, "h": 1000, "fn": build}]
func build(w: Node3D, _sv) -> void:
	S.env(w, Color("4b3f9a"), Color("c0b6f0"), 0.72, {"glow": 0.4, "ssao": false, "curve": 1.6})
	S.sun(w, Vector3(-46, 32, 0), Color("fff0da"), 1.35)
	S.sun(w, Vector3(-14, -145, 0), Color("9fc4ff"), 0.45, false)
	K.part(w, K.rbox(Vector3(30, 0.1, 30), 0.02, 1), K.mat(Color("5a4db0"), {"line": 0.0, "rim": 0.0}), Vector3(0, -0.05, 0))
	for i in IDS.size():
		var n: Node3D = H.make(IDS[i])
		n.position = Vector3((i % 6 - 2.5) * 1.55, 0, (i / 6 - 1) * 2.3)
		n.rotation_degrees.y = 14
		w.add_child(n)
	S.cam(w, Vector3(0, 8.2, 11.5), Vector3(0, 0.35, 0.15), 38)
