shader_type canvas_item;
render_mode unshaded, blend_premul_alpha;
// Plants in the glowing Nocthollow, many at once (GlowWood: one strip of ground's worth is one drawing). Each is a picture out of one sheet
// (tools/nightlight/pack.py: red, how it's made; green, its light; blue, how solid it is), in its own colour. It sways, and as somebody
// walks up it shuts, sinks and goes dark, and opens again behind them or once they're still. INSTANCE_CUSTOM.y: how much it does that. COLOR.a: half how bright it
// is; over 1, it has been touched and is ablaze by that much, whoever is about.
#include "res://assets/glow_light.gdshaderinc"

uniform vec4 cells[64];         // where each picture is in the sheet, 0..1
uniform sampler2D shapes : filter_linear, repeat_disable;       // which way each bit of it faces: right, up
varying vec3 own;               // its light
varying vec3 leaf;              // its colour by day
varying vec3 from_left;
varying vec3 from_right;
varying vec3 from_back;
varying vec3 from_front;
varying vec3 how;               // how white its light gets; how far up it we are; which way round it is

void vertex() {
	vec2 at = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xy;
	float up = 1.0 - UV.y;
	float push = 0.0;
	float shut = 0.0;
	float low = 0.0;                // (at somebody's feet, and just in front of them, it never quite rises, so they can be seen)
	if (by_somebody(at, 95.0)) {
		shut = fold_at(at, mind(at));
		for (int i = 0; i < count; i++) {
			vec2 d = at - dials[i].xy;
			push += sign(d.x) * exp(-(d.x * d.x + d.y * d.y * 2.0) / 420.0) * 5.0;
			vec2 f = (d - vec2(0.0, 12.0)) / (dials[i].w < 0.0 ? vec2(19.0, 16.0) : vec2(33.0, 27.0));
			low = max(low, smoothstep(1.3, 0.6, length(f)));
		}
	}
	float high = abs((MODEL_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).y);
	float sway = high * (0.030 * sin(TIME * 0.85 + at.x * 0.045 + at.y * 0.06) + 0.012 * sin(TIME * 1.9 + at.x * 0.10 + at.y * 0.13)) + push;
	VERTEX -= INSTANCE_CUSTOM.zw;                 // (its foot is where it stands)
	float ablaze = clamp(COLOR.a - 1.0, 0.0, 1.5);
	shut *= 1.0 - min(ablaze * 2.0, 1.0);
	low *= 1.0 - min(ablaze, 1.0);
	float does = INSTANCE_CUSTOM.y;
	VERTEX.x *= mix(1.0, 0.40, smoothstep(0.0, 0.6, shut) * does);                     // it closes, then sinks
	VERTEX.y *= mix(1.0, 0.34, max(smoothstep(0.2, 1.0, shut), low * 0.92) * does);
	VERTEX.x += up * up * sway * (1.0 - 0.7 * shut) * min(does * 3.0, 1.0) / max(length(MODEL_MATRIX[0].xy), 0.01);
	float level = mix(DIM, FULL, still_at(at)) * breath(at, TIME);
	vec3 c = COLOR.rgb;
	own = c * (min(COLOR.a, 1.0) * 2.0 * level * (1.0 - 0.93 * shut) + ablaze * 1.15);
	level = max(level, ablaze);
	leaf = vec3(0.12, 0.40, 0.44) * (1.0 - 0.6 * c) + c * 0.85;
	float near = level * 0.42;
	from_left = around(at + vec2(-30.0, 0.0)) * near;
	from_right = around(at + vec2(30.0, 0.0)) * near;
	from_back = around(at + vec2(0.0, -26.0)) * near;
	from_front = around(at + vec2(0.0, 24.0)) * near;
	how = vec3(0.09 * level * (1.0 - shut), up, sign(MODEL_MATRIX[0].x));
	vec4 cell = cells[int(INSTANCE_CUSTOM.x + 0.5)];
	UV = cell.xy + UV * cell.zw;
}

void fragment() {
	vec3 t = texture(TEXTURE, UV).rgb;
	vec2 n = (texture(shapes, UV).rg * 2.0 - 1.0) * vec2(how.z, 1.0);
	float g = t.g * t.g * 8.0;
	float deep = mix(0.10, 1.0, smoothstep(0.02, 0.62, how.y));          // (dark down where the leaves meet)
	vec3 light = own * g * (0.35 + 0.65 * deep) + vec3(how.x * max(g - 1.2, 0.0));
	light += leaf * t.r * t.r * falls_on(n, from_left, from_right, from_back, from_front, 1.0) * deep;
	COLOR = vec4(shown(light) * t.b + haze(light) * (1.0 - t.b), t.b);
}
