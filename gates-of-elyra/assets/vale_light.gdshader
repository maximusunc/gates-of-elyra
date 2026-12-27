shader_type canvas_item;
render_mode unshaded;
// Anything painted that stands (or lies) in the Vale, lit: the picture as it is by day, and beside it how much its colour changes by evening
// (a quarter the size, square-rooted over 3; handed over as the picture's NORMAL_TEXTURE, so everything can share one material and still be
// drawn together). The Vale's own maps (assets/sprites/vale/light.png) say how much sun and lamplight reach the spot it stands on.
// Set by scripts/presentation/mechanics/worlds/vale.gd; painted by tools/vale_wood/.

uniform sampler2D light_map : filter_linear, repeat_disable;
uniform vec4 map_rect;            // x, y, width, height, world px
uniform float evening = 0.0;
uniform vec3 gold = vec3(1.0);
uniform float shaded = 0.0;       // how much the trees over it take the sun off it (0: it stands above them)
uniform bool flat_down = false;   // lies on the ground: lit where each part of it is, not where it stands
uniform float gone = 0.0;         // 0 to 1: overgrowth drawing back
varying vec2 spot;
varying vec4 tint;

float h(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	vec4 r = fract(sin(vec4(dot(i, vec2(127.1, 311.7)), dot(i + vec2(1, 0), vec2(127.1, 311.7)), dot(i + vec2(0, 1), vec2(127.1, 311.7)), dot(i + vec2(1), vec2(127.1, 311.7)))) * 43758.5);
	return mix(mix(r.x, r.y, f.x), mix(r.z, r.w, f.x), f.y);
}

void vertex() {
	spot = (MODEL_MATRIX * vec4(flat_down ? VERTEX : vec2(0.0), 0.0, 1.0)).xy;
	tint = COLOR;
}

void fragment() {
	vec4 px = texture(TEXTURE, UV);
	vec3 turn = texture(NORMAL_TEXTURE, UV).rgb;
	turn *= turn * 3.0;
	turn.b -= 0.42 * max(0.0, turn.b - turn.r) * smoothstep(0.25, 0.75, px.b);     // pale things don't go violet in the dusk
	vec2 l = texture(light_map, (spot - map_rect.xy) / map_rect.zw).rg;
	if (!flat_down) l.r = max(l.r, texture(light_map, (spot + vec2(-20.0, -7.0) - map_rect.xy) / map_rect.zw).r);     // (from beside it, toward the sun: its own shadow isn't on it)
	float lamp = l.g * l.g * 1.6 * (flat_down ? 1.0 : mix(0.75, UV.y * UV.y * 0.5, 1.0 - shaded));
	vec3 day = mix(vec3(1.0), mix(vec3(0.60, 0.68, 0.80), vec3(1.0), smoothstep(0.1, 0.8, l.r)), shaded);
	vec3 eve = turn + lamp * vec3(0.95, 0.66, 0.30);
	float a = px.a;
	if (gone > 0.0) {
		float n = h(UV * 9.0) * 0.6 + h(UV * 23.0) * 0.25 + length((UV - vec2(0.5, 0.62)) * vec2(1.3, 1.0)) * 0.75;
		a *= smoothstep(gone * 1.75 - 0.12, gone * 1.75, n);
	}
	COLOR = vec4(px.rgb * mix(day, eve, evening) * gold, a) * tint;
}
