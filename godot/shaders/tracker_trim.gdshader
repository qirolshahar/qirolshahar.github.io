shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx, shadows_disabled;
uniform bool tyre=false;
uniform sampler2D emboss : filter_linear_mipmap,repeat_disable;
varying vec3 lp;
void vertex(){lp=VERTEX;}
float rnd(vec3 p){return fract(sin(dot(p,vec3(127.1,311.7,74.7)))*43758.5453);}
void fragment(){
	float fine=rnd(floor(lp*2200.0));
	float broad=rnd(floor(lp*48.0));
	float pebble=(fine*.60+broad*.40);
	float raised=0.;
	if(tyre){
		vec2 uv=lp.xy/.65+.5;
		raised=texture(emboss,vec2(uv.x,1.-uv.y)).r*smoothstep(.055,.092,abs(lp.z));
	}
	vec3 base=tyre?vec3(.060,.064,.069):vec3(.043,.046,.050);
	ALBEDO=base*(.87+.22*pebble)+vec3(.085)*raised;
	METALLIC=0.;
	ROUGHNESS=tyre?.84:.69;
	SPECULAR=tyre?.24:.33;
	EMISSION=base*.10+vec3(.015)*raised;
	NORMAL=normalize(NORMAL+vec3((fine-.5)*.014,(broad-.5)*.010,0.));
}
