shader_type spatial;
render_mode cull_disabled,unshaded;
// The computed surface of a car with finite-element cases, drawn for the shadow map only.
#include "res://lab/fe.gdshaderinc"
void vertex(){
	vec3 fp=VERTEX,fn=NORMAL,fr=VERTEX+fe_origin;
	float fw=0.0;
	if(fe_on)fe_deform(fp,fn,CUSTOM0,fr,fw,true);
	VERTEX=fp;
	fe_rest=fr;
	fe_work=fw;
	FE_SHADE;
}
void fragment(){
	if(fe_on&&fe_torn(dFdx(fe_rest),dFdy(fe_rest),dFdx(VERTEX),dFdy(VERTEX),2.6))discard;
	ALBEDO=vec3(0.0);
}
