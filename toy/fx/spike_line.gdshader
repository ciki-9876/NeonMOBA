shader_type spatial;
render_mode unshaded, cull_front, shadows_disabled;
#include "spike.gdshaderinc"
uniform vec3 ink : source_color = vec3(0.055, 0.04, 0.12);
void vertex() { grow(VERTEX, NORMAL, INSTANCE_CUSTOM, 0.045); }
void fragment() { ALBEDO = ink; }
