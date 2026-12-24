shader_type spatial;
render_mode unshaded, cull_back, world_vertex_coords;
#include "res://tools/antart/garden3d/light.gdshaderinc"
// A drop of dew: the garden upside down in it, and the sun.
varying vec3 wp;
varying vec3 nn;
void vertex() {
	vec3 mid = MODEL_MATRIX[3].xyz;
	VERTEX = mid + (VERTEX - mid) * smoothstep(1.2, 2.4, distance(mid, CAMERA_POSITION_WORLD));      // (never one right at the eye)
	wp = VERTEX;
	nn = NORMAL;
}
void fragment() {
	vec3 n = normalize(nn);
	vec3 way = normalize(CAMERA_POSITION_WORLD - wp);
	vec3 in_ = refract(-way, n, 0.75);
	float up = -in_.y * 1.6 + n.y * -0.35;
	vec3 c = mix(vec3(0.03, 0.13, 0.05), vec3(0.10, 0.36, 0.12), smoothstep(-0.5, 0.1, up));
	c = mix(c, vec3(0.45, 0.74, 0.95), smoothstep(0.12, 0.75, up));
	float edge = 1.0 - max(dot(n, way), 0.0);
	c *= 1.0 - 0.55 * smoothstep(0.55, 0.95, edge);
	c += vec3(0.8, 0.9, 1.0) * pow(edge, 6.0);
	c += vec3(3.0) * smoothstep(0.975, 0.99, dot(reflect(-to_sun, n), way));
	c += vec3(1.0, 0.95, 0.6) * 0.7 * smoothstep(0.35, 1.25, dot(-n, normalize(to_sun + vec3(0.0, -0.2, 0.0))) + 0.35);
	ALBEDO = far_off(c, CAMERA_POSITION_WORLD, wp);
}
