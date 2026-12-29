shader_type spatial;
render_mode unshaded, depth_draw_never, depth_test_inverted, shadows_disabled;
stencil_mode read, compare_not_equal, 1;
// where a hero stands behind something (a pillar, a loudspeaker, a lighthouse) his shape shows through in the colour of his side:
// strong at the edge, faint inside. Not through what is close to him, like the shields that go round him
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest, repeat_disable;
instance uniform float flash = 0.0;
instance uniform vec4 side : source_color = vec4(0.0);
instance uniform float dim = 0.0;
instance uniform float melt = 0.0;
void fragment() {
	if (melt > 0.02) discard;
	vec4 v = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, texture(depth_tex, SCREEN_UV).r, 1.0);
	float gap = v.z / v.w - VERTEX.z;
	float f = 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	ALBEDO = side.rgb;
	ALPHA = smoothstep(0.70, 1.15, gap) * (0.30 + 0.60 * smoothstep(0.35, 0.75, f));
}
