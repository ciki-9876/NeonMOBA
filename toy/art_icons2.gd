extends RefCounted
## the objects of the item and skill icons, one picture each on nothing (320 px): toy/icons.json says which props stand where.
## tools/gen_icons.py puts the ground, the effects and the frame around them.
const K := preload("res://toy/kit.gd")
const S := preload("res://toy/stage.gd")
const P2 := preload("res://toy/props2.gd")

func jobs() -> Array:
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://toy/icons.json"))
	var out := []
	for id in d:
		out.append({"name": id, "w": 320, "h": 320, "ss": 1, "line": 3.4, "alpha": true, "fn": build.bind(d[id])})
	return out

## a layer: [prop, colour a, colour b, x, y, scale, turn in degrees]; later ones stand in front
func build(w: Node3D, _sv, layers: Array) -> void:
	S.env(w, Color(0, 0, 0, 0), Color("c8c0f4"), 0.78, {"glow": 0.0, "ssao": false, "sat": 1.10, "con": 1.05, "curve": 1.35, "alpha": true})
	S.sun(w, Vector3(-42, 34, 0), Color("fff0da"), 1.42, false)
	S.sun(w, Vector3(-14, -145, 0), Color("9fc4ff"), 0.50, false)
	for i in layers.size():
		var l: Array = layers[i]
		var hold := K.pivot(w, Vector3(float(l[3]), float(l[4]), i * 1.4), Vector3(8, -16, 0))
		var turn := K.pivot(hold, Vector3.ZERO, Vector3(0, 0, float(l[6])))
		turn.scale = Vector3.ONE * float(l[5])
		turn.add_child(P2.make(str(l[0]), str(l[1]), str(l[2])))
	var c: Camera3D = S.cam(w, Vector3(0, 0, 30.0), Vector3.ZERO, 14.2)
	c.projection = Camera3D.PROJECTION_ORTHOGONAL
	c.size = 2.0
