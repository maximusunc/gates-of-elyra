shader_type spatial;
render_mode unshaded, cull_disabled, world_vertex_coords;
#include "res://assets/ant3d/light.gdshaderinc"
// Small lively things drawn many at a time: butterflies, ants, seeds on the wind, tea leaves. Colour is the vertex's times its own.
// INSTANCE_CUSTOM: x how fast its wings or legs go, y where in the beat it is, z how much of it there is. UV2.x: what moves
// (1 a wing, 2 a leg), UV2.y: which way.
varying vec3 wp;
varying vec3 nn;
void vertex() {
	vec3 mid = MODEL_MATRIX[3].xyz;
	float beat = TIME * INSTANCE_CUSTOM.x + INSTANCE_CUSTOM.y;
	vec3 up = normalize(MODEL_MATRIX[1].xyz);
	vec3 fore = normalize(MODEL_MATRIX[2].xyz);
	vec3 off = VERTEX - mid;
	if (UV2.x > 0.5 && UV2.x < 1.5) {
		float a = (0.55 + 0.75 * sin(beat)) * UV2.y;
		vec3 side = cross(up, fore);
		float x = dot(off, side);
		off += -side * x + (side * cos(a) + up * sin(a * UV2.y)) * x;
	} else if (UV2.x > 1.5) {
		off += fore * sin(beat + UV2.y) * 0.10 * length(MODEL_MATRIX[1].xyz) * (1.0 - UV.y);
	}
	VERTEX = mid + off * INSTANCE_CUSTOM.z;
	wp = VERTEX;
	nn = NORMAL;
}
void fragment() {
	vec3 n = normalize(nn) * (FRONT_FACING ? 1.0 : -1.0);
	float s = sunlit(wp + to_sun * 0.05, 0.004);
	vec3 c = COLOR.rgb;
	ALBEDO = far_off(in_light(c, c * 0.8 * COLOR.a, n, s, 0.9), CAMERA_POSITION_WORLD, wp);
}
