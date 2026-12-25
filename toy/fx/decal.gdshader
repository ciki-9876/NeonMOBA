shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
#include "lib.gdshaderinc"
// everything an effect leaves on the ground. t = seconds since it began, k = 0..1 of its life, grow = seconds until it has its full size
uniform int kind = 0;
uniform float t = 0.0;
uniform float k = 0.0;
uniform float grow = 0.22;
uniform float rad = 2.0;       // world radius (lanes: length)
uniform float wid = 1.0;       // lanes: world width
uniform float seed = 0.0;
uniform float n = 6.0;
uniform float spin = 0.3;
uniform float pw = 1.0;
uniform vec3 c0 : source_color = vec3(1.0);
uniform vec3 c1 : source_color = vec3(1.0, 0.6, 0.2);
uniform vec3 c2 : source_color = vec3(0.9, 0.3, 0.1);
uniform vec3 c3 : source_color = vec3(0.2, 0.1, 0.3);
uniform vec4 side : source_color = vec4(1.0, 1.0, 1.0, 0.0);   // a thin line on the real edge, in the colour of the team
mat2 rot(float a) { float c = cos(a), s = sin(a); return mat2(vec2(c, s), vec2(-s, c)); }
float ln(float d, float w, float px) { return smoothstep(w + px, w, abs(d)); }
void fragment() {
	vec2 p = (UV - 0.5) * 2.0;
	float r = length(p);
	float a = atan(p.y, p.x);
	float px = max(fwidth(r) * 1.2, 0.0008);
	vec2 cs = r > 0.0001 ? p / r : vec2(1.0, 0.0);
	vec2 wp = p * rad;                       // world units: the grain of the noise is the same for small and large effects
	float al = 0.0;
	vec3 c = c1;
	float g = eo(t / grow);
	float gone = smoothstep(0.45, 1.0, k);
	float dis = fb(wp * 3.1 + seed * 9.0);    // things dissolve in pieces instead of turning transparent
	float cut = smoothstep(gone * 1.15 - 0.12, gone * 1.15, dis + 0.0001);
	if (kind == 0) {              // shock front: a broken, tapering ring
		float st = n2(cs * 5.0 + 3.0 + seed) * 0.6 + n2(cs * 13.0 + seed) * 0.4;
		float R = g;
		float th = mix(0.30, 0.03, clamp(t / (grow * 1.2), 0.0, 1.0)) * (0.35 + 1.0 * st) * min(1.0, 1.6 / sqrt(rad));
		float fr = smoothstep(R + px, R - px, r) * smoothstep(R - th - 0.03, R - th + 0.02, r) * (1.0 - smoothstep(grow * 1.1, grow * 1.9, t)) * smoothstep(0.0, 0.25, R);
		c = mix(c1 * 1.7, c0 * 2.1, smoothstep(R - th * 0.55, R - th * 0.1, r));
		al = fr;
		float ray = smoothstep(0.55, 0.75, n2(cs * 17.0 + seed * 3.0)) * smoothstep(R, R - 0.02, r) * smoothstep(R - 0.75, R, r) * (1.0 - smoothstep(grow * 0.5, grow * 1.5, t));
		c = mix(c1 * 1.5, c, fr);
		al = max(al, ray * 0.55);
	} else if (kind == 1) {       // scorch: jagged edge, embers inside that die out
		float st = n2(cs * 5.0 + 3.0 + seed) * 0.6 + n2(cs * 13.0) * 0.4;
		float e = (0.62 + 0.36 * st) * g;
		float b = smoothstep(e, e - 0.05, r);
		float nn = fb(wp * 2.6 + seed);
		float em = smoothstep(0.54, 0.62, nn - r * 0.16 + 0.10 - clamp(t - 0.2, 0.0, 1.0) * 0.40);
		c = mix(c3 * 0.55, mix(c2, c1, em) * 2.0, em * (1.0 - smoothstep(0.35, 0.95, k)));
		al = b * 0.78 * cut;
	} else if (kind == 2) {       // cracks running out from the middle, light in them at first
		float rr = g * 1.05;
		vec2 q = wp * 1.25 + seed * 3.0;
		float d = min(crackd(q), crackd(q * 0.55 + 9.0) * 1.4);
		float w = mix(0.095, 0.02, smoothstep(0.0, 1.0, r)) * pw;
		float m = smoothstep(rr, rr - 0.15, r + (n2(cs * 6.0 + seed) - 0.5) * 0.4) * smoothstep(1.0, 0.9, r);
		float cr = smoothstep(w, w * 0.55, d) * m;
		float hot = 1.0 - smoothstep(0.10, 0.75, k);
		c = mix(c3 * 0.35, mix(c2 * 1.4, c0 * 2.0, smoothstep(w * 0.6, 0.0, d)), hot * smoothstep(1.1, 0.2, r));
		al = max(cr * 0.95, smoothstep(w * 3.2, w, d) * m * 0.30 * hot) * cut;
		c = mix(c, c1 * 1.3, (1.0 - cr) * hot);
	} else if (kind == 3) {       // spiral, turning inwards
		float s = r * (3.2 + rad * 0.4) + a / 6.2831853 * floor(n) + t * spin * 6.0;
		float arm = fract(s + (fb(wp * 1.6 + seed) - 0.5) * 0.5);
		float b = smoothstep(0.0, 0.10, arm) * smoothstep(0.62, 0.30, arm);
		float env = smoothstep(g, g - 0.06, r);
		float foam = smoothstep(0.30, 0.42, arm) * smoothstep(0.62, 0.50, arm);
		c = mix(c2 * 0.9, c1 * 1.35, b);
		c = mix(c, c0 * 1.7, foam * smoothstep(0.2, 0.6, r));
		c = mix(c, c3 * 0.35, smoothstep(0.34, 0.05, r));
		al = env * (0.42 + 0.48 * b + 0.3 * smoothstep(0.35, 0.05, r)) * cut;
	} else if (kind == 4) {       // drawn circle: rings, a star, ticks
		float s = mix(0.6, 1.0, g);
		vec2 q = rot(t * spin) * p / s; float rq = length(q); float aq = atan(q.y, q.x);
		float w = 0.024 / rad;
		float m = ln(rq - 0.965, w * 1.5, px) + ln(rq - 0.86, w, px) + ln(rq - 0.42, w, px) * 0.8;
		float nn = floor(n);
		float sg = 6.2831853 / nn;
		float am = abs(mod(aq + sg * 0.5, sg) - sg * 0.5);
		vec2 v = rq * vec2(cos(am), sin(am));                     // folded: one spike of the star
		vec2 A = vec2(0.86, 0.0), B = 0.42 * vec2(cos(sg * 0.5), sin(sg * 0.5));
		vec2 ab = B - A; float h = clamp(dot(v - A, ab) / dot(ab, ab), 0.0, 1.0);
		m += ln(length(v - A - ab * h), w * 1.2, px);
		vec2 q2 = rot(-t * spin * 2.2) * p / s; float a2 = atan(q2.y, q2.x);
		m += step(0.5, fract(a2 / 6.2831853 * nn * 6.0)) * smoothstep(0.945 + px, 0.945, rq) * smoothstep(0.885 - px, 0.885, rq) * 0.8;
		al = clamp(m, 0.0, 1.0) * cut + smoothstep(1.0, 0.98, rq) * 0.10 * (1.0 - gone);
		c = mix(c1 * 1.5, c0 * 2.1, clamp(m, 0.0, 1.0) * (1.0 - smoothstep(0.05, 0.30, t)));
	} else if (kind == 5) {       // frost: a snow crystal, rime on the rest
		float sg = 6.2831853 / 6.0;
		float am = abs(mod(a + sg * 0.5, sg) - sg * 0.5);
		vec2 v = r * vec2(cos(am), sin(am));
		float w = 0.045 / sqrt(rad);
		float m = smoothstep(w, w * 0.6, v.y) * step(v.x, 0.95 * g);
		for (int i = 1; i < 5; i++) { float x0 = 0.20 * float(i); vec2 d = v - vec2(x0, 0.0); float u = clamp(dot(d, vec2(0.62, 0.785)), 0.0, 0.24 - 0.03 * float(i)); m = max(m, smoothstep(w * 0.8, w * 0.45, length(d - u * vec2(0.62, 0.785))) * step(v.x, g)); }
		float rim = fb(wp * 4.0 + seed);
		float e = g * (0.80 + 0.2 * n2(cs * 9.0 + seed));
		float ic = smoothstep(e, e - 0.10, r);
		float ck = smoothstep(0.045, 0.02, crackd(wp * 1.7 + seed));
		c = mix(c2 * 0.95, c1 * 1.25, smoothstep(0.35, 0.7, rim));
		c = mix(c, c0 * 1.6, max(m, ck * 0.7));
		al = ic * (0.40 + 0.28 * rim + 0.5 * max(m, ck * 0.6) + 0.4 * smoothstep(e - 0.16, e, r)) * cut;
	} else if (kind == 6) {       // water: rings running out, foam on them
		float wv = fract(r * (1.4 + rad * 0.55) - t * 1.9 + (fb(wp * 1.8 + seed) - 0.5) * 0.35);
		float b = smoothstep(0.52, 0.72, wv) * smoothstep(1.0, 0.90, wv);
		float R = g; float st = n2(cs * 8.0 + seed);
		float fw = 0.42 / rad; float fr = smoothstep(R + px, R - px, r) * smoothstep(R - fw - 0.6 * fw * st, R - fw * 0.3, r) * (1.0 - smoothstep(0.35, 0.75, k));
		float ca = smoothstep(0.07, 0.02, crackd(wp * (rad > 4.0 ? 0.9 : 1.7) + vec2(t * 0.4, seed))) * smoothstep(0.42, 0.60, fb(wp * 0.8 + seed));
		c = mix(c2 * 0.9, c1 * 1.2, b);
		c = mix(c, c0 * 1.7, max(fr, ca * 0.6));
		al = max(smoothstep(R, R - 0.02, r) * (0.26 + 0.34 * b + 0.25 * ca) * cut * (rad > 4.0 ? 0.35 + 0.65 * smoothstep(0.25, 0.9, r) : 1.0), fr);
	} else if (kind == 7) {       // sun: wedges of light around a disc
		float w = fract((a + t * spin + seed) / 6.2831853 * floor(n));
		float sh = abs(w - 0.5) * 2.0;
		float len = 0.62 + 0.36 * step(0.5, fract((a + t * spin + seed) / 6.2831853 * floor(n) * 0.5));
		float ry = smoothstep(0.62, 0.50, sh + r * 0.35) * smoothstep(len * g, len * g - 0.12, r) * step(0.24, r);
		float di = smoothstep(0.225 * g + px, 0.225 * g, r);
		float ri = ln(r - 0.97 * g, 0.03 / rad, px);
		c = mix(c1 * 1.5, c0 * 1.9, smoothstep(0.75, 0.2, r));
		al = max(max(ry * 0.72, di * 0.85), ri) * cut;
	} else if (kind == 8) {       // sound: thin rings with a wobble, running out
		float wob = sin(a * floor(n) + t * 9.0) * 0.012 + sin(a * floor(n) * 2.0 - t * 13.0) * 0.006;
		float s = (r + wob) * (2.2 + rad * 0.5) - t * 3.2;
		float b = ln(fract(s) - 0.5, 0.075, px * (2.2 + rad * 0.5));
		float fad = smoothstep(g, g - 0.05, r) * smoothstep(0.04, 0.2, r);
		c = mix(c1 * 1.5, c0 * 1.9, step(0.5, fract(floor(s) * 0.5)));
		al = max(b * 0.85, 0.12) * fad * cut;
	} else if (kind == 9) {       // chevrons rushing out from the middle
		float sg = 6.2831853 / floor(n);
		float am = mod(a + sg * 0.5, sg) - sg * 0.5;
		float x = r * cos(am) * rad, y = abs(r * sin(am) * rad);
		float s = fract((x + y * 0.8) * 0.75 - t * 3.0);
		float b = smoothstep(0.40, 0.46, s) * smoothstep(0.86, 0.80, s) * step(y, 0.42 + 0.10 * x / rad);
		c = mix(c1 * 1.5, c0 * 1.9, smoothstep(0.6, 0.86, s));
		al = b * smoothstep(g, g - 0.05, r) * smoothstep(0.08, 0.25, r) * smoothstep(1.0, 0.8, r) * cut;
	} else if (kind == 10) {      // hexagons lighting up outwards
		vec2 q = wp * 1.55; vec2 s = vec2(1.0, 1.7320508); vec2 h1 = mod(q, s) - s * 0.5, h2 = mod(q - s * 0.5, s) - s * 0.5;
		vec2 gv = dot(h1, h1) < dot(h2, h2) ? h1 : h2; vec2 id = q - gv; vec2 av = abs(gv);
		float hd = max(dot(av, normalize(s)), av.x);
		float cell = length(id / 1.55) / rad;
		float on = smoothstep(g + 0.02, g - 0.04, cell) * smoothstep(1.0, 0.92, cell);
		float wave = smoothstep(0.28, 0.0, abs(cell - fract(t * 1.1) * 1.2));
		float e = smoothstep(0.43, 0.47, hd);
		c = mix(c1 * 1.2, c0 * 1.9, e * max(wave, 1.0 - smoothstep(0.0, 0.3, k)));
		al = on * (e * 0.80 + 0.14 + 0.22 * wave * h21(id)) * cut * smoothstep(0.52, 0.49, hd);
	} else if (kind == 11) {      // burning ground
		float w1 = fb(wp * 1.5 + vec2(seed, -t * 0.7)); float w2 = fb(wp * 3.4 + vec2(t * 0.5, seed - t * 1.1));
		float e = g * (0.90 + 0.10 * n2(cs * 7.0 + t * 1.3));
		float m = smoothstep(e, e - 0.10, r);
		float heat = w1 * 0.65 + w2 * 0.45 + smoothstep(0.55, 0.98, r) * 0.24 - 0.10 - gone * 0.55;
		c = heat > 0.74 ? c0 * 1.9 : heat > 0.60 ? c1 * 1.6 : heat > 0.47 ? c2 * 1.3 : c3 * 0.45;
		al = m * (heat > 0.47 ? 0.92 : 0.60) * (1.0 - smoothstep(0.86, 1.0, k));
	} else if (kind == 12) {      // field lines of a magnet
		vec2 q = rot(t * spin) * p; float rq = length(q); float th = atan(q.y, q.x);
		float L = rq / max(abs(cos(th)) + 0.02, 0.02) * (3.0 + rad * 0.5);
		float b = ln(fract(L - t * 1.1) - 0.5, 0.055, fwidth(L));
		float dash = step(0.35, fract(th * 5.0 + t * 2.0));
		float env = smoothstep(g, g - 0.04, r);
		float line = b * smoothstep(8.0, 4.0, L);
		c = mix(c2 * 1.1, mix(c1 * 1.4, c0 * 1.9, dash), line);
		al = env * (line * (0.35 + 0.40 * dash) + 0.20 + 0.18 * smoothstep(0.6, 1.0, r)) * (1.0 - gone) + ln(r - 0.98 * g, 0.03 / rad, px) * (1.0 - gone);
	} else if (kind == 13) {      // wet ground under rain: many small rings
		float m = 0.0;
		for (int i = 0; i < 2; i++) { vec2 q = wp * (1.7 + float(i) * 0.6) + float(i) * 4.4; vec2 id = floor(q); vec2 o = h22(id + seed) * 0.5 + 0.25; float ph = fract(t * 1.8 + h21(id * 1.7 + 3.0)); float d = length(fract(q) - o); m = max(m, ln(d - ph * 0.24, 0.028, 0.02) * (1.0 - ph)); }
		c = mix(c2, c0 * 1.8, m);
		al = smoothstep(g, g - 0.04, r) * (0.26 + 0.7 * m) * (1.0 - gone);
	} else if (kind == 14) {      // black hole: a hot disc around a dark middle
		float sw = a * 2.0 + 7.0 * log(max(r, 0.03)) - t * 5.0;
		float s1 = fb(vec2(r * 7.0, 0.0) + vec2(cos(sw * 0.5), sin(sw * 0.5)) * 1.7 + seed);
		float b = smoothstep(0.42, 0.62, s1);
		c = mix(c2 * 0.9, c1 * 1.7, b);
		c = mix(c, c0 * 2.1, smoothstep(0.34, 0.20, r) * smoothstep(0.12, 0.2, r) + smoothstep(0.62, 0.74, s1) * 0.8);
		float hole = smoothstep(0.17, 0.14, r);
		c = mix(c, vec3(0.004, 0.0, 0.012), hole);
		al = max(hole, smoothstep(g, g * 0.55, r + (s1 - 0.5) * 0.35) * (0.40 + 0.55 * b) * smoothstep(1.0, 0.92, r)) * (1.0 - smoothstep(0.96, 1.0, k));
	} else if (kind == 15) {      // soft round shadow or glow
		al = smoothstep(1.0, 0.0, r) * smoothstep(1.0, 0.0, r) * pw;
		c = c1;
	} else if (kind == 16) {      // the ground sinks: broken plates pushed down towards the middle
		vec2 q = wp * 0.95 + seed * 3.0; float d = crackd(q);
		float m = smoothstep(g, g - 0.10, r + (n2(cs * 5.0) - 0.5) * 0.16) * smoothstep(1.0, 0.95, r);
		float dp = smoothstep(0.95, 0.0, r);
		c = mix(c2 * 0.55, c3 * 0.30, dp) * (0.75 + 0.5 * h21(floor(q * 0.9)));
		float w = mix(0.05, 0.13, dp);
		c = mix(c, mix(c3 * 0.08, c1 * 1.7, 1.0 - smoothstep(0.1, 0.6, k)), smoothstep(w, w * 0.6, d));
		al = m * 0.88 * cut;
	} else if (kind >= 20) {      // lanes: x runs along the path
		float x = UV.x * rad, y = (UV.y - 0.5) * wid;
		float hw = wid * 0.5;
		float fx = rad * clamp(t / grow, 0.0, 1.0);
		float ahead = smoothstep(fx, fx - 0.15, x);
		float tp = smoothstep(0.0, 0.5, x) * smoothstep(rad, rad - 0.4, x);
		vec2 q = vec2(x, y); float ny = abs(y) / hw;
		cut = smoothstep(gone * 1.15 - 0.12, gone * 1.15, fb(q * 3.1 + seed) + 0.0001);
		float age = clamp((t - x / max(rad, 0.01) * grow), 0.0, 9.0);
		if (kind == 20) {         // the ground tears open
			float mid = (n2(vec2(x * 1.6, seed)) - 0.5) * hw * 0.9 + (n2(vec2(x * 4.0, seed + 3.0)) - 0.5) * hw * 0.35;
			float w = hw * (0.20 + 0.24 * n2(vec2(x * 2.6, seed + 9.0))) * tp;
			float d = abs(y - mid);
			float br = smoothstep(0.06, 0.03, crackd(q * 1.7 + seed)) * smoothstep(1.0, 0.35, ny);
			float core = smoothstep(w, w * 0.8, d);
			float hot = 1.0 - smoothstep(0.1, 0.8, age);
			c = mix(c3 * 0.35, mix(c2 * 1.4, c0 * 1.8, smoothstep(w * 0.7, 0.0, d)), hot);
			al = max(core, br * 0.8) * ahead * cut;
		} else if (kind == 21) {  // fire trail
			float nn = fb(vec2(x * 2.0 - t * 1.5, y * 4.0 + seed));
			float heat = 1.05 - ny * 0.55 - age * 1.5 + (nn - 0.5) * 0.9;
			c = heat > 0.85 ? c0 * 1.9 : heat > 0.60 ? c1 * 1.6 : heat > 0.30 ? c2 * 1.25 : c3 * 0.45;
			al = ahead * tp * smoothstep(1.0, 0.8, ny + (nn - 0.5) * 0.5) * (heat > 0.30 ? 0.95 : 0.66) * cut;
		} else if (kind == 22) {  // ice trail
			float rim = fb(q * 3.6 + seed); float ck = smoothstep(0.05, 0.02, crackd(q * 2.2 + seed));
			c = mix(mix(c2, c1 * 1.25, rim), c0 * 1.7, max(ck, smoothstep(0.7, 1.0, ny)));
			al = ahead * tp * smoothstep(1.0, 0.86, ny + (rim - 0.5) * 0.55) * (0.62 + 0.38 * ck) * cut;
		} else if (kind == 23) {  // two rails with sleepers, current on them
			float rl = ln(abs(y) - hw * 0.55, 0.045, 0.012);
			float sl = step(0.62, fract(x * 2.2)) * smoothstep(0.80, 0.76, ny);
			float zp = smoothstep(0.80, 0.90, fract(x * 0.6 - t * 5.0));
			c = mix(c1 * 1.2, c0 * 2.2, max(zp, 1.0 - smoothstep(0.0, 0.25, age)));
			al = max(rl, sl * 0.40) * ahead * tp * (1.0 - gone);
		} else if (kind == 24) {  // a stroke of light, thin at both ends
			float w = sin(clamp(UV.x, 0.0, 1.0) * 3.14159);
			float d = ny / max(w, 0.02);
			c = mix(c1 * 1.5, c0 * 2.1, smoothstep(0.55, 0.1, d));
			al = smoothstep(1.0, 0.8, d + (fb(vec2(x * 2.0, y * 9.0 + seed)) - 0.5) * 0.8 * k) * ahead * cut;
		} else {                  // water trail
			float wv = fb(vec2(x * 1.5 - t * 2.0, y * 3.0 + seed));
			float fo = smoothstep(0.62, 0.95, ny + (wv - 0.5) * 0.5);
			c = mix(mix(c2, c1 * 1.2, wv), c0 * 1.7, fo);
			al = ahead * tp * smoothstep(1.02, 0.94, ny + (wv - 0.5) * 0.3) * (0.55 + 0.4 * fo) * cut;
		}
	}
	if (kind < 20) {
		al *= smoothstep(1.0, 1.0 - px, r);
		float sl = smoothstep(1.0, 1.0 - px, r) * smoothstep(1.0 - 0.045 / rad - px, 1.0 - 0.045 / rad, r) * side.a * (1.0 - smoothstep(0.55, 0.9, k));
		c = mix(c, side.rgb * 1.6, sl);
		al = max(al, sl);
	}
	ALBEDO = c;
	ALPHA = clamp(al, 0.0, 1.0);
}
