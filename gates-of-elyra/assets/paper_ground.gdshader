shader_type canvas_item;
render_mode unshaded, blend_disabled;
// LANTERNFOLD's floor: big sheets of plain pale paper laid one over another like the lines of a hill on a map, highest by the great
// lantern. It has next to no colour of its own: all of that is the lantern's light, and the shadows of everything standing in it
// (paper_lamp.gdshaderinc). The paper was crumpled once and smoothed out, and the light comes in low across it, so every facet that
// leans toward the lantern is bright and every one that leans away isn't. A pool is a hole cut down through two sheets, and its water is
// a stage's: rows of waves cut from paper, one behind another, each rocking a little against the next. (scripts/presentation/paper_ground.gd.)
#include "res://assets/paper_lamp.gdshaderinc"

uniform sampler2D tile : filter_linear, repeat_enable;        // RG which way each facet leans, B fibres
uniform sampler2D pools : filter_linear, repeat_disable;      // how far a place is from the nearest pool's bank (px, under 0: in it)
uniform float ring = 205.0;           // px between one edge and the next
uniform float first = 265.0;          // how far out the stage's own edge is
varying vec2 p;

void vertex() {
	p = VERTEX;
}

// The two sheets a pool is cut down through, and the water.
void pool(float bank, vec3 from, float fibre, inout vec3 paper, inout vec3 l, inout vec3 dark) {
	float wob = 2.2 * sin(p.x / 13.0 + sin(p.y / 19.0)) + 1.8 * sin(p.y / 11.0 + 1.0);
	float in1 = -11.0 - wob;                                  // where the second sheet's edge is, and the water's
	float up = textureLod(pools, (p - from.xy * vec2(1.0, 1.0 / SLANT) * 7.0 - map_rect.xy) / map_rect.zw, 0.0).r;     // the bank, a little nearer the lantern
	float facing = clamp((bank - up) / 5.6, -1.0, 1.0);        // 1: this bank's edge looks at the lantern; -1: its shadow falls in
	if (bank > 0.0) {                                          // the rim's own cut edge
		float core = smoothstep(1.8, 0.8, bank);
		paper = mix(paper, vec3(1.0, 0.99, 0.96), core);
		l *= 1.0 + 0.35 * core * max(facing, 0.0);
		return;
	}
	if (bank > in1) {                                          // the sheet under it
		float shade = smoothstep(0.0, 5.0, up) * 0.60;
		float core = smoothstep(in1 + 1.6, in1 + 0.7, bank);
		paper = mix(vec3(0.80, 0.77, 0.80) * (0.92 + 0.16 * fibre), vec3(1.0, 0.99, 0.96), core * 0.9);
		l *= (1.0 - shade) * (1.0 + 0.3 * core * max(facing, 0.0));
		dark *= 1.0 - shade * 0.35;
		return;
	}
	// rows of waves: the nearest to you that comes up this high
	const float ROW = 13.0;
	float k = floor(p.y / ROW) + 1.0;
	float t = 0.0;
	for (int i = 0; i < 2; i++) {
		float side = mod(k, 2.0) * 2.0 - 1.0;
		float x = p.x + side * (6.0 * sin(TIME * 0.55 + k * 0.9)) + k * 9.7;
		float crest = 1.0 - abs(sin(x * 0.1309));               // a point every 24 px, a hollow between
		t = p.y - (k * ROW - 7.5 * crest * crest - 1.2 * crest + 1.0 * sin(TIME * 0.8 + k * 1.7));
		if (t >= 0.0) {
			break;
		}
		k -= 1.0;
	}
	float tone = mod(k, 2.0) < 0.5 ? 1.0 : 0.86;
	paper = vec3(0.66, 0.70, 0.80) * tone * (0.92 + 0.16 * fibre);
	float edge = smoothstep(1.3, 0.5, t);
	float sheen = exp(-t / 4.5);                               // a wave's crest stands up into the light; its foot is behind the next
	paper = mix(paper, vec3(1.0, 0.98, 0.94), edge * 0.85);
	float shade = max(smoothstep(in1 - 1.0, in1 + 5.0, up), smoothstep(2.0, 0.0, in1 - bank) * 0.5) * 0.60;
	float glint = edge * pow(0.5 + 0.5 * sin(p.x * 0.052 + k * 2.3 + TIME * 0.7), 6.0);
	l *= (0.62 + 0.55 * sheen) * (1.0 - shade) + glint * 0.9;
	dark *= (0.80 + 0.30 * sheen) * (1.0 - shade * 0.35);
}

void fragment() {
	vec3 from = seen_from_lamp(p);
	float d = from.z;
	// the edges wander (sines, not a picture: an edge follows this to a fraction of a px)
	float loose = smoothstep(200.0, 620.0, d);
	vec3 w1 = vec3(p.x / 210.0 + 1.3 + 0.6 * sin(p.y / 310.0), p.y / 180.0 + 0.7 + 0.7 * sin(p.x / 270.0), (p.x - p.y) / 74.0);
	float wander = 74.0 * sin(w1.x) + 56.0 * sin(w1.y) + 9.0 * sin(w1.z);
	vec2 lean = vec2(cos(w1.x) * 0.352 + cos(w1.y) * 0.145 * cos(p.x / 270.0) + cos(w1.z) * 0.122,
			cos(w1.x) * 0.143 * cos(p.y / 310.0) + cos(w1.y) * 0.311 - cos(w1.z) * 0.122) * loose;
	lean += from.xy * vec2(1.0, SLANT);
	float f = (d - first + wander * loose) / ring;
	float k = floor(f + 0.5);                      // the nearest edge
	float s = (f - k) * ring / max(length(lean), 0.42);     // px past it (under 0: on the upper sheet)
	bool there = k > -0.5;
	float over = there ? smoothstep(0.4, -0.4, s) : 0.0;
	float sheet = there ? (over > 0.5 ? k - 1.0 : k) : k;

	float pick = fract(sheet * 0.381966 + 0.2);
	vec3 paper = pick < 0.34 ? vec3(0.95, 0.91, 0.84) : (pick < 0.67 ? vec3(0.90, 0.84, 0.79) : vec3(0.92, 0.89, 0.86));
	vec3 t = texture(tile, p / 620.0 + sheet * vec2(0.37, 0.61)).rgb;
	vec3 grain = texture(tile, p / 210.0 + sheet * 0.23).rgb;
	paper *= 1.0 + 0.16 * (grain.b - 0.5);

	vec3 dark = in_the_dark(d);
	vec3 l = lamp(p, d) * reaches(p);
	float raking = dot((t.rg - 0.5) * 2.0, -from.xy);
	l *= 1.0 + raking * mix(0.14, 0.50, smoothstep(120.0, 900.0, d));
	dark *= 1.0 + raking * 0.10;
	float bank = textureLod(pools, (p - map_rect.xy) / map_rect.zw, 0.0).r;
	if (there && bank > 0.0) {
		// the sheet below lies in the upper one's shadow
		float below = 1.0 - over;
		float fall = 5.0 + d * 0.0022;
		l *= 1.0 - below * (0.62 * smoothstep(fall * 1.25, fall * 0.1, s) + 0.24 * exp(-max(s, 0.0) / 15.0));
		dark *= 1.0 - below * 0.18 * exp(-max(s, 0.0) / 6.0);
		// the upper one's cut edge is its white core, and it lifts a little there
		float core = over * smoothstep(-1.5, -0.7, s);
		paper = mix(paper, vec3(1.0, 0.99, 0.96), core);
		l *= 1.0 + 0.20 * core + 0.10 * over * exp(s / 9.0);
	}
	if (bank < 2.0) {
		pool(bank, from, grain.b, paper, l, dark);
	}
	COLOR = vec4(paper * (dark + l), 1.0);
}
