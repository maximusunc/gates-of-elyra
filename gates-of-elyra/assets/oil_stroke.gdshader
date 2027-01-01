shader_type canvas_item;
render_mode unshaded, skip_vertex_transform;
// The strokes that move in a world painted in oils: thousands of them, one drawing (OilGround). None belongs to a place: each is a few random numbers, and
// works out for itself where it lies in the view, which way it goes, what colour the picture under it is there, and where the wind has got it to. So it costs
// the same however big the world is. SKY: a stroke is born, slides along the stream of the clouds and is painted over, in three seconds. GRASS: it stays
// where it grows, and a gust combs it flat and turns up its pale side.
#include "res://assets/oil_wind.gdshaderinc"
uniform sampler2D brushes : filter_linear_mipmap, repeat_disable;  // sixteen strokes: what it's loaded with, where it covers, how it leans along and across
uniform sampler2D skyc : filter_linear, repeat_enable;             // the clouds' colours before they are paint
uniform sampler2D flow : filter_linear, repeat_enable;
uniform bool in_sky = false;
uniform vec2 slide = vec2(0.0);
uniform vec2 middle = vec2(0.0);           // of the view
uniform vec2 room = vec2(760.0, 470.0);    // the patch of world they're spread over, round the view
uniform float laid = 1.0;                  // how many of them there are
uniform float grow = 1.0;                  // from high up, and where there are fewer: bigger ones
uniform float fresh = 1.0;
uniform vec4 gap = vec4(0.0);              // where the clouds have parted: middle, how wide, how far open
const float LIFE = 3.0;
const float FLOW = 17.0;
const vec2 TILE = vec2(1024.0, 576.0);

varying flat vec3 one;                     // the two colours it's loaded with
varying flat vec3 two;
varying flat vec2 lit;                     // the lamp, as the stroke sees it
varying flat float covers;
varying flat float row;

// Four random numbers out of a stroke's own number.
vec4 dice(uvec4 v) {
	v = v * 1664525u + 1013904223u;
	v.x += v.y * v.w; v.y += v.z * v.x; v.z += v.x * v.y; v.w += v.y * v.z;
	v ^= v >> 16u;
	v.x += v.y * v.w; v.y += v.z * v.x; v.z += v.x * v.y; v.w += v.y * v.z;
	return vec4(v >> 8u) / 16777216.0;
}

vec2 stream(vec2 q) {
	return normalize(textureLod(flow, q / TILE, 0.0).rg * 2.0 - 1.0);
}

void vertex() {
	uint n = uint(INSTANCE_ID) + (in_sky ? 100000u : 0u);
	vec4 r = dice(uvec4(n, n * 7u + 3u, n ^ 977u, 11u)), r2 = dice(uvec4(n ^ 5113u, 29u, n * 13u + 1u, n));
	float u = (float(INSTANCE_ID) + 0.5) / laid;                   // (the big ones are laid first)
	vec3 sort = in_sky ? (u < 0.30 ? vec3(46.0, 4.6, 0.0) : u < 0.66 ? vec3(36.0, 3.0, 0.0) : vec3(26.0, 2.7, 1.0)) : (u < 0.26 ? vec3(20.0, 3.0, 0.0) : vec3(13.0, 1.6, 0.0));
	vec2 base = r2.xy * room;
	float len = sort.x * mix(0.6, 1.35, r2.z) * 1.1 * grow, wide = sort.y * mix(0.7, 1.25, r2.w) * grow, x = VERTEX.x, y = VERTEX.y;
	vec2 p, axis;
	bool gone = false;
	covers = 0.95;
	row = floor(r.z * 15.99);
	if (in_sky) {
		float a = TIME / LIFE + r.x;
		float gen = floor(a);
		a = fract(a);
		vec2 eye = middle - slide;
		vec2 c = base + floor((eye - base) / room + 0.5) * room + vec2(sin(gen * 12.9 + r.y * 78.0), cos(gen * 7.3 + r.w * 41.0)) * 7.0;
		gone = gone || (land(c + slide).a > 0.5 && land(c + slide - vec2(len * 0.5, 0.0)).a > 0.5 && land(c + slide + vec2(len * 0.5, 0.0)).a > 0.5);
		if (!gone) {
			float go = (a - 0.5) * LIFE * FLOW / 3.0;
			for (int i = 0; i < 3; i++)
				c += stream(c) * go;
			vec3 col = aired(textureLod(skyc, c / TILE, 0.0).rgb);
			float env = smoothstep(0.0, 0.22, a) * (1.0 - smoothstep(0.78, 1.0, a));
			float bright = dot(col, vec3(0.3, 0.55, 0.15));
			bool top = sort.z > 0.5;                                // the thick light on a cloud's crown
			gone = top && bright < 0.84;
			axis = stream(c);
			len *= 0.55 + 0.45 * env;
			wide *= 0.35 + 0.65 * env;
			covers = smoothstep(0.0, 0.5, env) * 0.95;
			if (gap.w > 0.0)
				covers *= 1.0 - gap.w * (1.0 - smoothstep(gap.z * 0.45, gap.z, length(c + slide - gap.xy)));
			// along the stream from its middle, a step at a time: so it bends as the eddies do
			p = c;
			float step_ = x * len / 3.0;
			vec2 d = axis;
			for (int i = 0; i < 3; i++) {
				p += d * step_;
				vec2 n = stream(p);
				d = normalize(d + (dot(n, d) < 0.0 ? -n : n) * 0.9);
			}
			p += vec2(-d.y, d.x) * y * wide * 2.0;
			p += slide;
			float j = (rand(r.y * 7.0) - 0.5) * (top ? 0.05 : 0.19);
			one = col + j + (vec3(rand(r.x), rand(r.y), rand(r.z)) - 0.5) * 0.07 + (top ? 0.07 : 0.0);
			two = mix(one, r.z < 0.5 ? vec3(1.0, 0.82, 0.48) : vec3(0.416, 0.478, 0.847), top ? 0.03 : 0.13) + (rand(r.w) - 0.5) * 0.10;
		}
	} else {
		vec2 c = base + floor((middle - base) / room + 0.5) * room;
		vec4 m = land(c);
		float g = gust_at(c);
		float th = mix(grass_way(c), lean, 0.72 * g) + g * 0.16 * sin(TIME * 9.0 + dot(c, wind) / 17.0) + 0.05 * sin(TIME * 2.6 + c.x / 47.0);
		axis = vec2(cos(th), sin(th));
		len *= 1.0 + 0.18 * g;
		vec2 tip = c + axis * len * 0.5, tail = c - axis * len * 0.5;
		gone = gone || m.a < 0.9 || land(tip).a < 0.9 || land(tail).a < 0.9;
		if (!gone) {
			float bend = (grass_way(tip) - grass_way(tail)) * (1.0 - 0.72 * g);
			float q = th + bend * x * 0.5;
			p = c + wind * g * 1.6 + vec2(cos(q), sin(q)) * x * len;
			q = th + bend * x;
			p += vec2(-sin(q), cos(q)) * y * wide * 2.0;
			one = m.rgb * GRASS + (rand(r.y * 7.0) - 0.5) * vec3(0.27, 0.22, 0.20) + (vec3(rand(r.x), rand(r.y), rand(r.z)) - 0.5) * 0.08;
			two = mix(one, r.z < 0.5 ? vec3(1.0, 0.82, 0.48) : vec3(0.416, 0.478, 0.847), 0.15) + (rand(r.w) - 0.5) * 0.15;
			float s = shaded(c) * smoothstep(0.30, 0.50, dot(m.rgb, vec3(0.3, 0.55, 0.15))) * 0.80;
			one = mix(one + g * 0.15 * (SUNNY - one * 0.55), SHADE, s);
			two = mix(two + g * 0.15 * (SUNNY - two * 0.55), SHADE * 1.15, s);
		}
	}
	lit = vec2(dot(LAMP.xy, axis), dot(LAMP.xy, vec2(-axis.y, axis.x)));
	VERTEX = gone ? vec2(-1e6) : p;
}

void fragment() {
	vec4 s = texture(brushes, vec2(UV.x, (row + UV.y) / 16.0));
	vec2 n = s.ba * 2.0 - 1.0;
	float light = 1.0 + 0.62 * (dot(n, lit) + LAMP.z * (sqrt(max(0.0, 1.0 - dot(n, n))) - 1.0));
	COLOR = vec4(mix(one, two, s.r) * light, s.g * covers * fresh);
}
