shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
#include "lib.gdshaderinc"
// an upright ring or column. UV.x around, UV.y 0 at the ground, 1 at the top
uniform int kind = 0;
uniform float t = 0.0;
uniform float k = 0.0;
uniform float rad = 1.0;
uniform float grow = 0.15;
uniform float seed = 0.0;
uniform float al0 = 1.0;
uniform vec3 c0 : source_color = vec3(1.0);
uniform vec3 c1 : source_color = vec3(1.0, 0.8, 0.4);
uniform vec3 c2 : source_color = vec3(0.9, 0.5, 0.2);
void fragment() {
	float y = UV.y; float c_ = 6.2831853 * rad; vec2 cs = vec2(cos(UV.x * 6.2831853), sin(UV.x * 6.2831853)) * rad;
	float gone = smoothstep(0.45, 1.0, k);
	float g = eo(t / grow);
	float al = 0.0; vec3 c = c1;
	if (kind == 0) {              // light falling down in streaks
		float st = n3(vec3(cs * 5.0, seed + y * 0.4 + t * 1.2)); float s2 = n3(vec3(cs * 11.0, seed - y * 0.6 - t * 2.0));
		float s = st * 0.6 + s2 * 0.4;
		al = smoothstep(0.38, 0.62, s) * 0.55 + 0.10 + smoothstep(0.22, 0.0, y) * 0.35;
		c = mix(c1 * 1.4, c0 * 1.9, smoothstep(0.50, 0.70, s));
		al *= smoothstep(1.0, 0.45, y) * step(1.0 - g, y + 0.0001) * (1.0 - gone);
	} else if (kind == 1) {       // a wall of water with a crest
		float cr = 0.62 + 0.30 * n3(vec3(cs * 1.3, seed + t * 1.6)) ; cr *= g * (1.0 - gone);
		float b = n3(vec3(cs * 2.0, y * 3.0 - t * 2.2 + seed));
		float fo = smoothstep(cr - 0.20, cr - 0.02, y + (b - 0.5) * 0.16);
		c = mix(mix(c2, c1 * 1.15, smoothstep(0.42, 0.52, b)), c0 * 1.6, fo);
		al = smoothstep(cr, cr - 0.03, y) * (0.50 + 0.42 * fo);
	} else if (kind == 2) {       // flames
		float nn = n3(vec3(cs * 2.6, y * 2.4 - t * 4.2 + seed)) * 0.65 + n3(vec3(cs * 6.0, y * 5.0 - t * 6.0)) * 0.35;
		float h = nn + 0.55 - y * 1.05 - gone * 0.8 - (1.0 - g);
		c = h > 0.72 ? c0 * 1.9 : h > 0.50 ? c1 * 1.6 : c2 * 1.3;
		al = step(0.30, h) * 0.92;
	} else if (kind == 3) {       // bands of sound rising
		float s = fract(y * 3.0 - t * 1.8); float wob = sin(UV.x * 6.2831853 * 9.0 + t * 7.0) * 0.06;
		float b = smoothstep(0.13, 0.08, abs(s - 0.5 + wob));
		c = mix(c1 * 1.5, c0 * 1.9, b); al = (b * 0.75 + 0.05) * smoothstep(1.0, 0.5, y) * g * (1.0 - gone);
	} else {                      // plates of force: hexagons
		vec2 q = vec2(UV.x * floor(c_ * 1.5), y * 2.6); vec2 s = vec2(1.0, 1.7320508); vec2 h1 = mod(q, s) - s * 0.5, h2 = mod(q - s * 0.5, s) - s * 0.5;
		vec2 gv = dot(h1, h1) < dot(h2, h2) ? h1 : h2; vec2 av = abs(gv); float hd = max(dot(av, normalize(s)), av.x); vec2 id = q - gv;
		float fl = smoothstep(0.7, 1.0, sin(t * 3.0 + h21(id) * 6.28)) * 0.35;
		c = mix(c1 * 1.3, c0 * 1.9, smoothstep(0.40, 0.48, hd)); al = (smoothstep(0.40, 0.46, hd) * 0.75 + 0.12 + fl) * smoothstep(1.0, 0.75, y) * step(y, g) * (1.0 - gone);
	}
	ALBEDO = c;
	ALPHA = clamp(al * al0, 0.0, 1.0);
}
