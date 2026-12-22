shader_type spatial;
render_mode specular_disabled, cull_back;
uniform vec3 base : source_color = vec3(0.40, 0.40, 0.62);
uniform vec3 base2 : source_color = vec3(0.48, 0.46, 0.70);
uniform vec3 seam : source_color = vec3(0.45, 0.42, 0.95);
uniform vec3 shade : source_color = vec3(0.60, 0.54, 0.84);
uniform vec3 ally : source_color = vec3(0.31, 0.85, 1.0);
uniform vec3 foe : source_color = vec3(1.0, 0.35, 0.42);
uniform float R = 12.5;
uniform float t = 0.0;
varying vec3 wp;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
vec4 hexg(vec2 p) {
	const vec2 s = vec2(1.0, 1.7320508);
	vec4 hc = floor(vec4(p, p - vec2(0.5, 1.0)) / s.xyxy) + 0.5;
	vec4 h = vec4(p - hc.xy * s, p - (hc.zw + 0.5) * s);
	vec4 r = dot(h.xy, h.xy) < dot(h.zw, h.zw) ? vec4(h.xy, hc.xy) : vec4(h.zw, hc.zw + 0.5);
	vec2 q = abs(r.xy);
	float d = 0.5 - max(dot(q, s * 0.5), q.x);
	return vec4(r.zw, d, 0.0);
}
void fragment() {
	vec2 p = wp.xz;
	float rr = length(p);
	vec4 h = hexg(p / 1.15);
	float n = hash(h.xy);
	vec3 c = mix(base, base2, n * 0.75 + 0.15);
	c *= 1.0 + 0.10 * step(0.86, n);
	float side = clamp(p.x / R, -1.0, 1.0);
	vec3 tint = side < 0.0 ? ally : foe;
	c = mix(c, tint * 0.55, 0.26 * smoothstep(0.25, 1.0, abs(side)));
	float px = fwidth(h.z) + 1e-4;
	float line = 1.0 - smoothstep(0.012, 0.012 + px * 1.5, h.z);
	c = mix(c, base * 0.55, line * 0.8);
	c = mix(c, c * 1.28, (1.0 - smoothstep(0.03, 0.075, h.z)) * (1.0 - line) * 0.45);
	vec3 e = vec3(0.0);
	float pulse = 0.5 + 0.5 * sin(t * 1.6 - rr * 0.9);
	e += seam * line * (0.05 + 0.22 * pulse * smoothstep(9.0, 2.5, rr));
	// centre rings and the half-way line
	float ringw = fwidth(rr) * 1.2 + 0.012;
	for (int i = 0; i < 2; i++) {
		float rad = i == 0 ? 4.6 : 11.7;
		float l = 1.0 - smoothstep(0.02, 0.02 + ringw, abs(rr - rad));
		e += mix(tint, seam, 0.35) * l * 0.55;
	}
	float ml = 1.0 - smoothstep(0.02, 0.02 + ringw, abs(p.x));
	e += seam * ml * 0.25 * step(4.6, rr) * step(rr, 11.7);
	// lit tiles near the edge
	float lit = step(0.93, hash(h.xy + 7.3)) * smoothstep(5.0, 9.0, rr) * smoothstep(0.02, 0.06, h.z);
	e += tint * lit * (0.10 + 0.10 * pulse);
	c *= mix(1.0, 0.72, smoothstep(6.0, R, rr));
	ALBEDO = c;
	EMISSION = e;
	ROUGHNESS = 1.0;
}
void light() {
	float nl = dot(NORMAL, LIGHT);
	if (LIGHT_IS_DIRECTIONAL) {
		float b = smoothstep(0.35, 0.65, ATTENUATION) * step(0.0, nl);
		DIFFUSE_LIGHT += mix(shade, vec3(1.0), b) * LIGHT_COLOR / PI;
	} else {
		DIFFUSE_LIGHT += clamp(nl, 0.0, 1.0) * ATTENUATION * LIGHT_COLOR / PI;
	}
}
