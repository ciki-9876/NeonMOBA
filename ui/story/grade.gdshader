shader_type canvas_item;
// the look of a scene: the past (cold, washed out, soft at the edges), a held moment, a flash
uniform sampler2D scr : hint_screen_texture, repeat_disable, filter_linear_mipmap;
uniform float past = 0.0;
uniform float held = 0.0;
uniform float flash = 0.0;
uniform float black = 0.0;
uniform float tt = 0.0;
float h(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233)) + tt) * 43758.5453); }
void fragment() {
	vec2 q = UV - 0.5;
	float r = length(q * vec2(1.0, 0.72)) * 1.55;
	float soft = max(past, held * 0.8) * smoothstep(0.42, 1.0, r) * 3.0;
	vec3 c = textureLod(scr, SCREEN_UV, soft).rgb;
	vec2 off = q * 0.006 * past;
	c.r = mix(c.r, textureLod(scr, SCREEN_UV + off, soft).r, past);
	c.b = mix(c.b, textureLod(scr, SCREEN_UV - off, soft).b, past);
	float g = dot(c, vec3(0.30, 0.59, 0.11));
	vec3 cold = mix(vec3(g), c, 0.16) * vec3(0.86, 0.98, 1.16) * 1.18 + vec3(0.020, 0.028, 0.050);
	c = mix(c, cold, past);
	c = mix(c, mix(vec3(g), c, 0.35) * 0.62, held);
	c *= 1.0 - smoothstep(0.45, 1.15, r) * (0.30 + 0.45 * past + 0.35 * held);
	c += (h(floor(FRAGCOORD.xy / 1.5)) - 0.5) * 0.055 * past;
	c = mix(c, vec3(0.92, 0.96, 1.0), flash);
	COLOR = vec4(c * (1.0 - black), 1.0);
}
