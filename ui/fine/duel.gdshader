shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled;
// the wall behind a duel (禁选、对阵): two dark halves in the colours of the sides, torn apart along a slanted seam of the accent colour.
// `lean` moves the seam towards the side that waits: the one whose turn it is gets more of the wall and more light
uniform vec3 deep : source_color = vec3(0.03, 0.03, 0.04);
uniform vec3 mid : source_color = vec3(0.20, 0.20, 0.23);
uniform vec3 col_a : source_color = vec3(0.42, 0.77, 1.0);
uniform vec3 col_b : source_color = vec3(1.0, 0.38, 0.42);
uniform vec3 hot : source_color = vec3(1.0, 0.83, 0.0);
uniform float lean = 0.0;         // -1 .. 1
uniform float open = 1.0;         // 0 .. 1 the seam opens
uniform float blaze = 0.0;        // the seam flares up when something is decided
uniform float seam_on = 1.0;
uniform float power = 1.0;
uniform float day = 0.0;          // light mode: two pale halves, the same drawing in shadow instead of light
uniform float t = 0.0;
uniform vec2 focus = vec2(0.5, 0.60);
uniform vec2 size = vec2(26.0, 13.0);
float h(vec2 p) { return fract(sin(dot(p, vec2(12.98, 78.23))) * 43758.5); }
float n2(vec2 p) { vec2 i = floor(p), u = fract(p); u = u * u * (3.0 - 2.0 * u); return mix(mix(h(i), h(i + vec2(1, 0)), u.x), mix(h(i + vec2(0, 1)), h(i + vec2(1, 1)), u.x), u.y); }
void fragment() {
	vec2 q = (UV - focus) * size;
	float s = q.x + q.y * 0.42 - lean * 1.5;                      // distance from the seam, slanted like everything here
	float jag = (n2(vec2(q.y * 1.3, 3.0)) - 0.5) * 0.50 + (n2(vec2(q.y * 5.0, 9.0)) - 0.5) * 0.14;
	float d = s + jag * seam_on;
	float side = smoothstep(-0.02, 0.02, d);
	vec3 sc = mix(col_a, col_b, side);
	float mine = mix(0.5 + 0.5 * max(-lean, 0.0) * -1.0 + 0.5 * max(lean, 0.0), 0.5 + 0.5 * max(-lean, 0.0) - 0.5 * max(lean, 0.0), side);
	float r = length(q * vec2(0.55, 1.0));
	vec3 c = mix(mid * 0.55, deep, smoothstep(0.0, 6.5, r));
	// the light of the side: from behind its own edge of the stage, and along the ground
	float far = abs(q.x) / 6.0;
	c += sc * (0.10 + 0.17 * mine) * smoothstep(0.15, 1.05, far) * smoothstep(1.9, 0.9, far) * power;
	c += sc * (0.10 + 0.16 * mine) * exp(-pow((q.y - 0.2) * 0.42, 2.0)) * smoothstep(0.0, 0.8, abs(d) * 0.35) * power;
	// broad slanted bands, moving away from the seam
	float v = abs(d) * 0.36 - t * 0.07;
	float bd = smoothstep(0.52, 0.56, fract(v)) * smoothstep(1.0, 0.96, fract(v));
	c += sc * bd * 0.045 * (0.4 + mine) * smoothstep(7.0, 1.0, abs(d));
	float ln = smoothstep(0.982, 1.0, sin(abs(d) * 11.0 - t * 1.1));
	c += sc * ln * 0.08 * mine;
	// raster of dots, denser outwards
	vec2 g = UV * size * 4.2; g.x += step(1.0, mod(g.y, 2.0)) * 0.5; vec2 w = fract(g) - 0.5;
	float dr = 0.36 * smoothstep(1.5, 8.0, abs(d) + (h(floor(g)) - 0.5) * 1.6);
	c += sc * 0.075 * (0.4 + mine) * smoothstep(dr, dr - 0.07, length(w));
	vec3 pale = mix(vec3(0.90), sc, 0.10 + 0.16 * mine + 0.14 * smoothstep(0.15, 1.05, far)) * mix(1.0, 0.86, smoothstep(1.0, 7.0, r));
	pale *= 1.0 - (vec3(1.0) - sc * 0.8) * (0.10 * bd * smoothstep(7.0, 1.0, abs(d)) + 0.16 * ln * mine + 0.16 * smoothstep(dr, dr - 0.07, length(w)));
	c = day > 0.5 ? pale * 1.25 : c * 0.30;                                                     // linear light: this is what keeps the halves deep
	// the seam: a tear with light in it, sparks of light along it
	float wd = (0.035 + 0.030 * n2(vec2(q.y * 2.0 - t * 2.2, 1.0)) + 0.16 * blaze) * open * seam_on + 0.0005;
	float core = smoothstep(wd, wd * 0.35, abs(d));
	c = mix(c, hot * (1.15 + 1.2 * blaze), core);
	c += hot * exp(-abs(d) * (3.2 - 1.9 * blaze)) * (0.07 + 0.45 * blaze) * open * seam_on;
	float sp = smoothstep(0.93, 1.0, n2(vec2(d * 6.0, q.y * 3.0 - t * 3.4))) * exp(-abs(d) * 2.6);
	c += hot * sp * 0.7 * seam_on;
	ALBEDO = c;
}
