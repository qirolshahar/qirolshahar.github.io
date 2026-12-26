shader_type spatial;
render_mode unshaded, shadows_disabled;
// Things that move in a room from Blender (doors, the lift's cabin, the vault's door): made in the game, so their light is
// read from the round picture of the room they are in. The alpha of the colour says the material (StreetKit.MADE_OF).
#include "res://shaders/room_thing.gdshaderinc"
void fragment() {
	ALBEDO = shown(thing(COLOR.rgb, COLOR.a, true, 1.0).rgb, OUTPUT_IS_SRGB);
}
