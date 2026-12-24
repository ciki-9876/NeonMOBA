shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
uniform float t = 0.0;    // 0..1
uniform vec3 col = vec3(1.0,0.25,0.35);
float h2(vec2 p){ return fract(sin(dot(p,vec2(127.1,311.7)))*43758.5453); }
float n2(vec2 x){ vec2 i=floor(x),f=fract(x); f=f*f*(3.0-2.0*f); return mix(mix(h2(i),h2(i+vec2(1,0)),f.x),mix(h2(i+vec2(0,1)),h2(i+vec2(1,1)),f.x),f.y); }
void fragment(){
	float u=UV.x, v=UV.y;                 // u along the swing, v 0 = inner, 1 = outer edge
	float head = clamp(t/0.38,0.0,1.0)*1.05;
	float behind = head-u;
	if (behind<0.0) discard;
	float n = n2(vec2(u*3.0 - t*2.0, v*16.0))*0.7+n2(vec2(u*7.0-t*3.0,v*34.0))*0.3;   // streaks along the blade path
	float w = sin(clamp(u,0.0,1.0)*3.14159);                                            // crescent
	float inner = 1.0-(0.25+0.75*w)*(1.0-0.55*smoothstep(0.35,1.0,t));
	if (v < inner) discard;
	float vv=(v-inner)/max(1.0-inner,0.001);
	float fade = behind*0.55 + smoothstep(0.30,1.0,t)*1.05 + (1.0-vv)*0.38;
	if (n < fade-0.12) discard;
	float heat = vv*0.75+n*0.35-behind*0.35-t*0.25;
	vec3 c = heat>0.66 ? vec3(2.2,2.0,1.95) : heat>0.40 ? mix(col,vec3(1.0),0.35)*1.7 : heat>0.16 ? col*1.35 : col*0.55;
	ALBEDO=c; ALPHA=1.0;
}
