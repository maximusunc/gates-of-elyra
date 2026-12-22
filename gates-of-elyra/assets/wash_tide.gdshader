shader_type canvas_item;
render_mode unshaded;
// EBBMERE's tide in WATERCOLOUR: the sea is wet paint moving over the finished drawing. It is thin and clear at its edge,
// where a line of bare paper is the foam and the pigment gathers just behind it; it deepens through turquoise to
// ultramarine as the sand drops away. Behind the retreating edge the sand is still wet: the sky runs into it, blue and rose.
// Where the water is comes from the same seabed and level as ever (TideField), so what you see is what you wade.
//   sheet  the floor's own tile (WashGround): R, G washes, B the paper's tooth, A blooms
// The paint drifts; the paper under it does not. One quad, no render target.

uniform sampler2D sheet : repeat_enable, filter_linear;
uniform sampler2D soft : repeat_enable, filter_linear;      // smooth noise in three sizes, for the edge to wander by
uniform sampler2D seabed : filter_linear, repeat_disable;
uniform vec4 field_rect;
uniform float level = 0.5;
uniform float deep_elev = 0.26;
uniform float time = 0.0;
uniform vec3 paper = vec3(0.990, 0.976, 0.942);
uniform vec3 deep_col : source_color = vec3(0.14, 0.34, 0.58);
uniform vec3 shallow_col : source_color = vec3(0.42, 0.83, 0.85);
uniform vec3 mid_col : source_color = vec3(0.24, 0.62, 0.76);
uniform vec3 sky_col : source_color = vec3(0.62, 0.78, 0.92);
uniform vec3 blush_col : source_color = vec3(0.95, 0.74, 0.70);
uniform vec3 wet_col : source_color = vec3(0.52, 0.47, 0.56);
uniform vec3 foam_col : source_color = vec3(1.0, 0.995, 0.975);
uniform float wet_band = 0.10;

varying vec2 world;

void vertex() {
	world = VERTEX;
}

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
	float tooth = texture(sheet, world / 300.0).b - 0.5;
	vec4 a = texture(sheet, (world + vec2(time * 2.2, 14.0 * sin(time * 0.11))) / 620.0);
	vec4 b = texture(sheet, (world.yx + vec2(-time * 1.6, time * 1.1)) / 910.0 + 0.4);
	vec4 still = texture(sheet, world / 560.0);
	vec3 n1 = texture(soft, world / 460.0).rgb - 0.5;
	vec3 n2 = texture(soft, (world + vec2(time * 3.0, -time * 1.7)) / 330.0).rgb - 0.5;
	float e = bed(world);
	// THE WATERLINE IS WHERE THE WATER IS: level against seabed, exactly what TideField tells everyone who wades, builds or
	// leaves prints. The sand is nearly flat, so a hair of noise in the height would move the edge by tens of px: whatever
	// makes the edge look painted is measured in px along the sand instead, and stays within about 3 (tests/check_waterline.gd).
	float depth = level - e;
	float steep = 0.02;
	if (abs(depth) < 0.30) {
		steep = slope(world);
	}
	steep = clamp(steep, 0.00012, 0.02);
	float px = depth / steep + n1.b * 4.0 + n1.g * 2.0 + 0.8 * sin(world.x * 0.045 + time * 0.5 + sin(world.y * 0.03) * 2.0);   // world px in from the edge
	vec4 col = vec4(0.0);
	if (px > 0.0) {
		float runs = a.r * 0.6 + b.g * 0.5;                          // where the paint has pooled just now
		float k = clamp(smoothstep(0.0, 0.42, depth) + (runs - 0.38) * 0.26, 0.0, 1.0);
		vec3 c = mix(shallow_col, mid_col, smoothstep(0.05, 0.42, k));
		c = mix(c, deep_col, smoothstep(0.42, 1.0, k));
		c = mix(c, mix(sky_col, vec3(0.62, 0.60, 0.84), b.r), 0.34 * smoothstep(0.38, 0.62, b.r) * smoothstep(0.1, 0.4, k));
		float pig = 0.62 + 0.75 * runs + 0.50 * tooth + 0.9 * (min(a.a, 0.58) - 0.36);
		c = paper * exp(log(clamp(c, 0.03, 0.98)) * clamp(pig, 0.2, 1.7));
		// light on the water: slivers of paper kept dry
		float y = world.y + 5.0 * sin(world.x * 0.021 + time * 0.23) + 16.0 * n2.r;
		float row = floor(y / 17.0);
		float h = fract(sin(row * 91.3) * 4745.5);
		float run = sin(world.x * (0.022 + 0.018 * h) + h * 40.0 + time * (0.16 + 0.12 * h));
		float dry = (1.0 - smoothstep(0.35, 1.0, abs(fract(y / 17.0) - 0.5) * 17.0 / (0.25 + 1.5 * smoothstep(0.80, 1.0, run)))) * smoothstep(0.80, 0.97, run);
		c = mix(c, foam_col, dry * 0.80 * smoothstep(10.0, 26.0, px));
		// its edge: bare paper, then the pigment gathered in a line behind it
		float w = 2.4 + 5.0 * n2.g + 0.9 * sin(world.x * 0.09 + time * 0.6);
		float gather = exp(-max(px - w, 0.0) * 0.38);
		c = mix(c, c * mix(mid_col, vec3(0.75), 0.25), gather * 0.80);
		float al = mix(0.66, 0.97, smoothstep(0.0, 0.16, depth));
		al = max(al, gather * 0.75);
		float foam = 1.0 - smoothstep(w - 0.7, w + 0.5, px);
		float foam2 = smoothstep(1.3, 0.3, abs(px - w - 11.0 - 26.0 * n2.r)) * smoothstep(0.02, 0.14, n2.g + n1.r * 0.4) * smoothstep(34.0, 20.0, px) * smoothstep(0.14, 0.09, depth);
		c = mix(c, foam_col, max(foam * 0.96, foam2 * 0.75));
		al = max(al, max(foam * 0.94, foam2 * 0.8));
		col = vec4(c, al * mix(0.55, 1.0, smoothstep(0.0, 0.6, px)));
	} else {
		float w = smoothstep(-wet_band, 0.0, depth);
		float shine = smoothstep(0.30, 0.62, still.r * 0.5 + b.r * 0.35 + 0.35 * w);
		vec3 sky = mix(sky_col, blush_col, smoothstep(0.25, 0.60, still.g + 0.25 * b.g));
		vec3 c = mix(wet_col, sky, 0.20 + 0.50 * shine);
		c *= 1.0 - 0.16 * tooth;
		col = vec4(c, w * (0.44 + 0.12 * shine));
		// the water's own dark edge soaking into the sand just ahead of it
		float ahead = exp(px * 0.45);
		col = vec4(mix(col.rgb, wet_col, ahead * 0.5), max(col.a, ahead * 0.55));
	}
	COLOR = col;
}
