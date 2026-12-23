shader_type spatial;
render_mode cull_disabled;
// The body of a car of the live range, as its author made it (colour, roughness, metal, relief, glow, see-through) and
// shaped by the crash solver. lab/look.gd puts the lines in front that a material needs: SEE_THROUGH, CUTOUT, RELIEF, COATED.
#include "res://lab/live.gdshaderinc"
uniform vec4 tint:source_color=vec4(1.0);
uniform sampler2D original:source_color,hint_default_white,filter_linear_mipmap_anisotropic;
uniform sampler2D orm_map:hint_default_white,filter_linear_mipmap;
uniform float metal=0.0;
uniform float rough=0.6;
uniform float shine=0.5;
uniform vec3 glow:source_color=vec3(0.0);
uniform float glow_power=1.0;
uniform sampler2D glow_map:source_color,hint_default_white,filter_linear_mipmap;
#ifdef RELIEF
uniform sampler2D relief:hint_normal,filter_linear_mipmap_anisotropic;
uniform float relief_depth=1.0;
#endif
uniform sampler2D panorama:source_color,filter_linear_mipmap,repeat_enable;
uniform sampler2D grain:filter_linear_mipmap,repeat_enable;
uniform bool paint;
uniform float coat_depth=1.0;
uniform bool glazing;
uniform float pane_low=0.0;      // glass below this height covers lamps
uniform bool lamp;
uniform bool brake_lamp;
uniform bool braking;
uniform float roof=1.5;
varying vec3 rest;
varying float wear;
// Sheet stretched far beyond what it can take has torn: the gap is open.
bool torn(vec3 rest_dx,vec3 rest_dy,vec3 now_dx,vec3 now_dy,float limit){
	mat2 g0=mat2(vec2(dot(rest_dx,rest_dx),dot(rest_dx,rest_dy)),vec2(dot(rest_dx,rest_dy),dot(rest_dy,rest_dy)));
	mat2 g1=mat2(vec2(dot(now_dx,now_dx),dot(now_dx,now_dy)),vec2(dot(now_dx,now_dy),dot(now_dy,now_dy)));
	float det=g0[0][0]*g0[1][1]-g0[0][1]*g0[1][0];
	if(det<1e-20)return false;
	mat2 inv=mat2(vec2(g0[1][1],-g0[0][1]),vec2(-g0[1][0],g0[0][0]))/det;
	mat2 c=inv*g1;
	float tr=c[0][0]+c[1][1];
	float d=c[0][0]*c[1][1]-c[0][1]*c[1][0];
	return 0.5*tr+sqrt(max(0.0,0.25*tr*tr-d))>limit*limit;
}
// The two nearest nuclei of cracks on a pane, fixed to the glass.
vec2 fracture(vec2 p){
	vec2 id=floor(p),q=fract(p);
	float d1=9.0,d2=9.0,pick=0.0;
	for(int y=-1;y<=1;y++)for(int x=-1;x<=1;x++){
		vec2 cell=vec2(float(x),float(y)),key=id+cell;
		vec2 jitter=fract(sin(vec2(dot(key,vec2(27.51,86.23)),dot(key,vec2(39.23,11.1))))*13757.33);
		vec2 delta=cell+0.12+jitter*0.76-q;
		float d=dot(delta,delta);
		if(d<d1){d2=d1;d1=d;pick=jitter.y;}else{d2=min(d2,d);}
	}
	return vec2(sqrt(d2)-sqrt(d1),pick);
}
// The tilt of the flat piece of sheet at p, fading out towards its edges.
vec3 facet(vec2 p){
	vec2 id=floor(p),q=fract(p);
	float d1=9.0,d2=9.0;
	vec3 tilt=vec3(0.0);
	for(int y=-1;y<=1;y++)for(int x=-1;x<=1;x++){
		vec2 cell=vec2(float(x),float(y)),key=id+cell;
		vec3 j=fract(sin(vec3(dot(key,vec2(27.51,86.23)),dot(key,vec2(39.23,11.1)),dot(key,vec2(61.7,23.9))))*13757.33);
		vec2 delta=cell+0.12+j.xy*0.76-q;
		float d=dot(delta,delta);
		if(d<d1){d2=d1;d1=d;tilt=j.zxy-0.5;}else{d2=min(d2,d);}
	}
	return tilt*smoothstep(0.0,0.20,sqrt(d2)-sqrt(d1));
}
void vertex(){
	rest=VERTEX;                 // these meshes are already in the car's own metres
	wear=0.0;
	if(live_on){
		vec3 p=VERTEX,n=normalize(NORMAL);
		live_deform(p,n,CUSTOM0,wear);
		live_moved=p-VERTEX;
		live_corner=live_moved;
		live_home=VERTEX;
		VERTEX=live_keep(p,MODEL_MATRIX);
		NORMAL=n;
	}
}
void fragment(){
	vec3 dx=dFdx(VERTEX),dy=dFdy(VERTEX);
	if(live_on&&(wear>4.0||torn(dFdx(rest),dFdy(rest),dx,dy,glazing?1.35:2.1)||live_parted(rest)))discard;
	vec4 made=texture(original,UV)*tint;
	float open_sky=COLOR.r;      // light baked into the model: gaps, grilles and the cabin lie in shade
#ifdef CUTOUT
	if(made.a<0.5)discard;
#endif
	vec3 orm=texture(orm_map,UV).rgb;
	// White paint on a screen is 1.0, white paint on a car sends back about three quarters of the light.
	vec3 base=made.rgb*mix(0.92,0.68,smoothstep(0.25,1.0,max(made.r,max(made.g,made.b))))*open_sky;
	float rough_here=rough*orm.g,metal_here=metal*orm.b;
	vec3 bx=cross(dy,NORMAL),by=cross(NORMAL,dx);
	float area=dot(dx,bx);
	bool lens=glazing&&rest.y<pane_low;
	bool bends=!glazing||lens;
	float strain=bends?0.55*smoothstep(0.05,0.80,wear):0.0;
	float crease=bends?0.40*smoothstep(0.12,0.85,wear):0.0;
	vec2 local_uv=vec2(rest.x+0.43*rest.z,rest.y+0.76*rest.z);
	float grit=texture(grain,local_uv*0.86).r;
#ifdef RELIEF
	{
		vec3 bump=texture(relief,UV).xyz*2.0-1.0;
		bump.xy*=relief_depth;
		bump.z=sqrt(max(0.0,1.0-dot(bump.xy,bump.xy)));
		vec2 u=dFdx(UV),v=dFdy(UV);
		vec3 t=bx*u.x+by*v.x,b=bx*u.y+by*v.y;
		float size=sign(area)*inversesqrt(max(1e-20,max(dot(t,t),dot(b,b))));
		NORMAL=normalize(t*size*bump.x-b*size*bump.y+NORMAL*bump.z);
	}
#endif
	float split=0.0,damage=0.0;
	if(glazing&&wear>0.004){
		// Cracked where the pane has yielded. The laminated windscreen stays in its frame, a lamp's cover falls out in pieces.
		damage=clamp(wear*(rest.x<0.0?3.0:1.0),0.0,1.0);
		vec2 pane=vec2(rest.z,rest.y+0.36*rest.x);
		vec2 crack=fracture(pane*(lens?vec2(30.0,34.0):vec2(13.0,15.0))+0.065*sin(pane.yx*62.0));
		if(lens&&damage>0.10+0.5*crack.y)discard;
		float px=max(0.004,fwidth(crack.x));
		float fault=(1.0-smoothstep(0.004,0.015+px,crack.x))*min(1.0,0.039/px)*smoothstep(0.21,0.68,grit+0.15*crack.y);
		vec2 delta=pane-vec2(0.39,roof*0.91);
		float dist=length(delta),phase=atan(delta.y,delta.x)*6.0+0.20*sin(dist*45.0)+grit*0.32;
		float rays=abs(sin(phase))*dist,width=max(0.002,fwidth(rays));
		float star=(1.0-smoothstep(0.002,0.004+width,rays))*min(1.0,0.012/width);
		float front=smoothstep(0.08,0.42,damage+0.25*(grit-0.5));
		split=front*max(star,fault*0.74)*smoothstep(0.02,0.28,damage);
		base+=vec3(0.028,0.037,0.042)*front*damage;
	}
	float cut=0.0,scrape=0.0,abrasion=0.0;
	if(bends&&wear>0.02){
		// Folds finer than the net: sheet that has yielded lies in flat facets between sharp creases.
		vec3 tilt=facet(local_uv*9.0)*0.62+facet(local_uv.yx*21.0+3.7)*0.24;
		tilt=mat3(VIEW_MATRIX)*(mat3(MODEL_MATRIX)*tilt);
		NORMAL=normalize(NORMAL+smoothstep(0.03,0.60,wear)*(tilt-NORMAL*dot(tilt,NORMAL)));
		float flake=textureLod(grain,local_uv*vec2(8.6,17.0),0.0).r;
		scrape=smoothstep(0.40,0.95,strain)*smoothstep(0.50,0.68,textureLod(grain,local_uv*vec2(0.52,5.6),0.0).r);
		cut=smoothstep(0.24,0.81,strain)*smoothstep(0.52,0.68,0.6*grit+0.4*flake);
		abrasion=smoothstep(0.25,0.8,strain)*smoothstep(0.35,0.78,grit);
	}
	vec3 look=mix(base,vec3(0.25,0.26,0.26),scrape*0.8);
	if(paint){
		look=mix(look,vec3(0.18,0.175,0.155),abrasion*0.62);
		look*=1.0-0.53*crease;
		look=mix(look,vec3(0.34,0.33,0.31),cut*0.78);
	}else look*=1.0-0.40*crease;
	ALBEDO=look;
	float scuff=clamp(0.55*scrape+0.84*cut+0.52*abrasion,0.0,1.0);
	ROUGHNESS=clamp(mix(rough_here+0.27*strain,0.54,paint?scuff*0.62:0.0),0.04,1.0);
	METALLIC=mix(metal_here,0.80,paint?max(cut,abrasion*0.7):0.0);
	SPECULAR=shine;
	vec3 light=glow*glow_power*texture(glow_map,UV).rgb*(1.0-smoothstep(0.05,0.5,strain));
	if(lamp)light+=base*0.55*(1.0-smoothstep(0.045,0.4,strain));
	if(brake_lamp)light+=base*vec3(1.0,0.16,0.10)*(braking?2.6:0.045)*(1.0-smoothstep(0.045,0.4,strain));
	float shell=0.0;
#ifdef COATED
	// Clear coat: it mirrors the sky and the horizon of the range. Scratches break it up.
	CLEARCOAT=0.8*coat_depth*(1.0-cut)*(1.0-strain);
	CLEARCOAT_ROUGHNESS=clamp(0.10+0.56*scuff,0.10,0.94);
	shell=coat_depth*(1.0-0.85*scuff)*(1.0-0.85*strain);
#endif
	if(glazing||shell>0.0){
		vec3 n=normalize((INV_VIEW_MATRIX*vec4(NORMAL,0.0)).xyz),v=normalize((INV_VIEW_MATRIX*vec4(VIEW,0.0)).xyz);
		float fres=pow(1.0-clamp(dot(n,v),0.0,1.0),4.0);
		vec3 r=reflect(-v,n);
		vec2 sky=vec2(atan(r.x,-r.z)/6.2831853+0.5,0.5-asin(clamp(r.y,-1.0,1.0))/3.141593);
		vec3 env=textureLod(panorama,sky,0.65+strain*3.6).rgb;
		env=mix(vec3(0.048,0.062,0.072),env,smoothstep(-0.35,0.08,r.y))*vec3(0.90,0.95,1.0);
		float coat=glazing?(0.06+0.42*fres)*(1.0-smoothstep(0.25,0.7,rough_here)):shell*(0.085+0.32*fres);
		light+=env*coat*open_sky;
#ifdef SEE_THROUGH
		made.a=clamp(made.a+fres*0.30+split*0.48+damage*0.16,0.0,1.0);
#endif
	}
	EMISSION=light+vec3(0.49,0.60,0.63)*split;
#ifdef SEE_THROUGH
	ALPHA=made.a;
#endif
}
