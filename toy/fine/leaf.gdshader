shader_type spatial;
render_mode specular_disabled, cull_disabled;
// bushes: dark at the root, bright at the tip, wind, and they part for whoever walks through
uniform vec3 root : source_color = vec3(0.09, 0.30, 0.30);
uniform vec3 mid : source_color = vec3(0.20, 0.62, 0.46);
uniform vec3 tip : source_color = vec3(0.66, 0.93, 0.52);
uniform float t = 0.0;
uniform vec3 who[6];
varying float hh;
varying float vv;
void vertex() {
	vec3 o = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	hh = clamp(VERTEX.y / 0.62, 0.0, 1.0);
	vv = fract(sin(dot(o.xz, vec2(12.9, 78.2))) * 43758.5);
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float k = hh * hh;
	float g = sin(t * 1.5 + o.x * 1.1 + o.z * 0.7) * 0.6 + sin(t * 2.7 + o.x * 2.3 - o.z * 1.7) * 0.4;
	w.xz += vec2(0.070, 0.030) * g * k;
	for (int i = 0; i < 6; i++) {
		vec2 d = o.xz - who[i].xy;
		float l = length(d);
		float p = smoothstep(0.85, 0.15, l) * who[i].z;
		w.xz += d / max(l, 0.05) * p * 0.42 * k;
		w.y -= p * 0.26 * k;
	}
	VERTEX = (inverse(MODEL_MATRIX) * vec4(w, 1.0)).xyz;
	NORMAL = normalize(mix(NORMAL, vec3(0.0, 1.0, 0.0), 0.55));
}
void fragment() {
	vec3 c = mix(root, mid, smoothstep(0.0, 0.62, hh));
	c = mix(c, tip, smoothstep(0.55, 1.0, hh) * (0.55 + 0.45 * vv));
	c *= 0.90 + 0.22 * vv;
	c *= 1.0 - 0.14 * smoothstep(0.06, 0.0, abs(UV.x - 0.5));
	if (!FRONT_FACING) NORMAL = -NORMAL;
	ALBEDO = c;
	EMISSION = tip * smoothstep(0.75, 1.0, hh) * 0.10;
	ROUGHNESS = 1.0;
}
void light() {
	float nl = dot(NORMAL, LIGHT) * 0.5 + 0.5;
	if (LIGHT_IS_DIRECTIONAL) {
		float b = smoothstep(0.35, 0.75, nl) * smoothstep(0.30, 0.70, ATTENUATION);
		DIFFUSE_LIGHT += mix(vec3(0.42, 0.48, 0.78), vec3(1.0), b) * LIGHT_COLOR / PI;
	} else {
		DIFFUSE_LIGHT += nl * ATTENUATION * LIGHT_COLOR / PI;
	}
}
