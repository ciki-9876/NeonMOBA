extends SceneTree
## 涂黑考卷的取图（tools/fx_quiz.py 用）：和 shots_fx.gd 一样，但是英雄、血条、脚下的圈全部隐藏，另存一张没有特效的空场。
## 原说明：在真实对局里让一个英雄把右键、Q、R 各放一次，按时间拼成一张图（一行一个技能）。
##   xvfb-run -a godot --rendering-driver opengl3 --fixed-fps 60 --script res://sim/shots_fx.gd -- --heroes ember,frost --out /tmp/fx [--skills w,q,r] [--times 0.05,0.15,...] [--foe 1]
const C = preload("res://game/consts.gd")
var opt := {"heroes": "ember", "skills": "w,q,r", "times": "0.03,0.12,0.25,0.45,0.75,1.2", "out": "/tmp/fx", "map": "core_open", "chg": "1.0", "w": "330", "h": "300", "foe": "0", "fine": "0"}
var main: Node
var f := 0
var list: Array = []
var hi := 0
var si := 0
var ti := 0
var t0 := 0.0
var phase := 0
var sheet: Image
var times: Array = []
var skills: Array = []
var peak := 0

func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	for i in range(0, a.size() - 1, 2):
		opt[a[i].trim_prefix("--")] = a[i + 1]
	list = Array(str(opt["heroes"]).split(","))
	skills = Array(str(opt["skills"]).split(","))
	for x in str(opt["times"]).split(","):
		times.append(float(x))
	GameSettings.path = "user://settings_fx.cfg"
	GameSettings.load_all()
	GameSettings.classic_view = false
	GameSettings.fine_art = str(opt["fine"]) == "1"
	root.size = Vector2i(1000, 562)
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	RenderingServer.frame_pre_draw.connect(_only_when_needed)

## only the frames that end up in the sheet are drawn (software rendering is slow)
func _only_when_needed() -> void:
	if main != null and main.vw != null and phase > 0:
		for h in main.vw.hs:
			for v in (main.vw.hs[h] as Dictionary).values():
				if v is Node3D or v is CanvasItem:
					v.visible = false
		if main.vw.get("bars") is CanvasItem:
			main.vw.bars.visible = false
	if main != null and main.vw.sv != null and phase > 0 and not (phase == 3 and ti < times.size() and t0 + 0.034 >= times[ti]):
		main.vw.sv.render_target_update_mode = SubViewport.UPDATE_DISABLED

func _begin() -> void:
	var gm = main.gm
	main.mnu.menu_root.visible = false
	var others: Array = ["aegis", "lumen"]
	gm._start_rounds([list[hi], others[0], others[1]], ["anchor", "falcon", "tide"], 1, 7, {"map": str(opt["map"])})
	gm.god = true
	while gm.rounds.phase != "live":
		var v = gm.vw
		gm.vw = null
		gm.step(gm.DT)
		gm.vw = v
	sheet = Image.create(int(opt["w"]) * times.size(), int(opt["h"]) * skills.size(), false, Image.FORMAT_RGB8)
	si = 0

func _place() -> void:
	var gm = main.gm
	var spots := [Vector2(-160, 60), Vector2(-250, -110), Vector2(-60, 190), Vector2(150, -10), Vector2(270, -90), Vector2(290, 90)]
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
		h.hp = h.max_hp * 0.7
		h.mana = h.mana_max
		for q in h.cds:
			h.cds[q] = 0.0
		h.kit.round_reset()
	main.vw._clear_fx()
	main.vw.pop = []
	gm.bolts = []
	gm.hitstop = 0.0

func _cast() -> void:
	var gm = main.gm
	var h = gm.heroes[0] if int(opt["foe"]) == 0 else gm.heroes[3]
	var s: String = skills[si]
	var st: Dictionary = h.sdef[s]
	var aim := Vector2(200, 0)
	if st["type"] == "ally":
		aim = gm.heroes[2].position
	h.ctl_aim = aim
	var dv: Vector2 = aim - h.position
	h.face = dv.angle()
	h._finish_cast(s, h.soft_target(s), aim, float(opt["chg"]))

func _process(_d: float) -> bool:
	f += 1
	if f < 4:
		return false
	var gm = main.gm
	if phase == 0:
		if hi >= list.size():
			return true
		_begin()
		phase = 1
		return false
	if phase == 1:
		_place()
		phase = 2
		f = 100
		return false
	if phase == 2:            # settle the camera
		main.vw.cam.position = Vector2(60, 20)
		main.vw.cam.reset_smoothing()
		if f > 104:
			_cast()
			t0 = 0.0
			ti = 0
			phase = 3
		return false
	t0 += 1.0 / 60.0
	main.vw.cam.position = Vector2(60, 20)
	peak = maxi(peak, main.vw.fxl.live.size())
	if ti < times.size() and t0 >= times[ti] + 0.001:
		var im: Image = main.vw.sv.get_texture().get_image()
		im.convert(Image.FORMAT_RGB8)
		var wh := Vector2i(int(opt["w"]), int(opt["h"]))
		var ch: int = int(im.get_height() * 0.86)
		var cw: int = ch * wh.x / wh.y
		im = im.get_region(Rect2i((im.get_width() - cw) / 2, int(im.get_height() * 0.06), cw, ch))
		im.resize(wh.x, wh.y, Image.INTERPOLATE_BILINEAR)
		sheet.blit_rect(im, Rect2i(Vector2i.ZERO, wh), Vector2i(ti * wh.x, si * wh.y))
		ti += 1
	if ti >= times.size():
		si += 1
		phase = 1
		if si >= skills.size():
			sheet.save_png("%s_%s.png" % [opt["out"], list[hi]])
			print("note saved %s, most pieces at once %d, nodes made %d" % [list[hi], peak, main.vw.fxl.made])
			hi += 1
			phase = 0
	return false
