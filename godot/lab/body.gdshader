shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
#include "res://lab/fe.gdshaderinc"
#include "res://lab/live.gdshaderinc"
uniform vec4 tint : source_color = vec4(1.0);
uniform sampler2D original : source_color, hint_default_white, filter_linear_mipmap_anisotropic;
uniform sampler2D panorama : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D grain : filter_linear_mipmap, repeat_enable;
uniform mat4 to_body;
uniform mat4 from_body;
uniform vec3 crush;
uniform float floor_crush;
uniform float nose;
uniform float recovery=0.0;
uniform float roof;
uniform float metal;
uniform float rough;
uniform bool glazing;
uniform bool side_window;
uniform bool gentra_lens;
uniform vec3 panes;
uniform bool platen;
uniform vec2 press_bounds=vec2(0.0,100.0);
varying float crease;
uniform bool paint;
uniform bool gentra_front_detail;
uniform vec2 gentra_bonnet_lift;
varying float front_sheet_fold;
uniform bool plate;
uniform bool lamp;
uniform vec2 lamp_power = vec2(1.0);
uniform bool brake_lamp;
uniform bool braking;
uniform vec2 side_depth;
varying float strain;
varying vec3 rest;
varying vec3 rest_n;
// Crash-test photo targets: 100 mm yellow and black quadrant discs that
// the high-speed cameras track, fixed to the panels they sit on.
uniform bool targets;
float quadrant(vec2 p,vec2 c){
	vec2 d=p-c;
	float r=length(d);
	if(r>0.058)return -1.0;
	if(r>0.050)return 0.0;
	return (d.x*d.y>0.0)?1.0:0.0;
}
// A stable pair of nearest crack nuclei on each pane. Rest coordinates
// keep the damage attached to the glass throughout a replay.
vec2 fracture(vec2 p){
	vec2 id=floor(p);
	vec2 q=fract(p);
	float d1=9.0;
	float d2=9.0;
	float pick=0.0;
	for(int y=-1;y<=1;y++){
		for(int x=-1;x<=1;x++){
			vec2 cell=vec2(float(x),float(y));
			vec2 key=id+cell;
			vec2 jitter=fract(sin(vec2(dot(key,vec2(27.51,86.23)),dot(key,vec2(39.23,11.1))))*13757.33);
			vec2 delta=cell+0.12+jitter*0.76-q;
			float d=dot(delta,delta);
			if(d<d1){d2=d1;d1=d;pick=jitter.y;}
			else{d2=min(d2,d);}
		}
	}
	return vec2(sqrt(d2)-sqrt(d1),pick);
}
// The tilt of the facet at p, fading out towards its edges.
vec3 facet(vec2 p){
	vec2 id=floor(p);
	vec2 q=fract(p);
	float d1=9.0;
	float d2=9.0;
	vec3 tilt=vec3(0.0);
	for(int y=-1;y<=1;y++){
		for(int x=-1;x<=1;x++){
			vec2 cell=vec2(float(x),float(y));
			vec2 key=id+cell;
			vec3 j=fract(sin(vec3(dot(key,vec2(27.51,86.23)),dot(key,vec2(39.23,11.1)),dot(key,vec2(61.7,23.9))))*13757.33);
			vec2 delta=cell+0.12+j.xy*0.76-q;
			float d=dot(delta,delta);
			if(d<d1){d2=d1;d1=d;tilt=j.zxy-0.5;}
			else{d2=min(d2,d);}
		}
	}
	return tilt*smoothstep(0.0,0.20,sqrt(d2)-sqrt(d1));
}
uniform bool localized;
// Node-beam cage (cage.gd): 7 x 3 x 5 nodes, one texel each, xyz = node
// displacement in body space, w = plastic strain of the beams at the node.
uniform bool caged;
uniform sampler2D cage_field : filter_nearest;
uniform vec3 cage_origin;
uniform vec3 cage_step = vec3(1.0);
vec4 cage_node(int x,int y,int z,int row){
	return texelFetch(cage_field,ivec2((x*3+y)*5+z,row),0);
}
vec4 cage_row(vec3 p,int row){
	vec3 u=clamp((p-cage_origin)/cage_step,vec3(0.0),vec3(6.0,2.0,4.0));
	ivec3 i=min(ivec3(u),ivec3(5,1,3));
	vec3 f=u-vec3(i);
	vec4 a=mix(mix(cage_node(i.x,i.y,i.z,row),cage_node(i.x+1,i.y,i.z,row),f.x),mix(cage_node(i.x,i.y+1,i.z,row),cage_node(i.x+1,i.y+1,i.z,row),f.x),f.y);
	vec4 b=mix(mix(cage_node(i.x,i.y,i.z+1,row),cage_node(i.x+1,i.y,i.z+1,row),f.x),mix(cage_node(i.x,i.y+1,i.z+1,row),cage_node(i.x+1,i.y+1,i.z+1,row),f.x),f.y);
	return mix(a,b,f.z);
}
vec4 cage_at(vec3 p){
	return cage_row(p,0);
}
// Dense dynamic front body (softbody.gd): 9 x 4 x 5 nodes over the front
// 1.7 m, xyz = displacement, w = plastic strain. Blended over the cage.
uniform bool soft_on;
uniform sampler2D soft_field : filter_nearest;
uniform vec3 soft_origin;
uniform vec3 soft_step = vec3(1.0);
vec4 soft_node(int x,int y,int z){
	return texelFetch(soft_field,ivec2((x*4+y)*5+z,0),0);
}
vec4 soft_at(vec3 p){
	vec3 u=clamp((p-soft_origin)/soft_step,vec3(0.0),vec3(8.0,3.0,4.0));
	ivec3 i=min(ivec3(u),ivec3(7,2,3));
	vec3 f=u-vec3(i);
	vec4 a=mix(mix(soft_node(i.x,i.y,i.z),soft_node(i.x+1,i.y,i.z),f.x),mix(soft_node(i.x,i.y+1,i.z),soft_node(i.x+1,i.y+1,i.z),f.x),f.y);
	vec4 b=mix(mix(soft_node(i.x,i.y,i.z+1),soft_node(i.x+1,i.y,i.z+1),f.x),mix(soft_node(i.x,i.y+1,i.z+1),soft_node(i.x+1,i.y+1,i.z+1),f.x),f.y);
	return mix(a,b,f.z);
}
uniform float post_depth[9];
varying float depth_front;
uniform float clear_alpha=-1.0;
uniform float lacquer=0.0;
void vertex(){
	vec3 p=(to_body*vec4(VERTEX,1.0)).xyz;
	rest=p;
	front_sheet_fold=0.0;
	rest_n=normalize((to_body*vec4(NORMAL,0.0)).xyz);
	if(live_on){
	// The solver runs while the car is driven; these meshes are already in the car's own metres.
	vec3 lp=VERTEX,ln=normalize(NORMAL);
	float wear;
	live_deform(lp,ln,CUSTOM0,wear);
	live_moved=lp-VERTEX;
	live_corner=live_moved;
	live_home=p;
	VERTEX=live_keep(lp,MODEL_MATRIX);
	NORMAL=ln;
	fe_rest=p;
	fe_work=wear;
	depth_front=0.0;
	crease=glazing?0.0:0.40*smoothstep(0.12,0.85,wear);
	strain=glazing?0.0:0.55*smoothstep(0.05,0.80,wear);
	}else if(fe_on){
	// Computed offline with explicit finite elements; nothing is added to the shape here.
	vec3 fp=VERTEX,fn=NORMAL,fr;
	float fw;
	fe_deform(fp,fn,CUSTOM0,fr,fw,FE_SUN);
	VERTEX=fp;
	NORMAL=fn;
	fe_rest=fr;
	fe_work=fw;
	depth_front=0.0;
	crease=glazing?0.0:0.40*smoothstep(0.12,0.85,fe_work);
	strain=glazing?0.0:0.55*smoothstep(0.05,0.80,fe_work);
	}else if(caged){
	// The lattice carries the gross shape. Plastic strain adds the sheet
	// metal scale the coarse nodes cannot hold: folds across the load path,
	// hinge lines and pleats, all fixed to the rest position.
	vec4 c=cage_at(p);
	if(soft_on){
		vec3 u=(p-soft_origin)/soft_step;
		float w=smoothstep(-0.6,0.4,u.x)*(1.0-smoothstep(2.8,3.5,u.y));
		if(w>0.0){
			vec4 f=soft_at(p);
			// The dense net shapes the folds; the calibrated cage keeps
			// the overall stroke where the net has stacked solid.
			f.x=min(f.x,c.x+0.06);
			c=mix(c,vec4(f.xyz,max(c.w,f.w)),w);
		}
	}
	float s=clamp(c.w,0.0,1.0);
	crease=0.0;
	float moved=smoothstep(0.004,0.06,length(c.xyz));
	float amp=s*moved;
	float pleat=0.64-abs(sin(11.3*p.x+2.7*p.z+1.4*sin(4.3*p.z+2.1*p.y)));
	float hinge=sin(5.7*p.x-3.3*p.z+0.5*sin(13.2*p.y));
	float folds=sin(20.1*p.z+4.3*p.y)*cos(p.x*5.1);
	vec3 q=p+c.xyz;
	if(localized){
		// A post is narrower than the node spacing across the car. The
		// lattice gives the broad fold, the measured lane profile adds the
		// sharp wrap around the post on top of it.
		float u=clamp(p.z/0.225+4.0,0.0,8.0);
		int k=min(int(u),7);
		float lane=mix(post_depth[k],post_depth[k+1],u-float(k));
		float lattice_front=-cage_at(vec3(nose,p.y,p.z)).x;
		float wrap=max(0.0,lane-lattice_front);
		q.x-=wrap*clamp((p.x-(nose-1.3))/1.3,0.0,1.0);
		s=max(s,clamp(wrap*2.0,0.0,1.0)*step(nose-1.3,p.x));
	}
	// Separate the bonnet skin from the two wing skins. These are rest-space
	// masks in the Gentra model, not collision volumes. The existing solved
	// field still sets intrusion; only motion normal to each sheet is added.
	float gn=clamp((p.x-0.45*nose)/(0.55*nose),0.0,1.0);
	float gz=abs(p.z);
	float bonnet=paint && gentra_front_detail
		? smoothstep(0.05,0.31,gn)*(1.0-smoothstep(0.87,1.0,gn))
			*smoothstep(0.39,0.51,p.y/roof)*(1.0-smoothstep(0.45,0.60,gz)) : 0.0;
	float wing=paint && gentra_front_detail
		? smoothstep(0.00,0.30,gn)*(1.0-smoothstep(0.84,1.0,gn))
			*smoothstep(0.48,0.73,gz)*smoothstep(0.28,0.45,p.y/roof)
			*(1.0-smoothstep(0.57,0.71,p.y/roof)) : 0.0;
	float panel=max(bonnet,wing);
	// Accordion folds: a member shortened to ratio r keeps its sheet
	// length, so the panel folds out of plane with an amplitude of about
	// (wavelength/pi)*sqrt(1-r*r). Folds run across the shortened axis.
	if(s>0.01){
		vec3 r=clamp(cage_row(p,1).xyz,0.05,1.0);
		vec3 nb=normalize(mat3(to_body)*NORMAL);
		float jitter=1.9*sin(2.3*p.z+1.1*p.y)+0.8*sin(7.1*p.y-3.3*p.z);
		float fx=sin(6.2832*p.x/0.16+jitter);
		float fy=sin(6.2832*p.y/0.13+1.3*sin(3.7*p.x+2.1*p.z));
		float fz=sin(6.2832*p.z/0.15+1.4*sin(2.9*p.x+3.1*p.y));
		vec3 a=0.048*sqrt(clamp(1.0-r*r,0.0,1.0));
		q+=nb*(a.x*fx+a.y*fy+a.z*fz)*(1.0-0.82*panel);
		crease=max(crease,clamp(dot(a,vec3(abs(fx),abs(fy),abs(fz)))*14.0,0.0,1.0));
	}
	// Deep strokes fold the sheet harder than shallow ones.
	float deep=s*smoothstep(0.05,0.7,length(c.xyz));
	q.x+=amp*(0.032*pleat+0.012*folds)+deep*0.05*hinge;
	q.y+=amp*(0.052*pleat+0.026*hinge)+deep*0.07*pleat;
	q.z+=(amp*(0.034*hinge+0.022*folds)+deep*0.06*abs(pleat))*sign(p.z);
	// Bonnet and boot lid: the panel shortens faster than its hinge line
	// and rises into a ridge across the car.
	float lid=smoothstep(0.42,0.62,p.y/roof)*smoothstep(0.25,0.7,abs(p.x)/nose);
	float ridge=1.0-smoothstep(0.0,0.5,abs(p.x-sign(p.x)*0.55*nose+0.15*p.z*p.z));
	q.y+=lid*deep*(0.20*ridge+0.05*pleat)*(1.0-0.67*bonnet);
	if(panel>0.0){
		// Derive the shape from the near rail versus centre stroke. Keep
		// one main hard crease and a broader return, not a sinusoidal wave.
		float center_pull=-cage_at(vec3(p.x,p.y,0.0)).x;
		float rail_diff=clamp(-c.x-center_pull,-0.42,0.42);
		float load=smoothstep(0.035,0.62,max(-c.x,0.0))*(0.40+0.60*s);
		float line=gn-(0.51+0.10*p.z+0.12*gz*gz+0.26*rail_diff);
		float crown=1.0-smoothstep(0.018,0.26,abs(line));
		float return_fold=1.0-smoothstep(0.04,0.25,abs(line+0.28));
		float fline=gn-0.46-0.34*(p.y-0.55)-0.20*rail_diff;
		float edge=1.0-smoothstep(0.008,0.20,abs(fline));
		q.y+=bonnet*load*(0.32*crown-0.077*return_fold);
		q.z+=sign(p.z)*wing*load*(0.138*edge-0.059*return_fold);
		q.y+=wing*load*0.094*edge;
		q.x-=load*(0.048*bonnet*crown+0.023*wing*edge);
		// Mask the hood skin by rest position and normal; fenders and lower
		// front trim stay on the deformation lattice and do not follow it.
		float seam=(1.0-smoothstep(0.48,0.56,gz))*smoothstep(0.34,0.78,rest_n.y);
		seam*=smoothstep(0.98,1.13,p.x)*(1.0-smoothstep(2.08,2.19,p.x));
		float lever=max(0.0,p.x-1.00);
		float lift=gentra_bonnet_lift.x*(1.0+gentra_bonnet_lift.y*p.z)*seam;
		q.y+=lever*sin(lift);
		q.x-=lever*(1.0-cos(lift));
		front_sheet_fold=load*max(bonnet*crown,wing*edge);
	}
	depth_front=s;
	crease=max(crease,clamp(amp*(0.55+0.45*abs(hinge)),0.0,1.0));
	strain=clamp(1.15*s*(0.35+0.65*moved),0.0,1.0);
	if(platen){
		// Fixed hinge lines on the pillars, followed by a lower door fold.
		float depth=max(0.0,roof-press_bounds.y);
		float level=p.y/roof;
		float cabin=1.0-smoothstep(0.45,0.74,abs(p.x)/nose);
		float arch=1.0-smoothstep(0.0,0.19,abs(level-0.77));
		float panel=1.0-smoothstep(0.0,0.22,abs(level-0.39));
		float bend=cabin*arch*smoothstep(0.05,0.31,depth);
		float bulge=panel*smoothstep(0.34,0.72,depth);
		q.z+=clamp(p.z*2.0,-1.0,1.0)*(0.084*bend+0.067*bulge)*(1.0+0.25*hinge);
		q.x+=0.048*bend*sin(p.x*3.6+p.z);
		crease=max(crease,0.54*bend+0.38*bulge);
		q.y=clamp(q.y,press_bounds.x,press_bounds.y);
	}
	q.x+=recovery*smoothstep(nose-1.25,nose,p.x)*smoothstep(0.0,0.08,-c.x);
	VERTEX=(from_body*vec4(q,1.0)).xyz;
	}else{
	depth_front=crush.x;
	if(localized){
		float u=clamp(p.z/0.225+4.0,0.0,8.0);
		int i=min(int(u),7);
		depth_front=mix(post_depth[i],post_depth[i+1],u-float(i));
	}
	float front=smoothstep(0.05,nose,p.x);
	float band=smoothstep(-0.42,nose-0.25,p.x);
	float right_d=side_depth.y*smoothstep(-0.32,0.72,p.z);
	float left_d=side_depth.x*smoothstep(-0.32,0.72,-p.z);
	float dent=left_d+right_d;
	float folds=sin(20.1*p.z+4.3*p.y)*cos(p.x*5.1);
	float buckle=min(1.0,depth_front)*smoothstep(0.30,0.75,p.y);
	float ridge=1.0-smoothstep(0.0,0.76,abs(p.x-0.61*nose+0.19*p.z*p.z));
	float rib=11.3*p.x+2.7*p.z+1.4*sin(4.3*p.z+2.1*p.y);
	float pleat=0.64-abs(sin(rib));
	float hinge=sin(5.7*p.x-3.3*p.z+0.5*sin(13.2*p.y));
	float lip=smoothstep(0.3,0.94,p.x/nose)*(1.0-smoothstep(0.93,1.0,p.x/nose));
	float twist=buckle*lip;
	p.x+=twist*(0.075*hinge+0.061*pleat);
	p.y+=twist*(0.159*pleat+0.07*hinge+0.064*p.z);
	p.z+=twist*0.07*hinge;
	p.x-=depth_front*(front*0.78+band*0.22);
	p.y+=buckle*(ridge*(0.36+0.19*pleat)+front*0.16*pleat);
	p.z+=front*min(1.0,depth_front)*(0.14*sign(p.z)+0.11*pleat+0.04*folds);
	float h=clamp(p.y/roof,0.0,1.0);
	crease=0.0;
	if(platen && crush.y>0.0){
		// Layered crush zones. First shorten the roof rails and pillars,
		// then buckle the doors. Preserve the sill during early contact.
		float gap=roof-crush.y;
		float q=crush.y/roof;
		float sill=roof*0.17;
		float belt=roof*0.595;
		float floor_y=min(sill,gap*0.47);
		float ledge=min(belt,floor_y+(gap-floor_y)*0.86);
		float lower=clamp((rest.y-sill)/(belt-sill),0.0,1.0);
		float upper=clamp((rest.y-belt)/(roof-belt),0.0,1.0);
		float y=rest.y<sill?rest.y*floor_y/sill:mix(floor_y,ledge,lower);
		y+=upper*(gap-ledge);
		float hinge_a=1.0-abs(upper*2.0-1.0);
		float hinge_b=1.0-abs(lower*2.0-1.0);
		float lateral=clamp(rest.z*3.0,-1.0,1.0);
		float pillar=hinge_a*smoothstep(0.0,0.41,q);
		float door=hinge_b*smoothstep(0.32,0.75,q);
		float wave=abs(sin(rest.x*6.1+rest.y*5.4+rest.z*1.6));
		float kink=0.55-wave;
		p.z+=lateral*(pillar*(0.18+0.21*kink)+door*(0.23+0.17*hinge));
		p.x+=0.15*pillar*sin(3.4*rest.x+rest.z)+0.115*door*hinge;
		float crown=smoothstep(0.77,0.995,h)*smoothstep(0.0,0.23,q);
		float crimp=0.066*abs(pleat)*crown+0.085*kink*(pillar+door);
		p.y=clamp(y-crimp,0.0,gap);
		crease=clamp(pillar+door+0.31*crown,0.0,1.0)*wave;
	}else{
		p.y-=crush.y*pow(h,1.12);
		p.z+=min(1.0,crush.y)*(0.19*sign(p.z)+0.075*folds)*sin(h*3.14159);
		p.x+=crush.y*(0.15*sin(p.x*1.8)+0.05*folds)*h;
	}
	// Wheel-first impact drives the rockers upward and flares the arches.
	// Preserve the roof and glass until the lower structure bottoms out.
	if(floor_crush>0.0){
		float load=smoothstep(0.06,0.54,floor_crush/roof);
		float lower=1.0-smoothstep(0.11,0.74,h);
		float rail=lower*load;
		float arches=1.0-smoothstep(0.15,0.73,abs(abs(rest.x)-nose*0.59));
		// Map the sill, waist and roof to ordered heights. No flat clipping
		// plane through the doors or bonnet on a saturated stroke.
		float gap=roof-floor_crush;
		float sill=0.13*roof;
		float belt=0.62*roof;
		float sill_y=mix(sill,0.053,load);
		float waist_y=max(sill_y+0.10,belt-0.83*floor_crush);
		float door_u=clamp((rest.y-sill)/(belt-sill),0.0,1.0);
		float top_u=clamp((rest.y-belt)/(roof-belt),0.0,1.0);
		float shape=rest.y<sill?rest.y*sill_y/sill:mix(sill_y,waist_y,door_u);
		shape+=top_u*(gap-waist_y);
		float kink=rail*(0.043*hinge+0.038*pleat+0.088*arches)*sin(3.14159*door_u);
		p.y=max(0.035*load,shape+kink);
		p.z+=rail*clamp(rest.z*2.5,-1.0,1.0)*(0.105+0.09*folds+0.081*arches);
		p.x+=0.09*rail*pleat;
		crease=rail*(0.63+0.31*hinge);
	}
	p.z-=(right_d-left_d)*(1.0+0.16*folds);
	p.y+=dent*(0.12+0.07*pleat);
	strain=clamp(0.43*floor_crush/roof+crease*0.52+(front+0.22*ridge)*depth_front+h*crush.y+dent,0.0,1.0);
	if(platen) p.y=clamp(p.y,press_bounds.x,press_bounds.y);
	VERTEX=(from_body*vec4(p,1.0)).xyz;
	}
	FE_SHADE;
}
void fragment(){
	if((fe_on||live_on)&&fe_torn(dFdx(fe_rest),dFdy(fe_rest),dFdx(VERTEX),dFdy(VERTEX),glazing?1.35:2.1))discard;
	if(live_on&&(fe_work>4.0||live_parted(fe_rest)))discard;
	vec3 base=texture(original,UV).rgb*tint.rgb;
	vec2 local_uv=vec2(rest.x+0.43*rest.z,rest.y+0.76*rest.z);
	float grit=texture(grain,local_uv*0.86).r;
	float scrape=smoothstep(0.40,0.95,strain)*smoothstep(0.50,0.68,texture(grain,local_uv*vec2(0.52,5.6)).r);
	float dirt=(1.0-smoothstep(0.04,0.62,rest.y))*smoothstep(0.38,0.78,grit);
	float split=0.0;
	float circuit=rest.z<0.0?lamp_power.x:lamp_power.y;
	bool projector=gentra_lens && rest.x>1.68 && rest.y>0.49;
	bool side_pane=side_window || (abs(rest.z)>0.645 && abs(rest.x)<nose*0.55);
	float damage=side_pane?(rest.z<0.0?panes.y:panes.z):panes.x;
	if((fe_on||live_on) && !side_pane)damage=clamp(fe_work*(rest.x<0.0?3.0:1.0),0.0,1.0);      // cracked where the computed pane has yielded
	else if(rest.x<-nose*0.35 && !side_pane)damage*=0.18;
	if(glazing && !projector && damage>0.015){
		vec2 pane=side_pane?vec2(rest.x,rest.y):vec2(rest.z,rest.y+0.36*rest.x);
		vec2 crack=fracture(pane*vec2(13.0,15.0)+0.065*sin(pane.yx*62.0));
		float px=max(0.004,fwidth(crack.x));
		float fault=(1.0-smoothstep(0.004,0.015+px,crack.x))*min(1.0,0.039/px);
		fault*=smoothstep(0.21,0.68,grit+0.15*crack.y);
		if(side_pane){
			split=fault*smoothstep(0.08,0.49,damage);
			if(damage>=0.64 && damage>0.44+crack.y*0.56)discard;
		}else{
			// Laminated glass stays in the frame. Branching radial cracks
			// originate near the more heavily loaded A pillar.
			vec2 delta=pane-vec2(panes.y>=panes.z?-0.39:0.39,roof*0.91);
			float dist=length(delta);
			float phase=atan(delta.y,delta.x)*6.0+0.20*sin(dist*45.0)+grit*0.32;
			float rays=abs(sin(phase))*dist;
			float width=max(0.002,fwidth(rays));
			float star=(1.0-smoothstep(0.002,0.004+width,rays))*min(1.0,0.012/width);
			float front=fe_on||live_on?smoothstep(0.08,0.42,damage+0.25*(grit-0.5)):1.0-smoothstep(damage*0.82,damage*1.21+0.04,dist);
			split=front*max(star,fault*0.74)*smoothstep(0.02,0.28,damage);
			base+=vec3(0.028,0.037,0.042)*front*damage;
		}
	}
	vec3 face=cross(dFdx(VERTEX),dFdy(VERTEX));
	face=face/max(0.00000001,length(face));
	if(dot(face,NORMAL)<0.0)face=-face;
	if(!fe_on&&!live_on)NORMAL=normalize(mix(NORMAL,face,max(strain*0.82,0.97*smoothstep(0.02,0.30,front_sheet_fold))));
	// Fine paint texture and torn clear coat follow the rest surface.
	vec2 chip_uv=local_uv*vec2(8.6,17.0);
	float flake=texture(grain,chip_uv).r;
	float cut=smoothstep(0.24,0.81,strain)*smoothstep(0.52,0.68,0.6*grit+0.4*flake);
	float bump=(paint?0.00008:0.0)*(flake-0.5)+0.0017*cut;
	if(live_on&&!glazing&&fe_work>0.02){
		// Folds finer than the net: sheet that has yielded lies in flat facets between sharp creases.
		vec3 tilt=facet(local_uv*9.0)*0.62+facet(local_uv.yx*21.0+3.7)*0.24;
		tilt=mat3(VIEW_MATRIX)*(mat3(MODEL_MATRIX)*tilt);
		NORMAL=normalize(NORMAL+smoothstep(0.03,0.60,fe_work)*(tilt-NORMAL*dot(tilt,NORMAL)));
	}
	vec3 dx=dFdx(VERTEX),dy=dFdy(VERTEX);
	vec3 bx=cross(dy,NORMAL),by=cross(NORMAL,dx);
	float area=dot(dx,bx);
	vec3 slope=sign(area)*(dFdx(bump)*bx+dFdy(bump)*by)/max(1e-8,abs(area));
	NORMAL=normalize(NORMAL-slope);
	vec3 n=normalize((INV_VIEW_MATRIX*vec4(NORMAL,0.0)).xyz);
	vec3 v=normalize((INV_VIEW_MATRIX*vec4(VIEW,0.0)).xyz);
	float fres=pow(1.0-clamp(dot(n,v),0.0,1.0),4.0);
	vec3 r=reflect(-v,n);
	vec2 uv=vec2(atan(r.x,-r.z)/6.2831853+0.5,0.5-asin(clamp(r.y,-1.0,1.0))/3.141593);
	vec3 env=textureLod(panorama,uv,0.65+strain*3.6).rgb;
	env=mix(vec3(0.048,0.062,0.072),env,smoothstep(-0.35,0.08,r.y));
	env*=vec3(0.90,0.95,1.0);
	// Diffuse skylight wraps around the upper shoulder even in tree shade.
	float wrap=smoothstep(-0.23,0.49,n.y);
	float strip=exp(-abs(r.y-0.095)*13.0);
	env+=vec3(0.13,0.16,0.19)*wrap+vec3(0.17,0.19,0.21)*strip;
	float coat=paint?0.102+0.32*fres:(glazing?0.185+0.39*fres:lacquer*(0.045+0.30*fres));
	float wheel_spray=(1.0-smoothstep(0.07,0.54,rest.y))*smoothstep(0.32,0.56,texture(grain,local_uv*vec2(1.1,3.3)).r);
	if(paint) {
		dirt=max(dirt,wheel_spray*0.81);
		base*=0.91+0.075*grit;
	}
	if(glazing){
		base*=0.42;
		coat*=smoothstep(0.42,0.88,rest.y);
	}
	if(brake_lamp) base*=vec3(0.66,0.27,0.21);
	ALBEDO=mix(mix(base,vec3(0.16,0.13,0.11),dirt*0.34),vec3(0.25,0.26,0.26),scrape*0.8);
	float abrasion=smoothstep(0.25,0.8,strain)*smoothstep(0.35,0.78,grit);
	if(paint){
		ALBEDO=mix(ALBEDO,vec3(0.18,0.175,0.155),abrasion*0.62);
		ALBEDO*=1.0-0.53*crease;
		ALBEDO*=1.0-0.32*smoothstep(0.19,0.81,strain)*(1.0-abs(dot(NORMAL,VIEW)));
		if(targets){
			float mark=-1.0;
			if(abs(rest_n.z)>0.55){
				vec2 q=rest.xy;
				mark=max(mark,quadrant(q,vec2(1.52,0.80)));
				mark=max(mark,quadrant(q,vec2(0.48,0.64)));
				mark=max(mark,quadrant(q,vec2(-0.55,0.64)));
				mark=max(mark,quadrant(q,vec2(-1.62,0.80)));
			}else if(rest_n.y>0.6){
				vec2 q=rest.xz;
				mark=max(mark,quadrant(q,vec2(-0.25,0.0)));
				mark=max(mark,quadrant(q,vec2(1.55,0.0)));
				mark=max(mark,quadrant(q,vec2(-1.95,0.0)));
			}
			if(mark>=0.0)ALBEDO=mix(vec3(0.012),vec3(0.95,0.78,0.05),mark)*(1.0-0.3*scrape);
		}
	}
	ALBEDO=mix(ALBEDO,vec3(0.34,0.33,0.31),cut*0.78);
	ROUGHNESS=clamp(rough+0.27*strain+0.23*dirt+0.12*scrape+0.08*(grit-0.5),0.04,1.0);
	METALLIC=mix(metal,0.87,cut);
	CLEARCOAT=paint?0.86*(1.0-cut)*(1.0-strain):(glazing?0.54:max(0.03,0.80*lacquer*(1.0-strain)));
	// Dust scatters the coat. Scratches expose substrate and interrupt reflections.
	float scuff=clamp(0.55*scrape+0.84*cut+0.52*abrasion,0.0,1.0);
	CLEARCOAT_ROUGHNESS=paint?clamp(0.085+0.28*dirt+0.56*scuff,0.085,0.94):0.12;
	if(paint){
		coat*=1.0-0.85*scuff;
		METALLIC=mix(METALLIC,0.72,abrasion*(1.0-cut));
		ROUGHNESS=mix(ROUGHNESS,0.54,scuff*0.62);
	}
	// A crease turns its reflection; it does not lose all its paint. Keep
	// a restrained coat on the folded sheet and dull only the scuffed edges.
	float sheet_coat=front_sheet_fold*(1.0-scuff)*0.30;
	CLEARCOAT=max(CLEARCOAT,sheet_coat);
	EMISSION=env*coat*(1.0-0.85*strain-0.12*dirt+sheet_coat)+vec3(0.49,0.60,0.63)*split;
	if(projector){
		// The Gentra GLB uses a smoked outer cover over recessed lamps.
		// Resolve the reflector bowls on that cover in rest coordinates.
		vec2 lens_p=vec2(abs(rest.z),rest.y);
		float near_lens=length((lens_p-vec2(0.555,0.641))*vec2(0.86,1.0));
		float far_lens=length((lens_p-vec2(0.455,0.621))*vec2(1.1,1.0));
		float rim=1.0-smoothstep(0.0015,0.0045,abs(near_lens-0.052));
		float halo=exp(-near_lens*32.0);
		float core=1.0-smoothstep(0.010,0.035,near_lens);
		float drl=(1.0-smoothstep(0.002,0.006,abs(rest.y-0.592-0.08*(lens_p.x-0.56))))*smoothstep(0.42,0.47,lens_p.x)*(1.0-smoothstep(0.63,0.68,lens_p.x));
		float lit=circuit*(1.0-smoothstep(0.045,0.39,strain));
		if(circuit<0.5){
			ALBEDO*=0.38;
			EMISSION*=0.27;
			CLEARCOAT=0.05;
		}
		float bowl=exp(-abs(far_lens-0.03)*150.0);
		EMISSION+=vec3(0.83,0.92,1.0)*(1.75*core+0.24*rim+0.77*halo+0.31*bowl+0.61*drl)*lit;
		ROUGHNESS=0.085+0.39*strain+0.32*(1.0-circuit);
	}
	if(plate){
		float screw=min(distance(UV*vec2(4.56,1.0),vec2(0.12,0.5)),distance(UV*vec2(4.56,1.0),vec2(4.44,0.5)));
		ALBEDO=mix(vec3(0.1),base*0.8,smoothstep(0.023,0.041,screw));
		EMISSION=base*0.075*(1.0-strain);
	}
	// Lens ribs, recessed reflectors and a much brighter projector core.
	if(lamp || brake_lamp){
		vec2 lens=vec2(abs(rest.z)+0.32*(nose-abs(rest.x)),rest.y);
		float rib=0.5+0.5*cos(lens.y*375.0)*cos(lens.x*138.0);
		rib=mix(rib,0.5,smoothstep(0.003,0.012,fwidth(lens.y)));
		float cell=abs(fract(lens.x*8.4+0.15)-0.5);
		float reflector=1.0-smoothstep(0.10,0.47,cell);
		float intact=1.0-smoothstep(0.045,0.5,strain);
		float power=(0.28+0.72*reflector)*(0.7+0.52*rib)*intact;
		ROUGHNESS=0.12+strain*0.48;
		CLEARCOAT=0.75*intact;
		if(lamp) EMISSION=vec3(0.81,0.92,1.0)*power*2.05*circuit;
		if(brake_lamp) EMISSION=vec3(1.0,0.022,0.005)*power*(braking?3.6:0.13);
	}
#ifdef CABIN_GLASS
	// The side panes and laminated windshield transmit the cabin behind them.
	// Keep headlight covers, mirrors and the metal shell in the opaque pass.
	float tint_alpha=clear_alpha>=0.0?clear_alpha:(side_pane?0.70:0.52);
	ALPHA=clamp(tint_alpha+fres*0.31+split*0.48+damage*0.16,0.0,1.0);
#endif
}
