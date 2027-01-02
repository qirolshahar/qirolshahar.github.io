shader_type spatial;
render_mode diffuse_lambert, specular_schlick_ggx;      // (Burley's surface doubles the light at a low glance: the zone's own picture knows no such thing)
uniform sampler2D stone : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D relief : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D grain : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D skyline : source_color, filter_linear_mipmap, repeat_enable;
uniform bool frozen = false;
uniform bool motorway = false;                         // the crash zone's road: its own picture, and the shade of what stands beside it
uniform sampler2D lanes : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D grit_map : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D shade_map : filter_linear_mipmap, repeat_enable;
uniform float wetness:hint_range(0.0,1.0)=1.0;
uniform vec3 car_center;
uniform float car_length;
uniform float nose_crush;
uniform bool stop_lights;
uniform float axle_spacing;
uniform bool hub_shadows=false;
uniform bool live_body_shadow=false;
uniform vec3 body_center;
uniform vec2 body_half=vec2(2.0,0.9);
uniform vec3 hub_points[4];
uniform vec2 circuit_state=vec2(1.0);
uniform float car_yaw;
uniform vec3 paint : source_color;
varying vec3 wp;

void vertex() {
	wp=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;
}

void fragment(){
	vec2 p=wp.xz;
	vec2 uv=(p+vec2(1.73,0.19))/6.75;
	vec3 aggregate=texture(stone,uv).rgb;
	vec3 patch_color=texture(stone,vec2(-uv.y,uv.x)*0.64).rgb;
	float repairs=smoothstep(0.41,0.62,texture(grain,p/24.6).r);
	aggregate=mix(aggregate,patch_color*0.73,repairs*0.64);
	float grit=texture(grain,p/12.0).r;
	float macro=texture(grain,p*vec2(0.023,0.032)).r;
	float water=smoothstep(0.51,0.65,0.42*grit+0.58*macro);
	float wet=frozen?0.92:(0.31+0.67*water)*wetness;
	float pools=smoothstep(0.51,0.65,macro*0.58+grit*0.42+0.04*(aggregate.r-0.4));
	vec2 stone_n=texture(relief,uv).rg*2.0-1.0;
	// Register the normal direction with the rotated repair texture.
	vec2 repair_n=texture(relief,vec2(-uv.y,uv.x)*0.64).rg*2.0-1.0;
	stone_n=mix(stone_n,vec2(repair_n.y,-repair_n.x),repairs*0.64);
	vec3 nw=normalize((INV_VIEW_MATRIX*vec4(NORMAL,0.0)).xyz);
	vec3 view_dir=normalize((INV_VIEW_MATRIX*vec4(VIEW,0.0)).xyz);
	vec3 n=normalize(nw+vec3(stone_n.x,0.0,stone_n.y)*mix(0.46,0.035,wet));
	NORMAL=normalize((VIEW_MATRIX*vec4(n,0.0)).xyz);
	float fres=pow(1.0-clamp(dot(n,view_dir),0.0,1.0),3.0);
	vec3 ray=reflect(-view_dir,n);
	vec2 env_uv=vec2(atan(ray.x,-ray.z)/6.2831853+0.5,clamp(1.0-asin(clamp(abs(ray.y),0.0,1.0))/1.570796,0.002,0.995));      // the zone's sky: its upper half, half as bright
	vec3 sky=textureLod(skyline,env_uv,3.8-2.3*wet).rgb*1.5;
	// A blurred contact reflection. Fade out when the vehicle leaves the surface.
	vec3 q=car_center-wp;
	float c=cos(car_yaw),sn=sin(car_yaw);
	mat2 local=mat2(vec2(c,sn),vec2(-sn,c));
	vec3 wreck=live_body_shadow?body_center-wp:q;
	vec2 extent=live_body_shadow?max(body_half,vec2(0.08)):vec2(car_length*0.47,1.08);
	vec2 mirror=local*(wreck.xz-ray.xz*(wreck.y+0.47)/max(0.09,ray.y));
	float region=length(mirror/extent);
	float shadow=(1.0-smoothstep(0.68,1.29,region))*(1.0-smoothstep(0.15,1.6,abs(wreck.y)));
	vec3 image_color=mix(sky*vec3(0.67,0.76,0.85),paint*0.52,shadow);
	float line=abs(abs(p.y+0.07*sin(p.x*0.11))-0.77);
	float rubber=(1.0-smoothstep(0.078,0.135,line))*smoothstep(0.24,0.59,macro);
	float seam=1.0-smoothstep(0.008,0.036+fwidth(p.x),abs(mod(p.x+3.3,17.0)-8.5));
	vec3 base=aggregate*vec3(0.64,0.71,0.78)*(0.84+0.23*grit+0.18*macro);
	if(frozen){
		float frost=smoothstep(0.47,0.75,0.65*grit+0.35*macro);
		base=mix(vec3(0.12,0.25,0.34),vec3(0.52,0.69,0.79),frost);
	}
	if(motorway){
		vec3 g=texture(grit_map,p/2.4).rgb;
		float near=clamp(1.35-length(wp-CAMERA_POSITION_WORLD)/46.0,0.0,1.0);
		base=texture(lanes,vec2((p.y+10.24)/20.48,p.x/40.96)).rgb*vec3(0.85,0.87,0.86)*(0.93+0.14*macro)*mix(1.0,g.r*2.0,0.6*near);
		n=normalize(nw+vec3(g.g-0.5,0.0,g.b-0.5)*0.9*near);
		NORMAL=normalize((VIEW_MATRIX*vec4(n,0.0)).xyz);
		if(abs(wp.y)<0.4&&abs(p.y)<10.24)base*=texture(shade_map,vec2(p.x/960.0,(p.y+10.24)/20.48)).rgb;
		rubber=0.0;
		seam=0.0;
	}
	vec2 car=local*(-q.xz);
	vec2 body=abs(car);
	vec2 wreck_body=local*(-wreck.xz);
	float under=length(wreck_body/extent);
	float contact=(1.0-smoothstep(0.47,1.42,under))*(1.0-smoothstep(0.18,1.42,abs(wreck.y)));
	vec2 tire=(body-vec2(max(0.24,axle_spacing*0.5-0.5*nose_crush),0.76))/vec2(0.37,0.22);
	float occlusion=(1.0-smoothstep(0.17,1.3,length(tire)))*(1.0-smoothstep(0.04,0.38,abs(q.y)));
	if(hub_shadows){
		occlusion=0.0;
		for(int i=0;i<4;i++){
			vec2 delta=local*(p-hub_points[i].xz)/vec2(0.34,0.186);
			float lift=max(0.0,hub_points[i].y-wp.y);
			float footprint=1.0-smoothstep(0.18,1.26+lift,length(delta));
			occlusion=max(occlusion,footprint*exp(-lift*6.0));
		}
	}
	base*=1.0-contact*0.46;
	base*=1.0-0.69*occlusion;
	if(frozen){
		float etch=texture(grain,p*vec2(0.28,5.7)).r;
		float grooves=smoothstep(0.57,0.75,etch)*(0.23+0.77*rubber);
		float bubbles=smoothstep(0.62,0.79,texture(grain,p*4.2).r);
		base=mix(base,vec3(0.78,0.88,0.91),grooves*0.51+bubbles*0.24);
		wet-=0.29*grooves+0.13*bubbles;
	}
	wet=clamp(wet,0.0,1.0);
	ALBEDO=base*(1.0-0.33*rubber-0.26*seam)*(1.0-wet*0.38);
	// matt: a film of water and scratched ice shine, they do not dazzle
	ROUGHNESS=(frozen?mix(0.66,0.30,wet):mix(0.88,0.24,wet))+rubber*0.075;
	SPECULAR=frozen?0.24:0.32;
	// Project the two lamps onto the wet aggregate at the reflected
	// viewing angle. The glints travel with the car and die at impact.
	vec2 lamp_ray=local*(ray.xz*(q.y+0.63)/max(0.09,ray.y)-q.xz);
	vec2 error=abs(lamp_ray)-vec2(car_length*0.485,0.64);
	float streak=exp(-dot(error*vec2(1.32,5.2),error*vec2(1.32,5.2)));
	float light_fade=1.0-smoothstep(0.12,1.4,abs(q.y));
	vec3 lights=lamp_ray.x>0.0?vec3(0.68,0.80,0.97)*(1.0-smoothstep(0.03,0.48,nose_crush)):vec3(0.9,0.028,0.007)*(stop_lights?0.8:0.085);
	if(lamp_ray.x>0.0)lights*=lamp_ray.y<0.0?circuit_state.x:circuit_state.y;
	float spec_mask=wet*wet*(1.0-0.89*occlusion);
	EMISSION=(image_color*(0.075+0.42*fres)+lights*streak*light_fade*(0.24+pools))*spec_mask;
}
