shader_type spatial;
render_mode unshaded, cull_disabled, depth_prepass_alpha;
uniform sampler2D fabric : source_color,filter_linear_mipmap;
uniform sampler2D detail_map : filter_linear_mipmap;
uniform sampler2D faces : source_color,filter_linear_mipmap;
uniform sampler2D fear_faces : source_color,filter_linear_mipmap;
uniform sampler2D cloth_detail : source_color,filter_linear_mipmap;
uniform sampler2D skin_hair : source_color,filter_linear_mipmap;
uniform float fabric_kind = 0.;
uniform float distress = 0.;
uniform float silver_hair = 0.;
uniform vec3 iris = vec3(.35,.25,.18);
uniform vec3 coat = vec3(.3,.4,.4);
uniform vec3 shirt = vec3(.5);
uniform vec3 hair_color = vec3(.12);
uniform vec3 pants_color = vec3(.2);
uniform vec3 trim_color = vec3(.5);
uniform vec3 lighting = vec3(1.);
uniform vec2 cell = vec2(0.);
uniform vec2 face_features = vec2(74.,187.);
uniform vec2 face_rows = vec2(0.,239.);
uniform float infected = 0.0;
uniform float brightness = 1.0;
uniform float cut = 0.;
uniform bool reflection = false;
varying float kind;
varying vec3 local_pos;
void vertex(){
 kind=UV2.x; local_pos=VERTEX;
}
void fragment(){
 vec3 base=texture(fabric,UV).rgb;
 vec3 al=base;
 float skin=0.;
 float material_type=kind<1.5?fabric_kind:kind<2.5?1.:2.;
 vec2 tile=vec2(mod(material_type,2.),floor(material_type*.5));
 float fiber=dot(texture(cloth_detail,(tile+.022+.956*fract(UV*6.7))*.5).rgb,vec3(.299,.587,.114));
 float micro=dot(texture(skin_hair,.5*(.028+.944*fract(UV*vec2(3.41,4.31)))).rgb,vec3(.299,.587,.114));
 float rough=.76;
 if(kind>8.5){
  vec2 uv=UV*2048.;
  if(uv.x>40.&&uv.x<552.&&uv.y>824.&&uv.y<1336.){
   float y=uv.y;float sy=y<1040.?mix(1.,face_features.x,(y-901.)/139.):y<1116.?mix(face_features.x,face_features.y-45.,(y-1040.)/76.):y<1178.?mix(face_features.y-45.,face_features.y,(y-1116.)/62.):face_features.y+(y-1178.)*.59;
   float ax=abs(uv.x-(y>1150.?292.:296.));
   float ix=114.5+(uv.x<295.?-1.:1.)*min(108.,ax*.674-max(0.,ax-80.)*.305);
   vec2 p=vec2(cell.x*229.+ix,clamp(face_rows.x+sy,face_rows.x+1.,face_rows.y-2.))/vec2(1374.,1145.);
   float socket=clamp(((ax-76.)*(ax-76.)/1750.+(y-1040.)*(y-1040.)/315.-.79)*1.5,0.,1.);
   float weight=.95*clamp((y-887.)/47.,0.,1.)*clamp((1281.-y)/45.,0.,1.)*clamp((227.-ax)/86.,0.,1.)*socket;
   float mouth_mask=1.-.48*(1.-smoothstep(.35,1.35,length((uv-vec2(295.,1178.))/vec2(86.,42.))));
   vec3 photo=mix(texture(faces,p).rgb,texture(fear_faces,p).rgb,clamp(distress*1.23*mouth_mask,0.,.97));
   al=mix(base,photo*.92,weight)*(.90+.21*micro);
  }
  vec2 m=uv-vec2(295.,1040.);
  float bruise=1.-smoothstep(.37,1.4,length(vec2((abs(m.x)-76.)/60.,m.y/44.)));
  al*=1.-infected*.32*bruise;
  al=mix(al,al*vec3(1.13,.82,.78),distress*max(0.,1.-length(vec2((abs(m.x)-100.)/78.,(m.y-66.)/67.)))*.17);
  al*=1.-distress*.10*bruise;skin=1.;rough=mix(.48,.31,distress);
 }else if(kind>7.5){al=mix(al,iris*(.50+base.r*1.6),smoothstep(.07,.21,base.r)*(1.-smoothstep(.34,.60,base.r))*.38);al=mix(al,al*vec3(.83,.92,.83)+.14,infected);rough=.18;}
 else if(kind>5.5){al=trim_color*(.84+.057*sin(UV.x*263.)+.033*cos(UV.y*113.));}
 else if(kind>4.5){al=vec3(.105,.097,.085);}
 else if(kind>3.5){vec2 hair_tile=mix(vec2(0.,1.),vec2(1.,0.),silver_hair);
 float photograph=dot(texture(skin_hair,.5*(hair_tile+.02+.96*fract(UV*vec2(3.8,2.5)))).rgb,vec3(.299,.587,.114));
 al=hair_color*(kind>4.12?.56+1.64*photograph+.07*cos(UV.x*364.):.55+al.r*1.35+photograph*.7);rough=.46;}
 else if(kind>2.5){al=pants_color*(.50+al.r*4.4);}
 else if(kind>1.5){al=shirt*(.44+al.g*2.38);}
 else if(kind>.5){vec3 dye=coat;float luma=dot(al,vec3(.29,.59,.12));if(cut>.5&&cut<1.5){dye=mix(dye,shirt,.19*step(.54,fract(UV.x*28.))+.19*step(.54,fract(UV.y*28.)));}al=dye*clamp(.19+luma*4.35,.22,1.35)+.05*al;}
 if(kind<3.5 || kind>5.5 && kind<7.5){al*=.74+.49*fiber;}
 float grey=dot(al,vec3(.29,.59,.12)); al=mix(al,vec3(grey)*vec3(.86,.93,.85),infected*(.46+.26*skin));
 vec3 N=normalize(NORMAL);
 vec3 dm=texture(detail_map,UV).rgb*2.-1.;
 N=normalize(N+vec3(dm.x,dm.y,0.)*.10);
 if(!FRONT_FACING){N=-N;}
 vec3 L=normalize(vec3(-.24,.88,.42));
 float diffuse=clamp(.1+.9*dot(N,L),0.,1.);
 float fill=max(0.,dot(N,normalize(vec3(.26,.28,.85))));
 float rim=pow(1.-clamp(dot(N,normalize(VIEW)),0.,1.),2.3);
 vec3 c=al*(vec3(.39,.41,.43)+vec3(.82,.91,.94)*diffuse+.19*fill)+vec3(.77,.92,1.)*rim*.04;
 float gloss=pow(max(0.,dot(N,normalize(L+normalize(VIEW)))),mix(75.,12.,rough))*(1.-rough);
 c+=gloss*vec3(.48,.49,.46)*(.14+distress*.17);
 c*=lighting*brightness; ALBEDO=c;
 if(reflection){ALPHA=.22*exp(-abs(local_pos.y)*1.3);}else{ALPHA=1.;}
}
