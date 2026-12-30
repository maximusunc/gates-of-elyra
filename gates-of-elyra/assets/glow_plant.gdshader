shader_type canvas_item;
render_mode unshaded, blend_premul_alpha;
// Plants in the glowing Nocthollow, many at once (GlowWood: one strip of ground's worth is one drawing). Each is a picture out of one sheet
// (tools/nightlight/pack.py: red, how it's made; green, its light; blue, how solid it is), in its own colour. It sways, and as somebody
// walks up it shuts, sinks and goes dark, and opens again behind them or once they're still. INSTANCE_CUSTOM.y: how much it does that.
#include "res://assets/glow_light.gdshaderinc"

uniform vec4 cells[64];         // where each picture is in the sheet, 0..1
varying vec3 own;               // its light
varying vec3 made;              // its leaves, in what light falls on them
varying float white;

void vertex() {
	vec2 at = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xy;
	float up = 1.0 - UV.y;
	float push = 0.0;
	float shut = 0.0;
	float low = 0.0;                // (right at somebody's feet it never quite rises, so they can be seen)
	if (by_somebody(at, 95.0)) {
		shut = fold_at(at, mind(at));
		for (int i = 0; i < count; i++) {
			vec2 d = at - dials[i].xy;
			push += sign(d.x) * exp(-(d.x * d.x + d.y * d.y * 2.0) / 420.0) * 5.0;
			low = max(low, exp(-(d.x * d.x + d.y * d.y * 2.5) / 620.0));
		}
	}
	float high = abs((MODEL_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).y);
	float sway = high * (0.030 * sin(TIME * 0.85 + at.x * 0.045 + at.y * 0.06) + 0.012 * sin(TIME * 1.9 + at.x * 0.10 + at.y * 0.13)) + push;
	VERTEX -= INSTANCE_CUSTOM.zw;                 // (its foot is where it stands)
	float does = INSTANCE_CUSTOM.y;
	VERTEX.x *= mix(1.0, 0.40, smoothstep(0.0, 0.6, shut) * does);                     // it closes, then sinks
	VERTEX.y *= mix(1.0, 0.34, max(smoothstep(0.2, 1.0, shut), low * 0.75) * does);
	VERTEX.x += up * up * sway * (1.0 - 0.7 * shut) * min(does * 3.0, 1.0) / max(length(MODEL_MATRIX[0].xy), 0.01);
	float level = mix(DIM, FULL, still_at(at)) * breath(at, TIME);
	vec3 c = COLOR.rgb;
	own = c * COLOR.a * 2.0 * level * (1.0 - 0.93 * shut) * 0.88;
	white = 0.16 * level * (1.0 - shut);
	vec3 leaf = vec3(0.035, 0.10, 0.12) * (1.0 - 0.4 * c) + c * 0.05;
	made = leaf / dot(leaf, vec3(0.3333)) * (vec3(0.017, 0.029, 0.072) + around(at) * level * 0.45);
	vec4 cell = cells[int(INSTANCE_CUSTOM.x + 0.5)];
	UV = cell.xy + UV * cell.zw;
}

void fragment() {
	vec3 t = texture(TEXTURE, UV).rgb;
	float g = t.g * t.g * 8.0;
	vec3 light = own * g + vec3(white * max(g - 1.2, 0.0));
	COLOR = vec4(shown(made * t.r * t.r * 0.35 + light) * t.b + haze(light) * (1.0 - t.b), t.b);
}
