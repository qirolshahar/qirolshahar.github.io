shader_type spatial;
render_mode cull_disabled, blend_mix, depth_draw_always, diffuse_burley, specular_schlick_ggx;
// The wave of the driven range. One sheet is laid over its outline: from the foot up the hollow face, over the lip and
// back along the churned water behind it. Behind the lip its height is the one the solver lifts things with (meet.cpp).
uniform sampler2D grain : filter_linear_mipmap_anisotropic, repeat_enable;
uniform float clock;
uniform float tall=9.5;             // m, the water right behind the front
const float FACE=0.30;              // share of the sheet that is the face
const float LIP=0.945;              // m the lip hangs over
varying vec2 way;                   // m: across the road, and along the outline from the foot
varying float face;                 // 1 on the face, 0 behind the lip
varying float high;                 // 0 at the foot of the face, 1 at the lip
varying vec3 to_lip;                // along the outline and across it, as the eye has them
varying vec3 to_side;

float swell(vec2 p,float still){    // waves on the water behind the lip, m
	return still*(0.34*sin(dot(p,vec2(0.62,0.21))-clock*2.6)+0.21*sin(dot(p,vec2(-0.41,0.93))-clock*3.1)
		+0.13*sin(dot(p,vec2(1.31,-0.88))-clock*3.9)+0.08*sin(dot(p,vec2(0.72,1.90))+clock*4.4));
}
vec3 place(float s,float z){
	float low=1.0-0.93*smoothstep(27.0,60.0,abs(z));
	float jag=0.24*sin(0.83*z+1.3*clock)+0.15*sin(1.37*z-2.1*clock)+0.09*sin(2.63*z+3.0*clock);
	float rag=0.36*sin(0.71*z-1.9*clock)+0.27*sin(1.23*z+1.2*clock+1.0)+0.14*sin(2.37*z-3.3*clock);
	if(s<FACE){
		float h=s/FACE;
		return vec3(-3.7*sin(h*3.4)+jag,-1.25+(tall+3.0)*h*low+h*rag,z);
	}
	float t=(s-FACE)/(1.0-FACE);
	float back=-LIP+30.0*t+130.0*t*t*t;
	float near=exp(-(back+LIP)/3.0);
	float y=tall*clamp(1.05-back/90.0,0.25,1.0)*(1.0-smoothstep(118.0,158.0,back))+1.75*exp(-(back+LIP)/2.2);
	return vec3(-back+jag*near,y*low+rag*near+swell(vec2(-back,z),(1.0-near)*exp(-back/85.0)),z);
}
void vertex(){
	float w=UV.x*2.0-1.0;
	float z=28.0*w+34.0*w*w*w;
	float s=UV.y;
	const float STEP=0.0035;
	vec3 p=place(s,z);
	vec3 along=normalize(s>FACE-0.0005 ? place(min(s+STEP,1.0),z)-place(s-(s>0.99?STEP:0.0),z) : place(s,z)-place(max(s-STEP,0.0),z)+vec3(0.0,s<STEP?STEP:0.0,0.0));
	vec3 across=normalize(place(s,z+0.12)-place(s,z-0.12));
	VERTEX=p;
	NORMAL=normalize(cross(along,across));
	to_lip=(MODELVIEW_MATRIX*vec4(along,0.0)).xyz;
	to_side=(MODELVIEW_MATRIX*vec4(across,0.0)).xyz;
	face=s<FACE-0.001?1.0:0.0;
	high=s<FACE?s/FACE:1.0;
	way=vec2(z,s<FACE?s/FACE*13.5:13.5-p.x+LIP);
}
float choppy(vec2 p,float on_face){  // what the wind and the fall make of the surface; on the face it is drawn up into streaks
	return mix(texture(grain,p*0.125+vec2(-0.021,0.013)*clock,3.6).r,texture(grain,vec2(p.x*0.170,p.y*0.046-clock*0.26),3.4).r,on_face);
}
void fragment(){
	float wide=mix(texture(grain,way*0.041+vec2(0.011,-0.016)*clock,3.8).r,texture(grain,vec2(way.x*0.060,way.y*0.017-clock*0.10),3.6).r,face);
	float fine=choppy(way,face);
	float side=choppy(way+vec2(0.30,0.0),face)-fine;
	float fore=choppy(way+vec2(0.0,0.30),face)-fine;
	float past=max(0.0,way.y-13.5);
	// how much of the surface is foam: all of it at the foot and along the lip, less and less further back
	float share=mix(0.24+0.95*exp(-past/11.0),max(max(1.0-high*3.4,smoothstep(0.60,0.93,high)*1.25),0.27),face);
	float n=clamp((0.55*wide+0.45*fine-0.30)/0.38,0.0,1.0);
	float foam=smoothstep(0.86-share,1.22-share,n);
	// the light comes through where the water is thin
	float thin=face*smoothstep(0.25,0.95,high);
	vec3 water=mix(vec3(0.022,0.050,0.050),vec3(0.075,0.170,0.150),clamp(0.55*thin+1.3*(wide-0.40),0.0,1.0));
	vec3 lean=(to_side*side+to_lip*fore)*mix(2.6,1.7,foam);
	NORMAL=normalize(NORMAL-lean*(FRONT_FACING?1.0:-1.0));
	float grazing=pow(1.0-clamp(dot(NORMAL,VIEW),0.0,1.0),4.0);
	water=mix(water,vec3(0.38,0.46,0.51),0.6*grazing);
	ALBEDO=mix(water,vec3(0.40,0.435,0.43)*(0.42+1.05*fine),foam);
	ROUGHNESS=mix(0.24,0.94,foam);
	SPECULAR=mix(0.34,0.10,foam);
	ALPHA=mix(0.93,1.0,foam)*mix(1.0,smoothstep(0.0,0.10,high+(n-0.5)*0.05),face);
}
