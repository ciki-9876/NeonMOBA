shader_type canvas_item;
// a slanted card of dark metal with a picture in it (禁选、对阵). All its states are drawn here, so that a card only changes numbers:
// hov under the mouse, sel chosen (a light runs round it), off taken out of play (grey, cut through), own belongs to a side, hit just decided.
// All numbers are linear light (the window works in HDR 2D): 0.02 is already a dark grey.
// The light on it follows the mouse: `mouse` is where it is, in pixels from the upper left corner of the card
uniform sampler2D tex : source_color, filter_linear_mipmap, repeat_disable;
uniform vec2 size = vec2(72.0, 92.0);
uniform float slant = 12.0;                       // the upper edge is moved this far to the right
uniform float radius = 7.0;
uniform vec4 pic = vec4(0.0, 0.0, 1.0, 1.0);      // where the picture lies: x, y, width, height in shares of the card
uniform float pic_on = 1.0;
uniform vec2 fade = vec2(-1.0, 0.0);              // the picture fades out between these shares of the width (x < y: towards the left; x > y: right)
uniform vec4 tint : source_color = vec4(0.6, 0.6, 0.7, 1.0);     // light behind the picture
uniform vec4 side : source_color = vec4(0.0);
uniform vec4 accent : source_color = vec4(1.0, 0.83, 0.0, 1.0);
uniform vec4 base : source_color = vec4(0.055, 0.058, 0.070, 0.96);
uniform float hov = 0.0;
uniform float sel = 0.0;
uniform float off = 0.0;
uniform float own = 0.0;
uniform float idle = 0.0;                         // cannot be chosen now: steps back
uniform float ghost = 0.0;                        // the picture is only an idea yet
uniform float hit = 0.0;
uniform float wait = 0.0;                         // this place is being filled now: stripes run through it
uniform float foot = 0.0;                         // a dark foot for words, share of the height
uniform vec2 mouse = vec2(-999.0);
uniform float t = 0.0;
float box(vec2 p, vec2 b, float r) { vec2 q = abs(p) - b + r; return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - r; }
void fragment() {
	vec2 p = UV * size;
	float k = slant / size.y;
	vec2 e = vec2(p.x - slant * (1.0 - UV.y), p.y);                         // straightened
	vec2 half_ = vec2((size.x - slant) * 0.5, size.y * 0.5);
	float d = box(e - half_, half_ - 1.0, radius) * mix(1.0, 1.0 / sqrt(1.0 + k * k), 0.8);
	float a = smoothstep(0.7, -0.7, d);
	vec2 u = e / vec2(size.x - slant, size.y);
	// metal: darker towards the foot, a slanted grain, the colour of the hero shines up behind him
	vec3 c = base.rgb * mix(1.15, 0.40, u.y);
	c *= 0.95 + 0.10 * (0.5 + 0.5 * sin((p.x + p.y) * 1.5708));
	c += tint.rgb * (0.022 + 0.16 * hov + 0.07 * sel + 0.03 * own) * exp(-pow(length((u - vec2(0.5, 0.62)) * vec2(1.0, 1.1)) * 1.9, 2.0)) * (1.0 - off);
	if (wait > 0.0) {
		float s = fract((p.x + p.y) / 26.0 - t * 0.9);
		c += accent.rgb * 0.030 * wait * smoothstep(0.48, 0.52, s) * smoothstep(1.0, 0.96, s);
	}
	vec2 w = (u - pic.xy) / pic.zw;
	float z = 1.0 + 0.07 * hov;
	w = (w - vec2(0.5, 0.8)) / z + vec2(0.5, 0.8);
	if (pic_on > 0.0 && w.x > 0.0 && w.y > 0.0 && w.x < 1.0 && w.y < 1.0) {
		vec4 o = texture(tex, w);
		float g = dot(o.rgb, vec3(0.3, 0.59, 0.11));
		o.rgb = mix(o.rgb, vec3(g) * 0.16, off * 0.94);
		o.rgb = mix(o.rgb, vec3(g) * tint.rgb * 0.8, idle * 0.30) * (1.0 - 0.58 * idle);
		if (ghost > 0.0) { o.rgb = mix(o.rgb, tint.rgb * (0.10 + 1.0 * g), 0.75 * ghost); o.a *= 1.0 - ghost * (0.35 + 0.25 * step(0.5, fract(p.y / 3.0 + t * 1.5))); }
		if (fade.x >= 0.0) o.a *= smoothstep(fade.x, fade.y, u.x);
		c = mix(c, o.rgb / 1.0, o.a);
	}
	if (foot > 0.0) c = mix(c, base.rgb * 0.45, 0.90 * smoothstep(1.0 - foot - 0.16, 1.0 - foot + 0.06, u.y));
	if (own > 0.0) { c = mix(c, side.rgb, own * 0.045); c = mix(c, side.rgb, own * 0.85 * smoothstep(-5.5, -4.5, p.y - size.y)); }
	// taken out: a cut from corner to corner, the halves a little apart
	float cut = abs((u.x - 0.5) * size.x + (u.y - 0.5) * size.y * 0.72 * 1.0) / 1.24;
	c = mix(c, vec3(0.90, 0.035, 0.055), off * smoothstep(2.6, 1.4, cut) * smoothstep(-3.0, -5.0, d));
	c = mix(c, vec3(0.0), off * 0.6 * smoothstep(5.0, 2.6, cut) * (1.0 - smoothstep(2.6, 1.4, cut)));
	// light: from above, a polish that follows the mouse
	c += vec3(0.016) * smoothstep(0.34, 0.0, u.y) * (1.0 - 0.6 * off);
	float ml = length(p - mouse);
	c += mix(vec3(1.0), tint.rgb, 0.4) * 0.055 * exp(-ml * ml / 5200.0) * (1.0 - off);
	// the rim: bright above, dark below, brighter near the mouse; a second, dark line inside
	float rim = smoothstep(-1.9, -0.9, d), in2 = smoothstep(-3.6, -2.6, d) * (1.0 - rim);
	vec3 rc = mix(vec3(0.22, 0.225, 0.26), vec3(0.030, 0.031, 0.038), smoothstep(0.0, 0.9, u.y));
	rc = mix(rc, side.rgb, own * 0.85);
	rc += vec3(0.75) * exp(-ml * ml / 3200.0) * (1.0 - off);
	rc = mix(rc, accent.rgb, max(hov * 0.85, sel));
	rc *= 1.0 - 0.45 * max(off, idle);
	c = mix(c, vec3(0.0015), in2 * 0.75);
	c = mix(c, rc, rim);
	if (sel > 0.0) {                                                         // two lights chase each other round the edge
		vec2 v = (e - half_) / half_; float an = atan(v.y, v.x) / 6.28318;
		float r1 = fract(an * 2.0 - t * 0.9);
		float edge = smoothstep(-6.0, -1.0, d);
		c += accent.rgb * edge * (0.25 + 1.3 * pow(r1, 5.0)) * sel;
		c += accent.rgb * 0.07 * sel * smoothstep(-26.0, 0.0, d);
	}
	float sw = (p.x + p.y * 0.6) / (size.x + size.y * 0.6);                  // decided: a white flash that leaves as a slanted band
	c = mix(c, vec3(1.0), hit * hit * 0.85);
	c += vec3(1.0, 0.95, 0.8) * smoothstep(0.22, 0.0, abs(sw - (1.0 - hit) * 1.4)) * step(0.001, hit) * 0.8;
	COLOR = vec4(c, a * mix(base.a, 1.0, 0.7));
}
