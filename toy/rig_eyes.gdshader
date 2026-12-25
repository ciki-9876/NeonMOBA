shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
uniform sampler2D tex : source_color, filter_linear_mipmap;
uniform float glow = 1.0;
instance uniform float cell = 0.0;
instance uniform float flash = 0.0;
instance uniform float dim = 0.0;
instance uniform float melt = 0.0;
void fragment() {
	vec2 uv = (vec2(mod(cell, 4.0), floor(cell / 4.0)) + clamp(UV, 0.01, 0.99)) / vec2(4.0, 2.0);
	vec4 c = texture(tex, uv);
	if (c.a < 0.5 || melt > 0.1) discard;
	ALBEDO = mix(c.rgb * glow, vec3(1.0), flash) * mix(vec3(1.0), vec3(0.08, 0.07, 0.18), dim);
}
