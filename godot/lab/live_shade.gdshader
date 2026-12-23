shader_type spatial;
render_mode cull_disabled,unshaded;
// The car's net itself, drawn for the shadow map only.
#include "res://lab/fe.gdshaderinc"
#include "res://lab/live.gdshaderinc"
void vertex(){
	vec3 p=VERTEX,n=vec3(0.0,1.0,0.0);
	float wear=0.0;
	fe_rest=p;
	if(live_on)live_deform(p,n,CUSTOM0,wear);
	live_moved=p-VERTEX;
	live_corner=live_moved;
	live_home=VERTEX;
	VERTEX=live_on?live_keep(p,MODEL_MATRIX):p;
	fe_work=wear;
	FE_SHADE;
}
void fragment(){
	if(live_on&&(fe_work>4.0||live_parted(fe_rest)||fe_torn(dFdx(fe_rest),dFdy(fe_rest),dFdx(VERTEX),dFdy(VERTEX),2.1)))discard;
	ALBEDO=vec3(0.0);
}
