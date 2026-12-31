shader_type spatial;
render_mode specular_disabled, cull_back;
// a shallow basin: stops whoever walks, not shots. Dark water with bright ripples; pale foam along the edge
uniform vec2 half_size = vec2(1.3, 0.7);
uniform float t = 0.0;
varying vec3 lp;
varying vec3 wp;
void vertex() { lp = VERTEX; wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
float wave(vec2 p) {
	p += 0.35 * vec2(sin(p.y * 2.3 + t * 0.7), cos(p.x * 2.1 - t * 0.6));
	return sin(p.x * 3.4 + t * 0.9) * sin(p.y * 4.1 - t * 0.7);
}
void fragment() {
	vec2 e = half_size - abs(lp.xz);
	float edge = min(e.x, e.y);
	float w = wave(wp.xz) * 0.6 + wave(wp.zx * 1.7 + 3.0) * 0.4;
	float line = smoothstep(0.05, 0.0, abs(w - 0.18));
	vec3 c = mix(vec3(0.030, 0.105, 0.150), vec3(0.045, 0.190, 0.250), smoothstep(-0.8, 0.9, w));
	c = mix(c, vec3(0.30, 0.62, 0.68), line * 0.42);
	c = mix(c, vec3(0.52, 0.78, 0.80), smoothstep(0.10 + 0.03 * w, 0.03, edge) * 0.75);
	ALBEDO = c;
	EMISSION = c * 0.35;
	ROUGHNESS = 1.0;
}
