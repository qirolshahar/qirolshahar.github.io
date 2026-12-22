shader_type spatial;
render_mode cull_disabled;
#include "res://shaders/z_tail.gdshaderinc"
uniform float braking=0.;
uniform bool reverse_on=false;
uniform float running=0.;
varying vec3 local_pos;
void vertex(){ local_pos=VERTEX; }
void fragment(){
 vec3 base,glow;
 z_rear_light(local_pos,braking,running,base,glow);
 ALBEDO=base;
 EMISSION=glow;
 if(reverse_on && local_pos.y<.7 && local_pos.z>0.) EMISSION+=base*4.;
 ROUGHNESS=.21;
 METALLIC=.18;
 CLEARCOAT=.58;
 CLEARCOAT_ROUGHNESS=.11;
}
