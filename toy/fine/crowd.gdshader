shader_type spatial;
render_mode unshaded, cull_back, shadows_disabled;
// light sticks in the stands: every hand waves on its own beat
uniform vec4 col : source_color = vec4(1.0);
uniform float t = 0.0;
uniform float hype = 0.3;       // 0 calm .. 1 everybody up (a knock-out, the end of a round)
void vertex() {
	vec3 o = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	float a = sin(t * (2.6 + hype * 4.0) + o.x * 0.55 + o.z * 0.35) * (0.25 + 0.55 * hype);
	float s = sin(a), c = cos(a);
	VERTEX = vec3(VERTEX.x * c - VERTEX.y * s, VERTEX.x * s + VERTEX.y * c + abs(sin(t * 5.0 + o.x * 1.7)) * 0.22 * hype, VERTEX.z);
}
void fragment() { ALBEDO = col.rgb * (1.5 + 0.6 * hype); }
