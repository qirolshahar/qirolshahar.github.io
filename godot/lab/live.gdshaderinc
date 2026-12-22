// Live deformation (native/, the crash solver). CUSTOM0 ties a vertex to three nodes of the car's net: their numbers
// and two packed weights. Two texels per node: how far it moved in the car's own axes and the wear of the metal
// there (8 more: gone), and its turn as a quaternion. live_rest: where it was, one texel.
uniform bool live_on=false;
uniform sampler2D live_nodes:filter_nearest,repeat_disable;
uniform sampler2D live_rest:filter_nearest,repeat_disable;
uniform vec4 live_road=vec4(0.0,0.0,0.0,1.0);    // planes in the world nothing of the car is drawn beyond: the road, and the
uniform vec4 live_block=vec4(0.0,0.0,0.0,1.0);   // wall or plate it is pressed against
const int LIVE_W=1024;
// How far the metal here moved, and how far one corner of the same triangle did. Two pieces that flew apart still share
// triangles: those would be drawn as threads across the whole range. (fe_torn measures with derivatives, which fail on
// a triangle thinner than a pixel.)
varying vec3 live_moved;
varying flat vec3 live_corner;
varying flat vec3 live_home;
bool live_parted(vec3 rest_at){
	vec3 was=rest_at-live_home,now=was+live_moved-live_corner;
	return dot(now,now)>4.6*dot(was,was)+0.0009;
}
vec4 live_texel(int i){return texelFetch(live_nodes,ivec2(i%LIVE_W,i/LIVE_W),0);}
vec3 live_place(int i){return texelFetch(live_rest,ivec2(i%LIVE_W,i/LIVE_W),0).xyz;}
vec3 live_turn(vec4 q,vec3 v){return v+2.0*cross(q.xyz,cross(q.xyz,v)+q.w*v);}
void live_deform(inout vec3 p,inout vec3 n,vec4 tie,out float wear){
	ivec3 k0=ivec3(tie.xyz+0.5),k=k0*2;
	bool inner=tie.w>=4096.0;
	float packed=inner?tie.w-4096.0:tie.w;
	float a=floor(packed);
	vec3 w=vec3(0.0,a/2047.0,(packed-a)*2048.0/2047.0);
	w.x=max(0.0,1.0-w.y-w.z);
	vec4 u0=live_texel(k.x),u1=live_texel(k.y),u2=live_texel(k.z);
	wear=u0.w*w.x+u1.w*w.y+u2.w*w.z;
	if(inner){
		// What is inside the car gives way without turning, so that a door that comes in does not pass through a seat.
		if(max(distance(u0.xyz,u1.xyz),max(distance(u1.xyz,u2.xyz),distance(u2.xyz,u0.xyz)))>0.6)w=w.x>=max(w.y,w.z)?vec3(1.0,0.0,0.0):(w.y>=w.z?vec3(0.0,1.0,0.0):vec3(0.0,0.0,1.0));
		p+=u0.xyz*w.x+u1.xyz*w.y+u2.xyz*w.z;
		return;
	}
	vec4 q0=live_texel(k.x+1),q1=live_texel(k.y+1),q2=live_texel(k.z+1);
	vec3 r0=live_place(k0.x),r1=live_place(k0.y),r2=live_place(k0.z);
	// Each node has its own idea of where the vertex went. Where they disagree the sheet has torn or folded sharply:
	// then the vertex stays with the nearest one, so that a tear is a line and not a missing triangle.
	vec3 pa=r0+u0.xyz+live_turn(q0,p-r0),pb=r1+u1.xyz+live_turn(q1,p-r1),pc=r2+u2.xyz+live_turn(q2,p-r2);
	float apart=smoothstep(0.05,0.15,max(distance(pa,pb),max(distance(pb,pc),distance(pc,pa))));
	if(apart>0.0){
		vec3 s=w*w;
		s*=s*w;
		w=mix(w,s/max(1e-6,s.x+s.y+s.z),apart);
	}
	p=w.x*pa+w.y*pb+w.z*pc;
	if(dot(q0,q1)<0.0)q1=-q1;
	if(dot(q0,q2)<0.0)q2=-q2;
	n=normalize(live_turn(normalize(q0*w.x+q1*w.y+q2*w.z),n));
}
vec3 live_keep(vec3 p,mat4 model){
	vec3 w=(model*vec4(p,1.0)).xyz;
	w-=live_road.xyz*min(0.0,dot(live_road,vec4(w,1.0)));
	w-=live_block.xyz*min(0.0,dot(live_block,vec4(w,1.0)));
	return transpose(mat3(model))*(w-model[3].xyz);
}
