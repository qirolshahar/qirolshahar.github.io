shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_mix, shadows_disabled;
uniform sampler2D grain : filter_linear_mipmap, repeat_enable;
uniform vec4 color_a : source_color;
uniform vec4 color_b : source_color;
uniform float alpha_scale;
uniform float phase;
uniform float floor_y=-1000.0;      // where the ground cuts them, they fade
varying float above;
void vertex(){
	// Place in view space without relying on a particle clock or facing in world space.
	vec3 origin=MODELVIEW_MATRIX[3].xyz;
	vec2 size_xy=vec2(length(MODEL_MATRIX[0].xyz),length(MODEL_MATRIX[1].xyz));
	VERTEX=vec3(VERTEX.xy*size_xy,VERTEX.z);
	MODELVIEW_MATRIX=mat4(vec4(1.,0.,0.,0.),vec4(0.,1.,0.,0.),vec4(0.,0.,1.,0.),vec4(origin,1.));
	above=((INV_VIEW_MATRIX*vec4(origin+VERTEX,1.0)).y-floor_y)/max(0.4,0.22*size_xy.y);
}
void fragment(){
	vec2 st=UV-0.5;
	float d=dot(st,st)*4.0;
	float fine=texture(grain,UV*0.49+vec2(phase*0.09,phase*0.13)).r;
	float shape=texture(grain,UV*0.45+vec2(phase*0.02,phase*0.22)).r;
	float f=0.65*shape+0.35*fine;
	float density=(1.0-smoothstep(0.0,0.97,d))*smoothstep(0.19,0.73,f);
	ALBEDO=mix(color_a.rgb,color_b.rgb,clamp(f+0.24-0.44*UV.y,0.,1.));
	ALPHA=density*alpha_scale*clamp(above,0.0,1.0);
}
