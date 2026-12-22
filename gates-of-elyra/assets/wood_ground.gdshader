shader_type canvas_item;
render_mode unshaded;
// The floor of a WOODBLOCK world (Drifthallow). Snow is paper that was never printed. Its drifts are the level lines of a
// broad, slow height (baked): each crest a cut edge, with one pale blue wiped away to nothing below it (bokashi), and here and
// there a carved line along it. Ice is one flat blue off a plank, so the wood's grain shows in it, deeper under its north
// bank, with cracks left as paper. One quad over the whole world (WoodGround), reading:
//   sheet  one seamless tile: R a slow noise, G the plank's grain, B cracks
//   drifts the snow's crests (woodart/drifthallow.py, drifts)
//   tone   a coarse map: the shade's blue (rgb) and the trees' shadows (a)
//   pools  how far a point is from the nearest pool's edge, world px (under 0 on the ice)
// Presentation only.

uniform sampler2D sheet : repeat_enable, filter_linear;
uniform sampler2D tone : filter_linear;
uniform sampler2D pools : filter_linear;
uniform vec4 map_rect = vec4(0.0, 0.0, 1.0, 1.0);
uniform float tile = 512.0;
uniform vec3 paper = vec3(0.958, 0.946, 0.912);
uniform vec3 key = vec3(0.085, 0.125, 0.225);
uniform vec3 water = vec3(0.50, 0.65, 0.76);
uniform sampler2D drifts : repeat_enable, filter_linear;
uniform float drift_tile = 1024.0;

varying vec2 world;

void vertex() {
	world = VERTEX;
}

void fragment() {
	vec2 at = (world - map_rect.xy) / map_rect.zw;
	vec4 t = texture(tone, at);
	vec3 s = texture(sheet, world / tile).rgb;
	float grain = s.g;
	float shore = texture(pools, at).r + (texture(sheet, world / 190.0).r - 0.5) * 7.0;
	vec3 col = paper;

	// the drifts
	vec3 dr = texture(drifts, world / drift_tile).rgb;
	float from = (dr.r - 0.5) * 24.0;                              // px below the crest (under 0: above it)
	float fine = length(vec2(dFdx(world.x), dFdy(world.y))) * 0.5;
	float ink = dr.g * smoothstep(-fine, fine, from) * (0.80 + 0.34 * grain);
	// a tree's shadow: a flat shape with a cut edge
	float shadow = smoothstep(0.48, 0.54, t.a) * (0.58 + 0.34 * grain);
	ink = max(ink, shadow);
	col = mix(col, t.rgb, clamp(ink, 0.0, 1.0));
	// a carved line along some of the crests, thick and thin
	float w = 0.62 * dr.b;
	float line = (1.0 - smoothstep(w - fine * 0.5, w + fine, abs(from))) * smoothstep(0.15, 0.4, dr.b);
	col = mix(col, mix(key, t.rgb, 0.40), line * 0.85);

	if (shore < 16.0) {
		if (shore < 0.0) {
			float depth = -shore;
			// deeper under the north bank, and wiped lighter out to the middle
			float north = texture(pools, at - vec2(0.0, 26.0) / map_rect.zw).r;
			float bank = smoothstep(-24.0, 6.0, north);
			float full = clamp(0.50 + 0.50 * exp(-depth / 46.0) , 0.0, 1.0);
			vec3 ice = mix(paper, water, full * (0.60 + 0.52 * grain));
			ice = mix(ice, water * vec3(0.50, 0.60, 0.72), clamp(bank * (0.66 + 0.40 * grain), 0.0, 1.0) * 0.72);
			float shelf = texture(pools, at - vec2(0.0, 7.0) / map_rect.zw).r + (texture(sheet, world / 190.0).r - 0.5) * 7.0;
			ice = mix(ice, key * 1.6 + vec3(0.02, 0.06, 0.12), smoothstep(-0.6, 0.6, shelf) * 0.86);          // the bank's own thickness, in shadow
			float crack = smoothstep(0.52, 0.66, s.b) * smoothstep(6.0, 22.0, depth);
			ice = mix(ice, paper, crack * 0.9);
			float under = smoothstep(0.52, 0.66, texture(sheet, (world - vec2(1.4, 1.6)) / tile).b) * smoothstep(6.0, 22.0, depth) * (1.0 - crack);
			ice = mix(ice, water * vec3(0.46, 0.58, 0.72), under * 0.55);
			col = ice;
		} else {
			col = mix(col, paper, smoothstep(10.0, 3.0, shore));       // a lip of clean snow
		}
		float thick = mix(0.55, 1.25, texture(sheet, world / 330.0).r);
		float edge = 1.0 - smoothstep(thick * 0.5 - 0.1, thick * 0.5 + 0.35, abs(shore));
		col = mix(col, key, edge * 0.94);
	}
	COLOR = vec4(col * (1.0 + (texture(sheet, world / 97.0).g - 0.5) * 0.018), 1.0);
}
