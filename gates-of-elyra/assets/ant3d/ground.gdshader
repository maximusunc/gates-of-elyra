shader_type spatial;
render_mode unshaded, world_vertex_coords;
#include "res://assets/ant3d/light.gdshaderinc"
// Bare soil and moss with sandy paths trodden in it, in the garden's light. `paths` says how near a path everywhere is (AntGarden).
uniform sampler2D soil : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D sand : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D paths : filter_linear, repeat_disable;      // r: 1 on a path's middle, 0 from 3 units off it; g: worn bare earth
uniform vec4 garden = vec4(0.0, 0.0, 1.0, 1.0);               // where that picture's corner is, and how wide it is
uniform vec4 bodies[8];            // where everyone near stands: dark close under each
uniform int about = 0;
uniform float path_half = 0.80;
varying vec3 wp;

void vertex() { wp = VERTEX; }

// Lit from the side, by its own brightness: grains stand up.
float grain(sampler2D map, vec2 p, float wide) {
	float a = dot(texture(map, p / wide).rgb, vec3(0.33));
	float b = dot(texture(map, (p + to_sun.xz * 0.035 * wide) / wide).rgb, vec3(0.33));
	return clamp(1.0 + (a - b) * 1.5, 0.6, 1.35);
}

void fragment() {
	vec2 p = wp.xz;
	float away = distance(CAMERA_POSITION_WORLD, wp);
	vec3 earth = texture(soil, p / 5.2).rgb;
	vec3 grit = texture(sand, p / 3.4).rgb;
	vec2 worn = texture(paths, (p - garden.xy) / garden.zw).rg;
	float rough = dot(grit, vec3(0.33));
	float slow = sin(p.x * 1.3 + sin(p.y * 0.9) * 1.4) * 0.16 + sin(p.y * 2.1 + p.x * 0.6) * 0.10;
	float d = (1.0 - worn.r) * 3.0 + slow + (rough - 0.4) * 0.45;
	float on = smoothstep(path_half + 0.12, path_half - 0.12, d);
	vec3 c = mix(earth * vec3(0.95, 1.0, 0.9), mix(vec3(dot(grit, vec3(0.34))), grit, 0.75) * vec3(1.08, 0.98, 0.84), on);
	c = mix(c, earth.rrr * vec3(1.0, 0.70, 0.48), smoothstep(0.35, 0.75, worn.g + (rough - 0.4) * 0.5));
	c *= 0.85 + 0.15 * smoothstep(0.0, 0.5, abs(d - path_half));
	// close to, the grains themselves: finer ones than the pictures were ever meant to show
	float close_ = smoothstep(7.0, 1.6, away);
	if (close_ > 0.0) {
		vec2 q = mat2(vec2(0.83, 0.55), vec2(-0.55, 0.83)) * p;
		float fine = dot(texture(sand, q / 0.92).rgb, vec3(0.33)) / 0.42;
		c *= mix(1.0, mix(0.72 + 0.28 * fine, 0.6 + 0.4 * fine, on) * grain(sand, q, 0.92), close_);
	}
	float s = mix(0.16, 1.0, sunlit(wp, 0.002));
	float open_ = mix(0.62, 1.0, smoothstep(2.4, 0.5, d));
	for (int i = 0; i < about; i++) {
		open_ *= mix(0.35, 1.0, smoothstep(0.05, 0.75, distance(p, bodies[i].xz) / bodies[i].w));
	}
	ALBEDO = far_off(in_light(c * 1.15, vec3(0.0), vec3(0.0, 1.0, 0.0), s, open_), CAMERA_POSITION_WORLD, wp);
}
