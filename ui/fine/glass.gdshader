shader_type canvas_item;
// a pane of dark glass: what lies behind it, blurred and tinted; round corners, a hair of light along the upper edge
uniform sampler2D screen_tex : hint_screen_texture, repeat_disable, filter_linear_mipmap;
uniform vec4 tint : source_color = vec4(0.055, 0.042, 0.15, 0.66);
uniform vec2 size = vec2(400.0, 500.0);
uniform vec4 edge : source_color = vec4(0.16, 0.13, 0.26, 1.0);
uniform float radius = 24.0;
uniform float blur = 3.0;
uniform float lean = 0.0;        // the left edge leans by so many pixels
void fragment() {
	vec2 p = UV * size;
	float cut = lean * (1.0 - UV.y);
	vec2 q = abs(p - vec2((size.x + cut) * 0.5, size.y * 0.5)) - vec2((size.x - cut) * 0.5, size.y * 0.5) + radius;
	float d = length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - radius;
	float a = smoothstep(0.8, -0.8, d);
	vec3 b = textureLod(screen_tex, SCREEN_UV, blur).rgb * 0.5 + textureLod(screen_tex, SCREEN_UV + vec2(0.006, 0.010), blur).rgb * 0.25 + textureLod(screen_tex, SCREEN_UV - vec2(0.006, 0.010), blur).rgb * 0.25;
	vec3 c = mix(b, tint.rgb, tint.a);
	c += edge.rgb * smoothstep(-2.2, -0.4, d) * smoothstep(0.55, 0.0, UV.y);
	COLOR = vec4(c, a);
}
