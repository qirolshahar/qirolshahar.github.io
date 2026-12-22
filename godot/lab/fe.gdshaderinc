// Finite-element deformation (tools/crash_fe). Every vertex lies on a triangle of the control surface
// (CUSTOM0: three node numbers, two packed weights). Each load case is a pair of textures: displacement and
// local working (fe_u*), and the surface normal (fe_n*), one block of rows per crush depth, block 0 at rest.
// Up to three cases act at once (a car hit in front and from the side).
const int FE_W=1024;
uniform bool fe_on=false;
uniform int fe_slots=0;
uniform int fe_rows=44;
uniform vec3 fe_keys=vec3(8.0);          // number of depths per slot
uniform vec3 fe_depth=vec3(0.0);         // depth now, as a fraction of the deepest state
uniform vec3 fe_origin;                  // node position in the model
uniform float fe_floor=-1.0e6;           // the ground, and a press plate above: no part goes through them
uniform float fe_plate=1.0e6;
uniform vec4 fe_road=vec4(0.0,0.0,0.0,1.0);   // the road as a plane in the model, for a car that comes down in any attitude
uniform mat4 fe_part=mat4(1.0);          // rigid motion after the panel's joints have failed (model space)
uniform sampler2D fe_u0:filter_nearest,repeat_disable;
uniform sampler2D fe_n0:filter_nearest,repeat_disable;
uniform sampler2D fe_u1:filter_nearest,repeat_disable;
uniform sampler2D fe_n1:filter_nearest,repeat_disable;
uniform sampler2D fe_u2:filter_nearest,repeat_disable;
uniform sampler2D fe_n2:filter_nearest,repeat_disable;
uniform float fe_gap=0.0;                // m; the sun's shadow pass (the only orthogonal one) draws the car this far behind
                                         // itself, or its curved panels would shade themselves in stripes
#define FE_SUN (PROJECTION_MATRIX[3][3]>0.5)
#define FE_SHADE if(FE_SUN)VERTEX-=(inverse(MODEL_MATRIX)*vec4(INV_VIEW_MATRIX[2].xyz,0.0)).xyz*fe_gap
varying vec3 fe_rest;
varying float fe_work;
vec4 fe_at(sampler2D t,int n,int key){return texelFetch(t,ivec2(n%FE_W,n/FE_W+key*fe_rows),0);}
vec4 fe_mix(sampler2D t,ivec3 n,vec3 w,float at){
	int k=int(floor(at));
	float f=at-float(k);
	vec4 a=fe_at(t,n.x,k)*w.x+fe_at(t,n.y,k)*w.y+fe_at(t,n.z,k)*w.z;
	if(f<0.001)return a;
	return mix(a,fe_at(t,n.x,k+1)*w.x+fe_at(t,n.y,k+1)*w.y+fe_at(t,n.z,k+1)*w.z,f);
}
vec3 fe_turn(vec3 n,vec3 from,vec3 to){
	from=normalize(from);to=normalize(to+from*0.0001);
	float c=dot(from,to);
	if(c<-0.96)return -n;
	vec3 v=cross(from,to);
	return n*c+cross(v,n)+v*dot(v,n)/(1.0+c);
}
// shade: the shadow pass, which needs the shape only.
void fe_deform(inout vec3 vertex,inout vec3 normal,vec4 bind,out vec3 rest_at,out float work,bool shade){
	ivec3 n=ivec3(bind.xyz+0.5);
	float a=floor(bind.w);
	vec3 w=vec3(0.0,a/2047.0,(bind.w-a)*2048.0/2047.0);
	w.x=max(0.0,1.0-w.y-w.z);
	vec3 p=vertex+fe_origin;
	rest_at=p;
	work=0.0;
	vec3 u=vec3(0.0);
	for(int s=0;s<fe_slots;s++){
		float at=clamp(fe_depth[s],0.0,1.0)*fe_keys[s];
		if(at<=0.0)continue;
		vec4 r;
		if(shade){
			r=s==0?fe_mix(fe_u0,n,w,at):(s==1?fe_mix(fe_u1,n,w,at):fe_mix(fe_u2,n,w,at));
			u+=r.xyz;
			continue;
		}
		vec3 n0,n1;
		if(s==0){r=fe_mix(fe_u0,n,w,at);n0=fe_mix(fe_n0,n,w,0.0).xyz;n1=fe_mix(fe_n0,n,w,at).xyz;}
		else if(s==1){r=fe_mix(fe_u1,n,w,at);n0=fe_mix(fe_n1,n,w,0.0).xyz;n1=fe_mix(fe_n1,n,w,at).xyz;}
		else{r=fe_mix(fe_u2,n,w,at);n0=fe_mix(fe_n2,n,w,0.0).xyz;n1=fe_mix(fe_n2,n,w,at).xyz;}
		u+=r.xyz;
		work=max(work,r.w);
		normal=fe_turn(normal,n0,n1);
	}
	p+=u;
	p.y=max(min(p.y,fe_plate),min(rest_at.y,fe_floor));
	p=(fe_part*vec4(p,1.0)).xyz;
	p+=fe_road.xyz*max(0.0,-dot(fe_road,vec4(p,1.0)));
	normal=normalize(mat3(fe_part)*normal);
	vertex=p-fe_origin;
}
// Sheet stretched far beyond what it can take has torn: the gap is open. x,y: rest and deformed derivatives.
bool fe_torn(vec3 rest_dx,vec3 rest_dy,vec3 now_dx,vec3 now_dy,float limit){
	// largest principal stretch of the triangle
	mat2 g0=mat2(vec2(dot(rest_dx,rest_dx),dot(rest_dx,rest_dy)),vec2(dot(rest_dx,rest_dy),dot(rest_dy,rest_dy)));
	mat2 g1=mat2(vec2(dot(now_dx,now_dx),dot(now_dx,now_dy)),vec2(dot(now_dx,now_dy),dot(now_dy,now_dy)));
	float det=g0[0][0]*g0[1][1]-g0[0][1]*g0[1][0];
	if(det<1e-20)return false;
	mat2 inv=mat2(vec2(g0[1][1],-g0[0][1]),vec2(-g0[1][0],g0[0][0]))/det;
	mat2 c=inv*g1;
	float tr=c[0][0]+c[1][1];
	float d=c[0][0]*c[1][1]-c[0][1]*c[1][0];
	float top=0.5*tr+sqrt(max(0.0,0.25*tr*tr-d));
	return top>limit*limit;
}
