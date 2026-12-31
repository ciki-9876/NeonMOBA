extends SceneTree
## 剧本检查：每份剧本都读得懂；命令都演得出来；站位、屏幕页面都有；台词不超过 22 个字；「……」只归 Mute 和 Zero；机位、动作、声音都有；第一世的剧本里不出现重生。
const T := preload("res://game/story/play_text.gd")
const Cast := preload("res://ui/story/cast.gd")
const Shots := preload("res://ui/story/shots.gd")
const Sets := preload("res://ui/story/sets.gd")
const L := preload("res://toy/cafe/layout.gd")
const NOT_YET := ["场", "快放"]                             # 读得懂，但 ui/story/play.gd 还不会演
const CURTAIN := ["拉开", "合上", "亮", "黑", "闪", "白", "定住", "放开"]
const SCREENS := {"礼堂": ["大屏"], "网咖": ["电视", "白板"]}   # 哪个场有哪块屏，见 ui/story/boards.gd
const PAGES := ["待机", "关", "比分", "最后", "空", "星火", "决赛", "采访"]
const PHONES := ["论坛", "唐骁的帖子"]                          # ui/story/forum.gd
const SPOIL := ["重生", "前世", "上一世", "这一世", "重来一次", "中国", "国家"]
var bad := 0
func check(what: String, ok: bool, more := "") -> void:
	if not ok:
		bad += 1
		print("FAIL ", what, "  ", more)
func _init() -> void:
	var n := 0
	for f in DirAccess.get_files_at(T.DIR):
		if not f.ends_with(".txt"):
			continue
		n += 1
		var id := f.trim_suffix(".txt")
		var p: Dictionary = T.load_play(id)
		check(id + " 读得懂", (p["errors"] as Array).is_empty(), str(p["errors"]))
		check(id + " 有标题和目的", str(p["title"]) != "" and str(p["aim"]) != "" and str(p["id"]) == id)
		check(id + " 有这个场", str(p["set"]) == "网咖" or Sets.S.has(str(p["set"])), str(p["set"]))
		for x in p["people"]:
			check(id + " 有这个站位", _place_ok(str(p["set"]), str(x["at"])) or str(x["who"]) in ["观众", "客人"], str(x["at"]))
			check(id + " 认识这个人", not Cast.of(str(x["who"])).is_empty(), str(x["who"]))
			check(id + " 会这个动作", str(x["do"]) == "" or Cast.DO.has(x["do"]), str(x["do"]))
		for q in T.lines_of(p["body"]):
			var words: String = str(q[2])
			check("%s 第 %d 行不超过 22 个字" % [id, q[0]], words.length() <= 22 or q[1] in ["心声", "旁白"], "%d：%s" % [words.length(), words])
			check("%s 第 %d 行的省略号" % [id, q[0]], not words.contains("…") or q[1] in ["凌霄", "沈默"], words)
			for w in SPOIL:
				check("%s 第 %d 行不剧透" % [id, q[0]], not id.begins_with("op_") or not words.contains(w), words)
		_walk(id, p, p["body"])
	check("找到剧本", n >= 8, str(n))
	print("plays: %d, failures: %d" % [n, bad])
	print("ALL PASSED" if bad == 0 else "FAILED")
	quit(0 if bad == 0 else 1)
func _place_ok(where: String, at: String) -> bool:
	if where == "网咖":
		var k := str(Cast.CAFE.get(at, at))
		return Cast.CAFE_STAND.has(at) or L.STANDS.has(k) or L.seats({"gym": 0, "lounge": 0, "data": 0, "studio": 0}).has(k)
	var d: Dictionary = Sets.S.get(where, {})
	return (d.get("seats", {}) as Dictionary).has(at) or (d.get("stands", {}) as Dictionary).has(at)
func _walk(id: String, p: Dictionary, body: Array) -> void:
	for c in body:
		var v: String = str(c.get("v", ""))
		var here := "%s 第 %d 行" % [id, c["n"]]
		check(here + "的命令已经能演", not c["c"] in NOT_YET, str(c["c"]))
		var to: String = {"走": " 到 ", "站": " 在 ", "进": " 从 ", "出": " 去 "}.get(c["c"], "")
		if to != "":
			check(here + "的人", not Cast.of(v.get_slice(to, 0)).is_empty(), v)
			if c["c"] != "出" or v.contains(to):
				check(here + "的站位", v.contains(to) and _place_ok(str(p["set"]), v.get_slice(to, 1).get_slice("，", 0)), v)
		if c["c"] == "幕":
			check(here + "的幕", v.get_slice("，", 0) in CURTAIN, v)
		elif c["c"] in ["大屏", "电视", "物"]:
			var which: String = v.get_slice(" ", 0) if c["c"] == "物" else str(c["c"])
			var page: String = v.get_slice(" ", 1) if c["c"] == "物" else v.get_slice(" ", 0)
			check(here + "的屏幕", which in SCREENS.get(str(p["set"]), []) and page in PAGES, v)
		elif c["c"] == "手机":
			check(here + "的手机页面", v in PHONES, v)
		if c["c"] in ["说", "做"]:
			check("%s 第 %d 行的人" % [id, c["n"]], not Cast.of(str(c["who"])).is_empty(), str(c["who"]))
			for w in c["act"]:
				check("%s 第 %d 行的动作" % [id, c["n"]], Cast.DO.has(w) or Cast.FACE.has(w) or w in Cast.HOW, str(w))
		elif c["c"] == "镜头":
			var who := v.get_slice("，", 0)
			var ok: bool = not Shots.get_shot(id, str(p["set"]), who).is_empty()
			if not ok:
				ok = Array(who.split("和")).all(func(q): return Cast.WHO.has(q))
			check("%s 第 %d 行的机位" % [id, c["n"]], ok, v)
		elif c["c"] in ["声音", "音乐", "环境声"] and not v in ["停", "断"]:
			check("%s 第 %d 行的声音" % [id, c["n"]], ResourceLoader.exists("res://sfx/story/%s.wav" % v.get_slice("，", 0)), v)
		for k in ["body", "else"]:
			if c.get(k) is Array and c["c"] != "战斗":
				_walk(id, p, c[k])
		for o in c.get("opts", []):
			_walk(id, p, o["body"])
