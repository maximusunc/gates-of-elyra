shader_type canvas_item;
render_mode unshaded;
#include "res://assets/grit.gdshaderinc"
// Hollowsong's CAVE in the cliff's face (CliffView): a thin crack, then a tall pointed slot of dark paper with violet chalk rubbed
// inside it, in rings that keep coming out of the dark as if something in there were answering.

uniform vec3 cave;                   // x, half width, height, once open
uniform float open_ = 0.0;
uniform vec3 night = vec3(0.120, 0.075, 0.170);
uniform vec3 deep = vec3(0.330, 0.200, 0.520);
uniform vec3 violet = vec3(0.660, 0.530, 0.960);
uniform vec3 pale = vec3(0.930, 0.880, 1.0);

varying vec2 at_;

void vertex() {
	at_ = VERTEX;
}

void fragment() {
	vec2 p = at_;
	float t = tooth(p);
	float o = smoothstep(0.0, 1.0, open_);
	float half_ = mix(1.3, cave.y, o);
	float top = mix(30.0, cave.z, o);
	vec2 q = vec2(p.x - cave.x, p.y) + (vec2(t, tooth(p.yx + 31.0)) - 0.5) * mix(1.6, 3.6, o);
	float f = clamp(-q.y / top, 0.0, 1.0);
	float run = half_ * (1.0 - f * f * 0.85) * (1.0 + 0.12 * sin(f * 9.0 + cave.x)) * step(-q.y, top);
	float in_ = min(run - abs(q.x), -q.y + 1.0);                                // px inside the opening
	float fine = max(fwidth(at_.x), 0.2) * 0.8;
	float r = length((p - vec2(cave.x, -top * 0.16)) * vec2(1.0, 0.72));
	float ring = sin(r * 0.42 - TIME * 1.7 + 0.6 * sin(p.x * 0.11));
	float breathe = 0.85 + 0.15 * sin(TIME * 1.1);
	float press = o * breathe * (1.02 - r / (top * 0.62)) + 0.20 * o * ring;
	vec3 c = mix(night, paper, 0.35 * t);
	c = mix(c, deep * (0.85 + 0.3 * t), smoothstep(-0.14, 0.14, press + 0.25 - t));
	c = mix(c, violet * (0.9 + 0.2 * t), smoothstep(-0.12, 0.12, press - 0.05 - t));
	c = mix(c, pale, smoothstep(-0.12, 0.12, (press - 0.52) * 1.5 - tooth(p.yx + 71.0)));
	float a = smoothstep(-fine, fine, in_);
	// the lip: chalk where the low sun catches its right side, dark on the other; then a dusting of violet on the rock round it
	float lip = smoothstep(1.7, 0.7, abs(in_ + 1.1)) * o * step(-q.y, top - 3.0);
	c = mix(c, q.x > 0.0 ? vec3(1.0, 0.925, 0.775) : vec3(0.265, 0.140, 0.275), lip * (1.0 - a));
	a = max(a, lip * step(t, 0.85) * step(p.y, 0.0));
	in_ = min(in_, top * 0.9 + q.y);                                             // (above the point there is only distance)
	float dust = o * breathe * (0.62 * exp(-max(-in_, 0.0) / 9.0) + 0.10 * ring * exp(-max(-in_, 0.0) / 16.0));
	float d = smoothstep(-0.05, 0.05, dust - tooth(p + 17.0) - 0.04);
	c = mix(violet, c, a);
	COLOR = vec4(c, max(a, d));
}
