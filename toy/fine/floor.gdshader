shader_type spatial;
render_mode specular_disabled, cull_back;
// the painted ground (tools/hero3d/floor.py): soft two-tone light, neon that runs outwards, slow patches of light from the roof
uniform sampler2D tex : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D neon : filter_linear_mipmap;
uniform float ext = 13.0;
uniform float ratio = 1.0;      // height : width of the picture (the long maps are rectangles)
uniform vec3 shade : source_color = vec3(0.50, 0.51, 0.58);
uniform vec3 ally : source_color = vec3(0.31, 0.78, 1.0);
uniform vec3 foe : source_color = vec3(1.0, 0.36, 0.46);
uniform vec3 mid : source_color = vec3(0.86, 0.80, 0.62);
uniform float bright = 0.46;
uniform float t = 0.0;
varying vec3 wp;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec2 uv = wp.xz / (2.0 * ext * vec2(1.0, ratio)) + 0.5;
	vec3 c = texture(tex, uv).rgb * bright;
	float n = texture(neon, uv).r;
	float r = length(wp.xz);
	float run = 0.45 + 0.55 * pow(0.5 + 0.5 * sin(r * 1.5 - t * 2.4), 3.0);
	vec3 nc = mix(mid, wp.x < 0.0 ? ally : foe, smoothstep(3.0, 7.0, abs(wp.x)));
	// two wide beams wander over the court
	vec2 a = vec2(sin(t * 0.17) * 7.0, cos(t * 0.13) * 5.0);
	vec2 b = vec2(cos(t * 0.11 + 2.0) * 7.5, sin(t * 0.19 + 1.0) * 5.5);
	float beam = smoothstep(3.4, 1.2, length(wp.xz - a)) + smoothstep(3.0, 1.0, length(wp.xz - b));
	ALBEDO = c * (1.0 + 0.05 * beam);
	EMISSION = nc * n * (0.20 + 0.32 * run);
	ROUGHNESS = 1.0;
}
void light() {
	float nl = dot(NORMAL, LIGHT);
	if (LIGHT_IS_DIRECTIONAL) {
		float b = smoothstep(0.30, 0.70, ATTENUATION) * step(0.0, nl);
		DIFFUSE_LIGHT += mix(shade, vec3(1.0), b) * LIGHT_COLOR / PI;
	} else {
		DIFFUSE_LIGHT += clamp(nl, 0.0, 1.0) * ATTENUATION * LIGHT_COLOR / PI;
	}
}
