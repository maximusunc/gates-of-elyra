shader_type canvas_item;
render_mode unshaded, blend_disabled;
// LANTERNFOLD's floor: sheets of thin paper laid in rings round the great lantern, each lower than the last. An edge is cut in
// scallops with a row of petals punched along it, catches the light on its lip and drops a shadow on the sheet below. Leaves are
// pressed under the sheets and show through, soft. The lantern's light is gold beside it and goes through ember and rose to the
// blue of the far wood, and it comes in long rays that turn very slowly, as the drum does. (scripts/presentation/paper_ground.gd.)

uniform sampler2D tile : filter_linear, repeat_enable;        // R leaves pressed under, G fibres, B slow noise
uniform sampler2D light_map : filter_linear, repeat_disable;
uniform vec4 map_rect;
uniform float light_max = 1.4;
uniform vec2 lantern = vec2(0.0, -810.0);
uniform float ring = 168.0;           // px between one edge and the next
uniform float first = 250.0;          // how far out the stage's own edge is
uniform vec3 shade = vec3(0.42, 0.24, 0.42);
varying vec2 p;

const float TWO_PI = 6.2831853;

void vertex() {
	p = VERTEX;
}

void fragment() {
	vec2 v = (p - lantern) * vec2(1.0, 1.18);
	float d = length(v);
	float a = atan(v.x, v.y);
	float quick = texture(tile, p / 640.0 + 0.37).b - 0.5;
	float loose = smoothstep(120.0, 420.0, d);
	// the rings wander (sines, not a picture: an edge follows this to a fraction of a px)
	vec3 w1 = vec3(p.x / 230.0 + 1.3 + 0.6 * sin(p.y / 310.0), p.y / 190.0 + 0.7 + 0.7 * sin(p.x / 270.0), (p.x - p.y) / 88.0);
	float wander = 50.0 * sin(w1.x) + 38.0 * sin(w1.y) + 11.0 * sin(w1.z);
	vec2 lean = vec2(cos(w1.x) * 0.217 + cos(w1.y) * 0.0985 * cos(p.x / 270.0) + cos(w1.z) * 0.125,
			cos(w1.x) * 0.0968 * cos(p.y / 310.0) + cos(w1.y) * 0.200 - cos(w1.z) * 0.125) * loose;
	lean += v / max(d, 1.0) * vec2(1.0, 1.18);
	float f = (d - first + wander * loose) / ring;
	float k = floor(f + 0.5);                      // the nearest edge
	float round_ = first + k * ring;
	float n = max(6.0, floor(round_ * TWO_PI / 23.0 + 0.5));       // scallops round it
	float turn = a / TWO_PI * n;
	float s = (f - k) * ring / max(length(lean), 0.45) + (1.0 - abs(sin(turn * 3.14159265))) * 5.2 - 2.0;     // px past the edge (under 0: on the upper sheet)
	bool there = k > -0.5;
	float over = there ? smoothstep(0.35, -0.35, s) : 0.0;         // 1 on the upper sheet
	float sheet = there ? (over > 0.5 ? k - 1.0 : k) : k;

	// the sheet: its own tint, the leaves pressed under it (each ring's turned another way), its fibres
	float pick = fract(sheet * 0.381966 + 0.2);
	vec3 paper = pick < 0.34 ? vec3(1.0, 0.93, 0.80) : (pick < 0.67 ? vec3(1.0, 0.83, 0.66) : vec3(0.98, 0.90, 0.88));
	vec2 q = p / 330.0;
	q = mod(sheet, 2.0) < 0.5 ? q : vec2(q.y, -q.x) + 0.31;
	float under = smoothstep(0.22, 0.78, texture(tile, q + sheet * 0.17).r);
	float fibre = texture(tile, p / 150.0).g - 0.5;
	vec3 col = paper * (1.0 - vec3(0.045, 0.105, 0.115) * under) * (1.0 + 0.09 * quick) * (1.0 + 0.13 * fibre);

	vec3 dark = vec3(1.0);
	if (there) {
		float in_ = -s;
		float wide = round_ * TWO_PI / n;
		// the trim: a narrow strip of deeper paper under the edge, cut in scallops of its own
		float s2 = s - 4.6 - (abs(sin(turn * 3.14159265)) - 0.5) * 3.2;
		float hue = mod(k, 3.0);
		vec3 trim = hue < 0.5 ? vec3(0.98, 0.52, 0.36) : (hue < 1.5 ? vec3(0.42, 0.60, 0.58) : vec3(0.72, 0.36, 0.50));
		float strip = smoothstep(0.35, -0.35, s2);
		vec3 low = col * mix(vec3(1.0), shade, 0.66 * exp(-max(s2, 0.0) / 6.0) + 0.20 * exp(-max(s2, 0.0) / 24.0));
		vec3 mid = trim * (1.0 + 0.2 * fibre) * mix(vec3(1.0), shade, 0.55 * exp(-max(s, 0.0) / 1.8)) + vec3(0.12, 0.08, 0.06) * smoothstep(-1.3, -0.3, s2);
		low = mix(low, mid, strip);
		// the upper sheet: its lip, and a petal punched in each scallop with a dot between
		vec3 top = col + vec3(0.16, 0.15, 0.12) * smoothstep(1.6, 0.4, in_);
		top *= 1.0 - vec3(0.05, 0.09, 0.09) * smoothstep(24.0, 4.0, in_);
		vec2 h = vec2((fract(turn) - 0.5) * wide, in_ - 8.8);
		float petal = (length(h / vec2(1.7 * (1.0 - 0.10 * h.y), 3.5)) - 1.0) * 1.7;
		float dot_ = length(vec2((fract(turn + 0.5) - 0.5) * wide, in_ - 10.4)) - 1.4;
		float bar = (length(vec2((fract(turn) - 0.5) * wide, in_ - 17.0) / vec2(4.6, 0.9)) - 1.0) * 0.9;
		float hole = smoothstep(0.35, -0.35, min(petal, min(dot_, bar)));
		top = mix(top, trim * mix(vec3(1.0), shade, 0.35), hole);
		col = mix(low, top, over);
	}
	vec3 l = texture(light_map, (p - map_rect.xy) / map_rect.zw).rgb * light_max;
	// the rays: what the drum's ribs leave of the light, turning
	float drift = TIME * 0.011;
	float rays = smoothstep(-0.55, 0.55, sin(a * 11.0 + drift)) * 0.6 + smoothstep(-0.7, 0.7, sin(a * 5.0 - drift * 0.7 + 1.0)) * 0.4 - 0.5;
	l *= 1.0 + rays * vec3(0.13, 0.17, 0.22) * smoothstep(30.0, 170.0, d) * smoothstep(1500.0, 260.0, d);
	COLOR = vec4(col * dark * l, 1.0);
}
