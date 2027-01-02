shader_type canvas_item;
render_mode unshaded;
// The country far under a painted sky, where the clouds have parted over it (OilGround.part): a little lost in the air.
#include "res://assets/oil_wind.gdshaderinc"
uniform vec4 gap = vec4(0.0);              // its middle, how wide, how far open
varying vec2 at;

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

void fragment() {
	vec4 c = texture(TEXTURE, UV);
	float ragged = (c.r + c.g - c.b * 1.4) * gap.z * 0.10;         // (its rim ends at strokes, not in a ring)
	float k = gap.w * (1.0 - smoothstep(gap.z * 0.55, gap.z * 0.86, length(at - gap.xy) + ragged));
	COLOR = vec4(mix(c.rgb, vec3(0.80, 0.84, 0.98), 0.20), c.a * k);
}
