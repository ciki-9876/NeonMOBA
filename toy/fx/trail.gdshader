shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled;
// the ribbon behind a blade. UV.x = age 0..1, UV.y = 1 at the tip
uniform vec4 c0 : source_color = vec4(1.0);
uniform vec4 c1 : source_color = vec4(1.0, 0.2, 0.3, 1.0);
uniform sampler2D noise : repeat_enable;
void fragment() {
	float age = UV.x;
	float edge = smoothstep(0.80, 0.98, UV.y);
	float body = pow(UV.y, 1.6);
	float fade = 1.0 - smoothstep(0.35, 1.0, age);
	float streak = 0.75 + 0.25 * sin(UV.y * 46.0 + age * 5.0);
	ALBEDO = mix(c1.rgb, c0.rgb, edge * (1.0 - age)) * (1.0 + 0.9 * edge * (1.0 - age));
	ALPHA = clamp((body * 0.62 * streak + edge * 0.6) * fade, 0.0, 1.0);
}
