shader_type spatial;
// Real photographed foliage atlas: transparent margins cut away, and thin blades/leaves receive natural soft daylight.
render_mode cull_disabled, diffuse_burley;
uniform sampler2D leaf_map : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D leaf_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_disable;
uniform bool grass=false;
uniform float night=0.0;
varying float leaf_variation;
void vertex(){
 vec3 world_leaf=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;
 // Surface variation is smooth over centimetre-sized leaves. Interpolation preserves it
 // while avoiding the per-pixel trigonometry on every alpha-tested triangle.
 leaf_variation=0.92+0.08*sin(dot(world_leaf.xz,vec2(1.0,1.5)));
 if(grass){
  float sway=sin(TIME*1.65+world_leaf.x*0.7+world_leaf.z*0.53)*0.15;
  VERTEX.x+=sway*VERTEX.y;
 }
}
void fragment(){
 vec4 leaf=texture(leaf_map,UV);
 // Reject the transparent photograph margin before shading/normals, not after expensive samples.
 if(leaf.a<0.35) discard;
 ALPHA=leaf.a;
 ALPHA_SCISSOR_THRESHOLD=0.35;
 vec3 above=normalize((VIEW_MATRIX*vec4(0.0,1.0,0.0,0.0)).xyz);
 vec3 n=NORMAL*(FRONT_FACING?1.0:-1.0);
 NORMAL=normalize(mix(n,above,grass?0.70:0.37));
 vec3 c=pow(max(leaf.rgb,vec3(0.001)),vec3(grass?0.68:0.78));
 ALBEDO=c*vec3(0.94,1.08,0.79)*leaf_variation;
 // When multiple normal-map texels project to one pixel, the microscopic bump
 // detail is already unresolvable. Fade only that detail, preserving albedo,
 // atlas alpha, botanical geometry, diffuse lighting, and close-up normal maps.
 vec2 du=dFdx(UV),dv=dFdy(UV);
 vec2 tex_size=vec2(textureSize(leaf_normal,0));
 float footprint=max(length(du*tex_size),length(dv*tex_size));
 float fine=1.0-smoothstep(3.0,8.0,footprint);
 NORMAL_MAP=vec3(0.5,0.5,1.0);
 if(fine>0.001){
  NORMAL_MAP=textureGrad(leaf_normal,UV,du,dv).rgb;
 }
 NORMAL_MAP_DEPTH=(grass?0.18:0.24)*fine;
 ROUGHNESS=0.82;
 SPECULAR=0.21;
 BACKLIGHT=vec3(0.06,0.10,0.035)*(1.0-0.8*night);
 EMISSION=ALBEDO*0.032*(1.0-night);
}
