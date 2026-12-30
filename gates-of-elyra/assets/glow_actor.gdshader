shader_type canvas_item;
// People and their companions in the glowing Nocthollow: themselves, in the light of whatever grows round them: it catches their edges on the side it comes from, and the moss they stand on
// lights them a little from under. Anything else their node draws goes on as it is (only a sheet is this tall).
#include "res://assets/glow_light.gdshaderinc"

varying vec3 falls;
varying vec3 from_left;
varying vec3 from_right;
varying vec3 from_back;
varying float high;
varying vec4 tint;

void vertex() {
	vec2 at = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xy;
	high = at.y - (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).y;
	float turned = sign(MODEL_MATRIX[0].x);
	float lev = mix(0.25, 1.0, still_at(at));
	falls = vec3(0.20, 0.23, 0.34) + around(at) * lev * 0.55;
	from_left = around(at + vec2(-34.0 * turned, -4.0)) * lev * 2.0 + vec3(0.04, 0.08, 0.16);
	from_right = around(at + vec2(34.0 * turned, -4.0)) * lev * 2.0 + vec3(0.04, 0.08, 0.16);
	from_back = around(at + vec2(0.0, -40.0)) * lev * 1.1 + vec3(0.06, 0.10, 0.20);
	tint = COLOR;
}

void fragment() {
	vec4 c = texture(TEXTURE, UV);
	if (float(textureSize(TEXTURE, 0).y) > 110.0 && c.a > 0.01) {
		vec2 px = TEXTURE_PIXEL_SIZE;
		float l = 0.0;       // (how near its edge this is, on each side)
		float r = 0.0;
		float u = 0.0;
		for (float i = 1.0; i < 5.0; i++) {
			l += 1.0 - texture(TEXTURE, UV - vec2(px.x * i * 1.6, 0.0)).a;
			r += 1.0 - texture(TEXTURE, UV + vec2(px.x * i * 1.6, 0.0)).a;
			u += 1.0 - texture(TEXTURE, UV - vec2(0.0, px.y * i * 1.6)).a;
		}
		l *= l * 0.125;
		r *= r * 0.125;
		u *= u * 0.125;
		vec3 mine = pow(c.rgb, vec3(2.2));
		vec3 up = vec3(0.10, 0.60, 1.0) * 0.30 * exp(-max(high, 0.0) / 8.0);
		float round_ = 1.0 - 0.45 * clamp((l + r) * 0.5, 0.0, 1.0);
		vec3 rim = (from_left * l + from_right * r + from_back * u) * 0.5;
		c.rgb = shown(mine * (falls * round_ + up) + rim * (mine * 0.9 + 0.07));
	}
	COLOR = c * tint;
}
