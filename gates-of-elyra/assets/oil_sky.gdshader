shader_type canvas_item;
render_mode unshaded;
// The cloud sea far below a painted island: the paint that stays put, under the strokes that stream (oil_stroke). It slides past slower than the land does.
#include "res://assets/oil_wind.gdshaderinc"
uniform sampler2D sky : filter_linear_mipmap, repeat_enable;
uniform vec2 slide = vec2(0.0);            // what to take off a place in the world to find it in the sky
varying vec2 at;

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

void fragment() {
	COLOR = vec4(aired(texture(sky, (at - slide) / vec2(1024.0, 576.0)).rgb), 1.0);
}
