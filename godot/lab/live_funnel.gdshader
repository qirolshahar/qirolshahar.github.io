shader_type spatial;
render_mode cull_disabled, blend_mix, depth_draw_never, unshaded, shadows_disabled;
// One skin of the whirlwind: dust drawn up in a spiral, torn at its edges, thin where one looks through it.
uniform sampler2D grain : filter_linear_mipmap, repeat_enable;
uniform float clock;
uniform float spin=0.3;             // turns a second the dust of this skin makes
uniform float reach=57.0;           // m from the ground to the cloud
uniform float seed=0.0;
uniform float dense=0.8;
uniform vec3 dark : source_color=vec3(0.23,0.21,0.19);
uniform vec3 lit : source_color=vec3(0.60,0.56,0.50);
varying float up;
void vertex(){
	up=clamp((VERTEX.y+reach*0.5)/reach,0.0,1.0);
	float y=up*reach;
	// the trunk leans and snakes
	VERTEX.x+=1.5*sin(y*0.115-clock*0.9+seed*0.4)*smoothstep(0.0,0.3,up);
	VERTEX.z+=1.2*cos(y*0.093-clock*0.7+seed*0.4)*smoothstep(0.0,0.3,up);
	float lump=textureLod(grain,vec2(UV.x-clock*spin,up*1.6-clock*0.13+seed),5.0).r-0.49;
	VERTEX.xz*=1.0+lump*1.5;
}
void fragment(){
	vec2 st=vec2(UV.x*2.0-clock*spin*2.0,up*1.35-clock*0.17+seed)+vec2(up*0.9,0.0);
	float wide=texture(grain,st*vec2(1.0,0.62),2.0).r;
	float fine=texture(grain,st*vec2(4.0,1.7)+vec2(0.0,-clock*0.11),1.5).r;
	float n=0.60*wide+0.40*fine;
	float facing=abs(dot(normalize(NORMAL),VIEW));
	float body=smoothstep(0.05,0.62,facing);
	float torn=smoothstep(0.36,0.60,n+0.10*(1.0-up));
	vec3 l=normalize((VIEW_MATRIX*vec4(0.45,0.55,0.35,0.0)).xyz);
	float sun=0.5+0.5*dot(normalize(NORMAL),l);
	ALBEDO=mix(dark,lit,clamp(sun*0.75+(n-0.49)*1.9,0.0,1.0));
	ALPHA=clamp(torn*body*dense,0.0,1.0)*smoothstep(0.0,0.05,up)*(1.0-0.75*smoothstep(0.72,1.0,up));
}
