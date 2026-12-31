shader_type canvas_item;
render_mode unshaded, blend_add;
// The air round Lanternfold's great lantern: a glow, and the beams that come out through what is cut in its drum, turning with it.
#include "res://assets/paper_lamp.gdshaderinc"
uniform float strength = 1.0;
varying vec2 v;

void vertex() {
	v = VERTEX;
}

void fragment() {
	float d = length(v);
	float turn = atan(v.x, -v.y) / 6.2831853 + TIME * TURN;
	float beam = 0.0;
	for (int i = 0; i < 5; i++) {
		beam += textureLod(drum, vec2(turn * ROUND, 0.10 + float(i) * 0.2), 2.0).r;
	}
	beam = smoothstep(0.4, 2.6, beam);
	float glow = exp(-d / 60.0) * 0.26 + exp(-d / 220.0) * 0.06;
	glow += beam * 0.13 * exp(-d / 230.0) * smoothstep(20.0, 80.0, d);
	COLOR = vec4(vec3(1.0, 0.70, 0.34) * glow * smoothstep(620.0, 380.0, d) * strength, 1.0);
}
