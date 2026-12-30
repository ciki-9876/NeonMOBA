shader_type spatial;
// the ceiling, seen only for the second in which the camera leaves the chair: panels, lamps let into them, and the light they throw on the panels around
render_mode unshaded, cull_back;
global uniform float cafe_day;
global uniform float cafe_lamp;
uniform vec2 size = vec2(14.0, 9.0);
float box(vec2 p, vec2 b) { vec2 q = abs(p) - b; return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0); }
void fragment() {
	vec2 p = (UV - 0.5) * size;
	p.y = -p.y;
	vec3 c = mix(vec3(0.072, 0.058, 0.110), vec3(0.40, 0.39, 0.47), cafe_day);
	vec2 cell = vec2(1.2, 0.6);
	vec2 g = abs(fract(p / cell) - 0.5) * cell;                        // distance from the middle of a panel
	vec2 fw = fwidth(p) * 0.75;
	vec2 e = cell * 0.5 - g;
	float line = max(1.0 - smoothstep(0.010, 0.010 + fw.x, e.x), 1.0 - smoothstep(0.010, 0.010 + fw.y, e.y));
	vec2 id = floor(p / cell);
	c *= 0.93 + 0.14 * fract(sin(dot(id, vec2(12.98, 78.23))) * 43758.5);
	float glow = 0.0, lamp = 0.0, rim = 0.0;
	for (int i = 0; i < 6; i++) {
		vec2 q = p - vec2(-3.6 + 3.6 * float(i % 3), i < 3 ? -1.8 : 1.2);
		float d = box(q, vec2(0.84, 0.17));
		lamp = max(lamp, 1.0 - smoothstep(-0.005, 0.012, d));
		rim = max(rim, 1.0 - smoothstep(0.030, 0.045, d));
		glow += exp(-max(d, 0.0) * 1.7);
	}
	c *= 1.0 - 0.55 * line * (1.0 - smoothstep(4.0, 11.0, length(VERTEX)));
	c += mix(vec3(0.46, 0.32, 0.22), vec3(0.30, 0.28, 0.25), cafe_day) * glow * mix(0.17, 0.42, cafe_day);
	c = mix(c, vec3(0.13, 0.12, 0.17), rim);
	c = mix(c, vec3(1.55, 1.32, 1.02), lamp);
	ALBEDO = c * cafe_lamp;
}
