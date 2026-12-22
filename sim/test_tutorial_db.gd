extends SceneTree
## 新手流程文本（game/story/tutorial_db.gd）的数据检查；加 `-- --dump <路径>` 时另外导出审稿用的 Markdown。
##   godot --headless --script res://sim/test_tutorial_db.gd
##   godot --headless --script res://sim/test_tutorial_db.gd -- --dump docs/design/新手流程台词.md
const T = preload("res://game/story/tutorial_db.gd")
const Heroes = preload("res://heroes_db.gd")
const SDB = preload("res://game/story/scenes_db.gd")
const WDB = preload("res://game/story/weekend_db.gd")
const Tut = preload("res://game/story/tutorial.gd")

var fails := 0
func check(name: String, ok: bool, info := "") -> void:
	print(("PASS " if ok else "FAIL ") + name + ("" if ok or info == "" else "  " + info))
	if not ok:
		fails += 1

func _beats_ok(beats: Array, where: String, bad: Array) -> void:
	for b in beats:
		var s: String = str(b.get("s", ""))
		if s != "" and not T.NAMES.has(s):
			bad.append("%s 说话人 %s" % [where, s])
		for c in b.get("if", []):
			if not T.PAST.has(str(c[0])):
				bad.append("%s 条件 %s" % [where, str(c[0])])
		if str(b.get("t", "")).strip_edges() == "":
			bad.append("%s 空行" % where)
		if str(b.get("t", "")).contains("W 键") or str(b.get("t", "")).contains("按 W"):
			bad.append("%s 写了 W" % where)

func _scene_ok(id: String, sc: Dictionary, bad: Array) -> void:
	_beats_ok(sc.get("beats", []), id, bad)
	for ch in sc.get("choices", []):
		_beats_ok(ch.get("reply", []), id + " 回应", bad)
		for k in (ch.get("set", {}) as Dictionary).keys():
			if not T.PAST.has(str(k)):
				bad.append("%s 选项写入未知键 %s" % [id, str(k)])
	var pasts := 0
	for ch in sc.get("choices", []):
		if bool(ch.get("past", false)):
			pasts += 1
	if not (sc.get("choices", []) as Array).is_empty() and pasts != 1:
		bad.append("%s 原本历史选项应恰好 1 个（现在 %d）" % [id, pasts])

func _initialize() -> void:
	var bad := []
	for id in T.SCENES:
		_scene_ok(id, T.SCENES[id], bad)
	for id in T.CALLBACKS:
		_scene_ok(id, T.CALLBACKS[id], bad)
	check("scenes: speakers, conditions, choices are valid", bad.is_empty(), str(bad))

	# the callbacks live twice (the review doc reads tutorial_db; the story reads scenes_db / weekend_db): same lines
	var cb_story := {"cb_prince_meet": [SDB.SCENES, "sc_cb_prince_meet"], "cb_gu_forum": [SDB.SCENES, "sc_cb_gu_forum"], "cb_gu_tickets": [SDB.SCENES, "sc_cb_gu_tickets"],
		"cb_gu_tryout": [WDB.EVENTS, "wk_cb_gu_tryout"], "cb_chen_poster": [WDB.EVENTS, "wk_cb_chen_poster"]}
	var drift := []
	for id in T.CALLBACKS:
		if not cb_story.has(id) or not (cb_story[id][0] as Dictionary).has(cb_story[id][1]):
			drift.append("%s missing in the story data" % id)
			continue
		var live: Dictionary = (cb_story[id][0] as Dictionary)[cb_story[id][1]]
		var src: Dictionary = T.CALLBACKS[id]
		var a: Array = Tut.story_beats(src["beats"])
		var b: Array = live["beats"]
		if a.size() != b.size():
			drift.append("%s beats %d vs %d" % [id, a.size(), b.size()])
		else:
			for i in a.size():
				if str(a[i]["t"]) != str(b[i]["t"]) or str(a[i]["s"]) != str(b[i]["s"]):
					drift.append("%s beat %d differs" % [id, i])
		var la: Array = src["choices"]
		var lb: Array = live["choices"]
		if la.size() != lb.size():
			drift.append("%s choices %d vs %d" % [id, la.size(), lb.size()])
		else:
			for i in la.size():
				if str(la[i]["label"]) != str(lb[i]["label"]):
					drift.append("%s choice %d differs" % [id, i])
	check("callbacks: story data matches tutorial_db", drift.is_empty(), str(drift))

	var miss := []
	for step in T.FLOW:
		match str(step[0]):
			"scene":
				if not T.SCENES.has(step[1]): miss.append(step[1])
			"match":
				if not T.MATCHES.has(step[1]): miss.append(step[1])
			"branch":
				for v in (step[2] as Dictionary).values():
					for sid in v:
						if not T.SCENES.has(sid): miss.append(sid)
	for sid in T.REVIEW:
		if not T.SCENES.has(sid): miss.append(sid)
	check("flow references existing scenes / matches", miss.is_empty(), str(miss))

	var hbad := []
	for role in T.DRAFT["pool"]:
		for hid in T.DRAFT["pool"][role]:
			if not Heroes.HEROES.has(hid) or str(Heroes.HEROES[hid]["role"]) != role:
				hbad.append(hid)
	for hid in T.COUNTERS:
		if not Heroes.HEROES.has(hid): hbad.append(hid)
		for w in T.COUNTERS[hid]["weak"]:
			if not Heroes.HEROES.has(w): hbad.append(w)
	for m in T.MATCHES.values():
		for hid in m.get("pick", []):
			if not Heroes.HEROES.has(hid): hbad.append(hid)
	check("draft pool / counters / matches use real heroes in the right role", hbad.is_empty(), str(hbad))

	var pool := []
	for role in T.DRAFT["pool"]:
		pool.append_array(T.DRAFT["pool"][role])
	check("draft pool has 9 heroes (2 bans + 6 picks fit)", pool.size() == 9 and T.DRAFT["order"].size() == 8, str(pool.size()))
	check("every pool hero has a counter line", pool.all(func(h): return T.COUNTERS.has(h)))

	var args := OS.get_cmdline_user_args()
	var i := args.find("--dump")
	if i >= 0 and i + 1 < args.size():
		var path: String = args[i + 1]
		var f := FileAccess.open("res://" + path, FileAccess.WRITE)
		f.store_string(_markdown())
		f.close()
		print("wrote ", path)
	print("RESULT %s (%d failed)" % ["OK" if fails == 0 else "FAIL", fails])
	quit(1 if fails > 0 else 0)

# ------------------------------------------------------------ review export
func _who(b: Dictionary) -> String:
	if b.has("name"):
		return str(b["name"])
	var s: String = str(b.get("s", ""))
	if s == "":
		return ""
	if s == "hero_pc":
		return "江驰"
	return str(T.NAMES.get(s, s))

func _cond(b: Dictionary) -> String:
	var parts := []
	for c in b.get("if", []):
		parts.append("%s=%s" % [str(c[0]), str(c[1])])
	return "" if parts.is_empty() else "〔仅当 %s〕" % "、".join(parts)

func _line(b: Dictionary) -> String:
	var who := _who(b)
	var t: String = str(b["t"])
	var c := _cond(b)
	if who == "":
		return "- %s*%s*" % [c, t]
	return "- %s**%s**：%s" % [c, who, t]

func _scene_md(id: String, sc: Dictionary, extra := "") -> String:
	var form: String = "手机" if str(sc.get("show", "cg")) == "phone" else "插图 · 背景 `%s`" % str(sc.get("bg", ""))
	var out := "#### %s（`%s`，%s）%s\n\n" % [str(sc.get("title", "")), id, form, extra]
	for b in sc.get("beats", []):
		out += _line(b) + "\n"
	var chs: Array = sc.get("choices", [])
	if not chs.is_empty():
		out += "\n选项：\n\n"
		for ch in chs:
			var tag := "（原本历史）" if bool(ch.get("past", false)) else ""
			var st: Dictionary = ch.get("set", {})
			var sets := ""
			if not st.is_empty():
				var kv := []
				for k in st:
					kv.append("%s=%s" % [k, str(st[k])])
				sets = "　→ 记下 " + "、".join(kv)
			out += "1. %s%s%s\n" % [str(ch["label"]), tag, sets]
			for r in ch.get("reply", []):
				out += "   " + _line(r) + "\n"
	return out + "\n"

func _markdown() -> String:
	var md := "# NeonMOBA · 新手流程台词（审稿稿）\n\n"
	md += "> 由 `sim/test_tutorial_db.gd -- --dump` 从 `game/story/tutorial_db.gd` 导出，**改台词请改数据文件再重新导出**。设计见 `新手流程设计.md`。\n"
	md += "> 写法：斜体 = 旁白；括号里是江驰的内心独白；〔仅当 …〕= 按前世记录显示的分支行。前世记录的键：x2 选拔赛结果、x5 校际赛结果、ban_falcon 是否禁了鹰隼、replied 是否回了唐骁的帖、chen 是否请陈一帆来星火、vow 组队之夜说的话。跳过对局按赢；没玩过新手剧情按原本历史（x5=lose、vow=city 等）。\n\n"
	md += "## 新人物\n\n"
	for id in T.NEW_PEOPLE:
		var p: Dictionary = T.NEW_PEOPLE[id]
		md += "- **%s**（%s，%d 岁）：%s。%s\n" % [p["name"], p["role"], int(p["age"]), p["line"], p["desc"]]
	md += "\n## 一、前世 · 开端（按播放顺序）\n\n"
	var act_names := {"t1": "第 1 幕 · 星火网咖 · 周五夜", "t2": "第 2 幕 · 电竞社 · 校队选拔", "t3": "第 3 幕 · 校队群 · 论坛",
		"t4": "第 4 幕 · 校际赛前夜", "t5": "第 5 幕 · 校际赛", "t6": "第 6 幕 · 赛后", "t7": "第 7 幕 · 组队之夜",
		"t8": "第 8 幕 · 前世快进（第二局起作为「前世 · 回顾」）", "re": "重生", "pi": "选第四人之前"}
	var last := ""
	for step in T.FLOW:
		var kind: String = str(step[0])
		if kind == "scene" or kind == "branch":
			var ids: Array = [step[1]] if kind == "scene" else []
			if kind == "branch":
				for v in ["lose", "win"]:
					ids.append_array(step[2][v])
			for sid in ids:
				var key: String = str(sid).substr(0, 2)
				if key != last:
					md += "### %s\n\n" % act_names.get(key, key)
					last = key
				var extra := ""
				if kind == "branch":
					extra = "　〔校际赛%s〕" % ("输了" if sid in step[2]["lose"] else "赢了 / 跳过")
				md += _scene_md(sid, T.SCENES[sid], extra)
		elif kind == "match":
			var m: Dictionary = T.MATCHES[step[1]]
			var ttl: String = str(m["title"])
			md += "> 🎮 **对局：%s**" % ttl
			if m.has("to_win"):
				md += "（先赢 %d 回合）" % int(m["to_win"])
			if str(m.get("steps", "")) != "":
				md += "　教学提示：`%s` 组" % str(m["steps"])
			md += "\n\n"
		elif kind == "draft":
			md += "> 🎮 **简化禁选**（见第三节）\n\n"
	md += "## 二、对局里的播报\n\n"
	for k in T.BARKS:
		md += "- `%s`：%s\n" % [k, T.BARKS[k]]
	md += "\n## 三、简化禁选（第 5 幕）\n\n"
	var hs: Dictionary = Heroes.HEROES
	for role in T.DRAFT["pool"]:
		var names := []
		for hid in T.DRAFT["pool"][role]:
			names.append(str(hs[hid]["short"]))
		md += "- %s：%s\n" % [{"tank": "坦克", "carry": "输出", "support": "辅助"}[role], " / ".join(names)]
	md += "\n台词：\n\n"
	for k in T.DRAFT["lines"]:
		for b in T.DRAFT["lines"][k]:
			md += "- `%s`　%s\n" % [k, _line(b).substr(2)]
	md += "\n英雄提示（「怕谁」只写模拟里成立的对位）：\n\n| 英雄 | 怕谁 | 提示文字 |\n|---|---|---|\n"
	for hid in T.COUNTERS:
		var w := []
		for x in T.COUNTERS[hid]["weak"]:
			w.append(str(hs[x]["short"]))
		md += "| %s | %s | %s |\n" % [str(hs[hid]["short"]), "、".join(w), T.COUNTERS[hid]["why"]]
	md += "\n## 四、教学提示\n\n"
	var groups := {"ops": "操作（第 1 幕木桩）", "rounds": "回合（第 2 幕选拔赛）", "draft": "禁选（第 5 幕）", "series": "赛前流程（重生后城市赛第一场）"}
	for g in T.STEPS:
		md += "**%s**\n\n" % groups.get(g, g)
		for s in T.STEPS[g]:
			md += "1. %s　*（完成：%s）*\n" % [s["text"], s["done"]]
		md += "\n"
	md += "## 五、重生之后的回调\n\n"
	for id in T.CALLBACKS:
		var cb: Dictionary = T.CALLBACKS[id]
		md += _scene_md(id, cb, "　〔时机：%s〕" % str(cb["when"]))
	return md
