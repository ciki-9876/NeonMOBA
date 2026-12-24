shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
// the preview of a held skill. kind 0 = lane (UV.x runs along it), 1 = area, 2 = thin range ring, 3 = mark around a hero that would be hit
uniform vec4 col : source_color = vec4(0.4, 0.9, 1.0, 1.0);
uniform int kind = 0;
uniform vec2 size = vec2(4.0, 0.6);   // world size of a lane; x = radius of the round kinds
uniform float t = 0.0;
uniform float full = 1.0;             // charge 0..1: how full the lane is
void fragment() {
	float al = 0.0;
	if (kind == 0) {
		vec2 q = vec2(UV.x * size.x, (UV.y - 0.5) * size.y);
		float hw = size.y * 0.5;
		float ay = abs(q.y);
		float px = fwidth(q.y) * 1.2;
		float cap = min(hw, 0.45);                        // rounded far end
		float dx = max(q.x - (size.x - cap), 0.0);
		float d = length(vec2(dx * hw / cap, ay));
		float inside = smoothstep(hw, hw - px, d);
		float edge = inside * smoothstep(hw - 0.07 - px, hw - 0.07, d);
		float chev = fract((q.x - ay * 0.9) * 1.15 - t * 1.6);
		float arrows = smoothstep(0.60, 0.66, chev) * smoothstep(0.86, 0.80, chev);
		float start = smoothstep(0.35, 1.0, q.x);         // clear around the hero's own feet
		al = (edge * 0.95 + inside * (0.20 + 0.12 * UV.x) + inside * arrows * 0.30) * start;
		al *= mix(0.55, 1.0, step(UV.x, full + 0.001));
	} else {
		vec2 p = (UV - 0.5) * 2.0;
		float r = length(p);
		float a = atan(p.y, p.x);
		float px = fwidth(r) * 1.3;
		float w = 0.075 / size.x;
		float inside = smoothstep(1.0, 1.0 - px, r);
		float edge = inside * smoothstep(1.0 - w - px, 1.0 - w, r);
		if (kind == 1) {
			float n = floor(max(8.0, size.x * 5.0));
			float tick = step(0.5, fract((a + t * 0.35) / 6.2831853 * n)) * smoothstep(0.90 + px, 0.90, r) * smoothstep(0.86 - px, 0.86, r);
			al = edge * 0.95 + inside * (0.14 + 0.20 * smoothstep(0.3, 1.0, r)) + tick * 0.5;
			float dot0 = smoothstep(0.10 / size.x + px, 0.10 / size.x, r);
			al = max(al, dot0 * 0.8);
		} else if (kind == 2) {
			al = edge * 0.55 + inside * 0.02;
		} else {
			float seg = step(0.5, fract((a + t * 1.2) / 6.2831853 * 4.0));
			al = inside * smoothstep(0.84 - px, 0.84, r) * seg;
		}
	}
	ALBEDO = mix(col.rgb, vec3(1.0), 0.45 * smoothstep(0.6, 0.95, al)) * 1.35;    // bright edges stand out on the purple floor
	ALPHA = clamp(al * col.a, 0.0, 1.0);
}
