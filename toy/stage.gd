extends RefCounted
## 灯光和环境的公共设置
static func env(parent: Node3D, bg: Color, amb: Color, amb_e: float, o := {}) -> Environment:
	var we := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR if not bool(o.get("alpha", false)) else Environment.BG_CLEAR_COLOR
	e.background_color = bg
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = amb
	e.ambient_light_energy = amb_e
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	e.tonemap_white = 4.0
	e.glow_enabled = true
	e.glow_intensity = float(o.get("glow", 0.55))
	e.glow_strength = 1.05
	e.glow_bloom = 0.04
	e.glow_hdr_threshold = 1.05
	e.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN
	e.ssao_enabled = bool(o.get("ssao", true))
	e.ssao_radius = 0.5
	e.ssao_intensity = 1.6
	if o.has("fog"):
		e.fog_enabled = true
		e.fog_light_color = o["fog"]
		e.fog_density = float(o.get("fog_d", 0.02))
	e.adjustment_enabled = true
	e.adjustment_saturation = float(o.get("sat", 1.12))
	e.adjustment_contrast = float(o.get("con", 1.04))
	var g: float = float(o.get("curve", 1.45))      # colour curve: deeper darks, richer colours
	if g != 1.0:
		var gr := Gradient.new()
		var off := PackedFloat32Array()
		var cols := PackedColorArray()
		for i in 24:
			var x: float = float(i) / 23.0
			var y: float = pow(x, g)
			off.append(x)
			cols.append(Color(y, y, y))
		gr.offsets = off
		gr.colors = cols
		var gt := GradientTexture1D.new()
		gt.gradient = gr
		gt.width = 256
		e.adjustment_color_correction = gt
	we.environment = e
	parent.add_child(we)
	return e

static func sun(parent: Node3D, rot: Vector3, col: Color, e: float, shadow := true) -> DirectionalLight3D:
	var l := DirectionalLight3D.new()
	l.rotation_degrees = rot
	l.light_color = col
	l.light_energy = e
	l.shadow_enabled = shadow
	l.directional_shadow_max_distance = 60.0
	l.shadow_blur = 0.6
	l.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	parent.add_child(l)
	return l

static func omni(parent: Node3D, pos: Vector3, col: Color, e: float, r: float, shadow := false) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.position = pos
	l.light_color = col
	l.light_energy = e
	l.omni_range = r
	l.shadow_enabled = shadow
	parent.add_child(l)
	return l

static func cam(parent: Node3D, pos: Vector3, target: Vector3, fov: float) -> Camera3D:
	var c := Camera3D.new()
	c.fov = fov
	c.near = 0.05
	c.far = 200.0
	parent.add_child(c)
	c.look_at_from_position(pos, target, Vector3.UP)
	c.current = true
	return c

## the frame as the player sees it. A root viewport with HDR 2D holds linear values, so a small second viewport
## encodes them to sRGB on the GPU (one frame late); call tap() once at the start and grab() when a frame is needed
static func tap(root: Window) -> void:
	if not root.use_hdr_2d:
		return
	var sv := SubViewport.new()
	sv.name = "tap"
	sv.size = Vector2i(maxi(1280, root.size.x), maxi(720, root.size.y))
	sv.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	sv.use_hdr_2d = false
	root.add_child(sv)
	var tr := TextureRect.new()
	tr.set_anchors_preset(Control.PRESET_FULL_RECT)
	tr.texture = root.get_texture()
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	var sh := Shader.new()
	sh.code = "shader_type canvas_item; void fragment() { vec3 c = max(texture(TEXTURE, UV).rgb, vec3(0.0)); COLOR = vec4(mix(c * 12.92, 1.055 * pow(c, vec3(1.0 / 2.4)) - 0.055, step(vec3(0.0031308), c)), 1.0); }"
	var m := ShaderMaterial.new()
	m.shader = sh
	tr.material = m
	sv.add_child(tr)

static func grab(root: Window) -> Image:
	var im: Image
	if root.use_hdr_2d and root.has_node("tap"):
		im = (root.get_node("tap") as SubViewport).get_texture().get_image()
	else:
		im = root.get_texture().get_image()
	im.convert(Image.FORMAT_RGB8)
	return im

## where the sample pictures go: $PROTO_OUT, or user://shots3d
static func out(name: String) -> String:
	var d: String = OS.get_environment("PROTO_OUT")
	if d == "":
		d = ProjectSettings.globalize_path("user://shots3d")
	DirAccess.make_dir_recursive_absolute(d)
	return d.path_join(name)
