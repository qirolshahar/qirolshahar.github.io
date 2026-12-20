shader_type canvas_item;
render_mode unshaded, blend_disabled;
// Film pass before HUD. A restrained edge blur follows projected travel.
// Suppress it for stationary stands, during impact and when scrubbing.
uniform sampler2D scene_color : hint_screen_texture, filter_linear_mipmap, repeat_disable;
uniform vec2 smear;
uniform float focus;
void fragment(){
	vec2 uv=SCREEN_UV;
	vec2 q=uv-vec2(0.5,0.51);
	float edge=smoothstep(0.08,0.34,dot(q*vec2(0.82,1.55),q));
	float softness=focus*0.24*smoothstep(0.13,0.49,abs(q.y));
	vec3 c=textureLod(scene_color,uv,softness).rgb;
	vec2 d=(smear+q*length(smear)*0.31)*edge;
	if(dot(d,d)>0.0000004){
		c+=textureLod(scene_color,uv+d*0.33,softness).rgb;
		c+=textureLod(scene_color,uv-d*0.33,softness).rgb;
		c+=textureLod(scene_color,uv+d*0.75,softness).rgb;
		c+=textureLod(scene_color,uv-d*0.75,softness).rgb;
		c*=0.2;
	}
	// Limit sharpening to fine, low-contrast details outside motion trails.
	vec3 detail=c-textureLod(scene_color,uv,1.0).rgb;
	c+=clamp(detail,vec3(-0.035),vec3(0.035))*0.32*(1.0-edge);
	vec3 haze=textureLod(scene_color,uv,4.0).rgb;
	c+=max(haze-vec3(0.63),vec3(0.0))*0.12;
	float luma=dot(c,vec3(0.2126,0.7152,0.0722));
	c=mix(vec3(luma),c,0.96);
	c=c*(0.93+0.12*smoothstep(0.06,0.52,luma));
	c=mix(c,c*vec3(0.96,0.99,1.02)+vec3(0.008,0.012,0.014),1.0-smoothstep(0.0,0.48,luma));
	c=mix(c,c*vec3(1.0,0.974,0.935),smoothstep(0.5,1.0,luma));
	c*=1.0-0.088*smoothstep(0.06,0.52,dot(q,q));
	COLOR=vec4(clamp(c,vec3(0.0),vec3(1.0)),1.0);
}
