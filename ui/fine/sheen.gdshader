shader_type canvas_item;
// lies on a main button (ui/fine/feel.gd): light from above, a darker foot, slanted stripes that wake up under the mouse, a band of light that
// runs over it now and then, a white flash when it is pressed
uniform vec2 size = vec2(120.0, 40.0);
uniform float radius = 12.0;
uniform float hover = 0.0;
uniform float hit = 0.0;
uniform float every = 3.4;
uniform float seed = 0.0;
void fragment() {
	vec2 p = UV * size;
	vec2 q = abs(p - size * 0.5) - size * 0.5 + radius;
	float d = length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - radius;
	float a = smoothstep(0.6, -0.6, d);
	float up = smoothstep(0.55, 0.0, UV.y), foot = smoothstep(0.62, 1.0, UV.y);
	vec4 c = vec4(1.0, 1.0, 1.0, 0.26 * up);
	c = mix(c, vec4(0.0, 0.0, 0.0, 0.16), foot * (1.0 - up));
	float s = fract((p.x + p.y) / 22.0 - TIME * 1.1);
	float st = smoothstep(0.46, 0.50, s) * smoothstep(1.0, 0.96, s) * smoothstep(0.30, 1.0, UV.x);
	c = mix(c, vec4(0.0, 0.0, 0.0, 0.10), st * hover);
	float run = fract(TIME / every + seed) * every / 0.7;                     // 0.7 s of light, then a pause
	float w = (p.x + p.y * 0.6) / (size.x + size.y * 0.6);
	float l = smoothstep(0.13, 0.0, abs(w - run * 1.3 + 0.15)) * step(run, 1.0);
	c = mix(c, vec4(1.0), l * 0.15);                                          // the words lie under it and must stay readable
	c = mix(c, vec4(1.0), hit * 0.85);
	COLOR = vec4(c.rgb, c.a * a);
}
