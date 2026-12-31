shader_type canvas_item;
render_mode unshaded, blend_premul_alpha;
// What keeps its own colours in the glowing Nocthollow: mushrooms, bell-lamps, the Elder, its creatures. One picture says how it's made, the other its light
// (tools/nightlight/pack.py). The node's modulate: red, how much of its light it shows (a creature's own say; 0.5 is all of it; over 1, it's ablaze by that much, whoever is about); green, how much it shuts as somebody walks up;
// blue, how it sways; alpha.
#include "res://assets/glow_light.gdshaderinc"

uniform sampler2D lights : filter_linear, repeat_disable;
uniform float turn = 0.0;       // its light and colours turned round the wheel this far, radians (the same creature in other colours)
uniform sampler2D shapes : filter_linear, repeat_disable;       // which way each bit of it faces: right, up
varying vec3 from_left;
varying vec3 from_right;
varying vec3 from_back;
varying vec3 from_front;
varying vec2 how;               // how far up it we are, px; which way round it is
varying float level;
varying float seen;

void vertex() {
	vec2 at = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xy;
	float high = max(at.y - (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).y, 0.0);
	VERTEX.x += high * COLOR.b * (0.030 * sin(TIME * 0.85 + at.x * 0.045 + at.y * 0.06) + 0.012 * sin(TIME * 1.9 + at.x * 0.10)) / max(abs(MODEL_MATRIX[0].x), 0.01);
	float shut = COLOR.g > 0.01 && by_somebody(at, 95.0) ? fold_at(at, mind(at)) : 0.0;
	float ablaze = clamp(COLOR.r - 1.0, 0.0, 1.5);
	shut *= 1.0 - min(ablaze * 2.0, 1.0);
	VERTEX.y *= 1.0 - 0.5 * COLOR.g * shut;
	float lev = mix(DIM, FULL, still_at(at)) * breath(at, TIME) * (1.0 - 0.9 * shut);
	float near = lev * 0.42;
	from_left = around(at + vec2(-40.0, 0.0)) * near;
	from_right = around(at + vec2(40.0, 0.0)) * near;
	from_back = around(at + vec2(0.0, -34.0)) * near;
	from_front = around(at + vec2(0.0, 30.0)) * near;
	how = vec2(high, sign(MODEL_MATRIX[0].x));
	level = lev * min(COLOR.r, 1.0) * 2.0 * 0.62 + ablaze * 1.5;
	seen = COLOR.a;
}

vec3 turned(vec3 c) {
	const vec3 k = vec3(0.57735);
	return max(c * cos(turn) + cross(k, c) * sin(turn) + k * dot(k, c) * (1.0 - cos(turn)), vec3(0.0));
}

void fragment() {
	if (TEXTURE_PIXEL_SIZE.x > 0.01) {                       // (nothing out of the picture: a puff, as a tree comes down)
		COLOR = vec4(vec3(0.25, 0.85, 0.80) * seen, seen) * 0.6;
	} else {
	vec4 c = texture(TEXTURE, UV);
	vec3 g = texture(lights, UV).rgb;
	vec2 n = (texture(shapes, UV).rg * 2.0 - 1.0) * vec2(how.y, 1.0);
	float deep = mix(0.25, 1.0, smoothstep(0.0, 26.0, how.x));
	vec3 light = turned(g * g * 8.0) * level;
	COLOR = vec4(shown(turned(pow(c.rgb, vec3(2.2))) * falls_on(n, from_left, from_right, from_back, from_front, 1.0) * deep + light) * c.a + haze(light) * (1.0 - c.a), c.a) * seen;
	}
}
