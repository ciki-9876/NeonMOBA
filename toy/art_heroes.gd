extends RefCounted
## hero pictures: art/toy/hero_<id>.png (bust, for small frames), art/toy/full_<id>.png (whole figure, for the codex, the
## draft and the menu)
const K := preload("res://toy/kit.gd")
const S := preload("res://toy/stage.gd")
const H := preload("res://toy/heroes.gd")
const IDS := ["aegis", "anchor", "frost", "rail", "breakwater", "bedrock", "drift", "blade", "ember", "falcon", "cinderline", "downpour", "lumen", "seer", "tide", "echo", "harborlight", "banner"]
const HEAD_Y := {"aegis": 1.18, "anchor": 1.22, "frost": 1.18, "rail": 1.18, "breakwater": 1.22, "bedrock": 1.10, "seer": 1.14, "banner": 1.18, "harborlight": 1.16, "ember": 1.16}
const ZOOM := {"seer": 1.30, "banner": 1.18, "harborlight": 1.18, "anchor": 1.14, "frost": 1.14, "aegis": 1.10, "rail": 1.12, "breakwater": 1.12, "echo": 1.14, "bedrock": 1.12}

func jobs() -> Array:
	var out := []
	for id in IDS:
		out.append({"name": "toy/hero_" + id, "w": 192, "h": 192, "ss": 2, "line": 1.7, "alpha": true, "fn": build.bind(str(id), true)})
		out.append({"name": "toy/full_" + id, "w": 420, "h": 480, "ss": 2, "line": 2.0, "alpha": true, "fn": build.bind(str(id), false)})
	return out

func build(w: Node3D, _sv, id: String, bust: bool) -> void:
	S.env(w, Color(0, 0, 0, 0), Color("c0b6f0"), 0.74, {"glow": 0.0, "ssao": false, "sat": 1.06, "con": 1.02, "curve": 1.4, "alpha": true})
	S.sun(w, Vector3(-36, 30, 0), Color("fff0da"), 1.32)
	S.sun(w, Vector3(-14, -145, 0), Color("9fc4ff"), 0.50, false)
	var n: Node3D = H.make(id)
	n.rotation_degrees.y = 20
	w.add_child(n)
	if bust:
		var y: float = float(HEAD_Y.get(id, 1.05))
		var z: float = float(ZOOM.get(id, 1.0))
		S.cam(w, Vector3(0, y + 0.25, 5.0), Vector3(0, y, 0), 11.8 * z)
	else:
		var tall: bool = id in ["seer", "banner"]
		S.cam(w, Vector3(0, 1.35, 6.0), Vector3(0, 0.80 if not tall else 0.88, 0), 20.0 if not tall else 22.0)
