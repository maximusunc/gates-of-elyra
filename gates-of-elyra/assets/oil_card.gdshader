shader_type canvas_item;
render_mode unshaded, skip_vertex_transform;
// A painted picture that stands in the wind: a flower (many in one drawing, each from its own corner of the sheet), or a tree under its moving leaves.
#include "res://assets/oil_wind.gdshaderinc"
uniform bool flowers = false;
uniform float thin = 0.0;
varying vec2 uv;

void vertex() {
	vec2 c = MODEL_MATRIX[3].xy;
	vec2 p = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
	uv = UV;
	if (flowers) {
		float g = gust_at(c);
		p += (vec2(g * WIND.x * 3.4, g * WIND.y * 1.6) + vec2(sin(clock * 6.0 + c.x * 0.3) * 0.45, 0.0)) * (1.0 - UV.y);
		uv = (INSTANCE_CUSTOM.xy + UV) / vec2(8.0, 4.0);
	}
	VERTEX = p;
}

void fragment() {
	vec4 c = texture(TEXTURE, uv);
	c.a *= 1.0 - thin;
	COLOR = c;
}
