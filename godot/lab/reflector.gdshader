shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
varying vec2 aperture;
void vertex(){
	// Cylinder radius is one, local Y is the optical axis.
	aperture=VERTEX.xz;
}
void fragment(){
	float r=length(aperture);
	float rings=sin(42.0*r);
	float flutes=sin(aperture.x*49.0);
	float hot=pow(max(0.0, dot(NORMAL,VIEW)),12.0);
	float core=1.0-smoothstep(0.17,0.46,r);
	float edge=1.0-smoothstep(0.82,0.99,r);
	float lens=(0.32+0.12*rings+0.09*flutes)*edge;
	ALBEDO=vec3(0.17,0.155,0.133)+vec3(lens);
	EMISSION=vec3(1.0,0.81,0.48)*(lens*(1.1+4.0*hot)+core*3.7);
	METALLIC=0.53;
	ROUGHNESS=0.19+0.065*flutes;
}
