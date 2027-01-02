shader_type spatial;
render_mode cull_disabled, blend_mix, depth_draw_never, unshaded, shadows_disabled;
// What the wave throws into the air: every quad is one handful of drops, its flight worked out from its number and the clock,
// so that the replay shows the same. One draw call.
uniform sampler2D lace : filter_linear_mipmap, repeat_enable;
uniform float clock;
uniform float tall=8.0;
varying float life;
varying float kind;
varying vec2 shift;
float chance(float n){return fract(sin(n*12.9898)*43758.5453);}
void vertex(){
	float id=float(INSTANCE_ID);
	float pace=0.55+0.5*chance(id+3.1);
	float beat=clock*pace+chance(id);
	float turn=floor(beat);
	life=fract(beat);
	float a=chance(id*1.7+turn*7.3),b=chance(id*2.3+turn*3.9),c=chance(id*3.1+turn*5.7),d=chance(id*4.7+turn*2.1);
	kind=step(0.55,chance(id*5.3));
	float s=life/pace;                         // s since it left the water
	float z=(a*2.0-1.0);
	z=30.0*z+40.0*z*z*z;
	vec3 p;
	float size;
	if(kind<0.5){                               // torn off the crest, falls in front of the face
		p=vec3(1.0+(1.5+4.5*b)*s,tall*1.08+(1.0+3.6*c)*s-4.9*s*s,z);
		size=0.6+0.9*d+0.9*life;
	}else{                                      // beaten up where the front meets the road
		p=vec3(1.8+(1.0+3.2*b)*s,0.3+(2.6+4.4*c)*s-4.9*s*s,z);
		size=0.5+1.0*d+1.0*life;
	}
	p.y=max(p.y,0.05);
	float turn_=6.28*b+(c-0.5)*2.0*life;
	vec2 q=VERTEX.xy*size;
	q=vec2(q.x*cos(turn_)-q.y*sin(turn_),q.x*sin(turn_)+q.y*cos(turn_));
	vec4 eye=VIEW_MATRIX*MODEL_MATRIX*vec4(p,1.0);
	eye.xy+=q;
	POSITION=PROJECTION_MATRIX*eye;
	shift=vec2(a,d);
}
void fragment(){
	vec2 p=UV*2.0-1.0;
	float round_=1.0-smoothstep(0.15,1.0,length(p));
	float drops=texture(lace,UV*0.30+shift).b*0.45+texture(lace,UV*0.9+shift.yx).b*0.35+texture(lace,UV*0.75+shift).g*0.42;
	float there=smoothstep(1.02-round_*0.72,1.20-round_*0.72,drops);
	ALBEDO=vec3(0.86,0.90,0.92)*(0.72+0.45*drops);
	ALPHA=there*0.62*smoothstep(0.0,0.10,life)*(1.0-smoothstep(0.55,1.0,life));
}
