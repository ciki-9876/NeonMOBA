shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled;
// the wall behind the figures: a deep gradient, light from behind the middle, the sign of the club as a huge soft shape, rays that turn
uniform sampler2D sign_tex : filter_linear_mipmap, repeat_disable;
uniform sampler2D rays : filter_linear_mipmap, repeat_disable;
uniform vec3 deep : source_color = vec3(0.075, 0.06, 0.20);
uniform vec3 mid : source_color = vec3(0.24, 0.17, 0.50);
uniform vec3 hot : source_color = vec3(1.0, 0.48, 0.18);
uniform vec3 sign_hi : source_color = vec3(1.0, 0.5, 0.19);
uniform vec3 sign_lo : source_color = vec3(0.78, 0.25, 0.10);
uniform vec3 ray : source_color = vec3(1.0, 0.46, 0.15);
uniform float gain = 1.0;        // a light wall has to stand up to the film curve
uniform vec2 focus = vec2(0.466, 0.62);
uniform float sign_on = 1.0;
uniform float streak = 0.7;
uniform float sign_k = 0.86;
uniform float ray_on = 0.0;
uniform float power = 1.0;
uniform float t = 0.0;
uniform vec2 size = vec2(26.0, 13.0);
float h(vec2 p) { return fract(sin(dot(p, vec2(12.98, 78.23))) * 43758.5); }
void fragment() {
	vec2 q = (UV - focus) * size;               // metres from the light
	float r = length(q * vec2(0.72, 1.0));
	vec3 c = mix(mid, deep, smoothstep(0.0, 7.5, r));
	c = mix(c, deep * 0.72, smoothstep(0.62, 0.0, UV.y) * 0.65);
	c = mix(c, hot * 0.62 + mid * 0.25, exp(-r * r * 0.16) * 0.42 * power);
	if (ray_on > 0.0) {
		float a = t * 0.06; vec2 p = vec2(q.x * cos(a) - q.y * sin(a), q.x * sin(a) + q.y * cos(a)) / 17.0 + 0.5;
		c = mix(c, ray, texture(rays, p).a * 0.52 * ray_on * smoothstep(9.0, 1.0, r));
	}
	vec2 s = q / 3.5 + vec2(0.5, 0.52);
	s.x += sin(s.y * 7.0 + t * 0.9) * 0.010 * (1.0 - s.y);
	float f = texture(sign_tex, s).a * step(0.0, s.x) * step(s.x, 1.0) * step(0.0, s.y) * step(s.y, 1.0);
	c = mix(c, mix(sign_lo, sign_hi, smoothstep(0.1, 1.0, s.y)) / gain, f * sign_on * sign_k);
	// slanted bands of light drift over the wall, thin lines run in them
	float sl = (q.x + q.y * 0.55) * 0.30 - t * 0.055;
	float bd = smoothstep(0.55, 1.0, sin(sl * 6.2832) * 0.5 + 0.5) * smoothstep(11.0, 3.0, r);
	c = mix(c, c + hot * 0.16, bd * streak);
	float ln = smoothstep(0.985, 1.0, sin((q.x + q.y * 0.55) * 9.0 - t * 0.5));
	c += hot * ln * bd * 0.22 * streak;
	// a fine raster of dots, denser towards the edges: print, not computer
	vec2 g = UV * size * 4.2; g.x += step(1.0, mod(g.y, 2.0)) * 0.5; vec2 id = floor(g); vec2 w = fract(g) - 0.5;
	float dot_r = 0.34 * smoothstep(2.0, 9.0, r + (h(id) - 0.5) * 1.2);
	c += mid * 0.16 * smoothstep(dot_r, dot_r - 0.06, length(w));
	ALBEDO = c * gain;
}
