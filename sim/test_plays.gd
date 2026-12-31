extends SceneTree
## 剧本检查：每份剧本都读得懂；台词不超过 22 个字；「……」只归 Mute 和 Zero；机位、动作、声音都有；第一世的剧本里不出现重生。
const T := preload("res://game/story/play_text.gd")
const Cast := preload("res://ui/story/cast.gd")
const Shots := preload("res://ui/story/shots.gd")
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
		for x in p["people"]:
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
func _walk(id: String, p: Dictionary, body: Array) -> void:
	for c in body:
		var v: String = str(c.get("v", ""))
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
