shader_type spatial;
render_mode unshaded, shadows_disabled;
// Trunks and boughs, whitewashed at the foot.
#include "res://shaders/sam_air.gdshaderinc"
#include "res://shaders/sam_weave.gdshaderinc"
uniform sampler2D bark : filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 tint = vec3(1.0);
uniform float lime = 1.3;
uniform sampler2D sun_map : filter_linear_mipmap, repeat_disable;
uniform sampler2D amb_map : filter_linear_mipmap, repeat_disable;
uniform vec4 area = vec4(-1200.0, -980.0, 2540.0, 2180.0);
varying vec3 wp;
varying vec4 haze;
varying float sun;
varying float sk;
varying float lit;
varying float up;
varying flat float gone;
void vertex() {
	gone = smoothstep(near_r * 0.86, near_r, distance(CAMERA_POSITION_WORLD.xz, MODEL_MATRIX[3].xz));
	sun = of_sixteen(floor(INSTANCE_CUSTOM.x + 0.5), CUSTOM0, CUSTOM1, CUSTOM2, CUSTOM3) * (INSTANCE_CUSTOM.w > 1.5 ? min(INSTANCE_CUSTOM.z, 1.0) * 0.85 : INSTANCE_CUSTOM.z) / to_sun.y;      // (Shirin's crowns are given more sun than there is: not their wood)
	sk = 0.16 + 0.84 * COLOR.r;
	up = VERTEX.y;
	float wide = step(1.5, INSTANCE_CUSTOM.w);         // out on Shirin's lawns: no map of light lies there, and light comes in from all round
	lit = (INSTANCE_CUSTOM.w - 2.0 * wide) * clamp(1.15 - COLOR.a * 2.6, 0.0, 1.0);
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	// low down the neighbours' crowns and the houses shade it too: what the ground gets just beside the trunk's own shade
	float h = max(wp.y - MODEL_MATRIX[3].y, 0.0);
	float low = (1.0 - smoothstep(5.0, 11.0, h)) * (1.0 - wide);
	sun = max(sun, wide * 0.22);
	sk = mix(sk, 0.55 + 0.55 * COLOR.r, wide);
	vec2 m = wp.xz - sun_was.xz / sun_was.y * h - area.xy;
	vec2 side = vec2(-0.4695, 0.8829) * 1.5;
	float s2 = 0.5 * (textureLod(sun_map, (m + side) / area.zw, 1.0).r + textureLod(sun_map, (m - side) / area.zw, 1.0).r);
	if (turned > 0.0) s2 = mix(s2, sun_in_air(wp + vec3(to_sun.x, 0.0, to_sun.z) * 1.2, vec3(0.0), CAMERA_POSITION_WORLD), turned);
	sun *= mix(1.0, s2, low);
	float a = textureLod(amb_map, (wp.xz - area.xy) / area.zw, 2.0).r;
	sk *= mix(1.0, min(a * a * 2.0 + 0.24, 1.0), low);
	haze = air(wp, CAMERA_POSITION_WORLD);
	if (gone >= 0.5) VERTEX = vec3(0.0);               // (the picture's trunk stands there from now on)
}
void fragment() {
	vec3 t = dec(texture(bark, vec2(UV.x, UV.y * 0.4)).rgb) * tint;
	t = mix(t, vec3(0.62, 0.61, 0.57) * (0.75 + 0.5 * t.g), 1.0 - smoothstep(lime, lime + 0.04, up));
	vec3 col = t * (sun_c * (sun + 0.05) + sky_c * sk + lamp_c * lit);      // (0.05: what the sunny ground throws back)
	ALBEDO = seen(col * haze.a + haze.rgb, OUTPUT_IS_SRGB);
}
