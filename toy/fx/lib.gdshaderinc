// shared by all effect shaders: noise, easing, the fixed light of the arena.
// Locals here must never have the name of a uniform of an including shader (t k n w r0 ...): the Vulkan and Metal back ends then read the uniform.
float h21(vec2 p) { p = fract(p * vec2(123.34, 456.21)); p += dot(p, p + 45.32); return fract(p.x * p.y); }
vec2 h22(vec2 p) { float hx = h21(p); return vec2(hx, h21(p + hx + 7.7)); }
float n2(vec2 x) { vec2 i = floor(x), f = fract(x); f = f * f * (3.0 - 2.0 * f); return mix(mix(h21(i), h21(i + vec2(1, 0)), f.x), mix(h21(i + vec2(0, 1)), h21(i + vec2(1, 1)), f.x), f.y); }
float fb(vec2 x) { return n2(x) * 0.62 + n2(x * 2.3 + 5.1) * 0.38; }
float h31(vec3 p) { p = fract(p * 0.3183099 + 0.1); p *= 17.0; return fract(p.x * p.y * p.z * (p.x + p.y + p.z)); }
float n3(vec3 x) { vec3 i = floor(x); vec3 f = fract(x); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(h31(i), h31(i + vec3(1, 0, 0)), f.x), mix(h31(i + vec3(0, 1, 0)), h31(i + vec3(1, 1, 0)), f.x), f.y), mix(mix(h31(i + vec3(0, 0, 1)), h31(i + vec3(1, 0, 1)), f.x), mix(h31(i + vec3(0, 1, 1)), h31(i + vec3(1, 1, 1)), f.x), f.y), f.z); }
// distance to the border between voronoi cells (cracks)
float crackd(vec2 x) {
	vec2 cell_ = floor(x);
	vec2 f = x - cell_;
	vec2 near = vec2(0.0);
	float md = 8.0;
	for (int q = 0; q < 9; q++) {
		vec2 g = vec2(float(q % 3) - 1.0, float(q / 3) - 1.0);
		vec2 r = g + h22(cell_ + g) - f;
		float d = dot(r, r);
		if (d < md) { md = d; near = r; }
	}
	float edge_ = 8.0;
	for (int q = 0; q < 25; q++) {
		vec2 g = vec2(float(q % 5) - 2.0, float(q / 5) - 2.0);
		vec2 r = g + h22(cell_ + g) - f;
		vec2 df = r - near;
		float l = length(df);
		if (l > 0.004) { edge_ = min(edge_, dot(0.5 * (near + r), df / l)); }
	}
	return edge_;
}
float eo(float x) { x = 1.0 - clamp(x, 0.0, 1.0); return 1.0 - x * x * x; }
const vec3 SUN = vec3(0.296, 0.848, 0.439);
