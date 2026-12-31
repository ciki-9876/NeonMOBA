extends RefCounted
## Story scenes (M3): the director, narrative stages, memories and callbacks, person logs and epilogues.
## Content: game/story/scenes_db.gd. A scene is offered like a choice event (game/story/story.gd pending list, the
## "past" choice is taken when the player simulates). State in world["story"]:
##   "stage": {pid: stage}, "stage_log": [{"p", "stage", "t"}], "mem": {pid: {key: {"w", "t"}}},
##   "scenes": {scene id: "S1W3" played or offered}, "scene_missed": {scene id: tag}, "scene_last": {pid: week index}
## Design: docs/design/剧情文本方案评估.md (方案 D) and docs/design/剧情场景规范.md.
const DB = preload("res://game/story/scenes_db.gd")
const WK = preload("res://game/story/weekend_db.gd")
const Rules = preload("res://game/story/rules.gd")
const World = preload("res://game/league/world.gd")

const PER_WEEK := 2          # director scenes offered per week (timeline scenes do not count)
const FILLER_GAP := 3        # a filler scene only when its character has had no scene for this many weeks

static func st(season: Dictionary) -> Dictionary:
	var Story = load("res://game/story/story.gd")
	var s: Dictionary = Story.state(season)
	for k in ["stage", "mem", "scenes", "scene_missed", "scene_last", "cb_used"]:
		if not s.has(k):
			s[k] = {}
	if not s.has("stage_log"):
		s["stage_log"] = []
	return s

static func is_scene(id: String) -> bool:
	return DB.SCENES.has(id) or WK.EVENTS.has(id)

static func get_scene(id: String) -> Dictionary:
	return DB.SCENES.get(id, WK.EVENTS.get(id, {}))

## a pending item is a scene: a written one (scenes_db / weekend_db) or a generated one carried in its context
static func is_scene_item(it: Dictionary) -> bool:
	return (it.get("ctx", {}) as Dictionary).has("scene") or is_scene(str(it["event"]))

static func scene_of(it: Dictionary) -> Dictionary:
	var ctx: Dictionary = it.get("ctx", {})
	if ctx.has("scene"):
		return ctx["scene"]
	return get_scene(str(it["event"]))

# ============================================================ stages and memories
static func stage_of(season: Dictionary, pid: String) -> String:
	var s := st(season)
	if s["stage"].has(pid):
		return str(s["stage"][pid])
	return str(DB.STAGES.get(pid, {}).get("start", ""))

static func set_stage(season: Dictionary, pid: String, stage: String) -> void:
	var s := st(season)
	if stage_of(season, pid) == stage and s["stage"].has(pid):
		return
	if DB.STAGES.has(pid) and not (DB.STAGES[pid]["all"] as Array).has(stage):
		push_warning("scenes: unknown stage %s of %s" % [stage, pid])
	s["stage"][pid] = stage
	var Story = load("res://game/story/story.gd")
	s["stage_log"].append({"p": pid, "stage": stage, "t": Story.when_tag(season)})

static func remember(season: Dictionary, pid: String, key: String, weight: float) -> void:
	var s := st(season)
	if not s["mem"].has(pid):
		s["mem"][pid] = {}
	var Story = load("res://game/story/story.gd")
	var old: Dictionary = s["mem"][pid].get(key, {})
	s["mem"][pid][key] = {"w": maxf(weight, float(old.get("w", 0.0))), "t": str(old.get("t", Story.when_tag(season)))}

static func remembers(season: Dictionary, pid: String, key: String) -> bool:
	return st(season)["mem"].get(pid, {}).has(key)

## the strongest memories of a person that have a callback line: [key...], strongest first (ties: the older first).
## For callbacks (fresh = true) a memory that was already called back counts less, so the same line does not repeat.
static func memories(season: Dictionary, pid: String, only_callbacks := true, fresh := false) -> Array:
	var m: Dictionary = st(season)["mem"].get(pid, {})
	var used: Dictionary = st(season)["cb_used"] if fresh else {}
	var keys := []
	for k in m:
		if not only_callbacks or DB.CALLBACKS.has(k):
			keys.append(str(k))
	keys.sort_custom(func(a, b):
		var wa: float = float(m[a]["w"]) - 1.5 * float(used.get(a, 0))
		var wb: float = float(m[b]["w"]) - 1.5 * float(used.get(b, 0))
		if not is_equal_approx(wa, wb): return wa > wb
		if str(m[a]["t"]) != str(m[b]["t"]): return _tag_n(str(m[a]["t"])) < _tag_n(str(m[b]["t"]))
		return a < b)
	return keys

static func _tag_n(t: String) -> int:
	var i := t.find("W")
	if not t.begins_with("S") or i < 0:
		return 0
	return int(t.substr(1, i - 1)) * 100 + int(t.substr(i + 1))

## a callback slot: "best:<pid>" = that person's strongest memory, otherwise a memory key that must exist
static func callback(season: Dictionary, slot: String) -> String:
	return str(DB.CALLBACKS.get(callback_key(season, slot), ""))

static func callback_key(season: Dictionary, slot: String) -> String:
	if slot.begins_with("best:"):
		var ks := memories(season, slot.substr(5), true, true)
		return str(ks[0]) if not ks.is_empty() else ""
	var parts := slot.split(":")
	if parts.size() == 2 and remembers(season, parts[0], parts[1]) and DB.CALLBACKS.has(parts[1]):
		return parts[1]
	return ""

# ============================================================ director
## start of a stage: offer the due scenes (called by Story.on_stage_start after the timeline)
static func direct(season: Dictionary) -> void:
	if str(season.get("human", "")) == "":
		return
	var s := st(season)
	var Story = load("res://game/story/story.gd")
	var sno: int = int(season.get("no", 1))
	var wk: int = Rules.week_no(season)
	var tag: String = Story.when_tag(season)
	var cands := []
	for id in DB.SCENES:
		var sc: Dictionary = DB.SCENES[id]
		var ss := seasons_of(sc)
		if not ss.has(sno) or s["scenes"].has(id) or s["scene_missed"].has(id):
			continue
		if wk > int(sc.get("to", 99)):
			if sno >= int(ss.max()):
				s["scene_missed"][id] = tag
			continue
		if wk < int(sc.get("from", 1)) or not ready(season, sc):
			continue
		if bool(sc.get("filler", false)) and wk - int(s["scene_last"].get(str(sc["who"]), -99)) < FILLER_GAP:
			continue
		cands.append(id)
	cands.sort_custom(func(a, b):
		if int(DB.SCENES[a].get("prio", 0)) != int(DB.SCENES[b].get("prio", 0)):
			return int(DB.SCENES[a].get("prio", 0)) > int(DB.SCENES[b].get("prio", 0))
		return str(a) < str(b))
	for i in mini(PER_WEEK, cands.size()):
		Story.raise(season, str(cands[i]), {}, "")

## the seasons a scene can be offered in: "s" is one season or (M4-6) a list, e.g. the 世界赛 rival scenes [2, 3, 4, 5, 6];
## a scene is still shown at most once per career
static func seasons_of(sc: Dictionary) -> Array:
	if not sc.has("s"):
		return []
	if typeof(sc["s"]) == TYPE_ARRAY:
		return (sc["s"] as Array).duplicate()
	return [int(sc["s"])]

## the people the 人物 pages list: the three brothers always, anyone else once the story has touched them
## (their stage moved on or they remember something)
static func shown_people(season: Dictionary) -> Array:
	var out := []
	for pid in DB.STAGES:
		if str(pid) in ["hero_pc", "bear", "fish"] or stage_of(season, str(pid)) != str(DB.STAGES[pid]["start"]) or not memories(season, str(pid), false).is_empty():
			out.append(str(pid))
	return out

static func ready(season: Dictionary, sc: Dictionary) -> bool:
	for pid in sc.get("stage", {}):
		if stage_of(season, str(pid)) != str(sc["stage"][pid]):
			return false
	return Rules.all(season, sc.get("if", []))

## a scene is being offered (the director or a timeline entry): mark it so it is not offered twice
static func mark_offered(season: Dictionary, id: String) -> void:
	var s := st(season)
	var Story = load("res://game/story/story.gd")
	s["scenes"][id] = Story.when_tag(season)
	var who: String = str(get_scene(id).get("who", ""))
	if who != "":
		s["scene_last"][who] = Rules.week_no(season) + 100 * int(season.get("no", 1))

## season over: whatever of this season was never offered is missed
static func close_season(season: Dictionary) -> void:
	var s := st(season)
	var Story = load("res://game/story/story.gd")
	for id in DB.SCENES:
		var sc: Dictionary = DB.SCENES[id]
		var ss := seasons_of(sc)
		if not ss.is_empty() and int(ss.max()) <= int(season.get("no", 1)) and not s["scenes"].has(id) and not s["scene_missed"].has(id):
			s["scene_missed"][id] = Story.when_tag(season)

# ============================================================ playing a scene
## the scene as shown: {"scene": true, "id", "title", "show", "bg", "cast", "beats": [{"s", "name", "t"}],
##  "choices": [label], "avail": [bool], "kind": "major"}
static func describe(season: Dictionary, it: Dictionary) -> Dictionary:
	var id: String = str(it["event"])
	var sc: Dictionary = scene_of(it)
	var ctx: Dictionary = it.get("ctx", {})
	var labels := []
	var avail := []
	for c in sc.get("choices", []):
		labels.append(Rules.fill(season, str(c["label"]), ctx))
		avail.append(Rules.all(season, c.get("if", []), ctx))
	if sc.has("title1") and Rules.all(season, [["flag", "first_life"]], ctx):      # nobody has come back from anywhere yet
		sc = sc.merged({"title": sc["title1"]}, true)
	return {"scene": true, "id": id, "title": str(sc.get("title", "")), "show": str(sc.get("show", "cg")), "bg": str(sc.get("bg", "")),
		"cast": sc.get("cast", []), "beats": beats(season, sc.get("beats", []), id, ctx), "choices": labels, "avail": avail, "kind": "major",
		"text": str(sc.get("title", "")), "auto": bool(sc.get("auto", WK.EVENTS.has(id))),
		"burst": bool(sc.get("burst", false))}

## beats with conditions checked, variants picked (fixed per career), callbacks and names filled in
static func beats(season: Dictionary, src: Array, salt: String, ctx := {}) -> Array:
	var out := []
	for i in src.size():
		var b: Dictionary = src[i]
		if not Rules.all(season, b.get("if", []), ctx):
			continue
		var spk: String = str(Rules.arg(b.get("s", ""), ctx))
		var t = Rules.voice(b.get("t", ""), spk)
		if typeof(t) == TYPE_ARRAY:
			var arr: Array = t
			t = arr[abs(hash([int(season["world"].get("seed", 0)), salt, i])) % arr.size()]
		var text: String = str(t)
		var cbk := ""
		if b.has("cb"):
			cbk = callback_key(season, str(b["cb"]))
			if cbk == "":
				if not b.has("alt"):
					continue
				text = str(b["alt"])
			else:
				text = text.replace("{cb}", str(DB.CALLBACKS[cbk]))
		var row := {"s": spk, "name": str(World.person(season["world"], spk).get("handle", World.display_name(season["world"], spk))) if spk != "" else str(b.get("name", "")), "t": Rules.fill(season, text, ctx)}
		if cbk != "":
			row["cb"] = cbk
		out.append(row)
	return out

## the choice the original history took (-1 = the scene has no choices)
static func past_choice(sc: Dictionary) -> int:
	var ch: Array = sc.get("choices", [])
	for i in ch.size():
		if bool(ch[i].get("past", false)):
			return i
	return -1 if ch.is_empty() else 0

## play a scene with a choice (-1 = none): enter effects, then the choice. Returns [news lines, reply beats].
static func play(season: Dictionary, it: Dictionary, choice: int, rng: RandomNumberGenerator) -> Array:
	var sc: Dictionary = scene_of(it)
	var ctx: Dictionary = it.get("ctx", {})
	var used: Dictionary = st(season)["cb_used"]
	for b in beats(season, sc.get("beats", []), str(it["event"]), ctx):
		if b.has("cb"):
			used[b["cb"]] = int(used.get(b["cb"], 0)) + 1
	var lines: Array = Rules.apply(season, sc.get("enter", []), ctx, rng)
	var ch: Array = sc.get("choices", [])
	var reply := []
	if ch.is_empty():
		choice = -1
	else:
		if choice < 0 or choice >= ch.size() or not Rules.all(season, ch[choice].get("if", []), ctx):
			choice = past_choice(sc)
		var c: Dictionary = ch[choice]
		lines.append_array(Rules.apply(season, c.get("effects", []), ctx, rng))
		reply = beats(season, c.get("reply", []), "%s/%d" % [it["event"], choice], ctx)
	return [lines, reply, choice]

# ============================================================ review: coverage, person logs, epilogues
static func coverage(season: Dictionary) -> Dictionary:
	var s := st(season)
	var played := []
	var missed := []
	for id in DB.SCENES:
		if s["scenes"].has(id):
			played.append(id)
		elif s["scene_missed"].has(id):
			missed.append(id)
	return {"played": played, "missed": missed, "total": DB.SCENES.size()}

## 人物志 of a core character: stage history, memories, the epilogue line. review = false (in game): no weights, and
## the epilogue only once the season is over
static func person_log(season: Dictionary, pid: String, review := true) -> Array:
	var s := st(season)
	var out := ["【%s】现阶段：%s" % [World.display_name(season["world"], pid), stage_of(season, pid)]]
	for e in s["stage_log"]:
		if str(e["p"]) == pid:
			out.append("  %s → %s" % [e["t"], e["stage"]])
	var m: Dictionary = s["mem"].get(pid, {})
	for k in memories(season, pid, false):
		if review:
			out.append("  记得：%s（%s，分量 %d）" % [DB.CALLBACKS.get(k, k), m[k]["t"], int(m[k]["w"])])
		else:
			out.append("  记得：%s" % DB.CALLBACKS.get(k, k))
	if review or str(season.get("phase", "")) == "done":
		out.append("  " + epilogue(season, pid))
	return out

static func epilogue(season: Dictionary, pid: String) -> String:
	var lines: Dictionary = DB.EPILOGUES.get(pid, {})
	var text: String = str(lines.get(stage_of(season, pid), ""))
	var ks := memories(season, pid)
	if ks.size() >= 2:
		text += DB.EPILOGUE_CB.replace("{cb1}", str(DB.CALLBACKS[ks[0]])).replace("{cb2}", str(DB.CALLBACKS[ks[1]]))
	elif ks.size() == 1:
		text += DB.EPILOGUE_CB1.replace("{cb1}", str(DB.CALLBACKS[ks[0]]))
	if str(World.person(season["world"], pid).get("gender", "m")) == "f":
		text = text.replace("他会记得", "她会记得").replace("也会记得", "也会记得")
	return Rules.fill(season, text)
