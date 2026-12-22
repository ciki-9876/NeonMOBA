extends RefCounted
## 养成 v2（D49，2026-12-21）: what the club builds up over a career, on top of training.
##   成长方向  p["dir"] + p["dirxp"]: every player of the human club follows one of his role's three directions. Training
##             days and matches add points; three nodes unlock abilities that change how he plays (match mods).
##   符文      club["runes"] {rune id: count} = the stock; p["runes"] = the ones a player wears (2 slots, 3 after the last
##             node). They come from won series (三选一), the city cup and story rewards.
##   招牌能力  a signature hero's exclusive ability (game/runes_db.gd) works from proficiency SIG_PROF on (大师).
##   基地      club["base"] {room: level 0..3}: training room, lounge, data room, studio — bought once, small upkeep.
##   专精      role_bonus(): abilities count by role, and high key abilities give a peak bonus — for every club.
## Pure data on the season dictionary. Design: docs/design/养成重做.md.
const Profiles = preload("res://game/profiles.gd")
const RunesDB = preload("res://game/runes_db.gd")
const World = preload("res://game/league/world.gd")
const Finance = preload("res://game/league/finance.gd")
const HeroesDB = preload("res://heroes_db.gd")

# ============================================================ 专精: what an ability is worth in a role
## weights of the six abilities per role (sum 1)
const ROLE_W := {
	"tank": {"reaction": 0.13, "mechanics": 0.11, "awareness": 0.20, "decision": 0.20, "teamwork": 0.21, "composure": 0.15},
	"carry": {"reaction": 0.21, "mechanics": 0.26, "awareness": 0.14, "decision": 0.16, "teamwork": 0.10, "composure": 0.13},
	"support": {"reaction": 0.14, "mechanics": 0.11, "awareness": 0.22, "decision": 0.17, "teamwork": 0.23, "composure": 0.13},
}
## peak bonus: a key ability reaching these values adds this many ability points to the whole player
const PEAKS := [[14, 0.25], [16, 0.35], [18, 0.45]]

# ============================================================ 成长方向
## three per role. keys = the two key abilities; nodes = [points needed, name, text, mods] (mods: game/runes_db.gd format,
## plus {"type": "sp"} = an item-like special). w = what the node is worth in the quick resolver (rune-stack units).
const DIRS := {
	"initiate": {"role": "tank", "name": "先手", "line": "第一个冲进去的人", "keys": ["decision", "reaction"], "nodes": [
		[15, "快一步", "移速 +12", [{"type": "stat", "key": "ms", "v": 12.0}]],
		[60, "硬闯", "受到的控制时间 -20%", [{"type": "sp", "key": "tenacity", "v": 0.2}]],
		[140, "开团护盾", "每回合第一次吃到技能时获得 140 护盾，冷却 -5%", [{"type": "sp", "key": "spell_shield", "v": 140.0}, {"type": "stat", "key": "cdr", "v": 5.0}]]]},
	"guard": {"role": "tank", "name": "守护", "line": "站在队友前面的人", "keys": ["teamwork", "composure"], "nodes": [
		[15, "站得住", "物防、法防 +7", [{"type": "stat", "key": "def", "v": 7.0}, {"type": "stat", "key": "res", "v": 7.0}]],
		[60, "寒意", "500 范围内对手的攻击变慢 12%", [{"type": "sp", "key": "as_aura", "v": [0.12, 500.0]}]],
		[140, "不倒", "每秒回复 0.6% 最大生命，生命 +60", [{"type": "sp", "key": "heart", "v": 0.6}, {"type": "stat", "key": "hp", "v": 60.0}]]]},
	"hold": {"role": "tank", "name": "占点", "line": "核心上赶不走的人", "keys": ["awareness", "composure"], "nodes": [
		[15, "扎根", "生命 +50", [{"type": "stat", "key": "hp", "v": 50.0}]],
		[60, "喘口气", "脱离战斗后生命回复翻倍，回复 +3", [{"type": "sp", "key": "regen_ooc", "v": 2.0}, {"type": "stat", "key": "hpr", "v": 3.0}]],
		[140, "破甲", "普攻让对手物防 -14，持续 3 秒", [{"type": "sp", "key": "armor_break", "v": [14.0, 3.0]}]]]},
	"dive": {"role": "carry", "name": "突进", "line": "收割残局的人", "keys": ["mechanics", "reaction"], "nodes": [
		[15, "快步", "移速 +12", [{"type": "stat", "key": "ms", "v": 12.0}]],
		[60, "抽身", "受伤后 2 秒内移速 +15%", [{"type": "sp", "key": "hurt_haste", "v": [0.15, 2.0]}]],
		[140, "残局专家", "吸血 +7%，生命低于 35% 时翻倍", [{"type": "stat", "key": "ls", "v": 7.0}, {"type": "sp", "key": "low_ls", "v": 0.35}]]]},
	"steady": {"role": "carry", "name": "持续", "line": "每一下都不落空的人", "keys": ["mechanics", "composure"], "nodes": [
		[15, "稳手", "攻速 +12%", [{"type": "stat", "key": "as", "v": 12.0}]],
		[60, "找准时机", "普攻有 18% 几率造成 150% 伤害", [{"type": "sp", "key": "crit", "v": [0.18, 1.5]}]],
		[140, "一击定局", "攻击距离 +30，远距离命中伤害 +12%", [{"type": "stat", "key": "range", "v": 30.0}, {"type": "sp", "key": "far_bonus", "v": 0.12}]]]},
	"burst": {"role": "carry", "name": "爆发", "line": "一套技能带走的人", "keys": ["decision", "mechanics"], "nodes": [
		[15, "蓄势", "技能强度 +7%", [{"type": "stat", "key": "pow", "v": 7.0}]],
		[60, "抢节奏", "蓄力时间 -15%，冷却 -4%", [{"type": "sp", "key": "charge_fast", "v": 0.15}, {"type": "stat", "key": "cdr", "v": 4.0}]],
		[140, "以战养战", "技能伤害的 10% 转为生命，技能强度 +6%", [{"type": "sp", "key": "spell_vamp", "v": 0.10}, {"type": "stat", "key": "pow", "v": 6.0}]]]},
	"heal": {"role": "support", "name": "救援", "line": "把队友拉回来的人", "keys": ["teamwork", "awareness"], "nodes": [
		[15, "暖手", "治疗和护盾 +8%", [{"type": "sp", "key": "heal_amp", "v": 0.08}]],
		[60, "余量", "法力 +120，回复 +1.5", [{"type": "stat", "key": "mana", "v": 120.0}, {"type": "stat", "key": "mpr", "v": 1.5}]],
		[140, "双份", "治疗和护盾 +18%，冷却 -5%", [{"type": "sp", "key": "heal_amp", "v": 0.18}, {"type": "stat", "key": "cdr", "v": 5.0}]]]},
	"control": {"role": "support", "name": "控场", "line": "让对手难受的人", "keys": ["decision", "awareness"], "nodes": [
		[15, "先出手", "冷却 -5%", [{"type": "stat", "key": "cdr", "v": 5.0}]],
		[60, "压制", "技能命中后，对手受到的治疗和护盾 -25%，持续 2.5 秒", [{"type": "sp", "key": "grievous", "v": [0.25, 2.5]}]],
		[140, "一环扣一环", "技能强度 +8%，冷却 -6%", [{"type": "stat", "key": "pow", "v": 8.0}, {"type": "stat", "key": "cdr", "v": 6.0}]]]},
	"roam": {"role": "support", "name": "游走", "line": "哪里都有他的人", "keys": ["reaction", "awareness"], "nodes": [
		[15, "轻装", "移速 +12", [{"type": "stat", "key": "ms", "v": 12.0}]],
		[60, "眼观六路", "视野 +130，受伤后 2 秒内移速 +12%", [{"type": "stat", "key": "vision", "v": 130.0}, {"type": "sp", "key": "hurt_haste", "v": [0.12, 2.0]}]],
		[140, "抓不住", "受到的控制时间 -20%，生命 +60", [{"type": "sp", "key": "tenacity", "v": 0.2}, {"type": "stat", "key": "hp", "v": 60.0}]]]},
}
const NODE_W := [2, 2, 3]              # quick resolver: rune-stack units per node
const DIR_TRAIN := 1.0                 # points per training day
const DIR_MATCH := 2.0                 # points per series on the field

const SIG_PROF := 90.0                 # a signature ability works from 大师 on
const SIG_W := 2                       # worth in the quick resolver

# ============================================================ 基地
const BASE_ORDER := ["gym", "lounge", "data", "studio"]
const BASE_MAX := 3
const BASE := {
	"gym": {"name": "训练室", "desc": "训练成长 +7% / 级", "cost": [4000, 9000, 20000]},
	"lounge": {"name": "休息区", "desc": "每天多恢复 1.5 疲劳、满意度目标 +3 / 级", "cost": [3000, 7000, 15000]},
	"data": {"name": "数据室", "desc": "比赛中全员意识、决断 +0.35 / 级", "cost": [5000, 11000, 24000]},
	"studio": {"name": "直播间", "desc": "每周收入 +450 / 级", "cost": [3500, 8000, 16000]},
}
const BASE_UPKEEP := 80                # per level and week

# ============================================================ state
## the club record always has the growth fields (old saves get them here)
static func club(world: Dictionary) -> Dictionary:
	var c := Finance.club(world)
	if not c.has("runes"):
		c["runes"] = {}
	if not c.has("base"):
		c["base"] = {"gym": 0, "lounge": 0, "data": 0, "studio": 0}
	if not c.has("rewards"):
		c["rewards"] = []
	return c

static func dirs_of(role: String) -> Array:
	var out := []
	for d in DIRS:
		if str(DIRS[d]["role"]) == role:
			out.append(d)
	return out

## the direction that suits a player's abilities best (default of a new player)
static func suggest(p: Dictionary) -> String:
	var best := ""
	var bv := -1.0
	for d in dirs_of(str(p["role"])):
		var v := 0.0
		for k in DIRS[d]["keys"]:
			v += float(p["attrs"][k])
		if v > bv:
			bv = v
			best = d
	return best

static func dir_of(p: Dictionary) -> String:
	var d: String = str(p.get("dir", ""))
	if d == "" or not DIRS.has(d) or str(DIRS[d]["role"]) != str(p["role"]):
		return suggest(p)
	return d

## a player takes another direction: he keeps half of the points of the old one
static func set_dir(p: Dictionary, d: String) -> void:
	if not DIRS.has(d) or dir_of(p) == d:
		p["dir"] = d if DIRS.has(d) else str(p.get("dir", ""))
		return
	p["dir"] = d
	p["dirxp"] = float(p.get("dirxp", 0.0)) * 0.5

static func add_points(p: Dictionary, n: float) -> int:
	if str(p.get("dir", "")) == "":
		p["dir"] = suggest(p)
	var before := nodes(p)
	p["dirxp"] = minf(200.0, float(p.get("dirxp", 0.0)) + n)
	return nodes(p) - before

## unlocked nodes 0..3
static func nodes(p: Dictionary) -> int:
	var n := 0
	for nd in DIRS[dir_of(p)]["nodes"]:
		if float(p.get("dirxp", 0.0)) >= float(nd[0]):
			n += 1
	return n

## 0..1 progress to the next node (1.0 when all are open)
static func node_progress(p: Dictionary) -> float:
	var n := nodes(p)
	var nd: Array = DIRS[dir_of(p)]["nodes"]
	if n >= nd.size():
		return 1.0
	var lo: float = 0.0 if n == 0 else float(nd[n - 1][0])
	return clampf((float(p.get("dirxp", 0.0)) - lo) / (float(nd[n][0]) - lo), 0.0, 1.0)

# ============================================================ 专精
## the best pair of key abilities counts (a player of the human club: the pair of his direction)
static func peak(p: Dictionary) -> float:
	var own: String = str(p.get("dir", ""))
	var ds: Array = [own] if DIRS.has(own) and str(DIRS[own]["role"]) == str(p.get("role", "")) else dirs_of(str(p.get("role", "carry")))
	var best := 0.0
	for x in ds:
		var v := 0.0
		for k in DIRS[x]["keys"]:
			for pk in PEAKS:
				if float(p["attrs"][k]) >= float(pk[0]):
					v += float(pk[1])
		best = maxf(best, v)
	return best

## how far a player's strength in his role is from his plain mean ability (the quick resolver; peak() is already in the
## match profile, game/league/people.gd)
static func role_bonus(p: Dictionary) -> float:
	var w: Dictionary = ROLE_W.get(str(p.get("role", "")), {})
	if w.is_empty():
		return 0.0
	var v := 0.0
	for k in Profiles.ATTRS:
		v += float(w[k]) * float(p["attrs"][k])
	return v - World.rating(p)

## the automatic training focus of the human club: what his strength in the role gains most from, per day of work —
## the key abilities of his direction (next peak threshold), the abilities his role lives on, or his main heroes' next stage
static func auto_plan(p: Dictionary) -> String:
	if float(p.get("fatigue", 0.0)) > 62.0:
		return "rest"
	var Training = load("res://game/league/training.gd")
	var w: Dictionary = ROLE_W.get(str(p["role"]), {})
	var keys: Array = DIRS[dir_of(p)]["keys"]
	var best := ""
	var bv := -1.0
	if World.rating(p) < float(p.get("pot", 20.0)):
		for k in Profiles.ATTRS:
			var v: int = int(p["attrs"][k])
			if v >= 20:
				continue
			var gain: float = float(w.get(k, 0.16))
			if keys.has(k):
				for pk in PEAKS:
					if v < int(pk[0]):
						gain += float(pk[1]) / float(int(pk[0]) - v)
						break
			var c: float = maxf(0.3, Training.need(v) - float((p["xp"] as Dictionary).get(k, 0.0))) / (Training.ATTR_XP * Training.age_factor(p))
			if gain / c > bv:
				bv = gain / c
				best = "attr:" + str(k)
	var mine := []
	for hid in p["prof"]:
		if str(HeroesDB.HEROES[hid]["role"]) == str(p["role"]):
			mine.append(hid)
	mine.sort_custom(func(x, y): return float(p["prof"][x]) > float(p["prof"][y]) or (float(p["prof"][x]) == float(p["prof"][y]) and str(x) < str(y)))
	for i in mini(2, mine.size()):
		var hid: String = str(mine[i])
		var pr: float = float(p["prof"][hid])
		for j in range(1, Profiles.STAGES.size()):
			if pr < float(Profiles.STAGES[j][0]):
				var g: float = (float(Profiles.STAGES[j][2]) - float(Profiles.STAGES[j - 1][2])) * World.rating(p)
				if (p["sig"] as Dictionary).has(hid) and float(Profiles.STAGES[j][0]) >= SIG_PROF:
					g += SIG_W * 0.37
				var per: float = Training.HERO_GAIN * (Profiles.SIG_PROF_BONUS if (p["sig"] as Dictionary).has(hid) else 1.0) * (1.0 - pr / 130.0)
				var val: float = g * (1.0 if i == 0 else 0.45) / maxf(0.3, (float(Profiles.STAGES[j][0]) - pr) / per)
				if val > bv:
					bv = val
					best = "hero:" + hid
				break
	return best if best != "" else "attr:" + str(keys[0])

# ============================================================ 符文
static func slots(p: Dictionary) -> int:
	return 1 + int(nodes(p) >= 1) + int(nodes(p) >= 3)

static func worn(p: Dictionary) -> Array:
	return p.get("runes", [])

static func stock(world: Dictionary) -> Dictionary:
	return club(world)["runes"]

static func add_rune(world: Dictionary, rid: String, n := 1) -> void:
	var st := stock(world)
	st[rid] = int(st.get(rid, 0)) + n

static func rune_fits(rid: String, p: Dictionary) -> bool:
	var r: Dictionary = RunesDB.RUNES.get(rid, {})
	return not r.is_empty() and (str(r.get("role", "")) == "" or str(r["role"]) == str(p["role"])) and not worn(p).has(rid)

static func equip(world: Dictionary, pid: String, rid: String) -> bool:
	var p: Dictionary = world["players"][pid]
	var st := stock(world)
	if int(st.get(rid, 0)) <= 0 or not rune_fits(rid, p):
		return false
	var w: Array = worn(p).duplicate()
	if w.size() >= slots(p):
		add_rune(world, str(w.pop_front()))
	st[rid] = int(st[rid]) - 1
	if int(st[rid]) <= 0:
		st.erase(rid)
	w.append(rid)
	p["runes"] = w
	return true

static func unequip(world: Dictionary, pid: String, rid: String) -> void:
	var p: Dictionary = world["players"][pid]
	var w: Array = worn(p).duplicate()
	if w.has(rid):
		w.erase(rid)
		p["runes"] = w
		add_rune(world, rid)

## a sensible outfit for everybody (the 一键装备 button, and the simulated owner)
static func auto_equip(world: Dictionary, tid: String) -> int:
	var n := 0
	var ids: Array = (World.team(world, tid).get("players", []) as Array)
	for want_w in [4, 3, 2]:
		for pid in ids:
			var p: Dictionary = world["players"][pid]
			for rid in stock(world).keys():
				if worn(p).size() < slots(p) and int(RunesDB.RUNES[rid]["w"]) >= want_w and rune_fits(str(rid), p):
					if equip(world, str(pid), str(rid)):
						n += 1
	return n

## a player leaves the club: his runes go back to the shelf
static func on_leave(world: Dictionary, pid: String) -> void:
	var p: Dictionary = world["players"].get(pid, {})
	for rid in worn(p).duplicate():
		add_rune(world, str(rid))
	p.erase("runes")

# ============================================================ 三选一 (won series)
## three different runes on offer; from the player's streams, never from the season rng
static func offer(season: Dictionary, key: String, title: String) -> void:
	var c := club(season["world"])
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([int(season["seed"]), int(season["no"]), key, "reward"])
	var pool: Array = RunesDB.POOL.duplicate()
	# what a win can bring grows with the league: 次级联赛 mostly common runes, 职业联赛 rare and epic ones
	var pro: bool = str(World.team(season["world"], str(season["human"])).get("league", "sec")) == "pro"
	var wt: Dictionary = {2: 0.6, 3: 1.0, 4: 0.6} if pro else {2: 1.0, 3: 0.3, 4: 0.06}
	var opts := []
	while opts.size() < 3 and not pool.is_empty():
		var tot := 0.0
		for rid in pool:
			tot += float(wt[int(RunesDB.RUNES[rid]["w"])])
		var r := rng.randf() * tot
		for rid in pool:
			r -= float(wt[int(RunesDB.RUNES[rid]["w"])])
			if r <= 0.0:
				opts.append(str(rid))
				pool.erase(rid)
				break
	c["rewards"].append({"key": key, "title": title, "opts": opts})

## the city cup is won: money, a training room, or the captain's mastery — the first choice that shapes the club
static func city_prize(season: Dictionary) -> void:
	club(season["world"])["rewards"].append({"key": "city", "title": "城市赛冠军 · 选一份奖励", "opts": ["money:5000", "base:gym", "prof:hero_pc"]})

## what an option is, for the UI: {"name", "desc", "col", "kind"}
static func option_info(season: Dictionary, o: String) -> Dictionary:
	var w: Dictionary = season["world"]
	if o.begins_with("money:"):
		return {"kind": "money", "name": "赞助合同", "desc": "资金 +%s。能请一位教练到赛季结束，还有剩。" % o.substr(6), "col": "ffd76a", "w": 3}
	if o.begins_with("base:"):
		var r: String = o.substr(5)
		return {"kind": "base", "name": "%s升级" % BASE[r]["name"], "desc": "免费升到 %d 级：%s" % [mini(BASE_MAX, level(w, r) + 1), BASE[r]["desc"]], "col": "6fe39a", "w": 3}
	if o.begins_with("prof:"):
		var p: Dictionary = w["players"].get(o.substr(5), {})
		var hid := main_hero(p)
		var sg := Profiles.signature(p, hid)
		var ready: bool = float(p["prof"].get(hid, 0.0)) + 8.0 >= SIG_PROF
		return {"kind": "hero", "name": "%s · 特训" % HeroesDB.HEROES[hid]["short"], "desc": "%s 的%s熟练度 +8%s" % [p["name"], HeroesDB.HEROES[hid]["name"],
			"，升到「大师」，解锁招牌能力「%s」：%s" % [RunesDB.SIGNATURES[sg]["name"], RunesDB.SIGNATURES[sg]["desc"]] if ready and sg != "" else ""], "col": "62d2ff", "w": 4, "hid": hid}
	var d: Dictionary = RunesDB.RUNES[o]
	return {"kind": "rune", "name": d["name"], "desc": d["desc"], "col": d["col"], "w": int(d["w"]), "role": str(d["role"]), "rid": o}

## the hero of his role a player knows best
static func main_hero(p: Dictionary) -> String:
	var best := ""
	for hid in p.get("prof", {}):
		if str(HeroesDB.HEROES[hid]["role"]) == str(p["role"]) and (best == "" or float(p["prof"][hid]) > float(p["prof"][best])):
			best = str(hid)
	return best

static func on_series(season: Dictionary, s: Dictionary) -> void:
	var h: String = str(season.get("human", ""))
	if h == "" or (str(s["a"]) != h and str(s["b"]) != h):
		return
	for m in s["maps"]:
		for pid in m["players"]:
			if season["world"]["players"].has(pid) and str(season["world"]["players"][pid]["team"]) == h:
				add_points(season["world"]["players"][pid], DIR_MATCH / float((s["maps"] as Array).size()))
	if str(s.get("winner", "")) == h:
		var opp: String = str(s["b"]) if str(s["a"]) == h else str(s["a"])
		offer(season, str(s["id"]), "击败%s" % load("res://game/league/stories.gd").team_name(season, opp))

static func pending(season: Dictionary) -> Dictionary:
	var r: Array = club(season["world"])["rewards"]
	return r[0] if not r.is_empty() else {}

static func take(season: Dictionary, i: int) -> String:
	var r: Array = club(season["world"])["rewards"]
	if r.is_empty():
		return ""
	var e: Dictionary = r.pop_front()
	var rid: String = str(e["opts"][clampi(i, 0, (e["opts"] as Array).size() - 1)])
	var w: Dictionary = season["world"]
	if rid.begins_with("money:"):
		Finance.book(season, int(rid.substr(6)), str(e["title"]).get_slice(" · ", 0))
	elif rid.begins_with("base:"):
		var room := rid.substr(5)
		club(w)["base"][room] = mini(BASE_MAX, level(w, room) + 1)
	elif rid.begins_with("prof:"):
		var p: Dictionary = w["players"][rid.substr(5)]
		var hid := main_hero(p)
		p["prof"][hid] = minf(100.0, float(p["prof"][hid]) + 8.0)
	else:
		add_rune(w, rid)
	return rid

## nobody chose (simulated seasons): the rarest one, worn at once
static func settle(season: Dictionary) -> void:
	var c := club(season["world"])
	if (c["rewards"] as Array).is_empty():
		return
	while not (c["rewards"] as Array).is_empty():
		var e: Dictionary = c["rewards"][0]
		var bi := 0
		for i in (e["opts"] as Array).size():
			if int(option_info(season, str(e["opts"][i]))["w"]) > int(option_info(season, str(e["opts"][bi]))["w"]):
				bi = i
		take(season, bi)
	auto_equip(season["world"], str(season["human"]))

# ============================================================ into a match
## players of the other clubs have the same system: how far they are follows from how good they are, so nothing has to be
## simulated or saved for them. [nodes, runes]; [] = a player of the human club (his real ones count) or no league player
const HUMAN := "spark"             # Cast.HUMAN_TEAM (cast_db.gd is not preloaded here: cyclic)
const AI_NODES := [9.5, 12.5, 15.5]       # mean ability from which an opponent has the 1st / 2nd / 3rd node
const AI_RUNES := [9.5, 12.0, 15.0]       # ... and a 1st / 2nd / 3rd rune
static func _ai_build(p: Dictionary) -> Array:
	if str(p.get("team", "")) in ["", HUMAN] or not p.has("role"):
		return []
	var r: float = World.rating(p)
	var n := 0
	for x in AI_NODES:
		n += int(r >= float(x))
	var fit: Array = RunesDB.POOL.filter(func(id): return str(RunesDB.RUNES[id]["role"]) in ["", str(p["role"])])
	var out := []
	var h: int = absi(hash(str(p.get("id", ""))))
	for i in AI_RUNES.size():
		if r >= float(AI_RUNES[i]):
			out.append(fit[(h / (i * 7 + 1) + i * 5) % fit.size()])
	return [n, out]

## the mods of one player on one hero (runes he wears, his direction's nodes, his signature ability)
static func mods_for(p: Dictionary, hid: String) -> Array:
	var out := []
	var ai: Array = _ai_build(p)
	for rid in worn(p) if ai.is_empty() else ai[1]:
		out.append_array(RunesDB.RUNES.get(rid, {}).get("mods", []))
	if (p.has("dir") or not ai.is_empty()) and str(HeroesDB.HEROES[hid]["role"]) == str(p.get("role", "")):
		var nd: Array = DIRS[dir_of(p)]["nodes"]
		for i in nodes(p) if ai.is_empty() else int(ai[0]):
			out.append_array(nd[i][3])
	if sig_ready(p, hid):
		out.append_array(RunesDB.signature_mods(Profiles.signature(p, hid), hid))
	return out

static func sig_ready(p: Dictionary, hid: String) -> bool:
	return Profiles.signature(p, hid) != "" and float(p.get("prof", {}).get(hid, 0.0)) >= SIG_PROF

## the same in rune-stack units for the instant resolver
static func stacks_for(p: Dictionary, hid: String) -> int:
	var n := 0
	var ai: Array = _ai_build(p)
	for rid in worn(p) if ai.is_empty() else ai[1]:
		n += int(RunesDB.RUNES.get(rid, {}).get("w", 0))
	if (p.has("dir") or not ai.is_empty()) and str(HeroesDB.HEROES[hid]["role"]) == str(p.get("role", "")):
		for i in nodes(p) if ai.is_empty() else int(ai[0]):
			n += int(NODE_W[i])
	if sig_ready(p, hid):
		n += SIG_W
	return n

# ============================================================ 基地
static func level(world: Dictionary, room: String) -> int:
	return int(club(world)["base"].get(room, 0))

static func next_cost(world: Dictionary, room: String) -> int:
	var lv := level(world, room)
	return -1 if lv >= BASE_MAX else int(BASE[room]["cost"][lv])

static func upgrade(season: Dictionary, room: String) -> Dictionary:
	var w: Dictionary = season["world"]
	var cost := next_cost(w, room)
	if cost < 0:
		return {"ok": false, "why": "已经是最高级"}
	if Finance.money(w) < cost:
		return {"ok": false, "why": "资金不够，还差 %d" % (cost - Finance.money(w))}
	Finance.book(season, -cost, "基地 · %s %d 级" % [BASE[room]["name"], level(w, room) + 1])
	club(w)["base"][room] = level(w, room) + 1
	return {"ok": true, "why": "%s 升到 %d 级：%s" % [BASE[room]["name"], level(w, room), BASE[room]["desc"]]}

static func upkeep(world: Dictionary) -> int:
	var n := 0
	for r in BASE_ORDER:
		n += level(world, r)
	return n * BASE_UPKEEP

static func train_mult(world: Dictionary) -> float:
	return 1.0 + 0.07 * level(world, "gym")

static func recover_extra(world: Dictionary) -> float:
	return 1.5 * level(world, "lounge")

static func sat_extra(world: Dictionary) -> float:
	return 3.0 * level(world, "lounge")

static func income(world: Dictionary) -> int:
	return 450 * level(world, "studio")

## the data room in a match: awareness and decision of everybody
static func apply_match(world: Dictionary, tid: String, profs: Array) -> void:
	if not bool(World.team(world, tid).get("human", false)):
		return
	var v: float = 0.35 * level(world, "data")
	if v <= 0.0:
		return
	for p in profs:
		for k in ["awareness", "decision"]:
			p["attrs"][k] = clampf(float(p["attrs"][k]) + v, 1.0, 20.0)
