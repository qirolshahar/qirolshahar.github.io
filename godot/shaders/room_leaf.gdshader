shader_type spatial;
render_mode unshaded, shadows_disabled, cull_disabled;
// Leaves and lace: surfaces with holes, seen from both sides.
#include "res://shaders/room.gdshaderinc"
void vertex() { ROOM_VERTEX }
void fragment() {
	float h;
	ALBEDO = shown(room_colour(UV, kept(l_day), kept(l_lamp), FRONT_FACING, 1.0, h).rgb, OUTPUT_IS_SRGB);
	if (h < 0.5) discard;
}
