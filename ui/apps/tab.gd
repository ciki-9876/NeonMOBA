extends RefCounted
## a table: cols = [[title, width (0 = a name: takes more), align, share]...]. Room that is left over goes to every column by its width,
## so names and numbers never drift apart; columns up to 28 px (places) stay as they are. A title that ends in "*" is what the table is sorted by.
const AK := preload("res://ui/apps/ak.gd")
var v: VBoxContainer
var cols: Array
var n := 0
var rh := 36.0
func _init(parent: Node, c: Array, row_h := 36.0) -> void:
	cols = c
	rh = row_h
	v = AK.vb(parent, 0)
	var h := AK.line(v, Callable(), 28.0, false, null, 8, 8)
	for i in cols.size():
		var q: Array = cols[i]
		_gap(h, i)
		var by: bool = str(q[0]).ends_with("*")
		var l := AK.t(h, str(q[0]).trim_suffix("*"), 12, Tok.T1 if by else Tok.T3, int(q[2]) if q.size() > 2 else AK.L, float(q[1]), float(q[1]) <= 0.0)
		_share(l, i)
	AK.hair(v, 0.14)
## cells: a word, [word, colour, size], or a Callable(HBoxContainer) that fills a cell of the column's width
func row(cells: Array, cb: Callable = Callable(), on := false, acc = null, edge = null) -> PanelContainer:
	var h := AK.line(v, cb, rh, on, acc, 8, 8)
	var p := AK.box_of(h)
	if not on and n % 2 == 1:
		(p.get_theme_stylebox("panel") as StyleBoxFlat).bg_color = AK.a(Tok.T1, 0.022)
	if edge != null:
		var s := p.get_theme_stylebox("panel") as StyleBoxFlat
		s.border_width_left = 3
		s.border_color = edge
		s.set_corner_radius_all(0)
	n += 1
	for i in cols.size():
		var q: Array = cols[i]
		_gap(h, i)
		var w: float = float(q[1])
		var al: int = int(q[2]) if q.size() > 2 else AK.L
		var c = cells[i] if i < cells.size() else ""
		if c is Callable:
			var box := AK.hb(h, 6)
			box.alignment = BoxContainer.ALIGNMENT_END if al == AK.R else (BoxContainer.ALIGNMENT_CENTER if al == AK.C else BoxContainer.ALIGNMENT_BEGIN)
			box.custom_minimum_size.x = w
			c.call(box)
			_share(box, i)
		elif c is Array:
			_share(AK.t(h, str(c[0]), int(c[2]) if c.size() > 2 else 14, c[1], al, w, w <= 0.0), i)
		else:
			_share(AK.t(h, str(c), 14, null, al, w, w <= 0.0), i)
	return p

func _share(c: Control, i: int) -> void:
	var w: float = float(cols[i][1])
	if w > 28.0 or w <= 0.0:
		c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		c.size_flags_stretch_ratio = float(cols[i][3]) if cols[i].size() > 3 else (w if w > 0.0 else 200.0)


## words that start on the left right after numbers that end on the right need some air
func _gap(h: Node, i: int) -> void:
	if i > 0 and cols[i - 1].size() > 2 and int(cols[i - 1][2]) == AK.R and (cols[i].size() < 3 or int(cols[i][2]) != AK.R) and i > 1:
		var g := Control.new()
		g.custom_minimum_size.x = 10
		g.mouse_filter = Control.MOUSE_FILTER_IGNORE
		h.add_child(g)
