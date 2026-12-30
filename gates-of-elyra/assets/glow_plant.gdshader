shader_type canvas_item;
render_mode unshaded, blend_premul_alpha;
// Plants in the glowing Nocthollow, many at once (GlowWood: one strip of ground's worth is one drawing). Each is a picture out of one sheet
// (tools/nightlight/pack.py: red, how it's made; green, its light; blue, how solid it is), in its own colour. It sways, leans away from whoever
// brushes past, and brightens where they do.
#include "res://assets/glow_light.gdshaderinc"

uniform vec4 cells[64];         // where each picture is in the sheet, 0..1
varying vec3 own;               // its light
varying vec3 made;              // its leaves, in what light falls on them
varying float white;

void vertex() {
	vec2 at = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xy;
	float up = 1.0 - UV.y;
	float push = 0.0;
	float touched = 0.0;
	if (at.x > about.x - 90.0 && at.y > about.y - 90.0 && at.x < about.z + 90.0 && at.y < about.w + 90.0) {
		for (int i = 0; i < count; i++) {
			touched = max(touched, along(at, dials[i].xy, trail[i].zw, 40.0));
			vec2 d = at - dials[i].xy;
			push += sign(d.x) * exp(-(d.x * d.x + d.y * d.y * 2.0) / 420.0) * 5.0;
		}
	}
	float high = abs((MODEL_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).y);
	float sway = high * (0.030 * sin(TIME * 0.85 + at.x * 0.045 + at.y * 0.06) + 0.012 * sin(TIME * 1.9 + at.x * 0.10 + at.y * 0.13)) + push;
	VERTEX -= INSTANCE_CUSTOM.zw;                 // (its foot is where it stands)
	VERTEX.x += up * up * sway * INSTANCE_CUSTOM.y / max(length(MODEL_MATRIX[0].xy), 0.01);
	float level = mix(DIM, FULL, still_at(at)) * breath(at, TIME);
	vec3 c = COLOR.rgb;
	own = c * COLOR.a * 2.0 * level * (1.0 + 1.1 * touched) * 0.88;
	white = 0.16 * level;
	vec3 leaf = vec3(0.035, 0.10, 0.12) * (1.0 - 0.4 * c) + c * 0.05;
	made = leaf / dot(leaf, vec3(0.3333)) * (vec3(0.026, 0.042, 0.10) + around(at) * level * 0.45);
	vec4 cell = cells[int(INSTANCE_CUSTOM.x + 0.5)];
	UV = cell.xy + UV * cell.zw;
}

void fragment() {
	vec3 t = texture(TEXTURE, UV).rgb;
	float g = t.g * t.g * 8.0;
	vec3 light = own * g + vec3(white * max(g - 1.2, 0.0));
	COLOR = vec4(shown(made * t.r * t.r * 0.35 + light) * t.b + haze(light) * (1.0 - t.b), t.b);
}
