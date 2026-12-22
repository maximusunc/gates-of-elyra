shader_type canvas_item;
render_mode unshaded;
// The floor of a SCRATCHBOARD world (Underroot): a black board, and short tapered scratches running over it in slow
// waves, closer together where the light is stronger, so a light is drawn by the cutting itself. One quad over the
// whole world (ScratchGround), reading:
//   cuts   one seamless tile of scratches (R: how much of the texel is cut, G: the cut's rank, B: its brightness);
//          a cut shows only where the light beats its rank
//   tone   a coarse map of the cuts' colour (rgb) and how freely the floor is cut there (a: none under a wall)
//   pools  how far a point is from the nearest pool's edge, world px (under 0 in the water)
//   light  MistVeil's render of the light, the same one that then falls on everything (white until it's given)
// Water is left black, but for its bright edge, a few contour lines following the shore, and thin level glints that
// drift. Presentation only.

uniform sampler2D cuts : repeat_enable, filter_linear;
uniform sampler2D tone : filter_linear;
uniform sampler2D pools : filter_linear;
uniform sampler2D light : filter_linear, hint_default_white;
uniform vec4 map_rect = vec4(0.0, 0.0, 1.0, 1.0);     // the world rect tone and pools cover
uniform vec2 light_origin = vec2(0.0);
uniform vec2 light_size = vec2(1.0);
uniform float tile = 256.0;                            // world px the cuts' tile covers
uniform vec3 ink : source_color = vec3(0.035, 0.035, 0.05);
uniform vec3 water_cut : source_color = vec3(0.56, 0.78, 0.90);
uniform float amount = 1.0;                            // how densely the floor is cut
uniform float now = 0.0;

varying vec2 world;

void vertex() {
	world = VERTEX;
}

float wave(vec2 p) {
	return 0.5 + 0.5 * sin(p.x * 0.033 + sin(p.y * 0.039) * 2.2) * sin(p.y * 0.051 + sin(p.x * 0.021) * 2.0);
}

float hash(float n) {
	return fract(sin(n * 91.345) * 47453.55);
}

void fragment() {
	vec3 lit = texture(light, (world - light_origin) / light_size).rgb;
	float power = max(lit.r, max(lit.g, lit.b));
	vec2 at = (world - map_rect.xy) / map_rect.zw;
	vec4 t = texture(tone, at);
	float shore = texture(pools, at).r;
	vec3 col = ink;
	if (shore > 0.0) {
		// the scratches flow: the tile sheared up and down by a long slow wave
		vec2 q = world + vec2(0.0, 17.0 * cos(world.x * 0.018 + world.y * 0.011) + 5.0 * sin(world.x * 0.043 - world.y * 0.008));
		vec3 c = texture(cuts, q / tile).rgb;
		float keep = power * (0.16 + 0.74 * wave(world)) * t.a * amount * smoothstep(1.0, 9.0, shore);
		float on = c.r * smoothstep(-0.03, 0.03, keep - c.g);
		col = mix(ink, t.rgb * (0.55 + 0.5 * c.b), on);
	}
	// the water's edge, broken like a scratched line, and the contour lines inside it
	float a = world.x * 0.09 + world.y * 0.07;
	float gap = sin(a + sin(world.y * 0.11) * 2.0);
	float edge = (1.0 - smoothstep(0.35, 0.8, abs(shore - 0.4))) * smoothstep(-0.75, -0.55, gap);
	col = mix(col, water_cut * 1.1, edge * 0.9);
	if (shore < 0.0) {
		float depth = -shore;
		float ring = depth / 6.5 + 0.12 * sin(now * 0.5 + depth * 0.1);
		float n = floor(ring);
		float wob = sin(a * (1.0 + 0.25 * hash(n)) + n * 2.4 + now * 0.12);
		float line = 1.0 - smoothstep(0.25, 0.62, abs(fract(ring) - 0.5) * 6.5);
		col = mix(col, water_cut * (0.95 - 0.09 * n), line * smoothstep(0.05 + 0.13 * n, 0.25 + 0.13 * n, wob) * step(n, 5.0));
		vec3 g = texture(cuts, vec2(world.x * 0.7 + now * 1.3, world.y * 1.15) / tile + 0.37).rgb;
		col = mix(col, water_cut * 0.8, g.r * step(g.g, 0.10 * power + 0.02) * smoothstep(4.0, 12.0, depth));
	}
	COLOR = vec4(col, 1.0);
}
