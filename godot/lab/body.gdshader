shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
uniform vec4 tint : source_color = vec4(1.0);
uniform sampler2D original : source_color, hint_default_white, filter_linear_mipmap_anisotropic;
uniform sampler2D panorama : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D grain : filter_linear_mipmap, repeat_enable;
uniform mat4 to_body;
uniform mat4 from_body;
uniform vec3 crush;
uniform float nose;
uniform float roof;
uniform float metal;
uniform float rough;
uniform bool glazing;
uniform bool paint;
uniform bool lamp;
uniform bool brake_lamp;
varying float strain;
varying vec3 rest;
void vertex(){
	vec3 p=(to_body*vec4(VERTEX,1.0)).xyz;
	rest=p;
	float front=smoothstep(0.05,nose,p.x);
	float band=smoothstep(-0.42,nose-0.25,p.x);
	float side=smoothstep(-1.2,0.65,p.z);
	float folds=sin(20.1*p.z+4.3*p.y)*cos(p.x*5.1);
	float buckle=min(1.0,crush.x)*smoothstep(0.30,0.75,p.y);
	float ridge=1.0-smoothstep(0.0,0.76,abs(p.x-0.61*nose+0.19*p.z*p.z));
	float pleat=0.68-abs(sin(9.7*p.x+2.6*p.z+2.1*p.y));
	p.x-=crush.x*(front*0.78+band*0.22);
	p.y+=buckle*(ridge*(0.36+0.19*pleat)+front*0.16*pleat);
	p.z+=front*min(1.0,crush.x)*(0.14*sign(p.z)+0.11*pleat+0.04*folds);
	float h=clamp(p.y/roof,0.0,1.0);
	p.y-=crush.y*pow(h,1.12);
	p.z+=min(1.0,crush.y)*(0.19*sign(p.z)+0.075*folds)*sin(h*3.14159);
	p.x+=crush.y*(0.15*sin(p.x*1.8)+0.05*folds)*h;
	p.z-=crush.z*side*(1.0+0.16*folds);
	p.y+=crush.z*side*(0.12+0.07*pleat);
	strain=clamp((front+0.22*ridge)*crush.x+h*crush.y+side*crush.z,0.0,1.0);
	VERTEX=(from_body*vec4(p,1.0)).xyz;
}
void fragment(){
	vec3 base=texture(original,UV).rgb*tint.rgb;
	vec2 local_uv=vec2(rest.x+0.43*rest.z,rest.y+0.76*rest.z);
	float grit=texture(grain,local_uv*0.86).r;
	float scrape=smoothstep(0.40,0.95,strain)*smoothstep(0.50,0.68,texture(grain,local_uv*vec2(0.52,5.6)).r);
	float dirt=(1.0-smoothstep(0.04,0.62,rest.y))*smoothstep(0.38,0.78,grit);
	float split=0.0;
	if(glazing){
		vec2 cell=local_uv*vec2(7.0,9.0)+0.19*sin(local_uv.yx*26.0);
		vec2 panel=fract(cell)-0.5;
		float crack=max(abs(panel.x),abs(panel.y));
		float seed=fract(sin(dot(floor(cell),vec2(12.23,33.04)))*391.39);
		split=smoothstep(0.469,0.496,crack)*smoothstep(0.06,0.39,strain+0.09*crush.x);
		if(strain>0.32+seed*0.4) discard;
	}
	vec3 face=cross(dFdx(VERTEX),dFdy(VERTEX));
	face=face/max(0.00000001,length(face));
	if(dot(face,NORMAL)<0.0)face=-face;
	NORMAL=normalize(mix(NORMAL,face,strain*0.82));
	vec3 n=normalize((INV_VIEW_MATRIX*vec4(NORMAL,0.0)).xyz);
	vec3 v=normalize((INV_VIEW_MATRIX*vec4(VIEW,0.0)).xyz);
	float fres=pow(1.0-clamp(dot(n,v),0.0,1.0),4.0);
	vec3 r=reflect(-v,n);
	vec2 uv=vec2(atan(r.x,-r.z)/6.2831853+0.5,0.5-asin(clamp(r.y,-1.0,1.0))/3.141593);
	vec3 env=textureLod(panorama,uv,1.12+strain*3.6).rgb;
	env=mix(vec3(0.048,0.062,0.072),env,smoothstep(-0.35,0.08,r.y));
	env*=vec3(0.80,0.90,1.0);
	float coat=paint?0.085+0.37*fres:(glazing?0.19+0.44*fres:0.0);
	float wheel_spray=(1.0-smoothstep(0.07,0.54,rest.y))*smoothstep(0.32,0.56,texture(grain,local_uv*vec2(1.1,3.3)).r);
	if(paint) {
		dirt=max(dirt,wheel_spray*0.81);
		base*=0.91+0.075*grit;
	}
	if(glazing) base*=0.68;
	ALBEDO=mix(mix(base,vec3(0.16,0.13,0.11),dirt*0.34),vec3(0.25,0.26,0.26),scrape*0.8);
	ROUGHNESS=clamp(rough+0.27*strain+0.23*dirt+0.12*scrape,0.04,1.0);
	METALLIC=metal;
	CLEARCOAT=paint?0.72:0.08;
	CLEARCOAT_ROUGHNESS=0.12;
	EMISSION=env*coat*(1.0-0.85*strain-0.12*dirt)+vec3(0.49,0.60,0.63)*split;
	if(lamp) EMISSION=vec3(0.72,0.91,1.0)*(1.0-strain)*1.55;
	if(brake_lamp) EMISSION=vec3(1.0,0.029,0.004)*(1.0-strain)*1.3;
}
