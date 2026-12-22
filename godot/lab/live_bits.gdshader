shader_type spatial;
render_mode skip_vertex_transform, cull_disabled, shadows_disabled;
// Everything small that flies: sparks, flakes of paint and plastic, glass. An instance says where, when and how fast it
// was born; its flight, its bounces and where it comes to rest follow from that, so nothing has to be moved and any
// moment can be shown again. Columns: speed | born, life, size | ground there, chance, kind. Origin: birthplace.
uniform float now=0.0;
uniform int form=0;                  // 0 spark, 1 flake, 2 glass
uniform float gravity=9.81;
uniform vec4 room=vec4(-1e5,1e5,9.5,0.0);   // x from, x to, half width: walls it does not pass
uniform vec4 paint:source_color=vec4(0.6);
varying float heat;
varying float dice;
varying float sort;
float hash(float n){return fract(sin(n*91.3458)*47453.5453);}
void vertex(){
	vec3 v0=MODEL_MATRIX[0].xyz,at=MODEL_MATRIX[3].xyz;
	float t=now-MODEL_MATRIX[1].x,life=MODEL_MATRIX[1].y,size=MODEL_MATRIX[1].z,low=MODEL_MATRIX[2].x;
	dice=MODEL_MATRIX[2].y;
	sort=MODEL_MATRIX[2].z;
	if(t<0.0||t>life||size<=0.0){
		VERTEX=vec3(0.0,0.0,2.0);
		NORMAL=vec3(0.0,0.0,1.0);
	}else{
		float h=max(at.y-low,0.0),vy=v0.y,left=t,run=0.0,keep=1.0,y=0.0,turn=0.0;
		bool still=false;
		for(int i=0;i<4;i++){
			float T=(vy+sqrt(vy*vy+2.0*gravity*h))/gravity,u=min(left,T);
			run+=keep*u;
			turn+=keep*u;
			y=h+vy*u-0.5*gravity*u*u;
			if(left<=T)break;
			left-=T;
			vy=(gravity*T-vy)*(form==1?0.30:0.38);
			h=0.0;
			keep*=0.56;
			if(i==3){still=true;run+=keep*0.2*(1.0-exp(-left*5.0));y=0.0;}
		}
		vec3 p=vec3(at.x+v0.x*run,low+max(y,0.0)+(form==0?0.01:size*(form==2?0.45:0.1)),at.z+v0.z*run);
		if(p.x>room.y)p.x=room.y-(p.x-room.y)*0.35;
		if(p.x<room.x)p.x=room.x+(room.x-p.x)*0.35;
		if(at.y<room.w){p.z=p.z>room.z?room.z-(p.z-room.z)*0.3:(p.z<-room.z?-room.z+(-room.z-p.z)*0.3:p.z);}
		vec3 n=NORMAL,q=VERTEX;
		if(form==0){
			// a streak as long as the eye holds it
			vec3 vel=vec3(v0.x*keep,vy-gravity*left,v0.z*keep);
			vec3 a=(VIEW_MATRIX*vec4(p,1.0)).xyz,d=mat3(VIEW_MATRIX)*vel;
			float len=clamp(length(vel)*0.012,0.012,0.22)*(1.0-0.6*t/life);
			vec3 dir=normalize(d+vec3(1e-4)),side=normalize(cross(dir,normalize(a)));
			VERTEX=a+dir*q.x*len+side*q.y*size*clamp(-a.z*0.12,1.0,3.5);
			NORMAL=vec3(0.0,0.0,1.0);
			heat=1.0-t/life;
		}else{
			float spin=(still?0.0:1.0)*turn*(6.0+18.0*hash(dice+0.3));
			vec3 ax=normalize(vec3(hash(dice)-0.5,hash(dice+0.1)-0.5,hash(dice+0.2)-0.5)+vec3(1e-3));
			float yaw=hash(dice+0.7)*6.2831853;
			mat3 lie=mat3(vec3(cos(yaw),0.0,sin(yaw)),vec3(0.0,1.0,0.0),vec3(-sin(yaw),0.0,cos(yaw)));
			vec3 s=form==1?vec3(1.0,0.09,0.35+0.6*hash(dice+0.5)):vec3(1.0,0.7,0.6+0.7*hash(dice+0.5));
			q=lie*(q*s*size);
			n=normalize(lie*(n/s));
			float c=cos(spin),k=sin(spin);
			q=q*c+cross(ax,q)*k+ax*dot(ax,q)*(1.0-c);
			n=n*c+cross(ax,n)*k+ax*dot(ax,n)*(1.0-c);
			VERTEX=(VIEW_MATRIX*vec4(p+q,1.0)).xyz;
			NORMAL=normalize(mat3(VIEW_MATRIX)*n);
			heat=0.0;
		}
	}
}
void fragment(){
	if(form==0){
		vec3 hot=mix(vec3(1.0,0.16,0.02),vec3(1.0,0.86,0.52),smoothstep(0.25,0.95,heat));
		ALBEDO=vec3(0.0);
		EMISSION=hot*(0.5+3.2*heat*heat);
		ROUGHNESS=1.0;
		SPECULAR=0.0;
	}else if(form==1){
		float d=hash(dice+0.9);
		vec3 c=sort>1.5?vec3(0.035)+0.05*d:(d<0.5?paint.rgb*0.8:(d<0.8?vec3(0.045):vec3(0.42)));
		ALBEDO=c;
		METALLIC=sort>1.5?0.0:(d>=0.8?0.7:0.0);
		ROUGHNESS=0.46;
	}else{
		ALBEDO=vec3(0.50,0.60,0.60);
		METALLIC=0.35;
		ROUGHNESS=0.06+0.1*hash(dice+0.4);
		SPECULAR=0.9;
		EMISSION=vec3(0.045,0.055,0.055);
	}
}
