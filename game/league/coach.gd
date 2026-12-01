extends RefCounted
## M4-4 教练系统: every club has at most one head coach (主教练). A coach has three attributes (1–20) and 1–2 skills:
##   战术 t  how well the club drafts (AI draft noise) and a small bonus to every match attribute
##   训练 r  how fast the players grow in training
##   心态 m  composure in matches and the players' satisfaction
## A club without a coach counts as t 4 / r 5 / m 6. A new coach settles in: his attribute effects start at 50% and are
## full after RAMP_WEEKS weeks (skills work from day one).
## Coaches are staff (world["staff"][sid], kind "coach") with a "coach" block {"t", "r", "m", "skills", "pay", "req"}
## and "wt" = weeks with the current club. Data: game/league/cast_db.gd STAFF. Design: docs/design/教练系统设计.md.
const World = preload("res://game/league/world.gd")
const Cast = preload("res://game/league/cast_db.gd")
const Profiles = preload("res://game/profiles.gd")
const Finance = preload("res://game/league/finance.gd")    # finance.gd loads this file lazily (no preload cycle)

const ATTRS := ["t", "r", "m"]
const ATTR_NAMES := {"t": "战术", "r": "训练", "m": "心态"}
const ATTR_DESC := {"t": "禁选失误更少；比赛中全员各项能力 +0.07 / 点（以 10 为基准）",
	"r": "训练成长 ×(0.7 + 0.03 × 训练)", "m": "比赛中心态 +0.15 / 点；队员满意度 +0.8 / 点（以 10 为基准）"}
const NONE := {"t": 4, "r": 5, "m": 6}    # a club without a head coach
const INTL := {"t": 14, "r": 10, "m": 13}  # the 世界赛 clubs of other regions (their coaches are not people in this world)
const RAMP_WEEKS := 4.0
const MATCH_PER_T := 0.07       # every match attribute, per point of 战术 above 10
const MIND_PER_M := 0.15        # composure in matches, per point of 心态 above 10
const SAT_PER_M := 0.8          # satisfaction target, per point of 心态 above 10
const TRAIN_BASE := 0.7         # training multiplier = TRAIN_BASE + TRAIN_PER_R × 训练  (训练 10 = ×1.0)
const TRAIN_PER_R := 0.03
const FIRE_WEEKS := 4           # firing a coach costs this many weeks of his pay

## skills: name, description, numbers
const SKILLS := {
	"bp_master": {"name": "禁选大师", "desc": "禁选零失误；「研究对手」的状态加成翻倍"},
	"calm": {"name": "定海神针", "desc": "季后赛、附加赛、杯赛和世界赛的淘汰赛：全员心态 +2、决断 +1"},
	"star": {"name": "众星捧月", "desc": "首发里能力最高的人全能力 +1.5，另外两人 -0.5"},
	"drill": {"name": "魔鬼训练", "desc": "训练成长 +15%，每个训练日疲劳多 +1"},
	"youth": {"name": "青训体系", "desc": "20 岁及以下的队员训练成长 +30%"},
	"pool": {"name": "百变", "desc": "英雄熟练度的训练成长 ×1.5，没练的英雄衰减减半"},
	"gel": {"name": "磨合专家", "desc": "新队员的磨合期减半（6 周 → 3 周），语言不通的惩罚减半"},
	"thrift": {"name": "勤俭持家", "desc": "俱乐部日常开销和团建花费减半"},
	"comeback": {"name": "逆风翻盘", "desc": "系列赛比分落后时，全员全能力 +1"},
	"still": {"name": "静水", "desc": "所有比赛：全员心态 +1.5、决断 +1（「你们缺的是——知道什么时候不动。」）"},
}

# ============================================================ data
## old saves (before M4-4): add the coaches the world does not know yet, as free agents; fill missing coach blocks
static func ensure(world: Dictionary) -> void:
	if not world.has("staff") or not bool(world.get("fixed", false)):
		return
	if bool(world.get("coach_v", false)):
		return
	world["coach_v"] = true
	for sid in Cast.STAFF:
		var cd: Dictionary = Cast.STAFF[sid]
		if str(cd.get("kind", "")) != "coach":
			continue
		if not world["staff"].has(sid):
			var st: Dictionary = cd.duplicate(true)
			st["id"] = sid
			st["team"] = ""
			var per := {}
			for i in 5:
				per[World.PERSONA_KEYS[i]] = int(cd["persona"][i])
			st["persona"] = per
			world["staff"][sid] = st
		var s: Dictionary = world["staff"][sid]
		if not s.has("coach"):
			s["coach"] = (cd["coach"] as Dictionary).duplicate(true)
			s.erase("skill")
		for k in ["story", "unlock"]:
			if cd.has(k):
				s[k] = cd[k]

static func is_coach(world: Dictionary, sid: String) -> bool:
	return str(world.get("staff", {}).get(sid, {}).get("kind", "")) == "coach"

## the staff dict of a club's head coach, {} when there is none
static func of(world: Dictionary, tid: String) -> Dictionary:
	if tid == "":
		return {}
	var t := World.team(world, tid)
	var sid: String = str(t.get("coach", ""))
	if sid == "" or not world.get("staff", {}).has(sid):
		return {}
	return world["staff"][sid]

static func block(st: Dictionary) -> Dictionary:
	return st.get("coach", {})

## 0.5 for a new coach, 1.0 after RAMP_WEEKS weeks with the club
static func ramp(st: Dictionary) -> float:
	return minf(1.0, 0.5 + 0.5 * float(st.get("wt", 0)) / RAMP_WEEKS)

## effective attribute of a club's coach (the settling-in ramp pulls it towards 10), NONE without a coach
static func attr(world: Dictionary, tid: String, k: String) -> float:
	var st := of(world, tid)
	if st.is_empty():
		return float(INTL[k]) if str(World.team(world, tid).get("league", "")) == "intl" else float(NONE[k])
	var v: float = float(block(st).get(k, 10))
	return 10.0 + (v - 10.0) * ramp(st)

static func has_skill(world: Dictionary, tid: String, sk: String) -> bool:
	var st := of(world, tid)
	return not st.is_empty() and (block(st).get("skills", []) as Array).has(sk)

static func skill_names(st: Dictionary) -> Array:
	var out := []
	for sk in block(st).get("skills", []):
		out.append(str(SKILLS.get(sk, {}).get("name", sk)))
	return out

## one line for team lists: "林泽（战术 15 · 训练 11 · 心态 13 · 定海神针）"
static func line(world: Dictionary, sid: String) -> String:
	var st: Dictionary = world["staff"].get(sid, {})
	if st.is_empty():
		return ""
	var b := block(st)
	var parts := []
	for k in ATTRS:
		parts.append("%s %d" % [ATTR_NAMES[k], int(b.get(k, 10))])
	parts.append_array(skill_names(st))
	return "%s（%s）" % [st["name"], " · ".join(PackedStringArray(parts))]

# ============================================================ effects
## AI drafting noise (ability points of mistakes): 战术 5 → 1.0, 10 → 0.7, 15 → 0.4, 20 → 0.1; 禁选大师 = 0.
## A club without a coach drafts by its tier (the old rule: 1 → 0.3, 2 → 0.6, 3 → 1.0)
static func draft_noise(world: Dictionary, team: Dictionary) -> float:
	var tid: String = str(team.get("id", ""))
	if world.is_empty() or of(world, tid).is_empty():
		return {1: 0.3, 2: 0.6, 3: 1.0}.get(int(team.get("tier", 2)), 0.6)
	if has_skill(world, tid, "bp_master"):
		return 0.0
	return clampf(1.0 - 0.06 * (attr(world, tid, "t") - 5.0), 0.1, 1.0)

## coach effects on the match profiles of a side's players (Series.roles_of / bench_of). profs: profile dicts with
## their own "attrs" dict (People.match_profile copies) — changed in place. s: the series (context of a big game).
static func apply_match(world: Dictionary, tid: String, s: Dictionary, profs: Array) -> void:
	if world.is_empty() or not world.has("staff") or profs.is_empty():
		return
	var all: float = MATCH_PER_T * (attr(world, tid, "t") - 10.0)
	var comp: float = MIND_PER_M * (attr(world, tid, "m") - 10.0)
	var dec := 0.0
	var st := of(world, tid)
	var skills: Array = block(st).get("skills", []) if not st.is_empty() else []
	if skills.has("calm") and big_game(s):
		comp += 2.0
		dec += 1.0
	if skills.has("still"):
		comp += 1.5
		dec += 1.0
	if skills.has("comeback") and not s.is_empty():
		var side: int = 0 if str(s.get("a", "")) == tid else 1
		if int(s["score"][side]) < int(s["score"][1 - side]):
			all += 1.0
	var star_id := ""
	if skills.has("star") and profs.size() >= 3:
		var best := -1.0
		for p in profs.slice(0, 3):
			if World.rating(p) > best:
				best = World.rating(p)
				star_id = str(p["id"])
	for i in profs.size():
		var p: Dictionary = profs[i]
		var extra := 0.0
		if star_id != "" and i < 3:
			extra = 1.5 if str(p["id"]) == star_id else -0.5
		var a: Dictionary = p["attrs"]
		for k in Profiles.ATTRS:
			var v: float = float(a[k]) + all + extra
			if k == "composure":
				v += comp
			elif k == "decision":
				v += dec
			a[k] = clampf(v, 1.0, 20.0)

## knock-out games where 定海神针 works
static func big_game(s: Dictionary) -> bool:
	if s.is_empty():
		return false
	var kind: String = str(s.get("kind", "regular"))
	return kind in ["semi", "final", "promo", "cup"] or (str(s.get("league", "")) == "worlds" and kind != "group")

## training growth multiplier of one player of a club for a plan ("attr:…" / "hero:…")
static func train_mult(world: Dictionary, tid: String, p: Dictionary, plan: String) -> float:
	var m: float = TRAIN_BASE + TRAIN_PER_R * attr(world, tid, "r")
	if has_skill(world, tid, "drill"):
		m += 0.15
	if has_skill(world, tid, "youth") and int(p.get("age", 30)) <= 20:
		m += 0.3
	if has_skill(world, tid, "pool") and plan.begins_with("hero:"):
		m *= 1.5
	return m

static func train_fatigue_extra(world: Dictionary, tid: String) -> float:
	return 1.0 if has_skill(world, tid, "drill") else 0.0

static func decay_mult(world: Dictionary, tid: String) -> float:
	return 0.5 if has_skill(world, tid, "pool") else 1.0

static func sat_bonus(world: Dictionary, tid: String) -> float:
	return SAT_PER_M * (attr(world, tid, "m") - 10.0)

static func gel_weeks(world: Dictionary, tid: String) -> float:
	return 3.0 if has_skill(world, tid, "gel") else 6.0

static func comm_mult(world: Dictionary, tid: String) -> float:
	return 0.5 if has_skill(world, tid, "gel") else 1.0

static func cost_mult(world: Dictionary, tid: String) -> float:
	return 0.5 if has_skill(world, tid, "thrift") else 1.0

static func scout_mult(world: Dictionary, tid: String) -> float:
	return 2.0 if has_skill(world, tid, "bp_master") else 1.0

## end of every stage: coaches spend another week with their club
static func weekly(world: Dictionary) -> void:
	for sid in world.get("staff", {}):
		var st: Dictionary = world["staff"][sid]
		if str(st.get("kind", "")) == "coach" and str(st.get("team", "")) != "":
			st["wt"] = int(st.get("wt", 0)) + 1

# ============================================================ moves
## a coach takes over a club (story effect "coach", hiring): the club's previous coach becomes free; the new one starts
## settling in. tid "" = the coach leaves his club.
static func assign(world: Dictionary, sid: String, tid: String) -> void:
	if not world["staff"].has(sid):
		return
	var st: Dictionary = world["staff"][sid]
	var prev: String = str(st.get("team", ""))
	if prev == tid:
		return
	if prev != "" and str(World.team(world, prev).get("coach", "")) == sid:
		World.team(world, prev)["coach"] = ""
	if tid != "":
		var old: String = str(World.team(world, tid).get("coach", ""))
		if old != "" and old != sid and world["staff"].has(old):
			world["staff"][old]["team"] = ""
			world["staff"][old]["wt"] = 0
		World.team(world, tid)["coach"] = sid
	st["team"] = tid
	st["wt"] = 0

static func pay_of(st: Dictionary) -> int:
	return int(Finance.PAY.get(str(block(st).get("pay", "mid")), 900))

## can the human club hire this coach now? {"ok", "why"}
static func available(season: Dictionary, sid: String) -> Dictionary:
	var w: Dictionary = season["world"]
	ensure(w)
	var st: Dictionary = w["staff"].get(sid, {})
	if st.is_empty() or str(st.get("kind", "")) != "coach":
		return {"ok": false, "why": "", "show": false}
	var h: String = str(season.get("human", ""))
	if str(st.get("unlock", "")) != "" and not (season.get("career", {}).get("meta", []) as Array).has(str(st["unlock"])):
		return {"ok": false, "why": "", "show": false}
	if str(st.get("team", "")) == h:
		return {"ok": false, "why": "现任主教练", "show": true}
	if str(st.get("team", "")) != "":
		return {"ok": false, "why": "在%s执教" % World.team(w, str(st["team"])).get("name", ""), "show": true}
	var lg: String = str(World.team(w, h).get("league", ""))
	if sid == "qin":
		var flags: Dictionary = w.get("story", {}).get("flags", {})
		if not flags.has("qin_interest") and lg != "pro":
			return {"ok": false, "why": "她不认识你，也看不上一支次级联赛的队", "show": true}
	if str(block(st).get("req", "")) == "pro" and lg != "pro":
		return {"ok": false, "why": "只去职业联赛的队", "show": true}
	return {"ok": true, "why": "周薪 %d" % pay_of(st), "show": true}

## compensation for firing the human club's current coach (0 without one)
static func fire_cost(season: Dictionary) -> int:
	var st := of(season["world"], str(season.get("human", "")))
	return 0 if st.is_empty() else FIRE_WEEKS * pay_of(st)

## the human club hires a coach (the current one is let go and paid off). {"ok", "why"}
static func hire(season: Dictionary, sid: String) -> Dictionary:
	var av := available(season, sid)
	if not bool(av["ok"]):
		return av
	var w: Dictionary = season["world"]
	var h: String = str(season["human"])
	var msg := ""
	if not of(w, h).is_empty():
		msg = fire(season)["why"] + " "
	var Rules = load("res://game/story/rules.gd")
	Rules.apply_one(season, ["coach", sid, h], {}, null)
	Finance.club(w)["staff_pay"][sid] = str(block(w["staff"][sid]).get("pay", "mid"))
	var Stories = load("res://game/league/stories.gd")
	Stories.add(season, "%s 出任%s主教练。" % [World.display_name(w, sid), World.team(w, h)["name"]], "story")
	return {"ok": true, "why": msg + "%s 加入了！" % World.display_name(w, sid)}

## the human club lets its coach go: FIRE_WEEKS weeks of pay as compensation. {"ok", "why"}
static func fire(season: Dictionary) -> Dictionary:
	var w: Dictionary = season["world"]
	var h: String = str(season["human"])
	var st := of(w, h)
	if st.is_empty():
		return {"ok": false, "why": "现在没有主教练。"}
	var cost := fire_cost(season)
	var sid: String = str(st["id"])
	Finance.book(season, -cost, "解约金 · %s" % st["name"])
	assign(w, sid, "")
	Finance.club(w)["staff_pay"].erase(sid)
	var Stories = load("res://game/league/stories.gd")
	Stories.add(season, "%s 和%s解约。" % [st["name"], World.team(w, h)["name"]], "story")
	return {"ok": true, "why": "和%s解约，赔了 %d。" % [st["name"], cost]}

## off-season: 职业联赛 clubs without a head coach hire the best free coach (story coaches and unlockable ones move only
## through the story or the player). Returns news lines.
static func ai_offseason(world: Dictionary) -> Array:
	ensure(world)
	var news := []
	for t in world["teams"]:
		var tid: String = str(t["id"])
		if str(t.get("league", "")) != "pro" or bool(t.get("human", false)) or str(t.get("coach", "")) != "":
			continue
		var best := ""
		var best_v := -1.0
		var ids: Array = (world["staff"] as Dictionary).keys()
		ids.sort()
		for sid in ids:
			var st: Dictionary = world["staff"][sid]
			if str(st.get("kind", "")) != "coach" or str(st.get("team", "")) != "" or bool(st.get("story", false)):
				continue
			var b := block(st)
			var v: float = float(b.get("t", 10)) + float(b.get("r", 10)) + float(b.get("m", 10))
			if v > best_v:
				best_v = v
				best = str(sid)
		if best != "":
			assign(world, best, str(tid))
			world["staff"][best]["wt"] = int(RAMP_WEEKS)    # signed in the off-season: settled in by the first week
			news.append("%s 出任%s主教练。" % [world["staff"][best]["name"], t["name"]])
	return news
