shader_type spatial;
render_mode unshaded, cull_back, shadows_disabled;
#include "lib.gdshaderinc"
// a cluster of toon puffs (fire, smoke, water, dust). One MultiMesh; every ball finds its own path from its random numbers.
uniform float t = 0.0;
uniform float life = 0.7;
uniform float seed = 0.0;
uniform float spread = 1.2;        // how far they get
uniform float hollow = 0.0;        // 1 = only a ring
uniform float up = 0.6;            // how high
uniform float size = 0.6;
uniform float cone = 3.2;          // half angle around yaw
uniform float yaw = 0.0;
uniform float lump = 1.0;          // how ragged the surface is
uniform float stagger = 0.08;
uniform float smoke = 1.0;         // 1 = cools down to c3, 0 = stays coloured
uniform vec3 c0 : source_color = vec3(1.0, 0.97, 0.75);
uniform vec3 c1 : source_color = vec3(1.0, 0.66, 0.18);
uniform vec3 c2 : source_color = vec3(0.93, 0.27, 0.12);
uniform vec3 c3 : source_color = vec3(0.34, 0.13, 0.36);
varying vec3 op;
varying vec3 wn;
varying float kk;
varying float sd;
void vertex() {
	vec4 w = fract(INSTANCE_CUSTOM * vec4(1.0, 7.3, 3.7, 5.9) + seed * vec4(0.37, 0.71, 0.13, 0.57));
	float dl = w.w * stagger;
	kk = (t - dl) / (life * mix(0.65, 1.0, w.y));
	sd = w.z * 17.0 + seed;
	float on = step(0.0, kk) * step(kk, 1.0);
	float e = eo(kk * 1.5);
	float a = yaw + (w.x - 0.5) * 2.0 * min(cone, 3.14159);
	float rr = spread * mix(sqrt(w.y), 0.82 + 0.18 * w.y, hollow);
	float sz = size * mix(0.65, 1.15, w.z) * (0.30 + 0.70 * eo(kk * 2.6)) * (1.0 - 0.25 * kk);
	op = VERTEX;
	float d = n3(VERTEX * 2.3 + sd + vec3(0.0, -kk * 2.0, 0.0));
	vec3 v = VERTEX + NORMAL * (d - 0.35) * 0.55 * lump;
	wn = NORMAL;
	VERTEX = v * sz * on + vec3(cos(a) * rr * e, sz * 0.35 + up * w.w * e + up * 0.5 * kk, sin(a) * rr * e);
}
void fragment() {
	float n = n3(op * 2.6 + sd + vec3(0.0, -kk * 2.2, 0.0)) * 0.65 + n3(op * 6.0 + sd * 0.7 + vec3(0.0, -kk * 3.0, 0.0)) * 0.35;
	float cut = smoothstep(0.30, 1.0, kk) * 1.05;
	if (n < cut) discard;
	float fr = 1.0 - abs(dot(normalize(NORMAL), normalize(VIEW)));
	float lit = dot(normalize(wn), SUN) * 0.5 + 0.5;
	float heat = (1.0 - kk * 1.35 * mix(0.55, 1.0, smoke)) + (0.5 - fr) * 0.55 + (n - 0.5) * 0.5 + (lit - 0.6) * 0.35;
	vec3 c = heat > 0.92 ? c0 * 1.8 : heat > 0.62 ? c1 * 1.5 : heat > 0.30 ? c2 * 1.2 : mix(c2, c3, smoke);
	if (n < cut + 0.06 && kk > 0.3) c = mix(c1 * 1.5, c2 * 1.7, smoke);
	ALBEDO = c;
}
