shader_type canvas_item;
render_mode unshaded, blend_mul;
// The shadow of somebody walking in Lanternfold: their shape laid along the floor, away from the lantern. It takes away exactly the
// light that would have come (paper_lamp.gdshaderinc), so it is the same shade as every other shadow there and can't darken one twice.
#include "res://assets/paper_lamp.gdshaderinc"

uniform float reach = 22.0;       // px of the shape's own height over which its edge goes soft
uniform float stop_y = -100000.0; // nothing north of here (the cliff's foot: there it climbs the cliff instead)
varying vec2 at;
varying float up;

void vertex() {
	up = -VERTEX.y;
	at = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

void fragment() {
	vec2 px = TEXTURE_PIXEL_SIZE * clamp(up / reach, 0.0, 2.2) * 1.1;
	float a = texture(TEXTURE, UV).a * 0.36;
	a += (texture(TEXTURE, UV + vec2(px.x, 0.0)).a + texture(TEXTURE, UV - vec2(px.x, 0.0)).a + texture(TEXTURE, UV + vec2(0.0, px.y)).a + texture(TEXTURE, UV - vec2(0.0, px.y)).a) * 0.16;
	a *= step(stop_y, at.y) * COLOR.a;
	float d = seen_from_lamp(at).z;
	vec3 dark = in_the_dark(d);
	vec3 l = lamp(at, d) * reaches(at);
	COLOR = vec4(mix(vec3(1.0), (dark + l * 0.10) / (dark + l), a), 1.0);
}
