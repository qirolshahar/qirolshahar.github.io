shader_type spatial;
render_mode skip_vertex_transform, unshaded, cull_disabled, depth_draw_never, blend_mix, shadows_disabled, fog_disabled;
// Dust, tyre smoke, steam, black smoke and flames: soft puffs that slow down in the air, grow and thin out. Columns of an
// instance: speed | born, life, size | rise m/s, ground, kind+chance. Origin: birthplace.
uniform sampler2D grain:filter_linear_mipmap,repeat_enable;
uniform float now=0.0;
uniform vec3 wind=vec3(0.35,0.0,0.22);
varying float age;
varying float dice;
varying flat int kind;
varying vec2 st;
varying vec3 at;
varying flat vec2 soft;      // height of the ground, how far from it the puff begins to show
varying flat float stand;    // how upright a flame looks from here: 1 from the side, 0 from above
uniform vec4 room=vec4(-9999.0,9999.0,999.0,999.0);      // from x, to x, half width, height of the walls
void vertex(){
	float t=now-MODEL_MATRIX[1].x,life=MODEL_MATRIX[1].y,size=MODEL_MATRIX[1].z;
	kind=int(MODEL_MATRIX[2].z+0.001);
	dice=fract(MODEL_MATRIX[2].z+0.001);
	age=t/life;
	st=UV-0.5;
	stand=smoothstep(0.25,0.85,length((VIEW_MATRIX*vec4(0.0,1.0,0.0,0.0)).xy));
	if(t<0.0||age>1.0||size<=0.0)VERTEX=vec3(0.0,0.0,2.0);
	else{
		float slow=(1.0-exp(-2.6*t))/2.6;
		vec3 p=MODEL_MATRIX[3].xyz+MODEL_MATRIX[0].xyz*slow+wind*t*smoothstep(0.0,1.0,t)+vec3(0.0,MODEL_MATRIX[2].x*t,0.0);
		float grown=size*(kind==4?1.0-0.55*age:(0.45+1.75*sqrt(age)));
		float a=kind==4?(dice-0.5)*0.5+(1.0-stand)*dice*6.2831853:dice*6.2831853+(dice-0.5)*t*0.7;      // a flame stands, everything else tumbles
		vec2 q=mat2(vec2(cos(a),sin(a)),vec2(-sin(a),cos(a)))*(VERTEX.xy*vec2(1.0,kind==4?mix(1.1,1.9,stand):1.0))*grown;
		VERTEX=(VIEW_MATRIX*vec4(p,1.0)).xyz+vec3(q,0.0);
		at=(INV_VIEW_MATRIX*vec4(VERTEX,1.0)).xyz;
		soft=vec2(MODEL_MATRIX[2].y,0.34*grown);
	}
}
void fragment(){
	vec2 g=st*0.42+vec2(dice*7.3,dice*3.1);
	vec2 bend=vec2(texture(grain,g+vec2(0.0,now*0.05)).r,texture(grain,g.yx-vec2(now*0.04,0.0)).r)-0.5;
	float n=0.62*texture(grain,g*1.3+bend*0.35).r+0.38*texture(grain,g*3.1-bend*0.2).r;
	float d=length(st+bend*0.17)*2.0;
	float body=1.0-smoothstep(0.12,1.0,d);
	float thin=smoothstep(0.10+0.55*age,0.55+0.6*age,n*0.75+body*0.55);
	float on=smoothstep(0.0,0.06,age)*(1.0-smoothstep(0.35,1.0,age));
	float top=clamp(0.62-st.y*0.8+(n-0.5)*0.7,0.0,1.0);
	vec3 dark,light;
	float thick;
	if(kind==0){dark=vec3(0.23,0.20,0.17);light=vec3(0.55,0.50,0.43);thick=0.62;}
	else if(kind==1){dark=vec3(0.36,0.37,0.38);light=vec3(0.74,0.75,0.76);thick=0.50;}
	else if(kind==2){dark=vec3(0.48,0.51,0.54);light=vec3(0.90,0.92,0.94);thick=0.55;}
	else if(kind==3){dark=vec3(0.022,0.021,0.021);light=vec3(0.17,0.16,0.15);thick=0.68;}
	else{dark=vec3(0.62,0.60,0.56);light=vec3(0.86,0.85,0.82);thick=0.42;}
	ALBEDO=mix(dark,light,clamp(top,0.0,1.0));
	// no hard edge where the card enters the ground or a wall
	float clear=smoothstep(0.0,soft.y,at.y-soft.x);
	if(at.y<room.w)clear*=smoothstep(0.0,soft.y,min(room.z-abs(at.z),min(room.y-at.x,at.x-room.x)));
	ALPHA=clamp(thin*body*1.6,0.0,1.0)*on*thick*clear;
	if(kind==4){
		// a tongue of fire: broad at the foot, torn by the draught towards the tip
		float h=0.5-st.y;
		float lick=0.6*texture(grain,vec2(st.x*0.45+dice*5.0,h*0.34+now*0.85+dice*3.0)).r+0.4*texture(grain,vec2(st.x*1.1+dice*2.0,h*0.8+now*1.7)).r;
		float x=abs(st.x+(lick-0.5)*0.55*h)*2.0;
		float half_width=mix(0.80,0.06,pow(h,0.75))*smoothstep(-0.35,0.25,h);
		float f=(1.0-smoothstep(half_width*0.25,half_width+0.02,x))*smoothstep(age*0.75,age*0.75+0.42,lick+0.42*(1.0-h))*smoothstep(0.0,0.24,h);
		// looked at from above it is a ragged patch of fire
		float r=length(st+bend*0.9)*2.0;
		f=mix((1.0-smoothstep(0.15,0.95,r))*smoothstep(age*0.7,age*0.7+0.4,n*0.85+0.40*(1.0-r)),f,stand);
		float hot=f*(1.0-0.75*mix(r,h,stand))*(0.55+0.9*lick);
		ALBEDO=mix(vec3(0.55,0.07,0.005),mix(vec3(0.98,0.33,0.03),vec3(1.0,0.84,0.46),smoothstep(0.50,0.95,hot)),smoothstep(0.05,0.55,hot));
		ALPHA=clamp(f*0.9,0.0,1.0)*smoothstep(0.0,0.16,age)*(1.0-smoothstep(0.45,1.0,age))*0.78*smoothstep(-0.02,soft.y*0.55,at.y-soft.x);
	}
}
