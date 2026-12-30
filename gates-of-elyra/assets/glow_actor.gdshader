shader_type canvas_item;
// People and their companions in the glowing Nocthollow: themselves, in the light of whatever grows round them, and lit a little from under by the moss they
// stand on. Anything else their node draws goes on as it is (only a sheet is this tall).
#include "res://assets/glow_light.gdshaderinc"

varying vec3 falls;
varying float high;
varying vec4 tint;

void vertex() {
	vec2 at = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xy;
	high = at.y - (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).y;
	falls = vec3(0.42, 0.44, 0.54) + around(at) * mix(DIM, FULL, still_at(at)) * 0.9;
	tint = COLOR;
}

void fragment() {
	vec4 c = texture(TEXTURE, UV);
	if (float(textureSize(TEXTURE, 0).y) > 110.0) {
		vec3 up = vec3(0.10, 0.60, 1.0) * 0.34 * exp(-max(high, 0.0) / 9.0);
		c.rgb = shown(pow(c.rgb, vec3(2.2)) * (falls + up));
	}
	COLOR = c * tint;
}
