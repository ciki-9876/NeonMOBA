shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
#include "lib.gdshaderinc"
// a strip from a to b that always shows its broad side: lightning, beams, tracers, links
uniform int kind = 0;
uniform vec3 a = vec3(0.0);
uniform vec3 b = vec3(1.0, 0.0, 0.0);
uniform float w = 0.5;
uniform float t = 0.0;
uniform float k = 0.0;
uniform float seed = 0.0;
uniform float amp = 1.0;
uniform vec3 c0 : source_color = vec3(1.0);
uniform vec3 c1 : source_color = vec3(1.0, 0.6, 0.2);
uniform vec3 c2 : source_color = vec3(0.9, 0.3, 0.1);
varying float L;
void vertex() {
	vec3 d = b - a; L = length(d);
	vec3 p = mix(a, b, UV.x);
	vec3 s = normalize(cross(d + vec3(0.0001, 0.0, 0.0), CAMERA_DIRECTION_WORLD));
	VERTEX = p + s * (UV.y - 0.5) * w;
	NORMAL = -CAMERA_DIRECTION_WORLD;
}
float bolt(float x, float y, float s, float am) {
	float o = (n2(vec2(x * 2.2, s)) - 0.5) * 1.0 + (n2(vec2(x * 6.5, s + 4.0)) - 0.5) * 0.5 + (n2(vec2(x * 17.0, s + 8.0)) - 0.5) * 0.22;
	float ends = smoothstep(0.0, 0.25, x) * smoothstep(L, L - 0.25, x);
	return abs(y - o * am * ends);
}
void fragment() {
	float x = UV.x * L, y = (UV.y - 0.5) * 2.0;
	float al = 0.0; vec3 c = c1;
	if (kind == 0) {              // lightning: jumps to a new shape 14 times a second
		float s = floor(t * 14.0) * 3.7 + seed;
		float d = bolt(x, y, s, 0.9 * amp), d2 = bolt(x, y, s + 21.0, 1.25 * amp);
		float th = 0.055 / max(w, 0.05) * (1.0 - k * 0.6);
		float core = smoothstep(th * 1.6, th * 0.8, d);
		float side_b = smoothstep(th * 0.9, th * 0.4, d2) * step(0.45, n2(vec2(x * 1.3, s)));
		float gl = smoothstep(0.55, 0.0, d);
		c = mix(c1 * 1.5, c0 * 2.6, max(core, side_b * 0.8));
		al = max(max(core, side_b), gl * gl * 0.5) * (1.0 - smoothstep(0.6, 1.0, k));
	} else if (kind == 1) {       // beam: solid middle, torn edges, thins out
		float nn = fb(vec2(x * 1.4 - t * 9.0, y * 2.0 + seed));
		float wd = (1.0 - eo(k) * 0.92) * smoothstep(0.0, 0.35, x + 0.05) * smoothstep(L + 0.02, L - 0.4, x);
		float d = abs(y) / max(wd, 0.01);
		float h = d + (nn - 0.5) * 0.55;
		c = h < 0.36 ? c0 * 2.6 : h < 0.62 ? c1 * 1.8 : c2 * 1.4;
		al = smoothstep(0.96, 0.88, h);
	} else if (kind == 2) {       // stroke: a spindle that is cut from a to b, then dissolves
		float hd = clamp(t / 0.07, 0.0, 1.0) * 1.05; if (UV.x > hd) discard;
		float sp = pow(max(sin(clamp(UV.x, 0.0, 1.0) * 3.14159), 0.0), 0.6) * (1.0 - eo(k) * 0.75);
		float d = abs(y) / max(sp, 0.01);
		float nn = fb(vec2(x * 2.0 - t * 3.0, y * 7.0 + seed));
		if (nn < smoothstep(0.35, 1.0, k) * 0.95 + d * 0.15 - 0.10) discard;
		c = d < 0.34 ? c0 * 2.4 : d < 0.68 ? c1 * 1.7 : c2 * 1.3;
		al = smoothstep(1.0, 0.92, d);
	} else if (kind == 3) {       // a wave (sound, thread of light) that swings between the two
		float am = 0.55 * amp * sin(clamp(UV.x, 0.0, 1.0) * 3.14159);
		float d1 = abs(y - sin(x * 5.0 - t * 16.0) * am), d2 = abs(y + sin(x * 5.0 - t * 16.0 + 0.9) * am * 0.8);
		float th = 0.035 / max(w, 0.05);
		float m = max(smoothstep(th * 1.8, th, d1), smoothstep(th * 1.4, th * 0.7, d2) * 0.8);
		c = mix(c1 * 1.4, c0 * 2.0, m);
		al = max(m, smoothstep(0.35, 0.0, min(d1, d2)) * 0.28) * (1.0 - smoothstep(0.5, 1.0, k)) * step(UV.x, t / 0.12);
	} else if (kind == 4) {       // tail of something that flies: b is the head
		float nn = fb(vec2(x * 1.6 + t * 7.0, y * 2.2 + seed));
		float wd = pow(UV.x, 0.8);
		float h = abs(y) / max(wd, 0.02) + (nn - 0.5) * 0.7 * amp + (1.0 - UV.x) * 0.25;
		c = h < 0.30 ? c0 * 2.2 : h < 0.60 ? c1 * 1.6 : c2 * 1.25;
		al = smoothstep(0.96, 0.88, h) * smoothstep(0.0, 0.12, UV.x);
	} else if (kind == 5) {       // tracer: thin straight line, the tail fades
		float d = abs(y) / max(1.0 - k * 0.5, 0.05);
		c = mix(c1 * 1.6, c0 * 2.6, smoothstep(0.5, 0.1, d));
		al = smoothstep(1.0, 0.7, d) * UV.x * UV.x * (1.0 - k);
	} else {                      // rope of light with knots running along it
		float s = sin(x * 9.0 - t * 14.0);
		float d1 = abs(y - s * 0.30), d2 = abs(y + s * 0.30);
		float th = 0.16;
		c = d1 < d2 ? c1 * 1.6 : c2 * 1.4;
		float kn = smoothstep(0.86, 0.96, fract(x * 0.8 - t * 2.6));
		c = mix(c, c0 * 2.3, kn);
		al = max(smoothstep(th * 1.2, th * 0.9, min(d1, d2)), kn * smoothstep(0.7, 0.5, abs(y))) * (1.0 - smoothstep(0.7, 1.0, k));
	}
	ALBEDO = c;
	ALPHA = clamp(al, 0.0, 1.0);
}
