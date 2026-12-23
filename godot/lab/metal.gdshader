shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
uniform sampler2D grain : filter_linear_mipmap, repeat_enable;
uniform vec4 finish : source_color;
uniform float metallicity;
uniform float satin;
uniform bool wall;
uniform float dent;
uniform float locus;
uniform bool concrete_pbr=false;
uniform sampler2D concrete_color:source_color,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D concrete_normal:hint_normal,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D concrete_rough:filter_linear_mipmap_anisotropic,repeat_enable;
varying vec3 local_p;
varying vec3 local_n;
void vertex(){
	local_p=VERTEX*vec3(length(MODEL_MATRIX[0].xyz),length(MODEL_MATRIX[1].xyz),length(MODEL_MATRIX[2].xyz));
	local_n=NORMAL;
}
void fragment(){
	vec3 n=abs(local_n);
	vec2 p=n.z>=max(n.x,n.y)?local_p.xy:(n.x>n.y?local_p.zy:local_p.xz);
	float patina=texture(grain,p*vec2(0.29,0.054)).r;
	float grit=texture(grain,p*0.71).r;
	float streak=texture(grain,p*vec2(1.6,0.087)).r;
	float dust=clamp((0.38-patina)*1.4,0.0,0.42);
	vec3 c=finish.rgb*clamp(0.48+0.42*grit+0.34*streak,0.39,1.17);
	c=mix(c,vec3(0.18,0.108,0.064),dust);
	float rust=smoothstep(0.62,0.82,grit+0.40*(patina-0.5));
	c=mix(c,vec3(0.19,0.075,0.039),rust*0.63);
	float bruise=0.0;
	if(wall){
		if(concrete_pbr){
			// Actual scanned concrete; no painted rust on concrete.
			c=texture(concrete_color,p/2.1).rgb*mix(vec3(0.59),vec3(0.82),patina);
			rust=0.0;
		}
		vec2 uv=vec2(local_p.z-locus,local_p.y+0.72);
		vec2 tie=fract((p+vec2(0.093,0.1))/vec2(0.97,0.72))-0.5;
		float hole=1.0-smoothstep(0.017,0.034,length(tie));
		c*=1.0-0.65*hole;
		c*=0.80+0.19*smoothstep(-1.48,-0.63,local_p.y);
		float radius=length(uv*vec2(0.66,1.17))+0.36*(grit-0.5);
		float rays=abs(sin(atan(uv.y,uv.x)*5.0+0.61*sin(radius*5.1)+0.68*grit));
		float fracture=(1.0-smoothstep(0.018,0.046,rays))*(1.0-smoothstep(0.76,1.65,radius));
		bruise=dent*clamp(1.0-smoothstep(0.29,0.94,radius)+fracture,0.0,1.0);
		c=mix(c,vec3(0.065,0.055,0.045)+vec3(grit*0.12),bruise);
	}else{
		c+=vec3(0.09)*smoothstep(0.71,0.77,streak);
	}
	// Fine directional abrasion, in surface metres.
	vec3 dpdx=dFdx(VERTEX);
	vec3 dpdy=dFdy(VERTEX);
	vec3 rx=cross(dpdy,NORMAL);
	vec3 ry=cross(NORMAL,dpdx);
	float det=dot(dpdx,rx);
	float height=(grit*0.0018+streak*0.00075)*(wall?2.2:1.0);
	vec3 slope=sign(det)*(dFdx(height)*rx+dFdy(height)*ry);
	NORMAL=normalize(NORMAL-slope/max(abs(det),0.0000001));
	if(wall&&concrete_pbr){
		vec2 texuv=p/2.1;
		vec3 mapped=texture(concrete_normal,texuv).xyz*2.0-1.0;
		// Construct tangent directions from the real UV derivatives rather
		// than interpreting tangent-space normals as world-space vectors.
		vec2 du=dFdx(texuv),dv=dFdy(texuv);
		float orient=du.x*dv.y-du.y*dv.x;
		if(abs(orient)>1e-7){
			vec3 tx=normalize((dpdx*dv.y-dpdy*du.y)*sign(orient));
			vec3 ty=normalize(cross(NORMAL,tx))*sign(orient);
			NORMAL=normalize(NORMAL*max(0.5,mapped.z)+0.44*(tx*mapped.x+ty*mapped.y));
		}
	}
	ALBEDO=c;
	METALLIC=metallicity*(1.0-0.87*rust);
	ROUGHNESS=clamp(satin+0.38*(grit-0.5)+0.26*rust+0.19*bruise,0.12,1.0);
	if(wall&&concrete_pbr){ROUGHNESS=clamp(texture(concrete_rough,p/2.1).r+bruise*0.10,0.78,1.0);SPECULAR=0.22;}
}
