extends RefCounted
## 人物：参数化的玩具人。同一套身体，换发型、衣服、体型、表情就是另一个人。脸朝 +z。
const K := preload("res://toy/kit.gd")
const INK := Color(0.10, 0.07, 0.16)

## look = {skin, hair_col, hair, build, tall, top, top_col, accent, pants, shoe, glasses, headset, band, beard, expr, brow_w}
static func make(look: Dictionary) -> Node3D:
	var root := Node3D.new()
	var b: float = float(look.get("build", 1.0))
	var t: float = float(look.get("tall", 1.0))
	var skin := K.mat(look.get("skin", Color("f2c49b")), {"shade": Color(0.86, 0.64, 0.70), "rim": 0.22, "rim_col": Color(1, 0.85, 0.7)})
	var top := K.mat(look.get("top_col", Color("2b2f55")))
	var acc := K.mat(look.get("accent", Color("ff8a3c")))
	var pants := K.mat(look.get("pants", Color("2a2840")))
	var shoe := K.mat(look.get("shoe", Color("e9e6f5")))
	var body := K.pivot(root, Vector3.ZERO, Vector3.ZERO, "body")
	var hip_y: float = 0.40 * t
	# legs
	if bool(look.get("legs", true)):
		for s in [-1.0, 1.0]:
			var leg := K.pivot(body, Vector3(0.085 * s * b, hip_y + 0.03, 0), Vector3.ZERO, "legL" if s > 0 else "legR")
			var pts: Array = look.get("leg_path", [Vector3(0, 0, 0), Vector3(0.008 * s, -0.17 * t, 0.012), Vector3(0.01 * s, -0.33 * t, 0.0)])
			K.part(leg, K.loft(pts, [0.085 * b, 0.075 * b, 0.062 * b] if pts.size() == 3 else [0.085 * b, 0.085 * b, 0.078 * b, 0.062 * b], 12, Vector3.RIGHT if pts.size() > 3 else Vector3.UP), pants)
			var e: Vector3 = pts[pts.size() - 1]
			K.part(leg, K.rbox(Vector3(0.125, 0.09, 0.21), 0.042), shoe, e + Vector3(0, -0.055, 0.035))
			K.part(leg, K.rbox(Vector3(0.13, 0.03, 0.215), 0.014), acc, e + Vector3(0, -0.088, 0.035))
	# torso
	var tor := K.pivot(body, Vector3(0, hip_y, 0), look.get("lean", Vector3.ZERO), "torso")
	var kind: String = str(look.get("top", "hoodie"))
	var tw: float = 0.36 * b
	var td: float = 0.25 * (0.6 + 0.4 * b) * (1.18 if b > 1.2 else 1.0)
	K.part(tor, K.rbox(Vector3(tw, 0.42 * t, td), 0.115), top, Vector3(0, 0.205 * t, 0))
	if kind == "hoodie" or kind == "jersey" or kind == "jacket":
		K.part(tor, K.rbox(Vector3(tw * 1.02, 0.07, td * 1.03), 0.034), K.mat((look.get("top_col", Color("2b2f55")) as Color).darkened(0.25)), Vector3(0, 0.025, 0))
	if kind == "hoodie":
		# hood behind the neck, strings, pocket
		K.part(tor, K.loft([Vector3(-0.15 * b, 0.40 * t, 0.045), Vector3(-0.12 * b, 0.42 * t, -0.10), Vector3(0, 0.415 * t, -0.165), Vector3(0.12 * b, 0.42 * t, -0.10), Vector3(0.15 * b, 0.40 * t, 0.045)],
			[0.045, 0.06, 0.075, 0.06, 0.045], 10), top)
		for s in [-1.0, 1.0]:
			K.part(tor, K.loft([Vector3(0.045 * s, 0.385 * t, td * 0.5 + 0.005), Vector3(0.05 * s, 0.32 * t, td * 0.5 + 0.018), Vector3(0.047 * s, 0.27 * t, td * 0.5 + 0.012)], [0.010, 0.010, 0.012], 6), acc)
		K.part(tor, K.rbox(Vector3(tw * 0.62, 0.11, 0.03), 0.014), K.mat((look.get("top_col", Color("2b2f55")) as Color).lightened(0.08)), Vector3(0, 0.10 * t, td * 0.5 - 0.002))
	elif kind == "jersey":
		for s in [-1.0, 1.0]:
			K.part(tor, K.rbox(Vector3(0.035, 0.36 * t, td * 1.02), 0.012), acc, Vector3(tw * 0.40 * s, 0.215 * t, 0.004))
		K.part(tor, K.plate(K.star_poly(4, 0.055, 0.020), 0.02, 0.006), acc, Vector3(0, 0.27 * t, td * 0.5 + 0.004))
		K.part(tor, K.torus(0.085, 0.022, 24, 8), acc, Vector3(0, 0.415 * t, 0.005), Vector3(8, 0, 0))
	elif kind == "jacket":
		K.part(tor, K.rbox(Vector3(0.11, 0.38 * t, 0.03), 0.012), K.mat(look.get("inner", Color("f1eefb"))), Vector3(0, 0.215 * t, td * 0.5 - 0.004))
		for s in [-1.0, 1.0]:
			K.part(tor, K.rbox(Vector3(0.055, 0.17, 0.03), 0.012), acc, Vector3(0.075 * s, 0.34 * t, td * 0.5 + 0.004), Vector3(0, 0, 22 * s))
	elif kind == "vest":
		K.part(tor, K.rbox(Vector3(tw * 1.05, 0.40 * t, td * 1.06), 0.11), K.mat(look.get("vest", Color("6b5a44"))), Vector3(0, 0.20 * t, -0.004))
		K.part(tor, K.rbox(Vector3(tw * 0.42, 0.40 * t, 0.05), 0.02), K.mat(look.get("inner", Color("efe9dc"))), Vector3(0, 0.215 * t, td * 0.5 + 0.002))
		for s in [-1.0, 1.0]:
			K.part(tor, K.ell(Vector3(0.012, 0.012, 0.008)), K.mat(Color("d9b35c")), Vector3(tw * 0.26 * s, 0.10 * t, td * 0.53 + 0.01))
	# arms: [elbow, hand] relative to the shoulder
	var arms: Array = look.get("arms", [[Vector3(0.055, -0.14, 0.0), Vector3(0.06, -0.27, 0.05)], [Vector3(-0.055, -0.14, 0.0), Vector3(-0.06, -0.27, 0.05)]])
	for i in 2:
		var s: float = 1.0 if i == 0 else -1.0
		var sh := K.pivot(tor, Vector3(tw * 0.47 * s, 0.355 * t, 0), Vector3.ZERO, "armL" if i == 0 else "armR")
		var e1: Vector3 = arms[i][0]
		var h1: Vector3 = arms[i][1]
		var short: bool = bool(look.get("short", false))
		K.part(sh, K.loft([Vector3(-0.02 * s, 0.0, 0), e1, h1 * 0.96 + e1 * 0.04], [0.072 * (0.7 + 0.3 * b), 0.062 * (0.7 + 0.3 * b), 0.052], 10), skin if short else top)
		if short:
			K.part(sh, K.loft([Vector3(-0.02 * s, 0.01, 0), e1 * 0.75], [0.088 * (0.7 + 0.3 * b), 0.082 * (0.7 + 0.3 * b)], 10), top)
		K.part(sh, K.ell(Vector3(0.052, 0.052, 0.056)), skin, h1 + (h1 - e1).normalized() * 0.03)
		if not short:
			K.part(sh, K.torus(0.05, 0.016, 18, 8), acc if bool(look.get("cuff", false)) else top, h1 - (h1 - e1).normalized() * 0.012, _face_dir(h1 - e1))
		if look.has("band") and i == 0:
			K.part(sh, K.torus(0.054, 0.022, 18, 8), K.mat(look["band"]), h1 - (h1 - e1).normalized() * 0.035, _face_dir(h1 - e1))
	# head
	var hd := K.pivot(tor, Vector3(0, 0.425 * t, 0.0), look.get("head_rot", Vector3.ZERO), "head")
	K.part(hd, K.loft([Vector3(0, -0.05, 0), Vector3(0, 0.05, 0.0)], [0.062, 0.058], 12), skin)
	var hs: float = float(look.get("head", 1.0))
	var h2 := K.pivot(hd, Vector3(0, 0.02, 0), Vector3.ZERO, "skull")
	h2.scale = Vector3(hs, hs, hs)
	_head(h2, look, skin)
	return root

static func _face_dir(d: Vector3) -> Vector3:
	# euler that turns +y to d
	var q := Quaternion(Vector3.UP, d.normalized())
	return q.get_euler() * 180.0 / PI

static func _head(h: Node3D, look: Dictionary, skin: Material) -> void:
	var jaw: float = float(look.get("jaw", 1.0))
	K.part(h, K.rbox(Vector3(0.50 * jaw, 0.49, 0.46), 0.215, 7), skin, Vector3(0, 0.255, 0))
	for s in [-1.0, 1.0]:
		K.part(h, K.ell(Vector3(0.035, 0.055, 0.04)), skin, Vector3(0.252 * s * jaw, 0.215, -0.005))
	face(h, look)
	hair(h, look)
	if look.has("cap"):         # a baseball cap
		var cm := K.mat(look["cap"], {"rim": 0.35})
		K.part(h, K.cap(Vector3(0.50 * jaw, 0.49, 0.46), 0.215, 0.045, 60, 74, 84), cm, Vector3(0, 0.262, -0.004))
		K.part(h, K.loft([Vector3(-0.19, 0.385, 0.17), Vector3(0, 0.40, 0.36), Vector3(0.19, 0.385, 0.17)], [Vector2(0.07, 0.014), Vector2(0.11, 0.016), Vector2(0.07, 0.014)], 10, Vector3.UP, 6), cm)
		K.part(h, K.ell(Vector3(0.022, 0.014, 0.022)), cm, Vector3(0, 0.555, 0))
	if look.has("hood"):        # a hood up over the head
		var hm2 := K.mat(look["hood"], {"rim": 0.35})
		K.part(h, K.cap(Vector3(0.53 * jaw, 0.52, 0.50), 0.235, 0.055, 62, 126, 156, 40, 12), hm2, Vector3(0, 0.255, -0.015))
	if look.has("mask"):
		K.part(h, K.ell(Vector3(0.200, 0.100, 0.085)), K.mat(look["mask"], {"rim": 0.0}), Vector3(0, 0.085, 0.165))
	if look.has("beard"):
		var bm := K.mat(look["beard"], {"line": 0.6, "rim": 0.2})
		K.part(h, K.ell(Vector3(0.185 * jaw, 0.085, 0.115)), bm, Vector3(0, 0.025, 0.125))
		K.part(h, K.loft([Vector3(-0.075, 0.115, 0.236), Vector3(0, 0.130, 0.248), Vector3(0.075, 0.115, 0.236)], [0.010, 0.017, 0.010], 8), bm)
	if look.has("glasses"):
		var gm := K.mat(look["glasses"], {"rim": 0.0, "line": 0.0, "shade": Color(0.75, 0.7, 0.85)})
		for s in [-1.0, 1.0]:
			K.part(h, K.torus(0.070, 0.0085, 28, 8), gm, Vector3(0.098 * s, 0.215, 0.247), Vector3(90, 0, 0), Vector3(1.08, 1, 0.92))
			K.part(h, K.loft([Vector3(0.165 * s, 0.225, 0.238), Vector3(0.235 * s, 0.232, 0.12), Vector3(0.256 * s, 0.225, 0.0)], [0.009, 0.009, 0.009], 6), gm)
		K.part(h, K.loft([Vector3(-0.034, 0.222, 0.252), Vector3(0, 0.230, 0.258), Vector3(0.034, 0.222, 0.252)], [0.009, 0.009, 0.009], 6), gm)
	if look.has("headset"):
		var hc: Color = look["headset"]
		var hm := K.mat(hc, {"gloss": 0.3})
		var dk := K.mat(Color("232038"))
		K.part(h, K.loft([Vector3(-0.285, 0.24, -0.01), Vector3(-0.27, 0.44, -0.01), Vector3(0, 0.575, -0.01), Vector3(0.27, 0.44, -0.01), Vector3(0.285, 0.24, -0.01)],
			[Vector2(0.030, 0.016), Vector2(0.034, 0.018), Vector2(0.038, 0.022), Vector2(0.034, 0.018), Vector2(0.030, 0.016)], 10, Vector3(0, 1, 0), 6), hm)
		for s in [-1.0, 1.0]:
			K.part(h, K.rbox(Vector3(0.075, 0.17, 0.15), 0.035), hm, Vector3(0.292 * s, 0.215, -0.005))
			K.part(h, K.rbox(Vector3(0.045, 0.15, 0.13), 0.022), dk, Vector3(0.262 * s, 0.215, -0.005))
			K.part(h, K.ell(Vector3(0.012, 0.030, 0.030)), K.mat(look.get("headset_led", Color("9fe8ff")), {"emit": 1.6, "line": 0.0}), Vector3(0.330 * s, 0.215, -0.005))
		if bool(look.get("mic", true)):
			K.part(h, K.loft([Vector3(0.292, 0.15, 0.04), Vector3(0.27, 0.09, 0.17), Vector3(0.17, 0.075, 0.262)], [0.010, 0.009, 0.009], 6), dk)
			K.part(h, K.ell(Vector3(0.024, 0.019, 0.019)), dk, Vector3(0.155, 0.075, 0.268))
	if look.has("earring"):
		K.part(h, K.ell(Vector3(0.012, 0.016, 0.012)), K.mat(look["earring"], {"emit": 0.6, "line": 0.4}), Vector3(-0.268, 0.155, 0.02))

## 表情：calm | smile | grin | worry | angry | sad | tired | shock
static func face(h: Node3D, look: Dictionary) -> void:
	var ex: String = str(look.get("expr", "calm"))
	var ink := K.mat(INK, {"line": 0.0, "rim": 0.0, "shade": Color(0.8, 0.8, 0.9)})
	var white := K.mat(Color(1, 1, 1), {"line": 0.0, "rim": 0.0, "emit": 0.35})
	var iris := K.mat(look.get("eye", Color("4a2f2a")), {"line": 0.0, "rim": 0.0, "emit": 0.12})
	var brow := K.mat(look.get("brow_col", (look.get("hair_col", Color("2a2230")) as Color).darkened(0.15)), {"line": 0.0, "rim": 0.0})
	var z := 0.2305
	var ex_x := 0.098
	var ey := 0.215
	var f := K.pivot(h, Vector3.ZERO, Vector3.ZERO, "face")
	for s in [-1.0, 1.0]:
		var c := Vector3(ex_x * s, ey, z)
		match ex:
			"grin":
				K.part(f, K.loft([c + Vector3(-0.042, -0.012, 0), c + Vector3(0, 0.026, 0.006), c + Vector3(0.042, -0.012, 0)], [0.009, 0.013, 0.009], 8), ink)
			"tired":
				K.part(f, K.ell(Vector3(0.040, 0.030, 0.010)), ink, c + Vector3(0, -0.012, 0))
				K.part(f, K.ell(Vector3(0.028, 0.021, 0.010)), iris, c + Vector3(0, -0.013, 0.003))
				K.part(f, K.loft([c + Vector3(-0.05, 0.012, 0.002), c + Vector3(0, 0.017, 0.008), c + Vector3(0.05, 0.010, 0.002)], [0.009, 0.012, 0.009], 8), ink)
				K.part(f, K.ell(Vector3(0.010, 0.009, 0.005)), white, c + Vector3(0.012, -0.006, 0.012))
			_:
				var hgt: float = {"shock": 0.066, "worry": 0.058, "sad": 0.052, "angry": 0.046}.get(ex, 0.056)
				var wdt: float = {"shock": 0.044, "angry": 0.042}.get(ex, 0.041)
				K.part(f, K.ell(Vector3(wdt, hgt, 0.010)), ink, c)
				K.part(f, K.ell(Vector3(wdt * 0.74, hgt * 0.72, 0.010)), iris, c + Vector3(0, -hgt * 0.16, 0.003))
				K.part(f, K.ell(Vector3(wdt * 0.34, hgt * 0.40, 0.010)), ink, c + Vector3(0, -hgt * 0.10, 0.0055))
				K.part(f, K.ell(Vector3(0.0125, 0.0155, 0.005)), white, c + Vector3(0.014, hgt * 0.40, 0.013))
				K.part(f, K.ell(Vector3(0.007, 0.008, 0.004)), white, c + Vector3(-0.014, -hgt * 0.42, 0.013))
				# upper lid
				var tilt: float = {"angry": 0.022 * s, "sad": -0.018 * s, "worry": -0.014 * s}.get(ex, 0.004 * s)
				K.part(f, K.loft([c + Vector3(-0.047, hgt * 0.70 - tilt * 0.9, 0.0), c + Vector3(0, hgt * 0.98, 0.007), c + Vector3(0.047, hgt * 0.70 + tilt * 0.9, 0.0)], [0.007, 0.011, 0.007], 8), ink)
		# brows
		var bw: float = float(look.get("brow_w", 0.012))
		var by: float = {"shock": 0.115, "angry": 0.074, "worry": 0.100, "sad": 0.094, "grin": 0.094, "smile": 0.096, "tired": 0.070}.get(ex, 0.086)
		var inn: float = {"angry": -0.030, "worry": 0.026, "sad": 0.030, "shock": 0.006, "tired": 0.006}.get(ex, -0.006)
		var o1: Vector3 = Vector3((ex_x - 0.052) * s, ey + by + inn, z + 0.004)
		var o2: Vector3 = Vector3(ex_x * s, ey + by + 0.010 + inn * 0.2, z + 0.006)
		var o3: Vector3 = Vector3((ex_x + 0.056) * s, ey + by - 0.006 - inn * 0.4, z - 0.010)
		K.part(f, K.loft([o1, o2, o3], [bw * 0.9, bw, bw * 0.55], 8), brow)
		if ex in ["smile", "grin", "worry"]:
			K.part(f, K.ell(Vector3(0.032, 0.016, 0.005)), K.mat(Color(1.0, 0.52, 0.48), {"line": 0.0, "rim": 0.0}), Vector3(0.158 * s, 0.140, z - 0.012), Vector3(0, 18 * s, 0))
	# nose
	K.part(f, K.ell(Vector3(0.014, 0.012, 0.012)), K.mat((look.get("skin", Color("f2c49b")) as Color).darkened(0.12), {"line": 0.0, "rim": 0.0}), Vector3(0, 0.155, z + 0.002))
	# mouth
	var my := 0.098
	var lip := K.mat(Color("7a2f3a"), {"line": 0.0, "rim": 0.0})
	match ex:
		"smile": K.part(f, K.loft([Vector3(-0.048, my + 0.012, z - 0.002), Vector3(0, my - 0.010, z + 0.003), Vector3(0.048, my + 0.012, z - 0.002)], [0.006, 0.008, 0.006], 8), lip)
		"grin", "shock":
			var w: float = 0.058 if ex == "grin" else 0.030
			var hh: float = 0.044 if ex == "grin" else 0.040
			var poly := []
			if ex == "grin":
				for k in 13:
					var a: float = PI + PI * k / 12
					poly.append(Vector2(cos(a) * w, sin(a) * hh + 0.012))
			else:
				for k in 18:
					var a2: float = TAU * k / 18
					poly.append(Vector2(cos(a2) * w, sin(a2) * hh))
			K.part(f, K.plate(poly, 0.012, 0.003), K.mat(Color("5a1c2c"), {"line": 0.0, "rim": 0.0}), Vector3(0, my, z))
			K.part(f, K.ell(Vector3(w * 0.55, hh * 0.32, 0.004)), K.mat(Color("ff7f86"), {"line": 0.0, "rim": 0.0}), Vector3(0, my - hh * 0.55, z + 0.006))
			if ex == "grin":
				K.part(f, K.rbox(Vector3(w * 1.55, 0.013, 0.006), 0.002), white, Vector3(0, my + 0.005, z + 0.005))
		"worry", "sad": K.part(f, K.loft([Vector3(-0.036, my - 0.012, z), Vector3(0, my + 0.006, z + 0.003), Vector3(0.036, my - 0.012, z)], [0.006, 0.008, 0.006], 8), lip)
		"angry": K.part(f, K.loft([Vector3(-0.042, my - 0.010, z), Vector3(-0.01, my + 0.004, z + 0.003), Vector3(0.042, my - 0.002, z)], [0.007, 0.009, 0.007], 8), lip)
		_: K.part(f, K.loft([Vector3(-0.034, my, z), Vector3(0, my - 0.002, z + 0.003), Vector3(0.034, my + 0.003, z)], [0.006, 0.007, 0.006], 8), lip)

## a lock of hair: from a point of the head (az: 0 = front, 90 = his left; pol from the top) to a tip offset
static func lock(h: Node3D, m: Material, az: float, pol: float, tip: Vector3, w: float, bulge := 0.05, fl := 0.62) -> void:
	var a := deg_to_rad(az)
	var p := deg_to_rad(pol)
	var d := Vector3(sin(p) * sin(a), cos(p), sin(p) * cos(a))
	var c := Vector3(0, 0.255, 0) + Vector3(d.x * 0.245, d.y * 0.25, d.z * 0.23)
	var mid: Vector3 = c + tip * 0.5 + d * bulge
	K.part(h, K.loft([c - d * 0.03, c + tip * 0.18 + d * bulge * 0.7, mid + tip * 0.10, c + tip], [Vector2(w * 0.75, w * fl * 0.8), Vector2(w, w * fl), Vector2(w * 0.62, w * fl * 0.62), Vector2(0.004, 0.003)], 8, d, 4), m)

static func hair(h: Node3D, look: Dictionary) -> void:
	var col: Color = look.get("hair_col", Color("2a2230"))
	var m := K.mat(col, {"shade": Color(0.62, 0.55, 0.85), "rim": 0.55, "rim_col": look.get("hair_rim", Color(0.65, 0.7, 1.0)), "gloss": 0.10})
	var c0 := Vector3(0, 0.255, -0.004)
	var HS := Vector3(0.50 * float(look.get("jaw", 1.0)), 0.49, 0.46)
	match str(look.get("hair", "messy")):
		"messy":
			K.part(h, K.cap(HS, 0.215, 0.022, 52, 84, 112), m, c0)
			for q in [[-34, 46, Vector3(-0.09, -0.135, 0.075), 0.062], [-12, 42, Vector3(-0.055, -0.150, 0.080), 0.066], [12, 42, Vector3(-0.030, -0.140, 0.085), 0.062], [34, 46, Vector3(0.055, -0.150, 0.070), 0.066], [54, 56, Vector3(0.060, -0.165, 0.045), 0.058], [-56, 56, Vector3(-0.055, -0.165, 0.045), 0.058]]:
				lock(h, m, q[0], q[1], q[2], q[3], 0.045)
			for q in [[8, 16, Vector3(0.115, 0.120, 0.050), 0.090], [-60, 20, Vector3(-0.030, 0.150, 0.040), 0.088], [110, 28, Vector3(0.165, 0.060, -0.030), 0.092], [-110, 32, Vector3(-0.110, 0.095, -0.050), 0.092], [165, 30, Vector3(0.070, 0.105, -0.120), 0.095], [-150, 42, Vector3(-0.080, 0.040, -0.140), 0.095],
				[180, 52, Vector3(0.03, 0.010, -0.155), 0.100], [92, 58, Vector3(0.115, -0.035, -0.020), 0.082], [-92, 58, Vector3(-0.115, -0.045, -0.020), 0.082], [150, 78, Vector3(0.05, -0.105, -0.085), 0.085], [-150, 78, Vector3(-0.05, -0.105, -0.085), 0.085], [180, 92, Vector3(0, -0.12, -0.06), 0.088]]:
				lock(h, m, q[0], q[1], q[2], q[3], 0.040)
		"buzz":
			K.part(h, K.cap(HS, 0.215, 0.013, 57, 82, 110), m, c0)
		"bangs":
			K.part(h, K.cap(HS, 0.215, 0.024, 54, 100, 122), m, c0)
			for q in [[-40, 44, Vector3(0.015, -0.205, 0.078), 0.074], [-20, 40, Vector3(0.030, -0.225, 0.086), 0.076], [2, 38, Vector3(0.040, -0.205, 0.088), 0.074], [24, 40, Vector3(0.050, -0.165, 0.080), 0.070], [44, 46, Vector3(0.050, -0.155, 0.060), 0.064], [66, 64, Vector3(0.022, -0.205, 0.034), 0.060], [-66, 64, Vector3(-0.022, -0.225, 0.034), 0.062],
				[10, 8, Vector3(-0.04, 0.075, 0.04), 0.050], [118, 86, Vector3(0.03, -0.125, -0.03), 0.066], [-118, 86, Vector3(-0.03, -0.125, -0.03), 0.066], [180, 90, Vector3(0, -0.125, -0.035), 0.080], [150, 88, Vector3(0.02, -0.125, -0.035), 0.070], [-150, 88, Vector3(-0.02, -0.125, -0.035), 0.070]]:
				lock(h, m, q[0], q[1], q[2], q[3], 0.040)
		"bald":
			for s in [-1.0, 1.0]:
				for q in [[86, 74, Vector3(0.028, -0.085, -0.01), 0.056], [108, 72, Vector3(0.030, -0.095, -0.02), 0.062], [132, 74, Vector3(0.018, -0.10, -0.03), 0.066], [158, 78, Vector3(0.006, -0.095, -0.03), 0.066]]:
					lock(h, m, q[0] * s, q[1], Vector3(q[2].x * s, q[2].y, q[2].z), q[3], 0.022, 0.5)
		"ponytail":
			K.part(h, K.cap(HS, 0.215, 0.020, 50, 90, 112), m, c0)
			for q in [[-30, 44, Vector3(-0.075, -0.170, 0.070), 0.064], [-6, 40, Vector3(-0.070, -0.150, 0.082), 0.062], [22, 42, Vector3(0.080, -0.165, 0.072), 0.066], [56, 60, Vector3(0.030, -0.285, 0.030), 0.050], [-56, 60, Vector3(-0.030, -0.285, 0.030), 0.050]]:
				lock(h, m, q[0], q[1], q[2], q[3], 0.035)
			K.part(h, K.torus(0.045, 0.020, 18, 8), K.mat(look.get("accent", Color("ffffff"))), Vector3(0, 0.415, -0.225), Vector3(60, 0, 0))
			K.part(h, K.loft([Vector3(0, 0.40, -0.20), Vector3(0, 0.44, -0.33), Vector3(0.03, 0.25, -0.43), Vector3(0.05, 0.02, -0.40), Vector3(0.02, -0.16, -0.36)], [0.045, 0.085, 0.092, 0.066, 0.006], 10, Vector3(0, 0, -1), 5), m)
		"bob":
			K.part(h, K.cap(HS, 0.215, 0.026, 52, 104, 126), m, c0)
			for q in [[-32, 44, Vector3(-0.060, -0.165, 0.074), 0.070], [-8, 40, Vector3(-0.030, -0.165, 0.086), 0.072], [18, 40, Vector3(0.050, -0.165, 0.082), 0.072], [42, 46, Vector3(0.070, -0.170, 0.060), 0.066],
				[72, 66, Vector3(0.050, -0.270, 0.055), 0.078], [-72, 66, Vector3(-0.050, -0.270, 0.055), 0.078], [104, 78, Vector3(0.055, -0.235, 0.000), 0.088], [-104, 78, Vector3(-0.055, -0.235, 0.000), 0.088],
				[138, 82, Vector3(0.030, -0.235, -0.030), 0.092], [-138, 82, Vector3(-0.030, -0.235, -0.030), 0.092], [180, 84, Vector3(0, -0.24, -0.035), 0.098]]:
				lock(h, m, q[0], q[1], q[2], q[3], 0.045)
		"long":
			K.part(h, K.cap(HS, 0.215, 0.024, 50, 98, 124), m, c0)
			for q in [[-30, 42, Vector3(-0.085, -0.180, 0.070), 0.068], [-4, 40, Vector3(-0.060, -0.150, 0.084), 0.066], [26, 42, Vector3(0.085, -0.180, 0.070), 0.070]]:
				lock(h, m, q[0], q[1], q[2], q[3], 0.040)
			for s in [-1.0, 1.0]:
				K.part(h, K.loft([Vector3(0.215 * s, 0.30, 0.06), Vector3(0.275 * s, 0.12, 0.08), Vector3(0.250 * s, -0.08, 0.10), Vector3(0.275 * s, -0.27, 0.09)], [0.060, 0.066, 0.056, 0.006], 10, Vector3(0, 0, 1), 5), m)
			K.part(h, K.loft([Vector3(0, 0.36, -0.20), Vector3(0, 0.12, -0.285), Vector3(0.02, -0.16, -0.25), Vector3(-0.01, -0.40, -0.24)], [Vector2(0.20, 0.08), Vector2(0.235, 0.085), Vector2(0.205, 0.065), Vector2(0.05, 0.015)], 12, Vector3(0, 0, 1), 5), m)
		"bun":
			K.part(h, K.cap(HS, 0.215, 0.022, 48, 96, 118), m, c0)
			for q in [[-26, 40, Vector3(-0.10, -0.12, 0.07), 0.066], [20, 40, Vector3(0.11, -0.13, 0.07), 0.068]]:
				lock(h, m, q[0], q[1], q[2], q[3], 0.035)
			K.part(h, K.ell(Vector3(0.125, 0.115, 0.115)), m, Vector3(0, 0.545, -0.11))
			K.part(h, K.torus(0.075, 0.020, 18, 8), K.mat(look.get("accent", Color("ffffff"))), Vector3(0, 0.475, -0.085), Vector3(-34, 0, 0))
		"spiky":
			K.part(h, K.cap(HS, 0.215, 0.022, 50, 84, 112), m, c0)
			for q in [[-34, 40, Vector3(-0.09, -0.10, 0.09), 0.066], [4, 38, Vector3(0.03, -0.10, 0.10), 0.066], [36, 40, Vector3(0.10, -0.10, 0.08), 0.066], [0, 12, Vector3(0.0, 0.20, 0.05), 0.085], [50, 24, Vector3(0.12, 0.17, 0.02), 0.085], [-50, 24, Vector3(-0.12, 0.17, 0.02), 0.085],
				[100, 42, Vector3(0.18, 0.09, -0.03), 0.085], [-100, 42, Vector3(-0.18, 0.09, -0.03), 0.085], [150, 38, Vector3(0.08, 0.14, -0.15), 0.090], [-150, 38, Vector3(-0.08, 0.14, -0.15), 0.090], [180, 66, Vector3(0, 0.02, -0.20), 0.095]]:
				lock(h, m, q[0], q[1], q[2], q[3], 0.030)
		"slick":
			K.part(h, K.cap(HS, 0.215, 0.022, 44, 82, 112), m, c0)
			for q in [[-24, 30, Vector3(-0.05, 0.075, -0.13), 0.078], [0, 28, Vector3(0.0, 0.085, -0.145), 0.082], [24, 30, Vector3(0.05, 0.075, -0.13), 0.078], [60, 46, Vector3(0.05, 0.02, -0.16), 0.070], [-60, 46, Vector3(-0.05, 0.02, -0.16), 0.070], [180, 62, Vector3(0, -0.08, -0.07), 0.085]]:
				lock(h, m, q[0], q[1], q[2], q[3], 0.030)

# ============================================================ cast
const BLACK := Color("2b2440")
static func ash(expr := "calm", o := {}) -> Node3D:
	return make({"skin": Color("f3c39a"), "hair": "messy", "hair_col": Color("3b2f4d"), "hair_rim": Color("ff9a55"), "eye": Color("8a4a22"), "top": "hoodie", "top_col": Color("2c3157"), "accent": Color("ff8a3c"), "band": Color("e2572e"), "pants": Color("23213a"),
		"build": 0.98, "tall": 1.02, "expr": expr}.merged(o, true))
static func bear(expr := "smile", o := {}) -> Node3D:
	return make({"skin": Color("dfa27a"), "hair": "buzz", "hair_col": Color("33291f"), "eye": Color("4a2f1c"), "top": "jersey", "top_col": Color("c79a4f"), "accent": Color("f6e7c1"), "pants": Color("45405c"), "short": true, "build": 1.42, "tall": 1.10, "jaw": 1.10, "head": 1.05, "brow_w": 0.018, "expr": expr}.merged(o, true))
static func fish(expr := "worry", o := {}) -> Node3D:
	return make({"skin": Color("f8d6bd"), "hair": "bangs", "hair_col": Color("6b4a3a"), "hair_rim": Color("9fd8ff"), "eye": Color("3f6f9c"), "top": "hoodie", "top_col": Color("8cc7ea"), "accent": Color("ffffff"), "headset": Color("eef6ff"), "pants": Color("3a4468"), "build": 0.82, "tall": 0.92, "head": 0.98, "expr": expr}.merged(o, true))
static func zhou(expr := "calm", o := {}) -> Node3D:
	return make({"skin": Color("e3ac86"), "hair": "bald", "hair_col": Color("b9b4c4"), "brow_col": Color("8d8798"), "eye": Color("3c2a22"), "top": "vest", "top_col": Color("e7dfd0"), "vest": Color("7a5a3e"), "accent": Color("c9a86a"), "glasses": Color("f4f1ff"), "pants": Color("4a3f3a"), "build": 1.14, "tall": 0.98, "brow_w": 0.017, "expr": expr}.merged(o, true))
static func rin(expr := "calm", o := {}) -> Node3D:
	return make({"skin": Color("f6cfb4"), "hair": "ponytail", "hair_col": Color("262338"), "hair_rim": Color("dfe6ff"), "eye": Color("6a7a9a"), "top": "jacket", "top_col": Color("e6e8f2"), "accent": Color("3a4a86"), "inner": Color("3a4a86"), "earring": Color("e8f0ff"), "pants": Color("2c3050"), "build": 0.88, "tall": 1.0, "expr": expr}.merged(o, true))
static func zero(expr := "calm", o := {}) -> Node3D:
	return make({"skin": Color("f1c8a6"), "hair": "slick", "hair_col": Color("d8b46a"), "hair_rim": Color("fff0c0"), "eye": Color("2f78b8"), "top": "jacket", "top_col": Color("57b6f0"), "accent": Color("ffffff"), "inner": Color("16223f"), "glasses": Color("e6bf5a"), "pants": Color("1d2745"), "build": 0.98, "tall": 1.08, "expr": expr}.merged(o, true))
