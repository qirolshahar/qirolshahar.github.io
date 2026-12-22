shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, shadows_disabled, fog_disabled;
varying vec3 panel;
void vertex(){panel=VERTEX;}
// Distances in metres in the original 350Z body mesh (+X towards nose).
void fragment(){
 float x=panel.x, w=abs(panel.z), h=panel.y;
 float side=w-(.715-.141*(x-.70)-.067*(x-.70)*(x-.70));
 float front=x-(2.03-.296*w*w);
 float back=.805-.173*w*w-x;
 float edge=max(max(front,side),back);
 float mask=smoothstep(.63,.695,h)*(1.-smoothstep(1.005,1.04,h));
 float seam=abs(edge);
 float pixel=max(.0004,fwidth(seam));
 float fade=1.-smoothstep(7.,16.,length(VERTEX));
 float gap=1.-smoothstep(.00065,.00215+pixel*.47,seam);
 float lip=1.-smoothstep(.0005,.002+pixel*.5,abs(edge+.005));
 float weight=clamp(.006/pixel,0.,1.)*fade*mask;
 ALBEDO=mix(vec3(.011,.008,.007),vec3(.94,.89,.81),step(gap,.05));
 ALPHA=weight*max(.79*gap,.15*lip);
}
