shader_type canvas_item;
render_mode unshaded, skip_vertex_transform;
// A painted rope bridge (OilSky): it gives under every foot on it, and one that was hidden unspools from its head.
uniform vec2 a = vec2(0.0);                // its head, and the way it runs
uniform vec2 u = vec2(1.0, 0.0);
uniform float len = 100.0;
uniform float front = 1e6;                 // how far along it there is any of it
uniform float feet[8];                     // how far along it everybody is
uniform int feet_n = 0;
uniform float depth = 0.0;
uniform float sigma = 46.0;
varying float s;

void vertex() {
	vec2 p = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
	s = dot(p - a, u);
	float d = 0.0, k = clamp(s / len, 0.0, 1.0);
	for (int i = 0; i < feet_n; i++) {
		float q = (s - feet[i]) / sigma;
		d += depth * exp(-q * q) * (0.35 + 0.65 * sin(PI * clamp(feet[i] / len, 0.0, 1.0)));
	}
	p.y += min(d, depth * 1.6) * pow(max(sin(PI * k), 0.0), 0.6);            // (LrSky.bridge_dip)
	VERTEX = p;
}

void fragment() {
	vec4 c = texture(TEXTURE, UV);
	c.a *= max(step(s, front), step(s, 8.0));                      // (its posts at the head always stand)
	COLOR = c;
}
