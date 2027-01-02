// The mountain by the city lies under the city's own sun, sky and air (sam_air). What was worked out for every point in
// Blender: how much of the sun, how much of the open sky, and how much light the sunlit slopes throw at it.
#include "res://shaders/sam_air.gdshaderinc"
vec3 around(vec2 a) {
	a *= a;
	return sky_c * (0.30 + 0.78 * a.x) * vec3(1.06, 1.0, 0.93) + sun_c * vec3(2.05, 1.56, 1.02) * a.y + thrown();        // (never black: as in the town)
}
// the pictures' fourth number never falls to nothing, or the format throws the colour away
float kept(float a) { return max(a - 0.0196, 0.0) * 1.02; }
