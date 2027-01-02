shader_type canvas_item;
render_mode unshaded;
// The land of a world painted in oils, in one quad: the strokes under the ones that move (oil_stroke). One square of brushwork repeats over it, and every dot
// of it knows the middle of the stroke it belongs to: so the whole stroke takes the one colour the land has THERE, and a small soft picture becomes paint.
// Rock is the same brushwork turned on its side. Gusts show the grass's pale side; people's shadows turn whole strokes blue.
#include "res://assets/oil_wind.gdshaderinc"
uniform sampler2D under : filter_linear_mipmap, repeat_enable;     // (to the stroke's middle x, y; tone; light)
varying vec2 at;

void vertex() {
	at = VERTEX;
}

void fragment() {
	vec4 t = texture(under, at / 512.0);
	vec4 here = land(at + (t.bg - 0.5) * vec2(9.0, 14.0));         // (an edge is as ragged as the strokes that end there)
	bool rock = here.a < 0.8;
	vec2 to = (t.rg - 0.5) * 64.0;
	if (rock) {
		t = texture(under, at.yx / 420.0 + 0.37);
		to = (t.gr - 0.5) * 52.0;
	}
	vec2 c = at + to;
	vec4 m = land(c);
	vec3 col = abs(m.a - here.a) < 0.15 ? m.rgb : here.rgb / max(smoothstep(0.0, 0.3, here.a), 0.3) * smoothstep(0.0, 0.3, here.a);
	float tone = t.b - 0.5;
	if (!rock)
		col *= GRASS;
	col += tone * (rock ? 0.38 : 0.44) * mix(vec3(0.55, 0.62, 0.9), vec3(1.15, 1.0, 0.55), step(0.0, tone));
	if (!rock) {
		float g = gust_at(c);
		col += g * 0.12 * (SUNNY - col * 0.55);
		float s = shaded(c) * smoothstep(0.30, 0.50, dot(m.rgb, vec3(0.3, 0.55, 0.15))) * 0.80;
		col = mix(col, SHADE, s);
	}
	COLOR = vec4(col * t.a * 2.0, smoothstep(0.22, 0.40, here.a));
}
