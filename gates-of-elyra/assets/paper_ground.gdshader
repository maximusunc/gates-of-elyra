shader_type canvas_item;
render_mode unshaded, blend_disabled;
// LANTERNFOLD's floor: big sheets of plain pale paper laid one over another like the lines of a hill on a map, highest by the great
// lantern. It has next to no colour of its own: all of that is the lantern's light, and the shadows of everything standing in it
// (paper_lamp.gdshaderinc). The paper was crumpled once and smoothed out, and the light comes in low across it, so every facet that
// leans toward the lantern is bright and every one that leans away isn't. (scripts/presentation/paper_ground.gd.)
#include "res://assets/paper_lamp.gdshaderinc"

uniform sampler2D tile : filter_linear, repeat_enable;        // RG which way each facet leans, B fibres
uniform float ring = 205.0;           // px between one edge and the next
uniform float first = 265.0;          // how far out the stage's own edge is
varying vec2 p;

void vertex() {
	p = VERTEX;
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
	if (there) {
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
	COLOR = vec4(paper * (dark + l), 1.0);
}
