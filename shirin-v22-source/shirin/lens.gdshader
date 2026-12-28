shader_type canvas_item;
render_mode unshaded;
uniform sampler2D film:hint_screen_texture,repeat_disable,filter_linear;
void fragment(){
 vec2 p=SCREEN_UV;
 vec2 dx=vec2(SCREEN_PIXEL_SIZE.x,0.);
 vec2 dy=vec2(0.,SCREEN_PIXEL_SIZE.y);
 vec3 c=texture(film,p).rgb;
 vec3 avg=(texture(film,p+dx).rgb+texture(film,p-dx).rgb+texture(film,p+dy).rgb)*.25;
 c+=clamp(c-avg,vec3(-.04),vec3(.04))*.22;
 float l=dot(c,vec3(.2126,.7152,.0722));
 c=mix(vec3(l),c,1.045);
 c+=vec3(.009,.016,.023)*(1.-smoothstep(.04,.38,l));
 c-=vec3(.024,.033,.046)*smoothstep(.67,1.,l);
 vec2 q=p-.5;
 COLOR=vec4(c*(1.-.235*dot(q,q)),1.);
}
