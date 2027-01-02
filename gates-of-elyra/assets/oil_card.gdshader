shader_type canvas_item;
render_mode unshaded, skip_vertex_transform;
// A painted picture that stands in the wind: a flower (many in one drawing, each from its own corner of the sheet), or a flag on its pole.
#include "res://assets/oil_wind.gdshaderinc"
uniform int sort = 1;                      // 1 flowers, 2 a flag
varying vec2 uv;
varying float g;

void vertex() {
	vec2 c = MODEL_MATRIX[3].xy;
	vec2 p = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
	uv = UV;
	g = gust_at(c);
	if (sort == 1) {
		p += (vec2(g * wind.x * 3.4, g * wind.y * 1.6) + vec2(sin(TIME * 6.0 + c.x * 0.3) * 0.45, 0.0)) * (1.0 - UV.y);
		uv = (INSTANCE_CUSTOM.xy + UV) / vec2(8.0, 4.0);
	}
	VERTEX = p;
}

void fragment() {
	vec2 q = uv;
	if (sort == 2) {
		float far = max(0.0, q.x - 0.10) * (1.0 - step(0.5, q.y));
		q.y += sin(q.x * 13.0 - TIME * (5.0 + 3.0 * g)) * far * (0.045 + 0.05 * g);
	}
	COLOR = texture(TEXTURE, q);
}
