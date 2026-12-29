// the patterns printed into the dark of the pages (ui/fine/dress.gd): one per kind of page, so that every page is its own place.
// p in pixels of the design (1280 x 720), result 0 .. 1; px = one pixel of the screen, for clean edges
float h1(vec2 p) { return fract(sin(dot(p, vec2(12.98, 78.23))) * 43758.5); }
float vn(vec2 p) { vec2 i = floor(p), u = fract(p); u = u * u * (3.0 - 2.0 * u); return mix(mix(h1(i), h1(i + vec2(1, 0)), u.x), mix(h1(i + vec2(0, 1)), h1(i + vec2(1, 1)), u.x), u.y); }
float ln(float d, float w, float px) { return smoothstep(w + px, w, abs(d)); }                 // a line round d = 0
float seg(vec2 p, vec2 a, vec2 b) { vec2 q = p - a, r = b - a; return length(q - r * clamp(dot(q, r) / dot(r, r), 0.0, 1.0)); }
float hex(vec2 p) { p = abs(p); return max(dot(p, vec2(0.5, 0.8660254)), p.x); }
float motif(int k, vec2 p, float t, float px) {
	if (k == 1) {                                                          // 赛事: contour lines, as on a map of the field
		float n = vn(p / 150.0 + vec2(t * 0.012, 0.0)) + 0.5 * vn(p / 62.0 + 7.0);
		float f = n * 9.0, g = max(fwidth(f), 1e-4), e = abs(fract(f) - 0.5);
		float idx = step(0.5, fract(floor(f) / 4.0 + 0.13) * 0.0 + step(3.5, mod(floor(f), 5.0)));
		return smoothstep(1.3 * g, 0.2 * g, 0.5 - e) * (0.55 + 0.45 * idx);
	}
	if (k == 2) {                                                          // 日历: a sheet of squares, some marked
		vec2 c = p / 44.0, i = floor(c), f = (fract(c) - 0.5) * 44.0;
		float r = ln(max(abs(f.x), abs(f.y)) - 16.0, 0.5, px) * 0.55;
		float m = h1(i + 3.0);
		r = max(r, step(0.90, m) * max(ln(f.x - f.y, 0.8, px), ln(f.x + f.y, 0.8, px)) * step(max(abs(f.x), abs(f.y)), 8.0));
		return max(r, step(0.84, m) * step(m, 0.90) * ln(length(f) - 8.0, 0.8, px));
	}
	if (k == 3) {                                                          // 战队、图鉴: a comb of cells, a few of them filled
		vec2 s = vec2(1.0, 1.7320508), q = p / 46.0; vec4 hc = floor(vec4(q, q - vec2(0.5, 1.0)) / s.xyxy) + 0.5;
		vec4 h = vec4(q - hc.xy * s, q - (hc.zw + 0.5) * s);
		vec4 r = dot(h.xy, h.xy) < dot(h.zw, h.zw) ? vec4(h.xy, hc.xy) : vec4(h.zw, hc.zw + 9.43);
		float d = 0.5 - hex(r.xy), m = h1(r.zw);
		return max(ln(d - 0.035, 0.010, px / 46.0) * 0.8, smoothstep(0.10, 0.10 + px / 46.0, d) * step(0.86, m) * (0.25 + 0.25 * sin(t * 0.8 + m * 40.0)));
	}
	if (k == 4) {                                                          // 转会: slips of paper, torn along the dots
		vec2 q = vec2(p.x + p.y * 0.5, p.y); float w = 132.0, x = mod(q.x, w) - w * 0.5;
		float e = ln(x, 0.6, px) * step(0.42, fract(p.y / 12.0));
		float b = step(0.5, fract(floor(q.x / w) * 0.5)) * 0.10;
		float s = step(abs(x - 30.0), 12.0) * step(0.62, h1(vec2(floor(p.y / 4.0), floor(q.x / w)))) * step(mod(p.y, 170.0), 58.0) * 0.45;   // a bar code
		return max(max(e, b), s);
	}
	if (k == 5) {                                                          // 联赛: the tree of a cup
		vec2 c = vec2(150.0, 96.0), i = floor(p / c), f = p - i * c; float o = 0.0;
		o = max(ln(f.y - 24.0, 0.7, px) * step(f.x, 75.0), ln(f.y - 72.0, 0.7, px) * step(f.x, 75.0));
		o = max(o, ln(f.x - 75.0, 0.7, px) * step(24.0, f.y) * step(f.y, 72.0));
		o = max(o, ln(f.y - 48.0, 0.7, px) * step(75.0, f.x));
		return max(o, smoothstep(4.0 + px, 4.0, length(f - vec2(75.0, 48.0))) * (0.5 + 0.5 * step(0.7, h1(i))));
	}
	if (k == 6) {                                                          // 财务: columns and the line above them
		float w = 26.0, i = floor(p.x / w), f = p.x - i * w, row = 210.0, y = mod(p.y, row), j = floor(p.y / row);
		float a = 40.0 + 110.0 * vn(vec2(i * 0.35 + j * 13.0, 2.0));
		float b = smoothstep(row - a - px, row - a, y) * step(4.0, f) * step(f, w - 4.0) * (0.22 + 0.25 * smoothstep(row, row - a, y));
		float a2 = 40.0 + 110.0 * vn(vec2((i + 1.0) * 0.35 + j * 13.0, 2.0));
		return max(b, smoothstep(1.0 + px, 1.0, seg(vec2(f, y), vec2(w * 0.5 - (f < w * 0.5 ? w : 0.0), row - 26.0 - (f < w * 0.5 ? 40.0 + 110.0 * vn(vec2((i - 1.0) * 0.35 + j * 13.0, 2.0)) : a)), vec2(w * 0.5 + (f < w * 0.5 ? 0.0 : w), row - 26.0 - (f < w * 0.5 ? a : a2)))));
	}
	if (k == 7) {                                                          // 电竞网: the raster of a printed page, in waves
		vec2 g = p / 9.0; g.x += step(1.0, mod(g.y, 2.0)) * 0.5; vec2 w = fract(g) - 0.5;
		float r = 0.40 * smoothstep(0.30, 0.95, vn(floor(g) / vec2(20.0, 13.0) + vec2(t * 0.03, 0.0)));
		return smoothstep(r + px / 9.0, r, length(w)) * 0.8;
	}
	if (k == 8) {                                                          // 飞讯: rings of a signal
		float o = 0.0;
		for (int i = 0; i < 3; i++) { vec2 c = vec2(210.0 + 470.0 * float(i), i == 1 ? 520.0 : 130.0); float d = length(p - c); o = max(o, ln(mod(d - t * 5.0, 34.0) - 17.0, 0.7, px) * smoothstep(250.0, 30.0, d)); }
		return o;
	}
	if (k == 9) {                                                          // 记事本、记忆: stars and the lines between them
		vec2 c = p / 120.0, i = floor(c); float o = 0.0;
		vec2 a[9]; int n = 0;
		for (int y = -1; y <= 1; y++) for (int x = -1; x <= 1; x++) { vec2 j = i + vec2(float(x), float(y)); a[n] = (j + 0.18 + 0.64 * vec2(h1(j), h1(j + 5.5))) * 120.0; n++; }
		for (int m = 0; m < 9; m++) { float d = length(p - a[m]); float tw = 0.6 + 0.4 * sin(t * 1.1 + a[m].x); o = max(o, smoothstep(2.4 + px, 2.0, d) * tw); if (m != 4 && h1(a[m] + a[4]) > 0.42) o = max(o, smoothstep(0.5 + px, 0.4, seg(p, a[4], a[m])) * 0.5); }
		return o;
	}
	if (k == 10) {                                                         // 桌面、设置: tracks of a circuit
		vec2 c = p / 52.0, i = floor(c), f = (c - i) * 52.0; float m = h1(i), o;
		if (m < 0.36) o = ln(f.y - 26.0, 0.7, px); else if (m < 0.66) o = ln(f.x - 26.0, 0.7, px);
		else if (m < 0.84) o = max(ln(abs(length(f) - 26.0), 0.7, px), ln(length(f - 52.0) - 26.0, 0.7, px));
		else o = max(ln(length(f - 26.0) - 6.0, 0.9, px), max(ln(f.y - 26.0, 0.7, px) * step(6.0, abs(f.x - 26.0)), 0.0));
		return o * 0.8;
	}
	if (k == 11) {                                                         // 校园: crosses, rings and triangles, as on the edge of an exercise book
		vec2 c = p / 64.0, i = floor(c), f = (c - i - 0.5) * 64.0 - 14.0 * (vec2(h1(i + 2.0), h1(i + 8.0)) - 0.5); float m = h1(i);
		float an = m * 6.28 + 0.1 * sin(t * 0.6 + m * 30.0); f = mat2(vec2(cos(an), sin(an)), vec2(-sin(an), cos(an))) * f;
		if (m < 0.25) return max(ln(f.x, 0.9, px) * step(abs(f.y), 9.0), ln(f.y, 0.9, px) * step(abs(f.x), 9.0));
		if (m < 0.50) return ln(length(f) - 8.0, 0.9, px);
		if (m < 0.72) return ln(max(abs(f.x) * 0.866 + f.y * 0.5, -f.y) - 6.0, 0.9, px);
		return smoothstep(1.6 + px, 1.6, length(f)) * 0.8;
	}
	return 0.0;
}
