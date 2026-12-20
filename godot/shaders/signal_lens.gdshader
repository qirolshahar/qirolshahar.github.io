shader_type spatial;
// Every lens of the traffic lights in one draw per block: each lens's own lamp (red, amber, green, don't walk,
// walk, for either road) is its instance's custom number, and the lamp colours of the moment come in `cols`.
render_mode unshaded;

uniform vec4 cols[10] : source_color;
varying vec3 lamp;

void vertex() {
	lamp = cols[clamp(int(INSTANCE_CUSTOM.r + 0.5), 0, 9)].rgb;
}

void fragment() {
	ALBEDO = lamp;
}
