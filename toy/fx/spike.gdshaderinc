#include "lib.gdshaderinc"
// stones or ice growing out of the ground. INSTANCE_CUSTOM: x,z of the place (unit layout), order 0..1, random
uniform float t = 0.0;
uniform float life = 1.2;
uniform float seed = 0.0;
uniform vec2 place = vec2(1.0, 1.0);     // size of the layout
uniform float size = 0.6;
uniform float tall = 1.0;
uniform float wave = 0.2;                // seconds from the first to the last
uniform float lean = 0.35;               // outwards
uniform float sink = 0.0;
void grow(inout vec3 V, inout vec3 N, vec4 cu, float fat) {
	float rnd = fract(cu.w + seed * 0.377);
	float s = size * mix(0.62, 1.15, rnd);
	float tt = t - cu.z * wave;
	float up_k = tt <= 0.0 ? 0.0 : min(tt / 0.11, 1.0);
	float g = up_k * up_k * (3.0 - 2.0 * up_k);
	g *= 1.0 + 0.22 * sin(clamp(tt / 0.26, 0.0, 1.0) * 3.14159);
	float out_k = smoothstep(life - 0.22, life, t - cu.z * 0.10);
	g *= 1.0 - out_k;
	vec2 pl = cu.xy;
	vec2 od = length(pl) > 0.001 ? normalize(pl) : vec2(0.0);
	vec3 v = V; v.y *= tall; v += N * fat;
	float a = rnd * 6.2831853; float c = cos(a), sn = sin(a);
	v = vec3(c * v.x - sn * v.z, v.y, sn * v.x + c * v.z);
	vec3 nn = vec3(c * N.x - sn * N.z, N.y, sn * N.x + c * N.z);
	v.xz += od * v.y * lean * (0.5 + rnd);
	V = v * s * vec3(mix(0.4, 1.0, g), g, mix(0.4, 1.0, g)) + vec3(pl.x * place.x, -sink, pl.y * place.y);
	N = nn;
}
