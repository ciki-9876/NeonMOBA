extends "res://ui/cafe/stage.gd"
## 剧情里网咖以外的地方：旧机房、礼堂、礼堂门口（模型由 tools/cafe3d/sets.py 生成）。人、镜头、道具沿用网咖的舞台；座位、灯、天色在 ui/story/sets.gd。
const Sets := preload("res://ui/story/sets.gd")
var kind := ""
var def := {}

func _init(k: String, my_rig := "p_me0") -> void:
	def = Sets.S[k]
	super(def["chunks"], my_rig)
	kind = k
	seats = def["seats"]
	mode = "play"
	u = 1.0
	if room.parts.has("gate_car"):
		(room.parts["gate_car"] as Node3D).position = Vector3(4.3, -0.13, 3.75)

func show_scene(s: Dictionary) -> void:
	day_to = 1.0 if s["day"] else 0.0
	day = day_to
	for x in s["people"]:
		_person(x)

func spot(x: Dictionary) -> Array:
	if x.has("seat") and seats.has(x["seat"]):
		return seats[x["seat"]]
	var s: Array = (def["stands"] as Dictionary).get(str(x.get("stand", "")), [0.0, 0.0, 0.0])
	return [s[0], s[1], s[2], 0.0, s[0], s[1]]

func ground(p: Vector2) -> float:
	for q in def.get("floor", []):
		if p.x > q[0] and p.y > q[1] and p.x < q[2] and p.y < q[3]:
			return q[4]
	return 0.0

func route(a: Vector2, b: Vector2) -> PackedVector2Array:         # nobody walks far here: straight, or over the corners the set names
	var best := PackedVector2Array([b])
	for q in def.get("ways", []):
		if a.distance_to(q[0]) < 0.6 and b.distance_to(q[q.size() - 1]) < 0.6:
			best = PackedVector2Array(q)
			best[best.size() - 1] = b
	return best

func light(p: Vector2) -> Color:
	var c: Color = def["light_d"] if day > 0.5 and def.has("light_d") else def["light"]
	for q in def.get("spots", []):
		c = c.lerp(q[1], clampf(1.3 - p.distance_to(q[0]) / float(q[2]), 0.0, 1.0))
	return c

func step(d: float) -> void:
	super(d)
	env.background_color = def["sky"]
