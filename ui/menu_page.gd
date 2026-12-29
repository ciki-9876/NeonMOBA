extends Control
## A full-screen page opened from the main menu (图鉴, 设置, 帮助): dark panel, title, optional tabs, 返回.
## Esc comes back to the menu through the game state (SELECT): input/player_input.gd calls mnu._show_menu().
## Subclasses fill `body` (build) and call `set_tabs` / `show_tab`.

const Kit = preload("res://ui/kit/kit.gd")
const Dress = preload("res://ui/fine/dress.gd")
const DRESS := {"图鉴": "codex", "设置": "settings", "操作说明": "help", "读取存档": "meta"}

var mnu: Node = null           # ui/menus.gd
var page_title := ""
var body: Control              # the content area under the header
var tabs_box: HBoxContainer
var tab_id := ""
var _tab_defs: Array = []

func setup(m: Node, title: String, root: Control) -> void:
	mnu = m
	page_title = title
	name = "Page_" + title
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	root.add_child(self)
	var shade := ColorRect.new()
	shade.color = Tok.a(Tok.BG0, 0.93)
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(shade)
	Dress.page = str(DRESS.get(title, "settings"))
	Dress.ground(shade, Dress.page)
	var mg := MarginContainer.new()
	mg.set_anchors_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right"]:
		mg.add_theme_constant_override("margin_" + side, 56)
	mg.add_theme_constant_override("margin_top", 28)
	mg.add_theme_constant_override("margin_bottom", 28)
	add_child(mg)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", Tok.SP_12)
	mg.add_child(col)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", Tok.SP_24)
	col.add_child(head)
	head.add_child(Kit.label(title, "LabelTitle"))
	tabs_box = HBoxContainer.new()
	tabs_box.add_theme_constant_override("separation", Tok.SP_4)
	tabs_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tabs_box.alignment = BoxContainer.ALIGNMENT_BEGIN
	head.add_child(tabs_box)
	head.add_child(Kit.button("返回  Esc", "", Callable(mnu, "_show_menu")))
	var line := ColorRect.new()
	line.color = Tok.LINE
	line.custom_minimum_size = Vector2(0, 2)
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(line)
	body = Control.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_child(body)
	build()

## override: fill `body`
func build() -> void:
	pass

## override: refresh data each time the page opens
func on_open() -> void:
	pass

func open() -> void:
	visible = true
	Dress.page = str(DRESS.get(page_title, "settings"))
	on_open()

func close() -> void:
	visible = false

# ------------------------------------------------------------ tabs
func set_tabs(defs: Array) -> void:
	_tab_defs = defs
	_draw_tabs()

func _draw_tabs() -> void:
	for c in tabs_box.get_children():
		tabs_box.remove_child(c)
		c.queue_free()
	for d in _tab_defs:
		var b := Kit.button(str(d[1]), "ButtonTabOn" if str(d[0]) == tab_id else "ButtonTab", Callable(self, "show_tab").bind(str(d[0])))
		tabs_box.add_child(b)

func show_tab(id: String) -> void:
	tab_id = id
	Dress.page = str(DRESS.get(page_title, "settings"))
	_draw_tabs()
	on_tab(id)

## override: build the content of a tab
func on_tab(_id: String) -> void:
	pass

# ------------------------------------------------------------ helpers
static func clear(c: Node) -> void:
	for n in c.get_children():
		c.remove_child(n)
		n.queue_free()

## wrapping text label (the theme variant picks size and colour)
static func text(s: String, variant := "LabelT2", width := 0.0) -> Label:
	var l := Kit.label(s, variant)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if width > 0.0:
		l.custom_minimum_size.x = width
	else:
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return l

## a hero's picture fitted to the box: the bust, or the whole figure from 100 px up
static func hero_portrait(gm: Node, hid: String, box: float, row := 0) -> Control:
	var holder := Control.new()
	holder.custom_minimum_size = Vector2(box, box)
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var tex: Texture2D = Art.hero(hid, box >= 100.0)
	if tex == null:
		tex = hero_tex(gm, hid, row)
	if tex == null:
		return holder
	var tw: float = maxf(1.0, float(tex.get_width()))
	var th: float = maxf(1.0, float(tex.get_height()))
	var k: float = minf(box / tw, box / th)
	var tr := TextureRect.new()
	tr.texture = tex
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_SCALE
	tr.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	tr.size = Vector2(tw * k, th * k)
	tr.position = Vector2(roundf((box - tw * k) * 0.5), roundf((box - th * k) * 0.5))
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if box < 100.0:
		Art.round_off(tr, 0.18)
	holder.add_child(tr)
	return holder

static var _tex_cache := {}

static func hero_tex(gm: Node, hid: String, row := 0) -> Texture2D:
	var key := "%s_%d" % [hid, row]
	if _tex_cache.has(key):
		return _tex_cache[key]
	var HeroesDB = load("res://heroes_db.gd")
	var def: Dictionary = HeroesDB.HEROES.get(hid, {})
	var base: AtlasTexture = null
	if def.has("art") and ResourceLoader.exists(str(def["art"])):
		var tex: Texture2D = load(str(def["art"]))
		if tex != null:
			var fw: float = tex.get_width() / 4.0
			var fh: float = tex.get_height() / 2.0
			base = AtlasTexture.new()
			base.atlas = tex
			base.region = Rect2(0, fh * float(row), fw, fh)
	elif gm != null and gm.TEX.has(str(def.get("sprite", "")) + "_0"):
		base = gm.TEX[str(def["sprite"]) + "_0"]
	var out: Texture2D = base
	if base != null and base.atlas != null:
		var img: Image = base.atlas.get_image()
		if img != null:
			if img.is_compressed():
				img.decompress()
			var reg := Rect2i(base.region)
			var used: Rect2i = img.get_region(reg).get_used_rect()
			if used.size.x > 0 and used.size != reg.size:
				var at := AtlasTexture.new()
				at.atlas = base.atlas
				at.region = Rect2(Vector2(reg.position + used.position), Vector2(used.size))
				out = at
	_tex_cache[key] = out
	return out
