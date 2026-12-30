extends RefCounted
## cut-scene pictures art/m3/cg_*.png, the base room art/m3/base_spark.png with its upgrade layers, the wallpaper
const K := preload("res://toy/kit.gd")
const S := preload("res://toy/stage.gd")
const Cafe := preload("res://toy/cafe.gd")
const Sets := preload("res://toy/sets.gd")
const Pr := preload("res://toy/props.gd")
const W := 1280
const H := 720
const CG := ["cafe_night", "empty_cafe", "bbq", "breakfast", "campus_club", "campus_night", "campus_stage", "city_stage", "rooftop", "trophy_tv"]

func jobs() -> Array:
	var out := []
	for c in CG:
		out.append({"name": "cg_" + c, "w": W, "h": H, "ss": 1, "line": 1.5, "fn": build.bind(c)})
	out.append({"name": "base_spark", "w": W, "h": H, "ss": 1, "line": 1.5, "fn": build.bind("base")})
	for r in ["gym", "lounge", "data", "studio"]:
		for l in 3:
			out.append({"name": "base_%s%d" % [r, l + 1], "w": W, "h": H, "ss": 1, "line": 1.5, "fn": layer.bind(r, l + 1)})
	out.append({"name": "wallpaper", "w": W, "h": H, "ss": 1, "line": 1.5, "fn": wall})
	out.append({"name": "wallpaper_phone", "w": W, "h": H, "ss": 1, "line": 1.5, "fn": wall.bind(true)})
	out.append({"name": "menu_bg", "w": 1600, "h": 900, "ss": 1, "line": 1.8, "fn": menu})
	return out

static func cafe_light(w: Node3D, alpha := false) -> void:
	S.env(w, Color("1a1440"), Color("a79af0"), 0.66, {"glow": 0.55 if not alpha else 0.0, "ssao": not alpha, "sat": 1.08, "con": 1.04, "alpha": alpha})
	S.sun(w, Vector3(-40, 24, 0), Color("ffe2c4"), 0.95)
	S.omni(w, Vector3(-0.78, 2.05, -1.55), Color("ff8a4a"), 2.4, 3.6)
	S.omni(w, Vector3(2.55, 1.95, 0.35), Color("ffc070"), 1.9, 3.0)
	for i in 4:
		S.omni(w, Vector3(-2.50 + i * 1.15, 1.15, -1.45), Color("6fb8ff"), 1.5, 1.7)
	S.omni(w, Vector3(3.0, 1.2, -1.1), Color("a8e4ff"), 1.3, 2.0)

static func base_cam(w: Node3D) -> void:
	S.cam(w, Vector3(0.25, 1.78, 4.9), Vector3(0.25, 1.18, -0.8), 34)

func build(w: Node3D, _sv, c: String) -> void:
	match c:
		"base", "cafe_night":
			Cafe.room(w)
			cafe_light(w)
			for i in 4:
				Cafe.chair(w, Vector3(-2.42 + i * 1.15, 0, -0.90), 180 + [14, -10, 22, -16][i], Color(["e2572e", "4aa8e0", "e2572e", "4aa8e0"][i]))
			if c == "base":
				desk(w)
				base_cam(w)
			else:
				S.cam(w, Vector3(2.9, 1.62, 3.3), Vector3(-0.72, 0.92, -1.3), 40)
		"empty_cafe":
			Cafe.room(w, {"night": true, "dead": true})
			S.env(w, Color("0a0a24"), Color("6a70c8"), 0.46, {"glow": 0.5, "sat": 0.86, "con": 1.04})
			S.sun(w, Vector3(-26, 98, 0), Color("a0b0ff"), 0.75)
			S.omni(w, Vector3(-2.6, 1.9, -0.4), Color("8a96ff"), 1.8, 3.4)
			for i in 4:
				Cafe.chair(w, Vector3(-2.42 + i * 1.15, 0, -0.95), 180 + [40, -10, 75, -30][i], Color(["7a4a5a", "4a6a8a", "7a4a5a", "4a6a8a"][i]))
			for q in [[0.9, 0.35, 0.55], [1.5, 0.28, 0.75], [1.1, 0.28, 1.15]]:
				Sets.box(w, Vector3(float(q[1]) * 1.9, float(q[1]) * 1.5, float(q[1]) * 1.7), "a88058", Vector3(q[0], float(q[1]) * 0.75, q[2]), Vector3(0, 20 * float(q[0]), 0))
			var pp := K.pivot(w, Vector3(0.10, 1.30, -1.70), Vector3(0, 0, -3))
			Sets.box(pp, Vector3(0.95, 0.62, 0.012), "fbfaff", Vector3(0, 0, 0.1), Vector3.ZERO, 0.004)
			Cafe.text(pp, "停业通知", 0.18, Sets.m("c23a4a", {"line": 0.0}), Vector3(0, 0.17, 0.11), Vector3.ZERO, 0.006)
			for i in 3:
				Sets.box(pp, Vector3(0.70 - i * 0.14, 0.03, 0.006), "8a86a8", Vector3(-0.07 * i, 0.0 - i * 0.10, 0.11), Vector3.ZERO, 0.002, {"line": 0.0})
			S.cam(w, Vector3(1.5, 1.62, 3.7), Vector3(-0.42, 0.92, -1.3), 38)
		"bbq":
			Sets.bbq(w)
			S.env(w, Color("26235c"), Color("a08ae0"), 0.62, {"glow": 0.6, "sat": 1.08})
			S.sun(w, Vector3(-38, -24, 0), Color("ffd8b0"), 0.75)
			S.omni(w, Vector3(-0.2, 1.3, -0.7), Color("ff8a3c"), 3.2, 4.0)
			for x in [-3.0, 0.0, 3.0]:
				S.omni(w, Vector3(x, 2.6, 0.9), Color("ff9a5a"), 1.8, 3.6)
			S.cam(w, Vector3(0.6, 1.85, 6.2), Vector3(0.05, 1.32, -1.0), 40)
		"breakfast":
			Sets.breakfast(w)
			S.env(w, Color("ffc890"), Color("e8c8f0"), 0.70, {"glow": 0.4, "sat": 1.05, "curve": 1.3})
			S.sun(w, Vector3(-32, -34, 0), Color("ffe0b0"), 1.30)
			S.cam(w, Vector3(0.4, 1.95, 5.6), Vector3(-0.1, 1.45, -1.2), 42)
		"campus_club":
			Sets.club(w)
			S.env(w, Color("a8b8dc"), Color("c8c0f0"), 0.68, {"glow": 0.35, "sat": 1.06, "curve": 1.35})
			S.sun(w, Vector3(-44, -28, 0), Color("fff0d8"), 1.15)
			S.cam(w, Vector3(0.9, 1.95, 5.0), Vector3(0.05, 1.22, -1.4), 40)
		"campus_night":
			Sets.campus_night(w)
			S.env(w, Color("23255e"), Color("7a80e0"), 0.62, {"glow": 0.65, "sat": 1.08})
			S.sun(w, Vector3(-36, 40, 0), Color("a8b8ff"), 0.65)
			S.cam(w, Vector3(0.0, 1.7, 7.4), Vector3(-0.1, 1.62, -1.0), 40)
		"campus_stage", "city_stage":
			var big: bool = c == "city_stage"
			Sets.stage_set(w, big)
			Sets.crowd(w, 3, 12, Vector3(0, -0.80, 1.35), Vector2(0.72, 0.85), ["62d2ff", "ffd76a"] if not big else ["62d2ff", "ff6fb0", "ffd76a", "ff9f43"], 9, 0.10)
			S.env(w, Color("231c4a"), Color("a090f0"), 0.60 if big else 0.72, {"glow": 0.7, "sat": 1.10})
			S.sun(w, Vector3(-48, 14, 0), Color("fff0d8"), 0.85)
			S.omni(w, Vector3(-2.6, 2.6, -0.6), Color("62d2ff"), 2.4 if big else 1.2, 4.5)
			S.omni(w, Vector3(2.6, 2.6, -0.6), Color("ff7f9a"), 2.4 if big else 1.2, 4.5)
			S.cam(w, Vector3(0, 2.0, 7.2), Vector3(0, 1.42, -2.0), 41)
		"rooftop":
			Sets.rooftop(w)
			S.env(w, Color("33246e"), Color("9a80e8"), 0.62, {"glow": 0.6, "sat": 1.08})
			S.sun(w, Vector3(-30, -150, 0), Color("c0c8ff"), 0.55, false)
			S.sun(w, Vector3(-44, 30, 0), Color("ffd8c0"), 0.55)
			for x in [-3.6, 0.0, 3.6]:
				S.omni(w, Vector3(x, 2.3, -1.5), Color("ffb870"), 2.0, 3.6)
			S.cam(w, Vector3(0.2, 1.75, 5.4), Vector3(0.0, 1.62, -2.6), 44)
		"trophy_tv":
			Sets.lounge_tv(w)
			S.env(w, Color("0f0c24"), Color("6a60b0"), 0.44, {"glow": 0.7, "sat": 1.05})
			S.sun(w, Vector3(-30, 26, 0), Color("c8c0ff"), 0.42)
			S.omni(w, Vector3(0, 1.5, -0.8), Color("6fa0ff"), 3.4, 4.6)
			S.cam(w, Vector3(0.12, 1.52, 3.6), Vector3(0.0, 1.10, -1.6), 40)

## the player's own desk in front of the camera; the monitor and the phone are the two hotspots of the room
static func desk(w: Node3D) -> void:
	var d := K.pivot(w, Vector3(0.0, 0, 1.55))
	Sets.box(d, Vector3(3.0, 0.09, 0.95), "c08458", Vector3(0.18, 0.70, 0))
	Sets.box(d, Vector3(2.9, 0.62, 0.06), "8a5842", Vector3(0.18, 0.36, 0.38))
	for x in [-1.2, 1.55]:
		Sets.box(d, Vector3(0.10, 0.68, 0.85), "8a5842", Vector3(x, 0.34, 0))
	var mo := K.pivot(d, Vector3(-0.05, 0.745, -0.18))
	Sets.box(mo, Vector3(0.40, 0.03, 0.24), "2a2547", Vector3(0, 0.015, 0), Vector3.ZERO, 0.012)
	Sets.box(mo, Vector3(0.07, 0.16, 0.05), "2a2547", Vector3(0, 0.09, -0.03), Vector3.ZERO, 0.02)
	Sets.box(mo, Vector3(1.02, 0.60, 0.06), "2a2547", Vector3(0, 0.43, 0), Vector3.ZERO, 0.03)
	Cafe.ui_screen(mo, Vector2(0.94, 0.52), Vector3(0, 0.43, 0.034), 3)
	Sets.box(d, Vector3(0.62, 0.035, 0.20), "37305a", Vector3(-0.05, 0.76, 0.24), Vector3.ZERO, 0.012)
	for r in 3:
		for c in 12:
			K.part(d, K.rbox(Vector3(0.040, 0.016, 0.044), 0.007, 2), K.glow(Color.from_hsv(fmod(0.06 + c * 0.012, 1.0), 0.50, 1.0), 1.0), Vector3(-0.31 + c * 0.0475, 0.782, 0.186 + r * 0.054))
	Sets.box(d, Vector3(0.30, 0.012, 0.26), "4a3f9a", Vector3(0.52, 0.752, 0.22), Vector3.ZERO, 0.005)
	K.part(d, K.ell(Vector3(0.042, 0.028, 0.066)), K.mat(Color("ece6ff"), {"line": 0.6}), Vector3(0.50, 0.775, 0.21))
	# the phone on a little stand
	var ph := K.pivot(d, Vector3(0.86, 0.745, 0.12), Vector3(-16, -14, 0))
	Sets.box(ph, Vector3(0.17, 0.32, 0.028), "f6f2ff", Vector3(0, 0.18, 0), Vector3.ZERO, 0.013)
	Sets.box(ph, Vector3(0.145, 0.28, 0.008), K.glow(Color("4a6ae0"), 1.1), Vector3(0, 0.18, 0.014), Vector3.ZERO, 0.003)
	for i in 4:
		Sets.box(ph, Vector3(0.045, 0.045, 0.006), K.glow(Color(["ff9f43", "6fe39a", "ff6f7e", "ffd76a"][i]), 1.1), Vector3(-0.034 + 0.068 * (i % 2), 0.22 - 0.07 * (i / 2), 0.020), Vector3.ZERO, 0.002)
	Sets.box(ph, Vector3(0.12, 0.03, 0.10), "ff9f43", Vector3(0, 0.02, 0.02), Vector3.ZERO, 0.012)
	Cafe.cola(d, Vector3(-0.78, 0.745, 0.10), Color("e2483a"))
	Cafe.noodles(d, Vector3(-1.02, 0.745, 0.02))
	var nb: Node3D = Pr.make("notebook", "ff8f5e", "ffd76a")
	nb.scale = Vector3.ONE * 0.17
	nb.position = Vector3(1.28, 0.775, 0.14)
	nb.rotation_degrees = Vector3(-88, 0, 18)
	d.add_child(nb)

## the room with one upgrade in it; tools/render_art.sh keeps only the pixels that differ from the empty room, so what
## stands in front (the desk, the counter) and the shadows are right
func layer(w: Node3D, _sv, r: String, l: int) -> void:
	build(w, null, "base")
	match r:
		"gym":        # more and better machines on the left
			for i in l:
				var q := K.pivot(w, Vector3(-1.86, 0, 0.42), Vector3(0, 26, 0))
				if i == 0:
					Sets.box(q, Vector3(0.95, 0.07, 0.50), "5a4aa8", Vector3(0, 0.70, 0))
					for x in [-0.4, 0.4]:
						Sets.box(q, Vector3(0.07, 0.68, 0.44), "4a3f8a", Vector3(x, 0.34, 0))
					Sets.box(q, Vector3(0.86, 0.50, 0.05), "2a2547", Vector3(0, 1.10, -0.08), Vector3.ZERO, 0.025)
					Cafe.ui_screen(q, Vector2(0.79, 0.43), Vector3(0, 1.10, -0.05), 0)
					Sets.box(q, Vector3(0.05, 0.12, 0.05), "2a2547", Vector3(0, 0.80, -0.08))
				elif i == 1:
					Sets.box(q, Vector3(0.24, 0.52, 0.42), "2a2547", Vector3(0.62, 0.28, 0.0))
					for k in 2:
						K.part(q, K.torus(0.08, 0.012, 24, 6), K.glow(Color("ff9f43"), 1.7), Vector3(0.62, 0.18 + 0.20 * k, 0.215), Vector3(90, 0, 0))
					Sets.box(q, Vector3(0.44, 0.03, 0.15), "f6f2ff", Vector3(0, 0.75, 0.13), Vector3.ZERO, 0.01)
				else:
					Sets.box(q, Vector3(0.52, 0.34, 0.05), "2a2547", Vector3(0.0, 1.56, -0.10), Vector3(6, 0, 0), 0.02)
					Cafe.ui_screen(q, Vector2(0.46, 0.28), Vector3(0.0, 1.557, -0.065), 2)
					Sets.box(q, Vector3(0.98, 0.03, 0.03), K.glow(Color("62d2ff"), 1.9), Vector3(0, 0.66, 0.26), Vector3.ZERO, 0.01)
		"lounge":     # the sofa corner on the right, in front of the counter
			var q := K.pivot(w, Vector3(2.12, 0, 0.92), Vector3(0, -22, 0))
			var s: Node3D = Pr.make("sofa", "e8703f" if l < 3 else "7a5ae8", "ffd76a")
			s.scale = Vector3.ONE * 0.52
			s.position = Vector3(0, 0.37, 0)
			q.add_child(s)
			var cf := K.pivot(w, Vector3(2.62, 0.825, -0.08), Vector3(0, -12, 0))      # a coffee machine on the counter
			Sets.box(cf, Vector3(0.34, 0.40, 0.28), "c23a4a" if l < 3 else "f6f2ff", Vector3(0, 0.20, 0), Vector3.ZERO, 0.05)
			Sets.box(cf, Vector3(0.22, 0.17, 0.05), "2a2547", Vector3(0, 0.15, 0.13), Vector3.ZERO, 0.02)
			K.part(cf, K.lathe([Vector2(0, 0.09), Vector2(0.045, 0.09), Vector2(0.036, 0), Vector2(0, 0)], 14), Sets.m("fffaf0"), Vector3(0, 0.07, 0.17))
			for k in 3:
				K.part(cf, K.ell(Vector3(0.018, 0.018, 0.012)), K.glow(Color(["6fe39a", "ffd76a", "62d2ff"][k]), 1.7), Vector3(-0.07 + k * 0.07, 0.31, 0.142))
			if l >= 2:
				K.part(q, K.lathe([Vector2(0, 0.42), Vector2(0.14, 0.42), Vector2(0.10, 0.16), Vector2(0, 0.16)], 16), Sets.m("f4f0ff"), Vector3(-0.62, -0.16, 0.10))
				for i in 6:
					var a: float = TAU * i / 6
					K.part(q, K.loft([Vector3(-0.62, 0.22, 0.10), Vector3(-0.62 + cos(a) * 0.12, 0.52, 0.10 + sin(a) * 0.12), Vector3(-0.62 + cos(a) * 0.25, 0.62, 0.10 + sin(a) * 0.25)], [Vector2(0.02, 0.012), Vector2(0.06, 0.015), Vector2(0.006, 0.006)], 7, Vector3.UP, 4), Sets.m("4aa86a"))
			if l >= 3:
				post_lamp(q, Vector3(0.66, 0, -0.10))
		"data":       # server racks against the left wall by the window
			for i in l:
				var q := K.pivot(w, Vector3(1.80 + i * 0.47, 0, -1.98), Vector3(0, 0, 0))
				Sets.box(q, Vector3(0.44, 1.62, 0.40), "37305a", Vector3(0, 0.81, 0))
				for k in 8:
					Sets.box(q, Vector3(0.36, 0.13, 0.03), "5d4a8c", Vector3(0, 0.20 + k * 0.18, 0.20), Vector3.ZERO, 0.01)
					K.part(q, K.ell(Vector3(0.018, 0.018, 0.012)), K.glow(Color("6fe39a") if k % 2 == 0 else Color("62d2ff"), 1.9), Vector3(0.13, 0.20 + k * 0.18, 0.222))
					K.part(q, K.ell(Vector3(0.018, 0.018, 0.012)), K.glow(Color("ffd76a"), 1.9), Vector3(0.08, 0.20 + k * 0.18, 0.222))
		"studio":     # ring light, microphone and backdrop at the right
			var q := K.pivot(w, Vector3(-1.02, 0, 0.62), Vector3(0, 10, 0))
			K.part(q, K.torus(0.20, 0.032, 32, 8), K.glow(Color("fff0e0"), 1.6), Vector3(0, 1.52, 0), Vector3(90, 0, 0))
			Sets.post(q, Vector3(0, 1.30, 0), Vector3(0, 0.05, 0), 0.02, "2a2547")
			for k in 3:
				var a: float = TAU * k / 3 + 0.5
				Sets.post(q, Vector3(0, 0.25, 0), Vector3(cos(a) * 0.26, 0.0, sin(a) * 0.26), 0.016, "2a2547")
			if l >= 2:
				var mi: Node3D = Pr.make("mic", "ff6fb0", "f6f2ff")
				mi.scale = Vector3.ONE * 0.18
				mi.position = Vector3(-0.10, 0.92, 0.72)
				q.add_child(mi)
				Sets.box(q, Vector3(0.42, 0.24, 0.10), "2a2547", Vector3(0.0, 1.52, 0.04), Vector3.ZERO, 0.03)
				K.part(q, K.ell(Vector3(0.07, 0.07, 0.05)), K.glow(Color("8fd8ff"), 1.2), Vector3(0.0, 1.52, 0.10))
			if l >= 3:
				var on := K.pivot(q, Vector3(0.0, 1.20, 0.10))
				Sets.box(on, Vector3(0.66, 0.24, 0.05), "2a2547", Vector3.ZERO, Vector3.ZERO, 0.03)
				Cafe.text(on, "直播中", 0.17, K.glow(Color("ff5a6e"), 1.8), Vector3(0, 0, 0.03), Vector3.ZERO, 0.01)

static func post_lamp(q: Node3D, p: Vector3) -> void:
	Sets.post(q, p, p + Vector3(0, 1.15, 0), 0.02, "8a5842")
	K.part(q, K.lathe([Vector2(0.10, 0.12), Vector2(0.20, -0.10)], 18), K.glow(Color("ffe0a0"), 1.5), p + Vector3(0, 1.2, 0))
	K.part(q, K.lathe([Vector2(0, 0.03), Vector2(0.14, 0.02), Vector2(0.14, 0), Vector2(0, 0)], 18), Sets.m("8a5842"), p)

## the desktop: the things stand between the icons on the left and the two widgets on the right (x 210 .. 630 of 1280).
## plain = the phone: only the sky and the town, its icons and widgets are everywhere
func wall(w: Node3D, _sv, plain := false) -> void:
	S.env(w, Color("2f2a78"), Color("b0a6f0"), 0.74, {"glow": 0.5, "ssao": false, "sat": 1.06, "curve": 1.35})
	S.sun(w, Vector3(-40, 32, 0), Color("fff0da"), 1.1)
	Sets.box(w, Vector3(40, 24, 0.1), K.glow(Color("3a3490"), 1.0), Vector3(0, 0, -9), Vector3.ZERO, 0.01)
	for i in 5:
		K.part(w, K.ell(Vector3(7.5 - i * 1.3, 5.0 - i * 0.85, 0.02), 40, 20), K.glow(Color("3a3490").lerp(Color("6a50c8"), (i + 1) / 5.0), 1.0), Vector3(0.0 if plain else -3.6, 0.6, -8.8 + i * 0.1))
	if not plain:                          # words of the lock screen stand in this sky
		Sets.stars(w, -8, 60, Vector2(9, 9), -4.0, 12)
	Sets.skyline(w, -7.2, -11, 11, 1.4, 3.6, "2a2468", ["ffc86b", "7fd6ff", "ff8fc0"] if not plain else ["4a4290", "443c88", "50489a"], 31, -5.4, 0.7)
	for q in [["cup", "ffc83a", "ff9f43", Vector3(-2.27, 0.75, -3.0), 1.30, Vector3(6, 14, 4)], ["swords", "62d2ff", "ff6f7e", Vector3(-4.25, 2.75, -4.6), 0.72, Vector3(0, 12, -10)], ["crystal", "9a7bff", "c9b0ff", Vector3(-0.75, 2.75, -4.8), 0.62, Vector3(0, 0, 14)],
			["shield_star", "4aa8ff", "e8faff", Vector3(-0.72, -0.75, -4.4), 0.62, Vector3(0, -20, -8)], ["heart", "ff6f7e", "ffffff", Vector3(-4.15, -0.65, -4.2), 0.48, Vector3(0, 16, 10)]] if not plain else []:
		var n: Node3D = Pr.make(str(q[0]), q[1], q[2])
		var h := K.pivot(w, q[3], q[5])
		h.scale = Vector3.ONE * float(q[4])
		h.add_child(n)
	S.cam(w, Vector3(0, 0, 7.0), Vector3(0, 0, 0), 40)

## the main menu picture: the cafe at night with the first line-up of the story in front of it
func menu(w: Node3D, _sv) -> void:
	const Cast3 := preload("res://toy/cast.gd")
	Cafe.room(w, {"menu": true})
	cafe_light(w)
	for i in 4:
		Cafe.chair(w, Vector3(-2.42 + i * 1.15, 0, -0.95), 180 + [14, -10, 22, -16][i], Color(["e2572e", "4aa8e0", "e2572e", "4aa8e0"][i]))
	for q in [["hero_pc", Vector3(1.02, 0, 0.95), -8, "smile", [[Vector3(0.10, -0.13, 0.03), Vector3(0.02, -0.20, 0.13)], [Vector3(-0.10, -0.10, 0.05), Vector3(-0.05, 0.06, 0.20)]]],
			["bear", Vector3(1.68, 0, 0.78), -14, "grin", [[Vector3(0.12, -0.12, 0.05), Vector3(0.02, -0.02, 0.24)], [Vector3(-0.15, -0.08, 0.02), Vector3(-0.30, -0.02, 0.10)]]],
			["fish", Vector3(0.40, 0, 0.72), 6, "smile", [[Vector3(0.07, -0.13, 0.05), Vector3(-0.04, -0.12, 0.19)], [Vector3(-0.07, -0.13, 0.05), Vector3(0.04, -0.12, 0.19)]]]]:
		var n: Node3D = Cast3.make(str(q[0]), {"expr": q[3], "arms": q[4], "head_rot": Vector3(-2, 0, 3)})
		n.position = q[1]
		n.rotation_degrees.y = float(q[2])
		w.add_child(n)
	S.omni(w, Vector3(1.2, 1.9, 2.6), Color("ffd8b0"), 1.6, 3.2)
	S.cam(w, Vector3(-0.05, 1.50, 5.2), Vector3(-0.15, 0.98, -0.6), 34)
