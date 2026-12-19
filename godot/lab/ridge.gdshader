shader_type spatial;
uniform sampler2D scree : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D scrub : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D grain : filter_linear_mipmap, repeat_enable;
varying vec3 wp;
varying vec3 slope_normal;
void vertex(){
	wp=VERTEX;
	slope_normal=NORMAL;
}
void fragment(){
	vec3 n=normalize(slope_normal);
	vec2 bed=vec2(wp.x+wp.z*0.31,wp.y+wp.x*0.089+wp.z*0.21);
	float ridge=texture(grain,wp.xz*0.0063).r;
	float bands=texture(grain,bed*vec2(0.013,0.063)).r;
	float talus=texture(grain,bed*0.083).r;
	float stone=texture(scree,bed/19.0).r;
	float plants=texture(scrub,wp.xz/28.0).g;
	float grade=1.0-n.y;
	vec3 rock=mix(vec3(0.09,0.091,0.088),vec3(0.45,0.365,0.28),smoothstep(0.21,0.8,bands+0.24*(ridge-0.5)));
	rock*=0.53+stone*0.64+talus*0.54;
	vec3 field=mix(vec3(0.073,0.106,0.062),vec3(0.33,0.248,0.137),smoothstep(0.25,0.69,ridge+0.22*(plants-0.39)));
	field*=0.6+0.63*plants+0.34*talus;
	float outcrop=smoothstep(0.14,0.47,grade+0.31*(bands-0.5)+smoothstep(76.0,174.0,wp.y)*0.43);
	float ice=smoothstep(183.0,215.0,wp.y+56.0*(ridge-0.5)+42.0*(talus-0.5)-100.0*grade);
	ALBEDO=mix(mix(field,rock,outcrop),vec3(0.72,0.78,0.84)*(0.76+0.34*bands),ice);
	ROUGHNESS=0.91;
	SPECULAR=0.12;
}
