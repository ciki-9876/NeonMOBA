// shared by all effect shaders: noise, easing, the fixed light of the arena.
// Locals here must never have the name of a uniform of an including shader (t k n w r0 ...): the Vulkan and Metal back ends then read the uniform.
// The noise comes from two small pictures (tools/gen_fx_noise.py): one look-up instead of dozens of hashes for every pixel.
// fx3d.gd hands them to the shaders once; nothing has to be set per effect.
uniform sampler2D fx_noise : filter_linear, repeat_enable;
uniform sampler2D fx_cracks : filter_linear, repeat_enable;
float h21(vec2 p) { p = fract(p * vec2(123.34, 456.21)); p += dot(p, p + 45.32); return fract(p.x * p.y); }
vec2 h22(vec2 p) { float hx = h21(p); return vec2(hx, h21(p + hx + 7.7)); }
float n2(vec2 x) { vec2 i = floor(x), f = fract(x); f = f * f * (3.0 - 2.0 * f); return textureLod(fx_noise, (i + f + 0.5) / 256.0, 0.0).r; }
float fb(vec2 x) { return n2(x) * 0.62 + n2(x * 2.3 + 5.1) * 0.38; }
float n3(vec3 x) {
	vec3 i = floor(x); vec3 f = fract(x); f = f * f * (3.0 - 2.0 * f);
	vec2 rg = textureLod(fx_noise, (i.xy + vec2(37.0, 17.0) * i.z + f.xy + 0.5) / 256.0, 0.0).rg;
	return mix(rg.g, rg.r, f.z);
}
// distance to the border between voronoi cells (cracks); 16 cells, then it repeats
float crackd(vec2 x) { return textureLod(fx_cracks, x / 16.0, 0.0).r * 0.8; }
float eo(float x) { x = 1.0 - clamp(x, 0.0, 1.0); return 1.0 - x * x * x; }
const vec3 SUN = vec3(0.296, 0.848, 0.439);
