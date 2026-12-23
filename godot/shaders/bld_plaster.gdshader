shader_type spatial;
render_mode cull_disabled;
// Recolour the actual baked source plaster, not a new fake facade image.
uniform sampler2D wall_c : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D wall_n : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D wall_r : filter_linear_mipmap, repeat_enable;
uniform vec3 tint : source_color = vec3(0.92,0.9,0.86);
void fragment() {
 vec3 c=texture(wall_c,UV).rgb;
 float y=dot(c,vec3(.2126,.7152,.0722));
 ALBEDO=mix(c,vec3(y)*tint,.77);
 NORMAL_MAP=texture(wall_n,UV).rgb;
 NORMAL_MAP_DEPTH=.60;
 ROUGHNESS=mix(.72,.96,texture(wall_r,UV).r);
 SPECULAR=.16;
}
