shader_type canvas_item;
render_mode unshaded, blend_disabled;
// Composite in the same colour space as the final HUD-free camera image.
// A half-size camera supplies coverage only. Never resample the subject
// through a second 3D lighting or tonemapping pass.
uniform sampler2D scene_map : hint_screen_texture, filter_linear, repeat_disable;
uniform sampler2D subject : filter_linear, repeat_disable;
void fragment(){
	vec2 uv=SCREEN_UV;
	vec3 centre=texture(scene_map,uv).rgb;
	float mask=texture(subject,uv).a;
	vec3 rgb=centre;
	if(mask<0.995){
		vec3 total=centre;
		float weight=1.0;
		float radius=clamp(0.006/SCREEN_PIXEL_SIZE.y,2.0,8.0);
		for(int i=0;i<18;i++){
			float angle=2.399963*float(i);
			vec2 offset=vec2(cos(angle),sin(angle))*sqrt((float(i)+0.5)/18.0);
			vec2 loc=uv+offset*SCREEN_PIXEL_SIZE*radius;
			vec3 c=texture(scene_map,loc).rgb;
			float gate=1.0-smoothstep(0.01,0.36,texture(subject,loc).a);
			float w=gate*(1.0+0.38*smoothstep(0.58,1.0,max(c.r,max(c.g,c.b))));
			total+=c*w;
			weight+=w;
		}
		rgb=mix(total/weight,centre,smoothstep(0.03,0.74,mask));
	}
	COLOR=vec4(rgb,1.0);
}
