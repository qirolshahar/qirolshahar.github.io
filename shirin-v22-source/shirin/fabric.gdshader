shader_type spatial;
render_mode diffuse_burley,specular_schlick_ggx;
uniform sampler2D diffuse_map : source_color,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D detail_map : hint_normal,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D grain : filter_linear_mipmap,repeat_enable;
uniform bool skin;
uniform float damp;
uniform float phase_offset;
uniform bool eyelids;
uniform float lid_preview = -1.0;
float blink(float x){
	return smoothstep(0.0,0.074,x)*(1.0-smoothstep(0.095,0.213,x));
}
void vertex(){
	// Only fitted heads share this UV layout. Move lid rings, not eyeballs.
	if(eyelids && UV.y>0.25 && UV.y<0.31){
		float x=abs(abs(UV.x-0.5)-0.071);
		float arc=1.0-smoothstep(0.006,0.034,x);
		float phase=mod(TIME+phase_offset,13.71);
		float shut=blink(phase-1.57)+blink(phase-5.84)+blink(phase-8.95)+blink(phase-9.31);
		if(lid_preview>=0.0)shut=lid_preview;
		float upper=smoothstep(0.254,0.272,UV.y)*(1.0-smoothstep(0.278,0.284,UV.y));
		float lower=smoothstep(0.286,0.292,UV.y)*(1.0-smoothstep(0.295,0.302,UV.y));
		vec3 down=inverse(mat3(MODEL_MATRIX))*vec3(0.0,-1.0,0.0);
		VERTEX+=down*(0.0087*upper-0.0023*lower)*arc*shut;
	}
}
void fragment(){
	vec3 source=texture(diffuse_map,UV).rgb;
	vec3 bump=texture(detail_map,UV).rgb;
	float proximity=1.0-smoothstep(1.6,6.8,length(VERTEX));
	float fine=texture(grain,UV*1.43).r-0.5;
	float relief=length(bump.xy-0.5);
	float natural=smoothstep(0.025,0.18,source.r-source.b)*smoothstep(0.04,0.19,source.r);
	float complexion=skin?natural:0.0;
	float iris=skin?1.0-smoothstep(0.061,0.081,distance(UV,vec2(0.264,0.933))):0.0;
	float shine=skin?clamp(0.19+natural*0.62-relief*0.7,0.08,0.93):0.0;
	float facing=clamp(dot(VIEW,NORMAL),0.0,1.0);
	float rain=damp*smoothstep(-0.35,0.6,(INV_VIEW_MATRIX*vec4(NORMAL,0.0)).y);
	float pore=fine*proximity;
	// Keep the model's UV layout, including seams at the jaw and wrists.
	// Use mip-filtered thread texture. Suppress the weave below pixel size.
	float thread=texture(grain,UV*vec2(6.8,1.56)).r-0.5;
	float lint=texture(grain,UV*vec2(1.12,7.1)).r-0.5;
	vec2 fibres=vec2(thread,lint)*proximity;
	bump.xy+=fibres*(skin?0.026:0.072);
	NORMAL_MAP=bump;
	NORMAL_MAP_DEPTH=skin?0.81:1.04;
	ALBEDO=source*(1.0+pore*(skin?0.075:0.18))*(1.0-rain*(skin?0.065:0.19));
	// Softer, warmer shadow transition on skin, grazing sheen on wool.
	float value=dot(source,vec3(0.2126,0.7152,0.0722));
	ALBEDO=mix(ALBEDO,vec3(value),0.15*complexion);
	ALBEDO*=1.0+(skin?0.0:0.26)*(thread+lint)*proximity;
	// Preserve the scan's occluded folds. Avoid glowing black garments at night.
	float cavity=1.0-smoothstep(0.018,0.26,value);
	float weave=clamp(0.5+thread+lint,0.0,1.0);
	float fabric=skin?0.0:proximity*(1.0-rain);
	ALBEDO*=1.0-0.13*cavity*(1.0-iris);
	float wrap=pow(1.0-facing,3.0)*(1.0-0.71*cavity);
	EMISSION=ALBEDO*(0.024+0.096*wrap)*vec3(1.0,0.90,0.79);
	ROUGHNESS=clamp((skin?0.69-shine*0.25:0.83)+0.18*pore+0.09*relief-rain*0.21,0.28,0.98);
	ROUGHNESS=mix(clamp(ROUGHNESS+fabric*(weave-0.5)*0.18,0.24,0.99),0.19,iris);
	SPECULAR=skin?0.22+shine*0.09:0.18;
	SPECULAR+=0.18*iris;
	BACKLIGHT=source*vec3(0.26,0.075,0.033)*complexion;
	// Moisture raises specular contrast on exposed fabric and cheeks.
	float fibre_edge=pow(clamp(1.0-facing,0.0,1.0),4.0);
	EMISSION+=source*fibre_edge*(skin?0.055:0.092)*vec3(0.72,0.84,1.0);
	SPECULAR+=rain*(skin?0.055:0.10);
	RIM=(skin?0.018:0.035+0.038*fabric*weave)*(1.0-0.67*cavity);
	RIM_TINT=0.84;
	ALBEDO*=mix(.92,.67,smoothstep(.28,.86,value));
 ALBEDO*=mix(vec3(1.),vec3(.96,.89,.84),complexion);
 EMISSION+=ALBEDO*vec3(.048,.052,.06)*(1.-smoothstep(.13,.58,value));
}
