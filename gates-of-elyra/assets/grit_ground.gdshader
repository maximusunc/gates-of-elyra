shader_type canvas_item;
render_mode unshaded;
#include "res://assets/grit.gdshaderinc"
// The floor of the pastel-on-sandpaper world (Hollowsong), one quad (GritGround): sand in three close colours rubbed over one
// another along the level lines of a slow height; red earth where the ground is bare; the dry riverbed a pale chalky ribbon; pools
// a blue-green pressed hard. Long shadows lie east of the cliffs, a violet dragged lightly so the sand still glints through.
//   sheet  one seamless tile: R a slow noise, B a quicker noise
//   map    how far inside a cliff's shadow (R), the riverbed (G), a pool (B): 0.5 + px / 64

uniform sampler2D sheet : repeat_enable, filter_linear;
uniform sampler2D map : filter_linear;
uniform vec4 map_rect = vec4(0.0, 0.0, 1.0, 1.0);
uniform vec3 pale = vec3(0.940, 0.760, 0.530);
uniform vec3 sand = vec3(0.875, 0.625, 0.375);
uniform vec3 gold = vec3(0.815, 0.500, 0.265);
uniform vec3 red = vec3(0.700, 0.290, 0.175);
uniform vec3 bed = vec3(0.950, 0.850, 0.700);
uniform vec3 pool = vec3(0.125, 0.330, 0.355);
uniform vec3 pool_lit = vec3(0.350, 0.665, 0.640);
uniform vec3 cream = vec3(1.0, 0.925, 0.775);
uniform vec3 shade = vec3(0.330, 0.185, 0.310);

varying vec2 at_;

void vertex() {
	at_ = VERTEX;
}

float cut(float d, float fine) {
	return smoothstep(-fine, fine, d);
}

vec3 tone(float id) {
	float m = mod(id, 4.0);
	return m < 0.5 ? sand : (m < 1.5 ? pale : (m < 2.5 ? sand : gold));
}

void fragment() {
	float fine = 0.5;
	float d = tooth(at_);
	vec2 world = at_ + vec2(d - 0.5, tooth(at_.yx + 40.0) - 0.5) * 4.0;       // (looked up a little off: the edges crumble)
	vec3 s = texture(sheet, world / vec2(1240.0, 900.0)).rgb;
	vec3 q = texture(sheet, world / 420.0 + 0.31).rgb;
	vec3 m = (texture(map, (world - map_rect.xy) / map_rect.zw).rgb - 0.5) * 64.0;
	// the sand
	float lv = (s.r + 0.05 * q.r) * 8.0;
	float id = floor(lv);
	float f = lv - id;
	float slope = 0.05;
	vec3 col = mix(tone(id - 1.0), tone(id), smoothstep(0.0, slope, f));
	col = mix(col, tone(id + 1.0), step(d, 0.95 * smoothstep(0.25, 1.0, f)));
	// red earth
	float earth = texture(sheet, world / vec2(1700.0, 1150.0) + 0.57).r - 0.83;
	earth = earth * 420.0 + (q.r - 0.5) * 60.0 + (q.b - 0.5) * 12.0;
	vec3 e = mix(red, gold, step(d, 0.80 * smoothstep(40.0, 0.0, earth)));
	col = mix(col, e, cut(earth, fine));
	// the riverbed
	float r = m.g + (q.r - 0.5) * 16.0 + (q.b - 0.5) * 3.0;
	if (r > -4.0) {
		float lines = r + 9.0 * (s.b - 0.5);
		vec3 b = mix(bed, pale, cut(abs(fract(lines / 13.0) - 0.5) * 13.0 - 5.0, fine));
		b = mix(b, sand, step(d, 0.5 * smoothstep(9.0, 0.0, r)));
		col = mix(col, b, cut(r, fine));
		col = mix(col, red, cut(1.1 + 1.3 * q.b - abs(r), fine) * cut(q.r - 0.30, 0.02));
	}
	// a pool
	float w = m.b + (q.b - 0.5) * 4.0;
	if (w > -8.0) {
		col = mix(col, gold, cut(w + 5.0, fine));
		vec3 b = mix(pool, pool_lit, cut(w - 9.0 - 4.0 * q.r, fine));
		b = mix(b, pool, step(d, 0.45 * smoothstep(22.0, 9.0, w)));
		float glint = texture(sheet, vec2(world.x / 260.0, world.y / 40.0)).b;
		b = mix(b, cream, cut((glint - 0.80) * 24.0, fine * 2.0) * step(7.0, w));
		col = mix(col, b, cut(w, fine));
	}
	vec2 along = vec2(at_.x, at_.y + 46.0 * q.r + 90.0 * s.r);
	col = rubbed(col, at_, along, 0.72, 0.80, d);
	// the long shadows
	float sh = smoothstep(-6.0, 3.0, m.r - 5.0 + (q.b - 0.5) * 6.0);
	float drag = texture(grit, vec2(at_.x * 0.8 + at_.y * 0.3, at_.y * 1.3) / 512.0 + 0.13).g;
	float t3 = tooth(at_ * 0.93 + 23.0);
	col = mix(col, mix(paper, shade, 0.75 + 0.5 * (t3 - 0.5)), 0.86 * smoothstep(-0.16, 0.16, sh * (0.80 + 0.34 * (drag - 0.5)) - t3));
	COLOR = vec4(col, 1.0);
}
