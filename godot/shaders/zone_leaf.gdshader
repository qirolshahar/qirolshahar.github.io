shader_type spatial;
render_mode unshaded, shadows_disabled, fog_disabled, cull_disabled;
// What grows by the crash zone: leaves and straw of photographed twigs, palms cut leaflet by leaflet; the light is in the corners.
#include "res://shaders/zone_air.gdshaderinc"
uniform sampler2D leaves : source_color, filter_linear_mipmap, repeat_disable;
uniform bool plain = false;                            // no picture: the shape itself is the leaf
uniform float sway = 0.02;

void vertex() {
	vec3 o = MODEL_MATRIX[3].xyz;
	float t = TIME * 1.7 + o.x * 0.31 + o.z * 0.23;
	float h = max(VERTEX.y, 0.0);
	VERTEX.xz += vec2(sin(t) + 0.5 * sin(t * 2.7 + VERTEX.x * 3.0), 0.6 * cos(t * 0.8 + VERTEX.z * 2.0)) * sway * h;
}

void fragment() {
	vec3 c = COLOR.rgb;
	c *= c * 2.0;
	if (!plain) {
		vec4 t = texture(leaves, UV);
		// far off the twigs melt together: keep as much of them as there is
		vec2 s = fwidth(UV) * vec2(2048.0, 1024.0);
		float a = t.a * (1.0 + max(log2(max(s.x, s.y)), 0.0) * 0.28);
		if (a < 0.42) discard;
		c *= t.rgb;
	}
	ALBEDO = shown(c, length(VERTEX), OUTPUT_IS_SRGB);
}
