// Project on both curved lenses in undeformed vehicle coordinates.
void z_rear_light(vec3 pos, float brake_level, float running, out vec3 pigment, out vec3 glow) {
 float w=abs(pos.z);
 float u=pos.x+2.076+.60*(w-.479);
 float top=min(.777+.81*u,min(.81+.46*u,min(.849+.243*u,.917+.084*u)));
 float low=.779+max(0.,u-.312)*.44;
 float aa=clamp(fwidth(pos.y)+fwidth(u)*.35,.0006,.009);
 float a=top-pos.y;
 float b=pos.y-low;
 float edge=min(min(a,b),(.731-w)*1.8);
 float mask=smoothstep(.002,.008,edge);
 float width=clamp((top-low)*.12,.002,.011);
 float path=min(abs(a-width-.006),abs(b-width-.006));
 float blade=(1.-smoothstep(width*.46,width*.65+aa,path))*mask;
 float haze=exp(-path*81.)*mask;
 vec2 cell=vec2(u/.033,(pos.y-.16*u)/.021);
 float falloff=1.-smoothstep(.28,.85,length(fwidth(cell)));
 vec2 q=fract(cell)-.5;
 float led=mix(.16,1.-smoothstep(.155,.32,length(q)),falloff);
 float prism=.5+.5*cos(6.28318*cell.x)*cos(6.28318*cell.y)*falloff;
 float core=smoothstep(.017,.032,edge);
 float dots=led*core;
 pigment=vec3(.09,.002,.004)+vec3(.28,.003,.008)*mask*(.28+.33*prism+.39*blade);
 glow=vec3(1.,.012,.006)*((.49+.28*running)*blade+.131*haze+.116*dots+.041*mask);
 glow+=brake_level*(vec3(1.,.062,.012)*(1.02*blade+1.53*dots)+vec3(.61,.001,.002)*mask*(.30+.49*haze));
 if(pos.y<.7){
  // Right reverse lamp and left fog reflector, with horizontal fluting.
  float v=pos.y+.031*(w-.4);
  float d=min(min(w-.40,.704-w),min(v-.583,.623-v));
  float band=smoothstep(.001,.005,d);
  float flute=.5+.5*cos(v*1115.)*cos(w*460.)*(1.-smoothstep(.001,.006,aa));
  vec3 color=pos.z<0.?vec3(.56,.008,.004):vec3(.48,.53,.57);
  pigment=mix(vec3(.024),color*(.44+.52*flute),band);
  glow=band*color*(.27+.19*flute);
 }
}
