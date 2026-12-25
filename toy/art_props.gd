extends RefCounted
## contact sheet of single props while drawing them: render.gd --set props --only name1,name2
const K := preload("res://toy/kit.gd")
const S := preload("res://toy/stage.gd")
const P2 := preload("res://toy/props2.gd")
const NEW := ["dagger", "greatsword", "katana", "axe", "hammer", "spear", "scythe", "trident", "claw", "fangs", "ringgem", "wisp", "skull", "hornskull", "gear", "turbine", "trinode", "spyglass", "rifle",
	"gem", "bomb", "heartbreak", "clock", "loop", "drum", "mouse", "keycap", "crown", "chest", "spiky", "fort", "chainbreak", "hexes", "dome", "umbrella", "leaf", "medkit", "infinity", "shieldbreak",
	"furnace", "brazier", "paw", "goo", "bootsunk", "icewall", "whip", "eagle", "pillar", "hand", "tornado", "tidalwave", "hole", "sprout", "mountain", "boot"]
func jobs() -> Array:
	return NEW.map(func(k): return {"name": k, "w": 128, "h": 128, "ss": 2, "line": 1.6, "alpha": true, "fn": build.bind(k)})
func build(w: Node3D, _sv, k: String) -> void:
	S.env(w, Color(0, 0, 0, 0), Color("c0b6f0"), 0.74, {"glow": 0.0, "ssao": false, "sat": 1.06, "con": 1.02, "curve": 1.35, "alpha": true})
	S.sun(w, Vector3(-40, 32, 0), Color("fff0da"), 1.32, false)
	S.sun(w, Vector3(-14, -145, 0), Color("9fc4ff"), 0.45, false)
	var hold := K.pivot(w, Vector3.ZERO, Vector3(10, -20, 0))
	hold.add_child(P2.make(k, "ff7a4a", "e8ecff"))
	S.cam(w, Vector3(0, 0, 9.0), Vector3.ZERO, 14.2)
