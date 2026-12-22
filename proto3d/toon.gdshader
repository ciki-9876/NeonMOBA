shader_type spatial;
render_mode specular_disabled, cull_back;
uniform vec3 base : source_color = vec3(0.8);
uniform vec3 shade : source_color = vec3(0.42, 0.36, 0.66);
uniform vec3 emit_col : source_color = vec3(1.0);
uniform float emit = 0.0;
uniform vec3 rim_col : source_color = vec3(0.55, 0.8, 1.0);
uniform float rim = 0.35;
uniform float gloss = 0.0;
uniform float flat_n = 0.0;
instance uniform float flash = 0.0;
uniform float alpha = 1.0;

void fragment() {
	if (flat_n > 0.5) {
		NORMAL = normalize(cross(dFdx(VERTEX), dFdy(VERTEX)));
	}
	ALBEDO = mix(base, vec3(1.0), flash * 0.7);
	float f = 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float r = smoothstep(0.62, 0.74, f) * rim;
	EMISSION = emit_col * emit + rim_col * r * (0.35 + 0.65 * clamp(NORMAL.y * 0.5 + 0.5, 0.0, 1.0)) + vec3(flash * 0.8);
	ROUGHNESS = 1.0;
	METALLIC = 0.0;
}

void light() {
	float nl = dot(NORMAL, LIGHT);
	if (LIGHT_IS_DIRECTIONAL) {
		float b = smoothstep(0.0, 0.09, nl) * smoothstep(0.35, 0.65, ATTENUATION);
		vec3 c = mix(shade, vec3(1.0), b);
		c += vec3(0.16) * smoothstep(0.66, 0.72, nl) * b;
		vec3 h = normalize(LIGHT + VIEW);
		c += vec3(gloss) * smoothstep(0.955, 0.97, dot(NORMAL, h)) * b;
		DIFFUSE_LIGHT += c * LIGHT_COLOR / PI;
	} else {
		float b = smoothstep(0.0, 0.25, nl);
		DIFFUSE_LIGHT += b * ATTENUATION * LIGHT_COLOR / PI;
	}
}
