shader_type spatial;
// The visible LED panel uses the exact same colour family as NightGlow's
// ground pools and DayNight's nearby lights. No extra surfaces or lights.
uniform float night = 0.0;
varying vec3 emitter;
void vertex() {
	emitter = (MODEL_MATRIX * vec4(0.0,8.623,2.60,1.0)).xyz;
}
void fragment() {
	float block = floor((emitter.x+12.0)/90.0) + floor((emitter.z+12.0)/90.0)*3.0;
	vec3 tint = mix(vec3(0.56,0.84,1.0),vec3(1.0,0.73,0.46),step(2.0,mod(block,4.0)));
	ALBEDO=vec3(0.92,0.87,0.76);
	ROUGHNESS=0.38;
	EMISSION=tint*6.0*night;
}
