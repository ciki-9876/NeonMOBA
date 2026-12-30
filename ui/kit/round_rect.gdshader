shader_type canvas_item;
// 圆角图片：任意长宽比，四个角各自的半径（像素）。size 由 ui/apps/ak.gd 的 rounded() 跟着控件大小更新
uniform vec2 size = vec2(100.0);
uniform vec4 r = vec4(8.0);          // left top, right top, right bottom, left bottom
varying vec2 at;
void vertex() { at = VERTEX; }
void fragment() {
	vec2 h = size * 0.5;
	vec2 p = at - h;
	float k = p.x < 0.0 ? (p.y < 0.0 ? r.x : r.w) : (p.y < 0.0 ? r.y : r.z);
	vec2 q = abs(p) - h + k;
	float d = length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - k;
	COLOR.a *= smoothstep(0.7, -0.7, d);
}
