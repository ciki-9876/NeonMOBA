extends SceneTree
## 新手流程难度校准 (docs/design/新手流程设计.md 第八节): the human side of each tutorial match is played by the AI with the
## player's own numbers; prints the win rate over N seeds.
##   godot --headless --script res://sim/calib_tutorial.gd -- [--n 40] [--shift X] [--only m5]
const T = preload("res://game/story/tutorial.gd")
const DB = preload("res://game/story/tutorial_db.gd")
const MatchT = preload("res://game/match.gd")
const C = preload("res://game/consts.gd")

var HP1 := -99.0
var HP2 := -99.0
var HP5 := -99.0

func _draft(ban_falcon: bool, carry: String, support: String) -> Dictionary:
	var d: Dictionary = T.new_draft()
	while not T.draft_done(d):
		var cur: Array = T.draft_current(d)
		var hid := ""
		if int(cur[1]) == 1:
			hid = T.ai_choice(d)
		elif str(cur[0]) == "ban":
			hid = "falcon" if ban_falcon else "blade"
			if not T.available(d, "ban", 0).has(hid):
				hid = str(T.available(d, "ban", 0)[0])
		else:
			hid = T.forced(d)
			if hid == "":
				var want: String = carry if T.our_pick_role(d) == "carry" else support
				var av: Array = T.available(d, "pick", 0)
				hid = want if av.has(want) else str(av[0])
		T.apply(d, hid)
	return d

func _run(id: String, n: int, shift: float, ours := "", draft := {}) -> Array:
	var wins := 0
	var rounds_ok := 0
	var secs := 0.0
	for i in n:
		var gm = MatchT.new()
		root.add_child(gm)
		var m: Dictionary = T.build_match(id, ours, draft)
		if shift != -99.0:                  # --hpN overrides the value stored in tutorial_db
			m["setup"]["foe_hp"] = shift
		gm._start_rounds(m["a"], m["b"], 1, 1000 + i * 7, _ai_setup(m["setup"]))
		var steps := 0
		while gm.state == C.S.PLAY and steps < int(1800.0 / MatchT.DT):
			gm.step(MatchT.DT)
			steps += 1
		var r = gm.rounds
		if r.score[0] > r.score[1]:
			wins += 1
		secs += gm.t
		gm.queue_free()
	return [wins, n, secs / n]

func _ai_setup(s: Dictionary) -> Dictionary:
	var o := s.duplicate(true)
	o["human"] = false
	return o

func _initialize() -> void:
	var n := 40
	var only := ""
	var args := OS.get_cmdline_user_args()
	for i in args.size():
		if args[i] == "--n":
			n = int(args[i + 1])
		if args[i] == "--hp1":
			HP1 = float(args[i + 1])
		if args[i] == "--hp2":
			HP2 = float(args[i + 1])
		if args[i] == "--hp5":
			HP5 = float(args[i + 1])
		if args[i] == "--only":
			only = str(args[i + 1])
	var rows := []
	if only in ["", "m1"]:
		rows.append(["m1_bots 对机器人（目标 ≥90%）", _run("m1_bots", n, HP1)])
	if only in ["", "m2"]:
		rows.append(["m2_trial 选 烬星（目标约 75%）", _run("m2_trial", n, HP2, "ember")])
		rows.append(["m2_trial 选 绯刃（目标约 75%）", _run("m2_trial", n, HP2, "blade")])
	if only in ["", "m5"]:
		rows.append(["m5 禁鹰隼 · 烬星 + 星语（目标 50–55%）", _run("m5_final", n, HP5, "", _draft(true, "ember", "seer"))])
		rows.append(["m5 不禁鹰隼 · 烬星 + 星语（目标 35–40%）", _run("m5_final", n, HP5, "", _draft(false, "ember", "seer"))])
		rows.append(["m5 禁鹰隼 · 绯刃 + 回响", _run("m5_final", n, HP5, "", _draft(true, "blade", "echo"))])
	for r in rows:
		var v: Array = r[1]
		print("%-44s %d/%d = %d%%  (平均 %.0f 秒)" % [r[0], v[0], v[1], int(100.0 * v[0] / v[1]), v[2]])
	quit()
