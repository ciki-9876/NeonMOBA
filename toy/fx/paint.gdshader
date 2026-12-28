shader_type spatial;
render_mode unshaded, blend_premul_alpha, depth_draw_never, cull_disabled, shadows_disabled;
#include "lib.gdshaderinc"
// a painted picture (tools/gen_fx_paint.py): r = heat, g = order in which it dissolves, b = glow around it.
// The heat is run through the colours of the hero, so one picture serves everybody. mode 0 lies or stands where the node puts it,
// 1 faces the camera, 2 is stretched from a to b with its broad side to the camera, 3 is bent round the body (the cut of a blade)
uniform sampler2D tex : filter_linear_mipmap, repeat_disable;
uniform int mode = 0;
uniform float t = 0.0;
uniform float k = 0.0;
uniform float seed = 0.0;
uniform float grow = 0.12;       // seconds until it has its full size
uniform float from = 0.35;       // size it starts with
uniform float spin = 0.0;
uniform float hold = 0.35;       // share of its life before it dissolves
uniform float wipe = 0.0;        // > 0: it is drawn along u, in this share of its life
uniform float e = 1.9;           // brightness
uniform float body = 1.0;        // 1 covers what is behind it, 0 = only light
uniform float halo = 0.6;
uniform float a0 = 0.0;
uniform float soft = 1.0;        // < 1 when many effects are on the screen
uniform vec3 a = vec3(0.0);
uniform vec3 b = vec3(1.0, 0.0, 0.0);
uniform float w = 0.5;
uniform float arc = 1.8;
uniform float reach = 1.5;
uniform float inner = 0.35;
uniform float flip = 0.0;
uniform vec3 c0 : source_color = vec3(1.0);
uniform vec3 c1 : source_color = vec3(1.0, 0.6, 0.2);
uniform vec3 c2 : source_color = vec3(0.9, 0.3, 0.1);
uniform vec3 c3 : source_color = vec3(0.2, 0.1, 0.3);
void vertex() {
	float s = mix(from, 1.0, eo(t / max(grow, 0.001)));
	if (mode == 0) { VERTEX.xz *= s; }
	else if (mode == 1) {
		float q = length(MODEL_MATRIX[0].xyz), q2 = length(MODEL_MATRIX[1].xyz);
		float ca = cos(a0), sa = sin(a0);
		vec2 v = vec2(VERTEX.x * ca - VERTEX.y * sa, VERTEX.x * sa + VERTEX.y * ca) * s;
		VERTEX = vec3(v, 0.0);
		vec3 at = (VIEW_MATRIX * MODEL_MATRIX[3]).xyz; float far = length(at); float pull = max(0.1, (far - q * 0.6) / far);
		MODELVIEW_MATRIX = mat4(vec4(q * pull, 0.0, 0.0, 0.0), vec4(0.0, q2 * pull, 0.0, 0.0), vec4(0.0, 0.0, 1.0, 0.0), vec4(at * pull, 1.0));
	} else if (mode == 2) {
		vec3 d = b - a; vec3 p = mix(a, b, UV.x);
		vec3 sd = normalize(cross(d + vec3(0.0001, 0.0, 0.0), CAMERA_DIRECTION_WORLD));
		VERTEX = p + sd * (UV.y - 0.5) * w;
	} else {
		float an = (UV.x - 0.5) * arc * mix(1.0, -1.0, flip);
		float r = mix(reach * inner, reach, UV.y);
		VERTEX = vec3(cos(an) * r, 0.10 * UV.y, sin(an) * r);
	}
}
void fragment() {
	vec2 uv = UV;
	if (mode == 3) uv.y = 1.0 - uv.y;
	if (mode == 0 && spin != 0.0) { float q = t * spin + seed; uv -= 0.5; uv = vec2(uv.x * cos(q) - uv.y * sin(q), uv.x * sin(q) + uv.y * cos(q)) + 0.5; }
	vec3 s = texture(tex, uv).rgb;
	float out_k = smoothstep(hold, 1.0, k);
	float cut = out_k * 1.25;
	float ord = s.g;
	float show = 1.0;
	if (wipe > 0.0) {
		float hd = clamp(k / wipe, 0.0, 1.0) * 1.12;
		show = smoothstep(hd, hd - 0.10, uv.x);
		ord = ord * 0.55 + uv.x * 0.55;      // the tail goes first
	}
	float alive = smoothstep(cut - 0.16, cut + 0.02, ord) * show;
	float edge = (1.0 - smoothstep(cut + 0.02, cut + 0.20, ord)) * step(0.001, out_k);
	float heat = s.r * alive;
	float birth = 1.0 - smoothstep(0.0, 0.09, t);
	float q = clamp(heat * (1.0 - 0.35 * out_k) + birth * 0.35 * heat, 0.0, 1.2);
	vec3 c = mix(c2, c1, smoothstep(0.12, 0.50, q));
	c = mix(c, c0, smoothstep(0.62, 1.0, q) * 0.80);
	c = mix(c, c1, edge * 0.7);
	float al = smoothstep(0.02, 0.30, heat);
	vec3 glow = c1 * s.b * s.b * halo * show * (1.0 - out_k) * (0.8 + birth);
	ALBEDO = (c * al * mix(e * 0.46, e * 0.66, smoothstep(0.5, 1.0, q)) + glow * 0.55) * soft;
	ALPHA = clamp(al * body * soft * 0.86, 0.0, 1.0);
}
