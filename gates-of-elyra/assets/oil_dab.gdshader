shader_type canvas_item;
render_mode unshaded, skip_vertex_transform;
// Strokes that belong to something (OilGround, OilThings): the leaves of a tree, each trembling by itself, and the grass that hangs over an island's edge,
// held at one end. One drawing for all of a tree's. `thin`: somebody is behind it, and the strokes come away one by one until they can be seen.
#include "res://assets/oil_wind.gdshaderinc"
uniform sampler2D brushes : filter_linear_mipmap, repeat_disable;
uniform float held = 0.5;                  // where along it it's fixed: 0 its start, 0.5 its middle
uniform float thin = 0.0;
varying flat vec3 one;
varying flat vec3 two;
varying flat vec2 lit;
varying flat float row;

void vertex() {
	vec4 r = INSTANCE_CUSTOM;
	vec2 c = MODEL_MATRIX[3].xy, along = MODEL_MATRIX[0].xy, over = MODEL_MATRIX[1].xy;
	vec2 foot = held < 0.25 ? c - along * 0.5 : c;
	float g = gust_at(foot);
	float x = VERTEX.x + held, t = clock;
	vec2 p;
	if (held > 0.25) {
		float f = sin(t * (2.6 + 2.8 * r.x) + r.y * 6.28), a = f * (0.10 + 0.35 * g);
		vec2 off = vec2(g * 2.0 + 0.35 * sin(t * 1.7 + c.x * 0.02) + f * (0.25 + 0.6 * g), -g * 0.7 + f * 0.2);
		vec2 v = along * VERTEX.x + over * VERTEX.y;
		p = c + off + vec2(v.x * cos(a) - v.y * sin(a), v.x * sin(a) + v.y * cos(a));
	} else {
		x = VERTEX.x + 0.5;
		p = c + along * VERTEX.x + over * VERTEX.y + vec2(g * 5.0 * WIND.x + 0.7 * sin(t * 5.0 + c.x * 0.15), g * 2.4 * WIND.y) * x * sqrt(x);
	}
	row = floor(r.z * 15.99);
	one = COLOR.rgb + g * 0.07;
	two = mix(one, r.w < 0.5 ? vec3(1.0, 0.82, 0.48) : vec3(0.416, 0.478, 0.847), 0.15) + (rand(r.w) - 0.5) * 0.14;
	vec2 axis = normalize(along);
	lit = vec2(dot(LAMP.xy, axis), dot(LAMP.xy, vec2(-axis.y, axis.x)));
	VERTEX = r.w < thin ? vec2(-1e6) : p;
}

void fragment() {
	vec4 s = texture(brushes, vec2(UV.x, (row + UV.y) / 16.0));
	vec2 n = s.ba * 2.0 - 1.0;
	float light = 1.0 + 0.62 * (dot(n, lit) + LAMP.z * (sqrt(max(0.0, 1.0 - dot(n, n))) - 1.0));
	COLOR = vec4(mix(one, two, s.r) * light, s.g * 0.96);
}
