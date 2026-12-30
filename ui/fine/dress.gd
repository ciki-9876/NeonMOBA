extends Node
## The dress of the interface (新画面 only): patterns in the dark, second frames, brackets in the corners, a word behind every page.
## Nobody calls it for a card: it watches the tree and dresses every box that is big enough (frame.gdshader draws into the box itself,
## so nothing moves and no click changes). A page only says which kind of page it is: Dress.page = "market", or Dress.ground(box, "market").
const FRAME := preload("res://ui/fine/frame.gdshader")
const Skins := preload("res://ui/kit/skins.gd")
## kind of page -> pattern, colour, the word behind it. Yellow stays free: it means "do this now"
const PAGES := {
	"": [3, "8FA3C0", "", ""],
	"veto": [1, "8FA3C0", "MAP", "地图禁选"], "lineup": [1, "8FA3C0", "LINE-UP", "首发"], "result": [1, "8FA3C0", "RESULT", "系列赛"], "tutorial": [11, "7FD8C8", "CAMPUS", "校际赛"],
	"calendar": [2, "E59CC0", "WEEK", "日历"], "teams": [3, "5FD6C0", "TEAM", "战队"], "base": [3, "5FD6C0", "BASE", "基地"], "rivals": [3, "5FD6C0", "RIVALS", "对手"], "hire": [4, "4FD0C4", "", ""], "live": [8, "FF6F91", "", ""],
	"market": [4, "B79BFF", "TRANSFER", "转会"], "schedule": [5, "74B4FF", "FIXTURES", "赛程"], "table": [5, "74B4FF", "TABLE", "积分榜"], "stats": [5, "74B4FF", "STATS", "数据"],
	"finance": [6, "7FDF93", "FINANCE", "财务"], "news": [7, "8F9BFF", "NEWS", "电竞网"], "chat": [8, "6CC6FF", "TALK", "飞讯"], "inbox": [8, "6CC6FF", "TALK", "飞讯"],
	"notes": [9, "D9B8FF", "MEMORY", "前世笔记"], "people": [9, "D9B8FF", "PEOPLE", "人物"], "meta": [9, "D9B8FF", "MEMORY", "记忆空间"], "pick": [3, "5FD6C0", "RECRUIT", "第四名队员"],
	"desk": [10, "8FA3C0", "", ""], "codex": [3, "8FB4E0", "CODEX", "图鉴", "left"], "settings": [10, "A9B0BE", "", ""], "help": [10, "A9B0BE", "HELP", "操作说明"], "reward": [9, "D9B8FF", "", ""],
}
static var page := "":            # what is being built now: cards that appear get its pattern and colour
	set(v):
		page = v if PAGES.has(v) else ""
static var mat: ShaderMaterial

## the word behind a page: huge, leaning, hardly there; its name in small beside a stroke
class Ghost extends Node2D:
	var box := Vector2.ZERO
	var key := ""
	var foot := 0.0                  # something stands along the lower edge
	func _draw() -> void:
		if Skins.id == "" or key == "" or box.x < 300.0:
			return
		var q: Array = PAGES[key]
		var f: Font = preload("res://ui/fine/parts.gd").lean()
		var word := str(q[2])
		if word == "" or f == null:
			return
		var col := Color(str(q[1]))
		var fs := 150
		var w: float = f.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		if w > box.x * 0.72:
			fs = int(fs * box.x * 0.72 / w)
			w = f.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		var at := Vector2(34.0 if q.size() > 4 else box.x - w - 34.0, box.y - 34.0 - foot)
		draw_string_outline(f, at, word, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 3, Color(col, 0.10))
		draw_string(f, at, word, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(col.darkened(0.55), 0.10))

func _ready() -> void:
	get_tree().node_added.connect(_meet)
	_sweep(get_tree().root)

func _sweep(n: Node) -> void:
	_meet(n)
	for c in n.get_children():
		_sweep(c)

static func on() -> bool:
	return Skins.id != ""

static func _mat() -> ShaderMaterial:
	if mat == null:
		mat = ShaderMaterial.new()
		mat.shader = FRAME
	mat.set_shader_parameter("day", 1.0 if Skins.light() else 0.0)
	return mat

func _meet(n: Node) -> void:
	if not (n is PanelContainer or n is Panel) or n.has_meta("dress") or n.has_meta("bare"):
		return
	n.set_meta("dress", page)
	var c := n as Control
	c.resized.connect(fit.bind(c))
	c.ready.connect(fit.bind(c), CONNECT_ONE_SHOT) if not c.is_node_ready() else fit(c)

## what a box gets depends on how big it is and how solid
static func fit(c: Control) -> void:
	if not is_instance_valid(c) or not c.is_inside_tree():
		return
	if c.has_meta("ground"):
		_ground(c)
		return
	var sb := c.get_theme_stylebox("panel") as StyleBoxFlat
	var s := c.size
	if not on() or sb == null or sb.bg_color.a < 0.4 or s.x < 60.0 or s.y < 34.0 or (c.material != null and c.material != mat):
		if c.material == mat and mat != null:
			c.material = null
		return
	var q: Array = PAGES[str(c.get_meta("dress"))]
	c.material = _mat()
	var card: bool = s.x >= 130.0 and s.y >= 64.0
	var own: Color = sb.border_color                                # a frame that says something keeps its colour
	var said: bool = own.a > 0.3 and own.s > 0.35 and own.v > 0.5
	c.set_instance_shader_parameter("box", Vector4(s.x, s.y, float(sb.corner_radius_top_left), fposmod(c.position.x * 0.0031 + c.position.y * 0.0047, 1.0)))
	c.set_instance_shader_parameter("look", Vector4(1.0 if card else 0.0, float(q[0]), clampf(s.y / 150.0, 0.45, 1.0), 0.0))
	c.set_instance_shader_parameter("acc", Color(own, 1.0) if said else Color(str(q[1])))
	c.set_instance_shader_parameter("acc2", Color(0, 0, 0, 0))

## the ground of a page: any box or ColorRect that fills it. sides = the colours of two teams
static func ground(c: Control, key: String, sides: Array = []) -> void:
	var fresh: bool = not c.has_meta("ground")
	c.set_meta("ground", key if PAGES.has(key) else "")
	c.set_meta("sides", sides)
	if not c.has_meta("dress"):
		c.set_meta("dress", "")
	if fresh:
		var g := Ghost.new()
		c.add_child(g)
		c.move_child(g, 0)
		c.set_meta("ghost", g)
		if not (c is PanelContainer or c is Panel):              # those are watched already (_meet)
			c.resized.connect(fit.bind(c))
	_ground(c)

static func _ground(c: Control) -> void:
	var key := str(c.get_meta("ground"))
	var g: Ghost = c.get_meta("ghost")
	g.box = c.size
	g.foot = float(c.get_meta("foot", 0.0))
	g.key = key if not c.has_meta("noghost") else ""
	g.queue_redraw()
	if not on():
		if c.material == mat:
			c.material = null
		return
	var q: Array = PAGES[key]
	var sides: Array = c.get_meta("sides")
	var sb := (c.get_theme_stylebox("panel") if c is PanelContainer or c is Panel else null) as StyleBoxFlat
	c.material = _mat()
	c.set_instance_shader_parameter("box", Vector4(c.size.x, c.size.y, float(sb.corner_radius_top_left) if sb != null else 0.0, 0.0))
	c.set_instance_shader_parameter("look", Vector4(2.0, float(q[0]), (0.13 if key == "finance" else 0.38) if c.has_meta("noghost") else 1.0, 0.0))
	c.set_instance_shader_parameter("acc", sides[0] if sides.size() == 2 else Color(str(q[1])))
	c.set_instance_shader_parameter("acc2", sides[1] if sides.size() == 2 else Color(0, 0, 0, 0))

## the look was switched: dress or undress what is there
func again() -> void:
	_again(get_tree().root)
static func _again(n: Node) -> void:
	if n is Control and n.has_meta("dress"):
		fit(n as Control)
	for c in n.get_children():
		_again(c)
