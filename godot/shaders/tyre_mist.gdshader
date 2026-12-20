shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_mix;
varying float intensity;
varying float seed;
varying vec3 hue;
void vertex(){
	intensity=INSTANCE_CUSTOM.x;
	seed=INSTANCE_CUSTOM.y;
	hue=COLOR.rgb;
}
float random_cell(vec2 q){
	return fract(52.982*fract(dot(q,vec2(0.06711,0.00584))));
}
float mist(vec2 q){
	vec2 i=floor(q);
	vec2 t=smoothstep(vec2(0.0),vec2(1.0),fract(q));
	return mix(mix(random_cell(i),random_cell(i+vec2(1,0)),t.x),
		mix(random_cell(i+vec2(0,1)),random_cell(i+vec2(1,1)),t.x),t.y);
}
void fragment(){
	float tail=UV.y;
	float x=abs(UV.x-0.5)*2.0;
	float cloud=mist(vec2(UV.x*4.2+seed,tail*9.0-TIME*12.0));
	float edge=1.0-smoothstep(0.03,0.20+0.79*tail,x+0.055*cloud);
	float density=smoothstep(0.0,0.1,tail)*(1.0-smoothstep(0.13,1.0,tail));
	ALBEDO=hue;
	ALPHA=intensity*edge*density*(0.075+0.21*cloud);
}
