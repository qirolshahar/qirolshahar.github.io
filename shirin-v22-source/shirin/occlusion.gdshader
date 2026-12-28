shader_type spatial;
render_mode unshaded,fog_disabled,depth_draw_never,depth_test_disabled,cull_disabled,shadows_disabled;
uniform sampler2D scene_depth:hint_depth_texture,filter_nearest,repeat_disable;
void vertex(){POSITION=vec4(VERTEX.xy,1.,1.);}
vec3 at_point(vec2 uv,mat4 inv){
 float d=textureLod(scene_depth,uv,0.).r;
 vec4 point=inv*vec4(uv*2.-1.,d*2.-1.,1.);
 return point.xyz/point.w;
}
void fragment(){
 vec3 p=at_point(SCREEN_UV,INV_PROJECTION_MATRIX);
 vec3 n=normalize(cross(dFdx(p),dFdy(p)));
 n*=sign(dot(n,-p));
 float ao=0.;
 if(-p.z<185.){
  float rad=clamp(.55*VIEWPORT_SIZE.y/(-p.z),3.,44.);
  vec2 dir=vec2(.8,.6);
  for(int i=0;i<12;i++){
   dir=mat2(vec2(-.73737,.67549),vec2(-.67549,-.73737))*dir;
   float off=(float(i)+1.)/12.;
   vec2 uv=SCREEN_UV+dir*(1.+rad*off*off)/VIEWPORT_SIZE;
   vec3 v=at_point(uv,INV_PROJECTION_MATRIX)-p;
   float r=length(v);
   ao+=max(0.,dot(n,v)/max(.002,r)-.095)*(1.-smoothstep(.20,1.75,r));
  }
 }
 ALBEDO=vec3(.021,.029,.048);
 ALPHA=min(.46,ao*.118)*(1.-smoothstep(105.,185.,-p.z));
}
