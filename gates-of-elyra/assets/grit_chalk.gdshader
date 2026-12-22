shader_type canvas_item;
render_mode unshaded;
#include "res://assets/grit.gdshaderinc"
// Plain shapes drawn as chalk on the sandpaper (EchoRipples): the more see-through a colour is, the fewer grains it catches.

varying vec2 at_;

void vertex() {
	at_ = VERTEX;
}

void fragment() {
	float t = tooth(at_ + 9.0);
	COLOR = vec4(COLOR.rgb * (0.90 + 0.2 * t), smoothstep(-0.12, 0.12, COLOR.a - t));
}
