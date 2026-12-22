shader_type spatial;
render_mode cull_disabled;
// A wheel of the live range: plain PBR; the side that was hit is folded in, and a tyre without air spreads on the road.
uniform vec4 tint:source_color=vec4(1.0);
uniform sampler2D albedo_map:source_color,hint_default_white,filter_linear_mipmap_anisotropic;
uniform sampler2D orm_map:hint_default_white,filter_linear_mipmap;
uniform sampler2D relief:hint_normal,filter_linear_mipmap_anisotropic;
uniform float relief_depth=0.0;
uniform float metal=0.0;
uniform float rough=0.6;
uniform float shine=0.5;
uniform mat4 to_hub;          // the mesh in the wheel's own metres, axle along z
uniform mat4 from_hub;
uniform vec3 dent_side=vec3(0.0,-1.0,0.0);
uniform float dent=0.0;       // m
uniform float dent_too=0.0;   // m, from the other side as well: what a press leaves
uniform float radius=0.32;
uniform vec4 road=vec4(0.0,1.0,0.0,1000.0);   // plane under the tyre, world space
varying float bent;
vec3 fold(vec3 p,vec3 side,float deep,inout float marks){
	float at=dot(p,side),from=0.18*radius;
	if(at<=from) return p;
	float u=(at-from)/(radius-from);
	float now=from+(max(radius-deep,from+0.02)-from)*u;
	float folded=at-now;
	p-=side*folded;
	float across=dot(p,cross(vec3(0.0,0.0,1.0),side));
	p.z+=folded*(0.42*sign(p.z)*u+0.75*sin(across*7.0+1.3)*u);
	p+=cross(vec3(0.0,0.0,1.0),side)*across*folded*0.55;      // what gives way here goes out to the sides
	marks=max(marks,clamp(folded*9.0,0.0,1.0));
	return p;
}
void vertex(){
	vec3 p=(to_hub*vec4(VERTEX,1.0)).xyz;
	float marks=0.0;
	if(dent>0.002) p=fold(p,dent_side,dent,marks);
	if(dent_too>0.002) p=fold(p,-dent_side,dent_too,marks);
	bent=marks;
	vec4 world=MODEL_MATRIX*(from_hub*vec4(p,1.0));
	float under=-dot(vec4(world.xyz,1.0),road);
	if(under>0.0){
		vec3 axle=normalize((MODEL_MATRIX*(from_hub*vec4(0.0,0.0,1.0,0.0))).xyz);
		world.xyz+=road.xyz*under+axle*sign(p.z)*min(under,0.07)*0.55;
	}
	VERTEX=(inverse(MODEL_MATRIX)*world).xyz;
}
void fragment(){
	vec3 orm=texture(orm_map,UV).rgb;
	ALBEDO=tint.rgb*texture(albedo_map,UV).rgb;
	METALLIC=metal*orm.b;
	ROUGHNESS=clamp(rough*orm.g+0.25*bent*step(0.3,metal),0.05,1.0);
	SPECULAR=shine;
	if(relief_depth>0.0){
		vec3 bump=texture(relief,UV).xyz*2.0-1.0;
		bump.xy*=relief_depth;
		bump.z=sqrt(max(0.0,1.0-dot(bump.xy,bump.xy)));
		vec3 dx=dFdx(VERTEX),dy=dFdy(VERTEX),bx=cross(dy,NORMAL),by=cross(NORMAL,dx);
		vec2 u=dFdx(UV),v=dFdy(UV);
		vec3 t=bx*u.x+by*v.x,b=bx*u.y+by*v.y;
		float size=sign(dot(dx,bx))*inversesqrt(max(1e-20,max(dot(t,t),dot(b,b))));
		NORMAL=normalize(t*size*bump.x-b*size*bump.y+NORMAL*bump.z);
	}
	float up=0.5+0.5*(INV_VIEW_MATRIX*vec4(NORMAL,0.0)).y;
	EMISSION=ALBEDO*mix(0.10,0.05,up)*(1.0+3.0*METALLIC);
}
