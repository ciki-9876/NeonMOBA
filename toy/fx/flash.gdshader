shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
#include "lib.gdshaderinc"
// a picture that faces the camera: 0 comic star, 1 soft glow, 2 thin ring, 3 crescent cross, 4 orb of light
uniform int kind = 0;
uniform float t = 0.0;
uniform float k = 0.0;
uniform float seed = 0.0;
uniform float n = 7.0;
uniform float e = 2.2;
uniform float a0 = 0.0;
uniform vec3 c0 : source_color = vec3(1.0);
uniform vec3 c1 : source_color = vec3(1.0, 0.6, 0.2);
uniform vec3 c2 : source_color = vec3(0.9, 0.3, 0.1);
void vertex() {
	float s = length(MODEL_MATRIX[0].xyz);
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0] * s, INV_VIEW_MATRIX[1] * s, INV_VIEW_MATRIX[2] * s, MODEL_MATRIX[3]);
	// slid towards the camera along the line of sight, so that the floor does not cut its lower half off
	float far = length(MODELVIEW_MATRIX[3].xyz);
	MODELVIEW_MATRIX[3].xyz *= max(0.1, (far - s * 0.75) / far);
	MODELVIEW_MATRIX[0].xyz *= (far - s * 0.75) / far;
	MODELVIEW_MATRIX[1].xyz *= (far - s * 0.75) / far;
}
void fragment() {
	vec2 p = (UV - 0.5) * 2.0; float r = length(p); float a = atan(p.y, p.x) + a0;
	float al = 0.0; vec3 c = c1;
	if (kind == 0) {
		float w = fract(a / 6.2831853 * floor(n) + seed); float id = floor(a / 6.2831853 * floor(n) + seed);
		float len = mix(0.55, 1.0, h21(vec2(mod(id, floor(n)), seed)));
		float g = eo(t / 0.05);
		float sp = mix(0.30, len, 1.0 - abs(w - 0.5) * 2.0) * g;
		float inr = smoothstep(0.35, 1.0, k) * 0.9;
		float d = r / max(sp, 0.01);
		c = d < 0.55 ? c0 * e * 1.2 : d < 0.80 ? c1 * e : c2 * e * 0.75;
		al = smoothstep(1.0, 0.94, d) * smoothstep(inr - 0.05, inr, d);
	} else if (kind == 1) {
		float g = smoothstep(1.0, 0.0, r); al = g * g * (1.0 - k) * 0.8; c = mix(c1, c0, g) * e * 0.7;
	} else if (kind == 2) {
		float R = eo(k); float th = 0.10 * (1.0 - k) + 0.01;
		al = smoothstep(R, R - 0.02, r) * smoothstep(R - th - 0.02, R - th, r); c = mix(c1, c0, 0.4) * e * 0.8;
	} else if (kind == 3) {      // two crossing cuts
		float dd = 9.0;
		for (int i = 0; i < 2; i++) { float q = a0 + (i == 0 ? 0.7 : -0.8); vec2 v = vec2(cos(q) * p.x + sin(q) * p.y, -sin(q) * p.x + cos(q) * p.y); float hd = clamp((t - float(i) * 0.05) / 0.06, 0.0, 1.0) * 2.1 - 1.05; float sp = 0.16 * pow(max(1.0 - v.x * v.x, 0.0), 1.2) * (1.0 - eo(k) * 0.8); if (v.x < hd) dd = min(dd, abs(v.y) / max(sp, 0.001)); }
		c = dd < 0.45 ? c0 * e * 1.1 : c1 * e * 0.8; al = smoothstep(1.0, 0.9, dd);
	} else {
		float pu = 1.0 + 0.10 * sin(t * 9.0 + seed); float R = r * pu;
		c = R < 0.42 ? c0 * e : R < 0.58 ? c1 * e * 0.85 : c2 * e * 0.6;
		al = R < 0.58 ? 1.0 : smoothstep(1.0, 0.58, R) * 0.55;
	}
	ALBEDO = c;
	ALPHA = clamp(al, 0.0, 1.0);
}
