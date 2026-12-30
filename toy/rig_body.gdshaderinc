// heroes made with tools/hero3d: painted colour, a mask (r = gloss, g = glow), soft two-step light, metal shine, rim in the colour of the side
uniform sampler2D tex : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D mask : filter_linear_mipmap;
uniform vec3 shade : source_color = vec3(0.50, 0.42, 0.80);
uniform float glow = 1.6;
uniform float shine = 1.0;           // how much of the gloss counts (in the cafe the things around are matt)
uniform float bright = 0.78;          // paint keeps its own value under the lamp instead of burning out
uniform vec3 far : source_color = vec3(0.045, 0.04, 0.10);     // what a figure fades into when it steps back (dim)
uniform vec3 kit : source_color = vec3(1.0, 0.18, 0.03);
uniform float stone = 0.0;                  // 1 = what is violet or blue in the paint turns into neutral grey (things that stand in the arena)
uniform float kit_on = 0.0;                 // the orange of the club uniform becomes the accent of the colour scheme
uniform float zones = 0.0;                  // 1 = folk: the blue of the mask says cloth, hair, skin; each times its factor
uniform vec3 to_skin = vec3(1.0);
uniform vec3 to_hair = vec3(1.0);
uniform vec3 to_cloth = vec3(1.0);
instance uniform vec4 room : instance_index(8) = vec4(1.0);     // the light of the place he stands in (the cafe), a = how much of it counts
instance uniform float flash = 0.0;
instance uniform vec4 side : source_color = vec4(0.0);
instance uniform float dim = 0.0;           // steps back into the dark (the pages, ui/fine)
instance uniform float melt = 0.0;          // 0 whole .. 1 gone (after a knock-out)
varying vec3 mp;
#ifdef THING
// a thing of a skill (fx3d.gd) makes room: what stands between the camera and a hero turns into a grid one looks through
uniform sampler2D men : filter_nearest, repeat_disable, hint_default_black;      // x, y, z of every hero, w = 1 when he is there
instance uniform float worn = 0.0;                                               // 1 = belongs on a hero (a shield round him): stays solid
varying float give;
void vertex() {
	mp = VERTEX;
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz, d = w - CAMERA_POSITION_WORLD;
	float far_w = length(d); d /= far_w; give = 0.0;
	if (worn < 0.5) for (int i = 0; i < 8; i++) {
		vec4 m = texelFetch(men, ivec2(i, 0), 0);
		if (m.w > 0.5) {
			vec3 c = m.xyz + vec3(0.0, clamp(w.y, 0.35, 1.25), 0.0) - CAMERA_POSITION_WORLD;
			float s = dot(c, d);
			give = max(give, (1.0 - smoothstep(0.42, 0.90, length(c - d * s))) * smoothstep(0.05, 0.45, s - far_w));
		}
	}
}
#else
void vertex() { mp = VERTEX; }
#endif
vec3 dress(vec3 c) {
	vec3 s = pow(c, vec3(0.4545)); float hi = max(s.r, max(s.g, s.b)), lo = min(s.r, min(s.g, s.b)), d = hi - lo;
	float hue = d < 0.001 || s.r < hi ? 9.0 : (s.g - s.b) / d;                                   // 0 red .. 1 yellow
	float k = smoothstep(0.02, 0.10, hue) * smoothstep(0.62, 0.52, hue) * smoothstep(0.66, 0.76, d / max(hi, 0.001)) * kit_on;
	float w = dot(c, vec3(0.30, 0.59, 0.11)) / 0.36;                                              // keeps the painted light and shade
	return mix(c, kit * clamp(w, 0.0, 1.25), k);
}
float h3(vec3 p) { return fract(sin(dot(floor(p), vec3(127.1, 311.7, 74.7))) * 43758.5453); }
varying float gl;
void fragment() {
#ifdef FRONT
	ALPHA = 1.0;
#endif
#ifdef THING
	if (give > 0.01 && fract(52.9829189 * fract(dot(floor(FRAGCOORD.xy), vec2(0.06711056, 0.00583715)))) < give * 0.92) discard;
#endif
	vec3 c = dress(texture(tex, UV).rgb) * bright;
	vec3 m = texture(mask, UV).rgb;
	m.r *= shine;
	if (zones > 0.5) c = min(c * (m.b > 0.82 ? to_skin : m.b > 0.5 ? to_hair : m.b > 0.2 ? to_cloth : vec3(1.0)), vec3(1.0));
	if (stone > 0.0) { float g = dot(c, vec3(0.30, 0.55, 0.15)); c = mix(c, g * vec3(1.02, 1.0, 0.96), stone * smoothstep(-0.02, 0.05, c.b - min(c.r, c.g))); }
	float f = 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	vec3 up = (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz;
	float sky = clamp(dot(NORMAL, up) * 0.5 + 0.5, 0.0, 1.0);
	ALBEDO = mix(c, vec3(1.0), flash * 0.75);
	vec3 e = c * m.g * glow;
	e += mix(vec3(0.75, 0.80, 1.0), side.rgb, side.a) * smoothstep(0.66, 0.90, f) * (0.04 + 0.20 * sky);
	// a painted reflection for metal: bright sky, dark band at the horizon
	vec3 r = reflect(-VIEW, NORMAL);
	float ry = dot(r, up);
	float band = smoothstep(0.10, 0.30, ry) * 0.55 - smoothstep(-0.05, -0.30, ry) * 0.12 + smoothstep(0.80, 0.92, ry) * 0.5;
	e += c * m.r * max(band, 0.0) * 0.34;
	ALBEDO *= 1.0 - m.r * 0.16;
	if (melt > 0.0) {
		float n = h3(mp * 26.0) * 0.6 + h3(mp * 9.0) * 0.4;
		float d = n - melt * 1.15 + (mp.y * 0.12);
		if (d < 0.0) discard;
		e += mix(vec3(1.0), side.rgb, 0.7) * (1.0 - smoothstep(0.0, 0.12, d)) * 2.0;
	}
	ALBEDO *= (1.0 - dim) * room.rgb;
	EMISSION = (e * mix(vec3(1.0), room.rgb, 0.8) + vec3(flash * 0.85)) * (1.0 - dim) + far * dim;
	gl = m.r;
	ROUGHNESS = 1.0;
}
void light() {
	float nl = dot(NORMAL, LIGHT);
	if (LIGHT_IS_DIRECTIONAL) {
		float s = smoothstep(0.35, 0.65, ATTENUATION);
		float b = smoothstep(-0.06, 0.22, nl) * s;
		vec3 c = mix(shade, vec3(1.0), b);
		c += vec3(0.08) * smoothstep(0.45, 0.95, nl) * b;
		vec3 h = normalize(LIGHT + VIEW);
		float sp = dot(NORMAL, h);
		c += vec3(0.90) * gl * smoothstep(0.945, 0.985, sp) * b;
		DIFFUSE_LIGHT += c * LIGHT_COLOR / PI;
	} else {
		DIFFUSE_LIGHT += smoothstep(-0.1, 0.5, nl) * ATTENUATION * LIGHT_COLOR / PI;
	}
}
