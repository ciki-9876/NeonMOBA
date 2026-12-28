shader_type canvas_item;
// a pane of black glass over brushed metal: what lies behind it, blurred and tinted; a fine slanted weave; light from above; two corners
// marked in the accent; every few seconds a slanted band of light runs over it
uniform sampler2D screen_tex : hint_screen_texture, repeat_disable, filter_linear_mipmap;
uniform vec4 tint : source_color = vec4(0.07, 0.074, 0.09, 0.72);
uniform vec4 edge : source_color = vec4(0.22, 0.23, 0.24, 1.0);
uniform vec4 accent : source_color = vec4(1.0, 0.83, 0.0, 1.0);
uniform vec2 size = vec2(400.0, 500.0);
uniform float radius = 24.0;
uniform float blur = 3.0;
uniform float lean = 0.0;        // the left edge leans by so many pixels
uniform float marks = 1.0;       // the two bright corners
uniform float seed = 0.0;
void fragment() {
	vec2 p = UV * size;
	float cut = lean * (1.0 - UV.y);
	vec2 q = abs(p - vec2((size.x + cut) * 0.5, size.y * 0.5)) - vec2((size.x - cut) * 0.5, size.y * 0.5) + radius;
	float d = length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - radius;
	float a = smoothstep(0.8, -0.8, d);
	vec3 b = textureLod(screen_tex, SCREEN_UV, blur).rgb * 0.5 + textureLod(screen_tex, SCREEN_UV + vec2(0.006, 0.010), blur).rgb * 0.25 + textureLod(screen_tex, SCREEN_UV - vec2(0.006, 0.010), blur).rgb * 0.25;
	vec3 c = mix(b, tint.rgb, tint.a);
	float s = p.x + p.y;                                        // along the slant
	float weave = 0.5 + 0.5 * sin(s * 1.5708);
	c *= 0.93 + 0.10 * weave;
	c *= mix(1.22, 0.84, smoothstep(0.0, 1.0, UV.y));          // light from above
	c += edge.rgb * 0.16 * exp(-UV.y * size.y / 46.0);
	float band = fract(TIME * 0.16 + seed) * 3.2 - 0.6;
	float w = (p.x + p.y * 0.55) / (size.x + size.y * 0.55);
	c += edge.rgb * 0.34 * smoothstep(0.075, 0.0, abs(w - band)) * smoothstep(-1.0, -9.0, d) + edge.rgb * 0.22 * smoothstep(0.014, 0.0, abs(w - band - 0.115));
	float rim = smoothstep(-2.0, -0.5, d);
	c += edge.rgb * rim * mix(1.25, 0.25, UV.y);
	float corner = max(smoothstep(74.0, 40.0, length(p)), smoothstep(74.0, 40.0, length(size - p)));
	c = mix(c, accent.rgb, smoothstep(-3.2, -1.8, d) * corner * marks);
	COLOR = vec4(c, a);
}
