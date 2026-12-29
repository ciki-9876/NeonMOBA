shader_type spatial;
render_mode specular_disabled, cull_back, depth_prepass_alpha;
stencil_mode write, 1;
// a hero in a match: drawn after the flat effects (priority 40 in rig.gd), so that they never wash over him; marks his pixels for rig_ghost
#define FRONT
#include "rig_body.gdshaderinc"
