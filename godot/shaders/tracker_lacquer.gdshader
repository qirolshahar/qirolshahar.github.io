shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
// Intact, smooth black automotive lacquer. One material pass, so it
// cannot fight with the same body's depth as the old overlay did.
uniform sampler2D panorama : source_color,filter_linear_mipmap,repeat_enable;
uniform sampler2D next_refl : source_color,filter_linear_mipmap,repeat_enable;
uniform float next_k=0.0;
uniform float strips=1.0;            // the soft street-light bars in the lacquer; none up in the mountains
uniform vec3 base_tint : source_color = vec3(0.018,0.020,0.024);
uniform bool tinted_glass=false;
uniform float reflection_strength=0.78;
uniform float roughness_value=0.14;
// Opt-in for the painted body only. Glass and black chrome use the original values.
uniform float body_polish : hint_range(0.0,1.0)=0.0;
uniform float scene_light=1.0;
void fragment(){
	float polish=tinted_glass?0.0:body_polish;
	vec3 n=normalize((INV_VIEW_MATRIX*vec4(NORMAL,0.0)).xyz);
	vec3 v=normalize((INV_VIEW_MATRIX*vec4(VIEW,0.0)).xyz);
	vec3 r=reflect(-v,n);
	float face=clamp(dot(n,v),0.0,1.0);
	float fres=0.065+0.935*pow(1.0-face,4.0);
	vec2 uv=vec2(atan(r.x,-r.z)/6.2831853+0.5,0.5-asin(clamp(r.y,-1.0,1.0))/3.1415927);
	vec3 env=textureLod(panorama,uv,tinted_glass?0.65:mix(1.6,0.45,polish)).rgb;
	if(next_k>0.0) env=mix(env,textureLod(next_refl,uv,tinted_glass?0.65:mix(1.6,0.45,polish)).rgb,next_k);
	// Downward rays see dark asphalt; sky reflections stay smooth and tinted.
	env=mix(env*0.70,vec3(0.045,0.052,0.060),1.0-smoothstep(-0.42,-0.10,r.y));
	// Keep the paint nearly black; brighten only the real sky and lit architecture highlights.
	float highlight=smoothstep(0.22,0.76,max(max(env.r,env.g),env.b));
	env*=1.0+polish*highlight*0.22;
	vec2 horiz=normalize(r.xz+vec2(0.000001));
	float left=pow(max(dot(horiz,normalize(vec2(-0.7,0.72))),0.0),10.0)*exp(-pow((r.y-0.44)/0.055,2.0));
	float right=pow(max(dot(horiz,normalize(vec2(1.0,-0.15))),0.0),12.0)*exp(-pow((r.y-0.37)/0.043,2.0));
	vec3 strip=strips*(left*vec3(0.98,0.86,0.67)+right*vec3(0.76,0.86,1.0));
	ALBEDO=tinted_glass?vec3(0.004,0.006,0.008):base_tint;
	METALLIC=tinted_glass?0.05:mix(0.16,0.28,polish);
	ROUGHNESS=roughness_value;
	SPECULAR=tinted_glass?0.08:mix(0.55,0.65,polish);
	CLEARCOAT=tinted_glass?0.22:0.95;
	CLEARCOAT_ROUGHNESS=mix(0.075,0.045,polish);
	EMISSION=(env*(0.06+0.44*fres)+strip*(0.095+0.38*fres)*(1.0+0.12*polish))*reflection_strength*scene_light*(tinted_glass?0.22:1.0);
}
