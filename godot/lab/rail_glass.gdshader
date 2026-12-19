shader_type spatial;
uniform sampler2D panorama : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D grain : filter_linear_mipmap, repeat_enable;
void fragment(){
	vec3 r=(INV_VIEW_MATRIX*vec4(reflect(-VIEW,NORMAL),0.0)).xyz;
	vec2 uv=vec2(atan(r.x,-r.z)/6.2831853+0.5,0.5-asin(clamp(r.y,-1.0,1.0))/3.141593);
	float dust=smoothstep(0.43,0.76,texture(grain,UV*vec2(1.6,0.3)).r);
	float fres=pow(1.0-clamp(dot(NORMAL,VIEW),0.0,1.0),3.0);
	vec3 sky=textureLod(panorama,uv,1.5+dust*1.7).rgb;
	ALPHA=clamp(0.29+0.5*fres+0.09*dust,0.2,0.87);
	ALBEDO=vec3(0.014,0.032,0.039)+dust*0.024;
	ROUGHNESS=0.077+dust*0.16;
	SPECULAR=0.66;
	EMISSION=sky*vec3(0.73,0.87,0.96)*(0.45+0.46*fres);
}
