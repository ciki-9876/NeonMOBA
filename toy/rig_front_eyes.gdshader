shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_prepass_alpha;
stencil_mode write, 1;
uniform sampler2D tex : source_color, filter_linear_mipmap;
uniform float glow = 1.0;
uniform vec3 far : source_color = vec3(0.045, 0.04, 0.10);     // what a figure fades into when it steps back (dim)
instance uniform float cell = 0.0;
instance uniform float flash = 0.0;
instance uniform float dim = 0.0;
instance uniform float melt = 0.0;
void fragment() {
	ALPHA = 1.0;
	vec2 uv = (vec2(mod(cell, 4.0), floor(cell / 4.0)) + clamp(UV, 0.01, 0.99)) / vec2(4.0, 2.0);
	vec4 c = texture(tex, uv);
	if (c.a < 0.5 || melt > 0.1) discard;
	ALBEDO = mix(c.rgb * glow, vec3(1.0), flash) * (1.0 - dim) + far * dim;
}
