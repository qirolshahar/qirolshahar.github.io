shader_type spatial;
render_mode cull_disabled, blend_mix, depth_draw_never;
uniform sampler2D grain : filter_linear_mipmap, repeat_enable;
uniform float clock;
uniform bool wave;
uniform bool trailing=false;
void vertex(){
	if(trailing){
		VERTEX.y+=0.36*sin(VERTEX.x*1.72-clock*3.8)+0.27*sin(VERTEX.z*1.3+VERTEX.x*0.8-clock*3.0);
	}else if(wave){
		float h=1.0-UV.y;
		VERTEX.x+=-3.7*sin(h*3.4)+0.38*sin(2.1*VERTEX.z+clock*3.0+h*1.2);
		VERTEX.y+=h*(0.43*sin(VERTEX.z*1.6-clock*3.1)+0.55*cos(VERTEX.z*0.59+clock));
	}else{
		float y=VERTEX.y;
		VERTEX.x+=1.34*sin(y*0.26+clock*1.1);
		VERTEX.z+=0.83*cos(y*0.4+clock);
	}
}
void fragment(){
	vec2 st=UV;
	st.x+=wave?clock*0.024:clock*0.22+0.18*sin(3.4*st.y);
	st.y+=clock*(wave?0.24:0.1);
	float f=texture(grain,st*vec2(1.23,0.9)).r;
	float h=texture(grain,st*vec2(5.9,3.1)+vec2(0.0,clock*0.15)).r;
	float v=0.60*f+0.40*h;
	if(wave){
		float foam=1.0-smoothstep(0.08,0.42,UV.y+0.65*(v-0.48));
		if(trailing) foam=smoothstep(0.58,0.8,v);
		vec3 face=cross(dFdx(VERTEX),dFdy(VERTEX));
		face/=max(0.0000001,length(face));
		if(dot(face,VIEW)<0.0) face=-face;
		NORMAL=normalize(face+vec3(0.33*(f-0.5),0.47*(h-0.5),0.0));
		float grazing=pow(1.0-clamp(dot(NORMAL,VIEW),0.0,1.0),4.0);
		ALBEDO=mix(vec3(0.026,0.17,0.22),vec3(0.25,0.54,0.56),v);
		ALBEDO=mix(ALBEDO,vec3(0.82,0.94,0.94),foam+0.17*smoothstep(0.61,0.8,h));
		ALBEDO=mix(ALBEDO,vec3(0.58,0.67,0.72),0.43*grazing);
		ROUGHNESS=0.16+0.65*foam;
		ALPHA=trailing?0.97:0.96*smoothstep(0.0,0.12,UV.y+(v-0.47)*0.27);
	}else{
		ALBEDO=mix(vec3(0.095,0.103,0.12),vec3(0.59,0.55,0.48),smoothstep(0.18,0.79,v));
		ROUGHNESS=1.0;
		ALPHA=smoothstep(0.26,0.61,v)*0.79*smoothstep(0.0,0.15,UV.y);
	}
}
