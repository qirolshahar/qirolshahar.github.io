// The rooms' look, shared by what was lit in Blender and by the things that move in them: the round pictures and the film
uniform sampler2DArray refl_day : filter_linear_mipmap, repeat_enable;
uniform sampler2DArray refl_lamp : filter_linear_mipmap, repeat_enable;
uniform vec3 zone_lo[14];
uniform vec3 zone_hi[14];
uniform vec3 zone_eye[14];
uniform vec3 day_k = vec3(1.0);                       // the hour's strength and colour of the day, already to the eye's measure
uniform vec3 lamp_k = vec3(0.0);
uniform float typ = 0.5;                              // usual brightness of the room: things in deep shade reflect less
// the film curve of Blender's own pictures (AgX), fitted to what Blender writes for 4096 colours, as a screen colour
vec3 film(vec3 c) {
	c = clamp((log2(max(mat3(vec3(0.507397, 0.056489, 0.040898), vec3(0.146519, 0.553213, 0.071429), vec3(0.028260, 0.079602, 0.573050)) * c, vec3(1e-7))) + 9.429069) / 10.9123, vec3(0.0), vec3(1.0));
	c = (((((11.281947 * c - 30.484671) * c + 28.2256) * c - 10.661904) * c + 2.301786) * c) * c + 0.004;
	return clamp(mat3(vec3(1.817369, -0.131357, -0.118065), vec3(-0.368541, 1.557162, -0.173353), vec3(-0.068034, -0.049292, 1.670594)) * c, vec3(0.0), vec3(1.0));
}
vec3 pano(vec3 d, int z) { return vec3(0.5 + atan(d.x, -d.z) * 0.15915494, acos(clamp(d.y, -1.0, 1.0)) * 0.31830989, float(z)); }
vec3 mirror(vec3 p, vec3 r, int z, float rough) {     // what lies in direction r, seen from p in room z
	p = clamp(p, zone_lo[z] + 0.02, zone_hi[z] - 0.02);
	vec3 k = max((zone_hi[z] - p) / max(abs(r), vec3(1e-4)) * step(vec3(0.0), r), (p - zone_lo[z]) / max(abs(r), vec3(1e-4)) * step(r, vec3(0.0)));
	k = max(k, vec3(0.0));
	vec3 d = normalize(p + r * min(k.x, min(k.y, k.z)) - zone_eye[z]);
	vec3 uv = pano(d, z);
	float l = clamp(log2(rough * rough * 175.0 + 2.5), 0.0, 7.5);
	return textureLod(refl_day, uv, l).rgb * day_k + textureLod(refl_lamp, uv, l).rgb * lamp_k;
}
// The engine lays its own film curve (Hable's, white at 1) and the hour's exposure over every surface, whether it is lit
// or not. The rooms already carry Blender's film, so both are undone here first; otherwise the shade turns black and the light dull.
uniform float expo = 0.52;
vec3 shown(vec3 c, bool screen) {
	vec3 y = pow((film(c) + 0.055) / 1.055, vec3(2.4)) * 0.578355 + 0.0333333;
	vec3 a = 0.88 * (1.0 - y), b = 0.6 * (0.1 - y);
	vec3 x = max((sqrt(max(b * b - 0.8 * a * (0.01 - 0.3 * y), vec3(0.0))) - b) / (2.0 * a), vec3(0.0)) / expo;
	if (!screen) return x;
	vec3 s = max(1.055 * pow(x, vec3(0.416666667)) - 0.055, vec3(0.0));      // (the light renderer reads it back with a polynomial)
	return s - (s * (s * (s * 0.305306011 + 0.682171111) + 0.012522878) - x) / (s * (s * 0.915918033 + 1.364342222) + 0.012522878);
}
