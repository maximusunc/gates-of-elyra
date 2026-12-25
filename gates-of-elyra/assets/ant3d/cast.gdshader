shader_type spatial;
render_mode unshaded, cull_back;
#include "res://assets/ant3d/cast.gdshaderinc"

void fragment() {
	ALBEDO = as_depth(-VERTEX.z / DEEP);
}
