shader_type canvas_item;
render_mode unshaded, blend_add;
// One flame and the glow round it. Its own colour carries: r how bright, g a number of its own (so no two move together).
uniform sampler2D shape : filter_linear;
uniform vec2 span;
uniform float height;
varying vec2 world;
varying flat vec2 base;
varying flat vec4 mine;

void vertex() { mine = COLOR; world = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy; base = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xy; }

void fragment() {
	vec2 q = (UV - vec2(0.5, 0.62)) * 10.0;            // 1 = the flame's own height
	q.y = -q.y;
	float t = TIME * 3.0 + mine.g * 40.0;
	float lean = (sin(t) * 0.10 + sin(t * 2.3) * 0.06) * clamp(q.y, 0.0, 1.2);
	float h = 1.0 + 0.10 * sin(t * 1.7) + 0.06 * sin(t * 4.1);
	float y = (q.y + 0.10) / h;
	float wide = 0.30 * sqrt(clamp(y * 5.0, 0.0, 1.0)) * pow(clamp(1.0 - y, 0.0, 1.0), 0.75);
	float x = abs(q.x - lean);
	float body = smoothstep(wide + 0.05, wide - 0.04, x) * step(0.0, y) * step(y, 1.0);
	float core = smoothstep(wide * 0.62 + 0.05, wide * 0.62 - 0.06, x) * smoothstep(0.75, 0.45, y) * step(0.0, y);
	float r = length(q - vec2(0.0, 0.35));
	float halo = exp(-r * 1.25) * 0.42 + exp(-r * r * 2.2) * 0.35;
	halo *= smoothstep(5.0, 3.6, r);
	vec3 c = vec3(1.0, 0.42, 0.10) * halo + vec3(1.0, 0.62, 0.22) * body + vec3(0.6, 0.55, 0.45) * core;
	COLOR = vec4(c * mine.r, 1.0);
}
