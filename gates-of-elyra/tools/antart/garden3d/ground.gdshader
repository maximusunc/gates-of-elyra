shader_type spatial;
render_mode unshaded, world_vertex_coords;
#include "res://tools/antart/garden3d/light.gdshaderinc"
// Bare soil, moss and a sandy path (their pictures are the ones the flat trial used), in the garden's light.
uniform sampler2D soil : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D sand : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec2 path[6];
uniform vec4 bodies[2];            // where you and your companion stand: dark close under each
uniform float path_half = 0.95;
varying vec3 wp;

void vertex() { wp = VERTEX; }

float to_path(vec2 p) {
	float best = 1e4;
	for (int i = 0; i < 5; i++) {
		vec2 a = path[i];
		vec2 ab = path[i + 1] - a;
		best = min(best, distance(p, a + ab * clamp(dot(p - a, ab) / dot(ab, ab), 0.0, 1.0)));
	}
	return best;
}

void fragment() {
	vec2 p = wp.xz;
	vec3 earth = texture(soil, p / 5.2).rgb;
	vec3 grit = texture(sand, p / 3.4).rgb;
	float rough = dot(grit, vec3(0.33));
	float slow = sin(p.x * 1.3 + sin(p.y * 0.9) * 1.4) * 0.16 + sin(p.y * 2.1 + p.x * 0.6) * 0.10;
	float d = to_path(p) + slow + (rough - 0.4) * 0.45;
	float on = smoothstep(path_half + 0.12, path_half - 0.12, d);
	vec3 c = mix(earth * vec3(0.95, 1.0, 0.9), mix(vec3(dot(grit, vec3(0.34))), grit, 0.75) * vec3(1.08, 0.98, 0.84), on);
	c *= 0.85 + 0.15 * smoothstep(0.0, 0.5, abs(d - path_half));
	float s = mix(0.16, 1.0, sunlit(wp, 0.002));
	float open_ = mix(0.62, 1.0, smoothstep(2.4, 0.5, d));
	for (int i = 0; i < 2; i++) {
		open_ *= mix(0.35, 1.0, smoothstep(0.05, 0.75, distance(p, bodies[i].xz) / bodies[i].w));
	}
	ALBEDO = far_off(in_light(c * 1.15, vec3(0.0), vec3(0.0, 1.0, 0.0), s, open_), CAMERA_POSITION_WORLD, wp);
}
