shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_back, shadows_disabled;
#include "lib.gdshaderinc"
// a shell around something: clear in the middle, bright at the rim, a pattern per kind
uniform int kind = 0;
uniform float t = 0.0;
uniform float k = 0.0;
uniform float al0 = 1.0;
uniform float hit = 0.0;
uniform float grow = 0.15;
uniform vec3 c0 : source_color = vec3(1.0);
uniform vec3 c1 : source_color = vec3(0.5, 0.8, 1.0);
uniform vec3 c2 : source_color = vec3(0.2, 0.4, 0.9);
varying vec3 op;
void vertex() { op = VERTEX; }
void fragment() {
	float f = 1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	float rim = smoothstep(0.50, 0.95, f);
	vec3 q = normalize(op); float al = 0.0; vec3 c = c1; float m = 0.0;
	if (kind == 0) {              // hexagon plates
		vec2 uv = vec2(atan(q.z, q.x) * 2.2, q.y * 3.2); vec2 s = vec2(1.0, 1.7320508); vec2 h1 = mod(uv, s) - s * 0.5, h2 = mod(uv - s * 0.5, s) - s * 0.5;
		vec2 gv = dot(h1, h1) < dot(h2, h2) ? h1 : h2; vec2 av = abs(gv); float hd = max(dot(av, normalize(s)), av.x);
		m = smoothstep(0.43, 0.48, hd) * smoothstep(0.98, 0.7, q.y); m *= 0.35 + 0.65 * smoothstep(0.55, 1.0, sin(q.y * 5.0 - t * 3.0));
	} else if (kind == 1) {       // ice: facets
		float d = crackd(vec2(atan(q.z, q.x) * 1.6, q.y * 2.0)); m = smoothstep(0.06, 0.02, d); rim = max(rim, 0.25);
	} else if (kind == 2) {       // arcs of current
		float s = floor(t * 12.0) * 2.3; float a = atan(q.z, q.x); float d = abs(q.y - 0.45 - (n2(vec2(a * 2.0, s)) - 0.5) * 0.9 - (n2(vec2(a * 7.0, s)) - 0.5) * 0.3); m = smoothstep(0.05, 0.015, d);
	} else if (kind == 3) {       // night sky
		vec2 uv = vec2(atan(q.z, q.x) * 3.0, q.y * 4.0); vec2 id = floor(uv); vec2 o = h22(id) * 0.6 + 0.2; float tw = 0.5 + 0.5 * sin(t * 4.0 + h21(id) * 20.0);
		m = smoothstep(0.05 + 0.11 * tw, 0.03, length((fract(uv) - o) * vec2(1.0, 0.8))) * step(q.y, 0.93); rim = max(rim, 0.36);
	} else if (kind == 4) {       // water
		float w = n3(q * 2.6 + vec3(0.0, -t * 0.9, 0.0)); m = smoothstep(0.58, 0.66, w) * 0.7; rim = max(rim, 0.2);
	} else {                      // plain light
		m = smoothstep(0.62, 0.78, n3(q * 3.0 + vec3(0.0, -t * 0.8, 0.0))) * 0.4;
	}
	c = mix(mix(c2, c1, rim) * 1.2, c0 * 1.9, clamp(m + hit, 0.0, 1.0));
	al = clamp(rim * 0.62 + m * 0.62 + 0.05 + hit * 0.35, 0.0, 1.0);
	ALBEDO = c;
	ALPHA = al * al0 * eo(t / grow) * (1.0 - smoothstep(0.8, 1.0, k));
}
