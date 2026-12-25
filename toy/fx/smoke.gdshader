shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
#include "lib.gdshaderinc"
// soft smoke and dust: pictures that face the camera, lit from above, thinning out in pieces
uniform sampler2D tex : filter_linear_mipmap, repeat_disable;
uniform float t = 0.0;
uniform float k = 0.0;
uniform float life = 0.7;
uniform float seed = 0.0;
uniform float spread = 1.2;
uniform float hollow = 0.0;
uniform float up = 0.5;
uniform float size = 0.6;
uniform float cone = 3.2;
uniform float yaw = 0.0;
uniform float stagger = 0.08;
uniform float dens = 0.75;
uniform vec3 c0 : source_color = vec3(1.0);
uniform vec3 c1 : source_color = vec3(0.8);
uniform vec3 c2 : source_color = vec3(0.5);
uniform vec3 c3 : source_color = vec3(0.3);
varying float kk;
varying vec2 cell;
void vertex() {
	vec4 r = fract(INSTANCE_CUSTOM * vec4(1.0, 7.3, 3.7, 5.9) + seed * vec4(0.37, 0.71, 0.13, 0.57));
	float lf = life * mix(0.65, 1.0, r.y);
	kk = (t - r.w * stagger) / lf;
	float on = step(0.0, kk) * step(kk, 1.0);
	float g = eo(kk * 1.4);
	float an = yaw + (r.x - 0.5) * 2.0 * min(cone, 3.14159);
	float rr = spread * mix(sqrt(r.y), 0.80 + 0.20 * r.y, hollow) * g;
	float sz = size * mix(0.7, 1.25, r.z) * (0.45 + 0.75 * g) * on;
	vec3 p = vec3(cos(an) * rr, sz * 0.30 + up * r.w * g + up * 0.4 * kk, sin(an) * rr);
	float q = r.z * 6.28 + (r.w - 0.5) * kk * 1.4;
	q = (r.z - 0.5) * 0.9 + (r.w - 0.5) * kk * 0.9;
	vec2 v = vec2(VERTEX.x * cos(q) - VERTEX.y * sin(q), VERTEX.x * sin(q) + VERTEX.y * cos(q)) * sz;
	VERTEX = p + INV_VIEW_MATRIX[0].xyz * v.x + INV_VIEW_MATRIX[1].xyz * v.y;
	cell = vec2(step(0.5, fract(r.x * 5.0 + r.y)), step(0.5, fract(r.z * 3.0 + r.w)));
}
void fragment() {
	vec3 s = texture(tex, (UV * 0.98 + 0.01 + cell) * 0.5).rgb;
	float cut = smoothstep(0.15, 1.0, kk);
	float al = s.b * smoothstep(cut - 0.05, cut + 0.18, s.g) * dens * (1.0 - smoothstep(0.7, 1.0, kk));
	vec3 c = mix(c2, c1, smoothstep(0.15, 0.55, s.r));
	c = mix(c, c0, smoothstep(0.55, 0.95, s.r) * 0.8);
	ALBEDO = c; ALPHA = al;
}
