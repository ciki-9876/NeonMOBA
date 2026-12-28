extends SceneTree
## How loud is every skill of the new look? Plays each one alone on an empty court with nobody drawn and measures the picture:
##   peak = the most light it adds (sum over the picture, 100 = a white screen), area = share of the picture it changes at that moment,
##   linger = seconds after the peak until less than a fifth of it is left. The levels it has to fit: LEVELS in view/fx/fx_fine.gd.
##   xvfb-run -a -s "-screen 0 1000x562x24" godot --rendering-driver vulkan --audio-driver Dummy --fixed-fps 60 --path . --script res://sim/fx_levels.gd -- [heroes=aegis,blade] [six=/tmp/six]
## six = no table, but six ultimates at once: pictures at 0.1 0.3 0.5 0.8 1.2 s and how much light covers the heroes.
const Fine = preload("res://view/fx/fx_fine.gd")
var o := {"heroes": "", "six": "", "a": "frost,ember,tide", "b": "aegis,blade,lumen"}
var main: Node
var gm

func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		var kv := a.split("=")
		o[kv[0]] = kv[1]
	GameSettings.path = "user://settings_fxl.cfg"
	GameSettings.load_all()
	GameSettings.classic_view = false
	GameSettings.fine_art = true
	root.size = Vector2i(500, 281) if o["six"] == "" else Vector2i(1000, 562)
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	_run()

func _start(a: Array, b: Array) -> void:
	gm = main.gm
	main.mnu.menu_root.visible = false
	gm._start_rounds(a, b, 1, 7, {"map": "core_open"})
	gm.god = true
	while gm.rounds.phase != "live":
		var v = gm.vw
		gm.vw = null
		gm.step(gm.DT)
		gm.vw = v

func _place(spots: Array) -> void:
	for i in gm.heroes.size():
		var h = gm.heroes[i]
		h.ai = null
		h.god = true
		h.interrupt()
		h.dash = {}
		h.buffs = {}
		h.barrier = 0.0
		for q in ["stun", "slow", "silence", "mark", "charged"]:
			h.set(q, 0.0)
		h.knock = Vector2.ZERO
		h.ctl_move = Vector2.ZERO
		h.ctl_fire = false
		h.position = spots[i]
		h.face = 0.0 if i < 3 else PI
		h.ctl_aim = h.position + Vector2.from_angle(h.face) * 200.0
		h.hp = h.max_hp * 0.6
		h.mana = h.mana_max
		for q in h.cds:
			h.cds[q] = 0.0
		h.kit.round_reset()
	main.vw._clear_fx()
	main.vw.pop = []
	gm.bolts = []
	gm.hitstop = 0.0

## heroes, core and dust go to a layer the camera does not see: only the ground and the effects are left
func _hide() -> void:
	var vw = main.vw
	var l := [vw.core_node, vw.fine.motes]
	for h in vw.hs:
		l.append_array([vw.hs[h]["n"], vw.hs[h]["base"]])
	for n in l:
		for q in ([n] if n is VisualInstance3D else []) + (n as Node).find_children("*", "VisualInstance3D", true, false):
			(q as VisualInstance3D).layers = 1 << 15
	vw.cam3.cull_mask = 0xFFFFF & ~(1 << 15)
	vw.cur3.visible = false

func _look() -> Image:
	await RenderingServer.frame_post_draw
	var im: Image = main.vw.sv.get_texture().get_image()
	return im

func _cast(h, s: String, aim: Vector2) -> void:
	h.ctl_aim = aim
	h.face = (aim - h.position).angle()
	h._finish_cast(s, h.soft_target(s), aim, 0.6)

func _run() -> void:
	for i in 5:
		await process_frame
	if o["six"] != "":
		await _six()
		quit()
		return
	root.size = Vector2i(500, 281)
	main.vw.sv.msaa_3d = Viewport.MSAA_DISABLED
	main.vw.env3.ssao_enabled = false
	var lv: Dictionary = (Fine as GDScript).get_script_constant_map().get("LEVEL", {})
	var ids: Array = Array(str(o["heroes"]).split(",", false)) if o["heroes"] != "" else Fine.MINE
	print("%-14s%-9s%7s%7s%8s" % ["skill", "level", "peak", "area", "linger"])
	for id in ids:
		_start([id, "seer", "banner"], ["rail", "drift", "bedrock"])
		for s in ["w", "q", "r"]:
			_place([Vector2(-160, 60), Vector2(-250, -110), Vector2(-60, 190), Vector2(150, -10), Vector2(270, -90), Vector2(290, 90)])
			_hide()
			RenderingServer.render_loop_enabled = false
			for i in 90:                       # until the camera stands still
				main.vw.cam.position = Vector2(60, 20)
				main.vw.cur3.visible = false
				await process_frame
			RenderingServer.render_loop_enabled = true
			await process_frame
			var base: PackedFloat32Array = _lum(await _look())
			var h = gm.heroes[0]
			var aim := Vector2(200, 0)
			if h.sdef[s]["type"] == "ally":
				aim = gm.heroes[2].position
			elif h.sdef[s]["type"] == "passive":
				continue
			_cast(h, s, aim)
			var v := []
			for f in 20:                       # 3 seconds, seven pictures a second; the frames between are not drawn
				RenderingServer.render_loop_enabled = false
				for q in 9:
					main.vw.cam.position = Vector2(60, 20)
					main.vw.cur3.visible = false
					RenderingServer.render_loop_enabled = q >= 8
					await process_frame
				main.vw.cur3.visible = false
				var pic: Image = main.vw.sv.get_texture().get_image()
				if o.has("dump"):
					pic.save_jpg("%s_%s_%s_%02d.jpg" % [o["dump"], id, s, f])
				var l: PackedFloat32Array = _lum(pic)
				var sum := 0.0
				var hit := 0
				for i in l.size():
					var d: float = l[i] - base[i]
					if absf(d) > 0.04:
						hit += 1
						sum += maxf(0.0, d)
				v.append([sum / l.size() * 100.0, 100.0 * hit / l.size()])
			var pk := 0
			for i in v.size():
				if v[i][0] > v[pk][0]:
					pk = i
			var e := v.size() - 1
			for i in range(pk, v.size()):
				if v[i][0] < maxf(v[pk][0] * 0.2, 0.25):
					e = i
					break
			print("%-14s%-9s%7.1f%6.0f%%%7.2fs" % [id + "_" + s, "ult" if s == "r" else str(lv.get(id + "_" + s, "-")), v[pk][0], v[pk][1], (e - pk) * 0.15])
	quit()

func _lum(im: Image) -> PackedFloat32Array:
	im.convert(Image.FORMAT_RGB8)
	im.resize(250, 140, Image.INTERPOLATE_BILINEAR)
	var d := im.get_data()
	var out := PackedFloat32Array()
	out.resize(250 * 140)
	for i in out.size():
		out[i] = (d[i * 3] * 0.30 + d[i * 3 + 1] * 0.59 + d[i * 3 + 2] * 0.11) / 255.0
	return out

func _six() -> void:
	_start(Array(str(o["a"]).split(",")), Array(str(o["b"]).split(",")))
	_place([Vector2(-150, 30), Vector2(-260, 130), Vector2(-250, -120), Vector2(130, -30), Vector2(40, 130), Vector2(260, 110)])
	for i in 20:
		await process_frame
		main.vw.cam.position = Vector2(0, 20)
	for i in 6:
		var h = gm.heroes[i]
		_cast(h, "r", Vector2(40, 40) if i < 3 else Vector2(-60, 20))
	var t := 0.0
	for want in [0.1, 0.3, 0.5, 0.8, 1.1, 1.4]:
		while t < want:
			main.vw.cam.position = Vector2(0, 20)
			await process_frame
			t += 1.0 / 60.0
		var im: Image = await _look()
		im.convert(Image.FORMAT_RGB8)
		im.save_png("%s_%.1f.png" % [o["six"], want])
