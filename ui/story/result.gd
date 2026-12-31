extends Control
## 校际赛第四局、第五局打完的结算页。数字是剧情定好的：陈一帆第四局给盾 17 次、第五局 3 次，界面不标出来，留给玩家自己看见。
const AK := preload("res://ui/apps/ak.gd")
const Page := preload("res://ui/menu_page.gd")
## 名字、英雄、击倒、倒下、助攻、伤害、承伤、给盾
const DATA := {
	"第四局": {"score": [2, 2], "us": [["顾文博", "rail", 5, 6, 14, 18420, 41200, 0], ["{ID}", "blade", 17, 4, 6, 46810, 30250, 0], ["陈一帆", "seer", 2, 3, 21, 9640, 12870, 17]],
		"them": [["金桥甲", "falcon", 9, 7, 5, 33900, 17800, 0], ["唐骁", "frost", 4, 8, 11, 15260, 44100, 0], ["金桥乙", "lumen", 0, 9, 12, 7310, 15020, 8]]},
	"第五局": {"score": [2, 3], "us": [["顾文博", "rail", 4, 7, 9, 15870, 39600, 0], ["{ID}", "blade", 13, 9, 4, 43260, 34900, 0], ["陈一帆", "seer", 1, 4, 15, 8120, 11350, 3]],
		"them": [["金桥甲", "falcon", 11, 5, 6, 37420, 16100, 0], ["唐骁", "frost", 6, 5, 13, 17730, 42800, 0], ["金桥乙", "lumen", 1, 8, 14, 6900, 14400, 9]]},
}
const COLS := [["击倒", 84], ["倒下", 84], ["助攻", 84], ["伤害", 128], ["承伤", 128], ["给盾", 84]]
var sec := 6.0

func build(play, v: String) -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	var win: bool = v.begins_with("胜")
	var d: Dictionary = DATA[v.get_slice("｜", 1)]
	sec = 6.0 if win else 11.0
	var bg := ColorRect.new()
	bg.color = Color("0f1220") if win else Color("120e14")
	bg.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(bg)
	var tint: Color = Color("4aa8ff") if win else Color("8a2a3c")
	var g := TextureRect.new()
	var gt := GradientTexture2D.new()
	gt.gradient = Gradient.new()
	gt.gradient.colors = PackedColorArray([Color(tint, 0.50), Color(tint, 0.0)])
	gt.fill_to = Vector2(0, 1)
	g.texture = gt
	g.set_anchors_preset(PRESET_TOP_WIDE)
	g.offset_bottom = 260
	g.stretch_mode = TextureRect.STRETCH_SCALE
	add_child(g)
	var c := CenterContainer.new()
	c.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	c.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(c)
	var m := VBoxContainer.new()
	m.add_theme_constant_override("separation", 8)
	c.add_child(m)
	var t1: Label = play._text(m, "胜　利" if win else "失　败", 72, Color.WHITE if win else Color("d8c4c8"), play.bold)
	t1.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var sc := HBoxContainer.new()
	sc.alignment = BoxContainer.ALIGNMENT_CENTER
	sc.add_theme_constant_override("separation", 26)
	m.add_child(sc)
	for q in [["临江理工", 28, 0.92], ["%d : %d" % d["score"], 46, 1.0], ["金桥学院", 28, 0.92]]:
		var l: Label = play._text(sc, q[0], q[1], Color(1, 1, 1, q[2]), play.bold)
		l.size_flags_vertical = SIZE_SHRINK_CENTER
		l.custom_minimum_size.x = 170
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	AK.gap(m, 6)
	var head := _row(m, Color(0, 0, 0, 0))
	_cell(play, head, "", 300, 14, 0.5, HORIZONTAL_ALIGNMENT_LEFT)
	for q in COLS:
		_cell(play, head, q[0], q[1], 14, 0.55)
	var i := 0
	for side in ["us", "them"]:
		for r in d[side]:
			var me: bool = str(r[0]) == "{ID}"
			var h := _row(m, Color(1, 1, 1, 0.16) if me else Color(1, 1, 1, 0.055))
			var n := HBoxContainer.new()
			n.custom_minimum_size.x = 300
			n.add_theme_constant_override("separation", 12)
			h.add_child(n)
			var strip := ColorRect.new()
			strip.custom_minimum_size = Vector2(4, 40)
			strip.color = Color("4a86e0") if side == "us" else Color("b03a5a")
			n.add_child(strip)
			AK.hero(n, Art.hero_path(str(r[1])), 40)
			_cell(play, n, play._fill(r[0]), 0, 20, 1.0, HORIZONTAL_ALIGNMENT_LEFT)
			for k in COLS.size():
				var num: int = r[k + 2]
				_cell(play, h, _num(num) if num > 0 or k < 5 else "—", COLS[k][1], 20, 1.0 if me else 0.82)
			h.get_parent().modulate.a = 0.0
			var w: Tween = play.tw()
			w.tween_interval(0.25 + 0.08 * i)
			w.tween_property(h.get_parent(), "modulate:a", 1.0, 0.25)
			i += 1
		if side == "us":
			AK.gap(m, 4)
	if win:
		play.snd("cheer", -8.0)

func _num(n: int) -> String:
	return str(n) if n < 1000 else "%d,%03d" % [n / 1000, n % 1000]

func _row(p: Node, bg: Color) -> HBoxContainer:
	var c := PanelContainer.new()
	c.add_theme_stylebox_override("panel", AK.pad(AK.sb(bg, 10), 10, 4, 18, 4))
	p.add_child(c)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 0)
	c.add_child(h)
	return h

func _cell(play, p: Node, s: String, w: int, px: int, a: float, al := HORIZONTAL_ALIGNMENT_RIGHT) -> void:
	var l: Label = play._text(p, s, px, Color(1, 1, 1, a))
	l.custom_minimum_size.x = w
	l.horizontal_alignment = al
	l.size_flags_vertical = SIZE_SHRINK_CENTER
