extends RefCounted
## M4-2 局外成长 (轻量版): 前世记忆 (points earned when a career ends), the unlock tree, the hall of fame, and the archive
## user://meta.sav (separate from the league save). Pure rules; ui/league_ui.gd shows the 记忆空间.
## The unlocks only change the start of a career (Season.create opts "meta": [node ids]); they never touch the rules.
## Design: docs/design/局外成长设计.md
const World = preload("res://game/league/world.gd")
const Finance = preload("res://game/league/finance.gd")
const Story = preload("res://game/story/story.gd")
const Cast = preload("res://game/league/cast_db.gd")

const VERSION := 1
const MAGIC := "NEONDRIFT-META"
const HALL_MAX := 50
## the archive file; tests point it elsewhere
static var path := "user://meta.sav"

## ending id -> points, best first
const ENDING_POINTS := {"world_champ": 60, "world_final": 45, "pro_champ": 35, "world_stage": 30, "pro_team": 20, "sec_team": 10, "bankrupt": 5}
const ENDING_ORDER := ["world_champ", "world_final", "pro_champ", "world_stage", "pro_team", "sec_team", "bankrupt"]
const FIRST_BONUS := 0.5       # +50% of the ending points the first time that ending is reached
const BANKRUPT_MULT := 0.5

## achievement points: [per time, cap in times]
const ACH := {"city": [3, 1], "up": [5, 2], "pro_title": [8, 3], "worlds": [5, 3], "worlds_title": [15, 2], "changed": [2, 10], "brother": [5, 2], "finish": [5, 1]}

## the unlock tree. "ready": false = the effect does not exist yet (hidden from the tree).
const NODES := {
	"recall1": {"name": "记得更多 I", "branch": "记忆", "cost": 20, "req": "", "ready": true,
		"desc": "King、阿岩、Mute、Taro 这 4 条笔记，开局就想得起来（原本要见到本人才想起）。"},
	"recall2": {"name": "记得更多 II", "branch": "记忆", "cost": 40, "req": "recall1", "ready": true,
		"desc": "S2 才想起的 3 条笔记（Rex、天穹三连冠、速联科技）和秦岚那一条，开局就知道。"},
	"money1": {"name": "周叔的积蓄 I", "branch": "资金", "cost": 15, "req": "", "ready": true, "desc": "起始资金 +5000。"},
	"money2": {"name": "周叔的积蓄 II", "branch": "资金", "cost": 35, "req": "money1", "ready": true, "desc": "起始资金再 +5000（合计 +10000）。"},
	"feel1": {"name": "前世的手感 I", "branch": "手感", "cost": 25, "req": "", "ready": true,
		"desc": "星火开局就有符文页：四名队员的擅长英雄，三种属性符文各 1 层（相当于职业联赛中游的队）。"},
	"feel2": {"name": "前世的手感 II", "branch": "手感", "cost": 50, "req": "feel1", "ready": true,
		"desc": "符文各 2 层（相当于职业联赛的豪门）。"},
	"eye": {"name": "看人的眼光", "branch": "识人", "cost": 20, "req": "", "ready": true,
		"desc": "选第四人时能看到每个候选人的潜力范围；路人候选人多 1 名。"},
	"bond": {"name": "兄弟情", "branch": "羁绊", "cost": 20, "req": "", "ready": true,
		"desc": "开局时江驰和大熊、小鱼的关系 +15，两人的满意度 +10。"},
	"oldman": {"name": "网吧老人的笔记", "branch": "教练", "cost": 40, "req": "recall1", "ready": true,
		"desc": "网吧角落里的老人「钟伯」开局就可以聘为主教练：周薪最低，训练 17、心态 18，技能「静水」「百变」。"},
}
const NODE_ORDER := ["recall1", "recall2", "money1", "money2", "feel1", "feel2", "eye", "bond", "oldman"]

const RECALL1 := ["n_king", "n_rock", "n_mute", "n_taro"]
const RECALL2 := ["n_rex", "n_sky_dyn", "n_sulian", "n_qin"]
const START_MONEY_STEP := 5000
const BOND_REL := 15.0
const BOND_SAT := 10.0

# ============================================================ the tree
static func visible_nodes() -> Array:
	var out := []
	for id in NODE_ORDER:
		if bool(NODES[id]["ready"]):
			out.append(id)
	return out

static func total_cost() -> int:
	var t := 0
	for id in visible_nodes():
		t += int(NODES[id]["cost"])
	return t

## "unlocked" | "buyable" | "locked" (the node before it is missing) | "poor" (not enough 前世记忆)
static func node_state(arch: Dictionary, id: String) -> String:
	if (arch["unlocked"] as Array).has(id):
		return "unlocked"
	var req: String = str(NODES[id]["req"])
	if req != "" and not (arch["unlocked"] as Array).has(req):
		return "locked"
	return "buyable" if int(arch["memory"]) >= int(NODES[id]["cost"]) else "poor"

static func buy(arch: Dictionary, id: String) -> bool:
	if not NODES.has(id) or not bool(NODES[id]["ready"]) or node_state(arch, id) != "buyable":
		return false
	arch["memory"] = int(arch["memory"]) - int(NODES[id]["cost"])
	arch["unlocked"].append(id)
	return true

## the nodes a new career may switch on: only unlocked ones, in tree order
static func usable(arch: Dictionary, wanted: Array) -> Array:
	var out := []
	for id in NODE_ORDER:
		if wanted.has(id) and (arch["unlocked"] as Array).has(id) and bool(NODES[id]["ready"]):
			out.append(id)
	return out

# ============================================================ effects at the start of a career
## called by Season.create right after the world is built (and the notes of the start are known)
static func apply(season: Dictionary, nodes: Array) -> void:
	var w: Dictionary = season["world"]
	var st := Story.state(season)
	if nodes.has("recall1"):
		for n in RECALL1:
			st["known"][n] = true
	if nodes.has("recall2"):
		for n in RECALL2:
			st["known"][n] = true
	var rich := 0
	if nodes.has("money1"):
		rich += START_MONEY_STEP
	if nodes.has("money2"):
		rich += START_MONEY_STEP
	if rich > 0:
		Finance.club(w)["money"] = int(Finance.club(w)["money"]) + rich      # savings, not an income line
	var layers := 2 if nodes.has("feel2") else (1 if nodes.has("feel1") else 0)
	if layers > 0:
		var t := World.team(w, str(season["human"]))
		for pid in t["players"]:
			for hid in w["players"][pid]["sig"]:
				t["runes"][hid] = {"r_vital": layers, "r_edge": layers, "r_guard": layers}
	if nodes.has("bond"):
		for b in ["bear", "fish"]:
			if w["players"].has(b):
				World.add_rel(w, Cast.PROTAGONIST, b, BOND_REL)
				w["players"][b]["sat"] = clampf(float(w["players"][b].get("sat", 70.0)) + BOND_SAT, 0.0, 100.0)

# ============================================================ settling a finished career
## the points of a finished career, without touching the archive:
## {"total", "lines": [[text, points]], "ending": id, "ending_title", "first": bool, "bankrupt": bool, "changed": n, "brothers": n}
static func settle(season: Dictionary, arch := {}) -> Dictionary:
	var Career = load("res://game/league/career.gd")
	var end: Dictionary = Career.ending(season)
	var eid: String = str(end["id"])
	var bankrupt: bool = eid == "bankrupt"
	var tt: Dictionary = Career.totals(season)
	var lines := []
	var base: int = int(ENDING_POINTS[eid])
	lines.append(["结局「%s」" % end["title"], base])
	var first: bool = not arch.is_empty() and not (arch["endings_seen"] as Array).has(eid)
	if first:
		lines.append(["第一次走到这个结局（+50%）", int(floor(base * FIRST_BONUS))])
	var city := false
	var ups := 0
	for r in Career.seasons(season):
		if str(r.get("city", "")) == "冠军":
			city = true
		if bool(r.get("up", false)):
			ups += 1
	_ach(lines, "city", 1 if city else 0, "城市赛冠军")
	_ach(lines, "up", ups, "升入职业联赛")
	_ach(lines, "pro_title", int(tt["pro_titles"]), "职业联赛冠军")
	_ach(lines, "worlds", int(tt["worlds_apps"]), "参加世界赛")
	_ach(lines, "worlds_title", int(tt["worlds_titles"]), "世界赛冠军")
	var changed := 0
	for n in Story.notes(season):
		if str(n["status"]) == "changed":
			changed += 1
	_ach(lines, "changed", changed, "改写历史（笔记变成「已改变」）")
	var h: String = str(season["human"])
	var bros := 0
	for b in ["bear", "fish"]:
		if season["world"]["players"].has(b) and str(season["world"]["players"][b]["team"]) == h:
			bros += 1
	_ach(lines, "brother", bros, "留住兄弟")
	if not bankrupt and int(season["no"]) >= int(load("res://game/league/season.gd").LAST_SEASON):
		_ach(lines, "finish", 1, "撑到最后")
	var total := 0
	for l in lines:
		total += int(l[1])
	if bankrupt:
		total = int(floor(total * BANKRUPT_MULT))
		lines.append(["破产：总数折半", total - _sum(lines)])
	return {"total": total, "lines": lines, "ending": eid, "ending_title": str(end["title"]), "first": first, "bankrupt": bankrupt,
		"changed": changed, "brothers": bros}

static func _sum(lines: Array) -> int:
	var t := 0
	for l in lines:
		t += int(l[1])
	return t

static func _ach(lines: Array, key: String, times: int, label: String) -> void:
	var n: int = mini(times, int(ACH[key][1]))
	if n <= 0:
		return
	lines.append([label if n == 1 and int(ACH[key][1]) == 1 else "%s ×%d" % [label, n], n * int(ACH[key][0])])

## settle the career once (by season["career"]["id"]) into the archive: points, the ending seen, a hall of fame entry.
## Returns the settle() result plus "claimed": false when this career had been settled before (nothing is added then).
static func claim(season: Dictionary, arch: Dictionary, now := 0) -> Dictionary:
	var cid: String = str(season.get("career", {}).get("id", ""))
	var res := settle(season, arch)
	if cid != "" and (arch["claimed"] as Array).has(cid):
		res["claimed"] = false
		return res
	res["claimed"] = true
	arch["memory"] = int(arch["memory"]) + int(res["total"])
	arch["earned"] = int(arch["earned"]) + int(res["total"])
	if not (arch["endings_seen"] as Array).has(res["ending"]):
		arch["endings_seen"].append(res["ending"])
	if cid != "":
		arch["claimed"].append(cid)
	note_people(arch, season)
	_people_epilogues(arch, season, int(arch["lives"]) + 1)
	arch["lives"] = int(arch["lives"]) + 1
	arch["hall"].append(_hall_entry(season, res, int(arch["lives"]), now))
	while (arch["hall"] as Array).size() > HALL_MAX:
		var worst := 0
		for i in (arch["hall"] as Array).size():
			if int(arch["hall"][i]["points"]) < int(arch["hall"][worst]["points"]):
				worst = i
		arch["hall"].remove_at(worst)
	return res

static func _hall_entry(season: Dictionary, res: Dictionary, life: int, now: int) -> Dictionary:
	var Career = load("res://game/league/career.gd")
	var Scenes = load("res://game/story/scenes.gd")
	var tt: Dictionary = Career.totals(season)
	var career: Dictionary = season.get("career", {})
	var pick: String = str(career.get("pick", ""))
	var w: Dictionary = season["world"]
	return {"life": life, "date": now, "ending": res["ending"], "title": res["ending_title"], "seasons": int(season["no"]),
		"worlds_titles": int(tt["worlds_titles"]), "pro_titles": int(tt["pro_titles"]), "sec_titles": int(tt["sec_titles"]),
		"pick": World.display_name(w, pick) if pick != "" else "", "bear": Scenes.stage_of(season, "bear"), "fish": Scenes.stage_of(season, "fish"),
		"changed": int(res["changed"]), "points": int(res["total"]), "nodes": (career.get("meta", []) as Array).duplicate()}

# ============================================================ D45 图鉴「人物」: the people met, across lives
## arch["people"] = {pid: {"first": life number it was first met in, "when": "S1 第 3 周", "lives": [life numbers],
##                         "last": text of how the last settled life ended for this person ("" before any)}}
## Only people of the story (core players, the staff who appear in scenes, the foreign rivals) are recorded, and only
## once the player has met them, so the codex never shows someone from later in the story ahead of time.

## every person the codex can show, in display order
static func people_ids() -> Array:
	var Scenes_DB = load("res://game/story/scenes_db.gd")
	var in_scenes := {}
	for id in Scenes_DB.SCENES:
		for c in Scenes_DB.SCENES[id].get("cast", []):
			in_scenes[str(c)] = true
	var out := []
	for pid in Cast.CORE:
		out.append(str(pid))
	for sid in Cast.STAFF:
		if bool(Cast.STAFF[sid].get("story", false)) or in_scenes.has(str(sid)):
			out.append(str(sid))
	for rid in Cast.RIVALS:
		out.append(str(rid))
	return out

## {"name", "handle", "tagline", "kind": 选手 / 教练 / 老板 / … , "role", "team", "gender"} from the cast tables
static func person_info(pid: String) -> Dictionary:
	if Cast.CORE.has(pid):
		var c: Dictionary = Cast.CORE[pid]
		return {"name": str(c.get("name", "")), "handle": str(c.get("handle", "")), "tagline": str(c.get("tagline", "")), "kind": "选手",
			"role": str(c.get("role", "")), "team": str(c.get("team", "")), "gender": str(c.get("gender", "m"))}
	if Cast.STAFF.has(pid):
		var st: Dictionary = Cast.STAFF[pid]
		var kinds := {"coach": "教练", "owner": "老板", "media": "媒体", "family": "家人", "friend": "朋友", "sponsor": "赞助商"}
		return {"name": str(st.get("name", "")), "handle": str(st.get("handle", "")), "tagline": str(st.get("tagline", "")),
			"kind": str(kinds.get(str(st.get("kind", "")), "身边的人")), "role": "", "team": str(st.get("team", "")), "gender": str(st.get("gender", "m"))}
	if Cast.RIVALS.has(pid):
		var r: Dictionary = Cast.RIVALS[pid]
		return {"name": str(r.get("name", "")), "handle": pid.capitalize(), "tagline": str(r.get("tagline", "")), "kind": "外赛区宿敌",
			"role": "", "team": str(r.get("club", "")), "gender": "m"}
	return {}

## the people of the codex met in this career: shown in the story, in a scene, in the club, or across the table in a series
static func met_in(season: Dictionary) -> Array:
	var Scenes = load("res://game/story/scenes.gd")
	var Scenes_DB = load("res://game/story/scenes_db.gd")
	var known := {}
	for pid in people_ids():
		known[pid] = true
	var met := {}
	for pid in Scenes.shown_people(season):
		met[str(pid)] = true
	var st: Dictionary = season.get("world", {}).get("story", {})
	for id in st.get("scenes", {}):
		for c in Scenes_DB.SCENES.get(id, {}).get("cast", []):
			met[str(c)] = true
	var w: Dictionary = season.get("world", {})
	var human: String = str(season.get("human", ""))
	var clubs := {human: true}
	for s in season.get("done", []):
		if str(s.get("a", "")) == human or str(s.get("b", "")) == human:
			clubs[str(s["a"])] = true
			clubs[str(s["b"])] = true
	for t in w.get("teams", []):
		if clubs.has(str(t.get("id", ""))):
			for pid in t.get("players", []):
				met[str(pid)] = true
			if str(t.get("coach", "")) != "":
				met[str(t["coach"])] = true
	var out := []
	for pid in people_ids():
		if met.has(pid):
			out.append(pid)
	return out

## record the people met so far in this career; true when the archive changed (then it needs saving)
static func note_people(arch: Dictionary, season: Dictionary) -> bool:
	if not arch.has("people"):
		arch["people"] = {}
	var life: int = int(arch.get("lives", 0)) + 1
	var when := "S%d 第 %d 周" % [int(season.get("no", 1)), maxi(1, int(season.get("week", 0)))]
	var changed := false
	for pid in met_in(season):
		var e: Dictionary = arch["people"].get(pid, {})
		if e.is_empty():
			e = {"first": life, "when": when, "lives": [], "last": ""}
			arch["people"][pid] = e
			changed = true
		if not (e["lives"] as Array).has(life):
			e["lives"].append(life)
			changed = true
	return changed

## people met outside a career (the tutorial's past life): recorded with their own "when"
static func note_met(arch: Dictionary, pids: Array, when: String) -> void:
	if not arch.has("people"):
		arch["people"] = {}
	var life: int = int(arch.get("lives", 0)) + 1
	var ok := {}
	for pid in people_ids():
		ok[pid] = true
	for pid in pids:
		if ok.has(str(pid)) and not arch["people"].has(str(pid)):
			arch["people"][str(pid)] = {"first": life, "when": when, "lives": [], "last": ""}

## a life is settled: keep where each person ended up (their 人物志 epilogue, or the story's ending for them)
static func _people_epilogues(arch: Dictionary, season: Dictionary, life: int) -> void:
	var Scenes = load("res://game/story/scenes.gd")
	var Scenes_DB = load("res://game/story/scenes_db.gd")
	var ends: Dictionary = Story.endings(season)
	for pid in arch["people"]:
		var e: Dictionary = arch["people"][pid]
		if not (e["lives"] as Array).has(life):
			continue
		var text := ""
		if Scenes_DB.STAGES.has(pid):
			text = Scenes.epilogue(season, str(pid))
		elif ends.has(pid):
			text = str(ends[pid])
		if text != "":
			e["last"] = text
			e["last_life"] = life

# ============================================================ records for the hall of fame page
## {"best_ending": id|"", "worlds_titles": max, "changed": max, "naked_best": id|"", "endings_seen": n of 7}
static func records(arch: Dictionary) -> Dictionary:
	var best := ENDING_ORDER.size()
	var naked := ENDING_ORDER.size()
	var wt := 0
	var ch := 0
	for e in arch["hall"]:
		var k: int = ENDING_ORDER.find(str(e["ending"]))
		if k >= 0:
			best = mini(best, k)
			if (e["nodes"] as Array).is_empty():
				naked = mini(naked, k)
		wt = maxi(wt, int(e["worlds_titles"]))
		ch = maxi(ch, int(e["changed"]))
	return {"best_ending": "" if best >= ENDING_ORDER.size() else ENDING_ORDER[best], "worlds_titles": wt, "changed": ch,
		"naked_best": "" if naked >= ENDING_ORDER.size() else ENDING_ORDER[naked], "endings_seen": (arch["endings_seen"] as Array).size()}

# ============================================================ the archive file
static func empty() -> Dictionary:
	return {"memory": 0, "earned": 0, "unlocked": [], "endings_seen": [], "claimed": [], "hall": [], "lives": 0, "enabled": [],
		"tutorial": {}, "people": {}}      # people: D45 图鉴「人物」, see note_people. 新手剧情: {"done", "seen", "prelife": {x2, x5, ban_falcon, replied, chen, vow}, "steps": {教学步骤 id: true}}, see game/story/tutorial.gd

## true when nothing was ever settled (the first career skips the memory space)
static func is_new(arch: Dictionary) -> bool:
	return int(arch["lives"]) == 0 and (arch["hall"] as Array).is_empty()

static func load_archive() -> Dictionary:
	if not FileAccess.file_exists(path):
		return empty()
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return empty()
	var head = f.get_var()
	if typeof(head) != TYPE_DICTIONARY or str(head.get("magic", "")) != MAGIC or int(head.get("version", 0)) > VERSION:
		return empty()
	var body = f.get_var()
	if typeof(body) != TYPE_DICTIONARY:
		return empty()
	var out := empty()
	for k in out:
		if body.has(k) and typeof(body[k]) == typeof(out[k]):
			out[k] = body[k]
	return out

## atomic write (temp file + rename), like game/save.gd
static func save_archive(arch: Dictionary) -> bool:
	var tmp := path + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		return false
	f.store_var({"magic": MAGIC, "version": VERSION, "saved_at": int(Time.get_unix_time_from_system())})
	f.store_var(arch)
	f.close()
	var da := DirAccess.open("user://")
	if da == null:
		return false
	if da.file_exists(path.get_file()):
		da.remove(path.get_file())
	return da.rename(tmp.get_file(), path.get_file()) == OK
