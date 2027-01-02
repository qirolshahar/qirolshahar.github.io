shader_type spatial;
render_mode cull_disabled, blend_mix, depth_draw_always, diffuse_burley, specular_schlick_ggx;
// The wave of the driven range (v163). One sheet is laid over its outline: the thin water that runs ahead over the road, the
// face, the crest, and the torn water behind it. In some places the face stands clear and green, in others it has broken and
// comes down as white water; the places wander along the wave. Behind the crest its height is the one the solver lifts things
// with (meet.cpp). The pictures: tools/crash_zone/sea.py.
uniform sampler2D slopes : filter_linear_mipmap_anisotropic, repeat_enable;    // rg slope, b height of wind waves
uniform sampler2D lace : filter_linear_mipmap_anisotropic, repeat_enable;      // r net of foam, g bubbles, b how thick it lies
uniform sampler2D pano : filter_linear_mipmap, repeat_enable;                  // the zone's sky, upper half
uniform float clock;
uniform float tall=8.0;             // m, the water right behind the front
uniform vec3 to_sun=vec3(0.4,0.6,-0.5);
const float RUN=0.07;               // share of the sheet that runs ahead on the ground
const float FACE=0.42;              // where the crest is
varying vec3 at;                    // in the wave's own axes
varying float part;                 // UV.y
varying float broken;               // how far the wave has broken here
varying float high;                 // 0 at the foot of the face, 1 at the crest
varying float arc;                  // m along the outline
varying vec3 to_up;                 // along the outline and across it, as the eye has them
varying vec3 to_side;

float breaking(float z){            // 0 a clear face .. 1 white water
	float n=0.5+0.5*sin(z*0.115+clock*0.33+1.7*sin(z*0.043-clock*0.21));
	n=0.62*n+0.38*(0.5+0.5*sin(z*0.31-clock*0.52+2.1));
	return smoothstep(0.26,0.76,n);
}
float crest(float z){return 0.55*sin(z*0.17+clock*0.6)+0.38*sin(z*0.41-clock*0.9+1.0)+0.20*sin(z*0.93+clock*1.3);}
float lump(vec2 p){return textureLod(lace,p,4.2).b-0.46;}
float lump2(vec2 p){return textureLod(lace,p,5.0).b-0.46;}
vec3 place(float s,float z){
	float b=breaking(z);
	float top=tall*1.06+crest(z);
	float foot=1.3+0.9*sin(z*0.27+clock*0.8)+0.5*sin(z*0.71-clock*1.1);
	if(s<RUN){                       // the tongue on the road
		float f=s/RUN;
		float reach=5.0+2.2*sin(z*0.19+clock*0.5)+1.1*sin(z*0.57-clock*0.7);
		return vec3(foot+reach*(1.0-f),0.05+0.30*f*f,z);
	}
	if(s<FACE){
		float h=(s-RUN)/(FACE-RUN);
		float y=0.35+(top-0.35)*(h<0.5?h*(0.55+0.9*h):h);
		// clear: hollow, the crest thrown forward; broken: a slope of tumbling water that bulges out in front
		float clear=mix(foot,0.2,h)-2.5*sin(h*2.75)*(1.0-0.35*h)+2.1*smoothstep(0.70,1.0,h)*h;
		float white=mix(foot+1.4,-0.4,h)+0.9*sin(h*3.14159);
		vec2 fall=vec2(z*0.083,y*0.083+clock*0.42);
		float rough=lump(fall)+0.35*lump2(fall*2.7+vec2(0.31,clock*0.25));
		float lip=smoothstep(0.80,1.0,h);
		return vec3(mix(clear,white,b)+rough*mix(0.35+1.3*lip,2.6,b)*smoothstep(0.0,0.12,h),y+rough*(0.8*b+0.9*lip)*h,z);
	}
	float t=(s-FACE)/(1.0-FACE);
	float back=30.0*t+130.0*t*t*t;    // m behind the crest
	float near=exp(-back/4.5);
	float y=tall*clamp(1.05-back/90.0,0.25,1.0)*(1.0-smoothstep(122.0,160.0,back));
	vec2 drift=vec2(-back*0.05-clock*0.05,z*0.05);
	float chop=(texture(slopes,drift).b-0.5)*3.4*(1.0-0.6*near)*exp(-back/70.0)+0.5*sin(back*0.22-clock*1.3+0.8*sin(z*0.13))*exp(-back/60.0);
	float rough=lump(vec2(z*0.083,-back*0.083+clock*0.42))+0.35*lump2(vec2(z*0.083,-back*0.083)*2.7+vec2(0.31,clock*0.25));
	float edge=mix(0.2+2.1,-0.4,b)+rough*mix(1.65,2.6,b);
	return vec3(mix(-back,edge-back,near),mix(y+chop,top+rough*(0.8*b+0.9)-back*0.15,near),z);
}
void vertex(){
	float w=UV.x*2.0-1.0;
	float z=26.0*w+78.0*w*w*w;
	float s=UV.y;
	vec3 p=place(s,z);
	float d=s<FACE?0.006:0.004;
	float s2=(s<FACE&&s+d>FACE)||s+d>1.0?s-d:s+d;
	vec3 along=normalize((place(s2,z)-p)*sign(s2-s));
	vec3 across=normalize(place(s,z+0.35)-place(s,z-0.35));
	VERTEX=p;
	NORMAL=normalize(cross(along,across));
	at=p;
	part=s;
	broken=breaking(z);
	arc=s<RUN?(s/RUN-1.0)*6.5:s<FACE?(s-RUN)/(FACE-RUN)*11.5:11.5+30.0*(s-FACE)/(1.0-FACE)+130.0*pow((s-FACE)/(1.0-FACE),3.0);
	high=clamp((s-RUN)/(FACE-RUN),0.0,1.0);
	to_up=(MODELVIEW_MATRIX*vec4(along,0.0)).xyz;
	to_side=(MODELVIEW_MATRIX*vec4(across,0.0)).xyz;
}
void fragment(){
	bool ahead=part<RUN;
	bool front=part<FACE;
	float past=front?0.0:max(0.0,-at.x);
	// the way the picture lies on the water: up the face, back along the water behind it
	float up=arc;
	float torn=clamp(broken+(textureLod(lace,vec2(at.z,arc)*0.11,2.0).b-0.5)*1.1*smoothstep(0.0,0.25,broken)*smoothstep(1.0,0.6,broken),0.0,1.0);
	vec2 rise=vec2(at.z*0.062,up*0.040-clock*0.30);          // clear water is drawn up the face
	vec2 fall=vec2(at.z*0.083,up*0.083+clock*0.42);          // white water comes down it
	vec2 flat_=vec2(at.z*0.062,at.x*0.062+clock*0.05);
	float tumble=ahead?1.0:(front?max(torn,smoothstep(0.78,0.97,high)):exp(-past/5.0));
	vec2 uv=mix(front?rise:flat_,fall,step(0.5,tumble));
	vec3 net=texture(lace,front?rise*vec2(1.0,0.62):flat_).rgb;
	vec3 net2=texture(lace,(front?rise:flat_)*2.3+vec2(0.37,0.11)).rgb;
	vec3 mass=texture(lace,fall).rgb;
	vec3 mass2=texture(lace,fall*2.7+vec2(0.31,clock*0.25)).rgb;
	// how much of the surface is foam
	float cover=ahead?0.80:(front?max(max(torn*1.15,smoothstep(0.74,0.95,high)*1.1),1.0-smoothstep(0.05,0.24,high))+0.36:0.20+0.95*exp(-past/9.0)+0.16*exp(-past/45.0));
	float web=max(net.r,0.75*net2.r)*(0.55+0.9*net.b);
	float foam=smoothstep(1.02-cover,1.30-cover,web);
	float solid=smoothstep(1.16-cover,1.52-cover,0.62*mass.b+0.38*mass2.b+0.25);
	foam=clamp(max(foam*0.90,solid),0.0,1.0);
	float body=0.58*mass.b+0.30*mass2.b+0.12*mass2.g;         // height of the foam, for its shade
	// slopes of the surface
	vec2 wave=texture(slopes,front?rise*1.3:flat_).rg+texture(slopes,(front?rise*1.3:flat_)*3.1+vec2(0.021,-0.033)*clock).rg*0.8-0.9;
	float bx=texture(lace,fall+vec2(0.012,0.0)).b*0.6+texture(lace,(fall+vec2(0.012,0.0))*2.7+vec2(0.31,clock*0.25)).b*0.4-0.6*mass.b-0.4*mass2.b;
	float by=texture(lace,fall+vec2(0.0,0.012)).b*0.6+texture(lace,(fall+vec2(0.0,0.012))*2.7+vec2(0.31,clock*0.25)).b*0.4-0.6*mass.b-0.4*mass2.b;
	vec2 lean=mix(wave*(front?0.75:0.95),vec2(bx,by)*4.0,foam);
	float side=FRONT_FACING?1.0:-1.0;
	NORMAL=normalize(NORMAL-(to_side*lean.x+to_up*lean.y)*side);
	// clear water: dark and green where it is deep, lit through where the crest is thin
	vec3 n_w=normalize((INV_VIEW_MATRIX*vec4(NORMAL,0.0)).xyz);
	vec3 v_w=normalize((INV_VIEW_MATRIX*vec4(VIEW,0.0)).xyz);
	float thin=front?smoothstep(0.30,1.0,high)*(1.0-torn*0.5):exp(-past/7.0)*0.7;
	float against=pow(clamp(dot(-v_w,to_sun)*0.5+0.5,0.0,1.0),2.0);
	vec3 deep=mix(vec3(0.022,0.105,0.118),vec3(0.060,0.235,0.225),clamp(0.45+lean.y*0.45+(net.b-0.5)*0.5,0.0,1.0));
	vec3 glow=vec3(0.105,0.375,0.320)*thin*(0.55+0.9*against);
	vec3 ray=reflect(-v_w,n_w);
	vec2 sky_at=vec2(atan(ray.x,-ray.z)/6.2831853+0.5,clamp(1.0-asin(clamp(abs(ray.y),0.0,1.0))/1.570796,0.002,0.995));
	vec3 sky=pow(textureLod(pano,sky_at,1.5).rgb,vec3(2.2))*1.55;
	float mirror=0.04+0.96*pow(1.0-clamp(abs(dot(n_w,v_w)),0.0,1.0),5.0);
	vec3 half_=normalize(v_w+to_sun);
	float glint=pow(max(dot(n_w,half_),0.0),320.0)*5.0;
	vec3 clear=mix(deep+glow,sky,clamp(mirror,0.0,0.85))+vec3(1.0,0.94,0.82)*glint;
	ALBEDO=mix(vec3(0.0),vec3(0.60,0.62,0.63)*mix(0.55,1.0,smoothstep(0.22,0.70,body)),foam);
	EMISSION=clear*(1.0-foam)+vec3(0.400,0.440,0.455)*foam*mix(0.66,1.22,smoothstep(0.22,0.62,body))*mix(1.0,0.16,clamp(dot(n_w,to_sun)*1.3+0.25,0.0,1.0));
	ROUGHNESS=mix(0.30,0.92,foam);
	SPECULAR=0.12*foam;
	float rim=ahead?smoothstep(0.0,0.9,part/RUN+(net.r-0.5)*0.9):1.0;
	ALPHA=clamp(rim*mix(ahead?0.55:0.985,1.0,foam),0.0,1.0);
}
