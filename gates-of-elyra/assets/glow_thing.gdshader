shader_type canvas_item;
render_mode unshaded, blend_premul_alpha;
// What keeps its own colours in the glowing Nocthollow: mushrooms, bell-lamps, the Elder, its creatures. One picture says how it's made, the other its light
// (tools/nightlight/pack.py). The node's modulate: red, how much of its light it shows (a creature's own say; 0.5 is all of it); green, how much it shuts as somebody walks up;
// blue, how it sways; alpha.
#include "res://assets/glow_light.gdshaderinc"

uniform sampler2D lights : filter_linear, repeat_disable;
varying vec3 falls;
varying float level;
varying float seen;

void vertex() {
	vec2 at = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xy;
	float high = max(at.y - (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).y, 0.0);
	VERTEX.x += high * COLOR.b * (0.030 * sin(TIME * 0.85 + at.x * 0.045 + at.y * 0.06) + 0.012 * sin(TIME * 1.9 + at.x * 0.10)) / max(abs(MODEL_MATRIX[0].x), 0.01);
	float shut = COLOR.g > 0.01 && by_somebody(at, 95.0) ? fold_at(at, mind(at)) : 0.0;
	VERTEX.y *= 1.0 - 0.5 * COLOR.g * shut;
	float lev = mix(DIM, FULL, still_at(at)) * breath(at, TIME) * (1.0 - 0.9 * shut);
	falls = vec3(0.020, 0.032, 0.076) + around(at) * lev * 0.5;
	level = lev * COLOR.r * 2.0 * 0.80;
	seen = COLOR.a;
}

void fragment() {
	vec4 c = texture(TEXTURE, UV);
	vec3 g = texture(lights, UV).rgb;
	vec3 light = g * g * 8.0 * level;
	COLOR = vec4(shown(pow(c.rgb, vec3(2.2)) * falls + light) * c.a + haze(light) * (1.0 - c.a), c.a) * seen;
}
