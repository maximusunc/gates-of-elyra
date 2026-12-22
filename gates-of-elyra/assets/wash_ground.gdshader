shader_type canvas_item;
render_mode unshaded;
// The floor of a WATERCOLOUR world (Ebbmere): sand, laid on white paper in transparent washes, each dried with a darker
// edge before the next. Warm ochre where it is high and dry; rose, then violet and slate where the sea has lain; green let
// into it on the dunes. Every tide leaves a ring where its edge dried: they follow the seabed's own levels. One quad over the
// whole world (WashGround), reading:
//   sheet   one seamless tile: R washes, G a second set, B the paper's tooth, A blooms and flicked pigment
//   soft    smooth noise in three sizes, for edges to wander by
//   seabed  how high the sand stands (TideField's own grid)
//   shade   the shade under the trees
// Presentation only.

uniform sampler2D sheet : repeat_enable, filter_linear;
uniform sampler2D soft : repeat_enable, filter_linear;
uniform sampler2D seabed : filter_linear, repeat_disable;
uniform sampler2D shade : filter_linear, repeat_disable;
uniform vec4 field_rect = vec4(0.0, 0.0, 1.0, 1.0);
uniform vec4 shade_rect = vec4(0.0, 0.0, 1.0, 1.0);
uniform vec3 paper = vec3(0.990, 0.976, 0.942);
uniform vec3 ochre = vec3(0.945, 0.800, 0.560);
uniform vec3 sienna = vec3(0.880, 0.640, 0.450);
uniform vec3 rose = vec3(0.920, 0.730, 0.690);
uniform vec3 violet = vec3(0.690, 0.650, 0.770);
uniform vec3 slate = vec3(0.560, 0.640, 0.740);
uniform vec3 green = vec3(0.640, 0.750, 0.480);

varying vec2 world;

void vertex() {
	world = VERTEX;
}

// the seabed, smoothed between its cells (a plain linear read shows them)
float bed(vec2 at) {
	vec2 n = vec2(textureSize(seabed, 0));
	vec2 p = (at - field_rect.xy) / field_rect.zw * n - 0.5;
	vec2 i = floor(p);
	vec2 f = p - i;
	vec2 w0 = (1.0 - f) * (1.0 - f) * (1.0 - f) / 6.0;
	vec2 w1 = (4.0 - 6.0 * f * f + 3.0 * f * f * f) / 6.0;
	vec2 w3 = f * f * f / 6.0;
	vec2 w2 = 1.0 - w0 - w1 - w3;
	vec2 g0 = w0 + w1;
	vec2 g1 = w2 + w3;
	vec2 h0 = (i - 0.5 + w1 / g0) / n;
	vec2 h1 = (i + 1.5 + w3 / g1) / n;
	return g0.y * (g0.x * texture(seabed, h0).r + g1.x * texture(seabed, vec2(h1.x, h0.y)).r)
		+ g1.y * (g0.x * texture(seabed, vec2(h0.x, h1.y)).r + g1.x * texture(seabed, h1).r);
}

// how steep the sand is, a world px: from the grid as it stands (a plain read is enough for a slope, and a quarter the cost)
float slope(vec2 at) {
	vec2 p = (at - field_rect.xy) / field_rect.zw;
	vec2 d = 8.0 / field_rect.zw;
	return length(vec2(texture(seabed, p + vec2(d.x, 0.0)).r - texture(seabed, p - vec2(d.x, 0.0)).r,
		texture(seabed, p + vec2(0.0, d.y)).r - texture(seabed, p - vec2(0.0, d.y)).r)) / 16.0;
}

void fragment() {
	vec4 s = texture(sheet, world / 560.0);
	vec4 far = texture(sheet, world.yx / 1510.0 + 0.37);           // the same tile, broad and turned, so it never repeats
	float tooth = texture(sheet, world / 300.0).b - 0.5;
	vec3 n1 = texture(soft, world / 640.0).rgb - 0.5;
	vec3 n2 = texture(soft, world.yx / 1730.0 + 0.2).rgb - 0.5;
	float bare = bed(world);
	float e = bare + n2.r * 0.10 + n1.r * 0.05 + n1.g * 0.02 + (far.r - 0.4) * 0.03;
	float low = smoothstep(0.80, 0.52, e);
	float lower = smoothstep(0.62, 0.36, e);
	float dune = smoothstep(0.84, 0.97, e);
	// pigment, in layers
	vec3 ink = vec3(0.0);
	ink -= log(ochre) * (0.34 + 0.95 * s.r) * (1.0 - 0.72 * lower) * (0.75 + 0.5 * far.g);
	ink -= log(sienna) * s.g * (0.30 + 0.75 * far.r) * (1.0 - 0.55 * lower);
	ink -= log(rose) * low * (0.18 + 0.85 * far.g) * (0.55 + 0.7 * s.r);
	ink -= log(violet) * (low * 0.42 * s.g + lower * (0.40 + 0.55 * far.r)) * (0.6 + 0.7 * s.r);
	ink -= log(slate) * lower * (0.18 + 0.75 * s.g);
	ink -= log(green) * dune * smoothstep(0.24, 0.52, far.g + 0.35 * (s.r - 0.4)) * (0.35 + 1.05 * s.r);
	// the rings: a thin dark line at each height the water stood a while, washing out below it
	float at = bare + n2.r * 0.16 + n1.r * 0.07 + n1.g * 0.030 + n1.b * 0.008;
	float up = (at - 0.33) / 0.135;
	float n = floor(up);
	float steep = slope(world);
	float d = (1.0 - fract(up)) * 0.135 / clamp(steep * 1.15 + 0.0002, 0.0005, 0.02);                               // world px under the ring
	float ring = (exp(-d * 0.60) * 0.42 + exp(-d * 0.07) * 0.24) * smoothstep(0.0, 0.7, d) * (0.4 + 0.6 * fract(sin(n * 12.99) * 437.5));
	ring *= smoothstep(0.42, 0.60, bare) * smoothstep(0.95, 0.80, bare) * smoothstep(0.30, 0.55, far.g + 0.5 * s.r);
	ink -= log(mix(sienna, violet, 0.55)) * ring;
	// blooms, flicks of the brush, the paper's tooth
	float bloom = min(s.a, 0.58) - 0.36;
	ink *= 1.0 + 1.1 * bloom + 0.42 * tooth;
	ink -= log(mix(sienna, violet, low)) * smoothstep(0.60, 0.92, s.a) * 0.7;
	float under = texture(shade, (world - shade_rect.xy) / shade_rect.zw).r;
	ink -= log(vec3(0.60, 0.62, 0.80)) * smoothstep(0.10, 0.42, under + 0.16 * (s.r - 0.4)) * (0.85 + 0.5 * tooth);
	COLOR = vec4(paper * exp(-ink * 0.92), 1.0);
}
