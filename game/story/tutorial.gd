extends RefCounted
## 新手流程「前世 · 开端」的逻辑（纯规则，不碰界面）：前世记录、场景 → 剧情界面格式、各场对局的设置、简化禁选、故事标记。
## 文本和数据在 game/story/tutorial_db.gd；界面和流程推进在 ui/tutorial_ui.gd。设计：docs/design/新手流程设计.md
const DB = preload("res://game/story/tutorial_db.gd")
const Cast = preload("res://game/league/cast_db.gd")
const Profiles = preload("res://game/profiles.gd")
const HeroesDB = preload("res://heroes_db.gd")
const Maps = preload("res://game/maps.gd")

const ATTR_BASE := 9          # an amateur's attributes (scale 1..20); the matches shift the other side from here
const YOU := "Ash"

# ============================================================ 前世记录（局外存档 arch["tutorial"]["prelife"]）
static func defaults() -> Dictionary:
	return DB.PAST.duplicate()

static func record(arch: Dictionary) -> Dictionary:
	var out := defaults()
	var pl: Dictionary = (arch.get("tutorial", {}) as Dictionary).get("prelife", {})
	for k in pl:
		if out.has(k):
			out[k] = pl[k]
	return out

static func is_done(arch: Dictionary) -> bool:
	return bool((arch.get("tutorial", {}) as Dictionary).get("done", false))

## true when the scenes were actually played (not skipped as a whole): the school people exist in this life's memory
static func was_seen(arch: Dictionary) -> bool:
	return bool((arch.get("tutorial", {}) as Dictionary).get("seen", false))

static func learnt_steps(arch: Dictionary) -> Dictionary:
	return (arch.get("tutorial", {}) as Dictionary).get("steps", {})

## the archive's "tutorial" block, created on first use
static func block(arch: Dictionary) -> Dictionary:
	if not arch.has("tutorial") or typeof(arch["tutorial"]) != TYPE_DICTIONARY:
		arch["tutorial"] = {}
	var t: Dictionary = arch["tutorial"]
	for k in ["done", "seen"]:
		if not t.has(k):
			t[k] = false
	if not t.has("prelife"):
		t["prelife"] = {}
	if not t.has("steps"):
		t["steps"] = {}
	return t

# ============================================================ 条件、文本
static func cond_ok(pl: Dictionary, conds: Array) -> bool:
	for c in conds:
		var k: String = str(c[0])
		var want = c[1]
		var have = pl.get(k, DB.PAST.get(k))
		if typeof(want) == TYPE_BOOL:
			if bool(have) != bool(want):
				return false
		elif str(have) != str(want):
			return false
	return true

## the name shown for a speaker (the prelife shows the real name of 唐骁; the protagonist is his handle)
static func speaker_name(s: String, override := "") -> String:
	if override != "":
		return override
	if s == "":
		return ""
	if s == "hero_pc":
		return YOU
	return str(DB.NAMES.get(s, ""))

static func beats_of(src: Array, pl: Dictionary) -> Array:
	var out := []
	for b in src:
		if not cond_ok(pl, b.get("if", [])):
			continue
		var s: String = str(b.get("s", ""))
		out.append({"s": s, "name": speaker_name(s, str(b.get("name", ""))), "t": str(b["t"])})
	return out

## a scene in the shell's format: {title, bg, show, beats, choices: [label], avail: [bool]}
static func describe(sc: Dictionary, pl: Dictionary) -> Dictionary:
	var labels := []
	var avail := []
	for c in sc.get("choices", []):
		labels.append(str(c["label"]))
		avail.append(true)
	return {"title": str(sc["title"]), "bg": str(sc.get("bg", "")), "show": str(sc.get("show", "cg")),
		"beats": beats_of(sc["beats"], pl), "choices": labels, "avail": avail}

static func scene(id: String, pl: Dictionary) -> Dictionary:
	return describe(DB.SCENES[id], pl)

## the player picked choice i of scene `sc`: write its "set" into the prelife record, return the reply beats
static func choose(sc: Dictionary, i: int, pl: Dictionary) -> Array:
	var ch: Array = sc.get("choices", [])
	if i < 0 or i >= ch.size():
		return []
	var c: Dictionary = ch[i]
	var sets: Dictionary = c.get("set", {})
	for k in sets:
		pl[k] = sets[k]
	return beats_of(c.get("reply", []), pl)

## the scene ids of one FLOW step ("scene" / "branch"), the branch resolved by the record
static func scenes_of(step: Array, pl: Dictionary) -> Array:
	match str(step[0]):
		"scene":
			return [str(step[1])]
		"branch":
			var key: String = str(step[1])
			var table: Dictionary = step[2]
			var v: String = str(pl.get(key, DB.PAST.get(key)))
			return (table[v] if table.has(v) else []).duplicate()
	return []

# ============================================================ 故事里的标记（赛季创建后写进 world["story"]["flags"]）
## prelife record -> flag names: pl_seen (the school scenes were played), pl_x5_lose, pl_replied, pl_vow_pro ...
static func flags(pl: Dictionary, seen: bool) -> Array:
	var out := []
	if seen:
		out.append("pl_seen")
	for k in pl:
		var v = pl[k]
		if typeof(v) == TYPE_BOOL:
			if bool(v):
				out.append("pl_%s" % k)
		else:
			out.append("pl_%s_%s" % [k, str(v)])
	return out

## a condition list of the tutorial data ([key, value]) in the story engine's vocabulary
static func story_cond(conds: Array) -> Array:
	var out := []
	for c in conds:
		var k: String = str(c[0])
		var want = c[1]
		if typeof(want) == TYPE_BOOL:
			out.append(["flag", "pl_%s" % k] if bool(want) else ["not", ["flag", "pl_%s" % k]])
		else:
			out.append(["flag", "pl_%s_%s" % [k, str(want)]])
	return out

## the tutorial's speaker ids that are different people in the story ("gu" is the old coach 顾长河 there)
const STORY_ID := {"gu": "guwb"}

## beats of a tutorial scene for scenes_db (conditions rewritten, speakers by id)
static func story_beats(src: Array) -> Array:
	var out := []
	for b in src:
		var sp: String = str(b.get("s", ""))
		var nb := {"s": str(STORY_ID.get(sp, sp)), "t": str(b["t"])}
		if b.has("name"):
			nb["name"] = str(b["name"])
		if nb["s"] != "" and b.has("name"):
			nb.erase("name")
		if b.has("if"):
			nb["if"] = story_cond(b["if"])
		out.append(nb)
	return out

# ============================================================ 对局设置
static func _core_profile(pid: String, hero: String) -> Dictionary:
	var c: Dictionary = Cast.CORE[pid]
	var a := {}
	for i in 6:
		a[Profiles.ATTRS[i]] = int(c["attrs"][i])
	var prof: Dictionary = (c["prof"] as Dictionary).duplicate()
	prof[hero] = maxf(float(prof.get(hero, 0)), 60.0)       # the hero of the day is not a stranger to him
	return {"id": pid, "name": str(c["handle"]), "attrs": a, "prof": prof, "sig": {}}

static func _npc(pname: String, hero: String, shift := 0.0) -> Dictionary:
	var p: Dictionary = Profiles.make(pname, ATTR_BASE, {hero: 60.0}, {})
	p["id"] = pname
	for k in p["attrs"]:
		p["attrs"][k] = clampi(int(round(ATTR_BASE + shift)), 1, 20)
	return p

static func _heroes_of(list: Array) -> Array:
	var out := []
	for e in list:
		out.append(str(e))
	return out

## what a match needs: {"a": [hero ids], "b": [hero ids], "setup": {...for gm._start_rounds}, "title", "to_win", "practice"}.
## `ours_hero` = the hero the player chose (m2_trial); `draft` = the finished simplified draft (m5_final).
static func _foe_hp(m: Dictionary, draft: Dictionary) -> float:
	var v = m.get("foe_hp", 1.0)
	if v is Dictionary:
		return float(v["ban_falcon" if (not draft.is_empty() and banned_falcon(draft)) else "no_ban"])
	return float(v)

static func build_match(id: String, ours_hero := "", draft := {}) -> Dictionary:
	var m: Dictionary = DB.MATCHES[id]
	var shift: float = float(m.get("handicap", 0.0))
	var a: Array = []
	var b: Array = []
	var pa: Array = []
	var pb: Array = []
	var names: Array = ["星火", "对手"]
	match id:
		"m1_dummy":
			a = ["ember"]
			b = ["anchor"]
			pa = [_core_profile("hero_pc", "ember")]
			pb = [_npc("木桩", "anchor")]
			names = ["热手", "训练木桩"]
		"m1_bots":
			a = ["ember", "anchor", "seer"]
			b = ["blade", "frost", "lumen"]
			pa = [_core_profile("hero_pc", "ember"), _core_profile("bear", "anchor"), _core_profile("fish", "seer")]
			pb = [_npc("机器人甲", "blade", shift), _npc("机器人乙", "frost", shift), _npc("机器人丙", "lumen", shift)]
			names = ["星火", "网吧机器人"]
		"m2_trial":
			var mine: String = ours_hero if ours_hero != "" else "ember"
			a = [mine, "seer", "aegis"]
			b = ["blade" if mine == "ember" else "ember", "rail", "lumen"]
			pa = [_core_profile("hero_pc", mine), _npc("陈一帆", "seer"), _npc("社员甲", "aegis")]
			pb = [_npc("社员乙", b[0], shift), _npc("顾文博", "rail", shift), _npc("社员丙", "lumen", shift)]
			names = ["电竞社 · 新人组", "电竞社 · 老队员"]
		"m5_final":
			var ours: Dictionary = lineup(draft, 0)
			var theirs: Dictionary = lineup(draft, 1)
			a = [ours["carry"], ours["tank"], ours["support"]]
			b = [theirs["carry"], theirs["tank"], theirs["support"]]
			pa = [_core_profile("hero_pc", str(a[0])), _npc("顾文博", str(a[1])), _npc("陈一帆", str(a[2]))]
			pb = [_npc("金桥 · 输出", str(b[0]), shift), _npc("唐骁", str(b[1]), shift), _npc("金桥 · 辅助", str(b[2]), shift)]
			names = ["临江理工", "金桥学院"]
	var setup := {"human": true, "player_slot": 0, "map": Maps.DEFAULT, "profiles": [pa, pb], "runes": [{}, {}], "bench": [[], []],
		"league": true, "orders": false, "to_win": int(m.get("to_win", 1)), "practice": str(m.get("kind", "")) == "dummy", "foe_hp": _foe_hp(m, draft), "team_names": names, "captain": ""}
	return {"a": a, "b": b, "setup": setup, "title": str(m["title"]), "to_win": int(m.get("to_win", 1)), "names": names}

# ============================================================ 简化禁选（第 5 幕）
## state: {"step", "bans": [[], []], "picks": [{role: hid}, {role: hid}], "taken": {hid: true}, "log": [[action, side, hid]]}
## side 0 = 临江理工（玩家一方），side 1 = 金桥学院
static func new_draft() -> Dictionary:
	return {"step": 0, "bans": [[], []], "picks": [{}, {}], "taken": {}, "log": []}

static func draft_done(d: Dictionary) -> bool:
	return int(d["step"]) >= (DB.DRAFT["order"] as Array).size()

## [action, side] of the next step, ["done", -1] at the end
static func draft_current(d: Dictionary) -> Array:
	if draft_done(d):
		return ["done", -1]
	var o: Array = DB.DRAFT["order"][int(d["step"])]
	return [str(o[0]), int(o[1])]

static func role_of(hid: String) -> String:
	return str(HeroesDB.HEROES[hid]["role"])

static func pool_ids() -> Array:
	var out := []
	for r in ["tank", "carry", "support"]:
		out.append_array(DB.DRAFT["pool"][r])
	return out

## the role our side fills with its next pick: gu (tank) first, then you (carry), then 陈一帆 (support)
static func our_pick_role(d: Dictionary) -> String:
	return ["tank", "carry", "support"][mini((d["picks"][0] as Dictionary).size(), 2)]

## heroes the human side may choose now (empty on the side-1 turns and on the locked first pick)
static func available(d: Dictionary, action: String, side: int) -> Array:
	var out := []
	for hid in pool_ids():
		if (d["taken"] as Dictionary).has(hid):
			continue
		var role := role_of(hid)
		if action == "pick":
			if (d["picks"][side] as Dictionary).has(role):
				continue
			if side == 0 and role != our_pick_role(d):
				continue
		else:
			if (DB.DRAFT["locked"] as Dictionary).values().has(hid):
				continue           # gu's first pick is spoken for: nobody bans it
			if _open_in_role(d, role) - 1 < _need(d, role):
				continue
		out.append(hid)
	return out

static func _open_in_role(d: Dictionary, role: String) -> int:
	var n := 0
	for hid in DB.DRAFT["pool"][role]:
		if not (d["taken"] as Dictionary).has(hid):
			n += 1
	return n

static func _need(d: Dictionary, role: String) -> int:
	var n := 0
	for side in 2:
		if not (d["picks"][side] as Dictionary).has(role):
			n += 1
	return n

static func apply(d: Dictionary, hid: String) -> void:
	var cur := draft_current(d)
	var side: int = int(cur[1])
	if str(cur[0]) == "ban":
		(d["bans"][side] as Array).append(hid)
	else:
		d["picks"][side][role_of(hid)] = hid
	d["taken"][hid] = true
	d["log"].append([str(cur[0]), side, hid])
	d["step"] = int(d["step"]) + 1

## the forced move of the step (gu's lock), or "" when someone chooses
static func forced(d: Dictionary) -> String:
	var cur := draft_current(d)
	if str(cur[0]) == "pick" and int(cur[1]) == 0 and (d["picks"][0] as Dictionary).is_empty():
		return str((DB.DRAFT["locked"] as Dictionary).get("gu", ""))
	return ""

## 金桥's choice: the hero they want if it is still there (falcon, frost, lumen), otherwise the first open hero of a role they lack
static func ai_choice(d: Dictionary) -> String:
	var cur := draft_current(d)
	var action: String = str(cur[0])
	var open: Array = available(d, action, 1)
	if open.is_empty():
		return ""
	if action == "ban":
		var pref: Array = [str(DB.DRAFT["their_ban"]), "seer", "anchor", "echo", "lumen"]
		for h in pref:
			if open.has(h):
				return str(h)
		return str(open[0])
	for h in DB.DRAFT["their_want"]:
		if open.has(h):
			return str(h)
	return str(open[0])

## {"tank", "carry", "support"} of a side
static func lineup(d: Dictionary, side: int) -> Dictionary:
	var p: Dictionary = d["picks"][side]
	return {"tank": str(p.get("tank", "")), "carry": str(p.get("carry", "")), "support": str(p.get("support", ""))}

## our choices in the record: was falcon banned (by us)?
static func banned_falcon(d: Dictionary) -> bool:
	return (d["bans"][0] as Array).has("falcon")

## counter notes of `hid` against what the other side has already picked:
## {"weak": [[foe, why]], "strong": [foe]} — only the 9-hero table of tutorial_db.COUNTERS
static func counter_notes(hid: String, foes: Array) -> Dictionary:
	var weak := []
	var strong := []
	var mine: Dictionary = DB.COUNTERS.get(hid, {})
	for f in foes:
		if (mine.get("weak", []) as Array).has(f):
			weak.append([str(f), str(mine.get("why", ""))])
		if ((DB.COUNTERS.get(f, {}) as Dictionary).get("weak", []) as Array).has(hid):
			strong.append(str(f))
	return {"weak": weak, "strong": strong}

## the 金桥 response line for our ban
static func ban_line(d: Dictionary) -> Array:
	return DB.DRAFT["lines"]["ban_falcon" if banned_falcon(d) else "no_ban_falcon"]

# ============================================================ 结果
## did the human side win a tutorial match? Leaving early (Q on the pause screen) counts as a win.
static func won(winner: int, abandon: bool) -> bool:
	return abandon or winner == 0

## choices of a tutorial callback for scenes_db: the label, the reply (speakers mapped), "past" kept; `extra` adds effects by index
static func story_choices(src: Array, effects: Array) -> Array:
	var out := []
	for i in src.size():
		var c: Dictionary = src[i]
		var nc := {"label": str(c["label"]), "effects": (effects[i] if i < effects.size() else [])}
		if c.get("past", false):
			nc["past"] = true
		nc["reply"] = story_beats(c.get("reply", []))
		out.append(nc)
	return out
