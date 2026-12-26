shader_type spatial;
render_mode unshaded, shadows_disabled, cull_disabled, depth_draw_never;
// Glass: mostly what it reflects. UV2.x: how much it covers; UV2.y over 1: the bright day in a window, seen from inside only.
#include "res://shaders/room.gdshaderinc"
void vertex() { ROOM_VERTEX }
void fragment() {
	if (UV2.y > 1.0 && !FRONT_FACING) discard;
	float h;
	bool pane = UV2.y > 1.0;
	vec4 c = room_colour(UV, l_day * (pane ? 4.5 : 1.0), l_lamp, FRONT_FACING, pane ? 0.44 : UV2.x, h);
	ALBEDO = shown(c.rgb / max(c.a, 0.02), OUTPUT_IS_SRGB);
	ALPHA = c.a * h;
}
