extends SceneTree
## 「战队」页改版示意：数值是示例，未接进游戏。
const S := preload("res://proto3d/stage.gd")
var f := 0
var F: Font
func _initialize() -> void:
	root.use_hdr_2d = false
	F = load("res://art/fonts/NotoSansSC-Medium-subset.otf")
	root.msaa_2d = Viewport.MSAA_4X
	var bg := TextureRect.new()
	var im := Image.load_from_file(S.out("cafe_wide.png"))
	im.resize(80, 45, Image.INTERPOLATE_LANCZOS)
	im.resize(1280, 720, Image.INTERPOLATE_CUBIC)
	bg.texture = ImageTexture.create_from_image(im)
	bg.modulate = Color(0.42, 0.40, 0.55)
	root.add_child(bg)
	var c := Page.new()
	c.F = F
	c.size = Vector2(1280, 720)
	for q in ["bear_grin", "ash_calm", "fish_worry", "rin_calm"]:
		var p := Image.load_from_file(S.out("face_%s.png" % q))
		p.generate_mipmaps()
		c.faces.append(ImageTexture.create_from_image(p))
	root.add_child(c)

func _process(_d: float) -> bool:
	f += 1
	if f == 4:
		preload("res://proto3d/stage.gd").grab(root).save_png(S.out("ui_team.png"))
		print("note saved")
		return true
	return false

class Page extends Control:
	var F: Font
	var faces: Array = []
	const INK := Color("120d2b")
	const PANEL := Color(0.105, 0.085, 0.215, 0.94)
	const LINE := Color("5b4fa8")
	const TXT := Color("f4f0ff")
	const DIM := Color("b9b0e0")
	const ORANGE := Color("ff9a3c")
	const GREEN := Color("6fe39a")
	const RED := Color("ff7a86")
	const CYAN := Color("62d2ff")
	func box(r: Rect2, col: Color, rad := 14, line := Color(0, 0, 0, 0), w := 2) -> void:
		var s := StyleBoxFlat.new()
		s.bg_color = col
		s.set_corner_radius_all(rad)
		s.anti_aliasing = true
		if line.a > 0.0:
			s.border_color = line
			s.set_border_width_all(w)
		draw_style_box(s, r)
	func t(p: Vector2, s: String, sz: int, col := TXT, al := HORIZONTAL_ALIGNMENT_LEFT, w := -1.0) -> void:
		draw_string(F, p, s, al, w, sz, col)
	func wid(s: String, sz: int) -> float:
		return F.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, sz).x
	func chip(p: Vector2, s: String, col: Color, fill := 0.18, sz := 15) -> float:
		var w: float = wid(s, sz) + 20.0
		box(Rect2(p, Vector2(w, 27)), Color(col, fill), 13, col, 1)
		t(p + Vector2(10, 19), s, sz, col.lightened(0.25))
		return w
	func bar(r: Rect2, k: float, col: Color) -> void:
		box(r, Color(0, 0, 0, 0.45), int(r.size.y / 2))
		box(Rect2(r.position, Vector2(maxf(r.size.y, r.size.x * k), r.size.y)), col, int(r.size.y / 2))
	func _draw() -> void:
		# header with the goal
		box(Rect2(24, 18, 1232, 66), PANEL, 18, LINE)
		t(Vector2(48, 60), "星火", 28, ORANGE)
		t(Vector2(118, 58), "次级联赛 · 第 2 名", 17, DIM)
		box(Rect2(330, 28, 600, 46), Color(ORANGE, 0.16), 14, ORANGE, 2)
		t(Vector2(350, 58), "赛季目标", 16, ORANGE)
		t(Vector2(434, 58), "打进前四，拿到季后赛名额", 18)
		bar(Rect2(676, 47, 136, 10), 0.72, ORANGE)
		t(Vector2(826, 58), "再赢 1 场", 16, ORANGE.lightened(0.3))
		t(Vector2(960, 58), "还剩 2 周", 16, DIM)
		t(Vector2(1060, 59), "资金 21,400", 20, GREEN, HORIZONTAL_ALIGNMENT_RIGHT, 176)
		# four cards
		var d := [
			{"n": "大熊", "r": "坦克", "rc": Color("5a9bff"), "pos": "扛伤型 · 先手", "up": ["配合", 13], "dn": ["操作", 9], "wk": "配合 +0.4", "path": ["先手", "嘲讽 +0.3 秒", "全队减伤"], "at": 1, "hero": "重锚 精通 · 铁壁 熟悉", "fat": 0.22},
			{"n": "江驰 Ash", "r": "输出", "rc": Color("ff6a4a"), "pos": "突进型 · 收割", "up": ["操作", 14], "dn": ["心态", 8], "wk": "决断 +0.3", "path": ["突进", "击倒回蓝", "残局专家"], "at": 1, "hero": "漂移者 精通 · 绯刃 精通", "fat": 0.35},
			{"n": "小鱼", "r": "辅助", "rc": Color("4fd88a"), "pos": "保护型 · 救人", "up": ["意识", 12], "dn": ["心态", 6], "wk": "心态 +0.5", "path": ["护盾", "救人加速", "双重护盾"], "at": 0, "hero": "星语 精通 · 潮歌 精通", "fat": 0.18},
			{"n": "Rin", "r": "输出 · 替补", "rc": Color("ff6a4a"), "pos": "远程型 · 爆发", "up": ["反应", 14], "dn": ["配合", 6], "wk": "配合 +0.2", "path": ["狙击", "首发暴击", "一击定局"], "at": 0, "hero": "鹰隼 熟悉 · 烬星 熟悉", "fat": 0.10},
		]
		for i in 4:
			var q: Dictionary = d[i]
			var x: float = 24 + i * 311.0
			box(Rect2(x, 98, 299, 474), PANEL, 20, LINE)
			var st := Rect2(x + 10, 108, 279, 186)
			draw_texture_rect_region(faces[i], st, Rect2(20, 60, 680, 453))
			box(Rect2(x + 10, 256, 279, 38), Color(INK, 0.72), 0)
			t(Vector2(x + 22, 283), q["n"], 22)
			var rw: float = wid(q["r"], 15) + 20
			chip(Vector2(x + 281 - rw, 262), q["r"], q["rc"], 0.35)
			t(Vector2(x + 20, 322), q["pos"], 19, TXT)
			var w1: float = chip(Vector2(x + 20, 334), "强项 %s %d" % q["up"], GREEN)
			chip(Vector2(x + 28 + w1, 334), "短板 %s %d" % q["dn"], RED)
			t(Vector2(x + 20, 388), "本周", 15, DIM)
			draw_colored_polygon(PackedVector2Array([Vector2(x + 58, 387), Vector2(x + 66, 374), Vector2(x + 74, 387)]), GREEN)
			t(Vector2(x + 80, 388), q["wk"], 16, GREEN)
			t(Vector2(x + 190, 388), "疲劳", 15, DIM)
			bar(Rect2(x + 226, 379, 54, 8), q["fat"], CYAN if float(q["fat"]) < 0.5 else RED)
			# growth path
			draw_line(Vector2(x + 48, 424), Vector2(x + 250, 424), Color(LINE, 1.0), 4)
			for k in 3:
				var cx: float = x + 48 + k * 101.0
				var done: bool = k < int(q["at"])
				var cur: bool = k == int(q["at"])
				draw_circle(Vector2(cx, 424), 13, ORANGE if done else INK, true, -1.0, true)
				draw_arc(Vector2(cx, 424), 13, 0, TAU, 32, ORANGE if done or cur else LINE, 3.0, true)
				if cur:
					draw_arc(Vector2(cx, 424), 18, -PI / 2, -PI / 2 + TAU * 0.62, 32, Color(ORANGE, 0.9), 3.0, true)
				if done:
					draw_polyline(PackedVector2Array([Vector2(cx - 5, 424), Vector2(cx - 1, 429), Vector2(cx + 6, 419)]), INK, 3.0, true)
				t(Vector2(cx - 50, 458), q["path"][k], 14, TXT if done or cur else DIM, HORIZONTAL_ALIGNMENT_CENTER, 100)
			box(Rect2(x + 16, 474, 267, 36), Color(1, 1, 1, 0.05), 10)
			t(Vector2(x + 28, 498), q["hero"], 15, DIM)
			box(Rect2(x + 16, 520, 267, 38), Color("3a2f78"), 12, LINE, 1)
			t(Vector2(x + 16, 545), "换成长方向", 16, TXT, HORIZONTAL_ALIGNMENT_CENTER, 267)
		# coach's advice and the notebook goal
		box(Rect2(24, 586, 742, 116), PANEL, 18, LINE)
		t(Vector2(46, 618), "下一场 · 零点", 18, ORANGE)
		t(Vector2(46, 648), "他们开局强攻，我们的短板是第一波交手。", 17)
		t(Vector2(46, 676), "建议：大熊练「先手」，小鱼练「护盾」，周五看录像。", 17, CYAN.lightened(0.3))
		box(Rect2(574, 604, 174, 42), ORANGE, 14)
		t(Vector2(574, 632), "一键采纳", 19, INK, HORIZONTAL_ALIGNMENT_CENTER, 174)
		box(Rect2(574, 652, 174, 36), Color("3a2f78"), 12, LINE, 1)
		t(Vector2(574, 676), "我自己安排", 16, TXT, HORIZONTAL_ALIGNMENT_CENTER, 174)
		box(Rect2(780, 586, 476, 116), PANEL, 18, LINE)
		t(Vector2(802, 618), "前世笔记 · 要改写的事", 18, Color("ffd36a"))
		t(Vector2(802, 648), "大熊 S1 之后就退役了，因为家里缺钱。", 17)
		bar(Rect2(802, 668, 250, 12), 0.62, Color("ffd36a"))
		t(Vector2(1066, 680), "还差 8,000 资金", 16, Color("ffe6a8"))
