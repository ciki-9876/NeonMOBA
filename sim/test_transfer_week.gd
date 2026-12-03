extends SceneTree
## D20 转会周: the off-season stops between the end of a season and the next one (game/league/season.gd open_window /
## window_plan / next_season).
##   godot --headless --script res://sim/test_transfer_week.gd
const Season = preload("res://game/league/season.gd")
const World = preload("res://game/league/world.gd")
const Story = preload("res://game/story/story.gd")
const Market = preload("res://game/league/market.gd")
const Finance = preload("res://game/league/finance.gd")
const Coach = preload("res://game/league/coach.gd")
const Cast = preload("res://game/league/cast_db.gd")
var fails := 0

func check(name: String, ok: bool, info := "") -> void:
	print(("PASS " if ok else "FAIL ") + name + ("" if info == "" else "  (" + info + ")"))
	if not ok:
		fails += 1

func _done_season(seed: int) -> Dictionary:
	var s: Dictionary = Season.create(seed, {"pick": "mute"})
	var g := 0
	while str(s["phase"]) != "done" and g < 80:
		g += 1
		Story.auto_resolve(s)
		Season.quick_rest(s, false)
		Season.advance(s)
	var n := 0
	while not Story.pending(s).is_empty() and n < 30:
		n += 1
		Story.auto_resolve(s)
	return s

func _initialize() -> void:
	var s := _done_season(5)
	check("S1 is over", str(s["phase"]) == "done" and int(s["no"]) == 1)
	# ------------------------------------------------ the window changes nothing when the player does nothing
	var a: Dictionary = s.duplicate(true)
	var b: Dictionary = s.duplicate(true)
	var na: Dictionary = Season.next_season(a)
	Season.open_window(b)
	Season.window_plan(b)
	Season.window_plan(b)
	var nb: Dictionary = Season.next_season(b)
	check("open window + look at the rumours + close = one-click next season", JSON.stringify(na["world"]) == JSON.stringify(nb["world"]) and JSON.stringify(na["history"]) == JSON.stringify(nb["history"]))
	check("the next season starts normally", int(nb["no"]) == 2 and str(nb["phase"]) == "regular")
	# ------------------------------------------------ the window itself
	var c: Dictionary = s.duplicate(true)
	Season.open_window(c)
	check("the window keeps the season over", str(c["phase"]) == "done" and c.has("window") and Market.window_open(c))
	var again: String = JSON.stringify(c["world"])
	Season.open_window(c)
	check("opening twice does nothing", JSON.stringify(c["world"]) == again)
	var plan: Array = Season.window_plan(c)
	check("window_plan does not change the world", JSON.stringify(c["world"]) == again)
	var ai_player := ""
	var story_qin := false
	for x in plan:
		if str(x["src"]) == "ai" and str(x["kind"]) == "player" and ai_player == "":
			ai_player = str(x["id"])
		if str(x["id"]) == "qin" and str(x["kind"]) == "coach" and str(x["to"]) == "sky":
			story_qin = true
	print("  plan: ", plan.size(), " entries, e.g. ", plan.slice(0, 4))
	check("rumours list AI clubs' free-agent signings", ai_player != "")
	check("rumours list the story move 秦岚 → 天穹 while she is free", story_qin or str(c["world"]["staff"]["qin"].get("team", "")) != "")
	# ------------------------------------------------ the human club signs a rumoured player first
	var w: Dictionary = c["world"]
	var h: String = str(c["human"])
	Finance.club(w)["money"] = 999999
	var roster: Array = World.team(w, h)["players"]
	if roster.size() >= World.ROSTER:
		for pid in roster.duplicate():
			if str(pid) != Cast.PROTAGONIST:
				var rel: Dictionary = Market.release(c, str(pid))
				check("make room: release a player", bool(rel["ok"]), str(rel))
				break
	var p: Dictionary = w["players"][ai_player]
	p["sat"] = 100.0
	var r: Dictionary = Market.offer(c, {"pid": ai_player, "fee": Market.signing_fee(p), "pay": "high", "years": 2})
	check("a rumoured free agent can be signed first", bool(r["ok"]), str(r))
	if bool(r["ok"]):
		var still := false
		for x in Season.window_plan(c):
			if str(x["id"]) == ai_player:
				still = true
		check("a player signed in the window drops out of the rumours", not still)
	# ------------------------------------------------ the human club hires 秦岚 first
	var qin_free: bool = str(w["staff"]["qin"].get("team", "")) == ""
	if qin_free:
		w.get("story", {}).get("flags", {})["qin_interest"] = true
		var hr: Dictionary = Coach.hire(c, "qin")
		check("秦岚 can be hired in the window", bool(hr["ok"]), str(hr))
	var nc: Dictionary = Season.next_season(c)
	if bool(r["ok"]):
		check("the signed player is still ours next season", str(nc["world"]["players"][ai_player]["team"]) == h)
	if qin_free:
		check("秦岚 stays with us: the story move to 天穹 no longer happens", str(nc["world"]["staff"]["qin"].get("team", "")) == h, str(nc["world"]["staff"]["qin"].get("team", "")))
	print("RESULT ", "OK" if fails == 0 else "FAILED", " (", fails, " failed)")
	quit(1 if fails > 0 else 0)
