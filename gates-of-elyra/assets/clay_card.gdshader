shader_type canvas_item;
render_mode unshaded;
// What grows in the clay world: leaning with the wind from its foot, a picture at a time (ClayThings). Its light is in the picture.
uniform float lean = 0.03;
uniform float time = 0.0;

void vertex() {
	vec2 foot = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xy;
	float p = foot.x * 0.013 + foot.y * 0.021;
	float shaky = fract(sin(dot(vec2(floor(time * 6.0 + 0.5), floor(foot.x)), vec2(12.99, 78.23))) * 4375.85) - 0.5;      // (no hand sets it twice quite the same)
	VERTEX.x -= VERTEX.y * lean * (sin(time * 1.9 - p * 2.0) + 0.35 * sin(time * 4.3 + p * 7.0) + 0.22 * shaky);
}

void fragment() {
	COLOR = texture(TEXTURE, UV) * COLOR;
}
