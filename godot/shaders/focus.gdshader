shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, depth_test_disabled, fog_disabled, shadows_disabled;
uniform sampler2D scene_map : hint_screen_texture, filter_linear_mipmap, repeat_disable;
uniform sampler2D depth_map : hint_depth_texture, filter_nearest, repeat_disable;
uniform float subject_m = 2.3;
void vertex(){
	POSITION=vec4(VERTEX.xy,1.0,1.0);
}
float metres(float raw,mat4 inv_p,float far_clip){
	vec4 p=inv_p*vec4(0.0,0.0,mix(far_clip,1.0,raw),1.0);
	return -p.z/max(0.00001,p.w);
}
void fragment(){
	vec2 uv=SCREEN_UV;
	float z=metres(textureLod(depth_map,uv,0.0).r,INV_PROJECTION_MATRIX,CLIP_SPACE_FAR);
	// Circle of confusion scales with image height, not render resolution.
	float coc=smoothstep(0.18,0.92,1.0-subject_m/max(z,0.01));
	vec3 rgb=textureLod(scene_map,uv,0.0).rgb;
	if(coc>0.01){
		float px=VIEWPORT_SIZE.y*0.0085*coc;
		vec3 accum=rgb;
		float weights=1.0;
		for(int i=0;i<16;i++){
			float angle=2.399963*float(i);
			vec2 sample_uv=uv+vec2(cos(angle),sin(angle))*sqrt((float(i)+0.5)/16.0)*px/VIEWPORT_SIZE;
			float other=metres(textureLod(depth_map,sample_uv,0.0).r,INV_PROJECTION_MATRIX,CLIP_SPACE_FAR);
			float w=smoothstep(1.12,1.47,other/subject_m);
			vec3 c=textureLod(scene_map,sample_uv,clamp(log2(max(px,1.0))-1.25,0.0,1.7)).rgb;
			w*=1.0+0.58*smoothstep(0.62,1.0,max(c.r,max(c.g,c.b)));
			accum+=w*c;
			weights+=w;
		}
		rgb=accum/weights;
	}
	ALBEDO=rgb*(1.0-0.095*smoothstep(0.12,0.5,dot(uv-0.5,uv-0.5)));
	ALPHA=1.0;
}
