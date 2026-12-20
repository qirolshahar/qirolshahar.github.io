shader_type spatial;
render_mode diffuse_burley,specular_schlick_ggx;
uniform mat4 to_car;
varying vec3 p;
void vertex(){
	p=(to_car*vec4(VERTEX,1.0)).xyz;
}
void fragment(){
	// Body coordinates in metres. Only the enamel surfaces get the inlay.
	float x=abs(p.x);
	float aa=max(fwidth(x),0.0001);
	float stripe=1.0-smoothstep(0.083-aa,0.083+aa,abs(x-0.136));
	float pin=1.0-smoothstep(0.008-aa,0.008+aa,abs(x-0.251));
	float mask=max(stripe,pin*0.86);
	if(mask<0.008)discard;
	ALBEDO=mix(vec3(0.63,0.68,0.74),vec3(0.016,0.072,0.45),mask);
	METALLIC=0.42;
	ROUGHNESS=0.195;
	CLEARCOAT=0.89;
	CLEARCOAT_ROUGHNESS=0.09;
}
