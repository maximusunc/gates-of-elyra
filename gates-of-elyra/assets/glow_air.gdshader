shader_type canvas_item;
render_mode unshaded, blend_add;
// The air of the glowing Nocthollow, over everything (GlowGround): light spills into it from whatever shines, and a low mist drifts through, thicker further off
// (toward the top of the view), so what's far is softer and paler than what's near.
#include "res://assets/glow_light.gdshaderinc"

uniform sampler2D wisps : filter_linear, repeat_enable;
uniform vec4 view = vec4(0.0, 0.0, 480.0, 270.0);
varying vec2 at;
varying vec3 near;

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
	near = around(at) * mix(DIM, FULL, still_at(at)) * breath(at, TIME);
}

void fragment() {
	float far = clamp(1.0 - (at.y - view.y) / view.w, 0.0, 1.0);
	float a = texture(wisps, (at + vec2(TIME * 5.0, TIME * 0.7)) / vec2(620.0, 260.0)).r;
	float b = texture(wisps, (at + vec2(-TIME * 3.1, TIME * 1.3)) / vec2(370.0, 190.0) + 0.4).r;
	float mist = smoothstep(0.75, 1.45, a + b);
	COLOR = vec4(haze(near * (0.05 + 0.22 * mist * (0.35 + 0.65 * far)) + vec3(0.006, 0.020, 0.036) * mist * (0.25 + 0.75 * far) + vec3(0.001, 0.006, 0.014) * far), 1.0);
}
