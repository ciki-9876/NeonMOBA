extends RefCounted
## 读剧本文件（game/story/plays/*.txt，格式见 docs/design/剧本格式.md），变成一串命令给演出播放器 ui/story/play.gd。纯文本处理，不碰画面。
##   load_play("op_match") -> {"id", "title", "date", "set", "day", "people": [{who, at, do}], "aim", "body": [命令]}
##   命令 = {"c": 种类, ...}；带缩进内容的命令把内容放在 "body" 或 "opts" 里
const DIR := "res://game/story/plays/"
const HEAD := {"编号": "id", "标题": "title", "日期": "date", "场": "set", "人物": "people", "目的": "aim", "时段": "day"}
## 一行开头是这些词，就是命令；其余的「名字：话」都是说话
const CMDS := ["镜头", "走", "进", "出", "停", "声音", "音乐", "环境声", "心声", "旁白", "黑屏", "场", "大屏", "电视", "结算", "起名", "转", "站", "战斗", "手机", "选", "走动", "若", "否则", "完", "记住", "幕", "灯", "字", "车", "物", "日期", "登录", "快放"]

static func load_play(id: String) -> Dictionary:
	var f := DIR + id + ".txt"
	if not FileAccess.file_exists(f):
		push_error("没有这份剧本：" + f)
		return {}
	return parse(FileAccess.get_file_as_string(f))

static func parse(src: String) -> Dictionary:
	var out := {"id": "", "title": "", "date": "", "set": "", "day": "", "people": [], "aim": "", "body": [], "errors": []}
	var lines := []
	var head := true
	var n := 0
	for raw in src.replace("\r", "").split("\n"):
		n += 1
		var s: String = raw.replace("\t", "  ").rstrip(" 　")
		var t := s.strip_edges()
		if t == "" or t.begins_with("#"):
			continue
		if head:
			if t.begins_with("---"):
				head = false
				continue
			var i := t.find("：")
			var k := t.substr(0, i) if i > 0 else ""
			if not HEAD.has(k):
				out["errors"].append("第 %d 行：不认识的开头「%s」" % [n, t])
				continue
			var v := t.substr(i + 1).strip_edges()
			if k == "人物":
				(out["people"] as Array).append_array(_people(v))
			else:
				out[HEAD[k]] = v
			continue
		if t.begins_with("目的："):
			out["aim"] = t.substr(3).strip_edges()
			continue
		lines.append({"in": s.length() - s.strip_edges(true, false).length(), "t": t, "n": n})
	var at := [0]
	out["body"] = _block(lines, at, -1, out["errors"])
	if at[0] < lines.size():
		out["errors"].append("第 %d 行：多出来的「%s」" % [lines[at[0]]["n"], lines[at[0]]["t"]])
	return out

## 大熊 在 吧台1，吃面；小鱼 在 门口，看手机
static func _people(v: String) -> Array:
	var out := []
	for q in v.split("；", false):
		var a := q.strip_edges().split(" 在 ", false)
		if a.size() < 2:
			continue
		var b := a[1].split("，", false)
		out.append({"who": a[0].strip_edges(), "at": b[0].strip_edges(), "do": b[1].strip_edges() if b.size() > 1 else ""})
	return out

static func _block(L: Array, at: Array, above: int, err: Array) -> Array:
	var out := []
	var lv := -1
	while at[0] < L.size():
		var q: Dictionary = L[at[0]]
		if int(q["in"]) <= above:
			break
		if lv < 0:
			lv = int(q["in"])
		if int(q["in"]) != lv:
			err.append("第 %d 行：缩进对不上「%s」" % [q["n"], q["t"]])
			at[0] += 1
			continue
		var t: String = q["t"]
		if t in ["否则", "完"]:
			break
		var c := line(t)
		c["n"] = q["n"]
		at[0] += 1
		match str(c["c"]):
			"选":
				c["opts"] = _opts(L, at, lv, err)
			"走动", "战斗", "手机":
				c["body"] = _block(L, at, lv, err) if c["c"] != "战斗" else _plain(L, at, lv)
			"若":
				c["body"] = _block(L, at, lv, err)
				c["else"] = []
				if at[0] < L.size() and L[at[0]]["t"] == "否则" and int(L[at[0]]["in"]) == lv:
					at[0] += 1
					c["else"] = _block(L, at, lv, err)
				if at[0] < L.size() and L[at[0]]["t"] == "完" and int(L[at[0]]["in"]) == lv:
					at[0] += 1
				else:
					err.append("第 %d 行：「若」没有写「完」" % q["n"])
			"?":
				err.append("第 %d 行：看不懂「%s」" % [q["n"], t])
				continue
		out.append(c)
	return out

static func _plain(L: Array, at: Array, above: int) -> Array:
	var out := []
	while at[0] < L.size() and int(L[at[0]]["in"]) > above:
		out.append(str(L[at[0]]["t"]))
		at[0] += 1
	return out

static func _opts(L: Array, at: Array, above: int, err: Array) -> Array:
	var out := []
	while at[0] < L.size() and int(L[at[0]]["in"]) > above:
		var q: Dictionary = L[at[0]]
		at[0] += 1
		var kind := ""
		var t: String = q["t"]
		if t.contains("｜"):
			kind = t.get_slice("｜", 0)
			t = t.get_slice("｜", t.get_slice_count("｜") - 1)
		out.append({"kind": kind, "t": t, "body": _block(L, at, int(q["in"]), err)})
	return out

static func line(t: String) -> Dictionary:
	var side := false
	if t.begins_with("同时 "):                          # 不等它做完，后面的接着演
		side = true
		t = t.substr(3).strip_edges()
	var out := {}
	var i := t.find("：")
	var k := t.substr(0, i) if i >= 0 else t
	var v := t.substr(i + 1).strip_edges() if i >= 0 else ""
	if k in CMDS:
		out = {"c": k, "v": v}
		if k == "记住":
			for q in v.split("，", false):
				out["set"] = out.get("set", {})
				out["set"][q.get_slice("=", 0).strip_edges()] = q.get_slice("=", 1).strip_edges() if q.contains("=") else "true"
		elif k == "若":
			out["key"] = v.get_slice("=", 0).strip_edges()
			out["is"] = v.get_slice("=", 1).strip_edges() if v.contains("=") else "true"
	else:
		var act := ""
		var who := k
		var a := t.find("（")
		var b := t.find("）")
		if a > 0 and b > a and (i < 0 or a < i):
			who = t.substr(0, a)
			act = t.substr(a + 1, b - a - 1)
			var rest := t.substr(b + 1)
			v = rest.substr(1).strip_edges() if rest.begins_with("：") else ""
			if rest != "" and not rest.begins_with("："):
				who = ""
		if who == "" or who.contains(" ") or who.length() > 6 or (act == "" and v == ""):
			return {"c": "?"}
		out = {"c": "说" if v != "" else "做", "who": who, "act": Array(act.split("、", false)), "v": v}
	if side:
		out["side"] = true
	return out

## 这一场里所有说出来的话，查长度和禁用写法用：[[行号, 谁, 话]]
static func lines_of(body: Array) -> Array:
	var out := []
	for c in body:
		if c["c"] in ["说", "心声", "旁白"]:
			out.append([c["n"], str(c.get("who", c["c"])), str(c["v"])])
		for q in ["body", "else"]:
			if c.get(q) is Array and c["c"] != "战斗":
				out.append_array(lines_of(c[q]))
		for o in c.get("opts", []):
			out.append_array(lines_of(o["body"]))
	return out
