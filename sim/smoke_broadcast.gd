extends SceneTree
## UI smoke test of M4-5 转播包装: my series from the full-screen broadcast screens — map veto, 4 选 3 lineup, hero draft
## (with the countdown running out once), a watched map with the broadcast HUD (scorebug, economy, commentary), the
## series result screen, and back to the hub. Any SCRIPT ERROR is a bug.
##   godot --headless --fixed-fps 60 --script res://sim/smoke_broadcast.gd
##   SHOTS=1 xvfb-run -a godot --fixed-fps 60 --script res://sim/smoke_broadcast.gd      (screenshots in /tmp/m45_*.png)
const C = preload("res://game/consts.gd")
const Season = preload("res://game/league/season.gd")
const Series = preload("res://game/league/series.gd")
const Draft = preload("res://game/league/draft.gd")
const Story = preload("res://game/story/story.gd")
var main: Node
var f := 0
var fails := 0
var t: Dictionary = {}
var phase := "boot"
var wait := 0
var n := 0
var shots := {}
var saw_comment := false
var saw_eco := false
var timeout_done := false
var step_before := -1
var preview_hid := ""
var preview_step := -1
var s2: Dictionary = {}
var s3: Dictionary = {}

func _initialize() -> void:
	load("res://game/save.gd").delete()
	main = load("res://main.tscn").instantiate()
	root.add_child(main)

func check(name: String, ok: bool, info := "") -> void:
	print(("PASS " if ok else "FAIL ") + name + ("" if info == "" else "  (" + info + ")"))
	if not ok:
		fails += 1

func key(k: Key) -> void:
	for pressed in [true, false]:
		var ev := InputEventKey.new()
		ev.keycode = k
		ev.physical_keycode = k
		ev.pressed = pressed
		Input.parse_input_event(ev)

func shot(name: String) -> void:
	if OS.get_environment("SHOTS") != "" and not shots.has(name):
		shots[name] = true
		root.get_texture().get_image().save_png("/tmp/m45_%s.png" % name)

func go(p: String, w := 0) -> void:
	phase = p
	wait = w
	n = 0

func _process(_d: float) -> bool:
	f += 1
	var lg = main.lg
	if f > 8 and lg.shell.playing():
		lg.shell._close()
	if wait > 0:
		wait -= 1
		return false
	n += 1
	match phase:
		"boot":
			if f == 5:
				main.mnu.open_league()
			elif f == 8:
				t = Season.create(91, {"pick": "mute"})
				while not Story.pending(t).is_empty():
					Story.auto_resolve(t)
				lg.season = t
				lg.prologue_stage = 0
				lg.view = "hub"
				lg.shell.set_device("pc")
				var hs: Dictionary = Season.human_series(t)
				check("the human club has a series", not hs.is_empty())
				lg._open_series(hs)
				check("the broadcast overlay is up", lg.bc.visible() and lg.bc.stage == "veto", lg.bc.stage)
				go("veto", 3)
		"veto":
			var v: Dictionary = lg.cur["veto"]
			if Draft.veto_action(v) == "done":
				go("lineup", 2)
			elif Draft.veto_side(v) == lg.human_side:
				shot("veto")
				check("veto: a countdown is armed on the human turn", lg.bc.t_active and lg.bc.t_left > 20.0, str(lg.bc.t_left))
				lg._human_veto(str(Draft.veto_left(v)[0]))
				wait = 3
			elif n > 600:
				check("veto finishes", false)
				go("done")
		"lineup":
			check("lineup stage on screen", lg.bc.stage == "lineup", lg.bc.stage)
			check("no countdown while the lineup is chosen", not lg.bc.t_active)
			shot("lineup")
			lg._start_map_draft()
			go("draft", 3)
		"draft":
			var d: Dictionary = lg.cur["draft"]
			if Draft.done(d):
				check("draft screen shows the finished draft", lg.bc.stage == "draft")
				go("draftdone", 3)
			elif int(Draft.current(d)[1]) == lg.human_side:
				if not timeout_done:
					timeout_done = true
					step_before = int(d["step"])
					shot("draft_ban")
					check("draft: countdown armed", lg.bc.t_active and lg.bc.t_left > 25.0, str(lg.bc.t_left))
					lg.bc.t_left = 0.02
					wait = 6
					return false
				if step_before >= 0:
					check("the countdown running out plays the AI suggestion", int(d["step"]) > step_before, "%d -> %d" % [step_before, int(d["step"])])
					step_before = -1
				if int(d["step"]) >= 6:
					shot("draft_pick")
				if str(Draft.current(d)[0]) == "pick" and preview_hid == "":
					# a real-client pick: the first click previews, the second click on the same card locks it in
					preview_hid = str(Draft.available(d, lg.human_side, "pick")[0])
					preview_step = int(d["step"])
					lg.bc._choose(preview_hid)
					check("draft: the first click only previews", int(d["step"]) == preview_step and lg.bc.sel == preview_hid)
					wait = 3
					return false
				if preview_hid != "" and lg.bc.sel == preview_hid:
					shot("draft_preview")
					lg.bc._choose(preview_hid)
					check("draft: the second click locks the preview", int(d["step"]) == preview_step + 1 and (d["taken"] as Dictionary).has(preview_hid))
					wait = 3
					return false
				lg._human_draft(str(Draft.available(d, lg.human_side, str(Draft.current(d)[0]))[0]))
				wait = 3
			elif n > 900:
				check("draft finishes", false)
				go("done")
		"draftdone":
			shot("draft_done")
			lg._play_map(false)
			check("the overlay is hidden for the match", not lg.bc.visible())
			go("match")
		"match":
			var hd = lg.hd
			if lg.gm.state == C.S.PLAY and hd.bc_watch:
				if hd.bc_cmt.text != "":
					saw_comment = true
				if hd.bc_eco.text != "":
					saw_eco = true
				if n == 200:
					shot("watch_buy")
				if n == 700:
					shot("watch_live")
				if n > 1500 and saw_comment:
					check("watch: commentary appeared", saw_comment)
					check("watch: economy panel filled", saw_eco)
					check("watch: scorebug has the series label", hd.bc_bug.text.contains("BO3") or hd.bc_bug.text.contains("BO1"), hd.bc_bug.text.substr(0, 80))
					lg._skip_live_map()
					go("after", 3)
			elif n > 3000:
				check("the watched match starts", false, str(lg.gm.state))
				go("done")
		"after":
			check("the map was recorded", (lg.cur["maps"] as Array).size() == 1 and not lg.in_match)
			check("the overlay is back with the map result", lg.bc.visible() and lg.bc.stage == "map", lg.bc.stage)
			shot("after_map")
			lg.bc._ack_map()
			check("continue: the next map's lineup", lg.bc.stage == "lineup", lg.bc.stage)
			lg._skip_series()
			check("series done", Series.done(lg.cur))
			check("result screen", lg.bc.visible() and lg.bc.stage == "result", lg.bc.stage)
			go("result", 4)
		"result":
			shot("result")
			lg._back_to_hub()
			check("hub: overlay hidden", not lg.bc.visible())
			go("others", 2)
		"others":
			# a series of two other clubs (watching): the screens without a human side
			var ids := []
			for tm in t["world"]["teams"]:
				if str(tm["id"]) != "spark" and (ids.size() < 2):
					ids.append(str(tm["id"]))
			s2 = Series.create("watch1", ids[0], ids[1], "regular", 0)
			lg.cur = s2
			lg.human_side = -1
			lg.view = "series"
			lg.refresh()
			check("others: veto screen without a human side", lg.bc.visible() and lg.bc.stage == "veto" and not lg.bc.t_active)
			go("others_veto", 2)
		"others_veto":
			shot("others_veto")
			var rng := Season.rng_of(t)
			Series.ai_veto(s2, t, rng)
			lg.refresh()
			check("others: lineup screen (roster of both clubs)", lg.bc.stage == "lineup")
			go("others_lineup", 2)
		"others_lineup":
			shot("others_lineup")
			var rng2 := Season.rng_of(t)
			lg._start_map_draft()
			Series.ai_draft(s2, t["world"], rng2)
			lg.refresh()
			check("others: finished draft with a watch button", lg.bc.stage == "draft" and Draft.done(s2["draft"]))
			go("others_draft", 2)
		"others_draft":
			shot("others_draft")
			go("bo1", 2)
		"bo1":
			# 世界赛 group stage: BO1
			s3 = Series.create("bo1", "spark", "sky", "group", 0)
			s3["best_of"] = 1
			s3["veto"]["bo"] = 1
			s3["league"] = "worlds"
			lg.cur = s3
			lg.human_side = 0
			lg.view = "series"
			lg.refresh()
			check("BO1: one map step", lg.bc.stage == "veto" and lg.bc.t_active)
			go("bo1_veto", 2)
		"bo1_veto":
			lg.bc._choose(str(Draft.veto_left(s3["veto"])[0]))
			check("BO1: a map click only previews", lg.bc.stage == "veto" and lg.bc.sel != "")
			go("bo1_veto2", 2)
		"bo1_veto2":
			shot("bo1_veto")
			lg.bc._lock()
			check("BO1: the veto is over after one pick", lg.bc.stage == "lineup", lg.bc.stage)
			s3["maps"].append({"map": str(s3["veto"]["maps"][0]), "score": [4, 2], "winner": 0, "winner_tid": "spark", "players": {}, "mvp": "", "picks": [["a", "b", "c"], ["a", "b", "c"]], "bans": [[], []]})
			s3["winner"] = "spark"
			s3["score"] = [1, 0]
			lg.refresh()
			check("BO1: result screen without player stats does not break", lg.bc.stage == "result")
			go("bo1_result", 2)
		"bo1_result":
			shot("bo1_result")
			go("done")
		"done":
			print("RESULT %s (%d failed)" % ["OK" if fails == 0 else "FAILED", fails])
			quit(1 if fails > 0 else 0)
	return false
