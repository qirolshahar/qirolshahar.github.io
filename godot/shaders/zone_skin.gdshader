shader_type spatial;
render_mode unshaded, shadows_disabled, fog_disabled;
// Houses, road signs and the other carriageway of the crash zone: a picture under the light worked out in Blender.
#include "res://shaders/zone_air.gdshaderinc"
uniform sampler2D skin : source_color, filter_linear_mipmap_anisotropic, repeat_enable;

void fragment() {
	vec3 c = COLOR.rgb;
	ALBEDO = shown(c * c * 2.0 * texture(skin, UV).rgb, length(VERTEX), OUTPUT_IS_SRGB);
}
