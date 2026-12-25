shader_type spatial;
render_mode unshaded, cull_back;
#include "spike.gdshaderinc"
uniform float icy = 1.0;
uniform vec3 c0 : source_color = vec3(1.0);
uniform vec3 c1 : source_color = vec3(0.6, 0.9, 1.0);
uniform vec3 c2 : source_color = vec3(0.25, 0.6, 0.95);
uniform vec3 c3 : source_color = vec3(0.15, 0.25, 0.6);
varying vec3 wn;
varying float lv;
void vertex() { lv = VERTEX.y; grow(VERTEX, NORMAL, INSTANCE_CUSTOM, 0.0); wn = NORMAL; }
void fragment() {
	vec3 nf = normalize(wn);
	float l = dot(nf, SUN);
	vec3 c = l > 0.62 ? mix(c1 * 1.2, mix(c1, c0, 0.55) * 1.25, icy) : l > 0.12 ? c1 : mix(c2, c3, 1.0 - icy);
	c = mix(c, c0 * 1.5, icy * smoothstep(0.70, 1.0, lv));
	c = mix(c, c3 * 0.8, (1.0 - icy) * smoothstep(0.35, 0.0, lv) * 0.5);
	c += c0 * 1.2 * smoothstep(0.25, 0.0, t);
	ALBEDO = c;
}
