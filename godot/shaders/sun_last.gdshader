shader_type canvas_item;
render_mode unshaded, blend_disabled;
// The last step, into the sheet all materials read: the heights as they are, or what of the sun the ground itself gets
// (r: past houses and walls, g: past the crowns).
uniform sampler2D was : filter_nearest, repeat_disable;
uniform bool ground = false;
uniform sampler2D land : filter_linear, repeat_disable;
uniform vec4 land_box;
uniform vec2 corner;
uniform float wide = 512.0;
uniform float size = 1024.0;
uniform float drop = 0.3;        // how far the light sinks from one texel to the next
#include "res://shaders/sun_height.gdshaderinc"
void fragment() {
	ivec2 i = ivec2(UV * size);
	vec4 c = texelFetch(was, i, 0);
	if (ground) {
		vec2 h = unpack16(c) - texture(land, (corner + UV * wide - land_box.xy) * land_box.zw).r;
		c = vec4(clamp(0.5 - (h - 0.12) / drop, vec2(0.0), vec2(1.0)), 0.0, 1.0);
	}
	COLOR = c;
}
