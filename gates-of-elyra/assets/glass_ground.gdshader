shader_type canvas_item;
render_mode unshaded;
// The floor of a GLASS-PAINTED world (Stillglass). Turf is smooth enamel, pooled light and dark, with what grows on it painted
// over. The lake is not painted at all: it is silver leaf laid behind the glass, in squares, creased where it was handled, so
// it answers the light. Each square catches it at its own angle, and as you walk they brighten and dim in turn. In it lies
// the far bank's dark, then a band of rose and gold, then plain bright silver. One quad over the whole world (GlassGround):
//   sheet   one seamless tile, R a broad noise, G a finer one, B the leaf's creases, A how each square lies
//   meadow  one seamless tile of tufts and flowers (alpha: where)
//   tone    a coarse map: the region's tint (rgb), the shade under trees (a)
//   pools   how far a point is from the lake's edge, world px (under 0 in the water)
// Presentation only.

uniform sampler2D sheet : repeat_enable, filter_linear;
uniform sampler2D meadow : repeat_enable, filter_linear;
uniform sampler2D tone : filter_linear;
uniform sampler2D pools : filter_linear;
uniform vec4 map_rect = vec4(0.0, 0.0, 1.0, 1.0);
uniform float tile = 768.0;
uniform float meadow_tile = 512.0;
uniform vec3 line = vec3(0.055, 0.135, 0.175);
uniform vec3 turf_deep = vec3(0.190, 0.480, 0.455);
uniform vec3 turf = vec3(0.340, 0.620, 0.520);
uniform vec3 turf_light = vec3(0.640, 0.810, 0.600);
uniform vec3 sand = vec3(0.930, 0.830, 0.610);
uniform vec3 silver = vec3(0.665, 0.845, 0.900);
uniform vec3 glow = vec3(1.000, 0.880, 0.720);
uniform vec3 deep = vec3(0.170, 0.420, 0.470);
uniform vec3 gold = vec3(0.960, 0.800, 0.450);

varying vec2 world;

void vertex() {
	world = VERTEX;
}

float shore_at(vec2 at, float wave) {
	return texture(pools, at).r + wave;
}

void fragment() {
	vec2 at = (world - map_rect.xy) / map_rect.zw;
	vec4 s = texture(sheet, world / tile);
	float wave = (texture(sheet, world / 420.0).r - 0.5) * 1.6;
	float shore = shore_at(at, wave);
	vec3 col;
	if (shore > -1.5) {
		vec4 t = texture(tone, at);
		float f = clamp(0.5 + (s.r - 0.5) * 2.3 + (s.g - 0.5) * 0.7, 0.0, 1.0);
		col = f < 0.5 ? mix(turf_deep, turf, smoothstep(0.0, 1.0, f * 2.0)) : mix(turf, turf_light, smoothstep(0.0, 1.0, f * 2.0 - 1.0));
		col *= t.rgb;
		float beach = smoothstep(26.0, 5.0, shore + (s.g - 0.5) * 22.0);
		col = mix(col, sand * mix(0.88, 1.04, s.r), beach * 0.86);
		col = mix(col, turf_deep * vec3(0.55, 0.62, 0.80), t.a * 0.72);
		vec4 grown = texture(meadow, world / meadow_tile);
		col = mix(col, grown.rgb, grown.a * (1.0 - beach) * (1.0 - 0.35 * t.a));
	}
	if (shore < 1.5) {
		float depth = -shore;
		// what the leaf gives back: the bank over it, then the low warm sky, then the high pale one; drawn out downward, as
		// still water does it
		float drawn = texture(sheet, vec2(world.x / 520.0, world.y / 3900.0)).g - 0.5 + 0.6 * (texture(sheet, vec2(world.x / 170.0 + 0.3, world.y / 2600.0)).g - 0.5);
		float near = shore_at(at - vec2(0.0, 24.0 + 46.0 * drawn) / map_rect.zw, wave);
		float mid = shore_at(at - vec2(0.0, 84.0 + 90.0 * drawn) / map_rect.zw, wave);
		float bank = smoothstep(-34.0, 16.0, near);
		float warm = smoothstep(-60.0, 30.0, mid);
		vec3 w = mix(silver, silver * vec3(0.80, 0.90, 0.97), smoothstep(110.0, 340.0, depth) * 0.75);
		w = mix(w, glow, warm * 0.74);
		w = mix(w, deep, bank * 0.80);
		w *= 1.0 + drawn * 0.10;
		// the squares: each its own tilt, catching a light that stays where the glass is while you walk
		float catching = cos((SCREEN_UV.x * 0.9 + SCREEN_UV.y * 0.7) * 5.0 + s.a * 9.0);
		w *= 0.975 + 0.05 * s.a;
		w = mix(w, vec3(1.0, 1.0, 0.985), smoothstep(0.45, 1.0, catching) * 0.24 * (1.0 - bank * 0.8));
		w = mix(w, vec3(1.0), s.b * 0.14 * (1.0 - bank * 0.6));
		// a few long still gleams
		float gleam = smoothstep(0.66, 0.80, texture(sheet, vec2(world.x / 1500.0, world.y / 210.0)).g) * smoothstep(8.0, 60.0, depth);
		w = mix(w, vec3(1.0), gleam * 0.22);
		w = mix(w, deep * 0.8, smoothstep(3.6, 1.2, depth) * 0.55);
		// a thread of gold just inside the line
		float thread = 1.0 - smoothstep(0.35, 0.75, abs(depth - 2.6));
		w = mix(w, gold, thread * 0.85);
		col = shore < 0.0 ? w : col;
	}
	float edge = 1.0 - smoothstep(0.40, 0.85, abs(shore) - 0.25 * s.g);
	col = mix(col, line, edge * 0.94);
	COLOR = vec4(col, 1.0);
}
