shader_type canvas_item;
// STILLGLASS: the lake's own night (docs/worlds/stillglass.md). One quad over the lake's bounding box, drawn above the
// water and under every reflection, clipped to the water by the same baked bitmap the reflections use (WaterMask).
// While `level` is above 0 the water holds a night sky that the real sky does not have: deepening blue (paler near the
// north bank, where the reflected horizon would be), stars that twinkle and ripple a whole pixel at a time, and a
// moon with a broken path of light under it. Used for a KEPT NIGHT (the whole lake, faintly, for everyone, one day in
// a few) and at the LOOKING STONE (fully, only on your screen). The node is hidden at level 0, so it costs nothing then.

uniform sampler2D water_mask : filter_linear, repeat_disable;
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

void fragment() {
	vec2 muv = (wpos - mask_origin) / mask_size;
	float m = smoothstep(0.4, 0.6, texture(water_mask, muv).r);
	if (m <= 0.001) {
		discard;
	}
	// the faint ripple of the water, a whole pixel at a time
	float wob = floor(sin(wpos.y * 0.55 + TIME * 1.3) * 1.0 + 0.5);
	vec2 p = floor(wpos) + vec2(wob, 0.0);
	float g = clamp((wpos.y - mask_origin.y) / mask_size.y, 0.0, 1.0);
	vec3 col = mix(high.rgb, deep.rgb, smoothstep(0.05, 0.75, g));
	float a = 0.9;
	// stars: at most one in each 6 px cell, at a hashed spot in it
	vec2 cell = floor(p / 6.0);
	float h = hash(cell);
	if (h > 1.0 - density) {
		vec2 at = cell * 6.0 + floor(vec2(hash(cell + 3.1), hash(cell + 7.7)) * 5.0);
		vec2 d = abs(p - at);
		float tw = 0.55 + 0.45 * sin(TIME * (0.8 + 2.4 * hash(cell + 1.3)) + h * 40.0);
		float big = step(1.0 - density * 0.12, h);
		float on = (d.x + d.y < 0.5) ? 1.0 : ((big > 0.5 && d.x + d.y < 1.5) ? 0.55 : 0.0);
		col = mix(col, star.rgb, on * tw);
	}
	// the moon, and its path of light broken into dashes below it
	vec2 dm = wpos - moon_pos;
	float r = length(dm);
	if (r < moon_r) {
		float lit = clamp(0.75 + 0.25 * (-dm.x - dm.y) / moon_r, 0.0, 1.0);
		col = mix(col, vec3(0.92, 0.94, 0.86) * lit + vec3(0.06), 1.0);
	} else {
		col += vec3(0.30, 0.32, 0.36) * exp(-(r - moon_r) / (moon_r * 1.4)) * 0.6;
		float below = wpos.y - moon_pos.y - moon_r;
		if (below > 2.0 && abs(dm.x + wob) < moon_r * 0.9 * (1.0 - below / 260.0)) {
			float dash = step(0.55, fract(wpos.y / 5.0 + hash(vec2(floor(wpos.y / 5.0), 2.0)) * 0.3));
			float fade = clamp(1.0 - below / 260.0, 0.0, 1.0);
			col = mix(col, vec3(0.84, 0.86, 0.80), dash * fade * 0.5 * step(hash(vec2(floor(wpos.x / 3.0), floor(wpos.y / 5.0))), 0.6));
		}
	}
	COLOR = vec4(col, a * m * clamp(level, 0.0, 1.0));
}
