shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
uniform float t = 0.0;
uniform vec3 hot = vec3(1.0, 0.55, 0.15);
uniform vec3 dark = vec3(0.16, 0.07, 0.22);
float h2(vec2 p){ return fract(sin(dot(p,vec2(127.1,311.7)))*43758.5453); }
float n2(vec2 x){ vec2 i=floor(x),f=fract(x); f=f*f*(3.0-2.0*f); return mix(mix(h2(i),h2(i+vec2(1,0)),f.x),mix(h2(i+vec2(0,1)),h2(i+vec2(1,1)),f.x),f.y); }
void fragment(){
	vec2 p=(UV-0.5)*2.0; float r=length(p); float a=atan(p.y,p.x);
	vec2 cs = vec2(cos(a),sin(a));
	float streak = n2(cs*5.0+3.0)*0.6+n2(cs*13.0)*0.4;
	// shock front: a broken, tapering ring
	float R = 1.0-pow(1.0-clamp(t/0.32,0.0,1.0),3.0);
	float th = mix(0.42,0.03,clamp(t/0.40,0.0,1.0))*(0.45+0.9*streak);
	float front = smoothstep(R+0.012,R-0.004,r)*smoothstep(R-th-0.02,R-th+0.02,r)*(1.0-smoothstep(0.28,0.46,t));
	// scorch: jagged edge, embers inside that die out
	float edge = 0.46+0.36*streak;
	float grow = clamp(t/0.12,0.0,1.0);
	float burn = smoothstep(edge*grow, edge*grow-0.06, r);
	float n = n2(p*7.0)*0.6+n2(p*17.0)*0.4;
	float ember = smoothstep(0.52,0.60,n - r*0.18 + 0.10 - clamp(t-0.25,0.0,1.0)*0.45);
	float gone = smoothstep(0.75,1.35,t);
	float al = burn*0.72*(1.0-gone);
	vec3 c = mix(dark, hot*2.0, ember*(1.0-smoothstep(0.5,1.0,t)));
	c = mix(c, mix(hot*1.7, vec3(1.9,1.7,1.2), smoothstep(R-th*0.5,R,r)), front);
	al = max(al, front);
	ALBEDO=c; ALPHA=al*smoothstep(1.0,0.985,r);
}
