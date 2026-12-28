shader_type canvas_item;
render_mode unshaded;
// Anything cut from paper that stands (or lies) in Lanternfold: its picture says how much light comes through it, and this says how
// much light there is. The one great lantern's light is gold beside it and plum far off (assets/sprites/paper/light.png, baked with
// the small lamps in it by tools/gen_lanternfold_paper.py), and it is read at the thing's foot, across its width, so the side nearer
// a lamp is the brighter one. One material serves everything, so it is all still drawn together.

uniform sampler2D light_map : filter_linear, repeat_disable;
uniform vec4 map_rect;            // x, y, width, height, world px
uniform float light_max = 1.4;
uniform bool flat_down = false;   // lies on the ground: lit where each part of it is
uniform float own = 0.0;          // a lamp: its bright paper has a light of its own behind it
varying vec2 spot;
varying vec4 tint;

void vertex() {
	vec2 at = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
	spot = vec2(at.x, flat_down ? at.y : (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).y);
	tint = COLOR;
}

void fragment() {
	vec4 px = texture(TEXTURE, UV);
	vec3 l = texture(light_map, (spot - map_rect.xy) / map_rect.zw).rgb * light_max;
	l = mix(l, vec3(1.12, 1.08, 1.0), own * smoothstep(0.42, 0.74, px.r * 0.6 + px.g * 0.4));
	COLOR = vec4(px.rgb * l, px.a) * tint;
}
