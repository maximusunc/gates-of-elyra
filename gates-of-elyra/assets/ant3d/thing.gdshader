shader_type spatial;
render_mode unshaded, cull_back, world_vertex_coords;
#include "res://assets/ant3d/light.gdshaderinc"
// Solid things: pickets, pebbles, a watering can, what your companion finds; and everyone.
uniform sampler2D picture : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform float has_picture = 0.0;
uniform vec4 colour : source_color = vec4(1.0);
uniform float shine = 0.0;
uniform float soft = 0.0;          // skin, fur and cloth: the light wraps round them, and catches their edge
uniform float threads = 0.0;       // wound cotton
uniform float puff = 0.0;          // cloth worn over other cloth: held this far off it
uniform float glow = 0.0;          // its own light
uniform float thins = 0.0;         // one great thing: it thins out where it's between the eye and you (how near to that is too near)
varying vec3 wp;
varying vec3 nn;

void vertex() {
	VERTEX += NORMAL * puff;
	wp = VERTEX;
	nn = NORMAL;
}

void fragment() {
	if (for_the_sun(CAMERA_VISIBLE_LAYERS)) {
		ALBEDO = as_depth(((CAMERA_VISIBLE_LAYERS & 4u) != 0u ? body_from * vec4(wp, 1.0) : sun_from * vec4(wp, 1.0)).z);
	} else {
		if (thins > 0.0) {
			float there = out_of_the_way(wp.xz, thins);
			if (there < 0.99 && there < fract(52.98 * fract(dot(floor(FRAGCOORD.xy), vec2(0.0671, 0.00584)))) + 0.03) {
				discard;
			}
		}
		vec3 n = normalize(nn);
		vec3 c = colour.rgb * COLOR.rgb;
		if (has_picture > 0.5) {
			c *= texture(picture, UV).rgb;
		}
		if (threads > 0.5) {
			float w = wp.y * 34.0 + sin(wp.y * 5.0) + atan(nn.x, nn.z) * 0.7;
			c *= 0.62 + 0.42 * abs(sin(w));
		}
		float s = sunlit(wp + n * mix(0.02 + 0.07 * (1.0 - abs(dot(n, to_sun))), 0.045, soft), mix(0.003, 0.0045, soft));
		vec3 way = normalize(CAMERA_POSITION_WORLD - wp);
		float open_ = mix(0.55, 1.0, smoothstep(0.0, 0.7, wp.y));
		vec3 lit = in_light(c, c * 0.35 * soft, n, s, open_);
		lit += c * SKY * soft * 0.5;
		float edge = pow(1.0 - max(dot(n, way), 0.0), 3.0);
		lit += (SKY * 0.35 + SUN * s * 0.40 * max(dot(n, to_sun) + 0.4, 0.0)) * edge * max(soft, shine);
		lit += SUN * shine * s * pow(max(dot(reflect(-to_sun, n), way), 0.0), 30.0);
		lit = mix(lit, c * 2.4, glow);
		ALBEDO = far_off(lit, CAMERA_POSITION_WORLD, wp);
	}
}
