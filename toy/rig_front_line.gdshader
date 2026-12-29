shader_type spatial;
render_mode unshaded, cull_front, shadows_disabled, depth_prepass_alpha;
stencil_mode write, 1;
// the line round a tools/hero3d hero: a deep shade of the colour it borders, a little of the side colour
uniform sampler2D tex : source_color, filter_linear_mipmap;
uniform float px = 1.7;
instance uniform float flash = 0.0;
instance uniform vec4 side : source_color = vec4(0.0);
instance uniform float dim = 0.0;
instance uniform float melt = 0.0;
void vertex() {
	vec4 clip = PROJECTION_MATRIX * (MODELVIEW_MATRIX * vec4(VERTEX, 1.0));
	vec2 d = (mat3(PROJECTION_MATRIX) * (mat3(MODELVIEW_MATRIX) * NORMAL)).xy;
	float l = length(d);
	if (l > 1e-5) clip.xy += d / l / VIEWPORT_SIZE * clip.w * px * 2.0;
	POSITION = clip;
}
void fragment() {
	ALPHA = 1.0;
	if (melt > 0.02) discard;
	vec3 c = texture(tex, UV).rgb;
	c = c * c * 0.30;
	c = c / (1.0 + 14.0 * dot(c, vec3(0.30, 0.59, 0.11))) + vec3(0.020, 0.012, 0.05);     // white cloth gets a dark line too, not one as grey as the ground
	ALBEDO = (1.0 - 0.6 * dim) * mix(mix(c, side.rgb * 0.45, side.a * 0.65), vec3(1.0), flash);
}
