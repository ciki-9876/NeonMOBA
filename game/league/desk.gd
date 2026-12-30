extends RefCounted
## 电脑和手机里玩家自己发起的小事：找人聊天、自己加的日程、开直播。都有次数、效果都小，用来贴近队员，不用来刷数值。
##   聊天   每天 TALKS_PER_DAY 次，同一个人一天一次。话题 care 心情 +2 / game 关系 +1.5 / joke 关系 +1、心情 +0.5
##   日程   每周 PLANS_PER_WEEK 件，一天一件，排在工作日晚上；当天过完时结算（calendar.gd run_day 调 live_plan）
##   直播   每周 STREAMS_PER_WEEK 次，三轮弹幕，答得好收入多一点、人气 +1；疲劳 +3
## 存档：season["world"]["desk"] = {"chat": {会话: [{"m": 我说的, "s": 谁, "t": 文本, "w": 时间}]}, "talk": {"key", "day", "who": []},
##   "plans": {"key", "list": [{"d", "id"}]}, "stream": {"key", "n"}, "shows": [{"w", "tips", "score", "fame"}], "read": {会话: 条数}}
const DB = preload("res://game/league/desk_db.gd")
const World = preload("res://game/league/world.gd")
const Finance = preload("res://game/league/finance.gd")
const TALKS_PER_DAY := 2
const PLANS_PER_WEEK := 2
const STREAMS_PER_WEEK := 1
const STREAM_ROUNDS := 3
const KEEP := 40                   # lines kept per conversation

static func of(season: Dictionary) -> Dictionary:
	var w: Dictionary = season["world"]
	if not w.has("desk"):
		w["desk"] = {"chat": {}, "talk": {"key": -9, "day": -1, "who": []}, "plans": {"key": -9, "list": []}, "stream": {"key": -9, "n": 0}, "shows": [], "read": {}}
	return w["desk"]

static func _cal():
	return load("res://game/league/calendar.gd")

static func _key(season: Dictionary) -> int:
	return int(_cal().ensure(season)["key"])

static func when(season: Dictionary) -> String:
	return str(_cal().today_text(season))

static func _rng(season: Dictionary, salt) -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.seed = hash([int(season["seed"]), _key(season), int(_cal().day(season)), salt])
	return r

# ============================================================ chat
static func chat(season: Dictionary, conv: String) -> Array:
	return of(season)["chat"].get(conv, [])

static func say(season: Dictionary, conv: String, who: String, text: String) -> void:
	var c: Dictionary = of(season)["chat"]
	if not c.has(conv):
		c[conv] = []
	c[conv].append({"s": who, "t": text, "w": when(season)})
	while (c[conv] as Array).size() > KEEP:
		c[conv].pop_front()

## which conversation a story scene belongs to
static func conv_of(cast: Array) -> String:
	var o := cast.filter(func(x): return str(x) != "hero_pc" and str(x) != "")
	return str(o[0]) if o.size() == 1 else "group"

static func _talk(season: Dictionary) -> Dictionary:
	var d := of(season)
	if int(d["talk"]["key"]) != _key(season) or int(d["talk"]["day"]) != int(_cal().day(season)):
		d["talk"] = {"key": _key(season), "day": int(_cal().day(season)), "who": []}
	return d["talk"]

static func talks_left(season: Dictionary) -> int:
	return maxi(0, TALKS_PER_DAY - (_talk(season)["who"] as Array).size())

## "" = he can be written to now, else why not
static func talk_block(season: Dictionary, pid: String) -> String:
	if str(season["phase"]) == "done":
		return "休赛期大家都放假了，新赛季再聊"
	if (_talk(season)["who"] as Array).has(pid):
		return "今天已经聊过了，明天再说"
	if talks_left(season) <= 0:
		return "今天聊得够多了，明天再说"
	return ""

## three things to say: [{"topic", "text", "effect"}], the same all day
static func openers(season: Dictionary, pid: String) -> Array:
	var r := _rng(season, pid)
	var mate := is_mate(season, pid)
	var out := []
	for k in DB.TOPICS:
		var a: Array = DB.TOPICS[k]["ask"]
		out.append({"topic": k, "name": DB.TOPICS[k]["name"], "text": str(a[r.randi() % a.size()]), "effect": effect_text(str(k), mate)})
	return out

static func effect_text(topic: String, mate: bool) -> String:
	if not mate:
		return "关系 +1"
	return {"care": "心情 +2", "game": "关系 +1.5", "joke": "关系 +1 · 心情 +0.5"}[topic]

static func is_mate(season: Dictionary, pid: String) -> bool:
	return (World.team(season["world"], str(season["human"])).get("players", []) as Array).has(pid)

static func mood(season: Dictionary, pid: String) -> String:
	var w: Dictionary = season["world"]
	if w["staff"].has(pid):
		return "coach" if str(w["staff"][pid].get("team", "")) == str(season["human"]) else "away"
	if not is_mate(season, pid):
		return "away"
	var s: float = float(w["players"][pid].get("sat", 70.0))
	return "good" if s >= 65.0 else ("mid" if s >= 40.0 else "bad")

## in_person = said in the cafe, face to face: it counts the same, only the phone keeps no record of it
static func talk(season: Dictionary, pid: String, topic: String, text: String, in_person := false) -> String:
	if talk_block(season, pid) != "":
		return ""
	_talk(season)["who"].append(pid)
	var r := _rng(season, pid + topic)
	var m := mood(season, pid)
	var pool: Array = DB.COMMON[m][topic]
	if DB.REPLY.has(pid) and m != "bad" and m != "away":
		pool = DB.REPLY[pid][topic]
	var ans: String = str(pool[r.randi() % pool.size()])
	if not in_person:
		say(season, pid, "hero_pc", text)
		say(season, pid, pid, ans)
	var w: Dictionary = season["world"]
	if is_mate(season, pid):
		var p: Dictionary = w["players"][pid]
		p["sat"] = clampf(float(p.get("sat", 70.0)) + float({"care": 2.0, "game": 0.0, "joke": 0.5}[topic]), 0.0, 100.0)
		World.add_rel(w, "hero_pc", pid, float({"care": 0.0, "game": 1.5, "joke": 1.0}[topic]))
	else:
		World.add_rel(w, "hero_pc", pid, 1.0)
	return ans

# ============================================================ my own plans
static func plans(season: Dictionary) -> Array:
	var d := of(season)
	if int(d["plans"]["key"]) != _key(season):
		d["plans"] = {"key": _key(season), "list": []}
	return d["plans"]["list"]

static func plan_on(season: Dictionary, day: int) -> String:
	for x in plans(season):
		if int(x["d"]) == day:
			return str(x["id"])
	return ""

static func plan_block(season: Dictionary, day: int, moving := false) -> String:
	if day < int(_cal().day(season)):
		return "这天已经过去了"
	if day >= int(_cal().WORK_DAYS):
		return "比赛日和周日晚上不能加"
	if plan_on(season, day) != "":
		return "这天晚上已经有安排了"
	if not moving and plans(season).size() >= PLANS_PER_WEEK:
		return "这周已经加了 %d 件，够了" % PLANS_PER_WEEK
	return ""

static func add_plan(season: Dictionary, day: int, id: String) -> String:
	var why := plan_block(season, day)
	if why == "" and DB.PLANS.has(id):
		plans(season).append({"d": day, "id": id})
	return why

static func drop_plan(season: Dictionary, day: int) -> void:
	var l := plans(season)
	for i in range(l.size() - 1, -1, -1):
		if int(l[i]["d"]) == day and day >= int(_cal().day(season)):
			l.remove_at(i)

static func move_plan(season: Dictionary, from: int, to: int) -> String:
	var why := plan_block(season, to, true)
	if why != "" or from < int(_cal().day(season)):
		return why
	for x in plans(season):
		if int(x["d"]) == from:
			x["d"] = to
	return ""

## the evening of a day that has just been lived; "" = nothing planned
static func live_plan(season: Dictionary, day: int) -> String:
	var id := plan_on(season, day)
	if id == "":
		return ""
	var e: Dictionary = DB.PLANS[id]
	var w: Dictionary = season["world"]
	var ids: Array = World.team(w, str(season["human"]))["players"]
	if e.has("cost"):
		Finance.book(season, -int(e["cost"]), str(e["name"]))
	for i in ids.size():
		var p: Dictionary = w["players"][str(ids[i])]
		p["fatigue"] = clampf(float(p.get("fatigue", 0.0)) + float(e.get("fatigue", 0.0)), 0.0, 100.0)
		p["sat"] = clampf(float(p.get("sat", 70.0)) + float(e.get("sat", 0.0)), 0.0, 100.0)
		p["form"] = clampf(float(p.get("form", 0.0)) + float(e.get("form", 0.0)), -3.0, 3.0)
		if e.has("rel"):
			for j in range(i + 1, ids.size()):
				World.add_rel(w, str(ids[i]), str(ids[j]), float(e["rel"]))
	return str(e["name"])

# ============================================================ the live room
static func stream_block(season: Dictionary) -> String:
	if str(season["phase"]) == "done":
		return "休赛期不开播"
	var d := of(season)
	if int(d["stream"]["key"]) == _key(season) and int(d["stream"]["n"]) >= STREAMS_PER_WEEK:
		return "这周已经播过了，下周再来"
	return ""

static func questions(season: Dictionary) -> Array:
	var all: Array = load("res://game/story/weekend.gd").DANMU.duplicate()
	var r := _rng(season, "stream")
	var out := []
	while out.size() < STREAM_ROUNDS and not all.is_empty():
		out.append(all.pop_at(r.randi() % all.size()))
	return out

static func viewers(season: Dictionary) -> int:
	var ids: Array = World.team(season["world"], str(season["human"]))["players"]
	var f := 0.0
	for pid in ids:
		f += float(season["world"]["players"][str(pid)].get("fame", 0))
	return 240 + int(f / maxf(1.0, ids.size()) * 46.0)

## score 0..6 -> what the evening brought
static func end_stream(season: Dictionary, score: int) -> Dictionary:
	var d := of(season)
	d["stream"] = {"key": _key(season), "n": 1}
	var tips: int = 80 + viewers(season) / 12 + score * 40
	var fame: int = 1 if score >= 5 else (0 if score >= 2 else -1)
	Finance.book(season, tips, "直播打赏")
	for pid in World.team(season["world"], str(season["human"]))["players"]:
		var p: Dictionary = season["world"]["players"][str(pid)]
		p["fatigue"] = clampf(float(p.get("fatigue", 0.0)) + (3.0 if str(pid) == "hero_pc" else 1.0), 0.0, 100.0)
		p["fame"] = clampi(int(p.get("fame", 0)) + fame, 0, 100)
	var r := {"w": when(season), "tips": tips, "score": score, "fame": fame, "viewers": viewers(season)}
	d["shows"].append(r)
	while (d["shows"] as Array).size() > 12:
		d["shows"].pop_front()
	return r

# ============================================================ hot list (phone): what people talk about, from the news
const HOT_W := {"upset": 96, "comeback": 90, "award": 88, "star": 82, "sweep": 74, "story": 72, "stage": 66, "streak": 58, "intro": 44}
static func hot(season: Dictionary, n := 15) -> Array:
	var news: Array = season["news"]
	var out := []
	var seen := {}
	for i in range(news.size() - 1, maxi(-1, news.size() - 60), -1):
		var x: Dictionary = news[i]
		var t: String = str(x["text"])
		if seen.has(t):
			continue
		seen[t] = true
		var age: int = maxi(0, int(season["week"]) - int(x["week"]))
		var h: float = float(HOT_W.get(str(x["kind"]), 50)) * pow(0.62, age) + float(absi(hash(t)) % 17)
		var hd := headline(season, x)
		out.append({"text": t, "title": hd[1], "tag": hd[0], "kind": str(x["kind"]), "week": int(x["week"]), "heat": int(h * 9731.0) + absi(hash(t + "h")) % 5000, "new": age == 0})
	out.sort_custom(func(a, b): return int(a["heat"]) > int(b["heat"]))
	return out.slice(0, n)

## the clubs a news text names, in the order they stand in it
static func teams_in(season: Dictionary, t: String) -> Array:
	var out := []
	for x in season["world"]["teams"]:
		var nm: String = str((season["world"]["teams"][x] if season["world"]["teams"] is Dictionary else x)["name"])
		var k := t.find(nm)
		if k >= 0 and nm != "":
			out.append([k, nm])
	out.sort_custom(func(a, b): return int(a[0]) < int(b[0]))
	return out.map(func(q): return q[1])

## a news item as a short line for a phone: [the event it belongs to or "", the line]
static func headline(season: Dictionary, x: Dictionary) -> Array:
	var t: String = str(x["text"])
	var tag := ""
	for k in ["总决赛", "半决赛", "附加赛", "升降级附加赛", "小组赛", "联赛杯"]:
		if t.begins_with(k + "："):
			tag = k
			t = t.substr(k.length() + 1)
	var tm := teams_in(season, t)
	var sc := RegEx.create_from_string("(\\d):(\\d)").search(t)
	var score: String = sc.get_string(0) if sc != null else ""
	match str(x["kind"]):
		"upset", "sweep", "comeback", "stage":
			if tm.size() >= 2 and score != "":
				return [tag, "%s %s %s" % [tm[0], {"upset": "%s 爆冷" % score, "sweep": "2:0 横扫", "comeback": "让一追二"}.get(str(x["kind"]), score), tm[1]]]
			if t.contains("领跑"):
				return [t.split("周")[0] + "周", "%s 领跑%s" % [tm[0] if not tm.is_empty() else "", t.split("领跑")[1].trim_suffix("。")]]
			if t.contains("季后赛对阵"):
				return ["季后赛", "%s四强出炉" % t.split("常规赛")[0]]
		"star":
			var kd := RegEx.create_from_string("(\\d+/\\d+/\\d+)").search(t)
			if kd != null:
				return [tm[0] if not tm.is_empty() else "", "%s 打出 %s" % [t.split("（")[0], kd.get_string(0)]]
		"streak":
			var n := RegEx.create_from_string("(\\d+ 连[胜败])").search(t)
			if n != null and not tm.is_empty():
				return ["", "%s %s" % [tm[0], n.get_string(0)]]
		"intro":
			if t.contains("夺冠热门"):
				return ["新赛季", "%s热门：%s" % ["职业联赛" if t.contains("职业联赛") else "次级联赛", t.split("夺冠热门：")[1].trim_suffix("。")]]
			if not tm.is_empty():
				return ["新赛季", "%s 出战%s" % [tm[0], "职业联赛" if t.contains("职业联赛") else "次级联赛"]]
	var c := t.split("。")[0].split("，")[0]
	return [tag, c if c.length() <= 18 else c.left(17) + "…"]

# ============================================================ the forum (phone): threads people opened about the news
const NAMES := ["江边路人", "满级嘴强", "夜班看球", "二楼网管", "汽水不加冰", "补刀第一名", "老粉一号", "不熬夜会死", "地图没点亮", "只看辅助"]
const POSTS := {
	"upset": ["%s 赢了 %s，赛前有人敢这么猜吗", "复盘贴：%s 是怎么把 %s 打下来的"], "sweep": ["%s 横扫 %s，差距真有这么大？", "只有我心疼输的那边吗（%s 对 %s）"],
	"comeback": ["%s 让一追二，%s 到底输在哪", "心脏受不了，%s 对 %s 第三局谁看了"], "stage": ["%s 对 %s 讨论楼", "赛后：%s 和 %s 谁的问题更大"],
	"star": ["%s 这把是人打的吗", "求 %s 这套出装"], "streak": ["理性讨论：%s 还能赢几场", "%s 现在算强队了吧"], "slump": ["%s 该换谁", "%s 再这样下去要降级了"],
	"award": ["恭喜 %s", "%s 实至名归，不服来辩"], "table": ["%s 领跑，你们信到最后吗", "排名讨论：%s 之后谁有机会"], "intro": ["新赛季预测楼：谁能进前四", "开赛前立个字据：我押热门全翻车"], "other": ["今天的比赛聊聊", "闲聊楼"]}
## [{"id", "title", "text", "who", "kind", "re", "like", "when", "ours"}], the busiest first
static func forum(season: Dictionary, n := 24) -> Array:
	var out := []
	var us: String = str(World.team(season["world"], str(season["human"])).get("name", ""))
	for x in hot(season, n):
		var t: String = str(x["text"])
		var tm := teams_in(season, t)
		var kind: String = str(x["kind"])
		if kind == "streak" and t.contains("连败"):
			kind = "slump"
		if kind == "stage" and t.contains("领跑"):
			kind = "table"
		var h: int = absi(hash(t + "post"))
		var form: String = str((POSTS.get(kind, POSTS["other"]) as Array)[h % 2])
		var need: int = form.count("%s")
		var who := [t.split("（")[0]] if kind == "star" else tm
		if who.size() < need:
			form = str((POSTS["other"] as Array)[h % 2])
			need = 0
		out.append({"id": h, "title": form % who.slice(0, need) if need > 0 else form, "text": t, "who": NAMES[h % NAMES.size()], "kind": kind, "re": 6 + h % 90 + int(x["heat"]) / 9000, "like": 20 + h % 700,
			"when": ("%d 分钟前" % (3 + h % 55)) if bool(x["new"]) and h % 3 == 0 else (("%d 小时前" % (1 + h % 20)) if bool(x["new"]) else "%d 周前" % maxi(1, int(season["week"]) - int(x["week"]))), "ours": us != "" and t.contains(us)})
	return out

const TALK_UP := ["这也太能打了吧", "我说什么来着，早就看好他们", "今晚的下饭视频有了", "建议反复观看", "这波可以写进教科书"]
const TALK_DOWN := ["就这？", "先别急着吹，看下一场", "对面状态太差了好吧", "解说都看沉默了", "输的那边今晚睡不着了"]
const TALK_MID := ["有没有人说一下版本答案是什么", "只有我在看他们的队服吗", "蹲一个完整录像", "这赛季真的每周都有事", "楼上说得对，但是我不服"]
static func comments(text: String, n := 4) -> Array:
	var r := RandomNumberGenerator.new()
	r.seed = hash(text)
	var names := NAMES.duplicate()
	var used := {}
	var out := []
	var pools := [TALK_UP, TALK_DOWN, TALK_MID]
	for i in 30:
		if out.size() >= n or names.is_empty():
			break
		var pool: Array = pools[i % 3]
		var said: String = str(pool[r.randi() % pool.size()])
		if used.has(said):
			continue
		used[said] = true
		out.append({"name": str(names.pop_at(r.randi() % names.size())), "text": said, "like": r.randi_range(12, 990)})
	out.sort_custom(func(a, b): return int(a["like"]) > int(b["like"]))
	return out

# ============================================================ album (phone): the pictures of what this life has seen
const PLACES := {"cg_bbq": "江边烧烤", "cg_breakfast": "大熊家的早餐店", "cg_cafe_night": "深夜的星火网咖", "cg_campus_club": "电竞社活动室", "cg_campus_night": "校园的晚上",
	"cg_campus_stage": "校际赛舞台", "cg_city_stage": "城市赛舞台", "cg_empty_cafe": "打烊以后的网咖", "cg_rooftop": "天台", "cg_trophy_tv": "电视里的奖杯"}
static func album(season: Dictionary) -> Array:
	var Scenes = load("res://game/story/scenes.gd")
	var out := []
	var seen: Dictionary = Scenes.st(season)["scenes"]
	for id in seen:
		var sc: Dictionary = Scenes.get_scene(str(id))
		if str(sc.get("show", "cg")) == "cg" and str(sc.get("bg", "")) != "":
			out.append({"id": str(id), "bg": str(sc["bg"]), "title": str(sc.get("title", "")), "place": str(PLACES.get(str(sc["bg"]), "")), "t": seen[id]})
	return out
