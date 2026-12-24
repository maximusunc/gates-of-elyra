shader_type canvas_item;
// An ant's eye, over the finished picture and under the HUD: a hive of little round lenses, each showing its one spot of the world.
// Too fine to see round you, growing toward the edge of what you see (a log-polar hive, so every one is round and they never crawl:
// they stay still on the screen and the world goes by behind them).

uniform sampler2D screen : hint_screen_texture, filter_linear_mipmap, repeat_disable;
uniform vec2 view = vec2(640.0, 360.0);
uniform vec2 centre = vec2(320.0, 262.0);   // you
uniform float round_us = 220.0;             // lenses in a ring
uniform vec2 clear = vec2(118.0, 235.0);     // none nearer than x px, all there by y
uniform float squash = 1.22;                // the clear middle is wider than tall
uniform float bead = 1.0;                   // how much each looks like a bead of glass
uniform vec3 seam = vec3(0.02, 0.10, 0.17);

void fragment() {
	vec2 at = UV * view;
	vec2 p = at - centre;
	float step_ = 6.28318530718 / round_us;
	vec2 lp = vec2(atan(p.y, p.x), log(max(length(p), 1.0))) / step_;
	const float ROW = 0.86602540378;
	float r0 = floor(lp.y / ROW);
	vec2 best = vec2(0.0);
	float bd = 1e9;
	for (int i = 0; i < 2; i++) {
		float r = r0 + float(i);
		float o = mod(r, 2.0) * 0.5;
		vec2 c = vec2(floor(lp.x - o + 0.5) + o, r * ROW);
		vec2 e = lp - c;
		float dd = dot(e, e);
		if (dd < bd) {
			bd = dd;
			best = c;
		}
	}
	vec2 l = lp - best;                       // from the lens's middle, in lenses (its edge is at 0.5)
	float r = exp(best.y * step_);
	vec2 mid = vec2(cos(best.x * step_), sin(best.x * step_)) * r;
	float far = length(vec2(mid.x, mid.y * squash));
	float on = smoothstep(clear.x, clear.y, far);
	float size = r * step_;                   // across, px
	vec3 plain = textureLod(screen, SCREEN_UV, 0.0).rgb;
	if (on <= 0.0) {
		COLOR = vec4(plain, 1.0);
	} else {
		vec2 from = mid + (p - mid) * mix(1.0, 0.30, on);
		vec2 uv = (from + centre) / view;
		float px = size / view.x * float(textureSize(screen, 0).x);
		vec3 c = textureLod(screen, uv, on * max(0.0, log2(px * 0.55))).rgb;
		float d = sqrt(bd) * 2.0;             // 0 in the middle, 1 where two lenses touch
		vec2 way = vec2(cos(best.x * step_) * l.y - sin(best.x * step_) * l.x, sin(best.x * step_) * l.y + cos(best.x * step_) * l.x) * 2.0;
		float big = smoothstep(4.0, 11.0, size) * bead;
		c *= 1.0 + big * (0.20 * dot(way, vec2(0.45, 0.80)) * d + 0.05);
		c = mix(c, c * 0.42 + seam * 0.30, smoothstep(0.84, 1.12, d) * (0.16 + 0.34 * big) * on);
		c += (0.30 * c + 0.03) * big * smoothstep(0.30, 0.05, length(way - vec2(-0.34, -0.46)));
		COLOR = vec4(mix(plain, c, smoothstep(0.0, 0.25, on)), 1.0);
	}
}
