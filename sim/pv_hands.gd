extends SceneTree
## D35 手感校准：同一批种子，比较「主角由 AI 按能力 X 打」和「固定水平的 AI 通过能力 X 的手来打」（game/hands.gd）的胜率。
##   godot --headless --path . --script res://sim/pv_hands.gd -- --mode ai|hands --x 5 --games 60 --skill 14
const MatchT = preload("res://game/match.gd")
const C = preload("res://game/consts.gd")
const Profiles = preload("res://game/profiles.gd")
var opt := {"mode": "ai", "x": "11", "games": "40", "seed": "900", "skill": "14"}

func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	for i in range(0, a.size() - 1, 2):
		opt[a[i].trim_prefix("--")] = a[i + 1]
	var gm := MatchT.new()
	root.add_child(gm)
	var wins := 0
	var n := int(opt["games"])
	var fired := 0.0
	var hit := 0.0
	var dmg := 0.0
	var all := 0.0
	for gi in n:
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
				t.append(Profiles.make("P", 11, {str((ta if tm == 0 else tb)[i]): 60.0}, {}))
			ps.append(t)
		var slot: int = gi % 3
		var hero: String = str(ta[slot])
		var px: Dictionary = Profiles.make("X", 11, {hero: 60.0}, {})
		var me: Dictionary = Profiles.make("me", 11, {hero: 60.0}, {})
		for k in ["reaction", "mechanics", "awareness", "decision"]:
			px["attrs"][k] = int(opt["x"])
			me["attrs"][k] = int(opt["skill"])
		var hands: bool = str(opt["mode"]) == "hands"
		ps[0][slot] = me if hands else px
		gm._start_rounds(ta, tb, 1, sd, {"human": false, "map": ["core_pillars", "core_gate"][gi % 2], "profiles": ps, "runes": [{}, {}], "player_slot": slot, "hands": hands, "hands_ai": hands, "hands_profile": px})
		var steps := 0
		while gm.state == C.S.PLAY and steps < 90000:
			gm.step(MatchT.DT)
			steps += 1
		fired += float(gm.player.stats.get("atk_fired", 0.0)) if not bool(gm.player.def["melee"]) else 0.0
		hit += float(gm.player.stats.get("atk_hit", 0.0)) if not bool(gm.player.def["melee"]) else 0.0
		dmg += float(gm.player.stats.get("dmg_hero", 0.0))
		for h in gm.heroes:
			all += float(h.stats.get("dmg_hero", 0.0))
		if gm.winner == 0:
			wins += 1
	print("RESULT %s x=%s skill=%s games=%d win=%.1f%% hit=%.1f%% dmg_share=%.1f%%" % [opt["mode"], opt["x"], opt["skill"], n, 100.0 * wins / n, 100.0 * hit / maxf(1.0, fired), 100.0 * dmg / maxf(1.0, all)])
	quit()
