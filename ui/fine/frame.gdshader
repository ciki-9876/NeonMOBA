shader_type canvas_item;
// what makes a flat box of the interface a piece of equipment (ui/fine/dress.gd puts it on panels and page grounds; the style box still
// gives shape and colour). kind 0 = a small well, 1 = a card, 2 = the ground of a page.
// All numbers are linear light (HDR 2D): 0.02 is already a dark grey
#include "res://ui/fine/motifs.gdshaderinc"
instance uniform vec4 box = vec4(200.0, 100.0, 12.0, 0.0);      // width, height, radius of the corners, seed
instance uniform vec4 look = vec4(1.0, 0.0, 1.0, 0.0);          // kind, motif, strength, how far the accent goes (0 .. 1)
instance uniform vec4 acc : source_color = vec4(0.5, 0.6, 0.8, 1.0);
instance uniform vec4 acc2 : source_color = vec4(0.0);          // a second side: the right half of a match page
uniform float day = 0.0;                                       // light mode: what was added as light is taken away as ink
varying vec2 lp;
vec3 ink(vec3 base, vec3 g, vec3 dark, vec3 a, float k) {
	vec3 add = max(g - dark, vec3(0.0));
	float m = clamp(max(add.r, max(add.g, add.b)) * k, 0.0, 0.72);
	return base * mix(vec3(1.0), mix(a * 0.75, vec3(0.30), 0.35), m);
}
void vertex() { lp = VERTEX; }
float rbox(vec2 p, vec2 b, float r) { vec2 q = abs(p) - b + r; return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - r; }
void fragment() {
	vec4 c = COLOR;
	vec2 s = box.xy, p = lp, q = s - p;
	float px = max(fwidth(p.x), 0.35), kind = look.x, t = TIME;
	float d = rbox(p - s * 0.5, s * 0.5, box.z);                                 // < 0 inside
	float in_ = smoothstep(-2.0, -3.0, d);
	vec2 u = p / s;
	if (kind > 1.5) {
		// ---------------------------------------------------------------- the ground of a page
		vec3 a = acc2.a > 0.0 ? mix(acc.rgb, acc2.rgb, smoothstep(0.46, 0.54, u.x + (u.y - 0.5) * 0.16)) : acc.rgb;
		float far = length((u - vec2(0.5, 0.42)) * vec2(1.0, 0.85));
		vec3 g = c.rgb * mix(1.15, 0.45, smoothstep(0.0, 0.85, far));
		g += a * (acc2.a > 0.0 ? 0.075 : 0.024) * smoothstep(0.25, 1.0, far) * look.z;                      // colour comes in from the edges
		float bd = fract((p.x + p.y * 0.6) / 520.0 - t * 0.010);                    // broad slanted bands, hardly moving
		g += a * 0.0065 * smoothstep(0.50, 0.503, bd) * look.z;
		g += a * 0.010 * smoothstep(0.012, 0.0, abs(bd - 0.5)) * look.z;
		float m = motif(int(look.y), p, t, px);
		g += (a * 0.060 + 0.004) * m * mix(0.30, 1.0, smoothstep(0.10, 0.72, far)) * look.z;
		// the edge: a hair line, a scale along it, brackets in the corners
		float e = -d;
		g += (a * 0.10 + 0.010) * smoothstep(0.7 + px, 0.7, abs(e - 5.0)) * 0.7;
		float along = p.x, tick = mod(along, 60.0); float ey = min(p.y, q.y);      // only above and below: words stand at the sides
		g += (a * 0.12 + 0.012) * step(5.0, ey) * step(ey, tick < 1.4 ? 11.0 : 8.0) * smoothstep(1.3, 0.7, abs(mod(along, 15.0) - 0.7)) * step(24.0, along) * step(24.0, q.x);
		vec2 k = min(p, q);
		float br = step(4.0, min(k.x, k.y)) * step(min(k.x, k.y), 6.6) * step(max(k.x, k.y), 38.0);
		g += (a * 0.55 + 0.05) * br * (day > 0.5 ? 2.2 : 1.0);
		if (day > 0.5) { g = ink(c.rgb * mix(1.0, 0.90, smoothstep(0.1, 0.95, far)), g, c.rgb * mix(1.15, 0.45, smoothstep(0.0, 0.85, far)), a, 4.5); }
		c.rgb = mix(c.rgb, g, in_);
	} else if (kind > 0.5) {
		// ---------------------------------------------------------------- a card
		vec3 a = acc.rgb; vec3 g = c.rgb;
		g *= mix(1.45, 0.72, smoothstep(0.0, 1.0, u.y));                            // light from above
		g *= 0.95 + 0.09 * (0.5 + 0.5 * sin((p.x + p.y) * 1.5708));                 // the weave
		float corner = smoothstep(0.35, 1.25, u.x * 0.75 + u.y * 0.75);
		g += (a * 0.050 + 0.003) * motif(int(look.y), p + box.w * 700.0, t, px) * corner * look.z;
		g += a * 0.020 * smoothstep(0.9, 0.0, length((p - vec2(s.x, 0.0)) / vec2(max(s.x, 160.0) * 0.55, 90.0))) * look.z;   // a breath of colour in the upper right corner
		// second frame inside, broken at two corners; the open corners carry brackets
		float e = -d; vec2 k = p; vec2 k2 = q;
		float open_ = max(step(k.x + k.y, 40.0 + box.z), step(k2.x + k2.y, 40.0 + box.z));
		g += (vec3(0.030) + a * 0.030) * smoothstep(0.55 + px, 0.55, abs(e - 5.5)) * (1.0 - open_);
		float r = box.z;
		float arc = smoothstep(0.9 + px, 0.9, abs(e - 5.5)) * open_;
		g += (a * 0.60 + 0.06) * arc;
		// a tab of slanted strokes at the upper right
		vec2 h = vec2(q.x, p.y); float sl = mod(h.x - h.y * 0.7, 7.0);
		g += (a * 0.30 + 0.02) * step(4.0, h.y) * step(h.y, 9.5) * step(r + 14.0, h.x - h.y * 0.7) * step(h.x - h.y * 0.7, r + 42.0) * smoothstep(3.6, 3.0, sl) * step(150.0, s.x);
		// a light runs along the upper edge now and then
		float run = fract(t * 0.07 + box.w) * 3.0;
		g += (a * 0.5 + 0.2) * smoothstep(0.10, 0.0, abs(u.x - run + 0.2)) * smoothstep(1.6, 0.4, abs(e - 2.6)) * step(p.y, 6.0);
		if (day > 0.5) { g = ink(c.rgb * mix(1.02, 0.95, u.y), g, c.rgb * mix(1.45, 0.72, u.y) * 1.04, a, 2.2); }
		c.rgb = mix(c.rgb, g, in_);
	} else {
		vec3 g = c.rgb * (day > 0.5 ? mix(1.02, 0.95, u.y) : mix(1.30, 0.82, u.y)) * (day > 0.5 ? 1.0 : 0.95 + 0.09 * (0.5 + 0.5 * sin((p.x + p.y) * 1.5708)));
		c.rgb = mix(c.rgb, g, in_);
	}
	COLOR = c;
}
