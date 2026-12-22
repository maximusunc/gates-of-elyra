shader_type canvas_item;
render_mode unshaded;
// The floor of an INK WASH world (Steamhollow): bare paper, a few pale washes that dried with a darker rim, flicks of
// grass where the ground is drawn freely, and hot water as one wet wash gathered dark along its bank and running out to
// almost nothing in the middle. One quad over the whole world (InkGround), reading:
//   sheet  one seamless tile: R the washes, G ink marks by rank, B the paper's grain
//   tone   a coarse map: the washes' colour (rgb) and how freely the ground is drawn there (a)
//   pools  how far a point is from the nearest pool's edge, world px (under 0 in the water)
// Presentation only.

uniform sampler2D sheet : repeat_enable, filter_linear;
uniform sampler2D tone : filter_linear;
uniform sampler2D pools : filter_linear;
uniform vec4 map_rect = vec4(0.0, 0.0, 1.0, 1.0);
uniform float tile = 384.0;
uniform vec3 paper = vec3(0.957, 0.938, 0.890);
uniform vec3 ink = vec3(0.17, 0.21, 0.21);
uniform vec3 water : source_color = vec3(0.36, 0.66, 0.68);
uniform float now = 0.0;

varying vec2 world;

void vertex() {
	world = VERTEX;
}

void fragment() {
	vec2 at = (world - map_rect.xy) / map_rect.zw;
	vec4 t = texture(tone, at);
	vec3 s = texture(sheet, world / tile).rgb;
	// a second, larger read of the washes keeps the tile from showing
	float broad = texture(sheet, world.yx / (tile * 2.7) + 0.31).r;
	float grain = s.b - 0.5;
	float shore = texture(pools, at).r + (s.r - 0.3) * 1.6 + grain * 0.7;
	float free = t.a * smoothstep(0.16, 0.62, broad + 0.12);
	vec3 col = paper * mix(vec3(1.0), t.rgb, clamp(s.r * (0.35 + 0.95 * broad) * (0.35 + 0.65 * t.a) * (0.85 + grain * 0.9), 0.0, 1.0));
	float mark = smoothstep(0.02, 0.10, s.g - (1.0 - free) * 0.92);
	col = mix(col, ink + 0.25 * t.rgb, mark * 0.62 * smoothstep(3.0, 9.0, shore));
	if (shore < 14.0) {
		// a damp bank, then the brush line round the pool: thick and thin, lifting off here and there
		float a = world.x * 0.045 + world.y * 0.031;
		float press = 0.5 + 0.5 * sin(a + 2.2 * sin(world.y * 0.034 - world.x * 0.021));
		float bank = smoothstep(14.0, 1.0, shore) * step(0.0, shore);
		col *= mix(vec3(1.0), vec3(0.72, 0.74, 0.74), bank * bank * 0.55);
		if (shore < 0.0) {
			float depth = -shore;
			float pool = exp(-depth / 7.0) * 0.95 + exp(-depth / 30.0) * 0.42 + 0.10;
			pool *= 0.72 + 0.5 * broad + grain * 0.7;
			vec3 wet = paper * exp(log(water) * pool);
			// a ripple or two, drawn with the tip of the brush and drifting
			float y = world.y + 2.4 * sin(world.x * 0.05 + now * 0.35);
			float n = floor(y / 11.0);
			float h = fract(sin(n * 91.3) * 4745.5);
			float run = sin(world.x * (0.035 + 0.02 * h) + h * 40.0 + now * (0.10 + 0.12 * h));
			float line = 1.0 - smoothstep(0.3, 1.0, abs(fract(y / 11.0) - 0.5) * 11.0 / (0.35 + 0.9 * smoothstep(0.35, 1.0, run)));
			wet = mix(wet, water * 0.72, line * smoothstep(0.42, 0.75, run) * smoothstep(5.0, 13.0, depth) * 0.75);
			col = wet;
		}
		float w = mix(0.5, 1.9, press);
		float edge = 1.0 - smoothstep(w * 0.5, w * 0.5 + 0.7, abs(shore + 0.4));
		col = mix(col, ink * 0.9, edge * mix(0.45, 0.92, press) * smoothstep(-0.45, 0.10, grain * 1.6 + press - 0.30));
	}
	col *= 1.0 + grain * 0.055;
	COLOR = vec4(col, 1.0);
}
