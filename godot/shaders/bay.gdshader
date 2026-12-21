shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled, shadows_disabled;
uniform sampler2D pano:source_color,filter_linear_mipmap_anisotropic,repeat_enable;
varying vec3 wp;
void vertex(){wp=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;}
void fragment(){
 vec3 eye=CAMERA_POSITION_WORLD, d=normalize(wp-eye);
 // Intersect the photograph's capture dome and its flat floor in metres.
 vec3 offset=eye-vec3(0.,1.55,0.);
 float b=dot(offset,d);
 float far_t=-b+sqrt(max(0.,b*b+324.-dot(offset,offset)));
 float ground=eye.y/max(.0001,-d.y);
 vec3 p=eye+d*min(ground,far_t);
 vec3 ray=normalize(mix(p-vec3(0.,1.55,0.),d*far_t,smoothstep(4.,11.,length(p.xz))));
 vec2 uv=vec2(atan(ray.x,-ray.z)/6.2831853+.5,.5-asin(clamp(ray.y,-1.,1.))/3.14159265);
 vec3 c=textureLod(pano,uv,0.0).rgb;
 vec2 delta=max(abs(p.xz)-vec2(.78,1.74),vec2(0.));
 float ao=.68*exp(-dot(delta,delta)*3.)+.17*exp(-dot(delta,delta)*.55);
 vec2 wheel=(abs(p.xz)-vec2(.78,1.33))/vec2(.26,.35);
 float contact=.94*exp(-dot(wheel,wheel));
 c*=1.-max(ao,contact);
 ALBEDO=c;
}
