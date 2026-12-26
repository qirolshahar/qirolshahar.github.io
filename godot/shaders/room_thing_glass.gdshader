shader_type spatial;
render_mode unshaded, shadows_disabled, cull_disabled, depth_draw_never;
// their glass
#include "res://shaders/room_thing.gdshaderinc"
void fragment() {
	vec4 c = thing(COLOR.rgb * 0.4, 0.0, FRONT_FACING, 0.018);
	ALBEDO = shown(c.rgb / max(c.a, 0.02), OUTPUT_IS_SRGB);
	ALPHA = c.a;
}
