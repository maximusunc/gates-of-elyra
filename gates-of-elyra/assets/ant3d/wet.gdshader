shader_type spatial;
render_mode unshaded, cull_disabled, world_vertex_coords;
#include "res://assets/ant3d/light.gdshaderinc"
// Rain at this size: each drop as big as your head, and the crown it throws up. INSTANCE_CUSTOM.x: 0 falling, else how far through the splash.
varying vec3 wp;
varying vec3 nn;
varying float gone;
void vertex() {
	gone = INSTANCE_CUSTOM.x;
	wp = VERTEX;
	nn = NORMAL;
}
void fragment() {
	if (gone > 0.0 && fract(UV.x * 9.0) > 1.05 - gone * 0.9) {
		discard;
	}
	vec3 n = normalize(nn) * (FRONT_FACING ? 1.0 : -1.0);
	vec3 way = normalize(CAMERA_POSITION_WORLD - wp);
	float edge = 1.0 - abs(dot(n, way));
	vec3 c = mix(vec3(0.42, 0.66, 0.74), vec3(0.90, 0.97, 1.0), pow(edge, 2.0));
	c += vec3(1.6) * smoothstep(0.94, 0.98, dot(reflect(-to_sun, n), way));
	ALBEDO = far_off(c, CAMERA_POSITION_WORLD, wp);
}
