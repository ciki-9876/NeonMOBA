shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never;
global uniform float cafe_lamp;
varying vec3 wp;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	float f = pow(1.0 - abs(dot(NORMAL, VIEW)), 2.0), s = fract((wp.x + wp.z + wp.y * 1.4) * 0.62);
	float k = 0.05 + 0.16 * f + 0.10 * (smoothstep(0.30, 0.32, s) - smoothstep(0.42, 0.44, s)) + 0.06 * (smoothstep(0.50, 0.52, s) - smoothstep(0.55, 0.57, s));
	ALBEDO = COLOR.rgb * COLOR.rgb * 1.1 * cafe_lamp; ALPHA = k;
}
