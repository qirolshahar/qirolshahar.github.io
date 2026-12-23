shader_type spatial;
render_mode cull_disabled;
uniform sampler2D panorama : source_color,filter_linear_mipmap_anisotropic,repeat_enable;
uniform float night=0.0;
varying float room;
void vertex(){room=INSTANCE_CUSTOM.r;}
void fragment(){
 vec3 wn=normalize((INV_VIEW_MATRIX*vec4(NORMAL,0.0)).xyz);
 vec3 wv=normalize((INV_VIEW_MATRIX*vec4(VIEW,0.0)).xyz);
 vec3 r=reflect(-wv,wn);
 vec2 uv=vec2(atan(r.x,-r.z)/6.2831853+0.5,0.5-asin(clamp(r.y,-1.0,1.0))/3.1415927);
 float f=0.15+0.85*pow(1.0-clamp(abs(dot(NORMAL,VIEW)),0.0,1.0),4.0);
 vec3 sky=textureLod(panorama,uv,1.0).rgb;
 ALBEDO=vec3(0.025,0.035,0.047);
 METALLIC=0.25;
 ROUGHNESS=0.105;
 EMISSION=sky*(0.22+0.53*f)*(1.0-0.85*night)+vec3(0.60,0.32,0.13)*night*smoothstep(0.42,0.54,room)*0.7;
}
