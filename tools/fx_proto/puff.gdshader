shader_type spatial;
render_mode unshaded, cull_back, shadows_disabled;
uniform float k = 0.0;            // 0..1 life
uniform float seed = 0.0;
uniform vec3 c0 = vec3(1.0, 0.97, 0.75);
uniform vec3 c1 = vec3(1.0, 0.66, 0.18);
uniform vec3 c2 = vec3(0.93, 0.27, 0.12);
uniform vec3 c3 = vec3(0.34, 0.13, 0.36);
varying vec3 op;
float h(vec3 p){ p = fract(p*0.3183099+0.1); p *= 17.0; return fract(p.x*p.y*p.z*(p.x+p.y+p.z)); }
float n3(vec3 x){ vec3 i=floor(x); vec3 f=fract(x); f=f*f*(3.0-2.0*f);
 return mix(mix(mix(h(i),h(i+vec3(1,0,0)),f.x),mix(h(i+vec3(0,1,0)),h(i+vec3(1,1,0)),f.x),f.y),mix(mix(h(i+vec3(0,0,1)),h(i+vec3(1,0,1)),f.x),mix(h(i+vec3(0,1,1)),h(i+vec3(1,1,1)),f.x),f.y),f.z); }
void vertex(){ op = VERTEX; float d = n3(VERTEX*2.3+seed*7.0+vec3(0,-k*2.0,0)); VERTEX += NORMAL*(d-0.35)*0.55; }
void fragment(){
	float n = n3(op*2.6+seed*7.0+vec3(0,-k*2.2,0))*0.65 + n3(op*6.0+seed*3.0+vec3(0,-k*3.0,0))*0.35;
	float cut = smoothstep(0.38, 1.0, k)*1.05;
	if (n < cut) discard;
	float fres = 1.0-abs(dot(normalize(NORMAL), normalize(VIEW)));
	float heat = (1.0-k*1.25) + (0.5-fres)*0.55 + (n-0.5)*0.5;
	vec3 c = heat>0.92 ? c0*1.9 : heat>0.62 ? c1*1.6 : heat>0.30 ? c2*1.25 : c3;
	if (n < cut+0.06 && k>0.4) c = c2*1.7;     // burning edge while it dissolves
	ALBEDO = c;
}
