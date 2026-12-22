shader_type canvas_item;
// STILLGLASS: the lake's own night (docs/worlds/stillglass.md). One quad over the lake's bounding box, drawn above the
// water and under every reflection, clipped to the water by the ground's own map of the shore, so its edge is as clean as the painted one.
// While `level` is above 0 the water holds a night sky that the real sky does not have: deepening blue (paler near the
// north bank, where the reflected horizon would be), stars laid in silver and gold leaf that twinkle and sway, and a
// moon with a path of light under it. Used for a KEPT NIGHT (the whole lake, faintly, for everyone, one day in
// a few) and at the LOOKING STONE (fully, only on your screen). The node is hidden at level 0, so it costs nothing then.

uniform sampler2D shore : filter_linear, repeat_disable;     // how far from the lake's edge, world px, under 0 in the water (GlassGround)
uniform vec4 shore_rect = vec4(0.0, 0.0, 1.0, 1.0);
uniform vec2 mask_origin = vec2(0.0);
uniform vec2 mask_size = vec2(1.0);
uniform float level = 0.0;
uniform vec4 deep : source_color = vec4(0.06, 0.09, 0.20, 1.0);
uniform vec4 high : source_color = vec4(0.16, 0.22, 0.40, 1.0);
uniform vec4 star : source_color = vec4(0.94, 0.96, 1.0, 1.0);
uniform float density = 0.022;
uniform vec2 moon_pos = vec2(0.0);
uniform float moon_r = 13.0;

varying highp vec2 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float vn(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

void fragment() {
	// a few px in from the bank, so the painted edge and its gold thread stay as they are
	float m = 1.0 - smoothstep(-4.4, -3.2, texture(shore, (wpos - shore_rect.xy) / shore_rect.zw).r);
	if (m <= 0.001) {
		discard;
	}
	// the water's slow sway
	float wob = sin(wpos.y * 0.11 + TIME * 0.9) * 0.6 + sin(wpos.y * 0.31 - TIME * 1.3) * 0.25;
	vec2 p = wpos + vec2(wob, 0.0);
	float g = clamp((wpos.y - mask_origin.y) / mask_size.y, 0.0, 1.0);
	vec3 col = mix(high.rgb, deep.rgb, smoothstep(0.05, 0.75, g));
	col += high.rgb * 0.30 * (vn(p * vec2(0.012, 0.004)) - 0.5);       // poured, not flat
	float a = 0.92;
	// stars: at most one in each 9 px cell, a touch of silver; the few big ones a four-pointed glint
	vec2 cell = floor(p / 9.0);
	float h = hash(cell);
	float dense = density * 2.25;
	if (h > 1.0 - dense) {
		vec2 at = cell * 9.0 + 2.5 + 4.0 * vec2(hash(cell + 3.1), hash(cell + 7.7));
		vec2 d = abs(p - at);
		float tw = 0.6 + 0.4 * sin(TIME * (0.6 + 1.6 * hash(cell + 1.3)) + h * 40.0);
		float big = step(1.0 - dense * 0.16, h);
		float r = mix(0.35, 0.62, hash(cell + 5.9)) + big * 0.25;
		float on = 1.0 - smoothstep(r * 0.6, r * 1.5, length(d));
		on = max(on, big * smoothstep(2.4, 0.2, d.x + d.y) * smoothstep(0.55, 0.05, min(d.x, d.y)));
		vec3 sc = mix(star.rgb, vec3(1.0, 0.86, 0.58), step(0.72, hash(cell + 9.2)) * 0.7);      // some of them gold leaf
		col = mix(col, sc, on * tw);
	}
	// the moon, and its path of light in long soft strokes below it
	vec2 dm = wpos - moon_pos + vec2(wob * 0.5, 0.0);
	float r = length(dm);
	float lit = clamp(0.82 + 0.18 * (-dm.x - dm.y) / moon_r, 0.0, 1.0);
	vec3 disc = mix(vec3(0.80, 0.84, 0.86), vec3(1.0, 0.97, 0.86), lit) - 0.07 * smoothstep(0.45, 0.7, vn(dm * 0.22 + 4.0));
	col += vec3(0.30, 0.33, 0.38) * exp(-max(r - moon_r, 0.0) / (moon_r * 1.6)) * 0.6;
	col = mix(col, disc, 1.0 - smoothstep(moon_r - 0.5, moon_r + 0.5, r));
	float below = wpos.y - moon_pos.y - moon_r;
	if (below > 0.0 && below < 260.0) {
		float fade = 1.0 - below / 260.0;
		float row = floor(wpos.y / 6.0);
		float w = moon_r * (0.25 + 0.85 * hash(vec2(row, 2.0))) * (0.8 + 0.2 * sin(TIME * 0.8 + row * 1.7));
		float off = (hash(vec2(row, 6.0)) - 0.5) * moon_r * 0.7;
		float sd = length(vec2((dm.x - off) / w, (fract(wpos.y / 6.0) - 0.5) / 0.34));
		col = mix(col, vec3(0.97, 0.94, 0.82), (1.0 - smoothstep(0.35, 1.0, sd)) * fade * smoothstep(0.0, 8.0, below) * 0.7);
	}
	col += high.rgb * 0.55 * (1.0 - smoothstep(0.55, 1.0, level));      // a night kept into the day is a lighter blue
	COLOR = vec4(col, a * m * smoothstep(0.0, 0.7, level));
}
