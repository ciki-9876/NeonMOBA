shader_type canvas_item;
// cuts a picture to a rounded square so that it sits inside its frame; r = corner radius as a share of the side
uniform float r = 0.24;
void fragment() {
	vec2 q = abs(UV - 0.5) - (0.5 - r);
	float d = length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - r;
	float w = max(fwidth(UV.x), fwidth(UV.y));
	COLOR.a *= 1.0 - smoothstep(-w, 0.0, d);
}
