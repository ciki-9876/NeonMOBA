shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
#include "lib.gdshaderinc"
// the cut of a weapon: the strip is bent into the arc here, so one mesh serves every weapon
uniform float t = 0.0;
uniform float k = 0.0;
uniform float arc = 1.8;
uniform float reach = 1.5;
uniform float inner = 0.30;
uniform float flip = 0.0;
uniform float tilt = 0.10;
uniform float seed = 0.0;
uniform float torn = 1.0;
uniform vec3 c0 : source_color = vec3(1.0);
uniform vec3 c1 : source_color = vec3(1.0, 0.3, 0.4);
uniform vec3 c2 : source_color = vec3(0.7, 0.1, 0.2);
void vertex() {
	float a = (UV.x - 0.5) * arc * mix(1.0, -1.0, flip);
	float r = mix(reach * inner, reach, UV.y);
	VERTEX = vec3(cos(a) * r, tilt * sin(a) + 0.12 * UV.y, sin(a) * r);
}
void fragment() {
	float u = UV.x, v = UV.y;
	float hd = clamp(k / 0.34, 0.0, 1.0) * 1.05;
	float bh = hd - u; if (bh < 0.0) discard;
	float nn = n2(vec2(u * 3.0 - k * 2.0 + seed, v * 16.0)) * 0.7 + n2(vec2(u * 7.0 - k * 3.0, v * 34.0 + seed)) * 0.3;
	float w = sin(clamp(u, 0.0, 1.0) * 3.14159);
	float inn = 1.0 - (0.22 + 0.72 * w) * (1.0 - 0.6 * smoothstep(0.30, 1.0, k));
	if (v < inn) discard;
	float vv = (v - inn) / max(1.0 - inn, 0.001);
	float fd = bh * 0.50 + smoothstep(0.28, 1.0, k) * 1.05 + (1.0 - vv) * 0.40;
	if (nn < (fd - 0.12) * torn) discard;
	float heat = vv * 0.75 + nn * 0.35 - bh * 0.35 - k * 0.25;
	ALBEDO = heat > 0.66 ? c0 * 2.2 : heat > 0.40 ? mix(c1, vec3(1.0), 0.25) * 1.7 : heat > 0.16 ? c1 * 1.35 : c2;
	ALPHA = 1.0;
}
