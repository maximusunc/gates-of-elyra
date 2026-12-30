shader_type canvas_item;
render_mode unshaded, blend_add;
// Threads of light in the moss along the ways people walk: how you find your way (GlowGround's ribbons).
#include "res://assets/glow_light.gdshaderinc"

varying float level;

void vertex() {
	vec2 at = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
	level = (0.36 + 0.64 * mix(DIM, FULL, still_at(at))) * breath(at, TIME);
}

void fragment() {
	float v = texture(TEXTURE, UV).g / 0.8;
	vec3 c = mix(vec3(0.14, 0.79, 0.88), vec3(0.52, 0.26, 1.0), smoothstep(0.55, 0.75, 0.5 + 0.5 * sin(UV.y * 55.0 + UV.x * 1.7)));
	COLOR = vec4(haze(c * v * v * 0.24 * level) * COLOR.a, 1.0);
}
