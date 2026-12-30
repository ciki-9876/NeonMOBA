shader_type spatial;
// the cafe: colour on the vertices (square root), light baked by tools/cafe3d (night and day), one sun that only throws the shadows of people
render_mode specular_disabled, ambient_light_disabled, cull_back;
uniform sampler2D lm_n : filter_linear, repeat_disable, hint_default_black;
uniform sampler2D lm_d : filter_linear, repeat_disable, hint_default_black;
uniform sampler2D pics : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D grain : filter_linear_mipmap_anisotropic, repeat_enable;
uniform int kind = 0;                 // 0 paint, 1 wood, 2 cloth, 3 metal, 4 picture
uniform vec3 shade : source_color = vec3(0.74, 0.69, 0.76);
global uniform float cafe_day;
global uniform float cafe_lamp;       // how bright the whole room is (the camera fades with it)
uniform vec3 noon : source_color = vec3(1.0);
uniform float lift = 1.0;             // the roofs around the house, so that night is not simply black
instance uniform float pop = 0.0;     // just built: 1 -> 0
varying vec3 L;
void fragment() {
	vec3 c = COLOR.rgb * COLOR.rgb;
	vec3 g = texture(grain, UV * (kind == 1 ? vec2(0.42, 1.25) : kind == 2 ? vec2(2.4) : vec2(0.55))).rgb;
	if (kind == 4) c = texture(pics, vec2(UV.x, 1.0 - UV.y)).rgb;
	else if (kind == 1) c *= mix(vec3(0.82, 0.79, 0.77), vec3(1.13, 1.12, 1.10), smoothstep(0.12, 0.88, g.r));
	else if (kind == 2) c *= 0.84 + 0.32 * g.g;
	else c *= 0.93 + 0.14 * g.b;
	vec3 n = texture(lm_n, UV2).rgb, d = texture(lm_d, UV2).rgb;
	L = mix(n * n, d * d, cafe_day) * 4.0;
	L = max(L * mix(lift, 1.0, cafe_day), vec3(0.055, 0.060, 0.125) * (lift - 1.0) * (1.0 - cafe_day));
	c *= mix(vec3(1.0), noon * lift, cafe_day * step(1.5, lift));
	if (lift > 1.5) { float g = dot(L, vec3(0.34, 0.40, 0.26)); L = mix(L, vec3(g) * vec3(0.98, 0.93, 1.16), 0.72 * (1.0 - cafe_day)); }      // night over the roofs is grey, not blue
	ALBEDO = c;
	vec3 e = vec3(0.0);
	if (kind == 3) {
		vec3 up = (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz;
		float ry = dot(reflect(-VIEW, NORMAL), up);
		e = c * L * (smoothstep(0.10, 0.34, ry) * 0.5 + smoothstep(0.72, 0.92, ry) * 0.9);
	} else if (kind == 1) {
		float f = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
		e = L * f * 0.17;
	}
	EMISSION = (e + vec3(1.0, 0.86, 0.45) * pop * 0.5) * cafe_lamp;
	ROUGHNESS = 1.0;
}
void light() {
	if (LIGHT_IS_DIRECTIONAL) {
		float s = smoothstep(0.15, 0.85, ATTENUATION);
		DIFFUSE_LIGHT += L * mix(mix(shade, vec3(0.72, 0.70, 0.82), cafe_day), vec3(1.0), s) * cafe_lamp;
	}
}
