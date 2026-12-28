shader_type spatial;
render_mode cull_disabled,unshaded;
uniform sampler2D panels:source_color,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D city:source_color,filter_linear_mipmap,repeat_enable;
uniform sampler2D shops:source_color,filter_linear_mipmap_anisotropic,repeat_enable;
uniform vec3 shade:source_color;
varying vec3 world;
void vertex(){
 world=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
}
void fragment(){
 vec3 n=normalize(NORMAL);
 if(dot(n,VIEW)<0.)n=-n;
 vec3 wn=mat3(INV_VIEW_MATRIX)*n;
 vec3 ray=mat3(INV_VIEW_MATRIX)*reflect(-VIEW,n);
 float yaw=atan(ray.x,ray.z)/6.283185;
 vec2 coords=vec2(.5+yaw,.5-asin(clamp(ray.y,-1.,1.))/3.141593);
 vec3 skyline=textureLod(city,coords,1.35).rgb;
 vec3 wall=texture(panels,UV).rgb;
 float lateral=world.x+world.z;
 vec2 storefront=vec2(lateral*.059,1.-world.y/4.5);
 vec3 inside=texture(shops,storefront).rgb;
 float edge=pow(1.-clamp(dot(n,VIEW),0.,1.),2.);
 float direct=max(dot(wn,normalize(vec3(.68,.4,.6))),0.);
 float floor_tint=mix(.85,1.07,smoothstep(2.,24.,world.y));
 vec3 reflected=skyline*vec3(.38,.48,.56);
 vec3 c=mix(wall*shade,reflected,.19+.29*edge);
 vec2 bay=vec2(lateral/2.86,(world.y-.35)/2.72);
 vec2 room=floor(bay);
 float rnd=fract(sin(dot(room,vec2(23.57,43.86)))*3579.6);
 vec2 framing=smoothstep(vec2(.015),vec2(.04)+fwidth(bay)*.4,min(fract(bay),1.-fract(bay)));
 float facade=(.66+.34*smoothstep(65.,180.,length(VERTEX)))*(1.-smoothstep(740.,1350.,length(VERTEX)));
 float blinds=.65+.51*rnd;
 vec2 interior=fract(bay)-.5;
 vec2 parallax=interior+vec2(dot(ray,vec3(wn.z,0.,-wn.x)),ray.y)*.18;
 float jamb=smoothstep(.37,.49,abs(parallax.x));
 float curtain=step(.69,rnd)*smoothstep(.06,.42,abs(interior.x))*(.81+.19*cos(98.*interior.x));
 float top_shade=smoothstep(.28,.49,interior.y);
 vec3 room_tint=mix(vec3(.08,.106,.134),vec3(.275,.198,.118),step(.8,rnd));
 c=mix(c,room_tint,curtain*.38);
 c*=1.-.15*jamb-.22*top_shade;
 vec3 distant=mix(c*blinds,c*vec3(1.46,1.15,.85),step(.85,rnd));
 distant*=.63+.37*framing.x*framing.y;
 c=mix(c,distant,facade);
 c*=floor_tint*(.91+.46*direct);
 c+=pow(max(dot(ray,normalize(vec3(.68,.406,.61))),0.),24.)*vec3(.57,.32,.14);
 if(world.y<4.45 && abs(wn.y)<.7){
  float strip=smoothstep(.0,.055,abs(fract(lateral*.56)-.5));
  c=mix(inside*vec3(.93,.78,.61),reflected,.43+.26*edge)*(.44+.56*strip);
 }
 ALBEDO=clamp(c,vec3(.025,.035,.045),vec3(.87));
}
