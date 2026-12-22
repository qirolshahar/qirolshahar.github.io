shader_type spatial;
render_mode blend_mix,unshaded,cull_back,depth_draw_never,fog_disabled,shadows_disabled;
uniform sampler2D pano:source_color,filter_linear_mipmap,repeat_enable;
uniform bool glass=false;
void fragment(){
 vec3 ray=(INV_VIEW_MATRIX*vec4(reflect(-VIEW,NORMAL),0.)).xyz;
 vec2 uv=vec2(atan(ray.x,-ray.z)/6.2831853+.5,.5-asin(clamp(ray.y,-1.,1.))/3.14159265);
 vec3 c=textureLod(pano,uv,glass?1.65:1.55).rgb;
 float lum=dot(c,vec3(.213,.715,.072));
 float bright=smoothstep(.60,.98,lum);
 float f=pow(1.-clamp(dot(NORMAL,VIEW),0.,1.),4.);
 float amount=glass?.12:.125;
 ALBEDO=c*(.78+.6*bright);
 ALPHA=clamp(amount+.36*f+(glass?.13:.36)*bright,.0,.92);
}
