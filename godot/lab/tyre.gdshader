shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
uniform float radius=0.301;
uniform float half_width=0.116;
uniform float loss=0.0;
uniform float spin=0.0;
uniform float ground_load=0.0;
uniform sampler2D grain : filter_linear_mipmap, repeat_enable;
varying vec3 rubber;
varying float contact;
void vertex(){
	rubber=VERTEX;
	// In wheel coordinates the road rotates backwards as the wheel spins.
	vec2 up=vec2(sin(spin),cos(spin));
	float h=dot(up,VERTEX.xy)/radius;
	float sag=ground_load*(0.028+0.195*loss);
	contact=smoothstep(0.62,0.99,-h);
	float belt=smoothstep(0.74,0.96,length(VERTEX.xy)/radius);
	VERTEX.xy+=up*radius*max(0.0,-h-1.0+sag);
	VERTEX.z*=1.0+ground_load*contact*(0.035+0.18*loss)*belt;
}
void fragment(){
	float a=atan(rubber.y,rubber.x);
	float z=rubber.z/half_width;
	float radial=length(rubber.xy)/radius;
	float shoulder=smoothstep(0.91,0.99,radial);
	float pattern=abs(fract(z*2.35+0.5)-0.5);
	float slots=1.0-smoothstep(0.045,0.10,pattern);
	float tread=abs(fract(10.185916*a+0.57*abs(z))-0.5);
	float blocks=1.0-smoothstep(0.042,0.10,tread);
	float aa=1.0-smoothstep(0.012,0.077,length(fwidth(rubber.xy))/radius);
	float grooves=shoulder*max(slots,blocks*0.8)*aa;
	float dust=texture(grain,rubber.xy*2.3+rubber.zz*1.1).r;
	float bead=1.0-smoothstep(0.003,0.015,abs(radial-0.88));
	float wear=0.014*shoulder+0.006*bead+0.012*dust;
	vec3 rubber_color=vec3(0.019,0.018,0.017)+vec3(wear);
	if(OUTPUT_IS_SRGB)rubber_color=pow(rubber_color,vec3(0.45455));
	ALBEDO=rubber_color*(1.0-grooves*0.68)*(1.0-contact*0.42);
	ROUGHNESS=0.78+0.12*grooves;
	SPECULAR=0.23;
}
