extends SceneTree
## The cafe as the player sees it. names: over, close, talk, event, zone, ... ; each "name:key=val,..." (gym lounge data studio = levels, day = 0..6, act, zoom, at = x/z, light)
## xvfb-run godot --rendering-driver vulkan --path . --script res://sim/shots_cafe2.gd -- out=/tmp/cc over:gym=1,day=0 ...
const Season := preload("res://game/league/season.gd")
const Story := preload("res://game/story/story.gd")
const Growth := preload("res://game/league/growth.gd")
const Calendar := preload("res://game/league/calendar.gd")
const Cafe := preload("res://game/league/cafe.gd")
const St := preload("res://toy/stage.gd")
var main
var lg
var out := "/tmp/cc"
func _initialize() -> void:
	root.size = Vector2i(1280, 720)
	if OS.get_environment("W") != "":
		root.size = Vector2i(int(OS.get_environment("W")), int(OS.get_environment("W")) * 9 / 16)
	St.tap(root)
	load("res://game/save.gd").delete()
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	_run.call_deferred()
func _season(seed_: int) -> Dictionary:
	var s: Dictionary = Season.create(seed_, {"pick": "rin"})
	Story.auto_resolve(s)
	for _k in 3:
		Season.quick_rest(s, false)
		Season.advance(s)
	Story.auto_resolve(s)
	Growth.settle(s)
	Growth.club(s["world"])["rewards"] = []
	return s
func _frames(n: int) -> void:
	for i in n:
		await process_frame
func _run() -> void:
	await _frames(4)
	lg = main.lg
	var names := []
	for x in OS.get_cmdline_user_args():
		if x.begins_with("out="):
			out = x.substr(4)
		else:
			names.append(x)
	DirAccess.make_dir_recursive_absolute(out)
	var k := 0
	for nm in names:
		k += 1
		var o := {}
		var id: String = nm.split(":")[0]
		if nm.contains(":"):
			for q in nm.split(":")[1].split(","):
				o[q.split("=")[0]] = q.split("=")[1]
		var s := _season(int(o.get("seed", "5")))
		for z in Growth.BASE_ORDER:
			Growth.club(s["world"])["base"][z] = int(o.get(z, o.get("all", "1")))
		s["world"]["club"]["money"] = int(o.get("money", "19770"))
		var c := Calendar.ensure(s)
		c["day"] = int(o.get("day", "0"))
		if o.has("act"):
			c["plan"] = [o["act"], o["act"], o["act"], o["act"], o["act"]]
		for fl in str(o.get("flags", "")).split("+"):
			if fl != "":
				s["world"]["story"]["flags"][fl] = true
		var cf := Cafe.of(s)
		cf["key"] = Cafe.day_no(s)
		cf["ev"] = str(o.get("ev", ""))
		cf["who"] = Cafe._who(s, cf["ev"]) if cf["ev"] != "" else ""
		cf["st"] = 0
		if o.has("light") != GameSettings.light:
			lg.set_light(o.has("light"))
		lg._enter()
		lg.season = s
		lg.view = "hub"
		main.mnu.menu_root.visible = false
		var cafe = lg.shell.cafe
		if cafe.stage != null:                          # everybody starts anew
			cafe.stage.rng.seed = 7
			for p in cafe.stage.people.values():
				p.free()
			cafe.stage.people = {}
			cafe.stage.info = {}
			cafe.stage.hire_me()
			cafe.stage.mode = "seat"
		if o.has("u"):                                  # he sits at the open machine first
			lg.shell.set_device("pc")
			RenderingServer.render_loop_enabled = true
			await _frames(50)
		lg.shell.set_device("room")
		var st = cafe.stage
		st.strolls = 99.0
		st.passer = float(o.get("passer", "99"))
		st.day = st.day_to
		cafe.hint_t = 9.0 if o.has("hint") else 0.0
		if o.has("u"):                                  # inside the flight of the camera
			cafe._show_hud(false)
			st.sit_down(true)
			st.mode = "rise"
			st.u = float(o["u"])
		if o.has("at"):
			st.me.put(st._push(Vector2(float(o["at"].split("/")[0]), float(o["at"].split("/")[1])), 0.22), float(o.get("yaw", "180")), 0.0)
		st.zoom = float(o.get("zoom", "0"))
		st.zoom_to = st.zoom
		st.look = Vector2(st.me.position.x, st.me.position.z)
		RenderingServer.render_loop_enabled = false
		await _frames(int(o.get("wait", "30")))
		if o.has("do"):
			match o["do"]:
				"e": cafe.act()
				"zone": cafe._zone(o["z"])
				"ev": cafe._event()
				"plan":
					cafe._zhou({"id": "zhou", "anim": "cf_wipe", "role": "zhou"})
					cafe._plan()
				"build": cafe._build(o["z"])
			for i in int(o.get("next", "0")):
				await _frames(10)
				cafe._next()
			if o.has("pick"):
				await _frames(10)
				cafe._pick(int(o["pick"]))
			await _frames(int(o.get("after", "24")))
		RenderingServer.render_loop_enabled = true
		if o.has("u"):
			st.u = float(o["u"])
		await _frames(4)
		St.grab(root).save_jpg("%s/%02d_%s.jpg" % [out, k, id], 0.93)
		print("shot ", id)
		cafe.close_card()
	quit()
