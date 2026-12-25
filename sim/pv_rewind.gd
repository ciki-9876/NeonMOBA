extends SceneTree
## 回合重来的实验 (game/rewind.gd): 我方输掉的回合重打一次，看第二次赢多少、对手照旧打多久。主角也由 AI 打。
##   --arm same     什么都不改（对照：应当 0% 赢，结果完全一样）
##   --arm luck     只换我方三个人的随机数（等于「再打一次」，不利用记忆）
##   --arm lane     另外让我方换一条路线（粗糙地利用记忆：绕开上次的路）
##   godot --headless --path . --script res://sim/pv_rewind.gd -- --arm luck --games 40 --seed 500 [--them 11] [--map core_pillars]
const MatchT = preload("res://game/match.gd")
const C = preload("res://game/consts.gd")
const Profiles = preload("res://game/profiles.gd")
var opt := {"arm": "luck", "games": "40", "seed": "500", "map": "core_pillars", "me": "11", "them": "11"}

func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	for i in range(0, a.size() - 1, 2):
		opt[a[i].trim_prefix("--")] = a[i + 1]
	var gm := MatchT.new()
	root.add_child(gm)
	var tries := 0
	var wins := 0
	var held := []
	var all_gone := []
	var len0 := 0.0
	for gi in int(opt["games"]):
		var sd: int = int(opt["seed"]) + gi
		gm.reseed(sd)
		var ta := ["", "", ""]
		var tb := ["", "", ""]
		gm._fill_random(ta)
		gm._fill_random(tb)
		var ps := []
		for tm in 2:
			var t := []
			for i in 3:
				t.append(Profiles.make("P", int(opt["me" if tm == 0 else "them"]), {str((ta if tm == 0 else tb)[i]): 60.0}, {}))
			ps.append(t)
		gm._start_rounds(ta, tb, 1, sd, {"human": false, "map": opt["map"], "rewind": 99, "profiles": ps, "runes": [{}, {}]})
		var done := -1
		var steps := 0
		while gm.state == C.S.PLAY and steps < 90000:
			gm.step(MatchT.DT)
			steps += 1
			var r = gm.rounds
			if r.phase == "post" and not gm.rewind.again and done != r.round_n and r.last_winner == 1:
				done = r.round_n
				len0 += float(gm.rewind.rec["len"])
				gm.rewind.use(true)
				_replay(gm, sd * 31 + r.round_n)
				tries += 1
				if r.last_winner == 0:
					wins += 1
				var last := 0.0
				for h in gm.rewind.foes():
					var x: float = float(gm.rewind.broken.get(h.uid, r.history.back()["live"]))
					held.append(x)
					last = maxf(last, x)
				all_gone.append(last)
	held.sort()
	all_gone.sort()
	var p: float = float(wins) / maxf(1.0, tries)
	print("RESULT arm=%s them=%s map=%s rounds=%d won=%.1f%% ±%.1f  held median %.1f s (%.1f - %.1f)  last one %.1f s  first try %.1f s" % [opt["arm"], opt["them"], opt["map"], tries, p * 100.0,
		196.0 * sqrt(p * (1.0 - p) / maxf(1.0, tries)), held[held.size() / 2], held[held.size() / 4], held[held.size() * 3 / 4], all_gone[all_gone.size() / 2], len0 / maxf(1.0, tries)])
	quit()

func _replay(gm: MatchT, sd: int) -> void:
	var r = gm.rounds
	var arm: String = opt["arm"]
	var fresh := false
	while r.phase != "post" and gm.state == C.S.PLAY:
		gm.step(MatchT.DT)
		if r.phase == "live" and not fresh and arm != "same":
			fresh = true
			for h in gm.heroes:
				if h.team == 0:
					h.ai.rnd.seed = sd * 7 + h.uid
					h.ai._rolls = {}
			gm.brains[0].rnd.seed = sd * 7 + 3
			if arm == "lane":
				var st: Array = gm.terrain.stages_for(0)
				gm.brains[0].lane = (gm.brains[0].lane + 1 + sd % maxi(1, st.size() - 1)) % st.size()
				gm.brains[0].lane_brush = gm.terrain.brush_at(st[gm.brains[0].lane])
