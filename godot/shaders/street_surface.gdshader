shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform sampler2D stone : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
// built-in graphics: seen flat along the road an anisotropic read is up to sixteen reads. The picture of the stone keeps
// them; its relief is even at that distance anyway and looks the same without
uniform sampler2D relief : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D detail_normal : hint_normal, filter_linear_mipmap, repeat_enable;
#else
uniform sampler2D relief : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D detail_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
#endif
uniform sampler2D grain : filter_linear_mipmap, repeat_enable;
uniform bool paved;
uniform float pitch_m;
uniform float half_road;
uniform float wet;
varying vec3 world;

void vertex() {
	world=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;
}

void fragment() {
	vec2 p=world.xz;
	// the upright face of a kerb or a step: laid along the wall, not pulled down it in stripes
	vec3 face=(INV_VIEW_MATRIX*vec4(NORMAL,0.0)).xyz;
	bool upright=abs(face.y)<0.5;
	if(upright)p=vec2(world.x*face.z-world.z*face.x,world.y);
	vec2 uv=p/(paved?2.4:4.5);
	vec3 base=texture(stone,uv).rgb;
	vec2 bump=texture(relief,uv).rg*2.0-1.0;
	vec2 grid=abs(mod(world.xz+pitch_m*0.5,pitch_m)-pitch_m*0.5);
	float dist=min(grid.x,grid.y);
	float junction=smoothstep(half_road-1.0,half_road+3.0,max(grid.x,grid.y));
	float dust=texture(grain,p/17.6).r;
	float patchiness=texture(grain,p/47.2+0.26).r;
	float damp=wet*smoothstep(0.12,0.68,dust*0.57+patchiness*0.43);
	float edge=(1.0-smoothstep(0.0,0.65,abs(dist-half_road)))*junction;
	float rough;
	if(paved) {
		float slab=texture(grain,(floor(p/0.6)+0.5)*0.018).r;
		base*=vec3(0.91,0.92,0.94)*(0.73+0.28*slab+0.25*dust);
		// Recessed paving joints with a bevel that fades below pixel size.
		vec2 cell=fract(p/0.6)-0.5;
		vec2 inset=(0.5-abs(cell))*0.6;
		float scale_px=max(length(dFdx(p)),length(dFdy(p)));
		float resolved=1.0-smoothstep(0.008,0.065,scale_px);
		vec2 lip=(1.0-smoothstep(vec2(0.002),vec2(0.012),inset))*resolved;
		float joint=max(lip.x,lip.y);
		bump+=sign(cell)*lip*vec2(0.28,-0.28);
		base*=1.0-0.34*joint;
		rough=mix(0.87,0.36,damp)+joint*0.09;
	} else {
		// Two lanes per direction. Fade wear through the crossroads.
		float across=abs(mod(dist,half_road*0.5)-half_road*0.25);
		float polish=(1.0-smoothstep(0.075,0.49,abs(across-0.78)))*junction;
		vec2 alt=vec2(-uv.y,uv.x)*0.71;
		float repair=smoothstep(0.48,0.62,patchiness*0.7+dust*0.3);
		base=mix(base,texture(stone,alt).rgb*0.77,repair*0.72);
		vec2 n2=texture(relief,alt).rg*2.0-1.0;
		bump=mix(bump,vec2(n2.y,-n2.x),repair*0.72);
		bump+=0.26*(texture(detail_normal,p/13.7).rg*2.0-1.0);
		base*=vec3(0.60,0.625,0.655)*(0.86+0.27*dust-0.13*polish);
		// Road grit pushed into the gutter, with a damp strip next to the kerb.
		float gutter=(1.0-smoothstep(0.08,0.54+0.38*dust,abs(half_road-dist)))*junction;
		float grit=smoothstep(0.42,0.74,texture(grain,p*0.84).r);
		base=mix(base,vec3(0.19,0.145,0.093),0.37*gutter*grit);
		damp=clamp(damp+wet*(0.37*gutter+0.09*polish),0.0,1.0);
		rough=mix(0.93-0.14*polish,0.19,damp);
	}
	// Water collects in lower, rough aggregate before smoother wheel paths.
	float film=clamp(damp*(1.26-0.55*dust),0.0,1.0);
	rough=mix(rough,0.135+0.16*dust,film*film);
	base*=1.0-0.34*edge-0.25*film;
	if(paved)base*=mix(vec3(0.94,0.965,1.0),vec3(1.065,1.035,0.995),dust);
	vec3 n=(INV_VIEW_MATRIX*vec4(NORMAL,0.0)).xyz;
	n+=vec3(bump.x,0.0,-bump.y)*abs(n.y)*(paved?0.93:0.86)*(1.0-0.65*damp);
	NORMAL=normalize((VIEW_MATRIX*vec4(n,0.0)).xyz);
	ALBEDO=base;
	ROUGHNESS=clamp(rough+0.14*(dust-0.5),0.12,0.99);
	SPECULAR=0.35+0.16*damp;
}
