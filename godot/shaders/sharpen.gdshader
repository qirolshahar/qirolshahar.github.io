// Contrast-adaptive sharpening: brings back the crisp edges and texture detail that anti-aliasing and
// texture filtering soften, without halos. One cheap full-screen pass (5 reads per pixel).
// v117: on the light renderer the same pass also takes the stairs out of the edges (after FXAA 3.11 by Timothy Lottes):
// along an edge it looks for the ends of the step and slides the point across by that much. Only points on an edge,
// fewer than one in ten, read more. It costs a fraction of drawing the picture with several samples a point.
shader_type canvas_item;
render_mode unshaded, blend_disabled;

uniform sampler2D screen_tex : hint_screen_texture, filter_linear, repeat_disable;
uniform float amount : hint_range(0.0, 1.0) = 0.6;

uniform float dusk;
uniform float rain;
uniform float moving;
uniform bool soft_lights;
uniform bool smooth_edges = false;
// v119, the mountain road: the film's own tone curve and grade, and the glare round the low sun
uniform bool film = false;
// v145: the city's film: deep shade, bright lights, measured against the project's own film (0 indoors, where the rooms carry their own)
uniform float curve = 0.0;
// how far the lens has opened: in the shade of a street of trees one sees into the shade, and the light outside goes white
uniform float opened = 0.0;
vec3 filmed(vec3 v){
	vec3 x=clamp(v*(0.95+0.52*opened),vec3(0.001),vec3(0.999));
	// v146: measured again, in street photographs of these very streets: the shade is open (its darkest twentieth at 0.08)
	vec3 a=pow(x,vec3(1.28)), b=pow(1.0-x,vec3(1.28))*1.22;
	float l=dot(x,vec3(0.2126,0.7152,0.0722)), c=pow(l,1.28);
	// half by the brightness alone: the contrast rises, the colours do not turn gaudy
	return mix(v*(0.95+0.52*opened),mix(x*(c/(c+pow(1.0-l,1.28)*1.22))/l,a/(a+b),0.42),curve*(1.0-0.45*opened));
}
uniform vec2 sun_at = vec2(-9.0);
uniform float sun_up = 0.0;

vec3 graded(vec3 v, vec2 uv, float aspect){
	// from the engine's plain AgX to the film's (Medium High Contrast), fitted to its own pictures within 0.7 %
	vec3 t=((((0.7373*v-0.909)*v-1.0331)*v+1.781)*v+0.4554)*v+0.0004;
	t=mix(vec3(dot(t,vec3(0.2126,0.7152,0.0722))),t,1.02);
	if(sun_up>0.0){
		vec2 d=(uv-sun_at)*vec2(aspect,1.0);
		float seen=0.0;
		for(int i=0;i<4;i++){
			vec2 o=vec2(float(i%2)-0.5,float(i/2)-0.5)*0.012;
			seen+=smoothstep(0.90,0.985,textureLod(screen_tex,clamp(sun_at+o,vec2(0.002),vec2(0.998)),0.0).g);
		}
		float r2=dot(d,d);
		float glare=0.55*exp(-r2*900.0)+0.24*exp(-r2*70.0)+0.10*exp(-r2*9.0)+0.12*exp(-d.y*d.y*9000.0-d.x*d.x*14.0);
		t+=(vec3(1.0)-t)*vec3(1.0,0.84,0.62)*glare*seen*0.25*sun_up;
	}
	t=clamp(t,vec3(0.0),vec3(1.0));
	t+=0.16*(t*t*(3.0-2.0*t)-t)-0.012;
	float l=dot(t,vec3(0.30,0.59,0.11));
	t+=clamp(1.0-l*1.9,0.0,1.0)*vec3(-0.014,0.004,0.020)+clamp(l*1.6-0.6,0.0,1.0)*vec3(0.022,0.004,-0.030);
	t=max(l+(t-l)*1.06,vec3(0.0));
	t/=1.0+max(t-0.86,vec3(0.0))*0.55;
	vec2 q=uv-0.5;
	t*=1.0-0.62*max(q.x*q.x*1.15+q.y*q.y-0.05,0.0);
	float g=fract(sin(dot(floor(uv/vec2(0.00078125,0.001388889)),vec2(12.9898,78.233))+fract(TIME)*61.7)*43758.5453);
	return t+(g-0.5)*0.016;
}

float lum(vec3 c){ return dot(c,vec3(0.299,0.587,0.114)); }
float at(vec2 uv){ return lum(textureLod(screen_tex,uv,0.0).rgb); }

// how far across the edge this point has to slide (in screen units); n, s, e, w, m: brightness round it
vec2 across(vec2 uv,vec2 px,float m,float n,float s,float e,float w,float span){
	float nw=at(uv+vec2(-px.x,-px.y)), ne=at(uv+vec2(px.x,-px.y)), sw=at(uv+vec2(-px.x,px.y)), se=at(uv+vec2(px.x,px.y));
	float lying=abs(nw+sw-2.0*w)+2.0*abs(n+s-2.0*m)+abs(ne+se-2.0*e);
	float standing=abs(nw+ne-2.0*n)+2.0*abs(w+e-2.0*m)+abs(sw+se-2.0*s);
	bool flat_=lying>=standing;
	float soft=clamp(abs((2.0*(n+s+e+w)+nw+ne+sw+se)/12.0-m)/span,0.0,1.0);
	soft=soft*soft*(3.0-2.0*soft);
	soft=soft*soft*0.55;
	float a=flat_?n:w, b=flat_?s:e;
	float ga=abs(a-m), gb=abs(b-m);
	float side=flat_?px.y:px.x;
	if(ga>=gb) side=-side;
	float mid=0.5*((ga>=gb?a:b)+m), slope=0.25*max(ga,gb);
	vec2 p=uv+(flat_?vec2(0.0,side*0.5):vec2(side*0.5,0.0));
	vec2 go=flat_?vec2(px.x,0.0):vec2(0.0,px.y);
	vec2 pa=p-go, pb=p+go;
	float ea=at(pa)-mid, eb=at(pb)-mid;
	bool da=abs(ea)>=slope, db=abs(eb)>=slope;
	float stride=1.5;
	for(int i=0;i<5;i++){
		if(!da){ pa-=go*stride; ea=at(pa)-mid; da=abs(ea)>=slope; }
		if(!db){ pb+=go*stride; eb=at(pb)-mid; db=abs(eb)>=slope; }
		stride=i<2?2.0:4.0;
	}
	float la=flat_?uv.x-pa.x:uv.y-pa.y, lb=flat_?pb.x-uv.x:pb.y-uv.y;
	float end=la<lb?ea:eb;
	float slide=(end<0.0)!=(m-mid<0.0)?0.5-min(la,lb)/max(la+lb,1e-6):0.0;
	slide=max(slide,soft);
	return flat_?vec2(0.0,slide*side):vec2(slide*side,0.0);
}
vec3 bright(vec2 uv){
	vec3 x=texture(screen_tex,clamp(uv,vec2(0.0),vec2(1.0))).rgb;
	return x*smoothstep(0.48,0.96,max(x.r,max(x.g,x.b)));
}
void fragment() {
	vec2 px = SCREEN_PIXEL_SIZE;
	vec3 c = texture(screen_tex, SCREEN_UV).rgb;
	vec3 n = texture(screen_tex, SCREEN_UV + vec2(0.0, -px.y)).rgb;
	vec3 s = texture(screen_tex, SCREEN_UV + vec2(0.0, px.y)).rgb;
	vec3 e = texture(screen_tex, SCREEN_UV + vec2(px.x, 0.0)).rgb;
	vec3 w = texture(screen_tex, SCREEN_UV + vec2(-px.x, 0.0)).rgb;
	vec3 mn = min(c, min(min(n, s), min(e, w)));
	vec3 mx = max(c, max(max(n, s), max(e, w)));
	vec3 amp = sqrt(clamp(min(mn, 1.0 - mx) / max(mx, vec3(1e-4)), 0.0, 1.0));
	vec3 wgt = -amp * mix(0.045, 0.17, amount);
	vec3 res = (c + (n + s + e + w) * wgt) / (1.0 + 4.0 * wgt);
	if(smooth_edges){
		float lm=lum(c), ln=lum(n), ls=lum(s), le=lum(e), lw=lum(w);
		float top=max(lm,max(max(ln,ls),max(le,lw))), span=top-min(lm,min(min(ln,ls),min(le,lw)));
		if(span>max(0.07,top*0.25)){
			// the edge is drawn from between its two sides, and is not sharpened back into stairs
			vec3 slid=textureLod(screen_tex,SCREEN_UV+across(SCREEN_UV,px,lm,ln,ls,le,lw,span),0.0).rgb;
			c=slid;
			res=mix(res,slid,0.85);
		}
	}
	// Preserve neutral reference white. The HUD draws after this pass.
	vec2 delta=SCREEN_UV-vec2(0.5,0.47);
	float y=dot(c,vec3(0.2126,0.7152,0.0722));
	float shade=1.0-smoothstep(0.05,0.63,y);
	// Retain fine local contrast but limit ringing against rooflines and bright lamps.
	res=clamp(res,mn-vec3(0.012),mx+vec3(0.012));
	if(film){
		if(moving>0.01){
			vec2 off=delta*dot(delta,delta)*moving*0.05;
			res=mix(res,0.5*(texture(screen_tex,SCREEN_UV-off).rgb+texture(screen_tex,SCREEN_UV-off*0.46).rgb),moving*smoothstep(0.08,0.41,dot(delta,delta))*0.5);
		}
		COLOR=vec4(clamp(graded(res,SCREEN_UV,px.y/px.x),0.0,1.0),1.0);
	}else{
	float vivid=max(c.r,max(c.g,c.b))-min(c.r,min(c.g,c.b));
	float chroma=1.0-0.13*smoothstep(0.23,0.72,vivid)*(1.0-0.5*dusk);
	res=mix(vec3(dot(res,vec3(0.2126,0.7152,0.0722))),res,chroma);
	res+=vec3(-0.008,0.009,0.024)*shade*dusk;      // by day black stays black: a lifted shade reads as haze
	res+=vec3(0.018,0.006,-0.009)*smoothstep(0.35,0.82,y);
	if(curve>0.0){
		res=filmed(res);
		// what is muted gains some life, what is bright already stays as it is
		float mx=max(res.r,max(res.g,res.b)), mn=min(res.r,min(res.g,res.b));
		res=mix(vec3(dot(res,vec3(0.2126,0.7152,0.0722))),res,1.0+0.26*curve*(1.0-smoothstep(0.05,0.75,(mx-mn)/max(mx,0.02))));
		// grass and leaves: in the photographs their blue is half their red, a lens never sees the lemon green of a lamp-lit model
		float leafy=smoothstep(0.02,0.16,(res.g-max(res.r,res.b))/max(res.g,0.02))*smoothstep(2.6,1.9,res.g/max(res.r,0.02));
		res.b=mix(res.b,max(res.b,res.r*0.73),leafy*curve*0.9);
		res.r*=1.0-0.045*leafy*curve;
		res+=0.026*pow(clamp(1.0-y,0.0,1.0),4.0)*curve;
		// the shade a breath cooler, as under an open sky
		res+=vec3(-0.004,0.0,0.007)*(1.0-smoothstep(0.02,0.30,y))*curve;
	}
	if(soft_lights && dusk>0.01){
		vec3 bloom=vec3(0.0);
		for(int j=0;j<6;j++){
			float a=float(j)*1.04719755;
			vec2 v=vec2(cos(a),sin(a));
			bloom+=bright(SCREEN_UV+v*px*vec2(3.4,2.1));
			bloom+=bright(SCREEN_UV+v*px*vec2(8.8,6.6))*0.55;
		}
		res+=bloom*(0.014+rain*0.009)*dusk;
	}
	if(moving>0.01){
		vec2 offset=delta*dot(delta,delta)*moving*0.043;
		res=mix(res,0.5*(texture(screen_tex,SCREEN_UV-offset).rgb+texture(screen_tex,SCREEN_UV-offset*0.46).rgb),moving*smoothstep(0.08,0.41,dot(delta,delta))*0.42);
	}
	// Roll the brightest channel off smoothly while preserving hue.
	float peak=max(0.0001,max(res.r,max(res.g,res.b)));
	float knee=mix(0.84,0.90,curve);
	float excess=max(peak-knee,0.0);
	res*=(min(peak,knee)+(1.0-knee)*(1.0-exp(-excess/(1.0-knee))))/peak;
	res*=1.0-0.14*dot(delta,delta);
	COLOR = vec4(clamp(res, 0.0, 1.0), 1.0);
	}
}
