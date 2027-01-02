shader_type canvas_item;
render_mode unshaded;
// The clay floor, as it was photographed, and everybody's footprints pressed into it (PillowPrints' map: rg, which way the clay leans, b, how deep it is).
uniform sampler2D prints : filter_linear, repeat_disable, hint_default_black;
uniform vec4 prints_rect = vec4(0.0);
varying vec2 at;

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

void fragment() {
	vec4 c = texture(TEXTURE, UV);
	vec2 uv = (at - prints_rect.xy) / max(prints_rect.zw, vec2(1.0));
	if (prints_rect.z > 0.0 && uv.x > 0.0 && uv.y > 0.0 && uv.x < 1.0 && uv.y < 1.0) {
		vec4 p = textureLod(prints, uv, 0.0);
		if (p.a > 0.0) {
			vec2 lean = (p.rg / p.a - 0.5) * 2.0 * p.a;
			c.rgb *= 1.0 + dot(lean, vec2(-0.55, 0.62)) * 0.42;
			c.rgb *= 1.0 - 0.13 * p.b * p.a;
		}
	}
	COLOR = c;
}
