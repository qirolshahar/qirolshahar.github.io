shader_type spatial;
render_mode diffuse_burley,specular_schlick_ggx;
uniform sampler2D diffuse_map : source_color,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D detail_map : hint_normal,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D grain : filter_linear_mipmap,repeat_enable;
uniform bool skin;
uniform float damp;
void fragment(){
	vec3 source=texture(diffuse_map,UV).rgb;
	vec3 bump=texture(detail_map,UV).rgb;
	float proximity=1.0-smoothstep(1.6,6.8,length(VERTEX));
	float fine=texture(grain,UV*1.43).r-0.5;
	float relief=length(bump.xy-0.5);
	float natural=smoothstep(0.025,0.18,source.r-source.b)*smoothstep(0.04,0.19,source.r);
	float complexion=skin?natural:0.0;
	float shine=skin?clamp(0.19+natural*0.62-relief*0.7,0.08,0.93):0.0;
	float facing=clamp(dot(VIEW,NORMAL),0.0,1.0);
	float rain=damp*smoothstep(-0.35,0.6,(INV_VIEW_MATRIX*vec4(NORMAL,0.0)).y);
	float pore=fine*proximity;
	// Keep the model's UV layout, including seams at the jaw and wrists.
	NORMAL_MAP=bump;
	NORMAL_MAP_DEPTH=skin?0.81:1.04;
	ALBEDO=source*(1.0+pore*(skin?0.075:0.18))*(1.0-rain*(skin?0.065:0.19));
	ROUGHNESS=clamp((skin?0.69-shine*0.25:0.83)+0.18*pore+0.09*relief-rain*0.21,0.28,0.98);
	SPECULAR=skin?0.31:0.22;
	BACKLIGHT=source*vec3(0.26,0.075,0.033)*complexion;
	RIM=skin?0.035:0.092;
	RIM_TINT=0.84;
	SSS_STRENGTH=0.085*complexion;
}
