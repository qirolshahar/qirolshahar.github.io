shader_type canvas_item;
render_mode unshaded, blend_disabled;
// The moving sun's shade, first step: how high the shade stands over every spot because of what is next to it towards the sun.
// The heights (r: 0.3 m each, 34 of them are nothing, above 48 m 3.5 m each, g: 1 where it is a crown) come from models/samarkand/heights.res.
uniform sampler2D tops : filter_linear, repeat_disable;
uniform vec4 tops_box;           // the corner of the heights' picture in the world, one over its size
uniform sampler2D land : filter_linear, repeat_disable;
uniform vec4 land_box;
uniform vec2 corner;             // of what is worked out
uniform float wide = 512.0;      // metres
uniform vec2 way;                // one step towards the sun on the ground
uniform float drop = 0.3;        // and how far the light sinks in it
uniform bool apart = false;      // the far heights: r what is solid, g the crowns
#include "res://shaders/sun_height.gdshaderinc"
float land_at(vec2 p) { return texture(land, (p - land_box.xy) * land_box.zw).r; }
void fragment() {
	vec2 p = corner + UV * wide;
	vec2 best = vec2(-200.0);
	for (int k = 1; k <= 4; k++) {
		vec2 q = p + way * float(k);
		vec2 t = texture(tops, (q - tops_box.xy) * tops_box.zw).rg;
		vec2 h = max(t * 76.5 - 10.2, t * 892.5 - 631.0);
		if (!apart) h = h.r * vec2(1.0 - t.g, t.g);
		best = max(best, land_at(q) + h - drop * float(k));
	}
	COLOR = vec4(pack16(best.x), pack16(best.y));
}
