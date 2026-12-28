shader_type spatial;
render_mode cull_disabled, specular_schlick_ggx;
uniform float travel=0.;
uniform sampler2D basin : source_color,filter_linear_mipmap,repeat_disable;
uniform sampler2D ripples : hint_normal,filter_linear_mipmap,repeat_enable;
uniform bool mapped=false;
uniform sampler2D mirror_map:source_color,filter_linear,repeat_disable;
uniform bool reflections=false;
varying vec2 plane;
void vertex(){
 plane=VERTEX.xz;
 vec2 p=plane-vec2(travel,0.);
 VERTEX.y+=.023*sin(p.x*1.36-p.y*.89+sin(p.y*.37))+.009*sin(p.x*3.36+p.y*1.2-travel*.76);
}
void fragment(){
 vec2 flow=vec2(travel,.06*sin(plane.x*.05+travel*.13));
 vec2 p=plane-flow;
 vec2 a=texture(ripples,p*vec2(.078,.13)).rg*2.-1.;
 vec2 b=texture(ripples,mat2(vec2(.7,.714),vec2(-.714,.7))*(plane-flow*.61)*.32).rg*2.-1.;
 float d=length(VERTEX);
 vec2 slope=vec2(.032,-.019)*cos(p.x*1.36-p.y*.89+sin(p.y*.37))+vec2(.03,.011)*cos(p.x*3.36+p.y*1.2-travel*.76);
 slope+=mix(.26,.026,smoothstep(8.,178.,d))*(a+b*.58);
 NORMAL=normalize((VIEW_MATRIX*vec4(normalize(vec3(slope.x,1.,slope.y)),0.)).xyz);
 float edge=pow(1.-clamp(dot(NORMAL,VIEW),0.,1.),3.);
 vec3 sample_color=mapped?texture(basin,UV+slope*.0009).rgb:vec3(.1,.29,.34);
 float shoal=clamp(dot(sample_color,vec3(.25,.59,.16))*.92,.0,1.);
 ALBEDO=mix(vec3(.034,.125,.138),vec3(.22,.38,.32),shoal)+edge*vec3(.09,.12,.16);
 if(reflections){
  vec2 uv=vec2(SCREEN_UV.x,1.-SCREEN_UV.y)+slope*vec2(.12,.29);
  vec3 reflected=texture(mirror_map,clamp(uv,vec2(.003),vec2(.997))).rgb;
  float strength=.25+.59*edge;
  ALBEDO*=1.-strength;
  EMISSION=reflected*strength*vec3(.77,.9,.96);
 }
 ROUGHNESS=.145+.05*abs(a.x);
 SPECULAR=.47;
 METALLIC=.07;
}
