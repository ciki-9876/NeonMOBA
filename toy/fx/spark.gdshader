shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
#include "lib.gdshaderinc"
// bits that fly: streaks, shards, stones, petals, plus signs, stars. The mesh decides the look, the uniforms the path.
uniform float t = 0.0;
uniform float life = 0.6;
uniform float seed = 0.0;
uniform float speed = 4.0;
uniform float up = 3.0;
uniform float grav = -9.0;
uniform float drag = 1.2;
uniform float r0 = 0.0;            // start radius
uniform float ring = 0.0;          // 1 = start on the ring only
uniform float cone = 3.2;
uniform float yaw = 0.0;
uniform float size = 1.0;
uniform float stagger = 0.03;
uniform float face = 1.0;          // 1 = points where it flies, 0 = tumbles, 2 = lies flat to the camera and does not turn
uniform float swirl = 0.0;
uniform float loop = 0.0;          // 1 = goes on (life = one round)
uniform float lit = 0.0;
uniform float e = 1.8;
uniform float fade = 1.0;
uniform vec3 c0 : source_color = vec3(1.0);
uniform vec3 c1 : source_color = vec3(1.0, 0.6, 0.2);
uniform vec3 c2 : source_color = vec3(0.9, 0.3, 0.1);
varying vec3 wn;
varying float kk;
varying float pick;
mat3 look(vec3 d) { vec3 f = normalize(d + vec3(0.0001, 0.0, 0.0)); vec3 r = normalize(cross(vec3(0.0, 1.0, 0.0001), f)); return mat3(r, cross(f, r), f); }
void vertex() {
	vec4 w = fract(INSTANCE_CUSTOM * vec4(1.0, 7.3, 3.7, 5.9) + seed * vec4(0.37, 0.71, 0.13, 0.57));
	float lf = life * mix(0.55, 1.0, w.w);
	float tt = t - w.z * stagger;
	if (loop > 0.5) { tt = t + w.z * life; float cyc = floor(tt / lf); tt = tt - cyc * lf; w = fract(w + cyc * vec4(0.31, 0.57, 0.73, 0.0)); if (t < w.z * 0.2) tt = -1.0; }
	kk = tt / lf;
	pick = w.y;
	float on = step(0.0, kk) * step(kk, 1.0);
	tt = max(tt, 0.0);
	float a = yaw + (w.x - 0.5) * 2.0 * min(cone, 3.14159);
	float a1 = a + swirl * tt;
	vec3 out_d = vec3(cos(a1), 0.0, sin(a1));
	float run = drag > 0.01 ? (1.0 - exp(-drag * tt)) / drag : tt;
	float rr = r0 * mix(sqrt(w.y), 1.0, ring) + speed * mix(0.45, 1.0, w.y) * run;
	float vy = up * mix(0.35, 1.0, w.z);
	vec3 pos = out_d * rr + vec3(0.0, vy * run + 0.5 * grav * tt * tt, 0.0);
	vec3 vel = out_d * speed * mix(0.45, 1.0, w.y) * exp(-drag * tt) + vec3(-out_d.z, 0.0, out_d.x) * swirl * rr + vec3(0.0, vy * exp(-drag * tt) + grav * tt, 0.0);
	mat3 b = mat3(1.0);
	if (face > 1.5) { b = mat3(INV_VIEW_MATRIX[0].xyz, INV_VIEW_MATRIX[1].xyz, INV_VIEW_MATRIX[2].xyz); }
	else if (face > 0.5) b = look(vel);
	else { float q = tt * mix(4.0, 12.0, w.x) + w.w * 6.0; vec3 ax = normalize(w.xyz - 0.5 + 0.001); float c = cos(q), s = sin(q); vec3 k1 = ax * (1.0 - c);
		b = mat3(k1.x * ax + vec3(c, ax.z * s, -ax.y * s), k1.y * ax + vec3(-ax.z * s, c, ax.x * s), k1.z * ax + vec3(ax.y * s, -ax.x * s, c)); }
	float sc = size * mix(0.6, 1.2, w.w) * on * smoothstep(0.0, 0.08, kk + 0.02) * mix(1.0, 1.0 - kk * kk, fade);
	wn = b * NORMAL;
	NORMAL = wn;
	float base_y = MODEL_MATRIX[3].y;
	pos.y = max(pos.y, 0.05 - base_y);
	VERTEX = b * (VERTEX * sc) + pos;
}
void fragment() {
	vec3 c = pick < 0.35 ? c0 : pick < 0.75 ? c1 : c2;
	c = mix(c, c2, smoothstep(0.5, 1.0, kk) * 0.6 * (1.0 - lit));
	float l = dot(normalize(wn), SUN);
	ALBEDO = c * mix(e, (l > 0.55 ? 1.35 : l > 0.0 ? 0.95 : 0.55) * e * 0.62, lit);
}
