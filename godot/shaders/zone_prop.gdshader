shader_type spatial;
render_mode unshaded, shadows_disabled, fog_disabled;
// Walls, rails, lamps, pumps and pipes of the crash zone. A corner's colour is its paint under the light worked out in
// Blender (the square root); its alpha says what it is made of: 0 concrete, 60 metal, 120 corrugated sheet, 180 plain.
#include "res://shaders/zone_air.gdshaderinc"
uniform sampler2D detail : filter_linear_mipmap_anisotropic, repeat_enable;
varying flat float kind;

void vertex() {
	kind = COLOR.a * 255.0;
}

void fragment() {
	vec3 c = COLOR.rgb;
	c *= c * 2.0;
	vec3 d = texture(detail, UV).rgb;
	ALBEDO = shown(c * 2.0 * (kind < 30.0 ? d.r : (kind < 90.0 ? d.g : (kind < 150.0 ? d.b : 0.5))), length(VERTEX), OUTPUT_IS_SRGB);
}
