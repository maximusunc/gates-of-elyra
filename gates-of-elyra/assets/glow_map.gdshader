shader_type canvas_item;
render_mode unshaded;
// The glowing Nocthollow's map, drawn once (GlowGround): red, how far each spot is from the water's edge (GlowPlanting.shore is its twin), blue, where it is
// brighter and where it's in shade. The ways people walk are drawn over it, into green.

uniform int count = 0;
uniform vec3 ponds[32];
uniform sampler2D noise : filter_linear, repeat_enable;
varying vec2 at;

void vertex() {
	at = VERTEX;
}

void fragment() {
	float d = 1e6;
	for (int i = 0; i < count; i++) {
		float e = distance(at, ponds[i].xy) - ponds[i].z;
		float h = clamp(0.5 + 0.5 * (e - d) / 46.0, 0.0, 1.0);
		d = mix(e, d, h) - 46.0 * h * (1.0 - h);
	}
	d += 7.0 * sin(at.x * 0.031 + at.y * 0.017) + 4.0 * sin(at.x * 0.083 - at.y * 0.05 + 1.3);
	COLOR = vec4(clamp(0.5 + d / 96.0, 0.0, 1.0), 0.0, texture(noise, at / 1024.0).r, 1.0);
}
