shader_type spatial;
render_mode cull_disabled;
// Wheels of a car with finite-element load cases: plain PBR, deformed like the body.
#include "res://lab/fe.gdshaderinc"
uniform vec4 tint:source_color=vec4(1.0);
uniform sampler2D albedo_map:source_color,hint_default_white,filter_linear_mipmap_anisotropic;
uniform sampler2D orm_map:hint_default_white,filter_linear_mipmap;
uniform float metal=0.0;
uniform float rough=0.6;
uniform bool rubber=false;
void vertex(){
	vec3 fp=VERTEX,fn=NORMAL,fr=VERTEX+fe_origin;
	float fw=0.0;
	if(fe_on)fe_deform(fp,fn,CUSTOM0,fr,fw,FE_SUN);
	VERTEX=fp;
	NORMAL=fn;
	fe_rest=fr;
	fe_work=fw;
	FE_SHADE;
}
void fragment(){
	if(fe_on&&fe_torn(dFdx(fe_rest),dFdy(fe_rest),dFdx(VERTEX),dFdy(VERTEX),2.6))discard;
	vec3 orm=texture(orm_map,UV).rgb;
	ALBEDO=tint.rgb*texture(albedo_map,UV).rgb;
	METALLIC=metal*orm.b;
	ROUGHNESS=clamp(rough*orm.g+0.25*fe_work*step(0.3,metal),0.05,1.0);
	// light bounced off the road, which reaches a wheel under a plate or a sill as well
	float up=0.5+0.5*(INV_VIEW_MATRIX*vec4(NORMAL,0.0)).y;
	EMISSION=ALBEDO*mix(0.10,0.05,up)*(1.0+3.0*METALLIC);
}
