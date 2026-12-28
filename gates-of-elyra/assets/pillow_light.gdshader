shader_type canvas_item;
render_mode unshaded;
// Anything sewn that stands (or lies) in the pillow wood: its picture by moonlight, and beside it which way each bit of it faces (handed over
// as the picture's NORMAL_TEXTURE, so everything shares one material), with the lamps and the fire added. It rides up and down the duvet.
#include "res://assets/pillow_warm.gdshaderinc"
#include "res://assets/pillow_quilt.gdshaderinc"

uniform float own = 0.0;          // 1: painted with the fire's light on it already (the fire's own stones and rug): it only flickers
varying vec2 spot;
varying float high;
varying vec4 tint;

void vertex() {
	spot = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xy;
	vec2 here = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
	high = spot.y - here.y;
	spot.x = here.x;
	VERTEX.y -= quilt_up((MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xy) / length(MODEL_MATRIX[1].xy);
	tint = COLOR;
}

void fragment() {
	vec4 c = texture(TEXTURE, UV);
	if (own > 0.5) {
		COLOR = vec4(c.rgb * (0.80 + 0.20 * blaze), c.a) * tint;
	} else {
		vec3 n = texture(NORMAL_TEXTURE, UV).rgb * 2.0 - 1.0;
		COLOR = vec4(lit(c.rgb, warmth(spot, max(0.0, high) * 1.2, normalize(n + vec3(0.0, 0.0, 0.05)), 0.45)), c.a) * tint;
	}
}
