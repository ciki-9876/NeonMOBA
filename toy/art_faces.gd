extends RefCounted
## portraits art/m3/face_<id>.png
const K := preload("res://toy/kit.gd")
const S := preload("res://toy/stage.gd")
const Cast3 := preload("res://toy/cast.gd")
const SIZE := 256

func jobs() -> Array:
	var out := []
	for id in Cast3.L:
		out.append({"name": "face_" + id, "w": SIZE, "h": SIZE, "ss": 2, "line": 1.5, "fn": build.bind(str(id))})
	out.append({"name": "face_gu", "w": SIZE, "h": SIZE, "ss": 2, "line": 1.5, "fn": build.bind("gu_coach")})      # the staff id of the same coach
	return out

func build(w: Node3D, _sv, id: String) -> void:
	var c := Cast3.backdrop(id)
	var l := c.lerp(Color("fff2e0"), 0.45)
	S.env(w, c, Color("c0b6f0"), 0.72, {"glow": 0.2, "ssao": false, "sat": 1.05, "con": 1.02, "curve": 1.4})
	S.sun(w, Vector3(-32, 32, 0), Color("fff0da"), 1.30)
	S.sun(w, Vector3(-14, -145, 0), l, 0.55, false)
	K.part(w, K.rbox(Vector3(4, 4, 0.05), 0.01, 1), K.glow(c.darkened(0.12), 1.0), Vector3(0, 1, -1.2))
	var st := K.part(w, K.plate(K.star_poly(4, 1.35, 0.42), 0.04, 0.01), K.glow(c.lerp(l, 0.35), 1.0), Vector3(0.1, 1.0, -1.1), Vector3(0, 0, 12))
	st.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var look := Cast3.look(id)
	var ex: String = look["expr"]
	var rot: Vector3 = {"sad": Vector3(9, 14, 4), "angry": Vector3(4, 10, -3), "grin": Vector3(-6, 14, 5), "worry": Vector3(5, 16, 5), "tired": Vector3(7, 12, 4), "smile": Vector3(-2, 14, 4)}.get(ex, Vector3(0, 14, 0))
	var n: Node3D = Cast3.make(id, {"head_rot": rot, "legs": false})
	n.rotation_degrees.y = 8
	w.add_child(n)
	var tall: bool = look["hair"] in ["bun", "spiky"]
	S.cam(w, Vector3(0, 1.06, 3.1), Vector3(0, 1.0 + (0.03 if tall else 0.0), 0), 21.5 if not tall else 22.5)
