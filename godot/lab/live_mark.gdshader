shader_type spatial;
render_mode skip_vertex_transform, cull_disabled, depth_draw_never, blend_mix, shadows_disabled;
// What stays on the road: rubber of sliding tyres, grooves of bare rims, coolant, oil and scorched ground. A flat patch: columns
// along it | born, strength, kind | across it; origin its middle.
uniform sampler2D grain:filter_linear_mipmap,repeat_enable;
uniform float now=0.0;
varying float full;
varying flat int kind;
varying vec2 st;
varying vec2 at;
varying float grown;
void vertex(){
	float t=now-MODEL_MATRIX[1].x;
	full=MODEL_MATRIX[1].y;
	kind=int(MODEL_MATRIX[1].z+0.5);
	st=VERTEX.xz*2.0;
	if(t<0.0){
		VERTEX=vec3(0.0,0.0,2.0);
		NORMAL=vec3(0.0,1.0,0.0);
	}else{
		grown=kind>=2?1.0-exp(-t/(kind==4?1.5:9.0)):1.0;
		vec3 w=MODEL_MATRIX[3].xyz+MODEL_MATRIX[0].xyz*VERTEX.x+MODEL_MATRIX[2].xyz*VERTEX.z;
		at=w.xz;
		VERTEX=(VIEW_MATRIX*vec4(w,1.0)).xyz;
		NORMAL=normalize(mat3(VIEW_MATRIX)*cross(MODEL_MATRIX[2].xyz,MODEL_MATRIX[0].xyz));
		if(NORMAL.z<0.0&&false)NORMAL=-NORMAL;
	}
}
void fragment(){
	float g=texture(grain,at*0.83).r,f=texture(grain,at*3.1).r;
	SPECULAR=0.3;
	if(kind==0){          // rubber: two darker shoulders, grain of the asphalt shows through
		float edge=1.0-smoothstep(0.80,1.0,abs(st.y));
		float ribs=0.74+0.26*cos(st.y*18.0);
		ALBEDO=vec3(0.012,0.012,0.013);
		ROUGHNESS=0.72;
		ALPHA=clamp(full,0.0,1.0)*edge*ribs*(0.55+0.65*f)*(0.7+0.3*abs(st.y))*0.82;
	}else if(kind==1){    // a groove
		float line=1.0-smoothstep(0.2,1.0,abs(st.y+0.4*(g-0.5)));
		ALBEDO=mix(vec3(0.05),vec3(0.46,0.46,0.47),f);
		METALLIC=0.4;
		ROUGHNESS=0.4;
		ALPHA=clamp(full,0.0,1.0)*line*smoothstep(0.25,0.6,f+0.2)*0.8;
	}else{                // a puddle that spreads
		float a=atan(st.y,st.x);
		float rim=0.80+0.13*sin(a*3.0+full*17.0)+0.09*sin(a*5.0-full*9.0)+0.16*(g-0.5);
		float inside=1.0-smoothstep(rim*grown-0.05,rim*grown,length(st));
		if(kind==2){ALBEDO=vec3(0.016,0.040,0.030);ROUGHNESS=0.05;SPECULAR=0.62;ALPHA=inside*0.74;}
		else if(kind==3){ALBEDO=vec3(0.010,0.009,0.008);ROUGHNESS=0.09;SPECULAR=0.7;ALPHA=inside*0.90;}
		else{ALBEDO=vec3(0.018,0.016,0.015);ROUGHNESS=0.95;SPECULAR=0.1;ALPHA=inside*0.7*(0.5+0.5*g)*(1.0-smoothstep(0.3,1.0,length(st)/max(0.1,rim)));}
	}
}
