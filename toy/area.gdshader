shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
// ground marking: kind 0 = telegraph that fills up, 1 = lingering area (dashes turn), 2 = core ring, 3 = hero base ring, 4 = the circle around the cart (k = the way it rolls, k2 = 1 while it rolls)
uniform vec4 col : source_color = vec4(1.0, 0.3, 0.4, 1.0);
uniform vec4 col2 : source_color = vec4(0.0);
uniform float k = 0.0;
uniform float k2 = 0.0;
uniform int kind = 0;
uniform float t = 0.0;
uniform float rad = 2.0;
uniform float boost = 1.0;
uniform float solid = 0.0;      // kind 2: how strongly the whole circle is filled (占领核心); 0 = only the ring of segments
uniform float busy = -1.0;      // who stands in it: 0 = col, 1 = col2, 2 = both, -1 = nobody
void fragment() {
	vec2 p = (UV - 0.5) * 2.0;
	float r = length(p);
	float a = atan(p.y, p.x);
	float px = fwidth(r) * 1.3;
	float w = 0.055 / rad * 1.25;
	float edge = smoothstep(1.0, 1.0 - px, r) * smoothstep(1.0 - w - px, 1.0 - w, r);
	float inside = smoothstep(1.0, 1.0 - px, r);
	float al = 0.0;
	vec3 c = col.rgb;
	if (kind == 0) {
		float fill = smoothstep(k + px, k, r);
		float grad = 0.16 + 0.34 * smoothstep(0.35, 1.0, r / max(k, 0.01));
		al = edge * 0.95 + inside * 0.13 + fill * grad * 0.75;
		float stripes = step(0.5, fract((p.x + p.y) * rad * 1.1 - t * 0.6));
		al += inside * stripes * 0.05;
	} else if (kind == 1) {
		float n = max(10.0, floor(rad * 7.0));
		float dash = step(0.42, fract((a + t * 0.5) / 6.2831853 * n));
		float in2 = smoothstep(0.80 + px, 0.80, r) * smoothstep(0.78 - px, 0.78, r);
		al = edge * dash * 0.95 + in2 * 0.35 + inside * (0.10 + 0.16 * smoothstep(0.55, 1.0, r));
	} else if (kind == 2) {
		float ang = fract(a / 6.2831853 + 0.25);
		float seg = step(0.14, fract(ang * 24.0));
		float outer = smoothstep(1.0, 1.0 - px, r) * smoothstep(0.955 - px, 0.955, r);
		float mid = smoothstep(0.93 + px, 0.93, r) * smoothstep(0.865 - px, 0.865, r);
		al = outer * 0.9 + inside * 0.10 + inside * 0.12 * smoothstep(0.5, 1.0, r);
		vec3 cc = vec3(0.75, 0.78, 1.0);
		float on1 = step(ang, k);
		float on2 = step(1.0 - ang, k2);
		float m = mid * seg;
		al = max(al, m * 0.25);
		if (on1 > 0.5) { cc = mix(cc, col.rgb, m); al = max(al, m * 0.98); }
		else if (on2 > 0.5) { cc = mix(cc, col2.rgb, m); al = max(al, m * 0.98); }
		float spin = step(0.72, fract((a - t * 0.35) / 6.2831853 * 6.0)) * smoothstep(0.62 + px, 0.62, r) * smoothstep(0.585 - px, 0.585, r);
		al = max(al, spin * 0.55);
		if (solid > 0.0) {
			al *= 0.55;
			// both shares as discs that grow to the rim (their area is the share), the smaller one on top
			float r1 = sqrt(clamp(k, 0.0, 1.0)) * 0.955;
			float r2 = sqrt(clamp(k2, 0.0, 1.0)) * 0.955;
			float big = max(r1, r2);
			float small = min(r1, r2);
			vec3 cb = r1 >= r2 ? col.rgb : col2.rgb;
			vec3 cs = r1 >= r2 ? col2.rgb : col.rgb;
			float side_big = r1 >= r2 ? 0.0 : 1.0;
			for (int i = 0; i < 2; i++) {
				float rr = i == 0 ? big : small;
				vec3 fc = i == 0 ? cb : cs;
				float mine = i == 0 ? side_big : 1.0 - side_big;
				if (rr < 0.02) { continue; }
				float in1 = smoothstep(rr + px, rr, r);
				float run = busy == mine ? 1.0 : 0.0;
				float wave = run * smoothstep(0.75, 1.0, fract(r / max(rr, 0.01) * 1.0 - t * 0.9)) * 0.22;
				float fill = (0.46 + 0.12 * smoothstep(0.3, 1.0, r / rr) + wave) * solid;
				float lip = smoothstep(rr - 0.045 - px, rr - 0.045, r) * in1;
				float beat = 0.75 + 0.25 * sin(t * 9.0) * run;
				cc = mix(cc, fc * 0.62, in1 * (1.0 - m * 0.0));
				al = mix(al, max(al * 0.4, fill), in1);
				cc = mix(cc, mix(fc, vec3(1.0), 0.45), lip);
				al = max(al, lip * beat);
			}
			if (busy > 1.5) {            // contested: a warning tape round the rim, nothing grows
				float tape = step(0.5, fract(ang * 36.0 - t * 0.8)) * smoothstep(1.0, 1.0 - px, r) * smoothstep(0.90 - px, 0.90, r);
				cc = mix(cc, vec3(1.0, 0.86, 0.25), tape);
				al = max(al, tape);
			}
			if (on1 > 0.5) { cc = mix(cc, col.rgb, m); al = max(al, m * 0.98); }
			else if (on2 > 0.5) { cc = mix(cc, col2.rgb, m); al = max(al, m * 0.98); }
		}
		c = cc;
	} else if (kind == 4) {
		float n = max(10.0, floor(rad * 6.0));
		float dash = step(0.36, fract((a + t * 0.25) / 6.2831853 * n));
		float band = smoothstep(1.0, 1.0 - px, r) * smoothstep(0.945 - px, 0.945, r);
		al = band * mix(dash, 1.0, k2) * 0.95 + inside * (0.07 + 0.13 * smoothstep(0.45, 1.0, r));
		// arrows on the ground, running the way the cart rolls
		vec2 q = vec2(p.x * cos(k) + p.y * sin(k), -p.x * sin(k) + p.y * cos(k));
		float run = fract((q.x - abs(q.y) * -0.7) * 3.2 - t * 1.3);
		float arrow = smoothstep(0.62, 0.66, run) * smoothstep(0.90, 0.86, run) * step(abs(q.y), 0.17) * step(0.40, q.x) * step(q.x + abs(q.y), 0.90);
		al = max(al, arrow * k2 * 0.85);
	} else if (kind == 5) {      // the edge of an area that has a picture of its own: dashes only
		float n = max(10.0, floor(rad * 7.0));
		float dash = step(0.42, fract((a + t * 0.5) / 6.2831853 * n));
		al = edge * dash;
	} else {
		float da = abs(atan(sin(a - k), cos(a - k)));
		float arrow = smoothstep(0.42, 0.36, da + (r - 0.80) * 1.9) * step(0.80, r) * inside;
		float ring = smoothstep(0.80, 0.80 - px, r) * smoothstep(0.655 - px, 0.655, r);
		al = ring * 0.95 + arrow + smoothstep(0.655, 0.645, r) * 0.22;
	}
	ALBEDO = c * boost;
	ALPHA = clamp(al * col.a, 0.0, 1.0);
}
