shader_type spatial;
render_mode specular_disabled, cull_back;
// the core: facets, a bright heart that beats, colours that wander inside, an edge of light
uniform vec3 deep : source_color = vec3(0.40, 0.31, 0.10);
uniform vec3 lightc : source_color = vec3(1.0, 0.94, 0.72);
uniform vec3 own : source_color = vec3(1.0, 0.82, 0.24);
uniform float t = 0.0;
varying vec3 mp;
void vertex() { mp = VERTEX; }
void fragment() {
	vec3 n = normalize(cross(dFdx(VERTEX), dFdy(VERTEX)));
	NORMAL = n;
	float f = 1.0 - clamp(dot(n, VIEW), 0.0, 1.0);
	vec3 up = (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz;
	float u = dot(n, up) * 0.5 + 0.5;
	float swirl = 0.5 + 0.5 * sin(mp.y * 9.0 + sin(mp.x * 7.0 + t) * 1.6 - t * 1.7);
	vec3 c = mix(deep, own, smoothstep(0.15, 0.85, u));
	c = mix(c, lightc, smoothstep(0.62, 0.95, u) * 0.8);
	c += own * swirl * 0.28;
	float beat = 0.75 + 0.25 * sin(t * 2.2);
	ALBEDO = c * 0.55;
	EMISSION = c * 0.26 + lightc * pow(f, 2.5) * 0.45 + own * smoothstep(0.55, 0.0, length(mp)) * 0.34 * beat;
}
