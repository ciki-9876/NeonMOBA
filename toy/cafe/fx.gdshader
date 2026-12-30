shader_type spatial;
// what shines by itself in the cafe
render_mode unshaded, cull_back, shadows_disabled;
uniform sampler2D pics : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D desk : source_color, filter_linear_mipmap_anisotropic, repeat_disable;     // his own screen as he left it
uniform vec4 desk_r = vec4(-1.0);     // where the picture of a desktop lies in pics
uniform vec4 air_r = vec4(-1.0);      // the sign "on air"
uniform float air = 0.0;
uniform int kind = 0;                 // 0 lamp, 1 small lights that blink, 2 lamp shade, 3 water, 4 screen, 5 lit sign, 6 window
uniform vec2 day_off = vec2(0.0);     // from the night view to the day view in the picture
global uniform float cafe_day;
global uniform float cafe_lamp;
varying vec3 wp;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
float h1(vec3 p) { return fract(sin(dot(floor(p), vec3(127.1, 311.7, 74.7))) * 43758.5453); }
void fragment() {
	vec3 c = COLOR.rgb * COLOR.rgb; float a = COLOR.a, e = 1.0;
	if (kind == 0) { e = a * mix(2.6, 1.7, cafe_day) + 0.25; if (a < 0.06) { e = mix(0.62, 1.0, cafe_day); c = mix(c, vec3(0.42, 0.62, 0.86), cafe_day); } }      // the faintest are the roof windows of the neighbours
	else if (kind == 1) { float r = h1(wp * 40.0); e = 0.35 + 2.2 * step(0.45, fract(TIME * (0.35 + r * 1.3) + r * 7.0)); }
	else if (kind == 2) { float v = clamp(dot(NORMAL, VIEW), 0.0, 1.0); c *= mix(vec3(0.86, 0.50, 0.24), vec3(1.0), smoothstep(0.15, 0.95, v)); e = mix(0.70 + 1.05 * v * v, 0.92, cafe_day); }
	else if (kind == 3) {
		vec2 p = wp.xy * 9.0 + wp.zx * 5.0; float w = sin(p.x + TIME * 0.9 + sin(p.y * 1.3 + TIME * 0.7)) * sin(p.y * 1.7 - TIME * 0.8 + sin(p.x * 1.1));
		e = 1.0 + 0.45 * smoothstep(0.45, 0.95, abs(w)); c = mix(c, vec3(0.35, 0.95, 1.0), 0.35 * smoothstep(0.3, 1.0, w));
	} else {
		vec2 q = vec2(UV.x, 1.0 - UV.y); vec3 t = texture(pics, q).rgb;
		if (kind == 4 && desk_r.x >= 0.0 && q.x > desk_r.x && q.y > desk_r.y && q.x < desk_r.z && q.y < desk_r.w) t = texture(desk, (q - desk_r.xy) / (desk_r.zw - desk_r.xy)).rgb;
		if (kind == 6) t = mix(t, texture(pics, q + day_off).rgb * 1.25, cafe_day);
		c = t; e = kind == 6 ? 1.0 : (kind == 5 ? mix(1.35, 1.0, cafe_day) : mix(1.22, 0.95, cafe_day));
		if (kind == 5 && q.x > air_r.x && q.y > air_r.y && q.x < air_r.z && q.y < air_r.w) e *= mix(0.14, 1.0, air);
		if (kind == 4) e *= 0.985 + 0.03 * sin(TIME * 9.0 + wp.x * 5.0);
	}
	ALBEDO = c * e * cafe_lamp;
}
