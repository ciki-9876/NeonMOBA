extends RefCounted
## One hero of the new kind (toy/rig.gd) in a running match: reads the hero's state every frame and moves the skeleton.
## Two layers: the legs follow the ground (idle, run, side steps, backwards), the action of the moment (attack, skill, hit)
## plays on the upper body, and on the legs too while he stands. Attacks are stretched so that the blade lands exactly when
## the match deals the damage. Pure presentation: nothing here is read by the simulation.
const Rig := preload("res://toy/rig.gd")
const TRAIL := preload("res://toy/fx/trail.gdshader")
const UP := ["spine", "chest", "head", "upperarm.l", "lowerarm.l", "wrist.l", "hand.l", "handslot.l", "upperarm.r", "lowerarm.r", "wrist.r", "hand.r", "handslot.r"]
const LEGS := ["root", "hips", "upperleg.l", "lowerleg.l", "foot.l", "toes.l", "upperleg.r", "lowerleg.r", "foot.r", "toes.r"]
## second of the clip in which the weapon arrives (tools/hero3d/moves.py impacts)
const HIT := {"bedrock_atk": 0.34, "bedrock_atk2": 0.34, "downpour_atk": 0.18, "downpour_atk2": 0.18, "banner_atk": 0.26, "breakwater_atk": 0.33, "breakwater_atk2": 0.33, "cinderline_atk": 0.22, "harborlight_atk": 0.26, "slash": 0.42, "chop": 0.58, "slash2": 0.27, "big_slash": 0.40, "big_chop": 0.83, "stab": 0.40, "spin": 0.73, "lumen_atk": 0.30, "ember_atk": 0.25, "tide_atk": 0.28, "falcon_atk": 0.22, "echo_atk": 0.26, "rail_atk": 0.32, "rail_atk2": 0.32, "drift_atk": 0.22, "seer_atk": 0.25}
const MOVES := {
	"aegis": {"idle": "aegis_idle", "run": "aegis_run", "atk": ["slash", "chop"], "stride": 2.5, "tip": 1.08, "base": 0.20, "trail": [Color("ffffff"), Color("8fc4ff")]},
	"blade": {"idle": "blade_idle", "run": "blade_run", "atk": ["big_slash", "slash2", "slash"], "stride": 3.5, "tip": 1.62, "base": 0.45, "trail": [Color("ffe2e2"), Color("ff2f55")]},
	"lumen": {"idle": "lumen_idle", "run": "lumen_run", "atk": ["lumen_atk"], "stride": 2.7, "tip": 1.5, "base": 1.0, "trail": []},
	"frost": {"idle": "frost_idle", "run": "frost_run", "atk": ["big_slash", "spin", "big_chop"], "stride": 2.5, "tip": 1.45, "base": 0.85, "trail": [Color("ffffff"), Color("6fd4ff")]},
	"ember": {"idle": "ember_idle", "run": "ember_run", "atk": ["ember_atk"], "stride": 3.0, "tip": 0.45, "base": 0.05, "trail": [Color("fff3c0"), Color("ff6a22")]},
	"tide": {"idle": "tide_idle", "run": "tide_run", "atk": ["tide_atk"], "stride": 2.7, "tip": 1.5, "base": 1.0, "trail": []},
	"anchor": {"idle": "anchor_idle", "run": "anchor_run", "atk": ["big_slash", "big_chop", "spin"], "stride": 2.4, "tip": 1.42, "base": 0.75, "trail": [Color("fff0d0"), Color("ff9d3c")]},
	"falcon": {"idle": "falcon_idle", "run": "falcon_run", "atk": ["falcon_atk"], "stride": 3.0, "tip": 1.6, "base": 1.0, "trail": []},
	"rail": {"idle": "rail_idle", "run": "rail_run", "atk": ["rail_atk", "rail_atk2"], "stride": 2.4, "tip": 0.40, "base": 0.05, "trail": []},
	"drift": {"idle": "drift_idle", "run": "drift_run", "atk": ["drift_atk"], "stride": 3.1, "tip": 0.75, "base": 0.3, "trail": []},
	"seer": {"idle": "seer_idle", "run": "seer_run", "atk": ["seer_atk"], "stride": 2.7, "tip": 0.7, "base": 0.3, "trail": []},
	"breakwater": {"idle": "breakwater_idle", "run": "breakwater_run", "atk": ["breakwater_atk", "breakwater_atk2"], "stride": 2.3, "tip": 0.40, "base": 0.05, "trail": []},
	"cinderline": {"idle": "cinderline_idle", "run": "cinderline_run", "atk": ["cinderline_atk"], "stride": 3.0, "tip": 1.2, "base": 0.6, "trail": []},
	"harborlight": {"idle": "harborlight_idle", "run": "harborlight_run", "atk": ["harborlight_atk"], "stride": 2.6, "tip": 0.9, "base": 0.5, "trail": []},
	"bedrock": {"idle": "bedrock_idle", "run": "bedrock_run", "atk": ["bedrock_atk", "bedrock_atk2"], "stride": 2.2, "tip": 0.40, "base": 0.05, "trail": []},
	"downpour": {"idle": "downpour_idle", "run": "downpour_run", "atk": ["downpour_atk", "downpour_atk2"], "stride": 3.2, "tip": 0.5, "base": 0.2, "trail": []},
	"banner": {"idle": "banner_idle", "run": "banner_run", "atk": ["banner_atk"], "stride": 2.7, "tip": 1.6, "base": 1.0, "trail": []},
	"echo": {"idle": "echo_idle", "run": "echo_run", "atk": ["echo_atk"], "stride": 2.8, "tip": 1.5, "base": 1.0, "trail": []},
}
const OPEN := 0.0
const HALF := 1.0
const CLOSED := 2.0
const ANGRY := 3.0
const HAPPY := 4.0
const HURT := 5.0
const WIDE := 6.0
const DIZZY := 7.0

## how large he stands in the match: the whole body, and the head on top of that (a round head is most of what one sees from above)
const BODY := 0.85
const HEAD := 0.90
static var body := BODY
static var head := HEAD

var h
var vw
var def: Dictionary
var id := ""
var n: Node3D
var sk: Skeleton3D
var tree: AnimationTree
var up_a: AnimationNodeAnimation
var leg_a: AnimationNodeAnimation
var meshes: Array = []
var eyes: MeshInstance3D
var base_scale := 1.0
var yaw := 0.0
var pos := Vector2.ZERO
var vel := Vector2.ZERO
var lean := Vector2.ZERO
var phase := 0
var combo := 0
var act := ""                # what the action layer plays, "" = nothing
var act_t := 0.0             # seconds until it is over
var act_len := 0.0
var legs_in := false
var cast_was := ""
var dash_was := false
var r_was := 0
var hp := 0.0
var flash := 0.0
var squash := 0.0
var sq_v := 0.0
var dead_t := -1.0           # seconds since he fell; -1 = standing
var away := 0.0              # 重锚: seconds until the anchor is back in his hand
var mood := ""               # "win" | "lose" after a round
var face_t := 0.0            # a short expression (hurt)
var face_c := OPEN
var blink := 2.0
var dust := 0.0
var trail: MeshInstance3D
var tr: Array = []           # [tip, base, age]
var slot := -1
var head_b := -1
var tip_l := Vector3.ZERO
var base_l := Vector3.ZERO
var rng := RandomNumberGenerator.new()

static func can(hid: String) -> bool:
	return MOVES.has(hid) and Rig.has(hid)

func setup(hero, view, parent: Node3D) -> void:
	h = hero
	vw = view
	id = str(h.hid)
	def = MOVES[id]
	rng.seed = 77 + int(h.uid)
	n = Rig.make(id, true)
	parent.add_child(n)
	n.scale *= 1.12                 # a little larger than the old figures: they are read from above
	base_scale = n.scale.x
	sk = n.find_children("*", "Skeleton3D", true, false)[0]
	meshes = n.find_children("*", "MeshInstance3D", true, false)
	for m in meshes:
		if str(m.name).begins_with("eyes"):
			eyes = m
	_build_tree()
	slot = sk.find_bone("handslot.r")
	head_b = sk.find_bone("head")
	var rest := sk.get_bone_global_rest(slot).affine_inverse()      # in the rest pose the weapon points forward from the right hand
	tip_l = rest * Vector3(-0.883, 1.049, float(def["tip"]))
	base_l = rest * Vector3(-0.883, 1.049, float(def["base"]))
	trail = MeshInstance3D.new()
	trail.mesh = ImmediateMesh.new()
	var tm := ShaderMaterial.new()
	tm.shader = TRAIL
	if not (def["trail"] as Array).is_empty():
		tm.set_shader_parameter("c0", def["trail"][0])
		tm.set_shader_parameter("c1", def["trail"][1])
	trail.material_override = tm
	trail.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	trail.custom_aabb = AABB(Vector3(-40, -5, -40), Vector3(80, 20, 80))
	parent.add_child(trail)
	pos = h.position
	yaw = PI / 2 - h.face
	hp = h.hp

func free_nodes() -> void:
	n.queue_free()
	trail.queue_free()

func _clip(a: String) -> AnimationNodeAnimation:
	var x := AnimationNodeAnimation.new()
	x.animation = a
	return x

func _build_tree() -> void:
	var bt := AnimationNodeBlendTree.new()
	var bs := AnimationNodeBlendSpace2D.new()
	bs.min_space = Vector2(-1, -1)
	bs.max_space = Vector2(1, 1)
	bs.sync = true
	for q in [[str(def["idle"]), Vector2.ZERO], [str(def["run"]), Vector2(0, 1)], ["run_l", Vector2(-1, 0)], ["run_r", Vector2(1, 0)], ["back", Vector2(0, -1)]]:
		bs.add_blend_point(_clip(q[0]), q[1], -1, StringName(q[0]))
	bt.add_node("loco", bs)
	bt.add_node("rate", AnimationNodeTimeScale.new())
	bt.connect_node("rate", 0, "loco")
	var last := "rate"
	for k in ["up", "leg"]:
		var os := AnimationNodeOneShot.new()
		os.filter_enabled = true
		for b in (UP if k == "up" else LEGS):
			os.set_filter_path(NodePath("Rig/Skeleton3D:" + b), true)
		var an := _clip("slash")
		if k == "up":
			up_a = an
		else:
			leg_a = an
		bt.add_node(k, os)
		bt.add_node(k + "_a", an)
		bt.add_node(k + "_s", AnimationNodeTimeScale.new())
		bt.add_node(k + "_k", AnimationNodeTimeSeek.new())
		bt.connect_node(k + "_s", 0, k + "_a")
		bt.connect_node(k + "_k", 0, k + "_s")
		bt.connect_node(k, 0, last)
		bt.connect_node(k, 1, k + "_k")
		last = k
	bt.connect_node("output", 0, last)
	tree = AnimationTree.new()
	n.add_child(tree)
	tree.root_node = NodePath("..")
	tree.anim_player = NodePath("../ap")
	tree.tree_root = bt
	tree.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	tree.active = true

func _p(k: String, v) -> void:
	tree.set("parameters/" + k, v)

## start a clip on the action layer; from = second to start at, legs = the whole body
func play(a: String, speed := 1.0, from := 0.0, fin := 0.05, fout := 0.14, legs := true) -> void:
	up_a.animation = a
	leg_a.animation = a
	var ln: float = tree.get_animation(a).length
	for k in ["up", "leg"]:
		var os: AnimationNodeOneShot = (tree.tree_root as AnimationNodeBlendTree).get_node(k)
		os.fadein_time = fin
		os.fadeout_time = fout
		_p(k + "_s/scale", speed)
		if k == "leg" and not legs:
			continue
		_p(k + "/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE)
		_p(k + "_k/seek_request", from)
	if not legs and legs_in:
		_p("leg/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_FADE_OUT)
	legs_in = legs
	act = a
	act_t = (ln - from) / maxf(speed, 0.01)
	act_len = act_t

func speed(v: float) -> void:
	var old: float = maxf(0.01, float(tree.get("parameters/up_s/scale")))
	_p("up_s/scale", v)
	_p("leg_s/scale", v)
	act_t *= old / v

func stop(fade := true) -> void:
	for k in ["up", "leg"]:
		_p(k + "/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_FADE_OUT if fade else AnimationNodeOneShot.ONE_SHOT_REQUEST_ABORT)
	act = ""
	legs_in = false

func feel(c: float, sec: float) -> void:
	face_c = c
	face_t = sec

## a round is over: the winners cheer, the others hang their heads
func round_over(won: bool) -> void:
	mood = "win" if won else "lose"
	if dead_t < 0.0:
		if won:
			play(id + "_win", 1.0, 0.0, 0.12, 0.3)

## the map is over: whoever lies on the ground gets up, everybody stays where he is; the winners celebrate, the losers hang their heads
var fin := -1.0              # seconds since, -1 = the match goes on
func finale(won: bool, turn_to: float) -> void:
	reset()
	fin = 0.0
	mood = "win" if won else "lose"
	yaw_to = turn_to
	wait = rng.randf_range(0.0, 0.28)
	feel(HAPPY if won else CLOSED, 0.1)

var yaw_to := 0.0
var wait := 0.0
func _finale(d: float) -> void:
	fin += d
	n.visible = true
	trail.visible = false
	n.position = vw.p3(h.position)
	yaw = lerp_angle(yaw, yaw_to, 1.0 - exp(-7.0 * d))
	_p("loco/blend_position", Vector2.ZERO)
	_p("rate/scale", 1.0)
	n.basis = Basis(Vector3.UP, yaw).scaled_local(Vector3.ONE * base_scale * body)
	act_t -= d
	if fin > wait and (act == "" or act_t <= 0.08):
		if mood == "win":
			play(id + "_win", 1.0, 0.0, 0.15, 0.2)
			vw.fsk.generic_burst(h.position, 16, 260.0, 0.8, Color("ffd23c"))
		else:
			play("sad", 0.9, 0.0, 0.35, 0.2)
	_all("flash", 0.0)
	tree.advance(d)
	sk.set_bone_pose_scale(head_b, Vector3.ONE * head)
	sk.set_bone_pose_scale(slot, Vector3.ONE)
	face_t = 0.2
	face_c = HAPPY if mood == "win" else HURT if fin < 0.8 else CLOSED
	_eyes(d)

func reset() -> void:
	mood = ""
	fin = -1.0
	stop(false)
	dead_t = -1.0
	tr = []
	phase = 0
	pos = h.position
	vel = Vector2.ZERO
	yaw = PI / 2 - h.face
	hp = h.hp
	_all("melt", 0.0)

func _all(k: String, v) -> void:
	for m in meshes:
		(m as MeshInstance3D).set_instance_shader_parameter(k, v)

func fade(a: float) -> void:
	for m in meshes:
		(m as GeometryInstance3D).transparency = a

# ============================================================ every frame
func sync(d: float, vis: bool) -> void:
	if fin >= 0.0:
		_finale(d)
		return
	if h.dead:
		_down(d, vis)
		return
	if dead_t >= 0.0:
		reset()
	n.visible = vis
	trail.visible = vis
	# where he goes, seen from where he looks
	var mv: Vector2 = h.position - pos
	pos = h.position
	if mv.length() > 260.0:            # set down somewhere else
		mv = Vector2.ZERO
		tr = []
	var v: Vector2 = mv / maxf(d, 0.0001)
	vel = vel.lerp(v.limit_length(420.0), 1.0 - exp(-14.0 * d))
	var sp: float = vel.length()
	var going: float = clampf(sp / 150.0, 0.0, 1.0)
	var rel := Vector2.ZERO
	if sp > 1.0:
		var a: float = vel.angle() - h.face
		rel = Vector2(sin(a), cos(a)) * going
	var cur: Vector2 = tree.get("parameters/loco/blend_position")
	_p("loco/blend_position", cur.lerp(rel, 1.0 - exp(-16.0 * d)))
	_p("rate/scale", lerpf(1.0, clampf(sp * 0.01 / float(def["stride"]) * 1.15, 0.7, 2.0), going))
	n.position = vw.p3(h.position)
	yaw = lerp_angle(yaw, PI / 2 - h.face, 1.0 - exp(-20.0 * d))
	# lean into the way: forward with speed, sideways in a curve
	var acc := Vector2(vel.x - v.x, vel.y - v.y) * 0.0006
	lean = lean.lerp(acc.limit_length(0.16), 1.0 - exp(-10.0 * d))
	var b := Basis(Vector3(-lean.y, 0, lean.x).normalized(), lean.length()) if lean.length() > 0.001 else Basis.IDENTITY
	_actions(d, going > 0.35)
	# hits: white flash, a squeeze that springs back
	if float(h.hp) < hp - 4.0:
		var share: float = (hp - float(h.hp)) / maxf(float(h.max_hp), 1.0)
		flash = 1.0
		sq_v -= clampf(share * 26.0, 1.2, 4.0)
		feel(HURT, 0.28)
		if act == "" and share > 0.05:
			play("hit", 1.7, 0.06, 0.04, 0.16, going < 0.35)
	hp = h.hp
	flash = maxf(0.0, flash - d * 9.0)
	var h2: float = minf(d, 0.05) / 3.0                # small steps: a fast-forwarded match must not blow the spring up
	for _i in 3:
		sq_v += (-squash * 260.0 - sq_v * 15.0) * h2
		squash = clampf(squash + sq_v * h2, -0.28, 0.28)
	n.basis = (b * Basis(Vector3.UP, yaw)).scaled_local(Vector3(1.0 - squash * 0.5, 1.0 + squash, 1.0 - squash * 0.5) * base_scale * body)
	_all("flash", flash * 0.38)
	tree.advance(d)
	sk.set_bone_pose_scale(head_b, Vector3.ONE * head)
	if id == "anchor":                  # he threw it: the hand is empty until the chain has brought it back
		away = 0.16 if not (h.kit.shots as Array).is_empty() else maxf(0.0, away - d)
		sk.set_bone_pose_scale(slot, Vector3.ONE * (0.001 if away > 0.0 else 1.0))
	_eyes(d)
	_trail(d)
	# dust under running feet
	if vis and sp > 170.0:
		dust -= d
		if dust <= 0.0:
			dust = 0.21
			vw.fxl.puffs(vw.p3(h.position - vel.normalized() * 14.0), 2, 0.42, vw.fsk.pal("_film"), {"spread": 0.35, "size": 0.13, "up": 0.25, "smoke": 0.0})

func _actions(d: float, moving: bool) -> void:
	if act != "":
		act_t -= d
		if legs_in and moving and (not act.begins_with(id) or act.begins_with(id + "_atk")):
			_p("leg/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_FADE_OUT)
			legs_in = false
		if act_t <= 0.05:
			act = ""
	# the ultimate of 绯刃: a new cut at every jump
	if id == "blade":
		var rl: int = int(h.kit.r_left)
		if rl > 0 and rl != r_was:
			var c: String = ["big_slash", "slash", "slash2", "spin"][rl % 4]
			play(c, 2.6, maxf(0.0, float(HIT[c]) - 0.13), 0.02, 0.10)
			squash = -0.10
			feel(ANGRY, 0.4)
		if rl == 0 and r_was > 0:
			play("blade_w", 1.0, 0.42, 0.04, 0.2)
		r_was = rl
		if rl > 0:
			phase = 0
			return
	if h.has_buff("banish"):            # held among the stars: safe, not dizzy
		if act != "":
			stop()
		return
	if h.stun > 0.05:
		if act != "stunned":
			play("stunned", 1.0, 0.0, 0.10, 0.12)
		act_t = 0.3
		return
	elif act == "stunned":
		stop()
	# a skill that is held: he holds it back until the button is let go
	if str(h.charging) != "" and tree.has_animation("%s_charge" % id):
		if act != id + "_charge":
			play(id + "_charge", 1.0, 0.0, 0.10, 0.08, not moving)
			feel(ANGRY, 0.4)
		act_t = 0.3
		cast_was = ""
		return
	elif act == id + "_charge":
		stop()
	# skills start with the wind-up
	var cs: String = str(h.cast_skill) if h.casting() else ""
	if cs != "" and cast_was == "":
		var a: String = "%s_%s" % [id, cs]
		if tree.has_animation(a):
			play(a, 1.0, 0.0, 0.05, 0.18, true)
			feel(ANGRY, act_len)
		else:
			play("cast", 1.4)
	cast_was = cs
	# basic attacks: wind-up stretched to the match, the rest at its own speed
	if h.atk_phase == 1 and phase != 1:
		var l: Array = def["atk"]
		var c2: String = l[combo % l.size()]
		combo += 1
		play(c2, float(HIT[c2]) / maxf(0.08, float(h.atk_total)), 0.0, 0.06, 0.16, not moving)
		feel(ANGRY, 0.5)
	elif h.atk_phase == 2 and phase == 1:
		speed(1.25)
	elif h.atk_phase == 0 and phase == 1 and act != "" and (not act.begins_with(id) or act.begins_with(id + "_atk")):
		stop()                       # broken off before it landed
	phase = h.atk_phase
	if mood == "lose" and act == "" and not moving:
		play("sad", 1.0, 0.0, 0.3, 0.3)
	elif mood == "win" and act == "" and not moving:
		play(id + "_pose", 1.0, 0.0, 0.25, 0.3)

## knocked out: falls, lies for a moment, dissolves
func _down(d: float, _vis: bool) -> void:
	if dead_t < 0.0:
		dead_t = 0.0
		stop(false)
		play("die" if rng.randf() < 0.65 else "die2", 1.25, 0.0, 0.05, 0.1)
		n.visible = vw._seen(h) or n.visible
		tr = []
		_all("flash", 0.0)
	dead_t += d
	if dead_t < 0.55 or act == "die2":
		tree.advance(d)
	if dead_t > 2.0:
		n.visible = false
	_all("melt", clampf((dead_t - 0.95) / 0.8, 0.0, 1.0))
	eyes.set_instance_shader_parameter("cell", DIZZY if dead_t < 0.5 else CLOSED)
	trail.visible = false

func _eyes(d: float) -> void:
	blink -= d
	if blink < -0.11:
		blink = rng.randf_range(1.6, 4.6)
	face_t -= d
	var c := OPEN
	if act == "stunned":
		c = DIZZY
	elif face_t > 0.0:
		c = face_c
	elif mood == "win":
		c = HAPPY
	elif mood == "lose":
		c = CLOSED if blink < 1.0 else HALF
	elif blink < 0.0:
		c = CLOSED
	eyes.set_instance_shader_parameter("cell", c)

## the ribbon behind the blade: eight frames long, rounded between them
const LIFE := 0.13
func _trail(d: float) -> void:
	var im: ImmediateMesh = trail.mesh
	im.clear_surfaces()
	for q in tr:
		q[2] = float(q[2]) + d
	tr = tr.filter(func(q): return float(q[2]) < LIFE)
	var cutting: bool = not (def["trail"] as Array).is_empty() and (HIT.has(act) or (act == id + "_w" and away <= 0.0) or (id == "frost" and act == "frost_r"))
	if cutting:
		var g: Transform3D = sk.global_transform * sk.get_bone_global_pose(slot)
		tr.append([g * tip_l, g * base_l, 0.0])
	if tr.size() < 3:
		return
	im.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	var m: int = tr.size()
	for i in m - 1:
		var p0: Array = tr[maxi(0, i - 1)]
		var p1: Array = tr[i]
		var p2: Array = tr[i + 1]
		var p3_: Array = tr[mini(m - 1, i + 2)]
		for j in (4 if i < m - 2 else 5):
			var u := j / 4.0
			var age: float = lerpf(float(p1[2]), float(p2[2]), u) / LIFE
			im.surface_set_uv(Vector2(age, 1.0))
			im.surface_add_vertex((p1[0] as Vector3).cubic_interpolate(p2[0], p0[0], p3_[0], u))
			im.surface_set_uv(Vector2(age, 0.0))
			im.surface_add_vertex((p1[1] as Vector3).cubic_interpolate(p2[1], p0[1], p3_[1], u))
	im.surface_end()
