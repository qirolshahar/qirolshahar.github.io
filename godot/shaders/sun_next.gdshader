shader_type canvas_item;
render_mode unshaded, blend_disabled;
// The next step: what throws its shade from four times as far.
uniform sampler2D was : filter_nearest, repeat_disable;
uniform vec2 way;                // in texels
uniform float drop = 1.0;
uniform float size = 1024.0;
uniform sampler2D far_sheet : filter_nearest, repeat_disable;
uniform float beyond = 0.0;      // how far the light sinks on the way to where the wider picture takes over (0: it does not)
uniform vec4 far_at;             // where that is in the wider picture, metres; how wide this one is, and that one
#include "res://shaders/sun_height.gdshaderinc"
vec2 at_(vec2 t) {
	if (any(lessThan(t, vec2(0.5))) || any(greaterThan(t, vec2(size - 0.5)))) return vec2(-200.0);
	return shade_height(was, t, ivec2(0), int(size));
}
void fragment() {
	vec2 t = UV * size;
	vec2 best = max(at_(t), at_(t + way) - drop);
	best = max(best, max(at_(t + way * 2.0) - drop * 2.0, at_(t + way * 3.0) - drop * 3.0));
	if (beyond > 0.0) best = max(best, shade_height(far_sheet, (far_at.xy + UV * far_at.z) / far_at.w * size, ivec2(0, int(size)), int(size)) - beyond);
	COLOR = vec4(pack16(best.x), pack16(best.y));
}
