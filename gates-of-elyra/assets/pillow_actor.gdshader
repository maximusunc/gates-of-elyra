shader_type canvas_item;
render_mode unshaded;
// A person or an animal in the pillow wood, from a sheet with two halves: how they look by moonlight above, which way each bit of them faces
// below (PlayerStudio's "pillow", tools/softwood/pals_pack.py). Anything else their node draws goes on as it is.
#include "res://assets/pillow_warm.gdshaderinc"

const float SHEET = 500.0;        // only a sheet is this tall
varying vec2 spot;
varying float high;
varying vec4 tint;

void vertex() {
	vec4 o = MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0);
	high = o.y - (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).y;
	spot = o.xy;
	tint = COLOR;
}

void fragment() {
	vec4 c = texture(TEXTURE, UV);
	if (TEXTURE_PIXEL_SIZE.y * SHEET < 1.0) {
		vec2 e = clamp((texture(TEXTURE, UV + vec2(0.0, 0.5)).rg / max(c.a, 0.05) - 0.3) / 0.7, 0.0, 1.0) * 2.0 - 1.0;
		e.x *= dFdx(UV.x) < 0.0 ? -1.0 : 1.0;              // (a left-facing one is the right-facing one, mirrored)
		vec3 n = vec3(e, sqrt(max(0.05, 1.0 - dot(e, e))));
		c.rgb = lit(c.rgb * 1.16 * mix(0.80, 1.0, smoothstep(-1.0, 12.0, high)), warmth(spot, high * 1.2, n, 0.45));
	}
	COLOR = c * tint;
}
