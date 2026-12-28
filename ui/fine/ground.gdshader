shader_type spatial;
render_mode specular_disabled, cull_back;
// a dark polished floor: the light of the wall lies on it, rings run round the middle, it fades into the dark in front
uniform vec3 deep : source_color = vec3(0.095, 0.078, 0.24);
uniform vec3 hot : source_color = vec3(1.0, 0.48, 0.18);
uniform vec3 shade : source_color = vec3(0.62, 0.58, 0.81);
uniform vec3 wave : source_color = vec3(1.0, 0.83, 0.0);
uniform float pulse = 9.0;         // seconds since something hit the stage: a ring runs outwards from the spot
uniform float lit = 1.0;          // 1 = light lies on a dark floor, 0 = a light floor only takes a tint
uniform vec2 spot = vec2(0.0, 0.0);
uniform float spot_r = 1.2;
uniform float power = 1.0;
uniform float t = 0.0;
varying vec3 wp;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	float r = length(wp.xz * vec2(1.0, 1.25));
	vec3 c = deep * (1.0 + 0.7 * smoothstep(7.0, 0.0, r));
	vec3 e = hot * exp(-pow(wp.x * 0.28, 2.0)) * smoothstep(3.0, -5.0, wp.z) * 0.24 * power;       // the glow of the wall, mirrored
	float ring = smoothstep(0.030, 0.012, abs(r - 3.6)) + smoothstep(0.020, 0.008, abs(r - 3.85)) * 0.6 + smoothstep(0.022, 0.010, abs(r - 6.2)) * 0.5;
	e += mix(hot, vec3(1.0), 0.2) * ring * 0.22 * power;
	float d = length(wp.xz - spot);
	e += mix(hot, vec3(1.0, 0.9, 0.8), 0.5) * smoothstep(spot_r * 1.6, spot_r * 0.2, d) * 0.26;
	if (pulse < 0.9) { float rr = 0.4 + 5.2 * (1.0 - pow(1.0 - pulse / 0.9, 2.5)); e += wave * smoothstep(0.34, 0.0, abs(d - rr)) * pow(1.0 - pulse / 0.9, 1.5) * 1.3; }
	ALBEDO = mix(mix(c, hot, clamp(dot(e, vec3(0.6)), 0.0, 0.5)), c, lit); EMISSION = e * lit; ROUGHNESS = 1.0;
}
void light() {
	float nl = dot(NORMAL, LIGHT);
	if (LIGHT_IS_DIRECTIONAL) DIFFUSE_LIGHT += mix(shade, vec3(1.0), smoothstep(0.2, 0.8, ATTENUATION) * step(0.0, nl)) * LIGHT_COLOR / PI;
	else DIFFUSE_LIGHT += clamp(nl, 0.0, 1.0) * ATTENUATION * LIGHT_COLOR / PI;
}
