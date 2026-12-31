extends Node3D
## 星火网咖的 3D 房间：art/cafe/*.glb（tools/cafe3d 生成）、昼夜两套烘焙光、四个设施按等级换。只管布景，不管人。
const DIR := "res://art/cafe/"
const ROOM := preload("res://toy/cafe/room.gdshader")
const FX := preload("res://toy/cafe/fx.gdshader")
const GLASS := preload("res://toy/cafe/glass.gdshader")
const LIT := {"m": 0, "leaf": 0, "wood": 1, "cloth": 2, "metal": 3, "pic": 4}
const SHINE := {"glow": 0, "blink": 1, "shade": 2, "water": 3, "screen": 4, "shine": 5, "win": 6}
const ZONES := ["gym", "lounge", "data", "studio"]
static var _day_off := Vector2.ZERO
var parts := {}                       # chunk -> Node3D
var level := {"gym": -1, "lounge": -1, "data": -1, "studio": -1}

func _init(chunks := ["around", "street", "room"]) -> void:
	for c in chunks:
		_chunk(c)

static func day(k: float) -> void:
	RenderingServer.global_shader_parameter_set("cafe_day", k)
static func lamp(k: float) -> void:
	RenderingServer.global_shader_parameter_set("cafe_lamp", k)

func _chunk(c: String) -> Node3D:
	if parts.has(c):
		return parts[c]
	var n: Node3D = (load(DIR + c + ".glb") as PackedScene).instantiate()
	add_child(n)
	parts[c] = n
	for mi: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.layers = 2
		for i in mi.mesh.get_surface_count():
			var old: Material = mi.mesh.surface_get_material(i)
			mi.set_surface_override_material(i, _mat(c, str(old.resource_name).trim_prefix("x_").split(".")[0] if old != null else "m"))
	return n

static var _mats := {}
static func _mat(c: String, k: String) -> Material:
	var key := c + k if LIT.has(k) else k
	if _mats.has(key):
		return _mats[key]
	var m := ShaderMaterial.new()
	_mats[key] = m
	if k == "glass":
		m.shader = GLASS
	elif LIT.has(k):
		m.shader = ROOM
		m.set_shader_parameter("kind", LIT[k])
		m.set_shader_parameter("lm_n", load(DIR + c + "_n.png"))
		m.set_shader_parameter("lm_d", load(DIR + c + ("_d.png" if ResourceLoader.exists(DIR + c + "_d.png") else "_n.png")))
		m.set_shader_parameter("grain", load(DIR + "grain.png"))
		m.set_shader_parameter("noon", Color(1.0, 0.90, 0.72))       # the roofs in the sun
		m.set_shader_parameter("lift", {"around": 2.0, "street": 1.2}.get(c, 1.0))
	else:
		m.shader = FX
		m.set_shader_parameter("kind", SHINE.get(k, 0))
		if k == "win":
			var r: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(DIR + "pics.json"))
			m.set_shader_parameter("day_off", Vector2(float(r["win_d"][0]) - float(r["win_n"][0]), float(r["win_d"][1]) - float(r["win_n"][1])))
	if k != "glass":
		m.set_shader_parameter("pics", load(DIR + "pics.png"))
	if k == "screen" and _desk != null:
		_desk_on(m)
	if k == "shine":
		var r: Array = JSON.parse_string(FileAccess.get_file_as_string(DIR + "pics.json"))["onair"]
		m.set_shader_parameter("air_r", Vector4(r[0], r[1], r[2], r[3]))
		m.set_shader_parameter("air", _air)
	return m

## the sign of the studio is lit while somebody streams
static var _air := 0.0
static func on_air(yes: bool) -> void:
	_air = 1.0 if yes else 0.0
	if _mats.has("shine"):
		(_mats["shine"] as ShaderMaterial).set_shader_parameter("air", _air)

## the monitor on his desk shows what was on the screen when he got up
static var _desk: Texture2D = null
static func desk(t: Texture2D) -> void:
	_desk = t
	if _mats.has("screen"):
		_desk_on(_mats["screen"])
static func _desk_on(m: ShaderMaterial) -> void:
	var r: Array = JSON.parse_string(FileAccess.get_file_as_string(DIR + "pics.json"))["s_desk"]
	m.set_shader_parameter("desk", _desk)
	m.set_shader_parameter("desk_r", Vector4(r[0], r[1], r[2], r[3]))

func set_level(z: String, lv: int) -> void:
	lv = clampi(lv, 0, 3)
	if level[z] == lv:
		return
	var old := z + str(level[z])
	if parts.has(old):
		(parts[old] as Node3D).visible = false
	level[z] = lv
	_chunk(z + str(lv)).visible = true

## something new stands there: it glows for a moment and settles
var _pops := {}
func pop(z: String) -> void:
	_pops[z] = 1.0

func _process(d: float) -> void:
	for z in _pops.keys():
		_pops[z] = maxf(0.0, float(_pops[z]) - d * 1.1)
		var k: float = _pops[z]
		var n: Node3D = parts.get(z + str(level[z]))
		if n != null:
			n.scale = Vector3(1, 1.0 + 0.10 * sin(k * 9.0) * k, 1)
			for mi in n.find_children("*", "MeshInstance3D", true, false):
				if not str(mi.name).ends_with("_fx"):
					(mi as MeshInstance3D).set_instance_shader_parameter("pop", k)
		if k <= 0.0:
			_pops.erase(z)
