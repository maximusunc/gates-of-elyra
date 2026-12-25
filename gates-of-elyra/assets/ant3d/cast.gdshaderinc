// What the sun sees is drawn with these two shaders alone (cast, cast_plant): they read no picture. A browser refuses to draw into a
// picture that the same shader could also read, so nothing in the garden's own light (light.gdshaderinc) may be drawn there.
const float DEEP = 60.0;           // AntGarden.DEEP

// Depth, in two channels of 64 steps, kept out of the darks.
vec3 as_depth(float d) {
	float k = clamp(d, 0.0, 0.9999) * 64.0;
	vec2 s = 0.3 + 0.7 * (vec2(floor(k), floor(fract(k) * 64.0)) + 0.5) / 64.0;
	return vec3(s, 1.0);
}
