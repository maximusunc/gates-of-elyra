shader_type spatial;
render_mode unshaded, cull_disabled, world_vertex_coords;
#include "res://assets/ant3d/cast.gdshaderinc"
// (it leans as plant.gdshader does)

void vertex() {
	vec3 foot = MODEL_MATRIX[3].xyz;
	float high = VERTEX.y;
	float give = min(pow(max(high, 0.0) * 0.25, 1.6), 2.2);
	float t = TIME;
	VERTEX.x += give * (0.16 * sin(t * 0.9 + foot.x * 0.35 + high * 0.35) + 0.04 * sin(t * 2.7 + foot.z * 2.0 + high));
	VERTEX.z += give * 0.09 * sin(t * 1.1 + foot.x * 0.7 + foot.z * 0.4);
}

void fragment() {
	ALBEDO = as_depth(-VERTEX.z / DEEP);
}
