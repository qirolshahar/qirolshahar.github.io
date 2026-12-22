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
	// Align the dark channels with the four recessed rings of the mesh.
	float shoulder_z=abs(rubber.z);
	vec2 channel=radius>0.36?vec2(0.024,0.071):vec2(0.016,0.050);
	float rings=min(abs(shoulder_z-channel.x),abs(shoulder_z-channel.y));
	float slots=1.0-smoothstep(0.0026,0.005,rings);
	float pitch=a*10.185916+0.14*sin(7.0*a)+0.06*sin(11.0*a);
	float middle=abs(fract(pitch+0.7*z+step(0.0,z)*0.33)-0.5);
	float flank=abs(fract(pitch-1.5*abs(z)+0.48*step(0.0,z))-0.5);
	float cuts=mix(middle,flank,smoothstep(0.47,0.54,abs(z)));
	float blocks=(1.0-smoothstep(0.018,0.070,cuts))*smoothstep(0.095,0.22,abs(z));
	float aa=1.0-smoothstep(0.012,0.080,length(fwidth(rubber.xy))/radius);
	float grooves=shoulder*max(slots,blocks*0.78)*aa;
	float dust=texture(grain,rubber.xy*4.7+rubber.zz*1.1).r;
	float bead=1.0-smoothstep(0.003,0.012,min(abs(radial-0.72),abs(radial-0.894)));
	float ridges=(0.5+0.5*sin(230.0*a+radial*20.0))*smoothstep(0.79,0.82,radial)*(1.0-smoothstep(0.86,0.89,radial))*aa;
	// Cooler, matte sidewall and a polished crown. Avoid a second
	// display gamma correction on the compatibility path.
	float wear=0.032*shoulder+0.021*bead+0.027*dust+0.016*ridges;
	vec3 pigment=vec3(0.064,0.069,0.075)+vec3(wear);
	if(radius>.36)pigment+=vec3(.034,.034,.032)*(1.0-.6*shoulder);
	if(!OUTPUT_IS_SRGB)pigment=pow(pigment,vec3(2.0));
	ALBEDO=pigment*mix(0.5,1.0,COLOR.r)*(1.0-grooves*0.64)*(1.0-contact*0.44);
	ROUGHNESS=0.87-0.19*shoulder+0.12*grooves;
	SPECULAR=0.15+0.09*shoulder;
}
