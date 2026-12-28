shader_type canvas_item;
render_mode unshaded, blend_mul;
// A shadow lying along Lanternfold's paper floor: only the shape of whatever is drawn, deepest at the foot and thinning as it goes
// (COLOR's alpha for the ones laid once, `reach` for somebody who walks). Multiplied over the floor, so its colour shows through.

uniform vec3 shade = vec3(0.40, 0.22, 0.42);
uniform float reach = 0.0;        // px of the shape's own height over which it thins; 0: by COLOR
uniform float stop_y = -100000.0; // nothing north of here (the cliff's foot: there it climbs the cliff instead)
varying float thin;
varying float at_y;

void vertex() {
	thin = reach > 0.0 ? clamp(1.0 + VERTEX.y / reach, 0.0, 1.0) : 1.0;
	at_y = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).y;
}

void fragment() {
	float a = COLOR.a * (reach > 0.0 ? 0.30 + 0.70 * thin : 1.0) * step(stop_y, at_y);
	COLOR = vec4(mix(vec3(1.0), shade, a), 1.0);
}
