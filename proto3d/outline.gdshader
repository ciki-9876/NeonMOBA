shader_type spatial;
render_mode unshaded, cull_front, shadows_disabled;
uniform vec3 col : source_color = vec3(0.055, 0.04, 0.12);
uniform float px = 2.2;
instance uniform float flash = 0.0;
instance uniform vec4 side : source_color = vec4(0.0);
void vertex() {
	vec4 clip = PROJECTION_MATRIX * (MODELVIEW_MATRIX * vec4(VERTEX, 1.0));
	vec3 cn = mat3(PROJECTION_MATRIX) * (mat3(MODELVIEW_MATRIX) * NORMAL);
	vec2 d = cn.xy;
	float l = length(d);
	if (l > 1e-5) {
		clip.xy += d / l / VIEWPORT_SIZE * clip.w * px * 2.0;
	}
	POSITION = clip;
}
void fragment() {
	ALBEDO = mix(mix(col, side.rgb, side.a), vec3(1.0), flash);
}
