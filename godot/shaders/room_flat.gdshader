shader_type spatial;
render_mode unshaded, shadows_disabled;
// Walls, floors and everything with flat sides: the light is a picture.
#include "res://shaders/room.gdshaderinc"
uniform sampler2D light_day : filter_linear, repeat_disable;
uniform sampler2D light_lamp : filter_linear, repeat_disable;
void vertex() { ROOM_VERTEX }
void fragment() {
	float h;
	vec2 at = clamp(UV2, l_day.xy / vec2(textureSize(light_day, 0)), vec2(l_day.z, l_lamp.x) / vec2(textureSize(light_day, 0)));      // stay on one's own piece of the light picture
	ALBEDO = shown(room_colour(UV, texture(light_day, at).rgb, texture(light_lamp, at).rgb, true, 1.0, h).rgb, OUTPUT_IS_SRGB);
}
