shader_type spatial;
render_mode unshaded, shadows_disabled;
// Furniture, cloth and round things: the light sits in their corners.
#include "res://shaders/room.gdshaderinc"
void vertex() { ROOM_VERTEX }
void fragment() {
	float h;
	ALBEDO = shown(room_colour(UV, kept(l_day), kept(l_lamp), true, 1.0, h).rgb, OUTPUT_IS_SRGB);
}
