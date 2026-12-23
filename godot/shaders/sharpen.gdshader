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
	float vivid=max(c.r,max(c.g,c.b))-min(c.r,min(c.g,c.b));
	float chroma=1.0-0.13*smoothstep(0.23,0.72,vivid)*(1.0-0.5*dusk);
	res=mix(vec3(dot(res,vec3(0.2126,0.7152,0.0722))),res,chroma);
	res+=vec3(-0.008,0.009,0.024)*shade*dusk;      // by day black stays black: a lifted shade reads as haze
	res+=vec3(0.018,0.006,-0.009)*smoothstep(0.35,0.82,y);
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
	float excess=max(peak-0.84,0.0);
	res*=(min(peak,0.84)+0.16*(1.0-exp(-excess/0.16)))/peak;
	res*=1.0-0.14*dot(delta,delta);
	COLOR = vec4(clamp(res, 0.0, 1.0), 1.0);
}
